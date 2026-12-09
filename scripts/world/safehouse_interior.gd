class_name SafehouseInterior
extends Node3D
## ============================================================
## SafehouseInterior — möblierter Safehouse-Innenraum (Phase 26)
## ------------------------------------------------------------
## GTA V Safehouse (GTA Wiki [9]): Bett (Speichern + Zeit), Erste
## Hilfe, Waffenschrank. Die POI-Innenräume sind bereits begehbar
## (P9) — Besitz möbliert den Raum: Bett hinten links, Waffenschrank
## hinten rechts (Tresen/Tisch bleiben frei).
## Phase 74: jede gekaufte Immobilie ist ein Versteck — Stash-Kiste,
## Möbel je Art (CC0-GLBs, 1 Draw Call je Stück), Kleiderschrank bei
## Tier 1 nur mit Upgrade „spind".
## ============================================================
## PERFORMANCE: 3 Material-Buckets = 3 Surfaces + ≤ 25 Möbel-Meshes,
## 5 Box-Shapes, 5 Layer-32-Spots (kein Tick). Nur solange Besitz.
## ============================================================

var property_id: String = ""
var _room_pos: Vector3 = Vector3.ZERO
var _room_size: Vector3 = Vector3(14, 12, 12)
var _decor_added: bool = false
var _model_count: int = 0


## Baut die Möbel für ein Property-Dict (nach add_child aufrufen).
## upgrades: Upgrade-Liste der Immobilie (PropertySystem.get_upgrades).
func setup(p: Dictionary, upgrades: Array = []) -> void:
	property_id = str(p["id"])
	_room_pos = p["pos"]
	_room_size = p.get("size", Vector3(14, 12, 12))
	add_to_group("safehouse_interior")
	var L := SafehouseLib.layout(p)
	var bed: Vector3 = _room_pos + (L["bed"] as Vector3)
	var locker: Vector3 = _room_pos + (L["locker"] as Vector3)
	var stash: Vector3 = _room_pos + (L["stash"] as Vector3)
	var tv: Vector3 = _room_pos + (L["tv"] as Vector3)
	var wardrobe: Vector3 = _room_pos + (L["wardrobe"] as Vector3)
	var hideout := PropertyLib.is_hideout(property_id)
	var double := PropertyLib.tier(property_id) >= 2
	var buckets: Dictionary = {}
	var bed_size := Vector3(2.2, 0.7, 1.5)
	# Bett: GLB-Modell im Versteck (Einzel-/Doppelbett), Box in Business-Räumen.
	if hideout:
		bed_size = Vector3(2.1, 0.7, 2.0) if double else Vector3(1.2, 0.7, 2.1)
		_model("fb_bed_double_A" if double else "fb_bed_single_A", 2.0 if double else 1.1, bed)
	else:
		_bucket_box(buckets, "wood", bed + Vector3(0, 0.28, 0), Vector3(2.2, 0.35, 1.5))
		_bucket_box(buckets, "poi_white", bed + Vector3(0.05, 0.52, 0), Vector3(2.0, 0.22, 1.35))
		_bucket_box(buckets, "poi_white", bed + Vector3(-0.7, 0.68, 0), Vector3(0.5, 0.12, 0.9))
	# Waffenschrank + Teppich (dunkel).
	_bucket_box(buckets, "poi_dark", locker + Vector3(0, 0.95, 0), Vector3(0.9, 1.9, 0.6))
	_bucket_box(buckets, "poi_dark", (bed + locker) * 0.5 + Vector3(0, 0.06, -1.2), Vector3(2.6, 0.04, 1.8))
	# Phase 27: Kleiderschrank (Holz, vorne rechts) + TV (Wand links).
	var has_wardrobe := PropertyLib.has_wardrobe(property_id, upgrades)
	if has_wardrobe:
		_bucket_box(buckets, "wood", wardrobe + Vector3(0, 1.05, 0), Vector3(1.2, 2.1, 0.7))
	_bucket_box(buckets, "poi_dark", tv + Vector3(0, 1.3, 0), Vector3(0.12, 0.8, 1.4))
	_bucket_box(buckets, "poi_dark", tv + Vector3(0.2, 0.45, 0), Vector3(0.5, 0.9, 1.6))
	for mat_name in buckets:
		var mi := MeshInstance3D.new()
		mi.mesh = (buckets[mat_name] as SurfaceTool).commit()
		mi.material_override = MatLib.get_mat(str(mat_name))
		add_child(mi)
	# Phase 74: Stash-Kiste + Möbel der Art (GLB, je 1 Draw Call).
	_model("fb_cabinet_small", 0.9, stash)
	for f in SafehouseLib.furniture(p):
		# Eintrag: [Modell, Zielbreite, Vector3 (lokal zum Gebäude), Drehung?]
		_model(str(f[0]), float(f[1]), _room_pos + (f[2] as Vector3), float(f[3]) if f.size() > 3 else 0.0)
	# Kollision: Bett + Schrank + Kiste (Welt-Layer, damit man nicht durchläuft).
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	# Lokale Positionen (body/interior im Ursprung) — global_position
	# vor Tree-Entry wäre ungültig.
	_add_col(body, bed + Vector3(0, 0.35, 0), bed_size)
	_add_col(body, locker + Vector3(0, 0.95, 0), Vector3(0.9, 1.9, 0.6))
	_add_col(body, stash + Vector3(0, 0.4, 0), Vector3(0.9, 0.8, 0.7))
	if has_wardrobe:
		_add_col(body, wardrobe + Vector3(0, 1.05, 0), Vector3(1.2, 2.1, 0.7))
	_add_col(body, tv + Vector3(0.2, 0.45, 0), Vector3(0.5, 0.9, 1.6))
	# Interaktions-Spots (Layer 32, Greifer-E).
	_add_spot("bed", bed)
	_add_spot("locker", locker)
	_add_spot("stash", stash)
	if has_wardrobe:
		_add_spot("wardrobe", wardrobe)
	_add_spot("tv", tv)


