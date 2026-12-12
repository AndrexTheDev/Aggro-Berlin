class_name LootMenu
extends CanvasLayer
## ============================================================
## LootMenu — Beute-Menü (Phase 73)
## ------------------------------------------------------------
## Links der durchsuchte Behälter (Kiste, Regal, Leiche, Beutel),
## rechts Taschen + Rucksack des Spielers. Inhalte werden nach und
## nach aufgedeckt (Tarkov: erst suchen, dann nehmen). Gleiches
## Menü-Muster wie POIService/WardrobeMenu: nur bei Öffnung/Klick neu
## gebaut, _process koppelt Sichtbarkeit + Maus an Game.travel_menu_active
## (Esc schließt über Game).
## ============================================================

const CELL := 46.0

var _open: bool = false
var _root: Control = null
var _left: LootGridView = null
var _pockets: LootGridView = null
var _pack: LootGridView = null
var _left_grid: GridInventory = null
var _source: Node = null
var _title: Label = null
var _status: Label = null
var _info: Label = null
var _weight: Label = null
var _pack_btn: Button = null
var _take_btn: Button = null
var _drop_btn: Button = null
var _loose_btn: Button = null
var _search_t: float = 0.0
var _hover_view: LootGridView = null
var _hover_index: int = -1
var _focused_view_index: int = 0
var _placement_from: LootGridView = null
var _placement_index: int = -1
var _placement_id: String = ""
var _placement_rot: bool = false
var _placement_cursor := Vector2i(-1, -1)
## Phase 83: Waffenfach (nur bei Quellen mit rack_info, z. B. Kofferraum).
var _rack: LootRackRow = null


func _ready() -> void:
	layer = 13
	add_to_group("loot_menu")
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.visible = false
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(dim)
	var panel := PanelContainer.new()
	panel.position = Vector2(250, 70)
	panel.custom_minimum_size = Vector2(780, 560)
	_root.add_child(panel)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 26)
	panel.add_child(cols)
	# --- links: Behälter ---
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 6)
	cols.add_child(lv)
	_title = _label("", Color(1.0, 0.86, 0.4), 18)
	lv.add_child(_title)
	_left = _view(false)
	lv.add_child(_left)
	_status = _label("", Color(0.65, 0.8, 0.95), 13)
	lv.add_child(_status)
	_take_btn = _button("Alles nehmen", _take_all)
	lv.add_child(_take_btn)
	# Waffenfach (nur bei Quellen mit rack_info: Kofferraum).
	_rack = LootRackRow.new()
	_rack.changed.connect(_refresh)
	lv.add_child(_rack)
	# --- rechts: Spieler ---
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 6)
	cols.add_child(rv)
	rv.add_child(_label("Taschen", Color(0.7, 0.8, 0.95), 14))
	_pockets = _view(true)
	rv.add_child(_pockets)
	_pack_btn = _button("Rucksack", _toggle_pack)
	rv.add_child(_pack_btn)
	_pack = _view(true)
	rv.add_child(_pack)
	_weight = _label("", Color(0.6, 0.9, 0.7), 13)
	rv.add_child(_weight)
	_info = _label("", Color(0.8, 0.8, 0.85), 13)
	_info.custom_minimum_size = Vector2(330, 96)
	rv.add_child(_info)
	_info.text = _controller_help()
	if Gamepad != null and not Gamepad.joypad_binding_changed.is_connected(_on_joypad_binding_changed):
		Gamepad.joypad_binding_changed.connect(_on_joypad_binding_changed)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	rv.add_child(row)
	_drop_btn = _button("Ablegen", _drop_hovered)
	_drop_btn.custom_minimum_size = Vector2(150, 0)
	row.add_child(_drop_btn)
	_loose_btn = _button("Lose ablegen", _drop_loose)
	_loose_btn.custom_minimum_size = Vector2(170, 0)
	_loose_btn.visible = false
	row.add_child(_loose_btn)
	var close_btn := _button("Schließen [Esc]", close)
	close_btn.custom_minimum_size = Vector2(170, 0)
	row.add_child(close_btn)


