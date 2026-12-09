extends Node
## Phase 97.4 slice: tank crew compartment and chase-view toggle.

var _failures: Array[String] = []


func _ready() -> void:
	await get_tree().process_frame
	var tank := SandboxTank.new()
	add_child(tank)
	await get_tree().physics_frame
	_check(
		"chase_default",
		(
			tank._camera_view == 0
			and tank._cam_mount.position.is_equal_approx(SandboxTank.CHASE_CAM_MOUNT_POSITION)
			and tank._hull_visual.visible
			and tank._turret.visible
		),
		"tank should preserve its existing external aim camera by default"
	)
	_check(
		"crew_compartment_controls",
		(
			tank._cockpit_root != null
			and not tank._cockpit_root.visible
			and tank._cockpit_root.get_node_or_null("OpticsPanel") != null
			and tank._cockpit_root.get_node_or_null("PeriscopeSight") != null
			and tank._cockpit_root.get_node_or_null("LeftDriveGrip") != null
		),
		"crew view should include periscope optics and driver grips"
	)
	_check(
		"cannot_toggle_unoccupied",
		tank.cycle_camera_view() == 0,
		"unoccupied tank should not change camera mode"
	)
	var driver_stub := PlayerController.new()
	tank._driver = driver_stub
	_check(
		"enter_crew_view",
		(
			tank.cycle_camera_view() == 1
			and tank._cockpit_root.visible
			and not tank._hull_visual.visible
			and not tank._turret.visible
			and tank._cam_mount.position.is_equal_approx(SandboxTank.COCKPIT_EYE_POSITION)
		),
		"V should enter the crew compartment and hide opaque exterior geometry"
	)
	_check(
		"cockpit_fov",
		is_equal_approx(tank._camera.fov, 72.0),
		"crew optics should use a restrained first-person field of view"
	)
	_check(
		"return_chase",
		(
			tank.cycle_camera_view() == 0
			and not tank._cockpit_root.visible
			and tank._hull_visual.visible
			and tank._turret.visible
			and tank._cam_mount.position.is_equal_approx(SandboxTank.CHASE_CAM_MOUNT_POSITION)
		),
		"second toggle should restore the legacy chase/aim camera and tank exterior"
	)
	tank._driver = null
	driver_stub.free()
	tank.queue_free()
	if _failures.is_empty():
		print("[P108] PASS — Tank crew compartment and chase-view toggle")
	else:
		print("[P108] FAIL — %d errors: %s" % [_failures.size(), "; ".join(_failures)])
	get_tree().quit(0 if _failures.is_empty() else 1)


func _check(label: String, condition: bool, detail: String) -> void:
	if condition:
		return
	_failures.append("%s: %s" % [label, detail])
	print("[P108] FAIL: %s — %s" % [label, detail])
