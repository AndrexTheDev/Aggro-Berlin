class_name CoopSessionService
extends Node
## Phase 94 — direct ENet listen-host/client session lifecycle.
## Gameplay authority and replicated state are deliberately added in later slices.

signal state_changed(state: int)
signal remote_peer_joined(peer_id: int)
signal remote_peer_left(peer_id: int)
signal join_failed
signal host_lost

enum State { OFFLINE, HOSTING, CONNECTING, CONNECTED }

const MAX_REMOTE_PEERS := 1

var _state: State = State.OFFLINE
var _peer: MultiplayerPeer


func _ready() -> void:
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
	_set_state(State.CONNECTING)
	return OK


func leave_session() -> void:
	if _state == State.OFFLINE and _peer == null:
		return
	var previous_peer := _peer
	_peer = null
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	if previous_peer != null:
		previous_peer.close()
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


func _on_peer_connected(peer_id: int) -> void:
	if _state == State.HOSTING:
		remote_peer_joined.emit(peer_id)


func _on_peer_disconnected(peer_id: int) -> void:
	if _state == State.HOSTING:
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


func _set_state(next_state: State) -> void:
	if _state == next_state:
		return
	_state = next_state
	state_changed.emit(_state)


func _valid_port(port: int) -> bool:
	return port >= 1 and port <= 65535
