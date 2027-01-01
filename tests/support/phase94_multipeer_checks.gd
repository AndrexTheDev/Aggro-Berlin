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
	var completion_trigger_id := MissionSystem.COOP_MISSION_COMPLETION_TRIGGER_ID
	var trigger_position := Vector3.ZERO
	var trigger_radius := 4.0
	var trigger_results: Array[Dictionary] = []
	var completion_results: Array[Dictionary] = []
	var result_callback := func(_peer_id: int, received_id: String, accepted: bool) -> void:
		trigger_results.append({"trigger_id": received_id, "accepted": accepted})
	var completion_callback := func(
		peer_id: int, received_mission_id: String, cash: int, reward: Dictionary
	) -> void:
		var completion_result := {
			"peer_id": peer_id,
			"mission_id": received_mission_id,
			"cash": cash,
			"reward": reward.duplicate(true),
		}
		completion_results.append(completion_result)
	client.mission_trigger_result.connect(result_callback)
	client.mission_completion_result.connect(completion_callback)
	var registered := host.register_mission_trigger(
		trigger_id, trigger_position, trigger_radius, mission_id, "", false
	)
	var mission_data := mission_system._find_mission(mission_id)
	var route: Array = mission_data.get("route", [])
	var completion_position: Vector3 = (
		route.back() if not route.is_empty() else mission_data.get("pos", Vector3.ZERO)
	)
	var completion_radius := float(mission_data.get("radius", 0.0))
	var completion_authority_callback := func(
		peer_id: int, received_trigger_id: String, accepted: bool
	) -> void:
		if accepted and received_trigger_id == completion_trigger_id:
			var authoritative_reward: Dictionary = mission_data.get("reward", {})
			host._resolve_mission_completion(
				peer_id, mission_id, int(mission_data.get("cash", 200)), authoritative_reward
			)
	host.mission_trigger_resolved.connect(completion_authority_callback)
	var host_completion_callback := func(
		_peer_id: int, received_mission_id: String, _cash: int, _reward: Dictionary
	) -> void:
		if mission_system.get_active_id() == received_mission_id:
			mission_system._discard_coop_mission()
	host.mission_completion_result.connect(host_completion_callback)
	var route_triggers_registered := not route.is_empty()
	var previous_trigger_id := trigger_id
	for index in route.size():
		var route_trigger_id := (
			completion_trigger_id
			if index == route.size() - 1
			else mission_system._coop_route_trigger_id(index + 1)
		)
		var route_position: Vector3 = route[index]
		route_triggers_registered = (
			route_triggers_registered
			and host.register_mission_trigger(
				route_trigger_id,
				route_position,
				completion_radius,
				mission_id,
				previous_trigger_id,
				false
			)
		)
		previous_trigger_id = route_trigger_id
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
	var peer_id := client.get_local_peer_id()
	var coop_mission_started := mission_system.start_coop_mission(mission_id, peer_id)
	var host_player := host.get_bound_player(CoopSessionService.SERVER_PEER_ID)
	var guest_player := host.get_bound_player(peer_id)
	var original_host_position := host_player.global_position
	var original_guest_position := guest_player.global_position
	host_player.global_position = completion_position
	var host_without_start_rejected := (
		not host.request_mission_trigger(completion_trigger_id)
		and not host.has_peer_accepted_mission(
			CoopSessionService.SERVER_PEER_ID, completion_trigger_id
		)
	)
	var out_of_order_id := mission_system._coop_route_trigger_id(2)
	guest_player.global_position = route[1]
	await _wait_real_msec(CoopSessionService.MISSION_TRIGGER_REQUEST_COOLDOWN_MSEC + 50)
	var out_of_order_queued := client.request_mission_trigger(out_of_order_id)
	var out_of_order_result_received := await _wait_for_trigger_result(
		owner, trigger_results, 3, 4000
	)
	var out_of_order_rejected := (
		trigger_results.size() >= 3
		and str(trigger_results[2].get("trigger_id", "")) == out_of_order_id
		and not bool(trigger_results[2].get("accepted", true))
		and not host.has_peer_accepted_mission(peer_id, out_of_order_id)
	)
	var route_steps_accepted := true
	for index in 2:
		var route_trigger_id := mission_system._coop_route_trigger_id(index + 1)
		guest_player.global_position = route[index]
		await _wait_real_msec(CoopSessionService.MISSION_TRIGGER_REQUEST_COOLDOWN_MSEC + 50)
		var route_request_queued := client.request_mission_trigger(route_trigger_id)
		var route_result_received := await _wait_for_trigger_result(
			owner, trigger_results, 4 + index, 4000
		)
		var route_result_accepted := (
			trigger_results.size() >= 4 + index
			and str(trigger_results[3 + index].get("trigger_id", "")) == route_trigger_id
			and bool(trigger_results[3 + index].get("accepted", false))
			and host.has_peer_accepted_mission(peer_id, route_trigger_id)
		)
		route_steps_accepted = (
			route_steps_accepted
			and route_request_queued
			and route_result_received
			and route_result_accepted
		)
	var profile_ids: Dictionary = host.get("_peer_profile_ids")
	var profile_paths: Dictionary = host.get("_peer_profile_paths")
	var profile_id := str(profile_ids.get(peer_id, ""))
	var profile_path := str(profile_paths.get(peer_id, ""))
	var profile_write_ok := (
		CoopProfileStore.is_valid_profile_id(profile_id)
		and not profile_path.is_empty()
		and bool(host.call("_persist_peer_profile", peer_id))
	)
	var loaded_profile := CoopProfileStore.load_profiles(profile_path) if profile_write_ok else {}
	var saved_profiles: Dictionary = loaded_profile.get("profiles", {})
	var saved_profile: Dictionary = saved_profiles.get(profile_id, {})
	var saved_triggers: Array = saved_profile.get("accepted_triggers", [])
	var ephemeral_mission_triggers_not_persisted := (
		profile_write_ok
		and not saved_triggers.has(trigger_id)
		and not saved_triggers.has(mission_system._coop_route_trigger_id(1))
		and not saved_triggers.has(mission_system._coop_route_trigger_id(2))
		and not saved_triggers.has(completion_trigger_id)
	)
	guest_player.global_position = completion_position + Vector3.RIGHT * (completion_radius + 2.0)
	await _wait_real_msec(CoopSessionService.MISSION_TRIGGER_REQUEST_COOLDOWN_MSEC + 50)
	var outside_completion_queued := client.request_mission_trigger(completion_trigger_id)
	var outside_result_received := await _wait_for_trigger_result(owner, trigger_results, 6, 4000)
	var outside_completion_rejected := (
		trigger_results.size() >= 6
		and str(trigger_results[5].get("trigger_id", "")) == completion_trigger_id
		and not bool(trigger_results[5].get("accepted", true))
		and not host.has_peer_accepted_mission(peer_id, completion_trigger_id)
	)
	await _wait_real_msec(CoopSessionService.MISSION_TRIGGER_REQUEST_COOLDOWN_MSEC + 50)
	guest_player.global_position = completion_position
	var host_money_before_guest_completion := Game.money
	var inside_completion_queued := client.request_mission_trigger(completion_trigger_id)
	var inside_result_received := await _wait_for_trigger_result(owner, trigger_results, 7, 4000)
	var completion_payload_received := await _wait_for_completion_result(
		owner, completion_results, 1, 4000
	)
	var inside_completion_accepted := (
		trigger_results.size() >= 7
		and str(trigger_results[6].get("trigger_id", "")) == completion_trigger_id
		and bool(trigger_results[6].get("accepted", false))
		and host.has_peer_accepted_mission(peer_id, completion_trigger_id)
	)
	var host_clears_without_guest_reward := (
		mission_system.get_active_id().is_empty()
		and Game.money == host_money_before_guest_completion
	)
	var host_reward_payload_is_peer_scoped: bool = (
		completion_payload_received
		and completion_results.size() == 1
		and int(completion_results[0].get("peer_id", 0)) == peer_id
		and str(completion_results[0].get("mission_id", "")) == mission_id
		and int(completion_results[0].get("cash", -1)) == int(mission_data.get("cash", 200))
		and completion_results[0].get("reward", {}) == mission_data.get("reward", {})
		and host_clears_without_guest_reward
	)
	var invalid_cash_rejected := not host._resolve_mission_completion(peer_id, mission_id, -1, {})
	var invalid_reward_rejected := not host._resolve_mission_completion(
		peer_id, mission_id, 100, {"scrap_metal": 10001}
	)
	client.rpc_mission_trigger_result(
		completion_trigger_id, true, mission_id, 100, {"scrap_metal": 10001}
	)
	var guest_rejected_malformed_reward := completion_results.size() == 1
	host_player.global_position = original_host_position
	guest_player.global_position = original_guest_position
	mission_system._discard_coop_mission()
	client.mission_trigger_result.disconnect(result_callback)
	client.mission_completion_result.disconnect(completion_callback)
	host.mission_trigger_resolved.disconnect(completion_authority_callback)
	host.mission_completion_result.disconnect(host_completion_callback)
	return [
		{
			"label": "mission_bound_trigger_registered",
			"passed": registered and route_triggers_registered,
			"detail":
			"The host binds ordered route stops to the catalog mission and its start trigger",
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
		{
			"label": "mission_completion_requires_per_peer_start",
			"passed":
			route_triggers_registered and coop_mission_started and host_without_start_rejected,
			"detail": "Host rejects completion for a peer that never accepted this mission",
		},
		{
			"label": "mission_route_progress_is_session_scoped",
			"passed": ephemeral_mission_triggers_not_persisted,
			"detail":
			"Accepted mission start and route triggers are not saved as permanent profile progress",
		},
		{
			"label": "host_sends_peer_scoped_reward_payload",
			"passed": inside_completion_accepted and host_reward_payload_is_peer_scoped,
			"detail": "Host sends catalog reward values only to the peer whose route was validated",
		},
		{
			"label": "malformed_mission_reward_payloads_are_rejected",
			"passed":
			invalid_cash_rejected and invalid_reward_rejected and guest_rejected_malformed_reward,
			"detail":
			"Host and guest reject out-of-range completion rewards without emitting a payout",
		},
		{
			"label": "host_validates_ordered_route_and_completion",
			"passed":
			(
				out_of_order_queued
				and out_of_order_result_received
				and out_of_order_rejected
				and route_steps_accepted
				and outside_completion_queued
				and outside_result_received
				and outside_completion_rejected
				and inside_completion_queued
				and inside_result_received
				and inside_completion_accepted
			),
			"detail":
			"Host requires each route stop in order and validates the final stop location",
		},
	]


static func _wait_for_completion_result(
	owner: Node, results: Array[Dictionary], expected_count: int, timeout_msec: int
) -> bool:
	var deadline := Time.get_ticks_msec() + timeout_msec
	while results.size() < expected_count and Time.get_ticks_msec() < deadline:
		await owner.get_tree().process_frame
	return results.size() >= expected_count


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
