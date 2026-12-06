class_name LayoutValidator
extends RefCounted
## ============================================================
## LayoutValidator — Straßen-/Gebäude-/Hindernis-Prüfung (Daten-
## Modus, deterministisch, LOD unabhängig).
## ------------------------------------------------------------
## Arbeitet AUSSCHLIESSLICH auf den WorldChunk-Daten des Streamers
## (_chunks) — die Platzierungslogik ist damit vom Szenen-Baum
## getrennt validierbar. Der Node-Baum wird nur für Spawn-/Wegpunkt-
## Gruppensuche benutzt (spawn, npc_spawn, vehicle_spawn, waypoint,
## ramp).
##
## Prüft:
##   1) Straßen-/Fahrbahn-Streifen (AABB/Streifen aus coord-Regel)
##      gegen Gebäude-AABBs (mit margin) → WARN (Generator sieht den
##      Korridor heute nicht → erwartete Befunde, dokumentiert)
##   2) Gebäude ↔ Gebäude paarweise (räumlich gehasht, Zelle 32 m)
##      mit margin → ERROR (physikalisch unmöglich, z-Fighting)
##   3) Gebäude ↔ Bäume/Props (Baum-Stamm-Radius 1.0 m) → WARN
##   4) Gebäude ↔ Spawn/Ramp-Markierungen (falls vorhanden) → ERROR
##   5) y-Höhenübergänge an Chunk-Grenzen (Straße/Gehweg/Terrain):
##      Samples entlang der gemeinsamen Kante, Vergleich der
##      TerrainLib-Höhen beider Seiten; |Δ| > 0.15 → WARN.
##      Wasser-/Ufer-Paare werden übersprungen (bewusster Sohlenwert).
## ============================================================

const TREE_TRUNK_RADIUS := 1.0
const PROP_HALF_EXTENT := 0.6
const SPAWN_HALF_EXTENT := 0.5
const BORDER_SAMPLES := 9
const BORDER_SPAN := 56.0     # Samples nur im inneren 56-m-Band (keine Ecken doppelt)


static func run(world_root: Node, cfg: ValidationConfig, report: ValidationReport) -> void:
	print("[VALIDATE] layout: starte Prüfung …")
	var streamer := world_root.get_node_or_null("WorldStreamer")
	if streamer == null:
		report.error("layout", str(world_root.get_path()) + "/WorldStreamer", null,
			"WorldStreamer-Knoten fehlt — Layout-Checks nicht möglich", {})
		return
	var chunks: Dictionary = streamer.get("_chunks") as Dictionary
	if chunks == null:
		report.error("layout", str(streamer.get_path()), null,
			"_chunks nicht lesbar — Streaming nicht initialisiert?", {})
		return

	# --- 1) Entitäten aus den Chunk-Daten sammeln (LOD 0/1; LOD2 = gemergt) ---
	var ents: Array[Dictionary] = []
	var lod2_skipped := 0
	for coord in chunks:
		var entry: Dictionary = chunks[coord] as Dictionary
		var lod := int(entry.get("lod", 99))
		if lod > 1:
			lod2_skipped += 1
			continue
		var data: WorldChunk = entry.get("data") as WorldChunk
		if data == null:
			continue
		_add_building_ents(ents, data)
		_add_road_ent(ents, data)
		_add_tree_props_ents(ents, data, "tree")
		_add_tree_props_ents(ents, data, "prop")

	# Spawn-/Wegpunkt-/Ramp-Marker aus dem Baum (falls vorhanden).
	var spawn_count := _add_spawn_ents(ents, world_root)

	# --- 2) Paarweise AABB-Überlappung über räumlichen Hash ---
	var overlaps := _check_overlaps(ents, cfg, report)

	# --- 3) y-Höhenübergänge an Chunk-Grenzen ---
	var border_checks := _check_border_heights(chunks, report)

	var counts := {"buildings": 0, "roads": 0, "trees": 0, "props": 0, "spawns": spawn_count}
	for e in ents:
		var k := str(e["kind"])
		match k:
			"building": counts["buildings"] = counts["buildings"] + 1
			"road": counts["roads"] = counts["roads"] + 1
			"tree": counts["trees"] = counts["trees"] + 1
			"prop": counts["props"] = counts["props"] + 1
	print("[VALIDATE] layout: %d Gebäude, %d Straßen-Streifen, %d Bäume, %d Props, %d Spawn-Marker; Überlappungs-Checks: %d, Grenz-Höhen-Checks: %d (LOD2 übersprungen: %d)" % [
		counts["buildings"], counts["roads"], counts["trees"], counts["props"], spawn_count, overlaps, border_checks, lod2_skipped])


