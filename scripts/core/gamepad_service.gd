class_name GamepadService
extends Node
## Tracks connected joypads, the last meaningful input source, and user
## overrides for generic Joypad InputMap events. It never dispatches gameplay
## actions: InputMap remains the sole action-binding layer.

signal input_source_changed(source: String, device_id: int)
signal joypad_status_changed(device_id: int, connected: bool, known_layout: bool, joy_name: String)
signal rebind_state_changed(action: StringName, active: bool)
signal joypad_binding_changed(action: StringName)

const SOURCE_KEYBOARD_MOUSE := "keyboard_mouse"
const SOURCE_JOYPAD := "joypad"
const MOTION_ACTIVITY_THRESHOLD := 0.35
const REBIND_AXIS_THRESHOLD := 0.75
const BINDING_CONFIG_PATH := "user://controller_bindings.cfg"
const BINDING_CONFIG_VERSION := 1

var last_input_source := SOURCE_KEYBOARD_MOUSE
var last_device_id := -1
var _connected_joypads: Dictionary = {}
var _held_axis_actions: Dictionary = {}
var _default_joypad_events: Dictionary = {}
var _binding_config := ConfigFile.new()
var _awaiting_rebind_action: StringName = &""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not Input.joy_connection_changed.is_connected(_on_joy_connection_changed):
		Input.joy_connection_changed.connect(_on_joy_connection_changed)
	for action_variant in InputMap.get_actions():
		var action := StringName(action_variant)
		_default_joypad_events[action] = _get_joypad_events(action)
	for device_id in Input.get_connected_joypads():
		_register_joypad(int(device_id), true)
	_load_binding_overrides()


func _input(event: InputEvent) -> void:
	_update_held_axis_actions(event)
	if not _awaiting_rebind_action.is_empty():
		if _capture_rebind_event(event):
			get_viewport().set_input_as_handled()
			return
		if event is InputEventJoypadButton or event is InputEventJoypadMotion:
			# Do not let the input that is being inspected also trigger gameplay.
			get_viewport().set_input_as_handled()
			return
		var cancel_key := event as InputEventKey
		if cancel_key != null and cancel_key.pressed and not cancel_key.echo \
				and cancel_key.keycode == KEY_ESCAPE:
			cancel_rebind()
			get_viewport().set_input_as_handled()
			return

	var button := event as InputEventJoypadButton
	if button != null:
		if button.pressed:
			_set_input_source(SOURCE_JOYPAD, button.device)
		return
	var motion := event as InputEventJoypadMotion
	if motion != null:
		if absf(motion.axis_value) >= MOTION_ACTIVITY_THRESHOLD:
			_set_input_source(SOURCE_JOYPAD, motion.device)
		return
	var key := event as InputEventKey
	if key != null:
		if key.pressed and not key.echo:
			_set_input_source(SOURCE_KEYBOARD_MOUSE, -1)
		return
	var mouse_button := event as InputEventMouseButton
	if mouse_button != null:
		if mouse_button.pressed:
			_set_input_source(SOURCE_KEYBOARD_MOUSE, -1)
		return
	var mouse_motion := event as InputEventMouseMotion
	if mouse_motion != null and mouse_motion.relative.length_squared() >= 9.0:
		_set_input_source(SOURCE_KEYBOARD_MOUSE, -1)


## Axis motion generates many events while held. Treat the first matching event
## as a press and suppress repeats until the same axis returns to neutral.
func joypad_action_just_pressed(event: InputEvent, action: StringName) -> bool:
	if not event is InputEventJoypadMotion:
		return event.is_action_pressed(action)
	var motion := event as InputEventJoypadMotion
	if not motion.is_action_pressed(action):
		return false
	var direction := 1 if motion.axis_value > 0.0 else -1
	var key := "%d:%d:%d:%s" % [motion.device, motion.axis, direction, action]
	if _held_axis_actions.has(key):
		return false
	_held_axis_actions[key] = {
		"device": motion.device, "axis": motion.axis, "direction": direction,
		"action": action,
	}
	return true


