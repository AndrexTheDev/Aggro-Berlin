class_name TransitSystem
extends Node3D
## ============================================================
## TransitSystem — BENUTZBARE öffentliche Verkehrsmittel (P10)
## ------------------------------------------------------------
## GTA5-orientiert: Züge fahren reale Linien zwischen den festen
## Berliner Bahnhöfen, halten, Türen öffnen, Spieler steigt ein
## (E), fährt mit und steigt am nächsten Halt aus (E). Fahrpreis
## wird beim Einsteigen kassiert. Muster: Road-Generator (MIT,
## Lane-Following) + Ind_Railway (Spline-Heading) — eigener Code.
## ------------------------------------------------------------
##  * U8 (gelb): Kottbusser Tor <-> Rosa-Luxemburg-Platz
##  * S-Bahn (rot): Zoo <-> Hauptbahnhof <-> Ostbahnhof
## Seit Phase 81 fahren beide im TUNNEL unter der Stadt (Sohle
## -16.5 m — unter Spree, Kanal und Seen). Die Strecke ist damit
## frei von Gebäuden: Voraussetzung fürs Dach-Surfen (SurfSystem).
## In der Bahnhofshalle führt ein Abgang (E) zum Bahnsteig, am
## Bahnsteig ein Aufgang zurück in die Halle.
## PERFORMANCE: 2 Züge (je 2 Meshes + 1 Körper), je Linie 1
## Tunnel-Mesh + 1 Collider-Satz; Sichtbarkeit > 650 m aus.
## ============================================================

const SPEED := 18.0
const STOP_TIME := 8.0
const VIS_DIST := 650.0
const TRACK_Y := -16.5         # Sohle der Tunnel (unter Spree/Kanal/See)
const TUNNEL_H := 7.0
const TUNNEL_W := 7.0
const HALL := 16.0             # halbe Kantenlänge der Bahnsteighalle
const WALL_T := 0.4
const TURN_SPEED := 0.8        # rad/s — der Zug dreht weich in die Fahrtrichtung

static var LINES := [
	{"id": "U8", "ubahn": true, "stations": ["ubahn_kotti", "ubahn_rosa"]},
	{"id": "S-Bahn", "ubahn": false, "stations": ["bahnhof_zoo", "bahnhof_hbf", "bahnhof_ost"]},
]

var _trains: Dictionary = {}     # line_id -> {node, door, body, pts, idx, dir, moving, timer, target}
var _riding: String = ""
var _player: PlayerController = null
var _hint_timer: float = 0.0
var _transition_player: PlayerController = null
var _transition_remaining := 0.0
const PLAYER_TRANSITION_DURATION := 0.52


func _ready() -> void:
	add_to_group("transit_system")
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	for line in LINES:
		_build_train(line)


## Halt der Linie: Tunnelmitte unter der Bahnhofshalle.
func _station_point(id: String) -> Vector3:
	var p := BerlinPOI.by_id(id)
	var pos: Vector3 = p["pos"]
	return Vector3(pos.x, TRACK_Y, pos.z)


func _build_train(line: Dictionary) -> void:
	var id := str(line["id"])
	var node := POIBuilder.build_train(bool(line["ubahn"]))
	var door := TransitDoor.new()
	door.name = "TransitDoor"
	door.line_id = id
	# Phase 81: Körper mit Dach (surfbar) + Dachleitern an beiden Enden.
	var train_len := 16.0 if bool(line["ubahn"]) else 20.0
	door.train_length = train_len
	node.add_child(door)
	var body := AnimatableBody3D.new()
	body.name = "Body"
	body.sync_to_physics = false
	body.collision_layer = 16
	body.collision_mask = 0
	body.add_to_group("surfable")
	var bc := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(train_len, 3.0, 2.6)
	bc.shape = bs
	bc.position = Vector3(0.0, 1.7, 0.0)
	body.add_child(bc)
	node.add_child(body)
	for end in [-1.0, 1.0]:
		var ladder := SurfLadder.new()
		ladder.vehicle = node
		ladder.size = Vector3(0.4, 3.0, 1.2)
		ladder.position = Vector3(float(end) * (train_len * 0.5 + 0.4), 1.5, 0.0)
		ladder.roof_local = Vector3(float(end) * (train_len * 0.5 - 1.2), 3.26, 0.0)
		node.add_child(ladder)
	add_child(node)
	var pts: Array[Vector3] = []
	for sid in line["stations"]:
		pts.append(_station_point(str(sid)))
	node.position = pts[0]
	if pts.size() > 1:
		node.rotation.y = _leg_yaw(pts[0], pts[1])
	_trains[id] = {"node": node, "door": door, "body": body, "pts": pts, "idx": 0, "dir": 1, "moving": false, "timer": STOP_TIME, "target": pts[0], "yaw": node.rotation.y, "ubahn": bool(line["ubahn"])}
	door.set_open(true)
	_build_line_geometry(id, line, pts)


