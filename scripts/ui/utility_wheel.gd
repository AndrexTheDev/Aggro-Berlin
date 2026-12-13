class_name UtilityWheel
extends Node
## Contextual, hold-to-open utility radial for actions that otherwise require
## extra keyboard keys. Confirmation dispatches one InputEventAction after the
## modal closes, preserving each existing system's action/context semantics.

var _layer: CanvasLayer
var _canvas: Control
var _center_label: Label
var _items: Array[Dictionary] = []
var _selection := -1
var _active := false
var _controller_mode := false
var _controller_device_id := -1

const FOOT_ACTIONS := [
	{"action": "kick", "label": "Tritt"},
	{"action": "camera_toggle", "label": "Kamera"},
	{"action": "dual_wield", "label": "Zwei Waffen"},
	{"action": "special_ability", "label": "Zeitlupe"},
	{"action": "surrender", "label": "Ergeben"},
	{"action": "gang_recruit", "label": "Crew"},
	{"action": "lasso", "label": "Lasso"},
	{"action": "pee", "label": "Pinkeln"},
]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("utility_wheel")
	if Gamepad != null and not Gamepad.joypad_status_changed.is_connected(_on_joypad_status_changed):
		Gamepad.joypad_status_changed.connect(_on_joypad_status_changed)
	_layer = CanvasLayer.new()
	_layer.layer = 15
	_layer.visible = false
	add_child(_layer)
	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_wheel)
	_layer.add_child(_canvas)
	_center_label = Label.new()
	_center_label.set_anchors_preset(Control.PRESET_CENTER)
	_center_label.position = Vector2(-150, -22)
	_center_label.size = Vector2(300, 44)
	_center_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_center_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_center_label.add_theme_color_override("font_color", Color.WHITE)
	_center_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_center_label.add_theme_constant_override("outline_size", 4)
	_center_label.add_theme_font_size_override("font_size", 18)
	_canvas.add_child(_center_label)


func _unhandled_input(event: InputEvent) -> void:
	if not _active:
		if not event.is_action_pressed("utility_radial") or Game.input_blocked():
			return
		var from_joypad := event is InputEventJoypadButton or event is InputEventJoypadMotion
		_open(from_joypad, event.device if from_joypad else -1)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		_controller_mode = true
		_controller_device_id = event.device
	# Let global top-level actions dismiss the wheel and continue to their owner.
	if event.is_action_pressed("pause") or event.is_action_pressed("phone") \
		or event.is_action_pressed("full_map") or event.is_action_pressed("mission_menu") \
		or event.is_action_pressed("weapon_wheel"):
		_close()
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_released("utility_radial"):
		_close()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("throw"):
		_confirm_selection()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventJoypadMotion:
		_update_selection()
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if _active:
		_update_selection()


func _on_joypad_status_changed(device_id: int, connected: bool, _known_layout: bool, _joy_name: String) -> void:
	if _active and _controller_mode and not connected \
		and (_controller_device_id < 0 or device_id == _controller_device_id):
		_close()


func _open(controller_mode: bool = false, controller_device_id: int = -1) -> void:
	_items = _available_actions()
	if _items.is_empty():
		Game.show_hint("Keine Sonderaktion in diesem Fahrzeug", 1.0)
		return
	_active = true
	_controller_mode = controller_mode
	_controller_device_id = controller_device_id if controller_mode else -1
	_selection = -1
	Game.utility_radial_active = true
	_layer.visible = true
	_center_label.text = "Aktion wählen · %s wählen · %s bestätigen · %s abbrechen" % [
		_selection_control_label(), _joypad_label(&"throw", "RT"), _joypad_label(&"ui_cancel", "B"),
	]
	Game.show_hint("Utility-Radial: " + _controller_hint(), 2.0)
	_canvas.queue_redraw()


func _joypad_label(action: StringName, fallback: String) -> String:
	if Gamepad == null:
		return fallback
	return Gamepad.joypad_action_label(action, fallback)


func _selection_control_label() -> String:
	if Gamepad == null:
		return "Stick"
	var action_names: Array[StringName] = [&"look_left", &"look_right", &"look_up", &"look_down"]
	var labels: Array[String] = []
	var all_right_stick := true
	var has_binding := false
	for action in action_names:
		var label := Gamepad.joypad_binding_summary(action)
		if label == "Nicht belegt":
			all_right_stick = false
			continue
		has_binding = true
		all_right_stick = all_right_stick and label.begins_with("Rechter Stick")
		if not labels.has(label):
			labels.append(label)
	if has_binding and all_right_stick:
		return "RS"
	return "Look: " + (", ".join(labels) if not labels.is_empty() else "Stick")


func _controller_hint() -> String:
	return "%s halten · %s wählen · %s bestätigen · %s abbrechen" % [
		_joypad_label(&"utility_radial", "D-Pad ↓"), _selection_control_label(),
		_joypad_label(&"throw", "RT"), _joypad_label(&"ui_cancel", "B"),
	]


