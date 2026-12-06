class_name SandboxTrailer
extends RigidBody3D
## ============================================================
## SandboxTrailer — Cargo-Anhänger, neue Fahrzeuggattung (Phase 25)
## ------------------------------------------------------------
## GTA Tow Hitch (Game8/Games Wiki): Anhänger rückwärts an den
## Wagen hängen (auto-connect), folgt kinematisch, Abhängen auch
## während der Fahrt. Kein Joint-Solver: eingehängt = freeze
## (TowService-Muster), ausgehängt = freie Physik (bleibt stehen).
## ------------------------------------------------------------
## PERFORMANCE: 1 gemergtes Mesh (Ladefläche + Deichsel + 4 Räder)
## + 1 Fracht-Box = 2 Draw Calls, 1 Box-Shape. Schläft ausgehängt.
## ============================================================

var cargo_color: Color = Color(0.75, 0.55, 0.2)
var _hitched: bool = false


func _ready() -> void:
	mass = 600.0
	collision_layer = 16          # vehicle
	collision_mask = 1 | 2 | 4 | 8 | 16
	can_sleep = true
	add_to_group("trailer")
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.3, 1.7, 5.6)
	shape.shape = box
	shape.position = Vector3(0, 0.95, -0.2)
	add_child(shape)
	_build_mesh()


func _build_mesh() -> void:
	# Chassis: Ladefläche + Bordwände + Deichsel (+Z) + 4 Rad-Boxen.
	var mi := MeshInstance3D.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(0, 0.62, -0.5)), Vector3(2.2, 0.25, 4.2))
	WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(-1.05, 1.0, -0.5)), Vector3(0.12, 0.55, 4.2))
	WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(1.05, 1.0, -0.5)), Vector3(0.12, 0.55, 4.2))
	WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(0, 1.0, -2.55)), Vector3(2.2, 0.55, 0.12))
	WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(0, 0.5, 2.1)), Vector3(0.16, 0.16, 1.6))
	for x in [-1.0, 1.0]:
		for z in [-0.2, -1.6]:
			WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(float(x), 0.35, float(z))), Vector3(0.3, 0.7, 0.7))
	mi.mesh = st.commit()
	mi.material_override = MatLib.get_mat("gunmetal")
	add_child(mi)
	# Fracht-Kiste (1 Box, eigene Farbe — Markierung für den Job).
	var cargo := MeshInstance3D.new()
	var cst := SurfaceTool.new()
	cst.begin(Mesh.PRIMITIVE_TRIANGLES)
	WorldStreamer._append_box(cst, Transform3D(Basis(), Vector3(0, 1.25, -0.6)), Vector3(1.7, 0.9, 3.0))
	cargo.mesh = cst.commit()
	# Phase 49 (HL2-Finish): lackiertes Blech (Frachtkiste).
	var cm := StandardMaterial3D.new()
	cm.albedo_color = cargo_color
	cm.metallic = 0.3
	cm.roughness = 0.55
	cargo.material_override = cm
	add_child(cargo)


## Einkuppeln: kinematisch (freeze), TrailerService setzt die Pose.
func hitch() -> void:
	_hitched = true
	freeze = true
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO


## Abkuppeln (auch während der Fahrt): freie Physik, bleibt stehen.
func unhitch() -> void:
	_hitched = false
	freeze = false
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	sleeping = false


func is_hitched() -> bool:
	return _hitched
