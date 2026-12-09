extends Node
## Phase 97.4 slice: lightweight aircraft cockpit and chase-view toggle.

var _failures: Array[String] = []


func _ready() -> void:
	await get_tree().process_frame
	var plane := SandboxPlane.new()
	add_child(plane)
	await get_tree().physics_frame
	_check(
		"chase_default",
		(
			plane._camera_view == 0
			and plane._camera.position.is_equal_approx(SandboxPlane.CHASE_CAMERA_POSITION)
			and plane._model_visual.visible
		),
		"aircraft should retain its existing exterior chase view by default"
	)
	_check(
		"cockpit_assets",
		(
			plane._cockpit_root != null
			and not plane._cockpit_root.visible
			and plane._cockpit_root.get_node_or_null("InstrumentPanel") != null
			and plane._cockpit_root.get_node_or_null("ControlYoke") != null
		),
		"procedural cockpit should provide an instrument panel and pilot yoke"
	)
	_check(
		"cockpit_eye_anchor",
		SandboxPlane.COCKPIT_EYE_POSITION.is_equal_approx(Vector3(0.0, 0.52, -1.25)),
		"pilot eye anchor should be inside the fuselage forward of the center of mass"
	)
	_check(
		"cannot_toggle_unoccupied",
		plane.cycle_camera_view() == 0,
		"unoccupied aircraft should not change camera mode"
	)
	var pilot_stub := PlayerController.new()
	plane._driver = pilot_stub
	_check(
		"enter_cockpit",
		(
			plane.cycle_camera_view() == 1
			and plane._cockpit_root.visible
			and not plane._model_visual.visible
			and plane._camera_rig.position.is_equal_approx(SandboxPlane.COCKPIT_EYE_POSITION)
		),
		"V should enter the cockpit, show its controls and hide the opaque exterior mesh"
	)
	_check(
		"return_chase",
		(
			plane.cycle_camera_view() == 0
			and not plane._cockpit_root.visible
			and plane._model_visual.visible
			and plane._camera.position.is_equal_approx(SandboxPlane.CHASE_CAMERA_POSITION)
		),
		"second toggle should restore the original chase camera and exterior"
	)
	plane._driver = null
	pilot_stub.free()
	plane.queue_free()
	if _failures.is_empty():
		print("[P104] PASS — Aircraft cockpit and chase-view toggle")
	else:
		print("[P104] FAIL — %d errors: %s" % [_failures.size(), "; ".join(_failures)])
	get_tree().quit(0 if _failures.is_empty() else 1)


func _check(label: String, condition: bool, detail: String) -> void:
	if condition:
		return
	_failures.append("%s: %s" % [label, detail])
	print("[P104] FAIL: %s — %s" % [label, detail])
