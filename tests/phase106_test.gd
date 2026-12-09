extends Node
## Phase 97.4 slice: bidirectional tram driver cab and chase-view toggle.

var _failures: Array[String] = []


func _ready() -> void:
	await get_tree().process_frame
	var tram := SandboxTram.new()
	add_child(tram)
	await get_tree().physics_frame
	_check(
		"chase_default",
		(
			tram._camera_view == 0
			and tram._camera.position.is_equal_approx(SandboxTram.CHASE_CAMERA_POSITION)
			and not tram._cockpit_root.visible
		),
		"tram should preserve its existing passenger/chase view by default"
	)
	_check(
		"driver_cab_controls",
		(
			tram._cockpit_root.get_node_or_null("DriverDashboard") != null
			and tram._cockpit_root.get_node_or_null("ControlColumn") != null
			and tram._cockpit_root.get_node_or_null("BrakeHandle") != null
		),
		"cab should provide dashboard, driving control and brake handle"
	)
	_check(
		"exterior_mesh_collection",
		not tram._exterior_visuals.is_empty(),
		"all tram body visuals should be collected for cockpit occlusion control"
	)
	_check(
		"cannot_toggle_unoccupied",
		tram.cycle_camera_view() == 0,
		"unoccupied tram should not change camera mode"
	)
	var driver_stub := PlayerController.new()
	tram._driver = driver_stub
	_check(
		"enter_forward_cab",
		(
			tram.cycle_camera_view() == 1
			and tram._cockpit_root.visible
			and tram._camera_rig.position.is_equal_approx(SandboxTram.CAB_EYE_POSITION)
			and is_equal_approx(absf(tram._camera_rig.rotation.y), PI)
		),
		"V should move the view to the forward cab facing the tram's +Z direction"
	)
	for visual in tram._exterior_visuals:
		_check(
			"hide_exterior_%s" % visual.name,
			not visual.visible,
			"opaque body mesh should not cover the driver's view"
		)
	_check(
		"return_chase",
		(
			tram.cycle_camera_view() == 0
			and not tram._cockpit_root.visible
			and tram._camera.position.is_equal_approx(SandboxTram.CHASE_CAMERA_POSITION)
		),
		"second toggle should restore the established chase camera"
	)
	tram._driver = null
	driver_stub.free()
	tram.queue_free()
	if _failures.is_empty():
		print("[P106] PASS — Tram driver cab and chase-view toggle")
	else:
		print("[P106] FAIL — %d errors: %s" % [_failures.size(), "; ".join(_failures)])
	get_tree().quit(0 if _failures.is_empty() else 1)


func _check(label: String, condition: bool, detail: String) -> void:
	if condition:
		return
	_failures.append("%s: %s" % [label, detail])
	print("[P106] FAIL: %s — %s" % [label, detail])
