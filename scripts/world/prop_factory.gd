class_name PropFactory
extends RefCounted
## ============================================================
## PropFactory — Gepoolte, geteilte Physik-Props (HL2-Sandbox)
## ------------------------------------------------------------
## PERFORMANCE:
##  * Meshes & Shapes werden EINMALIG erzeugt und von allen Instanzen
##    geteilt (static var) -> 1 Mesh im VRAM für 100 Fässer.
##  * Convex-Primitive (Box/Cylinder/Capsule) statt Concave-Trimesh.
##  * can_sleep=true + Jolt-Sleeping: ruhende Props kosten 0 % CPU.
##  * Massen-Realismus: Fass 25 kg, Kiste 12 kg, Stuhl 6 kg,
##    Gasflasche 15 kg, Reifen 8 kg, Heizkörper 60 kg (zu schwer zum
##    Greifen -> nur Manipulator/Tritt, Phase 3).
## ============================================================

static var _mesh_cache: Dictionary = {}
static var _shape_cache: Dictionary = {}


static func _get_mesh(key: String, size: Vector3, kind: String) -> Mesh:
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var m: Mesh
	match kind:
		"box":
			var bm := BoxMesh.new()
			bm.size = size
			m = bm
		"cylinder":
			var cm := CylinderMesh.new()
			cm.top_radius = size.x
			cm.bottom_radius = size.x
			cm.height = size.y
			cm.radial_segments = 12   # Low-Poly-Silhouette
			m = cm
		"capsule":
			var cp := CapsuleMesh.new()
			cp.radius = size.x
			cp.height = size.y
			cp.radial_segments = 10
			m = cp
		"torus":
			var tm := TorusMesh.new()
			tm.inner_radius = size.x
			tm.outer_radius = size.y
			tm.rings = 10
			tm.ring_segments = 8
			m = tm
	_mesh_cache[key] = m
	return m


static func _get_shape(key: String, size: Vector3, kind: String) -> Shape3D:
	if _shape_cache.has(key):
		return _shape_cache[key]
	var s: Shape3D
	match kind:
		"box":
			var bs := BoxShape3D.new()
			bs.size = size
			s = bs
		"cylinder":
			var cs := CylinderShape3D.new()
			cs.radius = size.x
			cs.height = size.y
			s = cs
		"capsule":
			var cp := CapsuleShape3D.new()
			cp.radius = size.x
			cp.height = size.y
			s = cp
	_shape_cache[key] = s
	return s


## MatLib-Materialname -> PhysicsMatLib-Oberflächentyp (Phase 36).
static func _phys_kind_for(mat: String) -> String:
	match mat:
		"rust", "metal", "hull", "gunmetal":
			return "metal"
		"wood", "deck", "plywood":
			return "wood"
		"brick":
			return "brick"
		"concrete", "roof", "riverbed":
			return "concrete"
		"plaster", "rubble_plaster", "park_path":
			return "concrete"
		"boots", "tire":
			return "rubber"
		"glass", "window":
			return "glass"
		"grass", "park_lawn", "leaf", "bush", "pine":
			return "grass"
		_:
			return "wood"


static func _make_body(parent: Node3D, pos: Vector3, mesh: Mesh, shape: Shape3D, mat: String, mass: float, rot: Vector3 = Vector3.ZERO, script: Script = null, buoyant: bool = false) -> RigidBody3D:
	var body := RigidBody3D.new()
	if script != null:
		body.set_script(script)
	# Validierungs-Profil (AssetValidator): Straßenmöbel/Requisiten.
	body.set_meta("validation_category", "prop_street")
	body.mass = mass
	body.collision_layer = 4          # Props
	body.collision_mask = 1 | 2 | 4 | 8 | 16
	body.can_sleep = true
	body.sleeping = false
	body.linear_damp = 0.05
	body.angular_damp = 0.1
	# Phase 36 (HL2/$surfaceprop): Reibung/Elastizität an Material-Kategorie.
	body.physics_material_override = PhysicsMatLib.get_material(_phys_kind_for(mat))
	# Phase 46 (HL2-Physik): Schwimmfähige Props melden sich bei der
	# Buoyancy-Autoload (Holz/Kunststoffe treiben, Eisen/Stahl sinken).
	# HL2-Impact: Props zerlegen NPCs/Gasflaschen über kinetische Energie.
	body.add_to_group("props")
	body.contact_monitor = true
	body.max_contacts_reported = 4
	if buoyant:
		body.add_to_group("buoyant")
		body.set_meta("buoy_radius", _buoy_radius(shape))
	body.position = pos
	body.rotation = rot
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = MatLib.get_mat(mat)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	body.add_child(mi)
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	parent.add_child(body)
	return body


static func spawn_barrel(parent: Node3D, pos: Vector3) -> RigidBody3D:
	var mesh := _get_mesh("barrel", Vector3(0.32, 0.95, 0), "cylinder")
	var shape := _get_shape("barrel", Vector3(0.32, 0.95, 0), "cylinder")
	return _make_body(parent, pos, mesh, shape, "rust", 25.0, Vector3.ZERO, null, true)   # leere Tonne schwimmt


