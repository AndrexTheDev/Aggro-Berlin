extends Node
## Phase 92 — slow-motion ability state, timing, cooldown and interruption.

var _failures: Array[String] = []
var _system: SlowMotionSystem
var _test_player_dead := false


func _ready() -> void:
	_system = get_node("/root/SlowMotion") as SlowMotionSystem
	add_to_group("player")
	await get_tree().process_frame
	_system.reset_for_test()
	_check(
		"input_action",
		InputMap.has_action("special_ability"),
		"Q special-ability action must exist"
	)
	_check_activation_guards()
	_check_activation_and_timing()
	_check_manual_cancel()
	_check_context_interrupt()
	await _check_scene_change_interrupt()
	_system.reset_for_test()
	if _failures.is_empty():
		print("[P92] PASS — Zeitlupe-Rampe, Dauer, Cooldown und Unterbrechung grün")
	else:
		print("[P92] FAIL — %d Fehler: %s" % [_failures.size(), str(_failures)])
	get_tree().quit(0 if _failures.is_empty() else 1)


func is_dead() -> bool:
	return _test_player_dead


func _check_scene_change_interrupt() -> void:
	_system.reset_for_test()
	_system.activate()
	_system.advance_real_time(SlowMotionSystem.RAMP_IN_SECONDS)
	var previous_scene: Node = get_tree().current_scene
	if previous_scene == null:
		_check("scene_change_fixture", false, "Phase-92-Testszene muss current_scene sein")
		_system.reset_for_test()
		return

	previous_scene.remove_child(self)
	get_tree().root.add_child(self)
	var change_error := get_tree().change_scene_to_file(
		"res://tests/phase92_scene_change_fixture.tscn"
	)
	if change_error != OK:
		_check("scene_change_request", false, "Fixture-Szenenwechsel muss erfolgreich starten")
		_system.reset_for_test()
		return

	await get_tree().scene_changed
	var fixture_loaded := (
		get_tree().current_scene != null
		and get_tree().current_scene.scene_file_path.ends_with("phase92_scene_change_fixture.tscn")
	)
	var cleanup := (
		_system.get_mode() == SlowMotionSystem.Mode.COOLDOWN
		and is_equal_approx(Engine.time_scale, 1.0)
	)
	_check(
		"scene_change_fixture",
		fixture_loaded,
		"Der echte Szenenwechsel muss das Test-Fixture laden"
	)
	_check(
		"scene_change_interrupt",
		cleanup,
		"SceneTree.scene_changed muss aktive Slow Motion beenden und Normalzeit wiederherstellen"
	)


func _check(name: String, ok: bool, detail: String) -> void:
	if not ok:
		_failures.append("%s: %s" % [name, detail])
		print("[P92] FAIL: ", name, " — ", detail)


func _check_activation_guards() -> void:
	Game.phone_active = true
	var phone_blocked := not _system.activate() and is_equal_approx(Engine.time_scale, 1.0)
	Game.phone_active = false
	_check(
		"phone_activation_guard", phone_blocked, "Ability darf bei geöffnetem KiezFon nicht starten"
	)

	Game.paused = true
	var pause_blocked := not _system.activate() and is_equal_approx(Engine.time_scale, 1.0)
	Game.paused = false
	_check("pause_activation_guard", pause_blocked, "Ability darf im Pausezustand nicht starten")

	_test_player_dead = true
	var death_blocked := not _system.activate() and is_equal_approx(Engine.time_scale, 1.0)
	_test_player_dead = false
	_check("death_activation_guard", death_blocked, "Ability darf bei totem Spieler nicht starten")

	_system.set_enabled(false)
	var disabled_blocked := (
		not _system.can_activate()
		and not _system.activate()
		and is_equal_approx(Engine.time_scale, 1.0)
	)
	_system.set_enabled(true)
	_check("disabled_activation_guard", disabled_blocked, "Deaktivierte Ability darf nicht starten")
	_check(
		"activation_guard_state",
		_system.can_activate() and _system.get_mode() == SlowMotionSystem.Mode.READY,
		"Abgewiesene Aktivierungen dürfen den Bereitschaftszustand nicht verändern"
	)


