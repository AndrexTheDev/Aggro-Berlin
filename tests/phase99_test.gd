extends Node
## Phase 97.4 slice: first passenger-car cockpit camera and procedural cabin.

var _failures: Array[String] = []


func _ready() -> void:
	await get_tree().process_frame
	var car := SandboxVehicle.new()
	car.vehicle_id = "sedan_sport"
	add_child(car)
	await get_tree().physics_frame
	_check("passenger_cockpit_created", car._interior_root != null and car._interior_root.get_child_count() >= 9, "passenger car should build a lightweight procedural cabin")
	_check("chase_default", car._camera_view == 0 and car._chassis_mi.visible and not car._interior_root.visible, "vehicle should begin in chase view with exterior visible")
	var driver_stub := PlayerController.new()
	car._driver = driver_stub
	_check("cockpit_cycle", car.cycle_camera_view() == 1, "camera cycle should enter cockpit while driven")
	_check("cockpit_presentation", car._interior_root.visible and not car._chassis_mi.visible and car._camera.position.is_zero_approx() and is_equal_approx(car._camera.rotation.y, PI), "cockpit view should show cabin geometry, seat-level camera, and face the vehicle front")
	_check("return_to_chase", car.cycle_camera_view() == 0 and not car._interior_root.visible and car._chassis_mi.visible, "second toggle should restore chase view and exterior")
	var bus := SandboxVehicle.new()
	bus.vehicle_id = "city_bus"
	add_child(bus)
	await get_tree().physics_frame
	bus._driver = driver_stub
	_check("non_passenger_excluded", bus._interior_root == null and bus.cycle_camera_view() == 0, "commercial bus must not receive the passenger-car cabin implementation")
	if _failures.is_empty():
		print("[P99] PASS — Passenger-car cockpit and camera toggle")
	else:
		print("[P99] FAIL — %d errors: %s" % [_failures.size(), "; ".join(_failures)])
	car._driver = null
	bus._driver = null
	driver_stub.free()
	car.queue_free()
	bus.queue_free()
	get_tree().quit(0 if _failures.is_empty() else 1)


func _check(label: String, condition: bool, detail: String) -> void:
	if condition:
		return
	_failures.append("%s: %s" % [label, detail])
	print("[P99] FAIL: %s — %s" % [label, detail])
