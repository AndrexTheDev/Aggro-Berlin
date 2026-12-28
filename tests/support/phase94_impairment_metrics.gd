extends RefCounted


static func measure_profile(
	owner: Node, session: CoopSessionService, proxy: Node3D, target: Vector3, duration_msec: int
) -> Dictionary:
	var peer_id := CoopSessionService.SERVER_PEER_ID
	var start_msec := Time.get_ticks_msec()
	var deadline := start_msec + duration_msec
	var sequence_before := session.get_last_received_snapshot_sequence(peer_id)
	var previous_position := proxy.global_position
	var max_step := 0.0
	var max_error := 0.0
	var error_sum := 0.0
	var sample_count := 0
	var convergence_msec := -1.0
	var next_input_msec := start_msec
	var inputs_sent := 0
	var process_time_sum := 0.0
	var process_sample_count := 0
	while Time.get_ticks_msec() < deadline:
		var now_msec := Time.get_ticks_msec()
		if now_msec >= next_input_msec:
			if PlayerController.submit_coop_movement_intent(session, Vector3.RIGHT) > 0:
				inputs_sent += 1
			next_input_msec = now_msec + CoopSessionService.MOVEMENT_INPUT_INTERVAL_MSEC + 10
		await owner.get_tree().process_frame
		var current_position := proxy.global_position
		var correction_error := current_position.distance_to(target)
		max_step = maxf(max_step, current_position.distance_to(previous_position))
		max_error = maxf(max_error, correction_error)
		error_sum += correction_error
		sample_count += 1
		if correction_error <= 0.1 and convergence_msec < 0.0:
			convergence_msec = float(Time.get_ticks_msec() - start_msec)
		previous_position = current_position
		var process_msec := Performance.get_monitor(Performance.TIME_PROCESS)
		if is_finite(process_msec) and process_msec >= 0.0:
			process_time_sum += process_msec
			process_sample_count += 1
	var average_error := error_sum / maxf(float(sample_count), 1.0)
	var average_process_msec := process_time_sum / maxf(float(process_sample_count), 1.0)
	return {
		"sequence_before": sequence_before,
		"sequence_after": session.get_last_received_snapshot_sequence(peer_id),
		"convergence_msec": convergence_msec,
		"final_error": proxy.global_position.distance_to(target),
		"average_error": average_error,
		"max_error": max_error,
		"max_step": max_step,
		"inputs_sent": inputs_sent,
		"average_process_msec": average_process_msec,
	}
