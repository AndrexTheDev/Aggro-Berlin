extends Node
## ============================================================
## SkinLib — Low-Poly-Modell-Skins (Autoload, Phase 33)
## ------------------------------------------------------------
## Lädt kleine CC0-GLBs (Kenney/Quaternius, assets/models/) zur
## Laufzeit via GLTFDocument (kein Editor-Import, Template-tauglich),
## merged alle Oberflächen zu EINEM ArrayMesh (1 Draw Call) und
## normalisiert Maß/Ausrichtung auf das Spiel. Materialien bleiben
## die geteilten Atlas-Materialien der Modelle.
##
## PERFORMANCE: Modelle einmalig geladen + gecacht, Meshes geteilt.
## iGPU-Gesetz: keine neuen Lichter/GI/Partikel — nur Mesh + Material.
## Fallback: fehlt ein Modell, liefern die Getter null -> Aufrufer
## behält sein prozedurales Mesh.
## ============================================================

const MODEL_DIR := "res://assets/models/"

var _cache: Dictionary = {}        # id -> { "mesh": ArrayMesh, "material": Material }
var _loaded: int = 0


## Fahrzeug-Skin (Rolle: "police"/"taxi"/"suv"/"sport"/sonst Sedan),
## normalisiert auf die Spiel-Karosserie (Breite 1.7, Höhe 1.15, Länge 3.5,
## Basis y≈0.12).
func get_vehicle_skin(role: String) -> Dictionary:
	var id := "sedan"
	if role == "police":
		id = "police"
	elif role == "taxi":
		id = "taxi"
	elif role == "suv":
		id = "suv"
	elif role == "sport":
		id = "sport"
	return _get_normalized("vehicles/" + id, Vector3(1.7, 1.15, 3.5), 0.12, false, "vehicle")


## Menschen-Skin für die Fern-Crowd (ein Mesh, 1.8 m groß, Füße auf y=0).
## Phase 34: realistischer, durchgehender Scitizia-Mensch (CC0) MIT Textur
## statt Blocky-Geometrie. Vertex-Colors werden aus der Textur gebacken
## (Kompatibilität + Fallback), gerendert wird die echte PNG-Textur.
func get_human_skin() -> Dictionary:
	return _get_textured_human("characters/human")


## Phase 34: mehrere realistischer Crowd-Varianten (Männer/Frauen/Alt/Jung,
## verschiedene Kleidung) für eine lebendige, nicht-einheitliche Passanten-
## Menge. Jede Variante = 1 Mesh + 1 Textur (1 Draw Call pro Variante).
## Leeres Array, wenn keine Modelle vorhanden sind -> Aufrufer-Fallback.
func get_human_variants() -> Array:
	var out: Array = []
	for id in ["characters/human", "characters/crowd_1", "characters/crowd_2", "characters/crowd_3", "characters/crowd_4", "characters/crowd_5", "characters/crowd_6", "characters/crowd_7"]:
		var d := _get_textured_human(id)
		if not d.is_empty():
			out.append(d)
	return out


## Waffen-Skin als Node3D (MeshInstance + Muzzle-Marker), -Z = Lauf.
## type: pistol/smg/shotgun/rifle. Null, wenn Modell fehlt.
func build_weapon_skin(type: String) -> Node3D:
	var file := ""
	var target_len := 0.4
	match type:
		"pistol": file = "weapons/pistol"; target_len = 0.34
		"smg": file = "weapons/smg"; target_len = 0.46
		"shotgun": file = "weapons/shotgun"; target_len = 0.62
		"rifle": file = "weapons/rifle"; target_len = 0.72
		_: return null
	var data := _get_normalized(file, Vector3(0, 0, target_len), 0.0, true, "weapon")
	if data.is_empty():
		return null
	var root := Node3D.new()
	root.name = "WeaponSkin"
	var mi := MeshInstance3D.new()
	mi.name = "Body"
	mi.mesh = data["mesh"]
	if data["material"] != null:
		mi.material_override = data["material"]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	# Muzzle am vorderen (-Z) Ende — Feuer-/Tracer-Ursprung wie beim Assembler.
	var muzzle := Marker3D.new()
	muzzle.name = "Muzzle"
	muzzle.position = Vector3(0, 0.02, -target_len * 0.5)
	root.add_child(muzzle)
	return root


