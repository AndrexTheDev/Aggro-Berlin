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
var _tabs: HBoxContainer = null
var _list: VBoxContainer = null
var _clock_label: Label = null
var _hint_label: Label = null
var _dn_icon: TextureRect = null
var _tab: int = 0
var _clock_accum: float = 0.0


func _ready() -> void:
	layer = 17
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("kiez_phone")
	_build()
	visible = false
	if Gamepad != null and not Gamepad.joypad_binding_changed.is_connected(_on_joypad_binding_changed):
		Gamepad.joypad_binding_changed.connect(_on_joypad_binding_changed)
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
	var head_icon := UIIcons.rect("talk", 20.0)   # Phase 42 (CC0): Fon-Symbol
	head.add_child(head_icon)
	var title := Label.new()
	title.text = "KiezFon"
	title.add_theme_font_size_override("font_size", 18)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	_clock_label = Label.new()
	_clock_label.add_theme_color_override("font_color", Color(0.6, 0.9, 0.7))
	_clock_label.add_theme_font_size_override("font_size", 14)
	_dn_icon = UIIcons.rect("day", 16.0)   # Phase 42 (CC0): Tag/Nacht-Piktogramm neben der Uhr
	_dn_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	head.add_child(_dn_icon)
	head.add_child(_clock_label)

	_tabs = HBoxContainer.new()
	_tabs.add_theme_constant_override("separation", 6)
	box.add_child(_tabs)
	var b_contacts := Button.new()
	b_contacts.text = "Kontakte"
	b_contacts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_contacts.pressed.connect(func() -> void: _set_tab(0))
	UIIcons.apply(b_contacts, "chat")
	_tabs.add_child(b_contacts)
	var b_jobs := Button.new()
	b_jobs.text = "Aufträge"
	b_jobs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_jobs.pressed.connect(func() -> void: _set_tab(1))
	UIIcons.apply(b_jobs, "journal")
	_tabs.add_child(b_jobs)
	var b_stocks := Button.new()
	b_stocks.text = "Börse"
	b_stocks.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_stocks.pressed.connect(func() -> void: _set_tab(2))
	UIIcons.apply(b_stocks, "upgrade")
	_tabs.add_child(b_stocks)
	# Phase 70: Kiez-Tab — aktueller Look + Werte (Text, keine neuen Icons).
	var b_kiez := Button.new()
	b_kiez.text = "Kiez"
	b_kiez.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_kiez.pressed.connect(func() -> void: _set_tab(3))
	_tabs.add_child(b_kiez)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 4)
	scroll.add_child(_list)

	_hint_label = Label.new()
	_hint_label.add_theme_color_override("font_color", Color(0.5, 0.55, 0.6))
	_hint_label.add_theme_font_size_override("font_size", 11)
	box.add_child(_hint_label)
	_update_controller_hint()
	_set_tab(0)


func _update_controller_hint() -> void:
	if _hint_label == null:
		return
	var close_label := Gamepad.joypad_action_label(&"ui_cancel", "B")
	var next_tab := Gamepad.joypad_action_label(&"weapon_wheel", "LB")
	var previous_tab := Gamepad.joypad_action_label(&"cover", "RB")
	_hint_label.text = "P / %s schließen • %s/%s Tabs wechseln" % [
		close_label, previous_tab, next_tab,
	]


func _on_joypad_binding_changed(_action: StringName) -> void:
	_update_controller_hint()


func _set_tab(tab: int) -> void:
	_tab = clampi(tab, 0, 3)
	_rebuild()
	if is_open():
		_focus_first_available()


func _focus_first_available() -> void:
	for child in _list.get_children():
		if child is Control and child.get_focus_mode_with_override() != Control.FOCUS_NONE:
			child.grab_focus()
			return
	for child in _tabs.get_children():
		if child is Control and child.get_focus_mode_with_override() != Control.FOCUS_NONE:
			child.grab_focus()
			return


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
	elif _tab == 1:
		if not has_node("/root/Missions"):
			return
		var ms := get_node("/root/Missions")
		# Phase 71: Fraktions-Aufträge erscheinen erst ab dem nötigen Kiez-Ruf.
		for m in ms.call("get_available_catalog"):
			var b := Button.new()
			var fid := str(m.get("faction", ""))
			b.text = "%s\n%d € • %s%s" % [m["title"], m["cash"], m["district"],
				(" • " + FactionLib.short_of(fid)) if fid != "" else ""]
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			b.custom_minimum_size = Vector2(0, 44)
			b.pressed.connect(_on_accept.bind(str(m["id"])))
			_list.add_child(b)
	elif _tab == 2:
		_rebuild_stocks()
	else:
		_rebuild_kiez()


