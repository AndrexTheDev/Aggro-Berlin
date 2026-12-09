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


## Phase 52: Fahrzeug-Klassen-Tabelle (CC0 GLBs, eingebettete Texturen).
## file -> [Zielmaße (x,y,z), base_y]. Alle Fahrzeuge zeigen mit dem Bug
## nach +Z (Spiel-Konvention); Nicht-uniforme Skalierung wie bisher.
const VEHICLE_SKINS := {
	"sedan": ["sedan", Vector3(1.7, 1.15, 3.5), 0.12],
	"police": ["police", Vector3(1.7, 1.15, 3.5), 0.12],
	"taxi": ["taxi", Vector3(1.7, 1.15, 3.5), 0.12],
	"suv": ["suv", Vector3(1.9, 1.35, 3.8), 0.12],
	"sport": ["sport", Vector3(1.8, 1.1, 3.9), 0.12],
	"ambulance": ["ambulance", Vector3(1.9, 1.9, 3.6), 0.15],
	"firetruck": ["firetruck", Vector3(2.0, 2.0, 4.0), 0.15],
	"garbage_truck": ["garbage_truck", Vector3(2.1, 2.0, 4.2), 0.15],
	"delivery": ["delivery", Vector3(1.9, 1.9, 3.9), 0.15],
	"delivery_flat": ["delivery_flat", Vector3(2.0, 1.7, 4.1), 0.15],
	"hatchback_sports": ["hatchback_sports", Vector3(1.6, 1.25, 3.4), 0.12],
	"suv_luxury": ["suv_luxury", Vector3(1.8, 1.4, 3.5), 0.14],
	"sedan_sports": ["sedan_sports", Vector3(1.7, 1.15, 3.2), 0.12],
	"truck": ["truck", Vector3(2.2, 2.1, 4.6), 0.15],
	"truck_flat": ["truck_flat", Vector3(2.2, 1.6, 4.5), 0.15],
	"van": ["van", Vector3(1.9, 1.7, 3.9), 0.14],
	"race": ["race", Vector3(1.7, 1.0, 3.4), 0.1],
	"race_future": ["race_future", Vector3(1.8, 1.0, 3.5), 0.1],
	"tram_car": ["tram", Vector3(2.3, 2.75, 5.7), 0.1],
	"boat_speed": ["boat_speed_a", Vector3(2.1, 1.05, 5.6), -0.25],
	"boat_speed2": ["boat_speed_c", Vector3(2.1, 0.95, 5.2), -0.25],
	"boat_fishing": ["boat_fishing_small", Vector3(2.1, 1.6, 5.5), -0.25],
}

## Fahrzeug-Skin (Phase 52: Tabelle statt if-Kette). Rollen siehe
## VEHICLE_SKINS; unbekannte Rollen liefern {} (Aufrufer: prozeduraler Fallback).
func get_vehicle_skin(role: String) -> Dictionary:
	var entry: Array = VEHICLE_SKINS.get(role, [])
	if entry.is_empty():
		return {}
	return _get_normalized("vehicles/" + entry[0], entry[1], entry[2], false, "vehicle")


## Phase 52: Rad-Skin für Fahrzeuge (Kenney Car Kit, echtes Rad-Modell).
## Zentrum-auf-Ursprung normalisiert (wird an VehicleWheel3D gehängt).
## kind: "default" | "dark" | "racing" | "truck". {} wenn Modell fehlt.
func get_wheel_skin(kind: String = "default") -> Dictionary:
	var file := "wheel_default"
	match kind:
		"dark": file = "wheel_dark"
		"racing": file = "wheel_racing"
		"truck": file = "wheel_truck"
	var id := "vehicles/" + file
	if _cache.has(id):
		return _cache[id]
	var raw := _load_merged(id, false, "vehicle")
	if raw.is_empty():
		_cache[id] = {}
		return {}
	var mesh: ArrayMesh = raw["mesh"]
	var aabb := mesh.get_aabb()
	var sz := aabb.size
	var u := 0.7 / maxf(sz.y, 0.0001)
	var center := aabb.position + sz * 0.5
	var out := SkinUtil.bake_transform(mesh, Vector3(u, u, u), -center * u)
	var data := {"mesh": out}
	_cache[id] = data
	return data


