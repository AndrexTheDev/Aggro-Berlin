class_name DestructionSystem
extends Node
## ============================================================
## DestructionSystem — Autoload "Destruction" (Phase 12)
## ------------------------------------------------------------
## Kiez-Mod: Zerstörung für die ganze Welt. Verbindet Schuss,
## Explosion, Rammstoß und Greifer mit zerstörbaren Strukturen und
## einem harten Trümmer-Budget.
## ------------------------------------------------------------
## Geo-Mod-Lehren, die hier 1:1 umgesetzt sind (siehe
## docs/PHASE12_RESEARCH.md):
##  * Arbeit über Frames verteilen  -> max 1 Mesh-Rebuild/Frame.
##  * Abgetrennte Teile bekommen Physik -> spawn_shard().
##  * Speicherdeckel: alte Zerstörung recyceln statt hart limitieren
##    -> Trümmer-Ringpuffer mit TTL (RF2-Verfahren).
##  * Kollision wächst mit -> Destructible baut Collider-Läufe neu.
## ------------------------------------------------------------
## PERFORMANCE: Pool max 48 RigidBodies (Layer 4 = greifbar), alle
## anderen Objekte werden NUR deaktiviert. Meshes/Materialien geteilt.
## Keine Allokation im Dauerlauf; _process ist im Leerlauf fast frei.
## ============================================================

const MAX_DEBRIS := 48
const DEBRIS_TTL := 22.0
const REBUILD_PER_FRAME := 1
const CRUSH_SPEED := 4.5
const CRUSH_DAMAGE := 26.0
const SEARCH_MARGIN := 32.0

var _pool: Array[RigidBody3D] = []
var _pool_meta: Array[Dictionary] = []
var _next_slot: int = 0
var _dirty: Array = []
var _states: Dictionary = {}          # structure_id -> Zustand (persistiert)
var _host: Node = null
var _shards_spawned: int = 0
var _cells_destroyed: int = 0
var _rebuilds: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	add_to_group("destruction_system")


func _get_host() -> Node:
	if _host != null and is_instance_valid(_host):
		return _host
	var scene := get_tree().current_scene
	if scene == null:
		scene = self
	_host = scene
	return _host


# ------------------------------------------------------------
# Trümmer-Pool (Ring-Reuse + TTL, keine queue_free-Spikes)
# ------------------------------------------------------------

func _make_slot() -> RigidBody3D:
	var body := RigidBody3D.new()
	body.collision_layer = 4          # props -> vom Greifer greifbar
	body.collision_mask = 1 | 2 | 4 | 8 | 16
	body.mass = 12.0
	body.can_sleep = true
	body.contact_monitor = true
	body.max_contacts_reported = 2
	# Phase 36 (HL2/$surfaceprop): geteiltes Standard-Material (wird in
	# spawn_shard je Materialname überschrieben, gecachte Referenz).
	body.physics_material_override = PhysicsMatLib.get_material("wood")
	var col := CollisionShape3D.new()
	col.name = "Col"
	col.shape = BoxShape3D.new()
	body.add_child(col)
	var mi := MeshInstance3D.new()
	mi.name = "Skin"
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(mi)
	body.body_entered.connect(_on_debris_hit.bind(body))
	_get_host().add_child(body)
	body.process_mode = Node.PROCESS_MODE_DISABLED
	body.visible = false
	return body


func _acquire() -> RigidBody3D:
	while _pool.size() < MAX_DEBRIS:
		_pool.append(_make_slot())
		_pool_meta.append({"age": 0.0, "active": false})
	# Ältesten Slot recyceln (RF2: alte Zerstörung zurücksetzen).
	var slot := _next_slot
	_next_slot = (_next_slot + 1) % MAX_DEBRIS
	var body := _pool[slot]
	_pool_meta[slot] = {"age": 0.0, "active": true}
	body.process_mode = Node.PROCESS_MODE_INHERIT
	body.visible = true
	body.sleeping = false
	return body


