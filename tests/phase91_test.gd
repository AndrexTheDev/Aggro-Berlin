extends Node
## Phase 91 — locomotion transition hysteresis for the GLB NPC rig.

var _failures: Array[String] = []
var _rig: GLBHumanoidRig


func _ready() -> void:
	_rig = GLBHumanoidRig.new()
	_check("rig_setup", _rig.setup("bento"), "Reference GLB rig must load")
	add_child(_rig)
	await get_tree().process_frame
	await get_tree().process_frame
	_check_locomotion_thresholds()
	_check_sitting_threshold()
	if _failures.is_empty():
		print("[P91] PASS — Idle/Walk/Run-Schwellen und Sitz-Unterbrechung stabil")
	else:
		print("[P91] FAIL — %d Fehler: %s" % [_failures.size(), str(_failures)])
	get_tree().quit(0 if _failures.is_empty() else 1)


func _check(name: String, ok: bool, message: String) -> void:
	if not ok:
		_failures.append("%s: %s" % [name, message])
		print("[P91] FAIL: ", name, " — ", message)


func _step(speed: float, expected_mode: int, expected_clip: String, label: String) -> void:
	_rig.update_locomotion(1.0 / 60.0, speed)
	var mode_ok := _rig.get_locomotion_mode() == expected_mode
	var clip_ok := _rig._anim != null and _rig._anim.current_animation == expected_clip
	_check(
		label,
		mode_ok and clip_ok,
		(
			"speed=%.2f mode=%d clip=%s; erwartet mode=%d clip=%s"
			% [
				speed,
				_rig.get_locomotion_mode(),
				_rig._anim.current_animation if _rig._anim != null else "<null>",
				expected_mode,
				expected_clip
			]
		)
	)


func _check_locomotion_thresholds() -> void:
	_step(0.0, GLBHumanoidRig.LocomotionMode.IDLE, GLBHumanoidRig.ANIM_IDLE, "idle_start")
	_step(0.60, GLBHumanoidRig.LocomotionMode.WALK, GLBHumanoidRig.ANIM_WALK, "walk_enter")
	_step(0.46, GLBHumanoidRig.LocomotionMode.WALK, GLBHumanoidRig.ANIM_WALK, "walk_noise_hold")
	_step(0.34, GLBHumanoidRig.LocomotionMode.IDLE, GLBHumanoidRig.ANIM_IDLE, "walk_exit")
	_step(3.70, GLBHumanoidRig.LocomotionMode.RUN, GLBHumanoidRig.ANIM_RUN, "run_enter")
	_step(3.30, GLBHumanoidRig.LocomotionMode.RUN, GLBHumanoidRig.ANIM_RUN, "run_noise_hold")
	_step(3.10, GLBHumanoidRig.LocomotionMode.WALK, GLBHumanoidRig.ANIM_WALK, "run_exit_to_walk")
	_step(
		0.36, GLBHumanoidRig.LocomotionMode.WALK, GLBHumanoidRig.ANIM_WALK, "walk_exit_hysteresis"
	)
	_step(0.30, GLBHumanoidRig.LocomotionMode.IDLE, GLBHumanoidRig.ANIM_IDLE, "walk_to_idle")


func _check_sitting_threshold() -> void:
	var entered := _rig.set_sitting(true, "sit_relaxed")
	_rig.update_locomotion(1.0 / 60.0, 0.45)
	var held := _rig.is_sitting()
	_rig.update_locomotion(1.0 / 60.0, 0.60)
	var exited := not _rig.is_sitting()
	_check(
		"sitting_threshold",
		entered and held and exited,
		"Sitzen muss kleine Restbewegung tolerieren und erst bei Gehgeschwindigkeit enden"
	)
	_rig.set_sitting(false)