func _update_held_axis_actions(event: InputEvent) -> void:
	var motion := event as InputEventJoypadMotion
	if motion == null:
		return
	for key in _held_axis_actions.keys():
		var state: Dictionary = _held_axis_actions[key]
		if int(state["device"]) != motion.device or int(state["axis"]) != motion.axis:
			continue
		var direction := int(state["direction"])
		var action := StringName(state["action"])
		if signf(motion.axis_value) != float(direction) \
			or absf(motion.axis_value) <= InputMap.action_get_deadzone(action):
			_held_axis_actions.erase(key)


func _clear_held_axis_actions(action: StringName = &"", device_id: int = -2) -> void:
	for key in _held_axis_actions.keys():
		var state: Dictionary = _held_axis_actions[key]
		if not action.is_empty() and StringName(state["action"]) != action:
			continue
		if device_id != -2 and int(state["device"]) != device_id:
			continue
		_held_axis_actions.erase(key)


func _capture_rebind_event(event: InputEvent) -> bool:
	if event is InputEventJoypadButton:
		var button := event as InputEventJoypadButton
		if not button.pressed:
			return false
		var rebound := button.duplicate() as InputEventJoypadButton
		rebound.device = -1
		return rebind_joypad_event(_awaiting_rebind_action, rebound)
	if event is InputEventJoypadMotion:
		var motion := event as InputEventJoypadMotion
		if absf(motion.axis_value) < REBIND_AXIS_THRESHOLD:
			return false
		var rebound := motion.duplicate() as InputEventJoypadMotion
		rebound.device = -1
		rebound.axis_value = -1.0 if motion.axis_value < 0.0 else 1.0
		return rebind_joypad_event(_awaiting_rebind_action, rebound)
	return false


## Starts listening for one non-drifting button or axis event. The UI can use
## `rebind_state_changed` to display its capture/cancel state.
func begin_rebind(action: StringName) -> bool:
	if not InputMap.has_action(action):
		return false
	_awaiting_rebind_action = action
	rebind_state_changed.emit(action, true)
	return true


func cancel_rebind() -> void:
	if _awaiting_rebind_action.is_empty():
		return
	var action := _awaiting_rebind_action
	_awaiting_rebind_action = &""
	rebind_state_changed.emit(action, false)


## Replaces only this action's Joypad events; keyboard/mouse bindings and all
## other actions stay untouched. Event.device is normalized to -1 so the
## captured binding survives device-id changes and works with unknown layouts.
func rebind_joypad_event(action: StringName, event: InputEvent) -> bool:
	if not InputMap.has_action(action):
		return false
	var normalized := _normalize_joypad_event(event)
	if normalized == null:
		return false
	_clear_held_axis_actions(action)
	_erase_joypad_events(action)
	InputMap.action_add_event(action, normalized)
	_binding_config.set_value("meta", "version", BINDING_CONFIG_VERSION)
	_binding_config.set_value("bindings", String(action), _serialize_joypad_event(normalized))
	_save_binding_config()
	if _awaiting_rebind_action == action:
		_awaiting_rebind_action = &""
		rebind_state_changed.emit(action, false)
	joypad_binding_changed.emit(action)
	return true


## Removes the user override and restores the project's original Joypad
## events captured at startup. Non-Joypad events are never modified.
func reset_joypad_binding(action: StringName) -> bool:
	if not InputMap.has_action(action):
		return false
	_clear_held_axis_actions(action)
	_erase_joypad_events(action)
	var defaults: Array = _default_joypad_events.get(action, [])
	for default_event in defaults:
		InputMap.action_add_event(action, (default_event as InputEvent).duplicate())
	if _binding_config.has_section_key("bindings", String(action)):
		_binding_config.erase_section_key("bindings", String(action))
	_save_binding_config()
	joypad_binding_changed.emit(action)
	return true


func has_custom_joypad_binding(action: StringName) -> bool:
	return _binding_config.has_section_key("bindings", String(action))


func joypad_binding_summary(action: StringName) -> String:
	var labels: Array[String] = []
	for event in _get_joypad_events(action):
		if event is InputEventJoypadButton:
			labels.append(_joypad_button_name((event as InputEventJoypadButton).button_index))
		elif event is InputEventJoypadMotion:
			var motion := event as InputEventJoypadMotion
			labels.append("%s %s" % [_joypad_axis_name(motion.axis), "−" if motion.axis_value < 0.0 else "+"])
	return " / ".join(labels) if not labels.is_empty() else "Nicht belegt"


