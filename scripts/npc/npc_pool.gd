class_name NpcPool
extends Node3D
## ============================================================
## NpcPool — Gepoolte NPC-Verwaltung um den Spieler (Phase 5).
## ------------------------------------------------------------
## PERFORMANCE:
##  * Hartes Budget: max 8 Zivilisten + max 5 Polizei (abhängig vom
##    Wanted-Level).Nodes werden wiederverwendet (Free-List), kein
##    queue_free im Betrieb -> keine GC-Spikes.
##  * Despawn > 140 m: Node deaktivieren (process_mode DISABLED,
##    collision_layer 0) statt löschen; Reuse reaktiviert sie.
##  * Verwaltung nur 1 Hz, Distanz-Checks einfach.
##  * Polizei-Aggro über Game.wanted_level (kein permanenter Scan).
## ============================================================

const MAX_CIV := 16
const MAX_POL := 5
## Phase 71: Fraktions-NPCs ersetzen Zivilisten (aus den 16 Zivil-Slots).
const MAX_FACTION := 4
const SPAWN_MIN := 25.0
const SPAWN_MAX := 55.0
const DESPAWN := 140.0
## Versuche, eine gültige Spawn-Position zu ziehen (keine Startbahn/Helipad,
## kein Gebäude-Innenraum, kein Spawn ohne Boden), bevor der Spawn
## übersprungen wird. 24 statt 8: mit Gebäude-/Bodenausschluss steigt die
## Ablehnungsrate im dichten Altbau — phase5 (16 Zivilisten) braucht Reserve.
const MAX_SPAWN_TRIES := 24
## Seed für reproduzierbare NPC-Belegung (Tests/Audit); Export überschreibbar.
@export var world_seed: int = 20261206

var _active: Array[NpcAI] = []
var _free: Array[NpcAI] = []
var _player: Node3D = null
var _timer: float = 0.0
var _rng := RandomNumberGenerator.new()
## Chunk-Daten-Cache für die Gebäude-Prüfung (pro Koordinate einmal erzeugt;
## cap 64 Einträge). Rein datenseitig — unabhängig vom Node-Baum/LoD.
var _chunk_cache: Dictionary = {}
## Streaming-Welt (nur im Spiel vorhanden — Tests/Innenräume ohne
## WorldStreamer bekommen die Spawn-Filter NICHT, sonst schlagen
## Szenen ohne layer-1-Terrain fehl (phase5: 0 Zivilisten).
var _streamer: Node = null


func _ready() -> void:
	_rng.seed = world_seed
	_player = get_tree().get_first_node_in_group("player") as Node3D
	add_to_group("npc_pool")


func _process(delta: float) -> void:
	_timer += delta
	if _timer < 1.0:
		return
	_timer = 0.0
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	if _player == null:
		return
	_manage()


func _manage() -> void:
	var ppos := _player.global_position
	# Ferne NPCs despawnen (zurück in die Free-List).
	for i in range(_active.size() - 1, -1, -1):
		var npc := _active[i]
		if not is_instance_valid(npc) or npc.global_position.distance_to(ppos) > DESPAWN:
			if is_instance_valid(npc):
				_despawn(npc)
			_active.remove_at(i)
	var civ := 0
	var pol := 0
	var fac := 0
	for npc in _active:
		if npc.is_police:
			pol += 1
		else:
			civ += 1
			if npc.faction != "":
				fac += 1
	# Phase 31: Tagesplan — nachts weniger Passanten, Rush-Hour voll.
	var target_civ := LifeLib.civ_target(int(round(MAX_CIV * Game.gfx_npc_density())), _current_hour())   # Phase 78
	while civ < target_civ:
		var fid := _roll_faction(ppos, fac)
		_spawn(false, ppos, fid)
		civ += 1
		if fid != "":
			fac += 1
	if civ > target_civ:
		for i in range(_active.size() - 1, -1, -1):
			if civ <= target_civ:
				break
			var nc := _active[i]
			if not nc.is_police:
				_despawn(nc)
				_active.remove_at(i)
				civ -= 1
	var target_pol := clampi(Game.wanted_level - 1, 0, MAX_POL)
	# Phase 74: ohne Sichtlinie spawnen Cops um die letzte bekannte Position.
	var pol_pos := ppos
	if Game.heat_lkp_valid and not Game.heat_seen:
		pol_pos = Game.heat_lkp
	while pol < target_pol:
		_spawn(true, pol_pos)
		pol += 1
	if pol > target_pol:
		for i in range(_active.size() - 1, -1, -1):
			if pol <= target_pol:
				break
			var npc2 := _active[i]
			if npc2.is_police:
				_despawn(npc2)
				_active.remove_at(i)
				pol -= 1


