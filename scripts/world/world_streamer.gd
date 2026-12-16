class_name WorldStreamer
extends Node3D
## ============================================================
## WorldStreamer — 4-Stufen-Chunk-Streaming (Phase 4)
## ------------------------------------------------------------
## LOD-STUFEN (Distanz Spieler -> Chunk-Zentrum):
##  0   <= 80 m : volle Geometrie + Innenräume (on demand) + Props + Bäume
##  1  80-250 m : Merged-Static (1 Draw Call/Chunk) + Box-Collider + Bäume
##  2 250-600 m : Impostor-Silhouette (1 Draw Call, keine Kollision)
##  3  > 600 m : entladen (Fog-Horizont verdeckt die Grenze)
## ------------------------------------------------------------
## PERFORMANCE:
##  * Update nur 4 Hz (nicht pro Frame), Distanzen quadratisch geprüft.
##  * LOD1 merged ALLE Gebäude eines Chunks in EIN Mesh -> 1 Draw Call.
##    LOD2-Silhouetten (250-600 m): EIN Welt-MultiMesh (Phase 67).
##  * Bäume als MultiMeshInstance3D (1 Draw Call für hunderte Kiefern).
##  * Globaler Boden (1 Draw Call) statt Boden-Quad pro Fern-Chunk.
##  * Innenräume nur bei Tür-Nähe (< 7 m), Pool max 6, beim Verlassen frei.
##  * Chunk-Daten aus Binär-Cache (ChunkGenerator), keine Node-Leichen:
##    LOD-Wechsel/Unload gibt die Node frei, Daten bleiben gecacht.
## ============================================================

const LOD0_DIST := 80.0
const LOD1_DIST := 250.0
const LOD2_DIST := 600.0
const STREAM_RADIUS := 9          # Chunk-Radius (9*64 = 576 m)
const UPDATE_INTERVAL := 0.25
const INTERIOR_ENTER := 7.0
const INTERIOR_EXIT := 11.0
const MAX_INTERIORS := 6
const WALL_T := 0.3
const DOOR_W := 1.8
const DOOR_H := 2.4
const PLACEMENT_GROUND_MASK := 1
const PLACEMENT_OBSTACLE_MASK := 1 | 4 | 32 # world, props, interactable/area zones
const PLACEMENT_INSTANCES_PER_FRAME := 4

var _chunks: Dictionary = {}      # Vector2i -> {lod, node, data, doors}
var _interiors: Dictionary = {}   # door_key -> Node3D
var _placement_audit_queue: Array[Dictionary] = []
var _placement_audit_running := false
var _player: Node3D = null
var _timer: float = 0.0
var _ground: MeshInstance3D = null
## Phase 67 (Draw-Calls): LOD2-Gebäudesilhouetten als EIN Welt-MultiMesh
## (Unit-Box + per-Instanz-Transform) statt 1 MeshInstance3D pro Chunk.
## Visuell identisch (gleiches Material "facade_platte", gleiches Box-Mesh,
## kein Schatten — LOD2 liegt jenseits der Schattenreichweite).
var _lod2_mm: MultiMeshInstance3D = null
var _lod2_dirty: bool = true
const LOD2_MM_CAP := 16384

static var _pine_mesh: Mesh = null
static var _box_cache: Dictionary = {}


func _ready() -> void:
	_build_global_ground()
	_player = get_tree().get_first_node_in_group("player") as Node3D
	_build_lod2_mm()
	_update_streaming()


func _process(delta: float) -> void:
	_timer += delta
	if _timer < UPDATE_INTERVAL:
		return
	_timer = 0.0
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	if _player == null:
		return
	_update_streaming()
	_update_interiors()


## Kern-Streaming: LOD pro Chunk bestimmen, bauen/wechseln/entladen.
func _update_streaming() -> void:
	var ppos := _player.global_position
	var pcoord := _world_to_chunk(ppos)
	var needed: Dictionary = {}
	for dx in range(-STREAM_RADIUS, STREAM_RADIUS + 1):
		for dy in range(-STREAM_RADIUS, STREAM_RADIUS + 1):
			var coord := Vector2i(pcoord.x + dx, pcoord.y + dy)
			var center := Vector3(coord.x * WorldChunk.CHUNK_SIZE, 0, coord.y * WorldChunk.CHUNK_SIZE)
			var d := ppos.distance_to(center)
			var lod := _lod_for_dist(d)
			if lod >= 3:
				continue
			needed[coord] = lod
			_ensure_chunk(coord, lod)
	# Entladen, was nicht mehr gebraucht wird.
	for coord in _chunks.keys():
		if not needed.has(coord):
			_unload_chunk(coord)
	# Phase 67: LOD2-Silhouetten-MM neu aufbauen, wenn Chunks wechselten.
	if _lod2_dirty:
		_rebuild_lod2_mm()


func _lod_for_dist(d: float) -> int:
	if d <= LOD0_DIST:
		return 0
	elif d <= LOD1_DIST:
		return 1
	elif d <= LOD2_DIST:
		return 2
	return 3


func _world_to_chunk(pos: Vector3) -> Vector2i:
	return Vector2i(int(round(pos.x / WorldChunk.CHUNK_SIZE)), int(round(pos.z / WorldChunk.CHUNK_SIZE)))


func _ensure_chunk(coord: Vector2i, lod: int) -> void:
	if _chunks.has(coord):
		var entry: Dictionary = _chunks[coord]
		if entry["lod"] == lod:
			return
		_unload_chunk(coord)
	var data := ChunkGenerator.load_or_generate(coord)
	var node := _build_chunk(data, lod)
	add_child(node)
	_chunks[coord] = {"lod": lod, "node": node, "data": data, "doors": _collect_doors(data, lod)}
	_lod2_dirty = true
	# Placement queries require the committed world/terrain colliders. Keep
	# the pure deterministic chunk data independent from PhysicsServer state.
	if _placement_audit_lod_supported(lod) and _chunk_has_placement_targets(node):
		_queue_placement_audit(coord, node)


func _unload_chunk(coord: Vector2i) -> void:
	if not _chunks.has(coord):
		return
	var entry: Dictionary = _chunks[coord]
	# Zugehörige Innenräume freigeben.
	for key in _interiors.keys():
		if (key as String).begins_with("%d_%d_" % [coord.x, coord.y]):
			_interiors[key].queue_free()
			_interiors.erase(key)
	for i in range(_placement_audit_queue.size() - 1, -1, -1):
		if _placement_audit_queue[i]["node"] == entry["node"]:
			_placement_audit_queue.remove_at(i)
	entry["node"].queue_free()
	_chunks.erase(coord)
	_lod2_dirty = true


static func _placement_audit_lod_supported(lod: int) -> bool:
	# LOD0 contains all marked props and vegetation; LOD1 retains the reduced
	# tree MultiMesh and still has terrain collision, so it can be audited too.
	return lod == 0 or lod == 1


