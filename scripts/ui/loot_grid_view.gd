class_name LootGridView
extends Control
## ============================================================
## LootGridView — Raster-Ansicht eines GridInventory (Phase 73)
## ------------------------------------------------------------
## Zeichnet Zellen + Stapel (Icon, Kategoriefarbe, Stückzahl), verdeckte
## Stapel als "?". Maus-Drag & Drop bleibt erhalten; Controller-Auswahl
## markiert Stapel und nutzt dieselben Transfer-/Benutz-/Rotationspfade.
##
## PERFORMANCE: _draw läuft nur bei queue_redraw (Änderung/Hover/Drag),
## keine Knoten pro Zelle.
## ============================================================

signal changed
signal hover_changed(index: int)
signal quick_requested(index: int)
signal use_requested(index: int)

var grid: GridInventory = null
var other: LootGridView = null
var player_side: bool = false
var cell: float = 46.0
## Callable(id) -> max. Stückzahl, die aus einem Behälter auf die Spieler-
## Seite darf (Traglast); -1 = unbegrenzt. Setzt das LootMenu.
var take_cap: Callable = Callable()

var _hover: int = -1
var _selected_index: int = -1
var _hover_cell := Vector2i(-1, -1)
var _placement_cursor := Vector2i(-1, -1)
var _placement_id: String = ""
var _placement_rot: bool = false
var _placement_valid: bool = false

static var _drag_active: bool = false
static var _drag_rot: bool = false
static var _drag_id: String = ""
static var _drag_count: int = 0


func set_grid(g: GridInventory) -> void:
	grid = g
	_hover = -1
	if g != null:
		custom_minimum_size = Vector2(float(g.cols) * cell + 2.0, float(g.rows) * cell + 2.0)
		if _selected_index < 0 or _selected_index >= g.stacks.size() \
				or not bool(g.stacks[_selected_index].get("seen", false)):
			_selected_index = -1
	else:
		_selected_index = -1
	queue_redraw()


func selected_index() -> int:
	return _selected_index


func set_placement_preview(active: bool, cursor: Vector2i = Vector2i(-1, -1), id: String = "", rot: bool = false, valid: bool = false) -> void:
	_placement_cursor = cursor if active else Vector2i(-1, -1)
	_placement_id = id if active else ""
	_placement_rot = rot
	_placement_valid = valid
	queue_redraw()


func select_stack(index: int) -> bool:
	if grid == null or index < 0 or index >= grid.stacks.size() \
			or not bool(grid.stacks[index].get("seen", false)):
		return false
	_selected_index = index
	_hover = index
	hover_changed.emit(index)
	queue_redraw()
	return true


func select_first_available(reverse: bool = false) -> bool:
	if grid == null:
		return false
	if _selected_index >= 0 and _selected_index < grid.stacks.size() \
			and bool(grid.stacks[_selected_index].get("seen", false)):
		return true
	for offset in grid.stacks.size():
		var index := grid.stacks.size() - 1 - offset if reverse else offset
		if select_stack(index):
			return true
	return false


func move_selection(step: int) -> bool:
	if grid == null or grid.stacks.is_empty() or step == 0:
		return false
	if _selected_index < 0 or _selected_index >= grid.stacks.size() \
			or not bool(grid.stacks[_selected_index].get("seen", false)):
		return select_first_available(step < 0)
	var start := _selected_index
	for offset in range(1, grid.stacks.size() + 1):
		var index := posmod(start + step * offset, grid.stacks.size())
		if bool(grid.stacks[index].get("seen", false)):
			return select_stack(index)
	return false


func rotate_selected() -> bool:
	if grid == null or not grid.rotate(_selected_index):
		return false
	queue_redraw()
	changed.emit()
	return true


func _process(_delta: float) -> void:
	if _drag_active and not get_viewport().gui_is_dragging():
		_drag_active = false
		_hover_cell = Vector2i(-1, -1)
		queue_redraw()


func _cell_of(p: Vector2) -> Vector2i:
	return Vector2i(int(floor(p.x / cell)), int(floor(p.y / cell)))


func _inside(c: Vector2i) -> bool:
	return grid != null and c.x >= 0 and c.y >= 0 and c.x < grid.cols and c.y < grid.rows


## Traglast-Grenze für einen Stapel aus einem fremden Raster (-1 = frei).
func _cap_for(from: LootGridView, id: String) -> int:
	if not player_side or from.player_side or not take_cap.is_valid():
		return -1
	return int(take_cap.call(id))


# ------------------------------------------------------------
# Zeichnen
# ------------------------------------------------------------

