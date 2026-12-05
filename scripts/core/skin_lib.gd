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


## Fahrzeug-Skin (Rolle: "police"/"taxi"/sonst Sedan), normalisiert auf
## die Spiel-Karosserie (Breite 1.7, Höhe 1.15, Länge 3.5, Basis y≈0.12).
func get_vehicle_skin(role: String) -> Dictionary:
	var id := "sedan"
	if role == "police":
		id = "police"
	elif role == "taxi":
		id = "taxi"
	return _get_normalized("vehicles/" + id, Vector3(1.7, 1.15, 3.5), 0.12, false)


## Menschen-Skin für die Fern-Crowd (ein Mesh, 1.8 m groß, Füße auf y=0).
## Kenney-Blocky-Geometrie, nach Teilnamen eingefärbt (Haut/Shirt/Hose).
func get_human_skin() -> Dictionary:
	return _get_normalized("characters/human", Vector3(0, 1.8, 0), 0.0, true, true)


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
	var data := _get_normalized(file, Vector3(0, 0, target_len), 0.0, true)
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

func _get_normalized(id: String, target: Vector3, base_y: float, uniform: bool, human: bool = false) -> Dictionary:
	if _cache.has(id):
		return _cache[id]
	var raw := _load_merged(id, human)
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
func _load_merged(id: String, human: bool) -> Dictionary:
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
