extends Node
## Phase 94 — direct ENet connection and host-authoritative per-peer trigger test.

const ImpairmentMetrics = preload("res://tests/support/phase94_impairment_metrics.gd")
const InitialStateChecks = preload("res://tests/support/phase94_initial_state_checks.gd")
const MultiPeerChecks = preload("res://tests/support/phase94_multipeer_checks.gd")

var _failures: Array[String] = []
var _session_autoload: CoopSessionService
var _host: CoopSessionService
var _client: CoopSessionService
var _host_roster: CoopPlayerRoster
var _client_roster: CoopPlayerRoster
var _host_player: Node3D
var _client_player: Node3D
var _guest_player: Node3D
var _client_host_proxy: Node3D
var _host_joined_peer := 0
var _client_host_lost := false
var _client_trigger_results: Array[Dictionary] = []
var _test_profile_slot := 1
var _test_profile_path := ""


func _ready() -> void:
	await get_tree().process_frame
	_test_profile_path = "user://phase94_coop_%d.bin" % OS.get_process_id()
	for result in InitialStateChecks.profile_storage_checks(_test_profile_path):
		_check(result["label"], bool(result["passed"]), result["detail"])
	for result in InitialStateChecks.lobby_surface_checks(self):
		_check(result["label"], bool(result["passed"]), result["detail"])
	for result in InitialStateChecks.mission_board_hud_checks(self):
		_check(result["label"], bool(result["passed"]), result["detail"])
	_session_autoload = get_node("/root/CoopSession") as CoopSessionService
	_check(
		"autoload_offline",
		_session_autoload.get_state() == CoopSessionService.State.OFFLINE,
		"Production session autoload must not start networking by itself"
	)
	_check(
		"offline_controller_movement_not_networked",
		(
			PlayerController.submit_coop_movement_intent(_session_autoload, Vector3(1.0, 0.0, 0.0))
			== 0
		),
		"Controller movement helper must leave offline single-player networking untouched"
	)
	_check(
		"invalid_host_port",
		_session_autoload.start_host(0) == ERR_INVALID_PARAMETER,
		"Host must reject invalid ports without leaving Offline"
	)

	var host_container := _make_multiplayer_container("HostAPI")
	var client_container := _make_multiplayer_container("ClientAPI")
	_host = _make_session_node(host_container)
	_client = _make_session_node(client_container)
	_host.remote_peer_joined.connect(_on_host_peer_joined)
	_client.host_lost.connect(_on_client_host_lost)
	_client.mission_trigger_result.connect(_on_client_trigger_result)

	var configured_host_port := int(OS.get_environment("COOP_TEST_HOST_PORT"))
	var port := (
		configured_host_port if configured_host_port > 0 else 20000 + (OS.get_process_id() % 40000)
	)
	var host_result := _host.start_host(port)
	_check(
		"host_started",
		(
			host_result == OK
			and _host.get_state() == CoopSessionService.State.HOSTING
			and _host.is_host()
			and _host.get_local_peer_id() == CoopSessionService.SERVER_PEER_ID
		),
		"Listen host must bind ENet and own server peer ID 1"
	)
	if host_result != OK:
		_finish_and_quit()
		return
	var host_world := _host.get_parent() as Node3D
	_host_player = InitialStateChecks.make_world_player(
		host_world, "HostPlayer", Vector3(3.0, 0.0, 0.0)
	)
	_host_roster = CoopPlayerRoster.new()
	_host.get_parent().add_child(_host_roster)
	_host_roster.setup(_host, _host.get_parent() as Node3D, _host_player)

	var proxy_port := int(OS.get_environment("COOP_TEST_PROXY_PORT"))
	var client_port := proxy_port if proxy_port > 0 else port
	var client_result := _client.join_direct("127.0.0.1", client_port)
	_check(
		"client_join_started",
		client_result == OK and _client.get_state() == CoopSessionService.State.CONNECTING,
		"Direct client must begin connecting to the listen host"
	)
	var connected := await _wait_for_client_state(CoopSessionService.State.CONNECTED, 6000)
	var client_peer_id := _client.get_local_peer_id()
	var host_registered_peer := await _wait_for_host_peer(client_peer_id, 6000)
	var host_peers := _host.get_remote_peer_ids()
	_check(
		"two_peer_connection",
		(
			connected
			and _client.is_connected_to_host()
			and client_peer_id > CoopSessionService.SERVER_PEER_ID
			and host_registered_peer
			and host_peers.has(client_peer_id)
			and _host_joined_peer == client_peer_id
		),
		(
			"Host and guest must agree on the connected peer ID; peer=%d host_peers=%s callback=%d"
			% [client_peer_id, str(host_peers), _host_joined_peer]
		)
	)

	if connected and host_registered_peer:
		_check_initial_peer_player_bindings(client_peer_id)
		await _check_host_position_snapshot()
		await _check_authoritative_mission_trigger(client_peer_id)
		await _check_host_authoritative_movement()
		await _check_host_movement_modes_and_acceleration()
		await _check_host_collision_limited_movement()
		await _check_host_vertical_gravity()
		await _check_host_authoritative_jump()
		await _check_udp_transport_impairments()
		await _check_jittered_snapshot_delivery()
		for result in await MultiPeerChecks.run_checks(
			self,
			_host,
			_client,
			_host_roster,
			_client_roster,
			client_peer_id,
			port,
			_test_profile_path
		):
			_check(result["label"], bool(result["passed"]), result["detail"])
		var lifecycle := await InitialStateChecks.disconnect_and_reconnect(
			self,
			_host,
			_client,
			_host_roster,
			client_peer_id,
			port,
			_test_profile_slot,
			_test_profile_path
		)
		_check(
			"guest_disconnect_cleans_session_state",
			bool(lifecycle["disconnect_clean"]),
			"Disconnect must clear binding and initial-state cache"
		)
		_check(
			"guest_reconnect_gets_fresh_initial_state",
			bool(lifecycle["reconnect_clean"]),
			"Reconnect must receive a fresh two-peer snapshot and binding"
		)
		_check(
			"mission_owner_disconnect_clears_active_mission",
			bool(lifecycle["mission_disconnect_clean"]),
			"Host-side peer loss must discard only the co-op mission owned by that peer"
		)
		_check(
			"mission_owner_can_retry_after_reconnect",
			bool(lifecycle["mission_retry_clean"]),
			"Session-scoped mission triggers must allow a fresh start after reconnect"
		)
		client_peer_id = int(lifecycle["peer_id"])
	else:
		_check("mission_trigger_skipped", false, "Requires a registered direct ENet guest")

	_host.leave_session()
	var client_closed := await _wait_for_client_state(CoopSessionService.State.OFFLINE, 6000)
	_check(
		"host_loss_ends_session",
		client_closed and _client_host_lost,
		"Host departure must notify the guest and return it to Offline"
	)
	_check(
		"host_loss_clears_session_progress",
		(
			_host.get_peer_mission_progress(client_peer_id).is_empty()
			and _client.get_peer_mission_progress(client_peer_id).is_empty()
			and _host.get_bound_player(client_peer_id) == null
			and _host_roster.get_remote_player(client_peer_id) == null
		),
		"Host-loss cleanup must discard session progress and all peer-player bindings"
	)
	_finish_and_quit()


