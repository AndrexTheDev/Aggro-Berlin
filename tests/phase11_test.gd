extends Node
## ============================================================
## Phase-11-Headless-Test: Vollkarte + Pause-Tabs, KiezFon,
## Story-Ketten + Cutscene-Kamera, Fahrzeug-Upgrades (Kiez-Customs).
## Start: godot --headless --path . res://tests/phase11_test.tscn
## ============================================================

var _frames: int = 0
var _world: Node = null
var _player: PlayerController = null
var _story: StorySystem = null
var _phone: KiezPhone = null
var _tuning: VehicleTuning = null
var _overlay: BerlinMapOverlay = null
var _car: SandboxVehicle = null
var _failures: Array[String] = []


func _ready() -> void:
	print("[P11] Lade Safehouse-Szene …")
	_world = load("res://scenes/world/safehouse.tscn").instantiate()
	add_child(_world)


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P11] FAIL: ", msg)


func _process(_delta: float) -> void:
	_frames += 1
	match _frames:
		20: _setup()
		30: _check_full_map()
		40: _check_pause_menu()
		50: _check_phone()
		60: _check_story()
		70: _check_workshop_poi()
		80: _check_tuning()
		90: _check_persistence()
		100: _finish()


func _setup() -> void:
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	if _player == null:
		_fail("Kein Spieler")
		return
	_story = get_node("/root/Story")
	_phone = get_node("/root/Phone")
	_tuning = get_node("/root/Tuning")
	_overlay = get_node("/root/FullMap")
	if _story == null or _phone == null or _tuning == null or _overlay == null:
		_fail("Phase-11-Autoloads fehlen")
		return
	# Eingabesperren müssen alle neuen Zustände abdecken.
	Game.map_active = true
	var blocked := Game.input_blocked()
	Game.map_active = false
	if blocked and not Game.input_blocked():
		print("[P11] Input-Blocker OK (Karte blockiert Spieler)")
	else:
		_fail("Input-Blocker unvollständig")
	# Regression: das Missionsmenü muss sich per M selbst schließen können.
	Game.mission_menu_active = true
	var self_close := not Game.input_blocked(true) and Game.input_blocked()
	Game.mission_menu_active = false
	if self_close:
		print("[P11] Missionsmenü-Toggle OK (M schließt sich selbst)")
	else:
		_fail("Missionsmenü-Toggle durch eigene Sperre blockiert")
	print("[P11] Autoloads OK (Story/Phone/Tuning/FullMap)")


# ------------------------------------------------------------
# 1) Vollkarte + Pause-Menü
# ------------------------------------------------------------

func _check_full_map() -> void:
	var map := BerlinFullMap.new()
	add_child(map)
	map.size = Vector2(720, 560)
	map.refresh()
	# Hover über dem Späti Kotti muss dessen Namen liefern.
	var scale := minf(map.size.x, map.size.y - 40.0) / (2.0 * BerlinFullMap.EXTENT)
	var center := Vector2(map.size.x * 0.5, (map.size.y - 40.0) * 0.5 + 20.0)
	var p := BerlinPOI.by_id("spaeti_kotti")
	var pp: Vector3 = p["pos"]
	map._on_mouse_moved(center + Vector2(pp.x, pp.z) * scale)
	if map._hover_name == str(p["name"]):
		print("[P11] Vollkarte-Hover OK (%s)" % map._hover_name)
	else:
		_fail("Vollkarte-Hover falsch: '%s'" % map._hover_name)
	# Alle 20 Bezirke + 9 Landmarken + 18 POIs sind zeichenbar.
	# Phase 12 erweitert Landmarken/POIs -> Mindestmengen prüfen.
	if BerlinMap.DISTRICTS.size() >= 20 and BerlinMap.LANDMARKS.size() >= 9 and BerlinPOI.CATALOG.size() >= 18:
		print("[P11] Kartendaten OK (%d Bezirke, %d Landmarken, %d POIs)" % [BerlinMap.DISTRICTS.size(), BerlinMap.LANDMARKS.size(), BerlinPOI.CATALOG.size()])
	else:
		_fail("Kartendaten zu klein: %d/%d/%d" % [BerlinMap.DISTRICTS.size(), BerlinMap.LANDMARKS.size(), BerlinPOI.CATALOG.size()])
	map.queue_free()
	# Schnellkarte-Overlay (N).
	_overlay.open()
	var open_ok := _overlay.is_open() and _overlay.visible and Game.input_blocked()
	# Esc muss die Karte schließen, OHNE zusätzlich zu pausieren.
	var esc := InputEventAction.new()
	esc.action = "pause"
	esc.pressed = true
	Game._unhandled_input(esc)
	var esc_ok := not _overlay.is_open() and not Game.paused
	_overlay.close()
	if open_ok and esc_ok and not Game.input_blocked():
		print("[P11] Karten-Overlay OK (N öffnet, Esc schließt ohne Pause)")
	else:
		_fail("Karten-Overlay/Esc-Priorität falsch")