## Ordnet eine WeaponResource einem Skin-Typ zu (anhand des Namens).
## Liefert "" für nicht gemappte Waffen (Manipulator etc.) -> Fallback.
func weapon_type_for(w: WeaponResource) -> String:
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


func loaded_model_count() -> int:
	return _loaded


# ------------------------------------------------------------
# Intern
# ------------------------------------------------------------

## Phase 34: Lädt ein texturiertes Menschen-GLB (Scitizia, CC0), behält UVs
## und die eingebettete PNG-Textur (realistischer Look statt Blocky), backt
## zusätzlich Vertex-Colors aus der Textur (Test-Invariante + Fallback) und
## normalisiert auf 1.8 m Höhe, Füße y=0, X/Z zentriert. 1 Mesh, 1 Material.
func _get_textured_human(id: String) -> Dictionary:
	if _cache.has(id):
		return _cache[id]
	var path := MODEL_DIR + id + ".glb"
	if not FileAccess.file_exists(path):
		_cache[id] = {}
		return {}
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(path, state) != OK:
		_cache[id] = {}
		return {}
	var root := doc.generate_scene(state)
	if root == null:
		_cache[id] = {}
		return {}
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var any := false
	var albedo_tex: Texture2D = null
	var tex_img: Image = null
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
				var sm := m.surface_get_material(s) as StandardMaterial3D
				if albedo_tex == null and sm != null and sm.albedo_texture != null:
					albedo_tex = sm.albedo_texture
					tex_img = albedo_tex.get_image()
				var arr := m.surface_get_arrays(s)
				var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
				var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] if arr[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
				var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
				var has_norm := norms.size() == verts.size()
				var has_uv := uvs.size() == verts.size()
				var order: PackedInt32Array = idx if idx.size() > 0 else _seq(verts.size())
				for i in order:
					st.set_normal((xf.basis * norms[i]).normalized() if has_norm else Vector3.UP)
					var uv := uvs[i] if has_uv else Vector2.ZERO
					if has_uv:
						st.set_uv(uv)
					st.set_color(_sample_tex(tex_img, uv))
					st.add_vertex(xf * verts[i])
				any = true
	root.free()
	if not any:
		_cache[id] = {}
		return {}
	var merged := st.commit()
	# Normalisierung: uniform auf 1.8 m Höhe, Füße auf y=0, X/Z zentriert.
	var aabb := merged.get_aabb()
	var sz := aabb.size
	var u := 1.8 / maxf(sz.y, 0.0001)
	var center := aabb.position + sz * 0.5
	var xf2 := Transform3D(Basis().scaled(Vector3(u, u, u)), Vector3(-center.x * u, -aabb.position.y * u, -center.z * u))
	var st2 := SurfaceTool.new()
	st2.begin(Mesh.PRIMITIVE_TRIANGLES)
	st2.append_from(merged, 0, xf2)
	var out := st2.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color.WHITE
	mat.roughness = 0.85
	mat.vertex_color_use_as_albedo = false   # echte Textur bestimmt die Farbe
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if albedo_tex != null:
		mat.albedo_texture = albedo_tex
	else:
		mat.vertex_color_use_as_albedo = true   # Fallback: gebackene Farben
	out.surface_set_material(0, mat)
	_loaded += 1
	var data := {"mesh": out, "material": mat}
	_cache[id] = data
	return data


## Sequenz-Index (für Meshes ohne Index-Buffer).
func _seq(n: int) -> PackedInt32Array:
	var a := PackedInt32Array()
	a.resize(n)
	for i in n:
		a[i] = i
	return a


## Textur-Farbe an UV sampeln (für gebackene Vertex-Colors). Grau ohne Textur.
func _sample_tex(img: Image, uv: Vector2) -> Color:
	if img == null:
		return Color(0.7, 0.7, 0.7)
	var px := clampi(int(uv.x * img.get_width()), 0, img.get_width() - 1)
	var py := clampi(int(uv.y * img.get_height()), 0, img.get_height() - 1)
	return img.get_pixel(px, py)


func _get_normalized(id: String, target: Vector3, base_y: float, uniform: bool, finish: String = "", human: bool = false) -> Dictionary:
	if _cache.has(id):
		return _cache[id]
	var raw := _load_merged(id, human, finish)
	if raw.is_empty():
		_cache[id] = {}
		return {}
	var mesh: ArrayMesh = raw["mesh"]
	var aabb := mesh.get_aabb()
	var sz := aabb.size
	# Skalierung: uniform über Ziel-Länge (Z) bzw. Höhe (Y), sonst
	# nicht-uniform exakt auf die Zielbox (Fahrzeug-Karosserie).
	var s := Vector3.ONE
	if uniform:
		var ref := target.z if target.z > 0.0 else target.y
		var src := sz.z if target.z > 0.0 else sz.y
		var u := ref / maxf(src, 0.0001)
		s = Vector3(u, u, u)
	else:
		s = Vector3(target.x / maxf(sz.x, 0.0001), target.y / maxf(sz.y, 0.0001), target.z / maxf(sz.z, 0.0001))
	# Zentrum X/Z auf 0, Unterkante Y auf base_y. append_from erhält die
	# gebackenen Vertex-Colors.
	var center := aabb.position + sz * 0.5
	var xf := Transform3D(Basis().scaled(s), Vector3(-center.x * s.x, base_y - aabb.position.y * s.y, -center.z * s.z))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.append_from(mesh, 0, xf)
	var out := st.commit()
	out.surface_set_material(0, raw["material"])
	var data := {"mesh": out, "material": raw["material"]}
	_cache[id] = data
	return data


## Lädt ein GLB, merged alle Oberflächen zu EINEM ArrayMesh und backt die
## Material-Farben als Vertex-Colors (1 Draw Call, mehrfarbig, keine externen
## Texturen nötig). Beim Menschen werden die Teile nach Namen eingefärbt.
func _load_merged(id: String, human: bool, finish: String = "") -> Dictionary:
	var path := MODEL_DIR + id + ".glb"
	if not FileAccess.file_exists(path):
		return {}
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(path, state) != OK:
		return {}
	var root := doc.generate_scene(state)
	if root == null:
		return {}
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
			var mi := n as MeshInstance3D
			var m: Mesh = mi.mesh
			var part_col := _human_part_color(mi.name) if human else Color(-1, -1, -1)
			for s in m.get_surface_count():
				var col := part_col
				if col.r < 0.0:
					var sm := m.surface_get_material(s) as StandardMaterial3D
					col = sm.albedo_color if sm != null else Color(0.6, 0.6, 0.6)
				var arr := m.surface_get_arrays(s)
				var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
				var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
				var has_norm := norms.size() == verts.size()
				if idx.size() > 0:
					for i in idx:
						st.set_color(col)
						st.set_normal((xf.basis * norms[i]).normalized() if has_norm else Vector3.UP)
						st.add_vertex(xf * verts[i])
				else:
					for i in verts.size():
						st.set_color(col)
						st.set_normal((xf.basis * norms[i]).normalized() if has_norm else Vector3.UP)
						st.add_vertex(xf * verts[i])
				any = true
	root.free()
	if not any:
		return {}
	var merged := st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	# Phase 49 (HL2-Finish): Kfz-Lack und Waffenstahl — kein Charakter-Finish.
	match finish:
		"vehicle":
			mat.metallic = 0.45
			mat.roughness = 0.35
		"weapon":
			mat.metallic = 0.70
			mat.roughness = 0.30
		_:
			mat.roughness = 0.8
	_loaded += 1
	return {"mesh": merged, "material": mat}


## Menschen-Teile nach Namen einfärben (Haut/Shirt/Hose). Color(-1) = unmapped.
func _human_part_color(n: String) -> Color:
	var l := n.to_lower()
	if l.contains("head"):
		return Color(0.85, 0.65, 0.50)
	if l.contains("arm") or l.contains("hand"):
		return Color(0.82, 0.62, 0.48)
	if l.contains("torso") or l.contains("body") or l.contains("chest"):
		return Color(0.30, 0.40, 0.55)
	if l.contains("leg") or l.contains("foot") or l.contains("shoe"):
		return Color(0.20, 0.20, 0.26)
	return Color(-1, -1, -1)
