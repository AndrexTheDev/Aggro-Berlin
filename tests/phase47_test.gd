extends Node3D
## ============================================================
## Phase-47-Headless-Test: HL2-Grafik-Invarianten (iGPU-sicher)
##  (A) Fassaden tragen Roughness-Map + HL2-Detail-Normal.
##  (B) Warnstreifen-Textur ist 512² (naht ein Detail näher dran).
##  (C) Parkteich + Polizei-Lack: PBR-Glanzwerte.
##  (D) PBR-Scan-Maps wirklich geladen (loaded_texture_count).
##  (E) Welt-Env: FILMIC, kein SSAO/SSR/SDFGI (iGPU-Gesetz).
## Start: godot --headless --path . res://tests/phase47_test.tscn
## ============================================================

var _frames: int = 0
var _world: Node = null
var _failures: Array[String] = []


func _ready() -> void:
	print("[P47] Lade Open World …")
	_world = load("res://scenes/world/world.tscn").instantiate()
	add_child(_world)


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P47] FAIL: ", msg)


func _ok(msg: String) -> void:
	print("[P47] ", msg)


func _process(_delta: float) -> void:
	_frames += 1
	match _frames:
		20: _check_facades()
		40: _check_hazard()
		60: _check_gloss_materials()
		80: _check_pbr_loaded()
		100: _check_igpu_law()
		110: _finish()


## (A) Fassaden: PBR-Roughness + HL2-Mikro-Detail.
func _check_facades() -> void:
	for facade in ["facade_alt", "facade_platte"]:
		var m := MatLib.get_mat(facade) as StandardMaterial3D
		if m == null:
			_fail("Material fehlt: %s" % facade)
			continue
		if m.roughness_texture == null:
			_fail("Fassade %s ohne Roughness-Map" % facade)
		if not m.detail_enabled:
			_fail("Fassade %s ohne HL2-Detail-Normal" % facade)
	_ok("Fassaden OK (Roughness-Map + Detail-Normal)")


## (B) Warnstreifen 512².
func _check_hazard() -> void:
	var m := MatLib.get_mat("hazard") as StandardMaterial3D
	if m == null:
		_fail("hazard-Material fehlt")
		return
	var tex := m.albedo_texture
	if tex == null or tex.get_width() != 512:
		_fail("Warnstreifen nicht 512²")
		return
	_ok("Warnstreifen OK (512²)")


## (C) Teich/Polizei-Lack.
func _check_gloss_materials() -> void:
	var pond := MatLib.get_mat("park_water") as StandardMaterial3D
	var police := MatLib.get_mat("police") as StandardMaterial3D
	var ok := true
	if pond == null or pond.roughness > 0.2:
		_fail("Teich nicht glänzend (roughness %.2f)" % (pond.roughness if pond != null else -1.0))
		ok = false
	if police == null or police.metallic < 0.5:
		_fail("Polizei ohne Klarlack-Metallic")
		ok = false
	if ok:
		_ok("Teich/Polizei-Lack OK (Wet-Look/Klarlack)")


## (D) PBR-Scan-Maps geladen.
func _check_pbr_loaded() -> void:
	var n := MatLib.loaded_texture_count()
	if n < 16:
		_fail("Zu wenig CC0-Texturen geladen (%d)" % n)
		return
	_ok("PBR-Bibliothek OK (%d Texturen gecacht)" % n)


## (E) iGPU-Gesetz (Welt-Environment).
func _check_igpu_law() -> void:
	var env: Environment = null
	var we := _world.find_children("*", "WorldEnvironment", true, false)
	if not we.is_empty():
		env = we[0].environment
	if env == null:
		_fail("Kein WorldEnvironment")
		return
	if env.ssao_enabled or env.ssr_enabled or env.sdfgi_enabled:
		_fail("iGPU-Gesetz verletzt (SSAO/SSR/SDFGI an)")
		return
	if env.tonemap_mode != Environment.TONE_MAPPER_FILMIC:
		_fail("Tonemap nicht FILMIC (Phase-35-Look)")
		return
	_ok("iGPU-Gesetz OK (kein SSAO/SSR/SDFGI, FILMIC)")


func _finish() -> void:
	if _failures.is_empty():
		print("[P47] PASS — HL2-Grafik-Invarianten (Fassaden, PBR, iGPU-Gesetz)")
		get_tree().quit(0)
	else:
		print("[P47] FAIL — %d Fehler" % _failures.size())
		get_tree().quit(1)