## Current controller label for action-based prompts, with a default label for
## actions that have no Joypad binding (or before the service is initialized).
func joypad_action_label(action: StringName, fallback: String = "") -> String:
	var summary := joypad_binding_summary(action)
	return fallback if summary == "Nicht belegt" else summary


## Finds exact Joypad-event collisions against other gameplay actions. UI actions
## are excluded because their sharing is context-dependent and normally expected.
func joypad_conflicts(action: StringName, candidate: InputEvent = null) -> Array[StringName]:
	var candidates: Array[InputEvent] = []
	if candidate == null:
		candidates = _get_joypad_events(action)
	else:
		var normalized := _normalize_joypad_event(candidate)
		if normalized != null:
			candidates.append(normalized)
	var conflicts: Array[StringName] = []
	if candidates.is_empty():
		return conflicts
	for other_variant in InputMap.get_actions():
		var other := StringName(other_variant)
		if other == action or String(other).begins_with("ui_"):
			continue
		for other_event in _get_joypad_events(other):
			for input_event in candidates:
				if _same_joypad_binding(input_event, other_event):
					if not conflicts.has(other):
						conflicts.append(other)
					break
			if conflicts.has(other):
				break
	conflicts.sort()
	return conflicts


func _same_joypad_binding(a: InputEvent, b: InputEvent) -> bool:
	if a is InputEventJoypadButton and b is InputEventJoypadButton:
		var button_a := a as InputEventJoypadButton
		var button_b := b as InputEventJoypadButton
		return button_a.button_index == button_b.button_index \
			and (button_a.device == button_b.device or button_a.device < 0 or button_b.device < 0)
	if a is InputEventJoypadMotion and b is InputEventJoypadMotion:
		var motion_a := a as InputEventJoypadMotion
		var motion_b := b as InputEventJoypadMotion
		return motion_a.axis == motion_b.axis \
			and signf(motion_a.axis_value) == signf(motion_b.axis_value) \
			and (motion_a.device == motion_b.device or motion_a.device < 0 or motion_b.device < 0)
	return false


func _joypad_button_name(button_index: int) -> String:
	var names := {
		JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
		JOY_BUTTON_BACK: "View", JOY_BUTTON_START: "Menu",
		JOY_BUTTON_LEFT_STICK: "LS drücken", JOY_BUTTON_RIGHT_STICK: "RS drücken",
		JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB",
		JOY_BUTTON_DPAD_UP: "D-Pad ↑", JOY_BUTTON_DPAD_DOWN: "D-Pad ↓",
		JOY_BUTTON_DPAD_LEFT: "D-Pad ←", JOY_BUTTON_DPAD_RIGHT: "D-Pad →",
	}
	return str(names.get(button_index, "Taste %d" % button_index))


func _joypad_axis_name(axis: int) -> String:
	var names := {
		JOY_AXIS_LEFT_X: "Linker Stick X", JOY_AXIS_LEFT_Y: "Linker Stick Y",
		JOY_AXIS_RIGHT_X: "Rechter Stick X", JOY_AXIS_RIGHT_Y: "Rechter Stick Y",
		JOY_AXIS_TRIGGER_LEFT: "LT", JOY_AXIS_TRIGGER_RIGHT: "RT",
	}
	return str(names.get(axis, "Achse %d" % axis))


func _normalize_joypad_event(event: InputEvent) -> InputEvent:
	if event is InputEventJoypadButton:
		var button := event.duplicate() as InputEventJoypadButton
		if button.button_index < 0 or button.button_index >= JOY_BUTTON_MAX:
			return null
		button.device = -1
		button.pressed = true
		return button
	if event is InputEventJoypadMotion:
		var motion := event.duplicate() as InputEventJoypadMotion
		if motion.axis < 0 or motion.axis >= JOY_AXIS_MAX or is_zero_approx(motion.axis_value):
			return null
		motion.device = -1
		motion.axis_value = -1.0 if motion.axis_value < 0.0 else 1.0
		return motion
	return null


