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
var _utility_wheel: UtilityWheel = null
var _utility_cam_before: int = 0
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
		35: _check_vehicle_camera_look()
		36: _check_gamepad_service()
		37: _check_utility_wheel()
		39: _check_utility_wheel_dispatch()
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
	_utility_wheel = get_tree().get_first_node_in_group("utility_wheel") as UtilityWheel
	# Dieser Test lädt das Safehouse direkt statt der World-Root-Szene,
	# die den UtilityWheel im eigentlichen Spiel erzeugt.
	if _utility_wheel == null:
		_utility_wheel = UtilityWheel.new()
		add_child(_utility_wheel)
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
	var mission_ui := get_node("/root/Missions")
	Game.mission_menu_active = true
	mission_ui.call("_sync_menu")
	var mission_focus := get_viewport().gui_get_focus_owner()
	var mission_list := mission_ui.get("_menu_list") as VBoxContainer
	var mission_focus_ok := mission_list != null and mission_list.get_children().has(mission_focus)
	Game.mission_menu_active = false
	mission_ui.call("_sync_menu")
	if mission_focus_ok:
		print("[P11] Missionsmenü setzt Startfokus")
	else:
		_fail("Missionsmenü setzt keinen Fokus auf die Auftragsliste")
	_check_mission_menu_hint(mission_ui)
	print("[P11] Autoloads OK (Story/Phone/Tuning/FullMap)")
	_check_controller_input_map()


func _check_mission_menu_hint(mission_ui: MissionSystem) -> void:
	var hint := mission_ui.get("_menu_hint") as Label
	if hint == null:
		_fail("Missionsmenü-Steuerungshinweis fehlt")
		return
	var original_events: Array[InputEvent] = []
	for event in InputMap.action_get_events(&"mission_menu"):
		original_events.append((event as InputEvent).duplicate())
	var keyboard_help_kept := hint.text.contains("M / Esc schließen") \
		and hint.text.contains("Enter/Space auswählen")
	var changed_events: Array[InputEvent] = []
	for event in original_events:
		if not (event is InputEventJoypadButton or event is InputEventJoypadMotion):
			changed_events.append(event)
	InputMap.action_erase_events(&"mission_menu")
	for event in changed_events:
		InputMap.action_add_event(&"mission_menu", event)
	var remapped_open := InputEventJoypadButton.new()
	remapped_open.button_index = JOY_BUTTON_X
	InputMap.action_add_event(&"mission_menu", remapped_open)
	Gamepad.joypad_binding_changed.emit(&"mission_menu")
	var follows_rebind := hint.text.contains("X öffnen")
	InputMap.action_erase_events(&"mission_menu")
	for event in original_events:
		InputMap.action_add_event(&"mission_menu", event)
	Gamepad.joypad_binding_changed.emit(&"mission_menu")
	var restored := hint.text.contains("M / Esc schließen") \
		and not hint.text.contains("X öffnen")
	InputMap.action_erase_events(&"mission_menu")
	for event in original_events:
		if not (event is InputEventJoypadButton or event is InputEventJoypadMotion):
			InputMap.action_add_event(&"mission_menu", event)
	var mission_axis_binding := InputEventJoypadMotion.new()
	mission_axis_binding.axis = JOY_AXIS_LEFT_X
	mission_axis_binding.axis_value = 1.0
	InputMap.action_add_event(&"mission_menu", mission_axis_binding)
	Gamepad.joypad_binding_changed.emit(&"mission_menu")
	Game.mission_menu_active = true
	mission_ui._sync_menu()
	var mission_axis_input := InputEventJoypadMotion.new()
	mission_axis_input.axis = JOY_AXIS_LEFT_X
	mission_axis_input.axis_value = 1.0
	mission_ui._unhandled_input(mission_axis_input)
	var axis_toggle_ignored := Game.mission_menu_active
	Game.mission_menu_active = false
	mission_ui._sync_menu()
	InputMap.action_erase_events(&"mission_menu")
	for event in original_events:
		InputMap.action_add_event(&"mission_menu", event)
	Gamepad.joypad_binding_changed.emit(&"mission_menu")
	if keyboard_help_kept and follows_rebind and restored and axis_toggle_ignored:
		print("[P11] Missionsmenü-Prompt folgt Rebind; Controller-Achsinput schließt offene Liste nicht")
	else:
		_fail("Missionsmenü-Prompt, Joypad-Achsen-Toggle oder Binding-Wiederherstellung fehlerhaft")


