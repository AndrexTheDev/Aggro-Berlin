extends Node
## Phase 97.4 slice: first-person rider cockpit for SandboxBike.

var _failures: Array[String] = []


func _ready() -> void:
	await get_tree().process_frame
	var bike := SandboxBike.new()
	bike.vehicle_id = "kiez_bike"
	add_child(bike)
	await get_tree().physics_frame
	_check("chase_default", bike._camera_view == 0 and not bike._cockpit_root.visible, "motorcycle should keep its existing chase camera by default")
	_check("cockpit_instruments", bike._speed_display != null and bike._cockpit_root.get_child_count() >= 4, "procedural rider view should include handlebar grips and a live speed display")
	var driver_stub := PlayerController.new()
	bike._driver = driver_stub
	_check("enter_rider_view", bike.cycle_camera_view() == 1 and bike._cockpit_root.visible, "camera toggle should enter motorcycle cockpit while driven")
	_check("rider_eye_anchor", bike._camera.position.is_zero_approx() and bike._camera_rig.position.is_equal_approx(Vector3(0, 1.48, 0.2)), "cockpit camera should sit at the rider eye position")
	_check("forward_view", is_equal_approx(bike._camera.rotation.y, 0.0), "rider camera should face the motorcycle's forward axis")
	_check("return_chase", bike.cycle_camera_view() == 0 and not bike._cockpit_root.visible and bike._camera.position.is_equal_approx(bike._chase_camera_position), "second toggle should restore the original chase rig")
	bike._driver = null
	driver_stub.free()
	bike.queue_free()
	if _failures.is_empty():
		print("[P102] PASS — Motorcycle rider cockpit and chase-view toggle")
	else:
		print("[P102] FAIL — %d errors: %s" % [_failures.size(), "; ".join(_failures)])
	get_tree().quit(0 if _failures.is_empty() else 1)


func _check(label: String, condition: bool, detail: String) -> void:
	if condition:
		return
	_failures.append("%s: %s" % [label, detail])
	print("[P102] FAIL: %s — %s" % [label, detail])
