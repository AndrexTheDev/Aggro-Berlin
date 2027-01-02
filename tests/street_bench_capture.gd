extends Node3D
## Optional visual-review captures for the generated street bench GLB.
## The images are review aids, not automated visual-quality acceptance tests.

const BENCH_GLB := "res://assets/models/generated/props/street_bench_lod0.glb"
const VIEWPORT_WIDTH := 1280
const VIEWPORT_HEIGHT := 720

var _capture_dir := ""
var _camera: Camera3D
var _preview_images: Array[Image] = []
var _failures: Array[String] = []


func _ready() -> void:
	_capture_dir = OS.get_environment("STREET_BENCH_CAPTURE_DIR")
	if _capture_dir.is_empty():
		_capture_dir = ProjectSettings.globalize_path("user://street-bench-captures")
	var mkdir_error := DirAccess.make_dir_recursive_absolute(_capture_dir)
	if mkdir_error != OK and mkdir_error != ERR_ALREADY_EXISTS:
		_finish(1, "Could not create capture directory: %s" % _capture_dir)
		return

	_build_stage()
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	var load_error := document.append_from_file(BENCH_GLB, state)
	if load_error != OK:
		_finish(1, "Could not load bench GLB (%s): %s" % [BENCH_GLB, error_string(load_error)])
		return
	var bench := document.generate_scene(state)
	if bench == null:
		_finish(1, "Could not instantiate bench GLB: %s" % BENCH_GLB)
		return
	add_child(bench)
	var mesh_nodes := bench.find_children("*", "MeshInstance3D", true, false)
	if mesh_nodes.size() < 2:
		_finish(1, "Expected at least two bench meshes, found %d" % mesh_nodes.size())
		return

	await _wait_frames(3)
	for view in ["front", "side", "three_quarter"]:
		_set_camera_view(view)
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		_capture_view(view)
	if _failures.is_empty():
		_emit_preview_contact_sheet()

	if _failures.is_empty():
		print(
			(
				"[BENCH_CAPTURE] PASS — 3 views at %dx%d in %s"
				% [VIEWPORT_WIDTH, VIEWPORT_HEIGHT, _capture_dir]
			)
		)
		_finish(0)
	else:
		_finish(1, "; ".join(_failures))


func _build_stage() -> void:
	var world := WorldEnvironment.new()
	world.name = "ReviewEnvironment"
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color("202833")
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color("cbd6e6")
	world.environment.ambient_light_energy = 0.75
	add_child(world)

	var key_light := DirectionalLight3D.new()
	key_light.name = "ReviewKeyLight"
	key_light.rotation_degrees = Vector3(-38.0, -28.0, 0.0)
	key_light.light_energy = 1.25
	key_light.shadow_enabled = true
	add_child(key_light)

	var floor := MeshInstance3D.new()
	floor.name = "ReviewFloor"
	var plane := PlaneMesh.new()
	plane.size = Vector2(5.0, 5.0)
	floor.mesh = plane
	var floor_material := StandardMaterial3D.new()
	floor_material.albedo_color = Color("414b58")
	floor_material.roughness = 0.9
	floor.material_override = floor_material
	floor.position.y = -0.025
	add_child(floor)

	_camera = Camera3D.new()
	_camera.name = "ReviewCamera"
	_camera.current = true
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = 2.1
	_camera.near = 0.05
	_camera.far = 100.0
	add_child(_camera)


func _set_camera_view(view: String) -> void:
	match view:
		"front":
			_camera.position = Vector3(0.0, 1.05, -3.2)
		"side":
			_camera.position = Vector3(3.2, 1.05, 0.0)
		_:
			_camera.position = Vector3(2.6, 1.55, -3.4)
	_camera.look_at(Vector3(0.0, 0.65, 0.0), Vector3.UP)


func _capture_view(view: String) -> void:
	var image := get_viewport().get_texture().get_image()
	if image.is_empty() or image.get_width() < 320 or image.get_height() < 240:
		_failures.append("%s: invalid viewport image" % view)
		return
	var path := _capture_dir.path_join("street_bench_%s.png" % view)
	var save_error := image.save_png(path)
	if save_error != OK:
		_failures.append("%s: save error %d" % [view, save_error])
		return
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() < 1024:
		_failures.append("%s: image file missing or unexpectedly small" % view)
		return
	var thumbnail := image.duplicate()
	thumbnail.resize(640, 360, Image.INTERPOLATE_LANCZOS)
	_preview_images.append(thumbnail)
	print(
		(
			"[BENCH_CAPTURE] %s %dx%d bytes=%d"
			% [view, image.get_width(), image.get_height(), file.get_length()]
		)
	)


func _emit_preview_contact_sheet() -> void:
	if _preview_images.size() != 3:
		_failures.append("Contact sheet requires three valid review views")
		return
	var contact_sheet := Image.create(640, 1080, false, Image.FORMAT_RGBA8)
	for index in range(_preview_images.size()):
		contact_sheet.blit_rect(
			_preview_images[index], Rect2i(0, 0, 640, 360), Vector2i(0, index * 360)
		)
	var path := _capture_dir.path_join("street_bench_contact.jpg")
	var save_error := contact_sheet.save_jpg(path, 0.72)
	if save_error != OK:
		_failures.append("Contact sheet save error %d" % save_error)
		return
	var encoded := Marshalls.raw_to_base64(FileAccess.get_file_as_bytes(path))
	if encoded.is_empty():
		_failures.append("Contact sheet could not be encoded")
		return
	const CHUNK_SIZE := 3000
	var chunk_count := ceili(float(encoded.length()) / CHUNK_SIZE)
	for chunk_index in range(chunk_count):
		var offset := chunk_index * CHUNK_SIZE
		var chunk := encoded.substr(offset, CHUNK_SIZE)
		print(
			(
				"::notice title=Bench preview %d of %d::BENCH_PREVIEW_CHUNK:%d/%d:%s"
				% [chunk_index + 1, chunk_count, chunk_index + 1, chunk_count, chunk]
			)
		)


func _wait_frames(count: int) -> void:
	for _frame in range(count):
		await get_tree().process_frame


func _finish(exit_code: int, message: String = "") -> void:
	if not message.is_empty():
		push_error("[BENCH_CAPTURE] " + message)
	get_tree().quit(exit_code)
