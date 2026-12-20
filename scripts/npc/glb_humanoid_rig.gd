class_name GLBHumanoidRig
extends HumanoidRig
## ============================================================
## GLBHumanoidRig — ECHTES CC0-Modell statt Boxen (Phase 52)
## ------------------------------------------------------------
## Scitizia-GLB (Skinned-Mesh, 19-Bone-Rig, eingebettete Textur,
## 10 Skelett-Animationen) aus SkinLib, tief-dupliziert pro Instanz
## (Meshes/Materialien geteilt). Gleiche Aufrufer-Schnittstelle wie
## HumanoidRig (bones/update_locomotion/flinch/sever/...).
##
## UNTERSCHIEDE zum prozeduralen Rig (bewusst, dokumentiert):
##  * Lokomotion = echte Clips (parado/andar/correr) statt Sinus;
##    Übergänge 0,25 s geblendet. Springen=pular (bereitgestellt),
##    aim_head/aim_arm = No-ops (der Clip bestimmt die Pose).
##  * Wunden = Blut-Discs, die am betroffenen Knochen kleben
##    (1 SphereMesh geteilt), KEIN Wund-Shader nötig.
##  * Abtrennen = Bone-Pose-Scale 0 (Scitizia animiert keine
##    Scale-Kanäle -> persistiert zuverlässig), Stumpf-Caps bleiben.
##  * Treffer-Rückstoß/Landen = Feder-Impuls auf die Wurzel-Instanz
##    (Animationsclips schreiben den Wurzelknoten nicht).
##  * Kein Physik-Ragdoll (Kästen/Pivots passten nicht zum Skinned-
##    Modell); Todesfall = gewurzelte Pose-Animation (start_death_fall).
## ============================================================

const BONE_MAP := {
	"body": "Coluna", "head": "Cabeca",
	"arm_l": "Braco_E", "forearm_l": "Antebraco_E",
	"arm_r": "Braco_D", "forearm_r": "Antebraco_D",
	"thigh_l": "Coxa_E", "shin_l": "Canela_E",
	"thigh_r": "Coxa_D", "shin_r": "Canela_D",
}
signal pose_event(clip_name: String, event_name: String)

const PARENT_OF := {
	"head": "body", "arm_l": "body", "arm_r": "body",
	"forearm_l": "arm_l", "forearm_r": "arm_r",
	"thigh_l": "body", "thigh_r": "body",
	"shin_l": "thigh_l", "shin_r": "thigh_r",
}
const ANIM_IDLE := "parado"
const ANIM_WALK := "andar"
const ANIM_RUN := "correr"
enum LocomotionMode { IDLE, WALK, RUN }
const WALK_ENTER_SPEED := 0.55
const WALK_EXIT_SPEED := 0.35
const RUN_ENTER_SPEED := 3.55
const RUN_EXIT_SPEED := 3.15
const ANIM_JUMP := "pular"
const ANIM_AIM := "apontar"
const ANIM_PUSH := "empurrar"
const ANIM_WAVE := "acenar"
const ANIM_CHEER := "torcer"
## Dauerlaeufer: muessen loopen (siehe setup()).
const LOOPING_CLIPS := [ANIM_IDLE, ANIM_WALK, ANIM_RUN]

# bones (Dictionary name -> BoneAttachment3D), _dying, _death_t, _death_dir,
# _flinch, _land, _severed, _caps, outfit_mat und get_limb_mesh() werden von
# HumanoidRig geerbt und hier nur überschrieben.
var _inst: Node3D = null
var _skeleton: Skeleton3D = null
var _anim: AnimationPlayer = null
var _anim_library: NpcAnimLibrary = null
var _meshes: Array[MeshInstance3D] = []
var _model_id: String = ""
var _current_anim: String = ""
var _locomotion_mode: int = LocomotionMode.IDLE
var _idle_pose_clip := "idle_stand"
var _sitting := false
var _sit_native := false
var _sit_pose_clip := "sit_relaxed"
var _wound_discs: Array[MeshInstance3D] = []
## Phase 65: sichtbare Knochen an schweren Treffern (prozeduraler Mesh,
## Eltern = Knochen-Attachment wie die Wund-Discs; Respawn räumt auf).
var _bone_stubs: Array[MeshInstance3D] = []
var _bone_stubs_spawned := 0
var _bone_stub_mesh: CylinderMesh = null
## Phase 70: Zonen-Shader des ClothingSystem (1 Surface, 1 Material).
var clothing_mat: Material = null

# ---- Phase 53: Gesicht (4 Blendshapes der Scitizia-GLBs) + Death-Bones ----
const FACE_SHAPES := ["boca", "sorriso", "sobrancelha", "franze"]
const FACE_PRESETS := {
	"neutral": {},
	"smile": {"sorriso": 1.0},
	"yell": {"boca": 1.0, "sobrancelha": 0.75},
	"pain": {"franze": 1.0, "boca": 0.6},
	"wince": {"franze": 0.8, "sobrancelha": 0.6, "boca": 0.2},
	"fear": {"sobrancelha": 1.0, "boca": 0.7, "franze": 0.35},
	"anger": {"franze": 0.9, "sobrancelha": 0.2},
	"dead": {"boca": 0.75, "franze": 0.4},
}
const DEATH_BONES := {
	"head": "Cabeca",
	"body": "Coluna",
	"arm_l": "Braco_E", "arm_r": "Braco_D",
	"forearm_l": "Antebraco_E", "forearm_r": "Antebraco_D",
	"thigh_l": "Coxa_E", "thigh_r": "Coxa_D",
	"shin_l": "Canela_E", "shin_r": "Canela_D",
}