func _check_controller_input_map() -> void:
	var axis_specs := [
		{"action": "move_forward", "axis": JOY_AXIS_LEFT_Y, "value": -1.0},
		{"action": "move_back", "axis": JOY_AXIS_LEFT_Y, "value": 1.0},
		{"action": "move_left", "axis": JOY_AXIS_LEFT_X, "value": -1.0},
		{"action": "move_right", "axis": JOY_AXIS_LEFT_X, "value": 1.0},
		{"action": "look_left", "axis": JOY_AXIS_RIGHT_X, "value": -1.0},
		{"action": "look_right", "axis": JOY_AXIS_RIGHT_X, "value": 1.0},
		{"action": "look_up", "axis": JOY_AXIS_RIGHT_Y, "value": -1.0},
		{"action": "look_down", "axis": JOY_AXIS_RIGHT_Y, "value": 1.0},
		{"action": "aim", "axis": JOY_AXIS_TRIGGER_LEFT, "value": 1.0},
		{"action": "throw", "axis": JOY_AXIS_TRIGGER_RIGHT, "value": 1.0},
	]
	var button_specs := {
		"jump": JOY_BUTTON_A, "crouch": JOY_BUTTON_B, "reload": JOY_BUTTON_X,
		"interact": JOY_BUTTON_Y, "full_map": JOY_BUTTON_BACK,
		"pause": JOY_BUTTON_START, "sprint": JOY_BUTTON_LEFT_STICK,
		"target_switch": JOY_BUTTON_RIGHT_STICK, "weapon_wheel": JOY_BUTTON_LEFT_SHOULDER,
		"cover": JOY_BUTTON_RIGHT_SHOULDER, "phone": JOY_BUTTON_DPAD_UP,
		"radio_next": JOY_BUTTON_DPAD_LEFT, "mission_menu": JOY_BUTTON_DPAD_RIGHT,
		"ui_accept": JOY_BUTTON_A, "ui_cancel": JOY_BUTTON_B,
	}
	var all_bound := true
	var keyboard_preserved := true
	var mouse_preserved := true
	for spec in axis_specs:
		var action := str(spec["action"])
		var found_axis := false
		var found_keyboard := false
		var found_mouse := false
		for event in InputMap.action_get_events(action):
			if event is InputEventKey:
				found_keyboard = true
			elif event is InputEventMouseButton:
				found_mouse = true
			elif event is InputEventJoypadMotion:
				var motion := event as InputEventJoypadMotion
				if motion.device == -1 and motion.axis == int(spec["axis"]) \
				and is_equal_approx(motion.axis_value, float(spec["value"])):
					found_axis = true
		all_bound = all_bound and found_axis
		if action.begins_with("move_"):
			keyboard_preserved = keyboard_preserved and found_keyboard
		if action in ["aim", "throw"]:
			mouse_preserved = mouse_preserved and found_mouse
	for action in button_specs:
		var found_button := false
		var found_keyboard := false
		for event in InputMap.action_get_events(action):
			if event is InputEventKey:
				found_keyboard = true
			elif event is InputEventJoypadButton:
				var button := event as InputEventJoypadButton
				if button.device == -1 and button.button_index == int(button_specs[action]):
					found_button = true
		all_bound = all_bound and found_button
		keyboard_preserved = keyboard_preserved and found_keyboard
	var radial_bound := false
	for event in InputMap.action_get_events("utility_radial"):
		if event is InputEventJoypadButton and (event as InputEventJoypadButton).button_index == JOY_BUTTON_DPAD_DOWN:
			radial_bound = true
	all_bound = all_bound and radial_bound
	if all_bound and keyboard_preserved and mouse_preserved:
		print("[P11] Xbox-Kernbelegung OK (Sticks, Trigger, Buttons; Tastatur/Maus erhalten)")
	else:
		_fail("Xbox-Kernbelegung unvollständig oder Tastatur-/Mausbindung überschrieben")
	var previous_yaw := _player.rotation.y
	var previous_pitch := _player._pitch
	var previous_pivot_pitch := _player._pivot.rotation.x
	Input.action_press("look_right")
	_player._apply_controller_look(0.1)
	var camera_yaw_moved := not is_equal_approx(_player.rotation.y, previous_yaw)
	Input.action_release("look_right")
	Input.action_press("look_down")
	_player._apply_controller_look(0.1)
	var camera_pitch_moved := not is_equal_approx(_player._pitch, previous_pitch)
	Input.action_release("look_down")
	_player.rotation.y = previous_yaw
	_player._pitch = previous_pitch
	_player._pivot.rotation.x = previous_pivot_pitch
	if camera_yaw_moved and camera_pitch_moved:
		print("[P11] Rechter Stick steuert Yaw/Pitch der Spieler-Kamera")
	else:
		_fail("Rechter Stick bewegt Yaw oder Pitch der Spieler-Kamera nicht")


# ------------------------------------------------------------
# 1) Vollkarte + Pause-Menü
# ------------------------------------------------------------

