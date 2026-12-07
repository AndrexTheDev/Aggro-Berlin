class_name FenceSpot
extends StaticBody3D
## ============================================================
## FenceSpot — Abgabeort für Beute (Phase 72)
## ------------------------------------------------------------
## Gleicher Mechanismus wie POIServicePoint/ImpoundSpot: Layer 32,
## der PhysicsGrabber ruft bei E on_interact(). Dazu ein kleines
## Markierungs-Mesh + Namensschild (nur in der Nähe sichtbar).
## PERFORMANCE: 1 Box-Shape, 1 Mesh, 1 Label3D, kein Prozess-Tick.
## ============================================================

const VISIBLE_RANGE := 90.0
const LABEL_RANGE := 60.0

var spot_id: String = ""


## Layer schon bei .new() setzen (Tests prüfen vor Tree-Entry).
func _init() -> void:
	collision_layer = 32   # interactable
	collision_mask = 0


func _ready() -> void:
	add_to_group("fence_spot")
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.8, 1.4, 1.2)
	col.shape = bs
	col.position = Vector3(0, 0.7, 0)
	add_child(col)
	# Markierung: Kiste auf einem Tisch (1 Mesh, geteiltes Material).
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.3, 0.8, 0.8)
	mi.mesh = bm
	mi.position = Vector3(0, 0.4, 0)
	mi.material_override = MatLib.get_mat("wood")
	mi.visibility_range_end = VISIBLE_RANGE
	add_child(mi)
	var lbl := Label3D.new()
	lbl.text = FenceLib.name_of(spot_id)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 30
	lbl.pixel_size = 0.006
	lbl.position = Vector3(0, 1.9, 0)
	lbl.modulate = Color(0.95, 0.8, 0.4)
	lbl.outline_size = 8
	lbl.visibility_range_end = LABEL_RANGE
	add_child(lbl)


## Vom Greifer (E) aufgerufen: Hehler-Menü öffnen.
func on_interact(_player: Node) -> void:
	var svc := get_tree().get_first_node_in_group("fence_system")
	if svc != null and svc.has_method("open_for"):
		svc.call("open_for", spot_id)


func get_interact_hint() -> String:
	return "[E] %s — Beute abgeben" % FenceLib.name_of(spot_id)