# ------------------------------------------------------------
# Tunnel + Bahnsteighallen + Ab-/Aufgänge (Phase 81)
# ------------------------------------------------------------

func _build_line_geometry(id: String, line: Dictionary, pts: Array[Vector3]) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lamp := SurfaceTool.new()
	lamp.begin(Mesh.PRIMITIVE_TRIANGLES)
	var shapes: Array = []      # [Transform3D, Vector3] für die Collider
	var normals: Array[Vector3] = [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]
	var wall_len := HALL * 2.0 + WALL_T * 2.0
	# Bahnsteighallen: Boden + Decke, Wände mit Öffnungen für die Tunnel.
	for i in pts.size():
		var c := pts[i]
		var full := Vector3(wall_len, WALL_T, wall_len)
		_box(st, shapes, Transform3D(Basis(), c + Vector3(0.0, -WALL_T * 0.5, 0.0)), full)
		_box(st, shapes, Transform3D(Basis(), c + Vector3(0.0, TUNNEL_H + WALL_T * 0.5, 0.0)), full)
		var legs: Array[Vector3] = []
		if i > 0:
			legs.append(pts[i - 1] - c)
		if i < pts.size() - 1:
			legs.append(pts[i + 1] - c)
		for n in normals:
			var u := Vector3(-n.z, 0.0, n.x)
			var cuts: Array = []
			for leg in legs:
				var d := Vector3(leg.x, 0.0, leg.z).normalized()
				var perp := Vector3(-d.z, 0.0, d.x)
				var denom := u.dot(perp)
				if absf(denom) < 0.0001:
					continue
				var base := (n * (HALL + WALL_T * 0.5)).dot(perp)
				var t0 := wall_len * 0.5 + (-TUNNEL_W * 0.5 - base) / denom
				var t1 := wall_len * 0.5 + (TUNNEL_W * 0.5 - base) / denom
				if t0 > t1:
					var tmp := t0
					t0 = t1
					t1 = tmp
				t0 = maxf(t0, 0.0)
				t1 = minf(t1, wall_len)
				if t1 - t0 > 0.05:
					cuts.append([t0, t1])
			cuts.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
			var cursor := 0.0
			for cut in cuts:
				if float(cut[0]) - cursor > 0.05:
					_wall_piece(st, shapes, c, n, u, cursor, float(cut[0]), wall_len)
				cursor = maxf(cursor, float(cut[1]))
			if wall_len - cursor > 0.05:
				_wall_piece(st, shapes, c, n, u, cursor, wall_len, wall_len)
	# Tunnel zwischen aufeinanderfolgenden Stationen.
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		var flat := Vector3(b.x - a.x, 0.0, b.z - a.z)
		var length := flat.length()
		var d := flat / length
		var basis := Basis().looking_at(d, Vector3.UP)   # lokal X = quer, Z = -d
		var perp := basis.x
		var exit_d := HALL / maxf(absf(d.x), absf(d.z))
		var s0 := exit_d - 0.5
		var s1 := length - exit_d + 0.5
		var center := a + d * ((s0 + s1) * 0.5)
		var seg_len := s1 - s0
		var wide := Vector3(TUNNEL_W + WALL_T * 2.0, WALL_T, seg_len)
		_box(st, shapes, Transform3D(basis, center + Vector3(0.0, -WALL_T * 0.5, 0.0)), wide)
		_box(st, shapes, Transform3D(basis, center + Vector3(0.0, TUNNEL_H + WALL_T * 0.5, 0.0)), wide)
		# Seitenwände: leicht in die Halle gezogen, damit keine Lücke bleibt.
		var tan_phi := minf(absf(d.x), absf(d.z)) / maxf(absf(d.x), absf(d.z))
		var inset := TUNNEL_W * 0.5 * tan_phi + 0.3
		var w0 := exit_d - inset
		var w1 := length - exit_d + inset
		var wmid := a + d * ((w0 + w1) * 0.5)
		var wlen := w1 - w0
		for side in [-1.0, 1.0]:
			_box(st, shapes, Transform3D(basis, wmid + perp * float(side) * (TUNNEL_W * 0.5 + WALL_T * 0.5)
				+ Vector3(0.0, TUNNEL_H * 0.5, 0.0)), Vector3(WALL_T, TUNNEL_H, wlen))
		# Lichtband an der Decke (nur Optik).
		WorldStreamer._append_box(lamp, Transform3D(basis, center + Vector3(0.0, TUNNEL_H - 0.06, 0.0)), Vector3(0.3, 0.1, seg_len))
	# Ein Mesh + ein Körper je Linie.
	var mi := MeshInstance3D.new()
	mi.name = "Tunnel_" + id
	mi.mesh = st.commit()
	mi.material_override = MatLib.get_mat("concrete")
	add_child(mi)
	var lamp_mi := MeshInstance3D.new()
	lamp_mi.name = "TunnelLicht_" + id
	lamp_mi.mesh = lamp.commit()
	lamp_mi.material_override = MatLib.get_mat("neon")
	lamp_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(lamp_mi)
	var body := StaticBody3D.new()
	body.name = "TunnelCollider_" + id
	body.collision_layer = 1
	body.collision_mask = 0
	for s in shapes:
		var cs := CollisionShape3D.new()
		var bshape := BoxShape3D.new()
		bshape.size = s[1]
		cs.shape = bshape
		cs.transform = s[0]
		body.add_child(cs)
	add_child(body)
	# Abgang in der Halle, Aufgang am Bahnsteig.
	var sids: Array = line["stations"]
	for i in pts.size():
		var p := BerlinPOI.by_id(str(sids[i]))
		var pos: Vector3 = p["pos"]
		var size: Vector3 = p["size"]
		var down := TransitStairs.new()
		down.name = "Abgang_%s_%d" % [id, i]
		down.system = self
		down.line_id = id
		down.station_idx = i
		down.down = true
		down.position = pos + Vector3(size.x * 0.2, 1.1, -size.z * 0.5 + 5.0)
		add_child(down)
		var up := TransitStairs.new()
		up.name = "Aufgang_%s_%d" % [id, i]
		up.system = self
		up.line_id = id
		up.station_idx = i
		up.down = false
		up.position = pts[i] + Vector3(5.0, 1.1, 11.0)
		add_child(up)