func _add_col(body: StaticBody3D, at: Vector3, size: Vector3) -> void:
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	col.shape = box
	col.position = at
	body.add_child(col)


func _add_spot(kind: String, at: Vector3) -> void:
	var spot := SafehouseSpot.new()
	spot.kind = kind
	spot.property_id = property_id
	add_child(spot)
	spot.global_position = at


## Möbelstück als GLB (SkinLib, 1 Draw Call). Fehlt das Modell, entfällt
## das Stück — Bett/Schrank/TV bleiben als Box-Buckets erhalten.
func _model(model: String, width: float, at: Vector3, rot: float = 0.0) -> void:
	var data: Dictionary = SkinLib.get_furniture_skin(model, width)
	if data.is_empty():
		return
	var mi := MeshInstance3D.new()
	mi.name = model
	mi.mesh = data["mesh"]
	mi.position = at
	mi.rotation.y = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_model_count += 1


func _bucket_box(buckets: Dictionary, mat_name: String, at: Vector3, size: Vector3) -> void:
	if not buckets.has(mat_name):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		buckets[mat_name] = st
	WorldStreamer._append_box(buckets[mat_name], Transform3D(Basis(), at), size)


## Phase 28: Deko-Paket (DecorLib) — Wandbilder, Pflanzen, Teppich +
## Stehlampe (emissiv, KEIN Licht). Nur bei gekauftem Upgrade, einmalig.
func add_decor() -> void:
	if _decor_added:
		return
	_decor_added = true
	var buckets: Dictionary = {}
	for box in DecorLib.decor_boxes(_room_size):
		_bucket_box(buckets, str(box["mat"]), _room_pos + (box["pos"] as Vector3), box["size"] as Vector3)
	for mat_name in buckets:
		var mi := MeshInstance3D.new()
		mi.mesh = (buckets[mat_name] as SurfaceTool).commit()
		mi.material_override = MatLib.get_mat(str(mat_name))
		add_child(mi)
	# Stehlampe: Mast (dunkel) + emissiver Schirm (warm, kein Licht).
	var lamp_at := _room_pos + Vector3(_room_size.x * 0.5 - 1.2, 0.0, 0.5)
	var pole := MeshInstance3D.new()
	var pb := BoxMesh.new()
	pb.size = Vector3(0.1, 1.5, 0.1)
	pole.mesh = pb
	pole.material_override = MatLib.get_mat("poi_dark")
	pole.position = lamp_at + Vector3(0, 0.75, 0)
	add_child(pole)
	var shade := MeshInstance3D.new()
	var sb := BoxMesh.new()
	sb.size = Vector3(0.5, 0.4, 0.5)
	shade.mesh = sb
	var lm := StandardMaterial3D.new()
	lm.albedo_color = DecorLib.lamp_color()
	lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lm.emission_enabled = true
	lm.emission = DecorLib.lamp_color()
	lm.emission_energy_multiplier = 0.6
	shade.material_override = lm
	shade.position = lamp_at + Vector3(0, 1.6, 0)
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shade)


## Phase 28: Hat der Innenraum Deko? (Test-Getter)
func has_decor() -> bool:
	return _decor_added


## Phase 74: Anzahl platzierter Möbel-Modelle (Test-Getter).
func get_model_count() -> int:
	return _model_count
