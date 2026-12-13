class_name WorldFeatureFactory
extends RefCounted
## Low-poly, deterministic environmental landmarks used by chunk streaming.
## Each landmark has one merged primary mesh and a small static collider set.

const RUIN := 3
const WRECKED_CAR := 4
const TREEHOUSE := 5


static func placement_spec(kind: int) -> Dictionary:
	match kind:
		RUIN:
			return {
				"footprint_half": Vector2(3.6, 3.0),
				"clearance_size": Vector3(7.2, 3.2, 6.0),
				"max_slope_deg": 8.0,
				"natural": false,
			}
		WRECKED_CAR:
			return {
				"footprint_half": Vector2(2.2, 1.05),
				"clearance_size": Vector3(4.5, 2.0, 2.2),
				"max_slope_deg": 6.0,
				"natural": false,
			}
		TREEHOUSE:
			return {
				"footprint_half": Vector2(1.6, 1.5),
				"clearance_size": Vector3(4.2, 7.8, 4.0),
				"max_slope_deg": 12.0,
				"natural": true,
			}
	return {}


static func build(kind: int, seed_value: int) -> StaticBody3D:
	var root := StaticBody3D.new()
	root.name = feature_name(kind)
	root.collision_layer = 1
	root.collision_mask = 0
	root.set_meta("validation_category", "prop_world")
	root.set_meta("world_feature_type", kind)
	root.set_meta("placement_requires_jolt", true)
	root.set_meta("placement_natural", kind == TREEHOUSE)
	var primary := SurfaceTool.new()
	primary.begin(Mesh.PRIMITIVE_TRIANGLES)
	var secondary := SurfaceTool.new()
	secondary.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	match kind:
		RUIN:
			_build_ruin(primary, rng)
			_add_mesh(root, primary.commit(), "concrete")
			_add_floor_collider(root, Vector3(0, 0.08, 0), Vector3(7.0, 0.16, 5.8))
			_add_collider(root, Vector3(-2.9, 1.4, 0), Vector3(0.7, 2.8, 5.8))
			_add_collider(root, Vector3(2.2, 1.0, -2.5), Vector3(4.0, 2.0, 0.7))
			_add_collider(root, Vector3(-0.5, 0.7, 2.5), Vector3(4.8, 1.4, 0.7))
			root.set_meta("feature_style", "rubble_shell")
		WRECKED_CAR:
			_build_wreck(primary, secondary, rng)
			_add_mesh(root, primary.commit(), "rust")
			_add_mesh(root, secondary.commit(), "gunmetal")
			_add_collider(root, Vector3(0, 0.65, 0), Vector3(4.2, 1.3, 2.0))
			_add_collider(root, Vector3(0, 1.15, -0.05), Vector3(2.3, 0.9, 1.55))
			root.set_meta("feature_style", "stripped_hatchback")
		TREEHOUSE:
			_build_treehouse(primary, secondary, rng)
			_add_mesh(root, primary.commit(), "wood")
			_add_mesh(root, secondary.commit(), "leaf")
			for x in [-1.45, 1.45]:
				for z in [-1.35, 1.35]:
					_add_collider(root, Vector3(x, 2.2, z), Vector3(0.24, 4.4, 0.24))
			_add_collider(root, Vector3(0, 4.25, 0), Vector3(3.5, 0.25, 3.2))
			_add_collider(root, Vector3(0, 5.45, 0), Vector3(2.7, 2.1, 2.3))
			root.set_meta("feature_style", "forest_treehouse")
		_:
			root.queue_free()
			return null
	return root


static func feature_name(kind: int) -> String:
	match kind:
		RUIN:
			return "RuinedOutbuilding"
		WRECKED_CAR:
			return "WreckedCar"
		TREEHOUSE:
			return "Treehouse"
	return "UnknownWorldFeature"


