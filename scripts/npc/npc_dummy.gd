class_name NpcDummy
extends CharacterBody3D
## ============================================================
## NpcDummy — Phase-2-Testfahrzeug für Animation/Gore/Ragdoll.
## ------------------------------------------------------------
## HINWEIS: Die volle KI-FSM (Alltag/Panik/Flucht/Angriff) kommt in
## Phase 5. Dieser Dummy wandert nur prozedural und dient als Ziel für
## das Gore-System. Die Damage-Schnittstelle (apply_damage/on_kicked)
## ist bereits die, die Phase-5-NPCs und Waffen (Phase 3) benutzen.
## ------------------------------------------------------------
## PERFORMANCE:
##  * EIN CharacterBody3D + 10-Bone-Rig (Bone-Anim, keine Physik am Leben).
##  * Tod: Ragdoll aus Gore-Pool (max 25), LOD 25 m -> Bone-Anim statt Physik.
##  * Respawn reused dieselbe Node (Pooling, kein queue_free -> keine GC-Spikes).
##  * Blut-Decal-Raycast nur pro Treffer (Event), nicht pro Frame.
##  * Kopf-Aim nur wenn Spieler < 8 m (1 gewichteter Slerp).
## ============================================================

const WALK_SPEED := 1.6
const MAX_HEALTH := 100.0
const LIMBS := ["head", "arm_l", "forearm_l", "arm_r", "forearm_r", "thigh_l", "shin_l", "thigh_r", "shin_r"]

@export var wander_radius: float = 5.0

var health: float = MAX_HEALTH
var corpse_age: float = 0.0
## Phase 25: Schadens-Skalierung (SEK/NOOSE Body Armor = 0.4 → hält 2.5× aus).
var damage_scale: float = 1.0

var _dead: bool = false
var _rig: HumanoidRig
var _ragdoll: Ragdoll = null
var _target: Vector3 = Vector3.ZERO
var _idle_timer: float = 0.0
var _sit_time_left: float = 0.0
var _gravity: float = 9.8
var _spawn_pos: Vector3 = Vector3.ZERO
var _wander_center: Vector3 = Vector3.ZERO
var _death_impulse: Vector3 = Vector3.ZERO
var _death_hit: Vector3 = Vector3.ZERO
var _impulse_applied: bool = false
var _player: Node3D = null
var _rng := RandomNumberGenerator.new()
## Seed für reproduzierbares Wandern (Tests/Audit); Export überschreibbar.
## Pro Instanz wird _rng mit wander_seed + Instanz-Zähler belegt —
## deterministisch, aber ohne synchrones Gleichschritt-Wandern.
@export var wander_seed: int = 20261207
static var _instance_counter := 0
## Test-Hook: erzwingt das prozedurale Rig (Ragdoll-/IK-Pfade in Phase 2).
static var force_procedural: bool = false
## Phase 71: Schadensquelle für Kiez-Ruf-Änderungen. Spieler-Waffen und
## vom Spieler gefahrene Fahrzeuge setzen das Flag unmittelbar vor dem
## apply_damage-Aufruf auf true und danach wieder auf false.
static var attacker_is_player: bool = false
## Phase 76: false = dieser Tod wird dem Spieler NICHT als Verbrechen
## angerechnet (Kiez-Konflikt: ein NPC tötet den anderen).
var crime_on_death: bool = true
var _collision: CollisionShape3D
## Phase 73: Beute der Leiche (einmal bei Tod gewürfelt, beim Plündern geleert).
var loot: Dictionary = {}
var _loot_point: CorpseLootPoint = null
## Phase 38: Distanz-Akkumulator für NPC-Fußschritt-Cadenz.
var _step_acc: float = 0.0
## Phase 53: gespeicherter Death-Style (aus letztem Treffer abgeleitet).
var _death_style_pref: String = "back"
## Phase 64: Archetyp-Trait (persoenlichkeit), via NpcAI gesetzt; bestimmt
## Idle-Neigung, Kopfhaltungs-Launsen & Tod-Fallrueckseite. Deterministisch.
@export var archetype: String = "kiez_passant"
var _personality: Dictionary = {}
const PERSONALITIES := {
	"kiez_passant": {"toughness": 2, "pride": 4, "nerve": 5, "death_bias": "back"},
	"spaeti_besitzer": {"toughness": 3, "pride": 7, "nerve": 6, "death_bias": "back"},
	"penner": {"toughness": 6, "pride": 1, "nerve": 8, "death_bias": "slump"},
	"polizei": {"toughness": 5, "pride": 8, "nerve": 3, "death_bias": "forward"},
	"gangster": {"toughness": 7, "pride": 6, "nerve": 4, "death_bias": "forward"},
}


