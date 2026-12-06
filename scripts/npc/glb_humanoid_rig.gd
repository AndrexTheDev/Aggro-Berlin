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
const PARENT_OF := {
	"head": "body", "arm_l": "body", "arm_r": "body",
	"forearm_l": "arm_l", "forearm_r": "arm_r",
	"thigh_l": "body", "thigh_r": "body",
	"shin_l": "thigh_l", "shin_r": "thigh_r",
}
const ANIM_IDLE := "parado"
const ANIM_WALK := "andar"
const ANIM_RUN := "correr"
const ANIM_JUMP := "pular"
const ANIM_AIM := "apontar"
const ANIM_PUSH := "empurrar"
const ANIM_WAVE := "acenar"
const ANIM_CHEER := "torcer"
const MAX_WOUNDS := 12

# bones (Dictionary name -> BoneAttachment3D), _dying, _death_t, _death_dir,
# _flinch, _land, _severed, _caps, outfit_mat und get_limb_mesh() werden von
# HumanoidRig geerbt und hier nur überschrieben.
var _inst: Node3D = null
var _skeleton: Skeleton3D = null
var _anim: AnimationPlayer = null
var _meshes: Array[MeshInstance3D] = []
var _model_id: String = ""
var _current_anim: String = ""
var _wound_discs: Array[MeshInstance3D] = []

static var _disc_mesh: SphereMesh = null
static var _disc_mat: StandardMaterial3D = null


static func is_available(id: String) -> bool:
	return SkinLib.has_character(id)


func _ready() -> void:
	if _inst == null:
		setup(SkinLib.PLAYER_MODEL_ID)


## Modell setzen (rebuildt die Instanz). Liefert false, wenn das Modell fehlt.
func setup(id: String) -> bool:
	_teardown()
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
	if _anim != null:
		_current_anim = ANIM_IDLE
		_anim.play(ANIM_IDLE)
	return _skeleton != null


func is_glb() -> bool:
	return true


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
	var target := ANIM_IDLE
	if speed >= 3.4:
		target = ANIM_RUN
	elif speed >= 0.4:
		target = ANIM_WALK
	if _anim != null and _current_anim != target:
		_anim.play(target, 0.25)
		_current_anim = target
		if target == ANIM_WALK:
			_anim.set_speed_scale(clampf(speed / 1.6, 0.6, 1.6))
		elif target == ANIM_RUN:
			_anim.set_speed_scale(clampf(speed / 4.2, 0.7, 1.6))
		else:
			_anim.set_speed_scale(1.0)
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


## Oneshot abspielen (pular/apontar/...). Liefert false, wenn Clip fehlt.
func play_clip(name: String, blend: float = 0.15) -> bool:
	if _anim == null:
		return false
	if not _anim.has_animation(name):
		return false
	_anim.play(name, blend)
	_current_anim = name
	return true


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
func aim_head(_target_global: Vector3, _weight: float) -> void:
	pass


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


func clear_wounds() -> void:
	for disc in _wound_discs:
		if is_instance_valid(disc):
			disc.queue_free()
	_wound_discs.clear()



# ------------------------------------------------------------
# Outfit (Kleiderschrank): voller Material-Ersatz wie beim alten Rig.
# ------------------------------------------------------------

func apply_outfit(mat: StandardMaterial3D) -> void:
	outfit_mat = mat
	var use: Material = mat if mat != null else MatLib.get_mat("humanoid")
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

func start_death_fall(dir_sign: float) -> void:
	_dying = true
	_death_t = 0.0
	_death_dir = dir_sign
	if _anim != null:
		_anim.pause()


func _update_death_fall(delta: float) -> void:
	_death_t = minf(1.0, _death_t + delta * 2.2)
	var t := smoothstep(0.0, 1.0, _death_t)
	rotation.x = -1.45 * t * _death_dir
	position.y = 0.22 * t
	position.z = 0.30 * t * _death_dir
	if _death_t >= 1.0:
		_dying = false


## Bind-Pose wiederherstellen (Respawn/Pool-Reuse).
func reset_bind_pose() -> void:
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
