extends Node
## ============================================================
## Phase-10-Headless-Test: GTA5-Vollausbau.
## Grafik (Fassaden-Texturen/Normal/Emission, Tag/Nacht, Himmel),
## GTA5-HUD (Minimap links, 5 Sterne, Waffen-HUD, Mission-Passed),
## Waffenrad + Locker, benutzbare Bahnen (Einsteigen/Fahrt/Aussteigen),
## Gang-Rekrutierung (max 3, Folgen, Ziel, Entlassen), Persistenz.
## Start: godot --headless --path . res://tests/phase10_test.tscn
## ============================================================

var _frames: int = 0
var _world: Node = null
var _player: PlayerController = null
var _day: DayNight = null
var _transit: TransitSystem = null
var _gang: GangSystem = null
var _wheel: WeaponWheel = null
var _pool: NpcPool = null
var _failures: Array[String] = []


func _ready() -> void:
	print("[P10] Lade Safehouse-Szene …")
	_world = load("res://scenes/world/safehouse.tscn").instantiate()
	add_child(_world)


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P10] FAIL: ", msg)


func _process(_delta: float) -> void:
	_frames += 1
	match _frames:
		20: _setup_and_graphics()
		30: _check_hud()
		40: _check_weapon_wheel()
		50: _check_transit()
		55: _check_transit_teardown()
		60: _check_gang()
		70: _check_persistence()
		80: _finish()


func _setup_and_graphics() -> void:
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	if _player == null:
		_fail("Kein Spieler")
		return
	_day = DayNight.new()
	_world.add_child(_day)
	_transit = TransitSystem.new()
	_world.add_child(_transit)
	_gang = GangSystem.new()
	_world.add_child(_gang)
	_wheel = WeaponWheel.new()
	_world.add_child(_wheel)
	_pool = NpcPool.new()
	_world.add_child(_pool)
	# Fassaden-Texturen: Albedo + Normal + Emission vorhanden.
	var facade: StandardMaterial3D = MatLib.get_mat("facade_alt")
	if facade.albedo_texture != null and facade.normal_enabled and facade.emission_enabled:
		print("[P10] Fassaden-Textur OK (Albedo + Normal + Emission)")
	else:
		_fail("Fassaden-Textur unvollständig")
	# Tag/Nacht: Mittag hell, Nacht dunkel + Fenster leuchten.
	_day.set_hour(12.0)
	var day_energy := _day.get_sun().light_energy
	var day_night := _day.is_night()
	_day.set_hour(23.0)
	var night_energy := _day.get_sun().light_energy
	var night_on := _day.is_night()
	var glow: float = (MatLib.get_mat("facade_alt") as StandardMaterial3D).emission_energy_multiplier
	if day_energy > night_energy and not day_night and night_on and glow > 0.0:
		print("[P10] Tag/Nacht OK (Sonne %.2f->%.2f, Nacht-Fenster leuchten)" % [day_energy, night_energy])
	else:
		_fail("Tag/Nacht falsch (day=%.2f night=%.2f glow=%.1f)" % [day_energy, night_energy, glow])
	# Himmel: ProceduralSky statt BG_COLOR.
	var env := _find_env()
	if env != null and env.background_mode == Environment.BG_SKY:
		print("[P10] Prozeduraler Himmel OK (BG_SKY)")
	else:
		_fail("Himmel nicht BG_SKY")
	_day.set_hour(9.0)


func _find_env() -> Environment:
	for we in _world.find_children("*", "WorldEnvironment", true, false):
		return (we as WorldEnvironment).environment
	return null


