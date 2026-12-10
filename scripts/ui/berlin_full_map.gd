class_name BerlinFullMap
extends Control
## ============================================================
## BerlinFullMap — GTA5-Vollkarte für das Pause-Menü (Phase 11)
## ------------------------------------------------------------
## Reines Control.draw (keine Textur/VRAM): Bezirke + Namen, Spree/
## Kanal, Wahrzeichen (gold), POIs (Typfarben + Hover-Name), Spieler-
## pfeil, Auftragsziel, Legende. Muster: open-theft-auto (MIT) Map.
## ------------------------------------------------------------
## PERFORMANCE: nur redraw bei Öffnung/Hover (queue_redraw), keine
## Per-Frame-Kosten im Pause-Menü (Spiel pausiert).
## ============================================================

const EXTENT := 1700.0
const ZOOM_MIN := 1.0
const ZOOM_MAX := 4.0
const ZOOM_STEP := 1.25
const CONTROLLER_PAN_SPEED := 560.0

var _controller_stick := Vector2.ZERO
var _controller_dpad := Vector2.ZERO
var _controller_left_trigger := 0.0
var _controller_right_trigger := 0.0
var _hover_name: String = ""
var _zoom := 1.0
var _map_center_world := Vector2.ZERO
var _dragging := false
var _last_drag_pos := Vector2.ZERO


func _ready() -> void:
	# Parent (Pause-Tab oder Schnellkarte) bestimmt die Fläche; keine
	# feste Mindestgröße, die auf kleinen Fenstern aus dem Viewport ragen kann.
	custom_minimum_size = Vector2(1, 1)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	gui_input.connect(_on_gui_input)
	resized.connect(_on_resized)
	focus_exited.connect(_reset_controller_input)
	if Gamepad != null and not Gamepad.joypad_binding_changed.is_connected(_on_joypad_binding_changed):
		Gamepad.joypad_binding_changed.connect(_on_joypad_binding_changed)


func _process(delta: float) -> void:
	if not has_focus():
		return
	_apply_controller_navigation(delta)


## Gemeinsame Navigation separat halten, damit die Fokus-Sperre im normalen
## UI-Pfad erhalten bleibt und die Achsenwirkung im Headless-Test deterministisch
## ohne ein simuliertes Window-Fokusereignis geprüft werden kann.
func _apply_controller_navigation(delta: float) -> void:
	var pan := _controller_stick + _controller_dpad
	if pan.length() > 1.0:
		pan = pan.normalized()
	if pan.length_squared() > 0.01:
		pan_by_screen(-pan * CONTROLLER_PAN_SPEED * delta)
	var zoom := _controller_right_trigger - _controller_left_trigger
	if absf(zoom) > 0.12:
		var next_zoom := _zoom * pow(ZOOM_STEP, zoom * delta * 4.0)
		zoom_at(next_zoom, size * 0.5)


func _reset_controller_input() -> void:
	_controller_stick = Vector2.ZERO
	_controller_dpad = Vector2.ZERO
	_controller_left_trigger = 0.0
	_controller_right_trigger = 0.0


func _on_resized() -> void:
	_clamp_map_center()
	queue_redraw()


## Joypad-Achsen werden zentral verarbeitet, da GUI-Fokusrouting nicht alle Motion-Events zustellt.
func _input(event: InputEvent) -> void:
	if not has_focus():
		return
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		if _handle_controller_input(event):
			get_viewport().set_input_as_handled()


func _event_matches_action(event: InputEvent, action: StringName) -> bool:
	return event.is_action_pressed(action) or event.is_action_released(action)