var _face_ready := false
var _face_mesh_map: Array = []     # [{mi: MeshInstance3D, idx: {shape -> int}}]
var _face_current := {"boca": 0.0, "sorriso": 0.0, "sobrancelha": 0.0, "franze": 0.0}
var _face_target := {"boca": 0.0, "sorriso": 0.0, "sobrancelha": 0.0, "franze": 0.0}
var _face_pulses: Array = []       # [{boca, franze, ..., t, decay}]
var _face_talking := false
var _face_talk_t := 0.0
## Phase 64: Visme-Engine (Lip-Sync auf Basis der Simlish-Silben).
## syllables[] = IOUs des VoiceManagers; Zeitstempel gleichmäßig,
## Hüllkurve sin(ort*PI) + Coartikulation (Folgesilbe wirkt 45 % vor).
const VISEME_TABLE := {
	"a": {"boca": 0.95, "sorriso": 0.05, "franze": 0.00, "sobrancelha": 0.10},
	"e": {"boca": 0.70, "sorriso": 0.30, "franze": 0.00, "sobrancelha": 0.05},
	"i": {"boca": 0.38, "sorriso": 0.85, "franze": 0.00, "sobrancelha": 0.15},
	"o": {"boca": 0.60, "sorriso": 0.00, "franze": 0.18, "sobrancelha": 0.05},
	"u": {"boca": 0.65, "sorriso": 0.00, "franze": 0.12, "sobrancelha": 0.05},
	"ei": {"boca": 0.55, "sorriso": 0.55, "franze": 0.00, "sobrancelha": 0.10},
	"au": {"boca": 0.80, "sorriso": 0.00, "franze": 0.20, "sobrancelha": 0.10},
	"eu": {"boca": 0.75, "sorriso": 0.15, "franze": 0.15, "sobrancelha": 0.10},
	"c": {"boca": 0.15, "sorriso": 0.00, "franze": 0.35, "sobrancelha": 0.05},
}
var _lipsync_active := false
var _lipsync_t := 0.0
var _lipsync_dur := 0.0
var _lipsync_syllables: Array = []
var _face_applied := {"boca": 0.0, "sorriso": 0.0, "sobrancelha": 0.0, "franze": 0.0}
var _rest_rot: Dictionary = {}     # Death-Bone key -> Ruhe-Quaternion

static var _disc_mesh: SphereMesh = null
static var _disc_mat: StandardMaterial3D = null


static func is_available(id: String) -> bool:
	return SkinLib.has_character(id)


func _process(delta: float) -> void:
	# AnimationPlayer läuft manuell: so kommen Locomotion-Tracks zuerst und
	# die zusätzliche Posenbibliothek danach als definierter Bone-Overlay.
	if _anim != null and _anim.is_playing():
		_anim.advance(delta)
	if _anim_library != null:
		_anim_library.tick(delta)
	# Phase 64 (Bugfix): Gesicht/Lipsync braucht ebenfalls einen Frame-Tick.
	update_face(delta)


func _ready() -> void:
	if _inst == null:
		setup(SkinLib.PLAYER_MODEL_ID)


## Modell setzen (rebuildt die Instanz). Liefert false, wenn das Modell fehlt.
func setup(id: String) -> bool:
	_teardown()
	_sitting = false
	_sit_native = false
	_locomotion_mode = LocomotionMode.IDLE
	_current_anim = ""
	_sit_pose_clip = "sit_relaxed"
	_idle_pose_clip = "idle_stand"
	var inst: Node3D = SkinLib.instantiate_character(id)
	if inst == null:
		return false
	_inst = inst
	_model_id = id
	add_child(_inst)
	_anim = _find_child_type(_inst, "AnimationPlayer") as AnimationPlayer
	_skeleton = _find_child_type(_inst, "Skeleton3D") as Skeleton3D
	_meshes.clear()
	_collect_meshes(_inst)
	_scan_face()
	_cache_rest_poses()
	_anim_library = NpcAnimLibrary.new()
	_anim_library.clip_event.connect(_on_pose_clip_event)
	if not _anim_library.setup(_skeleton, self):
		push_warning("NpcAnimLibrary: Skeleton unvollständig für %s" % id)
		_anim_library = null
	if _anim != null:
		_anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var sh := GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for mi in _meshes:
		mi.cast_shadow = sh
	if _skeleton != null:
		for key in BONE_MAP:
			var idx := _skeleton.find_bone(BONE_MAP[key])
			if idx < 0:
				continue
			var ba := BoneAttachment3D.new()
			ba.name = "att_" + key
			ba.bone_idx = idx
			_skeleton.add_child(ba)
			bones[key] = ba
	_face_target = {"boca": 0.0, "sorriso": 0.0, "sobrancelha": 0.0, "franze": 0.0}
	_face_current = {"boca": 0.0, "sorriso": 0.0, "sobrancelha": 0.0, "franze": 0.0}
	_face_pulses.clear()
	_face_talking = false
	if _anim != null:
		# Godots GLTF-Lader loopt nur Clips, deren Name mit "loop" oder "cycle"
		# beginnt oder endet (gltf_document.cpp) — parado/andar/correr blieben
		# sonst nach einem Durchlauf in der Endpose stehen, waehrend die Figur
		# weiterlaeuft. Dauerlaeufer deshalb hier explizit auf Loop setzen.
		for clip in LOOPING_CLIPS:
			if _anim.has_animation(clip):
				_anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
		if _anim.has_animation(ANIM_IDLE):
			_current_anim = ANIM_IDLE
			_anim.play(ANIM_IDLE)
		else:
			_current_anim = ""
	return _skeleton != null


func is_glb() -> bool:
	return true


func get_body_meshes() -> Array[MeshInstance3D]:
	return _meshes


func get_skeleton() -> Skeleton3D:
	return _skeleton


## Beim Tod einmal pausieren — Ragdoll-Drive (Pose-Override) ersetzt die Pose;
## der Clip laeuft nicht sichtbar weiter.
func pause_anim() -> void:
	if _anim != null:
		_anim.pause()
	if _anim_library != null:
		_anim_library.set_enabled(false)


func get_model_id() -> String:
	return _model_id


func has_bone(key: String) -> bool:
	return bones.has(key)


## Compat: Kein Wund-Shader beim GLB-Rig (Wunden sind Discs).
func ensure_wound_material() -> ShaderMaterial:
	return null


## Wechsel auf Polizei-/Uniform-Modell (nur Admin-Eventmarken; kostet eine
## Instanz — nur beim Setzen des Polizei-Flags aufgerufen, nicht pro Frame).
func set_character_id(id: String) -> void:
	if id == _model_id:
		return
	setup(id)


