class_name DowntownCluster
extends RefCounted
## ============================================================
## DowntownCluster — Potsdamer-Platz-Hochhausgruppe (Phase 42)
## ------------------------------------------------------------
## Drei echte Quaternius-CC0-Tower (q-downtown-*, „Downtown City
## Megakit“, CC0-1.0 — siehe assets/models/CREDITS.md) als feste
## Gruppe um das Potsdamer-Platz-Wahrzeichen (BerlinMap.LM.
## POTSDAMER_PLATZ, (-240, 260)). Eine Ergänzung zum prozeduralen
## Stadtblock — die Box-/Fassaden-Stadt bleibt Berlin, die Türme
## geben dem Platz seine echte Potsdamer-Platz-Silhouette.
## ------------------------------------------------------------
## PERFORMANCE:
##  * 1 StaticBody3D je Gebäude + 1 BoxShape3D (Convex-schnell,
##    wie Landmarks), 3 MeshInstance3D-Hierarchien, 12-13 Prims je
##    GLB (~89k Tris gesamt), Schatten an.
##  * Phase 51 (HL2-LOD): ab 100 m Dither-Fade GLB → 12-Tris-Box
##    (Fassade `facade_platte`, kein Schatten) bis Chunk-Entladung —
##    Innenstadt spart draw calls/Tris in der LOD0↔LOD1-Grauzone.
##  * Nur bei LOD0 gespawnt (world_streamer._add_landmarks, wie die
##    Landmarken selbst); in LOD1/2 bleibt die Box-Silhouette.
##  * GLTFDocument-Runtime-Load (Template-tauglich, kein Editor-
##    Import); einmalig beim Chunk-Aufbau, gecacht nicht nötig.
## ============================================================

const BUILDING_DIR := "res://assets/models/buildings/"
## offset relativ zum Landmark; rot = Rotations-Y in rad; aabb =
## AABB des GLBs (aus Accessor-min/max gemessen): [size, center].
## Phase 51: Sichtweiten (m, Kamera→Instanz). GLB blendet 100→120 m
## aus (Dither/FADE_SELF), LoD-Box blendet dafür ein; beide FADE_SELF
## (Screen-Door, kein Sortierproblem, iGPU-tauglich).
const NEAR_END := 120.0
const NEAR_FADE := 20.0
const FAR_BEGIN := NEAR_END - NEAR_FADE
const FAR_END := 250.0

const BUILDINGS := [
	{"file": "q-downtown-building-large-2.glb", "offset": Vector3(-46.0, 0.0, 18.0), "rot": 0.61,
	 "aabb_size": Vector3(20.6, 28.0, 16.6), "aabb_center": Vector3(1.0, 14.0, -8.0)},
	{"file": "q-downtown-building-medium-2-001.glb", "offset": Vector3(44.0, 0.0, 20.0), "rot": 1.83,
	 "aabb_size": Vector3(15.1, 25.0, 13.1), "aabb_center": Vector3(0.0, 12.5, -6.0)},
	{"file": "q-downtown-building-small-1.glb", "offset": Vector3(2.0, 0.0, 48.0), "rot": 2.79,
	 "aabb_size": Vector3(12.5, 17.0, 14.5), "aabb_center": Vector3(-1.0, 8.5, -5.0)},
]


## Baut die Gruppe (3× StaticBody3D) oder null, wenn keine GLBs
## ladbar sind (Template/Resteverwaltung — POTSDAMER_PLATZ bleibt
## dann exakt wie vorher prozedural).
static func build() -> Node3D:
	var root := Node3D.new()
	root.name = "DowntownCluster"
	var any := false
	for i in BUILDINGS.size():
		var b: Dictionary = BUILDINGS[i]
		var path := BUILDING_DIR + str(b["file"])
		var scene := _load_glb(path)
		if scene == null:
			continue
		var body := StaticBody3D.new()
		body.name = "DowntownBuilding%d" % i
		body.collision_layer = 1
		body.collision_mask = 0
		body.position = Vector3(b["offset"])
		body.rotation.y = float(b["rot"])
		var aabb_size := Vector3(b["aabb_size"])
		var aabb_center := Vector3(b["aabb_center"])
		scene.position = Vector3.ZERO
		_apply_shadow(scene)
		_set_vis_range(scene, 0.0, 0.0, NEAR_END, NEAR_FADE)
		body.add_child(scene)
		# Phase 51: LOD1 — 12-Tris-Box in exakt der GLB-AABB, Fassade
		# (facade_platte) aus MatLib geteilt, kein Schatten, Dither-Fade.
		var box := BoxMesh.new()
		box.size = aabb_size
		var lod1 := MeshInstance3D.new()
		lod1.name = "LOD1"
		lod1.mesh = box
		lod1.material_override = MatLib.get_mat("facade_platte")
		lod1.position = aabb_center
		lod1.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lod1.visibility_range_begin = FAR_BEGIN
		lod1.visibility_range_begin_margin = NEAR_FADE
		lod1.visibility_range_end = FAR_END
		lod1.visibility_range_end_margin = 0.0
		lod1.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		body.add_child(lod1)
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = aabb_size - Vector3(0.4, 0.0, 0.4)   # leicht eingefasst: kein Klemm-Rand beim Vorbeifahren
		col.shape = shape   # Phase 51: Form zuweisen — vorher leer (kein Collider)!
		col.position = aabb_center
		body.add_child(col)
		root.add_child(body)
		any = true
	if not any:
		root.free()
		return null
	return root


## Phase 51 (LOD): Sichtbereich aller MeshInstance3D im GLB-Baum setzen.
static func _set_vis_range(node: Node, begin: float, begin_margin: float,
		end: float, end_margin: float) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.visibility_range_begin = begin
		mi.visibility_range_begin_margin = begin_margin
		mi.visibility_range_end = end
		mi.visibility_range_end_margin = end_margin
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	for c in node.get_children():
		_set_vis_range(c, begin, begin_margin, end, end_margin)


static func _apply_shadow(node: Node) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for c in node.get_children():
		_apply_shadow(c)


static func _load_glb(path: String) -> Node3D:
	if not FileAccess.file_exists(path):
		push_warning("DowntownCluster: %s fehlt" % path)
		return null
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(path, state) != OK:
		push_warning("DowntownCluster: %s nicht parsebar" % path)
		return null
	var n := doc.generate_scene(state)
	if n == null:
		return null
	return n as Node3D
