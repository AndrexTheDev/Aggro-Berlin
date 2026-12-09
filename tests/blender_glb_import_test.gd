extends SceneTree

const SMOKE_GLB := "res://tests/blender_pipeline_smoke.glb"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed := ResourceLoader.load(SMOKE_GLB, "PackedScene") as PackedScene
	if packed == null:
		_fail("Godot did not import the headless Blender GLB as a PackedScene: " + SMOKE_GLB)
		return

	var instance := packed.instantiate()
	if instance == null:
		_fail("Imported GLB PackedScene could not be instantiated")
		return

	var mesh_nodes := instance.find_children("*", "MeshInstance3D", true, false)
	if mesh_nodes.is_empty():
		instance.free()
		_fail("Imported GLB scene contains no MeshInstance3D")
		return

	var mesh_instance := mesh_nodes[0] as MeshInstance3D
	if mesh_instance.mesh == null or mesh_instance.mesh.get_surface_count() < 1:
		instance.free()
		_fail("Imported GLB mesh has no renderable surfaces")
		return
	if mesh_instance.mesh.surface_get_material(0) == null:
		instance.free()
		_fail("Imported GLB did not retain its exported Principled material")
		return

	print("GODOT_GLB_IMPORT_OK surfaces=%d" % mesh_instance.mesh.get_surface_count())
	instance.free()
	quit(0)


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
