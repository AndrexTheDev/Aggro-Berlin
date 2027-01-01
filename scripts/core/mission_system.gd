class_name MissionSystem
extends Node
## ============================================================
## MissionSystem — Aufträge & Navigation im festen Berlin (Phase 8)
## ------------------------------------------------------------
## PERFORMANCE:
##  * Objektive werden nur 4 Hz geprüft (kein Per-Frame-Scan), Minimap
##    redraw 4 Hz. Menü/HUD nur bei Zustandswechsel neu gebaut.
##  * Striktes Pooling: EIN Ziel-NPC + DREI Gasflaschen werden wiederverwendet
##    (reset/respawn statt queue_free). Lieferwagen = existierende Welt-Wagen.
##  * Marker = 1 Mesh (1 Draw Call), keine Lichtquelle, kein Partikel-Dauerlauf.
##  * Persistenz über Game.save_game (active/completed), keine Extra-Datei.
## ============================================================

signal mission_completed(id: String)
signal mission_failed(id: String)

## Auftragstypen und der feste Katalog liegen in MissionCatalog (reine Daten,
## 76 Zeilen). MissionCatalog.Type.* ersetzt das fruehere eigene Enum,
## MissionCatalog.CATALOG den frueheren static var (phase71_test liest ihn).


const TARGET_RADIUS := 12.0
const SABOTAGE_COUNT := 3
const ESCAPE_HEAT := 60.0
const TICK_INTERVAL := 0.25
const ENTITY_ACTIVE_DIST := 70.0   # Entities erst in LOD0-Nähe physikalisch aktiv
const COOP_MISSION_BOARD_TRIGGER_ID := "coop_mission_board_safehouse"
const COOP_MISSION_BOARD_MISSION_ID := "delivery_berlin_route"
const COOP_MISSION_COMPLETION_TRIGGER_ID := CoopSessionService.COOP_MISSION_COMPLETION_TRIGGER_ID
const COOP_MISSION_ROUTE_TRIGGER_PREFIX := "coop_berlin_route_stop_"
const COOP_MISSION_BOARD_RADIUS := 14.0


var active_id: String = ""
var completed: Dictionary = {}
var _route_index: int = 0
var _active: Dictionary = {}
var _target: NpcAI = null
var _bottles: Array[GasBottle] = []
var _entities: Node3D
var _marker: MeshInstance3D
var _hud: CanvasLayer
var _objective_label: Label
var _menu: PanelContainer
var _menu_list: VBoxContainer
var _menu_hint: Label
var _minimap: BerlinMinimap
var _timer: float = 0.0
var _coop_board_status := ""
var _coop_mission_active := false
var _coop_mission_owner_peer_id := 0
var _coop_completion_pending := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("mission_system")
	if not CoopSession.state_changed.is_connected(_on_coop_session_state_changed):
		CoopSession.state_changed.connect(_on_coop_session_state_changed)
	if not CoopSession.mission_trigger_resolved.is_connected(_on_coop_trigger_resolved):
		CoopSession.mission_trigger_resolved.connect(_on_coop_trigger_resolved)
	if not CoopSession.mission_trigger_result.is_connected(_on_coop_trigger_result):
		CoopSession.mission_trigger_result.connect(_on_coop_trigger_result)
	if not CoopSession.mission_completion_result.is_connected(_on_coop_mission_completion_result):
		CoopSession.mission_completion_result.connect(_on_coop_mission_completion_result)
	if not CoopSession.initial_session_state_received.is_connected(_on_coop_initial_state_received):
		CoopSession.initial_session_state_received.connect(_on_coop_initial_state_received)
	if not CoopSession.remote_peer_left.is_connected(_on_coop_remote_peer_left):
		CoopSession.remote_peer_left.connect(_on_coop_remote_peer_left)
	_entities = Node3D.new()
	_entities.name = "MissionEntities"
	add_child(_entities)
	_build_marker()
	_build_hud()
	if not Gamepad.joypad_binding_changed.is_connected(_on_joypad_binding_changed):
		Gamepad.joypad_binding_changed.connect(_on_joypad_binding_changed)
	_rebuild_menu()
	_update_hud()
	_register_coop_mission_board()