## Phase 52: Einzelmodul-Skin für das Bastelsystem (echte Modelle statt
## Primitiv-Meshes). key = Modul-mesh_key (z. B. "silencer_small").
## Liefert eine Node3D (MeshInstance3D) oder null (kein Modul vorhanden).
func build_attachment_skin(key: String) -> Node3D:
	var file := ""
	var target_len := 0.1
	var axis := "z"
	match key:
		"sight_red_dot": file = "weapons/scope_small"; target_len = 0.07
		"sight_scope": file = "weapons/scope_large"; target_len = 0.15
		"muzzle_suppressor": file = "weapons/silencer_large"; target_len = 0.20
		"muzzle_comp": file = "weapons/silencer_small"; target_len = 0.14
		"mag_standard": file = "weapons/clip_small"; target_len = 0.16; axis = "y"
		"mag_extended": file = "weapons/clip_large"; target_len = 0.22; axis = "y"
		"mag_drum": file = "weapons/clip_large"; target_len = 0.28; axis = "y"
		_: return null
	var data := _get_normalized(file, Vector3(target_len, target_len, target_len) if axis == "y" else Vector3(0, 0, target_len), 0.0, true, "weapon", false, true)
	if data.is_empty():
		return null
	var root := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = data["mesh"]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return root


## Phase 52: Alle auswählbaren Charakter-Modelle (Scitizia, CC0).
## Zivilisten ohne Uniform; piloto_* tragen Stadion-/Piloten-Look (Polizei).
const NPC_CIVILIAN_IDS := ["bento", "breno", "caetano", "cardim", "cody", "dito", "fiona", "ines", "lu", "lucia", "marta", "rosa", "tiao", "zelia"]
const NPC_POLICE_IDS := ["piloto_h01", "piloto_h02", "piloto_h03", "piloto_h04", "piloto_m01", "piloto_m02", "piloto_m03", "piloto_m04"]
const PLAYER_MODEL_ID := "cody"

## Phase 52: Kleine Prop-Modelle (z. B. Mütze/Helm), Zentrum-auf-Ursprung.
## name z. B. "hat_cap" | "hat_hard". {} wenn Modell fehlt.
func get_prop_skin(name: String, target_w: float = 0.26) -> Dictionary:
	var id := "props/" + name
	if _cache.has(id):
		return _cache[id]
	var raw := _load_merged(id, false, "")
	if raw.is_empty():
		_cache[id] = {}
		return {}
	var mesh: ArrayMesh = raw["mesh"]
	var aabb := mesh.get_aabb()
	var sz := aabb.size
	var u := target_w / maxf(sz.x, 0.0001)
	var center := aabb.position + sz * 0.5
	var out := SkinUtil.bake_transform(mesh, Vector3(u, u, u), Vector3(-center.x * u, -aabb.position.y * u, -center.z * u))
	var data := {"mesh": out}
	_cache[id] = data
	return data


## Phase 73: Loot-/Innenraum-Modelle (KayKit, CC0 — siehe
## assets/models/loot/CREDITS.md). name z. B. "prop_crate_wood".
## Uniform auf target_w (Breite) skaliert, Unterkante auf y = 0, X/Z zentriert.
## {} wenn das Modell fehlt -> der Aufrufer nimmt eine prozedurale Box.
func get_loot_skin(name: String, target_w: float) -> Dictionary:
	var id := "loot/" + name
	if _cache.has(id):
		return _cache[id]
	var raw := _load_merged(id, false, "")
	if raw.is_empty():
		_cache[id] = {}
		return {}
	var mesh: ArrayMesh = raw["mesh"]
	var aabb := mesh.get_aabb()
	var sz := aabb.size
	var u := target_w / maxf(sz.x, 0.0001)
	var center := aabb.position + sz * 0.5
	var out := SkinUtil.bake_transform(mesh, Vector3(u, u, u), Vector3(-center.x * u, -aabb.position.y * u, -center.z * u))
	var data := {"mesh": out}
	_cache[id] = data
	return data