## Ein größerer Brocken (aus einer eingestürzten Zelle).
func spawn_shard(world_pos: Vector3, size: Vector3, material: String) -> RigidBody3D:
	var s := Vector3(maxf(0.2, size.x), maxf(0.2, size.y), maxf(0.2, size.z))
	var body := _acquire()
	body.global_position = world_pos
	body.global_rotation = Vector3.ZERO
	body.mass = clampf(FractureLib.box_volume(s) * 180.0, 3.0, 220.0)
	# Phase 36: Reibung/Elastizität an die Materialkategorie koppeln.
	body.physics_material_override = PhysicsMatLib.get_material(material)
	var col := body.get_node("Col") as CollisionShape3D
	var bs := col.shape as BoxShape3D
	bs.size = s
	var mi := body.get_node("Skin") as MeshInstance3D
	mi.mesh = FractureLib.unit_shard_mesh("shard_%s" % _size_key(s), s)
	mi.material_override = MatLib.get_mat(material)
	body.linear_velocity = Vector3.ZERO
	body.angular_velocity = Vector3.ZERO
	body.apply_central_impulse(Vector3(randf_range(-1.0, 1.0), randf_range(0.4, 1.6), randf_range(-1.0, 1.0)).normalized() * body.mass * 2.2)
	_shards_spawned += 1
	return body


## Kleine Splitter an der Einschlagstelle (Gefühl von Materialverlust).
func spawn_debris_at(world_pos: Vector3, material: String, count: int) -> void:
	for i in clampi(count, 1, 6):
		var s := Vector3(randf_range(0.22, 0.5), randf_range(0.2, 0.45), randf_range(0.22, 0.5))
		var p := world_pos + Vector3(randf_range(-0.6, 0.6), randf_range(-0.3, 0.8), randf_range(-0.6, 0.6))
		spawn_shard(p, s, material)


func _size_key(s: Vector3) -> String:
	return "%.1f_%.1f_%.1f" % [s.x, s.y, s.z]


## Trümmer erschlagen NPCs (Red Faction: Geometrie tötet).
func _on_debris_hit(other: Node, body: RigidBody3D) -> void:
	if other == null or not is_instance_valid(other):
		return
	if body.linear_velocity.length() < CRUSH_SPEED:
		return
	if other.has_method("apply_damage"):
		var dir := (other as Node3D).global_position - body.global_position
		other.call("apply_damage", CRUSH_DAMAGE, body.global_position, dir.normalized(), "crush", true)


# ------------------------------------------------------------
# Rebuild-Queue: maximal eine Struktur pro Frame
# ------------------------------------------------------------

func request_rebuild(structure: Destructible) -> void:
	if structure == null or _dirty.has(structure):
		return
	_dirty.append(structure)


## Phase 13: Trümmer treiben. Zerstörte Mauerstücke, die in der Spree
## landen, schwimmen an der Oberfläche und driften flussabwärts —
## die Zerstörung verzahnt sich mit dem Wasser statt darin zu versinken.
## Budget: nur aktive Slots (max 48), ein Auftrieb-Punkt pro Brocken.
func _physics_process(_delta: float) -> void:
	for i in _pool.size():
		var meta: Dictionary = _pool_meta[i]
		if not bool(meta.get("active", false)):
			continue
		var body := _pool[i]
		if body == null or not is_instance_valid(body):
			continue
		var xz := Vector2(body.global_position.x, body.global_position.z)
		if not WaterLib.is_water(xz):
			continue
		var col := body.get_node_or_null("Col") as CollisionShape3D
		var radius := 0.35
		if col != null and col.shape is BoxShape3D:
			radius = maxf(0.12, (col.shape as BoxShape3D).size.y * 0.5)
		var force := WaterLib.pontoon_force(body.global_position, radius, body.linear_velocity, WaterLib.t)
		if force != 0.0:
			body.apply_central_force(Vector3.UP * force)
		# Widerstand + Strömung (Holz/Beton treibt unterschiedlich schnell).
		body.apply_central_force(-body.linear_velocity * body.mass * 0.9)
		body.apply_central_force(WaterLib.current_at(xz) * body.mass * 0.8)
		body.apply_torque(-body.angular_velocity * body.mass * 0.25)


