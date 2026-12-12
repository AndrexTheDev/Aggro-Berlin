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
var _ride_cabin_view: bool = true
var _transition_player: PlayerController = null
var _transition_remaining := 0.0
const PLAYER_TRANSITION_DURATION := 0.52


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
	mi.name = "ExteriorBody"
	mi.mesh = st.commit()
	mi.material_override = MatLib.get_mat("poi_yellow")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bus.add_child(mi)
	var dark := SurfaceTool.new()
	dark.begin(Mesh.PRIMITIVE_TRIANGLES)
	WorldStreamer._append_box(dark, Transform3D(Basis(), Vector3(0, 2.0, -1.27)), Vector3(8.0, 1.0, 0.06))
	# Two window dividers remain; the front-side divider is replaced by the
	# paired sliding door leaves owned by TransitDoor.
	for i in 2:
		var x := -3.0 + float(i) * 3.0
		WorldStreamer._append_box(dark, Transform3D(Basis(), Vector3(x, 1.3, -1.29)), Vector3(1.1, 2.0, 0.05))
	var dmi := MeshInstance3D.new()
	dmi.name = "ExteriorWindows"
	dmi.mesh = dark.commit()
	dmi.material_override = MatLib.get_mat("poi_dark")
	dmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bus.add_child(dmi)
	_build_bus_interior(bus)
	return bus


func _build_bus_interior(bus: Node3D) -> void:
	var interior := Node3D.new()
	interior.name = "PassengerCabin"
	interior.visible = false
	bus.add_child(interior)
	var shell_st := SurfaceTool.new()
	shell_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seat_st := SurfaceTool.new()
	seat_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rail_st := SurfaceTool.new()
	rail_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_bus_box(shell_st, Vector3(0, 0.27, 0), Vector3(8.5, 0.12, 2.15))
	_append_bus_box(shell_st, Vector3(3.75, 1.15, 0.75), Vector3(0.8, 0.72, 0.45))
	for row in 3:
		var x := -2.2 + float(row) * 1.8
		for side in [-1.0, 1.0]:
			_append_bus_box(seat_st, Vector3(x, 0.72, side * 0.62), Vector3(0.82, 0.16, 0.58))
			_append_bus_box(seat_st, Vector3(x - 0.32, 1.05, side * 0.62), Vector3(0.16, 0.58, 0.58))
	for x in [-3.4, -1.1, 1.1, 3.15]:
		_append_bus_box(rail_st, Vector3(x, 1.35, 0.92), Vector3(0.055, 1.75, 0.055))
	_append_bus_box(rail_st, Vector3(-0.2, 2.3, 0.92), Vector3(6.9, 0.06, 0.06))
	_add_bus_interior_mesh(interior, "CabinShell", shell_st.commit(), MatLib.get_mat("gunmetal"))
	_add_bus_interior_mesh(interior, "PassengerSeats", seat_st.commit(), MatLib.get_mat("poi_blue"))
	_add_bus_interior_mesh(interior, "GrabRails", rail_st.commit(), MatLib.get_mat("deck"))
	var cabin_camera := Camera3D.new()
	cabin_camera.name = "PassengerCabinCamera"
	cabin_camera.position = Vector3(0.25, 1.62, 0.0)
	cabin_camera.rotation = Vector3(-0.04, -PI * 0.5, 0.0)
	cabin_camera.fov = 78.0
	cabin_camera.far = 1200.0
	bus.add_child(cabin_camera)
	var chase_camera := Camera3D.new()
	chase_camera.name = "RideChaseCamera"
	chase_camera.position = Vector3(-10.0, 4.6, 0.0)
	chase_camera.rotation = Vector3(-0.2, -PI * 0.5, 0.0)
	chase_camera.fov = 72.0
	chase_camera.far = 1200.0
	bus.add_child(chase_camera)


func _append_bus_box(st: SurfaceTool, at: Vector3, size: Vector3) -> void:
	WorldStreamer._append_box(st, Transform3D(Basis(), at), size)


func _add_bus_interior_mesh(parent: Node3D, node_name: String, mesh: ArrayMesh, material: Material) -> void:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = node_name
	mesh_instance.mesh = mesh
	mesh_instance.material_override = material
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mesh_instance)