func _chunk_has_placement_targets(root: Node) -> bool:
	for body in root.find_children("*", "StaticBody3D", true, false):
		if body.has_meta("placement_requires_jolt") and bool(body.get_meta("placement_requires_jolt")):
			return true
	for node in root.find_children("*", "MultiMeshInstance3D", true, false):
		if node.has_meta("placement_kind"):
			return true
	return false


func _queue_placement_audit(coord: Vector2i, chunk_root: Node3D) -> void:
	_placement_audit_queue.append({"coord": coord, "node": chunk_root})
	if _placement_audit_running:
		return
	_placement_audit_running = true
	call_deferred("_drain_placement_audit_queue")


func _drain_placement_audit_queue() -> void:
	while not _placement_audit_queue.is_empty():
		var item: Dictionary = _placement_audit_queue.pop_front()
		var coord: Vector2i = item["coord"]
		var chunk_root: Node3D = item["node"]
		# A chunk's CollisionShape3D nodes do not enter Jolt's query space at
		# add_child time. Wait two complete physics syncs before auditing it.
		await get_tree().physics_frame
		await get_tree().physics_frame
		if not is_instance_valid(chunk_root) or not chunk_root.is_inside_tree():
			continue
		if (
			not _chunks.has(coord)
			or _chunks[coord]["node"] != chunk_root
			or not _placement_audit_lod_supported(int(_chunks[coord]["lod"]))
		):
			continue
		var chunk_data: WorldChunk = _chunks[coord]["data"]
		await _audit_chunk_placements(chunk_root, chunk_data)
	_placement_audit_running = false


func _audit_chunk_placements(chunk_root: Node3D, data: WorldChunk) -> void:
	var world := get_world_3d()
	if world == null:
		push_error("[PLACEMENT] World3D fehlt; Chunk %s bleibt ungeprüft" % str(data.coord))
		return
	var space := world.direct_space_state
	var feature_nodes := chunk_root.find_children("*", "StaticBody3D", true, false)
	for node in feature_nodes:
		var feature := node as StaticBody3D
		if feature.has_meta("placement_requires_jolt") and bool(feature.get_meta("placement_requires_jolt")):
			_audit_world_feature(feature, data.coord, data.has_road, space)

	var audited_instances := 0
	var rejected_instances := 0
	var frame_budget := 0
	var multimesh_nodes := chunk_root.find_children("*", "MultiMeshInstance3D", true, false)
	for node in multimesh_nodes:
		var instance := node as MultiMeshInstance3D
		if not instance.has_meta("placement_kind") or instance.multimesh == null or instance.multimesh.mesh == null:
			continue
		var multimesh := instance.multimesh
		var valid_transforms: Array[Transform3D] = []
		var original_count := multimesh.instance_count
		for i in original_count:
			if not is_instance_valid(instance) or not instance.is_inside_tree():
				return
			var local_transform := multimesh.get_instance_transform(i)
			var query_space := get_world_3d().direct_space_state
			var resolved := _resolve_vegetation_transform(instance, local_transform, query_space)
			audited_instances += 1
			if bool(resolved.get("ok", false)):
				valid_transforms.append(resolved["transform"] as Transform3D)
			else:
				rejected_instances += 1
			frame_budget += 1
			if frame_budget >= PLACEMENT_INSTANCES_PER_FRAME and i + 1 < original_count:
				frame_budget = 0
				await get_tree().physics_frame
		# Compact accepted instances in place; avoid per-prop nodes and keep the
		# deterministic source chunk data unchanged.
		multimesh.instance_count = valid_transforms.size()
		for i in valid_transforms.size():
			multimesh.set_instance_transform(i, valid_transforms[i])
		if valid_transforms.is_empty():
			instance.visible = false
	if audited_instances > 0:
		print("[PLACEMENT] Chunk %s vegetation instances: %d checked, %d rejected by Jolt" % [
			str(data.coord), audited_instances, rejected_instances])


func _resolve_vegetation_transform(
	instance: MultiMeshInstance3D,
	local_transform: Transform3D,
	space: PhysicsDirectSpaceState3D
) -> Dictionary:
	if instance.multimesh == null or instance.multimesh.mesh == null:
		return {"ok": false, "reason": "missing_multimesh"}
	var world_transform := instance.global_transform * local_transform
	var scale := world_transform.basis.get_scale().abs()
	var radius_base := float(instance.get_meta("placement_footprint_radius", 0.25))
	var radius := maxf(0.08, radius_base * maxf(scale.x, scale.z))
	var max_slope := float(instance.get_meta("placement_max_slope_deg", 30.0))
	var natural := bool(instance.get_meta("placement_natural", true))
	var mesh_height := maxf(instance.multimesh.mesh.get_aabb().size.y, 0.2)
	var clearance_height := clampf(mesh_height * maxf(scale.y, 0.01), 0.3, 3.0)
	var yaw := world_transform.basis.get_euler().y
	var result := PhysicsValidator.validate_prop_placement(
		space,
		world_transform.origin,
		yaw,
		Vector2(radius, radius),
		Vector3(radius * 2.0, clearance_height, radius * 2.0),
		PLACEMENT_GROUND_MASK,
		PLACEMENT_OBSTACLE_MASK,
		max_slope,
		0.05,
		natural
	)
	if not bool(result.get("ok", false)):
		return result
	var placement_basis: Basis = result["basis"]
	var instance_scale := world_transform.basis.get_scale().abs()
	world_transform.basis = placement_basis.scaled(instance_scale)
	world_transform.origin.y = float(result["ground_y"])
	return {
		"ok": true,
		"transform": instance.global_transform.affine_inverse() * world_transform,
		"ground_y": float(result["ground_y"]),
	}


func _audit_world_feature(
	feature: StaticBody3D,
	coord: Vector2i,
	has_road: bool,
	space: PhysicsDirectSpaceState3D
) -> bool:
	var kind := int(feature.get_meta("world_feature_type", -1))
	var spec := WorldFeatureFactory.placement_spec(kind)
	if spec.is_empty():
		feature.collision_layer = 0
		feature.queue_free()
		return false
	var yaw := feature.global_rotation.y
	var natural := bool(spec["natural"])
	if not natural and has_road:
		var along_z := coord.x % 4 == 0 and coord.y % 4 != 0
		yaw = 0.0 if along_z else PI * 0.5
	var exclude: Array[RID] = [feature.get_rid()]
	var result := PhysicsValidator.validate_prop_placement(
		space,
		feature.global_position,
		yaw,
		spec["footprint_half"],
		spec["clearance_size"],
		PLACEMENT_GROUND_MASK,
		PLACEMENT_OBSTACLE_MASK,
		float(spec["max_slope_deg"]),
		0.05,
		natural,
		exclude
	)
	if not bool(result.get("ok", false)):
		print("[PLACEMENT] Rejected %s in chunk %s: %s" % [feature.name, str(coord), str(result.get("reason", "unknown"))])
		feature.collision_layer = 0
		feature.queue_free()
		return false
	var placement_basis: Basis = result["basis"]
	var feature_scale := feature.global_basis.get_scale().abs()
	feature.global_transform = Transform3D(
		placement_basis.scaled(feature_scale),
		Vector3(feature.global_position.x, float(result["ground_y"]), feature.global_position.z)
	)
	feature.set_meta("placement_audited", true)
	return true


