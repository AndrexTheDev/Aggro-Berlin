class_name POIManager
extends Node3D
## ============================================================
## POIManager — Streaming + Leben für begehbare Berliner Orte (P9)
## ------------------------------------------------------------
## Muster adaptiert von PedAI-System (MIT): distanz-basiertes,
## gepooltes Spawning; von building-generator (MIT): 1 Material
## pro Mesh-Gruppe. Alles eigener, getesteter GDScript-Code.
## ------------------------------------------------------------
## LOD-STUFEN (Distanz Spieler -> POI):
##  * <= 260 m : begehbare Hülle + Schild (Kollision aktiv)
##  * <= 600 m : Typfarben-Silhouette (1 Draw Call, keine Kollision)
##  * <= 34 m  : Innenraum + Leben (Keeper/Kunden/Polizei) + Zug
## ------------------------------------------------------------
## PERFORMANCE:
##  * Tick 4 Hz, Distanz-Checks für 16 feste POIs (billig).
##  * Nur EIN Innenraum gleichzeitig aktiv (der nächste); Hysterese
##    34/42 m verhindert Flattern an der Grenze.
##  * Life-NPCs eigener Pool (max 6), fern = DISABLED statt free.
##  * Zug = reine Transform-Animation (kein Physik-Body).
## ============================================================

const SHELL_DIST := 260.0
const SHELL_EXIT := 300.0
const SIL_DIST := 600.0
const LIFE_DIST := 34.0
const LIFE_EXIT := 42.0
const MAX_LIFE_NPCS := 6
const TICK_INTERVAL := 0.25
const TRAIN_CYCLE := 26.0

var _entries: Dictionary = {}     # id -> {shell, sil}
var _interior: Node3D = null
var _interior_id: String = ""
var _life: Array[NpcAI] = []
var _free: Array[NpcAI] = []
var _player: Node3D = null
var _timer: float = 0.0
var _train_time: float = 0.0
var _service: POIService = null


func _ready() -> void:
	add_to_group("poi_manager")
	_service = POIService.new()
	_service.name = "POIService"
	add_child(_service)
	_player = get_tree().get_first_node_in_group("player") as Node3D
	_update()


func _process(delta: float) -> void:
	_timer += delta
	if _timer >= TICK_INTERVAL:
		_timer = 0.0
		if _player == null or not is_instance_valid(_player):
			_player = get_tree().get_first_node_in_group("player") as Node3D
		if _player != null:
			_update()
	# Zug-Animation nur wenn ein Bahnhof-Innenraum aktiv ist (billig).
	if _interior != null and is_instance_valid(_interior):
		var train := _interior.get_node_or_null("Train") as Node3D
		if train != null:
			_train_time += delta
			_animate_train(train)


## Kern-Streaming: Hülle/Silhouette pro POI + nächster Innenraum mit Leben.
func _update() -> void:
	var ppos := _player.global_position
	var nearest_id := ""
	var nearest_d := 1e9
	for p in BerlinPOI.CATALOG:
		var id := str(p["id"])
		var d := ppos.distance_to(p["pos"])
		var entry: Dictionary = _entries.get(id, {})
		if d <= SHELL_DIST or (entry.get("shell") != null and d <= SHELL_EXIT):
			_ensure_shell(id, p, entry)
		elif d <= SIL_DIST:
			_ensure_silhouette(id, p, entry)
		else:
			_drop_entry(id, entry)
		_entries[id] = entry
		if d < nearest_d:
			nearest_d = d
			nearest_id = id
	# Innenraum-Hysterese: aktuellen behalten solange < LIFE_EXIT.
	var keep_current := false
	if _interior_id != "":
		var cur := BerlinPOI.by_id(_interior_id)
		if not cur.is_empty() and ppos.distance_to(cur["pos"]) <= LIFE_EXIT:
			keep_current = true
	if keep_current:
		return
	if nearest_d <= LIFE_DIST and nearest_id != _interior_id:
		_activate_interior(BerlinPOI.by_id(nearest_id))
	elif nearest_d > LIFE_EXIT and _interior_id != "":
		_deactivate_interior()


func _ensure_shell(id: String, p: Dictionary, entry: Dictionary) -> void:
	if entry.get("shell") != null:
		return
	if entry.get("sil") != null:
		(entry["sil"] as Node).queue_free()
		entry["sil"] = null
	var shell := POIBuilder.build_shell(p)
	shell.position = p["pos"]
	add_child(shell)
	entry["shell"] = shell


func _ensure_silhouette(id: String, p: Dictionary, entry: Dictionary) -> void:
	if entry.get("sil") != null:
		return
	if entry.get("shell") != null:
		(entry["shell"] as Node).queue_free()
		entry["shell"] = null
	var mi := MeshInstance3D.new()
	mi.mesh = POIBuilder.build_silhouette(p)
	mi.material_override = MatLib.get_mat(BerlinPOI.sign_mat(int(p["type"])))
	mi.position = p["pos"]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	entry["sil"] = mi


func _drop_entry(_id: String, entry: Dictionary) -> void:
	if entry.get("shell") != null:
		(entry["shell"] as Node).queue_free()
		entry["shell"] = null
	if entry.get("sil") != null:
		(entry["sil"] as Node).queue_free()
		entry["sil"] = null


