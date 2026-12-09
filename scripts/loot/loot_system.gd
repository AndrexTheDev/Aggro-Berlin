class_name LootSystem
extends Node
## ============================================================
## LootSystem — Beute in der Welt (Phase 73)
## ------------------------------------------------------------
## Dünnes System (Muster aus docs/RPG_CRIME_ARCHITECTURE.md):
##  * Zustand pro Container-ID (Inhalt, gesucht, Tag, zerstört) —
##    überlebt Innenraum-Abbau und Speichern.
##  * populate(): setzt Container an die Loot-Spots eines Innenraums.
##  * crate_destroyed(): zerstörte Kiste -> Beutel am Boden.
##  * open_container()/open_corpse(): Loot-Menü.
##  * Beute erneuert sich nach RESPAWN_DAYS (wie DayZ-Loot-Respawn).
##
## PERFORMANCE: Tick 4 Hz, Respawn-Prüfung nur alle 4 s; kein
## Per-Frame-String. Container sind 1 Mesh + 1 Collider ohne Tick.
## ============================================================

const TICK := 0.25
const RESPAWN_DAYS := 3
const MAX_BAGS := 16
const WORLD_SEED := 20261204

var _states: Dictionary = {}      # id -> {items, seen, day, gone, ctype}
var _menu: LootMenu = null
var _bags: Array[LootContainer] = []
var _timer: float = 0.0
var _ticks: int = 0
var _bag_seq: int = 0
var _spawned: int = 0


func _ready() -> void:
	add_to_group("loot_system")
	_menu = LootMenu.new()
	_menu.name = "LootMenu"
	add_child(_menu)


func _process(delta: float) -> void:
	_timer += delta
	if _timer < TICK:
		return
	_timer = 0.0
	_ticks += 1
	if _ticks % 16 == 0:
		_respawn_tick()


# ------------------------------------------------------------
# Zustand + Spawn
# ------------------------------------------------------------

func _day() -> int:
	var dn := get_tree().get_first_node_in_group("day_night")
	if dn != null and dn.has_method("get_day"):
		return int(dn.call("get_day"))
	return 0


## Zustand eines Containers holen oder beim ersten Mal würfeln.
## Der Würfel hängt nur an der ID -> gleiche ID = gleiche Beute.
func state_for(id: String, ctype: String, loc: String, tier: int = 1) -> Dictionary:
	var st: Dictionary = _states.get(id, {})
	if st.is_empty():
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(id) ^ WORLD_SEED
		st = {"items": LootLib.roll_container(ctype, loc, rng, tier), "seen": false,
			"day": _day(), "gone": false, "ctype": ctype}
		_states[id] = st
	return st


## Container an die Loot-Spots eines Innenraums setzen. Jeder Spot:
## {type: Container-Typ, pos: Vector3 (lokal), rot: float}. Liefert Anzahl.
func populate(spots: Array, parent: Node3D, base_id: String, loc: String, tier: int = 1) -> int:
	var n := 0
	for i in spots.size():
		var s: Dictionary = spots[i]
		var id := "%s:%d" % [base_id, i]
		var ctype := str(s.get("type", "crate"))
		var c := LootLib.container(ctype)
		var st := state_for(id, ctype, loc, tier)
		if bool(st.get("gone", false)):
			continue
		var node: Node3D
		if bool(c["solid"]):
			var crate := LootCrate.new()
			crate.setup_crate(id, ctype, st["items"], bool(st["seen"]))
			_forget_destruction(crate.structure_id)
			node = crate
		else:
			var box := LootContainer.new()
			box.setup(id, ctype, st["items"], bool(st["seen"]))
			node = box
		node.position = s["pos"]
		node.rotation.y = float(s.get("rot", 0.0))
		parent.add_child(node)
		n += 1
		_spawned += 1
	return n


func _forget_destruction(structure_id: String) -> void:
	if has_node("/root/Destruction"):
		var d := get_node("/root/Destruction")
		if d.get("_states") is Dictionary:
			(d.get("_states") as Dictionary).erase(structure_id)


# ------------------------------------------------------------
# Menü
# ------------------------------------------------------------

## Phase 74: Behälter einer Immobilie entfernen (Kauf eines Verstecks) —
## Zustände löschen, damit beim Verkauf nicht dieselbe Kiste wieder da steht.
func clear_poi(base_id: String) -> void:
	var prefix := base_id + ":"
	for id in _states.keys():
		if str(id).begins_with(prefix):
			_states.erase(id)
	for n in get_tree().get_nodes_in_group("loot_container"):
		var c := n as Node3D
		if c != null and str(c.get("container_id")).begins_with(prefix):
			c.queue_free()


func open_container(c: Node) -> void:
	if c == null or not is_instance_valid(c) or _menu == null:
		return
	var g: GridInventory = c.get("grid")
	if g == null:
		return
	_menu.open_source(g, LootLib.container_name(str(c.get("ctype"))), c)


func open_corpse(npc: Node) -> void:
	if npc == null or not is_instance_valid(npc) or _menu == null:
		return
	var items: Variant = npc.get("loot")
	var c := LootLib.container("corpse")
	var g := GridInventory.new(int(c["cols"]), int(c["rows"]))
	g.from_counts(items if items is Dictionary else {}, false)
	_menu.open_source(g, "Leiche", npc)


