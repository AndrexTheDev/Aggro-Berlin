class_name HumanoidRig
extends Node3D
## ============================================================
## HumanoidRig — Prozedurales 10-Bone-Skelett (Phase 2)
## ------------------------------------------------------------
## PERFORMANCE:
##  * 10 Pivot-Nodes (body/head/2xArm/2xForearm/2xThigh/2xShin),
##    KEIN Skin-Import, KEIN AnimationPlayer. Meshes statisch gecacht
##    und über ALLE NPCs/Spieler/Ragdolls geteilt (1 Mesh im VRAM).
##  * Vertex-Colors statt 4 Materialien -> 1 Material ("humanoid"),
##    1 Draw Call pro Körperteil, keine State-Wechsel zwischen NPCs.
##  * Lauf-Anim = 6 Sinus-Schwünge + 2 Knie-Beugen (O(1), keine Tracks).
##  * Wunden: EIN ShaderMaterial pro verwundetem NPC (12x vec4-Uniform),
##    lazy erzeugt, bei Respawn wieder auf das geteilte Basis-Material
##    zurückgesetzt -> keine Material-Leaks.
##  * Todes-Fall (>25 m LOD) = reine Bone-Transformation, 0 Physik.
## ============================================================

const BONE_ORDER := ["body", "head", "arm_l", "forearm_l", "arm_r", "forearm_r", "thigh_l", "shin_l", "thigh_r", "shin_r"]
const MAX_WOUNDS := 12

const COL_JACKET := Color(0.12, 0.13, 0.15)
const COL_PANTS := Color(0.18, 0.18, 0.22)
const COL_SKIN := Color(0.72, 0.55, 0.44)
const COL_BOOTS := Color(0.08, 0.08, 0.09)

# name, parent, local_pos, mesh_size, mesh_offset, color, boot?
const SPECS := [
	{"n": "body", "p": "", "pos": Vector3(0, 0.95, 0), "size": Vector3(0.42, 0.60, 0.24), "off": Vector3(0, 0.30, 0), "col": COL_JACKET},
	{"n": "head", "p": "body", "pos": Vector3(0, 0.60, 0), "size": Vector3(0.22, 0.26, 0.22), "off": Vector3(0, 0.15, 0), "col": COL_SKIN},
	{"n": "arm_l", "p": "body", "pos": Vector3(-0.28, 0.50, 0), "size": Vector3(0.11, 0.30, 0.11), "off": Vector3(0, -0.15, 0), "col": COL_JACKET},
	{"n": "forearm_l", "p": "arm_l", "pos": Vector3(0, -0.30, 0), "size": Vector3(0.10, 0.28, 0.10), "off": Vector3(0, -0.14, 0), "col": COL_SKIN},
	{"n": "arm_r", "p": "body", "pos": Vector3(0.28, 0.50, 0), "size": Vector3(0.11, 0.30, 0.11), "off": Vector3(0, -0.15, 0), "col": COL_JACKET},
	{"n": "forearm_r", "p": "arm_r", "pos": Vector3(0, -0.30, 0), "size": Vector3(0.10, 0.28, 0.10), "off": Vector3(0, -0.14, 0), "col": COL_SKIN},
	{"n": "thigh_l", "p": "body", "pos": Vector3(-0.12, 0, 0), "size": Vector3(0.14, 0.44, 0.14), "off": Vector3(0, -0.22, 0), "col": COL_PANTS},
	{"n": "shin_l", "p": "thigh_l", "pos": Vector3(0, -0.44, 0), "size": Vector3(0.13, 0.42, 0.13), "off": Vector3(0, -0.21, 0), "col": COL_PANTS, "boot": true},
	{"n": "thigh_r", "p": "body", "pos": Vector3(0.12, 0, 0), "size": Vector3(0.14, 0.44, 0.14), "off": Vector3(0, -0.22, 0), "col": COL_PANTS},
	{"n": "shin_r", "p": "thigh_r", "pos": Vector3(0, -0.44, 0), "size": Vector3(0.13, 0.42, 0.13), "off": Vector3(0, -0.21, 0), "col": COL_PANTS, "boot": true},
]