func _label(text: String, color: Color, size: int) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)
	return lbl


func _button(text: String, cb: Callable) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.pressed.connect(cb)
	return btn


func _view(player_side: bool) -> LootGridView:
	var v := LootGridView.new()
	v.cell = CELL
	v.player_side = player_side
	v.take_cap = _take_cap
	v.changed.connect(_commit)
	v.hover_changed.connect(_on_hover.bind(v))
	v.quick_requested.connect(_on_quick.bind(v))
	v.use_requested.connect(_on_use.bind(v))
	return v


# ------------------------------------------------------------
# Öffnen / Schließen
# ------------------------------------------------------------

func open_source(grid: GridInventory, title: String, source: Node) -> void:
	if _open or grid == null:
		return
	_open = true
	_left_grid = grid
	_source = source
	_title.text = title
	_search_t = 0.0
	_hover_view = null
	_hover_index = -1
	_focused_view_index = 0
	Game.travel_menu_active = true
	Game.loot_begin_edit()   # Raster wird direkt bearbeitet — kein Neuaufbau
	_refresh()
	_sync()


func close() -> void:
	if not _open:
		return
	_clear_placement()
	_open = false
	Game.travel_menu_active = false
	Game.loot_end_edit()
	_sync()
	Game.save_game()


func _exit_tree() -> void:
	_clear_placement()
	Game.loot_end_edit()


func is_open() -> bool:
	return _open and _root != null and _root.visible


func _process(delta: float) -> void:
	_sync()
	if not _open or _left_grid == null:
		return
	if _left_grid.hidden_count() > 0:
		_search_t -= delta
		while _search_t <= 0.0:
			var t := _left_grid.reveal_next()
			if t <= 0.0:
				break
			_search_t += t
			_left.queue_redraw()
		_update_status()
	if _focused_view_index == 0:
		_left.select_first_available()


func _input(event: InputEvent) -> void:
	if not _open:
		return
	for action in [&"ui_cancel", &"ui_left", &"ui_right", &"ui_up", &"ui_down", &"ui_accept", &"interact", &"reload"]:
		if not event.is_action_pressed(action):
			continue
		if event is InputEventJoypadMotion and not Gamepad.joypad_action_just_pressed(event, action):
			get_viewport().set_input_as_handled()
			return
		# While mouse drag-and-drop is active, R/X still toggles the drag rotation
		# in LootGridView rather than rotating the keyboard selection.
		if action == &"reload" and LootGridView._drag_active:
			return
		if _handle_navigation_action(action):
			get_viewport().set_input_as_handled()
			return


func _active_views() -> Array[LootGridView]:
	var views: Array[LootGridView] = [_left, _pockets]
	if _pack.visible:
		views.append(_pack)
	return views


func _focused_view() -> LootGridView:
	var views := _active_views()
	if views.is_empty():
		return null
	_focused_view_index = clampi(_focused_view_index, 0, views.size() - 1)
	return views[_focused_view_index]


func _focus_grid(step: int) -> void:
	var views := _active_views()
	if views.is_empty():
		return
	_focused_view_index = posmod(_focused_view_index + step, views.size())
	var view := views[_focused_view_index]
	if view.select_first_available():
		_on_hover(view.selected_index(), view)
	else:
		_on_hover(-1, view)


