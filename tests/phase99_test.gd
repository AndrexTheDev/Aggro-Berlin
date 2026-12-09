extends Node
## Phase 97.4 slice: first passenger-car cockpit camera and procedural cabin.

var _failures: Array[String] = []


func _ready() -> void:
	await get_tree().process_frame
	var car := SandboxVehicle.new()
	car.vehicle_id = "sedan_sport"
	add_child(car)
	await get_tree().physics_frame
	_check(
		"passenger_cockpit_created",
		car._interior_root != null and car._interior_root.get_child_count() >= 9,
		"passenger car should build a lightweight procedural cabin"
	)
	_check(
		"chase_default",
		car._camera_view == 0 and car._chassis_mi.visible and not car._interior_root.visible,
		"vehicle should begin in chase view with exterior visible"
	)
	var driver_stub := PlayerController.new()
	car._driver = driver_stub
	_check(
		"cockpit_cycle",
		car.cycle_camera_view() == 1,
		"camera cycle should enter cockpit while driven"
	)
	_check(
		"cockpit_presentation",
		(
			car._interior_root.visible
			and not car._chassis_mi.visible
			and car._camera.position.is_zero_approx()
			and is_equal_approx(car._camera.rotation.y, PI)
		),
		"cockpit view should show cabin geometry, seat-level camera, and face the vehicle front"
	)
	_check(
		"return_to_chase",
		car.cycle_camera_view() == 0 and not car._interior_root.visible and car._chassis_mi.visible,
		"second toggle should restore chase view and exterior"
	)
	var bus := SandboxVehicle.new()
	bus.vehicle_id = "city_bus"
	add_child(bus)
	await get_tree().physics_frame
	bus._driver = driver_stub
	_check(
		"transit_bus_excluded",
		bus._interior_root == null and bus.cycle_camera_view() == 0,
		"dedicated transit bus should use its separate passenger cabin"
	)
	var van := SandboxVehicle.new()
	van.vehicle_id = "van_service"
	add_child(van)
	await get_tree().physics_frame
	van._driver = driver_stub
	_check(
		"van_cockpit_created",
		(
			van._interior_root != null
			and van._interior_root.get_node_or_null("UtilityRadio") != null
			and van._interior_root.get_node_or_null("GearSelector") != null
		),
		"road van should have a purpose-built utility cockpit, not be excluded"
	)
	_check(
		"van_cockpit_view",
		(
			van.cycle_camera_view() == 1
			and van._interior_root.visible
			and van._camera_rig.position.is_equal_approx(Vector3(-0.38, 1.42, -0.08))
		),
		"van eye anchor should be raised for the taller cab"
	)
	var truck := SandboxVehicle.new()
	truck.vehicle_id = "tow_job"
	add_child(truck)
	await get_tree().physics_frame
	_check(
		"truck_utility_cab",
		(
			truck._interior_root != null
			and truck._interior_root.get_node_or_null("GearSelector") != null
		),
		"tow truck should also receive utility-cab controls"
	)
	if _failures.is_empty():
		print("[P99] PASS — Passenger-car cockpit and camera toggle")
	else:
		print("[P99] FAIL — %d errors: %s" % [_failures.size(), "; ".join(_failures)])
	car._driver = null
	bus._driver = null
	van._driver = null
	truck._driver = null
	driver_stub.free()
	car.queue_free()
	bus.queue_free()
	van.queue_free()
	truck.queue_free()
	get_tree().quit(0 if _failures.is_empty() else 1)


func _check(label: String, condition: bool, detail: String) -> void:
	if condition:
		return
	_failures.append("%s: %s" % [label, detail])
	print("[P99] FAIL: %s — %s" % [label, detail])