func _make_multiplayer_container(container_name: String) -> Node3D:
	var container := Node3D.new()
	container.name = container_name
	add_child(container)
	get_tree().set_multiplayer(SceneMultiplayer.new(), container.get_path())
	_add_test_floor(container)
	return container


func _add_test_floor(world_root: Node3D) -> void:
	var floor := StaticBody3D.new()
	floor.name = "TestFloor"
	floor.collision_layer = 1
	floor.collision_mask = 0
	floor.position.y = -0.1
	var floor_shape := CollisionShape3D.new()
	var floor_box := BoxShape3D.new()
	floor_box.size = Vector3(200.0, 0.2, 200.0)
	floor_shape.shape = floor_box
	floor.add_child(floor_shape)
	world_root.add_child(floor)


func _make_session_node(container: Node) -> CoopSessionService:
	var session := CoopSessionService.new()
	session.name = "CoopSession"
	container.add_child(session)
	return session


func _check_initial_peer_player_bindings(client_peer_id: int) -> void:
	_guest_player = _host_roster.get_remote_player(client_peer_id)
	_client_player = InitialStateChecks.make_world_player(
		_client.get_parent() as Node3D, "ClientPlayer", Vector3(-2.0, 0.0, 0.0)
	)
	_client_roster = CoopPlayerRoster.new()
	_client_roster.name = "CoopPlayerRoster"
	_client.get_parent().add_child(_client_roster)
	_client_roster.setup(_client, _client.get_parent() as Node3D, _client_player)
	_client_host_proxy = _client_roster.get_remote_player(CoopSessionService.SERVER_PEER_ID)
	_check(
		"roster_binds_host_player",
		_host.get_bound_player(CoopSessionService.SERVER_PEER_ID) == _host_player,
		"Host roster must bind its local session peer to its player node"
	)
	var guest_is_valid := is_instance_valid(_guest_player)
	_check(
		"roster_spawns_guest_character_body",
		guest_is_valid and _guest_player is CharacterBody3D,
		(
			"Host guest proxy must be a CharacterBody3D; guest=%s peers=%s"
			% [str(_guest_player), str(_host.get_remote_peer_ids())]
		)
	)
	if guest_is_valid:
		var guest_collision := (
			_guest_player.get_node_or_null("CollisionShape3D") as CollisionShape3D
		)
		_check(
			"roster_guest_has_capsule_collider",
			guest_collision != null and guest_collision.shape is CapsuleShape3D,
			"Host guest CharacterBody3D must carry its named Capsule collider"
		)
		_check(
			"roster_guest_bound_to_peer",
			_host.get_bound_player(client_peer_id) == _guest_player,
			"Host session must bind the spawned guest proxy to peer %d" % client_peer_id
		)
		_check(
			"roster_guest_in_remote_group",
			_guest_player.is_in_group("coop_remote_player"),
			"Host guest proxy must remain in the coop_remote_player group"
		)
	_check(
		"client_roster_spawns_host_proxy",
		(
			is_instance_valid(_client_host_proxy)
			and _client_host_proxy.is_in_group("coop_remote_player")
		),
		"Connected guest must have a remote host proxy for incoming snapshots"
	)
	_check(
		"client_cannot_bind_players",
		not _client.bind_peer_player(client_peer_id, _guest_player),
		"Only the host may establish peer-to-player bindings"
	)


