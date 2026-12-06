extends Node
## ============================================================
## Phase-33-Headless-Test: Low-Poly-Skins — CC0-GLBs für Menschen,
## Waffen, Fahrzeuge; Runtime-Load + Vertex-Color-Baking (1 Draw Call),
## Normalisierung aufs Spiel, Integration (Chassis/Crowd/FP-Waffe),
## Physik/Stats/Paint bleiben, Fallback, iGPU-Gesetz, Repo-Budget.
## Start: godot --headless --path . res://tests/phase33_test.tscn
## ============================================================

var _frames: int = 0
var _world: Node = null
var _sl: Node = null
var _player: PlayerController = null
var _failures: Array[String] = []
const MD := "res://assets/models/"


func _ready() -> void:
	print("[P33] Lade Open World …")
	_world = load("res://scenes/world/world.tscn").instantiate()
	add_child(_world)


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P33] FAIL: ", msg)


func _ok(msg: String) -> void:
	print("[P33] ", msg)


func _process(_delta: float) -> void:
	_frames += 1
	match _frames:
		20: _setup()
		30: _check_files_budget()
		40: _check_vehicle_skins()
		50: _check_human_skin()
		60: _check_weapon_skins()
		70: _check_type_map()
		80: _check_vehicle_integration()
		90: _check_paint()
		100: _check_crowd()
		110: _check_weapon_integration()
		120: _check_fallback()
		130: _check_igpu_law()
		140: _finish()


func _setup() -> void:
	_sl = get_node_or_null("/root/SkinLib")
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	if _sl == null or _player == null:
		_fail("SkinLib-Autoload oder Spieler fehlt")
		return
	# Alle Skins einmal laden (für loaded_model_count).
	_sl.get_vehicle_skin("sedan"); _sl.get_vehicle_skin("police"); _sl.get_vehicle_skin("taxi")
	_sl.get_human_skin()
	for t in ["pistol", "smg", "shotgun", "rifle"]:
		var n: Node3D = _sl.build_weapon_skin(t)
		if n != null: n.free()
	_ok("SkinLib + Welt bereit")


func _check_files_budget() -> void:
	var total := 0
	var count := 0
	for sub in ["vehicles", "weapons", "characters"]:
		for f in DirAccess.get_files_at(MD + sub):
			if f.ends_with(".glb"):
				var sz := FileAccess.get_size(MD + sub + "/" + f)
				total += sz; count += 1
				if sz > 250 * 1024:
					_fail("Modell zu groß: %s (%d KB)" % [f, int(sz / 1024)])
					return
	# Phase 36: + 4 Crowd-Varianten (Phase 34: 4 statt 1 -> 11; Phase 36: 8 -> 15) + SUV/Sport (2) = 17 GLBs.
	# Animationen gestrippt (Crowd driftet prozedural), jede Datei < 250 KB.
	if count != 17:
		_fail("Erwartet 17 GLBs, gefunden %d" % count)
		return
	if total > 2600 * 1024:
		_fail("Repo-Budget überschritten: %d KB (> 2600 KB)" % int(total / 1024))
		return
	_ok("Dateien/Budget OK (17 GLBs, %d KB < 2600 KB, jede < 250 KB)" % int(total / 1024))


