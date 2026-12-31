extends CanvasLayer
## Phase 94 — small in-game host/join surface for the experimental co-op session.

const DEFAULT_PORT := 27870
const PANEL_COLOR := Color(0.035, 0.055, 0.075, 0.97)
const ACCENT_COLOR := Color(0.95, 0.68, 0.22)

var _root: Control
var _address_input: LineEdit
var _port_input: LineEdit
var _peer_selector: OptionButton
var _slot_selector: OptionButton
var _assign_button: Button
var _host_button: Button
var _join_button: Button
var _leave_button: Button
var _status_label: Label
var _assignment_label: Label
var _assignment_section: VBoxContainer
var _assigned_slots: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 30
	_build_ui()
	visible = true
	_root.visible = false
	CoopSession.state_changed.connect(_on_session_state_changed)
	CoopSession.remote_peer_joined.connect(_on_peer_changed)
	CoopSession.remote_peer_left.connect(_on_peer_changed)
	CoopSession.guest_profile_slot_assigned.connect(_on_slot_assigned)
	CoopSession.join_failed.connect(_on_join_failed)
	CoopSession.host_lost.connect(_on_host_lost)
	_refresh_ui()


func _input(event: InputEvent) -> void:
	if not event is InputEventKey:
		return
	var key_event := event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return
	if key_event.keycode == KEY_F8 and not Game.paused:
		_set_panel_visible(not _root.visible)
		get_viewport().set_input_as_handled()
	elif key_event.keycode == KEY_ESCAPE and _root.visible:
		_set_panel_visible(false)
		get_viewport().set_input_as_handled()


func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.01, 0.02, 0.03, 0.64)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(500.0, 0.0)
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = PANEL_COLOR
	panel_style.border_color = Color(ACCENT_COLOR, 0.85)
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(7)
	panel_style.content_margin_left = 24.0
	panel_style.content_margin_right = 24.0
	panel_style.content_margin_top = 20.0
	panel_style.content_margin_bottom = 20.0
	panel.add_theme_stylebox_override("panel", panel_style)
	center.add_child(panel)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 11)
	panel.add_child(content)
	var heading := Label.new()
	heading.text = "CO-OP · DIREKTE VERBINDUNG"
	heading.add_theme_color_override("font_color", ACCENT_COLOR)
	heading.add_theme_font_size_override("font_size", 22)
	content.add_child(heading)
	var disclaimer := Label.new()
	disclaimer.text = "Experimenteller Zwei-Peer-Test · F8 öffnet/schließt · "
	disclaimer.text += "Slotwahl ist nicht authentifiziert"
	disclaimer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	disclaimer.add_theme_font_size_override("font_size", 12)
	disclaimer.add_theme_color_override("font_color", Color(0.68, 0.76, 0.82))
	content.add_child(disclaimer)
	var separator := HSeparator.new()
	content.add_child(separator)
	var connection_form := GridContainer.new()
	connection_form.columns = 2
	connection_form.add_theme_constant_override("h_separation", 12)
	connection_form.add_theme_constant_override("v_separation", 8)
	content.add_child(connection_form)
	connection_form.add_child(_make_label("Adresse"))
	_address_input = LineEdit.new()
	_address_input.text = "127.0.0.1"
	_address_input.placeholder_text = "IP oder Hostname"
	_address_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	connection_form.add_child(_address_input)
	connection_form.add_child(_make_label("UDP-Port"))
	_port_input = LineEdit.new()
	_port_input.text = str(DEFAULT_PORT)
	_port_input.placeholder_text = "1–65535"
	_port_input.max_length = 5
	_port_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_port_input.text_submitted.connect(func(_text: String) -> void: _on_join_pressed())
	connection_form.add_child(_port_input)
	var connection_buttons := HBoxContainer.new()
	connection_buttons.add_theme_constant_override("separation", 8)
	content.add_child(connection_buttons)
	_host_button = _make_button("Host starten", _on_host_pressed)
	connection_buttons.add_child(_host_button)
	_join_button = _make_button("Beitreten", _on_join_pressed)
	connection_buttons.add_child(_join_button)
	_leave_button = _make_button("Verbindung trennen", _on_leave_pressed)
	connection_buttons.add_child(_leave_button)
	var assignment_heading := Label.new()
	_assignment_section = VBoxContainer.new()
	_assignment_section.add_theme_constant_override("separation", 8)
	content.add_child(_assignment_section)
	assignment_heading.text = "GASTPROFIL · NUR HOST"
	assignment_heading.add_theme_color_override("font_color", ACCENT_COLOR)
	assignment_heading.add_theme_font_size_override("font_size", 15)
	_assignment_section.add_child(assignment_heading)
	var assignment_form := GridContainer.new()
	assignment_form.columns = 2
	assignment_form.add_theme_constant_override("h_separation", 12)
	assignment_form.add_theme_constant_override("v_separation", 8)
	_assignment_section.add_child(assignment_form)
	assignment_form.add_child(_make_label("Verbundenes Gerät"))
	_peer_selector = OptionButton.new()
	_peer_selector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_peer_selector.item_selected.connect(func(_index: int) -> void: _refresh_slot_options())
	assignment_form.add_child(_peer_selector)
	assignment_form.add_child(_make_label("Dauerhafter Slot"))
	_slot_selector = OptionButton.new()
	_slot_selector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	assignment_form.add_child(_slot_selector)
	_assign_button = _make_button("Slot zuweisen", _on_assign_pressed)
	_assignment_section.add_child(_assign_button)
	_assignment_label = _make_label("Warte auf einen Gast …")
	_assignment_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_assignment_section.add_child(_assignment_label)
	_status_label = _make_label("")
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(_status_label)
	var footer := _make_label(
		"Aktuell unterstützt diese Testsession einen Gast. Bewegen/Missionen bleiben zustandsvalidiert."
	)
	footer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	footer.add_theme_font_size_override("font_size", 11)
	content.add_child(footer)