func _check_full_map() -> void:
	# Viewport-Fit muss sowohl Standard- als auch Kleinstauflösung respektieren.
	var fit_ok := true
	for viewport_size in [Vector2(1280, 720), Vector2(640, 360)]:
		var fit := BerlinMapOverlay.map_rect_for_viewport(viewport_size)
		fit_ok = fit_ok and fit.position.x >= 0.0 and fit.position.y >= 0.0 \
			and fit.end.x <= viewport_size.x and fit.end.y <= viewport_size.y - 56.0 \
			and absf(fit.size.x / fit.size.y - BerlinMapOverlay.MAP_ASPECT) < 0.001
	if fit_ok:
		print("[P11] Schnellkarte-Viewport-Fit OK (1280×720 und 640×360)")
	else:
		_fail("Schnellkarte ragt aus dem Viewport oder verzerrt das Kartenformat")
	var map := BerlinFullMap.new()
	add_child(map)
	map.size = Vector2(720, 560)
	map.refresh()
	# Hover muss auch nach Zoom und Verschieben auf denselben Marker zeigen.
	var p := BerlinPOI.by_id("spaeti_kotti")
	var pp: Vector3 = p["pos"]
	var world_pos := Vector2(pp.x, pp.z)
	map._on_mouse_moved(map.world_to_screen(world_pos))
	if map._hover_name == str(p["name"]):
		print("[P11] Vollkarte-Hover OK (%s)" % map._hover_name)
	else:
		_fail("Vollkarte-Hover falsch: '%s'" % map._hover_name)
	map.set_zoom_level(2.0)
	map.pan_by_screen(Vector2(40.0, -20.0))
	var projected := map.world_to_screen(world_pos)
	var restored := map.screen_to_world(projected)
	map._on_mouse_moved(projected)
	var zoom_hover_ok := map._hover_name == str(p["name"]) \
		and restored.distance_to(world_pos) < 0.01
	# Cursor-anchored zoom must keep the same world coordinate under the cursor.
	var anchor_screen := map.world_to_screen(world_pos + Vector2(120.0, -90.0))
	var anchor_before := map.screen_to_world(anchor_screen)
	map.zoom_at(2.5, anchor_screen)
	var anchor_after := map.screen_to_world(anchor_screen)
	var anchor_ok := anchor_before.distance_to(anchor_after) < 0.01
	map.pan_by_screen(Vector2(-100000.0, -100000.0))
	var clamped_corner := map.world_to_screen(Vector2(BerlinFullMap.EXTENT, BerlinFullMap.EXTENT))
	var pan_clamp_ok := absf(clamped_corner.x - map.size.x) < 0.1 \
		and absf(clamped_corner.y - (map.size.y - 20.0)) < 0.1
	map.set_zoom_level(99.0)
	var clamp_ok := is_equal_approx(map._zoom, BerlinFullMap.ZOOM_MAX)
	# Bei Mindestzoom ist das Kartenbild schmaler als das Viewport-Fenster,
	# deshalb clampen die Ränder jede Verschiebung auf null. Für LS-Panning
	# zuerst in den navigierbaren Zoom gehen.
	map.set_zoom_level(2.0)
	map._map_center_world = Vector2.ZERO
	map.grab_focus()
	var map_center_before := map.world_to_screen(Vector2.ZERO).x
	var ls_motion := InputEventJoypadMotion.new()
	ls_motion.axis = JOY_AXIS_LEFT_X
	ls_motion.axis_value = 1.0
	map._handle_controller_input(ls_motion)
	map._apply_controller_navigation(0.1)
	var controller_pan_ok := map.world_to_screen(Vector2.ZERO).x < map_center_before
	ls_motion.axis_value = 0.0
	map._handle_controller_input(ls_motion)
	var zoom_before_pad := map._zoom
	var rt_motion := InputEventJoypadMotion.new()
	rt_motion.axis = JOY_AXIS_TRIGGER_RIGHT
	rt_motion.axis_value = 1.0
	map._handle_controller_input(rt_motion)
	map._apply_controller_navigation(0.1)
	var controller_zoom_ok := map._zoom > zoom_before_pad
	rt_motion.axis_value = 0.0
	map._handle_controller_input(rt_motion)
	var original_interact_events: Array[InputEvent] = []
	for input_event in InputMap.action_get_events(&"interact"):
		if input_event is InputEventJoypadButton or input_event is InputEventJoypadMotion:
			original_interact_events.append(input_event.duplicate())
	for input_event in InputMap.action_get_events(&"interact").duplicate():
		if input_event is InputEventJoypadButton or input_event is InputEventJoypadMotion:
			InputMap.action_erase_event(&"interact", input_event)
	var center_binding := InputEventJoypadMotion.new()
	center_binding.axis = JOY_AXIS_TRIGGER_LEFT
	center_binding.axis_value = 1.0
	InputMap.action_add_event(&"interact", center_binding)
	Gamepad.joypad_binding_changed.emit(&"interact")
	var center_event := InputEventJoypadMotion.new()
	center_event.axis = JOY_AXIS_TRIGGER_LEFT
	center_event.axis_value = 1.0
	map._map_center_world = Vector2(100.0, 80.0)
	var center_rebind_ok := _overlay._title.text.contains("LT + Mitte") \
		and map._map_controls_hint().contains("LT + Mitte") \
		and map._handle_controller_input(center_event) \
		and map._map_center_world.is_zero_approx()
	for input_event in InputMap.action_get_events(&"interact").duplicate():
		if input_event is InputEventJoypadButton or input_event is InputEventJoypadMotion:
			InputMap.action_erase_event(&"interact", input_event)
	for input_event in original_interact_events:
		InputMap.action_add_event(&"interact", input_event)
	Gamepad.joypad_binding_changed.emit(&"interact")
	if zoom_hover_ok and anchor_ok and pan_clamp_ok and clamp_ok \
	and controller_pan_ok and controller_zoom_ok and center_rebind_ok:
		print("[P11] Vollkarte: Maus-/Pad-Zoom/Pan, Rebind-Zentrierung, Hit-Test/Clamp OK")
	else:
		var map_diagnostics := "(hover=" + str(zoom_hover_ok) \
			+ " anchor=" + str(anchor_ok) + " pan_clamp=" + str(pan_clamp_ok) \
			+ " zoom_clamp=" + str(clamp_ok) + " pad_pan=" + str(controller_pan_ok) \
			+ " pad_zoom=" + str(controller_zoom_ok) + " center_rebind=" + str(center_rebind_ok) \
			+ " corner=" + str(clamped_corner) \
			+ " size=" + str(map.size) + " zoom=" + str(map._zoom) \
			+ " center=" + str(map._map_center_world) + ")"
		_fail("Vollkarten-Hit-Test, Cursoranker, Rand-Clamp oder Gamepad-Pan/Zoom fehlerhaft " + map_diagnostics)
	# Alle 20 Bezirke + 9 Landmarken + 18 POIs sind zeichenbar.
	# Phase 12 erweitert Landmarken/POIs -> Mindestmengen prüfen.
	if BerlinMap.DISTRICTS.size() >= 20 and BerlinMap.LANDMARKS.size() >= 9 and BerlinPOI.CATALOG.size() >= 18:
		print("[P11] Kartendaten OK (%d Bezirke, %d Landmarken, %d POIs)" % [BerlinMap.DISTRICTS.size(), BerlinMap.LANDMARKS.size(), BerlinPOI.CATALOG.size()])
	else:
		_fail("Kartendaten zu klein: %d/%d/%d" % [BerlinMap.DISTRICTS.size(), BerlinMap.LANDMARKS.size(), BerlinPOI.CATALOG.size()])
	map.queue_free()
	# Schnellkarte-Overlay (N).
	_overlay.open()
	var expected_layout := BerlinMapOverlay.map_rect_for_viewport(
		get_viewport().get_visible_rect().size)
	var actual_size := _overlay.get_map().size
	var open_ok := _overlay.is_open() and _overlay.visible and Game.input_blocked() \
		and absf(actual_size.x - expected_layout.size.x) < 1.0 \
		and absf(actual_size.y - expected_layout.size.y) < 1.0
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


func _check_vehicle_camera_look() -> void:
	var rig := Node3D.new()
	var camera := Camera3D.new()
	add_child(rig)
	rig.add_child(camera)
	var look := VehicleCameraLook.new()
	look.setup(rig, camera)
	var old_invert := Game.invert_y
	var old_controller_sensitivity := Game.controller_sensitivity
	Game.invert_y = false
	Game.controller_sensitivity = 2.0
	Input.action_press("look_right")
	look.update(0.1, true)
	Input.action_release("look_right")
	Input.action_press("look_down")
	look.update(0.1, true)
	Input.action_release("look_down")
	var yaw_ok := is_equal_approx(look.yaw(), -0.44) and is_equal_approx(rig.rotation.y, look.yaw())
	var pitch_ok := is_equal_approx(look.pitch(), -0.44) and is_equal_approx(camera.rotation.x, look.pitch())
	var yaw_before_block := look.yaw()
	Input.action_press("look_right")
	look.update(0.1, false)
	Input.action_release("look_right")
	var blocked_ok := is_equal_approx(look.yaw(), yaw_before_block)
	Game.invert_y = old_invert
	Game.controller_sensitivity = old_controller_sensitivity
	rig.queue_free()
	if yaw_ok and pitch_ok and blocked_ok:
		print("[P11] Gemeinsamer Fahrzeug-Kamerapfad: rechter Stick, Pitch und UI-Inputblock OK")
	else:
		_fail("Fahrzeug-Kamerapfad dreht nicht korrekt oder verarbeitet Input trotz UI-Block")