func _serialize_joypad_event(event: InputEvent) -> Dictionary:
	if event is InputEventJoypadButton:
		return {"type": "button", "index": (event as InputEventJoypadButton).button_index}
	var motion := event as InputEventJoypadMotion
	return {"type": "axis", "index": motion.axis, "direction": -1 if motion.axis_value < 0.0 else 1}


func _deserialize_joypad_event(data: Variant) -> InputEvent:
	if not data is Dictionary:
		return null
	var binding: Dictionary = data
	var index := int(binding.get("index", -1))
	match str(binding.get("type", "")):
		"button":
			if index < 0 or index >= JOY_BUTTON_MAX:
				return null
			var button := InputEventJoypadButton.new()
			button.device = -1
			button.button_index = index
			button.pressed = true
			return button
		"axis":
			if index < 0 or index >= JOY_AXIS_MAX:
				return null
			var motion := InputEventJoypadMotion.new()
			motion.device = -1
			motion.axis = index
			motion.axis_value = -1.0 if int(binding.get("direction", 1)) < 0 else 1.0
			return motion
	return null


func _get_joypad_events(action: StringName) -> Array[InputEvent]:
	var events: Array[InputEvent] = []
	if not InputMap.has_action(action):
		return events
	for event in InputMap.action_get_events(action):
		if event is InputEventJoypadButton or event is InputEventJoypadMotion:
			events.append((event as InputEvent).duplicate())
	return events


func _erase_joypad_events(action: StringName) -> void:
	for event in InputMap.action_get_events(action).duplicate():
		if event is InputEventJoypadButton or event is InputEventJoypadMotion:
			InputMap.action_erase_event(action, event)


func _load_binding_overrides() -> void:
	if _binding_config.load(BINDING_CONFIG_PATH) != OK:
		_binding_config = ConfigFile.new()
		return
	if int(_binding_config.get_value("meta", "version", 0)) != BINDING_CONFIG_VERSION:
		_binding_config = ConfigFile.new()
		return
	if not _binding_config.has_section("bindings"):
		return
	for action_name in _binding_config.get_section_keys("bindings"):
		var action := StringName(action_name)
		if not InputMap.has_action(action):
			continue
		var event := _deserialize_joypad_event(_binding_config.get_value("bindings", action_name))
		if event == null:
			continue
		_erase_joypad_events(action)
		InputMap.action_add_event(action, event)


func _save_binding_config() -> void:
	var error := _binding_config.save(BINDING_CONFIG_PATH)
	if error != OK:
		push_warning("GamepadService: failed to save controller bindings (%d)" % error)


func _set_input_source(source: String, device_id: int) -> void:
	if last_input_source == source and last_device_id == device_id:
		return
	last_input_source = source
	last_device_id = device_id
	input_source_changed.emit(last_input_source, last_device_id)


func _on_joy_connection_changed(device_id: int, connected: bool) -> void:
	_register_joypad(device_id, connected)


func _register_joypad(device_id: int, connected: bool) -> void:
	if connected:
		_connected_joypads[device_id] = {
			"name": Input.get_joy_name(device_id),
			"guid": Input.get_joy_guid(device_id),
			"known_layout": Input.is_joy_known(device_id),
		}
	else:
		_connected_joypads.erase(device_id)
		_clear_held_axis_actions(&"", device_id)
		if last_input_source == SOURCE_JOYPAD and last_device_id == device_id:
			_set_input_source(SOURCE_KEYBOARD_MOUSE, -1)
	var joy_name := str(_connected_joypads.get(device_id, {}).get("name", ""))
	var known_layout := bool(_connected_joypads.get(device_id, {}).get("known_layout", false))
	joypad_status_changed.emit(device_id, connected, known_layout, joy_name)


func connected_devices() -> Array[Dictionary]:
	var devices: Array[Dictionary] = []
	for device_id in _connected_joypads:
		var info: Dictionary = _connected_joypads[device_id].duplicate()
		info["device_id"] = int(device_id)
		devices.append(info)
	devices.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["device_id"]) < int(b["device_id"]))
	return devices


func is_known_layout(device_id: int) -> bool:
	return Input.is_joy_known(device_id)


func last_source_label() -> String:
	return "Controller" if last_input_source == SOURCE_JOYPAD else "Tastatur/Maus"
