extends Node
## Phase 97.1–97.2: camera-mode progression and procedural first-person actions.

var _failures: Array[String] = []


func _ready() -> void:
	await get_tree().process_frame
	_check("four_modes", PlayerController.CamMode.size() == 4, "expected first person plus three third-person views")
	_check("camera_cycle", _cycle_is_complete(), "camera cycle must visit all modes and wrap")
	_check("view_distances", _camera_distances_are_distinct(), "three third-person distances should be distinct and ordered")
	var viewmodel := Viewmodel.new()
	add_child(viewmodel)
	await get_tree().process_frame
	_check("viewmodel_action", viewmodel.play_action("point", 1.45), "point gesture should route into first-person viewmodel")
	viewmodel.update_pose(0.35, 0.0, 0.0, Vector2.ZERO, 0.0, 0.0)
	var visible_digits := false
	for digit in viewmodel._gesture_digits:
		visible_digits = visible_digits or digit.visible
	_check("middle_finger_visible", visible_digits, "raised middle finger geometry must appear during the gesture")
	_check("arm_lift", viewmodel._arm_r.position.y > viewmodel._base_arm_r.y, "gesture should lift the first-person hand")
	viewmodel.update_pose(2.0, 0.0, 0.0, Vector2.ZERO, 0.0, 0.0)
	var digits_hidden := true
	for digit in viewmodel._gesture_digits:
		digits_hidden = digits_hidden and not digit.visible
	_check("gesture_cleanup", digits_hidden and viewmodel._action_kind.is_empty(), "gesture visuals/state must reset at clip end")
	_check("punch_action", viewmodel.play_action("punch_r", 0.52), "first-person punch action should be supported")
	_check("consume_actions", viewmodel.play_action("consume_drink", 2.35) and viewmodel.play_action("consume_smoke", 1.9), "first-person consume actions should be supported")
	if _failures.is_empty():
		print("[P97] PASS — Four camera modes and first-person action viewmodel")
	else:
		print("[P97] FAIL — %d errors: %s" % [_failures.size(), str(_failures)])
	get_tree().quit(0 if _failures.is_empty() else 1)


func _cycle_is_complete() -> bool:
	var mode := 0
	var seen: Array[int] = [mode]
	for _i in 3:
		mode = PlayerController.next_camera_mode(mode)
		seen.append(mode)
	return seen == [0, 1, 2, 3] and PlayerController.next_camera_mode(mode) == 0


func _camera_distances_are_distinct() -> bool:
	var values: Array[float] = []
	for mode in range(1, 4):
		values.append(PlayerController.camera_distance_for_mode(mode))
	return values.size() == 3 and values[0] < values[1] and values[1] < values[2]


func _check(label: String, condition: bool, detail: String) -> void:
	if condition:
		return
	_failures.append("%s: %s" % [label, detail])
	print("[P97] FAIL: %s — %s" % [label, detail])