## Phase 84: Lasso — true, solange die Figur am Seil hängt (keine eigene KI).
var lassoed: bool = false
## Vom LassoSystem gesetzte Zuggeschwindigkeit (m/s), gilt nur bei lassoed.
var _lasso_pull: Vector3 = Vector3.ZERO


func _ready() -> void:
	_personality = PERSONALITIES.get(archetype, PERSONALITIES["kiez_passant"])
	_rng.seed = wander_seed + NpcDummy._instance_counter
	NpcDummy._instance_counter += 1
	_gravity = ProjectSettings.get_setting("physics/3d/default_gravity")
	collision_layer = 8                 # NPC
	collision_mask = 1 | 2 | 4 | 16     # Welt, Spieler, Props, Fahrzeuge (Phase 37: Überfahren)
	floor_max_angle = deg_to_rad(50.0)
	_collision = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.8
	_collision.shape = cap
	_collision.position.y = 0.9
	add_child(_collision)
	_rig = _make_rig()
	add_child(_rig)
	if _rig is GLBHumanoidRig:
		var idle_clips := ["idle_stand", "idle_crossed", "idle_hips", "idle_pockets", "idle_watch", "idle_look_around", "idle_phone"]
		(_rig as GLBHumanoidRig).set_idle_variant(idle_clips[_rng.randi() % idle_clips.size()])
	add_to_group("npc")
	_spawn_pos = global_position
	_wander_center = global_position
	_pick_target()


func _physics_process(delta: float) -> void:
	if _dead:
		return
	if _rig.is_sitting():
		_tick_sitting_physics(delta)
		return
	# --- Minimaler Wander-AI (Phase 5 ersetzt dies durch die volle FSM) ---
	var to_target := _target - global_position
	to_target.y = 0.0
	var dist := to_target.length()
	if _idle_timer > 0.0:
		_idle_timer -= delta
		velocity.x = move_toward(velocity.x, 0.0, 8.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 8.0 * delta)
	elif dist < 0.35:
		_idle_timer = _rng.randf_range(1.0, 3.0)
		_pick_target()
	else:
		var dir := to_target / dist
		velocity.x = dir.x * WALK_SPEED
		velocity.z = dir.z * WALK_SPEED
		rotation.y = ProcAnim.damp_angle(rotation.y, atan2(dir.x, dir.z), 6.0, delta)
	if not is_on_floor():
		velocity.y -= _gravity * delta
	else:
		velocity.y = maxf(velocity.y, 0.0)
	move_and_slide()
	# Wenn gegen Wand gelaufen: neues Ziel.
	if get_slide_collision_count() > 0 and Vector2(velocity.x, velocity.z).length() < 0.3 and _idle_timer <= 0.0:
		_pick_target()
	var h_speed := Vector2(velocity.x, velocity.z).length()
	# Phase 38: NPC-Fußschritte (HL2: $surfaceprop → Material-Sound).
	if is_on_floor() and h_speed > 1.0:
		_step_acc += h_speed * delta
		if _step_acc >= 2.3:
			_step_acc = 0.0
			var _col := Sound.floor_collider(self)
			var _surf := Sound.surface_for(_col) if _col != null else "hard"
			Sound.play_footstep(global_position, _surf)
	else:
		_step_acc = 0.0
	_rig.update_locomotion(delta, h_speed)
	# Kopf folgt Spieler, wenn nah (Curiosity-Aim, gewichtet).
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	if _player != null and global_position.distance_squared_to(_player.global_position) < 64.0:
		_rig.aim_head(_player.global_position + Vector3.UP * 1.6, delta * 4.0)


