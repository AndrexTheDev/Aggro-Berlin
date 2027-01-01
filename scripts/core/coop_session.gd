class_name CoopSessionService
extends Node
## Phase 94 — direct ENet lifecycle, host-owned trigger state, and bounded guest motion.
## Full PlayerController state and prediction/reconciliation remain later increments.

signal state_changed(state: int)
signal remote_peer_joined(peer_id: int)
signal remote_peer_left(peer_id: int)
signal join_failed
signal host_lost
signal mission_trigger_resolved(peer_id: int, trigger_id: String, accepted: bool)
signal mission_trigger_result(peer_id: int, trigger_id: String, accepted: bool)
signal mission_completion_result(peer_id: int, mission_id: String, cash: int, reward: Dictionary)
signal player_snapshot_received(peer_id: int, position: Vector3, sequence: int)
signal initial_session_state_received(players: Array)
signal peer_profile_persist_failed(peer_id: int)
signal guest_profile_slot_assigned(peer_id: int, slot_index: int)

enum State { OFFLINE, HOSTING, CONNECTING, CONNECTED }
enum MovementMode { WALK, SPRINT, CROUCH }

const MAX_REMOTE_PEERS := 2
const SERVER_PEER_ID := 1
const GUEST_PROFILE_SLOT_COUNT := 8
const MAX_TRIGGER_ID_LENGTH := 64
const COOP_MISSION_COMPLETION_TRIGGER_ID := "coop_complete_berlin_route"
const MISSION_TRIGGER_REQUEST_COOLDOWN_MSEC := 200
const MOVEMENT_INPUT_INTERVAL_MSEC := 50
const MOVEMENT_INPUT_TIMEOUT_MSEC := 180
const MAX_MOVEMENT_SEQUENCE_ADVANCE := 64
const JUMP_REQUEST_COOLDOWN_MSEC := 300
const PLAYER_PROXY_WALK_SPEED := 4.2
const PLAYER_PROXY_SPRINT_SPEED := 7.0
const PLAYER_PROXY_CROUCH_SPEED := 2.0
const PLAYER_PROXY_GROUND_ACCEL := 14.0
const PLAYER_PROXY_AIR_ACCEL := 3.5
const PLAYER_PROXY_GROUND_FRICTION := 10.0
const PLAYER_PROXY_JUMP_VELOCITY := 4.8
const POSITION_SNAPSHOT_INTERVAL_MSEC := 100
const SESSION_STATE_PROTOCOL_VERSION := 1

var guest_profile_slots: CoopGuestProfileSlots
var initial_session_players: Array[Dictionary] = []
var initial_state_received := false
var _initial_state_peer_ids: Dictionary = {}

var _player_proxy_gravity := 9.8
var _state: State = State.OFFLINE
var _peer: MultiplayerPeer
var _mission_triggers: Dictionary = {}
var _pending_mission_completions: Dictionary = {}
var _peer_players: Dictionary = {}
var _peer_mission_progress: Dictionary = {}
var _peer_profile_ids: Dictionary = {}
var _peer_profile_paths: Dictionary = {}
var _last_trigger_request_msec: Dictionary = {}
var _last_movement_sequence: Dictionary = {}
var _last_movement_request_msec: Dictionary = {}
var _last_movement_input_msec: Dictionary = {}
var _peer_movement_inputs: Dictionary = {}
var _peer_movement_modes: Dictionary = {}
var _peer_jump_requests: Dictionary = {}
var _last_jump_request_msec: Dictionary = {}
var _last_received_snapshot_sequence: Dictionary = {}
var _pending_initial_state_peers: Dictionary = {}
var _initial_state_sequence := 0
var _movement_snapshot_sequence := 0
var _last_snapshot_send_msec := 0
var _local_movement_sequence := 0
var _last_local_movement_request_msec := -MOVEMENT_INPUT_INTERVAL_MSEC


func _ready() -> void:
	guest_profile_slots = CoopGuestProfileSlots.new(self)
	_player_proxy_gravity = float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
	if not multiplayer.peer_connected.is_connected(_on_peer_connected):
		multiplayer.peer_connected.connect(_on_peer_connected)
	if not multiplayer.peer_disconnected.is_connected(_on_peer_disconnected):
		multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	if not multiplayer.connected_to_server.is_connected(_on_connected_to_server):
		multiplayer.connected_to_server.connect(_on_connected_to_server)
	if not multiplayer.connection_failed.is_connected(_on_connection_failed):
		multiplayer.connection_failed.connect(_on_connection_failed)
	if not multiplayer.server_disconnected.is_connected(_on_server_disconnected):
		multiplayer.server_disconnected.connect(_on_server_disconnected)


