class_name VehicleCameraLook
extends RefCounted
## Shared controller-look state for vehicle chase/cockpit camera rigs.
## The owning vehicle supplies a yaw mount and its Camera3D; input remains
## context-gated by that vehicle so UI focus never leaks into gameplay.

const LOOK_SPEED := 2.2
const PITCH_MIN := -0.9
const PITCH_MAX := 0.35

var _yaw_mount: Node3D
var _camera: Camera3D
var _yaw := 0.0
var _pitch := 0.0


func setup(yaw_mount: Node3D, camera: Camera3D) -> void:
	_yaw_mount = yaw_mount
	_camera = camera
	if _yaw_mount != null:
		_yaw = _yaw_mount.rotation.y
	if _camera != null:
		_pitch = clampf(_camera.rotation.x, PITCH_MIN, PITCH_MAX)
		_camera.rotation.x = _pitch


func update(delta: float, enabled: bool) -> void:
	if not enabled or _yaw_mount == null or _camera == null:
		return
	var look := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	if look.length_squared() < 0.0001:
		return
	var look_speed := LOOK_SPEED * Game.controller_sensitivity
	_yaw -= look.x * look_speed * delta
	var pitch_input := -look.y if Game.invert_y else look.y
	_pitch = clampf(_pitch - pitch_input * look_speed * delta, PITCH_MIN, PITCH_MAX)
	_yaw_mount.rotation.y = _yaw
	_camera.rotation.x = _pitch


func yaw() -> float:
	return _yaw


func pitch() -> float:
	return _pitch
