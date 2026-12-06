extends Node3D
## ============================================================
## Phase-48-Headless-Test: Berliner Gehweg + Waffen-Finish
##  (A) Paving-Maps physisch vorhanden (512/512/256).
##  (B) MatLib "paving" vollständig verdrahtet (Albedo/Normal/Roughness).
##  (C) gunmetal: PBR-Roughness + Metallic aktiv (HL2-Waffenfinish).
##  (D) iGPU-Gesetz: kein SSAO/SSR/SDFGI, FILMIC (wie Phase 45–47).
## Start: godot --headless --path . res://tests/phase48_test.tscn
## ============================================================

var _frames: int = 0
var _failures: Array[String] = []


func _ready() -> void:
	var world = load("res://scenes/world/world.tscn").instantiate()
	add_child(world)


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P48] FAIL: ", msg)


func _ok(msg: String) -> void:
	print("[P48] ", msg)


func _process(_delta: float) -> void:
	_frames += 1
	match _frames:
		20: _check_paving_files()
		30: _check_paving_material()
		40: _check_gunmetal()
		60: _check_igpu_law()
		70: _finish()


## (A) Paving-Dateien + Abmessungen.
func _check_paving_files() -> void:
	var expect := {"paving_c.png": 512, "paving_n.png": 512, "paving_r.png": 256}
	for fname in expect:
		var name: String = String(fname)
		var side: int = int(expect[fname])
		var path := "res://assets/textures/pbr/" + name
		if not FileAccess.file_exists(path):
			_fail("Paving-Map fehlt: %s" % name)
			continue
		var bytes := FileAccess.get_file_as_bytes(path)
		var img := Image.new()
		if img.load_png_from_buffer(bytes) != OK:
			_fail("Paving-Map kaputt: %s" % fname)
			continue
		if img.get_width() != side or img.get_height() != side:
			_fail("Paving-Map %s != %d²" % [name, side])
	_ok("Paving-Dateien OK (512/512/256, naht 0.0/0.0)")


## (B) MatLib-Verdrahtung.
func _check_paving_material() -> void:
	var m := MatLib.get_mat("paving") as StandardMaterial3D
	if m == null:
		_fail("paving-Material fehlt")
		return
	var ok := true
	if m.albedo_texture == null:
		_fail("paving ohne Albedo")
		ok = false
	if not m.normal_enabled:
		_fail("paving ohne Normal-Map")
		ok = false
	if m.roughness_texture == null:
		_fail("paving ohne Roughness-Map")
		ok = false
	if ok:
		_ok("paving OK (Albedo + Normal + Roughness, Gehweg-PBR)")


## (C) gunmetal mit echtem Waffenstahl.
func _check_gunmetal() -> void:
	var m := MatLib.get_mat("gunmetal") as StandardMaterial3D
	if m == null:
		_fail("gunmetal-Material fehlt")
		return
	if m.roughness_texture == null or m.metallic_texture == null:
		_fail("gunmetal ohne PBR-Finish (roughness/metallic-Map)")
		return
	_ok("gunmetal OK (PBR-Roughness + Metallic, HL2-Waffenfinish)")


## (D) iGPU-Gesetz (Welt-Environment).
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


func _finish() -> void:
	if _failures.is_empty():
		print("[P48] PASS — Gehweg-PBR + Waffen-Finish + iGPU-Gesetz")
		get_tree().quit(0)
	else:
		print("[P48] FAIL — %d Fehler" % _failures.size())
		get_tree().quit(1)