func _box(st: SurfaceTool, shapes: Array, xf: Transform3D, size: Vector3) -> void:
	WorldStreamer._append_box(st, xf, size)
	shapes.append([xf, size])


## Wandstück der Halle zwischen den Parametern t0..t1 (0 = linke Ecke).
func _wall_piece(st: SurfaceTool, shapes: Array, c: Vector3, n: Vector3, u: Vector3,
		t0: float, t1: float, wall_len: float) -> void:
	var mid := (t0 + t1) * 0.5 - wall_len * 0.5
	var xf := Transform3D(Basis(-u, Vector3.UP, n),
		c + n * (HALL + WALL_T * 0.5) + u * mid + Vector3(0.0, TUNNEL_H * 0.5, 0.0))
	_box(st, shapes, xf, Vector3(t1 - t0, TUNNEL_H, WALL_T))


## Phase 81: Abgang/Aufgang (aus TransitStairs). `idx` = Bahnhof der Treppe.
func use_stairs(id: String, idx: int, down: bool) -> void:
	if not _trains.has(id) or _player == null:
		return
	var t: Dictionary = _trains[id]
	var pts: Array = t["pts"]
	if idx < 0 or idx >= pts.size():
		return
	if down:
		_player.global_position = (pts[idx] as Vector3) + Vector3(0.0, 0.3, 11.0)
		_player.velocity = Vector3.ZERO
		Game.show_hint("Abgang zur %s — am Zug [E] einsteigen" % id, 2.5)
	else:
		var p := BerlinPOI.by_id(_station_id_at(id, idx))
		if p.is_empty():
			return
		var pos: Vector3 = p["pos"]
		var size: Vector3 = p["size"]
		_player.global_position = pos + Vector3(size.x * 0.2 - 2.4, 0.3, -size.z * 0.5 + 5.0)
		_player.velocity = Vector3.ZERO
		Game.show_hint("Aufgang — du stehst in der Bahnhofshalle", 2.0)