# ------------------------------------------------------------
# Lokomotion: echte Clips, geblendet; Feder-Impulse auf der Wurzel.
# ------------------------------------------------------------

func update_locomotion(delta: float, speed: float) -> void:
	if _dying:
		_update_death_fall(delta)
		return
	var previous_mode := _locomotion_mode
	if _sitting and speed >= WALK_ENTER_SPEED:
		set_sitting(false)
	if _sitting:
		_locomotion_mode = LocomotionMode.IDLE
	else:
		_update_locomotion_mode(maxf(speed, 0.0))
	var target := "sentar" if _sitting and _sit_native else ANIM_IDLE
	if not _sitting:
		match _locomotion_mode:
			LocomotionMode.WALK:
				target = ANIM_WALK
			LocomotionMode.RUN:
				target = ANIM_RUN
	if _anim != null and _anim.has_animation(target):
		if _current_anim != target:
			_anim.play(target, 0.25)
			_current_anim = target
		if target == ANIM_WALK:
			_anim.set_speed_scale(clampf(speed / 1.6, 0.6, 1.6))
		elif target == ANIM_RUN:
			_anim.set_speed_scale(clampf(speed / 4.2, 0.7, 1.6))
		else:
			_anim.set_speed_scale(1.0)
	if _anim_library != null:
		# Walking/running clears idle-only upper-body gestures; explicit AI/action
		# clips remain active until their state changes.
		var current_category: String = _anim_library.get_clip_category(_anim_library.get_clip_name())
		if current_category == "locomotion_transition" and _anim_library.is_finished():
			_anim_library.stop(0.16)
		if previous_mode != _locomotion_mode and current_category in ["idle", "locomotion_transition"]:
			var transition := ""
			if _locomotion_mode == LocomotionMode.WALK and previous_mode == LocomotionMode.IDLE:
				transition = "start_walk"
			elif _locomotion_mode == LocomotionMode.RUN:
				transition = "start_run"
			elif _locomotion_mode == LocomotionMode.IDLE:
				transition = "stop_run" if previous_mode == LocomotionMode.RUN else "stop_walk"
			if not transition.is_empty():
				_anim_library.play(transition, 0.12, 1.0, 0.9)
				current_category = "locomotion_transition"
		if _sitting and current_category != "sit":
			_anim_library.play(_sit_pose_clip, 0.25, 1.0, 0.8)
		elif _locomotion_mode != LocomotionMode.IDLE and current_category == "idle":
			_anim_library.stop(0.18)
		elif _locomotion_mode == LocomotionMode.IDLE and not _anim_library.is_active():
			_anim_library.play(_idle_pose_clip, 0.35, 1.0, 0.35)
	# Treffer-Rückstoß (HL2-artige Wurzel-Neigung, Feder-gedämpft).
	if _inst != null:
		var f := _flinch.update(Vector3.ZERO, delta)
		if f.length_squared() > 0.0004:
			_inst.rotation.x = clampf(-f.z * 0.12, -0.3, 0.3)
			_inst.rotation.z = clampf(-f.x * 0.10, -0.3, 0.3)
		else:
			_inst.rotation.x = 0.0
			_inst.rotation.z = 0.0
		var dip := _land.update(0.0, delta)
		_inst.position.y = (dip * 0.10) if absf(dip) > 0.001 else 0.0


func _update_locomotion_mode(speed: float) -> void:
	match _locomotion_mode:
		LocomotionMode.IDLE:
			if speed >= RUN_ENTER_SPEED:
				_locomotion_mode = LocomotionMode.RUN
			elif speed >= WALK_ENTER_SPEED:
				_locomotion_mode = LocomotionMode.WALK
		LocomotionMode.WALK:
			if speed >= RUN_ENTER_SPEED:
				_locomotion_mode = LocomotionMode.RUN
			elif speed <= WALK_EXIT_SPEED:
				_locomotion_mode = LocomotionMode.IDLE
		LocomotionMode.RUN:
			if speed <= WALK_EXIT_SPEED:
				_locomotion_mode = LocomotionMode.IDLE
			elif speed <= RUN_EXIT_SPEED:
				_locomotion_mode = LocomotionMode.WALK


func get_locomotion_mode() -> int:
	return _locomotion_mode


## Oneshot abspielen (pular/apontar/...). Liefert false, wenn Clip fehlt.
func play_clip(name: String, blend: float = 0.15, restart: bool = false) -> bool:
	# Eigene Posen-/Aktionsclips überlagern die eingebauten Locomotion-Clips.
	if _anim_library != null and _anim_library.has_clip(name):
		return _anim_library.play(name, blend, 1.0, 1.0, restart)
	if _anim == null or not _anim.has_animation(name):
		return false
	_anim.play(name, blend)
	_current_anim = name
	return true


func play_clip_at_speed(name: String, speed: float, blend: float = 0.15) -> bool:
	var safe_speed := maxf(speed, 0.0)
	if _anim_library != null and _anim_library.has_clip(name):
		return _anim_library.play(name, blend, safe_speed, 1.0, true)
	if _anim == null or not _anim.has_animation(name):
		return false
	_anim.play(name, blend, safe_speed)
	_current_anim = name
	return true


func stop_pose_clip(blend: float = 0.18) -> void:
	if _anim_library != null:
		_anim_library.stop(blend)


func get_pose_clip() -> String:
	return _anim_library.get_clip_name() if _anim_library != null else ""


func set_idle_variant(clip_name: String) -> bool:
	if _anim_library == null or _anim_library.get_clip_category(clip_name) != "idle":
		return false
	_idle_pose_clip = clip_name
	if _anim_library.get_clip_category(_anim_library.get_clip_name()) == "idle":
		_anim_library.play(_idle_pose_clip, 0.25, 1.0, 0.35)
	return true