func _on_coop_session_state_changed(_state: int) -> void:
	if CoopSession.get_state() == CoopSessionService.State.OFFLINE:
		if _coop_mission_active:
			_discard_coop_mission()
		_coop_board_status = ""
	_register_coop_mission_board()
	_rebuild_menu()
	_update_hud()


func _on_coop_remote_peer_left(peer_id: int) -> void:
	if _coop_mission_active and _coop_mission_owner_peer_id == peer_id:
		_discard_coop_mission()


func _discard_coop_mission() -> void:
	_cleanup_entities()
	active_id = ""
	_active = {}
	_route_index = 0
	_coop_mission_active = false
	_coop_mission_owner_peer_id = 0
	_coop_completion_pending = false
	_rebuild_menu()
	_update_hud()


func _on_coop_initial_state_received(_players: Array) -> void:
	_rebuild_menu()


func _register_coop_mission_board() -> void:
	if not CoopSession.is_host():
		return
	var trigger_position := Vector3.ZERO
	var property_system := get_tree().get_first_node_in_group("property_system") as PropertySystem
	if property_system != null:
		trigger_position = property_system.get_safehouse_position()
	CoopSession.register_mission_trigger(
		COOP_MISSION_BOARD_TRIGGER_ID,
		trigger_position,
		COOP_MISSION_BOARD_RADIUS,
		COOP_MISSION_BOARD_MISSION_ID,
		"",
		false
	)
	var mission := _find_mission(COOP_MISSION_BOARD_MISSION_ID)
	if mission.is_empty():
		return
	var route: Array = mission.get("route", [])
	var previous_trigger_id := COOP_MISSION_BOARD_TRIGGER_ID
	for index in route.size():
		var trigger_id := _coop_route_trigger_id(index + 1)
		if index == route.size() - 1:
			trigger_id = COOP_MISSION_COMPLETION_TRIGGER_ID
		var route_position: Vector3 = route[index]
		if not CoopSession.register_mission_trigger(
			trigger_id,
			route_position,
			float(mission["radius"]),
			COOP_MISSION_BOARD_MISSION_ID,
			previous_trigger_id,
			false
		):
			return
		previous_trigger_id = trigger_id


func _coop_route_trigger_id(step: int) -> String:
	return "%s%d" % [COOP_MISSION_ROUTE_TRIGGER_PREFIX, step]


func _request_coop_mission_board() -> void:
	if not can_accept_mission(COOP_MISSION_BOARD_MISSION_ID):
		Game.show_hint("Beende zuerst den aktuellen Auftrag", 2.0)
		return
	_coop_board_status = "Anfrage an den Host läuft …"
	_update_hud()
	_rebuild_menu()
	if not CoopSession.request_mission_trigger(COOP_MISSION_BOARD_TRIGGER_ID):
		_coop_board_status = "Keine validierte Co-op-Verbindung"
		_update_hud()
		_rebuild_menu()
		Game.show_hint(_coop_board_status, 2.0)


func _on_coop_trigger_resolved(peer_id: int, trigger_id: String, accepted: bool) -> void:
	var actor := "Host" if peer_id == CoopSessionService.SERVER_PEER_ID else "Gastpeer %d" % peer_id
	if trigger_id == COOP_MISSION_BOARD_TRIGGER_ID:
		_set_coop_board_result(accepted, actor, peer_id)
	elif trigger_id == COOP_MISSION_COMPLETION_TRIGGER_ID:
		_set_coop_mission_completion_result(accepted, actor, peer_id)
	elif trigger_id.begins_with(COOP_MISSION_ROUTE_TRIGGER_PREFIX):
		_set_coop_route_step_result(accepted, actor, peer_id, trigger_id)