func _collect_doors(data: WorldChunk, lod: int) -> Array:
	var doors: Array = []
	if lod != 0:
		return doors
	for i in data.building_count():
		var b := i * 8
		var pos := Vector3(data.buildings[b], 0, data.buildings[b + 1])
		var d: float = data.buildings[b + 4]
		var rot: float = data.buildings[b + 5]
		var door_local := Vector3(0, 0, -d * 0.5)
		var door_world := pos + Basis(Vector3.UP, rot) * door_local
		doors.append({"key": "%d_%d_%d" % [data.coord.x, data.coord.y, i], "pos": door_world, "center": pos, "rot": rot, "size": Vector3(data.buildings[b + 2], data.buildings[b + 3], d)})
	return doors


# ------------------------------------------------------------
# Chunk-Bau pro LOD
# ------------------------------------------------------------

## Budget-Schalter für Straßenschilder (perf_probe / schwache Hardware).
static var street_signs_enabled: bool = true


func _build_chunk(data: WorldChunk, lod: int) -> Node3D:
	var root := Node3D.new()
	root.name = "chunk_%d_%d" % [data.coord.x, data.coord.y]
	var origin := data.world_origin()
	# Nah-Boden + Wasser + Straße (fern: globaler Boden reicht).
	if lod <= 1:
		_add_ground_quad(root, origin, data)
		# Phase 13: BODEN-KOLLISION. Bis dahin hatte die offene Welt
		# überhaupt keine — der Spieler fiel außerhalb des Safehouse
		# durch die Welt (headless bewiesen: y = -17 nach 150 Frames).
		# Eine Box pro Chunk; bei Gewässern liegt die Oberkante auf
		# der Sohle, damit Schwimmen/Tauchen echten Grund haben.
		_add_ground_collision(root, origin, data)
		if data.has_water:
			_add_water(root, origin, lod)
		if data.has_road:
			_add_road(root, origin, data)
	match lod:
		0:
			_build_buildings_lod0(root, data)
			_add_trees(root, data, 1.0)
			_add_props(root, data)
			# Phase 12: Straßenmöblierung + Straßennamen (nur LOD0).
			_add_street_furniture(root, data)
			_add_street_sign(root, data)
		1:
			_build_buildings_merged(root, data, true)
			_add_trees(root, data, 0.5)
		2:
			# Phase 67: LOD2-Gebäudesilhouetten kommen aus dem Welt-MultiMesh
			# (_rebuild_lod2_mm) — kein eigenes Mesh pro Chunk mehr.
			pass
	_add_landmarks(root, data, lod)
	return root


## Phase 7: Feste Berliner Wahrzeichen aus der BerlinMap. LOD0 = volles
## Code-Modell + Kollision, LOD1/2 = Silhouette (1 Draw Call, sichtbar
## auch aus der Ferne — die Skyline bleibt erkennbar Berlin).
func _add_landmarks(root: Node3D, data: WorldChunk, lod: int) -> void:
	var lms := BerlinMap.landmarks_in_chunk(data.coord)
	if lms.is_empty():
		return
	for lm in lms:
		var pos := Vector3(lm[0], 0.0, lm[1])
		if lod == 0:
			var node := BerlinLandmarks.build(lm[2])
			node.position = pos
			node.rotation.y = lm[3]
			root.add_child(node)
			# Phase 42: Potsdamer Platz bekommt ECHTE Quaternius-Tower
			# (CC0, ~20 MB self-contained GLBs) als Gruppe um das
			# prozedurale Wahrzeichen herum (nur LOD0).
			if int(lm[2]) == BerlinMap.LM.POTSDAMER_PLATZ:
				var cluster := DowntownCluster.build()
				if cluster != null:
					cluster.position = pos
					root.add_child(cluster)
		else:
			var mi := MeshInstance3D.new()
			mi.mesh = BerlinLandmarks.build_silhouette(lm[2])
			mi.material_override = MatLib.get_mat("facade_platte")
			mi.position = pos
			mi.rotation.y = lm[3]
			# Phase 20: Silhouette maßstabskonsistent zur LOD0-Höhe.
			mi.scale.y = ScaleLib.landmark_scale_ratio(int(lm[2]))
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(mi)


func _add_ground_quad(root: Node3D, origin: Vector3, data: WorldChunk) -> void:
	var mat := "asphalt"
	match data.zone:
		WorldChunk.Zone.FOREST, WorldChunk.Zone.PARK, WorldChunk.Zone.LAKE: mat = "grass"
		WorldChunk.Zone.WATER: mat = "grass"
	# Phase 13: Gewässer-Chunks zeigen die Sohle, nicht eine Wiese
	# direkt unter der Oberfläche.
	var ground_y := 0.0
	if data.has_water:
		ground_y = WaterLib.bed_y(Vector2(origin.x, origin.z))
		mat = "riverbed"
	# Phase 20: Terrain-Zonen (Wald/Park) bekommen eine Heightmap, wenn
	# dort echte Hügel liegen; sonst bleibt es die billige flache Plane.
	if not data.has_water and TerrainLib.is_terrain_zone(data.zone):
		var grid := TerrainLib.build_grid(origin, data.zone, TerrainLib.neighbors_for(data.coord))
		if bool(grid["varied"]):
			var mi := MeshInstance3D.new()
			mi.mesh = _build_heightmap_mesh(grid, origin)
			mi.material_override = MatLib.get_mat(mat)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(mi)
			return
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(WorldChunk.CHUNK_SIZE, WorldChunk.CHUNK_SIZE)
	mi.mesh = pm
	mi.material_override = MatLib.get_mat(mat)
	mi.position = origin + Vector3(0, ground_y, 0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)


## Phase 20: Heightmap-Mesh aus dem Terrain-Raster (SurfaceTool, kein Compute).
func _build_heightmap_mesh(grid: Dictionary, origin: Vector3) -> Mesh:
	var data: PackedFloat32Array = grid["data"]
	var n := TerrainLib.GRID
	var half := WorldChunk.CHUNK_SIZE * 0.5
	var step := WorldChunk.CHUNK_SIZE / float(n - 1)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for iz in n - 1:
		for ix in n - 1:
			var x0 := -half + ix * step
			var x1 := x0 + step
			var z0 := -half + iz * step
			var z1 := z0 + step
			var h00 := data[iz * n + ix]
			var h10 := data[iz * n + ix + 1]
			var h01 := data[(iz + 1) * n + ix]
			var h11 := data[(iz + 1) * n + ix + 1]
			var a := Vector3(x0, h00, z0)
			var b := Vector3(x1, h10, z0)
			var c := Vector3(x0, h01, z1)
			var d := Vector3(x1, h11, z1)
			# Zwei Dreiecke pro Zelle (CW-Winding wie BoxMesh, Normalen nach oben).
			st.add_vertex(a); st.add_vertex(c); st.add_vertex(b)
			st.add_vertex(b); st.add_vertex(c); st.add_vertex(d)
	st.generate_normals()
	var mesh := st.commit()
	return mesh