func _check_pause_menu() -> void:
	Game.set_paused(true)
	var tabs := Game._pause_tabs
	if tabs == null or tabs.get_tab_count() != 4:
		_fail("Pause-Tabs fehlen")
		Game.set_paused(false)
		return
	# Phase 78 hat den Tab "Grafik" ergänzt.
	var names := "%s/%s/%s/%s" % [
		tabs.get_tab_title(0), tabs.get_tab_title(1), tabs.get_tab_title(2), tabs.get_tab_title(3)]
	if names == "Karte/Statistik/Einstellungen/Grafik":
		print("[P11] Pause-Tabs OK (%s)" % names)
	else:
		_fail("Pause-Tab-Namen falsch: %s" % names)
	if Game._full_map != null and Game._pause_stats != null:
		print("[P11] Pause-Karte + Statistik vorhanden")
	else:
		_fail("Pause-Karte/Statistik fehlt")
	# Einstellungen: Slider + Checkbox wirken und werden persistiert.
	Game._sens_slider.value = 0.004
	Game._invert_check.button_pressed = true
	var s := Game.get_settings()
	Game.mouse_sensitivity = 0.0022
	Game.invert_y = false
	Game.apply_settings(s)
	if absf(Game.mouse_sensitivity - 0.004) < 0.0001 and Game.invert_y:
		print("[P11] Einstellungen OK (Sensitivität + Invert-Y)")
	else:
		_fail("Einstellungen-Roundtrip falsch")
	Game.apply_settings({"mouse_sensitivity": 0.0022, "invert_y": false})
	Game.set_paused(false)


# ------------------------------------------------------------
# 2) KiezFon
# ------------------------------------------------------------

func _check_phone() -> void:
	_phone.open()
	if not (_phone.is_open() and _phone.visible and Game.input_blocked()):
		_fail("KiezFon öffnet nicht")
		return
	var buttons := _count_buttons(_phone._list)
	if buttons == StorySystem.CONTACTS.size():
		print("[P11] KiezFon-Kontakte OK (%d)" % buttons)
	else:
		_fail("Kontaktliste falsch: %d != %d" % [buttons, StorySystem.CONTACTS.size()])
	_phone._set_tab(1)
	var jobs := _count_buttons(_phone._list)
	# Phase 71: Fraktions-Aufträge erscheinen erst ab dem nötigen Kiez-Ruf
	# (bei neutralem Ruf sind es die 6 Basis-Aufträge).
	if jobs == Missions.get_available_catalog().size():
		print("[P11] KiezFon-Aufträge OK (%d)" % jobs)
	else:
		_fail("Auftragsliste falsch: %d" % jobs)
	# Auftrag direkt vom Handy annehmen (GTA5-Workflow).
	_phone._on_accept("delivery_turm")
	if Missions.get_active_id() == "delivery_turm" and not _phone.is_open():
		print("[P11] Auftragsannahme per Telefon OK")
	else:
		_fail("Telefon-Auftragsannahme falsch")
	Missions.abort_mission()
	# Uhr zeigt die Spielzeit (DayNight-Gruppe).
	var day := DayNight.new()
	_world.add_child(day)
	day.set_hour(14.5)
	_phone.open()
	_phone._update_clock()
	# Phase 21: Uhr zeigt Spielzeit + Tag/Jahreszeit → Zeit-Präfix prüfen.
	if _phone._clock_label.text.begins_with("14:30"):
		print("[P11] KiezFon-Uhr OK (14:30, + Tag/Jahreszeit)")
	else:
		_fail("KiezFon-Uhr falsch: %s" % _phone._clock_label.text)
	_phone.close()
	day.queue_free()


func _count_buttons(list: Node) -> int:
	var n := 0
	for ch in list.get_children():
		if ch is Button:
			n += 1
	return n


# ------------------------------------------------------------
# 3) Story-Ketten + Cutscene
# ------------------------------------------------------------