func _handle_navigation_action(action: StringName) -> bool:
	if _placement_from != null:
		return _handle_placement_action(action)
	if action == &"ui_cancel":
		close()
		return true
	if action == &"ui_left":
		_focus_grid(-1)
		return true
	if action == &"ui_right":
		_focus_grid(1)
		return true
	var view := _focused_view()
	if view == null:
		return false
	if action == &"ui_up":
		view.move_selection(-1)
		return true
	if action == &"ui_down":
		view.move_selection(1)
		return true
	var index := view.selected_index()
	if action == &"ui_accept":
		if index >= 0:
			_on_quick(index, view)
			view.select_first_available()
		return true
	if action == &"interact":
		if view.player_side and index >= 0:
			_on_use(index, view)
		else:
			_begin_placement(view, index)
		return true
	if action == &"reload":
		if index >= 0 and view.rotate_selected():
			return true
		Game.show_hint("Dieser Stapel lässt sich nicht drehen", 1.2)
		return true
	return false


func _begin_placement(from: LootGridView, index: int) -> void:
	if from == null or from.player_side or from.grid == null or index < 0 or index >= from.grid.stacks.size():
		Game.show_hint("Zum Platzieren erst einen Behälter-Stapel markieren", 1.5)
		return
	var stack: Dictionary = from.grid.stacks[index]
	if not bool(stack.get("seen", false)):
		return
	var id := str(stack["id"])
	if _take_cap(id) == 0:
		Game.show_hint("Traglast voll — zuerst Platz oder Traglast schaffen", 1.8)
		return
	_placement_from = from
	_placement_index = index
	_placement_id = id
	_placement_rot = bool(stack["rot"])
	var views := _active_views()
	_focused_view_index = -1
	for i in views.size():
		if views[i].player_side:
			_focused_view_index = i
			break
	if _focused_view_index < 0:
		_clear_placement()
		return
	var target := _focused_view()
	var first := target.grid.find_space(id) if target != null and target.grid != null else Vector3i(-1, -1, -1)
	if first.x >= 0:
		_placement_cursor = Vector2i(first.x, first.y)
		_placement_rot = first.z == 1
	else:
		_placement_cursor = Vector2i.ZERO
	_update_placement_preview()


func _handle_placement_action(action: StringName) -> bool:
	if action == &"ui_cancel" or action == &"interact":
		_cancel_placement()
		return true
	if action == &"ui_accept":
		_place_at_cursor()
		return true
	if action == &"ui_left":
		_move_placement_cursor(-1, 0)
		return true
	if action == &"ui_right":
		_move_placement_cursor(1, 0)
		return true
	if action == &"ui_up":
		_move_placement_cursor(0, -1)
		return true
	if action == &"ui_down":
		_move_placement_cursor(0, 1)
		return true
	if action == &"reload":
		var item_size := LootLib.size_of(_placement_id)
		if item_size.x != item_size.y:
			_placement_rot = not _placement_rot
			_update_placement_preview()
		return true
	return false


func _move_placement_cursor(dx: int, dy: int) -> void:
	var view := _focused_view()
	if view == null or view.grid == null:
		return
	var next := _placement_cursor + Vector2i(dx, dy)
	if next.x >= 0 and next.x < view.grid.cols and next.y >= 0 and next.y < view.grid.rows:
		_placement_cursor = next
		_update_placement_preview()
		return
	if dx == 0:
		return
	var views := _active_views()
	var current := views.find(view)
	var candidate := current + dx
	while candidate >= 0 and candidate < views.size():
		var next_view := views[candidate]
		if next_view.player_side and next_view.grid != null:
			_focused_view_index = candidate
			_placement_cursor = Vector2i(0 if dx > 0 else next_view.grid.cols - 1, clampi(_placement_cursor.y, 0, next_view.grid.rows - 1))
			_update_placement_preview()
			return
		candidate += dx