# ------------------------------------------------------------
# Innenraum + Leben (Keeper, Kunden, Polizei, Reisende)
# ------------------------------------------------------------

func _activate_interior(p: Dictionary) -> void:
	_deactivate_interior()
	_interior = POIBuilder.build_interior(p)
	_interior.position = p["pos"]
	add_child(_interior)
	_interior_id = str(p["id"])
	_train_time = 0.0
	_spawn_life(p)
	_spawn_loot(p)


func _deactivate_interior() -> void:
	for npc in _life:
		if is_instance_valid(npc):
			if npc.is_dead():
				npc.respawn()
			npc.process_mode = Node.PROCESS_MODE_DISABLED
			npc.visible = false
			npc.collision_layer = 0
			npc.collision_mask = 0
			_free.append(npc)
	_life.clear()
	if _interior != null and is_instance_valid(_interior):
		_interior.queue_free()
	_interior = null
	_interior_id = ""


## Phase 73: Loot-Container an die Loot-Spots des Innenraums setzen
## (Zustand pro Container-ID im LootSystem, überlebt den Innenraum-Abbau).
func _spawn_loot(p: Dictionary) -> void:
	var sys := get_tree().get_first_node_in_group("loot_system")
	if sys == null or _interior == null or not sys.has_method("populate"):
		return
	var spots: Array = _interior.get_meta("loot_spots", [])
	if spots.is_empty():
		return
	var type := int(p["type"])
	# Phase 74: im eigenen Versteck steht keine Beute (nur der Stash).
	if PropertyLib.is_hideout(str(p["id"])) and _owned(str(p["id"])):
		return
	sys.call("populate", spots, _interior, str(p["id"]), LootLib.loc_for_type(type), LootLib.tier_for_type(type))


## Phase 74: Gehört die Immobilie dem Spieler?
func _owned(id: String) -> bool:
	var ps := get_tree().get_first_node_in_group("property_system")
	return ps != null and ps.has_method("is_owned") and bool(ps.call("is_owned", id))


## Leben: 1 Keeper am Tresen + Kunden/Polizei/Reisende an den Spots.
func _spawn_life(p: Dictionary) -> void:
	var keeper: Vector3 = _interior.get_meta("keeper_spot", Vector3.ZERO)
	var spots: Array = _interior.get_meta("life_spots", [])
	var police: bool = _interior.get_meta("police_life", false)
	var base: Vector3 = p["pos"]
	# Phase 74: Verstecke haben kein Personal und keine Kundschaft.
	if PropertyLib.is_hideout(str(p["id"])):
		return
	_spawn_one(base + keeper + Vector3(0, 0.1, 0.6), police, 0.35)   # Keeper bleibt am Tresen.
	for s in spots:
		if _life.size() >= MAX_LIFE_NPCS:
			break
		_spawn_one(base + (s as Vector3) + Vector3(0, 0.1, 0), police, 2.5)


func _spawn_one(pos: Vector3, police: bool, wander: float) -> void:
	var npc: NpcAI = null
	for i in range(_free.size() - 1, -1, -1):
		if _free[i].is_police == police:
			npc = _free[i]
			_free.remove_at(i)
			break
	if npc == null:
		npc = NpcAI.new()
		npc.is_police = police
		add_child(npc)
	npc.process_mode = Node.PROCESS_MODE_INHERIT
	npc.visible = true
	npc.respawn()
	npc.global_position = pos
	npc._spawn_pos = pos
	npc._wander_center = pos
	npc.wander_radius = wander
	npc.state = NpcAI.State.ALLTAG
	_life.append(npc)


# ------------------------------------------------------------
# Zug-Animation: einfahren -> halten -> ausfahren -> Pause
# ------------------------------------------------------------

func _animate_train(train: Node3D) -> void:
	var t := fmod(_train_time, TRAIN_CYCLE)
	var z := train.position.z
	if t < 5.0:
		train.visible = true
		train.position.x = lerpf(80.0, 0.0, t / 5.0)
	elif t < 15.0:
		train.position.x = 0.0
	elif t < 20.0:
		train.position.x = lerpf(0.0, -80.0, (t - 15.0) / 5.0)
	else:
		train.visible = false
		train.position.x = 80.0
	train.position.z = z


# ------------------------------------------------------------
# Test-/Status-Getter
# ------------------------------------------------------------

## Phase 10: Life-NPC an die Gang übergeben (aus dem POI-Pool lösen).
func release_life(npc: NpcAI) -> void:
	var i := _life.find(npc)
	if i >= 0:
		_life.remove_at(i)


func get_shell_count() -> int:
	var n := 0
	for id in _entries:
		if _entries[id].get("shell") != null:
			n += 1
	return n


func get_silhouette_count() -> int:
	var n := 0
	for id in _entries:
		if _entries[id].get("sil") != null:
			n += 1
	return n


func get_interior_id() -> String:
	return _interior_id


func get_life_count() -> int:
	return _life.size()


func get_train_phase() -> float:
	return fmod(_train_time, TRAIN_CYCLE)


func force_update() -> void:
	_update()