func _on_coop_trigger_result(peer_id: int, trigger_id: String, accepted: bool) -> void:
	if CoopSession.is_host():
		return
	if trigger_id == COOP_MISSION_BOARD_TRIGGER_ID:
		_set_coop_board_result(accepted, "Host", peer_id)
	elif trigger_id == COOP_MISSION_COMPLETION_TRIGGER_ID:
		if not accepted:
			_set_coop_mission_completion_result(false, "Host", peer_id)
	elif trigger_id.begins_with(COOP_MISSION_ROUTE_TRIGGER_PREFIX):
		_set_coop_route_step_result(accepted, "Host", peer_id, trigger_id)


func _set_coop_board_result(accepted: bool, actor: String, peer_id: int) -> void:
	if accepted and start_coop_mission(COOP_MISSION_BOARD_MISSION_ID, peer_id):
		var mission := _find_mission(COOP_MISSION_BOARD_MISSION_ID)
		_coop_board_status = "Auftrag gestartet: %s (%s)" % [mission["title"], actor]
	elif accepted:
		_coop_board_status = "Host bestätigt, Auftrag hier bereits aktiv (%s)" % actor
	else:
		_coop_board_status = "Auftragstafel abgelehnt (%s)" % actor
	Game.show_hint("Co-op: %s" % _coop_board_status, 2.0)
	_update_hud()
	_rebuild_menu()


func _set_coop_mission_completion_result(accepted: bool, actor: String, peer_id: int) -> void:
	if not _coop_mission_active or peer_id != _coop_mission_owner_peer_id:
		return
	_coop_completion_pending = false
	if not accepted:
		_coop_board_status = "Abschluss vom Host abgelehnt (%s)" % actor
		_update_hud()
		_rebuild_menu()
		return
	if not CoopSession.is_host():
		return
	var mission := _find_mission(active_id)
	if mission.is_empty():
		return
	var cash := int(mission.get("cash", 200))
	var reward: Dictionary = mission.get("reward", {})
	if not CoopSession._resolve_mission_completion(peer_id, active_id, cash, reward):
		_coop_board_status = "Host konnte den Abschluss nicht auflösen"
		_update_hud()
		_rebuild_menu()


func _on_coop_mission_completion_result(
	peer_id: int, mission_id: String, cash: int, reward: Dictionary
) -> void:
	if (
		not _coop_mission_active
		or peer_id != _coop_mission_owner_peer_id
		or mission_id != active_id
	):
		return
	_coop_board_status = "Co-op-Abschluss vom Host bestätigt"
	var award_local_player := not CoopSession.is_host() or peer_id == CoopSessionService.SERVER_PEER_ID
	if not award_local_player:
		Game.show_hint("Co-op: %s" % _coop_board_status, 2.0)
	_complete_mission(false, award_local_player, cash, reward)
	_update_hud()
	_rebuild_menu()


func _set_coop_route_step_result(
	accepted: bool, actor: String, peer_id: int, trigger_id: String
) -> void:
	if not _coop_mission_active or peer_id != _coop_mission_owner_peer_id:
		return
	_coop_completion_pending = false
	var expected_trigger_id := _coop_route_trigger_id(_route_index + 1)
	if trigger_id != expected_trigger_id:
		return
	if not accepted:
		_coop_board_status = "Routenstopp vom Host abgelehnt (%s)" % actor
		_update_hud()
		_rebuild_menu()
		return
	_route_index += 1
	_coop_board_status = "Routenstopp %d vom Host bestätigt (%s)" % [_route_index, actor]
	var route: Array = _active.get("route", [])
	if _route_index < route.size():
		_marker.global_position = _mission_target_position() + Vector3(0, 30, 0)
	_update_hud()
	_rebuild_menu()


func _request_coop_route_step(step: int) -> void:
	if not _coop_mission_active or _coop_completion_pending:
		return
	if CoopSession.is_host() and _coop_mission_owner_peer_id != CoopSessionService.SERVER_PEER_ID:
		return
	var trigger_id := (
		COOP_MISSION_COMPLETION_TRIGGER_ID
		if step == int(_active.get("route", []).size())
		else _coop_route_trigger_id(step)
	)
	_coop_completion_pending = true
	if not CoopSession.request_mission_trigger(trigger_id):
		_coop_completion_pending = false