static func _build_ruin(st: SurfaceTool, rng: RandomNumberGenerator) -> void:
	# Broken, low walls with varied heights, a collapsed corner and rubble.
	var left_h := rng.randf_range(1.8, 2.8)
	var back_h := rng.randf_range(1.1, 2.0)
	_append_box(st, Vector3(-3.1, left_h * 0.5, 0), Vector3(0.48, left_h, 5.8))
	_append_box(st, Vector3(1.4, back_h * 0.5, -2.65), Vector3(3.8, back_h, 0.48))
	_append_box(st, Vector3(-0.5, 0.48, 2.65), Vector3(4.4, 0.96, 0.48))
	_append_box(st, Vector3(2.8, 0.55, 0.2), Vector3(0.5, 1.1, 4.5))
	for i in 5:
		var p := Vector3(
			rng.randf_range(-2.2, 2.1), 0.25 + rng.randf_range(0, 0.25), rng.randf_range(-1.8, 1.9)
		)
		_append_box(st, p, Vector3(rng.randf_range(0.35, 0.9), 0.3, rng.randf_range(0.35, 0.8)))


static func _build_wreck(body: SurfaceTool, glass: SurfaceTool, rng: RandomNumberGenerator) -> void:
	# A deliberately static, non-drivable prop: collapsed shell, hood, cabin,
	# bumpers and four low-poly wheel forms; no engine/vehicle AI overhead.
	var roll := rng.randf_range(-0.035, 0.035)
	var basis := Basis(Vector3.FORWARD, roll)
	_append_transformed_box(
		body, Transform3D(basis, Vector3.ZERO), Vector3(0, 0.62, 0), Vector3(4.1, 0.72, 1.9)
	)
	_append_transformed_box(
		body, Transform3D(basis, Vector3.ZERO), Vector3(-1.25, 0.98, 0), Vector3(1.45, 0.32, 1.85)
	)
	_append_transformed_box(
		body, Transform3D(basis, Vector3.ZERO), Vector3(0.48, 1.1, 0), Vector3(1.75, 0.3, 1.7)
	)
	_append_transformed_box(
		body, Transform3D(basis, Vector3.ZERO), Vector3(0, 1.35, 0), Vector3(1.65, 0.9, 1.55)
	)
	_append_transformed_box(
		body, Transform3D(basis, Vector3.ZERO), Vector3(0, 0.36, -1.0), Vector3(4.3, 0.24, 0.18)
	)
	_append_transformed_box(
		body, Transform3D(basis, Vector3.ZERO), Vector3(0, 0.32, 1.0), Vector3(4.2, 0.2, 0.16)
	)
	for x in [-1.25, 1.25]:
		for z in [-0.98, 0.98]:
			var wheel := CylinderMesh.new()
			wheel.top_radius = 0.38
			wheel.bottom_radius = 0.38
			wheel.height = 0.22
			wheel.radial_segments = 8
			body.append_from(
				wheel, 0, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(x, 0.4, z))
			)
	# Broken windshield and missing side windows; dark glass remains as fragments.
	_append_transformed_box(
		glass, Transform3D(basis, Vector3.ZERO), Vector3(-0.42, 1.37, 0), Vector3(0.55, 0.62, 1.28)
	)
	_append_transformed_box(
		glass,
		Transform3D(basis, Vector3.ZERO),
		Vector3(0.76, 1.36, -0.48),
		Vector3(0.75, 0.08, 0.12)
	)


