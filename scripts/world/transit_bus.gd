class_name TransitBus
extends Node3D
## ============================================================
## TransitBus — Befahrbare BVG-Buslinien (Phase 16)
## ------------------------------------------------------------
## Muster aus TransitSystem (Bahn, P10): Bus fährt autonom die Route,
## hält an Haltestellen, Türen öffnen, Spieler steigt per E zu (Fahr-
## preis), fährt mit und steigt am Halt aus. Transform-Animation ohne
## Physik-Body (wie die Bahn) — billig und headless-testbar.
## ------------------------------------------------------------
## PERFORMANCE: 2 Busse (je 2 Meshes), Sichtbarkeit > 520 m aus,
## Spieler-Position während der Fahrt an den Bus gekoppelt.
## ============================================================

var _buses: Dictionary = {}     # line_id -> {node, idx, dir, moving, timer, target}
var _riding: String = ""
var _player: PlayerController = null
var _hint_timer: float = 0.0
var _door: TransitDoor = null


func _ready() -> void:
	add_to_group("transit_bus")
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	for line in BusLib.LINES:
		_build_bus(line)


func _build_bus(line: Dictionary) -> void:
	var id := str(line["id"])
	var node := _build_bus_mesh()
	var door := TransitDoor.new()
	door.line_id = id
	door.bus = true
	node.add_child(door)
	add_child(node)
	var stops: Array = line["stops"]
	node.position = (stops[0]["pos"] as Vector3) + Vector3(0, 0.1, 0)
	_buses[id] = {"node": node, "door": door, "idx": 0, "dir": 1, "moving": false, "timer": BusLib.STOP_TIME, "target": (stops[0]["pos"] as Vector3) + Vector3(0, 0.1, 0)}
	door.set_open(true)


## Prozeduraler BVG-Bus (gelb, ein Mesh + Fensterband). Kein Asset.
func _build_bus_mesh() -> Node3D:
	var bus := Node3D.new()
	bus.name = "Bus"
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(0, 1.5, 0)), Vector3(9.0, 2.6, 2.5))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = MatLib.get_mat("poi_yellow")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bus.add_child(mi)
	var dark := SurfaceTool.new()
	dark.begin(Mesh.PRIMITIVE_TRIANGLES)
	WorldStreamer._append_box(dark, Transform3D(Basis(), Vector3(0, 2.0, -1.27)), Vector3(8.0, 1.0, 0.06))
	for i in 3:
		var x := -3.0 + float(i) * 3.0
		WorldStreamer._append_box(dark, Transform3D(Basis(), Vector3(x, 1.3, -1.29)), Vector3(1.1, 2.0, 0.05))
	var dmi := MeshInstance3D.new()
	dmi.mesh = dark.commit()
	dmi.material_override = MatLib.get_mat("poi_dark")
	dmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bus.add_child(dmi)
	return bus


func _physics_process(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as PlayerController
	for id in _buses:
		var b: Dictionary = _buses[id]
		var node: Node3D = b["node"]
		if b["moving"]:
			var target: Vector3 = b["target"]
			var to := target - node.position
			to.y = 0.0
			var d := to.length()
			if d < BusLib.ARRIVE_RADIUS:
				_arrive(id, b)
			else:
				var dir := to / d
				node.position += dir * minf(BusLib.SPEED * delta, d)
				node.rotation.y = BusLib.yaw_from_dir(dir)
		else:
			b["timer"] = float(b["timer"]) - delta
			if float(b["timer"]) <= 0.0:
				_depart(id, b)
		if _player != null:
			node.visible = node.global_position.distance_to(_player.global_position) < BusLib.VIS_DIST
	if _riding != "" and _player != null:
		var b: Dictionary = _buses[_riding]
		var node: Node3D = b["node"]
		_player.global_position = node.global_transform * Vector3(0, 0.6, 0)
		_player.rotation.y = node.rotation.y
		_hint_timer -= delta
		if _hint_timer <= 0.0:
			_hint_timer = 1.0
			Game.show_hint("%s → Nächster Halt: %s  ·  [E] Aussteigen" % [_riding, _next_stop_name(_riding)], 1.2)


func _arrive(id: String, b: Dictionary) -> void:
	b["moving"] = false
	b["timer"] = BusLib.STOP_TIME
	(b["door"] as TransitDoor).set_open(true)
	if _riding == id:
		Game.show_hint("%s — Halt: %s. [E] Aussteigen" % [id, _stop_name_at(id, int(b["idx"]))], 2.5)


func _depart(id: String, b: Dictionary) -> void:
	(b["door"] as TransitDoor).set_open(false)
	var line := BusLib.line_by_id(id)
	var stops: Array = line["stops"]
	var nx := BusLib.next_index(int(b["idx"]), int(b["dir"]), stops.size())
	b["idx"] = nx["idx"]
	b["dir"] = nx["dir"]
	b["target"] = (stops[int(b["idx"])]["pos"] as Vector3) + Vector3(0, 0.1, 0)
	b["moving"] = true


func _next_stop_name(id: String) -> String:
	var b: Dictionary = _buses[id]
	var line := BusLib.line_by_id(id)
	var stops: Array = line["stops"]
	var nx := BusLib.next_index(int(b["idx"]), int(b["dir"]), stops.size())
	return str(stops[int(nx["idx"])]["name"])


func _stop_name_at(id: String, idx: int) -> String:
	var line := BusLib.line_by_id(id)
	var stops: Array = line["stops"]
	return str(stops[clampi(idx, 0, stops.size() - 1)]["name"])


## Einsteigen (vom TransitDoor via E): Fahrpreis kassieren, nur am Halt.
func board(id: String) -> void:
	if _riding != "" or not _buses.has(id):
		return
	var b: Dictionary = _buses[id]
	if not BusLib.can_board(bool(b["moving"])):
		Game.show_hint("Der Bus fährt — nur am Halt einsteigen!", 1.5)
		return
	if not Game.spend_money(BusLib.fare()):
		Game.show_hint("Fahrkarte kostet € %d — zu wenig Geld" % BusLib.fare(), 1.8)
		return
	_riding = id
	Game.transit_riding = true
	Game.show_hint("Eingestiegen in den %s (−€ %d). Fahrt läuft…" % [id, BusLib.fare()], 2.0)


func alight() -> void:
	if _riding == "":
		return
	var b: Dictionary = _buses[_riding]
	if bool(b["moving"]):
		Game.show_hint("Nur am Halt aussteigen!", 1.2)
		return
	var id := _riding
	_riding = ""
	Game.transit_riding = false
	var line := BusLib.line_by_id(id)
	var stops: Array = line["stops"]
	var stop: Vector3 = (stops[int(b["idx"])]["pos"] as Vector3)
	if _player != null:
		_player.global_position = stop + Vector3(0, 0.6, 4.0)
		_player.velocity = Vector3.ZERO
	Game.show_hint("Ausgestiegen: %s" % _stop_name_at(id, int(b["idx"])), 2.0)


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


func get_bus(id: String) -> Node3D:
	return _buses[id]["node"] if _buses.has(id) else null


func is_stopped(id: String) -> bool:
	return _buses.has(id) and not bool(_buses[id]["moving"])


func force_arrive(id: String) -> void:
	if _buses.has(id):
		_arrive(id, _buses[id])