## Gebäude: 8-Tupel (px, pz, w, h, d, rot, module, interior) → AABB-2D.
static func _add_building_ents(ents: Array[Dictionary], data: WorldChunk) -> void:
	var origin := data.world_origin()
	for i in data.building_count():
		var b := i * 8
		var px: float = data.buildings[b]
		var pz: float = data.buildings[b + 1]
		var w: float = data.buildings[b + 2]
		var h: float = data.buildings[b + 3]
		var d: float = data.buildings[b + 4]
		var rot: float = data.buildings[b + 5]
		# Rotation um Y um Vielfache von 90° (Generator würfelt nur 0/π) —
		# AABB exakt rotieren; sonst enger, aber sicherer Einschluss.
		var c := absf(cos(rot))
		var s := absf(sin(rot))
		var ex := c * w * 0.5 + s * d * 0.5
		var ez := s * w * 0.5 + c * d * 0.5
		ents.append({
			"kind": "building",
			"center": Vector3(px, h * 0.5, pz),
			"half": Vector3(ex, h * 0.5, ez),
			"chunk": Vector2i(data.coord.x, data.coord.y),
			"label": "building[%d/%d_%d]" % [i, data.coord.x, data.coord.y],
		})


## Straßen-Streifen: identisch zur Platzierungslogik in WorldStreamer._add_road.
static func _add_road_ent(ents: Array[Dictionary], data: WorldChunk) -> void:
	if not data.has_road:
		return
	var origin := data.world_origin()
	var along_z := data.coord.x % 4 == 0 and data.coord.y % 4 != 0
	var half := Vector3(4.0, 0.5, WorldChunk.CHUNK_SIZE * 0.5) if along_z else Vector3(WorldChunk.CHUNK_SIZE * 0.5, 0.5, 4.0)
	ents.append({
		"kind": "road",
		"center": Vector3(origin.x, 0.05, origin.z),
		"half": half,
		"chunk": Vector2i(data.coord.x, data.coord.y),
		"label": "road[%d_%d]" % [data.coord.x, data.coord.y],
	})


static func _add_tree_props_ents(ents: Array[Dictionary], data: WorldChunk, kind: String) -> void:
	if kind == "tree":
		for i in data.tree_count():
			var p := data.trees[i]
			ents.append({
				"kind": "tree",
				"center": Vector3(p.x, p.y + 2.0, p.z),
				"half": Vector3(TREE_TRUNK_RADIUS, 2.0, TREE_TRUNK_RADIUS),
				"chunk": Vector2i(data.coord.x, data.coord.y),
				"label": "tree[%d/%d_%d]" % [i, data.coord.x, data.coord.y],
			})
	else:
		for i in data.prop_count():
			var b := i * 4
			var px: float = data.props[b + 1]
			var py: float = data.props[b + 2]
			var pz: float = data.props[b + 3]
			ents.append({
				"kind": "prop",
				"center": Vector3(px, py, pz),
				"half": Vector3(PROP_HALF_EXTENT, PROP_HALF_EXTENT, PROP_HALF_EXTENT),
				"chunk": Vector2i(data.coord.x, data.coord.y),
				"label": "prop[%d/%d_%d]" % [i, data.coord.x, data.coord.y],
			})