func _placement_can_place(target: LootGridView) -> bool:
	if _placement_from == null or _placement_from.grid == null or target == null \
			or not target.player_side or target.grid == null \
			or _placement_index < 0 or _placement_index >= _placement_from.grid.stacks.size():
		return false
	var source: Dictionary = _placement_from.grid.stacks[_placement_index]
	var cap := _take_cap(_placement_id)
	if cap == 0:
		return false
	if target.grid.fits(_placement_cursor.x, _placement_cursor.y, _placement_id, _placement_rot):
		return true
	var target_index := target.grid.stack_at(_placement_cursor.x, _placement_cursor.y)
	if target_index < 0:
		return false
	var occupied: Dictionary = target.grid.stacks[target_index]
	if str(occupied.get("id", "")) != _placement_id or not bool(occupied.get("seen", false)):
		return false
	var available := int(source.get("count", 0))
	if cap >= 0:
		available = mini(available, cap)
	return available > 0 and int(occupied.get("count", 0)) < LootLib.stack_of(_placement_id)


func _update_placement_preview() -> void:
	var target := _focused_view()
	for view in [_left, _pockets, _pack]:
		if view != null:
			view.set_placement_preview(false)
	if target != null:
		target.set_placement_preview(true, _placement_cursor, _placement_id, _placement_rot, _placement_can_place(target))
		var valid_text := "gültige Zielzelle" if _placement_can_place(target) else "Ziel blockiert"
		_info.text = "%s · %d,%d · %s\nD-Pad: Zelle/Inventar · %s: ablegen · %s/R: drehen · %s: abbrechen" % [
			LootLib.name_of(_placement_id), _placement_cursor.x + 1, _placement_cursor.y + 1, valid_text,
			_controller_label(&"ui_accept", "A"), _controller_label(&"reload", "X"), _controller_label(&"ui_cancel", "B"),
		]


func _place_at_cursor() -> void:
	var target := _focused_view()
	if not _placement_can_place(target):
		Game.show_hint("Zielzelle blockiert — Position oder Drehung ändern", 1.5)
		return
	var cap := _take_cap(_placement_id)
	var moved := _placement_from.grid.transfer_at(_placement_index, target.grid, _placement_cursor.x, _placement_cursor.y, _placement_rot, cap)
	if moved <= 0:
		Game.show_hint("Stapel passt nicht an diese Zielzelle", 1.5)
		return
	_clear_placement()
	_commit()


func _cancel_placement() -> void:
	if _placement_from == null:
		return
	var from := _placement_from
	_clear_placement()
	var views := _active_views()
	var source_view_index := views.find(from)
	if source_view_index >= 0:
		_focused_view_index = source_view_index
		_on_hover(from.selected_index(), from)
	Game.show_hint("Platzieren abgebrochen", 1.0)


func _clear_placement() -> void:
	for view in [_left, _pockets, _pack]:
		if view != null:
			view.set_placement_preview(false)
	_placement_from = null
	_placement_index = -1
	_placement_id = ""
	_placement_cursor = Vector2i(-1, -1)


func _sync() -> void:
	if _open and (not Game.travel_menu_active or Game.paused):
		_clear_placement()
		_open = false   # von außen geschlossen (Esc, Pause)
		Game.loot_end_edit()
	if _root != null and _root.visible != _open:
		_root.visible = _open
		if _open:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		elif not Game.paused:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# ------------------------------------------------------------
# Anzeige
# ------------------------------------------------------------