## Phase 74: Stash-Raster im Loot-Menü öffnen (Quelle = Lager, kein Container).
func open_grid(grid: GridInventory, title: String, source: Node) -> void:
	if grid == null or _menu == null:
		return
	_menu.open_source(grid, title, source)


func is_menu_open() -> bool:
	return _menu != null and _menu.is_open()


# ------------------------------------------------------------
# Zurückschreiben
# ------------------------------------------------------------

## Container-Inhalt nach dem Plündern merken (leer -> Zustand bleibt,
## damit der Behälter beim nächsten Spawn leer bleibt).
func commit_container(c: Node) -> void:
	var id := str(c.get("container_id"))
	var g: GridInventory = c.get("grid")
	if id == "" or g == null:
		return
	var st: Dictionary = _states.get(id, {})
	if st.is_empty():
		st = {"items": {}, "seen": true, "day": _day(), "gone": false, "ctype": str(c.get("ctype"))}
		_states[id] = st
	st["items"] = g.counts()
	st["seen"] = g.hidden_count() == 0
	if c is LootContainer and g.is_empty() and str(c.get("ctype")) == "bag":
		_drop_bag(c as LootContainer)


func commit_corpse(npc: Node, counts: Dictionary) -> void:
	if npc != null and is_instance_valid(npc) and npc.has_method("commit_loot"):
		npc.call("commit_loot", counts)


# ------------------------------------------------------------
# Zerstörung + Beutel
# ------------------------------------------------------------

## Zerstörte Kiste: Zustand als "weg" merken, Inhalt als Beutel auslegen.
func crate_destroyed(crate: Node, pos: Vector3, items: Dictionary) -> void:
	var id := str(crate.get("container_id"))
	if id != "" and _states.has(id):
		_states[id]["gone"] = true
		_states[id]["items"] = {}
	spill(pos, items)
	if is_instance_valid(crate):
		crate.queue_free()


## Beutel mit Inhalt an einer Weltposition auslegen (bleibt liegen).
## Passt nicht alles in einen Beutel (6 × 6), gibt es einen zweiten daneben —
## Beute geht nie verloren.
func spill(pos: Vector3, items: Dictionary) -> LootContainer:
	if items.is_empty():
		return null
	_bag_seq += 1
	var id := "bag:%d" % _bag_seq
	var bag := LootContainer.new()
	bag.setup(id, "bag", items, true)
	var fitted := bag.grid.counts()
	var rest: Dictionary = {}
	for k in items:
		var left := int(items[k]) - int(fitted.get(k, 0))
		if left > 0:
			rest[str(k)] = left
	_states[id] = {"items": fitted, "seen": true, "day": _day(), "gone": false,
		"ctype": "bag", "pos": pos}
	add_child(bag)
	bag.global_position = pos
	bag.rotation.y = float(_bag_seq % 7) * 0.9
	_bags.append(bag)
	_trim_bags()
	if not rest.is_empty():
		spill(pos + Vector3(0.6, 0.0, 0.4), rest)
	return bag


func _drop_bag(bag: LootContainer) -> void:
	_states.erase(bag.container_id)
	_bags.erase(bag)
	if is_instance_valid(bag):
		bag.queue_free()


func _trim_bags() -> void:
	while _bags.size() > MAX_BAGS:
		var old: LootContainer = _bags[0]
		_bags.remove_at(0)
		_states.erase(old.container_id)
		if is_instance_valid(old):
			old.queue_free()


# ------------------------------------------------------------
# Respawn
# ------------------------------------------------------------

## Alte Container erneuern sich (neue Beute, zerstörte Kisten kommen
## zurück). Beutel und der aktive Innenraum sind nicht betroffen.
func _respawn_tick() -> void:
	var today := _day()
	var stale: Array[String] = []
	for id in _states:
		var st: Dictionary = _states[id]
		if str(st.get("ctype", "")) == "bag":
			continue
		if today - int(st.get("day", today)) >= RESPAWN_DAYS:
			stale.append(str(id))
	for id in stale:
		_forget_destruction("lc_" + id)
		_states.erase(id)


## Erzwingt eine Erneuerung aller Container (Tests / Debug).
func respawn_all() -> void:
	for id in _states.keys():
		if str(_states[id].get("ctype", "")) != "bag":
			_forget_destruction("lc_" + str(id))
			_states.erase(id)


# ------------------------------------------------------------
# Persistenz + Statistik
# ------------------------------------------------------------

func get_save_data() -> Dictionary:
	return {"containers": _states, "bag_seq": _bag_seq}


func load_save_data(data: Dictionary) -> void:
	if typeof(data) != TYPE_DICTIONARY:
		return
	_states = data.get("containers", {})
	_bag_seq = int(data.get("bag_seq", 0))
	# Beutel sind flüchtig (liegen nur in der Sitzung da) — Zustände verwerfen.
	for id in _states.keys():
		if str(_states[id].get("ctype", "")) == "bag":
			_states.erase(id)


func get_state_count() -> int:
	return _states.size()


func get_bag_count() -> int:
	return _bags.size()


func get_spawned_total() -> int:
	return _spawned


func force_tick() -> void:
	_respawn_tick()