## Einen NPC an einen bereitgestellten Sitz-Marker setzen. ParkSystem/POI-Code
## liefert den Welt-Transform; Rig/Collision-/Pool-Schnittstellen bleiben erhalten.
func sit_at(seat_transform: Transform3D, pose_clip: String = "sit_relaxed",
		duration: float = 0.0) -> bool:
	var vehicle_state: Variant = get("in_vehicle")
	if (_dead or lassoed or (vehicle_state != null and bool(vehicle_state))
			or not _rig.set_sitting(true, pose_clip)):
		return false
	global_transform = seat_transform
	velocity = Vector3.ZERO
	_sit_time_left = maxf(duration, 0.0)
	return true


func stand_up() -> void:
	_sit_time_left = 0.0
	_rig.set_sitting(false)


func is_sitting() -> bool:
	return _rig != null and _rig.is_sitting()


func _tick_sitting_physics(delta: float) -> void:
	if _sit_time_left > 0.0:
		_sit_time_left = maxf(_sit_time_left - delta, 0.0)
		if _sit_time_left <= 0.0:
			stand_up()
	velocity.x = move_toward(velocity.x, 0.0, 8.0 * delta)
	velocity.z = move_toward(velocity.z, 0.0, 8.0 * delta)
	if not is_on_floor():
		velocity.y -= _gravity * delta
	else:
		velocity.y = maxf(velocity.y, 0.0)
	move_and_slide()
	_rig.update_locomotion(delta, 0.0)


## Modell-Wahl vor Rig-Bau (NPC: zufälliger Zivilist; NpcAI: Polizei bei Bedarf).
func _choose_model_id() -> String:
	var list: Array = SkinLib.NPC_CIVILIAN_IDS
	return list[_rng.randi() % list.size()]


## Phase 52: echtes CC0-GLB-Modell (Skinned + Animation), Fallback prozedural.
func _make_rig() -> HumanoidRig:
	if force_procedural:
		return HumanoidRig.new()
	var model_id := _choose_model_id()
	var glb := GLBHumanoidRig.new()
	if glb.setup(model_id):
		return glb
	glb.free()
	return HumanoidRig.new()


func _pick_target() -> void:
	var ang := _rng.randf() * TAU
	var rad := _rng.randf_range(0.5, wander_radius)
	_target = _wander_center + Vector3(cos(ang) * rad, 0.0, sin(ang) * rad)
	_target.y = global_position.y