static func _build_treehouse(
	wood: SurfaceTool, leaves: SurfaceTool, rng: RandomNumberGenerator
) -> void:
	# Stilt platform, small cabin, pitched-looking roof and a climbable ladder.
	for x in [-1.45, 1.45]:
		for z in [-1.35, 1.35]:
			_append_box(wood, Vector3(x, 2.2, z), Vector3(0.22, 4.4, 0.22))
	_append_box(wood, Vector3(0, 4.25, 0), Vector3(3.7, 0.25, 3.4))
	_append_box(wood, Vector3(0, 5.35, 0), Vector3(2.8, 2.0, 2.4))
	for side in [-1.0, 1.0]:
		var roof_basis := Basis(Vector3.FORWARD, -side * 0.34)
		var roof_transform := Transform3D(roof_basis, Vector3(side * 0.78, 6.68, 0))
		_append_transformed_box(wood, roof_transform, Vector3.ZERO, Vector3(1.9, 0.18, 2.8))
	# Ladder rungs on the near face.
	_append_box(wood, Vector3(-0.35, 2.1, 1.78), Vector3(0.1, 4.0, 0.1))
	_append_box(wood, Vector3(0.35, 2.1, 1.78), Vector3(0.1, 4.0, 0.1))
	for i in 7:
		_append_box(wood, Vector3(0, 0.5 + float(i) * 0.53, 1.78), Vector3(0.82, 0.09, 0.12))
	# A few low-poly canopy clusters; one shared leaf material / draw per chunk.
	for i in 4:
		var x := rng.randf_range(-2.4, 2.4)
		var z := rng.randf_range(-2.4, 2.4)
		var crown := SphereMesh.new()
		crown.radius = rng.randf_range(1.0, 1.5)
		crown.height = crown.radius * 1.7
		crown.radial_segments = 7
		crown.rings = 4
		leaves.append_from(
			crown, 0, Transform3D(Basis(), Vector3(x, 7.0 + rng.randf_range(0, 0.8), z))
		)


static func _add_mesh(parent: Node3D, mesh: Mesh, material_key: String) -> void:
	if mesh == null or mesh.get_surface_count() == 0:
		return
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = MatLib.get_mat(material_key)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(instance)


static func _add_floor_collider(parent: StaticBody3D, pos: Vector3, size: Vector3) -> void:
	_add_collider(parent, pos, size)


static func _add_collider(parent: StaticBody3D, pos: Vector3, size: Vector3) -> void:
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	col.position = pos
	parent.add_child(col)


static func _append_box(st: SurfaceTool, pos: Vector3, size: Vector3) -> void:
	_append_transformed_box(st, Transform3D.IDENTITY, pos, size)


static func _append_transformed_box(
	st: SurfaceTool, xf: Transform3D, pos: Vector3, size: Vector3
) -> void:
	var h := size * 0.5
	var faces := [
		[
			Vector3(0, 0, 1),
			[
				Vector3(-h.x, -h.y, h.z),
				Vector3(h.x, -h.y, h.z),
				Vector3(h.x, h.y, h.z),
				Vector3(-h.x, h.y, h.z)
			]
		],
		[
			Vector3(0, 0, -1),
			[
				Vector3(h.x, -h.y, -h.z),
				Vector3(-h.x, -h.y, -h.z),
				Vector3(-h.x, h.y, -h.z),
				Vector3(h.x, h.y, -h.z)
			]
		],
		[
			Vector3(1, 0, 0),
			[
				Vector3(h.x, -h.y, h.z),
				Vector3(h.x, -h.y, -h.z),
				Vector3(h.x, h.y, -h.z),
				Vector3(h.x, h.y, h.z)
			]
		],
		[
			Vector3(-1, 0, 0),
			[
				Vector3(-h.x, -h.y, -h.z),
				Vector3(-h.x, -h.y, h.z),
				Vector3(-h.x, h.y, h.z),
				Vector3(-h.x, h.y, -h.z)
			]
		],
		[
			Vector3(0, 1, 0),
			[
				Vector3(-h.x, h.y, h.z),
				Vector3(h.x, h.y, h.z),
				Vector3(h.x, h.y, -h.z),
				Vector3(-h.x, h.y, -h.z)
			]
		],
		[
			Vector3(0, -1, 0),
			[
				Vector3(-h.x, -h.y, -h.z),
				Vector3(h.x, -h.y, -h.z),
				Vector3(h.x, -h.y, h.z),
				Vector3(-h.x, -h.y, h.z)
			]
		],
	]
	var uvs := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	var tri_order := [0, 2, 1, 0, 3, 2]
	for face in faces:
		var normal: Vector3 = xf.basis * face[0]
		var vertices: Array = face[1]
		for i in 6:
			var vi: int = tri_order[i]
			st.set_normal(normal)
			st.set_uv(uvs[vi])
			st.add_vertex(xf * (pos + vertices[vi]))