func _check_vehicle_skins() -> void:
	# Phase 36: 5 Fahrzeuge + 4 Waffen + 8 Menschen-Varianten = 17 Modelle.
	if _sl.loaded_model_count() != 17:
		_fail("SkinLib hat nicht 17 Modelle geladen (%d)" % _sl.loaded_model_count())
		return
	for role in ["sedan", "police", "taxi"]:
		var d: Dictionary = _sl.get_vehicle_skin(role)
		if d.is_empty():
			_fail("Fahrzeug-Skin %s leer" % role); return
		var mesh: ArrayMesh = d["mesh"]
		if mesh.get_surface_count() != 1:
			_fail("Fahrzeug %s nicht 1 Surface (%d)" % [role, mesh.get_surface_count()]); return
		var sz := mesh.get_aabb().size
		if absf(sz.z - 3.5) > 0.05 or absf(sz.x - 1.7) > 0.05:
			_fail("Fahrzeug %s nicht normalisiert (%s)" % [role, str(sz)]); return
		var col: PackedColorArray = mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
		if col.is_empty():
			_fail("Fahrzeug %s ohne Vertex-Colors" % role); return
		var mat := d["material"] as StandardMaterial3D
		if mat == null or not mat.vertex_color_use_as_albedo:
			_fail("Fahrzeug %s Material nicht vertex-color" % role); return
	_ok("Fahrzeug-Skins OK (3 Rollen, 1 Surface, normalisiert 1.7×3.5, Vertex-Colors)")


func _check_human_skin() -> void:
	var d: Dictionary = _sl.get_human_skin()
	if d.is_empty():
		_fail("Menschen-Skin leer"); return
	var mesh: ArrayMesh = d["mesh"]
	var h := mesh.get_aabb().size.y
	if absf(h - 1.8) > 0.05:
		_fail("Mensch nicht 1.8 m (%.2f)" % h); return
	var col: PackedColorArray = mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	if col.is_empty():
		_fail("Mensch ohne Vertex-Colors"); return
	# Mehrfarbig (Haut/Shirt/Hose) — nicht alles weiß.
	var distinct := {}
	for c in col:
		distinct[Color(round(c.r * 10) / 10, round(c.g * 10) / 10, round(c.b * 10) / 10)] = true
	if distinct.size() < 3:
		_fail("Mensch nicht nach Teilen gefärbt (%d Farben)" % distinct.size()); return
	_ok("Menschen-Skin OK (1.8 m, Vertex-Colors nach Teilen: %d Farben)" % distinct.size())


func _check_weapon_skins() -> void:
	for t in ["pistol", "smg", "shotgun", "rifle"]:
		var n: Node3D = _sl.build_weapon_skin(t)
		if n == null:
			_fail("Waffen-Skin %s null" % t); return
		if n.get_node_or_null("Muzzle") == null or n.get_node_or_null("Body") == null:
			_fail("Waffen-Skin %s ohne Muzzle/Body" % t); n.free(); return
		n.free()
	_ok("Waffen-Skins OK (4 Typen, je Body-Mesh + Muzzle-Marker)")


func _check_type_map() -> void:
	var w := WeaponResource.new()
	var expect := {"Pistole": "pistol", "MP Maschinenpistole": "smg", "Pumpgun": "shotgun", "AK Sturmgewehr": "rifle", "Gravity Manipulator": ""}
	for name in expect:
		w.display_name = name
		var got: String = _sl.weapon_type_for(w)
		if got != expect[name]:
			_fail("type_map '%s' → '%s' (erwartet '%s')" % [name, got, expect[name]]); return
	_ok("Waffen-Typ-Mapping OK (Pistole/MP/Pump/AK → Skin, Manipulator → Fallback)")


func _check_vehicle_integration() -> void:
	var car := get_tree().get_first_node_in_group("vehicle") as SandboxVehicle
	if car == null:
		car = SandboxVehicle.new()
		_world.add_child(car)
		car.global_position = _player.global_position + Vector3(6, 1, 0)
	if not car._skinned:
		_fail("Fahrzeug nicht geskinnt (_skinned=false)")
		return
	if car._chassis_mi == null or car._chassis_mi.mesh.get_surface_count() != 1:
		_fail("Chassis-Mesh nicht 1 Surface")
		return
	# Collider unverändert (Physik bleibt): Box 1.8×0.9×3.6.
	var col_ok := false
	for c in car.get_children():
		if c is CollisionShape3D and c.shape is BoxShape3D:
			var s: Vector3 = c.shape.size
			if absf(s.x - 1.8) < 0.01 and absf(s.y - 0.9) < 0.01 and absf(s.z - 3.6) < 0.01:
				col_ok = true
	if not col_ok:
		_fail("Fahrzeug-Collider verändert (Physik nicht erhalten)")
		return
	if car._wheels.size() != 4:
		_fail("Fahrzeug-Räder nicht 4 (%d)" % car._wheels.size())
		return
	_ok("Fahrzeug-Integration OK (Skin aktiv, Collider 1.8×0.9×3.6 + 4 Räder unverändert)")


