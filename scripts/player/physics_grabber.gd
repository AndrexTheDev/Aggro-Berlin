class_name PhysicsGrabber
extends Node3D
## ============================================================
## PhysicsGrabber — HL2-artiges Greif-/Wurf-System (E / LMB / RMB)
## ------------------------------------------------------------
## PERFORMANCE:
##  * Greifen = EIN Raycast pro Interaktion (kein Dauer-Raycast).
##  * Halten = kinematischer Feder-Regler (lerp auf Zielposition),
##    KEIN Generic6DOFJoint -> keine Constraint-Solver-Kosten.
##  * Gehaltene Bodies: can_sleep=false, aber alle anderen schlafen
##    weiter (Jolt Sleeping). Maximal 1 gehaltenes Objekt gleichzeitig.
##  * Werfen = einmaliger apply_central_impulse, danach sofort wieder
##    sleeping-fähig -> 0 % CPU sobald das Objekt zur Ruhe kommt.
##  * Kollisions-Ausnahme Spieler<->Objekt verhindert Dauer-Kontakte.
## ============================================================

const GRAB_RANGE := 3.6
const HOLD_DIST_MIN := 1.2
const HOLD_DIST_MAX := 4.0
const HOLD_DIST_DEFAULT := 2.2
const HOLD_STIFFNESS := 14.0      # Feder-Härte (1/s)
const HOLD_MAX_SPEED := 12.0      # m/s Deckel gegen Tunneling
const THROW_IMPULSE := 16.0       # m/s Ziel-Geschwindigkeit beim Wurf
const MAX_GRAB_MASS := 45.0       # kg — schwerere Objekte nur per Manipulator (Phase 3)
const ROTATE_SPEED := 2.4

var _player: PlayerController
var _camera: Camera3D
var _held: RigidBody3D = null
var _hold_dist: float = HOLD_DIST_DEFAULT
var _rotating: bool = false
var _saved_gravity_scale: float = 1.0
var _saved_linear_damp: float = 0.0
var _saved_angular_damp: float = 0.0
var _hover_body: RigidBody3D = null
var _hover_timer: float = 0.0
var _rotate_input: Vector2 = Vector2.ZERO

# Gecachte Query-Objekte: keine Allokation pro Frame.
var _ray_query: PhysicsRayQueryParameters3D
var _exclude: Array[RID] = []


## Wird vom PlayerController._ready() aufgerufen, NACHDEM dessen @onready-
## Kamera-Referenz steht (Kind-_ready läuft vor Eltern-_ready -> kein Auto-Setup).
func setup(player: PlayerController, camera: Camera3D) -> void:
	_player = player
	_camera = camera
	_ray_query = PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.ZERO, 4 | 32 | 16)
	_ray_query.collide_with_areas = false
	_exclude = [_player.get_rid()]
	_ray_query.exclude = _exclude


## True, solange der Spieler ein Objekt per RMB dreht (Kamera-Look dann aus).
func is_rotating() -> bool:
	return _rotating and _held != null


## True, wenn ein Objekt gehalten wird (für Third-Person-Arm-IK).
func is_holding() -> bool:
	return _held != null and is_instance_valid(_held)


## Weltpunkt, an dem das gehaltene Objekt schwebt (Ziel der Arm-IK).
func get_hold_point() -> Vector3:
	if _camera == null:
		return Vector3.ZERO
	return _camera.global_position + (-_camera.global_transform.basis.z) * _hold_dist


func _unhandled_input(event: InputEvent) -> void:
	if Game.input_blocked() or _camera == null:
		return
	if Gamepad.joypad_action_just_pressed(event, &"interact"):
		if _held != null:
			_release(false)
		else:
			_try_grab()
	elif Gamepad.joypad_action_just_pressed(event, &"throw") and _held != null:
		_release(true)
	elif Gamepad.joypad_action_just_pressed(event, &"rotate_hold") and _held != null:
		_rotating = true
	elif event.is_action_released("rotate_hold"):
		_rotating = false
	elif Gamepad.joypad_action_just_pressed(event, &"hold_near") and _held != null:
		_hold_dist = clampf(_hold_dist - 0.3, HOLD_DIST_MIN, HOLD_DIST_MAX)
	elif Gamepad.joypad_action_just_pressed(event, &"hold_far") and _held != null:
		_hold_dist = clampf(_hold_dist + 0.3, HOLD_DIST_MIN, HOLD_DIST_MAX)
	elif event is InputEventMouseMotion and _rotating and _held != null:
		var m := event as InputEventMouseMotion
		_rotate_input += m.relative * 0.01


