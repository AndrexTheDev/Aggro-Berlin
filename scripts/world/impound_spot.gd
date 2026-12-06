class_name ImpoundSpot
extends StaticBody3D
## ============================================================
## ImpoundSpot — Verwahrstellen-Schalter (Phase 28)
## ------------------------------------------------------------
## GTA V/Online Verwahrstelle (PC Gamer/GTA Wiki [1][2]): am Tor
## €250 zahlen → Wagen frei (kein Wanted). Gleicher Mechanismus
## wie POIServicePoint: Layer 32, Greifer-E ruft on_interact().
## PERFORMANCE: 1 Box-Shape, kein Prozess-Tick.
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


## Vom Greifer (E) aufgerufen: Wagen auslösen (€250).
func on_interact(_player: Node) -> void:
	var svc := get_tree().get_first_node_in_group("impound_service")
	if svc != null and svc.has_method("pay_release"):
		svc.call("pay_release")


func get_interact_hint() -> String:
	var svc := get_tree().get_first_node_in_group("impound_service")
	if svc != null and svc.has_method("has_car") and svc.call("has_car"):
		return "[E] Verwahrstelle — Wagen auslösen (€ %d)" % ImpoundLib.FEE
	return "Verwahrstelle — kein Wagen eingezogen"
