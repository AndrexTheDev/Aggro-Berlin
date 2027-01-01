extends RefCounted


static func make_world_player(world_root: Node3D, player_name: String, position: Vector3) -> Node3D:
	var player := Node3D.new()
	player.name = player_name
	world_root.add_child(player)
	player.global_position = position
	return player


static func lobby_surface_checks(owner: Node) -> Array[Dictionary]:
	var lobby := owner.get_node_or_null("/root/CoopLobby")
	if not lobby is CanvasLayer:
		return [
			{
				"label": "coop_lobby_autoload_available",
				"passed": false,
				"detail": "The in-game co-op lobby must be available as a UI autoload",
			}
		]
	var panel := lobby.get("_root") as Control
	if panel == null:
		return [
			{
				"label": "coop_lobby_autoload_available",
				"passed": false,
				"detail": "The in-game co-op lobby must build its panel before the test runs",
			}
		]
	lobby.call("_set_panel_visible", true)
	var opens_and_blocks := panel.visible and Game.coop_lobby_active and Game.input_blocked()
	lobby.call("_set_panel_visible", false)
	var closes_and_unblocks := (
		not panel.visible and not Game.coop_lobby_active and not Game.input_blocked()
	)
	return [
		{
			"label": "coop_lobby_autoload_available",
			"passed": panel != null,
			"detail": "The in-game co-op lobby must be available as a UI autoload",
		},
		{
			"label": "coop_lobby_modal_input_lock",
			"passed": opens_and_blocks and closes_and_unblocks,
			"detail": "Opening the lobby must block gameplay; closing it restores gameplay input",
		},
	]


static func mission_board_hud_checks(owner: Node) -> Array[Dictionary]:
	var mission_system := owner.get_node_or_null("/root/Missions") as MissionSystem
	if mission_system == null:
		return [
			{
				"label": "coop_mission_board_hud_available",
				"passed": false,
				"detail": "The production MissionSystem autoload must host the co-op board display",
			}
		]
	var mission_id := MissionSystem.COOP_MISSION_BOARD_MISSION_ID
	var mission_title := str(mission_system._find_mission(mission_id).get("title", ""))
	var idle_at_test_start := mission_system.get_active_id().is_empty()
	if not idle_at_test_start:
		return [
			{
				"label": "coop_mission_board_starts_catalog_mission",
				"passed": false,
				"detail":
				"The mission board check requires the production mission system to start idle",
			}
		]
	mission_system._on_coop_trigger_result(2, "coop_mission_board_safehouse", true)
	var guest_started_mission := mission_system.get_active_id() == mission_id
	var status := mission_system.get_coop_board_status()
	var objective_label := mission_system.get("_objective_label") as Label
	var guest_result_reaches_hud := (
		status == ("Auftrag gestartet: %s (Host)" % mission_title)
		and objective_label != null
		and objective_label.text.contains(status)
	)
	if guest_started_mission:
		mission_system.abort_mission()
	mission_system._on_coop_trigger_resolved(2, "coop_mission_board_safehouse", true)
	var host_started_mission := mission_system.get_active_id() == mission_id
	var host_result_reaches_hud := (
		(
			mission_system.get_coop_board_status()
			== ("Auftrag gestartet: %s (Gastpeer 2)" % mission_title)
		)
		and objective_label != null
		and objective_label.text.contains(mission_system.get_coop_board_status())
	)
	var money_before_completion := Game.money
	mission_system._on_coop_trigger_result(2, "coop_complete_berlin_route", false)
	var rejection_waits_for_host := (
		mission_system.get_active_id() == mission_id
		and Game.money == money_before_completion
		and mission_system.get_coop_board_status() == "Abschluss vom Host abgelehnt (Host)"
	)
	var host_cash_reward := 123
	var host_component_reward := {"gear": 2}
	var gear_before_completion := int(Game.components.get("gear", 0))
	mission_system._on_coop_mission_completion_result(
		2, mission_id, host_cash_reward, host_component_reward
	)
	var accepted_completion_awards_locally := (
		mission_system.get_active_id().is_empty()
		and mission_system.completed.has(mission_id)
		and Game.money == money_before_completion + host_cash_reward
		and int(Game.components.get("gear", 0)) == gear_before_completion + 2
	)
	mission_system._on_coop_trigger_resolved(2, "coop_mission_board_safehouse", false)
	var rejected_without_start := (
		mission_system.get_active_id().is_empty()
		and mission_system.get_coop_board_status() == "Auftragstafel abgelehnt (Gastpeer 2)"
	)
	mission_system._on_coop_trigger_result(2, "not_the_mission_board", false)
	var unrelated_trigger_ignored := (
		mission_system.get_coop_board_status() == "Auftragstafel abgelehnt (Gastpeer 2)"
	)
	mission_system._on_coop_session_state_changed(CoopSessionService.State.OFFLINE)
	return [
		{
			"label": "coop_mission_board_starts_catalog_mission",
			"passed": guest_started_mission and host_started_mission and rejected_without_start,
			"detail":
			"Host and guest accepted results start the selected catalog mission; rejection starts none",
		},
		{
			"label": "coop_mission_completion_waits_for_host",
			"passed": rejection_waits_for_host and accepted_completion_awards_locally,
			"detail":
			"Only a confirmed host completion awards local progress and clears the active mission",
		},
		{
			"label": "coop_mission_board_hud_available",
			"passed":
			guest_result_reaches_hud and host_result_reaches_hud and unrelated_trigger_ignored,
			"detail":
			"Host and guest results update the objective HUD and ignore unrelated trigger IDs",
		},
	]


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