static func spawn_crate(parent: Node3D, pos: Vector3) -> RigidBody3D:
	var mesh := _get_mesh("crate", Vector3(0.6, 0.6, 0.6), "box")
	var shape := _get_shape("crate", Vector3(0.6, 0.6, 0.6), "box")
	return _make_body(parent, pos, mesh, shape, "wood", 12.0, Vector3(0, randf_range(0, 0.4), 0), null, true)   # Holzkiste schwimmt


static func spawn_chair(parent: Node3D, pos: Vector3) -> RigidBody3D:
	# Stuhl: Sitzfläche + 4 Beine als EIN gemergtes Mesh (1 Draw Call).
	var key := "chair"
	if not _mesh_cache.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_append_box(st, Transform3D(Basis(), Vector3(0, 0.45, 0)), Vector3(0.45, 0.05, 0.45))
		_append_box(st, Transform3D(Basis(), Vector3(0, 0.75, -0.20)), Vector3(0.45, 0.65, 0.05))
		for lx in [-0.18, 0.18]:
			for lz in [-0.18, 0.18]:
				_append_box(st, Transform3D(Basis(), Vector3(lx, 0.22, lz)), Vector3(0.05, 0.45, 0.05))
		_mesh_cache[key] = st.commit()
	var shape := _get_shape("chair", Vector3(0.45, 0.9, 0.45), "box")
	return _make_body(parent, pos, _mesh_cache[key], shape, "wood", 6.0, Vector3.ZERO, null, true)   # Holzstuhl schwimmt


static func spawn_gas_bottle(parent: Node3D, pos: Vector3) -> RigidBody3D:
	var mesh := _get_mesh("gas", Vector3(0.16, 0.85, 0), "capsule")
	var shape := _get_shape("gas", Vector3(0.16, 0.85, 0), "capsule")
	var body := _make_body(parent, pos, mesh, shape, "metal", 15.0, Vector3.ZERO, load("res://scripts/world/gas_bottle.gd"))
	# Roter Ventilkopf als kleines Extra-Mesh (teilt sich Material).
	var valve := MeshInstance3D.new()
	var vm := CylinderMesh.new()
	vm.top_radius = 0.05
	vm.bottom_radius = 0.05
	vm.height = 0.12
	vm.radial_segments = 8
	valve.mesh = vm
	valve.material_override = MatLib.get_mat("rust")
	valve.position = Vector3(0, 0.48, 0)
	body.add_child(valve)
	return body


static func spawn_tire(parent: Node3D, pos: Vector3) -> RigidBody3D:
	var mesh := _get_mesh("tire", Vector3(0.22, 0.36, 0), "torus")
	var shape := _get_shape("tire", Vector3(0.36, 0.22, 0), "cylinder")
	var body := _make_body(parent, pos, mesh, shape, "boots", 8.0, Vector3.ZERO, null, true)   # Reifen schwimmt
	body.rotation = Vector3(PI * 0.5, 0, 0)   # liegend
	return body


static func spawn_radiator(parent: Node3D, pos: Vector3) -> RigidBody3D:
	var mesh := _get_mesh("radiator", Vector3(1.2, 0.9, 0.2), "box")
	var shape := _get_shape("radiator", Vector3(1.2, 0.9, 0.2), "box")
	return _make_body(parent, pos, mesh, shape, "metal", 60.0)


static func _buoy_radius(shape: Shape3D) -> float:
	if shape is CylinderShape3D:
		return maxf(0.12, (shape as CylinderShape3D).radius)
	if shape is BoxShape3D:
		var bs := (shape as BoxShape3D).size
		return maxf(0.12, maxf(bs.x, bs.z) * 0.5)
	if shape is SphereShape3D:
		return maxf(0.12, (shape as SphereShape3D).radius)
	return 0.35


## Hilfsfunktion: Box in SurfaceTool (für Stuhl-Merge), Clockwise-Winding.
static func _append_box(st: SurfaceTool, xf: Transform3D, size: Vector3) -> void:
	var h := size * 0.5
	var faces := [
		[Vector3(0, 0, 1), [Vector3(-h.x, -h.y, h.z), Vector3(h.x, -h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z)]],
		[Vector3(0, 0, -1), [Vector3(h.x, -h.y, -h.z), Vector3(-h.x, -h.y, -h.z), Vector3(-h.x, h.y, -h.z), Vector3(h.x, h.y, -h.z)]],
		[Vector3(1, 0, 0), [Vector3(h.x, -h.y, h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(h.x, h.y, h.z)]],
		[Vector3(-1, 0, 0), [Vector3(-h.x, -h.y, -h.z), Vector3(-h.x, -h.y, h.z), Vector3(-h.x, h.y, h.z), Vector3(-h.x, h.y, -h.z)]],
		[Vector3(0, 1, 0), [Vector3(-h.x, h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(h.x, h.y, -h.z), Vector3(-h.x, h.y, -h.z)]],
		[Vector3(0, -1, 0), [Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, -h.y, h.z), Vector3(-h.x, -h.y, h.z)]],
	]
	var uvs := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	var tri_order := [0, 2, 1, 0, 3, 2]
	for face in faces:
		var n: Vector3 = face[0]
		var verts: Array = face[1]
		st.set_normal(xf.basis * n)
		for i in 6:
			var vi: int = tri_order[i]
			st.set_uv(uvs[vi])
			st.add_vertex(xf * verts[vi])