static var _mesh_cache: Dictionary = {}
static var _hero_mesh_cache: Dictionary = {}
static var _cap_cache: Dictionary = {}
static var _wound_shader: Shader = null

## Phase 35: Hero-Skin (nur Spieler) — skulpturale, nicht-blockige Körperteile
## (gerundete Limbs, Ei-Kopf mit Gesicht, Hände/Füße) statt Boxen. Struktur
## (Bones/Parts/Material) bleibt identisch -> Gore/Outfit/IK/Ragdoll funktionieren.
var hero: bool = false

var _flinch := ProcAnim.SpringV3.new()   # Phase 36: Treffer-Rückstoß (prozedural)
var _land := ProcAnim.Spring.new()       # Phase 36: Lande-Dip (prozedurale Feder)

var bones: Dictionary = {}        # name -> Node3D (Pivot)
var parts: Dictionary = {}        # name -> MeshInstance3D
var _bind: Dictionary = {}        # name -> lokale Bind-Pose
var _parent_of: Dictionary = {}   # name -> Eltern-Bone-Name
var _phase: float = 0.0
var _wound_mat: ShaderMaterial = null
var _wounds: Array[Vector4] = []
var _wound_total: int = 0
var _dying: bool = false
var _death_t: float = 0.0
var _death_dir: float = 1.0
var _severed: Dictionary = {}
var _caps: Array[MeshInstance3D] = []
var _death_style: String = "back"


func is_glb() -> bool:
	return false


## Basis-API: prozedurales Rig hat kein Skeleton3D. GLBHumanoidRig überschreibt.
func get_skeleton() -> Skeleton3D:
	return null


## Phase 88: Kompatible Clip-API. Das prozedurale Rig hat keine zusätzlichen
## GLB-Clips; GLBHumanoidRig überlagert seine mitgelieferten Locomotion-Tracks.
func play_clip(_name: String, _blend: float = 0.15, _restart: bool = false) -> bool:
	return false


func play_clip_at_speed(_name: String, _speed: float, _blend: float = 0.15) -> bool:
	return false


func stop_pose_clip(_blend: float = 0.18) -> void:
	pass


func get_pose_clip() -> String:
	return ""


func set_sitting(_enabled: bool, _pose_clip: String = "sit_relaxed") -> bool:
	return false


func is_sitting() -> bool:
	return false


func _ready() -> void:
	_build()


func _build() -> void:
	if _wound_shader == null:
		_wound_shader = load("res://scripts/gore/wound.gdshader")
	var base_mat := MatLib.get_mat("humanoid")
	for spec in SPECS:
		var n: String = spec["n"]
		var pivot := Node3D.new()
		pivot.name = n
		pivot.position = spec["pos"]
		var parent_name: String = spec["p"]
		_parent_of[n] = parent_name
		if parent_name == "":
			add_child(pivot)
		else:
			bones[parent_name].add_child(pivot)
		bones[n] = pivot
		_bind[n] = pivot.transform
		var mi := MeshInstance3D.new()
		mi.mesh = _get_hero_mesh(spec) if hero else _get_part_mesh(spec)
		mi.material_override = base_mat
		mi.position = spec["off"]
		pivot.add_child(mi)
		parts[n] = mi