func _check_host_position_snapshot() -> void:
	if not is_instance_valid(_client_host_proxy):
		_check("host_snapshot_proxy_available", false, "Client roster must create the host proxy")
		return
	var expected_position := Vector3(3.0, 0.0, 0.0)
	var snapshot_applied := await _wait_for_player_position(
		_client_host_proxy, expected_position, 3000
	)
	_check(
		"late_join_receives_complete_session_roster",
		(
			snapshot_applied
			and InitialStateChecks.has_complete_two_peer_roster(
				_client, _client.get_local_peer_id()
			)
			and _client.get_last_received_snapshot_sequence(CoopSessionService.SERVER_PEER_ID) > 0
		),
		"Guest must receive the current host position and complete two-peer session roster"
	)
	for result in InitialStateChecks.invalid_payloads_are_rejected(_client):
		_check(result["label"], bool(result["passed"]), result["detail"])
	var last_sequence := _client.get_last_received_snapshot_sequence(
		CoopSessionService.SERVER_PEER_ID
	)
	var position_before_stale_snapshot := _client_host_proxy.global_position
	_client.rpc_receive_player_snapshot(
		last_sequence, CoopSessionService.SERVER_PEER_ID, Vector3(99.0, 0.0, 0.0)
	)
	_check(
		"client_discards_stale_snapshot",
		_client_host_proxy.global_position == position_before_stale_snapshot,
		"Client must ignore snapshots at or below the last applied sequence"
	)
	_host_player.global_position = Vector3.ZERO
	await _wait_for_player_position(_client_host_proxy, Vector3.ZERO, 3000)


func _wait_for_player_position(player: Node3D, expected: Vector3, timeout_msec: int) -> bool:
	var deadline := Time.get_ticks_msec() + timeout_msec
	while (
		is_instance_valid(player)
		and player.global_position.distance_to(expected) > 0.05
		and Time.get_ticks_msec() < deadline
	):
		await get_tree().process_frame
	return is_instance_valid(player) and player.global_position.distance_to(expected) <= 0.05


func _check_authoritative_mission_trigger(client_peer_id: int) -> void:
	var trigger_id := "phase94_shared_trigger"
	var trigger_position := Vector3.ZERO
	var trigger_radius := 4.0
	for result in InitialStateChecks.profile_slot_assignment_checks(
		_host, _client, client_peer_id, _test_profile_slot, _test_profile_path
	):
		_check(result["label"], bool(result["passed"]), result["detail"])
	_guest_player.global_position = Vector3(20.0, 0.0, 0.0)
	_check(
		"trigger_registration",
		_host.register_mission_trigger(trigger_id, trigger_position, trigger_radius),
		"Host must register the shared trigger definition"
	)
	_check(
		"trigger_rejects_non_finite_radius",
		not _host.register_mission_trigger("invalid_radius", trigger_position, INF),
		"Host must reject non-finite trigger ranges"
	)
	_check(
		"host_rejects_invalid_mission_reward_payloads",
		(
			not _host._resolve_mission_completion(client_peer_id, "delivery_berlin_route", -1, {})
			and not _host._resolve_mission_completion(
				client_peer_id, "delivery_berlin_route", 100, {"gear": -1}
			)
		),
		"Host completion resolver must reject negative cash and negative component counts"
	)
	_check(
		"guest_starts_outside_trigger",
		_guest_player.global_position.distance_to(trigger_position) > trigger_radius,
		"Bound host-side guest player must start outside the trigger range"
	)
	_guest_player.global_position = Vector3(INF, 0.0, 0.0)
	_check(
		"guest_request_queued_with_invalid_position",
		_client.request_mission_trigger(trigger_id),
		"Connected guest should be able to submit a trigger ID"
	)
	await _wait_for_client_trigger_results(1, 4000)
	_check(
		"host_rejects_non_finite_player_position",
		_client_trigger_results.size() >= 1 and not bool(_client_trigger_results[0]["accepted"]),
		"Host must reject a bound player node with a non-finite position"
	)
	await _wait_real_msec(CoopSessionService.MISSION_TRIGGER_REQUEST_COOLDOWN_MSEC + 50)
	_guest_player.global_position = Vector3(20.0, 0.0, 0.0)
	_check(
		"guest_request_queued_outside",
		_client.request_mission_trigger(trigger_id),
		"Connected guest should be able to submit only the trigger ID"
	)
	await _wait_for_client_trigger_results(2, 4000)
	_check(
		"host_rejects_outside_guest",
		(
			_client_trigger_results.size() >= 2
			and not bool(_client_trigger_results[1]["accepted"])
			and not _host.has_peer_accepted_mission(client_peer_id, trigger_id)
		),
		"Host must reject guest while its trusted position is outside trigger range"
	)
	await _wait_real_msec(CoopSessionService.MISSION_TRIGGER_REQUEST_COOLDOWN_MSEC + 50)
	_guest_player.global_position = Vector3(1.0, 0.0, 0.0)
	_check(
		"guest_position_updated_by_host",
		_guest_player.global_position == Vector3(1.0, 0.0, 0.0),
		"Test host must update the bound guest player's host-owned position"
	)
	_check(
		"guest_request_queued_inside",
		_client.request_mission_trigger(trigger_id),
		"Guest should be able to request the shared trigger when in range"
	)
	await _wait_for_client_trigger_results(3, 4000)
	var guest_accepted := (
		_client_trigger_results.size() >= 3
		and bool(_client_trigger_results[2]["accepted"])
		and _host.has_peer_accepted_mission(client_peer_id, trigger_id)
		and not _host.has_peer_accepted_mission(CoopSessionService.SERVER_PEER_ID, trigger_id)
	)
	_check(
		"guest_progress_is_per_peer",
		guest_accepted,
		"Only the guest's session-scoped progression may change on guest acceptance"
	)

	_check(
		"host_accepts_own_trigger",
		(
			_host.request_mission_trigger(trigger_id)
			and _host.has_peer_accepted_mission(CoopSessionService.SERVER_PEER_ID, trigger_id)
			and _host.has_peer_accepted_mission(client_peer_id, trigger_id)
		),
		"The same shared-world trigger must remain available independently to the host"
	)
	await _wait_real_msec(CoopSessionService.MISSION_TRIGGER_REQUEST_COOLDOWN_MSEC + 50)
	_check(
		"duplicate_request_queued",
		_client.request_mission_trigger(trigger_id),
		"A repeated guest request should reach the host for duplicate rejection"
	)
	await _wait_for_client_trigger_results(4, 4000)
	_check(
		"duplicate_request_rejected",
		(
			_client_trigger_results.size() >= 4
			and not bool(_client_trigger_results[3]["accepted"])
			and _host.get_peer_mission_progress(client_peer_id).size() == 1
		),
		"Host must reject duplicate acceptance without mutating per-player progress"
	)

	for result in await MultiPeerChecks.mission_bound_trigger_checks(self, _host, _client):
		_check(result["label"], bool(result["passed"]), result["detail"])