static func profile_slot_assignment_checks(
	host: CoopSessionService,
	client: CoopSessionService,
	peer_id: int,
	slot_index: int,
	path: String
) -> Array[Dictionary]:
	var assignment_events: Array[Vector2i] = []
	var assignment_callback := func(assigned_peer_id: int, assigned_slot: int) -> void:
		assignment_events.append(Vector2i(assigned_peer_id, assigned_slot))
	host.guest_profile_slot_assigned.connect(assignment_callback)
	var assigned := host.guest_profile_slots.assign(peer_id, slot_index, path)
	var same_slot_is_idempotent := host.guest_profile_slots.assign(peer_id, slot_index, path)
	host.guest_profile_slot_assigned.disconnect(assignment_callback)
	var assignment_signal_once := assignment_events == [Vector2i(peer_id, slot_index)]
	var invalid_slots_rejected := (
		not host.guest_profile_slots.assign(peer_id, 0, path)
		and not host.guest_profile_slots.assign(
			peer_id, CoopSessionService.GUEST_PROFILE_SLOT_COUNT + 1, path
		)
	)
	var same_session_reassignment_rejected := not host.guest_profile_slots.assign(
		peer_id, slot_index + 1, path
	)
	var occupied_peer_id := peer_id + 1000
	var assigned_profile_id := "guest-slot-%02d" % slot_index
	host._peer_profile_ids[occupied_peer_id] = assigned_profile_id
	var duplicate_slot_rejected := not host.guest_profile_slots.assign(
		occupied_peer_id, slot_index, path
	)
	host._peer_profile_ids.erase(occupied_peer_id)
	var available_slots: Array[int] = host.guest_profile_slots.get_available_slots()
	var slot_is_available := not available_slots.has(slot_index)
	return [
		{
			"label": "host_assigns_valid_guest_slot",
			"passed":
			(
				assigned
				and same_slot_is_idempotent
				and assignment_signal_once
				and invalid_slots_rejected
				and same_session_reassignment_rejected
			),
			"detail":
			"Host accepts one valid slot and rejects invalid or same-session reassignment",
		},
		{
			"label": "occupied_guest_slot_cannot_be_assigned_twice",
			"passed": duplicate_slot_rejected and slot_is_available,
			"detail": "Host availability reflects occupancy and rejects a second active binding",
		},
		{
			"label": "guest_cannot_assign_host_profile_slot",
			"passed":
			(
				not client.guest_profile_slots.assign(peer_id, slot_index, path)
				and client.guest_profile_slots.get_available_slots().is_empty()
			),
			"detail": "Clients must not select or inspect host-managed persistent profile slots",
		},
	]


