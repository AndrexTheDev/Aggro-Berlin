class_name BerlinMinimap
extends Control
## ============================================================
## BerlinMinimap — Prozedurale 2D-Karte des FESTEN Berlin (Phase 8)
## ------------------------------------------------------------
## PERFORMANCE:
##  * Reines Control.draw (keine Textur, kein Render-Target, kein VRAM).
##  * Redraw nur 4 Hz (vom MissionSystem getaktet), ~20 Rechtecke +
##    2 Polylinien + 9 Punkte -> vernachlässigbare CPU/GPU-Kosten.
##  * Daten direkt aus BerlinMap (fest), keine Kopie/kein Cache nötig.
## ============================================================

const EXTENT := 1700.0   # Welt-Radius, der auf die Karte passt (komprimiert)

var _player_pos: Vector3 = Vector3.ZERO
var _player_yaw: float = 0.0
var _has_player: bool = false
var _player_node: Node3D = null
var _objective_pos: Vector3 = Vector3.ZERO
var _has_objective: bool = false


func _ready() -> void:
	custom_minimum_size = Vector2(180, 180)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Vom MissionSystem 4 Hz aufgerufen; queue_redraw nur bei Bedarf.
func set_data(player: Node3D, objective: Vector3, has_objective: bool) -> void:
	_has_player = player != null and is_instance_valid(player)
	_player_node = player if _has_player else null
	if _has_player:
		_player_pos = player.global_position
		_player_yaw = player.rotation.y
	_objective_pos = objective
	_has_objective = has_objective
	queue_redraw()


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	draw_rect(rect, Color(0.02, 0.03, 0.05, 0.85), true)
	draw_rect(rect, Color(0.25, 0.3, 0.35, 0.9), false, 2.0)
	var scale := minf(size.x, size.y) / (2.0 * EXTENT)
	var center := size * 0.5
	# Bezirke als farbige Flächen (fest, wiedererkennbar).
	for d in BerlinMap.DISTRICTS:
		var c := _to_map(Vector2(d[0], d[1]), center, scale)
		var s := Vector2(d[2] * 2.0 * scale, d[3] * 2.0 * scale)
		draw_rect(Rect2(c - s * 0.5, s), _zone_color(d[4]), true)
	# Gewässer: Spree + Landwehrkanal.
	draw_polyline(_to_map_poly(BerlinMap.SPREE, center, scale), Color(0.2, 0.5, 0.95, 0.95), 2.0)
	draw_polyline(_to_map_poly(BerlinMap.KANAL, center, scale), Color(0.2, 0.5, 0.95, 0.8), 1.5)
	# Wahrzeichen als goldene Punkte.
	for lm in BerlinMap.LANDMARKS:
		draw_circle(_to_map(Vector2(lm[0], lm[1]), center, scale), 2.0, Color(1.0, 0.85, 0.2, 0.95))
	# Phase 9: Begehbare Orte als Typfarben-Quadrate (Späti grün, BVG gelb …).
	for p in BerlinPOI.CATALOG:
		var pp: Vector3 = p["pos"]
		var c := _to_map(Vector2(pp.x, pp.z), center, scale)
		# Phase 76: unentdeckte Orte grau, entdeckte in der Typfarbe.
		var col := BerlinPOI.color_for(int(p["type"])) if Game.is_discovered(str(p["id"])) else MapMarkers.COL_UNKNOWN
		draw_rect(Rect2(c - Vector2(2, 2), Vector2(4, 4)), col, true)
	# Phase 72: Hehler-Abgabeorte als violette Rauten.
	var fs := get_tree().get_first_node_in_group("fence_system") if is_inside_tree() else null
	var resolved: Dictionary = fs.call("resolved_positions") if fs != null and fs.has_method("resolved_positions") else {}
	for s in FenceLib.SPOTS:
		var fp: Vector3 = resolved.get(str(s["id"]), s["pos"])
		var c := _to_map(Vector2(fp.x, fp.z), center, scale)
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -3), c + Vector2(3, 0),
			c + Vector2(0, 3), c + Vector2(-3, 0)]), Color(0.75, 0.4, 0.95, 0.95))
	# Phase 76: eigene Verstecke (grünes Haus, aktives mit Ring) + Kiez-Konflikt.
	var ps := get_tree().get_first_node_in_group("property_system") if is_inside_tree() else null
	var active_id := str(ps.get("safehouse_id")) if ps != null else ""
	for p in PropertyLib.CATALOG:
		var pid := str(p["id"])
		if ps == null or not bool(ps.call("is_owned", pid)):
			continue
		var hp: Vector3 = p["pos"]
		var hc := _to_map(Vector2(hp.x, hp.z), center, scale)
		MapMarkers.house(self, hc, 4.0, MapMarkers.COL_OWNED)
		if pid == active_id:
			MapMarkers.active_ring(self, hc, 7.0)
	var kc := get_tree().get_first_node_in_group("kiez_conflict") if is_inside_tree() else null
	if kc != null and bool(kc.call("is_active")):
		var kp: Vector3 = kc.call("get_pos")
		MapMarkers.conflict(self, _to_map(Vector2(kp.x, kp.z), center, scale), 6.0, MapMarkers.COL_CONFLICT)
	# Auftragsziel als grüner Ring.
	if _has_objective:
		var o := _to_map(Vector2(_objective_pos.x, _objective_pos.z), center, scale)
		draw_circle(o, 4.0, Color(0.2, 1.0, 0.45, 0.95))
		draw_arc(o, 8.0, 0.0, TAU, 20, Color(0.2, 1.0, 0.45, 0.7), 1.5)
	# Spieler als weiße Richtungsspitze (Forward = -Z).
	if _has_player:
		var p := _to_map(Vector2(_player_pos.x, _player_pos.z), center, scale)
		var dir := Vector2(-sin(_player_yaw), -cos(_player_yaw))
		var right := Vector2(-dir.y, dir.x)
		var pts := PackedVector2Array([p + dir * 7.0, p - dir * 4.0 + right * 4.0, p - dir * 4.0 - right * 4.0])
		draw_colored_polygon(pts, Color(1, 1, 1, 0.95))
	# Phase 10: GTA5-Health-Balken (grün) an der Unterkante der Minimap.
	var health := 100.0
	if _player_node is PlayerController:
		health = (_player_node as PlayerController).health
	draw_rect(Rect2(Vector2(2, size.y - 7), Vector2(size.x - 4, 5)), Color(0.05, 0.08, 0.05, 0.9), true)
	draw_rect(Rect2(Vector2(2, size.y - 7), Vector2((size.x - 4) * clampf(health / 100.0, 0.0, 1.0), 5)), Color(0.3, 0.9, 0.4, 0.95), true)
	# Phase 13: blaue Luftleiste (GTA5) direkt über der Gesundheit,
	# nur solange der Kopf unter Wasser ist.
	if _player_node is PlayerController:
		var pc := _player_node as PlayerController
		if pc.is_underwater():
			var ratio := pc.get_breath_ratio()
			draw_rect(Rect2(Vector2(2, size.y - 14), Vector2(size.x - 4, 5)), Color(0.04, 0.07, 0.10, 0.9), true)
			var col := Color(0.35, 0.75, 0.95, 0.95)
			if ratio < 0.25:
				col = Color(0.95, 0.45, 0.35, 0.95)   # kritisch: rot
			draw_rect(Rect2(Vector2(2, size.y - 14), Vector2((size.x - 4) * ratio, 5)), col, true)
	# Phase 10: Gang-Icons (bis zu 3 grüne Punkte) an der Oberkante.
	var gang := 0
	var gs := get_tree().get_first_node_in_group("gang_system") if is_inside_tree() else null
	if gs != null and gs.has_method("get_member_count"):
		gang = int(gs.call("get_member_count"))
	for i in 3:
		var col := Color(0.3, 0.95, 0.45, 0.95) if i < gang else Color(0.2, 0.22, 0.25, 0.6)
		draw_circle(Vector2(10 + float(i) * 14, 10), 4.0, col)


func _to_map(world: Vector2, center: Vector2, scale: float) -> Vector2:
	return center + world * scale


func _to_map_poly(line: PackedVector2Array, center: Vector2, scale: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in line:
		out.append(center + p * scale)
	return out


func _zone_color(zone: int) -> Color:
	match zone:
		WorldChunk.Zone.ALTBAU: return Color(0.45, 0.38, 0.32, 0.55)
		WorldChunk.Zone.PLATTENBAU: return Color(0.5, 0.5, 0.55, 0.55)
		WorldChunk.Zone.INDUSTRIAL: return Color(0.55, 0.4, 0.25, 0.55)
		WorldChunk.Zone.PARK: return Color(0.2, 0.45, 0.25, 0.55)
		WorldChunk.Zone.FOREST: return Color(0.1, 0.3, 0.15, 0.6)
		WorldChunk.Zone.LAKE: return Color(0.15, 0.35, 0.6, 0.65)
		WorldChunk.Zone.WATER: return Color(0.2, 0.5, 0.95, 0.7)
		WorldChunk.Zone.ROAD: return Color(0.25, 0.25, 0.28, 0.6)
	return Color(0.3, 0.3, 0.3, 0.5)