## Phase 70: Kiez-Tab — Look, Stil, Werte, Kältestress.
func _rebuild_kiez() -> void:
	var cs := get_tree().get_first_node_in_group("clothing_system") as ClothingSystem
	if cs == null:
		_info("Klamotten nicht verfügbar.", Color(0.6, 0.75, 0.85))
		return
	var set_id := cs.active_set()
	_info("Look: %s" % (WardrobeLib.look_name(set_id) if set_id != "" else "Eigenbau"), Color(0.9, 0.85, 0.7))
	_info("Stil: %s" % str(WardrobeLib.STYLE_NAMES.get(cs.dominant_style(), "Zivil")), Color(0.7, 0.8, 0.95))
	for slot in WardrobeLib.SLOTS:
		_info("%s: %s" % [str(WardrobeLib.SLOT_NAMES[slot]), WardrobeLib.piece_name(str(cs.equipped.get(slot, "")))], Color(0.85, 0.88, 0.9))
	_info(cs.status_line(), Color(0.6, 0.75, 0.85))
	# Phase 74: Rausch/Kater/Vorrat auch im KiezFon (HUD zeigt es über BodySystem).
	var ix := get_tree().get_first_node_in_group("intox_system")
	if ix != null and ix.has_method("status"):
		var ist := str(ix.call("status"))
		if ist != "":
			_info(ist, Color(0.95, 0.75, 0.5))
	var cold := int(round(cs.cold_stress * 100.0))
	_info("Kältestress: %d %%" % cold, Color(0.6, 0.9, 0.7) if cold == 0 else Color(1.0, 0.6, 0.4))
	_info("Kleiderschrank im Versteck: wechseln, Sets, kaufen.", Color(0.5, 0.55, 0.6))
	# Phase 71: Kiez-Ruf der drei Fraktionen + „Wiedergutmachung".
	var fs := get_tree().get_first_node_in_group("faction_system") as FactionSystem
	if fs != null:
		_info("— Kiez-Ruf —", Color(0.9, 0.85, 0.7))
		for id in FactionLib.IDS:
			var r := fs.get_rep(id)
			var ri := int(round(r))
			_info("%s: %s%d (%s)" % [FactionLib.name_of(id), "+" if ri >= 0 else "", ri, FactionLib.tier_name(r)],
				FactionLib.color_of(id).lightened(0.45))
			if fs.can_make_amends(id):
				var b := Button.new()
				b.text = "Wiedergutmachung — € %d (+25, bis Neutral)" % FactionLib.MAKE_AMENDS_COST
				b.pressed.connect(_on_amends.bind(id))
				_list.add_child(b)
	# Phase 76: Kiez-Konflikt — Status + „Seite unterstützen".
	var kc := get_tree().get_first_node_in_group("kiez_conflict")
	if kc != null and bool(kc.call("is_active")):
		var st: Dictionary = kc.call("get_state")
		_info("— Kiez-Konflikt —", Color(1.0, 0.7, 0.4))
		_info(str(kc.call("status_text")), Color(0.95, 0.8, 0.6))
		if str(st.get("supported", "")) == "":
			for side in [str(st.get("a", "")), str(st.get("b", ""))]:
				if side == "":
					continue
				var sb := Button.new()
				sb.text = "%s unterstützen" % FactionLib.name_of(side)
				sb.pressed.connect(_on_support.bind(side))
				_list.add_child(sb)


func _on_amends(id: String) -> void:
	var fs := get_tree().get_first_node_in_group("faction_system") as FactionSystem
	if fs != null:
		fs.make_amends(id)
	_rebuild()


## Phase 76: Seite im Kiez-Konflikt unterstützen.
func _on_support(side: String) -> void:
	var kc := get_tree().get_first_node_in_group("kiez_conflict")
	if kc != null and kc.has_method("support"):
		kc.call("support", side)
	_rebuild()


