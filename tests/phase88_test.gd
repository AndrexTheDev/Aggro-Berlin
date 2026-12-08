extends Node
## ============================================================
## Phase-88-Headless-Test: NPC-Animationsbibliothek
## ------------------------------------------------------------
## Prüft Datenkatalog, Posenkompilierung, Masken/Ereignisse, manuelles
## AnimationPlayer-Processing, Blend-/Look-Aufrufe und Pool-Reset. Die
## Original-GLB-Rig- und BoneAttachment-API muss unverändert bleiben.
## Start: godot --headless --path . res://tests/phase88_test.tscn
## ============================================================

const CHECKS := [
	"catalog", "pose_compile", "clip_integrity", "skeleton", "manual_blend",
	"events", "seat_api", "park_seats", "head_look", "reset", "player_consumption",
]
const REQUIRED_CATEGORIES := [
	"idle", "talk", "sit", "react", "combat", "panic", "walk", "police", "vehicle", "ambient",
]

var _done: Dictionary = {}
var _failures: Array[String] = []
var _events_seen: Array[String] = []
var _rig: GLBHumanoidRig


func _ready() -> void:
	_rig = GLBHumanoidRig.new()
	_rig.setup("bento")
	add_child(_rig)
	_rig.pose_event.connect(_record_pose_event)
	await get_tree().process_frame
	await get_tree().process_frame
	_check_catalog()
	_check_player_consumption()
	_check_pose_compile()
	_check_clip_integrity()
	_check_skeleton()
	_check_manual_blend()
	_check_pose_event()
	await _check_seat_api()
	_check_park_seats()
	await _check_head_look()
	_check_reset()
	_finish()


func _check(name: String, ok: bool, message: String) -> void:
	if not ok:
		_failures.append(message)
		print("[P88] FAIL: ", message)
	_done[name] = true


func _check_catalog() -> void:
	var categories: Dictionary = {}
	for clip_name in AnimPoseLib.CLIPS:
		var clip: Dictionary = AnimPoseLib.CLIPS[clip_name]
		categories[str(clip.get("cat", ""))] = true
	var missing: Array[String] = []
	for cat in REQUIRED_CATEGORIES:
		if not categories.has(cat):
			missing.append(cat)
	var catalog_ok := AnimPoseLib.POSES.size() >= 170 and AnimPoseLib.CLIPS.size() >= 90
	catalog_ok = catalog_ok and AnimPoseLib.STATE_CLIPS.size() == 6
	catalog_ok = catalog_ok and missing.is_empty() and AnimPoseLib.BONE_KEYS.size() == 19
	_check("catalog", catalog_ok,
		"Katalog unvollständig: %d Posen, %d Clips, fehlende Kategorien %s" % [
			AnimPoseLib.POSES.size(), AnimPoseLib.CLIPS.size(), str(missing)])


func _check_player_consumption() -> void:
	var clip: Dictionary = AnimPoseLib.CLIPS.get("consume_drink", {})
	var smoke_clip: Dictionary = AnimPoseLib.CLIPS.get("consume_smoke", {})
	var punch_clip: Dictionary = AnimPoseLib.CLIPS.get("punch_r", {})
	var punch_events: Dictionary = punch_clip.get("events", {})
	var kick_clip: Dictionary = AnimPoseLib.CLIPS.get("kick_r", {})
	var kick_events: Dictionary = kick_clip.get("events", {})
	var ok := not clip.is_empty() and not smoke_clip.is_empty() and not punch_clip.is_empty() and not kick_clip.is_empty()
	ok = ok and not bool(clip.get("loop", true))
	ok = ok and not bool(smoke_clip.get("loop", true))
	ok = ok and str(clip.get("cat", "")) == "react"
	ok = ok and str(clip.get("mask", "")) == "upper"
	ok = ok and str(smoke_clip.get("cat", "")) == "react"
	ok = ok and str(smoke_clip.get("mask", "")) == "upper"
	ok = ok and is_equal_approx(float(punch_events.get("hit", -1.0)), 0.2)
	ok = ok and is_equal_approx(float(kick_events.get("hit", -1.0)), 0.28)
	ok = ok and PlayerBodyMesh.kick_clip_for(0) == "kick_r"
	ok = ok and PlayerBodyMesh.kick_clip_for(1) == "kick_l"
	ok = ok and PlayerBodyMesh.substance_clip_for("alk_bier") == "consume_drink"
	ok = ok and PlayerBodyMesh.substance_clip_for("alk_korn") == "consume_drink"
	ok = ok and PlayerBodyMesh.substance_clip_for("tabak") == "consume_smoke"
	ok = ok and PlayerBodyMesh.substance_clip_for("speed").is_empty()
	ok = ok and AnimPoseLib.CLIPS.has(PlayerBodyMesh.melee_clip_for("fists", 0))
	ok = ok and PlayerBodyMesh.melee_clip_for("fists", 0) == "punch_r"
	ok = ok and PlayerBodyMesh.melee_clip_for("fists", 1) == "punch_l"
	ok = ok and PlayerBodyMesh.melee_clip_for("flasche", 1) == "punch_r"
	_check("player_consumption", ok,
		"Player emotes must route drinks and alternating melee clips to valid one-shot animations")


