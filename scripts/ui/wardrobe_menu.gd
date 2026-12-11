class_name WardrobeMenu
extends CanvasLayer
## ============================================================
## WardrobeMenu — Kleiderschrank-Menü (Phase 70)
## ------------------------------------------------------------
## Slots, Sets und Kauf aus dem Katalog (Lieferung ins Versteck).
## Gleiches Muster wie POIService: nur bei Öffnung/Klick neu
## gebaut, _process koppelt nur Sichtbarkeit + Maus an
## Game.travel_menu_active (`ui_cancel` schließt über Game).
## ============================================================

var _cs: ClothingSystem = null
var _menu: PanelContainer = null
var _list: VBoxContainer = null
var _hint: Label = null
var _open: bool = false


func _ready() -> void:
	layer = 12
	process_mode = Node.PROCESS_MODE_ALWAYS
	_cs = get_parent() as ClothingSystem
	_menu = PanelContainer.new()
	_menu.position = Vector2(12, 120)
	_menu.size = Vector2(520, 560)
	_menu.visible = false
	add_child(_menu)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(500, 540)
	_menu.add_child(scroll)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 4)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	if not Gamepad.joypad_binding_changed.is_connected(_on_joypad_binding_changed):
		Gamepad.joypad_binding_changed.connect(_on_joypad_binding_changed)


func open() -> void:
	_open = true
	Game.travel_menu_active = true
	_rebuild()
	_sync()


func close() -> void:
	if not _open:
		return
	_open = false
	Game.travel_menu_active = false
	_sync()
	Game.save_game()


func is_open() -> bool:
	return _open and _menu != null and _menu.visible


func _process(_delta: float) -> void:
	_sync()


## Sichtbarkeit + Maus an das Flag koppeln (`ui_cancel` schließt über Game).
func _sync() -> void:
	if _open and (not Game.travel_menu_active or Game.paused):
		_open = false   # von außen geschlossen (Esc, Pause)
	var should := _open
	if _menu.visible != should:
		_menu.visible = should
		if should:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			_focus_first_action()
		elif not Game.paused:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _focus_first_action() -> void:
	if _list == null:
		return
	for child in _list.get_children():
		var button := child as Button
		if button == null or button.disabled \
				or button.get_focus_mode_with_override() == Control.FOCUS_NONE:
			continue
		button.grab_focus()
		return


func _on_joypad_binding_changed(action: StringName) -> void:
	if action in [&"ui_cancel", &"ui_accept"]:
		_update_control_hint()


func _update_control_hint() -> void:
	if _hint == null:
		return
	var cancel_label := Gamepad.joypad_action_label(&"ui_cancel", "B")
	var accept_label := Gamepad.joypad_action_label(&"ui_accept", "A")
	_hint.text = "Esc: schließen · Enter/Space auswählen\nPad: %s schließen · %s auswählen" % [
		cancel_label, accept_label,
	]


# ------------------------------------------------------------
# Aufbau
# ------------------------------------------------------------

func _rebuild() -> void:
	# Alte Buttons SOFORT entfernen (queue_free ließe sie einen Frame
	# weiterklickbar — Geister-Buttons beim schnellen Wechsel).
	for ch in _list.get_children():
		_list.remove_child(ch)
		ch.queue_free()
	if _cs == null:
		return
	_label("Kleiderschrank — Geld: € %d" % Game.money, Color(0.5, 0.95, 0.6), 16)
	var set_id := _cs.active_set()
	var style := str(WardrobeLib.STYLE_NAMES.get(_cs.dominant_style(), "Zivil"))
	_label("Look: %s · Stil: %s" % [WardrobeLib.look_name(set_id) if set_id != "" else "Eigenbau", style], Color(0.9, 0.85, 0.7), 14)
	_label(_cs.status_line(), Color(0.6, 0.75, 0.85), 12)
	_hint = Label.new()
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.custom_minimum_size = Vector2(480, 0)
	_hint.add_theme_font_size_override("font_size", 12)
	_hint.add_theme_color_override("font_color", Color(0.75, 0.82, 0.95))
	_list.add_child(_hint)
	_update_control_hint()
	_label("— Sets —", Color(0.7, 0.8, 0.95), 13)
	for s in WardrobeLib.SETS:
		var sid := str(s["id"])
		var missing := _cs.missing_for_set(sid)
		var text := str(s["name"])
		if sid == set_id:
			text += "  ✓"
		if not missing.is_empty():
			var names: Array[String] = []
			for id in missing:
				names.append(WardrobeLib.piece_name(id))
			text += "  (fehlt: %s)" % ", ".join(names)
		_button(text, _on_set.bind(sid), not missing.is_empty())
	for slot in WardrobeLib.SLOTS:
		_label("— %s —" % str(WardrobeLib.SLOT_NAMES[slot]), Color(0.7, 0.8, 0.95), 13)
		for p in WardrobeLib.pieces_for_slot(slot):
			var pid := str(p["id"])
			var text := str(p["name"])
			var worn := str(_cs.equipped.get(slot, "")) == pid
			if worn:
				text += "  ✓"
			elif not _cs.is_owned(pid):
				var price := int(p["price"])
				text += (" — € %d" % price) if price > 0 else " — gratis"
			_button(text, _on_piece.bind(pid), false)
	_button("Schließen", close, false)
	if _menu.visible:
		_focus_first_action()


func _label(text: String, color: Color, size: int) -> void:
	var lbl := Label.new()
	lbl.text = text
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.custom_minimum_size = Vector2(480, 0)
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)
	_list.add_child(lbl)


func _button(text: String, cb: Callable, disabled: bool) -> void:
	var btn := Button.new()
	btn.text = text
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.disabled = disabled
	btn.pressed.connect(cb)
	_list.add_child(btn)


func _on_piece(piece_id: String) -> void:
	if _cs == null:
		return
	if _cs.is_owned(piece_id):
		_cs.equip(piece_id)
	else:
		_cs.buy(piece_id)
	_rebuild()


func _on_set(set_id: String) -> void:
	if _cs == null:
		return
	_cs.equip_set(set_id)
	_rebuild()