func _check_gamepad_service() -> void:
	var button := InputEventJoypadButton.new()
	button.device = 2
	button.pressed = true
	Gamepad._input(button)
	var button_ok := Gamepad.last_input_source == Gamepad.SOURCE_JOYPAD \
		and Gamepad.last_device_id == 2
	var drift := InputEventJoypadMotion.new()
	drift.device = 4
	drift.axis_value = 0.2
	Gamepad._input(drift)
	var drift_ignored := Gamepad.last_device_id == 2
	var key := InputEventKey.new()
	key.pressed = true
	key.echo = false
	Gamepad._input(key)
	var keyboard_ok := Gamepad.last_input_source == Gamepad.SOURCE_KEYBOARD_MOUSE \
		and Gamepad.last_device_id == -1
	var active_motion := InputEventJoypadMotion.new()
	active_motion.device = 7
	active_motion.axis_value = 0.5
	Gamepad._input(active_motion)
	var motion_ok := Gamepad.last_input_source == Gamepad.SOURCE_JOYPAD \
		and Gamepad.last_device_id == 7
	if button_ok and drift_ignored and keyboard_ok and motion_ok:
		print("[P11] Eingabequellen-Erkennung: Button, Stick-Driftfilter, Gerät und Wechsel OK")
	else:
		_fail("Gamepad-Service erkennt Eingabequelle/Gerätewechsel oder Driftfilter nicht korrekt")

	# Unbekannte Controller können Joypad-Events aufnehmen, ohne die
	# Tastaturbelegung oder andere Aktionen zu verändern.
	var action := StringName("p11_rebind_probe")
	InputMap.add_action(action)
	var key_event := InputEventKey.new()
	key_event.physical_keycode = KEY_F10
	InputMap.action_add_event(action, key_event)
	var initial_button := InputEventJoypadButton.new()
	initial_button.button_index = JOY_BUTTON_X
	var direct_rebind_ok := Gamepad.rebind_joypad_event(action, initial_button)
	var has_button := false
	for bound_event in InputMap.action_get_events(action):
		if bound_event is InputEventJoypadButton and bound_event.button_index == JOY_BUTTON_X \
				and bound_event.device == -1:
			has_button = true
	var capture_started := Gamepad.begin_rebind(action)
	var low_motion := InputEventJoypadMotion.new()
	low_motion.device = 6
	low_motion.axis = JOY_AXIS_RIGHT_X
	low_motion.axis_value = 0.5
	Gamepad._input(low_motion)
	var drift_did_not_bind := Gamepad._awaiting_rebind_action == action
	var captured_motion := InputEventJoypadMotion.new()
	captured_motion.device = 6
	captured_motion.axis = JOY_AXIS_RIGHT_Y
	captured_motion.axis_value = -0.9
	Gamepad._input(captured_motion)
	var has_axis := false
	var old_button_removed := true
	var keyboard_kept := false
	for bound_event in InputMap.action_get_events(action):
		if bound_event is InputEventJoypadMotion:
			var bound_motion := bound_event as InputEventJoypadMotion
			has_axis = bound_motion.axis == JOY_AXIS_RIGHT_Y and bound_motion.axis_value < 0.0 \
				and bound_motion.device == -1
		elif bound_event is InputEventJoypadButton:
			old_button_removed = false
		elif bound_event is InputEventKey:
			keyboard_kept = true
	var saved := ConfigFile.new()
	var save_load_ok := saved.load(Gamepad.BINDING_CONFIG_PATH) == OK
	var saved_binding: Dictionary = saved.get_value("bindings", String(action), {}) if save_load_ok else {}
	var persisted := str(saved_binding.get("type", "")) == "axis" \
		and int(saved_binding.get("index", -1)) == JOY_AXIS_RIGHT_Y \
		and int(saved_binding.get("direction", 0)) == -1
	var reset_ok := Gamepad.reset_joypad_binding(action) \
		and not Gamepad.has_custom_joypad_binding(action)
	var restored_key := false
	var no_joy_override := true
	for bound_event in InputMap.action_get_events(action):
		if bound_event is InputEventKey:
			restored_key = true
		if bound_event is InputEventJoypadButton or bound_event is InputEventJoypadMotion:
			no_joy_override = false
	InputMap.erase_action(action)
	if direct_rebind_ok and has_button and capture_started and drift_did_not_bind \
			and has_axis and old_button_removed and keyboard_kept and persisted \
			and reset_ok and restored_key and no_joy_override:
		print("[P11] Joypad-Rebinding: unbekannte Button-/Axis-Bindung, Driftfilter, Persistenz und Reset OK")
	else:
		_fail("Joypad-Rebinding verändert Keyboard, speichert/erfasst falsch oder setzt Defaults nicht zurück")
	_check_joypad_conflicts()