func start_host(port: int) -> Error:
	if _state != State.OFFLINE:
		return ERR_ALREADY_IN_USE
	if not _valid_port(port):
		return ERR_INVALID_PARAMETER
	var enet := ENetMultiplayerPeer.new()
	var result := enet.create_server(port, MAX_REMOTE_PEERS)
	if result != OK:
		enet.close()
		return result
	_peer = enet
	multiplayer.multiplayer_peer = enet
	_clear_authority_state()
	_peer_mission_progress[SERVER_PEER_ID] = {}
	_set_state(State.HOSTING)
	return OK


func join_direct(address: String, port: int) -> Error:
	if _state != State.OFFLINE:
		return ERR_ALREADY_IN_USE
	if address.strip_edges().is_empty() or not _valid_port(port):
		return ERR_INVALID_PARAMETER
	var enet := ENetMultiplayerPeer.new()
	var result := enet.create_client(address.strip_edges(), port)
	if result != OK:
		enet.close()
		return result
	_peer = enet
	multiplayer.multiplayer_peer = enet
	_clear_authority_state()
	_set_state(State.CONNECTING)
	return OK


func leave_session() -> void:
	if _state == State.OFFLINE and _peer == null:
		return
	if is_host():
		_persist_all_peer_profiles()
	var previous_peer := _peer
	_peer = null
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	if previous_peer != null:
		previous_peer.close()
	_clear_authority_state()
	_set_state(State.OFFLINE)


func get_state() -> State:
	return _state


func is_host() -> bool:
	return _state == State.HOSTING and multiplayer.is_server()


func is_connected_to_host() -> bool:
	return (
		_state == State.CONNECTED
		and (
			multiplayer.multiplayer_peer.get_connection_status()
			== MultiplayerPeer.CONNECTION_CONNECTED
		)
	)


func get_local_peer_id() -> int:
	return multiplayer.get_unique_id() if _state != State.OFFLINE else 0


func get_remote_peer_ids() -> PackedInt32Array:
	var peers := multiplayer.get_peers()
	peers.sort()
	return peers


func register_mission_trigger(
	trigger_id: String,
	position: Vector3,
	radius: float,
	mission_id: String = "",
	required_trigger_id: String = "",
	persist_progress: bool = true
) -> bool:
	var clean_id := trigger_id.strip_edges()
	var clean_mission_id := mission_id.strip_edges()
	var clean_required_id := required_trigger_id.strip_edges()
	if (
		not is_host()
		or clean_id.is_empty()
		or clean_id.length() > MAX_TRIGGER_ID_LENGTH
		or clean_mission_id.length() > MAX_TRIGGER_ID_LENGTH
		or clean_required_id.length() > MAX_TRIGGER_ID_LENGTH
		or not is_finite(radius)
		or radius <= 0.0
		or not _is_finite_position(position)
	):
		return false
	_mission_triggers[clean_id] = {
		"position": position,
		"radius": radius,
		"mission_id": clean_mission_id,
		"required_trigger_id": clean_required_id,
		"persist_progress": persist_progress,
	}
	return true


func bind_peer_player(peer_id: int, player: Node3D) -> bool:
	if not is_host() or not is_instance_valid(player) or not player.is_inside_tree():
		return false
	if peer_id != SERVER_PEER_ID and not multiplayer.get_peers().has(peer_id):
		return false
	if _peer_players.has(peer_id):
		var existing_player := _peer_players[peer_id] as Node3D
		if is_instance_valid(existing_player):
			return existing_player == player
		_peer_players.erase(peer_id)
	for bound_peer_id in _peer_players:
		var bound_player := _peer_players[bound_peer_id] as Node3D
		if is_instance_valid(bound_player) and bound_player == player:
			return false
	_peer_players[peer_id] = player
	if not _peer_mission_progress.has(peer_id):
		_peer_mission_progress[peer_id] = {}
	return true


func get_bound_player(peer_id: int) -> Node3D:
	return _peer_players.get(peer_id) as Node3D