func _check_pose_compile() -> void:
	var lib: NpcAnimLibrary = _rig._anim_library
	if lib == null:
		_check("pose_compile", false, "NpcAnimLibrary fehlt nach GLB.setup")
		return
	var errors: Array[String] = []
	for pose_name in AnimPoseLib.POSES:
		var compiled: Dictionary = lib._sample_pose_key(str(pose_name))
		if compiled.is_empty() or compiled["pose"].size() != 19:
			errors.append("Pose ohne 19 Knochen: " + str(pose_name))
			continue
		for key in AnimPoseLib.BONE_KEYS:
			var q: Quaternion = compiled["pose"][key]
			var norm := q.length_squared()
			if not is_finite(norm) or norm < 0.95 or norm > 1.05:
				errors.append("Quaternion ungültig: %s/%s (%.4f)" % [pose_name, key, norm])
				break
	_check("pose_compile", errors.is_empty(), "Posenkompilierung: " + str(errors.slice(0, 5)))


func _check_clip_integrity() -> void:
	var errors: Array[String] = []
	for clip_name in AnimPoseLib.CLIPS:
		var clip: Dictionary = AnimPoseLib.CLIPS[clip_name]
		var keys: Array = clip.get("keys", [])
		if keys.is_empty() or float(clip.get("len", 0.0)) <= 0.0:
			errors.append("Clip ohne gültige Länge: " + str(clip_name))
			continue
		var last_t := -1.0
		for key in keys:
			var t := float(key[0])
			if t <= last_t or not AnimPoseLib.POSES.has(str(key[1])):
				errors.append("Clip-Key ungültig: %s @ %.3f" % [clip_name, t])
				break
			last_t = t
		if bool(clip.get("loop", false)) and keys.size() > 1 and str(keys[0][1]) != str(keys[-1][1]):
			errors.append("Loop nicht geschlossen: " + str(clip_name))
		var mask_name := str(clip.get("mask", ""))
		if not AnimPoseLib.MASKS.has(mask_name):
			errors.append("Maske fehlt: %s/%s" % [clip_name, mask_name])
		for event_name in clip.get("events", {}):
			var t := float(clip["events"][event_name])
			if t < 0.0 or t > float(clip["len"]) + 0.001:
				errors.append("Ereignis außerhalb Clip: %s/%s" % [clip_name, event_name])
	_check("clip_integrity", errors.is_empty(), "Clip-Validierung: " + str(errors.slice(0, 5)))


func _check_skeleton() -> void:
	var anim: AnimationPlayer = _rig._anim
	var lib: NpcAnimLibrary = _rig._anim_library
	var ok := _rig.is_glb() and _rig.bones.size() == 10 and _rig.get_skeleton() != null
	ok = ok and anim != null
	ok = ok and anim.callback_mode_process == AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	ok = ok and lib != null and lib.has_clip("punch_r") and lib.has_clip("idle_stand")
	_check("skeleton", ok, "GLB-Skeleton/Bone-API oder manuelle Animator-Konfiguration fehlt")


func _check_manual_blend() -> void:
	var lib: NpcAnimLibrary = _rig._anim_library
	if lib == null or _rig._anim == null:
		_check("manual_blend", false, "NpcAnimLibrary oder AnimationPlayer fehlt")
		return
	var accepted := lib.play("wave", 0.02, 1.0, 1.0, true)
	for _i in 10:
		_rig._anim.advance(0.05)
		lib.tick(0.05)
	var advanced := lib.get_clip_name() == "wave" and lib.get_clip_time() > 0.0
	advanced = advanced and lib.get_apply_count() > 0
	lib.stop(0.01)
	for _i in 3:
		lib.tick(0.05)
	var stopped := not lib.is_active()
	_check("manual_blend", accepted and advanced and stopped,
		"Overlay-Clip spielt nicht manuell/blendet nicht korrekt (clip=%s t=%.3f apply=%d active=%s)" % [
			lib.get_clip_name(), lib.get_clip_time(), lib.get_apply_count(), str(lib.is_active())])


func _check_pose_event() -> void:
	var lib: NpcAnimLibrary = _rig._anim_library
	if lib == null:
		_check("events", false, "NpcAnimLibrary fehlt")
		return
	_rig.play_clip("punch_r", 0.02, true)
	for _i in 8:
		_rig._anim.advance(0.05)
		lib.tick(0.05)
		if not _events_seen.is_empty():
			break
	var hit_seen := _events_seen.has("punch_r:hit")
	lib._emit_clip_events({"len": 1.0, "events": {"wrap_probe": 0.1}}, 0.9, 0.2, true, 0.3)
	var wrap_seen := _events_seen.has("punch_r:wrap_probe")
	lib._emit_clip_events({"len": 1.0, "events": {"long_frame_probe": 0.15}}, 0.2, 0.1, true, 2.9)
	var long_frame_seen := _events_seen.has("punch_r:long_frame_probe")
	_check("events", hit_seen and wrap_seen and long_frame_seen,
		"Animationsereignis fehlt (hit=%s, Loop-Wrap=%s, langer Frame=%s)" % [
			str(hit_seen), str(wrap_seen), str(long_frame_seen)])
	_rig.stop_pose_clip(0.01)


