class_name WeaponWheel
extends Node
## ============================================================
## WeaponWheel — GTA5-Waffenrad (Phase 10, Halten von Tab)
## ------------------------------------------------------------
## Muster adaptiert von godot-radial-menu-control (MIT): radiale
## Sektoren via Control.draw, Mauswinkel wählt, Loslassen rüstet aus.
## Slot 0 = Fäuste, danach die Waffen aus Game.weapon_locker (max 8).
## ------------------------------------------------------------
## PERFORMANCE: nur sichtbar solange Tab gehalten; _draw nur bei
## Auswahlwechsel (queue_redraw), keine Per-Frame-Allokation.
## ============================================================

var _layer: CanvasLayer
var _canvas: Control
var _active: bool = false
var _controller_mode: bool = false
var _controller_device_id: int = -1
var _selection: int = -1
var _items: Array[Dictionary] = []   # {name, ammo, is_fists, melee}
var _center_label: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("weapon_wheel")
	if Gamepad != null and not Gamepad.joypad_status_changed.is_connected(_on_joypad_status_changed):
		Gamepad.joypad_status_changed.connect(_on_joypad_status_changed)
	_layer = CanvasLayer.new()
	_layer.layer = 14
	_layer.visible = false
	add_child(_layer)
	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_wheel)
	_layer.add_child(_canvas)
	_center_label = Label.new()
	_center_label.set_anchors_preset(Control.PRESET_CENTER)
	_center_label.position = Vector2(-140, -20)
	_center_label.size = Vector2(280, 40)
	_center_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_center_label.add_theme_color_override("font_color", Color(1, 1, 1))
	_center_label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_center_label.add_theme_constant_override("outline_size", 4)
	_center_label.add_theme_font_size_override("font_size", 18)
	_canvas.add_child(_center_label)


func _unhandled_input(event: InputEvent) -> void:
	if Gamepad.joypad_action_just_pressed(event, &"weapon_wheel"):
		if Game.paused or Game.workbench_active or Game.mission_menu_active or Game.travel_menu_active or Game.transit_riding or Game.phone_active or Game.map_active or Game.tuning_active or Game.cutscene_active:
			return
		var from_joypad := event is InputEventJoypadButton or event is InputEventJoypadMotion
		_open(from_joypad, event.device if from_joypad else -1)
		get_viewport().set_input_as_handled()
	elif event.is_action_released("weapon_wheel") and _active:
		_close(true)
		get_viewport().set_input_as_handled()
	elif _active and event is InputEventMouseMotion:
		_controller_mode = false
		_update_selection()
	elif _active and event is InputEventJoypadMotion:
		_controller_mode = true
		_controller_device_id = event.device
		_update_controller_selection()


func _process(_delta: float) -> void:
	if _active and _controller_mode:
		_update_controller_selection()


func _on_joypad_status_changed(device_id: int, connected: bool, _known_layout: bool, _joy_name: String) -> void:
	if _active and _controller_mode and not connected \
		and (_controller_device_id < 0 or device_id == _controller_device_id):
		# The held action may never emit a release after unplugging. Cancel rather
		# than equipping a weapon from an abandoned selection.
		_close(false)


func _open(controller_mode: bool = false, controller_device_id: int = -1) -> void:
	_items.clear()
	_items.append({"name": "Fäuste", "ammo": -1, "is_fists": true})
	for d in Game.weapon_locker:
		_items.append({"name": str(d.get("name", "Waffe")), "ammo": int(d.get("ammo", 0)), "is_fists": false, "melee": ""})
	# Phase 75: Nahkampfmittel hinter den Schusswaffen (Indizes der Schusswaffen
	# bleiben stabil — Slot 0 = Fäuste, danach der Locker).
	for id in MeleeLib.ids():
		if id != MeleeLib.FISTS and Game.melee_uses(id) != 0:
			_items.append({"name": MeleeLib.summary(id, Game.melee_uses(id)), "ammo": -1,
				"is_fists": false, "melee": id})
	_active = true
	_controller_mode = controller_mode
	_controller_device_id = controller_device_id if controller_mode else -1
	_selection = -1
	Game.weapon_wheel_active = true
	_layer.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if _controller_mode:
		_center_label.text = "Waffe wählen"
	else:
		_update_selection()
	_canvas.queue_redraw()