## Phase 74: Möbel-Skin (Safehouse-Innenraum) — wie get_loot_skin, aber
## eigener Cache-Namensraum, damit Möbelbreiten nicht mit Container-Skins
## kollidieren. Breite (X) wird auf target_w skaliert, Fußpunkt auf y = 0.
func get_furniture_skin(name: String, target_w: float) -> Dictionary:
	# A furniture source may be reused at several designed widths (for example
	# sofas in station halls and larger airport lounges); normalized meshes at
	# different widths must not collide in the shared cache.
	var id := "furn/%s@%s" % [name, str(target_w)]
	if _cache.has(id):
		return _cache[id]
	var raw := _load_merged("loot/" + name, false, "")
	if raw.is_empty():
		_cache[id] = {}
		return {}
	var mesh: ArrayMesh = raw["mesh"]
	var aabb := mesh.get_aabb()
	var sz := aabb.size
	var u := target_w / maxf(sz.x, 0.0001)
	var center := aabb.position + sz * 0.5
	var out := SkinUtil.bake_transform(mesh, Vector3(u, u, u), Vector3(-center.x * u, -aabb.position.y * u, -center.z * u))
	var data := {"mesh": out}
	_cache[id] = data
	return data


## Phase 52: Prüft, ob ein Charakter-Modell existiert (ohne es zu laden).
func has_character(id: String) -> bool:
	return FileAccess.file_exists(MODEL_DIR + "characters/" + id + ".glb")


## Phase 52: Charakter als lebendiger GLB-Szene-Baum (Skeleton3D +
## AnimationPlayer, alle 10 Animationsclips). Jede Instanz ist ein
## Deep-Duplicate des gecachten Prototyps (Meshes/Materialien geteilt).
## Liefert null, wenn das Modell fehlt (Aufrufer: prozeduraler Fallback).
var _char_proto: Dictionary = {}

func instantiate_character(id: String) -> Node3D:
	if not _char_proto.has(id):
		var path := MODEL_DIR + "characters/" + id + ".glb"
		if not FileAccess.file_exists(path):
			_char_proto[id] = null
			return null
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		if doc.append_from_file(path, state) != OK:
			_char_proto[id] = null
			return null
		var proto := doc.generate_scene(state)
		if proto == null:
			_char_proto[id] = null
			return null
		_char_proto[id] = proto
	var src: Node3D = _char_proto[id]
	if src == null:
		return null
	var copy := src.duplicate() as Node3D
	_loaded += 1
	return copy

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
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	# Muzzle am vorderen (-Z) Ende — Feuer-/Tracer-Ursprung wie beim Assembler.
	var muzzle := Marker3D.new()
	muzzle.name = "Muzzle"
	muzzle.position = Vector3(0, 0.02, -target_len * 0.5)
	root.add_child(muzzle)
	return root


## Phase 52: Waffen-Receiver für das Bastelsystem — komplett zentriert
## (x/z- und y-Mitte auf Ursprung), KEIN Muzzle-Marker (der Assembler
## platziert den Lauf selbst). Geladene GLB-Receiver = echte Modelle.
func build_receiver_skin(type: String) -> Node3D:
	var file := ""
	var target_len := 0.4
	match type:
		"pistol": file = "weapons/pistol"; target_len = 0.34
		"smg": file = "weapons/smg"; target_len = 0.46
		"shotgun": file = "weapons/shotgun"; target_len = 0.62
		"rifle": file = "weapons/rifle"; target_len = 0.72
		_: return null
	var raw := _load_merged(file, false, "weapon")
	if raw.is_empty():
		return null
	var mesh: ArrayMesh = raw["mesh"]
	var aabb := mesh.get_aabb()
	var sz := aabb.size
	var u := target_len / maxf(sz.z, 0.0001)
	var center := aabb.position + sz * 0.5
	var out := SkinUtil.bake_transform(mesh, Vector3(u, u, u), -center * u)
	var root := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = out
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return root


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
				var order: PackedInt32Array = idx if idx.size() > 0 else SkinUtil.seq(verts.size())
				for i in order:
					st.set_normal((xf.basis * norms[i]).normalized() if has_norm else Vector3.UP)
					var uv := uvs[i] if has_uv else Vector2.ZERO
					if has_uv:
						st.set_uv(uv)
					st.set_color(SkinUtil.sample_tex(tex_img, uv))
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