func _record_pose_event(clip_name: String, event_name: String) -> void:
	_events_seen.append(clip_name + ":" + event_name)


func _check_seat_api() -> void:
	var has_native_sit := _rig._anim != null and _rig._anim.has_animation("sentar")
	var entered := _rig.set_sitting(true, "sit_phone")
	var ok := has_native_sit and entered and _rig.is_sitting() and _rig._sit_native
	ok = ok and _rig.get_pose_clip() == "sit_phone"
	var exited := _rig.set_sitting(false)
	ok = ok and exited and not _rig.is_sitting()
	var fallback := GLBHumanoidRig.new()
	var fallback_loaded := fallback.setup("crowd_1")
	add_child(fallback)
	var fallback_entered := fallback_loaded and fallback.set_sitting(true)
	ok = ok and fallback_entered and fallback.is_sitting() and fallback.get_pose_clip() == "sit_bench"
	fallback.free()

	var sitter := NpcAI.new()
	add_child(sitter)
	await get_tree().process_frame
	var marker := Transform3D(Basis.IDENTITY, Vector3(0.0, 0.1, 0.0))
	var timed_entered := sitter.sit_at(marker, "sit_relaxed", 0.05)
	var initially_sitting := sitter.is_sitting()
	await get_tree().create_timer(0.15).timeout
	var timed_exit := not sitter.is_sitting()
	var park := ParkSystem.new()
	add_child(park)
	park._bench_seats.append(marker)
	var reserved_sit := sitter.sit_at(marker, "sit_relaxed", 2.0)
	park._seat_reservations[0] = sitter.get_instance_id()
	sitter.stand_up()
	park._seat_park_visitors()
	var reservation_released := park._seat_reservations.is_empty()
	var state_sit := sitter.sit_at(marker, "sit_relaxed", 2.0)
	var target := Node3D.new()
	add_child(target)
	sitter.start_brawl(target)
	var state_exit := state_sit and not sitter.is_sitting()
	state_exit = state_exit and sitter.state == NpcAI.State.KAMPF
	sitter.queue_free()
	target.queue_free()
	park.queue_free()
	_check("seat_api", ok and timed_entered and initially_sitting and timed_exit
		and reserved_sit and reservation_released and state_exit,
		"Sitzpose, Dauer, Reservierungsfreigabe oder Ausstieg bei Statewechsel fehlgeschlagen")


func _check_park_seats() -> void:
	var park := ParkSystem.new()
	var detail := Node3D.new()
	park._detail = detail
	park.add_child(detail)
	park._add_benches(Vector3.ZERO, 20.0)
	var distinct := {}
	var inward_facing := true
	for seat in park._bench_seats:
		distinct[Vector2(roundf(seat.origin.x * 10.0), roundf(seat.origin.z * 10.0))] = true
		var to_center := Vector3(-seat.origin.x, 0.0, -seat.origin.z).normalized()
		inward_facing = inward_facing and seat.basis.z.dot(to_center) > 0.99
	var ok := park._bench_seats.size() == 6 and distinct.size() == 6 and inward_facing
	park.free()
	_check("park_seats", ok,
		"Parkbänke brauchen sechs eindeutige Marker mit nach innen gerichteter Sitz-Ausrichtung")


func _check_head_look() -> void:
	var lib: NpcAnimLibrary = _rig._anim_library
	if lib == null:
		_check("head_look", false, "NpcAnimLibrary fehlt")
		return
	_rig.aim_head(_rig.global_position + Vector3(5.0, 1.5, 4.0), 0.15)
	await get_tree().process_frame
	var ok := lib._look_target_weight > 0.5
	_rig.aim_head(Vector3.ZERO, 0.0)
	_check("head_look", ok, "Aim-Head-API übergibt Blickziel nicht an den Pose-Mixer")


func _check_reset() -> void:
	_rig.pause_anim()
	_rig.reset_bind_pose()
	var ok := _rig._anim_library != null and _rig._anim_library._enabled
	ok = ok and _rig._anim != null and _rig._anim.is_playing()
	_check("reset", ok, "Pool-Reset reaktiviert Animation/Posenbibliothek nicht")


func _finish() -> void:
	for key in CHECKS:
		if not _done.has(key):
			_failures.append("Check nicht ausgeführt: " + key)
	if _failures.is_empty():
		print("[P88] PASS — alle %d Checks grün (%d Posen, %d Clips)" % [
			CHECKS.size(), AnimPoseLib.POSES.size(), AnimPoseLib.CLIPS.size()])
	else:
		print("[P88] FAIL — %d Fehler: %s" % [_failures.size(), str(_failures)])
	get_tree().quit(0 if _failures.is_empty() else 1)