func _check_story() -> void:
	Game.story_progress = {}
	if _story.get_next_mission("murat") != "delivery_oberbaum":
		_fail("Story-Kapitel 1 falsch")
		return
	var prev_cam := get_viewport().get_camera_3d()
	_story.call_contact("murat")
	if not (_story.is_active() and Game.cutscene_active and Game.input_blocked()):
		_fail("Cutscene startet nicht")
		return
	var cam := _story.get_camera()
	if cam == null or not cam.is_current():
		_fail("Cutscene-Kamera nicht aktiv")
	else:
		print("[P11] Cutscene-Kamera OK (aktiv, fov %.0f)" % cam.fov)
	var count := _story.get_line_count()
	if count != 4:
		_fail("Briefing-Zeilen falsch: %d" % count)
	# Kamerafahrt: close-Shot liegt näher am Spieler als wide-Shot.
	var wide_dist := cam.global_position.distance_to(_player.global_position)
	_story.advance()
	_story._update_camera(1.0)
	var close_dist := cam.global_position.distance_to(_player.global_position)
	if close_dist < wide_dist:
		print("[P11] Kamerafahrt OK (wide %.1f m -> close %.1f m)" % [wide_dist, close_dist])
	else:
		_fail("Kamerafahrt falsch (%.1f -> %.1f)" % [wide_dist, close_dist])
	# Restliche Zeilen durchklicken -> Cutscene endet, Auftrag startet.
	while _story.is_active():
		_story.advance()
	if not Game.cutscene_active and Missions.get_active_id() == "delivery_oberbaum":
		print("[P11] Cutscene -> Auftrag OK (delivery_oberbaum)")
	else:
		_fail("Cutscene-Abschluss falsch")
	if get_viewport().get_camera_3d() == prev_cam:
		print("[P11] Kamera-Rückgabe OK")
	else:
		_fail("Kamera nicht zurückgegeben")
	# Abschluss treibt die Kette: Kapitel 2 wird frei.
	_story._on_mission_completed("delivery_oberbaum")
	if _story.get_chapter("murat") == 1 and _story.get_next_mission("murat") == "target_rathaus":
		print("[P11] Story-Fortschritt OK (Kapitel 2 = target_rathaus)")
	else:
		_fail("Story-Fortschritt falsch")
	_story._on_mission_completed("target_rathaus")
	if _story.get_next_mission("murat") == "":
		print("[P11] Story-Kette abgeschlossen OK")
	else:
		_fail("Kette nicht abgeschlossen")
	# Services: Kalle liefert einen Wagen, BVG gibt einen Hinweis.
	Game.money = 5000
	_story.call_contact("kalle")
	var delivered := false
	for n in get_tree().get_nodes_in_group("vehicle"):
		var v := n as SandboxVehicle
		if v != null and v.vehicle_id == "personal":
			delivered = true
	if delivered and Game.money == 5000 - VehicleTuning.DELIVERY_PRICE:
		print("[P11] Kalle-Wagenlieferung OK (%d €)" % VehicleTuning.DELIVERY_PRICE)
	else:
		_fail("Wagenlieferung falsch")
	Missions.abort_mission()


# ------------------------------------------------------------
# 4) Tuning-Werkstatt (POI + Upgrades)
# ------------------------------------------------------------

func _check_workshop_poi() -> void:
	var shops := 0
	for p in BerlinPOI.CATALOG:
		if int(p["type"]) == BerlinPOI.Type.WERKSTATT:
			shops += 1
	if shops < 2:
		_fail("Zu wenige Werkstatt-POIs: %d" % shops)
		return
	if BerlinMap.MAP_VERSION < 9:
		_fail("MAP_VERSION zu alt (Cache würde Werkstätten überbauen)")
	var p := BerlinPOI.by_id("werkstatt_kreuzberg")
	if BerlinPOI.type_name(int(p["type"])) != "Tuning-Werkstatt" or MatLib.get_mat("poi_cyan") == null:
		_fail("Werkstatt-Typ/Material fehlt")
	var shell := POIBuilder.build_shell(p)
	var interior := POIBuilder.build_interior(p)
	add_child(shell)
	add_child(interior)
	var meshes := interior.find_children("*", "MeshInstance3D", true, false).size()
	var sp := interior.find_child("ServicePoint", true, false) as POIServicePoint
	if meshes <= 10 and sp != null and sp.poi_id == "werkstatt_kreuzberg" and sp.collision_layer == 32:
		print("[P11] Werkstatt-Innenraum OK (%d Meshes, Tresen Layer 32)" % meshes)
	else:
		_fail("Werkstatt-Innenraum falsch (Meshes %d)" % meshes)
	if sp != null and sp.get_interact_hint().contains("Kiez-Customs"):
		print("[P11] Werkstatt-Hinweis OK")
	else:
		_fail("Werkstatt-Hinweis falsch")
	shell.queue_free()
	interior.queue_free()
	# Chunk-Räumung: MAP_VERSION 9 muss die Werkstatt-Fläche freihalten.
	var wp: Vector3 = p["pos"]
	var coord := Vector2i(int(floor(wp.x / WorldChunk.CHUNK_SIZE)), int(floor(wp.z / WorldChunk.CHUNK_SIZE)))
	var chunk := ChunkGenerator.generate(coord)
	var r := BerlinPOI.clear_radius(p)
	var clear := true
	for i in chunk.building_count():
		var b := i * 8
		if absf(chunk.buildings[b] - wp.x) <= r and absf(chunk.buildings[b + 1] - wp.z) <= r:
			clear = false
	if clear:
		print("[P11] Werkstatt-Fläche frei OK (Chunk %s)" % str(coord))
	else:
		_fail("Gebäude auf Werkstatt-Fläche")