# ------------------------------------------------------------
# Fahrt
# ------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_advance_player_transition(delta)
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as PlayerController
	if _riding != "" and _player != null and _player.is_dead():
		_release_dead_rider()
	for id in _trains:
		var t: Dictionary = _trains[id]
		var node: Node3D = t["node"]
		# Weich in die Fahrtrichtung des nächsten Abschnitts drehen (kein
		# Ruck, der einen Surfer vom Dach werfen würde).
		var diff := wrapf(float(t["yaw"]) - node.rotation.y, -PI, PI)
		if absf(diff) > 0.0005:
			node.rotation.y += clampf(diff, -TURN_SPEED * delta, TURN_SPEED * delta)
		if t["moving"]:
			var target: Vector3 = t["target"]
			var to := target - node.position
			to.y = 0.0
			var d := to.length()
			if d < 0.4:
				_arrive(id, t)
			else:
				node.position += to / d * minf(SPEED * delta, d)
		else:
			t["timer"] = float(t["timer"]) - delta
			if float(t["timer"]) <= 0.0:
				_depart(id, t)
		# Sichtbarkeit + Tür-Status (nur halten = einsteigbar).
		if _player != null:
			node.visible = node.global_position.distance_to(_player.global_position) < VIS_DIST
	# Spieler an den Zug koppeln während der Fahrt.
	if _riding != "" and _player != null:
		var t: Dictionary = _trains[_riding]
		var node: Node3D = t["node"]
		_player.global_position = node.global_transform * Vector3(0, 0.4, 0)
		_player.rotation.y = node.rotation.y
		_hint_timer -= delta
		if _hint_timer <= 0.0:
			_hint_timer = 1.0
			var next := _next_station_name(_riding)
			Game.show_hint("%s → Nächster Halt: %s  ·  [E] Aussteigen" % [_riding, next], 1.2)


## Kurswinkel (Drehung um Y) für die Strecke a -> b.
func _leg_yaw(a: Vector3, b: Vector3) -> float:
	return atan2(-(b.z - a.z), b.x - a.x)


## Index des nächsten Halts (an Endhalten wird die Richtung umgekehrt).
func _next_index(t: Dictionary) -> int:
	var pts: Array = t["pts"]
	var idx := int(t["idx"])
	var dir := int(t["dir"])
	var next := idx + dir
	if next < 0 or next >= pts.size():
		next = idx - dir
	return next


## Drehziel am Halt: an der Wendestation läuft der Zug rückwärts weiter
## (keine 180°-Drehung), an Zwischenhalten wird in den nächsten Abschnitt gedreht.
func _set_turn(t: Dictionary) -> void:
	var pts: Array = t["pts"]
	var idx := int(t["idx"])
	var next := _next_index(t)
	var prev := idx - int(t["dir"])
	if prev >= 0 and prev < pts.size() and next != prev:
		t["yaw"] = _leg_yaw(pts[idx], pts[next])