func get_last_received_snapshot_sequence(peer_id: int) -> int:
	return int(_last_received_snapshot_sequence.get(peer_id, 0))


func request_movement_input(
	direction: Vector2, jump_pressed := false, movement_mode: int = MovementMode.WALK
) -> int:
	if (
		not is_connected_to_host()
		or not initial_state_received
		or not _is_valid_movement_input(direction)
		or not _is_valid_movement_mode(movement_mode)
	):
		return 0
	var now_msec := Time.get_ticks_msec()
	if now_msec - _last_local_movement_request_msec < MOVEMENT_INPUT_INTERVAL_MSEC:
		return 0
	_last_local_movement_request_msec = now_msec
	_local_movement_sequence += 1
	rpc_submit_movement_input.rpc_id(
		SERVER_PEER_ID, _local_movement_sequence, direction, jump_pressed, movement_mode
	)
	return _local_movement_sequence


@rpc("any_peer", "call_remote", "reliable")
func rpc_submit_movement_input(
	sequence: int, direction: Vector2, jump_pressed := false, movement_mode: int = MovementMode.WALK
) -> void:
	if not is_host():
		return
	var peer_id := multiplayer.get_remote_sender_id()
	if peer_id <= SERVER_PEER_ID or not multiplayer.get_peers().has(peer_id):
		return
	if (
		not _peer_players.has(peer_id)
		or not _is_valid_movement_input(direction)
		or not _is_valid_movement_mode(movement_mode)
	):
		return
	var target_player := _peer_players[peer_id] as CharacterBody3D
	if not is_instance_valid(target_player) or not target_player.is_in_group("coop_remote_player"):
		return
	var previous_sequence := int(_last_movement_sequence.get(peer_id, 0))
	if (
		sequence <= previous_sequence
		or sequence - previous_sequence > MAX_MOVEMENT_SEQUENCE_ADVANCE
	):
		return
	var now_msec := Time.get_ticks_msec()
	var previous_request_msec := int(
		_last_movement_request_msec.get(peer_id, -MOVEMENT_INPUT_INTERVAL_MSEC)
	)
	if now_msec - previous_request_msec < MOVEMENT_INPUT_INTERVAL_MSEC:
		return
	_last_movement_sequence[peer_id] = sequence
	_last_movement_request_msec[peer_id] = now_msec
	_last_movement_input_msec[peer_id] = now_msec
	_peer_movement_inputs[peer_id] = direction
	_peer_movement_modes[peer_id] = movement_mode
	if jump_pressed:
		var previous_jump_msec := int(
			_last_jump_request_msec.get(peer_id, -JUMP_REQUEST_COOLDOWN_MSEC)
		)
		if (
			target_player.is_on_floor()
			and now_msec - previous_jump_msec >= JUMP_REQUEST_COOLDOWN_MSEC
		):
			_last_jump_request_msec[peer_id] = now_msec
			_peer_jump_requests[peer_id] = true


func _physics_process(delta: float) -> void:
	if not is_host():
		return
	var now_msec := Time.get_ticks_msec()
	for pending_peer_id in _pending_initial_state_peers.keys():
		_send_initial_session_state(int(pending_peer_id))
	for peer_id in _peer_movement_inputs:
		var player := _peer_players.get(peer_id) as CharacterBody3D
		if not is_instance_valid(player) or player.is_queued_for_deletion():
			continue
		var input_msec := int(_last_movement_input_msec.get(peer_id, 0))
		var direction: Vector2 = _peer_movement_inputs[peer_id]
		if now_msec - input_msec > MOVEMENT_INPUT_TIMEOUT_MSEC:
			direction = Vector2.ZERO
			_peer_movement_inputs[peer_id] = direction
		var grounded := player.is_on_floor()
		var target_speed := PLAYER_PROXY_WALK_SPEED
		match int(_peer_movement_modes.get(peer_id, MovementMode.WALK)):
			MovementMode.SPRINT:
				target_speed = PLAYER_PROXY_SPRINT_SPEED
			MovementMode.CROUCH:
				target_speed = PLAYER_PROXY_CROUCH_SPEED
		var horizontal_velocity := Vector3(player.velocity.x, 0.0, player.velocity.z)
		if not direction.is_zero_approx():
			var desired_velocity := Vector3(direction.x, 0.0, direction.y) * target_speed
			var acceleration := PLAYER_PROXY_GROUND_ACCEL if grounded else PLAYER_PROXY_AIR_ACCEL
			horizontal_velocity = horizontal_velocity.move_toward(
				desired_velocity, acceleration * delta
			)
		elif grounded:
			horizontal_velocity = horizontal_velocity.move_toward(
				Vector3.ZERO, PLAYER_PROXY_GROUND_FRICTION * delta
			)
		player.velocity.x = horizontal_velocity.x
		player.velocity.z = horizontal_velocity.z
		if grounded:
			player.velocity.y = maxf(player.velocity.y, 0.0)
			if _peer_jump_requests.has(peer_id):
				player.velocity.y = PLAYER_PROXY_JUMP_VELOCITY
				_peer_jump_requests.erase(peer_id)
		else:
			_peer_jump_requests.erase(peer_id)
			player.velocity.y -= _player_proxy_gravity * delta
		player.move_and_slide()
	_send_host_position_snapshot(now_msec)