func _check_paint() -> void:
	var car := get_tree().get_first_node_in_group("vehicle") as SandboxVehicle
	if car == null:
		_fail("Kein Fahrzeug für Paint-Test"); return
	car.set_paint(Color(0.9, 0.1, 0.1))
	if car.paint_color != Color(0.9, 0.1, 0.1):
		_fail("paint_color nicht gesetzt"); return
	var m := car._chassis_mi.material_override as StandardMaterial3D
	if m == null or absf(m.albedo_color.r - 0.9) > 0.01:
		_fail("Wunsch-Lack tönt Skin nicht ein"); return
	car.set_paint(Color(0, 0, 0))
	var def := car._chassis_mi.material_override as StandardMaterial3D
	if def == null or not def.vertex_color_use_as_albedo:
		_fail("Standard-Lack zeigt nicht das Atlas/Vertex-Material"); return
	_ok("Paint OK (Wunsch-Lack tönt, Standard-Lack = Modell-Lackierung, paint_color erhalten)")


func _check_crowd() -> void:
	var crowd := get_tree().get_first_node_in_group("crowd_system")
	if crowd == null:
		_fail("CrowdSystem fehlt"); return
	var mm: MultiMesh = crowd._mm
	var human: Dictionary = _sl.get_human_skin()
	if mm == null or mm.mesh != human["mesh"]:
		_fail("Crowd nutzt nicht den Menschen-Skin")
		return
	if mm.instance_count <= 0:
		_fail("Crowd ohne Instanzen"); return
	_ok("Crowd-Integration OK (MultiMesh nutzt Menschen-Skin, %d Instanzen)" % mm.instance_count)


func _check_weapon_integration() -> void:
	var ws := _player.get_weapon_system()
	if ws == null or ws.weapon == null:
		_fail("Spieler ohne Waffe"); return
	var fp: Node3D = ws._fp_weapon
	if fp == null or fp.get_node_or_null("Muzzle") == null:
		_fail("FP-Waffe ohne Muzzle (Feuer-Ursprung fehlt)"); return
	_ok("Waffen-Integration OK (FP-Waffe hat Muzzle, Skin/Assembler funktionsfähig)")


func _check_fallback() -> void:
	if not _sl._load_merged("gibts_nicht", false).is_empty():
		_fail("Fallback: fehlendes Modell liefert nicht leer"); return
	if _sl.weapon_type_for(null) != "":
		_fail("weapon_type_for(null) nicht leer"); return
	_ok("Fallback OK (fehlendes Modell → leer/prozedural, null-Waffe → Assembler)")


func _check_igpu_law() -> void:
	var we := _world.find_children("*", "WorldEnvironment", true, false)
	if not we.is_empty():
		var env: Environment = we[0].environment
		if env != null and (env.ssr_enabled or env.sdfgi_enabled or env.ssao_enabled):
			_fail("iGPU-Gesetz verletzt (SSR/SDFGI/SSAO)"); return
	_ok("iGPU-Gesetz OK (kein SSR/SDFGI/SSAO; Skins = Mesh + Vertex-Color, keine Lichter)")


func _finish() -> void:
	if _failures.is_empty():
		print("[P33] PASS — alle Checks grün (CC0-Low-Poly-Skins: Menschen/Waffen/Fahrzeuge, Integration, Budget)")
		get_tree().quit(0)
	else:
		print("[P33] FAIL — %d Fehler" % _failures.size())
		get_tree().quit(1)
