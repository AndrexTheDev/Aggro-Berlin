class_name CorpseLootPoint
extends StaticBody3D
## ============================================================
## CorpseLootPoint — E-Interaktion an einer NPC-Leiche (Phase 73)
## ------------------------------------------------------------
## Die Leiche selbst hat keine Kollision mehr (NpcDummy.die setzt
## Layer/Maske auf 0, der Ragdoll bewegt die Knochen). Dieser kleine
## Layer-32-Körper folgt dem Rumpf und leitet E an den NPC weiter.
## ============================================================

var npc: Node = null


func _init() -> void:
	collision_layer = 32   # interactable
	collision_mask = 0


func _ready() -> void:
	add_to_group("corpse_loot")
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.3, 0.9, 1.3)
	col.shape = bs
	col.position = Vector3(0, 0.4, 0)
	add_child(col)


func on_interact(player: Node) -> void:
	if npc != null and is_instance_valid(npc) and npc.has_method("loot_corpse"):
		npc.call("loot_corpse", player)


func get_interact_hint() -> String:
	if npc == null or not is_instance_valid(npc):
		return "[E] Leiche durchsuchen"
	var items: Variant = npc.get("loot")
	var n := (items as Dictionary).size() if items is Dictionary else 0
	return "[E] Leiche durchsuchen" if n > 0 else "[E] Leiche (leer)"