func _send_initial_session_state(peer_id: int) -> void:
	if (
		not _pending_initial_state_peers.has(peer_id)
		or not is_host()
		or not multiplayer.get_peers().has(peer_id)
	):
		_pending_initial_state_peers.erase(peer_id)
		return
	var roster_peer_ids := multiplayer.get_peers()
	roster_peer_ids.append(SERVER_PEER_ID)
	roster_peer_ids.sort()
	if roster_peer_ids.size() < 2 or roster_peer_ids.size() > MAX_REMOTE_PEERS + 1:
		return
	var players: Array[Dictionary] = []
	for roster_peer_id in roster_peer_ids:
		var player := _peer_players.get(roster_peer_id) as Node3D
		if not is_instance_valid(player) or not _is_finite_position(player.global_position):
			return
		players.append({"peer_id": roster_peer_id, "position": player.global_position})
	_initial_state_sequence += 1
	for recipient_peer_id in multiplayer.get_peers():
		_rpc_receive_initial_session_state.rpc_id(
			recipient_peer_id, SESSION_STATE_PROTOCOL_VERSION, _initial_state_sequence, players
		)
	_pending_initial_state_peers.clear()


@rpc("authority", "call_remote", "reliable")
func _rpc_receive_initial_session_state(
	protocol_version: int, sequence: int, players: Array
) -> void:
	if (
		not is_connected_to_host()
		or protocol_version != SESSION_STATE_PROTOCOL_VERSION
		or sequence <= _initial_state_sequence
		or players.size() < 2
		or players.size() > MAX_REMOTE_PEERS + 1
	):
		return
	var seen_peer_ids: Dictionary = {}
	var validated_players: Array[Dictionary] = []
	for player_state in players:
		if not player_state is Dictionary:
			return
		var peer_id := int(player_state.get("peer_id", 0))
		var position: Variant = player_state.get("position")
		if not position is Vector3:
			return
		var player_position: Vector3 = position
		if peer_id <= 0 or seen_peer_ids.has(peer_id) or not _is_finite_position(player_position):
			return
		seen_peer_ids[peer_id] = true
		validated_players.append({"peer_id": peer_id, "position": player_position})
	if not seen_peer_ids.has(SERVER_PEER_ID) or not seen_peer_ids.has(multiplayer.get_unique_id()):
		return
	_initial_state_sequence = sequence
	_initial_state_peer_ids.clear()
	for player_state in validated_players:
		_initial_state_peer_ids[int(player_state["peer_id"])] = true
	initial_session_players = validated_players
	initial_state_received = true
	initial_session_state_received.emit(initial_session_players.duplicate(true))


func _send_host_position_snapshot(now_msec: int) -> void:
	if now_msec - _last_snapshot_send_msec < POSITION_SNAPSHOT_INTERVAL_MSEC:
		return
	var snapshots: Array[Dictionary] = []
	for snapshot_peer_id in _peer_players:
		if snapshot_peer_id != SERVER_PEER_ID and not _last_movement_sequence.has(snapshot_peer_id):
			continue
		var player := _peer_players[snapshot_peer_id] as Node3D
		if not is_instance_valid(player) or not _is_finite_position(player.global_position):
			continue
		snapshots.append({"peer_id": int(snapshot_peer_id), "position": player.global_position})
	if snapshots.is_empty():
		return
	_last_snapshot_send_msec = now_msec
	_movement_snapshot_sequence += 1
	for recipient_peer_id in multiplayer.get_peers():
		for snapshot in snapshots:
			rpc_receive_player_snapshot.rpc_id(
				recipient_peer_id,
				_movement_snapshot_sequence,
				int(snapshot["peer_id"]),
				snapshot["position"]
			)