func _handle_controller_input(event: InputEvent) -> bool:
	var handled := false
	if event is InputEventJoypadButton:
		if event.is_action_pressed(&"interact"):
			_map_center_world = Vector2.ZERO
			_clamp_map_center()
			queue_redraw()
			_refresh_hover()
			handled = true
		for action in [&"ui_left", &"ui_right"]:
			if _event_matches_action(event, action):
				var strength := event.get_action_strength(action)
				_controller_dpad.x = strength if action == &"ui_right" else -strength
				handled = true
		for action in [&"ui_up", &"ui_down"]:
			if _event_matches_action(event, action):
				var strength := event.get_action_strength(action)
				_controller_dpad.y = strength if action == &"ui_down" else -strength
				handled = true
	elif event is InputEventJoypadMotion:
		for action in [&"ui_left", &"ui_right"]:
			if _event_matches_action(event, action):
				var strength := event.get_action_strength(action)
				_controller_stick.x = strength if action == &"ui_right" else -strength
				handled = true
		for action in [&"ui_up", &"ui_down"]:
			if _event_matches_action(event, action):
				var strength := event.get_action_strength(action)
				_controller_stick.y = strength if action == &"ui_down" else -strength
				handled = true
	for action in [&"aim", &"throw"]:
		if _event_matches_action(event, action):
			var strength := event.get_action_strength(action)
			if action == &"aim":
				_controller_left_trigger = strength
			else:
				_controller_right_trigger = strength
			handled = true
	return handled


## Maus: Rad zoomt, Ziehen verschiebt; Hover bleibt an dieselbe Transformation gebunden.
func _on_gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null:
		if button.button_index == MOUSE_BUTTON_WHEEL_UP and button.pressed:
			zoom_at(_zoom * ZOOM_STEP, button.position)
			accept_event()
		elif button.button_index == MOUSE_BUTTON_WHEEL_DOWN and button.pressed:
			zoom_at(_zoom / ZOOM_STEP, button.position)
			accept_event()
		elif button.button_index == MOUSE_BUTTON_LEFT:
			_dragging = button.pressed
			_last_drag_pos = button.position
			accept_event()
		return
	var mm := event as InputEventMouseMotion
	if mm != null:
		if _dragging:
			pan_by_screen(mm.position - _last_drag_pos)
			_last_drag_pos = mm.position
			return
		_last_drag_pos = mm.position
		_on_mouse_moved(mm.position)


func set_zoom_level(value: float) -> void:
	_zoom = clampf(value, ZOOM_MIN, ZOOM_MAX)
	_clamp_map_center()
	queue_redraw()
	_refresh_hover()


func zoom_at(value: float, screen_pos: Vector2) -> void:
	var anchor_world := screen_to_world(screen_pos)
	_zoom = clampf(value, ZOOM_MIN, ZOOM_MAX)
	var scale := _base_scale() * _zoom
	if scale > 0.0:
		var screen_center := Vector2(size.x * 0.5, size.y * 0.5)
		_map_center_world = anchor_world - (screen_pos - screen_center) / scale
	_clamp_map_center()
	queue_redraw()
	_refresh_hover()


func pan_by_screen(delta: Vector2) -> void:
	var scale := _base_scale() * _zoom
	if scale <= 0.0:
		return
	_map_center_world -= delta / scale
	_clamp_map_center()
	queue_redraw()
	_refresh_hover()


func _refresh_hover() -> void:
	if is_inside_tree():
		_on_mouse_moved(get_local_mouse_position())


func world_to_screen(world_pos: Vector2) -> Vector2:
	var scale := _base_scale() * _zoom
	var center := Vector2(size.x * 0.5, (size.y - 40.0) * 0.5 + 20.0) \
		- _map_center_world * scale
	return center + world_pos * scale


func screen_to_world(screen_pos: Vector2) -> Vector2:
	var scale := _base_scale() * _zoom
	if scale <= 0.0:
		return Vector2.ZERO
	return (screen_pos - world_to_screen(Vector2.ZERO)) / scale


func _base_scale() -> float:
	return maxf(minf(size.x, size.y - 40.0), 0.0) / (2.0 * EXTENT)


func _clamp_map_center() -> void:
	var base := _base_scale()
	if base <= 0.0:
		_map_center_world = Vector2.ZERO
		return
	var half_visible_x := size.x / (2.0 * base * _zoom)
	var half_visible_z := maxf(size.y - 40.0, 0.0) / (2.0 * base * _zoom)
	var limit_x := maxf(EXTENT - half_visible_x, 0.0)
	var limit_z := maxf(EXTENT - half_visible_z, 0.0)
	_map_center_world.x = clampf(_map_center_world.x, -limit_x, limit_x)
	_map_center_world.y = clampf(_map_center_world.y, -limit_z, limit_z)