func get_coop_board_status() -> String:
	return _coop_board_status


func _unhandled_input(event: InputEvent) -> void:
	if Game.mission_menu_active and event.is_action_pressed("ui_cancel"):
		Game.mission_menu_active = false
		_sync_menu()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("mission_menu"):
		# M bleibt Toggle für Tastatur. Controller-Ereignisse können im
		# geöffneten Menü zugleich ui_left/right sein und sollen dort navigieren.
		var is_joypad_event := event is InputEventJoypadButton or event is InputEventJoypadMotion
		if Game.mission_menu_active and is_joypad_event:
			return
		# Eigenes Menü ausnehmen, damit M es auch wieder schließen kann.
		if Game.input_blocked(true):
			return
		Game.mission_menu_active = not Game.mission_menu_active
		_sync_menu()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_sync_menu()
	if Game.paused:
		return
	_timer += delta
	if _timer < TICK_INTERVAL:
		return
	_timer = 0.0
	_tick_objectives()
	_update_hud()


# ------------------------------------------------------------
# Öffentliche API (auch für Tests/Save)
# ------------------------------------------------------------

func can_accept_mission(id: String) -> bool:
	var m := _find_mission(id)
	return not m.is_empty() and active_id == "" and is_available(m)


func start_coop_mission(id: String, owner_peer_id: int = 0) -> bool:
	if not can_accept_mission(id):
		return false
	_coop_mission_active = true
	_coop_mission_owner_peer_id = owner_peer_id
	_coop_completion_pending = false
	accept_mission(id)
	if active_id != id:
		_coop_mission_active = false
		_coop_mission_owner_peer_id = 0
		return false
	return true


func accept_mission(id: String) -> void:
	var m := _find_mission(id)
	if m.is_empty():
		return
	if active_id != "":
		var message := "Dieser Auftrag läuft bereits" if active_id == id else "Brich erst den aktuellen Auftrag ab"
		Game.show_hint(message, 1.8)
		return
	# Phase 71: Fraktions-Aufträge brauchen den nötigen Kiez-Ruf.
	if not is_available(m):
		Game.show_hint("Gesperrt — dafür brauchst du Ruf bei %s" % FactionLib.name_of(str(m.get("faction", ""))), 2.2)
		return
	_start_mission(m, false)


func abort_mission() -> void:
	if active_id == "":
		return
	# Phase 71: Abbruch eines Fraktions-Auftrags kostet Ruf.
	var fid := str(_active.get("faction", ""))
	if fid != "":
		_call_faction("on_mission_aborted", fid)
	_fail_mission("Auftrag abgebrochen")


## Phase 71: Aufträge, die der Spieler annehmen kann (Fraktions-Aufträge
## erst ab min_rep). Ohne FactionSystem im Baum bleiben sie gesperrt.
func get_available_catalog() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var fs := get_tree().get_first_node_in_group("faction_system") as FactionSystem
	for m in MissionCatalog.CATALOG:
		var need := float(m.get("min_rep", 0.0))
		var fid := str(m.get("faction", ""))
		if fid == "" or need <= 0.0 or (fs != null and fs.get_rep(fid) >= need):
			out.append(m)
	return out


func is_available(m: Dictionary) -> bool:
	var need := float(m.get("min_rep", 0.0))
	var fid := str(m.get("faction", ""))
	if fid == "" or need <= 0.0:
		return true
	var fs := get_tree().get_first_node_in_group("faction_system") as FactionSystem
	return fs != null and fs.get_rep(fid) >= need


func _call_faction(method: String, fid: String) -> void:
	var fs := get_tree().get_first_node_in_group("faction_system") as FactionSystem
	if fs != null:
		fs.call(method, fid)


func get_active_id() -> String:
	return active_id


func get_completed_count() -> int:
	return completed.size()


func get_catalog() -> Array[Dictionary]:
	return MissionCatalog.CATALOG