func _draw() -> void:
	if grid == null or grid.cols <= 0 or grid.rows <= 0:
		return
	var font := get_theme_default_font()
	var fs := 13
	draw_rect(Rect2(Vector2.ZERO, Vector2(float(grid.cols) * cell, float(grid.rows) * cell)), Color(0.07, 0.08, 0.1, 0.95), true)
	for y in grid.rows:
		for x in grid.cols:
			draw_rect(Rect2(float(x) * cell + 1.0, float(y) * cell + 1.0, cell - 2.0, cell - 2.0), Color(0.15, 0.17, 0.21), true)
	for i in grid.stacks.size():
		var s: Dictionary = grid.stacks[i]
		var id := str(s["id"])
		var d := GridInventory.dims(id, bool(s["rot"]))
		var r := Rect2(float(int(s["x"])) * cell + 2.0, float(int(s["y"])) * cell + 2.0, float(d.x) * cell - 4.0, float(d.y) * cell - 4.0)
		if not bool(s["seen"]):
			draw_rect(r, Color(0.2, 0.2, 0.25), true)
			draw_rect(r, Color(0.4, 0.4, 0.46), false, 1.0)
			if font != null:
				draw_string(font, r.position + Vector2(r.size.x * 0.5 - 5.0, r.size.y * 0.5 + 7.0), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.75, 0.75, 0.8))
			continue
		var col := LootLib.cat_color(LootLib.cat_of(id))
		draw_rect(r, Color(col.r * 0.26, col.g * 0.26, col.b * 0.26, 0.96), true)
		draw_rect(r, col, false, 2.0)
		var tex := LootLib.icon_tex(id)
		if tex != null:
			var m := minf(r.size.x, r.size.y) - 12.0
			var c := r.position + r.size * 0.5
			draw_texture_rect(tex, Rect2(c - Vector2(m, m) * 0.5, Vector2(m, m)), false, col.lightened(0.35))
		if font != null:
			var n := int(s["count"])
			var label := str(n) if LootLib.stack_of(id) > 1 else ""
			if LootLib.cat_of(id) == "geld":
				label = "€%d" % n
			draw_string(font, Vector2(r.position.x + 4.0, r.position.y + r.size.y - 5.0), label, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 6.0, fs, Color(1, 1, 1))
	if _selected_index >= 0 and _selected_index < grid.stacks.size():
		var selected: Dictionary = grid.stacks[_selected_index]
		var selected_dims := GridInventory.dims(str(selected["id"]), bool(selected["rot"]))
		draw_rect(Rect2(float(int(selected["x"])) * cell + 1.0, float(int(selected["y"])) * cell + 1.0, float(selected_dims.x) * cell - 2.0, float(selected_dims.y) * cell - 2.0), Color(0.35, 0.8, 1.0, 0.95), false, 3.0)
	if _hover >= 0 and _hover < grid.stacks.size():
		var hs: Dictionary = grid.stacks[_hover]
		var hd := GridInventory.dims(str(hs["id"]), bool(hs["rot"]))
		draw_rect(Rect2(float(int(hs["x"])) * cell + 1.0, float(int(hs["y"])) * cell + 1.0, float(hd.x) * cell - 2.0, float(hd.y) * cell - 2.0), Color(1, 1, 1, 0.55), false, 2.0)
	if _drag_active and _hover_cell.x >= 0 and _inside(_hover_cell):
		var dd := GridInventory.dims(_drag_id, _drag_rot)
		var ok := grid.fits(_hover_cell.x, _hover_cell.y, _drag_id, _drag_rot, _hover)
		var dr := Rect2(float(_hover_cell.x) * cell + 1.0, float(_hover_cell.y) * cell + 1.0, float(dd.x) * cell - 2.0, float(dd.y) * cell - 2.0)
		draw_rect(dr, Color(0.3, 1.0, 0.45, 0.28) if ok else Color(1.0, 0.3, 0.3, 0.28), true)
	if _placement_cursor.x >= 0 and not _placement_id.is_empty():
		var pd := GridInventory.dims(_placement_id, _placement_rot)
		var pr := Rect2(float(_placement_cursor.x) * cell + 1.0, float(_placement_cursor.y) * cell + 1.0, float(pd.x) * cell - 2.0, float(pd.y) * cell - 2.0)
		var placement_color := Color(0.25, 1.0, 0.55, 0.38) if _placement_valid else Color(1.0, 0.25, 0.25, 0.34)
		draw_rect(pr, placement_color, true)
		draw_rect(pr, placement_color.lightened(0.35), false, 3.0)


