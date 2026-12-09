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
var _hand_r: MeshInstance3D
var _gesture_digits: Array[MeshInstance3D] = []
var _action_kind: String = ""
var _action_time: float = 0.0
var _action_duration: float = 0.0
var _action_left: bool = false
const GESTURE_HOLD_START := 0.18
const GESTURE_HOLD_END := 1.08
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
	if side > 0:
		_hand_r = hand
		_build_gesture_digits(hand)
	arm.rotation.y = side * -0.12
	return arm


## Das Viewmodel hat keine Fingerknochen; diese kleinen, eigens erzeugten
## Quader bleiben unsichtbar bis zur Geste und liefern in Ego eine lesbare
## Mittelfinger-Silhouette, ohne Fremdmodell oder Fremdanimation.
func _build_gesture_digits(hand: MeshInstance3D) -> void:
	_add_gesture_digit(hand, Vector3(0.018, 0.105, 0.018), Vector3(0.0, 0.084, -0.045))
	_add_gesture_digit(hand, Vector3(0.016, 0.025, 0.018), Vector3(-0.022, 0.036, -0.046))
	_add_gesture_digit(hand, Vector3(0.016, 0.027, 0.018), Vector3(0.022, 0.037, -0.046))
	_add_gesture_digit(hand, Vector3(0.014, 0.020, 0.017), Vector3(0.036, 0.031, -0.043))
	_add_gesture_digit(hand, Vector3(0.022, 0.018, 0.042), Vector3(-0.047, 0.015, -0.018), -0.55)


func _add_gesture_digit(hand: MeshInstance3D, size: Vector3, at: Vector3, roll: float = 0.0) -> void:
	var digit := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	digit.mesh = mesh
	digit.material_override = MatLib.get_mat("skin")
	digit.position = at
	digit.rotation.z = roll
	digit.visible = false
	hand.add_child(digit)
	_gesture_digits.append(digit)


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
	_update_action_pose(delta)


func play_action(clip: String, duration: float) -> bool:
	if clip == "point":
		_action_kind = "gesture"
	elif clip.begins_with("punch_"):
		_action_kind = "punch"
	elif clip.begins_with("kick_"):
		_action_kind = "kick"
	elif clip == "consume_drink" or clip == "consume_smoke":
		_action_kind = "consume"
	elif clip == "slide":
		_action_kind = "slide"
	else:
		return false
	_action_time = 0.0
	_action_duration = maxf(duration, 0.25)
	_action_left = clip.ends_with("_l")
	return true


func play_gesture() -> bool:
	return play_action("point", 1.45)


func cancel_action() -> void:
	_action_kind = ""
	_action_time = 0.0
	for digit in _gesture_digits:
		digit.visible = false


func _update_action_pose(delta: float) -> void:
	if _action_kind.is_empty():
		for digit in _gesture_digits:
			digit.visible = false
		return
	_action_time += delta
	if _action_time >= _action_duration:
		_action_kind = ""
		for digit in _gesture_digits:
			digit.visible = false
		return
	var progress := clampf(_action_time / _action_duration, 0.0, 1.0)
	var action_arm := _arm_l if _action_left else _arm_r
	var side_offset := 0.14 if _action_left else -0.14
	match _action_kind:
		"gesture":
			var rise := smoothstep(0.0, 0.22, progress)
			var settle := 1.0 - smoothstep(0.72, 1.0, progress)
			var weight := rise * settle
			action_arm.position += Vector3(side_offset, 0.31 * weight, -0.08 * weight)
			action_arm.rotation.x -= 0.62 * weight
			action_arm.rotation.z += (-0.30 if not _action_left else 0.30) * weight
			var show_digits := _action_time >= GESTURE_HOLD_START and _action_time <= GESTURE_HOLD_END
			for digit in _gesture_digits:
				digit.visible = show_digits and not _action_left
		"punch":
			var swing := sin(progress * PI)
			action_arm.position += Vector3(side_offset * 0.35, 0.03 * swing, -0.38 * swing)
			action_arm.rotation.x -= 0.35 * swing
		"consume":
			var lift := sin(progress * PI)
			action_arm.position += Vector3(side_offset, 0.25 * lift, -0.08 * lift)
			action_arm.rotation.x -= 0.40 * lift
		"slide":
			var brace := sin(progress * PI)
			_arm_l.position += Vector3(-0.12 * brace, -0.08 * brace, -0.16 * brace)
			_arm_r.position += Vector3(0.12 * brace, -0.08 * brace, -0.16 * brace)
			_arm_l.rotation.z -= 0.25 * brace
			_arm_r.rotation.z += 0.25 * brace
		"kick":
			pass # PlayerController supplies the synchronized boot swing value.
	if _action_kind != "gesture":
		for digit in _gesture_digits:
			digit.visible = false