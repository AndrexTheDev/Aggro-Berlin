class_name SafehouseInterior
extends Node3D
## ============================================================
## SafehouseInterior — möblierter Safehouse-Innenraum (Phase 26)
## ------------------------------------------------------------
## GTA V Safehouse (GTA Wiki [9]): Bett (Speichern + Zeit), Erste
## Hilfe, Waffenschrank. Die POI-Innenräume sind bereits begehbar
## (P9) — Besitz + aktives Safehouse möbliert den Raum: Bett hinten
## links, Waffenschrank hinten rechts (Tresen/Tisch bleiben frei).
## ------------------------------------------------------------
## PERFORMANCE: 3 Material-Buckets = 3 Surfaces, 2 Box-Shapes,
## 2 Layer-32-Spots (kein Tick). Nur solange Besitz + Safehouse.
## ============================================================

var property_id: String = ""
var _room_pos: Vector3 = Vector3.ZERO
var _room_size: Vector3 = Vector3(14, 12, 12)
var _decor_added: bool = false


## Baut die Möbel für ein Property-Dict (nach add_child aufrufen).
func setup(p: Dictionary) -> void:
	property_id = str(p["id"])
	_room_pos = p["pos"]
	_room_size = p.get("size", Vector3(14, 12, 12))
	add_to_group("safehouse_interior")
	var bed := SafehouseLib.bed_pos(p)
	var locker := SafehouseLib.locker_pos(p)
	var buckets: Dictionary = {}
	# Bett: Holzrahmen + weiße Matratze + Kissen.
	_bucket_box(buckets, "wood", bed + Vector3(0, 0.28, 0), Vector3(2.2, 0.35, 1.5))
	_bucket_box(buckets, "poi_white", bed + Vector3(0.05, 0.52, 0), Vector3(2.0, 0.22, 1.35))
	_bucket_box(buckets, "poi_white", bed + Vector3(-0.7, 0.68, 0), Vector3(0.5, 0.12, 0.9))
	# Waffenschrank + Teppich (dunkel).
	_bucket_box(buckets, "poi_dark", locker + Vector3(0, 0.95, 0), Vector3(0.9, 1.9, 0.6))
	_bucket_box(buckets, "poi_dark", (bed + locker) * 0.5 + Vector3(0, 0.06, -1.2), Vector3(2.6, 0.04, 1.8))
	# Phase 27: Kleiderschrank (Holz, vorne rechts) + TV (Wand links).
	var wardrobe := SafehouseLib.wardrobe_pos(p)
	var tv := SafehouseLib.tv_pos(p)
	_bucket_box(buckets, "wood", wardrobe + Vector3(0, 1.05, 0), Vector3(1.2, 2.1, 0.7))
	_bucket_box(buckets, "poi_dark", tv + Vector3(0, 1.3, 0), Vector3(0.12, 0.8, 1.4))
	_bucket_box(buckets, "poi_dark", tv + Vector3(0.2, 0.45, 0), Vector3(0.5, 0.9, 1.6))
	for mat_name in buckets:
		var mi := MeshInstance3D.new()
		mi.mesh = (buckets[mat_name] as SurfaceTool).commit()
		mi.material_override = MatLib.get_mat(str(mat_name))
		add_child(mi)
	# Kollision: Bett + Schrank (Welt-Layer, damit man nicht durchläuft).
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	# Lokale Positionen (body/interior im Ursprung) — global_position
	# vor Tree-Entry wäre ungültig.
	var bed_col := CollisionShape3D.new()
	var bed_box := BoxShape3D.new()
	bed_box.size = Vector3(2.2, 0.7, 1.5)
	bed_col.shape = bed_box
	bed_col.position = bed + Vector3(0, 0.35, 0)
	body.add_child(bed_col)
	var locker_col := CollisionShape3D.new()
	var locker_box := BoxShape3D.new()
	locker_box.size = Vector3(0.9, 1.9, 0.6)
	locker_col.shape = locker_box
	locker_col.position = locker + Vector3(0, 0.95, 0)
	body.add_child(locker_col)
	var wardrobe_col := CollisionShape3D.new()
	var wardrobe_box := BoxShape3D.new()
	wardrobe_box.size = Vector3(1.2, 2.1, 0.7)
	wardrobe_col.shape = wardrobe_box
	wardrobe_col.position = wardrobe + Vector3(0, 1.05, 0)
	body.add_child(wardrobe_col)
	var tv_col := CollisionShape3D.new()
	var tv_box := BoxShape3D.new()
	tv_box.size = Vector3(0.5, 0.9, 1.6)
	tv_col.shape = tv_box
	tv_col.position = tv + Vector3(0.2, 0.45, 0)
	body.add_child(tv_col)
	# Interaktions-Spots (Layer 32, Greifer-E).
	var bed_spot := SafehouseSpot.new()
	bed_spot.kind = "bed"
	add_child(bed_spot)
	bed_spot.global_position = bed
	var locker_spot := SafehouseSpot.new()
	locker_spot.kind = "locker"
	add_child(locker_spot)
	locker_spot.global_position = locker
	var wardrobe_spot := SafehouseSpot.new()
	wardrobe_spot.kind = "wardrobe"
	add_child(wardrobe_spot)
	wardrobe_spot.global_position = wardrobe
	var tv_spot := SafehouseSpot.new()
	tv_spot.kind = "tv"
	add_child(tv_spot)
	tv_spot.global_position = tv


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