func _check_host_authoritative_movement() -> void:
	var start_position := _guest_player.global_position
	var local_start_distance := _client_player.global_position.distance_to(start_position)
	var first_sequence := PlayerController.submit_coop_movement_intent(
		_client, Vector3(1.0, 0.0, 0.0)
	)
	_check(
		"movement_intent_queued",
		first_sequence > 0,
		"Connected guest may submit a bounded movement intent"
	)
	_check(
		"client_movement_rate_limited",
		PlayerController.submit_coop_movement_intent(_client, Vector3(-1.0, 0.0, 0.0)) == 0,
		"Client API must pace movement inputs to its configured send interval"
	)
	_check(
		"client_rejects_out_of_bounds_intent",
		PlayerController.submit_coop_movement_intent(_client, Vector3(INF, 0.0, 0.0)) == 0,
		"Client API must reject non-finite movement intent values"
	)

	await _wait_real_msec(CoopSessionService.MOVEMENT_INPUT_INTERVAL_MSEC + 20)
	_client.rpc_submit_movement_input.rpc_id(
		CoopSessionService.SERVER_PEER_ID,
		first_sequence,
		Vector2.LEFT,
		false,
		CoopSessionService.MovementMode.WALK
	)
	await _wait_real_msec(120)
	var after_replay := _guest_player.global_position
	_check(
		"host_rejects_replayed_sequence",
		after_replay.x > start_position.x + 0.1 and absf(after_replay.z - start_position.z) < 0.05,
		"Replayed movement sequence must not overwrite host-accepted intent"
	)
	_check(
		"client_interpolates_toward_authoritative_guest_snapshot",
		(
			_client_player.global_position.distance_to(_guest_player.global_position)
			< local_start_distance
		),
		"Client's local player fixture must smoothly correct toward the host guest snapshot"
	)

	var second_sequence := PlayerController.submit_coop_movement_intent(
		_client, Vector3(-1.0, 0.0, 0.0)
	)
	_check(
		"movement_sequence_increments",
		second_sequence == first_sequence + 1,
		"Client movement sequence should advance monotonically"
	)
	_client.rpc_submit_movement_input.rpc_id(
		CoopSessionService.SERVER_PEER_ID,
		second_sequence + 1,
		Vector2(0.0, -1.0),
		false,
		CoopSessionService.MovementMode.WALK
	)
	await _wait_real_msec(100)
	var after_rate_limited_packet := _guest_player.global_position
	_check(
		"host_rate_limits_guest_input",
		absf(after_rate_limited_packet.z - after_replay.z) < 0.05,
		"Host should ignore the over-rate newer forward packet while applying left intent"
	)

	var accepted_left_sequence := second_sequence
	for _input_index in range(6):
		await _wait_real_msec(CoopSessionService.MOVEMENT_INPUT_INTERVAL_MSEC + 5)
		accepted_left_sequence = PlayerController.submit_coop_movement_intent(_client, Vector3.LEFT)
	_check(
		"host_accelerates_into_accepted_direction",
		(
			accepted_left_sequence == second_sequence + 6
			and _guest_player.global_position.x < after_replay.x - 0.05
		),
		"Repeated accepted left intents should overcome ground acceleration and reverse motion"
	)

	await _wait_real_msec(CoopSessionService.MOVEMENT_INPUT_INTERVAL_MSEC + 20)
	var third_sequence := PlayerController.submit_coop_movement_intent(
		_client, Vector3(0.0, 0.0, -1.0)
	)
	_check(
		"controller_maps_world_forward_to_horizontal_intent",
		third_sequence == accepted_left_sequence + 1,
		"PlayerController should submit the sampled world-horizontal direction"
	)
	await _wait_real_msec(150)
	_check(
		"host_resumes_after_input_cooldown",
		_guest_player.global_position.z < after_rate_limited_packet.z - 0.08,
		(
			"A valid next movement sequence should accelerate after host cooldown; z %.3f -> %.3f, seq=%d"
			% [
				after_rate_limited_packet.z,
				_guest_player.global_position.z,
				third_sequence,
			]
		)
	)
	await _wait_real_msec(250)
	_check(
		"client_position_correction_converges",
		_client_player.global_position.distance_to(_guest_player.global_position) < 0.75,
		"Interpolated client correction should converge near the latest host-authoritative position"
	)


