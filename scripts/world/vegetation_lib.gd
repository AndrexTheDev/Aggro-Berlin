class_name VegetationLib
extends RefCounted
## ============================================================
## VegetationLib — Vegetation (Phase 20, erweitert Phase 42: echte CC0-GLBs)
## ------------------------------------------------------------
## Kiefer (Wald), Laubbaum (Parks), Busch: seit Phase 42 echte, kleine
## Quaternius-CC0-Modelle (q-nature150-*, 23–175 KB, keine Texturen,
## Material-Farben als Vertex-Colors gebacken → 1 Mesh, 1 Material,
## 1 Draw Call pro MultiMesh wie bisher). Grasbüschel bleibt prozedural
## (bewusst klein). Fehlt ein GLB (Template-Build, Datei fehlt), fällt alles
## auf die bisherigen prozeduralen Meshes zurück (Fallback bleibt).
## Verifiziert self-contained: keine externen Bild-/Buffer-URIs im GLB.
## Muster: ProtonScatter/Foliage3D (MIT, nur die Idee der Streuung).
## Kein neues VRAM pro Instanz, keine GPU-Partikel, kein Fremd-Shader.
## ============================================================

enum Species { PINE, LEAF_TREE, BUSH, GRASS }

const NATURE_DIR := "res://assets/models/nature/"
const NATURE_GLB := {
	Species.PINE: "q-nature150-pinetree-1.glb",
	Species.LEAF_TREE: "q-nature150-commontree-1.glb",
	Species.BUSH: "q-nature150-bush-1.glb",
}
## Ziel-Höhen (Modelle sind beliebig, Normalisierung auf Fuß y=0,
## X/Z zentriert, uniform).
const NATURE_HEIGHT := {
	Species.PINE: 5.2,
	Species.LEAF_TREE: 4.6,
	Species.BUSH: 1.1,
}

static var _meshes: Dictionary = {}
static var _nature_mat: StandardMaterial3D = null


## Mesh einer Art (gecacht, von allen MultiMeshes geteilt).
static func get_mesh(species: int) -> Mesh:
	if _meshes.has(species):
		return _meshes[species]
	var m: Mesh = null
	var glb := _nature_glb(species)   # Phase 42: CC0-Modell (null, wenn nicht da/nicht ladbar)
	if glb != null:
		m = glb
	else:
		match species:
			Species.PINE: m = _pine()
			Species.LEAF_TREE: m = _leaf_tree()
			Species.BUSH: m = _bush()
			Species.GRASS: m = _grass()
	_meshes[species] = m
	return m


## Material einer Art. Phase 42: GLB-Pflanzen nutzen ein geteiltes
## Vertex-Color-Material (Farben der Original-Materialien gebacken,
## 1 Surface); sonst MatLib wie bisher. Reihenfolgeunabhängig —
## triggert ggf. selbst den (gecachten) GLB-Load.
static func get_material(species: int) -> StandardMaterial3D:
	if _nature_glb_ok(species):
		return _nature_material()
	match species:
		Species.PINE: return MatLib.get_mat("pine")
		Species.LEAF_TREE: return MatLib.get_mat("leaf")
		Species.BUSH: return MatLib.get_mat("bush")
		Species.GRASS: return MatLib.get_mat("grass")
	return MatLib.get_mat("pine")


## Kiefer: Kegel + Stamm (wie die bestehende WorldStreamer-Kiefer).
static func _pine() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var foliage := CylinderMesh.new()
	foliage.top_radius = 0.02
	foliage.bottom_radius = 1.3
	foliage.height = 4.5
	foliage.radial_segments = 7
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.18
	trunk.bottom_radius = 0.22
	trunk.height = 1.2
	trunk.radial_segments = 6
	st.append_from(foliage, 0, Transform3D(Basis(), Vector3(0, 3.0, 0)))
	st.append_from(trunk, 0, Transform3D(Basis(), Vector3(0, 0.6, 0)))
	return st.commit()


## Laubbaum: Stamm + kugelige Krone (Parks, breiter als Kiefer).
static func _leaf_tree() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.22
	trunk.bottom_radius = 0.32
	trunk.height = 2.4
	trunk.radial_segments = 6
	st.append_from(trunk, 0, Transform3D(Basis(), Vector3(0, 1.2, 0)))
	var crown := SphereMesh.new()
	crown.radius = 2.0
	crown.height = 3.4
	crown.radial_segments = 8
	crown.rings = 5
	st.append_from(crown, 0, Transform3D(Basis(), Vector3(0, 3.6, 0)))
	return st.commit()


## Busch: niedrige Kugel (Hecken/Unterbewuchs).
static func _bush() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var s := SphereMesh.new()
	s.radius = 0.7
	s.height = 1.0
	s.radial_segments = 7
	s.rings = 4
	st.append_from(s, 0, Transform3D(Basis(), Vector3(0, 0.5, 0)))
	return st.commit()


