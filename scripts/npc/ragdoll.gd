class_name Ragdoll
extends Node3D
## ============================================================
## Ragdoll — 10-Bone Active Ragdoll (Phase 2), gepoolt (max 25).
## ------------------------------------------------------------
## PERFORMANCE:
##  * 10 RigidBody3D + 9 Generic6DOFJoint3D, FLACHE Hierarchie
##    (Bodies nicht parent-child, sonst Doppel-Simulation).
##  * Box-Collider (convex), keine Concave-Trimesh-Collider.
##  * Bones kollidieren NUR mit Welt (mask=1), nicht untereinander
##    -> kein Self-Collision-Jitter, weniger Contact-Pairs.
##  * can_sleep + Jolt-Sleeping: liegende Ragdolls kosten 0 % CPU.
##  * LOD >25 m: Gore gibt den Ragdoll in den Pool zurück (freeze,
##    layer=0) und stellt die Pose als reine Bone-Animation dar.
##  * Meshes aus HumanoidRig-Cache geteilt -> 0 zusätzlicher VRAM.
## ============================================================

const BONE_ORDER := ["body", "head", "arm_l", "forearm_l", "arm_r", "forearm_r", "thigh_l", "shin_l", "thigh_r", "shin_r"]

# name, parent, bind_pos(kumulativ), collider_size, mesh_offset, mass, swing, twist
const SPECS := [
	{"n": "body", "p": "", "pos": Vector3(0, 0.95, 0), "size": Vector3(0.42, 0.60, 0.24), "off": Vector3(0, 0.30, 0), "mass": 30.0, "swing": 0.0, "twist": 0.0},
	{"n": "head", "p": "body", "pos": Vector3(0, 1.55, 0), "size": Vector3(0.22, 0.26, 0.22), "off": Vector3(0, 0.15, 0), "mass": 6.0, "swing": 0.5, "twist": 0.4, "joff": Vector3(0, 0.60, 0)},
	{"n": "arm_l", "p": "body", "pos": Vector3(-0.28, 1.45, 0), "size": Vector3(0.11, 0.30, 0.11), "off": Vector3(0, -0.15, 0), "mass": 4.0, "swing": 1.2, "twist": 0.6, "joff": Vector3(-0.28, 0.50, 0)},
	{"n": "forearm_l", "p": "arm_l", "pos": Vector3(-0.28, 1.15, 0), "size": Vector3(0.10, 0.28, 0.10), "off": Vector3(0, -0.14, 0), "mass": 3.0, "swing": 0.9, "twist": 0.2, "joff": Vector3(0, -0.30, 0)},
	{"n": "arm_r", "p": "body", "pos": Vector3(0.28, 1.45, 0), "size": Vector3(0.11, 0.30, 0.11), "off": Vector3(0, -0.15, 0), "mass": 4.0, "swing": 1.2, "twist": 0.6, "joff": Vector3(0.28, 0.50, 0)},
	{"n": "forearm_r", "p": "arm_r", "pos": Vector3(0.28, 1.15, 0), "size": Vector3(0.10, 0.28, 0.10), "off": Vector3(0, -0.14, 0), "mass": 3.0, "swing": 0.9, "twist": 0.2, "joff": Vector3(0, -0.30, 0)},
	{"n": "thigh_l", "p": "body", "pos": Vector3(-0.12, 0.95, 0), "size": Vector3(0.14, 0.44, 0.14), "off": Vector3(0, -0.22, 0), "mass": 10.0, "swing": 0.9, "twist": 0.4, "joff": Vector3(-0.12, 0, 0)},
	{"n": "shin_l", "p": "thigh_l", "pos": Vector3(-0.12, 0.51, 0), "size": Vector3(0.13, 0.46, 0.13), "off": Vector3(0, -0.23, 0), "mass": 6.0, "swing": 0.7, "twist": 0.15, "joff": Vector3(0, -0.44, 0)},
	{"n": "thigh_r", "p": "body", "pos": Vector3(0.12, 0.95, 0), "size": Vector3(0.14, 0.44, 0.14), "off": Vector3(0, -0.22, 0), "mass": 10.0, "swing": 0.9, "twist": 0.4, "joff": Vector3(0.12, 0, 0)},
	{"n": "shin_r", "p": "thigh_r", "pos": Vector3(0.12, 0.51, 0), "size": Vector3(0.13, 0.46, 0.13), "off": Vector3(0, -0.23, 0), "mass": 6.0, "swing": 0.7, "twist": 0.15, "joff": Vector3(0, -0.44, 0)},
]

var bones: Dictionary = {}    # name -> RigidBody3D
var active: bool = false


func _ready() -> void:
	_build()