## Sitz-API: native sentar-Clip als Unterkörper-Basis + prozedurales Oberkörper-Overlay.
## Park-/Dialog-Systeme können danach sit_phone, sit_eat oder sit_talk wählen.
func set_sitting(enabled: bool, pose_clip: String = "sit_relaxed") -> bool:
	if enabled:
		if _anim_library == null:
			return false
		var has_native_sit := _anim != null and _anim.has_animation("sentar")
		if has_native_sit and _anim_library.get_clip_category(pose_clip) != "sit":
			return false
		_sitting = true
		_locomotion_mode = LocomotionMode.IDLE
		_sit_native = has_native_sit
		if not _sit_native:
			# Die acht GLBs ohne importierte Clips nutzen eine eigene Vollpose.
			_sit_pose_clip = "sit_bench"
			_anim_library.play(_sit_pose_clip, 0.30, 1.0, 1.0)
			return true
		_sit_pose_clip = pose_clip
		_anim.play("sentar", 0.30)
		_anim.set_speed_scale(1.0)
		_current_anim = "sentar"
		_anim_library.play(_sit_pose_clip, 0.30, 1.0, 0.8)
		return true
	_sitting = false
	_sit_native = false
	_locomotion_mode = LocomotionMode.IDLE
	if _anim_library != null and _anim_library.get_clip_category(
		_anim_library.get_clip_name()
	) == "sit":
		_anim_library.stop(0.25)
	if _anim != null and _anim.has_animation(ANIM_IDLE):
		_anim.play(ANIM_IDLE, 0.30)
		_current_anim = ANIM_IDLE
	return true


func is_sitting() -> bool:
	return _sitting


func get_pose_event(clip_name: String, event_name: String, fallback: float = -1.0) -> float:
	if _anim_library == null:
		return fallback
	return _anim_library.get_clip_event(clip_name, event_name, fallback)


func _on_pose_clip_event(clip_name: String, event_name: String) -> void:
	pose_event.emit(clip_name, event_name)


## Phase 36-API (prozedurale Rig: Feder-Impuls). Hier: Wurzel-Impuls.
func flinch(world_dir: Vector3, strength: float = 0.6) -> void:
	if world_dir.length_squared() < 0.0001:
		return
	var local := global_transform.basis.inverse() * world_dir
	local.y = 0.0
	if local.length_squared() < 0.0001:
		local = Vector3(0.0, 0.0, -1.0)
	_flinch.vel += local.normalized() * clampf(strength, 0.1, 1.4) * 9.0


func land_dip(strength: float = 1.0) -> void:
	_land.vel -= 14.0 * clampf(strength, 0.3, 1.6)


## Aim/IK ist beim GLB-Rig Teil des Clip-Systems; Kept als No-op
## (Schnittstellen-Kompatibilität für Player/NPC-KI).
func aim_head(target_global: Vector3, weight: float) -> void:
	if _anim_library == null:
		return
	if weight <= 0.001:
		_anim_library.clear_look(0.2)
	else:
		_anim_library.set_look_at(target_global, 1.0, 0.12)


func aim_arm(_side: String, _target_global: Vector3, _pole_global: Vector3) -> void:
	pass


# ------------------------------------------------------------
# Wunden: Discs, die am Knochen kleben (Skinned-Mesh-sicher).
# ------------------------------------------------------------

func add_wound(local_pos: Vector3, radius: float) -> void:
	var hit_global := to_global(local_pos)
	var best: Node3D = null
	var best_d := 0.45
	for key in bones:
		var att: Node3D = bones[key]
		var d: float = att.global_position.distance_to(hit_global)
		if d < best_d:
			best_d = d
			best = att
	if best == null:
		return
	_ensure_disc_assets()
	var disc := MeshInstance3D.new()
	disc.name = "Wound"
	disc.mesh = _disc_mesh
	disc.material_override = _disc_mat
	disc.scale = Vector3.ONE * radius
	best.add_child(disc)
	disc.position = best.to_local(hit_global)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wound_discs.append(disc)



func get_wound_count() -> int:
	return mini(_wound_discs.size(), MAX_WOUNDS)


## Persistenter Knochen-Stub an einer offenen Wunde (schwerer Treffer,
## kein Abtrennen). local_pos = rig-lokal, world_dir = Treffer-Richtung.
func add_bone_stub(local_pos: Vector3, world_dir: Vector3) -> void:
	_ensure_bone_stub_assets()
	var hit_global := to_global(local_pos)
	var best: Node3D = null
	var best_d := 0.45
	for key in bones:
		var att: Node3D = bones[key]
		var d: float = att.global_position.distance_to(hit_global)
		if d < best_d:
			best_d = d
			best = att
	if best == null:
		return
	var stub := MeshInstance3D.new()
	stub.name = "BoneStub"
	stub.mesh = _bone_stub_mesh
	stub.material_override = MatLib.get_mat("bone")
	stub.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	best.add_child(stub)
	stub.position = best.to_local(hit_global)
	var in_dir := best.global_transform.basis.inverse() * world_dir.normalized()
	var tilt := Vector3(randf_range(-0.35, 0.35), 0.0, randf_range(-0.35, 0.35))
	stub.quaternion = Quaternion(Vector3.UP, (in_dir + tilt + Vector3.UP * 0.55).normalized())
	stub.position += in_dir * 0.03
	_bone_stubs.append(stub)
	_bone_stubs_spawned += 1


func _ensure_bone_stub_assets() -> void:
	if _bone_stub_mesh != null:
		return
	var c := CylinderMesh.new()
	c.top_radius = 0.009
	c.bottom_radius = 0.017
	c.height = 0.085
	c.radial_segments = 7
	_bone_stub_mesh = c


func get_bone_stub_count() -> int:
	return _bone_stubs.size()


func get_bone_stubs_spawned() -> int:
	return _bone_stubs_spawned


func clear_wounds() -> void:
	for disc in _wound_discs:
		if is_instance_valid(disc):
			disc.queue_free()
	_wound_discs.clear()
	for stub in _bone_stubs:
		if is_instance_valid(stub):
			stub.queue_free()
	_bone_stubs.clear()



# ------------------------------------------------------------
# Outfit (Kleiderschrank): voller Material-Ersatz wie beim alten Rig.
# ------------------------------------------------------------

func apply_outfit(mat: StandardMaterial3D) -> void:
	outfit_mat = mat
	var use: Material = mat if mat != null else MatLib.get_mat("humanoid")
	clothing_mat = null
	for mi in _meshes:
		mi.material_override = use


