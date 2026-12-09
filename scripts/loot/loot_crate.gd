class_name LootCrate
extends Destructible
## ============================================================
## LootCrate — feste, ZERSTÖRBARE Beutekiste (Phase 73)
## ------------------------------------------------------------
## Kiste/Fass/Palette: begehbar-solid (Layer 1) UND durchsuchbar
## (Layer 32). Wird sie zerschossen, gerammt oder gesprengt, gibt
## collapse() ihren Inhalt als Beutel frei (LootSystem.spill) —
## "Loot aus zerstörten Kisten".
##
## PERFORMANCE: unbeschädigt = 1 Zelle, 1 Collider (Lazy Fracture wie
## bei allen Destructibles) + 1 Dekorations-Mesh (KayKit-Modell).
## ============================================================

var container_id: String = ""
var ctype: String = "crate"
var grid: GridInventory = null


func setup_crate(id: String, type: String, items: Dictionary, seen: bool = false) -> void:
	container_id = id
	ctype = type
	add_to_group("loot_container")   # Phase 74: LootSystem.clear_poi findet auch Kisten
	var c := LootLib.container(type)
	grid = GridInventory.new(int(c["cols"]), int(c["rows"]))
	grid.from_counts(items, seen)
	structure_id = "lc_" + id
	set_meta("loot_kind", type)
	collision_layer = 1 | 32   # Welt + interactable
	var hit: Vector3 = c["hit"]
	# Rumpf etwas kleiner als das Modell (Dekoration verschwindet mit der
	# Kiste). setup_parts statt setup_box: die Box steht auf dem Boden
	# (setup_box zentriert sie im Ursprung).
	setup_parts([{"center": Vector3(0, hit.y * 0.45, 0), "size": hit * 0.9}], str(c["mat"]), structure_id)


func _ready() -> void:
	super._ready()
	add_to_group("loot_crate")
	var c := LootLib.container(ctype)
	var model := str(c["model"])
	if model == "":
		return
	var data := SkinLib.get_loot_skin(model, float(c["w"]))
	if data.is_empty():
		return
	var hit: Vector3 = c["hit"]
	add_decoration(data["mesh"], "", Vector3(0, hit.y * 0.5, 0), true)


func on_interact(_player: Node) -> void:
	var sys := get_tree().get_first_node_in_group("loot_system")
	if sys != null and sys.has_method("open_container"):
		sys.call("open_container", self)


func get_interact_hint() -> String:
	if grid == null or grid.is_empty():
		return "[E] %s (leer)" % LootLib.container_name(ctype)
	return "[E] %s durchsuchen" % LootLib.container_name(ctype)


func is_empty() -> bool:
	return grid == null or grid.is_empty()


func commit() -> void:
	var sys := get_tree().get_first_node_in_group("loot_system")
	if sys != null and sys.has_method("commit_container"):
		sys.call("commit_container", self)


## Zerstörung: Inhalt + Zerstörungs-Bonus fallen als Beutel heraus.
func collapse() -> void:
	if is_collapsed():
		return
	var items := grid.counts() if grid != null else {}
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(container_id) + 7
	var bonus := LootLib.roll_destruction(str(get_meta("loot_kind", "crate")), rng)
	for id in bonus:
		items[id] = int(items.get(id, 0)) + int(bonus[id])
	var pos := global_position + Vector3(0, 0.05, 0)
	super.collapse()
	Game.show_hint("%s zerstört — Inhalt liegt frei" % LootLib.container_name(ctype), 1.6)
	var sys := get_tree().get_first_node_in_group("loot_system")
	if sys != null and sys.has_method("crate_destroyed"):
		sys.call("crate_destroyed", self, pos, items)
	else:
		queue_free()
