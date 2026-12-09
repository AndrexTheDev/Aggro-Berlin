class_name KiezConflictSystem
extends Node3D
## ============================================================
## KiezConflictSystem — wöchentlicher Kiez-Konflikt (Phase 76)
## ------------------------------------------------------------
## Zwei Fraktionen prügeln sich in einem Bezirk (2 + 2 NPCs aus dem
## Pool). Der Spieler kann eine Seite unterstützen (KiezFon ▸ Kiez
## oder vor Ort: wer eine Seite schlägt, steht auf der anderen).
## Ende: eine Seite liegt am Boden oder die Frist läuft ab.
## PERFORMANCE: 1-Hz-Tick, 4 NPCs, ein Marker, ein Label — der Kampf
## selbst läuft in der NpcAI (State KAMPF), kein zusätzlicher Scan.
## ============================================================

var district: String = ""
var side_a: String = ""
var side_b: String = ""
var supported: String = ""
var pos: Vector3 = Vector3.ZERO
var ends_day: int = -1
var resolved_count: int = 0
var last_winner: String = ""

var _next_day: int = 2
var _members_a: Array[NpcAI] = []
var _members_b: Array[NpcAI] = []
var _marker: MeshInstance3D = null
var _label: Label = null
var _canvas: CanvasLayer = null
var _timer: float = 0.0
var _ticks: int = 0
var _rng := RandomNumberGenerator.new()
var _player: Node3D = null


func _ready() -> void:
	add_to_group("kiez_conflict")
	_rng.seed = 767676
	_next_day = _today() + 2   # erstes Ereignis nach kurzer Anlaufzeit
	_build_hud()


func _build_hud() -> void:
	_canvas = CanvasLayer.new()
	_canvas.layer = 12
	add_child(_canvas)
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 14)
	_label.position = Vector2(20, 142)
	_label.visible = false
	_canvas.add_child(_label)


func _process(delta: float) -> void:
	_timer += delta
	if _timer < 1.0:
		return
	_timer = 0.0
	_ticks += 1
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	if not is_active():
		if _today() >= _next_day and Game.wanted_level == 0:
			_start_auto()
		return
	_tick_conflict()


func _today() -> int:
	var dn := get_tree().get_first_node_in_group("day_night")
	if dn != null and dn.has_method("get_day"):
		return int(dn.call("get_day"))
	return 0


func is_active() -> bool:
	return district != ""


# ------------------------------------------------------------
# Start
# ------------------------------------------------------------

func _start_auto() -> void:
	var fs := get_tree().get_first_node_in_group("faction_system") as FactionSystem
	var pool := get_tree().get_first_node_in_group("npc_pool") as NpcPool
	if fs == null or pool == null:
		_next_day = _today() + 1
		return
	var here := BerlinMap.district_name(_player.global_position) if _player != null else ""
	var pick := KiezConflictLib.pick(fs.control, _rng, here)
	if pick.is_empty():
		_next_day = _today() + 1
		return
	var spot := KiezConflictLib.spot_in(str(pick["district"]), _rng)
	var resolved := pool.ground_at(spot)
	if not resolved.has("pos"):
		_next_day = _today() + 1
		return
	start(str(pick["district"]), str(pick["a"]), str(pick["b"]), resolved["pos"])


## Konflikt starten (auch von Tests benutzt).
func start(p_district: String, a: String, b: String, p_pos: Vector3) -> bool:
	var pool := get_tree().get_first_node_in_group("npc_pool") as NpcPool
	if pool == null or a == b or not FactionLib.IDS.has(a) or not FactionLib.IDS.has(b):
		return false
	district = p_district
	side_a = a
	side_b = b
	supported = ""
	pos = p_pos
	ends_day = _today() + KiezConflictLib.DURATION_DAYS
	_members_a = _spawn_side(pool, a, Vector3(-3.0, 0, 0))
	_members_b = _spawn_side(pool, b, Vector3(3.0, 0, 0))
	_build_marker()
	_update_label()
	Game.show_hint("%s — unterstütze eine Seite (KiezFon ▸ Kiez) oder prügel dich ein." %
		KiezConflictLib.title(district, a, b), 6.0)
	Game.tutorial_hint("conflict")
	return true