@rpc("authority", "call_remote", "unreliable_ordered", 1)
func rpc_receive_player_snapshot(sequence: int, peer_id: int, position: Vector3) -> void:
	if not is_connected_to_host() or not _is_finite_position(position):
		return
	if not _initial_state_peer_ids.has(peer_id):
		return
	if sequence <= get_last_received_snapshot_sequence(peer_id):
		return
	_last_received_snapshot_sequence[peer_id] = sequence
	player_snapshot_received.emit(peer_id, position, sequence)


func request_mission_trigger(trigger_id: String) -> bool:
	var clean_id := trigger_id.strip_edges()
	if clean_id.is_empty() or clean_id.length() > MAX_TRIGGER_ID_LENGTH:
		return false
	if is_host():
		var peer_id := multiplayer.get_unique_id()
		var accepted := _try_accept_mission_trigger(peer_id, clean_id)
		mission_trigger_resolved.emit(peer_id, clean_id, accepted)
		mission_trigger_result.emit(peer_id, clean_id, accepted)
		return accepted
	if not is_connected_to_host() or not initial_state_received:
		return false
	rpc_request_mission_trigger.rpc_id(SERVER_PEER_ID, clean_id)
	return true


func _resolve_mission_completion(
	peer_id: int, mission_id: String, cash: int, reward: Dictionary
) -> bool:
	if (
		not is_host()
		or (peer_id != SERVER_PEER_ID and not multiplayer.get_peers().has(peer_id))
		or not CoopProfileStore.is_valid_profile_id(mission_id, MAX_TRIGGER_ID_LENGTH)
		or cash < 0
		or cash > 1000000
		or not _is_valid_mission_reward(reward)
	):
		return false
	if peer_id == SERVER_PEER_ID:
		mission_completion_result.emit(peer_id, mission_id, cash, reward.duplicate(true))
	else:
		_pending_mission_completions[peer_id] = {
			"mission_id": mission_id, "cash": cash, "reward": reward.duplicate(true)
		}
		mission_completion_result.emit(peer_id, mission_id, cash, reward.duplicate(true))
	return true


func _is_valid_mission_reward(reward: Dictionary) -> bool:
	if reward.size() > 64:
		return false
	for component_id in reward:
		if not component_id is String:
			return false
		if (
			not CoopProfileStore.is_valid_profile_id(str(component_id), MAX_TRIGGER_ID_LENGTH)
			or typeof(reward[component_id]) != TYPE_INT
			or int(reward[component_id]) < 0
			or int(reward[component_id]) > 10000
		):
			return false
	return true


func has_peer_accepted_mission(peer_id: int, trigger_id: String) -> bool:
	var progress: Dictionary = _peer_mission_progress.get(peer_id, {})
	return bool(progress.get(trigger_id, false))


func get_peer_mission_progress(peer_id: int) -> Dictionary:
	var progress: Dictionary = _peer_mission_progress.get(peer_id, {})
	return progress.duplicate(true)


func _bind_peer_profile(
	peer_id: int, profile_id: String, save_path: String = CoopProfileStore.SAVE_PATH
) -> bool:
	if (
		not is_host()
		or peer_id <= SERVER_PEER_ID
		or not multiplayer.get_peers().has(peer_id)
		or not CoopProfileStore.is_valid_profile_id(profile_id)
	):
		return false
	if _peer_profile_ids.has(peer_id):
		return (
			_peer_profile_ids[peer_id] == profile_id and _peer_profile_paths[peer_id] == save_path
		)
	var loaded := CoopProfileStore.load_profiles(save_path)
	if not bool(loaded.get("ok", false)):
		return false
	var profiles: Dictionary = loaded["profiles"]
	var profile: Dictionary = profiles.get(profile_id, {})
	var accepted: Variant = profile.get("accepted_triggers", [])
	if not accepted is Array:
		return false
	var progress: Dictionary = _peer_mission_progress.get(peer_id, {}).duplicate(true)
	for trigger_id in accepted:
		if trigger_id is String:
			progress[trigger_id] = true
	_peer_mission_progress[peer_id] = progress
	_peer_profile_ids[peer_id] = profile_id
	_peer_profile_paths[peer_id] = save_path
	return true