func _set_ride_view(id: String, cabin_view: bool) -> void:
	if not _buses.has(id):
		return
	var bus_node: Node3D = _buses[id]["node"]
	var interior := bus_node.get_node_or_null("PassengerCabin") as Node3D
	var body := bus_node.get_node_or_null("ExteriorBody") as MeshInstance3D
	var windows := bus_node.get_node_or_null("ExteriorWindows") as MeshInstance3D
	if interior != null:
		interior.visible = cabin_view
	if body != null:
		body.visible = not cabin_view
	if windows != null:
		windows.visible = not cabin_view
	var camera_name := "PassengerCabinCamera" if cabin_view else "RideChaseCamera"
	var camera := bus_node.get_node_or_null(camera_name) as Camera3D
	if camera != null:
		camera.make_current()
	_ride_cabin_view = cabin_view


func _physics_process(delta: float) -> void:
	_advance_player_transition(delta)
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as PlayerController
	if _riding != "" and _player != null and _player.is_dead():
		_release_dead_rider()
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


func _release_dead_rider() -> void:
	var id := _riding
	if id == "":
		return
	_set_ride_view(id, false)
	_riding = ""
	Game.transit_riding = false
	if _player != null and is_instance_valid(_player):
		var player_camera := _player.get_camera()
		if player_camera != null:
			player_camera.make_current()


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


## Einsteigen (vom TransitDoor via E): Fahrpreis kassieren, nur am Halt.
func board(id: String) -> void:
	if _riding != "" or not _buses.has(id):
		return
	if _player != null and (_player.is_dead() or _player.is_interaction_locked()):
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
	_set_ride_view(id, true)
	_begin_player_transition(true)
	Game.show_hint("Eingestiegen in den %s (−€ %d). V wechselt die Kamera." % [id, BusLib.fare()], 2.0)


func alight() -> void:
	if _riding == "":
		return
	if _transition_remaining > 0.0:
		Game.show_hint("Einstieg läuft — gleich kannst du aussteigen.", 1.2)
		return
	var b: Dictionary = _buses[_riding]
	if bool(b["moving"]):
		Game.show_hint("Nur am Halt aussteigen!", 1.2)
		return
	var id := _riding
	_set_ride_view(id, false)
	_riding = ""
	Game.transit_riding = false
	var line := BusLib.line_by_id(id)
	var stops: Array = line["stops"]
	var stop: Vector3 = (stops[int(b["idx"])]["pos"] as Vector3)
	if _player != null:
		_player.global_position = stop + Vector3(0, 0.6, 4.0)
		_player.velocity = Vector3.ZERO
		var player_camera := _player.get_camera()
		if player_camera != null:
			player_camera.make_current()
		_begin_player_transition(false)
	Game.show_hint("Ausgestiegen: %s" % _stop_name_at(id, int(b["idx"])), 2.0)


func _unhandled_input(event: InputEvent) -> void:
	if _riding == "":
		return
	if Gamepad.joypad_action_just_pressed(event, &"camera_toggle"):
		_set_ride_view(_riding, not _ride_cabin_view)
		Game.show_hint("Fahrgastraum" if _ride_cabin_view else "Außenansicht", 1.2)
		get_viewport().set_input_as_handled()
	elif Gamepad.joypad_action_just_pressed(event, &"interact"):
		alight()
		get_viewport().set_input_as_handled()


# ------------------------------------------------------------
# Test-/Status-Getter
# ------------------------------------------------------------

func _exit_tree() -> void:
	if _riding != "":
		var b: Dictionary = _buses.get(_riding, {})
		var bus_node := b.get("node") as Node3D
		if _player != null and is_instance_valid(_player):
			if bus_node != null and is_instance_valid(bus_node):
				_set_ride_view(_riding, false)
				_player.global_position = bus_node.global_position + bus_node.global_transform.basis.x * 2.5 + Vector3.UP * 0.6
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


func get_bus(id: String) -> Node3D:
	return _buses[id]["node"] if _buses.has(id) else null


func is_stopped(id: String) -> bool:
	return _buses.has(id) and not bool(_buses[id]["moving"])


func force_arrive(id: String) -> void:
	if _buses.has(id):
		_arrive(id, _buses[id])