static func _add_spawn_ents(ents: Array[Dictionary], world_root: Node) -> int:
	var groups := ["spawn", "npc_spawn", "vehicle_spawn", "waypoint", "ramp"]
	var count := 0
	for g in groups:
		for node in world_root.get_tree().get_nodes_in_group(g):
			if node is Node3D:
				var n3 := node as Node3D
				ents.append({
					"kind": "spawn",
					"center": n3.global_position,
					"half": Vector3(SPAWN_HALF_EXTENT, SPAWN_HALF_EXTENT, SPAWN_HALF_EXTENT),
					"chunk": Vector2i.ZERO,
					"label": "spawn:%s:%s" % [g, n3.name],
				})
				count += 1
	return count


## Räumlich gehashte paarweise Überlappung (3×3-Zellen, Zelle = SPATIAL_CELL).
static func _check_overlaps(ents: Array[Dictionary], cfg: ValidationConfig, report: ValidationReport) -> int:
	var grid: Dictionary = {}
	for i in ents.size():
		var e: Dictionary = ents[i]
		var cpos: Vector3 = e["center"] as Vector3
		var key := Vector2i(int(floor(cpos.x / cfg.SPATIAL_CELL)), int(floor(cpos.z / cfg.SPATIAL_CELL)))
		if not grid.has(key):
			grid[key] = []
		(grid[key] as Array).append(i)
	var margin: float = cfg.OVERLAP_MARGIN
	var checks := 0
	var seen: Dictionary = {}
	for key in grid:
		var cell: Array = grid[key] as Array
		var nb: Array[int] = [-1, 0, 1]
		for dx in nb:
			for dz in nb:
				var other_key := Vector2i(key.x + dx, key.y + dz)
				if not grid.has(other_key):
					continue
				var other: Array = grid[other_key] as Array
				for i in cell:
					for j in other:
						if int(j) <= int(i):
							continue
						var pair_key := "%d_%d" % [int(i), int(j)]
						if seen.has(pair_key):
							continue
						seen[pair_key] = true
						checks += 1
						_check_pair(ents[int(i)], ents[int(j)], margin, report)
	return checks


static func _check_pair(a: Dictionary, b: Dictionary, margin: float, report: ValidationReport) -> void:
	var ka := str(a["kind"])
	var kb := str(b["kind"])
	# Uninteressante Paare vorab aussortieren.
	var pair := ka + "+" + kb
	if pair != "building+building" and pair != "building+road" and pair != "road+building" \
			and pair != "building+tree" and pair != "tree+building" \
			and pair != "building+prop" and pair != "prop+building" \
			and pair != "building+spawn" and pair != "spawn+building":
		return
	if not _overlaps_2d(a, b, margin):
		return
	var pos: Vector3 = ((a["center"] as Vector3) + (b["center"] as Vector3)) * 0.5
	pos.y = 0.0
	if pair == "building+building":
		report.error("layout", "%s ↔ %s" % [a["label"], b["label"]], pos,
			"Gebäude überlappen sich",
			{"chunk_a": _v2i(a["chunk"]), "chunk_b": _v2i(b["chunk"]), "margin": margin})
	elif pair == "building+road" or pair == "road+building":
		report.warn("layout", "%s ↔ %s" % [a["label"], b["label"]], pos,
			"Gebäude steht im Fahrbahn-Korridor (margin %.2f m)" % margin,
			{"margin": margin})
	elif pair == "building+tree" or pair == "tree+building" or pair == "building+prop" or pair == "prop+building":
		report.warn("layout", "%s ↔ %s" % [a["label"], b["label"]], pos,
			"%s ragt in Gebäude-Grundfläche" % (ka if ka != "building" else kb),
			{"margin": 0.0})
	else: # building+spawn
		report.error("layout", "%s ↔ %s" % [a["label"], b["label"]], pos,
			"Spawn-Marker liegt in Gebäude-Grundfläche",
			{"margin": margin})