func _check_joypad_conflicts() -> void:
	var probe := StringName("p11_conflict_probe")
	var source := StringName("p11_conflict_source")
	var axis_source := StringName("p11_axis_conflict_source")
	InputMap.add_action(probe)
	InputMap.add_action(source)
	InputMap.add_action(axis_source)
	var shared_button := InputEventJoypadButton.new()
	shared_button.button_index = JOY_BUTTON_RIGHT_STICK
	InputMap.action_add_event(source, shared_button)
	var button_rebind := Gamepad.rebind_joypad_event(probe, shared_button)
	var button_conflict := Gamepad.joypad_conflicts(probe).has(source)
	var ui_alias_ignored := not Gamepad.joypad_conflicts(&"jump").has(&"ui_accept")
	var negative_axis := InputEventJoypadMotion.new()
	negative_axis.axis = JOY_AXIS_LEFT_X
	negative_axis.axis_value = -1.0
	InputMap.action_add_event(axis_source, negative_axis)
	var positive_axis := InputEventJoypadMotion.new()
	positive_axis.axis = JOY_AXIS_LEFT_X
	positive_axis.axis_value = 1.0
	var opposite_axis_ok := Gamepad.rebind_joypad_event(probe, positive_axis) \
		and not Gamepad.joypad_conflicts(probe).has(axis_source)
	var same_axis_conflict := Gamepad.rebind_joypad_event(probe, negative_axis) \
		and Gamepad.joypad_conflicts(probe).has(axis_source)
	Gamepad.reset_joypad_binding(probe)
	InputMap.erase_action(probe)
	InputMap.erase_action(source)
	InputMap.erase_action(axis_source)
	if button_rebind and button_conflict and ui_alias_ignored and opposite_axis_ok and same_axis_conflict:
		print("[P11] Joypad-Konflikte: doppelte Taste/Achse erkannt, Gegenrichtung und UI-Kontext getrennt")
	else:
		_fail("Joypad-Konflikterkennung meldet Duplikate oder Achsen-/UI-Kontext falsch")


func _check_utility_wheel() -> void:
	var available := _utility_wheel._available_actions()
	var actions := _utility_wheel.get_available_actions()
	var original_radial_events: Array[InputEvent] = []
	for input_event in InputMap.action_get_events(&"utility_radial"):
		if input_event is InputEventJoypadButton or input_event is InputEventJoypadMotion:
			original_radial_events.append((input_event as InputEvent).duplicate())
	for input_event in InputMap.action_get_events(&"utility_radial").duplicate():
		if input_event is InputEventJoypadButton or input_event is InputEventJoypadMotion:
			InputMap.action_erase_event(&"utility_radial", input_event)
	var radial_event := InputEventJoypadButton.new()
	radial_event.button_index = JOY_BUTTON_LEFT_SHOULDER
	radial_event.pressed = true
	InputMap.action_add_event(&"utility_radial", radial_event)
	var prompt_updates := _utility_wheel._controller_hint().contains("LB halten")
	for input_event in InputMap.action_get_events(&"utility_radial").duplicate():
		if input_event is InputEventJoypadButton or input_event is InputEventJoypadMotion:
			InputMap.action_erase_event(&"utility_radial", input_event)
	for input_event in original_radial_events:
		InputMap.action_add_event(&"utility_radial", input_event)
	_utility_cam_before = _player.cam_mode
	_utility_wheel._open()
	var modal_ok := _utility_wheel.is_active() and Game.input_blocked()
	var selection_ok := _utility_wheel.force_select_action("camera_toggle")
	_utility_wheel._confirm_selection()
	var close_ok := not _utility_wheel.is_active() and not Game.input_blocked()
	_utility_wheel._open()
	var cancel_event := InputEventAction.new()
	cancel_event.action = "ui_cancel"
	cancel_event.pressed = true
	_utility_wheel._unhandled_input(cancel_event)
	var cancel_ok := not _utility_wheel.is_active() and not Game.input_blocked()
	_utility_wheel._open()
	_utility_wheel._on_joypad_status_changed(1, false, false, "Controller with keyboard-open wheel")
	var keyboard_disconnect_ignored := _utility_wheel.is_active()
	_utility_wheel._close()
	_utility_wheel._open(true, 2)
	_utility_wheel._on_joypad_status_changed(1, false, false, "Unrelated controller")
	var unrelated_disconnect_ignored := _utility_wheel.is_active()
	_utility_wheel._on_joypad_status_changed(2, false, false, "Active controller")
	var disconnect_ok := not _utility_wheel.is_active() and not Game.input_blocked()
	var has_camera_action := false
	for item in available:
		has_camera_action = has_camera_action or str(item["action"]) == "camera_toggle"
	var list_ok := not available.is_empty() and actions.is_empty() and has_camera_action
	if list_ok and modal_ok and selection_ok and close_ok and cancel_ok \
		and keyboard_disconnect_ignored and unrelated_disconnect_ignored \
		and disconnect_ok and prompt_updates:
		print("[P11] Utility-Radial: Kontext, Confirm, Abbruch, gezielter Disconnect und Rebind-Prompt OK")
	else:
		_fail("Utility-Radial-Kontext, Modal-Blocker, Confirm, Abbruch, Disconnect-Reset oder Prompt fehlerhaft")


func _check_utility_wheel_dispatch() -> void:
	var dispatched := _player.cam_mode != _utility_cam_before
	if dispatched:
		_player.cam_mode = _utility_cam_before
		_player._apply_cam_mode()
		print("[P11] Utility-Radial dispatcht bestätigte Aktion nach Modal-Schluss")
	else:
		_fail("Utility-Radial dispatcht die bestätigte Kameraaktion nicht")