func _check_hud() -> void:
	# Minimap unten links (GTA5).
	var mm := Missions._minimap
	if mm != null and mm.anchor_left == 0.0 and mm.anchor_top == 1.0 and mm.position.x < 100:
		print("[P10] Minimap unten links OK (anchor bottom-left, x=%.0f)" % mm.position.x)
	else:
		_fail("Minimap-Position nicht GTA5")
	# 5 Sterne (auch bei Wanted 0 sichtbar, grau).
	Game.add_crime(45.0)
	if Game._wanted_label.text.length() == 5 and Game.wanted_level >= 2:
		print("[P10] Wanted 5-Sterne OK (%s)" % Game._wanted_label.text)
	else:
		_fail("Wanted-Sterne falsch")
	Game.clear_wanted()
	# Waffen-HUD zeigt Munition.
	Game._update_weapon_hud()
	if Game._weapon_label.text.contains("/"):
		print("[P10] Waffen-HUD OK (%s)" % Game._weapon_label.text)
	else:
		_fail("Waffen-HUD leer")
	# Mission-Passed-Screen.
	Game.show_mission_passed("Test-Auftrag", "+€ 500")
	if Game._passed_layer.visible and Game._passed_title.text == "AUFTRAG ERLEDIGT":
		print("[P10] Mission-Passed-Screen OK")
	else:
		_fail("Mission-Passed fehlt")
	Game._passed_timer = 0.0
	Game._passed_layer.visible = false


func _check_weapon_wheel() -> void:
	# Locker hat die Default-Pistole (aus Setup) + eine zweite Waffe.
	Game.store_weapon(ModuleLibrary.build_manipulator())
	if Game.weapon_locker.size() < 2:
		_fail("Waffen-Locker zu klein (%d)" % Game.weapon_locker.size())
		return
	var wheel_press := InputEventJoypadButton.new()
	wheel_press.button_index = JOY_BUTTON_LEFT_SHOULDER
	wheel_press.pressed = true
	_wheel._unhandled_input(wheel_press)
	Input.action_press("look_right")
	_wheel._process(1.0 / 60.0)
	var controller_selected := _wheel._selection >= 0 and _wheel._controller_mode
	Input.action_release("look_right")
	var wheel_release := InputEventJoypadButton.new()
	wheel_release.button_index = JOY_BUTTON_LEFT_SHOULDER
	wheel_release.pressed = false
	_wheel._unhandled_input(wheel_release)
	var controller_closed := not _wheel.is_active() and not Game.weapon_wheel_active
	var original_wheel_events: Array[InputEvent] = []
	for input_event in InputMap.action_get_events(&"weapon_wheel"):
		if input_event is InputEventJoypadButton or input_event is InputEventJoypadMotion:
			original_wheel_events.append(input_event.duplicate())
	for input_event in InputMap.action_get_events(&"weapon_wheel").duplicate():
		if input_event is InputEventJoypadButton or input_event is InputEventJoypadMotion:
			InputMap.action_erase_event(&"weapon_wheel", input_event)
	var wheel_axis_binding := InputEventJoypadMotion.new()
	wheel_axis_binding.axis = JOY_AXIS_RIGHT_X
	wheel_axis_binding.axis_value = 1.0
	wheel_axis_binding.device = -1
	InputMap.action_add_event(&"weapon_wheel", wheel_axis_binding)
	var wheel_axis_press := InputEventJoypadMotion.new()
	wheel_axis_press.axis = JOY_AXIS_RIGHT_X
	wheel_axis_press.axis_value = 1.0
	wheel_axis_press.device = 2
	_wheel._unhandled_input(wheel_axis_press)
	var axis_controller_open := _wheel.is_active() and _wheel._controller_mode
	_wheel.force_select(1)
	Gamepad._input(wheel_axis_press)
	_wheel._unhandled_input(wheel_axis_press)
	var axis_hold_preserves_selection := _wheel.is_active() and _wheel._selection == 1
	Gamepad.joypad_status_changed.emit(1, false, false, "Unrelated controller")
	var unrelated_disconnect_ignored := _wheel.is_active()
	Gamepad.joypad_status_changed.emit(2, false, false, "Active controller")
	var unplug_closed := not _wheel.is_active() and not Game.weapon_wheel_active
	_wheel._close(false)
	for input_event in InputMap.action_get_events(&"weapon_wheel").duplicate():
		if input_event is InputEventJoypadButton or input_event is InputEventJoypadMotion:
			InputMap.action_erase_event(&"weapon_wheel", input_event)
	for input_event in original_wheel_events:
		InputMap.action_add_event(&"weapon_wheel", input_event)
	Gamepad.joypad_binding_changed.emit(&"weapon_wheel")
	if controller_selected and controller_closed and axis_controller_open \
		and axis_hold_preserves_selection and unrelated_disconnect_ignored and unplug_closed:
		print("[P10] Waffenrad: Taste/Achse halten, Auswahl, Loslassen + Hotplug-Abbruch OK")
	else:
		_fail("Waffenrad-Controllerpfad fehlerhaft (selection=" + str(controller_selected) \
			+ " released=" + str(controller_closed) + " axis_open=" + str(axis_controller_open) \
			+ " hold_selection=" + str(axis_hold_preserves_selection) \
			+ " unrelated_ignored=" + str(unrelated_disconnect_ignored) \
			+ " unplug_closed=" + str(unplug_closed) + ")")
	_wheel._open()
	if not _wheel.is_active() or not Game.weapon_wheel_active or _wheel.get_item_count() < 3:
		_fail("Waffenrad öffnet nicht (items=%d)" % _wheel.get_item_count())
		return
	# Slot 1 = erste Locker-Waffe ausrüsten.
	_wheel.force_select(1)
	_wheel._close(true)
	var w := _player.get_weapon_system().get_weapon()
	if w != null and not Game.weapon_wheel_active:
		print("[P10] Waffenrad OK (Slot 1 → %s, Rad zu)" % w.display_name)
	else:
		_fail("Waffenrad-Ausrüstung falsch")
	# Slot 0 = Fäuste.
	_wheel._open()
	_wheel.force_select(0)
	_wheel._close(true)
	if _player.get_weapon_system().get_weapon() == null:
		print("[P10] Fäuste-Slot OK (Waffe abgelegt)")
	else:
		_fail("Fäuste-Slot falsch")
	# Wieder Pistole ausrüsten für Folge-Tests.
	_player.get_weapon_system().equip(ModuleLibrary.build_default_pistol())