func _get_normalized(id: String, target: Vector3, base_y: float, uniform: bool, finish: String = "", human: bool = false, center_y: bool = false) -> Dictionary:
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
	# Zentrum X/Z auf 0, Unterkante Y auf base_y (oder Y zentriert, wenn
	# center_y). append_from erhält die gebackenen Vertex-Colors.
	var center := aabb.position + sz * 0.5
	var ty := (base_y - aabb.position.y * s.y) if not center_y else (-center.y * s.y)
	var out := SkinUtil.bake_transform(mesh, s, Vector3(-center.x * s.x, ty, -center.z * s.z))
	var data := {"mesh": out, "surface_sources": raw.get("surface_sources", [])}
	_cache[id] = data
	return data


## Lädt ein GLB und merged alle GLB-Primitive in EIN ArrayMesh — aber mit
## EINER OBERFLÄCHE PRO GLB-PRIMITIV: UVs, Index, Normalen und die
## Original-Materialien (eingebettete Colormap-Texturen bzw. flache Farben)
## bleiben erhalten. 1 Knoten, ~1–8 Draw Calls, keine externen Assets.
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
	var mesh := ArrayMesh.new()
	var surface_sources: Array[String] = []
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
			for s in m.get_surface_count():
				var arr := m.surface_get_arrays(s)
				var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
				var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] if arr[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
				var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
				var has_norm := norms.size() == verts.size()
				var has_uv := uvs.size() == verts.size()
				var basis := xf.basis.orthonormalized()
				var nv := PackedVector3Array()
				nv.resize(verts.size())
				for i in verts.size():
					nv[i] = xf * verts[i]
				var nn := PackedVector3Array()
				nn.resize(verts.size())
				for i in verts.size():
					nn[i] = (basis * norms[i]).normalized() if has_norm else Vector3.UP
				var source_indices := idx
				if source_indices.is_empty():
					source_indices = PackedInt32Array()
					for vertex_index in verts.size():
						source_indices.append(vertex_index)
				var sm := m.surface_get_material(s)
				var source_name := mi.name.to_lower()
				var named_glass := source_name.contains("window") or source_name.contains("glass")
				# Quaternius vehicle atlases use the blue glass palette cell at UV
				# (0,3). Split those triangles out instead of overlaying fake panes
				# over an opaque body shell.
				var atlas_glass := finish == "vehicle" and sm is StandardMaterial3D and (sm as StandardMaterial3D).albedo_texture != null
				var pane_groups := _find_glass_triangle_groups(nv, uvs, source_indices, has_uv, named_glass, atlas_glass)
				var base_arrays := []
				base_arrays.resize(Mesh.ARRAY_MAX)
				base_arrays[Mesh.ARRAY_VERTEX] = nv
				base_arrays[Mesh.ARRAY_NORMAL] = nn
				if has_uv:
					base_arrays[Mesh.ARRAY_TEX_UV] = uvs
				if not pane_groups.is_empty():
					var pane_triangles := {}
					for group in pane_groups:
						for triangle_offset in range(0, group.size() - 2, 3):
							pane_triangles[_triangle_index_key(group[triangle_offset], group[triangle_offset + 1], group[triangle_offset + 2])] = true
					var opaque_indices := PackedInt32Array()
					for triangle_offset in range(0, source_indices.size() - 2, 3):
						var a := source_indices[triangle_offset]
						var b := source_indices[triangle_offset + 1]
						var c := source_indices[triangle_offset + 2]
						if not pane_triangles.has(_triangle_index_key(a, b, c)):
							opaque_indices.append_array(PackedInt32Array([a, b, c]))
					if not opaque_indices.is_empty():
						var opaque_arrays := base_arrays.duplicate()
						opaque_arrays[Mesh.ARRAY_INDEX] = opaque_indices
						_add_merged_surface(mesh, opaque_arrays, sm, mi.name, finish, surface_sources)
					for pane_index in pane_groups.size():
						var pane_arrays := _compact_surface_arrays(nv, nn, uvs, pane_groups[pane_index], has_uv)
						var pane_name := "__glass_pane__%s_%d" % [mi.name, pane_index]
						_add_merged_surface(mesh, pane_arrays, sm, pane_name, finish, surface_sources)
				else:
					base_arrays[Mesh.ARRAY_INDEX] = source_indices
					_add_merged_surface(mesh, base_arrays, sm, mi.name, finish, surface_sources)
	root.free()
	if mesh.get_surface_count() == 0:
		return {}
	_loaded += 1
	return {"mesh": mesh, "material": null, "surface_sources": surface_sources}


func _triangle_index_key(a: int, b: int, c: int) -> String:
	var indices := [a, b, c]
	indices.sort()
	return "%d|%d|%d" % [indices[0], indices[1], indices[2]]


func _add_merged_surface(mesh: ArrayMesh, arrays: Array, source_material: Material, source_name: String, finish: String, surface_sources: Array[String]) -> void:
	var surface_index := mesh.get_surface_count()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	surface_sources.append(source_name)
	if source_material is StandardMaterial3D:
		var material_copy := (source_material as StandardMaterial3D).duplicate() as StandardMaterial3D
		match finish:
			"vehicle":
				material_copy.metallic = 0.45
				material_copy.roughness = 0.35
			"weapon":
				material_copy.metallic = 0.70
				material_copy.roughness = 0.30
			_:
				pass
		mesh.surface_set_material(surface_index, material_copy)
	elif source_material != null:
		mesh.surface_set_material(surface_index, source_material)


func _find_glass_triangle_groups(vertices: PackedVector3Array, uvs: PackedVector2Array, indices: PackedInt32Array, has_uv: bool, named_glass: bool, atlas_glass: bool) -> Array:
	var triangles: Array[PackedInt32Array] = []
	for offset in range(0, indices.size() - 2, 3):
		var triangle := PackedInt32Array([indices[offset], indices[offset + 1], indices[offset + 2]])
		var is_glass := named_glass
		if not is_glass and atlas_glass and has_uv:
			is_glass = true
			for vertex_index in triangle:
				var uv := uvs[vertex_index]
				if uv.x < 0.0 or uv.x >= 0.25 or uv.y < 0.75 or uv.y > 1.0:
					is_glass = false
					break
		if is_glass:
			triangles.append(triangle)
	if triangles.is_empty():
		return []
	# Duplicate GLTF vertices at UV/material seams still belong to one pane;
	# connect triangles by quantized positions rather than vertex indices.
	var triangles_by_position := {}
	for triangle_index in triangles.size():
		for vertex_index in triangles[triangle_index]:
			var point: Vector3 = vertices[vertex_index]
			var key := Vector3i(roundi(point.x * 10000.0), roundi(point.y * 10000.0), roundi(point.z * 10000.0))
			if not triangles_by_position.has(key):
				triangles_by_position[key] = []
			triangles_by_position[key].append(triangle_index)
	var unseen := {}
	for triangle_index in triangles.size():
		unseen[triangle_index] = true
	var groups: Array = []
	while not unseen.is_empty():
		var first := -1
		for triangle_index in triangles.size():
			if unseen.has(triangle_index):
				first = triangle_index
				break
		unseen.erase(first)
		var stack: Array[int] = [first]
		var component: Array[int] = []
		while not stack.is_empty():
			var current: int = stack.pop_back()
			component.append(current)
			for vertex_index in triangles[current]:
				var point: Vector3 = vertices[vertex_index]
				var key := Vector3i(roundi(point.x * 10000.0), roundi(point.y * 10000.0), roundi(point.z * 10000.0))
				for neighbor in triangles_by_position[key]:
					if unseen.has(neighbor):
						unseen.erase(neighbor)
						stack.append(neighbor)
		var component_indices := PackedInt32Array()
		for triangle_index in component:
			component_indices.append_array(triangles[triangle_index])
		groups.append(component_indices)
	return groups


func _compact_surface_arrays(vertices: PackedVector3Array, normals: PackedVector3Array, uvs: PackedVector2Array, indices: PackedInt32Array, has_uv: bool) -> Array:
	var compact_vertices := PackedVector3Array()
	var compact_normals := PackedVector3Array()
	var compact_uvs := PackedVector2Array()
	for vertex_index in indices:
		compact_vertices.append(vertices[vertex_index])
		compact_normals.append(normals[vertex_index])
		if has_uv:
			compact_uvs.append(uvs[vertex_index])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = compact_vertices
	arrays[Mesh.ARRAY_NORMAL] = compact_normals
	if has_uv:
		arrays[Mesh.ARRAY_TEX_UV] = compact_uvs
	return arrays