func force_tick() -> void:
	_tick_objectives()
	_update_hud()


func get_save_data() -> Dictionary:
	return {
		"active": active_id,
		"completed": completed.keys(),
		"route_index": _route_index,
	}


func load_save_data(data: Variant) -> void:
	if typeof(data) != TYPE_DICTIONARY:
		return
	completed.clear()
	var done: Array = data.get("completed", [])
	for id in done:
		completed[str(id)] = true
	var act := str(data.get("active", ""))
	var m := _find_mission(act)
	if not m.is_empty():
		_start_mission(m, true, int(data.get("route_index", 0)))
	else:
		active_id = ""
		_active = {}
		_route_index = 0
		_cleanup_entities()
	_rebuild_menu()
	_update_hud()


# ------------------------------------------------------------
# Auftragsstart / Entities (Pooling)
# ------------------------------------------------------------

func _mission_target_position() -> Vector3:
	var route: Array = _active.get("route", [])
	if not route.is_empty():
		var index := clampi(_route_index, 0, route.size() - 1)
		var route_pos: Vector3 = route[index]
		return route_pos
	return _active.get("pos", Vector3.ZERO)


func _start_mission(m: Dictionary, from_save: bool, saved_route_index: int = 0) -> void:
	_cleanup_entities()
	active_id = str(m["id"])
	_active = m
	var route: Array = m.get("route", [])
	_route_index = clampi(saved_route_index, 0, route.size() - 1) if from_save and not route.is_empty() else 0
	var pos: Vector3 = _mission_target_position()
	_marker.global_position = pos + Vector3(0, 30, 0)
	_marker.visible = true
	var t: int = m["type"]
	match t:
		MissionCatalog.Type.TARGET:
			_spawn_target(pos)
		MissionCatalog.Type.SABOTAGE:
			_spawn_bottles(pos)
		MissionCatalog.Type.ESCAPE:
			if not from_save:
				Game.add_crime(ESCAPE_HEAT)
	if not from_save:
		Game.show_hint("Auftrag angenommen: %s" % str(m["title"]), 2.0)
	_rebuild_menu()
	_update_hud()


func _spawn_target(pos: Vector3) -> void:
	if _target == null:
		_target = NpcAI.new()
		_target.is_police = false
		_entities.add_child(_target)
	_target.visible = true
	_target.respawn()
	_target.global_position = pos
	_target._spawn_pos = pos
	_target.wander_radius = 0.0
	_target.state = NpcAI.State.ALLTAG
	# Fernhaltung: Physik erst, wenn der Spieler nah ist (Boden ist dann gestreamt).
	_target.process_mode = Node.PROCESS_MODE_DISABLED


func _spawn_bottles(pos: Vector3) -> void:
	if _bottles.is_empty():
		for i in SABOTAGE_COUNT:
			var b := PropFactory.spawn_gas_bottle(_entities, pos) as GasBottle
			_bottles.append(b)
	for i in _bottles.size():
		var ang := TAU * float(i) / float(SABOTAGE_COUNT)
		var offset := Vector3(cos(ang) * 3.0, 0.5, sin(ang) * 3.0)
		_bottles[i].reset(pos + offset)
		_bottles[i].freeze = true   # fern einfrieren, damit nichts ins Leere fällt


func _cleanup_entities() -> void:
	_marker.visible = false
	if _target != null and is_instance_valid(_target):
		_target.respawn()
		_target.process_mode = Node.PROCESS_MODE_DISABLED
		_target.visible = false
		_target.collision_layer = 0
		_target.collision_mask = 0
	for b in _bottles:
		if is_instance_valid(b):
			b.visible = false
			b.collision_layer = 0
			b.collision_mask = 0
			b.freeze = true
			b.set_physics_process(false)


# ------------------------------------------------------------
# Objektive (4 Hz)
# ------------------------------------------------------------

