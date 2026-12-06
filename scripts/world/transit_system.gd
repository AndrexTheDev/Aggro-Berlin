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
## ------------------------------------------------------------
## PERFORMANCE: 2 Züge (je 2 Meshes), Transform-Animation ohne
## Physik-Body; Sichtbarkeit > 650 m aus. Spieler-Position wird
## während der Fahrt an den Zug gekoppelt (kein Charakter-Physik).
## ============================================================

const SPEED := 18.0
const STOP_TIME := 8.0
const VIS_DIST := 650.0

static var LINES := [
	{"id": "U8", "ubahn": true, "stations": ["ubahn_kotti", "ubahn_rosa"]},
	{"id": "S-Bahn", "ubahn": false, "stations": ["bahnhof_zoo", "bahnhof_hbf", "bahnhof_ost"]},
]

var _trains: Dictionary = {}     # line_id -> {node, door, pts, idx, dir, moving, timer, target}
var _riding: String = ""
var _player: PlayerController = null
var _hint_timer: float = 0.0


func _ready() -> void:
	add_to_group("transit_system")
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	for line in LINES:
		_build_train(line)


func _station_point(id: String) -> Vector3:
	var p := BerlinPOI.by_id(id)
	var s: Vector3 = p["size"]
	return (p["pos"] as Vector3) + Vector3(0, 0.1, s.z * 0.5 - 2.2)


func _build_train(line: Dictionary) -> void:
	var id := str(line["id"])
	var node := POIBuilder.build_train(bool(line["ubahn"]))
	var door := TransitDoor.new()
	door.line_id = id
	node.add_child(door)
	add_child(node)
	var pts: Array[Vector3] = []
	for sid in line["stations"]:
		pts.append(_station_point(str(sid)))
	node.position = pts[0]
	_trains[id] = {"node": node, "door": door, "pts": pts, "idx": 0, "dir": 1, "moving": false, "timer": STOP_TIME, "target": pts[0], "ubahn": bool(line["ubahn"])}
	door.set_open(true)


func _physics_process(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as PlayerController
	for id in _trains:
		var t: Dictionary = _trains[id]
		var node: Node3D = t["node"]
		if t["moving"]:
			var target: Vector3 = t["target"]
			var to := target - node.position
			to.y = 0.0
			var d := to.length()
			if d < 0.4:
				_arrive(id, t)
			else:
				var dir := to / d
				node.position += dir * minf(SPEED * delta, d)
				node.rotation.y = atan2(-dir.z, dir.x)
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


func _arrive(id: String, t: Dictionary) -> void:
	t["moving"] = false
	t["timer"] = STOP_TIME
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


## Einsteigen (vom TransitDoor via E aufgerufen): Fahrpreis kassieren.
func board(id: String) -> void:
	if _riding != "" or not _trains.has(id):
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
	Game.show_hint("Eingestiegen in die %s (−€ %d). Fahrt läuft…" % [id, price], 2.0)


## Aussteigen (E während Fahrt am Halt). Vom _unhandled_input gerufen.
func alight() -> void:
	if _riding == "":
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

func is_riding() -> bool:
	return _riding != ""


func get_riding_line() -> String:
	return _riding


func get_train(id: String) -> Node3D:
	return _trains[id]["node"] if _trains.has(id) else null


func is_stopped(id: String) -> bool:
	return _trains.has(id) and not bool(_trains[id]["moving"])


func force_arrive(id: String) -> void:
	if _trains.has(id):
		_arrive(id, _trains[id])