func _close(equip_it: bool) -> void:
	if equip_it and _selection >= 0 and _selection < _items.size():
		var player := get_tree().get_first_node_in_group("player") as PlayerController
		var ws := player.get_weapon_system() if player != null else null
		if ws != null:
			if _items[_selection]["is_fists"]:
				ws.unequip()
			elif str(_items[_selection].get("melee", "")) != "":
				ws.equip_melee(str(_items[_selection]["melee"]))
			else:
				ws.equip(Game.deserialize_weapon(Game.weapon_locker[_selection - 1]))
	_active = false
	_controller_mode = false
	_controller_device_id = -1
	Game.weapon_wheel_active = false
	_layer.visible = false
	if not Game.paused:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Mauswinkel relativ zur Bildschirmmitte -> Sektorindex.
func _update_selection() -> void:
	var vp := get_viewport().get_visible_rect().size
	var mouse := get_viewport().get_mouse_position()
	var delta := mouse - vp * 0.5
	var next := _selection_for_direction(delta) if delta.length() >= 30.0 else -1
	if next != _selection:
		_selection = next
		_update_selection_label()


func _update_controller_selection() -> void:
	var stick := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	if stick.length() < 0.22:
		return
	var next := _selection_for_direction(stick)
	if next != _selection:
		_selection = next
		_update_selection_label()


func _selection_for_direction(direction: Vector2) -> int:
	if _items.is_empty():
		return -1
	var ang := atan2(direction.y, direction.x) + PI   # 0..TAU
	return int(ang / TAU * float(_items.size())) % _items.size()


func _update_selection_label() -> void:
	if _selection >= 0 and _selection < _items.size():
		var it := _items[_selection]
		if it["is_fists"] or str(it.get("melee", "")) != "":
			_center_label.text = str(it["name"])
		else:
			_center_label.text = "%s  (%d)" % [str(it["name"]), int(it["ammo"])]
	else:
		_center_label.text = "Waffe wählen"
	_canvas.queue_redraw()


func _draw_wheel() -> void:
	if not _active:
		return
	var vp := _canvas.size
	var c := vp * 0.5
	var n := _items.size()
	var r_outer := minf(vp.x, vp.y) * 0.32
	var r_inner := r_outer * 0.42
	# Dunkler Hintergrund-Ring.
	_canvas.draw_circle(c, r_outer + 8.0, Color(0.02, 0.03, 0.05, 0.75))
	for i in n:
		var a0 := float(i) / n * TAU - PI
		var a1 := float(i + 1) / n * TAU - PI
		var col := Color(0.12, 0.14, 0.18, 0.9)
		if i == _selection:
			col = Color(0.85, 0.7, 0.2, 0.95)
		# Sektor als Polygon (Ring-Segment).
		var pts := PackedVector2Array()
		var steps := 8
		for s in range(steps + 1):
			var a := lerpf(a0, a1, float(s) / steps)
			pts.append(c + Vector2(cos(a), sin(a)) * r_outer)
		for s in range(steps, -1, -1):
			var a := lerpf(a0, a1, float(s) / steps)
			pts.append(c + Vector2(cos(a), sin(a)) * r_inner)
		_canvas.draw_colored_polygon(pts, col)
		# Beschriftung am Sektorzentrum.
		var amid := (a0 + a1) * 0.5
		var lp := c + Vector2(cos(amid), sin(amid)) * (r_outer + r_inner) * 0.5
		var name := str(_items[i]["name"])
		if name.length() > 14:
			name = name.substr(0, 13) + "…"
		_canvas.draw_string(ThemeDB.fallback_font, lp + Vector2(-40, 4), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 1, 1) if i != _selection else Color(0.1, 0.1, 0.1))
	# Innerer Kreis (Hub).
	_canvas.draw_circle(c, r_inner - 4.0, Color(0.05, 0.06, 0.09, 0.95))


## Test-API: Rad öffnen, Sektor wählen, ausführen (ohne echte Maus).
func force_select(index: int) -> void:
	_selection = clampi(index, -1, _items.size() - 1)


func is_active() -> bool:
	return _active


func get_item_count() -> int:
	return _items.size()
