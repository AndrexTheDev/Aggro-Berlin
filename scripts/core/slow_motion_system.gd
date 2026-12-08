class_name SlowMotionSystem
extends Node
## Phase 92 — bounded, reversible bullet-time ability.
## Owns Engine.time_scale while active; all ability timers use real-time seconds.

signal ability_changed(active: bool, mode: int, cooldown_remaining: float, time_scale: float)

enum Mode { READY, RAMP_IN, HOLD, RAMP_OUT, COOLDOWN }

const SLOW_SCALE := 0.35
const RAMP_IN_SECONDS := 0.25
const HOLD_SECONDS := 3.0
const RAMP_OUT_SECONDS := 0.30
const COOLDOWN_SECONDS := 10.0
const REAL_DELTA_SCALE_FLOOR := 0.01

var _mode: Mode = Mode.READY
var _elapsed := 0.0
var _cooldown_remaining := 0.0
var _ramp_from := 1.0
var _enabled := true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Engine.time_scale = 1.0
	get_tree().scene_changed.connect(_on_scene_changed)


func _process(delta: float) -> void:
	if Game.paused:
		if is_active():
			_abort_now()
		return
	if is_active() and _context_is_blocked():
		_abort_now()
		return
	if InputMap.has_action("special_ability") and Input.is_action_just_pressed("special_ability"):
		if is_active():
			cancel()
		elif not activate():
			if _enabled and _mode == Mode.COOLDOWN:
				Game.show_hint("Zeitlupe lädt noch %.1f s" % _cooldown_remaining, 1.2)
		return
	var scale_before_tick := maxf(Engine.time_scale, REAL_DELTA_SCALE_FLOOR)
	advance_real_time(delta / scale_before_tick)


func activate() -> bool:
	if not can_activate():
		return false
	_mode = Mode.RAMP_IN
	_elapsed = 0.0
	_ramp_from = 1.0
	Game.show_hint("Zeitlupe aktiviert — Q erneut zum Abbrechen", 1.5)
	_emit_state()
	return true


func can_activate() -> bool:
	return _enabled and _mode == Mode.READY and not _context_is_blocked()


func cancel() -> void:
	if _mode == Mode.RAMP_IN or _mode == Mode.HOLD:
		_begin_ramp_out()
		Game.show_hint("Zeitlupe beendet", 1.0)


func advance_real_time(real_delta: float) -> void:
	## Public deterministic tick for headless tests; `real_delta` is unscaled seconds.
	if real_delta <= 0.0:
		return
	if Game.paused:
		if is_active():
			_abort_now()
		return
	if is_active() and _context_is_blocked():
		_abort_now()
		return
	match _mode:
		Mode.RAMP_IN:
			_elapsed += real_delta
			var ramp_in_t := clampf(_elapsed / RAMP_IN_SECONDS, 0.0, 1.0)
			Engine.time_scale = lerpf(_ramp_from, SLOW_SCALE, _smooth(ramp_in_t))
			if ramp_in_t >= 1.0:
				Engine.time_scale = SLOW_SCALE
				_mode = Mode.HOLD
				_elapsed = 0.0
				_emit_state()
		Mode.HOLD:
			_advance_hold(real_delta)
		Mode.RAMP_OUT:
			_elapsed += real_delta
			var ramp_out_t := clampf(_elapsed / RAMP_OUT_SECONDS, 0.0, 1.0)
			Engine.time_scale = lerpf(_ramp_from, 1.0, _smooth(ramp_out_t))
			if ramp_out_t >= 1.0:
				_finish_effect()
		Mode.COOLDOWN:
			_cooldown_remaining = maxf(0.0, _cooldown_remaining - real_delta)
			if _cooldown_remaining <= 0.0:
				_mode = Mode.READY
				_emit_state()


func _advance_hold(real_delta: float) -> void:
	_elapsed += real_delta
	Engine.time_scale = SLOW_SCALE
	if _elapsed >= HOLD_SECONDS:
		_begin_ramp_out()


func _begin_ramp_out() -> void:
	_mode = Mode.RAMP_OUT
	_elapsed = 0.0
	_ramp_from = Engine.time_scale
	_emit_state()


func _finish_effect() -> void:
	Engine.time_scale = 1.0
	_elapsed = 0.0
	_cooldown_remaining = COOLDOWN_SECONDS
	_mode = Mode.COOLDOWN
	_emit_state()


func _abort_now() -> void:
	Engine.time_scale = 1.0
	_elapsed = 0.0
	_cooldown_remaining = COOLDOWN_SECONDS
	_mode = Mode.COOLDOWN
	_emit_state()


func _on_scene_changed(_scene: Node) -> void:
	if is_active():
		_abort_now()


func _context_is_blocked() -> bool:
	if Game.input_blocked():
		return true
	var player := get_tree().get_first_node_in_group("player")
	return player != null and player.has_method("is_dead") and bool(player.call("is_dead"))


func is_active() -> bool:
	return _mode == Mode.RAMP_IN or _mode == Mode.HOLD or _mode == Mode.RAMP_OUT


func get_mode() -> int:
	return _mode


func get_cooldown_remaining() -> float:
	return _cooldown_remaining


func get_cooldown_fraction() -> float:
	if _mode != Mode.COOLDOWN:
		return 0.0
	return clampf(_cooldown_remaining / COOLDOWN_SECONDS, 0.0, 1.0)


func set_enabled(enabled: bool) -> void:
	_enabled = enabled
	if not enabled and is_active():
		_abort_now()


func reset_for_test() -> void:
	Engine.time_scale = 1.0
	_mode = Mode.READY
	_elapsed = 0.0
	_cooldown_remaining = 0.0
	_ramp_from = 1.0
	_enabled = true
	_emit_state()


func _smooth(t: float) -> float:
	return t * t * (3.0 - 2.0 * t)


func _emit_state() -> void:
	ability_changed.emit(is_active(), _mode, _cooldown_remaining, Engine.time_scale)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		Engine.time_scale = 1.0
