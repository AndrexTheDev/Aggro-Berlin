class_name RandomEventSystem
extends Node3D
## ============================================================
## RandomEventSystem — Zufalls-Events in der offenen Welt (Phase 16)
## ------------------------------------------------------------
## GTA5 Random Events: blauer/roter Blip, Auslösung durch Annäherung,
## Einweg pro Spawn + Cooldown. Berlin: Überfall (Dieb stellen),
## Tramper (mitnehmen), Panne (reparieren). Belohnung über Game.
## Muster: AnidemDex/Godot-EventSystem (MIT, sequenzielle Events) —
## nur die Idee, eigener, getesteter Code.
## ------------------------------------------------------------
## PERFORMANCE: EIN Event zur Zeit (1 Marker + max 2 NPCs aus dem Pool),
## Spawn-Check 1 Hz, Trigger/Abort per Distanz (kein Dauer-Scan).
## ============================================================

enum State { IDLE, ACTIVE, TRIGGERED, RESOLVED }

var _state: State = State.IDLE
var _kind: int = -1
var _pos: Vector3 = Vector3.ZERO
var _marker: MeshInstance3D = null
var _npc_a: NpcAI = null      # Dieb / Tramper / Panne-Fahrer
var _npc_b: NpcAI = null      # Opfer (nur Überfall)
var _cooldown: float = 0.0
var _timer: float = 0.0
var _player: PlayerController = null
var _rng := RandomNumberGenerator.new()
var _resolved_count: int = 0
var _resolved_kinds: Dictionary = {}   # Einweg pro Typ (GTA5: kein Farmen)
var _blip_label: Label = null
var _canvas: CanvasLayer = null


func _ready() -> void:
	add_to_group("random_event_system")
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	_rng.seed = 424242
	_cooldown = 6.0   # erstes Event nach kurzer Anlaufzeit
	_build_hud()


func _build_hud() -> void:
	_canvas = CanvasLayer.new()
	_canvas.layer = 12
	add_child(_canvas)
	_blip_label = Label.new()
	_blip_label.add_theme_font_size_override("font_size", 14)
	_blip_label.position = Vector2(20, 120)
	_blip_label.visible = false
	_canvas.add_child(_blip_label)