## Spawn-Kandidat auflösen: Raycast senkrecht nach unten liefert die
## Trefferhöhe — das Gelände hat Relief (Phase 20), ein festes y = 0.1
## spawnt sonst im Hand/Hügel (Jolt schiebt heraus oder der NPC fällt
## durch: Validator fand genau das, y = -1.13). Innenräume/Tests (keine
## Streaming-Welt) behalten y = candidate.y.
## Rückgabe: {pos: Vector3} bei Erfolg, {} bei Verwerfung.
func _resolve_ground(candidate: Vector3) -> Dictionary:
	if not is_instance_valid(_streamer):
		_streamer = get_tree().root.get_node_or_null("World/WorldStreamer")
	if _streamer == null:
		return {"pos": Vector3(candidate.x, candidate.y, candidate.z)}
	var space := get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(
		Vector3(candidate.x, 80.0, candidate.z), Vector3(candidate.x, -20.0, candidate.z), 1)
	var hit := space.intersect_ray(ray)
	if hit.is_empty():
		return {}   # kein Boden (Wasser/Aussparung) — verwerfen
	# Auf einem Landmark (Statue o.ä.) spawnen wäre absurd — verwerfen.
	var hit_col = hit.get("collider")
	if hit_col is Node and String((hit_col as Node).get_path()).contains("Landmark"):
		return {}
	# Gebäude-Ausschluss (deterministisch aus ChunkGenerator-Daten):
	# Kapsel wäre sonst im Mesh belegt und Jolt würde den NPC
	# herausschieben (sichtbares Pop-in).
	if _inside_building(candidate):
		return {}
	var ground_y := (hit["position"] as Vector3).y
	# Kapsel-Überlappungscheck am Ziel: sonst spawnen NPCs im Landmark/Prop
	# (Validator: 4 Kontaktpunkte mit Landmark bei (37.2, -1.13, -20.2)).
	var caps := CapsuleShape3D.new()
	caps.radius = 0.35
	caps.height = 1.8
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = caps
	query.transform = Transform3D(Basis(), Vector3(candidate.x, ground_y + 1.0, candidate.z))
	query.collision_mask = 1 | 2 | 4 | 16
	if not space.intersect_shape(query, 4).is_empty():
		return {}
	return {"pos": Vector3(candidate.x, ground_y + 0.1, candidate.z)}


func _inside_building(candidate: Vector3) -> bool:
	var coord := Vector2i(int(floor(candidate.x / WorldChunk.CHUNK_SIZE)),
		int(floor(candidate.z / WorldChunk.CHUNK_SIZE)))
	var data: WorldChunk = _chunk_cache.get(coord) as WorldChunk
	if data == null:
		data = ChunkGenerator.generate(coord)
		if _chunk_cache.size() > 64:
			_chunk_cache.clear()
		_chunk_cache[coord] = data
	const M := 0.9   # NPC-Kapsel-Radius + Sicherheitsmargin
	for i in data.building_count():
		var b := i * 8
		var px: float = data.buildings[b]
		var pz: float = data.buildings[b + 1]
		var w: float = data.buildings[b + 2]
		var d: float = data.buildings[b + 4]
		var rot: float = data.buildings[b + 5]
		var cr := absf(cos(rot))
		var sr := absf(sin(rot))
		var ex := cr * w * 0.5 + sr * d * 0.5 + M
		var ez := sr * w * 0.5 + cr * d * 0.5 + M
		if absf(candidate.x - px) < ex and absf(candidate.z - pz) < ez:
			return true
	return false

## Phase 71: Fraktions-Spawn — im Bezirk des Spielers mit Wahrscheinlichkeit
## der Präsenz (≥ 0,2), hart gedeckelt auf MAX_FACTION.
func _roll_faction(ppos: Vector3, active: int) -> String:
	if active >= MAX_FACTION:
		return ""
	var fs := get_tree().get_first_node_in_group("faction_system") as FactionSystem
	if fs == null:
		return ""   # Standalone-Pool (Tests ohne Spieler): keine Fraktions-NPCs
	var district := BerlinMap.district_name(ppos)
	for id in FactionLib.IDS:
		var p := fs.live_presence(district, id)
		if p >= FactionLib.PRESENCE_MIN and _rng.randf() < p:
			return id
	return ""


