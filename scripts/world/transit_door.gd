class_name TransitDoor
extends StaticBody3D
## ============================================================
## TransitDoor — E-interagierbarer Zug-Einstieg (Phase 10).
## Nur aktiv wenn der Zug hält (collision_layer 32), sonst 0.
## Der PhysicsGrabber raycastet darauf und ruft on_interact().
## ============================================================

var line_id: String = ""
var bus: bool = false   # Phase 16: Bus statt Zug (kürzere Tür)
var taxi: bool = false  # Phase 16: Taxi-Einstieg (eigene Gruppe)


func _init() -> void:
	collision_layer = 0
	collision_mask = 0


func _ready() -> void:
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	if taxi:
		bs.size = Vector3(2.2, 1.6, 4.4)
		col.position = Vector3(0, 0.9, 0)
	else:
		bs.size = Vector3(9.0, 2.8, 2.6) if bus else Vector3(20.0, 3.2, 3.0)
		col.position = Vector3(0, 1.5 if bus else 1.7, 0)
	col.shape = bs
	add_child(col)


func set_open(open: bool) -> void:
	collision_layer = 32 if open else 0


func on_interact(_player: Node) -> void:
	var grp := "transit_system"
	if taxi:
		grp = "taxi_service"
	elif bus:
		grp = "transit_bus"
	var ts := get_tree().get_first_node_in_group(grp)
	if ts != null and ts.has_method("board"):
		ts.call("board", line_id)


func get_interact_hint() -> String:
	return "[E] Einsteigen (%s)" % line_id
