class_name EvidenceSpot
extends StaticBody3D
## ============================================================
## EvidenceSpot — Asservatenkammer-Schalter (Phase 29)
## ------------------------------------------------------------
## GTA V/VI (GTA Zone/GameRant [6][8]): konfiszierte Waffe aus der
## Asservatenkammer der Wache holen. Layer 32, Greifer-E ruft
## on_interact(). PERFORMANCE: 1 Box-Shape, kein Prozess-Tick.
## ============================================================


func _init() -> void:
	collision_layer = 32   # interactable
	collision_mask = 0


func _ready() -> void:
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.6, 1.4, 1.0)
	col.shape = bs
	col.position = Vector3(0, 0.7, 0)
	add_child(col)


## Vom Greifer (E) aufgerufen: Waffe auslösen (€150).
func on_interact(_player: Node) -> void:
	var svc := get_tree().get_first_node_in_group("confiscation_service")
	if svc != null and svc.has_method("pay_retrieve"):
		svc.call("pay_retrieve")


func get_interact_hint() -> String:
	var svc := get_tree().get_first_node_in_group("confiscation_service")
	if svc != null and svc.has_method("has_weapon") and svc.call("has_weapon"):
		return "[E] Asservatenkammer — Waffe auslösen (€ %d)" % ConfiscationLib.FEE
	return "Asservatenkammer — keine Waffe beschlagnahmt"