## Zentrale Damage-Schnittstelle (auch von Waffen/Explosionen in P3/P5 genutzt).
func apply_damage(amount: float, hit_pos: Vector3, dir: Vector3,
		type: String = "bullet", can_dismember: bool = false) -> void:
	if _dead:
		return
	if _rig.is_sitting():
		stand_up()
	health -= amount * damage_scale
	# Wunde in Rig-lokalen Koordinaten (klebt am Körper).
	_rig.add_wound(_rig.to_local(hit_pos), 0.10)
	# Phase 36: prozedurale Hit-Reaktion (Treffer-Rückstoß).
	_rig.flinch(dir, clampf(amount * 0.025 + 0.15, 0.2, 1.0))
	# Phase 88: kurze Bone-Pose für Trefferarten. Kräftige Nahkampftreffer
	# nutzen einen Full-Body-Stagger; leichtere Treffer behalten die Ortsreaktion.
	if _rig is GLBHumanoidRig:
		var local_hit := _rig.to_local(hit_pos)
		var melee_id := type.substr(6) if type.begins_with("melee:") else ""
		var hit_clip := MeleeLib.hit_reaction_clip(melee_id, amount, local_hit.y)
		if not hit_clip.is_empty():
			(_rig as GLBHumanoidRig).play_clip(hit_clip, 0.06, true)
	# Phase 53: Gesicht (Schmerz/Grimasse), Blutnebel/Arterienstrahl, Tropfen-Spur.
	if amount >= 45.0:
		_rig.face_pulse("pain", 1.0, 1.1)
		if can_dismember:
			Gore.burst_arterial(hit_pos, dir)
			Gore.burst_mist(hit_pos, dir)
	elif amount >= 10.0:
		_rig.face_pulse("wince", 0.8, 0.9)
	if health > 0.0 and health <= 35.0:
		_rig.set_face_expression("fear")
	if can_dismember or amount >= 25.0:
		Gore.register_bleeder(self, 3.0)
	# Death-Style aus dem Treffer ableiten (Kopfschuss hat Vorrang,
	# wird in _sever_limb überschrieben). Ram/Explosion = weggeworfen
	# (Sturz nach hinten), große Treffer = Faceplant, kleine = Kollaps.
	if type == "ram" or type == "explosion":
		_death_style_pref = "back"
	elif can_dismember and amount >= 35.0:
		_death_style_pref = "forward"
	elif amount < 20.0:
		_death_style_pref = "slump"
	else:
		_death_style_pref = personality_death_bias()
	Gore.burst_blood(hit_pos, dir)
	# Phase 65: Actionfilm-Spray — 3 Streaks ab 25 Schaden, 6 bei Abtrennungs-Treffer.
	if can_dismember or amount >= 45.0:
		Gore.spawn_streaks(hit_pos, dir, 6, 5.0, 9.5, 1.15, 0.5)
	elif amount >= 25.0:
		Gore.spawn_streaks(hit_pos, dir, 3, 4.0, 7.0, 0.9, 0.5)
	_spawn_ground_decal(hit_pos)
	velocity += dir * amount * 0.04
	# Phase 37 (HL2/GTA-Kern): Fahrzeug-Impakt katapultiert den Körper.
	# Die horizontale Wurfgeschwindigkeit wächst mit dem Schaden bis zu
	# 13 m/s (Sedan ~30 m/s), plus vertikale Komponente (Ragdoll-Bogen).
	if type == "ram":
		var h := Vector2(dir.x, dir.z)
		if h.length_squared() > 0.0001:
			h = h.normalized()
		else:
			h = Vector2(0.0, 1.0)
		velocity += Vector3(h.x, 0.0, h.y) * clampf(amount * 0.16, 5.0, 13.0)
		velocity.y = maxf(velocity.y, clampf(amount * 0.05, 1.5, 4.0))
	# Phase 65: Explosions-Gibs — Rippen/Wirbel/Becken fliegen aus dem Torso.
	if type == "explosion" and amount >= 40.0:
		Gore.spawn_chunk("rib", Transform3D(Basis(), hit_pos + Vector3(0.1, 0.15, 0.05)), dir * 5.0 + Vector3(randf_range(-1.5, 1.5), 3.5, randf_range(-1.5, 1.5)))
		Gore.spawn_chunk("rib", Transform3D(Basis(), hit_pos + Vector3(-0.12, 0.05, -0.08)), dir * 4.0 + Vector3(randf_range(-1.5, 1.5), 2.5, randf_range(-1.5, 1.5)))
		Gore.spawn_chunk("spine", Transform3D(Basis(), hit_pos), dir * 3.5 + Vector3.UP * 4.5)
		Gore.spawn_chunk("pelvis", Transform3D(Basis(), hit_pos + Vector3(0.0, -0.25, 0.0)), dir * 3.0 + Vector3.UP * 2.0)
	# Dismemberment: nur bei scharfen/explosiven Treffern >= 35 Schaden.
	var severed_now := false
	if can_dismember and amount >= 35.0:
		var limb := _nearest_limb(hit_pos)
		if limb != "":
			_sever_limb(limb, hit_pos, dir)
			severed_now = true
			if limb == "head":
				health = 0.0
	# Phase 65: schwerer Treffer ohne Abtrennung -> sichtbarer Knochen + Eingeweide.
	if not severed_now and amount >= 55.0:
		_rig.add_bone_stub(_rig.to_local(hit_pos), dir)
		Gore.spawn_guts(hit_pos, 2, dir * 2.0 + Vector3.UP * 1.0)
	if health <= 0.0:
		die(dir, hit_pos, 1.6 if type == "ram" else 1.0)