func _physics_process(delta: float) -> void:
	if _camera == null or Game.workbench_active or Game.mission_menu_active or Game.travel_menu_active or Game.weapon_wheel_active or Game.transit_riding:
		return   # setup() wurde noch nicht aufgerufen (Eltern-_ready läuft später).
	if _held == null:
		# Hover-Hinweis nur 10x/s statt 60x/s (Raycast-Budget).
		_hover_timer -= delta
		if _hover_timer <= 0.0:
			_hover_timer = 0.1
			_update_hover_hint()
		return

	if not is_instance_valid(_held):
		_held = null
		return

	# --- Zielposition vor der Kamera ---
	var cam_pos := _camera.global_position
	var cam_fwd := -_camera.global_transform.basis.z
	var target := cam_pos + cam_fwd * _hold_dist

	# --- Wand-Check: Objekt nicht in Geometrie ziehen (1 Raycast) ---
	# Exclude-Array wird wiederverwendet (keine Allokation pro Frame).
	var space := get_world_3d().direct_space_state
	_ray_query.from = cam_pos
	_ray_query.to = target
	if _exclude.size() < 2:
		_exclude.append(_held.get_rid())
	else:
		_exclude[1] = _held.get_rid()
	var hit := space.intersect_ray(_ray_query)
	if not hit.is_empty():
		target = hit.position + hit.normal * 0.35

	# --- Kinematischer Feder-Regler: Velocity direkt setzen ---
	var to_target := target - _held.global_position
	var desired_vel := to_target * HOLD_STIFFNESS
	if desired_vel.length() > HOLD_MAX_SPEED:
		desired_vel = desired_vel.normalized() * HOLD_MAX_SPEED
	_held.linear_velocity = desired_vel

	# --- Rotation: RMB + Maus dreht das Objekt, sonst sanft ausrichten ---
	if _rotating and _rotate_input.length_squared() > 0.000001:
		var yaw := Basis(Vector3.UP, -_rotate_input.x * ROTATE_SPEED)
		var pitch := Basis(_camera.global_transform.basis.x, -_rotate_input.y * ROTATE_SPEED)
		_held.global_basis = (yaw * pitch * _held.global_basis).orthonormalized()
		_held.angular_velocity = Vector3.ZERO
		_rotate_input = Vector2.ZERO
	else:
		_held.angular_velocity = _held.angular_velocity.lerp(Vector3.ZERO, delta * 6.0)

	# --- Sicherheits-Release wenn Objekt zu weit weg (z. B. durch Wand geschoben) ---
	if to_target.length() > 6.0:
		_release(false)


func _try_grab() -> void:
	var space := get_world_3d().direct_space_state
	var from := _camera.global_position
	var to := from + (-_camera.global_transform.basis.z) * GRAB_RANGE
	_ray_query.from = from
	_ray_query.to = to
	_exclude.resize(1)
	var hit := space.intersect_ray(_ray_query)
	if hit.is_empty():
		return
	var collider: Object = hit.get("collider")
	# Interaktables zuerst (Werkbank, Fahrzeug) — Fahrzeuge sind RigidBodies,
	# dürfen aber nicht als "zu schwer" abgewiesen werden.
	if collider is Node and collider.has_method("on_interact"):
		collider.call("on_interact", _player)
	elif collider is RigidBody3D:
		var body := collider as RigidBody3D
		if body.mass > MAX_GRAB_MASS:
			Game.show_hint("Zu schwer (%.0f kg) — Manipulator nötig" % body.mass, 1.2)
			return
		_grab(body)


func _grab(body: RigidBody3D) -> void:
	_held = body
	_hold_dist = HOLD_DIST_DEFAULT
	_saved_gravity_scale = body.gravity_scale
	_saved_linear_damp = body.linear_damp
	_saved_angular_damp = body.angular_damp
	body.gravity_scale = 0.0
	body.linear_damp = 2.0
	body.angular_damp = 4.0
	body.can_sleep = false
	body.sleeping = false
	# Kollisions-Ausnahme in beide Richtungen ( Spieler <-> Objekt ).
	body.add_collision_exception_with(_player)
	_player.add_collision_exception_with(body)
	Game.show_hint("[LMB] Werfen  [RMB] Drehen  [Rad] Distanz  [E] Loslassen", 2.0)


func _release(throw_it: bool) -> void:
	if _held == null:
		return
	var body := _held
	_held = null
	_rotating = false
	_rotate_input = Vector2.ZERO
	body.gravity_scale = _saved_gravity_scale
	body.linear_damp = _saved_linear_damp
	body.angular_damp = _saved_angular_damp
	body.can_sleep = true
	body.remove_collision_exception_with(_player)
	_player.remove_collision_exception_with(body)
	if throw_it:
		var dir := -_camera.global_transform.basis.z
		# Impuls = Masse * Zielgeschwindigkeit -> gleiche Wurfweite für alle Massen.
		var impulse := dir * THROW_IMPULSE * body.mass + Vector3.UP * 1.5 * body.mass
		body.apply_central_impulse(impulse)
		body.apply_torque_impulse(Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * body.mass * 0.3)
		Game.show_hint("Geworfen!", 0.5)


func _update_hover_hint() -> void:
	var space := get_world_3d().direct_space_state
	var from := _camera.global_position
	var to := from + (-_camera.global_transform.basis.z) * GRAB_RANGE
	_ray_query.from = from
	_ray_query.to = to
	_exclude.resize(1)
	var hit := space.intersect_ray(_ray_query)
	if hit.is_empty():
		Game.show_hint("", 0.12)
		return
	var collider: Object = hit.get("collider")
	if collider is Node and collider.has_method("on_interact"):
		if collider is SandboxVehicle:
			Game.show_hint("[E] Einsteigen", 0.12)
		elif collider.has_method("get_interact_hint"):
			Game.show_hint(str(collider.call("get_interact_hint")), 0.12)
		else:
			Game.show_hint("[E] Benutzen", 0.12)
	elif collider is RigidBody3D:
		var body := collider as RigidBody3D
		if body.mass <= MAX_GRAB_MASS:
			Game.show_hint("[E] Aufheben (%.0f kg)" % body.mass, 0.12)
		else:
			Game.show_hint("Zu schwer — Manipulator nötig", 0.12)
	else:
		Game.show_hint("", 0.12)