func _check_tuning() -> void:
	Game.money = 8000
	_car = SandboxVehicle.new()
	_car.vehicle_id = "test_wagen"
	_world.add_child(_car)
	var p := BerlinPOI.by_id("werkstatt_kreuzberg")
	_car.global_position = (p["pos"] as Vector3) + Vector3(0, 1.0, -6.0)
	_tuning.open_for("werkstatt_kreuzberg")
	if not (_tuning.is_open() and Game.input_blocked()):
		_fail("Tuning-Menü öffnet nicht")
		return
	if _tuning.get_target_car() != _car:
		_fail("Tuning findet den Wagen nicht")
		return
	var base_mass := _car.mass
	var money0 := Game.money
	var price := _tuning.engine_price()
	if not _tuning.buy_engine() or _car.engine_level != 1 or Game.money != money0 - price:
		_fail("Motor-Kauf falsch")
	else:
		print("[P11] Motor-Tuning OK (Stufe 1, %d €)" % price)
	if not _tuning.buy_armor() or _car.armor_level != 1 or _car.mass <= base_mass:
		_fail("Panzerung falsch")
	else:
		print("[P11] Panzerung OK (Masse %.0f -> %.0f kg)" % [base_mass, _car.mass])
	var col: Color = VehicleTuning.PAINTS[0][1]
	if not _tuning.buy_paint(col) or _car.paint_color != col:
		_fail("Lackierung falsch")
	else:
		print("[P11] Lackierung OK (%s)" % str(VehicleTuning.PAINTS[0][0]))
	# Zu wenig Geld -> Kauf schlägt fehl, Stufe bleibt.
	Game.money = 0
	var lvl := _car.engine_level
	if _tuning.buy_engine() or _car.engine_level != lvl:
		_fail("Kauf ohne Geld wurde erlaubt")
	else:
		print("[P11] Geldprüfung OK (kein Kauf ohne Kohle)")
	Game.money = 8000
	# Maximalstufen: Preis 0, kein weiterer Kauf.
	_car.set_engine_level(3)
	_car.set_armor_level(2)
	if _tuning.engine_price() == 0 and _tuning.armor_price() == 0:
		print("[P11] Upgrade-Maximum OK (3/2)")
	else:
		_fail("Upgrade-Maximum falsch")
	_tuning.close()
	if not Game.input_blocked():
		print("[P11] Tuning-Menü schließt OK")
	else:
		_fail("Tuning-Menü blockiert weiter")


# ------------------------------------------------------------
# 5) Persistenz
# ------------------------------------------------------------

func _check_persistence() -> void:
	Game.money = 4321
	Game.story_progress = {"murat": 2, "jenny": 1}
	Game.vehicle_upgrades = {"test_wagen": {"engine": 2, "armor": 1, "paint": [0.9, 0.1, 0.1]}}
	Game.save_game()
	Game.story_progress = {}
	Game.vehicle_upgrades = {}
	_car.set_engine_level(0)
	_car.set_armor_level(0)
	if not Game.load_game():
		_fail("Laden fehlgeschlagen")
		return
	var paint_ok := absf(_car.paint_color.r - 0.9) < 0.01
	if Game.money == 4321 and _story.get_chapter("murat") == 2 and _story.get_chapter("jenny") == 1 \
			and _car.engine_level == 2 and _car.armor_level == 1 and paint_ok:
		print("[P11] Persistenz OK (Story 2/1, Wagen Motor 2 / Panzerung 1 / Lack)")
	else:
		_fail("Persistenz falsch (Story %d, Motor %d)" % [_story.get_chapter("murat"), _car.engine_level])
	# Einstellungen überleben ebenfalls.
	Game.mouse_sensitivity = 0.005
	Game.save_game()
	Game.mouse_sensitivity = 0.0022
	Game.load_game()
	if absf(Game.mouse_sensitivity - 0.005) < 0.0001:
		print("[P11] Einstellungs-Persistenz OK")
	else:
		_fail("Einstellungen nicht gespeichert")


func _finish() -> void:
	if FileAccess.file_exists(Game.SAVE_PATH):
		DirAccess.remove_absolute(Game.SAVE_PATH)
	if _failures.is_empty():
		print("[P11] PASS — alle Checks bestanden (0 Fehler)")
		get_tree().quit(0)
	else:
		print("[P11] FAIL — %d Fehler" % _failures.size())
		get_tree().quit(1)
