extends Node
## ============================================================
## Phase-8-Headless-Test: Auftragskatalog (fest), Menü/Minimap,
## Lieferung/Ziel/Sabotage/Flucht-Objektive, Belohnungen, Persistenz.
## Start: godot --headless --path . res://tests/phase8_test.tscn
## ============================================================

var _frames: int = 0
var _world: Node = null
var _player: PlayerController = null
var _failures: Array[String] = []


func _ready() -> void:
	print("[P8] Lade Safehouse-Szene …")
	_world = load("res://scenes/world/safehouse.tscn").instantiate()
	add_child(_world)


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P8] FAIL: ", msg)


func _process(_delta: float) -> void:
	_frames += 1
	match _frames:
		20: _check_catalog_menu()
		30: _check_delivery()
		40: _check_target()
		50: _check_sabotage()
		60: _check_escape()
		65: _check_route_delivery()
		70: _check_persistence()
		80: _finish()


func _check_catalog_menu() -> void:
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	if _player == null:
		_fail("Kein Spieler")
		return
	var cat := Missions.get_catalog()
	if cat.size() >= 6:
		print("[P8] Auftragskatalog OK (%d feste Aufträge)" % cat.size())
	else:
		_fail("Katalog zu klein (%d)" % cat.size())
	var m := Missions._find_mission("delivery_oberbaum")
	if m.get("pos", Vector3.ZERO) == Vector3(430, 0, 210):
		print("[P8] Feste Auftragsorte OK (Oberbaumbrücke)")
	else:
		_fail("Auftragsort nicht fest")
	if Missions._minimap != null:
		print("[P8] Berlin-Minimap OK (Control vorhanden)")
	else:
		_fail("Minimap fehlt")
	Game.mission_menu_active = true
	Missions._sync_menu()
	var opened := Missions._menu.visible
	Game.mission_menu_active = false
	Missions._sync_menu()
	var closed := not Missions._menu.visible
	if opened and closed:
		print("[P8] Auftragsmenü OK (M togglet, Esc schließt)")
	else:
		_fail("Menü togglet nicht")


func _check_delivery() -> void:
	var before := int(Game.components.get("scrap_metal", 0))
	Missions.accept_mission("delivery_oberbaum")
	if Missions.get_active_id() != "delivery_oberbaum":
		_fail("Lieferung nicht aktiv")
		return
	var v := SandboxVehicle.new()
	v.position = _player.global_position + Vector3(3, 0.6, 0)
	_world.add_child(v)
	v.on_interact(_player)
	v.global_position = Vector3(430, 0.6, 210)
	Missions.force_tick()
	if Missions.completed.has("delivery_oberbaum") and Missions.get_active_id() == "":
		print("[P8] Lieferauftrag OK (Fahrzeug am Ziel)")
	else:
		_fail("Lieferauftrag nicht abgeschlossen")
	if int(Game.components.get("scrap_metal", 0)) >= before + 4:
		print("[P8] Belohnung OK (Schrott +4)")
	else:
		_fail("Belohnung nicht gutgeschrieben")
	v._exit()
	v.queue_free()
	_player.global_position = Vector3(2, 0.2, 6)
	_player.velocity = Vector3.ZERO


func _check_target() -> void:
	Missions.accept_mission("target_rathaus")
	if Missions._target == null:
		_fail("Ziel-NPC nicht gespawnt")
		return
	Missions._target.apply_damage(200.0, Missions._target.global_position + Vector3.UP, Vector3.FORWARD, "bullet", false)
	Missions.force_tick()
	if Missions.completed.has("target_rathaus"):
		print("[P8] Zielauftrag OK (NPC ausgeschaltet)")
	else:
		_fail("Zielauftrag nicht abgeschlossen")


func _check_sabotage() -> void:
	Missions.accept_mission("sabotage_schoeneweide")
	if Missions._bottles.size() != 3:
		_fail("Sabotage flascht Anzahl (%d)" % Missions._bottles.size())
		return
	for b in Missions._bottles:
		b.apply_damage(200.0, b.global_position + Vector3.UP * 0.3, Vector3.FORWARD, "bullet", false)
	Missions.force_tick()
	if Missions.completed.has("sabotage_schoeneweide"):
		print("[P8] Sabotage-Auftrag OK (3 Gasflaschen gesprengt)")
	else:
		_fail("Sabotage nicht abgeschlossen")