func _add_water(root: Node3D, origin: Vector3, lod: int = 0) -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(WorldChunk.CHUNK_SIZE, WorldChunk.CHUNK_SIZE)
	# Wellenlänge 8 m braucht mehrere Vertices: LOD0 = 2 m Raster,
	# LOD1 = 8 m (fern sieht man die Kräuselung nicht).
	var subdiv := 32 if lod == 0 else 8
	pm.subdivide_width = subdiv
	pm.subdivide_depth = subdiv
	mi.mesh = pm
	mi.material_override = MatLib.get_water_material()
	mi.position = origin + Vector3(0, WaterLib.LEVEL, 0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)


## Phase 38: Chunk-Zone -> Sound-Oberfläche (HL2 $surfaceprop).
static func _surface_for_zone(zone: WorldChunk.Zone) -> String:
	match zone:
		WorldChunk.Zone.FOREST, WorldChunk.Zone.PARK, WorldChunk.Zone.LAKE, WorldChunk.Zone.WATER:
			return "grass"
		_:
			return "hard"


## Phase 13: Eine Box pro Chunk als begehbarer Boden. Oberkante liegt
## auf 0 (Land) bzw. auf der Gewässersohle. Nur LOD 0/1 -> die Zahl der
## Boden-Collider bleibt an die Streaming-Reichweite gekoppelt.
func _add_ground_collision(root: Node3D, origin: Vector3, data: WorldChunk) -> void:
	var top := 0.0
	if data.has_water:
		top = WaterLib.bed_y(Vector2(origin.x, origin.z))
	var body := StaticBody3D.new()
	body.name = "Ground"
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = origin
	body.set_meta("placement_ground", true)
	# Phase 38: HL2-$surfaceprop-Parität — Boden-Zone → Oberflächen-Tag
	# (Fußschritt-Klänge; reine Metadaten, KEINE Physikänderung).
	body.set_meta("sound_surface", _surface_for_zone(data.zone))
	root.add_child(body)
	var col := CollisionShape3D.new()
	# Phase 20: Terrain-Zonen mit Hügeln → HeightMapShape3D (begehbar/fahrbar),
	# sonst die billige 2 m dicke Box (Kern bleibt flach, unverändert).
	if not data.has_water and TerrainLib.is_terrain_zone(data.zone):
		var grid := TerrainLib.build_grid(origin, data.zone, TerrainLib.neighbors_for(data.coord))
		if bool(grid["varied"]):
			var hs := HeightMapShape3D.new()
			hs.map_width = TerrainLib.GRID
			hs.map_depth = TerrainLib.GRID
			hs.map_data = grid["data"]
			col.shape = hs
			var cell := WorldChunk.CHUNK_SIZE / float(TerrainLib.GRID - 1)
			col.scale = Vector3(cell, 1.0, cell)
			col.position = Vector3.ZERO
			body.add_child(col)
			return
	var bs := BoxShape3D.new()
	# 2 m dick: schnell fallende Objekte tunneln nicht durch.
	bs.size = Vector3(WorldChunk.CHUNK_SIZE, 2.0, WorldChunk.CHUNK_SIZE)
	col.shape = bs
	col.position = Vector3(0, top - 1.0, 0)
	body.add_child(col)   # DIREKT am Body (Phase-12-Lehre!)


func _add_road(root: Node3D, origin: Vector3, data: WorldChunk) -> void:
	# Phase 10: Straßenrichtung aus dem Raster (x%4=0 -> Nord-Süd, sonst Ost-West).
	var along_z := data.coord.x % 4 == 0 and data.coord.y % 4 != 0
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(8.0, 0.04, WorldChunk.CHUNK_SIZE) if along_z else Vector3(WorldChunk.CHUNK_SIZE, 0.04, 8.0)
	mi.mesh = bm
	mi.material_override = MatLib.get_mat("asphalt")
	mi.position = origin + Vector3(0, 0.03, 0)
	mi.set_meta("validation_category", "road_segment")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	# Phase 48 (HL2-Stadtboden): BERLINER GEHWEG — je zwei 4-m-
	# Betonsteinpflaster-Streifen (ambientCG PavingStones001, CC0) neben
	# der Fahrbahn. y=0.012 (über Grund 0, unter der Straße 0.03), kein
	# Schattenwurf. Phase 67 (Draw-Calls): beide Streifen in EIN Merge-Mesh
	# (gleiches Material) -> 1 Draw Call statt 2 pro Straßen-Chunk.
	var walk_st := SurfaceTool.new()
	walk_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var walk_plane := PlaneMesh.new()
	walk_plane.size = Vector2(4.0, WorldChunk.CHUNK_SIZE)
	for side in [-1.0, 1.0]:
		if along_z:
			walk_st.append_from(walk_plane, 0, Transform3D(Basis(), origin + Vector3((4.3 + 2.0) * side, 0.012, 0)))
		else:
			var walk_basis := Basis(Vector3.UP, PI * 0.5)
			walk_st.append_from(walk_plane, 0, Transform3D(walk_basis, origin + Vector3(0, 0.012, (4.3 + 2.0) * side)))
	var walk_mi := MeshInstance3D.new()
	walk_mi.mesh = walk_st.commit()
	walk_mi.material_override = MatLib.get_mat("paving")
	walk_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(walk_mi)
	# Mittelstrich (weiße Dashes, 1 Merge-Mesh) + 2 Laternen (Mast + Glow-Kopf).
	var dash_st := SurfaceTool.new()
	dash_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pole_st := SurfaceTool.new()
	pole_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var head_st := SurfaceTool.new()
	head_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pole := CylinderMesh.new()
	pole.top_radius = 0.1
	pole.bottom_radius = 0.14
	pole.height = 5.0
	pole.radial_segments = 6
	for i in 6:
		var t := -28.0 + float(i) * 11.0
		var dp := origin + (Vector3(0, 0.06, t) if along_z else Vector3(t, 0.06, 0))
		var ds := Vector3(0.3, 0.02, 3.0) if along_z else Vector3(3.0, 0.02, 0.3)
		_append_box(dash_st, Transform3D(Basis(), dp), ds)
	for s in [-1.0, 1.0]:
		var off := Vector3(5.5 * s, 0, -18.0) if along_z else Vector3(-18.0, 0, 5.5 * s)
		var base := origin + off
		pole_st.append_from(pole, 0, Transform3D(Basis(), base + Vector3(0, 2.5, 0)))
		_append_box(head_st, Transform3D(Basis(), base + Vector3(0, 5.1, 0)), Vector3(0.7, 0.2, 0.4))
	# Phase 31: Straßen-Detail — Bordsteine, Spurkanten, Zebrastreifen, Props.
	var curb_st := SurfaceTool.new()
	curb_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := WorldChunk.CHUNK_SIZE * 0.5
	for s in [-1.0, 1.0]:
		# Bordstein (erhöhter Gehweg-Rand) + weiße Spurkante innen.
		var curb_pos := origin + (Vector3(4.3 * s, RoadDetailLib.CURB_H * 0.5, 0) if along_z else Vector3(0, RoadDetailLib.CURB_H * 0.5, 4.3 * s))
		var curb_size := Vector3(RoadDetailLib.CURB_W, RoadDetailLib.CURB_H, WorldChunk.CHUNK_SIZE) if along_z else Vector3(WorldChunk.CHUNK_SIZE, RoadDetailLib.CURB_H, RoadDetailLib.CURB_W)
		_append_box(curb_st, Transform3D(Basis(), curb_pos), curb_size)
		var edge_pos := origin + (Vector3(3.8 * s, 0.06, 0) if along_z else Vector3(0, 0.06, 3.8 * s))
		var edge_size := Vector3(0.15, 0.02, WorldChunk.CHUNK_SIZE) if along_z else Vector3(WorldChunk.CHUNK_SIZE, 0.02, 0.15)
		_append_box(dash_st, Transform3D(Basis(), edge_pos), edge_size)
	# Zebrastreifen an Kreuzungen (Füßgänger-Querung).
	if RoadDetailLib.is_intersection(data.coord):
		for i in RoadDetailLib.CROSSWALK_N:
			var o := RoadDetailLib.stripe_offset(i)
			var zp := origin + (Vector3(o, 0.07, -half + 4.0) if along_z else Vector3(-half + 4.0, 0.07, o))
			var zs := Vector3(RoadDetailLib.STRIPE_W, 0.02, 4.0) if along_z else Vector3(4.0, 0.02, RoadDetailLib.STRIPE_W)
			_append_box(dash_st, Transform3D(Basis(), zp), zs)
	# Street-Props am Gehweg-Rand (Hydrant/Bank/Mülleimer/Fahrradständer).
	var prng := RandomNumberGenerator.new()
	prng.seed = hash(data.coord)
	for s in [-1.0, 1.0]:
		var kind := RoadDetailLib.pick_prop(prng)
		var pz := prng.randf_range(-half * 0.6, half * 0.6)
		var pp := origin + (Vector3(5.3 * s, 0, pz) if along_z else Vector3(pz, 0, 5.3 * s))
		_append_prop(pole_st, kind, pp)
	var curb_mi := MeshInstance3D.new()
	curb_mi.mesh = curb_st.commit()
	curb_mi.material_override = MatLib.get_mat("concrete")
	curb_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(curb_mi)
	var dash_mi := MeshInstance3D.new()
	dash_mi.mesh = dash_st.commit()
	dash_mi.material_override = MatLib.get_mat("poi_white")
	dash_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(dash_mi)
	var pole_mi := MeshInstance3D.new()
	pole_mi.mesh = pole_st.commit()
	pole_mi.material_override = MatLib.get_mat("metal")
	root.add_child(pole_mi)
	var head_mi := MeshInstance3D.new()
	head_mi.mesh = head_st.commit()
	head_mi.material_override = MatLib.get_mat("lamp")
	head_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(head_mi)