func _check_pause_menu() -> void:
	Game.set_paused(true)
	var tabs := Game._pause_tabs
	if tabs == null or tabs.get_tab_count() != 4:
		_fail("Pause-Tabs fehlen")
		Game.set_paused(false)
		return
	var focus_ok := get_viewport().gui_get_focus_owner() == Game._pause_resume
	var bumper := InputEventJoypadButton.new()
	bumper.button_index = JOY_BUTTON_RIGHT_SHOULDER
	bumper.pressed = true
	Game._unhandled_input(bumper)
	var tab_bumper_ok := tabs.current_tab == 3
	var tab_focus_ok := get_viewport().gui_get_focus_owner() is Button
	tabs.current_tab = 0
	var original_cover_events: Array[InputEvent] = []
	for input_event in InputMap.action_get_events(&"cover"):
		if input_event is InputEventJoypadButton or input_event is InputEventJoypadMotion:
			original_cover_events.append(input_event.duplicate())
	for input_event in InputMap.action_get_events(&"cover").duplicate():
		if input_event is InputEventJoypadButton or input_event is InputEventJoypadMotion:
			InputMap.action_erase_event(&"cover", input_event)
	var previous_tab_binding := InputEventJoypadButton.new()
	previous_tab_binding.button_index = JOY_BUTTON_X
	InputMap.action_add_event(&"cover", previous_tab_binding)
	Gamepad.joypad_binding_changed.emit(&"cover")
	var pause_hint_rebind_ok := Game._pause_navigation_hint.text.contains("LB/X Tabs")
	for input_event in InputMap.action_get_events(&"cover").duplicate():
		if input_event is InputEventJoypadButton or input_event is InputEventJoypadMotion:
			InputMap.action_erase_event(&"cover", input_event)
	for input_event in original_cover_events:
		InputMap.action_add_event(&"cover", input_event)
	Gamepad.joypad_binding_changed.emit(&"cover")
	var original_tab_events: Array[InputEvent] = []
	for input_event in InputMap.action_get_events(&"weapon_wheel"):
		if input_event is InputEventJoypadButton or input_event is InputEventJoypadMotion:
			original_tab_events.append(input_event.duplicate())
	for input_event in InputMap.action_get_events(&"weapon_wheel").duplicate():
		if input_event is InputEventJoypadButton or input_event is InputEventJoypadMotion:
			InputMap.action_erase_event(&"weapon_wheel", input_event)
	var axis_tab_binding := InputEventJoypadMotion.new()
	axis_tab_binding.axis = JOY_AXIS_RIGHT_X
	axis_tab_binding.axis_value = 1.0
	InputMap.action_add_event(&"weapon_wheel", axis_tab_binding)
	Gamepad.joypad_binding_changed.emit(&"weapon_wheel")
	var axis_tab_input := InputEventJoypadMotion.new()
	axis_tab_input.axis = JOY_AXIS_RIGHT_X
	axis_tab_input.axis_value = 1.0
	tabs.current_tab = 0
	Gamepad._input(axis_tab_input)
	Game._unhandled_input(axis_tab_input)
	Gamepad._input(axis_tab_input)
	Game._unhandled_input(axis_tab_input)
	var tab_axis_ok := tabs.current_tab == 1
	var neutral_tab_input := axis_tab_input.duplicate() as InputEventJoypadMotion
	neutral_tab_input.axis_value = 0.0
	Gamepad._input(neutral_tab_input)
	Game._unhandled_input(neutral_tab_input)
	Gamepad._input(axis_tab_input)
	Game._unhandled_input(axis_tab_input)
	var tab_axis_repress_ok := tabs.current_tab == 2
	Gamepad._input(neutral_tab_input)
	for input_event in InputMap.action_get_events(&"weapon_wheel").duplicate():
		if input_event is InputEventJoypadButton or input_event is InputEventJoypadMotion:
			InputMap.action_erase_event(&"weapon_wheel", input_event)
	for input_event in original_tab_events:
		InputMap.action_add_event(&"weapon_wheel", input_event)
	Gamepad.joypad_binding_changed.emit(&"weapon_wheel")
	var original_jump_events: Array[InputEvent] = []
	for input_event in InputMap.action_get_events(&"jump"):
		if input_event is InputEventJoypadButton or input_event is InputEventJoypadMotion:
			original_jump_events.append(input_event.duplicate())
	for input_event in InputMap.action_get_events(&"jump").duplicate():
		if input_event is InputEventJoypadButton or input_event is InputEventJoypadMotion:
			InputMap.action_erase_event(&"jump", input_event)
	var jump_binding := InputEventJoypadButton.new()
	jump_binding.button_index = JOY_BUTTON_X
	InputMap.action_add_event(&"jump", jump_binding)
	Gamepad.joypad_binding_changed.emit(&"jump")
	var hud_hint_rebind_ok := Game._gameplay_controls_hint.text.contains("X springen") \
		and Game._gameplay_controls_hint.text.contains("WASD+Shift")
	for input_event in InputMap.action_get_events(&"jump").duplicate():
		if input_event is InputEventJoypadButton or input_event is InputEventJoypadMotion:
			InputMap.action_erase_event(&"jump", input_event)
	for input_event in original_jump_events:
		InputMap.action_add_event(&"jump", input_event)
	Gamepad.joypad_binding_changed.emit(&"jump")
	if not focus_ok or not tab_bumper_ok or not tab_focus_ok or not tab_axis_ok \
	or not tab_axis_repress_ok or not pause_hint_rebind_ok or not hud_hint_rebind_ok:
		_fail("Pause-Menü-Startfokus, Bumper-/Achsen-Tabnavigation, Tab-Fokus oder dynamische Controllerhinweise fehlerhaft")
	# Phase 78 hat den Tab "Grafik" ergänzt.
	var names := "%s/%s/%s/%s" % [
		tabs.get_tab_title(0), tabs.get_tab_title(1), tabs.get_tab_title(2), tabs.get_tab_title(3)]
	if names == "Karte/Statistik/Einstellungen/Grafik":
		print("[P11] Pause-Tabs OK (%s), Bumper-/Achsen-Rebind und HUD-Hinweise geprüft" % names)
	else:
		_fail("Pause-Tab-Namen falsch: %s" % names)
	if Game._full_map != null and Game._pause_stats != null:
		print("[P11] Pause-Karte + Statistik vorhanden")
	else:
		_fail("Pause-Karte/Statistik fehlt")
	# Einstellungen: Slider + Checkbox wirken und werden persistiert.
	Game._sens_slider.value = 0.004
	Game._controller_sens_slider.value = 1.7
	Game._invert_check.button_pressed = true
	var s := Game.get_settings()
	Game.mouse_sensitivity = 0.0022
	Game.controller_sensitivity = 0.8
	Game.invert_y = false
	Game.apply_settings(s)
	if absf(Game.mouse_sensitivity - 0.004) < 0.0001 \
	and is_equal_approx(Game.controller_sensitivity, 1.7) and Game.invert_y:
		print("[P11] Einstellungen OK (Maus-/Controller-Empfindlichkeit + Kamera-Y)")
	else:
		_fail("Einstellungen-Roundtrip für Maus/Controller/Kamera-Y falsch")
	# Controller-Remap muss über das fokussierbare Pause-Einstellungsmenü
	# erreichbar sein und eine einzelne echte Joypad-Eingabe übernehmen.
	tabs.current_tab = 2
	Game._focus_pause_tab()
	var settings_page := tabs.get_tab_control(2)
	var settings_focus := get_viewport().gui_get_focus_owner()
	var rebindable_actions := Game._controller_rebindable_actions()
	var action_coverage_ok := rebindable_actions.size() >= 60 \
		and rebindable_actions.has(&"insult") and rebindable_actions.has(&"grenade") \
		and rebindable_actions.has(&"landing_gear") and rebindable_actions.has(&"special_ability") \
		and rebindable_actions.has(&"look_left") \
		and rebindable_actions.has(&"workbench_slot_7") \
		and rebindable_actions.has(&"workbench_manipulator") \
		and rebindable_actions.has(&"use_bandage") \
		and rebindable_actions.has(&"use_painkiller") \
		and rebindable_actions.has(&"take_substance") \
		and not rebindable_actions.has(&"perf_hud") \
		and not rebindable_actions.has(&"ui_accept") and not rebindable_actions.has(&"ui_cancel")
	var controller_ui_ok := settings_page is ScrollContainer \
		and settings_focus != null and settings_page.is_ancestor_of(settings_focus) \
		and Game._controller_action_option != null \
		and Game._controller_action_option.get_item_count() == rebindable_actions.size() \
		and action_coverage_ok \
		and Game._controller_rebind_button != null and Game._controller_reset_button != null
	var interact_index := -1
	if controller_ui_ok:
		for idx in Game._controller_action_option.get_item_count():
			if StringName(str(Game._controller_action_option.get_item_metadata(idx))) == &"interact":
				interact_index = idx
		Game._controller_action_option.select(interact_index)
		Game._refresh_controller_rebind_controls()
		controller_ui_ok = interact_index >= 0 \
			and Game._controller_action_option.get_focus_mode() != Control.FOCUS_NONE
		Game._on_controller_rebind_pressed()
		controller_ui_ok = controller_ui_ok and Game._controller_cancel_button.visible \
			and Gamepad._awaiting_rebind_action == &"interact"
		var captured_button := InputEventJoypadButton.new()
		captured_button.device = 5
		captured_button.button_index = JOY_BUTTON_B
		captured_button.pressed = true
		Gamepad._input(captured_button)
		controller_ui_ok = controller_ui_ok and Gamepad.has_custom_joypad_binding(&"interact") \
			and Gamepad.joypad_binding_summary(&"interact").contains("B") \
			and Game._controller_binding_status.text.contains("Achtung") \
			and not Game._controller_cancel_button.visible
		Game._on_controller_rebind_reset_pressed()
		var interact_keyboard_kept := false
		for event in InputMap.action_get_events(&"interact"):
			if event is InputEventKey:
				interact_keyboard_kept = true
		controller_ui_ok = controller_ui_ok and not Gamepad.has_custom_joypad_binding(&"interact") \
			and interact_keyboard_kept
	if controller_ui_ok:
		print("[P11] Controller-Einstellungen: Fokus, Buttonaufnahme, Status und Default-Reset OK")
	else:
		_fail("Controller-Rebinding ist im Pausenmenü nicht erreichbar oder Keyboard/Reset fehlerhaft")
	Game.apply_settings({"mouse_sensitivity": 0.0022, "controller_sensitivity": 1.0, "invert_y": false})
	var cancel := InputEventAction.new()
	cancel.action = "ui_cancel"
	cancel.pressed = true
	Game._unhandled_input(cancel)
	if not Game.paused:
		print("[P11] ui_cancel schließt das Pause-Menü")
	else:
		_fail("ui_cancel schließt das Pause-Menü nicht")
	Game.set_paused(false)