static func profile_storage_checks(path: String) -> Array[Dictionary]:
	var absolute_path := ProjectSettings.globalize_path(path)
	DirAccess.remove_absolute(absolute_path)
	DirAccess.remove_absolute(absolute_path + ".tmp")
	var results: Array[Dictionary] = []
	var first_saved := CoopProfileStore.save_peer_progress("guest-slot-a", ["trigger_one"], path)
	var second_saved := CoopProfileStore.save_peer_progress(
		"guest-slot-b", ["trigger_two", "trigger_three"], path
	)
	var loaded := CoopProfileStore.load_profiles(path)
	var profiles: Dictionary = loaded.get("profiles", {})
	(
		results
		. append(
			{
				"label": "coop_save_round_trip_and_profile_isolation",
				"passed":
				(
					first_saved
					and second_saved
					and bool(loaded.get("ok", false))
					and (
						profiles.get("guest-slot-a", {}).get("accepted_triggers", [])
						== ["trigger_one"]
					)
					and (
						profiles.get("guest-slot-b", {}).get("accepted_triggers", [])
						== ["trigger_two", "trigger_three"]
					)
				),
				"detail":
				"Host co-op profiles must persist independently in the separate versioned file",
			}
		)
	)
	(
		results
		. append(
			{
				"label": "coop_save_rejects_invalid_ids_and_duplicate_triggers",
				"passed":
				(
					not CoopProfileStore.save_peer_progress("guest slot", ["trigger_one"], path)
					and not CoopProfileStore.save_peer_progress(
						"guest-slot-a", ["trigger_one", "trigger_one"], path
					)
				),
				"detail": "Invalid profile IDs and duplicate accepted trigger IDs must be rejected",
			}
		)
	)
	var corrupt_path := path + ".corrupt"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(corrupt_path))
	var corrupt_file := FileAccess.open(corrupt_path, FileAccess.WRITE)
	if corrupt_file != null:
		corrupt_file.store_string("not-a-coop-save")
		corrupt_file.close()
	var corrupt_bytes := FileAccess.get_file_as_bytes(corrupt_path)
	var corrupt_save_rejected := not CoopProfileStore.save_peer_progress(
		"guest-slot-c", ["trigger_four"], corrupt_path
	)
	(
		results
		. append(
			{
				"label": "coop_save_preserves_corrupt_existing_file",
				"passed":
				(
					corrupt_save_rejected
					and FileAccess.get_file_as_bytes(corrupt_path) == corrupt_bytes
				),
				"detail":
				"Invalid prior data must not be silently overwritten by a new profile save",
			}
		)
	)
	(
		results
		. append(
			{
				"label": "coop_save_is_separate_from_single_player_save",
				"passed": CoopProfileStore.SAVE_PATH != "user://save.bin",
				"detail": "Co-op progress must never overwrite the existing single-player save",
			}
		)
	)
	DirAccess.remove_absolute(absolute_path)
	DirAccess.remove_absolute(absolute_path + ".tmp")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(corrupt_path))
	return results