func _check_host_movement_modes_and_acceleration() -> void:
	var body := _guest_player as CharacterBody3D
	if not is_instance_valid(body):
		_check("movement_modes_guest_body", false, "Guest proxy must remain a CharacterBody3D")
		return
	_check(
		"client_rejects_invalid_movement_mode",
		PlayerController.submit_coop_movement_intent(_client, Vector3.RIGHT, false, 99) == 0,
		"Movement mode values outside the walk/sprint/crouch enum must be rejected"
	)
	body.global_position = Vector3.ZERO
	body.velocity = Vector3.ZERO
	var walk_sequence := PlayerController.submit_coop_movement_intent(
		_client, Vector3.RIGHT, false, CoopSessionService.MovementMode.WALK
	)
	for _input_index in range(3):
		await _wait_real_msec(CoopSessionService.MOVEMENT_INPUT_INTERVAL_MSEC + 5)
		walk_sequence = PlayerController.submit_coop_movement_intent(
			_client, Vector3.RIGHT, false, CoopSessionService.MovementMode.WALK
		)
	var walk_speed := Vector2(body.velocity.x, body.velocity.z).length()
	_check(
		"host_accelerates_walk_proxy",
		walk_sequence > 0 and walk_speed > 2.4 and walk_speed < 3.8,
		"Ground acceleration should ramp the host proxy toward the 4.2 m/s walk cap"
	)

	await _wait_real_msec(CoopSessionService.MOVEMENT_INPUT_INTERVAL_MSEC + 5)
	var sprint_sequence := PlayerController.submit_coop_movement_intent(
		_client, Vector3.RIGHT, false, CoopSessionService.MovementMode.SPRINT
	)
	for _input_index in range(7):
		await _wait_real_msec(CoopSessionService.MOVEMENT_INPUT_INTERVAL_MSEC + 5)
		sprint_sequence = PlayerController.submit_coop_movement_intent(
			_client, Vector3.RIGHT, false, CoopSessionService.MovementMode.SPRINT
		)
	var sprint_speed := Vector2(body.velocity.x, body.velocity.z).length()
	_check(
		"host_caps_sprint_speed",
		sprint_sequence > walk_sequence and sprint_speed > 6.8 and sprint_speed <= 7.05,
		"Host sprint mode should accelerate above walk speed without exceeding its 7 m/s cap"
	)

	await _wait_real_msec(CoopSessionService.MOVEMENT_INPUT_INTERVAL_MSEC + 5)
	var crouch_sequence := PlayerController.submit_coop_movement_intent(
		_client, Vector3.RIGHT, false, CoopSessionService.MovementMode.CROUCH
	)
	for _input_index in range(7):
		await _wait_real_msec(CoopSessionService.MOVEMENT_INPUT_INTERVAL_MSEC + 5)
		crouch_sequence = PlayerController.submit_coop_movement_intent(
			_client, Vector3.RIGHT, false, CoopSessionService.MovementMode.CROUCH
		)
	var crouch_speed := Vector2(body.velocity.x, body.velocity.z).length()
	_check(
		"host_caps_crouch_speed",
		crouch_sequence > sprint_sequence and crouch_speed >= 1.8 and crouch_speed <= 2.2,
		"Host crouch mode should settle near its 2 m/s speed cap"
	)