## Glied abtrennen: Rig-Pivot aus, Chunk aus Pool, Blutfontäne.
func _sever_limb(limb: String, hit_pos: Vector3, dir: Vector3) -> void:
	var info := _rig.sever(limb)
	if info.is_empty():
		return
	var chunk_xf: Transform3D = _rig.bones[limb].global_transform
	var impulse := dir * 5.0 + Vector3.UP * 3.0
	# Phase 55: GLB-Teile tragen das ECHTE Modell-Mesh (eingefroren).
	var part_done := false
	if _rig.is_glb():
		var glb := _rig as GLBHumanoidRig
		if glb != null:
			var part := glb.extract_part(limb)
			if not part.is_empty():
				var pbody := Gore.spawn_part(part, impulse * _chunk_mass_hint(limb), _chunk_mass_hint(limb))
				if pbody != null:
					var sz: Vector3 = part.get("aabb_s", Vector3(0.2, 0.2, 0.2))
					Gore.add_cut_cap(pbody, clampf(minf(sz.x, sz.z) * 0.42, 0.02, 0.12))
				part_done = true
	if not part_done:
		Gore.spawn_chunk(limb, chunk_xf, impulse * _chunk_mass_hint(limb))
	Gore.burst_arterial(info["pos"], dir)
	Gore.burst_blood(info["pos"], Vector3.UP)
	Gore.burst_mist(info["pos"], dir)
	_rig.add_wound(_rig.to_local(info["pos"]), 0.14)
	Gore.spawn_streaks(info["pos"], dir, 8, 5.5, 10.0, 1.3, 0.6)
	if limb == "head":
		# Kopfschuss: Springbrunnen + Knochen-Splitter + Schädel-Gib + Kopf-Snap-Death.
		_death_style_pref = "headshot"
		Gore.burst_arterial(info["pos"], Vector3.UP)
		Gore.spawn_bone_shards(info["pos"], 6, dir * 4.0 + Vector3.UP * 2.5)
		Gore.spawn_chunk("skull", Transform3D(Basis(), info["pos"] + Vector3(0, 0.05, 0)), dir * 5.0 + Vector3.UP * 4.5)
		Gore.spawn_streaks(info["pos"], Vector3.UP, 10, 6.0, 12.0, 1.4, 0.75)
	else:
		# Sichtbare Knochen/Gefäße am Stumpf + Organchunks.
		Gore.expose_guts(_rig, _rig.to_local(info["pos"]), dir, 3)


func _chunk_mass_hint(limb: String) -> float:
	match limb:
		"head": return 6.0
		"thigh_l", "thigh_r": return 10.0
		"shin_l", "shin_r": return 6.0
	return 4.0


func _nearest_limb(hit_pos: Vector3) -> String:
	var best := ""
	var best_d := 0.45
	for limb in LIMBS:
		if _rig.is_severed(limb):
			continue
		var d: float = _rig.bones[limb].global_position.distance_to(hit_pos)
		if d < best_d:
			best_d = d
			best = limb
	return best


func _spawn_ground_decal(hit_pos: Vector3) -> void:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(hit_pos + Vector3.UP * 0.1, hit_pos + Vector3.DOWN * 3.0, 1, [get_rid()])
	var res := space.intersect_ray(q)
	if not res.is_empty():
		Gore.spawn_decal(res["position"], res["normal"], randf_range(0.7, 1.2))


## Vom PlayerController-Tritt aufgerufen.
func on_kicked(from_pos: Vector3, melee_factor: float = 1.0) -> void:
	var dir := (global_position - from_pos).normalized()
	attacker_is_player = true   # Phase 71: Tritt des Spielers zählt für den Kiez-Ruf
	# Phase 69: melee_factor = Nahkampf-Faktor des Spielers (Rausch).
	apply_damage(30.0 * melee_factor, global_position + Vector3.UP * 1.0 + dir * 0.3, dir, "kick", false)
	attacker_is_player = false
	velocity += dir * 4.0 + Vector3.UP * 1.5
	Game.show_hint("Tritt!", 0.4)


## Phase 64: Persönlichkeits-Abruf für Tests/HUD (toughness/pride/nerve/death_bias).
func get_personality() -> Dictionary:
	return _personality.duplicate()


func personality_death_bias() -> String:
	return str(_personality.get("death_bias", "back"))


## Lip-Sync-Handshake für den VoiceManager (Timing kommt aus dem Audio-Stream).
func start_lipsync(syllables: Array, duration: float, seed: int = 0) -> void:
	if _rig != null:
		_rig.face_start_lipsync(syllables, duration, seed)


func stop_lipsync() -> void:
	if _rig != null:
		_rig.face_stop_lipsync()


