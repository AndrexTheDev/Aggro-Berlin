class_name NooseManager
extends Node
## ============================================================
## NooseManager — SEK/NOOSE-Eskalation (Phase 25)
## ------------------------------------------------------------
## GTA5 NOOSE TRU (GTA Wiki): ab 4★ taktische Teams in SUVs
## (1 Fahrer + 2 seitlich schießende Officer), Body Armor, Carbine,
## aggressiveres Rammen. Ab 5★ zwei Teams. Berlin: SEK.
## Hört auf Game.wanted_changed + 0,5-s-Tick wie PoliceAir.
## Rückzug bei <4★ / Transit / unter Wasser (geschlossen).
## ------------------------------------------------------------
## PERFORMANCE: max 2 SEK-Wagen + 4 Officer, nur ab 4★. Officer
## kommen aus dem NpcPool (release → Manager-Besitz). Leichen werden
## nach 20 s entfernt (vor Gore-Respawn bei 40 s). Keine Lichter.
## ============================================================

const CORPSE_KEEP := 20.0         # s Leichen liegen lassen (< Gore-TTL 40)
const SPAWN_MIN := 28.0
const SPAWN_MAX := 44.0
const VAN_COLOR := Color(0.09, 0.16, 0.1)   # SEK-Dunkelgrün

var _vans: Array[SandboxVehicle] = []
var _officers: Array[NpcAI] = []
## Phase 26: Tränengas — Wolken auf Spieler in Deckung (GTA NOOSE).
var _clouds: Array[SandboxGasCloud] = []
var _gas_cooldown: float = 0.0
var _player: PlayerController = null
var _tick: float = 0.0
var _rng := RandomNumberGenerator.new()
var _canvas: CanvasLayer = null
var _label: Label = null


func _ready() -> void:
	add_to_group("noose_manager")
	_rng.seed = 252525
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	Game.wanted_changed.connect(_on_wanted_changed)
	_build_hud()


func _build_hud() -> void:
	_canvas = CanvasLayer.new()
	_canvas.layer = 12
	add_child(_canvas)
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 15)
	_label.position = Vector2(20, 540)
	_label.modulate = Color(0.55, 0.9, 0.6)
	_label.visible = false
	_canvas.add_child(_label)


func _on_wanted_changed(level: int) -> void:
	if level < NooseLib.START_LEVEL:
		_retreat_all()


func _process(delta: float) -> void:
	_tick += delta
	if _tick < 0.5:
		return
	_tick = 0.0
	# Aufgeräumte Listen (zerstörte Wagen / entfernte Officer).
	for i in range(_vans.size() - 1, -1, -1):
		if not is_instance_valid(_vans[i]):
			_vans.remove_at(i)
	for i in range(_officers.size() - 1, -1, -1):
		var o := _officers[i]
		if not is_instance_valid(o):
			_officers.remove_at(i)
		elif o.is_dead() and o.corpse_age >= CORPSE_KEEP:
			# Vor Gore-Respawn (40 s) entfernen — kein Zombie-SEK.
			Gore.unregister_corpse(o)
			o.queue_free()
			_officers.remove_at(i)
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as PlayerController
	if _player == null:
		return
	var level := Game.wanted_level
	var want_vans := NooseLib.van_count(level)
	var enclosed := Game.transit_riding or _player.is_underwater()
	if enclosed:
		want_vans = 0
		_retreat_all()
	if want_vans == 0:
		_label.visible = false
		return
	# Wagen auffüllen (je Wagen ein Team).
	while _vans.size() < want_vans:
		_spawn_van()
	# Officer auffüllen (2 je Wagen, Ersatz für Gefallene).
	var want_off := NooseLib.officer_count(level)
	var alive := 0
	for o in _officers:
		if is_instance_valid(o) and not o.is_dead():
			alive += 1
	var guard := 0
	while alive < want_off and guard < 4:
		guard += 1
		_spawn_officer()
		alive += 1
	_label.visible = true
	_label.text = "SEK im Anmarsch (%d Team(s)) — Panzerung + Carbine, halte Abstand!" % _vans.size()
	_maybe_throw_gas()


