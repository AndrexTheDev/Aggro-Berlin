extends SceneTree

const SMOKE_GLB := "res://assets/models/generated/ci/blender_pipeline_smoke.glb"
const AIRCRAFT_ASSETS := [
	{
		"path": "res://assets/models/generated/vehicles/small_aircraft_lod0.glb",
		"name": "small_aircraft",
		"rotors": false,
		"min_triangles": 200,
		"max_triangles": 5000,
	},
	{
		"path": "res://assets/models/generated/vehicles/helicopter_lod0.glb",
		"name": "helicopter",
		"rotors": true,
		"min_triangles": 200,
		"max_triangles": 5000,
	},
	{
		"path": "res://assets/models/generated/vehicles/police_helicopter_lod0.glb",
		"name": "police_helicopter",
		"rotors": true,
		"min_triangles": 200,
		"max_triangles": 5000,
	},
]
const STREET_FURNITURE_ASSETS := [
	{"path": "res://assets/models/generated/props/street_bench_lod0.glb", "name": "street_bench"},
	{"path": "res://assets/models/generated/props/street_bin_lod0.glb", "name": "street_bin"},
	{"path": "res://assets/models/generated/props/street_bollard_lod0.glb", "name": "street_bollard"},
]
const BERLIN_FACADE_ASSETS := [
	{"path": "res://assets/models/generated/environment/berlin_altbau_window_bay_lod0.glb", "name": "berlin_altbau_window_bay"},
	{"path": "res://assets/models/generated/environment/berlin_altbau_balcony_lod0.glb", "name": "berlin_altbau_balcony"},
	{"path": "res://assets/models/generated/environment/berlin_plattenbau_loggia_lod0.glb", "name": "berlin_plattenbau_loggia"},
]


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if not _check_scene(SMOKE_GLB, "smoke", false, 1, 1000, false):
		return
	for asset in AIRCRAFT_ASSETS:
		if not _check_scene(asset["path"], asset["name"], asset["rotors"], asset["min_triangles"], asset["max_triangles"], true):
			return
	for asset in STREET_FURNITURE_ASSETS:
		if not _check_scene(asset["path"], asset["name"], false, 12, 1500, true):
			return
	for asset in BERLIN_FACADE_ASSETS:
		if not _check_scene(asset["path"], asset["name"], false, 12, 1800, false):
			return
	print("GODOT_GLB_IMPORT_OK smoke=1 aircraft=3 street_furniture=3 berlin_facade=3")
	quit(0)


func _check_scene(path: String, label: String, require_rotors: bool, min_triangles: int, max_triangles: int, check_ground_pivot: bool) -> bool:
	# Load from the source GLB directly so this isolated CI test does not depend
	# on the editor's per-machine .godot/imported cache being pre-populated.
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	var load_error := document.append_from_file(path, state)
	if load_error != OK:
		return _fail("Godot GLTFDocument could not load %s (%s): %s" % [label, path, error_string(load_error)])
	var instance := document.generate_scene(state)
	if instance == null:
		return _fail("Godot GLTFDocument could not instantiate %s: %s" % [label, path])
	root.add_child(instance)
	var mesh_nodes := instance.find_children("*", "MeshInstance3D", true, false)
	if mesh_nodes.is_empty():
		instance.queue_free()
		return _fail("%s contains no MeshInstance3D" % label)
	if label != "smoke" and mesh_nodes.size() > 6:
		instance.queue_free()
		return _fail("%s uses %d mesh nodes (maximum 6 per asset)" % [label, mesh_nodes.size()])
	var triangles := 0
	var material_count := 0
	var bounds_min := Vector3(INF, INF, INF)
	var bounds_max := Vector3(-INF, -INF, -INF)
	for node in mesh_nodes:
		var mesh_instance := node as MeshInstance3D
		if mesh_instance.mesh == null or mesh_instance.mesh.get_surface_count() == 0:
			instance.queue_free()
			return _fail("%s has an empty MeshInstance3D: %s" % [label, node.name])
		for surface in mesh_instance.mesh.get_surface_count():
			var arrays := mesh_instance.mesh.surface_get_arrays(surface)
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			for vertex in vertices:
				var world_point := mesh_instance.global_transform * vertex
				bounds_min = Vector3(minf(bounds_min.x, world_point.x), minf(bounds_min.y, world_point.y), minf(bounds_min.z, world_point.z))
				bounds_max = Vector3(maxf(bounds_max.x, world_point.x), maxf(bounds_max.y, world_point.y), maxf(bounds_max.z, world_point.z))
			triangles += int(indices.size() / 3) if not indices.is_empty() else int(vertices.size() / 3)
			if mesh_instance.mesh.surface_get_material(surface) != null:
				material_count += 1
	if triangles < min_triangles or triangles > max_triangles:
		instance.queue_free()
		return _fail("%s triangle budget is %d (expected %d..%d)" % [label, triangles, min_triangles, max_triangles])
	if material_count == 0:
		instance.queue_free()
		return _fail("%s imported without any exported material" % label)
	if material_count > 7:
		instance.queue_free()
		return _fail("%s uses %d material surfaces (maximum 7 per asset)" % [label, material_count])
	if check_ground_pivot:
		if absf(bounds_min.y) > 0.03:
			instance.queue_free()
			return _fail("%s ground pivot is %.3f m from the lowest mesh point" % [label, bounds_min.y])
		var max_dimensions := Vector3(12.0, 4.0, 10.0) if label == "small_aircraft" else Vector3(11.0, 4.0, 10.0)
		var dimensions := bounds_max - bounds_min
		if dimensions.x > max_dimensions.x or dimensions.y > max_dimensions.y or dimensions.z > max_dimensions.z:
			instance.queue_free()
			return _fail("%s imported dimensions exceed budget: %s m" % [label, str(dimensions)])
	if require_rotors:
		for pivot_name in ["MainRotorPivot", "TailRotorPivot"]:
			if instance.find_child(pivot_name, true, false) == null:
				instance.queue_free()
				return _fail("%s is missing named animated pivot %s" % [label, pivot_name])
	print("GODOT_GLB_ASSET_OK name=%s meshes=%d triangles=%d materials=%d" % [label, mesh_nodes.size(), triangles, material_count])
	instance.queue_free()
	return true


func _fail(message: String) -> bool:
	push_error(message)
	quit(1)
	return false