## LOD0: Gebäude als begehbare Hülle (Wände + Dach, Türöffnung) + Collider.
func _build_buildings_lod0(root: Node3D, data: WorldChunk) -> void:
	for i in data.building_count():
		var b := i * 8
		var pos := Vector3(data.buildings[b], 0, data.buildings[b + 1])
		var size := Vector3(data.buildings[b + 2], data.buildings[b + 3], data.buildings[b + 4])
		var rot: float = data.buildings[b + 5]
		var module := int(data.buildings[b + 6])
		# Phase 12: LOD0-Gebäude sind zerstörbar (Kiez-Mod). Unbeschädigt
		# kostet das exakt so viel wie vorher: Lazy Fracture unterteilt
		# erst beim ersten Treffer in Zellen.
		var body := Destructible.new()
		# Validierungs-Profil (AssetValidator): klein vs. groß nach Grundfläche.
		body.set_meta("validation_category", "building_small" if maxf(size.x, size.z) <= 16.0 else "building_large")
		body.position = pos
		body.rotation.y = rot
		var sid := "b_%d_%d_%d" % [data.coord.x, data.coord.y, i]
		body.setup_shell(size, _facade_mat(module), sid, DOOR_W, DOOR_H)
		# Phase 12: Berliner Fassaden-Detail (Dachform, Gesims, Balkone,
		# Schaufenster, Schornstein). Details hängen an Zellen-Ankern und
		# verschwinden mit der Wand, die sie trägt.
		var seed_value := hash(Vector3i(data.coord.x, data.coord.y, i))
		for det in BerlinFacade.build_details(size, module, seed_value):
			body.add_decoration(det["mesh"], det["mat"], det["anchor"])
		root.add_child(body)
		# Gespeicherte Zerstörung wiederherstellen (Berlin bleibt kaputt).
		if has_node("/root/Destruction"):
			get_node("/root/Destruction").restore_state(body)


## LOD1: ALLE Gebäude in EIN Mesh mergen (1 Draw Call), mit Kollision. LOD2: Welt-MultiMesh (Phase 67).
func _build_buildings_merged(root: Node3D, data: WorldChunk, with_collision: bool) -> void:
	if data.building_count() == 0:
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var body: StaticBody3D = null
	if with_collision:
		body = StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
	for i in data.building_count():
		var b := i * 8
		var pos := Vector3(data.buildings[b], 0, data.buildings[b + 1])
		var size := Vector3(data.buildings[b + 2], data.buildings[b + 3], data.buildings[b + 4])
		var rot: float = data.buildings[b + 5]
		var xf := Transform3D(Basis(Vector3.UP, rot), pos + Vector3(0, size.y * 0.5, 0))
		_append_box(st, xf, size)
		if with_collision:
			var col := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			bs.size = size
			col.shape = bs
			col.position = pos + Vector3(0, size.y * 0.5, 0)
			col.rotation.y = rot
			body.add_child(col)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = MatLib.get_mat("facade_platte")
	root.add_child(mi)
	if with_collision:
		root.add_child(body)


