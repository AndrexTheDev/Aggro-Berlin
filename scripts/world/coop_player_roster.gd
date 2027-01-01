class_name CoopPlayerRoster
extends Node
## Host-side spawn/despawn registry for co-op peer avatars.
## Placeholders are not PlayerController instances. Only host-position snapshots update them.

const POSITION_CORRECTION_SPEED := 12.0

var _session: CoopSessionService
var _world_root: Node3D
var _local_player: Node3D
var _remote_players: Dictionary = {}
var _remote_snapshot_targets: Dictionary = {}
var _local_authoritative_target := Vector3.ZERO
var _has_local_authoritative_target := false


func setup(session: CoopSessionService, world_root: Node3D, local_player: Node3D = null) -> void:
	if _session != null:
		return
	_session = session
	_world_root = world_root
	_local_player = local_player
	if not _session.state_changed.is_connected(_on_session_state_changed):
		_session.state_changed.connect(_on_session_state_changed)
	if not _session.remote_peer_joined.is_connected(_on_remote_peer_joined):
		_session.remote_peer_joined.connect(_on_remote_peer_joined)
	if not _session.remote_peer_left.is_connected(_on_remote_peer_left):
		_session.remote_peer_left.connect(_on_remote_peer_left)
	if not _session.player_snapshot_received.is_connected(_on_player_snapshot_received):
		_session.player_snapshot_received.connect(_on_player_snapshot_received)
	if not _session.initial_session_state_received.is_connected(_on_initial_session_state_received):
		_session.initial_session_state_received.connect(_on_initial_session_state_received)
	_sync_roster()
	if _session.initial_state_received:
		_on_initial_session_state_received(_session.initial_session_players.duplicate(true))


func get_remote_player(peer_id: int) -> Node3D:
	return _remote_players.get(peer_id) as Node3D


func _process(delta: float) -> void:
	if _session == null or not _session.is_connected_to_host():
		return
	if _has_local_authoritative_target and is_instance_valid(_local_player):
		_local_player.global_position = _local_player.global_position.move_toward(
			_local_authoritative_target, POSITION_CORRECTION_SPEED * delta
		)
	for peer_id in _remote_snapshot_targets:
		var proxy := _remote_players.get(peer_id) as Node3D
		if is_instance_valid(proxy):
			var target: Vector3 = _remote_snapshot_targets[peer_id]
			proxy.global_position = proxy.global_position.move_toward(
				target, POSITION_CORRECTION_SPEED * delta
			)


func _sync_roster() -> void:
	if _session == null:
		_clear_remote_players()
		return
	if not is_instance_valid(_local_player):
		_local_player = get_tree().get_first_node_in_group("player") as Node3D
	if _session.is_host():
		if is_instance_valid(_local_player):
			_session.bind_peer_player(CoopSessionService.SERVER_PEER_ID, _local_player)
		for peer_id in _session.get_remote_peer_ids():
			_spawn_remote_player(peer_id)
	elif _session.is_connected_to_host():
		_ensure_host_proxy()
	else:
		_clear_remote_players()


func _spawn_remote_player(peer_id: int) -> void:
	if not _session.is_host() or _remote_players.has(peer_id):
		return
	var proxy := _create_proxy(peer_id)
	if proxy == null:
		return
	_remote_players[peer_id] = proxy
	if not _session.bind_peer_player(peer_id, proxy):
		_remote_players.erase(peer_id)
		proxy.queue_free()


func _ensure_host_proxy() -> void:
	if _remote_players.has(CoopSessionService.SERVER_PEER_ID):
		return
	var host_proxy := _create_proxy(CoopSessionService.SERVER_PEER_ID)
	if host_proxy != null:
		_remote_players[CoopSessionService.SERVER_PEER_ID] = host_proxy


func _create_proxy(peer_id: int) -> Node3D:
	if not is_instance_valid(_world_root):
		return null
	var proxy: Node3D
	if _session.is_host() and peer_id != CoopSessionService.SERVER_PEER_ID:
		var host_body := CharacterBody3D.new()
		host_body.collision_layer = 2
		host_body.collision_mask = 1 | 4 | 8 | 16
		host_body.floor_snap_length = 0.3
		proxy = host_body
	else:
		proxy = Node3D.new()
	proxy.name = "CoopPeerAvatar_%d" % peer_id
	proxy.set_meta("coop_peer_id", peer_id)
	proxy.add_to_group("coop_remote_player")
	if proxy is CharacterBody3D:
		var collision := CollisionShape3D.new()
		collision.name = "CollisionShape3D"
		var capsule_shape := CapsuleShape3D.new()
		capsule_shape.radius = 0.35
		capsule_shape.height = 1.8
		collision.shape = capsule_shape
		collision.position.y = 0.9
		proxy.add_child(collision)
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = "PlaceholderBody"
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.35
	capsule.height = 1.7
	mesh_instance.mesh = capsule
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.18, 0.55, 0.86)
	material.roughness = 0.8
	mesh_instance.material_override = material
	mesh_instance.position.y = 0.85
	proxy.add_child(mesh_instance)
	_world_root.add_child(proxy)
	var spawn_origin := (
		_local_player.global_position if is_instance_valid(_local_player) else Vector3.ZERO
	)
	proxy.global_position = spawn_origin + Vector3(1.5, 0.0, 0.0)
	return proxy


func _remove_remote_player(peer_id: int) -> void:
	var proxy := _remote_players.get(peer_id) as Node3D
	_remote_players.erase(peer_id)
	_remote_snapshot_targets.erase(peer_id)
	if is_instance_valid(proxy):
		proxy.queue_free()


func _clear_remote_players() -> void:
	for peer_id in _remote_players.keys():
		_remove_remote_player(int(peer_id))
	_remote_snapshot_targets.clear()
	_has_local_authoritative_target = false


func _on_session_state_changed(_state: int) -> void:
	_sync_roster()


func _on_remote_peer_joined(peer_id: int) -> void:
	_spawn_remote_player(peer_id)


func _on_remote_peer_left(peer_id: int) -> void:
	_remove_remote_player(peer_id)


func _on_initial_session_state_received(players: Array) -> void:
	if _session.is_host():
		return
	var present_remote_peers: Dictionary = {}
	for player_state in players:
		var peer_id := int(player_state["peer_id"])
		var position: Vector3 = player_state["position"]
		if peer_id == _session.get_local_peer_id():
			_local_authoritative_target = position
			_has_local_authoritative_target = true
			continue
		present_remote_peers[peer_id] = true
		var proxy := _remote_players.get(peer_id) as Node3D
		if not is_instance_valid(proxy):
			proxy = _create_proxy(peer_id)
			if proxy == null:
				continue
			_remote_players[peer_id] = proxy
		_remote_snapshot_targets[peer_id] = position
	for existing_peer_id in _remote_players.keys():
		if not present_remote_peers.has(existing_peer_id):
			_remove_remote_player(int(existing_peer_id))


func _on_player_snapshot_received(peer_id: int, position: Vector3, _sequence: int) -> void:
	if _session.is_host():
		return
	if peer_id == _session.get_local_peer_id():
		_local_authoritative_target = position
		_has_local_authoritative_target = true
		return
	if not _remote_players.has(peer_id):
		return
	_remote_snapshot_targets[peer_id] = position
