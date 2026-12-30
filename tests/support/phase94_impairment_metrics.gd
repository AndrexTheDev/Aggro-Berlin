extends RefCounted


static func measure_profile(
	owner: Node,
	session: CoopSessionService,
	host_player: Node3D,
	proxy: Node3D,
	base_target: Vector3,
	duration_msec: int
) -> Dictionary:
	var peer_id := CoopSessionService.SERVER_PEER_ID
	var start_msec := Time.get_ticks_msec()
	var deadline := start_msec + duration_msec
	var sequence_before := session.get_last_received_snapshot_sequence(peer_id)
	var previous_position := proxy.global_position
	var max_step := 0.0
	var transient_errors: Array[float] = []
	var steady_errors: Array[float] = []
	var convergence_samples: Array[float] = []
	var target_offsets: Array[Vector3] = [
		Vector3.ZERO,
		Vector3(1.0, 0.0, 0.0),
		Vector3(-0.5, 0.0, 0.0),
		Vector3(1.5, 0.0, 0.0),
	]
	var target_index := 0
	var current_target := base_target
	var target_change_msec := start_msec
	var target_settled := false
	var unsettled_targets := 0
	var next_target_change_msec := start_msec + 2000
	var next_input_msec := start_msec
	var inputs_sent := 0
	var process_time_sum := 0.0
	var process_frame_samples: Array[float] = []
	var max_process_msec := 0.0
	var process_sample_count := 0
	while Time.get_ticks_msec() < deadline:
		var now_msec := Time.get_ticks_msec()
		if now_msec >= next_target_change_msec:
			if not target_settled:
				unsettled_targets += 1
			target_index = (target_index + 1) % target_offsets.size()
			current_target = base_target + target_offsets[target_index]
			host_player.global_position = current_target
			target_change_msec = now_msec
			target_settled = false
			next_target_change_msec = now_msec + 2000
		if now_msec >= next_input_msec:
			if PlayerController.submit_coop_movement_intent(session, Vector3.RIGHT) > 0:
				inputs_sent += 1
			next_input_msec = now_msec + CoopSessionService.MOVEMENT_INPUT_INTERVAL_MSEC + 10
		await owner.get_tree().process_frame
		if not is_instance_valid(proxy) or not session.is_connected_to_host():
			unsettled_targets += 1
			break
		var current_position := proxy.global_position
		var correction_error := current_position.distance_to(current_target)
		max_step = maxf(max_step, current_position.distance_to(previous_position))
		transient_errors.append(correction_error)
		if correction_error <= 0.1 and not target_settled:
			convergence_samples.append(float(Time.get_ticks_msec() - target_change_msec))
			target_settled = true
		if target_settled:
			steady_errors.append(correction_error)
		previous_position = current_position
		var process_seconds := Performance.get_monitor(Performance.TIME_PROCESS)
		if is_finite(process_seconds) and process_seconds > 0.0:
			var process_msec := process_seconds * 1000.0
			process_time_sum += process_msec
			process_frame_samples.append(process_msec)
			max_process_msec = maxf(max_process_msec, process_msec)
			process_sample_count += 1
	if not target_settled:
		unsettled_targets += 1
	var average_process_msec := process_time_sum / maxf(float(process_sample_count), 1.0)
	var proxy_valid := is_instance_valid(proxy) and session.is_connected_to_host()
	return {
		"duration_msec": Time.get_ticks_msec() - start_msec,
		"sequence_before": sequence_before,
		"sequence_after": session.get_last_received_snapshot_sequence(peer_id),
		"p95_convergence_msec": percentile95(convergence_samples),
		"settled_targets": convergence_samples.size(),
		"unsettled_targets": unsettled_targets,
		"proxy_valid": proxy_valid,
		"final_error": proxy.global_position.distance_to(current_target) if proxy_valid else -1.0,
		"p95_steady_error": percentile95(steady_errors),
		"p95_transient_error": percentile95(transient_errors),
		"max_step": max_step,
		"inputs_sent": inputs_sent,
		"average_process_msec": average_process_msec,
		"p95_process_msec": percentile95(process_frame_samples),
		"max_process_msec": max_process_msec,
	}


static func wait_for_proxy_settle(
	owner: Node, proxy: Node3D, target: Vector3, timeout_msec: int
) -> bool:
	var deadline := Time.get_ticks_msec() + timeout_msec
	while proxy.global_position.distance_to(target) > 0.1 and Time.get_ticks_msec() < deadline:
		await owner.get_tree().process_frame
	return proxy.global_position.distance_to(target) <= 0.1


static func percentile95(samples: Array[float]) -> float:
	if samples.is_empty():
		return -1.0
	samples.sort()
	var index := clampi(int(ceil(float(samples.size()) * 0.95)) - 1, 0, samples.size() - 1)
	return samples[index]
