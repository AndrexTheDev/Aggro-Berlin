extends Node3D
## Manual renderer capture for the phase-91 shared-rig transition overlays.
## This is a visual review aid, not a performance benchmark or acceptance test.

const MODEL_ID := "bento"
const FRAME_RATE := 60.0
const TRANSITION_SAMPLES := {
	"start_walk": {"speed": 0.60, "sample_after": 0.12, "finish_after": 0.52},
	"stop_walk": {"speed": 0.30, "sample_after": 0.12, "finish_after": 0.52},
	"start_run": {"speed": 3.70, "sample_after": 0.12, "finish_after": 0.48},
	"stop_run": {"speed": 0.30, "sample_after": 0.12, "finish_after": 0.58},
}

var _rig: GLBHumanoidRig
var _camera: Camera3D
var _capture_dir := ""
var _failures: Array[String] = []


func _ready() -> void:
	_capture_dir = OS.get_environment("ANIMATION_CAPTURE_DIR")
	if _capture_dir.is_empty():
		_capture_dir = ProjectSettings.globalize_path("user://phase91-captures")
	var mkdir_error := DirAccess.make_dir_recursive_absolute(_capture_dir)
	if mkdir_error != OK and mkdir_error != ERR_ALREADY_EXISTS:
		_finish(1, "Could not create capture directory: %s" % _capture_dir)
		return

	_build_stage()
	_rig = GLBHumanoidRig.new()
	if not _rig.setup(MODEL_ID):
		_finish(1, "Failed to set up shared-rig model: %s" % MODEL_ID)
		return
	add_child(_rig)
	await _wait_frames(3)

	await _drive_for(0.0, 0.30)
	await _capture_state("idle")
	for clip_name in ["start_walk", "stop_walk", "start_run", "stop_run"]:
		var sample: Dictionary = TRANSITION_SAMPLES[clip_name]
		await _drive_for(float(sample["speed"]), float(sample["sample_after"]))
		await _capture_state(clip_name)
		await _drive_for(float(sample["speed"]), float(sample["finish_after"]))

	if _failures.is_empty():
		print("[P91_CAPTURE] PASS — 10 front/side frames in %s" % _capture_dir)
		_finish(0)
	else:
		_finish(1, "; ".join(_failures))


func _build_stage() -> void:
	var world := WorldEnvironment.new()
	world.name = "CaptureEnvironment"
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color("202833")
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color("cbd6e6")
	world.environment.ambient_light_energy = 0.75
	add_child(world)

	var key_light := DirectionalLight3D.new()
	key_light.name = "KeyLight"
	key_light.rotation_degrees = Vector3(-38.0, -28.0, 0.0)
	key_light.light_energy = 1.25
	key_light.shadow_enabled = true
	add_child(key_light)

	var floor := MeshInstance3D.new()
	floor.name = "CaptureFloor"
	var plane := PlaneMesh.new()
	plane.size = Vector2(8.0, 8.0)
	floor.mesh = plane
	var floor_material := StandardMaterial3D.new()
	floor_material.albedo_color = Color("414b58")
	floor_material.roughness = 0.9
	floor.material_override = floor_material
	floor.position.y = -0.025
	add_child(floor)

	_camera = Camera3D.new()
	_camera.name = "CaptureCamera"
	_camera.current = true
	_camera.fov = 37.0
	_camera.near = 0.05
	_camera.far = 100.0
	add_child(_camera)
	_set_camera_view("front")


func _set_camera_view(view: String) -> void:
	if view == "side":
		_camera.position = Vector3(3.45, 1.20, 0.12)
	else:
		_camera.position = Vector3(2.55, 1.28, 3.75)
	_camera.look_at(Vector3(0.0, 0.92, 0.0), Vector3.UP)


func _drive_for(speed: float, seconds: float) -> void:
	var frames := maxi(1, ceili(seconds * FRAME_RATE))
	for _frame in range(frames):
		_rig.update_locomotion(1.0 / FRAME_RATE, speed)
		await get_tree().process_frame


func _capture_state(label: String) -> void:
	for view in ["front", "side"]:
		_set_camera_view(view)
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var image := get_viewport().get_texture().get_image()
		if image.is_empty() or image.get_width() < 320 or image.get_height() < 240:
			_failures.append("%s_%s: invalid viewport image" % [label, view])
			continue
		var path := _capture_dir.path_join("%s_%s.png" % [label, view])
		var save_error := image.save_png(path)
		if save_error != OK:
			_failures.append("%s_%s: save error %d" % [label, view, save_error])
			continue
		var file := FileAccess.open(path, FileAccess.READ)
		if file == null or file.get_length() < 1024:
			_failures.append("%s_%s: image file missing or unexpectedly small" % [label, view])
		print("[P91_CAPTURE] %s %s %dx%d" % [label, view, image.get_width(), image.get_height()])


func _wait_frames(count: int) -> void:
	for _frame in range(count):
		await get_tree().process_frame


func _finish(exit_code: int, message: String = "") -> void:
	if not message.is_empty():
		push_error("[P91_CAPTURE] " + message)
	get_tree().quit(exit_code)