func _refresh() -> void:
	if _left_grid == null:
		return
	Game.loot_sync()
	_left.set_grid(_left_grid)
	_pockets.set_grid(Game.loot_pockets())
	_pack.set_grid(Game.loot_backpack())
	_pack.visible = Game.loot_backpack().cols > 0
	_left.other = _pockets
	_pockets.other = _left
	_pack.other = _left
	var bp := LootLib.backpack(Game.backpack_id)
	if Game.backpack_id == "":
		_pack_btn.text = "Rucksack: keiner (Rucksack im Raster rechtsklicken)"
	else:
		_pack_btn.text = "Rucksack: %s (%d × %d) — ablegen" % [str(bp["name"]), int(bp["cols"]), int(bp["rows"])]
	var over := Game.loot_overflow()
	var txt := "Traglast %d / %d Stück · %d Zellen frei" % [Game.goods_count(), Game.carry_limit(), Game.loot_free_cells()]
	if over > 0:
		var left := Game.loot_left()
		var parts: Array[String] = []
		for id in LootLib.sorted_ids(left):
			parts.append("%d× %s" % [int(left[id]), LootLib.name_of(id)])
		txt += "\nÜBERLADEN — liegt lose daneben: " + ", ".join(parts)
	_weight.text = txt
	_loose_btn.visible = over > 0
	_loose_btn.text = "Lose ablegen (%d)" % over
	_weight.add_theme_color_override("font_color", Color(1.0, 0.45, 0.35) if over > 0 else Color(0.6, 0.9, 0.7))
	var focused := _focused_view()
	if focused != null:
		focused.select_first_available()
		_on_hover(focused.selected_index(), focused)
	_update_status()
	# Phase 83: Waffenfach der Quelle (Kofferraum) anzeigen.
	_rack.refresh(_source)


func _update_status() -> void:
	if _left_grid == null:
		return
	var hidden := _left_grid.hidden_count()
	var total := _left_grid.stacks.size()
	if total == 0:
		_status.text = "leer"
		_take_btn.disabled = true
	elif hidden > 0:
		_status.text = "Suche … %d von %d Stapeln gefunden" % [total - hidden, total]
		_take_btn.disabled = true
	else:
		_status.text = "Durchsucht — %d Stapel" % total
		_take_btn.disabled = false


func _controller_label(action: StringName, fallback: String) -> String:
	if Gamepad == null:
		return fallback
	return Gamepad.joypad_action_label(action, fallback)


func _controller_help() -> String:
	return "D-Pad: Stapel/Inventar · %s: schnell verschieben · %s: Quelle platzieren / Item benutzen · %s/R: drehen · %s: schließen\nMaus: klicken/ziehen · Mausrad: drehen" % [
		_controller_label(&"ui_accept", "A"), _controller_label(&"interact", "Y"),
		_controller_label(&"reload", "X"), _controller_label(&"ui_cancel", "B"),
	]


func _on_joypad_binding_changed(action: StringName) -> void:
	if action not in [&"ui_accept", &"ui_cancel", &"interact", &"reload"] or _info == null:
		return
	if _placement_from != null:
		_update_placement_preview()
	elif _hover_view != null:
		_on_hover(_hover_index, _hover_view)
	else:
		_info.text = _controller_help()


func _on_hover(index: int, view: LootGridView) -> void:
	_hover_view = view
	_hover_index = index
	var views := _active_views()
	var view_index := views.find(view)
	if view_index >= 0:
		_focused_view_index = view_index
	var g := view.grid
	if g == null or index < 0 or index >= g.stacks.size():
		_info.text = _controller_help()
		return
	var s: Dictionary = g.stacks[index]
	var id := str(s["id"])
	if not bool(s["seen"]):
		_info.text = "Unbekannt — wird durchsucht …"
		return
	var d := LootLib.size_of(id)
	var cat := str(LootLib.CATS.get(LootLib.cat_of(id), {}).get("name", ""))
	var txt := "%s  ×%d\n%s · %d × %d Zellen" % [LootLib.name_of(id), int(s["count"]), cat, d.x, d.y]
	var value := LootLib.value_of(id)
	if value > 0:
		txt += " · Marktwert € %d" % value
	if view.player_side:
		txt += "\n%s: verschieben · %s/R: drehen" % [_controller_label(&"ui_accept", "A"), _controller_label(&"reload", "X")]
		if _is_usable(id):
			txt += " · %s/Rechtsklick: benutzen" % _controller_label(&"interact", "Y")
	else:
		txt += "\n%s: automatisch nehmen · %s: Zielzelle wählen · %s/R: drehen" % [
			_controller_label(&"ui_accept", "A"), _controller_label(&"interact", "Y"), _controller_label(&"reload", "X"),
		]
	txt += "\n" + LootLib.describe(id)
	_info.text = txt