func _check_escape() -> void:
	Missions.accept_mission("escape_safehouse")
	if Game.wanted_level < 3:
		_fail("Flucht startet nicht mit Wanted (Level %d)" % Game.wanted_level)
		return
	Game.wanted_heat = 0.0
	Game.wanted_level = 0
	_player.global_position = Vector3(0, 0.2, 0)
	_player.velocity = Vector3.ZERO
	Missions.force_tick()
	if Missions.completed.has("escape_safehouse"):
		print("[P8] Flucht-Auftrag OK (Wanted 0 + Safehouse erreicht)")
	else:
		_fail("Flucht nicht abgeschlossen")


func _check_route_delivery() -> void:
	Missions.accept_mission("delivery_berlin_route")
	var route: Array = Missions._active.get("route", [])
	if route.size() != 3:
		_fail("Kurierroute muss drei Halte besitzen")
		return
	Missions.accept_mission("target_rathaus")
	var active_mission_preserved := Missions.get_active_id() == "delivery_berlin_route" and Missions._route_index == 0
	if not active_mission_preserved:
		_fail("Annahme eines Folgeauftrags darf die aktive Route nicht überschreiben")
	var target_entry_disabled := false
	for child in Missions._menu_list.get_children():
		if child is Button and child.text.contains("Schulden eintreiben") and child.disabled:
			target_entry_disabled = true
	if not target_entry_disabled:
		_fail("Missionsmenü muss Folgeaufträge während eines aktiven Auftrags sperren")
	var v := SandboxVehicle.new()
	v.position = _player.global_position + Vector3(3, 0.6, 0)
	_world.add_child(v)
	v.on_interact(_player)
	v.global_position = route[0]
	Missions.force_tick()
	var first_stop_ok := Missions.get_active_id() == "delivery_berlin_route" and Missions._route_index == 1
	v.global_position = route[2]
	Missions.force_tick()
	var cannot_skip := Missions._route_index == 1
	v.global_position = route[1]
	Missions.force_tick()
	var second_stop_ok := Missions._route_index == 2
	if first_stop_ok and cannot_skip and second_stop_ok:
		print("[P8] Mehrstopp-Kurierroute OK (Reihenfolge wird erzwungen)")
	else:
		_fail("Kurierroute übersprungen oder Haltefolge fehlerhaft")
	v._exit()
	v.queue_free()
	_player.global_position = Vector3(2, 0.2, 6)
	_player.velocity = Vector3.ZERO


func _check_persistence() -> void:
	var done_before := Missions.get_completed_count()
	Game.save_game()
	Missions.abort_mission()
	Missions.completed.clear()
	if not Game.load_game():
		_fail("Load_game fehlgeschlagen")
		return
	if Missions.get_active_id() == "delivery_berlin_route" and Missions._route_index == 2 and Missions.get_completed_count() == done_before:
		print("[P8] Auftrags-Persistenz OK (Mehrstopp-Fortschritt + abgeschlossen restauriert)")
	else:
		_fail("Auftrags-Persistenz fehlerhaft (active=%s route=%d done=%d/%d)" % [Missions.get_active_id(), Missions._route_index, Missions.get_completed_count(), done_before])
		return
	var route: Array = Missions._active.get("route", [])
	var v := SandboxVehicle.new()
	v.position = _player.global_position + Vector3(3, 0.6, 0)
	_world.add_child(v)
	v.on_interact(_player)
	v.global_position = route[2]
	Missions.force_tick()
	if Missions.completed.has("delivery_berlin_route") and Missions.get_active_id() == "":
		print("[P8] Kurierroute nach Load abgeschlossen")
	else:
		_fail("Letzter Routenhalt schließt Auftrag nach Load nicht ab")
	v._exit()
	v.queue_free()
	_player.global_position = Vector3(2, 0.2, 6)
	_player.velocity = Vector3.ZERO


func _finish() -> void:
	if FileAccess.file_exists(Game.SAVE_PATH):
		DirAccess.remove_absolute(Game.SAVE_PATH)
	if _failures.is_empty():
		print("[P8] PASS — Alle Phase-8-Checks grün (Katalog, Menü/Minimap, 4 Auftragstypen, Persistenz)")
		get_tree().quit(0)
	else:
		print("[P8] FAIL — %d Fehler: %s" % [_failures.size(), "; ".join(_failures)])
		get_tree().quit(1)
