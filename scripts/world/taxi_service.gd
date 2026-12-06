class_name TaxiService
extends Node3D
## ============================================================
## TaxiService — Taxi rufen + Mitfahrt (Phase 16)
## ------------------------------------------------------------
## GTA5-Soll (IGN/GTA Wiki): Taxi heranwinken/rufen → fährt vor →
## als Fahrgast einsteigen → Ziel wählen → „Skip Trip" (Teleport)
## gegen Fahrpreis proportional zur Distanz; Pleite = abgelehnt.
## Berlin: „Taxi-Zentrale" im KiezFon, Ziel = nächstes POI.
## Muster: EAGLEYECORP/the-game-of-life (MIT, Taxi-Fare) — eigener Code.
## ------------------------------------------------------------
## PERFORMANCE: 1 Taxi-Mesh (prozedural), fährt per Transform zum
## Spieler (kein Physik-Body), Skip-Trip = sofortiger Teleport.
## ============================================================

const BASE_FARE := 3             # € Grundpreis
const PER_KM := 2                # € pro km (Distanz-Tarif)
const CALL_RADIUS := 60.0        # Taxi spawnt so weit weg und fährt vor
const DRIVE_SPEED := 14.0        # m/s Anfahrt
const ARRIVE_RADIUS := 4.0       # ab hier ist das Taxi da

enum State { IDLE, EN_ROUTE, WAITING, RIDING }

var _state: State = State.IDLE
var _taxi: Node3D = null
var _player: PlayerController = null
var _target_poi: Dictionary = {}
var _fare: int = 0


func _ready() -> void:
	add_to_group("taxi_service")
	_player = get_tree().get_first_node_in_group("player") as PlayerController


## Vom KiezFon-Kontakt „Taxi-Zentrale" (service: taxi) gerufen.
func call_taxi() -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as PlayerController
	if _player == null:
		return
	if _state == State.RIDING:
		Game.show_hint("Du sitzt schon im Taxi.", 1.5)
		return
	if _state == State.EN_ROUTE or _state == State.WAITING:
		Game.show_hint("Taxi ist schon unterwegs.", 1.5)
		return
	# Ziel = nächstes POI (Fahrgast will irgendwohin).
	_target_poi = _pick_destination()
	if _target_poi.is_empty():
		Game.show_hint("Taxi-Zentrale: Kein Ziel gefunden.", 2.0)
		return
	_fare = fare_to(_player.global_position, _target_poi["pos"] as Vector3)
	if Game.money < _fare:
		Game.show_hint("Taxi-Zentrale: Fahrt kostet € %d — du bist pleite." % _fare, 2.5)
		return
	_spawn_taxi()
	_state = State.EN_ROUTE
	Game.show_hint("Taxi-Zentrale: Wagen unterwegs. Fahrt nach %s kostet € %d." % [str(_target_poi["name"]), _fare], 3.0)


## Fahrpreis proportional zur Distanz (Grundpreis + km-Tarif).
func fare_to(from: Vector3, to: Vector3) -> int:
	var km := from.distance_to(to) / 1000.0
	return BASE_FARE + int(ceil(km * PER_KM))


## Ziel wählen: ein POI, das nicht direkt am Spieler klebt (sonst lohnt die Fahrt nicht).
func _pick_destination() -> Dictionary:
	var best: Dictionary = {}
	var best_d := 0.0
	for p in BerlinPOI.CATALOG:
		var d := (_player.global_position).distance_to(p["pos"] as Vector3)
		if d > 120.0 and d < 1400.0 and d > best_d:
			best_d = d
			best = p
	if best.is_empty():
		best = BerlinPOI.nearest(_player.global_position)
	return best


func _spawn_taxi() -> void:
	if _taxi != null and is_instance_valid(_taxi):
		_taxi.queue_free()
	_taxi = _build_taxi_mesh()
	add_child(_taxi)
	# Spawn seitlich versetzt, damit es vorfährt.
	var off := Basis(Vector3.UP, _player.rotation.y) * Vector3(CALL_RADIUS, 0, 6.0)
	_taxi.global_position = _player.global_position + off + Vector3(0, 0.1, 0)


func _build_taxi_mesh() -> Node3D:
	var t := Node3D.new()
	t.name = "Taxi"
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(0, 0.6, 0)), Vector3(1.9, 0.7, 4.2))
	WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(0, 1.1, 0.2)), Vector3(1.6, 0.5, 2.0))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = MatLib.get_mat("poi_yellow")   # Taxi-Beige/Gelb
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	t.add_child(mi)
	# Dach-Schild (klein, dunkel).
	var sign := MeshInstance3D.new()
	var sb := BoxMesh.new()
	sb.size = Vector3(0.7, 0.22, 0.3)
	sign.mesh = sb
	sign.material_override = MatLib.get_mat("poi_dark")
	sign.position = Vector3(0, 1.45, 0.2)
	t.add_child(sign)
	return t


func _physics_process(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as PlayerController
	if _state == State.EN_ROUTE and _taxi != null and _player != null:
		var to := _player.global_position - _taxi.global_position
		to.y = 0.0
		var d := to.length()
		if d < ARRIVE_RADIUS:
			_state = State.WAITING
			Game.show_hint("Taxi da! [E] Einsteigen → %s (€ %d)" % [str(_target_poi["name"]), _fare], 3.0)
			_set_door_open(true)
		else:
			var dir := to / d
			_taxi.global_position += dir * minf(DRIVE_SPEED * delta, d)
			_taxi.rotation.y = atan2(-dir.z, dir.x)


func _set_door_open(open: bool) -> void:
	# Einsteigen per E über den PhysicsGrabber: ein interactbarer Einstieg.
	if _taxi == null:
		return
	var door := _taxi.get_node_or_null("Door") as TransitDoor
	if door == null and open:
		door = TransitDoor.new()
		door.name = "Door"
		door.line_id = "taxi"
		door.bus = true
		door.taxi = true
		_taxi.add_child(door)
	if door != null:
		door.set_open(open)


## Einsteigen (vom Taxi-Door via E). Fahrgast = Spieler wird mitgenommen.
func board(_id: String) -> void:
	if _state != State.WAITING or _player == null:
		return
	if not Game.spend_money(_fare):
		Game.show_hint("Zu wenig Geld für die Fahrt (€ %d)." % _fare, 2.0)
		return
	_state = State.RIDING
	_set_door_open(false)
	# „Skip Trip": sofort ans Ziel teleportieren (GTA5-Option).
	_player.global_position = BerlinPOI.door_pos(_target_poi) + Vector3(0, 0.5, 0)
	_player.velocity = Vector3.ZERO
	_player.rotation.y = 0.0
	Game.show_hint("Taxi: Angekommen in %s (−€ %d)." % [str(_target_poi["name"]), _fare], 3.0)
	_cleanup()


func _cleanup() -> void:
	_state = State.IDLE
	if _taxi != null and is_instance_valid(_taxi):
		_taxi.queue_free()
	_taxi = null


# ------------------------------------------------------------
# Test-/Status-Getter
# ------------------------------------------------------------

func get_state() -> State:
	return _state


func is_waiting() -> bool:
	return _state == State.WAITING


func is_riding() -> bool:
	return _state == State.RIDING


func get_taxi() -> Node3D:
	return _taxi


func get_fare() -> int:
	return _fare


func force_arrive() -> void:
	if _state == State.EN_ROUTE and _taxi != null and _player != null:
		_taxi.global_position = _player.global_position + Vector3(2.0, 0.1, 0)
		_state = State.WAITING
		_set_door_open(true)