func _check_transit() -> void:
	Game.money = 100
	if not _transit.is_stopped("U8"):
		_transit.force_arrive("U8")
	_transit.board("U8")
	if not _transit.is_riding() or not Game.transit_riding or Game.money != 96:
		_fail("Einsteigen falsch (riding=%s money=%d)" % [_transit.is_riding(), Game.money])
		return
	print("[P10] Einsteigen OK (U8, −€4, Fahrt-Flag)")
	var player_body := _player.get_body_mesh()
	var entry_transition := player_body != null and player_body.is_vehicle_transition_active()
	if entry_transition != _player.is_interaction_locked():
		_fail("U8-Einstiegsanimation und Eingabe-Lock nicht synchron")
		return
	_transit.alight()
	if not _transit.is_riding() or not Game.transit_riding:
		_fail("Sofortiges Aussteigen unterbrach den U8-Einstiegsübergang")
		return
	_transit._advance_player_transition(0.6)
	if _player.is_interaction_locked():
		_fail("U8-Einstiegs-Lock wurde nicht beendet")
		return
	# Train's four double-leaf doors per side share the route stop state.
	var train := _transit.get_train("U8")
	var train_door := train.get_node_or_null("TransitDoor") as TransitDoor
	if train_door == null:
		_fail("U8 TransitDoor-Node fehlt")
		return
	if train_door.get_panel_instance_count() != 16 or not train_door.is_open():
		_fail("U8-Schiebetüren nicht bereit (panels=%d open=%s ratio=%.2f)" % [
			train_door.get_panel_instance_count(), train_door.is_open(), train_door.get_open_ratio(),
		])
		return
	# Fahrt: Zug bewegen, Spieler wird gekoppelt.
	train.global_position = Vector3(200, 0.1, 300)
	_transit._physics_process(0.1)
	var coupled := _player.global_position.distance_to(train.global_position) < 3.0
	# Aussteigen am Halt.
	_transit.force_arrive("U8")
	_transit.alight()
	if coupled and not _transit.is_riding() and not Game.transit_riding:
		print("[P10] Fahrt + Aussteigen OK (Spieler gekoppelt, am Halt raus)")
	else:
		_fail("Fahrt/Aussteigen falsch (coupled=%s riding=%s)" % [coupled, _transit.is_riding()])
	var exit_transition := player_body != null and player_body.is_vehicle_transition_active()
	if exit_transition != _player.is_interaction_locked():
		_fail("U8-Ausstiegsanimation und Eingabe-Lock nicht synchron")
		return
	_transit._advance_player_transition(0.6)
	if _player.is_interaction_locked():
		_fail("U8-Ausstiegs-Lock wurde nicht beendet")
		return
	# Abfahrt schließt die visuelle Tür und entzieht den Interaktions-Layer sofort.
	_transit.depart("U8")
	if train_door.is_open() or train_door.collision_layer != 0:
		_fail("U8-Tür-Interlock muss beim Abfahren sofort schließen")
	_transit.force_arrive("U8")
	# Zu wenig Geld → kein Einsteigen.
	Game.money = 0
	_transit.force_arrive("U8")
	_transit.board("U8")
	if not _transit.is_riding():
		print("[P10] Fahrpreis-Sperre OK (€0 → kein Einstieg)")
	else:
		_fail("Fahrpreis-Sperre fehlt")
		Game.transit_riding = false
	Game.money = 500