func _add_trees(root: Node3D, data: WorldChunk, fraction: float) -> void:
	var count := int(data.tree_count() * fraction)
	if count == 0:
		return
	# Phase 20: gemischte Vegetation. Bäume (Kiefer/Laubbaum) aus den
	# Chunk-Daten, dazu Büsche + Gras (nur LOD0) als eigene MultiMeshes.
	var is_park := data.zone == WorldChunk.Zone.PARK
	var tree_species := VegetationLib.Species.LEAF_TREE if is_park else VegetationLib.Species.PINE
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = count
	mm.mesh = VegetationLib.get_mesh(tree_species)
	for i in count:
		var p := data.trees[i]
		var s := 0.8 + float((i * 37) % 10) / 10.0 * 0.7
		var xf := Transform3D(Basis(Vector3.UP, float(i) * 0.7).scaled(Vector3(s, s, s)), p)
		mm.set_instance_transform(i, xf)
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = VegetationLib.get_material(tree_species)
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mmi.set_meta("validation_category", "prop_tree")
	mmi.set_meta("placement_kind", "tree")
	mmi.set_meta("placement_footprint_radius", 0.32)
	mmi.set_meta("placement_max_slope_deg", 28.0)
	mmi.set_meta("placement_natural", true)
	root.add_child(mmi)
	# Büsche + Gras (deterministisch aus Chunk-Seed, auf Terrain-Höhe).
	if data.zone == WorldChunk.Zone.PARK or data.zone == WorldChunk.Zone.FOREST:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(Vector3i(data.coord.x, data.coord.y, data.seed))
		var origin := data.world_origin()
		var half := WorldChunk.CHUNK_SIZE * 0.5
		var neighbors := TerrainLib.neighbors_for(data.coord)
		var n_bush := int(count * 0.4)
		_add_scatter(root, VegetationLib.Species.BUSH, n_bush, origin, half, data, neighbors, rng)
		if fraction >= 1.0 and is_park:
			var n_grass := int(count * 0.8)
			_add_scatter(root, VegetationLib.Species.GRASS, n_grass, origin, half, data, neighbors, rng)


## Phase 20: Eine MultiMesh-Streuung (Busch/Gras) auf der Terrain-Höhe.
func _add_scatter(root: Node3D, species: int, n: int, origin: Vector3, half: float, data: WorldChunk, neighbors: Array, rng: RandomNumberGenerator) -> void:
	if n <= 0:
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = n
	mm.mesh = VegetationLib.get_mesh(species)
	for i in n:
		var px := origin.x + rng.randf_range(-half + 2, half - 2)
		var pz := origin.z + rng.randf_range(-half + 2, half - 2)
		var local := Vector3(px - origin.x, 0.0, pz - origin.z)
		var py := TerrainLib.height(local, origin, data.zone, neighbors)
		var s := 0.7 + rng.randf() * 0.6
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s)), Vector3(px, py, pz)))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = VegetationLib.get_material(species)
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.set_meta("placement_kind", "grass" if species == VegetationLib.Species.GRASS else "bush")
	mmi.set_meta("placement_footprint_radius", 0.08 if species == VegetationLib.Species.GRASS else 0.2)
	mmi.set_meta("placement_max_slope_deg", 38.0 if species == VegetationLib.Species.GRASS else 32.0)
	mmi.set_meta("placement_natural", true)
	root.add_child(mmi)


func _add_props(root: Node3D, data: WorldChunk) -> void:
	for i in data.prop_count():
		var b := i * 4
		var typ := int(data.props[b])
		var pos := Vector3(data.props[b + 1], data.props[b + 2], data.props[b + 3])
		match typ:
			0: PropFactory.spawn_barrel(root, pos)
			1: PropFactory.spawn_crate(root, pos)
			2: PropFactory.spawn_tire(root, pos)
			3, 4, 5:
				var feature := WorldFeatureFactory.build(typ, hash(Vector3i(data.coord.x, data.coord.y, i + 900)))
				if feature != null:
					feature.position = pos
					feature.rotation.y = float(hash(Vector3i(data.coord.x, data.coord.y, i + 1700)) % 6283) / 1000.0
					root.add_child(feature)


## Phase 12: Berliner Straßenmöbel (OSM2World-Taxonomie, prozedural).
## Nur in Straßen-/Industrie-Chunks und nur bei LOD0 -> hartes Budget.
func _add_street_furniture(root: Node3D, data: WorldChunk) -> void:
	if not BerlinProps.enabled:
		return
	if not data.has_road and data.zone != WorldChunk.Zone.INDUSTRIAL:
		return
	var origin := data.world_origin()
	var types := BerlinDetail.props_for(hash(Vector3i(data.coord.x, data.coord.y, 77)))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(data.coord.x, data.coord.y, 99))
	for i in types.size():
		var t := int(types[i])
		# Am Fahrbahnrand platzieren (nicht mitten auf der Straße).
		var side := -1.0 if i % 2 == 0 else 1.0
		var along := -20.0 + float(i) * 9.0
		var pos := origin + Vector3(side * 6.5, 0.0, along)
		if BerlinPOI.blocks(Vector2(pos.x, pos.z), 2.0):
			continue
		var id := "p_%d_%d_%d" % [data.coord.x, data.coord.y, i]
		var prop := BerlinProps.build(t, id)
		prop.position = pos
		prop.rotation.y = rng.randf_range(0.0, TAU) if t == BerlinDetail.Prop.BENCH else 0.0
		root.add_child(prop)
		if has_node("/root/Destruction"):
			get_node("/root/Destruction").restore_state(prop)


## Phase 12: Straßennamen-Schild (Label3D — Engine rendert Text,
## kein Font-Asset). Nur wenn eine benannte Hauptstraße hier liegt.
func _add_street_sign(root: Node3D, data: WorldChunk) -> void:
	if not street_signs_enabled:
		return
	var origin := data.world_origin()
	var info := BerlinDetail.nearest_street(Vector2(origin.x, origin.z))
	if info.is_empty() or float(info["dist"]) > 40.0:
		return
	var sign := Label3D.new()
	sign.name = "StreetSign"
	sign.font = load("res://assets/fonts/Rubik-Bold.ttf")   # Frontend-Text (OFL) — sonst Engine-Font
	sign.text = str(info["name"])
	sign.font_size = 34
	sign.pixel_size = 0.010
	sign.modulate = Color(0.95, 0.95, 0.92)
	sign.outline_modulate = Color(0, 0, 0)
	sign.outline_size = 7
	sign.position = origin + Vector3(5.0, 2.6, -5.0)
	sign.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	sign.rotation.y = PI
	root.add_child(sign)
	var post := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.1, 2.6, 0.1)
	post.mesh = bm
	post.material_override = MatLib.get_mat("metal")
	post.position = origin + Vector3(5.0, 1.3, -5.0)
	root.add_child(post)


func _facade_mat(module: int) -> String:
	match module:
		0: return "facade_alt"
		1: return "facade_platte"
	return "metal"


func _add_col(body: StaticBody3D, pos: Vector3, size: Vector3) -> void:
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	col.shape = bs
	col.position = pos
	body.add_child(col)


## Gebäude-Hülle: 4 Wände (Türöffnung vorne -Z) + Dach, CW-Winding.
func _shell(wall_st: SurfaceTool, roof_st: SurfaceTool, size: Vector3, _module: int) -> void:
	var w := size.x
	var h := size.y
	var d := size.z
	var hc := Vector3(0, h * 0.5, 0)
	_append_box(wall_st, Transform3D(Basis(), hc + Vector3(0, 0, d * 0.5 - WALL_T * 0.5)), Vector3(w, h, WALL_T))
	_append_box(wall_st, Transform3D(Basis(), hc + Vector3(-w * 0.5 + WALL_T * 0.5, 0, 0)), Vector3(WALL_T, h, d))
	_append_box(wall_st, Transform3D(Basis(), hc + Vector3(w * 0.5 - WALL_T * 0.5, 0, 0)), Vector3(WALL_T, h, d))
	var seg := (w - DOOR_W) * 0.5
	_append_box(wall_st, Transform3D(Basis(), hc + Vector3(-(DOOR_W + seg) * 0.5, 0, -d * 0.5 + WALL_T * 0.5)), Vector3(seg, h, WALL_T))
	_append_box(wall_st, Transform3D(Basis(), hc + Vector3((DOOR_W + seg) * 0.5, 0, -d * 0.5 + WALL_T * 0.5)), Vector3(seg, h, WALL_T))
	_append_box(wall_st, Transform3D(Basis(), Vector3(0, DOOR_H + (h - DOOR_H) * 0.5, -d * 0.5 + WALL_T * 0.5)), Vector3(DOOR_W, h - DOOR_H, WALL_T))
	_append_box(roof_st, Transform3D(Basis(), Vector3(0, h - WALL_T * 0.5, 0)), Vector3(w, WALL_T, d))


