class_name VegetationLib
extends RefCounted
## ============================================================
## VegetationLib — Prozedurale Vegetation (Phase 20, MultiMesh)
## ------------------------------------------------------------
## Kiefer (Wald, bestehend), Laubbaum (Parks), Busch, Grasbüschel.
## Alle aus Cylinder/Sphere/Box gemergt (EIN Mesh je Art, 1 Material),
## für MultiMeshInstance3D = 1 Draw Call für hunderte Instanzen.
## Muster: ProtonScatter/Foliage3D (MIT, nur die Idee der Streuung).
## Kein neues VRAM pro Instanz, keine GPU-Partikel, kein Fremd-Shader.
## ============================================================

enum Species { PINE, LEAF_TREE, BUSH, GRASS }

static var _meshes: Dictionary = {}


## Mesh einer Art (gecacht, von allen MultiMeshes geteilt).
static func get_mesh(species: int) -> Mesh:
	if _meshes.has(species):
		return _meshes[species]
	var m: Mesh = null
	match species:
		Species.PINE: m = _pine()
		Species.LEAF_TREE: m = _leaf_tree()
		Species.BUSH: m = _bush()
		Species.GRASS: m = _grass()
	_meshes[species] = m
	return m


## Material einer Art (geteilt aus MatLib, kein neues VRAM).
static func get_material(species: int) -> StandardMaterial3D:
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
