class_name TransitDoor
extends StaticBody3D
## ============================================================
## TransitDoor — station-interactive volume + lightweight sliding door visuals.
## Collision interlock is immediate; the two leaf panels animate over 0.48 s.
## Bus/train door geometry is generated once as small box meshes and shared.
## ============================================================

const DOOR_ANIM_DURATION := 0.48

static var _mesh_cache: Dictionary = {}
static var _panel_material: Material
static var _recess_material: Material

var line_id: String = ""
var bus: bool = false
var taxi: bool = false
var train_length := 16.0
var _is_open := false
var _door_ratio := 0.0
var _panel_sets: Array[Dictionary] = []
var _door_tween: Tween


func _init() -> void:
	collision_layer = 0
	collision_mask = 0


func _ready() -> void:
	_build_interaction_volume()
	_build_sliding_visuals()
	collision_layer = 32 if _is_open else 0
	_set_door_ratio(1.0 if _is_open else 0.0)


func _build_interaction_volume() -> void:
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	if taxi:
		shape.size = Vector3(2.2, 1.6, 4.4)
		col.position = Vector3(0, 0.9, 0)
	else:
		shape.size = Vector3(9.0, 2.8, 2.6) if bus else Vector3(20.0, 3.2, 3.0)
		col.position = Vector3(0, 1.5 if bus else 1.7, 0)
	col.shape = shape
	add_child(col)


func _build_sliding_visuals() -> void:
	# Taxi meshes have model-specific geometry; do not guess a door pivot/size.
	if taxi:
		return
	var door_centers: Array = [3.0] if bus else [
		-train_length * 0.34, -train_length * 0.11, train_length * 0.11, train_length * 0.34,
	]
	var opening_width := 1.50 if bus else 1.42
	var panel_width := (opening_width - 0.04) * 0.5
	var door_height := 2.00 if bus else 2.08
	var center_y := 1.35 if bus else 1.40
	var shell_z := 1.25 if bus else 1.30
	var panels_z := shell_z + 0.095
	var portal_mesh := _box_mesh(Vector3(opening_width, door_height, 0.025))
	var panel_mesh := _box_mesh(Vector3(panel_width, door_height - 0.06, 0.08))
	var panel_mat := _get_panel_material()
	var recess_mat := _get_recess_material()

	for side in [-1.0, 1.0]:
		var recess_mm := _new_multimesh(portal_mesh, door_centers.size())
		var recess_visual := MultiMeshInstance3D.new()
		recess_visual.name = "DoorRecess_%s" % ("left" if side < 0.0 else "right")
		recess_visual.multimesh = recess_mm
		recess_visual.material_override = recess_mat
		recess_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(recess_visual)

		var panel_mm := _new_multimesh(panel_mesh, door_centers.size() * 2)
		var panel_visual := MultiMeshInstance3D.new()
		panel_visual.name = "DoorPanels_%s" % ("left" if side < 0.0 else "right")
		panel_visual.multimesh = panel_mm
		panel_visual.material_override = panel_mat
		panel_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(panel_visual)

		var closed: Array[Transform3D] = []
		var open_offsets: Array[Vector3] = []
		var instance_index := 0
		var door_index := 0
		for center_value in door_centers:
			var center_x := float(center_value)
			recess_mm.set_instance_transform(
				door_index,
				Transform3D(Basis(), Vector3(center_x, center_y, side * (shell_z + 0.035)))
			)
			for leaf in 2:
				var direction := -1.0 if leaf == 0 else 1.0
				var origin := Vector3(center_x + direction * panel_width * 0.5, center_y,
					side * panels_z)
				var base := Transform3D(Basis(), origin)
				closed.append(base)
				open_offsets.append(Vector3(direction * (panel_width + 0.045), 0.0, 0.0))
				panel_mm.set_instance_transform(instance_index, base)
				instance_index += 1
			door_index += 1
		_panel_sets.append({
			"multimesh": panel_mm,
			"closed": closed,
			"open_offsets": open_offsets,
		})


func _new_multimesh(mesh: Mesh, count: int) -> MultiMesh:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	multi.instance_count = count
	return multi


func _box_mesh(size: Vector3) -> BoxMesh:
	var key := "%0.3f_%0.3f_%0.3f" % [size.x, size.y, size.z]
	if not _mesh_cache.has(key):
		var mesh := BoxMesh.new()
		mesh.size = size
		_mesh_cache[key] = mesh
	return _mesh_cache[key] as BoxMesh


func _get_panel_material() -> Material:
	if _panel_material != null:
		return _panel_material
	if has_node("/root/MatLib"):
		_panel_material = MatLib.get_mat("poi_dark")
	else:
		var material := StandardMaterial3D.new()
		material.albedo_color = Color("303943")
		material.roughness = 0.82
		_panel_material = material
	return _panel_material


func _get_recess_material() -> Material:
	if _recess_material == null:
		var material := StandardMaterial3D.new()
		material.albedo_color = Color("080b0e")
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_recess_material = material
	return _recess_material


func set_open(open: bool, animate: bool = true) -> void:
	_is_open = open
	# Gameplay/interaction interlock closes immediately on departure. Visual leaves
	# then complete their short slide while the vehicle begins moving.
	collision_layer = 32 if open else 0
	if _panel_sets.is_empty():
		return
	if _door_tween != null and _door_tween.is_running():
		_door_tween.kill()
	var target := 1.0 if open else 0.0
	if not animate:
		_set_door_ratio(target)
		return
	if is_equal_approx(_door_ratio, target):
		return
	_door_tween = create_tween()
	_door_tween.tween_method(_set_door_ratio, _door_ratio, target, DOOR_ANIM_DURATION)
	_door_tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


func _set_door_ratio(ratio: float) -> void:
	_door_ratio = clampf(ratio, 0.0, 1.0)
	for panel_set in _panel_sets:
		var multi: MultiMesh = panel_set["multimesh"]
		var closed: Array[Transform3D] = panel_set["closed"]
		var offsets: Array[Vector3] = panel_set["open_offsets"]
		for i in closed.size():
			var transform := closed[i]
			transform.origin += offsets[i] * _door_ratio
			multi.set_instance_transform(i, transform)


func is_open() -> bool:
	return _is_open


func get_open_ratio() -> float:
	return _door_ratio


func is_animating() -> bool:
	return _door_tween != null and _door_tween.is_running()


func get_panel_instance_count() -> int:
	var total := 0
	for panel_set in _panel_sets:
		var closed: Array = panel_set["closed"]
		total += closed.size()
	return total


func on_interact(_player: Node) -> void:
	var grp := "transit_system"
	if taxi:
		grp = "taxi_service"
	elif bus:
		grp = "transit_bus"
	var ts := get_tree().get_first_node_in_group(grp)
	if ts != null and ts.has_method("board"):
		ts.call("board", line_id)


func get_interact_hint() -> String:
	return "[E] Einsteigen (%s)" % line_id