# ------------------------------------------------------------
# 2) KiezFon
# ------------------------------------------------------------

func _check_phone() -> void:
	var original_cover_events: Array[InputEvent] = []
	for input_event in InputMap.action_get_events(&"cover"):
		if input_event is InputEventJoypadButton or input_event is InputEventJoypadMotion:
			original_cover_events.append(input_event.duplicate())
	for input_event in InputMap.action_get_events(&"cover").duplicate():
		if input_event is InputEventJoypadButton or input_event is InputEventJoypadMotion:
			InputMap.action_erase_event(&"cover", input_event)
	var cover_event := InputEventJoypadButton.new()
	cover_event.button_index = JOY_BUTTON_A
	InputMap.action_add_event(&"cover", cover_event)
	_phone._update_controller_hint()
	var phone_prompt_updates := _phone._hint_label.text.contains("A/")
	for input_event in InputMap.action_get_events(&"cover").duplicate():
		if input_event is InputEventJoypadButton or input_event is InputEventJoypadMotion:
			InputMap.action_erase_event(&"cover", input_event)
	for input_event in original_cover_events:
		InputMap.action_add_event(&"cover", input_event)
	_phone._update_controller_hint()
	_phone.open()
	if not (_phone.is_open() and _phone.visible and Game.input_blocked()):
		_fail("KiezFon öffnet nicht")
		return
	var phone_focus := get_viewport().gui_get_focus_owner()
	var phone_focus_ok := phone_focus != null and _phone._list.get_children().has(phone_focus)
	var bumper := InputEventJoypadButton.new()
	bumper.button_index = JOY_BUTTON_LEFT_SHOULDER
	bumper.pressed = true
	_phone._unhandled_input(bumper)
	var phone_tab_ok := _phone._tab == 1
	var phone_axis_cover_events: Array[InputEvent] = []
	for input_event in InputMap.action_get_events(&"cover"):
		if input_event is InputEventJoypadButton or input_event is InputEventJoypadMotion:
			phone_axis_cover_events.append(input_event.duplicate())
	for input_event in InputMap.action_get_events(&"cover").duplicate():
		if input_event is InputEventJoypadButton or input_event is InputEventJoypadMotion:
			InputMap.action_erase_event(&"cover", input_event)
	var phone_axis_binding := InputEventJoypadMotion.new()
	phone_axis_binding.axis = JOY_AXIS_RIGHT_X
	phone_axis_binding.axis_value = -1.0
	InputMap.action_add_event(&"cover", phone_axis_binding)
	var phone_axis_input := InputEventJoypadMotion.new()
	phone_axis_input.axis = JOY_AXIS_RIGHT_X
	phone_axis_input.axis_value = -1.0
	Gamepad._input(phone_axis_input)
	_phone._unhandled_input(phone_axis_input)
	Gamepad._input(phone_axis_input)
	_phone._unhandled_input(phone_axis_input)
	var phone_axis_tab_ok := _phone._tab == 0
	var neutral_phone_input := phone_axis_input.duplicate() as InputEventJoypadMotion
	neutral_phone_input.axis_value = 0.0
	Gamepad._input(neutral_phone_input)
	_phone._unhandled_input(neutral_phone_input)
	Gamepad._input(phone_axis_input)
	_phone._unhandled_input(phone_axis_input)
	var phone_axis_repress_ok := _phone._tab == 3
	Gamepad._input(neutral_phone_input)
	for input_event in InputMap.action_get_events(&"cover").duplicate():
		if input_event is InputEventJoypadButton or input_event is InputEventJoypadMotion:
			InputMap.action_erase_event(&"cover", input_event)
	for input_event in phone_axis_cover_events:
		InputMap.action_add_event(&"cover", input_event)
	Gamepad.joypad_binding_changed.emit(&"cover")
	_phone._set_tab(0)
	if phone_focus_ok and phone_tab_ok and phone_axis_tab_ok and phone_axis_repress_ok and phone_prompt_updates:
		print("[P11] KiezFon-Startfokus, Bumper-/Achsen-Tabnavigation, Achsen-Repeat und Rebind-Prompt OK")
	else:
		_fail("KiezFon-Fokus, Bumper-/Achsen-Tabnavigation, Achsen-Repeat oder Rebind-Prompt funktioniert nicht")
	# Game.input_blocked muss auch kontinuierliche Bewegungs-Inputs einfrieren.
	var old_position := _player.global_position
	var old_velocity := _player.velocity
	_player.velocity = Vector3.ZERO
	Input.action_press("move_forward")
	_player._physics_process(1.0 / 60.0)
	Input.action_release("move_forward")
	var player_frozen := _player.velocity == Vector3.ZERO \
		and _player.global_position.is_equal_approx(old_position)
	_player.global_position = old_position
	_player.velocity = old_velocity
	if player_frozen:
		print("[P11] KiezFon blockiert kontinuierliche Spielerbewegung")
	else:
		_fail("Spieler bewegt sich hinter dem KiezFon weiter")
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
	# Abschluss treibt die Kette: Kapitel 2 wird frei. Der Hinweis muss
	# neben P auch eine temporär geänderte Joypad-KiezFon-Belegung zeigen.
	var original_phone_events: Array[InputEvent] = []
	for event in InputMap.action_get_events(&"phone"):
		original_phone_events.append((event as InputEvent).duplicate())
	InputMap.action_erase_events(&"phone")
	for event in original_phone_events:
		if not (event is InputEventJoypadButton or event is InputEventJoypadMotion):
			InputMap.action_add_event(&"phone", event)
	var phone_rebind := InputEventJoypadButton.new()
	phone_rebind.button_index = JOY_BUTTON_X
	InputMap.action_add_event(&"phone", phone_rebind)
	Gamepad.joypad_binding_changed.emit(&"phone")
	_story._on_mission_completed("delivery_oberbaum")
	var chapter_hint_follows_binding := Game._current_hint.contains("KiezFon (P / X)")
	InputMap.action_erase_events(&"phone")
	for event in original_phone_events:
		InputMap.action_add_event(&"phone", event)
	Gamepad.joypad_binding_changed.emit(&"phone")
	if chapter_hint_follows_binding:
		print("[P11] Story-Kapitelhinweis: Tastatur und aktuelles KiezFon-Pad-Binding OK")
	else:
		_fail("Story-Kapitelhinweis zeigt nicht das aktuelle KiezFon-Controller-Binding")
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
	if not _check_tuning_controller_ui():
		_fail("Tuning-Menü setzt keinen Controller-Startfokus oder folgt ui_accept-Rebinding nicht")
	else:
		print("[P11] Tuning-Menü: Startfokus, Pad-Prompt und temporäres Rebinding OK")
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