## Phase 70: Klamotten. Das Modell ist EIN Skinned-Mesh mit EINER Surface,
## darum ein gemeinsames Zonen-Material (Key "body") statt Teil-Materialien.
func apply_clothing(mats: Dictionary) -> void:
	var m: Variant = mats.get("body", null)
	clothing_mat = m if m is Material else null
	var use: Material = clothing_mat if clothing_mat != null else MatLib.get_mat("humanoid")
	for mi in _meshes:
		mi.material_override = use


# ------------------------------------------------------------
# Glied abtrennen: Bone-Pose-Scale auf 0 (keine Scale-Tracks in den
# Clips -> persistiert), Stumpf-Caps an den Eltern-Attachments.
# ------------------------------------------------------------

func sever(bone_name: String) -> Dictionary:
	if _severed.has(bone_name):
		return {}
	if _skeleton == null:
		return {}
	var att: Node3D = bones.get(bone_name)
	if att == null:
		return {}
	var pos := att.global_position
	var idx := _skeleton.find_bone(BONE_MAP[bone_name])
	if idx >= 0:
		_skeleton.set_bone_pose_scale(idx, Vector3(0.0001, 0.0001, 0.0001))
	_severed[bone_name] = true
	var parent_name: String = PARENT_OF.get(bone_name, "")
	if parent_name != "" and bones.has(parent_name):
		var parent_att: Node3D = bones[parent_name]
		_add_stump_cap(parent_att, parent_att.to_local(pos))
	return {"pos": pos, "kind": bone_name}


func is_severed(bone_name: String) -> bool:
	return _severed.get(bone_name, false)



## ------------------------------------------------------------
## Phase 55: Abgetrennte Teile mit dem ECHTEN GLB-Mesh (Skinned->starr
## eingefroren). Vertex-Split nach Summen-Einfluss der Nachfahren des
## Knochens (>= 0,5), bakt die AKTUELLE Pose (weltkonsistent zum
## Zeitpunkt des Treffers) und liefert ein eigenständiges Mesh.
## Rückgabe {} bei Fehler, sonst {mesh, materials, xf, aabb_c, aabb_s, kind}.
## ------------------------------------------------------------

## Nachfahren-Indizes (inkl. Self) eines Knochens als Bitmap-Dictionary.
func _bone_descendants(root_idx: int) -> Dictionary:
	var desc := {root_idx: true}
	var n := _skeleton.get_bone_count()
	for i in n:
		var p := _skeleton.get_bone_parent(i)
		if p >= 0 and desc.get(p, false):
			desc[i] = true
	return desc


