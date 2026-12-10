class_name BerlinMapOverlay
extends CanvasLayer
## ============================================================
## BerlinMapOverlay — Schnellkarte (N) außerhalb des Pause-Menüs
## ------------------------------------------------------------
## GTA5-Karten-Overlay: viewport-responsive Vollkarte mittig, Welt läuft
## weiter, Spieler und Waffen sind blockiert (Game.map_active). Dieselbe
## Karte wie im Pause-Tab — kein zweiter Karten-Code, keine Extra-Textur.
## ------------------------------------------------------------
## PERFORMANCE: Control.draw nur bei Öffnung/Hover. Kein Per-Frame-
## Redraw, kein Shader. Eine Control-Instanz, wiederverwendet.
## ============================================================

const MAP_ASPECT := 13.0 / 8.0
const MAP_MAX_WIDTH := 1440.0
const MAP_SIDE_MARGIN := 24.0
const MAP_BOTTOM_RESERVED := 112.0

var _root: Control = null
var _map: BerlinFullMap = null
var _title: Label = null


func _ready() -> void:
	layer = 16
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.02, 0.04, 0.82)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	_map = BerlinFullMap.new()
	_map.set_anchors_preset(Control.PRESET_CENTER)
	_root.add_child(_map)
	get_viewport().size_changed.connect(_layout_map)
	_layout_map()
	_title = Label.new()
	_title.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_title.offset_top = -34.0
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 12)
	_title.add_theme_color_override("font_color", Color(0.75, 0.8, 0.88))
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_root.add_child(_title)
	_update_controller_hint()
	if Gamepad != null and not Gamepad.joypad_binding_changed.is_connected(_on_joypad_binding_changed):
		Gamepad.joypad_binding_changed.connect(_on_joypad_binding_changed)


func _pan_control_label() -> String:
	var labels: Array[String] = []
	for action in [&"ui_left", &"ui_right", &"ui_up", &"ui_down"]:
		for label in Gamepad.joypad_binding_summary(action).split(" / "):
			if label != "Nicht belegt" and not labels.has(label):
				labels.append(label)
	var has_dpad := false
	var has_left_stick := false
	for label in labels:
		has_dpad = has_dpad or label.begins_with("D-Pad")
		has_left_stick = has_left_stick or label.begins_with("Left Stick")
	if has_dpad and has_left_stick:
		return "D-Pad/LS"
	return ", ".join(labels) if not labels.is_empty() else "Stick"


func _controller_hint() -> String:
	return "%s/%s Zoom · %s pan · %s Mitte · %s schließen" % [
		Gamepad.joypad_action_label(&"aim", "LT"),
		Gamepad.joypad_action_label(&"throw", "RT"),
		_pan_control_label(),
		Gamepad.joypad_action_label(&"interact", "Y"),
		Gamepad.joypad_action_label(&"ui_cancel", "B"),
	]


func _update_controller_hint() -> void:
	if _title != null:
		_title.text = _controller_hint()


func _on_joypad_binding_changed(_action: StringName) -> void:
	_update_controller_hint()


## Kartenmaß auf den Viewport einpassen und Platz für die Fußzeile lassen.
## Die Funktion ist statisch, damit Standard- und Kleinstauflösung testbar sind.
static func map_rect_for_viewport(viewport_size: Vector2) -> Rect2:
	var available_width := maxf(viewport_size.x - MAP_SIDE_MARGIN * 2.0, 1.0)
	var available_height := maxf(viewport_size.y - MAP_BOTTOM_RESERVED, 1.0)
	var width := minf(available_width, available_height * MAP_ASPECT)
	width = minf(width, MAP_MAX_WIDTH)
	var size := Vector2(width, width / MAP_ASPECT)
	return Rect2((viewport_size - size) * 0.5, size)


func _layout_map() -> void:
	if _map == null or not is_instance_valid(_map) or get_viewport() == null:
		return
	var viewport_size := get_viewport().get_visible_rect().size
	var rect := map_rect_for_viewport(viewport_size)
	_map.offset_left = rect.position.x - viewport_size.x * 0.5
	_map.offset_right = rect.end.x - viewport_size.x * 0.5
	_map.offset_top = rect.position.y - viewport_size.y * 0.5
	_map.offset_bottom = rect.end.y - viewport_size.y * 0.5
	_map.refresh()


func open() -> void:
	Game.map_active = true
	visible = true
	_layout_map()
	_map.refresh()
	_map.grab_focus()


func close() -> void:
	Game.map_active = false
	visible = false
	if _map != null:
		_map.release_focus()


func is_open() -> bool:
	return Game.map_active


func get_map() -> BerlinFullMap:
	return _map


func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("full_map"):
		if is_open():
			close()
		elif not Game.paused and not Game.cutscene_active:
			open()
	elif is_open() and Input.is_action_just_pressed("ui_cancel"):
		close()
