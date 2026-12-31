class_name CoopGuestProfileSlots
extends RefCounted
## Host-facing slot assignment and availability facade for lobby/join UI code.

var _session


func _init(session: Node) -> void:
	_session = session


func assign(peer_id: int, slot_index: int, save_path: String = CoopProfileStore.SAVE_PATH) -> bool:
	if (
		not is_instance_valid(_session)
		or not _session.is_host()
		or slot_index < 1
		or slot_index > CoopSessionService.GUEST_PROFILE_SLOT_COUNT
	):
		return false
	var profile_id := "guest-slot-%02d" % slot_index
	for bound_peer_id in _session._peer_profile_ids:
		if (
			int(bound_peer_id) != peer_id
			and _session._peer_profile_ids[bound_peer_id] == profile_id
		):
			return false
	var already_assigned: bool = _session._peer_profile_ids.has(peer_id)
	if not _session._bind_peer_profile(peer_id, profile_id, save_path):
		return false
	if not already_assigned:
		_session.guest_profile_slot_assigned.emit(peer_id, slot_index)
	return true


func get_available_slots() -> Array[int]:
	var available: Array[int] = []
	if not is_instance_valid(_session) or not _session.is_host():
		return available
	for slot_index in range(1, CoopSessionService.GUEST_PROFILE_SLOT_COUNT + 1):
		var occupied := false
		for profile_id in _session._peer_profile_ids.values():
			if profile_id == "guest-slot-%02d" % slot_index:
				occupied = true
				break
		if not occupied:
			available.append(slot_index)
	return available