func extract_part(limb: String) -> Dictionary:
	if _skeleton == null or _inst == null:
		return {}
	var bone_name: String = BONE_MAP.get(limb, "")
	if bone_name == "":
		return {}
	var bone_idx := _skeleton.find_bone(bone_name)
	if bone_idx < 0:
		return {}
	var desc := _bone_descendants(bone_idx)
	var bone_count := _skeleton.get_bone_count()
	var cur: Array[Transform3D] = []
	var rest: Array[Transform3D] = []
	for i in bone_count:
		cur.append(_skeleton.get_bone_global_pose(i))
	for i in bone_count:
		rest.append(_skeleton.get_bone_global_rest(i))
	var skel_world := _skeleton.global_transform
	var skel_inv := skel_world.affine_inverse()
	var bone_world := skel_world * cur[bone_idx]
	var part_xf := bone_world
	var inv_part := part_xf.affine_inverse()
	# world_v = mi_world * Summe_i w_i * (pose_i * rest_i^-1) * v
	var out_mesh := ArrayMesh.new()
	var out_materials: Array = []
	var global_min := Vector3(INF, INF, INF)
	var global_max := Vector3(-INF, -INF, -INF)
	for mi in _meshes:
		var src: Mesh = mi.mesh
		if src == null:
			continue
		for s in src.get_surface_count():
			var arr: Array = src.surface_get_arrays(s)
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
			var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] if arr[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			var bones_arr: PackedInt32Array = arr[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
			if bones_arr == null or weights == null or verts.is_empty():
				continue
			var influence: int = bones_arr.size() / max(1, verts.size())
			if influence <= 0:
				continue
			var order: PackedInt32Array = idx if idx.size() > 0 else _seq_range(verts.size())
			# Knochen-Chain-Gewichte (Summe der Einflüsse auf Nachfahren) je Vertex.
			var chain_w := PackedFloat32Array()
			chain_w.resize(verts.size())
			for vi in verts.size():
				var sum := 0.0
				for k in influence:
					var bi := bones_arr[vi * influence + k]
					if desc.get(bi, false):
						sum += weights[vi * influence + k]
				chain_w[vi] = sum
			# Vertex-Mapping alt->neu (nur Nachfahren-dominierte Vertices).
			var remap: Dictionary = {}
			var nv_pos := PackedVector3Array()
			var nv_norm := PackedVector3Array()
			var nv_uv := PackedVector2Array()
			var keep_idx := PackedInt32Array()
			for vi in verts.size():
				if chain_w[vi] < 0.5:
					continue
				var p := verts[vi]
				var n := norms[vi] if norms.size() == verts.size() else Vector3.UP
				var skin_p := Vector3.ZERO
				var skin_n := Vector3.ZERO
				for k in influence:
					var bi := bones_arr[vi * influence + k]
					var w := weights[vi * influence + k]
					if w <= 0.0:
						continue
					var m := cur[bi] * rest[bi].affine_inverse()
					skin_p += w * (m * p)
					var mb := m.basis.orthonormalized()
					skin_n += w * (mb * n)
				var world_p := skel_world * skin_p
				var world_n := (skel_world.basis.orthonormalized() * skin_n).normalized()
				var lp := inv_part * world_p
				var ln := (part_xf.basis.orthonormalized().inverse() * world_n).normalized()
				remap[vi] = nv_pos.size()
				nv_pos.append(lp)
				nv_norm.append(ln)
				nv_uv.append(uvs[vi] if uvs.size() == verts.size() else Vector2.ZERO)
				global_min = global_min.min(lp)
				global_max = global_max.max(lp)
			for t in range(0, order.size(), 3):
				var a := order[t]
				var b := order[t + 1]
				var c := order[t + 2]
				if remap.has(a) and remap.has(b) and remap.has(c):
					keep_idx.append(remap[a]); keep_idx.append(remap[b]); keep_idx.append(remap[c])
			if nv_pos.is_empty() or keep_idx.is_empty():
				continue
			var surf := []
			surf.resize(Mesh.ARRAY_MAX)
			surf[Mesh.ARRAY_VERTEX] = nv_pos
			surf[Mesh.ARRAY_NORMAL] = nv_norm
			surf[Mesh.ARRAY_TEX_UV] = nv_uv
			surf[Mesh.ARRAY_INDEX] = keep_idx
			out_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surf)
			# Material übernehmen, aber beidseitig rendern (offene Schnittkante).
			var sm := src.surface_get_material(s)
			var mat := _part_material(sm)
			out_materials.append(mat)
	if out_mesh.get_surface_count() == 0:
		return {}
	for i in out_materials.size():
		out_mesh.surface_set_material(i, out_materials[i])
	var c := (global_min + global_max) * 0.5
	var sz := (global_max - global_min).max(Vector3(0.08, 0.08, 0.08))
	return {"mesh": out_mesh, "materials": out_materials, "xf": part_xf, "aabb_c": c, "aabb_s": sz, "kind": limb}


## Material fürs Abtrenn-Teil: Original, aber beidseitig (offene Kante).
func _part_material(sm: Material) -> Material:
	if sm is StandardMaterial3D:
		var m: StandardMaterial3D = (sm as StandardMaterial3D).duplicate()
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		return m
	return sm


func _seq_range(n: int) -> PackedInt32Array:
	var a := PackedInt32Array()
	a.resize(n)
	for i in n:
		a[i] = i
	return a


func _add_stump_cap(parent_att: Node3D, local_pos: Vector3) -> void:
	var dir := local_pos.normalized()
	if dir.length() < 0.01:
		dir = Vector3.UP
	for cap_kind in ["flesh", "bone"]:
		var mi := MeshInstance3D.new()
		mi.mesh = HumanoidRig._get_cap_mesh(cap_kind)
		mi.material_override = MatLib.get_mat("flesh" if cap_kind == "flesh" else "bone")
		mi.position = local_pos if cap_kind == "flesh" else local_pos + dir * 0.03
		mi.quaternion = Quaternion(Vector3.UP, dir)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent_att.add_child(mi)
		_caps.append(mi)


# ------------------------------------------------------------
# Tod: gewurzelte Pose-Animation (kein Physik-Ragdoll mehr).
# ------------------------------------------------------------

func start_death_fall(dir_sign: float, style: String = "back") -> void:
	_dying = true
	_death_t = 0.0
	_death_dir = dir_sign
	_death_style = style if style in ["back", "forward", "slump", "headshot"] else "back"
	set_face_expression("dead")
	if _anim != null:
		_anim.pause()
	if _anim_library != null:
		_anim_library.set_enabled(false)


func _set_pose_offset(key: String, offset: Quaternion) -> void:
	if _skeleton == null or not _rest_rot.has(key):
		return
	var idx := _skeleton.find_bone(DEATH_BONES[key])
	if idx < 0:
		return
	_skeleton.set_bone_pose_rotation(idx, _rest_rot[key] * offset)


func _update_death_fall(delta: float) -> void:
	# Phase 65: Sterbeanimation mit Post-Settle-Phase (1.35 statt 1.0):
	# Auskling-Wippe + Kopf-Loll nach dem Fall — wirkt wie ein echtes
	# Aufschlagen statt "eingefroren in der Luft".
	_death_t = minf(1.35, _death_t + delta * 2.3)
	var t := smoothstep(0.0, 1.0, minf(_death_t, 1.0))
	var s := clampf((_death_t - 1.0) / 0.35, 0.0, 1.0)   # Settle 0..1
	var settle_dir := -1.0 if _death_style in ["back", "headshot"] else (1.0 if _death_style == "forward" else 0.18)
	var settle := sin(s * PI) * 0.10 * (1.0 - s)          # Wippe, gedämpft
	var loll := s * 0.22                                  # Kopf sinkt nach vorn
	var flail := sin(_death_t * 8.0) * (1.0 - t) * 0.55
	var flail_r := sin(_death_t * 8.0 - 0.9) * (1.0 - t) * 0.55   # rechte Seite versetzt
	var qx := Vector3.RIGHT
	var qy := Vector3.UP
	var qz := Vector3.BACK
	match _death_style:
		"forward": # Gesicht-voran: Arme vorausgestreckt, Kopf gesenkt.
			rotation.x = 1.42 * t + settle_dir * settle
			position.y = 0.30 * t - 0.05 * s
			position.z = -0.26 * t * _death_dir
			_set_pose_offset("arm_l", Quaternion(qx, -1.15 * t) * Quaternion(qz, -flail))
			_set_pose_offset("arm_r", Quaternion(qx, -1.15 * t) * Quaternion(qz, flail_r))
			_set_pose_offset("body", Quaternion(qx, 0.18 * t))
			_set_pose_offset("head", Quaternion(qx, -0.35 * t + loll))
		"slump":   # Knie knicken + absacken (Verbluten/Kollaps).
			rotation.x = 0.18 * t + settle_dir * settle
			position.y = -0.62 * t - 0.04 * s
			_set_pose_offset("thigh_l", Quaternion(qx, -1.3 * t))
			_set_pose_offset("thigh_r", Quaternion(qx, -1.3 * t))
			_set_pose_offset("shin_l", Quaternion(qx, 1.7 * t))
			_set_pose_offset("shin_r", Quaternion(qx, 1.7 * t))
			_set_pose_offset("body", Quaternion(qx, 0.30 * t + settle * 0.6))
			_set_pose_offset("head", Quaternion(qx, 0.5 * t + loll * 0.7))
		"headshot": # Wie Rückwärts-Sturz + Torso-Twist + Kopf-Snap-Back.
			rotation.x = -1.5 * t * _death_dir + settle_dir * settle
			rotation.y = 0.38 * t * _death_dir   # heftiger Torso-Twist
			position.y = 0.25 * t - 0.04 * s
			position.z = 0.30 * t * _death_dir
			_set_pose_offset("arm_l", Quaternion(qz, 1.05 * t + flail))
			_set_pose_offset("arm_r", Quaternion(qz, -1.05 * t - flail_r))
			_set_pose_offset("body", Quaternion(qx, -0.15 * t) * Quaternion(qy, 0.25 * t))
			_set_pose_offset("head", Quaternion(qx, -0.95 * t + loll) * Quaternion(qy, 0.4 * t))
		_: # back — Sturz nach hinten mit Arm-Flattern (abklingend, versetzt) + Knie-Knick.
			rotation.x = -1.45 * t * _death_dir + settle_dir * settle
			position.y = 0.22 * t - 0.04 * s
			position.z = 0.30 * t * _death_dir
			_set_pose_offset("arm_l", Quaternion(qz, 0.78 * t + flail))
			_set_pose_offset("arm_r", Quaternion(qz, -0.78 * t - flail_r))
			_set_pose_offset("thigh_l", Quaternion(qx, 0.3 * t))
			_set_pose_offset("thigh_r", Quaternion(qx, -0.2 * t))
			_set_pose_offset("head", Quaternion(qx, 0.15 * t + loll))
	if _death_t >= 1.35:
		_dying = false


## Bind-Pose wiederherstellen (Respawn/Pool-Reuse).
func reset_bind_pose() -> void:
	_sitting = false
	_sit_native = false
	# Pool reuse must restart locomotion from the neutral state; otherwise a
	# prior RUN mode can emit a stale stop_run overlay on the next idle update.
	_locomotion_mode = LocomotionMode.IDLE
	if _anim_library != null:
		_anim_library.stop(0.001)
		_anim_library.set_enabled(true)
	if _anim != null:
		_anim.play(ANIM_IDLE, 0.0)
		_current_anim = ""
	if _skeleton != null:
		_skeleton.clear_bones_global_pose_override()
	if _skeleton != null:
		for key in BONE_MAP:
			var idx := _skeleton.find_bone(BONE_MAP[key])
			if idx >= 0:
				_skeleton.set_bone_pose_scale(idx, Vector3.ONE)
	_severed.clear()
	for cap in _caps:
		if is_instance_valid(cap):
			cap.queue_free()
	_caps.clear()
	_dying = false
	_death_t = 0.0
	_death_style = "back"
	if _skeleton != null:
		for key in _rest_rot:
			var idx := _skeleton.find_bone(DEATH_BONES[key])
			if idx >= 0:
				_skeleton.set_bone_pose_rotation(idx, _rest_rot[key])
	set_face_expression("neutral")
	_face_pulses.clear()
	_face_talking = false
	rotation = Vector3.ZERO
	position = Vector3.ZERO
	if _inst != null:
		_inst.rotation = Vector3.ZERO
		_inst.position = Vector3.ZERO
	if _anim != null:
		_current_anim = ANIM_IDLE
		_anim.play(ANIM_IDLE)
		_anim.set_speed_scale(1.0)
	clear_wounds()




# ------------------------------------------------------------
# Phase 53: Gesicht (Blendshapes) + Ruheposen-Cache
# ------------------------------------------------------------

func _cache_rest_poses() -> void:
	_rest_rot.clear()
	if _skeleton == null:
		return
	for key in DEATH_BONES:
		var idx := _skeleton.find_bone(DEATH_BONES[key])
		if idx < 0:
			continue
		_rest_rot[key] = _skeleton.get_bone_rest(idx).basis.get_rotation_quaternion()


func _scan_face() -> void:
	_face_mesh_map.clear()
	_face_ready = false
	for mi in _meshes:
		var mesh: Mesh = mi.mesh
		if mesh == null or not (mesh is ArrayMesh):
			continue
		var amesh: ArrayMesh = mesh as ArrayMesh
		var count := amesh.get_blend_shape_count()
		if count <= 0:
			continue
		var idx := {}
		for i in count:
			var shape := String(amesh.get_blend_shape_name(i))
			if shape in FACE_SHAPES:
				idx[shape] = i
		if not idx.is_empty():
			_face_mesh_map.append({"mi": mi, "idx": idx})
	_face_ready = not _face_mesh_map.is_empty()


func face_available() -> bool:
	return _face_ready


func set_face_expression(preset: String) -> void:
	var p: Dictionary = FACE_PRESETS.get(preset, FACE_PRESETS["neutral"])
	for shape in FACE_SHAPES:
		_face_target[shape] = float(p.get(shape, 0.0))


func face_pulse(kind: String, amp: float = 1.0, decay: float = 1.0) -> void:
	var p := {"t": 0.0, "decay": maxf(decay, 0.05)}
	match kind:
		"pain":
			p["boca"] = 0.6 * amp
			p["franze"] = 1.0 * amp
		"wince":
			p["boca"] = 0.25 * amp
			p["franze"] = 0.7 * amp
			p["sobrancelha"] = 0.5 * amp
		"yell":
			p["boca"] = 1.0 * amp
			p["sobrancelha"] = 0.75 * amp
		_:
			p["boca"] = 0.5 * amp
	_face_pulses.append(p)


func set_face_talking(enabled: bool) -> void:
	_face_talking = enabled


## Phase 64: Lip-Sync starten (syllables aus BerlinDialogueBank/VoiceManager,
## duration = Stream-Dauer). Gilt für beide Rig-Typen via NpcDummy-Passthrough.
func face_start_lipsync(syllables: Array, duration: float, _seed: int = 0) -> void:
	if syllables.is_empty() or duration <= 0.0:
		_lipsync_active = false
		return
	_lipsync_syllables = syllables.duplicate()
	_lipsync_dur = duration
	_lipsync_t = 0.0
	_lipsync_active = true
	_face_talk_t = 0.0   # sinusoidaler Talk-Pfad bleibt, wird aber überdeckt


func face_stop_lipsync() -> void:
	_lipsync_active = false
	_lipsync_t = 0.0
	_lipsync_syllables.clear()


func lipsync_active() -> bool:
	return _lipsync_active


## Visme-Klasse aus einer Simlish-Silbe (2er-Diphthonge zuerst).
func _viseme_class(syl: String) -> String:
	var s := syl.to_lower()
	if s.contains("ei"):
		return "ei"
	if s.contains("au"):
		return "au"
	if s.contains("eu"):
		return "eu"
	if s.ends_with("a") or s.contains("a"):
		return "a"
	if s.ends_with("i") or s.contains("i"):
		return "i"
	if s.ends_with("u") or s.contains("u"):
		return "u"
	if s.ends_with("o") or s.contains("o"):
		return "o"
	if s.ends_with("e") or s.contains("e"):
		return "e"
	return "c"


## Hüllkurve der aktuellen Silbe + Coartikulation der Folgesilbe (45 % Vorwirkung).
func _lipsync_sample() -> Dictionary:
	var n := _lipsync_syllables.size()
	var out := {"boca": 0.0, "sorriso": 0.0, "franze": 0.0, "sobrancelha": 0.0}
	if n <= 0:
		return out
	var seg := _lipsync_dur / float(n)
	var idx := clampi(int(_lipsync_t / seg), 0, n - 1)
	var local := clampf((_lipsync_t - float(idx) * seg) / seg, 0.0, 1.0)
	var cls: String = _viseme_class(str(_lipsync_syllables[idx]))
	var cur: Dictionary = VISEME_TABLE[cls]
	var env := sin(local * PI)
	var nxt_cls: String = _viseme_class(str(_lipsync_syllables[mini(idx + 1, n - 1)]))
	var nxt: Dictionary = VISEME_TABLE[nxt_cls]
	# Antizipation: Folgesilbe wirkt erst in der zweiten Segment-Hälfte
	# (smoothstep 0.55→1.0) — Coartikulation ohne negative Hülkurven.
	var anticipation := smoothstep(0.55, 1.0, local)
	for shape in ["boca", "sorriso", "franze", "sobrancelha"]:
		var v := float(cur[shape]) * env + 0.30 * float(nxt[shape]) * anticipation
		out[shape] = clampf(v, 0.0, 1.0)
	# Betonte Silbe (jede 3.) — leichter Brauen-Akzent.
	if idx % 3 == 0:
		out["sobrancelha"] = clampf(float(out["sobrancelha"]) + 0.10 * env, 0.0, 1.0)
	return out


func update_face(delta: float) -> void:
	if not _face_ready:
		return
	var step := 6.0 * delta
	for shape in FACE_SHAPES:
		_face_current[shape] = move_toward(float(_face_current[shape]), float(_face_target[shape]), step)
	var lipsync := {"boca": 0.0, "sorriso": 0.0, "sobrancelha": 0.0, "franze": 0.0}
	if _lipsync_active:
		_lipsync_t += delta
		lipsync = _lipsync_sample()
		if _lipsync_t >= _lipsync_dur:
			_lipsync_active = false
	var pulse_sum := {"boca": 0.0, "sorriso": 0.0, "sobrancelha": 0.0, "franze": 0.0}
	var alive: Array = []
	for p in _face_pulses:
		p["t"] = float(p["t"]) + delta
		var e := maxf(0.0, 1.0 - float(p["t"]) / float(p["decay"]))
		if e <= 0.0:
			continue
		for shape in FACE_SHAPES:
			if p.has(shape):
				pulse_sum[shape] += float(p[shape]) * e
		alive.append(p)
	_face_pulses = alive
	var talk := 0.0
	if _face_talking and not _lipsync_active:
		_face_talk_t += delta
		var w := 0.5 + 0.5 * sin(_face_talk_t * 11.0)
		var w2 := 0.5 + 0.5 * sin(_face_talk_t * 17.3 + 1.3)
		talk = 0.15 + 0.45 * w + 0.15 * w2
	for shape in FACE_SHAPES:
		var v: float = clampf(float(_face_current[shape]) + float(pulse_sum[shape]) + float(lipsync[shape]) + (talk if shape == "boca" else 0.0), 0.0, 1.0)
		_face_applied[shape] = v
		if absf(v - float(_face_applied.get(shape + "_last", -1.0))) > 0.01:
			_face_applied[shape + "_last"] = v
			for entry in _face_mesh_map:
				var mi: MeshInstance3D = entry["mi"]
				var idx: Dictionary = entry["idx"]
				if idx.has(shape):
					mi.set_blend_shape_value(int(idx[shape]), v)


func get_face_weight(shape: String) -> float:
	return float(_face_applied.get(shape, 0.0))


func get_face_blend_count() -> int:
	return _face_mesh_map.size()


# ------------------------------------------------------------
# Intern
# ------------------------------------------------------------

func _teardown() -> void:
	for disc in _wound_discs:
		if is_instance_valid(disc):
			disc.free()
	_wound_discs.clear()
	for cap in _caps:
		if is_instance_valid(cap):
			cap.free()
	_caps.clear()
	bones.clear()
	_meshes.clear()
	_severed.clear()
	_die_free_inst()


func _die_free_inst() -> void:
	_anim_library = null
	if _inst != null and is_instance_valid(_inst):
		_inst.queue_free()
	_inst = null
	_skeleton = null
	_anim = null
	_current_anim = ""


func _find_child_type(node: Node, type_name: String) -> Node:
	var stack: Array = [node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n.is_class(type_name):
			return n
		for c in n.get_children():
			stack.append(c)
	return null


func _collect_meshes(node: Node) -> void:
	var stack: Array = [node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			_meshes.append(n as MeshInstance3D)
		for c in n.get_children():
			stack.append(c)


static func _ensure_disc_assets() -> void:
	if _disc_mesh != null:
		return
	var s := SphereMesh.new()
	s.radius = 1.0
	s.height = 2.0
	s.radial_segments = 8
	s.rings = 6
	_disc_mesh = s
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.28, 0.02, 0.02)
	m.roughness = 0.35
	m.metallic = 0.0
	_disc_mat = m