func _on_mouse_moved(pos: Vector2) -> void:
	var scale := _base_scale() * _zoom
	var center := Vector2(size.x * 0.5, (size.y - 40.0) * 0.5 + 20.0) \
		- _map_center_world * scale
	var best := ""
	var best_d := 14.0
	for p in BerlinPOI.CATALOG:
		var pp: Vector3 = p["pos"]
		var c := center + Vector2(pp.x, pp.z) * scale
		var d := c.distance_to(pos)
		if d < best_d:
			best_d = d
			best = str(p["name"])
	# Phase 72: Hehler-Abgabeorte (Hover-Name).
	var resolved := _fence_positions()
	for s in FenceLib.SPOTS:
		var fp: Vector3 = resolved.get(str(s["id"]), s["pos"])
		var c2 := center + Vector2(fp.x, fp.z) * scale
		var d2 := c2.distance_to(pos)
		if d2 < best_d:
			best_d = d2
			best = "Hehler: %s" % str(s["name"])
	# Phase 76: Verstecke (Hover-Name) + Kiez-Konflikt.
	var ps := get_tree().get_first_node_in_group("property_system") if is_inside_tree() else null
	for p in PropertyLib.CATALOG:
		var pp2: Vector3 = p["pos"]
		var c3 := center + Vector2(pp2.x, pp2.z) * scale
		var d3 := c3.distance_to(pos)
		if d3 < best_d:
			best_d = d3
			var mine := ps != null and bool(ps.call("is_owned", str(p["id"])))
			best = "%s%s" % [str(p["name"]), " (dein Versteck)" if mine else " (zu verkaufen)"]
	var kc := get_tree().get_first_node_in_group("kiez_conflict") if is_inside_tree() else null
	if kc != null and bool(kc.call("is_active")):
		var kp: Vector3 = kc.call("get_pos")
		var c4 := center + Vector2(kp.x, kp.z) * scale
		var d4 := c4.distance_to(pos)
		if d4 < best_d:
			best_d = d4
			best = str(kc.call("status_text"))
	if best != _hover_name:
		_hover_name = best
		queue_redraw()


## Phase 72: tatsächliche Standorte der Abgabeorte (aus dem FenceSystem),
## sonst die Soll-Positionen aus FenceLib.
func _fence_positions() -> Dictionary:
	if not is_inside_tree():
		return {}
	var fs := get_tree().get_first_node_in_group("fence_system")
	if fs != null and fs.has_method("resolved_positions"):
		return fs.call("resolved_positions")
	return {}


func controller_pan_label() -> String:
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


func _map_controls_hint() -> String:
	return "%s pan · %s Mitte" % [
		controller_pan_label(), Gamepad.joypad_action_label(&"interact", "Y"),
	]


func _on_joypad_binding_changed(_action: StringName) -> void:
	refresh()


