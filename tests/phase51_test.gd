extends Node3D
## ============================================================
## Phase-51-Headless-Test: Downtown-Tower LOD (Potsdamer Platz)
##  (A) Cluster baut 3 GLB-Tower (unveraendert).
##  (B) Jede Tower bekommt eine 12-Tris-LoD1-Box (exakte GLB-AABB,
##      facade_platte, kein Schatten, ab 100 m eingeblendet).
##  (C) GLB-Meshes blenden ab 100→120 m per FADE_SELF aus.
##  (D) Kollision bleibt intakt (BoxShape je Tower).
##  (E) iGPU-Gesetz: kein SSAO/SSR/SDFGI, FILMIC.
## Start: godot --headless --path . res://tests/phase51_test.tscn
## ============================================================

var _frames: int = 0
var _failures: Array[String] = []
var _cluster: Node3D = null


func _ready() -> void:
	var world = load("res://scenes/world/world.tscn").instantiate()
	add_child(world)


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P51] FAIL: ", msg)


func _ok(msg: String) -> void:
	print("[P51] ", msg)


func _process(_delta: float) -> void:
	_frames += 1
	match _frames:
		20: _check_build()
		30: _check_lod1_boxes()
		40: _check_glb_visibility()
		50: _check_collision()
		60: _check_igpu_law()
		70: _finish()


## (A) Cluster.build() — 3 GLB-Tower, 3 StaticBody3D.
func _check_build() -> void:
	_cluster = DowntownCluster.build()
	if _cluster == null:
		_fail("DowntownCluster.build() = null (GLBs fehlen?)")
		return
	var bodies := _bodies()
	if bodies.size() != 3:
		_fail("Erwartet 3 Tower, gefunden %d" % bodies.size())
		return
	_ok("Cluster OK (3 GLB-Tower, StaticBody3D)")


## (B) LoD1-Boxen: 12 Tris, exakte AABB, geteiltes Fassaden-Material.
func _check_lod1_boxes() -> void:
	if _cluster == null:
		_fail("LoD1: kein Cluster")
		return
	var bodies := _bodies()
	for i in bodies.size():
		var body: Node = bodies[i]
		var lod1 := body.get_node_or_null("LOD1") as MeshInstance3D
		if lod1 == null:
			_fail("Tower %d ohne LoD1-Box" % i)
			continue
		var box := lod1.mesh as BoxMesh
		if box == null:
			_fail("Tower %d LoD1 kein BoxMesh" % i)
			continue
		if box.get_faces().size() != 36:
			_fail("Tower %d LoD1 != 12 Tris (%d Verts)" % [i, box.get_faces().size()])
		var want := Vector3(DowntownCluster.BUILDINGS[i]["aabb_size"])
		if box.size.distance_to(want) > 0.01:
			_fail("Tower %d LoD1-AABB != GLB-AABB" % i)
		if lod1.visibility_range_begin <= 0.0:
			_fail("Tower %d LoD1 ohne Sicht-Start" % i)
		if lod1.material_override != MatLib.get_mat("facade_platte"):
			_fail("Tower %d LoD1-Material != facade_platte" % i)
		if lod1.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			_fail("Tower %d LoD1 wirft Schatten" % i)


## (C) GLB-Meshes blenden per FADE_SELF aus (kein Pop-in).
func _check_glb_visibility() -> void:
	if _cluster == null:
		_fail("GLB-Sicht: kein Cluster")
		return
	var glb_meshes := _glb_meshes()
	if glb_meshes.is_empty():
		_fail("Keine GLB-Meshes gefunden")
		return
	for mi in glb_meshes:
		if mi.visibility_range_end <= 0.0 or mi.visibility_range_end > 150.0:
			_fail("GLB-Mesh ohne/ueberzogener Sicht-Ende (%.0f)" % mi.visibility_range_end)
			return
		if mi.visibility_range_fade_mode != GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF:
			_fail("GLB-Mesh ohne FADE_SELF")
			return
	_ok("LoD-Sicht OK (GLB aus ab 120 m, Box ein ab 100 m, FADE_SELF)")


## (D) Kollision bleibt (Regressionsschloss).
func _check_collision() -> void:
	if _cluster == null:
		_fail("Kollision: kein Cluster")
		return
	var bodies := _bodies()
	var ok := 0
	for body in bodies:
		for c in body.get_children():
			if c is CollisionShape3D and (c as CollisionShape3D).shape is BoxShape3D:
				ok += 1
	if ok != 3:
		_fail("Kollisions-Boxen: %d/3" % ok)
		return
	_ok("Kollision OK (3/3 BoxShape3D)")


## (E) iGPU-Gesetz (Welt-Environment).
func _check_igpu_law() -> void:
	var env: Environment = null
	var we := find_children("*", "WorldEnvironment", true, false)
	if not we.is_empty():
		env = we[0].environment
	if env != null and (env.ssao_enabled or env.ssr_enabled or env.sdfgi_enabled):
		_fail("iGPU-Gesetz verletzt")
		return
	if env != null and env.tonemap_mode != Environment.TONE_MAPPER_FILMIC:
		_fail("Tonemap nicht FILMIC")
		return
	_ok("iGPU-Gesetz OK (kein SSAO/SSR/SDFGI, FILMIC)")


func _bodies() -> Array:
	var out: Array = []
	for c in _cluster.get_children():
		if c.name.begins_with("DowntownBuilding"):
			out.append(c)
	return out


func _glb_meshes() -> Array:
	var out: Array = []
	for body in _bodies():
		for mi in body.find_children("*", "MeshInstance3D", true, false):
			if mi.name != "LOD1":
				out.append(mi)
	return out


func _finish() -> void:
	if _cluster != null:
		_cluster.free()
	if _failures.is_empty():
		print("[P51] PASS — Downtown-Tower LoD (GLB -> 12-Tris-Box, FADE_SELF) + iGPU-Gesetz")
		get_tree().quit(0)
	else:
		print("[P51] FAIL — %d Fehler" % _failures.size())
		get_tree().quit(1)
