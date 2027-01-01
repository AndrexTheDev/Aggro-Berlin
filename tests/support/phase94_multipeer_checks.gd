extends RefCounted


static func run_checks(
	owner: Node,
	host: CoopSessionService,
	existing_client: CoopSessionService,
	host_roster: CoopPlayerRoster,
	existing_client_roster: CoopPlayerRoster,
	existing_peer_id: int,
	port: int,
	profile_path: String
) -> Array[Dictionary]:
	var container := _make_client_container(owner)
	var client := CoopSessionService.new()
	client.name = "CoopSession"
	container.add_child(client)
	var local_player := Node3D.new()
	local_player.name = "SecondGuestPlayer"
	container.add_child(local_player)
	var roster := CoopPlayerRoster.new()
	roster.name = "SecondGuestRoster"
	container.add_child(roster)
	roster.setup(client, container, local_player)
	var joined := client.join_direct("127.0.0.1", port) == OK
	joined = joined and await _wait_for_connected(owner, client, 6000)
	var second_peer_id := client.get_local_peer_id()
	joined = joined and await _wait_for_host_peer(owner, host, second_peer_id, 6000)
	var peer_ids: Array[int] = [CoopSessionService.SERVER_PEER_ID, existing_peer_id, second_peer_id]
	var new_client_has_roster := await _wait_for_roster(owner, client, peer_ids, 6000)
	var existing_client_has_roster := await _wait_for_roster(owner, existing_client, peer_ids, 6000)
	var connected_peer_ids := host.get_remote_peer_ids()
	var host_had_two_guests := (
		joined and connected_peer_ids.size() == 2 and second_peer_id != existing_peer_id
	)
	var proxies_created := (
		is_instance_valid(host_roster.get_remote_player(second_peer_id))
		and is_instance_valid(existing_client_roster.get_remote_player(second_peer_id))
		and is_instance_valid(roster.get_remote_player(existing_peer_id))
		and is_instance_valid(roster.get_remote_player(CoopSessionService.SERVER_PEER_ID))
	)
	var second_slot_assigned := host.guest_profile_slots.assign(second_peer_id, 2, profile_path)
	var occupied_slot_rejected := not host.guest_profile_slots.assign(
		second_peer_id, 1, profile_path
	)
	var client_assignment_rejected := not client.guest_profile_slots.assign(
		second_peer_id, 3, profile_path
	)
	client.leave_session()
	var second_peer_removed := await _wait_for_peer_left(owner, host, second_peer_id, 6000)
	var remaining_roster_refreshed := await _wait_for_roster(
		owner, existing_client, [CoopSessionService.SERVER_PEER_ID, existing_peer_id], 6000
	)
	var stale_proxy_removed := existing_client_roster.get_remote_player(second_peer_id) == null
	container.queue_free()
	return [
		{
			"label": "host_accepts_two_simultaneous_guest_connections",
			"passed": host_had_two_guests,
			"detail":
			(
				"joined=%s host_peers=%s second_peer=%d first_peer=%d"
				% [str(joined), str(connected_peer_ids), second_peer_id, existing_peer_id]
			),
		},
		{
			"label": "third_peer_join_refreshes_all_complete_rosters",
			"passed": new_client_has_roster and existing_client_has_roster and proxies_created,
			"detail":
			(
				"new=%s existing=%s proxies=%s roster_new=%s roster_existing=%s"
				% [
					str(new_client_has_roster),
					str(existing_client_has_roster),
					str(proxies_created),
					str(client.initial_session_players),
					str(existing_client.initial_session_players),
				]
			),
		},
		{
			"label": "simultaneous_guests_get_distinct_host_selected_slots",
			"passed":
			second_slot_assigned and occupied_slot_rejected and client_assignment_rejected,
			"detail":
			"A second active guest must use a free slot; clients cannot claim either slot",
		},
		{
			"label": "disconnect_refreshes_roster_and_removes_proxy",
			"passed": second_peer_removed and remaining_roster_refreshed and stale_proxy_removed,
			"detail": "Remaining clients must remove a disconnected guest from roster and visuals",
		},
	]


