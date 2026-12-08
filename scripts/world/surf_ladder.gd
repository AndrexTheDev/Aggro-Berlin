class_name SurfLadder
extends StaticBody3D
## ============================================================
## SurfLadder — Dachleiter an Tram/S-Bahn (Phase 81)
## ------------------------------------------------------------
## Liegt auf der Interaktions-Ebene (32). [E] klettert aufs Dach;
## das Ziel hängt am Fahrzeug und wandert mit ihm mit.
## PERFORMANCE: 1 Box-Collider, 1 kleines Mesh (Holme + Sprossen + Rückwand).
## ============================================================

var vehicle: Node3D = null
## Zielpunkt auf dem Dach in Fahrzeug-Koordinaten.
var roof_local: Vector3 = Vector3.ZERO
## Ausdehnung: (Breite, Höhe, Tiefe) — die Leiter liegt an der Stirnseite.
var size: Vector3 = Vector3(1.2, 3.0, 0.4)


func _init() -> void:
	collision_layer = 32
	collision_mask = 0


func _ready() -> void:
	add_to_group("surf_ladder")
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	col.shape = bs
	add_child(col)
	_build_mesh()


func _build_mesh() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := size.y
	var along_x := size.x >= size.z
	var w := (size.x if along_x else size.z) - 0.1
	for side in [-1.0, 1.0]:
		var off := Vector3(float(side) * w * 0.5, 0.0, 0.0) if along_x else Vector3(0.0, 0.0, float(side) * w * 0.5)
		WorldStreamer._append_box(st, Transform3D(Basis(), off), Vector3(0.06, h, 0.06))
	for i in 6:
		var y := -h * 0.5 + 0.3 + float(i) * (h - 0.6) / 5.0
		var rung := Vector3(w, 0.05, 0.05) if along_x else Vector3(0.05, 0.05, w)
		WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(0.0, y, 0.0)), rung)
	# Rückwand auf der Fahrzeugseite: die Leiter ist als Fläche sichtbar,
	# der Greifkörper ist dann nicht größer als das, was man sieht.
	var depth := size.z if along_x else size.x
	var out := signf(position.z) if along_x else signf(position.x)
	var plate := Vector3(w, h, 0.04) if along_x else Vector3(0.04, h, w)
	var off := Vector3(0.0, 0.0, -out * (depth * 0.5 - 0.02)) if along_x else Vector3(-out * (depth * 0.5 - 0.02), 0.0, 0.0)
	WorldStreamer._append_box(st, Transform3D(Basis(), off), plate)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = MatLib.get_mat("gunmetal")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func on_interact(player: Node) -> void:
	var p := player as PlayerController
	if p == null or vehicle == null or not is_instance_valid(vehicle):
		return
	if p.climb_to(vehicle, roof_local):
		Game.show_hint("Dach erreicht — [C] ducken gegen den Fahrtwind", 2.5)
	else:
		Game.show_hint("Klettern gerade nicht möglich", 1.2)


func get_interact_hint() -> String:
	return "[E] aufs Dach klettern"