func refresh() -> void:
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.04, 0.07, 0.97), true)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.3, 0.35, 0.4, 0.9), false, 2.0)
	var scale := _base_scale() * _zoom
	var center := Vector2(size.x * 0.5, (size.y - 40.0) * 0.5 + 20.0) \
		- _map_center_world * scale
	var font := ThemeDB.fallback_font
	# Titel.
	draw_string(font, Vector2(14, 20), "BERLIN & UMLAND — VOLLKARTE", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.9, 0.92, 1.0))
	draw_string(font, Vector2(14, 38), _map_controls_hint(),
		HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.7, 0.78, 0.86, 0.9))
	# Bezirke + Namen.
	for d in BerlinMap.DISTRICTS:
		var c := center + Vector2(d[0], d[1]) * scale
		var s := Vector2(d[2] * 2.0 * scale, d[3] * 2.0 * scale)
		draw_rect(Rect2(c - s * 0.5, s), _zone_color(d[4]), true)
		draw_string(font, c + Vector2(-s.x * 0.4, 0), str(d[5]), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.85, 0.88, 0.95, 0.8))
	# Gewässer.
	draw_polyline(_poly(BerlinMap.SPREE, center, scale), Color(0.25, 0.55, 0.95, 0.95), 2.5)
	draw_polyline(_poly(BerlinMap.KANAL, center, scale), Color(0.25, 0.55, 0.95, 0.8), 2.0)
	# Wahrzeichen (goldene Punkte + Name).
	for lm in BerlinMap.LANDMARKS:
		var c := center + Vector2(lm[0], lm[1]) * scale
		draw_circle(c, 3.0, Color(1.0, 0.85, 0.2, 0.95))
		draw_string(font, c + Vector2(5, -3), str(lm[4]), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(1.0, 0.9, 0.5, 0.85))
	# POIs (Typfarben-Quadrate; Polizei/Klinik als gemalte Icons, Phase 42).
	var icon_police := UIIcons.tex("police")
	var icon_health := UIIcons.tex("health")
	var icon_goto := UIIcons.tex("goto")
	for p in BerlinPOI.CATALOG:
		var pp: Vector3 = p["pos"]
		var c := center + Vector2(pp.x, pp.z) * scale
		if not Game.is_discovered(str(p["id"])):
			# Phase 76: unentdeckt = kleines graues Quadrat.
			draw_rect(Rect2(c - Vector2(2, 2), Vector2(4, 4)), MapMarkers.COL_UNKNOWN, true)
			continue
		if int(p["type"]) == BerlinPOI.Type.POLIZEI and icon_police != null:
			draw_texture_rect(icon_police, Rect2(c - Vector2(7, 7), Vector2(14, 14)), false)
		elif int(p["type"]) == BerlinPOI.Type.KRANKENHAUS and icon_health != null:
			draw_texture_rect(icon_health, Rect2(c - Vector2(7, 7), Vector2(14, 14)), false)
		else:
			draw_rect(Rect2(c - Vector2(3, 3), Vector2(6, 6)), BerlinPOI.color_for(int(p["type"])), true)
	# Phase 72: Hehler-Abgabeorte (violette Rauten).
	var resolved := _fence_positions()
	for s in FenceLib.SPOTS:
		var fp: Vector3 = resolved.get(str(s["id"]), s["pos"])
		var c := center + Vector2(fp.x, fp.z) * scale
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -5), c + Vector2(5, 0),
			c + Vector2(0, 5), c + Vector2(-5, 0)]), Color(0.75, 0.4, 0.95, 0.95))
	# Phase 76: Verstecke als Haus-Symbole (eigene grün, aktives mit Ring,
	# zu verkaufen grau) + Kiez-Konflikt (Kreuz im Ring).
	var ps := get_tree().get_first_node_in_group("property_system")
	var active_id := str(ps.get("safehouse_id")) if ps != null else ""
	for p in PropertyLib.CATALOG:
		var pid := str(p["id"])
		var hp: Vector3 = p["pos"]
		var hc2 := center + Vector2(hp.x, hp.z) * scale
		var mine := ps != null and bool(ps.call("is_owned", pid))
		MapMarkers.house(self, hc2, 6.0, MapMarkers.COL_OWNED if mine else MapMarkers.COL_FOR_SALE)
		if pid == active_id:
			MapMarkers.active_ring(self, hc2, 10.0)
	var kc := get_tree().get_first_node_in_group("kiez_conflict")
	if kc != null and bool(kc.call("is_active")):
		var kp: Vector3 = kc.call("get_pos")
		MapMarkers.conflict(self, center + Vector2(kp.x, kp.z) * scale, 9.0, MapMarkers.COL_CONFLICT)
	# Auftragsziel (grüner Ring + Karten-Pin, Phase 42 CC0).
	if has_node("/root/Missions"):
		var ms := get_node("/root/Missions")
		if ms.get_active_id() != "" and ms._active.has("pos"):
			var op: Vector3 = ms._active["pos"]
			var c := center + Vector2(op.x, op.z) * scale
			draw_arc(c, 12.0, 0.0, TAU, 24, Color(0.2, 1.0, 0.45, 0.6), 2.0)
			if icon_goto != null:
				draw_texture_rect(icon_goto, Rect2(c - Vector2(11, 11), Vector2(22, 22)), false)
			else:
				draw_arc(c, 8.0, 0.0, TAU, 24, Color(0.2, 1.0, 0.45, 0.9), 2.0)
	# Spieler (weiße Spitze).
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player != null:
		var c := center + Vector2(player.global_position.x, player.global_position.z) * scale
		var dir := Vector2(-sin(player.rotation.y), -cos(player.rotation.y))
		var right := Vector2(-dir.y, dir.x)
		draw_colored_polygon(PackedVector2Array([c + dir * 9.0, c - dir * 5.0 + right * 5.0, c - dir * 5.0 - right * 5.0]), Color(1, 1, 1, 0.95))
	# Hover-Name eines POI.
	if _hover_name != "":
		draw_string(font, Vector2(14, size.y - 46), "▸ " + _hover_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 1, 1))
	# Legende (POI-Typen).
	var lx := 14.0
	var ly := size.y - 18.0
	var types := [
		[BerlinPOI.Type.SPAETI, "Späti"], [BerlinPOI.Type.DOENER, "Döner"],
		[BerlinPOI.Type.SUPERMARKT, "Supermarkt"], [BerlinPOI.Type.POLIZEI, "Polizei"],
		[BerlinPOI.Type.BAHNHOF, "Bahnhof"], [BerlinPOI.Type.UBAHNHOF, "U-Bahn"],
		[BerlinPOI.Type.FLUGHAFEN, "BER"], [BerlinPOI.Type.KRANKENHAUS, "Klinik"],
	]
	for t in types:
		# Legende: Polizei/Klinik mit Icon (wie im Kartenfeld), Rest Farbfelder.
		if int(t[0]) == BerlinPOI.Type.POLIZEI and icon_police != null:
			draw_texture_rect(icon_police, Rect2(Vector2(lx, ly - 9), Vector2(10, 10)), false)
		elif int(t[0]) == BerlinPOI.Type.KRANKENHAUS and icon_health != null:
			draw_texture_rect(icon_health, Rect2(Vector2(lx, ly - 9), Vector2(10, 10)), false)
		else:
			draw_rect(Rect2(Vector2(lx, ly - 8), Vector2(8, 8)), BerlinPOI.color_for(int(t[0])), true)
		draw_string(font, Vector2(lx + 12, ly), str(t[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.8, 0.85, 0.9))
		lx += 12.0 + float(str(t[1]).length()) * 6.0 + 14.0
	# Phase 72: Legende Hehler (Raute).
	var hc := Vector2(lx + 5, ly - 4)
	draw_colored_polygon(PackedVector2Array([hc + Vector2(0, -5), hc + Vector2(5, 0),
		hc + Vector2(0, 5), hc + Vector2(-5, 0)]), Color(0.75, 0.4, 0.95, 0.95))
	draw_string(font, Vector2(lx + 14, ly), "Hehler", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.8, 0.85, 0.9))
	# Phase 76: Legende Versteck (Haus) + Kiez-Konflikt (Kreuz im Ring).
	lx += 62.0
	MapMarkers.house(self, Vector2(lx + 5, ly - 3), 5.0, MapMarkers.COL_OWNED)
	draw_string(font, Vector2(lx + 14, ly), "Versteck", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.8, 0.85, 0.9))
	lx += 57.0
	MapMarkers.conflict(self, Vector2(lx + 5, ly - 4), 5.0, MapMarkers.COL_CONFLICT)
	draw_string(font, Vector2(lx + 14, ly), "Konflikt", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.8, 0.85, 0.9))


func _poly(line: PackedVector2Array, center: Vector2, scale: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in line:
		out.append(center + p * scale)
	return out


func _zone_color(zone: int) -> Color:
	match zone:
		WorldChunk.Zone.ALTBAU: return Color(0.45, 0.38, 0.32, 0.5)
		WorldChunk.Zone.PLATTENBAU: return Color(0.5, 0.5, 0.55, 0.5)
		WorldChunk.Zone.INDUSTRIAL: return Color(0.55, 0.4, 0.25, 0.5)
		WorldChunk.Zone.PARK: return Color(0.2, 0.45, 0.25, 0.5)
		WorldChunk.Zone.FOREST: return Color(0.1, 0.3, 0.15, 0.55)
		WorldChunk.Zone.LAKE: return Color(0.15, 0.35, 0.6, 0.6)
		WorldChunk.Zone.WATER: return Color(0.2, 0.5, 0.95, 0.65)
		WorldChunk.Zone.ROAD: return Color(0.25, 0.25, 0.28, 0.55)
	return Color(0.3, 0.3, 0.3, 0.5)