# ------------------------------------------------------------
# Phase 67: LOD2-Gebäudesilhouetten als EIN Welt-MultiMesh
# ------------------------------------------------------------
func _build_lod2_mm() -> void:
	if _lod2_mm != null:
		return
	var box := BoxMesh.new()
	box.size = Vector3(1.0, 1.0, 1.0)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = false
	mm.mesh = box
	mm.instance_count = 0
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "LOD2Silhouettes"
	mmi.multimesh = mm
	mmi.material_override = MatLib.get_mat("facade_platte")
	# Jenseits der Schattenreichweite (120 m) -> Schatten werfen sinnlos.
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	_lod2_mm = mmi


func _rebuild_lod2_mm() -> void:
	_lod2_dirty = false
	if _lod2_mm == null:
		return
	var transforms: Array[Transform3D] = []
	for coord in _chunks:
		var entry: Dictionary = _chunks[coord]
		if int(entry["lod"]) != 2:
			continue
		var data: WorldChunk = entry["data"]
		for i in data.building_count():
			if transforms.size() >= LOD2_MM_CAP:
				break
			var b := i * 8
			var pos := Vector3(data.buildings[b], 0, data.buildings[b + 1])
			var size := Vector3(data.buildings[b + 2], data.buildings[b + 3], data.buildings[b + 4])
			var rot: float = data.buildings[b + 5]
			var xform := Transform3D(Basis(Vector3.UP, rot).scaled(size), pos + Vector3(0, size.y * 0.5, 0))
			transforms.append(xform)
	var mm: MultiMesh = _lod2_mm.multimesh
	mm.instance_count = 0
	if transforms.is_empty():
		return
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])


# ------------------------------------------------------------
# On-Demand-Innenräume (Tür-Nähe, Pool max 6)
# ------------------------------------------------------------

func _update_interiors() -> void:
	var ppos := _player.global_position
	# Freigeben, wenn Spieler weit weg.
	for key in _interiors.keys():
		var node: Node3D = _interiors[key]
		if not is_instance_valid(node) or node.global_position.distance_to(ppos) > INTERIOR_EXIT:
			if is_instance_valid(node):
				node.queue_free()
			_interiors.erase(key)
	# Spawnen bei Tür-Nähe (nur LOD0, Pool-Limit).
	for coord in _chunks:
		var entry: Dictionary = _chunks[coord]
		if entry["lod"] != 0:
			continue
		for door in entry["doors"]:
			var key: String = door["key"]
			if _interiors.has(key):
				continue
			if _interiors.size() >= MAX_INTERIORS:
				return
			if door["pos"].distance_to(ppos) < INTERIOR_ENTER:
				_spawn_interior(key, door, int(entry["data"].zone))


func _spawn_interior(key: String, door: Dictionary, zone: int = -1) -> void:
	var room := Node3D.new()
	room.position = door["center"]
	room.rotation.y = door["rot"]
	var size: Vector3 = door["size"]
	# Boden + ein paar Innenraum-Props + schattenlose Lampe (Vertex-Look).
	var floor_mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(size.x - WALL_T * 2, 0.1, size.z - WALL_T * 2)
	floor_mi.mesh = bm
	floor_mi.material_override = MatLib.get_mat("concrete")
	floor_mi.position = Vector3(0, 0.05, 0)
	room.add_child(floor_mi)
	# Phase 74: Deko-Kiste nach vorne rechts — nicht mehr auf der X-Achse der
	# zweiten Loot-Kiste (Rückwand), sonst berühren sie sich in flachen Räumen.
	PropFactory.spawn_crate(room, Vector3(size.x * 0.3, 0.3, -size.z * 0.15))
	PropFactory.spawn_barrel(room, Vector3(-size.x * 0.25, 0.5, -size.z * 0.1))
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.85, 0.6)
	lamp.light_energy = 1.2
	lamp.omni_range = 7.0
	lamp.shadow_enabled = false
	lamp.position = Vector3(0, size.y - 0.5, 0)
	room.add_child(lamp)
	add_child(room)
	_interiors[key] = room
	# Phase 73: Beute im Gebäude — 1–2 Container an der Rückwand, per
	# Tür-Schlüssel stabil gewürfelt (gleiches Haus = gleiche Beute).
	var ls := get_tree().get_first_node_in_group("loot_system")
	if ls != null and ls.has_method("populate"):
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(key)
		var loc := "buero"
		match zone:
			WorldChunk.Zone.ALTBAU: loc = "altbau"
			WorldChunk.Zone.PLATTENBAU: loc = "platte"
			WorldChunk.Zone.INDUSTRIAL: loc = "industrie"
		var kinds: Array[String] = ["cabinet", "locker", "shelf", "crate_small", "toolbox"]
		var spots: Array = [{
			"type": kinds[rng.randi_range(0, kinds.size() - 1)],
			"pos": Vector3(-size.x * 0.25, 0.0, size.z * 0.5 - 0.8), "rot": 0.0,
		}]
		if rng.randf() < 0.5:
			spots.append({
				"type": "crate" if rng.randf() < 0.5 else "barrel",
				"pos": Vector3(size.x * 0.25, 0.0, size.z * 0.5 - 0.9), "rot": rng.randf() * TAU,
			})
		ls.call("populate", spots, room, "b_" + key, loc, 1)


# ------------------------------------------------------------
# Globaler Boden + gecachte Meshes
# ------------------------------------------------------------

