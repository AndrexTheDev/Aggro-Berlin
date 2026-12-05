class_name FlightSchoolSign
extends StaticBody3D
## ============================================================
## FlightSchoolSign — E-interagierbares Flugschul-Schild (Phase 17).
## Der PhysicsGrabber raycastet darauf und ruft on_interact().
## ============================================================


func _init() -> void:
	collision_layer = 32
	collision_mask = 0


func _ready() -> void:
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.6, 2.2, 0.3)
	col.shape = bs
	col.position = Vector3(0, 1.1, 0)
	add_child(col)
	# Schild-Visual (prozedural, kein Asset).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(0, 1.6, 0)), Vector3(1.6, 1.0, 0.15))
	WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(0, 0.5, 0)), Vector3(0.15, 1.2, 0.15))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = MatLib.get_mat("poi_yellow")
	add_child(mi)


func on_interact(_player: Node) -> void:
	var fs := get_tree().get_first_node_in_group("flight_school")
	if fs != null and fs.has_method("interact"):
		fs.call("interact")


func get_interact_hint() -> String:
	return "[E] Flugschule (Rundflug / Präzisionssprung)"
