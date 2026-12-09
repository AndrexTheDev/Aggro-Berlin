extends Node
## Phase 97.2 regression: action and pose cleanup across camera mode changes.

var _failures: Array[String] = []


func _ready() -> void:
	await get_tree().process_frame
	var player_scene := load("res://scenes/player/player.tscn") as PackedScene
	var player := player_scene.instantiate() as PlayerController
	add_child(player)
	await get_tree().process_frame
	var viewmodel := player.get_node("CameraPivot/SpringArm3D/Camera3D/Viewmodel") as Viewmodel
	var body_mesh := player.get_node("BodyMesh") as PlayerBodyMesh
	_check(
		"first_person_default",
		player.is_first_person() and viewmodel.visible,
		"player scene should start in first person with its viewmodel visible"
	)
	_check(
		"start_gesture",
		viewmodel.play_gesture(),
		"viewmodel should accept a gesture before switching cameras"
	)
	viewmodel.update_pose(0.35, 0.0, 0.0, Vector2.ZERO, 0.0, 0.0)
	var digit_visible := false
	for digit in viewmodel._gesture_digits:
		digit_visible = digit_visible or digit.visible
	_check(
		"gesture_is_live", digit_visible, "gesture should be visibly active before the mode switch"
	)
	player.cam_mode = PlayerController.CamMode.THIRD_PERSON_STANDARD
	player._apply_cam_mode()
	var digits_hidden := true
	for digit in viewmodel._gesture_digits:
		digits_hidden = digits_hidden and not digit.visible
	_check(
		"exit_first_person_cancels",
		not viewmodel.visible and viewmodel._action_kind.is_empty() and digits_hidden,
		"leaving first person must cancel the frozen viewmodel action and hide all gesture geometry"
	)
	_check(
		"body_action_timer_cleared",
		body_mesh._action_clip_time < 0.0,
		"body rig action timer should also be reset on camera change"
	)
	player.cam_mode = PlayerController.CamMode.FIRST_PERSON
	player._apply_cam_mode()
	_check(
		"return_first_person_idle",
		(
			viewmodel.visible
			and viewmodel._action_kind.is_empty()
			and body_mesh._action_clip_time < 0.0
		),
		"returning to first person must show clean idle arms rather than resume a stale clip"
	)
	player.queue_free()
	if _failures.is_empty():
		print("[P109] PASS — First-person action cleanup across camera changes")
	else:
		print("[P109] FAIL — %d errors: %s" % [_failures.size(), "; ".join(_failures)])
	get_tree().quit(0 if _failures.is_empty() else 1)


func _check(label: String, condition: bool, detail: String) -> void:
	if condition:
		return
	_failures.append("%s: %s" % [label, detail])
	print("[P109] FAIL: %s — %s" % [label, detail])