func _check_tuning_controller_ui() -> bool:
	var hint := _tuning.get("_controller_hint") as Label
	if hint == null:
		return false
	var focus_owner := get_viewport().gui_get_focus_owner()
	var tuning_list := _tuning.get("_list") as VBoxContainer
	var focus_ok := tuning_list != null and focus_owner is Button \
		and tuning_list.is_ancestor_of(focus_owner)
	var baseline_text := hint.text
	var baseline_pad_label := Gamepad.joypad_binding_summary(&"ui_accept")
	var keyboard_ok := baseline_text.contains("Enter/Space auswählen") \
		and baseline_text.contains("Esc schließen")
	var original_events: Array[InputEvent] = []
	for event in InputMap.action_get_events(&"ui_accept"):
		original_events.append((event as InputEvent).duplicate())
	InputMap.action_erase_events(&"ui_accept")
	for event in original_events:
		if not (event is InputEventJoypadButton or event is InputEventJoypadMotion):
			InputMap.action_add_event(&"ui_accept", event)
	var rebound := InputEventJoypadButton.new()
	rebound.button_index = JOY_BUTTON_X
	InputMap.action_add_event(&"ui_accept", rebound)
	Gamepad.joypad_binding_changed.emit(&"ui_accept")
	var follows_rebind := hint.text.contains("X auswählen") \
		and hint.text.contains("B schließen")
	InputMap.action_erase_events(&"ui_accept")
	for event in original_events:
		InputMap.action_add_event(&"ui_accept", event)
	Gamepad.joypad_binding_changed.emit(&"ui_accept")
	var binding_restored := Gamepad.joypad_binding_summary(&"ui_accept") == baseline_pad_label
	return focus_ok and keyboard_ok and follows_rebind and hint.text == baseline_text \
		and binding_restored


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
