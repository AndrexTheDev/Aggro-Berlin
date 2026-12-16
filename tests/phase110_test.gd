extends Node
## Phase 110 — Jolt-backed ground support, slope, clearance, and snap regressions.

var _failures: Array[String] = []
var _streamer: WorldStreamer


func _ready() -> void:
	_build_fixtures()
	# Use the existing WorldStreamer methods without starting its live chunk loop.
	_streamer = WorldStreamer.new()
	_check_lod1_audit_eligibility()
	await get_tree().physics_frame
	await get_tree().physics_frame

	var space := get_viewport().get_world_3d().direct_space_state
	_check_flat_support(space)
	_check_curb_overhang(space)
	_check_slope_rejection(space)
	_check_natural_slope_alignment(space)
	_check_wall_and_area_clearance(space)
	await _check_vegetation_height_snap()
	await _check_phase90_feature_snap()

	if _failures.is_empty():
		print("[P110] PASS — Jolt support, curb, slope, overlap, and snap checks")
	else:
		print("[P110] FAIL — %d errors: %s" % [_failures.size(), str(_failures)])
	_streamer.free()
	get_tree().quit(0 if _failures.is_empty() else 1)


func _check_lod1_audit_eligibility() -> void:
	_check(
		"lod0_audit_enabled",
		WorldStreamer._placement_audit_lod_supported(0),
		"LOD0 must be audited"
	)
	_check(
		"lod1_audit_enabled",
		WorldStreamer._placement_audit_lod_supported(1),
		"LOD1 tree MultiMeshes must be audited"
	)
	_check(
		"lod2_audit_disabled",
		not WorldStreamer._placement_audit_lod_supported(2),
		"LOD2 has no placement colliders"
	)
	var chunk_root := Node3D.new()
	var trees := MultiMeshInstance3D.new()
	trees.set_meta("placement_kind", "tree")
	chunk_root.add_child(trees)
	_check(
		"lod1_tree_target_detected",
		_streamer._chunk_has_placement_targets(chunk_root),
		"LOD1 tree MultiMesh metadata must enter the post-sync audit queue"
	)
	chunk_root.free()


func _build_fixtures() -> void:
	_add_box_body("PlacementGround", Vector3(0.0, -0.1, 0.0), Vector3(60.0, 0.2, 60.0), true)
	_add_box_body("Curb", Vector3(5.5, 0.1, -15.0), Vector3(0.5, 0.2, 6.0), false)
	var ramp := _add_box_body(
		"SteepPlacementRamp", Vector3(12.0, 1.0, -15.0), Vector3(6.0, 0.2, 6.0), true
	)
	ramp.rotation.z = deg_to_rad(35.0)
	var gentle_ramp := _add_box_body(
		"GentlePlacementRamp", Vector3(22.0, 2.0, 15.0), Vector3(8.0, 0.2, 8.0), true
	)
	gentle_ramp.rotation.z = deg_to_rad(8.0)
	_add_box_body("ClearanceWall", Vector3(-5.4, 1.0, 12.0), Vector3(0.4, 2.0, 2.0), false)
	_add_area("RoadClearanceArea", Vector3(15.0, 1.0, -15.0), Vector3(2.0, 2.0, 2.0))


func _add_box_body(
	node_name: String, position: Vector3, size: Vector3, placement_ground: bool
) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = position
	if placement_ground:
		body.set_meta("placement_ground", true)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	add_child(body)
	return body


func _add_area(node_name: String, position: Vector3, size: Vector3) -> Area3D:
	var area := Area3D.new()
	area.name = node_name
	area.collision_layer = 32
	area.collision_mask = 0
	area.position = position
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	area.add_child(collision)
	add_child(area)
	return area


func _check_flat_support(space: PhysicsDirectSpaceState3D) -> void:
	var result := _query(
		space, Vector3(-15.0, 0.0, -15.0), Vector2(0.4, 0.4), Vector3(0.8, 1.0, 0.8)
	)
	_check(
		"flat_supported",
		bool(result.get("ok", false)),
		"flat ground with all four support rays should pass: %s" % str(result)
	)
	_check(
		"flat_ground_y",
		is_zero_approx(float(result.get("ground_y", 99.0))),
		"flat Jolt surface should resolve to y=0"
	)


func _check_curb_overhang(space: PhysicsDirectSpaceState3D) -> void:
	var result := _query(space, Vector3(5.0, 0.0, -15.0), Vector2(0.4, 0.4), Vector3(0.8, 1.0, 0.8))
	_check(
		"curb_overhang_rejected",
		result.get("reason", "") == "unsupported_corner",
		"corner touching a curb must not be treated as supported: %s" % str(result)
	)


func _check_slope_rejection(space: PhysicsDirectSpaceState3D) -> void:
	var result := _query(
		space, Vector3(12.0, 1.0, -15.0), Vector2(0.4, 0.4), Vector3(0.8, 1.0, 0.8), 12.0
	)
	_check(
		"steep_slope_rejected",
		result.get("reason", "") == "slope_too_steep",
		"35-degree Jolt surface must exceed the allowed slope: %s" % str(result)
	)


