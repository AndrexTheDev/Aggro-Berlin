extends Node
## ============================================================
## Phase-33/52-Headless-Test: Low-Poly-Skins — CC0-GLBs für Menschen,
## Waffen, Fahrzeuge; Runtime-Load mit eingebetteten Colormap-Texturen## (1 Knoten, Oberflächen = GLB-Primitive), Normalisierung aufs Spiel,
## Integration (Chassis/Crowd/FP-Waffe), Physik/Stats/Paint bleiben,
## Fallback, iGPU-Gesetz, Repo-Budget.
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
	for sub in ["vehicles", "weapons", "characters", "props"]:
		for f in DirAccess.get_files_at(MD + sub):
			if f.ends_with(".glb"):
				var sz := FileAccess.get_size(MD + sub + "/" + f)
				total += sz; count += 1
				if sz > 1024 * 1024:
					_fail("Modell zu groß: %s (%d KB)" % [f, int(sz / 1024)])
					return
	# Phase 52: 26 Fahrzeug-GLBs (Autos/Boote/Tram/Räder) + 30 Charakter-GLBs
	# (22 benannte Scitizia + 8 Crowd/Human) + 2 Props.
	# Phase 74: 4 ungenutzte Blaster-Receiver entfernt → 10 Waffen-GLBs, 68 gesamt.
	# Alle selbst-konfiguriert (eingebettete Texturen), Scitizia ≤ ~390 KB.
	if count != 68:
		_fail("Erwartet 68 GLBs, gefunden %d" % count)
		return
	if total > 32 * 1024 * 1024:
		_fail("Repo-Budget überschritten: %.1f MB (> 32 MB)" % (total / 1048576.0))
		return
	_ok("Dateien/Budget OK (68 GLBs, %.1f MB < 32 MB, jede < 1 MB)" % (total / 1048576.0))


func _check_vehicle_skins() -> void:
	# Phase 52: Laden erfolgt on-demand und wird gecacht — mindestens die in
	# _setup() angeforderten 3 Fahrzeuge + 1 Mensch + 4 Waffen = 8.
	if _sl.loaded_model_count() < 8:
		_fail("SkinLib hat zu wenige Modelle geladen (%d)" % _sl.loaded_model_count())
		return
	for role in ["sedan", "police", "taxi"]:
		var d: Dictionary = _sl.get_vehicle_skin(role)
		if d.is_empty():
			_fail("Fahrzeug-Skin %s leer" % role); return
		var mesh: ArrayMesh = d["mesh"]
		if mesh.get_surface_count() < 1:
			_fail("Fahrzeug %s ohne Oberflächen" % role); return
		var sz := mesh.get_aabb().size
		if absf(sz.z - 3.5) > 0.05 or absf(sz.x - 1.7) > 0.05:
			_fail("Fahrzeug %s nicht normalisiert (%s)" % [role, str(sz)]); return
		for s in mesh.get_surface_count():
			var mat := mesh.surface_get_material(s) as StandardMaterial3D
			if mat == null:
				_fail("Fahrzeug %s Surface %d ohne Material (eingebettete GLB-Farbe/Textur fehlt)" % [role, s]); return
	_ok("Fahrzeug-Skins OK (3 Rollen, ≥1 Oberflächen, normalisiert 1.7×3.5, GLB-Materialien erhalten)")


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
		var got: String = SkinUtil.weapon_type_for(w)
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
	if car._chassis_mi == null or car._chassis_mi.mesh.get_surface_count() < 1:
		_fail("Chassis-Mesh ohne Oberflächen")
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
	var m := car._chassis_mi.get_surface_override_material(0) as StandardMaterial3D
	if m == null or absf(m.albedo_color.r - 0.9) > 0.01:
		_fail("Wunsch-Lack tönt Skin nicht ein"); return
	car.set_paint(Color(0, 0, 0))
	if car._chassis_mi.get_surface_override_material(0) != null:
		_fail("Standard-Lack zeigt nicht die Modell-Lackierung (Override nicht geleert)"); return
	_ok("Paint OK (Wunsch-Lack tönt über Surface-Override, Standard-Lack = Modell-Lackierung)")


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
	if SkinUtil.weapon_type_for(null) != "":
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
