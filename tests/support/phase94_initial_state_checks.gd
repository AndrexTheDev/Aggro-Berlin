extends RefCounted


static func wait_for_initial_state(
	owner: Node, session: CoopSessionService, timeout_msec: int
) -> bool:
	var deadline := Time.get_ticks_msec() + timeout_msec
	while not session.initial_state_received and Time.get_ticks_msec() < deadline:
		await owner.get_tree().process_frame
	return session.initial_state_received


static func has_complete_two_peer_roster(session: CoopSessionService, peer_id: int) -> bool:
	var players := session.initial_session_players
	return (
		session.initial_state_received
		and players.size() == 2
		and int(players[0]["peer_id"]) == CoopSessionService.SERVER_PEER_ID
		and int(players[1]["peer_id"]) == peer_id
	)


static func invalid_payloads_are_rejected(session: CoopSessionService) -> Array[Dictionary]:
	var baseline: Array[Dictionary] = session.initial_session_players.duplicate(true)
	var local_peer_id := session.get_local_peer_id()
	var valid_roster := [
		{"peer_id": CoopSessionService.SERVER_PEER_ID, "position": Vector3.ZERO},
		{"peer_id": local_peer_id, "position": Vector3.RIGHT},
	]
	var results: Array[Dictionary] = []
	session._rpc_receive_initial_session_state(
		CoopSessionService.SESSION_STATE_PROTOCOL_VERSION,
		int(session._initial_state_sequence),
		valid_roster
	)
	(
		results
		. append(
			{
				"label": "initial_state_rejects_stale_sequence",
				"passed": _state_unchanged(session, baseline),
				"detail": "A stale join sequence must not replace the accepted session state",
			}
		)
	)
	session._rpc_receive_initial_session_state(
		CoopSessionService.SESSION_STATE_PROTOCOL_VERSION + 1, 100, valid_roster
	)
	(
		results
		. append(
			{
				"label": "initial_state_rejects_unknown_protocol",
				"passed": _state_unchanged(session, baseline),
				"detail":
				"Unknown initial-state protocol must not replace the accepted session state",
			}
		)
	)
	session._rpc_receive_initial_session_state(
		CoopSessionService.SESSION_STATE_PROTOCOL_VERSION,
		101,
		[{"peer_id": CoopSessionService.SERVER_PEER_ID, "position": Vector3.ZERO}]
	)
	(
		results
		. append(
			{
				"label": "initial_state_rejects_incomplete_roster",
				"passed": _state_unchanged(session, baseline),
				"detail": "A partial roster must not replace the accepted session state",
			}
		)
	)
	(
		session
		. _rpc_receive_initial_session_state(
			CoopSessionService.SESSION_STATE_PROTOCOL_VERSION,
			102,
			[
				{"peer_id": CoopSessionService.SERVER_PEER_ID, "position": Vector3.ZERO},
				{"peer_id": CoopSessionService.SERVER_PEER_ID, "position": Vector3.RIGHT},
			]
		)
	)
	(
		results
		. append(
			{
				"label": "initial_state_rejects_duplicate_peer_ids",
				"passed": _state_unchanged(session, baseline),
				"detail": "A duplicate peer entry must not replace the accepted session state",
			}
		)
	)
	(
		session
		. _rpc_receive_initial_session_state(
			CoopSessionService.SESSION_STATE_PROTOCOL_VERSION,
			102,
			[
				{"peer_id": CoopSessionService.SERVER_PEER_ID, "position": Vector3.ZERO},
				{"peer_id": local_peer_id, "position": Vector3(INF, 0.0, 0.0)},
			]
		)
	)
	(
		results
		. append(
			{
				"label": "initial_state_rejects_non_finite_position",
				"passed": _state_unchanged(session, baseline),
				"detail": "Non-finite player positions must not replace the accepted session state",
			}
		)
	)
	return results


static func disconnect_and_reconnect(
	owner: Node,
	host: CoopSessionService,
	client: CoopSessionService,
	host_roster: CoopPlayerRoster,
	previous_peer_id: int,
	port: int
) -> Dictionary:
	client.leave_session()
	var host_removed_peer := await _wait_for_host_peer_left(owner, host, previous_peer_id, 4000)
	var disconnect_clean := (
		host_removed_peer
		and not client.initial_state_received
		and client.initial_session_players.is_empty()
		and host.get_peer_mission_progress(previous_peer_id).is_empty()
		and host.get_bound_player(previous_peer_id) == null
		and host_roster.get_remote_player(previous_peer_id) == null
	)
	await owner.get_tree().process_frame
	var reconnect_result := client.join_direct("127.0.0.1", port)
	var reconnected := (
		reconnect_result == OK
		and await _wait_for_client_state(owner, client, CoopSessionService.State.CONNECTED, 6000)
	)
	var new_peer_id := client.get_local_peer_id()
	var host_registered := reconnected and await _wait_for_host_peer(host, new_peer_id, 6000)
	var initial_sync := await wait_for_initial_state(owner, client, 6000)
	var reconnect_clean := (
		host_registered
		and initial_sync
		and has_complete_two_peer_roster(client, new_peer_id)
		and is_instance_valid(host_roster.get_remote_player(new_peer_id))
		and host.get_peer_mission_progress(new_peer_id).is_empty()
		and host.get_bound_player(new_peer_id) == host_roster.get_remote_player(new_peer_id)
	)
	return {
		"peer_id": new_peer_id,
		"disconnect_clean": disconnect_clean,
		"reconnect_clean": reconnect_clean
	}


static func _wait_for_host_peer_left(
	owner: Node, host: CoopSessionService, peer_id: int, timeout_msec: int
) -> bool:
	var deadline := Time.get_ticks_msec() + timeout_msec
	while host.get_remote_peer_ids().has(peer_id) and Time.get_ticks_msec() < deadline:
		await owner.get_tree().process_frame
	return not host.get_remote_peer_ids().has(peer_id)


static func _wait_for_host_peer(host: CoopSessionService, peer_id: int, timeout_msec: int) -> bool:
	var deadline := Time.get_ticks_msec() + timeout_msec
	while not host.get_remote_peer_ids().has(peer_id) and Time.get_ticks_msec() < deadline:
		await host.get_tree().process_frame
	return host.get_remote_peer_ids().has(peer_id)


static func _wait_for_client_state(
	owner: Node, client: CoopSessionService, state: int, timeout_msec: int
) -> bool:
	var deadline := Time.get_ticks_msec() + timeout_msec
	while client.get_state() != state and Time.get_ticks_msec() < deadline:
		await owner.get_tree().process_frame
	return client.get_state() == state


static func _state_unchanged(session: CoopSessionService, baseline: Array[Dictionary]) -> bool:
	return session.initial_state_received and session.initial_session_players == baseline
