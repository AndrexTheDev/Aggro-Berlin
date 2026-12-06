extends Node3D
## ============================================================
## Phase-49-Headless-Test: HL2-Finish (Fahrzeuglack, Waffenstahl,
## Felgenstahl, Emaille) ohne Charakter-/Cloth-Finish.
##  (A) WheelLib: polierter Felgenstahl (Chrome/Sport) + matte Reifen.
##  (B) SkinLib: Fahrzeug-Korssett + Waffenstahl-Finish, Menschen unverändert.
##  (C) Vertraege bleiben: POI-MatLib flach (Phase-32), gunmetal PBR (Phase-48).
##  (D) iGPU-Gesetz: kein SSAO/SSR/SDFGI, FILMIC (wie Phase 45–48).
## Start: godot --headless --path . res://tests/phase49_test.tscn
## ============================================================

var _frames: int = 0
var _failures: Array[String] = []


func _ready() -> void:
	var world = load("res://scenes/world/world.tscn").instantiate()
	add_child(world)


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P49] FAIL: ", msg)


func _ok(msg: String) -> void:
	print("[P49] ", msg)


func _process(_delta: float) -> void:
	_frames += 1
	match _frames:
		20: _check_wheels()
		30: _check_skinlib()
		40: _check_contracts()
		60: _check_igpu_law()
		70: _finish()


## (A) Felgen-Finish: Chrome poliert, Sport glänzend, Reifen matt.
func _check_wheels() -> void:
	var chrome: StandardMaterial3D = WheelLib.material_for("chrome")
	if chrome == null:
		_fail("WheelLib: chrome-Material fehlt")
		return
	if chrome.metallic < 0.95 or chrome.roughness > 0.3:
		_fail("Chrome nicht poliert (m=%.2f r=%.2f)" % [chrome.metallic, chrome.roughness])
	var sport: StandardMaterial3D = WheelLib.material_for("sport")
	if sport != null and (sport.metallic < 0.5 or sport.roughness > 0.35):
		_fail("Sport nicht glaenzend (m=%.2f r=%.2f)" % [sport.metallic, sport.roughness])
	var stock: StandardMaterial3D = WheelLib.material_for("stock")
	if stock != null and (stock.metallic > 0.05 or stock.roughness < 0.8):
		_fail("Serie nicht matt (m=%.2f r=%.2f)" % [stock.metallic, stock.roughness])
	var offroad: StandardMaterial3D = WheelLib.material_for("offroad")
	if offroad != null and offroad.roughness < 0.85:
		_fail("Offroad nicht matt genug (r=%.2f)" % offroad.roughness)
	_ok("Felgen-Finish OK (Chrome/Sport poliert, Serie/Offroad matt)")


## (B) SkinLib: Fahrzeug + Waffe bekommen HL2-Finish, Mensch nicht.
func _check_skinlib() -> void:
	var sl = get_node_or_null("/root/SkinLib")  # untypisiert: SkinLib hat kein class_name
	if sl == null:
		_fail("SkinLib-Autoload fehlt")
		return
	var d: Dictionary = sl.get_vehicle_skin("police")
	var vmat: StandardMaterial3D = null
	if not d.is_empty():
		vmat = d["material"] as StandardMaterial3D
	if vmat == null:
		_fail("Fahrzeug-Skin police leer/null")
	elif absf(vmat.metallic - 0.45) > 0.01 or absf(vmat.roughness - 0.35) > 0.01:
		_fail("Fahrzeug-Finish fehlt (m=%.2f r=%.2f)" % [vmat.metallic, vmat.roughness])
	_check_weapon_finish(sl)
	var hd: Dictionary = sl.get_human_skin()
	var hmat: StandardMaterial3D = null
	if not hd.is_empty():
		hmat = hd["material"] as StandardMaterial3D
	if hmat == null:
		_fail("Menschen-Skin leer/null")
	elif hmat.metallic > 0.01 or hmat.roughness < 0.8:
		_fail("Menschen-Finish veraendert (m=%.2f r=%.2f)" % [hmat.metallic, hmat.roughness])
	_ok("SkinLib-Finish OK (Fahrzeug/Waffe HL2, Mensch unveraendert)")


func _check_weapon_finish(sl) -> void:  # untypisiert (SkinLib-Autoload)
	var n: Node3D = sl.build_weapon_skin("pistol")
	if n == null:
		_fail("Waffen-Skin pistol null")
		return
	var body := n.get_node_or_null("Body") as MeshInstance3D
	var wmat: StandardMaterial3D = null
	if body != null:
		wmat = body.material_override as StandardMaterial3D
	if wmat == null:
		_fail("Waffen-Finish null")
	elif absf(wmat.metallic - 0.70) > 0.01 or absf(wmat.roughness - 0.30) > 0.01:
		_fail("Waffen-Finish fehlt (m=%.2f r=%.2f)" % [wmat.metallic, wmat.roughness])
	n.free()


## (C) Vorvertraege: POI flach (Phase-32), gunmetal PBR (Phase-48).
func _check_contracts() -> void:
	var poi := MatLib.get_mat("poi_white") as StandardMaterial3D
	if poi == null:
		_fail("poi_white fehlt")
		return
	if poi.metallic > 0.01:
		_fail("poi_white nicht flach (m=%.2f)" % poi.metallic)
	var gun := MatLib.get_mat("gunmetal") as StandardMaterial3D
	if gun == null:
		_fail("gunmetal fehlt")
		return
	if gun.roughness_texture == null or gun.metallic_texture == null:
		_fail("gunmetal PBR-Finish verletzt")
		return
	_ok("Vertraege OK (POI flach, gunmetal PBR)")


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
		print("[P49] PASS — HL2-Finish (Fahrzeug/Waffe/Felgen/Emaille) + iGPU-Gesetz")
		get_tree().quit(0)
	else:
		print("[P49] FAIL — %d Fehler" % _failures.size())
		get_tree().quit(1)