func _tick_objectives() -> void:
	if active_id == "" or _active.is_empty():
		return
	var player := get_tree().get_first_node_in_group("player") as PlayerController
	if player == null:
		return
	if player.is_dead() and not _coop_mission_active:
		_fail_mission("Auftrag fehlgeschlagen — ausgeschaltet")
		return
	var pos: Vector3 = _active["pos"]
	var radius: float = float(_active["radius"])
	var t: int = _active["type"]
	match t:
		MissionCatalog.Type.DELIVERY:
			var route: Array = _active.get("route", [])
			var target_pos := _mission_target_position()
			for v in get_tree().get_nodes_in_group("vehicle"):
				if v is SandboxVehicle:
					var sv := v as SandboxVehicle
					if sv.is_driven() and sv.global_position.distance_to(target_pos) <= radius:
						if route.is_empty():
							_complete_mission()
						elif _coop_mission_active:
							_request_coop_route_step(_route_index + 1)
						else:
							_route_index += 1
							if _route_index >= route.size():
								_complete_mission()
							else:
								_marker.global_position = _mission_target_position() + Vector3(0, 30, 0)
								Game.show_hint("Zwischenstopp %d/%d erreicht" % [_route_index, route.size()], 1.4)
								_update_hud()
						return
		MissionCatalog.Type.TARGET:
			if _target != null and is_instance_valid(_target):
				var near := player.global_position.distance_to(_target.global_position) <= ENTITY_ACTIVE_DIST
				_target.process_mode = Node.PROCESS_MODE_INHERIT if near else Node.PROCESS_MODE_DISABLED
				if _target.is_dead():
					_complete_mission()
		MissionCatalog.Type.SABOTAGE:
			var near := player.global_position.distance_to(pos) <= ENTITY_ACTIVE_DIST
			var exploded := 0
			for b in _bottles:
				if is_instance_valid(b):
					if not b._exploded:
						b.freeze = not near
					if b._exploded:
						exploded += 1
			if _bottles.size() > 0 and exploded >= _bottles.size():
				_complete_mission()
		MissionCatalog.Type.ESCAPE:
			if Game.wanted_level == 0 and player.global_position.distance_to(pos) <= radius:
				_complete_mission()


func _complete_mission(
	persist_single_player_save := true,
	award_local_player := true,
	authoritative_cash := -1,
	authoritative_reward: Dictionary = {}
) -> void:
	var m := _active
	var id := str(m["id"])
	var reward: Dictionary = m["reward"]
	var cash := int(m.get("cash", 200))
	if authoritative_cash >= 0:
		cash = authoritative_cash
		reward = authoritative_reward.duplicate(true)
	if award_local_player:
		for cid in reward:
			Game.add_component(str(cid), int(reward[cid]))
		Game.add_money(cash)
		completed[id] = true
		# Phase 71: Fraktions-Auftrag erfüllt -> Ruf (+ Spillover auf Rivalen).
		var fid := str(m.get("faction", ""))
		if fid != "":
			_call_faction("on_mission_done", fid)
		Game.show_hint("Auftrag abgeschlossen: %s  (+€ %d)" % [str(m["title"]), cash], 2.5)
		# Phase 10: GTA5-"Mission Passed"-Screen mit Belohnungs-Zusammenfassung.
		Game.show_mission_passed(str(m["title"]), "+€ %d  +  %s" % [cash, _reward_text(reward)])
	_cleanup_entities()
	active_id = ""
	_active = {}
	_route_index = 0
	_coop_mission_active = false
	_coop_mission_owner_peer_id = 0
	_coop_completion_pending = false
	if award_local_player:
		mission_completed.emit(id)
	if persist_single_player_save and award_local_player:
		Game.save_game()
	_rebuild_menu()
	_update_hud()


func _fail_mission(reason: String) -> void:
	var id := active_id
	Game.show_hint(reason, 2.0)
	_cleanup_entities()
	active_id = ""
	_active = {}
	_route_index = 0
	_coop_mission_active = false
	_coop_mission_owner_peer_id = 0
	_coop_completion_pending = false
	mission_failed.emit(id)
	_rebuild_menu()
	_update_hud()