func _process(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as PlayerController
	_cooldown = maxf(0.0, _cooldown - delta)
	_timer += delta
	if _timer < 1.0:
		return
	_timer = 0.0
	match _state:
		State.IDLE:
			if _cooldown <= 0.0 and _player != null:
				_spawn_event()
		State.ACTIVE:
			if _player != null:
				if RandomEventLib.should_abort(_player.global_position, _pos):
					_despawn()
				elif RandomEventLib.in_trigger(_player.global_position, _pos):
					_trigger()
		State.TRIGGERED:
			_tick_triggered()


func _spawn_event() -> void:
	if _player == null:
		return
	# Einweg pro Typ: bereits erledigte Events nicht erneut spawnen.
	var available: Array[int] = []
	for e in RandomEventLib.CATALOG:
		if not _resolved_kinds.has(int(e["kind"])):
			available.append(int(e["kind"]))
	if available.is_empty():
		_cooldown = RandomEventLib.COOLDOWN
		return
	_kind = available[_rng.randi_range(0, available.size() - 1)]
	_pos = RandomEventLib.spawn_pos(_player.global_position, _rng)
	var entry := RandomEventLib.entry(_kind)
	_build_marker(entry["blip"])
	_spawn_npcs()
	_state = State.ACTIVE
	_blip_label.visible = true
	_blip_label.text = "■ %s — näherkommen" % str(entry["title"])
	_blip_label.add_theme_color_override("font_color", entry["blip"])


func _build_marker(col: Color) -> void:
	if _marker != null and is_instance_valid(_marker):
		_marker.queue_free()
	_marker = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.2
	cm.bottom_radius = 1.2
	cm.height = 0.2
	cm.radial_segments = 16
	_marker.mesh = cm
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 1.5
	_marker.material_override = m
	_marker.position = _pos + Vector3(0, 0.15, 0)
	add_child(_marker)


func _spawn_npcs() -> void:
	var pool := get_tree().get_first_node_in_group("npc_pool") as NpcPool
	if pool == null:
		return
	match _kind:
		RandomEventLib.Kind.MUGGING:
			_npc_a = pool.spawn_npc(_pos + Vector3(2.0, 0.5, 0))          # Dieb
			_npc_b = pool.spawn_npc(_pos + Vector3(-2.0, 0.5, 0))         # Opfer
			_npc_a.state = NpcAI.State.FLUCHT
			_npc_a._threat_pos = _player.global_position
		RandomEventLib.Kind.HITCHHIKER:
			_npc_a = pool.spawn_npc(_pos + Vector3(0, 0.5, 2.0))          # Tramper
		RandomEventLib.Kind.BREAKDOWN:
			_npc_a = pool.spawn_npc(_pos + Vector3(2.5, 0.5, 0))          # Fahrer
		RandomEventLib.Kind.BIKE_THEFT:
			_npc_a = pool.spawn_npc(_pos + Vector3(2.0, 0.5, 0))          # Bike-Dieb
			_npc_b = pool.spawn_npc(_pos + Vector3(-2.0, 0.5, 0))         # Besitzer
			_npc_a.state = NpcAI.State.FLUCHT
			_npc_a._threat_pos = _player.global_position
		RandomEventLib.Kind.MONEY_TRUCK:
			_npc_a = pool.spawn_npc(_pos + Vector3(2.5, 0.5, 0))          # Wachmann


func _trigger() -> void:
	_state = State.TRIGGERED
	var entry := RandomEventLib.entry(_kind)
	Game.show_hint("%s — %s" % [str(entry["title"]), str(entry["desc"])], 4.0)
	match _kind:
		RandomEventLib.Kind.MUGGING:
			Game.show_hint("Überfall! [E] Dieb stellen → zurückgeben | [kick] behalten", 4.0)
		RandomEventLib.Kind.HITCHHIKER:
			Game.show_hint("Tramper: [E] Mitnehmen zum nächsten Ort", 3.5)
		RandomEventLib.Kind.BREAKDOWN:
			Game.show_hint("Panne: [E] Wagen reparieren", 3.5)
		RandomEventLib.Kind.BIKE_THEFT:
			Game.show_hint("Bike-Diebstahl: [E] Dieb stellen → Bike zurückgeben", 3.5)
		RandomEventLib.Kind.MONEY_TRUCK:
			Game.show_hint("Geldtransporter: [E] ausrauben (viel Cash + Fahndung)", 3.5)


func _tick_triggered() -> void:
	if _player == null:
		return
	# Überfall: Dieb tot = gestellt (Waffe/Schuss hat ihn erledigt).
	if _kind == RandomEventLib.Kind.MUGGING and _npc_a != null and is_instance_valid(_npc_a) and _npc_a.is_dead():
		_resolve_mugging(false)


func _unhandled_input(event: InputEvent) -> void:
	if _state != State.TRIGGERED or Game.input_blocked():
		return
	if _player == null or _player.global_position.distance_to(_pos) > RandomEventLib.TRIGGER_RADIUS + 4.0:
		return
	if event.is_action_pressed("interact"):
		match _kind:
			RandomEventLib.Kind.MUGGING:
				_resolve_mugging(false)   # zurückgeben
			RandomEventLib.Kind.HITCHHIKER:
				_resolve_hitchhiker()
			RandomEventLib.Kind.BREAKDOWN:
				_resolve_breakdown()
			RandomEventLib.Kind.BIKE_THEFT:
				_resolve_bike_theft()
			RandomEventLib.Kind.MONEY_TRUCK:
				_resolve_money_truck()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("kick") and _kind == RandomEventLib.Kind.MUGGING:
		_resolve_mugging(true)   # behalten
		get_viewport().set_input_as_handled()


func _resolve_mugging(keep: bool) -> void:
	var r := RandomEventLib.mugging_reward(keep)
	Game.add_money(int(r["cash"]))
	if int(r["wanted"]) > 0:
		# +15 Heat-Puffer, damit der Stern nicht sofort wieder abklingt
		# (Heat zerfällt mit 3/s; 20 allein liegt exakt an der Schwelle).
		Game.add_crime(float(r["wanted"]) * 20.0 + 15.0)
		Game.show_hint("Brieftasche behalten: +€ %d — aber die Bullen suchen dich!" % int(r["cash"]), 3.0)
	else:
		Game.show_hint("Brieftasche zurückgegeben: +€ %d. Der Kiez dankt dir." % int(r["cash"]), 3.0)
	_finish()


func _resolve_hitchhiker() -> void:
	var e := RandomEventLib.entry(RandomEventLib.Kind.HITCHHIKER)
	Game.add_money(int(e["reward"]))
	# Tramper ans nächste POI bringen (Teleport-Mitfahrt wie Taxi).
	var dest := BerlinPOI.nearest(_pos + Vector3(200, 0, 0))
	if _player != null and not dest.is_empty():
		_player.global_position = BerlinPOI.door_pos(dest) + Vector3(0, 0.5, 0)
		_player.velocity = Vector3.ZERO
	Game.show_hint("Tramper abgeliefert: +€ %d Trinkgeld." % int(e["reward"]), 3.0)
	_finish()


func _resolve_breakdown() -> void:
	var e := RandomEventLib.entry(RandomEventLib.Kind.BREAKDOWN)
	Game.add_money(int(e["reward"]))
	Game.show_hint("Wagen repariert: +€ %d. Läuft wieder." % int(e["reward"]), 3.0)
	_finish()


## Phase 17: Bike zurückgeben (Hilfe-Event, kein Wanted).
func _resolve_bike_theft() -> void:
	var e := RandomEventLib.entry(RandomEventLib.Kind.BIKE_THEFT)
	Game.add_money(int(e["reward"]))
	Game.show_hint("Bike zurückgegeben: +€ %d. Der Besitzer feiert dich." % int(e["reward"]), 3.0)
	_finish()


## Phase 17: Geldtransporter ausrauben (viel Cash + Fahndung).
func _resolve_money_truck() -> void:
	var e := RandomEventLib.entry(RandomEventLib.Kind.MONEY_TRUCK)
	Game.add_money(int(e["reward"]))
	Game.add_crime(float(e["wanted"]) * 20.0 + 15.0)
	Game.show_hint("Transporter geknackt: +€ %d — die Bullen sind hinter dir her!" % int(e["reward"]), 3.0)
	_finish()


func _finish() -> void:
	_resolved_count += 1
	_resolved_kinds[_kind] = true   # Einweg: dieser Typ kommt nicht wieder.
	_state = State.RESOLVED
	_despawn()
	_cooldown = RandomEventLib.COOLDOWN
	_state = State.IDLE


func get_save_data() -> Dictionary:
	return {"resolved": _resolved_kinds, "count": _resolved_count}


func load_save_data(d: Dictionary) -> void:
	_resolved_kinds = d.get("resolved", {})
	_resolved_count = int(d.get("count", 0))


func _despawn() -> void:
	if _marker != null and is_instance_valid(_marker):
		_marker.queue_free()
	_marker = null
	var pool := get_tree().get_first_node_in_group("npc_pool") as NpcPool
	for npc in [_npc_a, _npc_b]:
		if npc != null and is_instance_valid(npc) and pool != null:
			pool.release(npc)
			npc.process_mode = Node.PROCESS_MODE_DISABLED
			npc.visible = false
	_npc_a = null
	_npc_b = null
	if _blip_label != null:
		_blip_label.visible = false
	_state = State.IDLE


# ------------------------------------------------------------
# Test-/Status-Getter
# ------------------------------------------------------------

func get_state() -> State:
	return _state


func get_kind() -> int:
	return _kind


func get_pos() -> Vector3:
	return _pos


func get_resolved_count() -> int:
	return _resolved_count


func is_active() -> bool:
	return _state == State.ACTIVE or _state == State.TRIGGERED


## Test-Helfer: gezielt ein Event an einer Position spawnen.
func force_spawn(kind: int, pos: Vector3) -> void:
	_despawn()
	_kind = kind
	_pos = pos
	var entry := RandomEventLib.entry(kind)
	_build_marker(entry["blip"])
	_spawn_npcs()
	_state = State.ACTIVE
	_blip_label.visible = true
	_blip_label.text = "■ %s" % str(entry["title"])
	_blip_label.add_theme_color_override("font_color", entry["blip"])
