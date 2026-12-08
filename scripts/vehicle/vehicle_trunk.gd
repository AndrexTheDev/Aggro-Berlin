class_name VehicleTrunk
extends AnimatableBody3D
## ============================================================
## VehicleTrunk — Kofferraum eines Fahrzeugs (Phase 83)
## ------------------------------------------------------------
## Liegt auf der Interaktions-Ebene (32) am Heck. [E] öffnet das
## Beute-Menü mit dem Kofferraum-Raster (6 × 4) und einem
## Waffenfach (bis 4 Waffen). Der Inhalt bleibt je Fahrzeug-ID im
## Spielstand (Game.trunk_data) — auch wenn das Fahrzeug neu
## geladen wird. Fahrzeuge ohne ID (Verkehr, Polizei): nur für die
## laufende Sitzung.
## PERFORMANCE: 1 Box-Collider, kein Mesh.
## ============================================================

const COLS := 6
const ROWS := 4
const RACK_MAX := 4

var vehicle: Node3D = null
var vehicle_id: String = ""
var inventory: GridInventory = GridInventory.new(COLS, ROWS)
var rack: Array[Dictionary] = []


func _init() -> void:
	collision_layer = 32
	collision_mask = 0
	sync_to_physics = false


func _ready() -> void:
	add_to_group("vehicle_trunk")
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.6, 0.9, 0.5)
	col.shape = bs
	add_child(col)
	_load()


## Fahrzeug-ID nachträglich setzen (wird oft erst nach dem Einhängen vergeben).
func set_vehicle_id(id: String) -> void:
	if id == vehicle_id:
		return
	vehicle_id = id
	inventory = GridInventory.new(COLS, ROWS)
	rack.clear()
	_load()


func on_interact(_player: Node) -> void:
	var v := vehicle as SandboxVehicle
	if v != null:
		if v.is_driven():
			return   # während der Fahrt bleibt der Kofferraum zu
		v.get_trunk()   # ID abgleichen
	var menu := get_tree().get_first_node_in_group("loot_menu") as LootMenu
	if menu == null:
		Game.show_hint("Kofferraum lässt sich hier nicht öffnen", 1.2)
		return
	menu.open_source(inventory, "Kofferraum", self)


func get_interact_hint() -> String:
	return "[E] Kofferraum öffnen"


## Vom Beute-Menü nach jeder Änderung aufgerufen.
func commit() -> void:
	_save()


# ------------------------------------------------------------
# Waffenfach
# ------------------------------------------------------------

func rack_info() -> String:
	if rack.is_empty():
		return "Waffenfach: leer (0/%d)" % RACK_MAX
	var names: Array[String] = []
	for w in rack:
		names.append(str(w.get("name", "Waffe")))
	return "Waffenfach: %d/%d — %s" % [rack.size(), RACK_MAX, ", ".join(names)]


func rack_full() -> bool:
	return rack.size() >= RACK_MAX


func rack_empty() -> bool:
	return rack.is_empty()


func rack_store(w: WeaponResource) -> bool:
	if w == null or w.is_manipulator or rack_full():
		return false
	rack.append(Game.serialize_weapon(w))
	_save()
	return true


## Letzte eingelagerte Waffe herausnehmen (null = Fach leer).
func rack_take() -> WeaponResource:
	if rack.is_empty():
		return null
	var d: Dictionary = rack.pop_back()
	_save()
	return Game.deserialize_weapon(d)


# ------------------------------------------------------------
# Spielstand
# ------------------------------------------------------------

func _save() -> void:
	if vehicle_id == "":
		return
	Game.trunk_data[vehicle_id] = {"grid": inventory.to_dict(), "rack": rack.duplicate(true)}


func _load() -> void:
	if vehicle_id == "" or not Game.trunk_data.has(vehicle_id):
		return
	var d: Dictionary = Game.trunk_data[vehicle_id]
	inventory.from_dict(d.get("grid", {}))
	rack.clear()
	var raw: Variant = d.get("rack", [])
	if typeof(raw) == TYPE_ARRAY:
		for w in raw:
			if typeof(w) == TYPE_DICTIONARY and not rack_full():
				rack.append(w)