func _make_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", Color(0.85, 0.89, 0.92))
	return label


func _make_button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(action)
	return button


func _set_panel_visible(open: bool) -> void:
	_root.visible = open
	Game.coop_lobby_active = open
	if open:
		_refresh_ui()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if Game.paused else Input.MOUSE_MODE_CAPTURED


func _refresh_ui() -> void:
	var offline := CoopSession.get_state() == CoopSessionService.State.OFFLINE
	_host_button.visible = offline
	_join_button.visible = offline
	_leave_button.visible = not offline
	_address_input.editable = offline
	_port_input.editable = offline
	var is_host := CoopSession.is_host()
	_assignment_section.visible = is_host
	_status_label.text = _session_status()
	if is_host:
		_peer_selector.clear()
		for peer_id in CoopSession.get_remote_peer_ids():
			_peer_selector.add_item("Gastpeer %d" % peer_id)
			_peer_selector.set_item_metadata(_peer_selector.item_count - 1, peer_id)
		if _peer_selector.item_count > 0:
			_peer_selector.select(0)
		_refresh_slot_options()
	elif offline:
		_assignment_label.text = "Der Host weist dem Gast einen dauerhaften Fortschritts-Slot zu."


func _refresh_slot_options() -> void:
	if not CoopSession.is_host():
		return
	_slot_selector.clear()
	for slot_index in CoopSession.guest_profile_slots.get_available_slots():
		_slot_selector.add_item("Gast-Slot %02d" % slot_index)
		_slot_selector.set_item_metadata(_slot_selector.item_count - 1, slot_index)
	_assign_button.disabled = _peer_selector.item_count == 0 or _slot_selector.item_count == 0
	if _peer_selector.item_count == 0:
		_assignment_label.text = "Warte auf einen Gast …"
	elif _slot_selector.item_count == 0:
		_assignment_label.text = "Kein freier Gast-Slot vorhanden."


func _on_host_pressed() -> void:
	var port := _read_port()
	if port < 1:
		return
	var result := CoopSession.start_host(port)
	_refresh_ui()
	if result != OK:
		_status_label.text = "Host konnte nicht starten: %s" % error_string(result)


func _on_join_pressed() -> void:
	var port := _read_port()
	if port < 1:
		return
	var result := CoopSession.join_direct(_address_input.text, port)
	_refresh_ui()
	if result != OK:
		_status_label.text = "Verbindung konnte nicht starten: %s" % error_string(result)


func _on_leave_pressed() -> void:
	CoopSession.leave_session()
	_assigned_slots.clear()
	_refresh_ui()


func _on_assign_pressed() -> void:
	if _peer_selector.item_count == 0 or _slot_selector.item_count == 0:
		return
	var peer_id := int(_peer_selector.get_item_metadata(_peer_selector.selected))
	var slot_index := int(_slot_selector.get_item_metadata(_slot_selector.selected))
	if CoopSession.guest_profile_slots.assign(peer_id, slot_index):
		_assigned_slots[peer_id] = slot_index
		_refresh_ui()
	else:
		_status_label.text = "Slot ist belegt oder die Zuweisung wurde abgelehnt."
		_refresh_ui()


func _on_session_state_changed(_state: int) -> void:
	if CoopSession.get_state() == CoopSessionService.State.OFFLINE:
		_assigned_slots.clear()
	_refresh_ui()


func _on_peer_changed(peer_id: int) -> void:
	if not CoopSession.get_remote_peer_ids().has(peer_id):
		_assigned_slots.erase(peer_id)
	_refresh_ui()


func _on_slot_assigned(peer_id: int, slot_index: int) -> void:
	_assigned_slots[peer_id] = slot_index
	_refresh_ui()
	_assignment_label.text = "Gastpeer %d nutzt Gast-Slot %02d." % [peer_id, slot_index]


func _on_join_failed() -> void:
	call_deferred("_show_status_message", "Verbindung fehlgeschlagen. Adresse und Port prüfen.")


func _on_host_lost() -> void:
	_assigned_slots.clear()
	call_deferred("_show_status_message", "Host-Verbindung verloren.")


func _show_status_message(message: String) -> void:
	_status_label.text = message


func _session_status() -> String:
	match CoopSession.get_state():
		CoopSessionService.State.OFFLINE:
			return "Offline"
		CoopSessionService.State.HOSTING:
			return "Host aktiv · Port %d · warte auf Gast" % int(_port_input.text)
		CoopSessionService.State.CONNECTING:
			return "Verbinde mit %s:%s …" % [_address_input.text, _port_input.text]
		CoopSessionService.State.CONNECTED:
			return "Mit Host verbunden · Peer-ID %d" % CoopSession.get_local_peer_id()
	return "Unbekannter Sitzungsstatus"


func _read_port() -> int:
	if not _port_input.text.is_valid_int():
		_status_label.text = "Port muss eine ganze Zahl zwischen 1 und 65535 sein."
		return -1
	var port := _port_input.text.to_int()
	if port < 1 or port > 65535:
		_status_label.text = "Port muss eine ganze Zahl zwischen 1 und 65535 sein."
		return -1
	return port