## Lauf-/Idle-Animation: rein prozedural, keine Assets. speed in m/s.
func update_locomotion(delta: float, speed: float) -> void:
	var weight := clampf(speed / 7.0, 0.0, 1.0)
	_phase += delta * maxf(speed, 0.4) * 1.9
	# Phase 42 (Detail): Fußsatz shapen — sin^0.8 legt den Fuß schneller
	# auf und hebt ihn langsamer ab (natürlicher Gang statt Metronom).
	var raw_swing := sin(_phase)
	var swing := signf(raw_swing) * pow(absf(raw_swing), 0.8) * 0.65 * weight
	# Arme pendeln phasenverzögert (Trägheit ~0.45 rad) und gegenläufig.
	var arm_raw := sin(_phase - 0.45)
	var arm_swing := signf(arm_raw) * pow(absf(arm_raw), 0.8) * 0.65 * weight
	# Ellenbogen-Pump: der sich nach vorne schwingende Arm beugt stärker.
	var elbow_l := maxf(0.0, -sin(_phase - 0.45)) * weight
	var elbow_r := maxf(0.0, sin(_phase - 0.45)) * weight
	bones["thigh_l"].rotation.x = swing
	bones["thigh_r"].rotation.x = -swing
	# Knie beugen nur nach hinten (Shin rotiert positiv um X).
	bones["shin_l"].rotation.x = maxf(0.0, -swing) * 0.9 + weight * 0.08
	bones["shin_r"].rotation.x = maxf(0.0, swing) * 0.9 + weight * 0.08
	bones["arm_l"].rotation.x = -arm_swing * 0.8
	bones["arm_r"].rotation.x = arm_swing * 0.8
	bones["forearm_l"].rotation.x = -0.15 - weight * 0.22 - elbow_l * 0.35
	bones["forearm_r"].rotation.x = -0.15 - weight * 0.22 - elbow_r * 0.35
	# Oberkörper: lehnt beim Sprint + leicht verdreht gegen den Schritt
	# + leichtes Hüft-Bob (absf(sin) = 2 Schritte pro Zyklus).
	bones["body"].rotation.x = weight * 0.12
	bones["body"].rotation.y = sin(_phase) * 0.055 * weight
	bones["body"].position.y = 0.95 + absf(sin(_phase)) * 0.03 * weight
	# Phase 36 (HL2-Recoil): Rückstoß-Versatz aus dem Feder-Dämpfer —
	# oszilliert um 0 und klingt automatisch ab (keine Timer nötig).
	var f := _flinch.update(Vector3.ZERO, delta)
	if f.length_squared() > 0.0004:
		bones["body"].rotation.x += f.z * 0.16
		bones["body"].rotation.z += -f.x * 0.22
		bones["body"].position.x += f.x * 0.05
		bones["body"].position.z += f.z * 0.05
		bones["head"].rotation.x += f.z * 0.10
		bones["head"].rotation.z += -f.x * 0.16
		bones["arm_l"].rotation.x -= f.z * 0.35
		bones["arm_r"].rotation.x -= f.z * 0.35
		bones["arm_l"].rotation.z += f.x * 0.28 + absf(f.z) * 0.14
		bones["arm_r"].rotation.z -= f.x * 0.28 + absf(f.z) * 0.14
	# Phase 36: Lande-Dip — Beine einknicken, Arme seitlich weg (prozedural).
	var dip := _land.update(0.0, delta)
	if absf(dip) > 0.001:
		var bend := -dip * 0.5
		bones["body"].position.y += dip * 0.10
		bones["body"].rotation.x += bend * 0.35
		bones["thigh_l"].rotation.x -= bend
		bones["thigh_r"].rotation.x -= bend
		bones["shin_l"].rotation.x += bend * 1.7
		bones["shin_r"].rotation.x += bend * 1.7
		bones["arm_l"].rotation.z += bend * 0.4
		bones["arm_r"].rotation.z -= bend * 0.4
	# Idle-Atmen (kaum sichtbar, hält die Figur "lebendig").
	if weight < 0.05:
		var breath := sin(_phase * 0.5) * 0.015
		bones["body"].rotation.x += breath
		bones["head"].rotation.x += -breath * 0.5


## Phase 36: Treffer-Rückstoß (HL2-artige Hit-Reaktion) — Feder-Impuls in
## Rig-lokalen XZ (Rückstoßrichtung), klingt prozedural ab. dir = Welt-
## Richtung des Treffers (Projektilflugrichtung). strength 0..1.4.
func flinch(world_dir: Vector3, strength: float = 0.6) -> void:
	if world_dir.length_squared() < 0.0001:
		return
	var local := global_transform.basis.inverse() * world_dir
	local.y = 0.0
	if local.length_squared() < 0.0001:
		local = Vector3(0.0, 0.0, -1.0)
	_flinch.vel += local.normalized() * clampf(strength, 0.1, 1.4) * 9.0


## Phase 36: Lande-Dip nach Sturz/Sprung (Stärke ≈ Falltempo).
func land_dip(strength: float = 1.0) -> void:
	_land.vel -= 14.0 * clampf(strength, 0.3, 1.6)


