class_name CoopProfileStore
extends RefCounted
## Host-owned, versioned co-op guest progress. Stable IDs come from trusted host code;
## client RPCs cannot select a profile. Kept separate from user://save.bin.

const SAVE_PATH := "user://coop_profiles_v1.bin"
const FILE_VERSION := 1
const MAX_PROFILE_COUNT := 64
const MAX_PROFILE_ID_LENGTH := 64
const MAX_TRIGGER_COUNT := 256
const MAX_TRIGGER_ID_LENGTH := 64


static func load_profiles(path: String = SAVE_PATH) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"ok": true, "profiles": {}}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {"ok": false, "profiles": {}, "error": "open_failed"}
	var stream := StreamPeerBuffer.new()
	stream.data_array = file.get_buffer(file.get_length())
	file.close()
	var payload: Variant = stream.get_var()
	if (
		not payload is Dictionary
		or int(payload.get("version", 0)) != FILE_VERSION
		or not payload.get("profiles") is Dictionary
		or not _valid_profiles(payload["profiles"])
	):
		return {"ok": false, "profiles": {}, "error": "invalid_schema"}
	return {"ok": true, "profiles": payload["profiles"].duplicate(true)}


static func save_peer_progress(
	profile_id: String, accepted_triggers: Array, path: String = SAVE_PATH
) -> bool:
	if not is_valid_profile_id(profile_id):
		return false
	var loaded := load_profiles(path)
	if not bool(loaded.get("ok", false)):
		return false
	var profiles: Dictionary = loaded["profiles"]
	if not profiles.has(profile_id) and profiles.size() >= MAX_PROFILE_COUNT:
		return false
	profiles[profile_id] = {"accepted_triggers": accepted_triggers.duplicate()}
	return _write_profiles(path, profiles)


static func _write_profiles(path: String, profiles: Dictionary) -> bool:
	if not _valid_profiles(profiles):
		return false
	var absolute_path := ProjectSettings.globalize_path(path)
	var temporary_path := absolute_path + ".tmp"
	var parent_path := absolute_path.get_base_dir()
	if (
		not DirAccess.dir_exists_absolute(parent_path)
		and DirAccess.make_dir_recursive_absolute(parent_path) != OK
	):
		return false
	DirAccess.remove_absolute(temporary_path)
	var file := FileAccess.open(temporary_path, FileAccess.WRITE)
	if file == null:
		return false
	var stream := StreamPeerBuffer.new()
	stream.put_var({"version": FILE_VERSION, "profiles": profiles})
	file.store_buffer(stream.data_array)
	file.flush()
	var write_error := file.get_error()
	file.close()
	if write_error != OK:
		DirAccess.remove_absolute(temporary_path)
		return false
	if DirAccess.rename_absolute(temporary_path, absolute_path) != OK:
		DirAccess.remove_absolute(temporary_path)
		return false
	return true


static func _valid_profiles(profiles: Variant) -> bool:
	if not profiles is Dictionary or profiles.size() > MAX_PROFILE_COUNT:
		return false
	for profile_id in profiles:
		if (
			not profile_id is String
			or not is_valid_profile_id(profile_id)
			or not profiles[profile_id] is Dictionary
		):
			return false
		var accepted: Variant = profiles[profile_id].get("accepted_triggers", [])
		if not _valid_trigger_list(accepted):
			return false
	return true


static func _valid_trigger_list(accepted: Variant) -> bool:
	if not accepted is Array or accepted.size() > MAX_TRIGGER_COUNT:
		return false
	var seen: Dictionary = {}
	for trigger_id in accepted:
		if not trigger_id is String or not is_valid_profile_id(trigger_id, MAX_TRIGGER_ID_LENGTH):
			return false
		if seen.has(trigger_id):
			return false
		seen[trigger_id] = true
	return true


static func is_valid_profile_id(profile_id: String, max_length := MAX_PROFILE_ID_LENGTH) -> bool:
	if profile_id.is_empty() or profile_id.length() > max_length:
		return false
	for codepoint in profile_id.to_ascii_buffer():
		if not (
			(codepoint >= 48 and codepoint <= 57)
			or (codepoint >= 65 and codepoint <= 90)
			or (codepoint >= 97 and codepoint <= 122)
			or codepoint == 45
			or codepoint == 95
		):
			return false
	return true