func _arrive(id: String, t: Dictionary) -> void:
	t["moving"] = false
	t["timer"] = STOP_TIME
	_set_turn(t)
	(t["door"] as TransitDoor).set_open(true)
	if _riding == id:
		Game.show_hint("%s — Halt: %s. [E] Aussteigen" % [id, _station_name_at(id, int(t["idx"]))], 2.5)


func _depart(id: String, t: Dictionary) -> void:
	(t["door"] as TransitDoor).set_open(false)
	var pts: Array = t["pts"]
	var idx := int(t["idx"])
	var dir := int(t["dir"])
	var next := idx + dir
	if next < 0 or next >= pts.size():
		dir = -dir
		t["dir"] = dir
		next = idx + dir
	t["idx"] = next
	t["target"] = pts[next]
	t["moving"] = true


func _next_station_name(id: String) -> String:
	var t: Dictionary = _trains[id]
	var pts: Array = t["pts"]
	var idx := int(t["idx"])
	var dir := int(t["dir"])
	var next := idx + dir
	if next < 0 or next >= pts.size():
		next = idx - dir
	return _station_name_at(id, next)


func _station_name_at(id: String, idx: int) -> String:
	for line in LINES:
		if str(line["id"]) == id:
			var sids: Array = line["stations"]
			var p := BerlinPOI.by_id(str(sids[clampi(idx, 0, sids.size() - 1)]))
			return str(p["name"])
	return "?"


func _begin_player_transition(entering: bool) -> bool:
	if _player == null or not is_instance_valid(_player) or _player.is_dead():
		return false
	if _player.is_interaction_locked() and _transition_player != _player:
		return false
	var body_mesh := _player.get_body_mesh()
	if body_mesh == null or not body_mesh.play_vehicle_transition(entering):
		return false
	_player.set_interaction_locked(true)
	_transition_player = _player
	_transition_remaining = PLAYER_TRANSITION_DURATION
	return true


func _advance_player_transition(delta: float) -> void:
	if _transition_remaining <= 0.0:
		return
	if _transition_player == null or not is_instance_valid(_transition_player):
		_transition_player = null
		_transition_remaining = 0.0
		return
	if _transition_player.is_dead():
		_transition_player.set_interaction_locked(false)
		var body_mesh := _transition_player.get_body_mesh()
		if body_mesh != null:
			body_mesh.cancel_action_animation()
		_transition_player = null
		_transition_remaining = 0.0
		return
	_transition_remaining = maxf(0.0, _transition_remaining - delta)
	if _transition_remaining <= 0.0:
		_transition_player.set_interaction_locked(false)
		_transition_player = null


func _release_dead_rider() -> void:
	_riding = ""
	Game.transit_riding = false
	if _player != null and is_instance_valid(_player):
		var player_camera := _player.get_camera()
		if player_camera != null:
			player_camera.make_current()


## Einsteigen (vom TransitDoor via E aufgerufen): Fahrpreis kassieren.
func board(id: String) -> void:
	if _riding != "" or not _trains.has(id):
		return
	if _player != null and (_player.is_dead() or _player.is_interaction_locked()):
		return
	var t: Dictionary = _trains[id]
	if bool(t["moving"]):
		Game.show_hint("Der Zug fährt — nur am Halt einsteigen!", 1.5)
		return
	var price := BerlinPOI.travel_price(BerlinPOI.Type.UBAHNHOF if bool(t["ubahn"]) else BerlinPOI.Type.BAHNHOF)
	if not Game.spend_money(price):
		Game.show_hint("Fahrkarte kostet € %d — zu wenig Geld" % price, 1.8)
		return
	_riding = id
	Game.transit_riding = true
	_begin_player_transition(true)
	Game.show_hint("Eingestiegen in die %s (−€ %d). Fahrt läuft…" % [id, price], 2.0)


