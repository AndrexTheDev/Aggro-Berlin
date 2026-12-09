extends Node
## Phase 97.4 slice: helicopter cockpit and chase-view toggle.

var _failures: Array[String] = []


func _ready() -> void:
	await get_tree().process_frame
	var heli := SandboxHeli.new()
	add_child(heli)
	await get_tree().physics_frame
	_check(
		"chase_default",
		(
			heli._camera_view == 0
			and heli._camera.position.is_equal_approx(SandboxHeli.CHASE_CAMERA_POSITION)
			and heli._model_visual.visible
		),
		"helicopter should preserve its existing exterior chase view by default"
	)
	_check(
		"cockpit_controls",
		(
			heli._cockpit_root != null
			and not heli._cockpit_root.visible
			and heli._cockpit_root.get_node_or_null("InstrumentPanel") != null
			and heli._cockpit_root.get_node_or_null("CyclicStick") != null
			and heli._cockpit_root.get_node_or_null("CollectiveLever") != null
		),
		"pilot cockpit should include instrument panel, cyclic and collective controls"
	)
	_check(
		"cockpit_eye_anchor",
		SandboxHeli.COCKPIT_EYE_POSITION.is_equal_approx(Vector3(0.0, 0.42, -1.45)),
		"pilot eye anchor should be located within the forward cabin"
	)
	_check(
		"cannot_toggle_unoccupied",
		heli.cycle_camera_view() == 0,
		"unoccupied helicopter should not change camera mode"
	)
	var pilot_stub := PlayerController.new()
	heli._driver = pilot_stub
	_check(
		"enter_cockpit",
		(
			heli.cycle_camera_view() == 1
			and heli._cockpit_root.visible
			and not heli._model_visual.visible
			and heli._camera_rig.position.is_equal_approx(SandboxHeli.COCKPIT_EYE_POSITION)
		),
		"V should enter cockpit mode, expose controls and hide the opaque exterior hull"
	)
	_check(
		"return_chase",
		(
			heli.cycle_camera_view() == 0
			and not heli._cockpit_root.visible
			and heli._model_visual.visible
			and heli._camera.position.is_equal_approx(SandboxHeli.CHASE_CAMERA_POSITION)
		),
		"second toggle should restore the existing chase view and exterior hull"
	)
	heli._driver = null
	pilot_stub.free()
	heli.queue_free()
	if _failures.is_empty():
		print("[P105] PASS — Helicopter cockpit and chase-view toggle")
	else:
		print("[P105] FAIL — %d errors: %s" % [_failures.size(), "; ".join(_failures)])
	get_tree().quit(0 if _failures.is_empty() else 1)


func _check(label: String, condition: bool, detail: String) -> void:
	if condition:
		return
	_failures.append("%s: %s" % [label, detail])
	print("[P105] FAIL: %s — %s" % [label, detail])
