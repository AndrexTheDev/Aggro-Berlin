extends Node
## Phase 94 — ENet session lifecycle smoke test; no gameplay replication yet.

var _failures: Array[String] = []
var _session: CoopSessionService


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
	_check(
		"host_capacity",
		CoopSessionService.MAX_REMOTE_PEERS == 1 and _session.get_remote_peer_ids().is_empty(),
		"First slice admits one remote peer and starts with no guest"
	)
	_check(
		"duplicate_start_rejected",
		_session.start_host(port + 1) == ERR_ALREADY_IN_USE and _session.is_host(),
		"An active host must reject a second start without replacing its peer"
	)
	_session.leave_session()
	_check(
		"leave_restores_offline",
		(
			_session.get_state() == CoopSessionService.State.OFFLINE
			and not _session.is_host()
			and _session.get_local_peer_id() == 0
			and get_tree().multiplayer.multiplayer_peer is OfflineMultiplayerPeer
		),
		"Leaving must close the ENet peer and restore OfflineMultiplayerPeer"
	)
	_session.leave_session()
	_check(
		"leave_idempotent",
		_session.get_state() == CoopSessionService.State.OFFLINE,
		"Leaving an already offline session must be harmless"
	)
	if _failures.is_empty():
		print("[P94] PASS — ENet host lifecycle and offline cleanup")
	else:
		print("[P94] FAIL — %d errors: %s" % [_failures.size(), "; ".join(_failures)])
	get_tree().quit(0 if _failures.is_empty() else 1)


func _check(label: String, condition: bool, detail: String) -> void:
	if condition:
		return
	_failures.append("%s: %s" % [label, detail])
	print("[P94] FAIL: %s — %s" % [label, detail])