## Kopf folgt Ziel (gewichtet, geclampt) — Aim-/Look-IK.
func aim_head(target_global: Vector3, weight: float) -> void:
	ProcAnim.look_at_weighted(bones["head"], target_global, weight, 1.0, 0.6)


## Arm-IK: Hand greift nach target_global, pole bestimmt die Beuge-Ebene.
func aim_arm(side: String, target_global: Vector3, pole_global: Vector3) -> void:
	ProcAnim.two_bone_ik(bones["arm_" + side], bones["forearm_" + side], target_global, pole_global, 0.30, 0.28)


## Wund-Material lazy erzeugen (1 ShaderMaterial pro NPC, Shader-Programm geteilt).
func ensure_wound_material() -> ShaderMaterial:
	if _wound_mat == null:
		_wound_mat = ShaderMaterial.new()
		_wound_mat.shader = _wound_shader
		_wound_mat.set_shader_parameter("wounds", _wounds)
		_wound_mat.set_shader_parameter("wound_count", 0)
		for p in parts.values():
			(p as MeshInstance3D).material_override = _wound_mat
	return _wound_mat


## Treffer-Sphäre in Rig-lokalen Koordinaten hinzufügen (Ring, max 12).
func add_wound(local_pos: Vector3, radius: float) -> void:
	ensure_wound_material()
	var w := Vector4(local_pos.x, local_pos.y, local_pos.z, radius)
	if _wounds.size() < MAX_WOUNDS:
		_wounds.append(w)
	else:
		_wounds[_wound_total % MAX_WOUNDS] = w
	_wound_total += 1
	_wound_mat.set_shader_parameter("wounds", _wounds)
	_wound_mat.set_shader_parameter("wound_count", mini(_wounds.size(), MAX_WOUNDS))


func get_wound_count() -> int:
	return mini(_wounds.size(), MAX_WOUNDS)


## Phase 65: prozedurales Rig — kein Mesh-Stub (Wunden laufen über Shader).
func add_bone_stub(_local_pos: Vector3, _world_dir: Vector3) -> void:
	pass


func get_bone_stub_count() -> int:
	return 0


func get_bone_stubs_spawned() -> int:
	return 0


## Wunden entfernen + zurück auf Basis-Material (Respawn).
## Phase 27: Outfit-Material (Kleiderschrank) bleibt erhalten.
func clear_wounds() -> void:
	_wounds.clear()
	_wound_total = 0
	if _wound_mat != null:
		_wound_mat.set_shader_parameter("wound_count", 0)
		_wound_mat = null
	var base_mat: Material = outfit_mat if outfit_mat != null else MatLib.get_mat("humanoid")
	for n in parts:
		var mi: MeshInstance3D = parts[n]
		mi.material_override = clothing_mats.get(n, base_mat)


# ------------------------------------------------------------
# Phase 27: Outfit (Kleiderschrank im Safehouse). Nur der Player-Rig
# bekommt ein Outfit — NPCs nutzen weiterhin das geteilte Basis-Material.
# ------------------------------------------------------------
var outfit_mat: StandardMaterial3D = null


## Outfit-Material auf alle Teile legen (null = Standard). Wunden-Shader
## wird verworfen (frischer Look), Wunden zählen weiter für Gore-Statistik.
func apply_outfit(mat: StandardMaterial3D) -> void:
	outfit_mat = mat
	var use: Material = mat if mat != null else MatLib.get_mat("humanoid")
	_wound_mat = null
	clothing_mats = {}
	for p in parts.values():
		(p as MeshInstance3D).material_override = use


# ------------------------------------------------------------
# Phase 70: Klamotten (Teil-Materialien + Aufsätze an den Knochen)
# ------------------------------------------------------------
var clothing_mats: Dictionary = {}      # Part-Name -> Material
var _attachments: Array[MeshInstance3D] = []


## Klamotten-Materialien je Körperteil (leere Einträge -> Basis-Material).
func apply_clothing(mats: Dictionary) -> void:
	clothing_mats = mats
	_wound_mat = null
	for n in parts:
		var mi: MeshInstance3D = parts[n]
		mi.material_override = mats.get(n, MatLib.get_mat("humanoid"))