func _info(text: String, color: Color) -> void:
	var lbl := Label.new()
	lbl.text = text
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.custom_minimum_size = Vector2(240, 0)
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.add_theme_color_override("font_color", color)
	_list.add_child(lbl)


## Phase 31: Börse-Tab (LCN/BAWSAQ) — Kurse, Bestand, Kauf/Verkauf.
func _rebuild_stocks() -> void:
	var ss := get_tree().get_first_node_in_group("stock_service")
	if ss == null:
		var info := Label.new()
		info.text = "Börse nicht verfügbar."
		_list.add_child(info)
		return
	var head := Label.new()
	head.text = "Geld: € %d  •  Depot: € %d" % [Game.money, int(ss.call("portfolio_value"))]
	head.add_theme_color_override("font_color", Color(0.5, 0.95, 0.6))
	_list.add_child(head)
	for ex in StockLib.EXCHANGES:
		var exl := Label.new()
		exl.text = "— %s —" % ex
		exl.add_theme_color_override("font_color", Color(0.7, 0.8, 0.95))
		_list.add_child(exl)
		for s in StockLib.STOCKS[ex]:
			var id := str(s["id"])
			var row := HBoxContainer.new()
			var lbl := Label.new()
			lbl.text = "%s  €%.2f  (%d)" % [id, float(ss.call("get_price", id)), int(ss.call("get_shares", id))]
			lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(lbl)
			var buy := Button.new()
			buy.text = "+1"
			buy.pressed.connect(_on_buy_stock.bind(id))
			row.add_child(buy)
			var sell := Button.new()
			sell.text = "−1"
			sell.pressed.connect(_on_sell_stock.bind(id))
			row.add_child(sell)
			_list.add_child(row)


func _on_buy_stock(id: String) -> void:
	var ss := get_tree().get_first_node_in_group("stock_service")
	if ss != null and ss.call("buy", id, 1):
		Game.show_hint("1× %s gekauft" % id, 1.2)
	else:
		Game.show_hint("Zu wenig Geld für %s" % id, 1.5)
	_rebuild()


func _on_sell_stock(id: String) -> void:
	var ss := get_tree().get_first_node_in_group("stock_service")
	if ss != null and ss.call("sell", id, 1):
		Game.show_hint("1× %s verkauft" % id, 1.2)
	else:
		Game.show_hint("Kein Bestand von %s" % id, 1.5)
	_rebuild()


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
	_update_controller_hint()
	Game.phone_active = true
	visible = true
	_rebuild()
	_focus_first_available()
	Game.tutorial_hint("phone")
	_update_clock()
	Sound.play_ui()   # Phase 42: Feedback-Tick


func close() -> void:
	Game.phone_active = false
	visible = false
	Sound.play_ui()   # Phase 42: Feedback-Tick


func is_open() -> bool:
	return Game.phone_active


func _unhandled_input(event: InputEvent) -> void:
	var is_joypad_event := event is InputEventJoypadButton or event is InputEventJoypadMotion
	if is_open() and is_joypad_event:
		if Gamepad.joypad_action_just_pressed(event, &"weapon_wheel"):
			_set_tab((_tab + 1) % 4)
			get_viewport().set_input_as_handled()
			return
		elif Gamepad.joypad_action_just_pressed(event, &"cover"):
			_set_tab(posmod(_tab - 1, 4))
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed("phone"):
		if not is_open() and not Game.cutscene_active and not Game.map_active:
			open()
			get_viewport().set_input_as_handled()
		elif is_open() and event is InputEventKey:
			# P bleibt als Tastatur-Toggle erhalten; ein D-Pad-Event, das
			# zugleich ui_up/down ist, darf das geöffnete Telefon nicht schließen.
			close()
			get_viewport().set_input_as_handled()
	elif is_open() and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if is_open() and (Game.cutscene_active or Game.paused):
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
	if _dn_icon != null:   # Phase 42: Berlin-Tag/Nacht grob (07:00–17:30 = Tag)
		_dn_icon.texture = UIIcons.tex("day" if hour >= 7.0 and hour < 17.5 else "night")