func _process(delta: float) -> void:
	# 1) Mesh-Rebuilds budgetiert (Geo-Mod: Boolean über Frames verteilt).
	var done := 0
	while not _dirty.is_empty() and done < REBUILD_PER_FRAME:
		# Untypisiert holen: eine freed Instance darf nicht in eine
		# typisierte Variable zugewiesen werden (Godot-Fehler).
		var entry: Variant = _dirty.pop_front()
		done += 1
		if entry == null or not is_instance_valid(entry):
			continue
		var s := entry as Destructible
		if s == null:
			continue
		if s.needs_rebuild():
			s.rebuild()
			_rebuilds += 1
		note_state(s)
	# 2) Trümmer altern lassen und recyceln.
	for i in _pool.size():
		var meta: Dictionary = _pool_meta[i]
		if not bool(meta.get("active", false)):
			continue
		meta["age"] = float(meta["age"]) + delta
		var body := _pool[i]
		if float(meta["age"]) >= DEBRIS_TTL or not is_instance_valid(body):
			meta["active"] = false
			if is_instance_valid(body):
				body.process_mode = Node.PROCESS_MODE_DISABLED
				body.visible = false


# ------------------------------------------------------------
# Öffentliche API (Waffen / Explosion / Fahrzeug / Greifer)
# ------------------------------------------------------------

## Kugeltreffer: collider kommt direkt aus dem Hitscan-Ray.
func bullet_hit(collider: Object, point: Vector3, damage: float) -> int:
	var d := collider as Destructible
	if d == null or not is_instance_valid(d):
		return 0
	var killed := d.hit(point, damage)
	_cells_destroyed += killed
	if killed > 0:
		note_state(d)
	return killed


## Radius-Schnitt: Explosion, Manipulator-Launch, Rammstoß.
func carve(pos: Vector3, radius: float, energy: float = 1.0) -> int:
	var total := 0
	for n in get_tree().get_nodes_in_group("destructible"):
		var d := n as Destructible
		if d == null or not is_instance_valid(d) or d.is_collapsed():
			continue
		if d.global_position.distance_to(pos) > radius + SEARCH_MARGIN:
			continue
		var killed := d.carve(pos, radius, energy)
		if killed > 0:
			total += killed
			note_state(d)
	_cells_destroyed += total
	if total > 0:
		Game.emit_danger(pos, true)
	return total


## Zustand merken, damit Berlin auch nach Chunk-Unload kaputt bleibt.
func note_state(d: Destructible) -> void:
	if d == null or d.structure_id == "":
		return
	var st := d.get_state()
	if not st.is_empty():
		_states[d.structure_id] = st


## Wird von Destructible/WorldStreamer beim Aufbau aufgerufen.
func restore_state(d: Destructible) -> void:
	if d == null or d.structure_id == "":
		return
	if _states.has(d.structure_id):
		d.apply_state(_states[d.structure_id])


func get_save_data() -> Dictionary:
	return {"states": _states}


func load_save_data(data: Variant) -> void:
	if typeof(data) != TYPE_DICTIONARY:
		return
	_states = data.get("states", {})
	# Bereits geladene Strukturen sofort nachziehen.
	for n in get_tree().get_nodes_in_group("destructible"):
		var d := n as Destructible
		if d != null and is_instance_valid(d):
			restore_state(d)


func reset_all() -> void:
	_states.clear()
	for n in get_tree().get_nodes_in_group("destructible"):
		var d := n as Destructible
		if d != null and is_instance_valid(d):
			d.queue_free()


# ------------------------------------------------------------
# Statistik (Perf-HUD)
# ------------------------------------------------------------

func get_active_debris() -> int:
	var n := 0
	for meta in _pool_meta:
		if bool(meta.get("active", false)):
			n += 1
	return n


func get_structure_count() -> int:
	return get_tree().get_nodes_in_group("destructible").size()


func get_stats() -> Dictionary:
	return {
		"structures": get_structure_count(),
		"debris": get_active_debris(),
		"cells": _cells_destroyed,
		"shards": _shards_spawned,
		"rebuilds": _rebuilds,
	}


func get_perf_line() -> String:
	return "Kiez-Mod: %d Strukturen | %d/%d Trümmer | %d Zellen weg" % [
		get_structure_count(), get_active_debris(), MAX_DEBRIS, _cells_destroyed]
