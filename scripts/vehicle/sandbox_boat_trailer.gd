class_name SandboxBoatTrailer
extends RigidBody3D
## ============================================================
## SandboxBoatTrailer — Boots-Trailer (Phase 26)
## ------------------------------------------------------------
## GTA 6 Jet-Ski-Trailer (gta.guide/ShowGamer): flaches Bett mit
## Winch-Pfosten, Boot sitzt darauf (freeze, TowService-Muster).
## Eingehängt = kinematisch (BootHaulService setzt die Pose),
## ausgehängt = freie Physik. 1 gemergtes Mesh = 1 Draw Call.
## ============================================================

var _hitched: bool = false


func _ready() -> void:
	mass = 500.0
	collision_layer = 16          # vehicle
	collision_mask = 1 | 2 | 4 | 8 | 16
	can_sleep = true
	add_to_group("boat_trailer")
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.3, 0.9, 7.0)
	shape.shape = box
	shape.position = Vector3(0, 0.55, -0.2)
	add_child(shape)
	_build_mesh()


func _build_mesh() -> void:
	var mi := MeshInstance3D.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Flaches Bett + seitliche Holme + Winch-Pfosten (+Z) + 4 Rad-Boxen.
	WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(0, 0.5, -0.4)), Vector3(2.2, 0.18, 6.2))
	WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(-1.05, 0.62, -0.4)), Vector3(0.12, 0.14, 6.2))
	WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(1.05, 0.62, -0.4)), Vector3(0.12, 0.14, 6.2))
	WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(0, 1.0, 2.6)), Vector3(0.16, 1.1, 0.16))
	WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(0, 0.45, 3.2)), Vector3(0.14, 0.14, 1.4))
	for x in [-1.0, 1.0]:
		for z in [-1.0, -2.4]:
			WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(float(x), 0.32, float(z))), Vector3(0.28, 0.64, 0.64))
	mi.mesh = st.commit()
	mi.material_override = MatLib.get_mat("gunmetal")
	add_child(mi)


## Einkuppeln: kinematisch (freeze), Service setzt die Pose.
func hitch() -> void:
	_hitched = true
	freeze = true
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO


## Abkuppeln: freie Physik, bleibt stehen.
func unhitch() -> void:
	_hitched = false
	freeze = false
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	sleeping = false


func is_hitched() -> bool:
	return _hitched
