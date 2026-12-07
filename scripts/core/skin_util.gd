class_name SkinUtil
extends RefCounted
## ============================================================
## SkinUtil — zustandslose Helfer der SkinLib
## ------------------------------------------------------------
## Aus SkinLib ausgelagert (2026-12-07, Audit „Monolith“): Mesh- und
## Textur-Helfer ohne Zugriff auf den SkinLib-Zustand (Cache, Zaehler).
## ============================================================

## Sequenz-Index (für Meshes ohne Index-Buffer).
static func seq(n: int) -> PackedInt32Array:
	var a := PackedInt32Array()
	a.resize(n)
	for i in n:
		a[i] = i
	return a

## Textur-Farbe an UV sampeln (für gebackene Vertex-Colors). Grau ohne Textur.
static func sample_tex(img: Image, uv: Vector2) -> Color:
	if img == null:
		return Color(0.7, 0.7, 0.7)
	var px := clampi(int(uv.x * img.get_width()), 0, img.get_width() - 1)
	var py := clampi(int(uv.y * img.get_height()), 0, img.get_height() - 1)
	return img.get_pixel(px, py)

## Skaliert ein gemergtes ArrayMesh um s und versetzt es um offset.
## Oberflächen, Originalmaterialien und UVs bleiben erhalten (1:1).
static func bake_transform(mesh: ArrayMesh, s: Vector3, offset: Vector3) -> ArrayMesh:
	var out := ArrayMesh.new()
	var inv := Vector3(1.0 / maxf(s.x, 1e-6), 1.0 / maxf(s.y, 1e-6), 1.0 / maxf(s.z, 1e-6))
	for i in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(i)
		var src_v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var nv := PackedVector3Array()
		nv.resize(src_v.size())
		for j in src_v.size():
			nv[j] = offset + src_v[j] * s
		var src_n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
		var nn := PackedVector3Array()
		nn.resize(src_v.size())
		if src_n.size() == src_v.size():
			for j in src_n.size():
				nn[j] = (src_n[j] * inv).normalized()
		else:
			for j in nn.size():
				nn[j] = Vector3.UP
		var surf := []
		surf.resize(Mesh.ARRAY_MAX)
		surf[Mesh.ARRAY_VERTEX] = nv
		surf[Mesh.ARRAY_NORMAL] = nn
		if arr[Mesh.ARRAY_TEX_UV] != null:
			surf[Mesh.ARRAY_TEX_UV] = arr[Mesh.ARRAY_TEX_UV]
		if arr[Mesh.ARRAY_INDEX] != null and arr[Mesh.ARRAY_INDEX].size() > 0:
			surf[Mesh.ARRAY_INDEX] = arr[Mesh.ARRAY_INDEX]
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surf)
		out.surface_set_material(i, mesh.surface_get_material(i))
	return out

## Ordnet eine WeaponResource einem Skin-Typ zu (anhand des Namens).
## Liefert "" für nicht gemappte Waffen (Manipulator etc.) -> Fallback.
static func weapon_type_for(w: WeaponResource) -> String:
	if w == null:
		return ""
	var n := w.display_name.to_lower()
	# Reihenfolge wichtig: "Maschinenpistole" enthält "pistole", "Pumpgun"
	# enthält "mp" — daher Shotgun/SMG/Rifle VOR Pistol prüfen.
	if n.contains("pump") or n.contains("shotgun") or n.contains("schrot"):
		return "shotgun"
	if n.contains("maschinenpistole") or n.contains("smg") or n.contains("mp"):
		return "smg"
	if n.contains("ak") or n.contains("sturm") or n.contains("rifle") or n.contains("gewehr") or n.contains("carbine"):
		return "rifle"
	if n.contains("pistole") or n.contains("pistol") or n.contains("revolver"):
		return "pistol"
	return ""