static func mission_bound_trigger_checks(
	owner: Node, host: CoopSessionService, client: CoopSessionService
) -> Array[Dictionary]:
	var mission_system := owner.get_node("/root/Missions") as MissionSystem
	var mission_id := MissionSystem.COOP_MISSION_BOARD_MISSION_ID
	var trigger_id := "phase94_mission_bound_trigger"
	var trigger_position := Vector3.ZERO
	var trigger_radius := 4.0
	var trigger_results: Array[Dictionary] = []
	var result_callback := func(_peer_id: int, received_id: String, accepted: bool) -> void:
		trigger_results.append({"trigger_id": received_id, "accepted": accepted})
	client.mission_trigger_result.connect(result_callback)
	var registered := host.register_mission_trigger(
		trigger_id, trigger_position, trigger_radius, mission_id
	)
	var mission_started := mission_system.start_coop_mission(mission_id)
	var host_busy := not mission_system.can_accept_mission(mission_id)
	await _wait_real_msec(CoopSessionService.MISSION_TRIGGER_REQUEST_COOLDOWN_MSEC + 50)
	var busy_request_queued := client.request_mission_trigger(trigger_id)
	var busy_result_received := await _wait_for_trigger_result(owner, trigger_results, 1, 4000)
	var busy_result_rejected := (
		trigger_results.size() >= 1
		and str(trigger_results[0].get("trigger_id", "")) == trigger_id
		and not bool(trigger_results[0].get("accepted", true))
		and not host.has_peer_accepted_mission(client.get_local_peer_id(), trigger_id)
	)
	mission_system.abort_mission()
	await _wait_real_msec(CoopSessionService.MISSION_TRIGGER_REQUEST_COOLDOWN_MSEC + 50)
	var available_request_queued := client.request_mission_trigger(trigger_id)
	var available_result_received := await _wait_for_trigger_result(owner, trigger_results, 2, 4000)
	var available_result_accepted := (
		trigger_results.size() >= 2
		and str(trigger_results[1].get("trigger_id", "")) == trigger_id
		and bool(trigger_results[1].get("accepted", false))
		and host.has_peer_accepted_mission(client.get_local_peer_id(), trigger_id)
	)
	client.mission_trigger_result.disconnect(result_callback)
	return [
		{
			"label": "mission_bound_trigger_registered",
			"passed": registered,
			"detail": "The host may bind a shared trigger to a known catalog mission",
		},
		{
			"label": "host_rejects_mission_start_while_busy",
			"passed":
			(
				mission_started
				and host_busy
				and busy_request_queued
				and busy_result_received
				and busy_result_rejected
			),
			"detail": "Busy host rejects without consuming guest trigger progress",
		},
		{
			"label": "host_accepts_available_mission_start",
			"passed":
			(
				mission_system.can_accept_mission(mission_id)
				and available_request_queued
				and available_result_received
				and available_result_accepted
			),
			"detail": "Trigger is accepted after the host catalog mission becomes available",
		},
	]


static func _wait_for_trigger_result(
	owner: Node, results: Array[Dictionary], expected_count: int, timeout_msec: int
) -> bool:
	var deadline := Time.get_ticks_msec() + timeout_msec
	while results.size() < expected_count and Time.get_ticks_msec() < deadline:
		await owner.get_tree().process_frame
	return results.size() >= expected_count


static func _wait_real_msec(duration_msec: int) -> void:
	var deadline := Time.get_ticks_msec() + duration_msec
	while Time.get_ticks_msec() < deadline:
		await Engine.get_main_loop().process_frame


static func _make_client_container(owner: Node) -> Node3D:
	var container := Node3D.new()
	container.name = "SecondGuestClientWorld"
	owner.add_child(container)
	owner.get_tree().set_multiplayer(SceneMultiplayer.new(), container.get_path())
	return container


static func _wait_for_connected(owner: Node, client: CoopSessionService, timeout_msec: int) -> bool:
	var deadline := Time.get_ticks_msec() + timeout_msec
	while (
		client.get_state() != CoopSessionService.State.CONNECTED
		and Time.get_ticks_msec() < deadline
	):
		await owner.get_tree().process_frame
	return client.is_connected_to_host()


static func _wait_for_host_peer(
	owner: Node, host: CoopSessionService, peer_id: int, timeout_msec: int
) -> bool:
	var deadline := Time.get_ticks_msec() + timeout_msec
	while not host.get_remote_peer_ids().has(peer_id) and Time.get_ticks_msec() < deadline:
		await owner.get_tree().process_frame
	return host.get_remote_peer_ids().has(peer_id)


static func _wait_for_peer_left(
	owner: Node, host: CoopSessionService, peer_id: int, timeout_msec: int
) -> bool:
	var deadline := Time.get_ticks_msec() + timeout_msec
	while host.get_remote_peer_ids().has(peer_id) and Time.get_ticks_msec() < deadline:
		await owner.get_tree().process_frame
	return not host.get_remote_peer_ids().has(peer_id)


static func _wait_for_roster(
	owner: Node, session: CoopSessionService, expected_peer_ids: Array[int], timeout_msec: int
) -> bool:
	var deadline := Time.get_ticks_msec() + timeout_msec
	while Time.get_ticks_msec() < deadline:
		if _has_peer_ids(session.initial_session_players, expected_peer_ids):
			return true
		await owner.get_tree().process_frame
	return _has_peer_ids(session.initial_session_players, expected_peer_ids)


static func _has_peer_ids(players: Array[Dictionary], expected_peer_ids: Array[int]) -> bool:
	if not players.size() == expected_peer_ids.size():
		return false
	var actual_peer_ids: Dictionary = {}
	for player in players:
		actual_peer_ids[int(player.get("peer_id", 0))] = true
	for peer_id in expected_peer_ids:
		if not actual_peer_ids.has(peer_id):
			return false
	return true