func get_death_style_pref() -> String:
	return _death_style_pref


## impulse_scale: Phase 37 — Fahrzeug-Impakte ("ram") werfen den Ragdoll
## weiter als eine Schusswunde. Rückwärtskompatibel (Default 1.0).
func die(dir: Vector3, hit_pos: Vector3, impulse_scale: float = 1.0, style: String = "") -> void:
	if _dead:
		return
	Gore.unregister_bleeder(self)
	stand_up()
	_rig.set_face_talking(false)
	_rig.face_stop_lipsync()
	_rig.set_face_expression("dead")
	_dead = true
	_death_style_pref = style if style != "" else _death_style_pref
	corpse_age = 0.0
	_impulse_applied = false
	collision_layer = 0
	collision_mask = 0
	velocity = Vector3.ZERO
	_death_impulse = dir * 7.0 * clampf(impulse_scale, 0.25, 3.0) + Vector3.UP * 2.5
	_death_hit = hit_pos
	# Phase 74: Ort mitgeben — Leichenfund bleibt +25, legt aber eine
	# Täterbeschreibung an, wenn Zeugen in der Nähe sind.
	# Phase 76: Im Kiez-Konflikt ist ein Tod durch die andere Fraktion kein
	# Verbrechen des Spielers (crime_on_death = false, gesetzt in NpcAI).
	if crime_on_death:
		Game.add_crime(25.0, global_position, "kill")
		# Phase 29: Criminal-Profile — Cop-Tod wiegt schwerer als Zivilist.
		# is_police lebt in NpcAI (Subklasse); nackte NpcDummys liefern null.
		var pol: Variant = get("is_police")
		Game.report_kill(pol != null and bool(pol))
	Gore.register_corpse(self)
	_roll_loot()
	_attach_loot_point()
	# Phase 35: Blutpfütze an der Todesstelle (HL2-Gore-Verbesserung).
	Gore.spawn_blood_pool(Vector3(global_position.x, 0.03, global_position.z), randf_range(1.5, 2.2))
	var d := 1e9
	if _player != null and is_instance_valid(_player):
		d = global_position.distance_to(_player.global_position)
	var glb := _rig as GLBHumanoidRig
	if glb != null:
		glb.pause_anim()
	set_corpse_lod(d)
	if _ragdoll == null:
		# Ferne (oder GLB-Rig): reine Pose-Animation statt Physik.
		_rig.start_death_fall(1.0 if dir.z >= 0.0 else -1.0, _death_style_pref)
	Game.show_hint("NPC ausgeschaltet", 1.0)


## LOD-Umschaltung (von Gore 4 Hz aufgerufen): Nähe=Physik, Ferne=Bone-Anim.
func set_corpse_lod(dist: float) -> void:
	if not _dead:
		return
	_sync_loot_point()
	if _rig.is_glb():
		# Phase 55: GLB-Leiche — das ECHTE Modell bleibt sichtbar; die 10
		# Ragdoll-Bodies treiben das Skeleton3D (Pose-Override), physikalisch.
		# > LOD: Bodies einfrieren, Overrides bleiben (Pose frohe) — kein Pop.
		if dist <= Gore.RAGDOLL_LOD_DIST:
			if _ragdoll == null:
				_ragdoll = Gore.acquire_ragdoll()
				if _ragdoll != null:
					_ragdoll.sync_from_rig(_rig)
					_ragdoll.activate()
					_rig.visible = true
					if not _impulse_applied:
						_ragdoll.apply_impulse_at(_death_hit, _death_impulse)
						_impulse_applied = true
			elif not _ragdoll.active:
				_ragdoll.sync_from_rig(_rig)   # Re-Sync aus der frohen Pose
				_ragdoll.activate()
		elif dist <= Gore.CORPSE_HIDE_DIST:
			_rig.visible = true
			if _ragdoll != null:
				_ragdoll.deactivate()   # einfrieren, Overrides bleiben gueltig
				Gore.release_ragdoll(_ragdoll)
				_ragdoll = null
		else:
			_rig.visible = false
			if _ragdoll != null:
				_ragdoll.deactivate()
				Gore.release_ragdoll(_ragdoll)
				_ragdoll = null
		return
	if dist <= Gore.RAGDOLL_LOD_DIST:
		if _ragdoll == null:
			_ragdoll = Gore.acquire_ragdoll()
			_ragdoll.sync_from_rig(_rig)
			_ragdoll.activate()
			_rig.visible = false
			if not _impulse_applied:
				_ragdoll.apply_impulse_at(_death_hit, _death_impulse)
				_impulse_applied = true
		elif not _ragdoll.active:
			_ragdoll.sync_from_rig(_rig)
			_ragdoll.activate()
			_rig.visible = false
	elif dist <= Gore.CORPSE_HIDE_DIST:
		if _ragdoll != null:
			_ragdoll.copy_to_rig(_rig)
			Gore.release_ragdoll(_ragdoll)
			_ragdoll = null
		_rig.visible = true
	else:
		if _ragdoll != null:
			_ragdoll.copy_to_rig(_rig)
			Gore.release_ragdoll(_ragdoll)
			_ragdoll = null
		_rig.visible = false


