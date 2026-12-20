extends Node
## Phase 94 — direct two-peer ENet lifecycle and host-loss smoke test.

var _failures: Array[String] = []
var _session: CoopSessionService
var _host_joined_peer := 0
var _client_host_lost := false


func _ready() -> void:
	await get_tree().process_frame
	_session = get_node("/root/CoopSession") as CoopSessionService
	_check(
		"initial_offline",
		(
			_session.get_state() == CoopSessionService.State.OFFLINE
			and not _session.is_host()
			and _session.get_local_peer_id() == 0
		),
		"Fresh session service must remain offline"
	)
	_check(
		"invalid_host_port",
		_session.start_host(0) == ERR_INVALID_PARAMETER,
		"Host must reject invalid ports without leaving Offline"
	)

	var client_container := Node.new()
	client_container.name = "TestClientAPI"
	add_child(client_container)
	var client_api := SceneMultiplayer.new()
	get_tree().set_multiplayer(client_api, client_container.get_path())
	var client := CoopSessionService.new()
	client.name = "TestClientSession"
	client_container.add_child(client)
	_session.remote_peer_joined.connect(_on_host_peer_joined)
	client.host_lost.connect(_on_client_host_lost)

	var port := 20000 + (OS.get_process_id() % 40000)
	var host_result := _session.start_host(port)
	_check(
		"host_started",
		(
			host_result == OK
			and _session.get_state() == CoopSessionService.State.HOSTING
			and _session.is_host()
			and _session.get_local_peer_id() == 1
		),
		"Listen host must bind ENet and own server peer id 1"
	)
	if host_result == OK:
		var client_result := client.join_direct("127.0.0.1", port)
		_check(
			"client_join_started",
			client_result == OK and client.get_state() == CoopSessionService.State.CONNECTING,
			"Direct client must begin connecting to the listen host"
		)
		var connected := await _wait_for_client_state(
			client, CoopSessionService.State.CONNECTED, 6000
		)
		var client_peer_id := client.get_local_peer_id()
		var host_registered_peer := await _wait_for_host_peer(client_peer_id, 6000)
		var host_peers := _session.get_remote_peer_ids()
		_check(
			"client_connected_state",
			connected and client.get_state() == CoopSessionService.State.CONNECTED,
			"Client state must reach CONNECTED (state=%d)" % client.get_state()
		)
		_check(
			"client_transport_connected",
			client.is_connected_to_host(),
			"Client ENet transport must report connected (peer_id=%d)" % client_peer_id
		)
		_check(
			"client_peer_id",
			client_peer_id > 1,
			"Client must have a non-server peer ID (actual=%d)" % client_peer_id
		)
		_check(
			"host_peer_list",
			host_registered_peer and host_peers.has(client_peer_id),
			"Host peer list %s must include client ID %d" % [str(host_peers), client_peer_id]
		)
		_check(
			"host_join_signal",
			_host_joined_peer == client_peer_id,
			"Host join signal ID %d must equal client ID %d" % [_host_joined_peer, client_peer_id]
		)
		_session.leave_session()
		var client_closed := await _wait_for_client_state(
			client, CoopSessionService.State.OFFLINE, 6000
		)
		_check(
			"client_offline_after_host_loss",
			client_closed,
			"Guest must return to Offline after host departure (state=%d)" % client.get_state()
		)
		_check(
			"host_loss_signal",
			_client_host_lost,
			"Guest must receive the host_lost signal before leaving the session"
		)
	else:
		client.leave_session()
		_session.leave_session()

	_session.leave_session()
	_check(
		"host_leave_restores_offline",
		(
			_session.get_state() == CoopSessionService.State.OFFLINE
			and not _session.is_host()
			and _session.get_local_peer_id() == 0
			and _session.multiplayer.multiplayer_peer is OfflineMultiplayerPeer
		),
		"Leaving must close ENet and restore OfflineMultiplayerPeer"
	)
	client.leave_session()
	_check(
		"leave_idempotent",
		client.get_state() == CoopSessionService.State.OFFLINE,
		"Leaving an already offline session must be harmless"
	)
	if _failures.is_empty():
		print("[P94] PASS — direct host/client connection, peer identity and host-loss cleanup")
	else:
		print("[P94] FAIL — %d errors: %s" % [_failures.size(), "; ".join(_failures)])
	get_tree().quit(0 if _failures.is_empty() else 1)


func _wait_for_client_state(
	client: CoopSessionService, expected_state: int, timeout_msec: int
) -> bool:
	var deadline := Time.get_ticks_msec() + timeout_msec
	while client.get_state() != expected_state and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	return client.get_state() == expected_state


func _wait_for_host_peer(peer_id: int, timeout_msec: int) -> bool:
	var deadline := Time.get_ticks_msec() + timeout_msec
	while not _session.get_remote_peer_ids().has(peer_id) and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	return _session.get_remote_peer_ids().has(peer_id)


func _on_host_peer_joined(peer_id: int) -> void:
	_host_joined_peer = peer_id


func _on_client_host_lost() -> void:
	_client_host_lost = true


func _check(label: String, condition: bool, detail: String) -> void:
	if condition:
		return
	_failures.append("%s: %s" % [label, detail])
	print("[P94] FAIL: %s — %s" % [label, detail])