func clear_attachments() -> void:
	for a in _attachments:
		if is_instance_valid(a):
			# Sofort aus dem Baum nehmen: sonst benennt Godot den nächsten
			# Aufsatz am selben Knochen um (@MeshInstance3D@n).
			var parent := a.get_parent()
			if parent != null:
				parent.remove_child(a)
			a.queue_free()
	_attachments.clear()


## Aufsatz (Mütze, Brille, Rucksack …) an einen Knochen hängen.
## rig_xf = Position im Rig-Raum (unabhängig von der Knochen-Rotation).
func add_attachment(key: String, bone: String, mesh: Mesh, mat: Material, rig_xf: Transform3D) -> void:
	var anchor: Node3D = bones.get(bone, null)
	if anchor == null:
		return
	var mi := MeshInstance3D.new()
	mi.name = "Cloth_" + key
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	anchor.add_child(mi, true)   # force_readable_name: „Cloth_<key>" bleibt lesbar
	if mi.is_inside_tree():
		mi.global_transform = global_transform * rig_xf
	else:
		mi.transform = rig_xf
	_attachments.append(mi)


func get_attachment_count() -> int:
	return _attachments.size()


## Körper-Meshes des Rigs (ohne Aufsätze/Wunden/Waffen) — für Zonen-Shader + Tests.
func get_body_meshes() -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for p in parts.values():
		out.append(p as MeshInstance3D)
	return out


## Glied abtrennen: Pivot ausblenden, Stumpf-Cap setzen, Chunk-Info liefern.
func sever(bone_name: String) -> Dictionary:
	if _severed.has(bone_name):
		return {}
	var pivot: Node3D = bones[bone_name]
	var pos := pivot.global_position
	pivot.visible = false
	_severed[bone_name] = true
	var parent_name: String = _parent_of[bone_name]
	if parent_name != "":
		_add_stump_cap(bones[parent_name], pivot.position)
	return {"pos": pos, "kind": bone_name}


func is_severed(bone_name: String) -> bool:
	return _severed.has(bone_name)


## Fleisch-/Knochen-Cap am Stumpf (geteilte Meshes, 2 kleine Draw Calls).
func _add_stump_cap(parent_pivot: Node3D, local_pos: Vector3) -> void:
	var dir := local_pos.normalized()
	var flesh := MeshInstance3D.new()
	flesh.mesh = _get_cap_mesh("flesh")
	flesh.material_override = MatLib.get_mat("flesh")
	flesh.position = local_pos
	flesh.quaternion = Quaternion(Vector3.UP, dir)
	parent_pivot.add_child(flesh)
	_caps.append(flesh)
	var bone_stub := MeshInstance3D.new()
	bone_stub.mesh = _get_cap_mesh("bone")
	bone_stub.material_override = MatLib.get_mat("bone")
	bone_stub.position = local_pos + dir * 0.03
	bone_stub.quaternion = Quaternion(Vector3.UP, dir)
	parent_pivot.add_child(bone_stub)
	_caps.append(bone_stub)


## Todes-Fall als reine Bone-Animation (LOD >25 m, keine Physik).
func start_death_fall(dir_sign: float, style: String = "back") -> void:
	_dying = true
	_death_t = 0.0
	_death_dir = dir_sign
	_death_style = style if style in ["back", "forward", "slump", "headshot"] else "back"
	set_face_expression("dead")


func get_death_style() -> String:
	return _death_style