## Pool-Reuse: dieselbe Node wird wiederbelebt (kein queue_free).
func respawn() -> void:
	stand_up()
	if _ragdoll != null:
		Gore.release_ragdoll(_ragdoll)
		_ragdoll = null
	Gore.unregister_corpse(self)
	Gore.unregister_bleeder(self)
	# Phase 73: Leichen-Beute und E-Punkt gehören zur Leiche, nicht zum Pool.
	loot = {}
	if _loot_point != null and is_instance_valid(_loot_point):
		_loot_point.queue_free()
	_loot_point = null
	_death_style_pref = "back"
	_rig.reset_bind_pose()
	_rig.visible = true
	lassoed = false
	_lasso_pull = Vector3.ZERO
	health = MAX_HEALTH
	damage_scale = 1.0
	_dead = false
	corpse_age = 0.0
	_impulse_applied = false
	collision_layer = 8
	collision_mask = 1 | 2 | 4 | 16
	global_position = _spawn_pos
	velocity = Vector3.ZERO
	_pick_target()


func is_dead() -> bool:
	return _dead


# ------------------------------------------------------------
# Phase 73: Leichen-Beute
# ------------------------------------------------------------

## Beute einmal bei Tod würfeln (Art: Polizei / Fraktion / Zivilist).
## Nutzt den pro Instanz geseedeten _rng (wander_seed + Instanz-Zähler aus
## _ready) — Leichen-Beute ist damit zwischen Laeufen reproduzierbar; ein
## eigenes randomize() hier war die einzige unseedete Zufallsquelle im Projekt.
func _roll_loot() -> void:
	var kind := "civ"
	var pol: Variant = get("is_police")
	if pol != null and bool(pol):
		kind = "cop"
	else:
		var fac: Variant = get("faction")
		if fac is String and str(fac) != "":
			kind = str(fac)
	loot = LootLib.roll_corpse(kind, _rng)


## E-Punkt (Layer 32) an der Leiche — die Leiche selbst hat keine Kollision.
func _attach_loot_point() -> void:
	if _loot_point != null and is_instance_valid(_loot_point):
		return
	_loot_point = CorpseLootPoint.new()
	_loot_point.npc = self
	add_child(_loot_point)


## Vom CorpseLootPoint (E): Loot-Menü für diese Leiche öffnen.
func loot_corpse(_player: Node) -> void:
	if not _dead:
		return
	var sys := get_tree().get_first_node_in_group("loot_system")
	if sys != null and sys.has_method("open_corpse"):
		sys.call("open_corpse", self)


## LootSystem schreibt den geplünderten Inhalt zurück.
func commit_loot(counts: Dictionary) -> void:
	loot = counts


## E-Punkt folgt dem Rumpf (Ragdoll oder Rig), 4 Hz aus set_corpse_lod.
func _sync_loot_point() -> void:
	if _loot_point == null or not is_instance_valid(_loot_point):
		return
	var src: Node3D = null
	if _ragdoll != null and is_instance_valid(_ragdoll) and _ragdoll.active:
		src = _ragdoll.bones.get("body")
	if src == null and _rig != null:
		src = _rig.bones.get("body")
	if src != null and is_instance_valid(src):
		_loot_point.global_position = src.global_position


func get_rig() -> HumanoidRig:
	return _rig