@rpc("any_peer", "call_remote", "reliable")
func rpc_request_mission_trigger(trigger_id: String) -> void:
	if not is_host():
		return
	var peer_id := multiplayer.get_remote_sender_id()
	if peer_id <= SERVER_PEER_ID or not multiplayer.get_peers().has(peer_id):
		return
	var clean_id := trigger_id.strip_edges()
	var accepted := false
	if not clean_id.is_empty() and clean_id.length() <= MAX_TRIGGER_ID_LENGTH:
		var now_msec := Time.get_ticks_msec()
		var previous_msec := int(
			_last_trigger_request_msec.get(peer_id, -MISSION_TRIGGER_REQUEST_COOLDOWN_MSEC)
		)
		if now_msec - previous_msec >= MISSION_TRIGGER_REQUEST_COOLDOWN_MSEC:
			_last_trigger_request_msec[peer_id] = now_msec
			accepted = _try_accept_mission_trigger(peer_id, clean_id)
	mission_trigger_resolved.emit(peer_id, clean_id, accepted)
	var completion: Dictionary = _pending_mission_completions.get(peer_id, {})
	_pending_mission_completions.erase(peer_id)
	var completion_reward: Dictionary = completion.get("reward", {})
	rpc_mission_trigger_result.rpc_id(
		peer_id,
		clean_id,
		accepted,
		str(completion.get("mission_id", "")),
		int(completion.get("cash", -1)),
		completion_reward
	)


@rpc("authority", "call_remote", "reliable")
func rpc_mission_trigger_result(
	trigger_id: String,
	accepted: bool,
	mission_id: String = "",
	cash: int = -1,
	reward: Dictionary = {}
) -> void:
	if _state != State.CONNECTED:
		return
	mission_trigger_result.emit(multiplayer.get_unique_id(), trigger_id, accepted)
	if (
		accepted
		and trigger_id == COOP_MISSION_COMPLETION_TRIGGER_ID
		and CoopProfileStore.is_valid_profile_id(mission_id, MAX_TRIGGER_ID_LENGTH)
		and cash >= 0
		and cash <= 1000000
		and _is_valid_mission_reward(reward)
	):
		mission_completion_result.emit(
			multiplayer.get_unique_id(), mission_id, cash, reward.duplicate(true)
		)


func _try_accept_mission_trigger(peer_id: int, trigger_id: String) -> bool:
	if (
		not _peer_mission_progress.has(peer_id)
		or not _peer_players.has(peer_id)
		or not _mission_triggers.has(trigger_id)
		or has_peer_accepted_mission(peer_id, trigger_id)
	):
		return false
	var player := _peer_players[peer_id] as Node3D
	if not is_instance_valid(player) or player.is_queued_for_deletion():
		return false
	var player_position := player.global_position
	var trigger: Dictionary = _mission_triggers[trigger_id]
	var trigger_position: Vector3 = trigger["position"]
	var radius := float(trigger["radius"])
	if (
		not _is_finite_position(player_position)
		or player_position.distance_squared_to(trigger_position) > radius * radius
	):
		return false
	var mission_id := str(trigger.get("mission_id", ""))
	var required_trigger_id := str(trigger.get("required_trigger_id", ""))
	if not required_trigger_id.is_empty():
		if (
			mission_id.is_empty()
			or not has_peer_accepted_mission(peer_id, required_trigger_id)
			or not _is_mission_active(mission_id)
		):
			return false
	elif not mission_id.is_empty() and not _is_mission_start_available(mission_id):
		return false
	_peer_mission_progress[peer_id][trigger_id] = true
	if (
		bool(trigger.get("persist_progress", true))
		and _peer_profile_ids.has(peer_id)
		and not _persist_peer_profile(peer_id)
	):
		peer_profile_persist_failed.emit(peer_id)
	return true


func _is_mission_start_available(mission_id: String) -> bool:
	var mission_system := get_tree().get_first_node_in_group("mission_system")
	return (
		mission_system != null
		and mission_system.has_method("can_accept_mission")
		and bool(mission_system.call("can_accept_mission", mission_id))
	)


func _is_mission_active(mission_id: String) -> bool:
	var mission_system := get_tree().get_first_node_in_group("mission_system")
	return (
		mission_system != null
		and mission_system.has_method("get_active_id")
		and str(mission_system.call("get_active_id")) == mission_id
	)


