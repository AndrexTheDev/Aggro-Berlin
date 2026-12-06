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
##  * Nur bei LOD0 gespawnt (world_streamer._add_landmarks, wie die
##    Landmarken selbst); in LOD1/2 bleibt die Box-Silhouette.
##  * GLTFDocument-Runtime-Load (Template-tauglich, kein Editor-
##    Import); einmalig beim Chunk-Aufbau, gecacht nicht nötig.
## ============================================================

const BUILDING_DIR := "res://assets/models/buildings/"
## offset relativ zum Landmark; rot = Rotations-Y in rad; aabb =
## AABB des GLBs (aus Accessor-min/max gemessen): [size, center].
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
	for b in BUILDINGS:
		var path := BUILDING_DIR + str(b["file"])
		var scene := _load_glb(path)
		if scene == null:
			continue
		var body := StaticBody3D.new()
		body.name = "DowntownBuilding"
		body.collision_layer = 1
		body.collision_mask = 0
		body.position = Vector3(b["offset"])
		body.rotation.y = float(b["rot"])
		scene.position = Vector3.ZERO
		_apply_shadow(scene)
		body.add_child(scene)
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		var aabb_size := Vector3(b["aabb_size"])
		shape.size = aabb_size - Vector3(0.4, 0.0, 0.4)   # leicht eingefasst: kein Klemm-Rand beim Vorbeifahren
		col.position = Vector3(b["aabb_center"])
		body.add_child(col)
		root.add_child(body)
		any = true
	if not any:
		root.free()
		return null
	return root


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