# ------------------------------------------------------------
# HUD / Menü / Minimap
# ------------------------------------------------------------

func _update_hud() -> void:
	var player := get_tree().get_first_node_in_group("player") as PlayerController
	if active_id == "" or _active.is_empty():
		_objective_label.text = "Kein Auftrag — [M] Aufträge"
		if not _coop_board_status.is_empty():
			_objective_label.text += "\nCo-op: " + _coop_board_status
		_minimap.set_data(player, Vector3.ZERO, false)
		return
	var pos: Vector3 = _mission_target_position()
	var objective := str(_active["desc"])
	var t: int = _active["type"]
	var route: Array = _active.get("route", [])
	if t == MissionCatalog.Type.DELIVERY and not route.is_empty():
		objective = "Halte abfahren (%d/%d) — mit Wagen zum nächsten Ziel" % [_route_index + 1, route.size()]
	elif t == MissionCatalog.Type.SABOTAGE:
		var exploded := 0
		for b in _bottles:
			if is_instance_valid(b) and b._exploded:
				exploded += 1
		objective = "Gasflaschen sprengen (%d/%d)" % [exploded, _bottles.size()]
	elif t == MissionCatalog.Type.ESCAPE:
		objective = "Wanted abbauen (Level %d) + Safehouse erreichen" % Game.wanted_level
	elif t == MissionCatalog.Type.TARGET and _target != null and is_instance_valid(_target):
		pos = _target.global_position
	var dist := 0.0
	if player != null:
		dist = player.global_position.distance_to(pos)
	_objective_label.text = "%s — %s\n%s  (%.0f m)" % [str(_active["title"]), str(_active["district"]), objective, dist]
	if not _coop_board_status.is_empty():
		_objective_label.text += "\nCo-op: " + _coop_board_status
	_minimap.set_data(player, pos, true)


func _sync_menu() -> void:
	var should := Game.mission_menu_active and not Game.paused
	if _menu.visible != should:
		_menu.visible = should
		if should:
			_rebuild_menu()
			_focus_first_menu_action()
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		elif not Game.paused:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _focus_first_menu_action() -> void:
	if _menu_list == null:
		return
	for child in _menu_list.get_children():
		if child is Control and child.get_focus_mode_with_override() != Control.FOCUS_NONE:
			child.grab_focus()
			return


func _on_joypad_binding_changed(action: StringName) -> void:
	if action in [&"mission_menu", &"ui_cancel", &"ui_accept"]:
		_update_menu_hint()


func _update_menu_hint() -> void:
	if _menu_hint == null:
		return
	var open_label := Gamepad.joypad_action_label(&"mission_menu", "D-Pad →")
	var cancel_label := Gamepad.joypad_action_label(&"ui_cancel", "B")
	var accept_label := Gamepad.joypad_action_label(&"ui_accept", "A")
	_menu_hint.text = "M / Esc schließen · Enter/Space auswählen\nPad: %s öffnen · %s schließen · %s auswählen" % [
		open_label, cancel_label, accept_label,
	]


func _build_marker() -> void:
	_marker = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.6
	cm.bottom_radius = 0.6
	cm.height = 60.0
	cm.radial_segments = 8
	_marker.mesh = cm
	_marker.material_override = MatLib.get_mat("lamp")
	_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marker.visible = false
	_entities.add_child(_marker)


func _build_hud() -> void:
	_hud = CanvasLayer.new()
	_hud.layer = 12
	add_child(_hud)
	_objective_label = Label.new()
	# GTA5: Auftragsziel unten links, direkt über der Minimap.
	_objective_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_objective_label.position = Vector2(12, -286)
	_objective_label.size = Vector2(420, 82)
	_objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_objective_label.add_theme_color_override("font_color", Color(0.9, 0.95, 1.0))
	_objective_label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_objective_label.add_theme_constant_override("outline_size", 4)
	_objective_label.add_theme_font_size_override("font_size", 16)
	_hud.add_child(_objective_label)
	_minimap = BerlinMinimap.new()
	# GTA5: Minimap unten links (mit Health-Balken + Gang-Icons im _draw).
	_minimap.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_minimap.position = Vector2(12, -196)
	_minimap.size = Vector2(180, 180)
	_hud.add_child(_minimap)
	_menu = PanelContainer.new()
	_menu.position = Vector2(12, 160)
	_menu.size = Vector2(440, 520)
	_menu.visible = false
	_hud.add_child(_menu)
	_menu_list = VBoxContainer.new()
	_menu_list.add_theme_constant_override("separation", 6)
	_menu.add_child(_menu_list)