func _build() -> void:
	var base_mat := MatLib.get_mat("humanoid")
	for spec in SPECS:
		var n: String = spec["n"]
		var body := RigidBody3D.new()
		body.name = n
		body.position = spec["pos"]
		body.mass = spec["mass"]
		body.collision_layer = 4       # Props-Layer: Spieler kann Leichen treten/schubsen
		body.collision_mask = 1        # nur Welt, KEINE Self-Collision
		body.can_sleep = true
		body.linear_damp = 0.15
		body.angular_damp = 0.45
		body.physics_material_override = PhysicsMatLib.get_material("flesh")
		body.freeze = true
		body.sleeping = true
		add_child(body)
		var mi := MeshInstance3D.new()
		mi.mesh = HumanoidRig.get_limb_mesh(n)
		mi.material_override = base_mat
		mi.position = spec["off"]
		body.add_child(mi)
		var col := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = spec["size"]
		col.shape = bs
		col.position = spec["off"]
		body.add_child(col)
		bones[n] = body
	# Gelenke: Kind des Eltern-Bone, verankert am Child-Pivot.
	for spec in SPECS:
		var parent_name: String = spec["p"]
		if parent_name == "":
			continue
		var j := Generic6DOFJoint3D.new()
		j.name = "j_" + spec["n"]
		bones[parent_name].add_child(j)
		j.position = spec["joff"]
		j.node_a = NodePath("..")
		j.node_b = NodePath("../../" + spec["n"])
		_configure_joint(j, spec["swing"], spec["twist"])


func _configure_joint(j: Generic6DOFJoint3D, swing: float, twist: float) -> void:
	# Linear komplett verriegeln (Gelenk hält die Knochen zusammen).
	for axis in ["x", "y", "z"]:
		j.call("set_flag_" + axis, Generic6DOFJoint3D.FLAG_ENABLE_LINEAR_LIMIT, true)
		j.call("set_param_" + axis, Generic6DOFJoint3D.PARAM_LINEAR_LOWER_LIMIT, 0.0)
		j.call("set_param_" + axis, Generic6DOFJoint3D.PARAM_LINEAR_UPPER_LIMIT, 0.0)
	# Angular: Swing auf X/Z, Twist auf Y, gedämpft gegen Zittern.
	j.set_flag_x(Generic6DOFJoint3D.FLAG_ENABLE_ANGULAR_LIMIT, true)
	j.set_flag_y(Generic6DOFJoint3D.FLAG_ENABLE_ANGULAR_LIMIT, true)
	j.set_flag_z(Generic6DOFJoint3D.FLAG_ENABLE_ANGULAR_LIMIT, true)
	j.set_param_x(Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT, -swing)
	j.set_param_x(Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT, swing)
	j.set_param_y(Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT, -twist)
	j.set_param_y(Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT, twist)
	j.set_param_z(Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT, -swing)
	j.set_param_z(Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT, swing)
	# Hinweis: Jolt unterstützt keine Gelenk-Winkeldämpfung; die Dämpfung
	# läuft stattdessen über angular_damp der Bodies (0.3, oben gesetzt).


## Pose vom animierten Rig übernehmen (Tod / LOD-Wechsel zurück in die Nähe).
func sync_from_rig(rig: HumanoidRig) -> void:
	for n in BONE_ORDER:
		bones[n].global_transform = rig.bones[n].global_transform
		bones[n].linear_velocity = Vector3.ZERO
		bones[n].angular_velocity = Vector3.ZERO


## Pose zurück ins Rig schreiben (LOD >25 m: nahtloser Wechsel zu Bone-Anim).
func copy_to_rig(rig: HumanoidRig) -> void:
	for n in BONE_ORDER:
		rig.bones[n].global_transform = bones[n].global_transform


func activate() -> void:
	active = true
	visible = true
	for n in BONE_ORDER:
		var b: RigidBody3D = bones[n]
		b.freeze = false
		b.collision_layer = 4
		b.collision_mask = 1
		b.sleeping = false


func deactivate() -> void:
	active = false
	visible = false
	for n in BONE_ORDER:
		var b: RigidBody3D = bones[n]
		b.freeze = true
		b.collision_layer = 0
		b.collision_mask = 0
		b.sleeping = true


## Impuls am nächstgelegenen Bone (Treffer/Explosion).
func apply_impulse_at(hit_pos: Vector3, impulse: Vector3) -> void:
	var best: RigidBody3D = null
	var best_d := 1e9
	for n in BONE_ORDER:
		var b: RigidBody3D = bones[n]
		var d := b.global_position.distance_squared_to(hit_pos)
		if d < best_d:
			best_d = d
			best = b
	if best != null:
		best.apply_impulse(impulse, hit_pos - best.global_position)