## Traglast-Grenze für eine Aufnahme aus dem Behälter (-1 = unbegrenzt).
## Nur Waren (GoodsLib) wiegen etwas — Teile, Waffen, Medizin sind frei.
func _take_cap(id: String) -> int:
	if not GoodsLib.is_good(id):
		return -1
	return Game.carry_free()


func _is_usable(id: String) -> bool:
	return id in ["bandage", "painkiller", "canned_food", "chocolate", "ammo_pack", "armor_vest"] \
		or LootLib.is_weapon(id) or LootLib.is_backpack(id)


# ------------------------------------------------------------
# Aktionen
# ------------------------------------------------------------

## Nach jeder Raster-Änderung: Bargeld gutschreiben, Stückzahlen und
## Quell-Zustand (Container/Leiche) zurückschreiben.
func _commit() -> void:
	_bank_cash()
	Game.loot_commit()
	if _source != null and is_instance_valid(_source):
		if _source.has_method("commit"):
			_source.call("commit")
		elif _source.has_method("commit_loot"):
			_source.call("commit_loot", _left_grid.counts())
	_refresh()


func _bank_cash() -> void:
	for g in [Game.loot_pockets(), Game.loot_backpack()]:
		for i in range(g.stacks.size() - 1, -1, -1):
			var s: Dictionary = g.stacks[i]
			if str(s["id"]) == "cash":
				Game.add_money(int(s["count"]))
				g.stacks.remove_at(i)


func _on_quick(index: int, view: LootGridView) -> void:
	if view.grid == null or view.other == null or view.other.grid == null:
		return
	var g := view.grid
	if index < 0 or index >= g.stacks.size():
		return
	var id := str(g.stacks[index]["id"])
	var n := 0
	if view.player_side:
		n = g.transfer_auto(index, view.other.grid)
	else:
		# Behälter -> Spieler: erst Taschen, dann Rucksack; Waren nur bis
		# zur Traglast (Phase-72-Regel).
		var cap := _take_cap(id)
		if cap == 0:
			Game.show_hint("Traglast voll — abgeben oder ins Versteck", 2.2)
			return
		n = g.transfer_auto(index, Game.loot_pockets(), cap)
		if n == 0 and Game.loot_backpack().cols > 0:
			n = g.transfer_auto(index, Game.loot_backpack(), cap)
		if n == 0:
			Game.show_hint("Rucksack voll — erst Platz schaffen", 1.6)
	if n > 0 or id == "cash":
		_commit()


func _take_all() -> void:
	if _left_grid == null or _left_grid.hidden_count() > 0:
		return
	var got := 0
	var budget := Game.carry_free()
	var blocked := false
	for i in range(_left_grid.stacks.size() - 1, -1, -1):
		var id := str(_left_grid.stacks[i]["id"])
		var before := int(_left_grid.stacks[i]["count"])
		var cap := -1
		if GoodsLib.is_good(id):
			cap = budget
			if cap <= 0:
				blocked = true
				continue
		var n := _left_grid.transfer_auto(i, Game.loot_pockets(), cap)
		if n == 0 and Game.loot_backpack().cols > 0:   # erst Taschen, dann Rucksack
			n = _left_grid.transfer_auto(i, Game.loot_backpack(), cap)
		got += n
		if cap >= 0:
			budget -= n
			if n < before:
				blocked = true
	_commit()
	if blocked:
		Game.show_hint("Traglast voll — abgeben oder ins Versteck", 2.2)
	elif got == 0:
		Game.show_hint("Rucksack voll — nichts passt mehr", 1.6)


func _toggle_pack() -> void:
	if Game.backpack_id == "":
		return
	if not Game.unequip_backpack():
		Game.show_hint("Kein Platz für den Rucksack — erst etwas ablegen", 1.8)
	_refresh()


