class_name RaceSign
extends StaticBody3D
## ============================================================
## RaceSign — Schild am AVUS-Start (Phase 18). Das Rennen selbst
## startet durch Einfahrt ins Startfeld (im Auto/Bike). Das Schild
## gibt nur den Hinweis (E zu Fuß).
## ============================================================


func _init() -> void:
	collision_layer = 32
	collision_mask = 0


func _ready() -> void:
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.8, 2.2, 0.3)
	col.shape = bs
	col.position = Vector3(0, 1.1, 0)
	add_child(col)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(0, 1.6, 0)), Vector3(1.8, 1.0, 0.15))
	WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(0, 0.5, 0)), Vector3(0.15, 1.2, 0.15))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = MatLib.get_mat("poi_blue")
	add_child(mi)


func on_interact(_player: Node) -> void:
	Game.show_hint("AVUS-Rennen: Fahr im Auto/Bike ins Startfeld (Kiez) — Countdown startet automatisch", 4.0)


func get_interact_hint() -> String:
	return "[E] AVUS-Rennen (Einfahrt ins Startfeld startet)"