static func _overlaps_2d(a: Dictionary, b: Dictionary, margin: float) -> bool:
	var ac: Vector3 = a["center"] as Vector3
	var ah: Vector3 = a["half"] as Vector3
	var bc: Vector3 = b["center"] as Vector3
	var bh: Vector3 = b["half"] as Vector3
	return absf(ac.x - bc.x) < ah.x + bh.x + margin and absf(ac.z - bc.z) < ah.z + bh.z + margin


## y-Höhenübergänge an Chunk-Grenzen (beide Seiten TerrainLib-Höhe,
## Wasser-/Ufer-Paare übersprungen). |Δ| > 0.15 → WARN.
static func _check_border_heights(chunks: Dictionary, report: ValidationReport) -> int:
	var checks := 0
	var coords: Array = chunks.keys()
	var present: Dictionary = {}
	for c in coords:
		var ck: Vector2i = c as Vector2i
		present[ck] = true
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1)]
	for coord in coords:
		var c2: Vector2i = coord as Vector2i
		for dir in dirs:
			var ncoord: Vector2i = c2 + dir
			if not present.has(ncoord):
				continue
			var a_entry: Dictionary = chunks[coord] as Dictionary
			var b_entry: Dictionary = chunks[ncoord] as Dictionary
			var a_data: WorldChunk = a_entry.get("data") as WorldChunk
			var b_data: WorldChunk = b_entry.get("data") as WorldChunk
			if a_data == null or b_data == null:
				continue
			if a_data.has_water or b_data.has_water:
				continue   # Ufer-/Sohlen-Übergang ist bewusst
			if not TerrainLib.is_terrain_zone(a_data.zone) and not TerrainLib.is_terrain_zone(b_data.zone):
				continue   # beidseitig flach → Δ = 0 per Definition
			var a_origin := a_data.world_origin()
			var b_origin := b_data.world_origin()
			var a_neighbors := TerrainLib.neighbors_for(c2)
			var b_neighbors := TerrainLib.neighbors_for(ncoord)
			for i in BORDER_SAMPLES:
				var t := -BORDER_SPAN * 0.5 + BORDER_SPAN * float(i) / float(BORDER_SAMPLES - 1)
				var a_local: Vector3
				var b_local: Vector3
				if dir.x == 1:
					a_local = Vector3(WorldChunk.CHUNK_SIZE * 0.5, 0.0, t)
					b_local = Vector3(-WorldChunk.CHUNK_SIZE * 0.5, 0.0, t)
				else:
					a_local = Vector3(t, 0.0, WorldChunk.CHUNK_SIZE * 0.5)
					b_local = Vector3(t, 0.0, -WorldChunk.CHUNK_SIZE * 0.5)
				var ha := TerrainLib.height(a_local, a_origin, a_data.zone, a_neighbors)
				var hb := TerrainLib.height(b_local, b_origin, b_data.zone, b_neighbors)
				var delta := absf(ha - hb)
				checks += 1
				if delta > 0.15:
					var wp := (a_origin + b_origin) * 0.5
					if dir.x == 1:
						wp += Vector3(32.0, 0.0, t)
					else:
						wp += Vector3(t, 0.0, 32.0)
					report.warn("layout", "chunk[%d,%d]↔chunk[%d,%d]" % [c2.x, c2.y, ncoord.x, ncoord.y], wp,
						"y-Höhenübergang %.2f m > 0.15 m an Chunk-Grenze" % delta,
						{"delta": delta, "height_a": ha, "height_b": hb, "sample_offset": t, "direction": [dir.x, dir.y]})
	return checks


static func _v2i(v: Vector2i) -> Array:
	return [v.x, v.y]
