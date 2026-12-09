extends Node
## Phase 97.4 slice: procedural motorboat helm cockpit and camera toggle.

var _failures: Array[String] = []


func _ready() -> void:
	await get_tree().process_frame
	var boat := SandboxBoat.new()
	add_child(boat)
	await get_tree().physics_frame
	_check(
		"legacy_helm_default",
		boat._camera_view == 0 and boat._camera.position.is_zero_approx(),
		"motorboat should preserve its existing helm-camera default"
	)
	_check(
		"cockpit_controls",
		(
			boat._cockpit_root != null
			and boat._cockpit_root.visible
			and boat._cockpit_root.get_node_or_null("Dashboard") != null
			and boat._cockpit_root.get_node_or_null("HelmWheel") != null
			and boat._cockpit_root.get_node_or_null("ThrottleLever") != null
		),
		"helm view should have a dashboard, steering wheel and throttle control"
	)
	_check(
		"cockpit_eye_anchor",
		boat._helm.position.is_equal_approx(Vector3(0, SandboxBoat.HULL_HEIGHT * 0.5 + 1.35, 0.6)),
		"camera should remain at the established driver eye anchor"
	)
	_check(
		"cannot_toggle_unoccupied",
		boat.cycle_camera_view() == 0,
		"unoccupied boat should not change camera mode"
	)
	var driver_stub := PlayerController.new()
	boat._driver = driver_stub
	_check(
		"chase_toggle",
		(
			boat.cycle_camera_view() == 1
			and boat._camera.position.is_equal_approx(SandboxBoat.CHASE_CAMERA_POSITION)
			and not boat._cockpit_root.visible
		),
		"V should switch to an exterior chase view while driving"
	)
	_check(
		"return_helm",
		(
			boat.cycle_camera_view() == 0
			and boat._camera.position.is_zero_approx()
			and boat._cockpit_root.visible
		),
		"second toggle should restore the original helm view and controls"
	)
	boat._driver = null
	driver_stub.free()
	boat.queue_free()
	if _failures.is_empty():
		print("[P103] PASS — Motorboat helm cockpit and camera toggle")
	else:
		print("[P103] FAIL — %d errors: %s" % [_failures.size(), "; ".join(_failures)])
	get_tree().quit(0 if _failures.is_empty() else 1)


func _check(label: String, condition: bool, detail: String) -> void:
	if condition:
		return
	_failures.append("%s: %s" % [label, detail])
	print("[P103] FAIL: %s — %s" % [label, detail])