func _rebuild_menu() -> void:
	if _menu_list == null:
		return
	for ch in _menu_list.get_children():
		ch.queue_free()
	var title := Label.new()
	title.text = "BERLIN-AUFTRÄGE"
	title.add_theme_font_size_override("font_size", 18)
	_menu_list.add_child(title)
	_menu_hint = Label.new()
	_menu_hint.add_theme_font_size_override("font_size", 12)
	_menu_list.add_child(_menu_hint)
	_update_menu_hint()
	var done := Label.new()
	done.text = "Abgeschlossen: %d / %d" % [completed.size(), get_available_catalog().size()]
	_menu_list.add_child(done)
	var coop_request_pending := _coop_board_status == "Anfrage an den Host läuft …"
	if CoopSession.is_host() or CoopSession.is_connected_to_host():
		var board := Button.new()
		var coop_mission := _find_mission(COOP_MISSION_BOARD_MISSION_ID)
		board.text = "Co-op-Auftrag: %s annehmen" % str(coop_mission.get("title", "Auftrag"))
		board.disabled = coop_request_pending
		board.pressed.connect(_request_coop_mission_board)
		_menu_list.add_child(board)
	if not _coop_board_status.is_empty():
		var coop_status := Label.new()
		coop_status.text = "Co-op: " + _coop_board_status
		coop_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_menu_list.add_child(coop_status)
	for m in get_available_catalog():
		var btn := Button.new()
		var mark := "✓ " if completed.has(str(m["id"])) else ""
		if active_id == str(m["id"]):
			mark = "▶ "
		btn.text = "%s%s — %s\n%s · € %d + %s" % [mark, str(m["title"]), str(m["district"]), _type_name(int(m["type"])), int(m.get("cash", 200)), _reward_text(m["reward"])]
		btn.disabled = active_id != "" or coop_request_pending
		if str(m.get("faction", "")) != "":
			btn.text += " · " + FactionLib.short_of(str(m["faction"]))
		btn.custom_minimum_size = Vector2(0, 48)
		btn.pressed.connect(accept_mission.bind(str(m["id"])))
		_menu_list.add_child(btn)
	if active_id != "":
		var abort := Button.new()
		abort.text = (
			"Co-op-Abschluss nur durch den Host"
			if _coop_mission_active
			else "Aktuellen Auftrag abbrechen"
		)
		abort.disabled = _coop_mission_active
		abort.pressed.connect(abort_mission)
		_menu_list.add_child(abort)
	var close := Button.new()
	close.text = "Schließen"
	close.pressed.connect(func() -> void: Game.mission_menu_active = false)
	_menu_list.add_child(close)


func _find_mission(id: String) -> Dictionary:
	for m in MissionCatalog.CATALOG:
		if str(m["id"]) == id:
			return m
	return {}


func _type_name(t: int) -> String:
	match t:
		MissionCatalog.Type.DELIVERY: return "Lieferung (Fahrzeug)"
		MissionCatalog.Type.TARGET: return "Ziel ausschalten"
		MissionCatalog.Type.SABOTAGE: return "Sabotage (Sprengen)"
		MissionCatalog.Type.ESCAPE: return "Flucht (Wanted)"
	return "Auftrag"


func _reward_text(reward: Dictionary) -> String:
	var parts := PackedStringArray()
	for cid in reward:
		parts.append("%d× %s" % [int(reward[cid]), Game.component_name(str(cid))])
	return ", ".join(parts)
