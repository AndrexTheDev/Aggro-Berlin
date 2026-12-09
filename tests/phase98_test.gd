extends Node
## Phase 97.3: contextual hood-slide eligibility and vehicle-local arc.

var _failures: Array[String] = []


func _ready() -> void:
	await get_tree().process_frame
	var vehicle := SandboxVehicle.new()
	vehicle.vehicle_id = "sedan_sport"
	add_child(vehicle)
	var runner := CharacterBody3D.new()
	runner.position = Vector3(0.0, 0.0, -2.5)
	runner.velocity = Vector3(0.0, 0.0, 3.5)
	add_child(runner)
	await get_tree().physics_frame
	var path := vehicle.get_hood_slide_path(runner)
	_check("front_sprint_eligible", not path.is_empty(), "straight sprint approach at the hood should produce a traversal path")
	if not path.is_empty():
		var from: Vector3 = path["from"]
		var control: Vector3 = path["control"]
		var to: Vector3 = path["to"]
		_check("vehicle_local_path", from.distance_to(vehicle.to_local(runner.global_position)) < 0.001, "path start must be vehicle-local")
		_check("hump_clearance", control.y > from.y + 1.5 and to.x > 1.0, "arc must rise above the hood and exit beside the front")
		_check("bounded_duration", float(path["duration"]) >= 0.5 and float(path["duration"]) <= 1.2, "traversal duration must stay short and bounded")
	runner.velocity = Vector3.ZERO
	_check("no_walk_trigger", vehicle.get_hood_slide_path(runner).is_empty(), "walking or idle must not trigger a slide")
	runner.velocity = Vector3(3.5, 0.0, 0.0)
	_check("no_side_trigger", vehicle.get_hood_slide_path(runner).is_empty(), "sideways approach must be rejected")
	runner.velocity = Vector3(0.0, 0.0, 3.5)
	runner.position = Vector3(1.1, 0.0, -2.5)
	_check("no_offset_trigger", vehicle.get_hood_slide_path(runner).is_empty(), "approach outside the centered hood lane must be rejected")
	vehicle.linear_velocity = Vector3(0.0, 0.0, 3.0)
	runner.position = Vector3(0.0, 0.0, -2.5)
	_check("moving_vehicle_rejected", vehicle.get_hood_slide_path(runner).is_empty(), "moving vehicles must not permit a scripted traversal")
	vehicle.linear_velocity = Vector3.ZERO
	vehicle.vehicle_id = "bus_test"
	runner.velocity = Vector3(0.0, 0.0, 3.5)
	_check("no_hood_vehicle_rejected", vehicle.get_hood_slide_path(runner).is_empty(), "bus-like vehicle types without the passenger-car hood profile must be rejected")
	var viewmodel := Viewmodel.new()
	add_child(viewmodel)
	await get_tree().process_frame
	_check("first_person_slide_action", viewmodel.play_action("slide", 0.82), "slide should have an Ego-viewmodel action")
	viewmodel.update_pose(0.2, 0.0, 0.0, Vector2.ZERO, 0.0, 0.0)
	_check("slide_brace_pose", viewmodel._arm_l.position.x < viewmodel._base_arm_l.x and viewmodel._arm_r.position.x > viewmodel._base_arm_r.x, "hands should brace outward during the slide")
	if _failures.is_empty():
		print("[P98] PASS — Hood-slide context, direction, and vehicle-relative path")
	else:
		print("[P98] FAIL — %d errors: %s" % [_failures.size(), str(_failures)])
	vehicle.queue_free()
	runner.queue_free()
	get_tree().quit(0 if _failures.is_empty() else 1)


func _check(label: String, condition: bool, detail: String) -> void:
	if condition:
		return
	_failures.append("%s: %s" % [label, detail])
	print("[P98] FAIL: %s — %s" % [label, detail])