func _available_actions() -> Array[Dictionary]:
	var actions: Array[Dictionary] = []
	var vehicle := _find_driven_vehicle()
	if vehicle != null:
		actions.append({"action": "interact", "label": "Aussteigen"})
		if vehicle.is_in_group("plane"):
			actions.append({"action": "landing_gear", "label": "Fahrwerk"})
		else:
			var fire_service := get_tree().get_first_node_in_group("fire_service")
			if fire_service != null and fire_service.has_method("is_active") \
			and bool(fire_service.call("is_active")):
				actions.append({"action": "landing_gear", "label": "Drehleiter"})
		if vehicle.has_method("has_hydraulic") and bool(vehicle.call("has_hydraulic")):
			actions.append({"action": "hydraulic", "label": "Hydraulik"})
		return actions
	for item in FOOT_ACTIONS:
		actions.append(item.duplicate())
	return actions


func _find_driven_vehicle() -> Node:
	for group_name in ["vehicle", "boat", "tram", "plane", "heli"]:
		for vehicle in get_tree().get_nodes_in_group(group_name):
			if vehicle.has_method("is_driven") and bool(vehicle.call("is_driven")):
				return vehicle
	return null


func _update_selection() -> void:
	var stick := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	if stick.length() < 0.22:
		return
	var next := _selection_for_direction(stick)
	if next == _selection:
		return
	_selection = next
	var item := _items[_selection]
	_center_label.text = "%s · %s bestätigen · %s abbrechen" % [
		str(item["label"]), _joypad_label(&"throw", "RT"), _joypad_label(&"ui_cancel", "B"),
	]
	_canvas.queue_redraw()


func _selection_for_direction(direction: Vector2) -> int:
	if _items.is_empty():
		return -1
	var angle := atan2(direction.y, direction.x) + PI
	return int(angle / TAU * float(_items.size())) % _items.size()


func _confirm_selection() -> void:
	if _selection < 0 or _selection >= _items.size():
		return
	var action := str(_items[_selection]["action"])
	_close()
	_dispatch_action.call_deferred(action)


func _dispatch_action(action: String) -> void:
	if not InputMap.has_action(action):
		push_warning("UtilityWheel: no InputMap action '%s'" % action)
		return
	var pressed := InputEventAction.new()
	pressed.action = action
	pressed.pressed = true
	pressed.strength = 1.0
	Input.parse_input_event(pressed)
	await get_tree().create_timer(0.12, true, false, true).timeout
	var released := InputEventAction.new()
	released.action = action
	released.pressed = false
	Input.parse_input_event(released)


func _close() -> void:
	_active = false
	_controller_mode = false
	_controller_device_id = -1
	_selection = -1
	Game.utility_radial_active = false
	_layer.visible = false
	_canvas.queue_redraw()


func _exit_tree() -> void:
	if _active:
		Game.utility_radial_active = false


func _draw_wheel() -> void:
	if not _active or _items.is_empty():
		return
	var viewport_size := _canvas.size
	var center := viewport_size * 0.5
	var count := _items.size()
	var outer_radius := minf(viewport_size.x, viewport_size.y) * 0.29
	var inner_radius := outer_radius * 0.42
	_canvas.draw_circle(center, outer_radius + 8.0, Color(0.02, 0.03, 0.05, 0.78))
	for index in count:
		var start_angle := float(index) / count * TAU - PI
		var end_angle := float(index + 1) / count * TAU - PI
		var points := PackedVector2Array()
		for step in range(9):
			var angle := lerpf(start_angle, end_angle, float(step) / 8.0)
			points.append(center + Vector2(cos(angle), sin(angle)) * outer_radius)
		for step in range(8, -1, -1):
			var angle := lerpf(start_angle, end_angle, float(step) / 8.0)
			points.append(center + Vector2(cos(angle), sin(angle)) * inner_radius)
		var color := Color(0.14, 0.16, 0.20, 0.93)
		if index == _selection:
			color = Color(0.88, 0.72, 0.22, 0.97)
		_canvas.draw_colored_polygon(points, color)
		var middle := (start_angle + end_angle) * 0.5
		var label_pos := center + Vector2(cos(middle), sin(middle)) * (outer_radius + inner_radius) * 0.5
		var label := str(_items[index]["label"])
		_canvas.draw_string(ThemeDB.fallback_font, label_pos + Vector2(-48, 4), label,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.BLACK if index == _selection else Color.WHITE)
	_canvas.draw_circle(center, inner_radius - 4.0, Color(0.05, 0.06, 0.09, 0.96))


func force_select_action(action: String) -> bool:
	for index in _items.size():
		if str(_items[index]["action"]) == action:
			_selection = index
			return true
	return false


func get_available_actions() -> Array[String]:
	var result: Array[String] = []
	for item in _items:
		result.append(str(item["action"]))
	return result


func is_active() -> bool:
	return _active