func _spawn(police: bool, ppos: Vector3, faction: String = "") -> void:
	# Erst die Position auswürfeln: Nicht auf Startbahn/Helipad spawnen
	# (Flugbetrieb) — sonst ggf. gar nicht spawnen (Target-Loop bricht ab).
	var pos := Vector3.ZERO
	var found := false
	for attempt in range(MAX_SPAWN_TRIES):
		var ang := _rng.randf() * TAU
		var rad := _rng.randf_range(SPAWN_MIN, SPAWN_MAX)
		var candidate := ppos + Vector3(cos(ang) * rad, 0.1, sin(ang) * rad)
		if Airfield.blocks_runway(Vector2(candidate.x, candidate.z), 5.0):
			continue
		var resolved := _resolve_ground(candidate)
		if not resolved.has("pos"):
			continue
		pos = resolved["pos"]
		found = true
		break
	if not found:
		return
	var npc := _get_free(police)
	npc.process_mode = Node.PROCESS_MODE_INHERIT
	npc.visible = true
	npc.respawn()
	npc.global_position = pos
	npc._spawn_pos = pos
	npc.state = NpcAI.State.ALLTAG
	npc.set_faction(faction if not police else "", BerlinMap.district_name(pos))
	npc.set_meta("validation_category", "pedestrian")
	_active.append(npc)


func _despawn(npc: NpcAI) -> void:
	if npc.is_dead():
		npc.respawn()   # Ragdoll freigeben, bevor die Node in den Pool geht.
	npc.process_mode = Node.PROCESS_MODE_DISABLED
	npc.visible = false
	npc.collision_layer = 0
	npc.collision_mask = 0
	_free.append(npc)


func _get_free(police: bool) -> NpcAI:
	for i in range(_free.size() - 1, -1, -1):
		var npc := _free[i]
		if npc.is_police == police:
			_free.remove_at(i)
			return npc
	var npc := NpcAI.new()
	npc.is_police = police
	add_child(npc)
	return npc


## Phase 31: Spielstunde für den Tagesplan (Default 8 Uhr = Rush, wenn
## keine DayNight im Baum ist — hält Tests deterministisch bei voller Dichte).
func _current_hour() -> float:
	var dn := get_tree().get_first_node_in_group("day_night")
	if dn != null and dn.has_method("get_hour"):
		return float(dn.call("get_hour"))
	return 8.0


## Öffentlicher Spawn für Tests/gezielte Platzierung.
func spawn_npc(pos: Vector3, police: bool = false, faction: String = "") -> NpcAI:
	var npc := _get_free(police)
	npc.process_mode = Node.PROCESS_MODE_INHERIT
	npc.visible = true
	npc.respawn()
	npc.global_position = pos
	npc._spawn_pos = pos
	npc.state = NpcAI.State.ALLTAG
	npc.set_faction(faction if not police else "", BerlinMap.district_name(pos))
	_active.append(npc)
	return npc


## Phase 10: NPC an die Gang übergeben (aus der Pool-Verwaltung lösen,
## ohne Despawn — die GangSystem übernimmt Besitz + Folgen).
func release(npc: NpcAI) -> void:
	var i := _active.find(npc)
	if i >= 0:
		_active.remove_at(i)


func get_active_count() -> int:
	return _active.size()


func get_police_count() -> int:
	var n := 0
	for npc in _active:
		if npc.is_police:
			n += 1
	return n


## Phase 71: aktive Fraktions-NPCs (für Tests/Diagnose).
func get_faction_count() -> int:
	var n := 0
	for npc in _active:
		if npc.faction != "":
			n += 1
	return n


func force_manage() -> void:
	_manage()


## Phase 76: Boden-Auflösung für fremde Systeme (Kiez-Konflikt-Spot).
## Rückgabe {pos: Vector3} oder {} (Wasser, Gebäude, Landmark).
func ground_at(candidate: Vector3) -> Dictionary:
	return _resolve_ground(candidate)


## Phase 76: NPC zurück in den Pool geben (nach Kiez-Konflikt).
func recycle(npc: NpcAI) -> void:
	if npc == null or not is_instance_valid(npc):
		return
	_despawn(npc)
