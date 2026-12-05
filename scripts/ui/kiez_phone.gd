class_name KiezPhone
extends CanvasLayer
## ============================================================
## KiezPhone — GTA5-Smartphone (Phase 11)
## ------------------------------------------------------------
## P öffnet das Handy (unten rechts, wie GTA5). Tabs: Kontakte
## (Anrufen → Dialog/Cutscene oder Service) und Aufträge (direkt
## annehmen, spart den Weg zum Kiez-Boss). Muster: open-theft-auto
## phone.gd (MIT) + godot_dialogue_manager (MIT, stateless Dialoge).
## ------------------------------------------------------------
## PERFORMANCE: nur ein Panel pro Tab, rebuild bei Tab-Wechsel;
## _process nur Input-Toggle + 4-Hz-Uhr (keine Per-Frame-Layouts).
## ============================================================

signal call_contact(id: String)

var _root: PanelContainer = null
var _list: VBoxContainer = null
var _clock_label: Label = null
var _tab: int = 0
var _clock_accum: float = 0.0


func _ready() -> void:
	layer = 17
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("kiez_phone")
	_build()
	visible = false
	# Phase 11: Anruf -> Story-Cutscene / Service (Autoload Story).
	if has_node("/root/Story"):
		call_contact.connect(get_node("/root/Story").call_contact)


func _build() -> void:
	_root = PanelContainer.new()
	_root.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_root.position = Vector2(-300, -460)
	_root.custom_minimum_size = Vector2(280, 440)
	add_child(_root)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	_root.add_child(box)

	var head := HBoxContainer.new()
	box.add_child(head)
	var title := Label.new()
	title.text = "KiezFon"
	title.add_theme_font_size_override("font_size", 18)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	_clock_label = Label.new()
	_clock_label.add_theme_color_override("font_color", Color(0.6, 0.9, 0.7))
	_clock_label.add_theme_font_size_override("font_size", 14)
	head.add_child(_clock_label)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	box.add_child(tabs)
	var b_contacts := Button.new()
	b_contacts.text = "Kontakte"
	b_contacts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_contacts.pressed.connect(func() -> void: _set_tab(0))
	tabs.add_child(b_contacts)
	var b_jobs := Button.new()
	b_jobs.text = "Aufträge"
	b_jobs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_jobs.pressed.connect(func() -> void: _set_tab(1))
	tabs.add_child(b_jobs)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 4)
	scroll.add_child(_list)

	var hint := Label.new()
	hint.text = "P: schließen • Anrufen kostet nichts"
	hint.add_theme_color_override("font_color", Color(0.5, 0.55, 0.6))
	hint.add_theme_font_size_override("font_size", 11)
	box.add_child(hint)
	_set_tab(0)


func _set_tab(tab: int) -> void:
	_tab = tab
	_rebuild()


func _rebuild() -> void:
	for ch in _list.get_children():
		_list.remove_child(ch)
		ch.queue_free()
	if _tab == 0:
		for c in StorySystem.CONTACTS:
			var b := Button.new()
			b.text = "%s\n%s" % [c["name"], c["role"]]
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			b.custom_minimum_size = Vector2(0, 44)
			b.pressed.connect(_on_call.bind(str(c["id"])))
			_list.add_child(b)
	else:
		if not has_node("/root/Missions"):
			return
		var ms := get_node("/root/Missions")
		for m in ms.get_catalog():
			var b := Button.new()
			b.text = "%s\n%d € • %s" % [m["title"], m["cash"], m["district"]]
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			b.custom_minimum_size = Vector2(0, 44)
			b.pressed.connect(_on_accept.bind(str(m["id"])))
			_list.add_child(b)


func _on_call(id: String) -> void:
	close()
	emit_signal("call_contact", id)


func _on_accept(id: String) -> void:
	if has_node("/root/Missions"):
		get_node("/root/Missions").accept_mission(id)
	close()


func open() -> void:
	if Game.paused or Game.cutscene_active:
		return
	Game.phone_active = true
	visible = true
	_rebuild()
	_update_clock()


func close() -> void:
	Game.phone_active = false
	visible = false


func is_open() -> bool:
	return Game.phone_active


func _process(delta: float) -> void:
	if Input.is_action_just_pressed("phone"):
		if is_open():
			close()
		elif not Game.cutscene_active and not Game.map_active:
			open()
	elif is_open() and (Game.cutscene_active or Game.paused):
		close()
	if is_open():
		_clock_accum += delta
		if _clock_accum >= 0.25:
			_clock_accum = 0.0
			_update_clock()


func _update_clock() -> void:
	if _clock_label == null:
		return
	var hour := 9.0
	var day := 0
	var dn := get_tree().get_first_node_in_group("day_night") as DayNight
	if dn != null:
		hour = dn.get_hour()
		day = dn.get_day()
	# Phase 21: Uhrzeit + Spieltag + Jahreszeit (Berlin-Seasons).
	_clock_label.text = "%02d:%02d · %s" % [int(hour), int(fmod(hour, 1.0) * 60.0), SeasonLib.label(day)]
