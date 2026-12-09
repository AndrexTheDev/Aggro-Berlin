class_name GamepadService
extends Node
## Tracks connected joypads and the last meaningful input source.
## It does not guess Xbox identity from a model name/GUID and never handles
## gameplay actions; InputMap remains the sole action-binding layer.

signal input_source_changed(source: String, device_id: int)
signal joypad_status_changed(device_id: int, connected: bool, known_layout: bool, joy_name: String)

const SOURCE_KEYBOARD_MOUSE := "keyboard_mouse"
const SOURCE_JOYPAD := "joypad"
const MOTION_ACTIVITY_THRESHOLD := 0.35

var last_input_source := SOURCE_KEYBOARD_MOUSE
var last_device_id := -1
var _connected_joypads: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not Input.joy_connection_changed.is_connected(_on_joy_connection_changed):
		Input.joy_connection_changed.connect(_on_joy_connection_changed)
	for device_id in Input.get_connected_joypads():
		_register_joypad(int(device_id), true)


func _input(event: InputEvent) -> void:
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