# ------------------------------------------------------------
# Eingabe
# ------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if grid == null:
		return
	if event is InputEventMouseMotion:
		var c := _cell_of((event as InputEventMouseMotion).position)
		var idx := grid.stack_at(c.x, c.y) if _inside(c) else -1
		if idx != _hover:
			_hover = idx
			_selected_index = idx if idx >= 0 and bool(grid.stacks[idx].get("seen", false)) else -1
			hover_changed.emit(idx)
			queue_redraw()
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		var mb := event as InputEventMouseButton
		var c := _cell_of(mb.position)
		if not _inside(c):
			return
		var idx := grid.stack_at(c.x, c.y)
		if idx < 0 or not bool(grid.stacks[idx]["seen"]):
			return
		select_stack(idx)
		if mb.button_index == MOUSE_BUTTON_LEFT:
			quick_requested.emit(idx)
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			if player_side:
				use_requested.emit(idx)
			else:
				quick_requested.emit(idx)


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT and _hover != -1:
		_hover = -1
		hover_changed.emit(-1)
		queue_redraw()


func _input(event: InputEvent) -> void:
	if not _drag_active:
		return
	var toggle := false
	if event.is_action_pressed("reload"):
		toggle = true
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		var b := (event as InputEventMouseButton).button_index
		toggle = b == MOUSE_BUTTON_WHEEL_UP or b == MOUSE_BUTTON_WHEEL_DOWN
	if toggle:
		_drag_rot = not _drag_rot
		get_viewport().set_input_as_handled()


func _get_drag_data(at_position: Vector2) -> Variant:
	if grid == null:
		return null
	var c := _cell_of(at_position)
	if not _inside(c):
		return null
	var idx := grid.stack_at(c.x, c.y)
	if idx < 0:
		return null
	var s: Dictionary = grid.stacks[idx]
	if not bool(s["seen"]):
		return null
	var id := str(s["id"])
	_drag_active = true
	_drag_rot = bool(s["rot"])
	_drag_id = id
	_drag_count = int(s["count"])
	var d := GridInventory.dims(id, _drag_rot)
	var preview := Control.new()
	var col := LootLib.cat_color(LootLib.cat_of(id))
	var rect := ColorRect.new()
	rect.color = Color(col.r, col.g, col.b, 0.55)
	rect.size = Vector2(float(d.x) * cell - 4.0, float(d.y) * cell - 4.0)
	preview.add_child(rect)
	var tex := LootLib.icon_tex(id)
	if tex != null:
		var tr := TextureRect.new()
		tr.texture = tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.modulate = col.lightened(0.4)
		tr.size = rect.size - Vector2(12, 12)
		tr.position = Vector2(6, 6)
		preview.add_child(tr)
	set_drag_preview(preview)
	return {"from": self, "index": idx}


func _can_drop_data(at_position: Vector2, data: Variant) -> bool:
	if typeof(data) != TYPE_DICTIONARY or not (data.get("from") is LootGridView):
		return false
	var from: LootGridView = data["from"]
	if from.grid == null or grid == null:
		return false
	var idx := int(data["index"])
	if idx < 0 or idx >= from.grid.stacks.size():
		return false
	var s: Dictionary = from.grid.stacks[idx]
	var id := str(s["id"])
	var c := _cell_of(at_position)
	_hover_cell = c
	_drag_id = id
	queue_redraw()
	if not _inside(c):
		return false
	var cap := _cap_for(from, id)
	if cap == 0:
		return false
	if from == self:
		return grid.fits(c.x, c.y, id, _drag_rot, idx)
	if grid.fits(c.x, c.y, id, _drag_rot):
		return true
	var want := int(s["count"])
	if cap >= 0:
		want = mini(want, cap)
	return grid.room_for(id, want) > 0   # in gleiche Stapel / freien Platz


func _drop_data(at_position: Vector2, data: Variant) -> void:
	var from: LootGridView = data["from"]
	var idx := int(data["index"])
	var c := _cell_of(at_position)
	_drag_active = false
	_hover_cell = Vector2i(-1, -1)
	if from.grid == null or idx < 0 or idx >= from.grid.stacks.size():
		return
	var n := 0
	if from == self:
		if grid.move(idx, c.x, c.y, _drag_rot):
			n = int(grid.stacks[idx]["count"])
	else:
		var cap := _cap_for(from, str(from.grid.stacks[idx]["id"]))
		n = from.grid.transfer(idx, grid, c.x, c.y, _drag_rot, cap)
	queue_redraw()
	if n > 0:
		changed.emit()