func _on_use(index: int, view: LootGridView) -> void:
	var g := view.grid
	if g == null or index < 0 or index >= g.stacks.size():
		return
	var id := str(g.stacks[index]["id"])
	var player := get_tree().get_first_node_in_group("player") as PlayerController
	if player == null:
		return
	if LootLib.is_backpack(id):
		if not Game.equip_backpack(id):
			Game.show_hint("Kein Platz für den alten Rucksack", 1.8)
		_refresh()
		return
	if id == "bandage" or id == "painkiller":
		var body := player.get_body_system()
		if body != null:
			if id == "bandage":
				body.call("use_bandage")
			else:
				body.call("use_painkiller")
		Game.loot_sync()
		_refresh()
		return
	var used := false
	match id:
		"canned_food", "chocolate":
			var heal := 20.0 if id == "canned_food" else 10.0
			if player.health < 100.0:
				player.health = minf(100.0, player.health + heal)
				Game.show_hint("%s gegessen — +%d HP" % [LootLib.name_of(id), int(heal)], 1.5)
				used = true
			else:
				Game.show_hint("Du bist unverletzt", 1.4)
		"ammo_pack":
			var ws := player.get_weapon_system()
			if ws != null and ws.weapon != null:
				ws.weapon.current_ammo = ws.weapon.get_magazine_size()
				Game.show_hint("Magazin aufgefüllt", 1.5)
				used = true
			else:
				Game.show_hint("Keine Waffe ausgerüstet", 1.5)
		"armor_vest":
			Game.armor = AmmuLib.ARMOR_MAX
			Game.show_hint("Schutzweste angelegt — Rüstung %d" % int(AmmuLib.ARMOR_MAX), 1.6)
			used = true
		_:
			if LootLib.is_weapon(id):
				var ws2 := player.get_weapon_system()
				if ws2 != null:
					ws2.equip(AmmuLib.build_weapon(LootLib.weapon_id(id)))   # equip legt sie auch ins Waffenrad
					used = true
	if used:
		Game.loot_take(id, 1)
		_commit()


## Markierten Stapel aus Taschen/Rucksack als Beutel auf den Boden legen.
func _drop_hovered() -> void:
	if _hover_view == null or not _hover_view.player_side or _hover_view.grid == null:
		Game.show_hint("Erst einen Stapel in Taschen/Rucksack markieren", 1.6)
		return
	var g := _hover_view.grid
	if _hover_index < 0 or _hover_index >= g.stacks.size():
		Game.show_hint("Erst einen Stapel in Taschen/Rucksack markieren", 1.6)
		return
	var s: Dictionary = g.stacks[_hover_index]
	var items := {str(s["id"]): int(s["count"])}
	g.stacks.remove_at(_hover_index)
	_hover_index = -1
	Game.loot_commit()
	_spill_items(items)
	_refresh()


## Lose Stücke (Raster-Überladung) komplett als Beutel ablegen.
func _drop_loose() -> void:
	var left := Game.loot_left()
	if left.is_empty():
		return
	var items := left.duplicate()
	for id in items:
		Game.loot_take(str(id), int(items[id]))
	Game.loot_commit()
	_spill_items(items)
	_refresh()


## Beutel vor dem Spieler auf den Boden legen (LootSystem.spill).
func _spill_items(items: Dictionary) -> void:
	var sys := get_tree().get_first_node_in_group("loot_system")
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if sys == null or not sys.has_method("spill") or player == null or items.is_empty():
		return
	var at := player.global_position - player.global_transform.basis.z * 1.0
	var space := player.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(at + Vector3(0, 1.5, 0), at - Vector3(0, 3.0, 0), 1)
	var hit := space.intersect_ray(q)
	if not hit.is_empty():
		at = (hit["position"] as Vector3) + Vector3(0, 0.05, 0)
	sys.call("spill", at, items)