## Phase 26: Tränengas auf Spieler in Deckung (GTA NOOSE TRU [4][5]).
## Officer ≤20 m + Deckung + Cooldown 8 s → Wolke an Spielerposition.
func _maybe_throw_gas() -> void:
	_gas_cooldown = maxf(0.0, _gas_cooldown - 0.5)
	for i in range(_clouds.size() - 1, -1, -1):
		if not is_instance_valid(_clouds[i]):
			_clouds.remove_at(i)
	if _player == null or not _player.is_in_cover():
		return
	var best := 1e9
	for o in _officers:
		if is_instance_valid(o) and not o.is_dead():
			best = minf(best, o.global_position.distance_to(_player.global_position))
	if TearGasLib.should_throw(best, true, _gas_cooldown):
		throw_gas(_player.global_position)


## Wolke werfen (auch Test-Helfer). Max 2 — älteste fliegt raus.
func throw_gas(at: Vector3) -> void:
	if _clouds.size() >= TearGasLib.MAX_CLOUDS:
		var old: SandboxGasCloud = _clouds.pop_front()
		if is_instance_valid(old):
			old.queue_free()
	var cloud := SandboxGasCloud.new()
	var host := get_tree().current_scene
	if host == null:
		host = get_parent()
	host.add_child(cloud)
	cloud.global_position = at
	_clouds.append(cloud)
	_gas_cooldown = TearGasLib.THROW_COOLDOWN


func get_cloud_count() -> int:
	var n := 0
	for c in _clouds:
		if is_instance_valid(c):
			n += 1
	return n


func _spawn_van() -> void:
	var v := SandboxVehicle.new()
	v.vehicle_id = ""
	v.name = "SekWagen"
	var host := get_tree().current_scene
	if host == null:
		host = get_parent()
	host.add_child(v)
	var ang := _rng.randf() * TAU
	var rad := _rng.randf_range(SPAWN_MIN, SPAWN_MAX)
	var pos := _player.global_position + Vector3(cos(ang) * rad, 0.8, sin(ang) * rad)
	v.global_position = pos
	var to_p := _player.global_position - pos
	v.rotation.y = atan2(to_p.x, to_p.z)
	v.set_paint(VAN_COLOR)
	v.setup_police(_player)
	_vans.append(v)


func _spawn_officer() -> void:
	var base := _player.global_position
	if not _vans.is_empty() and is_instance_valid(_vans[0]):
		base = _vans[0].global_position
	var ang := _rng.randf() * TAU
	var pos := base + Vector3(cos(ang) * 3.0, 1.0, sin(ang) * 3.0)
	var npc: NpcAI = null
	var pool := get_tree().get_first_node_in_group("npc_pool")
	if pool != null and pool.has_method("spawn_npc"):
		npc = pool.call("spawn_npc", pos, false)
		pool.call("release", npc)
	else:
		npc = NpcAI.new()
		var host := get_tree().current_scene
		if host == null:
			host = get_parent()
		host.add_child(npc)
		npc.global_position = pos
	npc.mark_noose()
	_officers.append(npc)


func _retreat_all() -> void:
	for c in _clouds:
		if is_instance_valid(c):
			c.queue_free()
	_clouds.clear()
	_gas_cooldown = 0.0
	for v in _vans:
		if is_instance_valid(v):
			v.queue_free()
	_vans.clear()
	for o in _officers:
		if is_instance_valid(o):
			if o.is_dead():
				Gore.unregister_corpse(o)
			o.queue_free()
	_officers.clear()
	_label.visible = false


# ------------------------------------------------------------
# Test-/Status-Getter
# ------------------------------------------------------------

func get_van_count() -> int:
	var n := 0
	for v in _vans:
		if is_instance_valid(v):
			n += 1
	return n


func get_officer_count() -> int:
	var n := 0
	for o in _officers:
		if is_instance_valid(o) and not o.is_dead():
			n += 1
	return n


func get_vans() -> Array[SandboxVehicle]:
	return _vans


func get_officers() -> Array[NpcAI]:
	return _officers


## Test-Helfer: sofort deployen (ohne 0,5-s-Tick).
func force_deploy() -> void:
	_tick = 0.5
	_process(0.5)


## Test-Helfer: alles entfernen.
func force_clear() -> void:
	_retreat_all()