func _check_activation_and_timing() -> void:
	_check(
		"ready",
		_system.can_activate() and is_equal_approx(Engine.time_scale, 1.0),
		"Ability muss startklar sein und mit normaler Zeit beginnen"
	)
	var activated := _system.activate()
	_check(
		"activate",
		activated and _system.is_active() and _system.get_mode() == SlowMotionSystem.Mode.RAMP_IN,
		"Aktivierung muss in die Ramp-in-Phase wechseln"
	)
	_system.advance_real_time(SlowMotionSystem.RAMP_IN_SECONDS * 0.5)
	var midway := Engine.time_scale < 1.0 and Engine.time_scale > SlowMotionSystem.SLOW_SCALE
	_check("ramp_in", midway, "Zeitmaßstab muss weich auf den Bullet-Time-Wert abblenden")
	_system.advance_real_time(SlowMotionSystem.RAMP_IN_SECONDS * 0.5)
	_check(
		"hold",
		(
			_system.get_mode() == SlowMotionSystem.Mode.HOLD
			and is_equal_approx(Engine.time_scale, SlowMotionSystem.SLOW_SCALE)
		),
		"Ramp-in muss den konfigurierten Slow-Motion-Maßstab erreichen"
	)
	_system.advance_real_time(SlowMotionSystem.HOLD_SECONDS)
	_check(
		"ramp_out_start",
		_system.get_mode() == SlowMotionSystem.Mode.RAMP_OUT,
		"Effektdauer muss in die Rückblendung wechseln"
	)
	_system.advance_real_time(SlowMotionSystem.RAMP_OUT_SECONDS)
	_check(
		"cooldown",
		(
			_system.get_mode() == SlowMotionSystem.Mode.COOLDOWN
			and is_equal_approx(Engine.time_scale, 1.0)
			and is_equal_approx(_system.get_cooldown_remaining(), SlowMotionSystem.COOLDOWN_SECONDS)
		),
		"Ende muss Normalzeit wiederherstellen und Cooldown starten"
	)
	_system.advance_real_time(SlowMotionSystem.COOLDOWN_SECONDS)
	_check(
		"cooldown_ready",
		_system.can_activate() and _system.get_mode() == SlowMotionSystem.Mode.READY,
		"Cooldown muss in Echtzeit auslaufen und erneut startklar machen"
	)


func _check_manual_cancel() -> void:
	_system.reset_for_test()
	_system.activate()
	_system.advance_real_time(SlowMotionSystem.RAMP_IN_SECONDS)
	_system.cancel()
	var started := _system.get_mode() == SlowMotionSystem.Mode.RAMP_OUT
	_system.advance_real_time(SlowMotionSystem.RAMP_OUT_SECONDS)
	_check(
		"manual_cancel",
		(
			started
			and _system.get_mode() == SlowMotionSystem.Mode.COOLDOWN
			and is_equal_approx(Engine.time_scale, 1.0)
		),
		"Q-Abbruch muss weich zurückblenden und den Cooldown setzen"
	)


func _check_context_interrupt() -> void:
	_system.reset_for_test()
	_system.activate()
	_system.advance_real_time(SlowMotionSystem.RAMP_IN_SECONDS)
	Game.phone_active = true
	_system.advance_real_time(0.05)
	var phone_cleanup := _system.get_mode() == SlowMotionSystem.Mode.COOLDOWN
	phone_cleanup = phone_cleanup and is_equal_approx(Engine.time_scale, 1.0)
	Game.phone_active = false
	_check("menu_interrupt", phone_cleanup, "Öffnen des KiezFon muss Slow Motion sofort beenden")
	_system.reset_for_test()
	_system.activate()
	_system.advance_real_time(SlowMotionSystem.RAMP_IN_SECONDS)
	Game.paused = true
	_system.advance_real_time(0.05)
	var pause_cleanup := _system.get_mode() == SlowMotionSystem.Mode.COOLDOWN
	pause_cleanup = pause_cleanup and is_equal_approx(Engine.time_scale, 1.0)
	Game.paused = false
	_check("pause_interrupt", pause_cleanup, "Pause muss globale Zeit sofort normalisieren")
	_system.reset_for_test()
	_system.activate()
	_system.advance_real_time(SlowMotionSystem.RAMP_IN_SECONDS)
	_test_player_dead = true
	_system.advance_real_time(0.05)
	var death_cleanup := _system.get_mode() == SlowMotionSystem.Mode.COOLDOWN
	death_cleanup = death_cleanup and is_equal_approx(Engine.time_scale, 1.0)
	_test_player_dead = false
	_check("death_interrupt", death_cleanup, "Spielertod muss die globale Zeit normalisieren")

	_system.reset_for_test()
	_system.activate()
	_system.advance_real_time(SlowMotionSystem.RAMP_IN_SECONDS)
	_system.set_enabled(false)
	var disabled_cleanup := _system.get_mode() == SlowMotionSystem.Mode.COOLDOWN
	disabled_cleanup = disabled_cleanup and is_equal_approx(Engine.time_scale, 1.0)
	_system.set_enabled(true)
	_check(
		"disable_interrupt",
		disabled_cleanup,
		"Deaktivieren muss aktive Slow Motion sofort normalisieren"
	)