## Grasbüschel: zwei gekreuzte Quads (billboard-artig, nur LOD0).
static func _grass() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var q := QuadMesh.new()
	q.size = Vector2(0.7, 0.5)
	st.append_from(q, 0, Transform3D(Basis(), Vector3(0, 0.25, 0)))
	st.append_from(q, 0, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0, 0.25, 0)))
	return st.commit()


## Arten-Mix je Zone (für die Streuung). Liefert Array von Species.
static func species_for_zone(zone: int) -> Array:
	match zone:
		WorldChunk.Zone.FOREST:
			return [Species.PINE, Species.PINE, Species.BUSH]
		WorldChunk.Zone.PARK:
			return [Species.LEAF_TREE, Species.LEAF_TREE, Species.BUSH, Species.GRASS]
	return [Species.PINE]


## Dichte-Faktor je Zone (Bäume pro Chunk, grobe Obergrenze).
static func density_for_zone(zone: int) -> int:
	match zone:
		WorldChunk.Zone.FOREST: return 60
		WorldChunk.Zone.PARK: return 34
	return 12
# ------------------------------------------------------------
# Phase 42: Quaternius-GLB-Loader (self-contained CC0, keine Texturen# nötig — Material-Albedo wird als Vertex-Color gebacken).
# ------------------------------------------------------------

static var _nature_glb_cache: Dictionary = {}   # species -> true/false

## Gemeinsamer Vertex-Color-Material für GLB-Vegetation.
static func _nature_material() -> StandardMaterial3D:
	if _nature_mat == null:
		_nature_mat = StandardMaterial3D.new()
		_nature_mat.vertex_color_use_as_albedo = true
		_nature_mat.roughness = 0.9
	return _nature_mat


## War der GLB-Pfad beim letzten get_mesh erfolgreich?
static func _nature_glb_ok(species: int) -> bool:
	_nature_glb(species)
	return bool(_nature_glb_cache.get(species, false))


## Lädt das CC0-GLB einer Art (gecacht) und liefert das normalisierte
## ArrayMesh (Fuß y=0, zentriert, uniform auf NATURE_HEIGHT) oder null.
static func _nature_glb(species: int) -> Mesh:
	if not NATURE_GLB.has(species):
		return null
	if _nature_glb_cache.has(species):
		return _meshes.get(species) if _nature_glb_cache[species] else null
	_nature_glb_cache[species] = false
	var path := NATURE_DIR + str(NATURE_GLB[species])
	if not FileAccess.file_exists(path):
		return null
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(path, state) != OK:
		return null
	var root := doc.generate_scene(state)
	if root == null:
		return null
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var any := false
	var stack: Array = [[root, Transform3D()]]
	while not stack.is_empty():
		var item: Array = stack.pop_back()
		var n: Node = item[0]
		var xf: Transform3D = item[1]
		if n is Node3D:
			xf = xf * (n as Node3D).transform
		for c in n.get_children():
			stack.append([c, xf])
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
			var m: Mesh = (n as MeshInstance3D).mesh
			for s in m.get_surface_count():
				var mat := m.surface_get_material(s) as StandardMaterial3D
				var col := mat.albedo_color if mat != null else Color(0.55, 0.62, 0.4)
				var arr := m.surface_get_arrays(s)
				var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
				var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
				var order: PackedInt32Array = idx if idx.size() > 0 else _seq(verts.size())
				var has_norm := norms.size() == verts.size()
				var i := 0
				while i < order.size():
					var vi: int = order[i]
					st.set_color(col)
					st.set_normal((xf.basis * norms[vi]).normalized() if has_norm else Vector3.UP)
					st.add_vertex(xf * verts[vi])
					i += 1
				any = true
	root.free()
	if not any:
		return null
	var merged := st.commit()
	var aabb := merged.get_aabb()
	var sz := aabb.size
	var u := float(NATURE_HEIGHT[species]) / maxf(sz.y, 0.001)
	var center := aabb.position + sz * 0.5
	var xf2 := Transform3D(Basis().scaled(Vector3(u, u, u)), Vector3(-center.x * u, -aabb.position.y * u, -center.z * u))
	var st2 := SurfaceTool.new()
	st2.begin(Mesh.PRIMITIVE_TRIANGLES)
	st2.append_from(merged, 0, xf2)
	var out := st2.commit()
	_nature_glb_cache[species] = true
	_meshes[species] = out
	return out


## Sequenz-Index (Meshes ohne Index-Buffer).
static func _seq(n: int) -> PackedInt32Array:
	var a := PackedInt32Array()
	a.resize(n)
	for i in n:
		a[i] = i
	return a
