class_name Viewmodel
extends Node3D
## ============================================================
## Viewmodel — Prozedurale Ego-Hände/Arme + Tritt-Bein
## ------------------------------------------------------------
## PERFORMANCE:
##  * 100 % mathematische Pose (Sinus-Bob, Sway-Lerp, Tritt-Kurve).
##    Keine AnimationPlayer, keine GLTF-Imports, ~0 MB Asset-RAM.
##  * Meshes einmalig im _ready() gebaut und gecacht; pro Frame nur
##    Transform-Updates (billigste Operation der Engine).
##  * Nur in Ego-Perspektive sichtbar (Third Person: visible=false).
## ============================================================

var _arm_l: Node3D
var _arm_r: Node3D
var _boot: Node3D
var _base_arm_l: Vector3 = Vector3(-0.22, -0.24, -0.42)
var _base_arm_r: Vector3 = Vector3(0.22, -0.24, -0.42)
var _base_boot: Vector3 = Vector3(0.12, -0.55, -0.35)
var _t: float = 0.0


func _ready() -> void:
	# Arme: simple Box-Primitive mit Jacken- + Haut-Material.
	_arm_l = _make_arm(-1)
	_arm_r = _make_arm(1)
	_arm_l.position = _base_arm_l
	_arm_r.position = _base_arm_r
	add_child(_arm_l)
	add_child(_arm_r)
	# Tritt-Stiefel (nur während Tritt-Animation sichtbar).
	_boot = Node3D.new()
	var boot_mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.13, 0.12, 0.34)
	boot_mesh.mesh = bm
	boot_mesh.material_override = MatLib.get_mat("boots")
	_boot.add_child(boot_mesh)
	_boot.position = _base_boot
	_boot.visible = false
	add_child(_boot)


func _make_arm(side: int) -> Node3D:
	var arm := Node3D.new()
	var sleeve := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(0.09, 0.09, 0.30)
	sleeve.mesh = sm
	sleeve.material_override = MatLib.get_mat("jacket")
	sleeve.position = Vector3(0, 0, 0.10)
	sleeve.rotation.x = 0.35
	arm.add_child(sleeve)
	var hand := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(0.08, 0.07, 0.12)
	hand.mesh = hm
	hand.material_override = MatLib.get_mat("skin")
	hand.position = Vector3(0, 0.035, -0.08)
	arm.add_child(hand)
	arm.rotation.y = side * -0.12
	return arm


## Wird jeden Frame vom PlayerController aufgerufen (eine Funktion, kein Signal-Overhead).
func update_pose(delta: float, bob_phase: float, bob_weight: float, sway: Vector2, kick: float, h_speed: float) -> void:
	_t += delta
	# Idle-Atmung (sehr subtil) + Lauf-Bob.
	var breathe := sin(_t * 1.7) * 0.004
	var bob_y := sin(bob_phase * 2.0) * 0.02 * bob_weight
	var bob_x := cos(bob_phase) * 0.012 * bob_weight
	# Arme: Sway + Bob + Atmung.
	_arm_l.position = _base_arm_l + Vector3(bob_x - sway.x, bob_y + breathe - sway.y, 0.0)
	_arm_r.position = _base_arm_r + Vector3(bob_x - sway.x, bob_y + breathe - sway.y, 0.0)
	_arm_l.rotation.z = sway.x * 2.0
	_arm_r.rotation.z = sway.x * 2.0
	_arm_l.rotation.x = -sway.y * 2.0
	_arm_r.rotation.x = -sway.y * 2.0
	# Tritt: Stiefel schwingt nach vorne (Sinus-Kurve 0->1->0).
	if kick > 0.0:
		_boot.visible = true
		var k := sin(kick * PI)
		_boot.position = _base_boot + Vector3(0.0, k * 0.35, -k * 0.55)
		_boot.rotation.x = -k * 0.9
		# Arme reißen beim Tritt leicht nach hinten.
		_arm_l.position.z += k * 0.06
		_arm_r.position.z += k * 0.06
	else:
		_boot.visible = false