func _persist_peer_profile(peer_id: int) -> bool:
	if not is_host() or not _peer_profile_ids.has(peer_id):
		return false
	var accepted: Array[String] = []
	var progress: Dictionary = _peer_mission_progress.get(peer_id, {})
	for trigger_id in progress:
		if not trigger_id is String or not bool(progress[trigger_id]):
			continue
		var trigger: Dictionary = _mission_triggers.get(trigger_id, {})
		if bool(trigger.get("persist_progress", true)):
			accepted.append(trigger_id)
	accepted.sort()
	return CoopProfileStore.save_peer_progress(
		str(_peer_profile_ids[peer_id]), accepted, str(_peer_profile_paths[peer_id])
	)


func _persist_all_peer_profiles() -> void:
	for peer_id in _peer_profile_ids:
		if not _persist_peer_profile(int(peer_id)):
			peer_profile_persist_failed.emit(int(peer_id))


func _on_peer_connected(peer_id: int) -> void:
	if _state == State.HOSTING:
		_peer_mission_progress[peer_id] = {}
		_pending_initial_state_peers[peer_id] = true
		remote_peer_joined.emit(peer_id)


func _on_peer_disconnected(peer_id: int) -> void:
	if _state == State.HOSTING:
		if _peer_profile_ids.has(peer_id) and not _persist_peer_profile(peer_id):
			peer_profile_persist_failed.emit(peer_id)
		_pending_initial_state_peers.erase(peer_id)
		_peer_profile_ids.erase(peer_id)
		_peer_profile_paths.erase(peer_id)
		_peer_players.erase(peer_id)
		_peer_mission_progress.erase(peer_id)
		_last_trigger_request_msec.erase(peer_id)
		_pending_mission_completions.erase(peer_id)
		_last_movement_sequence.erase(peer_id)
		_last_movement_request_msec.erase(peer_id)
		_last_movement_input_msec.erase(peer_id)
		_peer_movement_inputs.erase(peer_id)
		_peer_movement_modes.erase(peer_id)
		_peer_jump_requests.erase(peer_id)
		_last_jump_request_msec.erase(peer_id)
		for connected_peer_id in multiplayer.get_peers():
			_pending_initial_state_peers[connected_peer_id] = true
		remote_peer_left.emit(peer_id)


func _on_connected_to_server() -> void:
	if _state == State.CONNECTING:
		_set_state(State.CONNECTED)


func _on_connection_failed() -> void:
	if _state == State.CONNECTING:
		join_failed.emit()
		leave_session()


func _on_server_disconnected() -> void:
	if _state == State.CONNECTED:
		host_lost.emit()
		leave_session()


func _is_valid_movement_input(direction: Vector2) -> bool:
	return is_finite(direction.x) and is_finite(direction.y) and direction.length_squared() <= 1.0


func _is_valid_movement_mode(movement_mode: int) -> bool:
	return movement_mode >= MovementMode.WALK and movement_mode <= MovementMode.CROUCH


func _is_finite_position(position: Vector3) -> bool:
	return is_finite(position.x) and is_finite(position.y) and is_finite(position.z)


func _clear_authority_state() -> void:
	_mission_triggers.clear()
	_pending_mission_completions.clear()
	_peer_players.clear()
	_peer_mission_progress.clear()
	_peer_profile_ids.clear()
	_peer_profile_paths.clear()
	_last_trigger_request_msec.clear()
	_last_movement_sequence.clear()
	_last_movement_request_msec.clear()
	_last_movement_input_msec.clear()
	_peer_movement_inputs.clear()
	_peer_movement_modes.clear()
	_peer_jump_requests.clear()
	_last_jump_request_msec.clear()
	_last_received_snapshot_sequence.clear()
	_pending_initial_state_peers.clear()
	initial_session_players.clear()
	initial_state_received = false
	_initial_state_sequence = 0
	_movement_snapshot_sequence = 0
	_last_snapshot_send_msec = 0
	_local_movement_sequence = 0
	_last_local_movement_request_msec = -MOVEMENT_INPUT_INTERVAL_MSEC


func _set_state(next_state: State) -> void:
	if _state == next_state:
		return
	_state = next_state
	state_changed.emit(_state)


func _valid_port(port: int) -> bool:
	return port >= 1 and port <= 65535