func _update_death_fall(delta: float) -> void:
	# Phase 65: Settle-Phase (1.35 statt 1.0) — Auskling-Wippe + Kopf-Loll.
	_death_t = minf(1.35, _death_t + delta * 2.3)
	var t := smoothstep(0.0, 1.0, minf(_death_t, 1.0))
	var s := clampf((_death_t - 1.0) / 0.35, 0.0, 1.0)
	var settle_dir := -1.0 if _death_style in ["back", "headshot"] else (1.0 if _death_style == "forward" else 0.18)
	var settle := sin(s * PI) * 0.10 * (1.0 - s)
	var loll := s * 0.22
	var flail := sin(_death_t * 8.0) * (1.0 - t) * 0.5
	var flail_r := sin(_death_t * 8.0 - 0.9) * (1.0 - t) * 0.5
	match _death_style:
		"forward":
			# Gesicht-voran (HL2-Faceplant): Arme vorgestreckt, Kopf nach unten.
			rotation.x = 1.42 * t + settle_dir * settle
			position.y = 0.30 * t - 0.05 * s
			position.z = -0.26 * t * _death_dir
			bones["arm_l"].rotation.x = -1.15 * t - flail
			bones["arm_r"].rotation.x = -1.15 * t + flail_r
			bones["body"].rotation.x = 0.18 * t
			bones["head"].rotation.x = -0.35 * t + loll
		"slump":
			# Knie knicken + Körper sinkt — Verbluten/Kollaps.
			rotation.x = 0.18 * t + settle_dir * settle
			position.y = -0.62 * t - 0.04 * s
			bones["thigh_l"].rotation.x = -1.3 * t
			bones["thigh_r"].rotation.x = -1.3 * t
			bones["shin_l"].rotation.x = 1.7 * t
			bones["shin_r"].rotation.x = 1.7 * t
			bones["body"].rotation.x = 0.30 * t + settle * 0.6
			bones["head"].rotation.x = 0.5 * t + loll * 0.7
		"headshot":
			# Wie Rückwärts-Sturz + Torso-Twist + Kopf schnappt zurück (Kinn hoch).
			rotation.x = -1.5 * t * _death_dir + settle_dir * settle
			rotation.y = 0.38 * t * _death_dir
			position.y = 0.25 * t - 0.04 * s
			position.z = 0.30 * t * _death_dir
			bones["arm_l"].rotation.z = 1.05 * t + flail
			bones["arm_r"].rotation.z = -1.05 * t - flail_r
			bones["body"].rotation.x = -0.15 * t
			bones["body"].rotation.y = 0.25 * t
			bones["head"].rotation.x = -0.95 * t + loll
		_: # back — Rückwärts-Sturz mit Arm-Flattern (Abkling-Sinus, versetzt).
			rotation.x = -1.45 * t * _death_dir + settle_dir * settle
			position.y = 0.22 * t - 0.04 * s
			position.z = 0.30 * t * _death_dir
			bones["arm_l"].rotation.z = 0.78 * t + flail
			bones["arm_r"].rotation.z = -0.78 * t - flail_r
			bones["thigh_l"].rotation.x = 0.3 * t
			bones["thigh_r"].rotation.x = -0.2 * t
			bones["head"].rotation.x = 0.15 * t + loll
	if _death_t >= 1.35:
		_dying = false   # Pose bleibt stehen, keine weiteren Updates.


## Bind-Pose wiederherstellen (Respawn / Pool-Reuse).
func reset_bind_pose() -> void:
	for n in BONE_ORDER:
		bones[n].transform = _bind[n]
		bones[n].visible = true
	_severed.clear()
	for cap in _caps:
		cap.queue_free()
	_caps.clear()
	_dying = false
	_death_t = 0.0
	_death_style = "back"
	set_face_expression("neutral")
	rotation = Vector3.ZERO
	position = Vector3.ZERO
	clear_wounds()


func _process(delta: float) -> void:
	# Wund-Shader braucht die Rig->Welt-Matrix nur wenn verwundet + sichtbar.
	if _wound_mat != null and is_visible_in_tree():
		_wound_mat.set_shader_parameter("rig_from_world", global_transform.affine_inverse())
	update_face(delta)
	if _dying:
		_update_death_fall(delta)


## ---- Face-API (Phase 53) — prozedurales Rig: kein Gesicht --------
func face_available() -> bool:
	return false


func set_face_expression(_preset: String) -> void:
	pass


func face_pulse(_kind: String, _amp: float = 1.0, _decay: float = 1.0) -> void:
	pass


func face_start_lipsync(_syllables: Array, _duration: float, _seed: int = 0) -> void:
	set_face_talking(true)