static func disconnect_and_reconnect(
	owner: Node,
	host: CoopSessionService,
	client: CoopSessionService,
	host_roster: CoopPlayerRoster,
	previous_peer_id: int,
	port: int,
	slot_index: int,
	profile_path: String
) -> Dictionary:
	var mission_system := owner.get_node_or_null("/root/Missions") as MissionSystem
	var mission_id := MissionSystem.COOP_MISSION_BOARD_MISSION_ID
	var mission_started_before_disconnect := (
		mission_system != null and mission_system.start_coop_mission(mission_id, previous_peer_id)
	)
	var mission_left_callback := func(left_peer_id: int) -> void:
		if mission_system != null:
			mission_system._on_coop_remote_peer_left(left_peer_id)
	host.remote_peer_left.connect(mission_left_callback)
	client.leave_session()
	var host_removed_peer := await _wait_for_host_peer_left(owner, host, previous_peer_id, 4000)
	var mission_cleared_on_disconnect := (
		mission_system != null and mission_system.get_active_id().is_empty()
	)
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
	var profile_bound := host.guest_profile_slots.assign(new_peer_id, slot_index, profile_path)
	var initial_sync := await wait_for_initial_state(owner, client, 6000)
	var mission_start_trigger := MissionSystem.COOP_MISSION_BOARD_TRIGGER_ID
	var route_trigger_one := (
		mission_system._coop_route_trigger_id(1) if mission_system != null else ""
	)
	var route_trigger_two := (
		mission_system._coop_route_trigger_id(2) if mission_system != null else ""
	)
	var completion_trigger := MissionSystem.COOP_MISSION_COMPLETION_TRIGGER_ID
	var ephemeral_progress_was_cleared := (
		not host.has_peer_accepted_mission(new_peer_id, mission_start_trigger)
		and not host.has_peer_accepted_mission(new_peer_id, route_trigger_one)
		and not host.has_peer_accepted_mission(new_peer_id, route_trigger_two)
		and not host.has_peer_accepted_mission(new_peer_id, completion_trigger)
	)
	var reconnect_clean := (
		host_registered
		and profile_bound
		and initial_sync
		and has_complete_two_peer_roster(client, new_peer_id)
		and is_instance_valid(host_roster.get_remote_player(new_peer_id))
		and host.has_peer_accepted_mission(new_peer_id, "phase94_shared_trigger")
		and host.get_bound_player(new_peer_id) == host_roster.get_remote_player(new_peer_id)
		and ephemeral_progress_was_cleared
	)
	var retry_results: Array[Dictionary] = []
	var retry_callback := func(_peer_id: int, trigger_id: String, accepted: bool) -> void:
		retry_results.append({"trigger_id": trigger_id, "accepted": accepted})
	client.mission_trigger_result.connect(retry_callback)
	var retry_trigger_registered := host.register_mission_trigger(
		"phase94_mission_bound_trigger", Vector3.ZERO, 4.0, mission_id, "", false
	)
	var retry_player := host.get_bound_player(new_peer_id)
	if is_instance_valid(retry_player):
		retry_player.global_position = Vector3.ZERO
	var retry_request_queued := (
		host_registered
		and retry_trigger_registered
		and is_instance_valid(retry_player)
		and client.request_mission_trigger("phase94_mission_bound_trigger")
	)
	var retry_deadline := Time.get_ticks_msec() + 4000
	while retry_results.is_empty() and Time.get_ticks_msec() < retry_deadline:
		await owner.get_tree().process_frame
	var retry_trigger_accepted := (
		not retry_results.is_empty()
		and str(retry_results[0].get("trigger_id", "")) == "phase94_mission_bound_trigger"
		and bool(retry_results[0].get("accepted", false))
		and host.has_peer_accepted_mission(new_peer_id, "phase94_mission_bound_trigger")
	)
	var mission_retry_started := (
		retry_trigger_accepted
		and mission_system != null
		and mission_system.start_coop_mission(mission_id, new_peer_id)
	)
	if mission_retry_started and mission_system != null:
		mission_system._discard_coop_mission()
	client.mission_trigger_result.disconnect(retry_callback)
	host.remote_peer_left.disconnect(mission_left_callback)
	return {
		"peer_id": new_peer_id,
		"disconnect_clean": disconnect_clean,
		"reconnect_clean": reconnect_clean,
		"mission_disconnect_clean":
		mission_started_before_disconnect and mission_cleared_on_disconnect,
		"mission_retry_clean": retry_request_queued and mission_retry_started,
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