func _check_host_collision_limited_movement() -> void:
	var body := _guest_player as CharacterBody3D
	if not is_instance_valid(body):
		_check("collision_test_guest_body", false, "Guest proxy must use a host CharacterBody3D")
		return
	body.global_position = Vector3.ZERO
	body.velocity = Vector3.ZERO
	var wall := StaticBody3D.new()
	wall.name = "MovementTestWall"
	wall.collision_layer = 1
	wall.collision_mask = 0
	wall.position = Vector3(1.0, 0.9, 0.0)
	var wall_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.2, 2.0, 4.0)
	wall_shape.shape = box
	wall.add_child(wall_shape)
	(_host.get_parent() as Node3D).add_child(wall)
	await get_tree().physics_frame
	await _wait_real_msec(CoopSessionService.MOVEMENT_INPUT_INTERVAL_MSEC + 5)

	var first_sequence := 0
	for index in range(18):
		var sequence := PlayerController.submit_coop_movement_intent(_client, Vector3.RIGHT)
		if index == 0:
			first_sequence = sequence
		await _wait_real_msec(CoopSessionService.MOVEMENT_INPUT_INTERVAL_MSEC + 5)
	await _wait_real_msec(100)
	_check(
		"host_moves_character_body_into_wall",
		first_sequence > 0 and body.global_position.x > 0.1,
		"Accepted horizontal input should advance the collision-aware host proxy"
	)
	_check(
		"host_character_body_respects_world_collision",
		body.global_position.x < 0.8,
		"Host CharacterBody3D must stop at the blocking test wall instead of tunneling through"
	)
	wall.queue_free()


func _check_host_vertical_gravity() -> void:
	var body := _guest_player as CharacterBody3D
	if not is_instance_valid(body):
		_check("gravity_test_guest_body", false, "Guest proxy must remain a CharacterBody3D")
		return
	body.global_position = Vector3(0.0, 4.0, 0.0)
	body.velocity = Vector3.ZERO
	await _wait_real_msec(250)
	_check(
		"host_guest_proxy_applies_gravity",
		body.global_position.y < 3.8,
		"Host simulation should accelerate an airborne guest proxy downward"
	)
	body.global_position = Vector3.ZERO
	body.velocity = Vector3.ZERO
	await _wait_real_msec(100)
	_check(
		"host_guest_proxy_lands_on_world_floor",
		body.is_on_floor() and body.global_position.y >= -0.02,
		"Host proxy should settle on the world collision floor without sinking"
	)


func _check_host_authoritative_jump() -> void:
	var body := _guest_player as CharacterBody3D
	if not is_instance_valid(body):
		_check("jump_test_guest_body", false, "Guest proxy must remain a CharacterBody3D")
		return
	_check("jump_test_starts_grounded", body.is_on_floor(), "Jump fixture must start grounded")
	var jump_sequence := PlayerController.submit_coop_movement_intent(_client, Vector3.ZERO, true)
	await _wait_real_msec(100)
	_check(
		"host_accepts_grounded_jump_edge",
		jump_sequence > 0 and body.global_position.y > 0.1 and body.velocity.y > 0.0,
		"Host should convert one grounded jump edge into upward proxy velocity"
	)
	await _wait_real_msec(330)
	var vertical_speed_before_airborne_repeat := body.velocity.y
	var repeated_jump_sequence := PlayerController.submit_coop_movement_intent(
		_client, Vector3.ZERO, true
	)
	await _wait_real_msec(80)
	_check(
		"host_rejects_airborne_jump_edge",
		(
			repeated_jump_sequence == jump_sequence + 1
			and not body.is_on_floor()
			and body.velocity.y < vertical_speed_before_airborne_repeat
		),
		"Host must not reset vertical velocity when a jump edge arrives while airborne"
	)


