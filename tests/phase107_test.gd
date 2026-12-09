extends Node
## Phase 97.4 slice: BVG transit-bus passenger cabin and ride-camera toggle.

var _failures: Array[String] = []


func _ready() -> void:
	await get_tree().process_frame
	var transit := TransitBus.new()
	add_child(transit)
	await get_tree().physics_frame
	_check(
		"two_bus_lines_built",
		transit._buses.size() == 2,
		"both existing BVG routes should keep their buses"
	)
	var bus_node := transit.get_bus("M41")
	_check(
		"cabin_nodes",
		(
			bus_node != null
			and bus_node.get_node_or_null("PassengerCabin") != null
			and bus_node.get_node_or_null("PassengerCabin/PassengerSeats") != null
			and bus_node.get_node_or_null("PassengerCabin/GrabRails") != null
		),
		"bus should have a low-draw-call passenger cabin with seats and grab rails"
	)
	_check(
		"ride_cameras",
		(
			bus_node.get_node_or_null("PassengerCabinCamera") != null
			and bus_node.get_node_or_null("RideChaseCamera") != null
		),
		"bus should provide interior and exterior passenger camera anchors"
	)
	transit._set_ride_view("M41", true)
	_check(
		"interior_view",
		(
			bus_node.get_node("PassengerCabin").visible
			and not bus_node.get_node("ExteriorBody").visible
			and not bus_node.get_node("ExteriorWindows").visible
		),
		"interior view should show the cabin and remove opaque outer body surfaces"
	)
	transit._set_ride_view("M41", false)
	_check(
		"exterior_view",
		(
			not bus_node.get_node("PassengerCabin").visible
			and bus_node.get_node("ExteriorBody").visible
			and bus_node.get_node("ExteriorWindows").visible
		),
		"chase view should restore bus exterior surfaces"
	)
	transit._riding = "M41"
	var toggle := InputEventAction.new()
	toggle.action = "camera_toggle"
	toggle.pressed = true
	transit._unhandled_input(toggle)
	_check(
		"camera_toggle_input",
		transit._ride_cabin_view and bus_node.get_node("PassengerCabin").visible,
		"V should toggle the passenger's view while riding"
	)
	transit._riding = ""
	transit.queue_free()
	if _failures.is_empty():
		print("[P107] PASS — BVG bus passenger cabin and ride-camera toggle")
	else:
		print("[P107] FAIL — %d errors: %s" % [_failures.size(), "; ".join(_failures)])
	get_tree().quit(0 if _failures.is_empty() else 1)


func _check(label: String, condition: bool, detail: String) -> void:
	if condition:
		return
	_failures.append("%s: %s" % [label, detail])
	print("[P107] FAIL: %s — %s" % [label, detail])