func _spawn_side(pool: NpcPool, id: String, offset: Vector3) -> Array[NpcAI]:
	var out: Array[NpcAI] = []
	for i in KiezConflictLib.MEMBERS:
		var npc := pool.spawn_npc(pos + offset + Vector3(0.0, 0.5, float(i) * 1.4), false, id)
		pool.release(npc)   # der Pool verwaltet sie nicht (kein Fern-Despawn)
		npc.brawl_damage = KiezConflictLib.BRAWL_DAMAGE
		npc.set_meta("conflict", id)
		out.append(npc)
	return out


func _build_marker() -> void:
	if _marker != null and is_instance_valid(_marker):
		_marker.queue_free()
	_marker = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.6
	cm.bottom_radius = 1.6
	cm.height = 0.2
	cm.radial_segments = 16
	_marker.mesh = cm
	var m := StandardMaterial3D.new()
	m.albedo_color = MapMarkers.COL_CONFLICT
	m.emission_enabled = true
	m.emission = MapMarkers.COL_CONFLICT
	m.emission_energy_multiplier = 1.5
	_marker.material_override = m
	_marker.position = pos + Vector3(0, 0.15, 0)
	add_child(_marker)


# ------------------------------------------------------------
# Verlauf (1 Hz)
# ------------------------------------------------------------

func _alive(list: Array[NpcAI]) -> Array[NpcAI]:
	var out: Array[NpcAI] = []
	for npc in list:
		if npc != null and is_instance_valid(npc) and not npc.is_dead():
			out.append(npc)
	return out


func _tick_conflict() -> void:
	var a := _alive(_members_a)
	var b := _alive(_members_b)
	if a.is_empty() or b.is_empty():
		_resolve(side_b if a.is_empty() else side_a)
		return
	if _today() > ends_day:
		# Frist abgelaufen: die stärkere Seite setzt sich durch.
		var sa := KiezConflictLib.strength(_healths(a))
		var sb := KiezConflictLib.strength(_healths(b))
		var fs := get_tree().get_first_node_in_group("faction_system") as FactionSystem
		if absf(sa - sb) < 1.0 and fs != null:
			_resolve(side_a if fs.live_presence(district, side_a) >= fs.live_presence(district, side_b) else side_b)
		else:
			_resolve(side_a if sa >= sb else side_b)
		return
	var near := _player != null and is_instance_valid(_player) \
		and _player.global_position.distance_to(pos) <= KiezConflictLib.ACTIVE_RADIUS
	for npc in a + b:
		if near:
			_assign(npc, b if a.has(npc) else a)
		else:
			npc.stop_brawl()   # in der Ferne wird nicht simuliert
	_update_label()


func _healths(list: Array[NpcAI]) -> Array:
	var out: Array = []
	for npc in list:
		out.append(npc.health)
	return out


func _assign(npc: NpcAI, foes: Array[NpcAI]) -> void:
	var best: NpcAI = null
	var best_d := 1e9
	for f in foes:
		var d := f.global_position.distance_to(npc.global_position)
		if d < best_d:
			best_d = d
			best = f
	if best == null:
		npc.stop_brawl()
		return
	npc.brawl_damage = KiezConflictLib.BRAWL_DAMAGE * \
		(KiezConflictLib.SUPPORT_BUFF if supported == npc.faction else 1.0)
	npc.start_brawl(best)


## Vom Spieler unterstützen (KiezFon). Geht nur, solange nichts entschieden ist.
func support(side: String) -> bool:
	if not is_active() or supported != "" or (side != side_a and side != side_b):
		return false
	supported = side
	_on_support()
	return true


## Hook der NpcAI: Der Spieler hat einen Fraktions-NPC getroffen.
## true = der Treffer gehört zum Konflikt (kein Ruf-Malus, denn der
## Konflikt entscheidet über den Ruf). Beim ersten Treffer wird die
## Gegenseite automatisch zur unterstützten Seite.
func player_hit(npc: Node) -> bool:
	if not is_active() or npc == null or not npc.has_meta("conflict"):
		return false
	var side := str(npc.get_meta("conflict", ""))
	if side == "" or (side != side_a and side != side_b):
		return false
	if supported == "":
		supported = side_b if side == side_a else side_a
		_on_support()
	return side != supported


