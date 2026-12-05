class_name AimAssist
extends Node
## ============================================================
## AimAssist — weiches Einrasten auf Ziele (Phase 14)
## ------------------------------------------------------------
## GTA-Stil: beim Zielen rastet das Fadenkreuz sanft auf das nächste
## Ziel im Kegel ein. Stärke ist einstellungsabhängig und wird
## persistiert (aus / sanft / stark).
## ------------------------------------------------------------
## Lehre aus danilko/TPS-JVM (MIT, Architektur): SICHT und ZIEL sind
## getrennte Strahlen. Ein Ziel im Kegel ist nur dann gültig, wenn
## die Sichtlinie frei ist — sonst rastet man auf Leute hinter Wänden
## ein und die Deckung wäre sinnlos.
## ------------------------------------------------------------
## PERFORMANCE: eine Kegelprüfung über die NPC-Gruppe (max 13
## gepoolte NPCs), nur beim Zielen und nur alle 0.1 s. Ein
## Sicht-Raycast pro Kandidat, höchstens 3 Kandidaten.
## ============================================================

signal target_changed(target: Node3D)
signal target_lost

enum Strength { OFF, SOFT, STRONG }

const CONE_DEG := 14.0
const MAX_RANGE := 70.0
const CHECK_INTERVAL := 0.1
const MAX_CANDIDATES := 3
## Wie stark die Blickrichtung zum Ziel gezogen wird (0..1 pro Schritt).
const PULL_SOFT := 0.10
const PULL_STRONG := 0.28

var strength: int = Strength.SOFT
var _player: PlayerController = null
var _camera: Camera3D = null
var _target: Node3D = null
var _aiming: bool = false
var _timer: float = 0.0
var _sight: PhysicsRayQueryParameters3D = null
var _lock_time: float = 0.0


func setup(player: PlayerController, camera: Camera3D) -> void:
	_player = player
	_camera = camera
	# Welt + NPCs + Fahrzeuge: eine Wand blockiert die Sicht.
	_sight = PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.ZERO, 1 | 8 | 16)
	_sight.exclude = [player.get_rid()]


func set_aiming(on: bool) -> void:
	if _aiming == on:
		return
	_aiming = on
	if not on:
		_clear_target()


func _physics_process(delta: float) -> void:
	if _player == null or strength == Strength.OFF or not _aiming:
		return
	if Game.input_blocked():
		return
	# Zielwechsel VOR dem Takt-Gate prüfen: is_action_just_pressed ist
	# nur im ersten Frame wahr und würde sonst vom 0,1-s-Takt verschluckt.
	if Input.is_action_just_pressed("target_switch"):
		_cycle_target()
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = CHECK_INTERVAL
	_lock_time += CHECK_INTERVAL
	if _target != null and (not is_instance_valid(_target) or not _valid(_target)):
		_clear_target()
	if _target == null:
		_acquire()


## Liefert die (weich) korrigierte Schussrichtung.
func get_aim_direction(base_dir: Vector3) -> Vector3:
	if strength == Strength.OFF or _target == null or not is_instance_valid(_target):
		return base_dir
	if not _valid(_target):
		_clear_target()
		return base_dir
	var aim_point := _target_point(_target)
	var want := (_aim_point_from_camera(aim_point)).normalized()
	var pull := PULL_SOFT if strength == Strength.SOFT else PULL_STRONG
	return base_dir.lerp(want, pull).normalized()


func _aim_point_from_camera(point: Vector3) -> Vector3:
	return point - _camera.global_position


func _target_point(t: Node3D) -> Vector3:
	# Brusthöhe statt Füße — sonst zielt man auf den Boden.
	return t.global_position + Vector3.UP * 1.25


func _acquire() -> void:
	var best: Node3D = null
	var best_angle := deg_to_rad(CONE_DEG)
	var fwd := -_camera.global_transform.basis.z
	var checked := 0
	for n in get_tree().get_nodes_in_group("npc"):
		var t := n as Node3D
		if t == null or not is_instance_valid(t) or not _alive(t):
			continue
		var to := _target_point(t) - _camera.global_position
		if to.length() > MAX_RANGE:
			continue
		var ang := fwd.angle_to(to.normalized())
		if ang >= best_angle:
			continue
		checked += 1
		if checked > MAX_CANDIDATES:
			break
		if not _has_line_of_sight(t):
			continue
		best_angle = ang
		best = t
	if best != null:
		_set_target(best)


## Sicht und Ziel getrennt: nur freier Strahl zählt.
func _has_line_of_sight(t: Node3D) -> bool:
	_sight.from = _camera.global_position
	_sight.to = _target_point(t)
	var hit := _player.get_world_3d().direct_space_state.intersect_ray(_sight)
	if hit.is_empty():
		return true
	return hit.get("collider") == t


## Lebendig? Eine Leiche hat collision_layer 0 — der Sichtstrahl geht
## durch sie durch. Ohne diese Prüfung rastet der Assist sofort wieder
## auf den Toten ein, den er gerade verloren hat.
func _alive(t: Node3D) -> bool:
	if t.has_method("is_dead") and bool(t.call("is_dead")):
		return false
	if t.get("health") != null and float(t.get("health")) <= 0.0:
		return false
	return true


func _valid(t: Node3D) -> bool:
	if not is_instance_valid(t):
		return false
	if not _alive(t):
		return false
	var to := _target_point(t) - _camera.global_position
	if to.length() > MAX_RANGE:
		return false
	# Kegel beim Halten großzügiger, damit das Ziel nicht sofort reißt.
	var fwd := -_camera.global_transform.basis.z
	if fwd.angle_to(to.normalized()) > deg_to_rad(CONE_DEG * 2.5):
		return false
	return _has_line_of_sight(t)


func _cycle_target() -> void:
	var candidates: Array[Node3D] = []
	var fwd := -_camera.global_transform.basis.z
	for n in get_tree().get_nodes_in_group("npc"):
		var t := n as Node3D
		if t == null or not is_instance_valid(t) or not _alive(t):
			continue
		var to := _target_point(t) - _camera.global_position
		if to.length() > MAX_RANGE:
			continue
		if fwd.angle_to(to.normalized()) > deg_to_rad(CONE_DEG * 2.0):
			continue
		if _has_line_of_sight(t):
			candidates.append(t)
	if candidates.is_empty():
		return
	var idx := candidates.find(_target)
	_set_target(candidates[(idx + 1) % candidates.size()])


func _set_target(t: Node3D) -> void:
	if _target == t:
		return
	_target = t
	_lock_time = 0.0
	target_changed.emit(t)


func _clear_target() -> void:
	if _target == null:
		return
	_target = null
	target_lost.emit()


func get_target() -> Node3D:
	return _target


func has_target() -> bool:
	return _target != null and is_instance_valid(_target)


func get_lock_time() -> float:
	return _lock_time


static func strength_name(s: int) -> String:
	match s:
		Strength.OFF: return "Aus"
		Strength.SOFT: return "Sanft"
		Strength.STRONG: return "Stark"
	return "Sanft"