func _check_transit_teardown() -> void:
	Game.money = 100
	_transit.force_arrive("U8")
	_transit.board("U8")
	if not _transit.is_riding() or not Game.transit_riding:
		_fail("Transit-Teardown-Test konnte nicht einsteigen")
		return
	var death_position := _player.global_position
	_player._player_dead = true
	_transit._physics_process(0.01)
	_player._player_dead = false
	if _transit.is_riding() or Game.transit_riding:
		_fail("Zug hielt die Fahrt trotz Tod aktiv")
		return
	if _player.global_position.distance_to(death_position) > 0.01:
		_fail("Zug koppelte den Spieler nach dem Tod weiter an")
		return
	print("[P10] Tod löst Fahrt und Kopplung vor dem Respawn")
	_transit.force_arrive("U8")
	_transit.board("U8")
	if not _transit.is_riding() or not Game.transit_riding:
		_fail("Transit-Teardown-Test konnte nach Todestest nicht erneut einsteigen")
		return
	_transit.queue_free()
	await get_tree().process_frame
	if (
		Game.transit_riding
		or _player.is_interaction_locked()
		or not _player.visible
		or _player.process_mode != Node.PROCESS_MODE_INHERIT
	):
		_fail("Transit-Teardown hinterließ Player im gesperrten/unsichtbaren Zustand")
		return
	_transit = null
	print("[P10] Transit-Teardown OK (Spieler und Fahrt-Flag wiederhergestellt)")


func _check_gang_axis_repeat() -> bool:
	var camera := _player.get_camera()
	if camera == null:
		return false
	var direction := -camera.global_transform.basis.z
	var target := _pool.spawn_npc(camera.global_position + direction * 4.0 - Vector3.UP, false)
	if target == null:
		return false
	_pool.release(target)
	target.set_process(false)
	target.set_physics_process(false)
	await get_tree().physics_frame
	if _gang._aimed_npc() != target:
		target.queue_free()
		return false
	var original_events: Array[InputEvent] = []
	for input_event in InputMap.action_get_events(&"gang_recruit"):
		if input_event is InputEventJoypadButton or input_event is InputEventJoypadMotion:
			original_events.append(input_event.duplicate())
	for input_event in InputMap.action_get_events(&"gang_recruit").duplicate():
		if input_event is InputEventJoypadButton or input_event is InputEventJoypadMotion:
			InputMap.action_erase_event(&"gang_recruit", input_event)
	var axis_binding := InputEventJoypadMotion.new()
	axis_binding.axis = JOY_AXIS_RIGHT_X
	axis_binding.axis_value = 1.0
	axis_binding.device = -1
	InputMap.action_add_event(&"gang_recruit", axis_binding)
	Gamepad.joypad_binding_changed.emit(&"gang_recruit")
	var axis_input := InputEventJoypadMotion.new()
	axis_input.axis = JOY_AXIS_RIGHT_X
	axis_input.axis_value = 1.0
	var neutral := axis_input.duplicate() as InputEventJoypadMotion
	neutral.axis_value = 0.0
	Gamepad._input(neutral)
	Gamepad._input(axis_input)
	_gang._unhandled_input(axis_input)
	var recruited_once := target.is_gang and _gang.get_member_count() == 1
	Gamepad._input(axis_input)
	_gang._unhandled_input(axis_input)
	var repeat_suppressed := target.is_gang and _gang.get_member_count() == 1
	var repress_works := false
	if repeat_suppressed:
		Gamepad._input(neutral)
		Gamepad._input(axis_input)
		_gang._unhandled_input(axis_input)
		repress_works = not target.is_gang and _gang.get_member_count() == 0
	Gamepad._input(neutral)
	for input_event in InputMap.action_get_events(&"gang_recruit").duplicate():
		if input_event is InputEventJoypadButton or input_event is InputEventJoypadMotion:
			InputMap.action_erase_event(&"gang_recruit", input_event)
	for input_event in original_events:
		InputMap.action_add_event(&"gang_recruit", input_event)
	Gamepad.joypad_binding_changed.emit(&"gang_recruit")
	if is_instance_valid(target) and not target.is_queued_for_deletion():
		target.queue_free()
	return recruited_once and repeat_suppressed and repress_works


