class_name LootContainer
extends StaticBody3D
## ============================================================
## LootContainer — durchsuchbarer Behälter (Phase 73)
## ------------------------------------------------------------
## Statisches Möbelstück (Regal, Schrank, Spind, Kühlschrank, Tresor,
## Beutel …) auf Layer 32 (interactable). Der PhysicsGrabber raycastet
## wie beim POIServicePoint und ruft on_interact().
##
## PERFORMANCE: 1 Collider, 1 MeshInstance3D (geteiltes Mesh aus dem
## SkinLib-Cache), kein Prozess-Tick. Der Inhalt lebt im LootSystem
## (Zustand pro container_id) und wird beim Spawn wiederhergestellt.
## ============================================================

var container_id: String = ""
var ctype: String = "crate"
var grid: GridInventory = null


## Layer schon bei .new() setzen (Tests prüfen vor Tree-Entry).
func _init() -> void:
	collision_layer = 32   # interactable
	collision_mask = 0


func setup(id: String, type: String, items: Dictionary, seen: bool = false) -> void:
	container_id = id
	ctype = type
	var c := LootLib.container(type)
	grid = GridInventory.new(int(c["cols"]), int(c["rows"]))
	grid.from_counts(items, seen)


func _ready() -> void:
	add_to_group("loot_container")
	var c := LootLib.container(ctype)
	var hit: Vector3 = c["hit"]
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = hit
	col.shape = bs
	col.position = Vector3(0, hit.y * 0.5, 0)
	add_child(col)
	var mi := MeshInstance3D.new()
	mi.name = "Skin"
	var model := str(c["model"])
	var data: Dictionary = {}
	if model != "":
		data = SkinLib.get_loot_skin(model, float(c["w"]))
	if not data.is_empty():
		mi.mesh = data["mesh"]
	else:
		var bm := BoxMesh.new()
		bm.size = hit
		mi.mesh = bm
		mi.material_override = MatLib.get_mat(str(c["mat"]))
		mi.position = Vector3(0, hit.y * 0.5, 0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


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


## Inhalt zurück ins LootSystem schreiben (nach dem Plündern).
func commit() -> void:
	var sys := get_tree().get_first_node_in_group("loot_system")
	if sys != null and sys.has_method("commit_container"):
		sys.call("commit_container", self)