## Aussteigen (E während Fahrt am Halt). Vom _unhandled_input gerufen.
func alight() -> void:
	if _riding == "":
		return
	if _transition_remaining > 0.0:
		Game.show_hint("Einstieg läuft — gleich kannst du aussteigen.", 1.2)
		return
	var t: Dictionary = _trains[_riding]
	if bool(t["moving"]):
		Game.show_hint("Nur am Halt aussteigen!", 1.2)
		return
	var id := _riding
	_riding = ""
	Game.transit_riding = false
	var sid := _station_id_at(id, int(t["idx"]))
	var p := BerlinPOI.by_id(sid)
	if _player != null and not p.is_empty():
		_player.global_position = BerlinPOI.door_pos(p) + Vector3(0, 0.5, 0)
		_player.velocity = Vector3.ZERO
		_begin_player_transition(false)
	Game.show_hint("Ausgestiegen: %s" % str(p.get("name", "")), 2.0)


func _station_id_at(id: String, idx: int) -> String:
	for line in LINES:
		if str(line["id"]) == id:
			var sids: Array = line["stations"]
			return str(sids[clampi(idx, 0, sids.size() - 1)])
	return ""


func _unhandled_input(event: InputEvent) -> void:
	if _riding != "" and event.is_action_pressed("interact"):
		alight()
		get_viewport().set_input_as_handled()


# ------------------------------------------------------------
# Test-/Status-Getter
# ------------------------------------------------------------

func _exit_tree() -> void:
	if _riding != "":
		var t: Dictionary = _trains.get(_riding, {})
		var train_node := t.get("node") as Node3D
		if _player != null and is_instance_valid(_player):
			if train_node != null and is_instance_valid(train_node):
				_player.global_position = train_node.global_position + train_node.global_transform.basis.x * 2.5 + Vector3.UP * 0.5
			_player.velocity = Vector3.ZERO
			_player.process_mode = Node.PROCESS_MODE_INHERIT
			_player.visible = true
			_player.set_interaction_locked(false)
			var rider_body := _player.get_body_mesh()
			if rider_body != null:
				rider_body.cancel_action_animation()
			_player.get_camera().make_current()
		Game.transit_riding = false
		_riding = ""
	if _transition_player != null and is_instance_valid(_transition_player):
		_transition_player.set_interaction_locked(false)
		var body_mesh := _transition_player.get_body_mesh()
		if body_mesh != null:
			body_mesh.cancel_action_animation()


func is_riding() -> bool:
	return _riding != ""


func get_riding_line() -> String:
	return _riding


func get_train(id: String) -> Node3D:
	return _trains[id]["node"] if _trains.has(id) else null


## Phase 81: surfbarer Zugkörper (Dach) bzw. erste Dachleiter eines Zuges.
func get_roof(id: String) -> Node3D:
	return _trains[id]["body"] if _trains.has(id) else null


func get_ladder(id: String) -> SurfLadder:
	if not _trains.has(id):
		return null
	for c in (_trains[id]["node"] as Node3D).get_children():
		if c is SurfLadder:
			return c
	return null


## Phase 81: Abgang (down = true) bzw. Aufgang (down = false) der Linie.
func get_stairs(id: String, down: bool) -> TransitStairs:
	for c in get_children():
		if c is TransitStairs and (c as TransitStairs).line_id == id and (c as TransitStairs).down == down:
			return c
	return null


func depart(id: String) -> void:
	if _trains.has(id) and not bool(_trains[id]["moving"]):
		_depart(id, _trains[id])


func is_stopped(id: String) -> bool:
	return _trains.has(id) and not bool(_trains[id]["moving"])


func force_arrive(id: String) -> void:
	if _trains.has(id):
		_arrive(id, _trains[id])


## Phase 81 (Tests): Zug an einen Halt setzen, in Fahrtrichtung ausrichten, anhalten.
func force_stop_at(id: String, idx: int) -> void:
	if not _trains.has(id):
		return
	var t: Dictionary = _trains[id]
	var pts: Array = t["pts"]
	idx = clampi(idx, 0, pts.size() - 1)
	var node: Node3D = t["node"]
	t["idx"] = idx
	t["dir"] = 1 if idx == 0 else -1
	node.position = pts[idx]
	t["target"] = pts[idx]
	_arrive(id, t)
	node.rotation.y = _leg_yaw(pts[idx], pts[_next_index(t)])
	t["yaw"] = node.rotation.y