func _check_gang() -> void:
	var gang_axis_ok: bool = await _check_gang_axis_repeat()
	if not gang_axis_ok:
		_fail("Gang-Rekrutierung toggelt bei gehaltenem Axis-Press mehrfach")
		return
	# 3 Zivilisten spawnen und rekrutieren.
	var npcs: Array[NpcAI] = []
	for i in 3:
		var n := _pool.spawn_npc(_player.global_position + Vector3(3.0 + float(i) * 2.0, 0.1, 3.0), false)
		npcs.append(n)
	for n in npcs:
		_gang.recruit(n)
	if _gang.get_member_count() == 3:
		print("[P10] Gang rekrutiert OK (3/3)")
	else:
		_fail("Gang nicht 3/3 (%d)" % _gang.get_member_count())
	# Alle sind Gang-Mitglieder im FOLLOW-Modus + Besitz beim GangSystem.
	var all_ok := true
	for n in npcs:
		if not n.is_gang or n.state != NpcAI.State.FOLLOW or n.get_parent() != _gang:
			all_ok = false
	if all_ok:
		print("[P10] Gang-Besitz + FOLLOW OK (aus Pool gelöst)")
	else:
		_fail("Gang-Besitz/Modus falsch")
	# 4. Rekrutierung wird abgelehnt (Cap 3).
	var extra := _pool.spawn_npc(_player.global_position + Vector3(12, 0.1, 3), false)
	_gang.recruit(extra)
	if _gang.get_member_count() == 3:
		print("[P10] Gang-Cap OK (4. abgelehnt)")
	else:
		_fail("Gang-Cap überschritten")
	# Gemeinsames Ziel: Polizei bei Wanted.
	var cop := _pool.spawn_npc(_player.global_position + Vector3(8, 0.1, 8), true)
	Game.add_crime(40.0)
	_gang._update_targets()
	if npcs[0].gang_target == cop:
		print("[P10] Gang-Ziel OK (fokussiert Polizei bei Wanted)")
	else:
		_fail("Gang-Ziel falsch")
	Game.clear_wanted()
	# Entlassen.
	_gang.dismiss(npcs[0])
	if _gang.get_member_count() == 2:
		print("[P10] Entlassen OK (2/3)")
	else:
		_fail("Entlassen falsch")


func _check_persistence() -> void:
	Game.money = 650
	Game.playtime = 123.0
	Game.store_weapon(ModuleLibrary.build_default_pistol())
	var locker_size := Game.weapon_locker.size()
	Game.save_game()
	Game.weapon_locker = []
	Game.playtime = 0.0
	if Game.load_game() and Game.weapon_locker.size() == locker_size and Game.playtime == 123.0 and Game.money == 650:
		print("[P10] Persistenz OK (Locker %d, Spielzeit, Geld)" % locker_size)
	else:
		_fail("Persistenz falsch")


func _finish() -> void:
	if FileAccess.file_exists(Game.SAVE_PATH):
		DirAccess.remove_absolute(Game.SAVE_PATH)
	if _failures.is_empty():
		print("[P10] PASS — alle Checks bestanden (0 Fehler)")
		get_tree().quit(0)
	else:
		print("[P10] FAIL — %d Fehler" % _failures.size())
		get_tree().quit(1)