func _check_udp_transport_impairments() -> void:
	var control_port := int(OS.get_environment("COOP_TEST_CONTROL_PORT"))
	if control_port <= 0:
		print("[P94] SKIP: UDP impairment relay is not configured")
		return
	var relay_enabled := await _send_udp_relay_command(control_port, "enable")
	_check(
		"udp_impairment_relay_enabled",
		relay_enabled,
		"The CI UDP relay must enable live bidirectional impairment profiles"
	)
	if not relay_enabled or not is_instance_valid(_client_host_proxy):
		return

	var guest_body := _guest_player as CharacterBody3D
	if not is_instance_valid(guest_body):
		_check("udp_impairment_guest_body", false, "Host guest proxy must exist for input checks")
		return
	guest_body.global_position = Vector3.ZERO
	guest_body.velocity = Vector3.ZERO
	await get_tree().physics_frame
	await get_tree().physics_frame
	var guest_start_position := guest_body.global_position
	var host_start_position := _host_player.global_position
	var profiles: Array[String] = ["mild", "moderate", "heavy"]
	for profile_index in range(profiles.size()):
		var profile := profiles[profile_index]
		var profile_selected := await _send_udp_relay_command(control_port, "profile:" + profile)
		_check(
			"udp_profile_selected_" + profile,
			profile_selected,
			"Relay must activate the %s deterministic impairment profile" % profile
		)
		if not profile_selected:
			continue
		var target := host_start_position + Vector3(3.0 + profile_index * 1.5, 0.0, 0.0)
		_host_player.global_position = target
		var profile_metrics: Dictionary = await ImpairmentMetrics.measure_profile(
			self, _client, _host_player, _client_host_proxy, target, 20000
		)
		profile_metrics["profile"] = profile
		print("[P94-SOAK-JSON] " + JSON.stringify(profile_metrics))
		var profile_label := "udp_profile_" + profile
		_check(
			profile_label + "_sequence_advances",
			int(profile_metrics["sequence_after"]) > int(profile_metrics["sequence_before"]),
			"Sequenced snapshots should advance throughout the %s profile" % profile
		)
		_check(
			profile_label + "_correction_converges",
			(
				bool(profile_metrics["proxy_valid"])
				and int(profile_metrics["unsettled_targets"]) == 0
				and int(profile_metrics["settled_targets"]) >= 8
				and float(profile_metrics["p95_convergence_msec"]) <= 1500.0
				and float(profile_metrics["p95_steady_error"]) <= 0.1
				and float(profile_metrics["final_error"]) <= 0.15
			),
			(
				(
					"Correction p95/settle failed in %s; converge=%.0f ms, error=%.3f, "
					+ "unsettled=%d, final=%.3f"
				)
				% [
					profile,
					float(profile_metrics["p95_convergence_msec"]),
					float(profile_metrics["p95_steady_error"]),
					int(profile_metrics["unsettled_targets"]),
					float(profile_metrics["final_error"]),
				]
			),
		)
		_check(
			profile_label + "_step_is_bounded",
			float(profile_metrics["max_step"]) < 1.5,
			(
				"Proxy correction step exceeded bound during %s: %.3f"
				% [profile, float(profile_metrics["max_step"])]
			),
		)
		_check(
			profile_label + "_movement_input_progresses",
			int(profile_metrics["inputs_sent"]) >= 100,
			(
				"Expected sustained guest inputs under %s; sent %d"
				% [profile, int(profile_metrics["inputs_sent"])]
			),
		)
		print(
			(
				(
					"[P94-SOAK] %s p95_converge_ms=%.0f p95_steady_error=%.3f "
					+ "p95_transient_error=%.3f max_step=%.3f avg_frame_ms=%.3f "
					+ "p95_frame_ms=%.3f max_frame_ms=%.3f"
				)
				% [
					profile,
					float(profile_metrics["p95_convergence_msec"]),
					float(profile_metrics["p95_steady_error"]),
					float(profile_metrics["p95_transient_error"]),
					float(profile_metrics["max_step"]),
					float(profile_metrics["average_process_msec"]),
					float(profile_metrics["p95_process_msec"]),
					float(profile_metrics["max_process_msec"]),
				]
			)
		)

	var guest_horizontal_travel := (
		Vector2(
			guest_body.global_position.x - guest_start_position.x,
			guest_body.global_position.z - guest_start_position.z
		)
		. length()
	)
	_check(
		"guest_movement_survives_all_udp_profiles",
		guest_horizontal_travel > 1.0,
		(
			"Guest movement should reach the host over the full sweep; travel %.3f"
			% guest_horizontal_travel
		)
	)
	_host_player.global_position = host_start_position
	var relay_disabled := await _send_udp_relay_command(control_port, "disable")
	_check(
		"udp_impairment_relay_disabled",
		relay_disabled,
		"The UDP relay should return to transparent forwarding after the sweep"
	)


func _send_udp_relay_command(control_port: int, command: String) -> bool:
	var control := PacketPeerUDP.new()
	if control.bind(0, "127.0.0.1") != OK:
		return false
	if control.set_dest_address("127.0.0.1", control_port) != OK:
		control.close()
		return false
	if control.put_packet(command.to_utf8_buffer()) != OK:
		control.close()
		return false
	var deadline := Time.get_ticks_msec() + 1000
	while control.get_available_packet_count() == 0 and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	var response := ""
	if control.get_available_packet_count() > 0:
		response = control.get_packet().get_string_from_utf8()
	control.close()
	return response.contains('"ok": true')