func _build_global_ground() -> void:
	# Phase 13: EIN Mesh für die Ferne (1 Draw Call), aber mit
	# abgesenkten Wasser-Zellen — sonst läge eine grüne Wiese direkt
	# unter der Wasseroberfläche und Tauchen wäre sinnlos.
	# 32-m-Raster: nah übernehmen die exakten Chunk-Quads (LOD 0/1).
	const SPAN := 2048.0
	const CELLS := 64
	var step := SPAN / float(CELLS)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat := MatLib.get_mat("grass")
	for iz in CELLS:
		for ix in CELLS:
			var x0 := -SPAN * 0.5 + float(ix) * step
			var z0 := -SPAN * 0.5 + float(iz) * step
			var x1 := x0 + step
			var z1 := z0 + step
			var y00 := _far_ground_y(x0, z0)
			var y10 := _far_ground_y(x1, z0)
			var y11 := _far_ground_y(x1, z1)
			var y01 := _far_ground_y(x0, z1)
			var a := Vector3(x0, y00, z0)
			var b := Vector3(x1, y10, z0)
			var c := Vector3(x1, y11, z1)
			var d := Vector3(x0, y01, z1)
			# Normale aus den Höhen, damit Uferböschungen schattiert sind.
			var n := (b - a).cross(d - a).normalized()
			if n.y < 0.0:
				n = -n
			st.set_normal(n)
			for v in [a, c, b, a, d, c]:
				st.set_uv(Vector2(v.x, v.z) * 0.25)
				st.add_vertex(v)
	_ground = MeshInstance3D.new()
	_ground.mesh = st.commit()
	_ground.material_override = mat
	_ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ground)


## Höhe des Fern-Bodens: Land knapp unter 0, Gewässer auf der Sohle.
static func _far_ground_y(x: float, z: float) -> float:
	var p := Vector2(x, z)
	if WaterLib.is_water(p):
		return WaterLib.bed_y(p)
	return -0.08


static func _get_pine_mesh() -> Mesh:
	if _pine_mesh != null:
		return _pine_mesh
	# Kiefer: Kegel (Cylinder mit Spitze) + Stamm, EIN Mesh, 1 Material (pine).
	# Low-Poly-Silhouette; Stamm teilt sich die grüne Farbe (PS2-Stil, billig).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var foliage := CylinderMesh.new()
	foliage.top_radius = 0.02
	foliage.bottom_radius = 1.3
	foliage.height = 4.5
	foliage.radial_segments = 7
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.18
	trunk.bottom_radius = 0.22
	trunk.height = 1.2
	trunk.radial_segments = 6
	st.append_from(foliage, 0, Transform3D(Basis(), Vector3(0, 3.0, 0)))
	st.append_from(trunk, 0, Transform3D(Basis(), Vector3(0, 0.6, 0)))
	_pine_mesh = st.commit()
	return _pine_mesh


## Box append (CW-Winding wie Godot), für Merge-Geometrie.
static func _append_box(st: SurfaceTool, xf: Transform3D, size: Vector3) -> void:
	var h := size * 0.5
	var faces := [
		[Vector3(0, 0, 1), [Vector3(-h.x, -h.y, h.z), Vector3(h.x, -h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z)]],
		[Vector3(0, 0, -1), [Vector3(h.x, -h.y, -h.z), Vector3(-h.x, -h.y, -h.z), Vector3(-h.x, h.y, -h.z), Vector3(h.x, h.y, -h.z)]],
		[Vector3(1, 0, 0), [Vector3(h.x, -h.y, h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(h.x, h.y, h.z)]],
		[Vector3(-1, 0, 0), [Vector3(-h.x, -h.y, -h.z), Vector3(-h.x, -h.y, h.z), Vector3(-h.x, h.y, h.z), Vector3(-h.x, h.y, -h.z)]],
		[Vector3(0, 1, 0), [Vector3(-h.x, h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(h.x, h.y, -h.z), Vector3(-h.x, h.y, -h.z)]],
		[Vector3(0, -1, 0), [Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, -h.y, h.z), Vector3(-h.x, -h.y, h.z)]],
	]
	var tri_order := [0, 2, 1, 0, 3, 2]
	for face in faces:
		var n: Vector3 = face[0]
		var verts: Array = face[1]
		st.set_normal(xf.basis * n)
		# Phase 10: Weltmaß-UVs (1 Textur-Kachel = 4 m) -> Fenster/Noise
		# kacheln größenunabhängig über jede Fassade (kein Stretching).
		var v0: Vector3 = verts[0]
		var u_axis := ((verts[1] as Vector3) - v0).normalized()
		var v_axis := ((verts[3] as Vector3) - v0).normalized()
		for i in 6:
			var vi: int = tri_order[i]
			var lv: Vector3 = verts[vi]
			st.set_uv(Vector2((lv - v0).dot(u_axis), (lv - v0).dot(v_axis)) * 0.25)
			st.add_vertex(xf * lv)


## Phase 31: Street-Prop (Hydrant/Bank/Mülleimer/Fahrradständer/Kübel),
## gemergt in ein Metall-Mesh (1 Draw Call mit den Laternenmasten).
static func _append_prop(st: SurfaceTool, kind: int, pos: Vector3) -> void:
	match kind:
		RoadDetailLib.Prop.HYDRANT:
			_append_box(st, Transform3D(Basis(), pos + Vector3(0, 0.4, 0)), Vector3(0.3, 0.8, 0.3))
			_append_box(st, Transform3D(Basis(), pos + Vector3(0, 0.85, 0)), Vector3(0.4, 0.15, 0.4))
		RoadDetailLib.Prop.BENCH:
			_append_box(st, Transform3D(Basis(), pos + Vector3(0, 0.45, 0)), Vector3(1.8, 0.08, 0.5))
			_append_box(st, Transform3D(Basis(), pos + Vector3(0, 0.75, -0.22)), Vector3(1.8, 0.5, 0.08))
			_append_box(st, Transform3D(Basis(), pos + Vector3(-0.8, 0.22, 0)), Vector3(0.1, 0.44, 0.4))
			_append_box(st, Transform3D(Basis(), pos + Vector3(0.8, 0.22, 0)), Vector3(0.1, 0.44, 0.4))
		RoadDetailLib.Prop.BIN:
			_append_box(st, Transform3D(Basis(), pos + Vector3(0, 0.45, 0)), Vector3(0.5, 0.9, 0.5))
			_append_box(st, Transform3D(Basis(), pos + Vector3(0, 0.92, 0)), Vector3(0.55, 0.08, 0.55))
		RoadDetailLib.Prop.BIKE_RACK:
			_append_box(st, Transform3D(Basis(), pos + Vector3(-0.4, 0.4, 0)), Vector3(0.06, 0.8, 0.06))
			_append_box(st, Transform3D(Basis(), pos + Vector3(0.4, 0.4, 0)), Vector3(0.06, 0.8, 0.06))
			_append_box(st, Transform3D(Basis(), pos + Vector3(0, 0.8, 0)), Vector3(0.86, 0.06, 0.06))
		RoadDetailLib.Prop.PLANTER:
			_append_box(st, Transform3D(Basis(), pos + Vector3(0, 0.3, 0)), Vector3(1.0, 0.6, 1.0))
			_append_box(st, Transform3D(Basis(), pos + Vector3(0, 0.65, 0)), Vector3(0.8, 0.2, 0.8))


# ------------------------------------------------------------
# Test-/Status-Getter
# ------------------------------------------------------------

func get_active_count() -> int:
	return _chunks.size()


func get_chunk_lod(coord: Vector2i) -> int:
	if _chunks.has(coord):
		return _chunks[coord]["lod"]
	return 3


func get_interior_count() -> int:
	return _interiors.size()


func force_update() -> void:
	_update_streaming()
	_update_interiors()