func _check_natural_slope_alignment(space: PhysicsDirectSpaceState3D) -> void:
	var result := _query(
		space, Vector3(22.0, 2.0, 15.0), Vector2(1.0, 1.0), Vector3(2.2, 1.5, 2.2), 12.0, true
	)
	_check(
		"gentle_natural_slope_supported",
		bool(result.get("ok", false)),
		"aligned support plane should pass on a consistent 8-degree slope: %s" % str(result)
	)
	if bool(result.get("ok", false)):
		var placement_basis: Basis = result["basis"]
		var hit_normal: Vector3 = result["normal"]
		_check(
			"natural_alignment_matches_surface",
			placement_basis.y.dot(hit_normal) > 0.999,
			"natural prop up-axis should follow the Jolt surface normal"
		)


func _check_wall_and_area_clearance(space: PhysicsDirectSpaceState3D) -> void:
	var wall_result := _query(
		space, Vector3(-6.0, 0.0, 12.0), Vector2(0.3, 0.3), Vector3(0.8, 1.0, 0.8)
	)
	_check(
		"wall_overlap_rejected",
		wall_result.get("reason", "") == "overlap",
		"nearby wall intersecting the padded box must be rejected: %s" % str(wall_result)
	)
	var area_result := _query(
		space, Vector3(15.0, 0.0, -15.0), Vector2(0.3, 0.3), Vector3(0.8, 1.0, 0.8)
	)
	_check(
		"area_overlap_rejected",
		area_result.get("reason", "") == "overlap",
		"Area3D road exclusion must be included in clearance queries: %s" % str(area_result)
	)


func _check_vegetation_height_snap() -> void:
	var vegetation := MultiMeshInstance3D.new()
	vegetation.name = "TerrainHeightMismatchFixture"
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = BoxMesh.new()
	multimesh.instance_count = 1
	multimesh.set_instance_transform(
		0, Transform3D(Basis().scaled(Vector3.ONE * 0.2), Vector3(-15.0, 10.0, 15.0))
	)
	vegetation.multimesh = multimesh
	vegetation.set_meta("placement_kind", "fixture_vegetation")
	vegetation.set_meta("placement_footprint_radius", 0.2)
	vegetation.set_meta("placement_max_slope_deg", 30.0)
	vegetation.set_meta("placement_natural", true)
	add_child(vegetation)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var space := get_viewport().get_world_3d().direct_space_state
	var resolved := _streamer._resolve_vegetation_transform(
		vegetation, multimesh.get_instance_transform(0), space
	)
	_check(
		"terrain_height_mismatch_resolved",
		bool(resolved.get("ok", false)),
		"Jolt correction should accept a supported vegetation sample: %s" % str(resolved)
	)
	if bool(resolved.get("ok", false)):
		var corrected: Transform3D = resolved["transform"]
		_check(
			"vegetation_snapped_to_jolt",
			absf(corrected.origin.y) <= 0.001,
			"source y=10 must be corrected to the Jolt surface y=0"
		)
	vegetation.queue_free()


func _check_phase90_feature_snap() -> void:
	var kinds := [
		WorldFeatureFactory.RUIN,
		WorldFeatureFactory.WRECKED_CAR,
		WorldFeatureFactory.TREEHOUSE,
	]
	var positions := [
		Vector3(-20.0, 10.0, 20.0),
		Vector3(0.0, 10.0, 20.0),
		Vector3(-20.0, 10.0, -20.0),
	]
	for i in kinds.size():
		var kind: int = kinds[i]
		var feature := WorldFeatureFactory.build(kind, 9110 + kind)
		feature.position = positions[i]
		add_child(feature)
		await get_tree().physics_frame
		await get_tree().physics_frame
		var space := get_viewport().get_world_3d().direct_space_state
		# A road aligned with the chunk's Z tangent exercises urban orientation;
		# the treehouse instead follows the sampled surface normal.
		var resolved := _streamer._audit_world_feature(feature, Vector2i(4, 1), true, space)
		var kind_name := WorldFeatureFactory.feature_name(kind)
		_check(
			"phase90_%s_snap" % kind_name.to_lower(),
			resolved and feature.has_meta("placement_audited"),
			"%s candidate y=10 should be audited and snapped" % kind_name
		)
		if resolved:
			_check(
				"phase90_%s_ground_y" % kind_name.to_lower(),
				absf(feature.global_position.y) <= 0.001,
				"%s should land on the Jolt y=0 surface" % kind_name
			)
			if kind == WorldFeatureFactory.TREEHOUSE:
				_check(
					"phase90_treehouse_surface_up",
					feature.global_basis.y.dot(Vector3.UP) > 0.999,
					"natural treehouse up-axis should follow the flat surface normal"
				)
			else:
				_check(
					"phase90_%s_road_tangent" % kind_name.to_lower(),
					feature.global_basis.z.dot(Vector3.BACK) > 0.999,
					"urban feature forward axis should align with the road's Z tangent"
				)
		feature.queue_free()


func _query(
	space: PhysicsDirectSpaceState3D,
	candidate: Vector3,
	footprint_half: Vector2,
	clearance_size: Vector3,
	max_slope_deg: float = 8.0,
	align_to_normal: bool = false
) -> Dictionary:
	return PhysicsValidator.validate_prop_placement(
		space,
		candidate,
		0.0,
		footprint_half,
		clearance_size,
		1,
		1 | 4 | 32,
		max_slope_deg,
		0.05,
		align_to_normal
	)


func _check(label: String, ok: bool, detail: String) -> void:
	if ok:
		return
	_failures.append("%s: %s" % [label, detail])
	print("[P110] FAIL: %s — %s" % [label, detail])