func face_stop_lipsync() -> void:
	set_face_talking(false)


func lipsync_active() -> bool:
	return false


func set_face_talking(_enabled: bool) -> void:
	pass


func update_face(_delta: float) -> void:
	pass


func get_face_weight(_shape: String) -> float:
	return 0.0


func get_face_blend_count() -> int:
	return 0


# ------------------------------------------------------------
# Mesh-Erzeugung (statisch gecacht, Vertex-Colors, CW-Winding)
# ------------------------------------------------------------

static func _get_part_mesh(spec: Dictionary) -> ArrayMesh:
	var boot: bool = spec.get("boot", false)
	var key := "rig_%s_%s_%s" % [str(spec["size"]), str(spec["col"]), str(boot)]
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_box_color(st, Transform3D(Basis(), Vector3.ZERO), spec["size"], spec["col"])
	if boot:
		# Stiefel als zweite Box im selben Mesh (andere Vertex-Color).
		_append_box_color(st, Transform3D(Basis(), Vector3(0, -0.42, 0.05)), Vector3(0.15, 0.10, 0.24), COL_BOOTS)
	var mesh := st.commit()
	_mesh_cache[key] = mesh
	return mesh


# ------------------------------------------------------------
# Phase 35: Hero-Skin — skulpturale, nicht-blockige Körperteile.
# Gerundete Capsule-Limbs, Ei-Kopf mit Gesicht (Augen/Braue/Nase/Haar),
# Hände und Stiefel. Vertex-Colors + UVs bleiben -> geteiltes Humanoid-
# Material (Gore/Outfit) funktioniert unverändert.
# ------------------------------------------------------------