func _check_jittered_snapshot_delivery() -> void:
	if not is_instance_valid(_client_host_proxy):
		_check("snapshot_impairment_proxy", false, "Client host proxy must exist")
		return
	var peer_id := CoopSessionService.SERVER_PEER_ID
	var proxy := _client_host_proxy
	var baseline_settled := await ImpairmentMetrics.wait_for_proxy_settle(
		self, proxy, _host_player.global_position, 1000
	)
	_check(
		"snapshot_baseline_settled", baseline_settled, "Proxy must settle before synthetic jitter"
	)
	if not baseline_settled:
		return
	var start_position := proxy.global_position
	var first_sequence := _client.get_last_received_snapshot_sequence(peer_id) + 10000
	var first_target := start_position + Vector3(4.0, 0.0, 0.0)
	await _wait_real_msec(120)  # deterministic delivery delay
	var first_delivery_msec := Time.get_ticks_msec()
	_client.rpc_receive_player_snapshot(first_sequence, peer_id, first_target)
	await _wait_real_msec(80)
	var after_first_delivery := proxy.global_position
	var first_displacement := after_first_delivery.distance_to(start_position)
	var elapsed_seconds := float(Time.get_ticks_msec() - first_delivery_msec) / 1000.0
	var allowed_displacement := minf(3.8, 12.0 * elapsed_seconds + 0.15)
	_check(
		"delayed_snapshot_accepted_without_teleport",
		(
			_client.get_last_received_snapshot_sequence(peer_id) == first_sequence
			and first_displacement > 0.05
			and first_displacement < allowed_displacement
		),
		(
			"Delayed snapshot moved %.3f m (budget %.3f m, %.1f ms)"
			% [first_displacement, allowed_displacement, elapsed_seconds * 1000.0]
		)
	)
	await _wait_real_msec(100)
	var after_dropped_update := proxy.global_position
	_check(
		"dropped_snapshot_keeps_last_target",
		(
			_client.get_last_received_snapshot_sequence(peer_id) == first_sequence
			and after_dropped_update.x >= after_first_delivery.x
			and (
				after_dropped_update.distance_to(first_target)
				< after_first_delivery.distance_to(first_target)
			)
		),
		"Missing snapshot must not rewind the last accepted target or stop smooth convergence"
	)

	await _wait_real_msec(35)  # shorter next delay models jitter
	var before_second_delivery := proxy.global_position
	var second_sequence := first_sequence + 2
	var second_target := start_position + Vector3(4.0, 0.0, 4.0)
	_client.rpc_receive_player_snapshot(second_sequence, peer_id, second_target)
	await _wait_real_msec(80)
	var after_second_delivery := proxy.global_position
	_check(
		"jittered_snapshot_correction_is_bounded",
		(
			_client.get_last_received_snapshot_sequence(peer_id) == second_sequence
			and after_second_delivery.distance_to(before_second_delivery) < 2.0
			and (
				after_second_delivery.distance_to(second_target)
				< before_second_delivery.distance_to(second_target)
			)
		),
		"Jittered target change should continue bounded, non-oscillating interpolation"
	)

	var reordered_sequence := second_sequence + 2
	var reordered_target := start_position + Vector3(4.0, 0.0, 6.0)
	_client.rpc_receive_player_snapshot(reordered_sequence, peer_id, reordered_target)
	await _wait_real_msec(45)
	var before_late_packet := proxy.global_position
	_client.rpc_receive_player_snapshot(
		second_sequence + 1, peer_id, start_position + Vector3(-50.0, 0.0, -50.0)
	)
	await _wait_real_msec(45)
	_check(
		"late_reordered_snapshot_cannot_destabilize_proxy",
		(
			_client.get_last_received_snapshot_sequence(peer_id) == reordered_sequence
			and proxy.global_position.distance_to(before_late_packet) < 1.5
			and (
				proxy.global_position.distance_to(reordered_target)
				< proxy.global_position.distance_to(start_position + Vector3(-50.0, 0.0, -50.0))
			)
		),
		"Late out-of-order packet must be rejected without a large correction or reversal"
	)


func _wait_for_client_state(expected_state: int, timeout_msec: int) -> bool:
	var deadline := Time.get_ticks_msec() + timeout_msec
	while _client.get_state() != expected_state and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	return _client.get_state() == expected_state


func _wait_for_host_peer(peer_id: int, timeout_msec: int) -> bool:
	var deadline := Time.get_ticks_msec() + timeout_msec
	while not _host.get_remote_peer_ids().has(peer_id) and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	return _host.get_remote_peer_ids().has(peer_id)


func _wait_for_client_trigger_results(count: int, timeout_msec: int) -> void:
	var deadline := Time.get_ticks_msec() + timeout_msec
	while _client_trigger_results.size() < count and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame


func _wait_real_msec(duration_msec: int) -> void:
	var deadline := Time.get_ticks_msec() + duration_msec
	while Time.get_ticks_msec() < deadline:
		await get_tree().process_frame


func _on_host_peer_joined(peer_id: int) -> void:
	_host_joined_peer = peer_id


func _on_client_host_lost() -> void:
	_client_host_lost = true


func _on_client_trigger_result(peer_id: int, trigger_id: String, accepted: bool) -> void:
	_client_trigger_results.append(
		{"peer_id": peer_id, "trigger_id": trigger_id, "accepted": accepted}
	)


func _finish_and_quit() -> void:
	if _client != null:
		_client.leave_session()
	if _host != null:
		_host.leave_session()
	_session_autoload.leave_session()
	if not _test_profile_path.is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_test_profile_path))
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_test_profile_path) + ".tmp")
	if _failures.is_empty():
		print("[P94] PASS — direct ENet, host-loss cleanup and per-peer mission trigger authority")
	else:
		print("[P94] FAIL — %d errors: %s" % [_failures.size(), "; ".join(_failures)])
	get_tree().quit(0 if _failures.is_empty() else 1)


func _check(label: String, condition: bool, detail: String) -> void:
	if condition:
		return
	_failures.append("%s: %s" % [label, detail])
	print("[P94] FAIL: %s — %s" % [label, detail])
