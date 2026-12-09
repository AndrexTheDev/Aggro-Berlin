class_name TransitStairs
extends StaticBody3D
## ============================================================
## TransitStairs — Abgang (Halle) / Aufgang (Bahnsteig) (Phase 81)
## ------------------------------------------------------------
## Liegt auf der Interaktions-Ebene (32). [E] versetzt den Spieler
## zwischen Bahnhofshalle und unterirdischem Bahnsteig.
## PERFORMANCE: 1 Box-Collider, 1 kleines Mesh.
## ============================================================

var system: Node = null
var line_id: String = ""
var station_idx: int = 0
## true = Abgang in der Halle (nach unten), false = Aufgang am Bahnsteig.
var down: bool = true


func _init() -> void:
	collision_layer = 32
	collision_mask = 0


func _ready() -> void:
	add_to_group("transit_stairs")
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(2.2, 2.2, 2.2)
	col.shape = bs
	add_child(col)
	# Treppenrahmen: dunkler Schacht + zwei Geländer, EIN Mesh.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(0.0, -0.95, 0.0)), Vector3(2.0, 0.3, 2.0))
	for side in [-1.0, 1.0]:
		WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(float(side) * 1.0, -0.2, 0.0)), Vector3(0.08, 1.2, 2.0))
	WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(0.0, 0.4, -1.0)), Vector3(2.0, 0.08, 0.08))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = MatLib.get_mat("poi_yellow" if down else "poi_dark")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func on_interact(_player: Node) -> void:
	if system != null and is_instance_valid(system) and system.has_method("use_stairs"):
		system.call("use_stairs", line_id, station_idx, down)


func get_interact_hint() -> String:
	return "[E] Abgang zur %s" % line_id if down else "[E] Aufgang zur Bahnhofshalle"