static func _get_hero_mesh(spec: Dictionary) -> ArrayMesh:
	var key := "hero_%s_%s" % [spec["n"], str(spec["size"])]
	if _hero_mesh_cache.has(key):
		return _hero_mesh_cache[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n: String = spec["n"]
	var size: Vector3 = spec["size"]
	var col: Color = spec["col"]
	if n == "head":
		var sph := SphereMesh.new()
		sph.radius = size.x * 0.5
		sph.height = size.y
		sph.radial_segments = 16
		sph.rings = 12
		_append_prim_color(st, sph, col, Transform3D())
		var fz := -size.z * 0.5
		# Augen (dunkel), Nase (Haut dunkler), Haar-Kappe (oben/hinten).
		var eye := SphereMesh.new()
		eye.radius = 0.026
		eye.height = 0.052
		eye.radial_segments = 8
		eye.rings = 6
		_append_prim_color(st, eye, Color(0.10, 0.09, 0.09), Transform3D(Basis(), Vector3(-0.052, 0.03, fz)))
		_append_prim_color(st, eye, Color(0.10, 0.09, 0.09), Transform3D(Basis(), Vector3(0.052, 0.03, fz)))
		var nose := SphereMesh.new()
		nose.radius = 0.022
		nose.height = 0.05
		nose.radial_segments = 8
		nose.rings = 6
		_append_prim_color(st, nose, col.darkened(0.12), Transform3D(Basis(), Vector3(0, -0.015, fz - 0.012)))
		var hair := SphereMesh.new()
		hair.radius = size.x * 0.53
		hair.height = size.y * 0.55
		hair.radial_segments = 14
		hair.rings = 8
		_append_prim_color(st, hair, Color(0.10, 0.08, 0.07), Transform3D(Basis().scaled(Vector3(1.0, 0.7, 1.0)), Vector3(0, 0.085, 0.015)))
	elif n == "body":
		var cap := CapsuleMesh.new()
		cap.radius = size.x * 0.5
		cap.height = size.y
		cap.radial_segments = 14
		cap.rings = 6
		# Elliptischer Querschnitt (Taille Tiefe < Breite).
		_append_prim_color(st, cap, col, Transform3D(Basis().scaled(Vector3(1, 1, size.z / size.x)), Vector3.ZERO))
	else:
		var cap2 := CapsuleMesh.new()
		cap2.radius = size.x * 0.5
		cap2.height = size.y
		cap2.radial_segments = 12
		cap2.rings = 4
		_append_prim_color(st, cap2, col, Transform3D())
		if n.begins_with("forearm"):
			var hand := SphereMesh.new()
			hand.radius = size.x * 0.55
			hand.height = size.x * 1.15
			hand.radial_segments = 10
			hand.rings = 8
			_append_prim_color(st, hand, COL_SKIN, Transform3D(Basis(), Vector3(0, -size.y * 0.5, 0)))
		if spec.get("boot", false):
			var foot := BoxMesh.new()
			foot.size = Vector3(0.15, 0.10, 0.26)
			_append_prim_color(st, foot, COL_BOOTS, Transform3D(Basis(), Vector3(0, -size.y * 0.5, -0.06)))
	var mesh := st.commit()
	_hero_mesh_cache[key] = mesh
	return mesh


## Primitive-Mesh mit Vertex-Color + UV/Normal in einen SurfaceTool appenden.
static func _append_prim_color(st: SurfaceTool, prim: Mesh, color: Color, xf: Transform3D) -> void:
	var arr := prim.surface_get_arrays(0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
	var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] if arr[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	var has_n := norms.size() == verts.size()
	var has_uv := uvs.size() == verts.size()
	var order: PackedInt32Array = idx if idx.size() > 0 else _seq(verts.size())
	for i in order:
		st.set_color(color)
		st.set_normal((xf.basis * norms[i]).normalized() if has_n else Vector3.UP)
		if has_uv:
			st.set_uv(uvs[i])
		st.add_vertex(xf * verts[i])


static func _seq(n: int) -> PackedInt32Array:
	var a := PackedInt32Array()
	a.resize(n)
	for i in n:
		a[i] = i
	return a


## Liefert das gecachte Limb-Mesh für einen Bone-Namen (von Ragdoll/Chunks geteilt).
static func get_limb_mesh(bone_name: String) -> Mesh:
	for spec in SPECS:
		if spec["n"] == bone_name:
			return _get_part_mesh(spec)
	return _get_part_mesh(SPECS[0])


static func _get_cap_mesh(kind: String) -> Mesh:
	if _cap_cache.has(kind):
		return _cap_cache[kind]
	var cm := CylinderMesh.new()
	if kind == "flesh":
		cm.top_radius = 0.07
		cm.bottom_radius = 0.07
		cm.height = 0.04
	else:
		cm.top_radius = 0.025
		cm.bottom_radius = 0.025
		cm.height = 0.08
	cm.radial_segments = 8
	_cap_cache[kind] = cm
	return cm


## Box mit Vertex-Colors, Clockwise-Winding (identisch zu Godot/PropFactory).
static func _append_box_color(st: SurfaceTool, xf: Transform3D, size: Vector3, color: Color) -> void:
	var h := size * 0.5
	var faces := [
		[Vector3(0, 0, 1), [Vector3(-h.x, -h.y, h.z), Vector3(h.x, -h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z)]],
		[Vector3(0, 0, -1), [Vector3(h.x, -h.y, -h.z), Vector3(-h.x, -h.y, -h.z), Vector3(-h.x, h.y, -h.z), Vector3(h.x, h.y, -h.z)]],
		[Vector3(1, 0, 0), [Vector3(h.x, -h.y, h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(h.x, h.y, h.z)]],
		[Vector3(-1, 0, 0), [Vector3(-h.x, -h.y, -h.z), Vector3(-h.x, -h.y, h.z), Vector3(-h.x, h.y, h.z), Vector3(-h.x, h.y, -h.z)]],
		[Vector3(0, 1, 0), [Vector3(-h.x, h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(h.x, h.y, -h.z), Vector3(-h.x, h.y, -h.z)]],
		[Vector3(0, -1, 0), [Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, -h.y, h.z), Vector3(-h.x, -h.y, h.z)]],
	]
	var uvs := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	var tri_order := [0, 2, 1, 0, 3, 2]
	for face in faces:
		var n: Vector3 = face[0]
		var verts: Array = face[1]
		st.set_normal(xf.basis * n)
		st.set_color(color)
		for i in 6:
			var vi: int = tri_order[i]
			st.set_uv(uvs[vi])
			st.add_vertex(xf * verts[vi])