func _on_support() -> void:
	Game.show_hint("Du stehst im Kiez-Konflikt auf der Seite von %s." % FactionLib.name_of(supported), 3.5)


func _resolve(winner: String) -> void:
	var res := KiezConflictLib.resolve(supported, winner, side_a, side_b)
	var fs := get_tree().get_first_node_in_group("faction_system") as FactionSystem
	if fs != null:
		var rep: Dictionary = res["rep"]
		var ctrl: Dictionary = res["control"]
		for id in rep.keys():
			var d := float(rep[id])
			# Nur der Sieger löst Spillover aus (sonst zählt der Verlierer doppelt).
			fs.change(str(id), d, "Kiez-Konflikt gewonnen" if d > 0.0 else "Kiez-Konflikt verloren", d > 0.0)
			fs.shift_control(district, str(id), float(ctrl[id]))
	var loser := side_b if winner == side_a else side_a
	var msg := "%s — %s setzt sich gegen %s durch." % [district, FactionLib.name_of(winner), FactionLib.name_of(loser)]
	if bool(res["helped"]):
		msg += " Deine Seite: +%d Ruf." % int(KiezConflictLib.REP_WIN_SUPPORTED)
	elif supported != "":
		msg += " Deine Seite hat verloren: %d Ruf." % int(KiezConflictLib.REP_LOSE_SUPPORTED)
	Game.show_hint(msg, 5.0)
	last_winner = winner
	resolved_count += 1
	_cleanup()


func _cleanup() -> void:
	var pool := get_tree().get_first_node_in_group("npc_pool") as NpcPool
	for npc in _members_a + _members_b:
		if npc != null and is_instance_valid(npc):
			npc.stop_brawl()
			npc.remove_meta("conflict")
			if pool != null:
				pool.recycle(npc)
			else:
				npc.queue_free()
	_members_a = []
	_members_b = []
	if _marker != null and is_instance_valid(_marker):
		_marker.queue_free()
	_marker = null
	district = ""
	side_a = ""
	side_b = ""
	supported = ""
	ends_day = -1
	_next_day = _today() + KiezConflictLib.INTERVAL_DAYS
	_update_label()


func _update_label() -> void:
	if _label == null:
		return
	if not is_active():
		_label.visible = false
		return
	var left := maxi(0, ends_day - _today())
	_label.visible = true
	_label.text = "■ %s — %d %s" % [KiezConflictLib.title(district, side_a, side_b),
		left, "Tag" if left == 1 else "Tage"]
	_label.add_theme_color_override("font_color", MapMarkers.COL_CONFLICT)


# ------------------------------------------------------------
# Status / Persistenz (Game-Block „phase76")
# ------------------------------------------------------------

func status_text() -> String:
	if not is_active():
		return ""
	var txt := KiezConflictLib.title(district, side_a, side_b)
	if supported != "":
		txt += " — du unterstützt %s" % FactionLib.name_of(supported)
	return txt


func get_pos() -> Vector3:
	return pos


## 1-Hz-Zähler (Perf-Audit: Phase 76).
func get_tick_count() -> int:
	return _ticks


func get_state() -> Dictionary:
	return {"active": is_active(), "district": district, "a": side_a, "b": side_b,
		"supported": supported, "ends_day": ends_day, "pos": pos,
		"resolved": resolved_count, "last_winner": last_winner, "next_day": _next_day}


func get_save_data() -> Dictionary:
	return {"next_day": _next_day, "resolved": resolved_count, "last": last_winner}


## Ein laufender Konflikt wird nicht wiederhergestellt (NPCs gehören dem Pool);
## er startet am nächsten Tag neu.
func load_save_data(d: Dictionary) -> void:
	if typeof(d) != TYPE_DICTIONARY:
		return
	resolved_count = int(d.get("resolved", 0))
	last_winner = str(d.get("last", ""))
	if is_active():
		_cleanup()
	_next_day = maxi(int(d.get("next_day", 0)), _today() + 1)
