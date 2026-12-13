class_name NpcAI
extends NpcDummy
## ============================================================
## NpcAI — Gepoolte KI-FSM (Phase 5): Alltag/Panik/Flucht/Angriff.
## ------------------------------------------------------------
## PERFORMANCE:
##  * Erbt Rig/Gore/Ragdoll/LOD von NpcDummy (kein doppelter Code).
##  * FSM = 1 match pro Physik-Tick, keine Behavior-Trees/Assets.
##  * Wahrnehmung über Game.danger_event (Signal, kein Dauer-Polling);
##    Polizei-Aggro nur bei Wanted-Level (1 Vergleich).
##  * Schuss = 1 Raycast pro Angriff (Cooldown 0.8 s), kein Projektil-Body.
##  * Respawn/Pool reuse der Node (NpcDummy.respawn) -> keine GC-Spikes.
## ============================================================

enum State { ALLTAG, PANIK, FLUCHT, ANGRIFF, FOLLOW, KAMPF }

## Phase 64: kurze Berliner Plapper-Texte für das Ambiante-Stadtgespräch
## (nur die Vokalform ist relevant — sie speist die Visme-Klassifikation).

## Phase 39 (Panik-Kettenreaktion): Fliehende Nachbarn reißen weitere
## dabeistehende ALLTAG-NPCs mit (ein Hop, 8 m, 1×/s) — GTA-Mengenpanik.
const PANIC_SPREAD_RADIUS := 8.0
const PANIC_PULSE_INTERVAL := 1.0
## Phase 41 (Panik-Intensität): Sichtung von Opfern (Leichen im
## Umfeld, grober "Was habe ich gerade gesehen"-Proxie statt echter
## Sichtkegel-Tests). Intensität skaliert Fluchtgeschwindigkeit und
## Flucht-Dauer — Einzelpanik bleibt wie gehabt.
const WITNESS_RADIUS := 25.0
const PANIC_FLEE_SPEED := 4.5
const PANIC_FLEE_SPEED_STEP := 0.75    # Int3: 4,5 / 5,25 / 6,0 m/s
const PANIC_FLUCHT_TIME := 4.0
const PANIC_FLUCHT_TIME_STEP := 1.0    # Int3: 4 / 5 / 6 s

@export var is_police: bool = false


## Phase 27: Jeder Cop-Treffer meldet sich bei Game (Verhaftungs-Reset —
## GTA: Fahrzeug-Verhaftung nur "without hurting any cop").
func apply_damage(amount: float, hit_pos: Vector3, dir: Vector3, type: String = "bullet", can_dismember: bool = false) -> void:
	if is_police and not _dead and amount > 0.0:
		Game.police_hurt.emit()
		Game.add_profile(ProfileLib.COP_HURT)   # Phase 29: Cop verletzt → Profil
	# Phase 71: Nur Spielerschaden zählt für den Kiez-Ruf (Polizei-/Gang-Kämpfe nicht).
	if faction != "" and not _dead and amount > 0.0 and NpcDummy.attacker_is_player:
		provoked = true
		_cancel_pending_melee_attack()
		# Phase 76: Im Kiez-Konflikt zählt ein Treffer gegen die Gegenseite nicht
		# als Ruf-Schaden — der Konflikt entscheidet über den Ruf.
		var kc := get_tree().get_first_node_in_group("kiez_conflict")
		var in_conflict := false
		if kc != null and kc.has_method("player_hit"):
			in_conflict = bool(kc.call("player_hit", self))
		if not in_conflict:
			var fs := get_tree().get_first_node_in_group("faction_system") as FactionSystem
			if fs != null:
				fs.on_member_hit(faction, health - amount * damage_scale <= 0.0)
	# Phase 76: Im Kiez-Konflikt tötet ein NPC den anderen — das ist kein
	# Verbrechen des Spielers (nur der eigene Schlag zählt).
	crime_on_death = NpcDummy.attacker_is_player or not has_meta("conflict")
	super.apply_damage(amount, hit_pos, dir, type, can_dismember)
	crime_on_death = true

# Phase 10: Gang-Mitglied (rekrutiert) — folgt dem Spieler, kämpft für ihn.
var is_gang: bool = false
var gang_target: Node3D = null
var gang_offset_x: float = 0.0
# Phase 16: sitzt im Fahrzeug des Spielers (Crew) — keine eigene Physik.
var in_vehicle: bool = false
# Phase 25: SEK/NOOSE-Operator (Body Armor, Carbine, aggressiver).
var is_noose: bool = false

# ------------------------------------------------------------
# Phase 71: Fraktions-NPC (Kiez-Ruf). faction = "" -> normaler Zivilist.
# ------------------------------------------------------------
const FACTION_RANGE := 25.0        # 1-Hz-Reaktion nur innerhalb dieser Distanz
const FACTION_LOOK_RANGE := 8.0    # Look-Resonanz + Gruß
const FACTION_JOIN_RANGE := 15.0   # Verbündete schließen sich hier an
const FACTION_LEAVE_RANGE := 60.0  # Verbündete lösen sich hier
const FACTION_HELP_TIME := 45.0    # Hilfe-Dauer in Sekunden
const FACTION_COP_RANGE := 45.0
const FACTION_TAUNT_CD := 8.0
const INSULT_MAX_RANGE := 18.0
const INSULT_CLOSE_RANGE := 4.5
const INSULT_DISTANT_RANGE := 9.0
const INSULT_ESCALATION_WINDOW_MSEC := 12000
const INSULT_ESCALATION_HITS := 2
var faction: String = ""
var home_district: String = ""
var provoked: bool = false
var _faction_ally: bool = false
var _help_timer: float = 0.0
var _faction_timer: float = 0.0
var _look_judged: bool = false
var _greeted: bool = false
var _taunt_timer: float = 0.0
var _insult_cooldown: float = 0.0
var _insult_count: int = 0
var _last_insult_msec: int = -INSULT_ESCALATION_WINDOW_MSEC
var _band: MeshInstance3D = null
var _bubble: Label3D = null
var _bubble_timer: float = 0.0
static var _band_mesh: BoxMesh = null

var state: State = State.ALLTAG
## Phase 41: 1…3 (0–1 Opfer → 1, 2–3 → 2, ≥ 4 → 3); Reset auf 1 bei ALLTAG.
var _panic_intensity: int = 1
var _threat_pos: Vector3 = Vector3.ZERO
var _state_timer: float = 0.0
var _attack_cooldown: float = 0.0
var _melee_pending_target: Node3D = null
var _melee_pending_clip := ""
var _melee_hit_timer := 0.0
var _panic_pulse_timer: float = 0.0
var _talk_timer: float = 2.0
var _talk_active: float = 0.0
var _shoot_ray: PhysicsRayQueryParameters3D
## Phase 76: Kiez-Konflikt — Gegner im Faustkampf (NPC gegen NPC).
var brawl_target: Node3D = null
var brawl_damage: float = 9.0


## Phase 52: Polizei/NOOSE tragen Uniform-Modelle (piloto_*), Zivilisten zufällig.
func _choose_model_id() -> String:
	if is_police or is_noose:
		var list: Array = SkinLib.NPC_POLICE_IDS
		return list[_rng.randi() % list.size()]
	return super._choose_model_id()


func _ready() -> void:
	# Phase 64: Archetyp-Trait fuer Lipsync-/Tod-Bias (Polizei/Gang).
	if is_gang:
		archetype = "gangster"
	elif is_police or is_noose:
		archetype = "polizei"
	super._ready()
	if _rig is GLBHumanoidRig:
		(_rig as GLBHumanoidRig).pose_event.connect(_on_npc_pose_event)
	Game.danger_event.connect(_on_danger)
	_shoot_ray = PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.ZERO, 1 | 2 | 8)
	_shoot_ray.exclude = [get_rid()]
	if is_police:
		# Kenney-Kappe (echtes Modell, CC0) als Polizei-Marker.
		var cap := SkinLib.get_prop_skin("hat_cap", 0.26)
		if not cap.is_empty():
			var hat := MeshInstance3D.new()
			hat.mesh = cap["mesh"]
			hat.position = Vector3(0, 0.13, 0)
			hat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_rig.bones["head"].add_child(hat)
		else:
			var hat := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.24, 0.08, 0.24)
			hat.mesh = bm
			hat.material_override = MatLib.get_mat("police")
			hat.position = Vector3(0, 0.30, 0)
			_rig.bones["head"].add_child(hat)


## Phase 25: SEK/NOOSE-Operator — Body Armor (damage_scale), Carbine,
## Taktik-Helm (1 kleines Mesh, geteiltes Material). Wird nach dem
## Pool-Spawn gerufen (Zivil-Pool → kein Polizei-Mützen-Doppel).
func mark_noose() -> void:
	is_noose = true
	is_police = true
	damage_scale = NooseLib.ARMOR_SCALE
	state = State.ANGRIFF
	if _rig != null:
		# Uniform-Modell nachrüsten (Pool-Zivilist -> NOOSE/Polizei-Look).
		if _rig.is_glb():
			var list: Array = SkinLib.NPC_POLICE_IDS
			_rig.set_character_id(list[_rng.randi() % list.size()])
		if _rig.bones.has("head"):
			var hard := SkinLib.get_prop_skin("hat_hard", 0.27)
			if not hard.is_empty():
				var helm := MeshInstance3D.new()
				helm.mesh = hard["mesh"]
				helm.position = Vector3(0, 0.14, 0)
				helm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				_rig.bones["head"].add_child(helm)
			else:
				var helm := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = Vector3(0.27, 0.15, 0.27)
				helm.mesh = bm
				helm.material_override = MatLib.get_mat("gunmetal")
				helm.position = Vector3(0, 0.29, 0)
				_rig.bones["head"].add_child(helm)


func _on_danger(pos: Vector3, _loud: bool) -> void:
	# Despawned (Pool-Free-List) oder tot: nicht reagieren (spart Signal-Arbeit).
	if _dead or process_mode == Node.PROCESS_MODE_DISABLED:
		return
	if is_gang or faction != "":
		return   # Gang-Mitglieder und Fraktions-NPCs geraten nicht in Panik.
	var d := global_position.distance_to(pos)
	if is_police:
		if Game.wanted_level >= 1 and d < 90.0:
			state = State.ANGRIFF
			_rig.set_face_talking(false)
			_rig.set_face_expression("anger")
	elif d < 45.0:
		_threat_pos = pos
		# Phase 41: Intensität ∝ gesichteten Opfern (0–1 → 1, 2–3 → 2, ≥ 4 → 3).
		var seen := _witnessed_victims()
		_panic_intensity = 3 if seen >= 4 else (2 if seen >= 2 else 1)
		state = State.PANIK
		_rig.set_face_talking(false)
		_rig.set_face_expression("fear")
		_state_timer = 0.8
		_panic_pulse_timer = PANIC_PULSE_INTERVAL   # erster Impuls nach 1 s
		# Phase 40: Panik-Schrei (ein globaler Cooldown im Sound-Autoload
		# deckeltä die Menge — kein Chor aus 200 gleichzeitigen Schreien).
		Sound.play_scream(global_position)
		# Phase 42 (Audio): Simlinerisch-Panik-Äußerung (40-m-Budget &
		# 6-Stimmen-Deckel greifen im VoiceManager selbst). Autoload-
		# Zugriff dynamisch: bare `VoiceManager` resolved sonst zur
		# Klasse (class_name) — Non-Static-Call wär ein Compile-Fehler.
		var voice := get_node_or_null("/root/VoiceManager")
		if voice != null:
			voice.call("say_npc", self, "kiez_passant", "idle", "panisch", int(get_instance_id()))


## Phase 39: Steckt nahe ALLTAG-NPCs an (Panik-Kettenreaktion).
## Ein Hop: bereits Panische/Fliehende werden nicht erneut versetzt;
## Polizei/Gang reagieren über _on_danger (Wanted/Rollen-Logik) — hier
## nur Distanz-Trigger. Aufruf: 1×/s aus der Panik/Flucht-Verarbeitung.
func _provoke_panic_neighbors() -> void:
	for node in get_tree().get_nodes_in_group("npc"):
		var other := node as NpcAI
		if other == null or other == self:
			continue
		if other.is_panicking():
			continue
		if global_position.distance_to(other.global_position) <= PANIC_SPREAD_RADIUS:
			other._on_danger(global_position, true)


func is_panicking() -> bool:
	return state == State.PANIK or state == State.FLUCHT


## Phase 79: Angepinkelt (Postal 2) — Wut oder Flucht, je nach Charakter.
## Die Reaktion kommt einmal je "Strahl" (PeeSystem hält einen Cooldown).
func on_peed(player: Node3D) -> void:
	if _dead or process_mode == Node.PROCESS_MODE_DISABLED:
		return
	if is_gang or _faction_ally:
		return   # eigene Leute sind geduldig
	_threat_pos = player.global_position if player != null else global_position
	_rig.set_face_talking(false)
	if is_police:
		_say("ordnungsamt")
		if Game.wanted_level >= 1:
			state = State.ANGRIFF
			_rig.set_face_expression("anger")
		return
	if faction != "":
		provoked = true
		state = State.ANGRIFF
		_rig.set_face_expression("anger")
		_say("bump")
		return
	if _rng.randf() < 0.55:
		_rig.set_face_expression("anger")
		_say("bump")
		start_brawl(player)   # Faustkampf gegen den Spieler
	else:
		_panic_intensity = 1
		_state_timer = 0.8
		_panic_pulse_timer = PANIC_PULSE_INTERVAL
		state = State.PANIK
		_rig.set_face_expression("fear")
		_say("disgust")


func _physics_process(delta: float) -> void:
	if _dead or in_vehicle:
		_cancel_pending_melee_attack()
		return   # Phase 16: sitzt im Fahrzeug — GangSystem koppelt die Position.
	if _rig.is_sitting():
		if state != State.ALLTAG or provoked or lassoed:
			stand_up()
		else:
			_tick_sitting_physics(delta)
			return
	if lassoed:
		# Phase 84: am Seil — die Figur bewegt sich nur noch mit dem Zug des Seils.
		velocity.x = _lasso_pull.x
		velocity.z = _lasso_pull.z
		_gravity_move(delta)
		return
	_attack_cooldown = maxf(0.0, _attack_cooldown - delta)
	_insult_cooldown = maxf(0.0, _insult_cooldown - delta)
	_tick_bubble(delta)
	# Phase 71: Fraktions-NPCs reagieren 1×/s auf den Spieler (Kiez-Ruf).
	if faction != "":
		_faction_timer -= delta
		if _faction_timer <= 0.0:
			_faction_timer = 1.0
			_tick_faction()
	# Phase 10: Rekrutierte Gang-Mitglieder (gang_system setzt state=FOLLOW)
	# laufen die eigene FSM: FOLLOW = Formation hinter dem Spieler, gültiges
	# gang_target → ANGRIFF, Ziel verloren → zurück zu FOLLOW. Unrekrutierte
	# is_gang-NPCs (z. B. Panik-Tests) bleiben ALLTAG (Wander-FSM).
	# Phase 71: Verbündete Fraktions-NPCs nutzen dieselbe FOLLOW/ANGRIFF-FSM.
	if is_gang or (_faction_ally and (state == State.FOLLOW or state == State.ANGRIFF)):
		if state == State.FOLLOW or state == State.ANGRIFF:
			var enemy := gang_target
			if enemy != null and (not is_instance_valid(enemy)
					or (enemy is NpcDummy and (enemy as NpcDummy).is_dead())):
				enemy = null
				gang_target = null
			state = State.ANGRIFF if enemy != null else State.FOLLOW
		match state:
			State.FOLLOW:
				_tick_follow(delta)
			State.ANGRIFF:
				_tick_gang(delta)
			_:
				super._physics_process(delta)   # ALLTAG: wandern (nicht rekrutiert)
		return
	elif is_police and Game.wanted_level >= 2 and state != State.ANGRIFF:
		state = State.ANGRIFF
	# Phase 39: Panik springt auf Nachbarn über (1×/s, nur in Panik/Flucht).
	if state == State.PANIK or state == State.FLUCHT:
		_panic_pulse_timer -= delta
		if _panic_pulse_timer <= 0.0:
			_panic_pulse_timer = PANIC_PULSE_INTERVAL
			_provoke_panic_neighbors()
	match state:
		State.ALLTAG:
			# Phase 64: Plapper-Mund via Visme-Engine (Silben aus
			# SimlishPhrase) statt sinusoidalem Fallback — echter Mundform-Lauf.
			_talk_timer -= delta
			if _talk_timer <= 0.0:
				_talk_timer = _rng.randf_range(5.0, 9.0)
				_talk_active = 2.6
				var seed := int(_rng.randi())
				var syl: Array = SimlishPhrase.phrase("kiez_passant", "idle", "neutral", seed)["syllables"]
				_rig.face_start_lipsync(syl, 2.4, seed)
			if _talk_active > 0.0:
				_talk_active -= delta
				if _talk_active <= 0.0:
					_rig.face_stop_lipsync()
			super._physics_process(delta)   # Wander-Verhalten aus NpcDummy.
		State.PANIK:
			_tick_panik(delta)
		State.FLUCHT:
			_tick_flucht(delta)
		State.ANGRIFF:
			if is_gang:
				_tick_gang(delta)
			else:
				_tick_angriff(delta)
		State.FOLLOW:
			_tick_follow(delta)
		State.KAMPF:
			_tick_kampf(delta)


func _tick_panik(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 8.0 * delta)
	velocity.z = move_toward(velocity.z, 0.0, 8.0 * delta)
	_gravity_move(delta)
	_rig.update_locomotion(delta, 0.0)
	_rig.play_clip(str(AnimPoseLib.STATE_CLIPS.get("PANIK", "panic_freeze")), 0.25)
	_rig.aim_head(_threat_pos + Vector3.UP * 1.5, delta * 6.0)
	_state_timer -= delta
	if _state_timer <= 0.0:
		state = State.FLUCHT
		# Phase 41: Intensität 1/2/3 → 4/5/6 s Flucht.
		_state_timer = PANIC_FLUCHT_TIME + float(_panic_intensity - 1) * PANIC_FLUCHT_TIME_STEP


func _tick_flucht(delta: float) -> void:
	var away := global_position - _threat_pos
	away.y = 0.0
	if away.length() < 0.1:
		away = Vector3.FORWARD
	away = away.normalized()
	# Phase 41: Intensität 1/2/3 → 4,5 / 5,25 / 6,0 m/s.
	var flee_speed := PANIC_FLEE_SPEED + float(_panic_intensity - 1) * PANIC_FLEE_SPEED_STEP
	velocity.x = away.x * flee_speed
	velocity.z = away.z * flee_speed
	rotation.y = ProcAnim.damp_angle(rotation.y, atan2(away.x, away.z), 8.0, delta)
	_gravity_move(delta)
	_rig.update_locomotion(delta, flee_speed)
	_rig.play_clip(str(AnimPoseLib.STATE_CLIPS.get("FLUCHT", "run_panic")), 0.3)
	_rig.aim_head(_threat_pos + Vector3.UP * 1.4, delta * 4.0)
	_state_timer -= delta
	if _state_timer <= 0.0 or global_position.distance_to(_threat_pos) > 40.0:
		state = State.ALLTAG
		_panic_intensity = 1
		_pick_target()


## Phase 60: GTA-gerechte Zielwahl — am Feuergefecht beteiligte Bewaffnete
## (Gang-Mitglieder im ANGRIFF-State, max 45 m) sind gefährlichere Ziele als
## der Spieler und werden bevorzugt. Ohne bewaffnete Alternative zielen Polizei
## wie zuvor auf den Spieler.
func _pick_police_target() -> Node3D:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	var armed_best: Node3D = null
	var armed_d := 45.0
	for n in get_tree().get_nodes_in_group("npc"):
		var npc := n as NpcAI
		if npc == null or npc == self or not npc.is_gang or npc.is_dead():
			continue
		if npc.state != State.ANGRIFF:
			continue
		var d := npc.global_position.distance_to(global_position)
		if d < armed_d:
			armed_d = d
			armed_best = npc
	if armed_best != null:
		return armed_best
	# Phase 74: ohne Sichtlinie suchen Cops die letzte bekannte Position.
	if is_police and Game.wanted_level > 0 and not Game.heat_seen and Game.heat_lkp_valid:
		var lkp := Game.heat_lkp_node
		if lkp != null and is_instance_valid(lkp):
			return lkp
	return _player if (_player != null and is_instance_valid(_player)) else null


func _tick_angriff(delta: float) -> void:
	var target := _pick_police_target()
	if target == null:
		state = State.ALLTAG
		_rig.stop_pose_clip(0.2)
		_rig.aim_head(Vector3.ZERO, 0.0)
		return
	var to := target.global_position - global_position
	to.y = 0.0
	var d := to.length()
	# Police hold fire below the profile's lethal threshold; NOOSE always engages.
	var hold_only := is_police and not is_noose and Game.wanted_level < ProfileLib.lethal_star(Game.profile_tier())
	# Phase 74: an der letzten bekannten Position angekommen → Suchmodus
	# (kein Schuss ins Leere); sobald wieder Sicht besteht, greifen sie an.
	if target == Game.heat_lkp_node and d <= 10.0:
		state = State.ALLTAG
		return
	var move_speed := NooseLib.SPEED if is_noose else 3.2
	if d > 10.0:
		var dir := to / d
		velocity.x = dir.x * move_speed
		velocity.z = dir.z * move_speed
		rotation.y = ProcAnim.damp_angle(rotation.y, atan2(dir.x, dir.z), 8.0, delta)
		_rig.update_locomotion(delta, move_speed)
		_rig.stop_pose_clip(0.25)
	else:
		velocity.x = move_toward(velocity.x, 0.0, 8.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 8.0 * delta)
		_rig.update_locomotion(delta, 0.0)
		_rig.play_clip("police_halt" if hold_only else ("aim_rifle" if is_noose else "aim_pistol"), 0.25)
	_gravity_move(delta)
	_rig.aim_head(target.global_position + Vector3.UP * 1.5, delta * 8.0)
	var engage := NooseLib.ENGAGE_DIST if is_noose else 25.0
	if d < engage and _attack_cooldown <= 0.0 and not hold_only:
		_attack_cooldown = NooseLib.FIRE_INTERVAL if is_noose else 0.8
		_shoot_at(target)


## Polizei-Schuss auf Ziel (Spieler oder Bewaffneter). Nur der angegriffene
## Collider nimmt Schaden — Fremd-NPCs in der Sichtlinie blockieren
## (keine friendly fire, kein Phantom-Schuss durch Zivilisten).
func _shoot_at(target: Node3D) -> void:
	var from := global_position + Vector3.UP * 1.5
	var to := target.global_position + Vector3.UP * 1.2
	_shoot_ray.from = from
	_shoot_ray.to = to
	var hit := get_world_3d().direct_space_state.intersect_ray(_shoot_ray)
	Gore.burst_spark(from, (to - from).normalized())
	if not hit.is_empty() and hit.get("collider") == target:
		var dmg := NooseLib.DAMAGE if is_noose else 8.0
		if target.has_method("apply_damage"):
			NpcDummy.attacker_is_player = false   # Phase 71: NPC-Schaden ist kein Spielerschaden
			target.call("apply_damage", dmg, hit["position"], (to - from).normalized(), "bullet", false)


func _gravity_move(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= _gravity * delta
	else:
		velocity.y = maxf(velocity.y, 0.0)
	move_and_slide()


func get_state() -> State:
	return state


## Phase 41: aktuelle Panik-Intensität (1–3). Nur für Tests/Diagnose.
func get_panic_intensity() -> int:
	return _panic_intensity


## Phase 41: Wie viele Leichen hat dieses NPC beim PANIK-Eintritt im
## Umfeld (grobe Sichtkontakt-Proxie, kein Sichtstrahl-Kegel)?
func _witnessed_victims() -> int:
	var victims := 0
	for node in get_tree().get_nodes_in_group("npc"):
		var t := node as NpcDummy
		if t == null or t == self:
			continue
		if not t.is_dead():
			continue
		if global_position.distance_to(t.global_position) <= WITNESS_RADIUS:
			victims += 1
	return victims


## Phase 10: Gang-Kampf — Gegner jagen und beschießen.
func _tick_gang(delta: float) -> void:
	var enemy := gang_target
	if enemy == null or not is_instance_valid(enemy):
		return
	if enemy is NpcDummy and (enemy as NpcDummy).is_dead():
		gang_target = null
		return
	var to := enemy.global_position - global_position
	to.y = 0.0
	var d := to.length()
	if d > 9.0:
		var dir := to / d
		velocity.x = dir.x * 3.6
		velocity.z = dir.z * 3.6
		rotation.y = ProcAnim.damp_angle(rotation.y, atan2(dir.x, dir.z), 8.0, delta)
		_rig.update_locomotion(delta, 3.6)
		_rig.stop_pose_clip(0.25)
	else:
		velocity.x = move_toward(velocity.x, 0.0, 8.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 8.0 * delta)
		_rig.update_locomotion(delta, 0.0)
		_rig.play_clip("aim_rifle", 0.25)
	_gravity_move(delta)
	_rig.aim_head(enemy.global_position + Vector3.UP * 1.5, delta * 8.0)
	if d < 28.0 and _attack_cooldown <= 0.0:
		_attack_cooldown = 0.8
		_shoot_target(enemy)


## Phase 10 (FOLLOW): Gang/Eskorte folgt dem Spieler in Formation
## (Offset pro Mitglied), ohne eigenes Kampfziel.
func _tick_follow(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	if _player == null:
		return
	var off := Basis(Vector3.UP, _player.rotation.y) * Vector3(gang_offset_x, 0, 2.6)
	var target := _player.global_position + off
	var to2 := target - global_position
	to2.y = 0.0
	var d2 := to2.length()
	if d2 > 2.0:
		var dir2 := to2 / d2
		var spd := minf(5.0, d2 * 2.0)
		velocity.x = dir2.x * spd
		velocity.z = dir2.z * spd
		rotation.y = ProcAnim.damp_angle(rotation.y, atan2(dir2.x, dir2.z), 8.0, delta)
		_rig.update_locomotion(delta, spd)
	else:
		velocity.x = move_toward(velocity.x, 0.0, 8.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 8.0 * delta)
		_rig.update_locomotion(delta, 0.0)
	_gravity_move(delta)


## Gang-Schuss auf ein Ziel (Polizei/Feind), 8 Schaden wie Polizei-Schuss.
func _shoot_target(target: Node3D) -> void:
	var from := global_position + Vector3.UP * 1.5
	var to := target.global_position + Vector3.UP * 1.2
	_shoot_ray.from = from
	_shoot_ray.to = to
	var hit := get_world_3d().direct_space_state.intersect_ray(_shoot_ray)
	Gore.burst_spark(from, (to - from).normalized())
	if not hit.is_empty():
		var col: Object = hit.get("collider")
		if col is Node and col.has_method("apply_damage"):
			NpcDummy.attacker_is_player = false   # Phase 71: NPC-Schaden ist kein Spielerschaden
			col.call("apply_damage", 8.0, hit["position"], (to - from).normalized(), "bullet", false)


# ------------------------------------------------------------
# Phase 71: Fraktions-NPCs
# ------------------------------------------------------------

## Fraktions-Rolle setzen (Pool-Spawn). "" = Zivilist (räumt die Rolle ab).
func set_faction(id: String, district: String) -> void:
	faction = id
	home_district = district
	provoked = false
	_faction_ally = false
	brawl_target = null
	_cancel_pending_melee_attack()
	if state == State.KAMPF:
		state = State.ALLTAG
	_help_timer = 0.0
	_look_judged = false
	_greeted = false
	_taunt_timer = 0.0
	_insult_cooldown = 0.0
	_insult_count = 0
	_last_insult_msec = -INSULT_ESCALATION_WINDOW_MSEC
	gang_target = null
	if _bubble != null:
		_bubble.visible = false
	if id == "":
		if _band != null:
			_band.visible = false
		# Pool-Reuse als Zivilist/Polizei: Persönlichkeit zurück auf den Archetyp.
		if not is_gang:
			archetype = "polizei" if is_police else "kiez_passant"
		_personality = PERSONALITIES.get(archetype, PERSONALITIES["kiez_passant"])
		return
	archetype = "gangster"
	_personality = PERSONALITIES["gangster"]
	if _band == null:
		if _band_mesh == null:
			_band_mesh = BoxMesh.new()
			_band_mesh.size = Vector3(0.115, 0.07, 0.115)
		_band = MeshInstance3D.new()
		_band.name = "FactionBand"
		_band.mesh = _band_mesh
		_band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var bone: Node3D = _rig.bones.get("arm_l", null)
		if bone != null:
			bone.add_child(_band)
			_band.position = Vector3(0, 0.05, 0)
	_band.visible = true
	_band.material_override = WardrobeLib.material_for_color(FactionLib.color_of(id), "faction_%s" % id)


func is_faction() -> bool:
	return faction != ""


func is_ally() -> bool:
	return _faction_ally


## 1-Hz-Reaktion auf den Spieler (nur Distanz < FACTION_RANGE).
func _tick_faction() -> void:
	if _dead or in_vehicle or faction == "":
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
		if _player == null:
			return
	var d := global_position.distance_to(_player.global_position)
	if _faction_ally:
		_tick_ally(d)
		return
	if state == State.KAMPF:
		# Phase 76: erst die Schlägerei im Kiez-Konflikt; wer den Spieler
		# provoziert hat, dreht sich zu ihm um.
		if provoked:
			brawl_target = null
			_cancel_pending_melee_attack()
			state = State.ANGRIFF
		return
	if d > FACTION_RANGE:
		return
	var fs := get_tree().get_first_node_in_group("faction_system") as FactionSystem
	if fs == null:
		return
	var style := "zivil"
	var cs := get_tree().get_first_node_in_group("clothing_system") as ClothingSystem
	if cs != null:
		style = cs.dominant_style()
	var night := false
	var dn := get_tree().get_first_node_in_group("day_night")
	if dn != null and dn.has_method("is_night"):
		night = bool(dn.call("is_night"))
	if not _look_judged and d < FACTION_LOOK_RANGE:
		_look_judged = true
		fs.note_look(faction, home_district, style)
	var r := fs.reaction_for(faction, home_district, night, style, provoked)
	_taunt_timer = maxf(0.0, _taunt_timer - 1.0)
	if r != FactionLib.Reaction.ANGRIFF and state == State.ANGRIFF and not has_meta("conflict"):
		# De-Eskalation (Morgengrauen, Spieler hat aufgehört zu provozieren).
		state = State.ALLTAG
		_pick_target()
	match r:
		FactionLib.Reaction.ANGRIFF:
			if state != State.ANGRIFF:
				state = State.ANGRIFF
				_rig.set_face_talking(false)
				_rig.set_face_expression("anger")
				_say("taunt")
		FactionLib.Reaction.POEBELN:
			if state == State.ALLTAG and _taunt_timer <= 0.0:
				_taunt_timer = FACTION_TAUNT_CD
				_say("taunt")
		FactionLib.Reaction.HELFEN:
			if d < FACTION_JOIN_RANGE and state == State.ALLTAG:
				_join_ally()
		_:
			if not _greeted and d < FACTION_LOOK_RANGE and state == State.ALLTAG:
				_greeted = true
				if fs.get_tier(faction) >= FactionLib.Tier.AKZEPTIERT:
					_say("warn" if Game.wanted_level >= 1 else "greet")


## Kontextreaktion auf die Spieler-Geste. Gewaltereignisse bleiben an
## bestehende Wanted-/Fraktionsregeln gebunden: Zivilisten kommentieren,
## Fraktions-/Gang-NPCs werden feindselig, Polizei warnt bzw. verfolgt bei
## bereits aktivem Wanted-Level. Rückgabe false bedeutet: ignoriert/Cooldown.
func on_insult(source: Node3D) -> bool:
	if _dead or in_vehicle or lassoed or state != State.ALLTAG \
			or (_rig != null and _rig.is_sitting()) \
			or source == null or not is_instance_valid(source) or _insult_cooldown > 0.0:
		return false
	var distance := source.global_position.distance_to(global_position)
	if distance > INSULT_MAX_RANGE or not _insult_has_line_of_sight(source):
		return false
	var now_msec := Time.get_ticks_msec()
	if now_msec - _last_insult_msec > INSULT_ESCALATION_WINDOW_MSEC:
		_insult_count = 0
	_insult_count += 1
	_last_insult_msec = now_msec
	_insult_cooldown = 3.0
	var escalated := _insult_count >= INSULT_ESCALATION_HITS
	var line_seed := int(get_instance_id()) + int(now_msec / 250)
	if is_police or is_noose:
		_speak_insult_reply("polizei_berlin", "ansage", TauntDialogue.npc_reply("polizei", line_seed), "Warnung", line_seed)
		_rig.set_face_expression("anger")
		_rig.play_clip("talk_angry", 0.16, true)
		if Game.wanted_level > 0:
			_threat_pos = source.global_position
			state = State.ANGRIFF
		return true
	if faction != "" or is_gang:
		_rig.set_face_expression("anger")
		_rig.play_clip("talk_angry", 0.16, true)
		_speak_insult_reply("clubgaenger", "empört",
			TauntDialogue.npc_reply("gangster", line_seed),
			"Bedrohliche Reaktion" if escalated else "Warnung", line_seed)
		if not escalated:
			return true
		provoked = true
		_threat_pos = source.global_position
		if faction != "":
			brawl_target = null
			_cancel_pending_melee_attack()
		state = State.ANGRIFF
		return true
	# Zivilisten bleiben gewaltfrei; Nähe und Stolz steuern nur den Ton.
	var presentation := _civilian_insult_presentation(distance)
	var mood := "empört" if str(presentation["expression"]) == "anger" else "genervt"
	if str(presentation["meaning"]) == "gelassen":
		mood = "entspannt"
	var voice_archetype := archetype if BerlinDialogueBank.archetype_ids().has(archetype) else "kiez_passant"
	_speak_insult_reply(voice_archetype, mood, TauntDialogue.npc_reply("zivilist", line_seed),
		str(presentation["meaning"]), line_seed)
	_rig.set_face_expression(str(presentation["expression"]))
	_rig.play_clip(str(presentation["clip"]), 0.18, true)
	return true


func _speak_insult_reply(voice_archetype: String, mood: String, authored_text: String,
		meaning: String, seed: int) -> void:
	var voice := get_node_or_null("/root/VoiceManager")
	if voice != null:
		var subtitle_meaning := "%s · %s" % [authored_text, meaning]
		var utterance_id: Variant = voice.call("say_npc", self, voice_archetype,
			"taunt", mood, seed, authored_text, subtitle_meaning)
		if int(utterance_id) >= 0:
			return
	_show_bubble(authored_text, meaning)


func _civilian_insult_presentation(distance: float) -> Dictionary:
	var pride := int(_personality.get("pride", 4))
	if pride <= 2:
		return {"meaning": "gelassen", "expression": "neutral", "clip": "shrug"}
	if distance >= INSULT_DISTANT_RANGE:
		return {"meaning": "knapp", "expression": "neutral", "clip": "shrug"}
	if pride >= 7:
		return {"meaning": "deutlich empört", "expression": "anger", "clip": "talk_angry"}
	if distance < INSULT_CLOSE_RANGE:
		return {"meaning": "empört", "expression": "anger", "clip": "talk_angry"}
	return {"meaning": "genervt", "expression": "neutral", "clip": "shrug"}


func _insult_has_line_of_sight(source: Node3D) -> bool:
	var world := get_world_3d()
	if world == null:
		return false
	var from := source.global_position + Vector3.UP * 1.4
	var to := global_position + Vector3.UP * 1.4
	var excluded: Array[RID] = [get_rid()]
	if source is CollisionObject3D:
		excluded.append((source as CollisionObject3D).get_rid())
	var query := PhysicsRayQueryParameters3D.create(from, to, 1 | 4 | 8 | 16, excluded)
	query.collide_with_areas = false
	return world.direct_space_state.intersect_ray(query).is_empty()


## Verbündet: folgt dem Spieler, greift Polizei ab 2★ an (wie Gang-FOLLOW).
func _join_ally() -> void:
	_faction_ally = true
	_help_timer = FACTION_HELP_TIME
	gang_offset_x = _rng.randf_range(-1.4, 1.4)
	gang_target = null
	state = State.FOLLOW
	_say("join")


func _leave_ally() -> void:
	_faction_ally = false
	_help_timer = 0.0
	gang_target = null
	if state == State.FOLLOW or state == State.ANGRIFF:
		state = State.ALLTAG
		_pick_target()


func _tick_ally(d: float) -> void:
	_help_timer -= 1.0
	if _help_timer <= 0.0 or d > FACTION_LEAVE_RANGE or provoked:
		_leave_ally()
		return
	if Game.wanted_level >= 2:
		var cop := _nearest_police(FACTION_COP_RANGE)
		gang_target = cop
		state = State.ANGRIFF if cop != null else State.FOLLOW
	else:
		gang_target = null
		state = State.FOLLOW


func _nearest_police(radius: float) -> Node3D:
	var best: Node3D = null
	var best_d := radius
	for n in get_tree().get_nodes_in_group("npc"):
		var npc := n as NpcAI
		if npc == null or npc == self or not npc.is_police or npc.is_dead():
			continue
		var d := npc.global_position.distance_to(global_position)
		if d < best_d:
			best_d = d
			best = npc
	return best


## Simlish-Äußerung (Phase 87): Ton + Sprechblase kommen aus dem VoiceManager.
## kind = Anlass (bump, disgust, ordnungsamt, taunt, greet, warn, join).
## Ohne VoiceManager (oder außerhalb der Hörweite) bleibt die Label3D-Blase.
func _say(kind: String) -> void:
	var arch := "kiez_passant"
	var ctx := "idle"
	var mood := "neutral"
	match kind:
		"ordnungsamt":
			arch = "ordnungsamt"
			ctx = "police"
			mood = "ansage"
		"bump":
			ctx = "bump"
			mood = "genervt"
		"disgust":
			ctx = "bump"
			mood = "empört"
		"taunt", "greet", "warn", "join":
			var spec := FactionLib.voice_spec(kind, faction)
			if spec.is_empty():
				return
			arch = str(spec["archetype"])
			ctx = str(spec["context"])
			mood = str(spec["mood"])
		_:
			return
	var seed := int(_rng.randi())
	var voice := get_node_or_null("/root/VoiceManager")
	if voice != null:
		var id: Variant = voice.call("say_npc", self, arch, ctx, mood, seed)
		if int(id) >= 0:
			return
	_show_bubble(str(SimlishPhrase.phrase(arch, ctx, mood, seed)["text"]),
		BerlinDialogueBank.meaning_for(ctx, mood))


## Sprechblase über dem Kopf (1 Label3D je NPC, wiederverwendet) — Rückfall.
func _show_bubble(text: String, meaning: String = "") -> void:
	if not Game.gesture_subtitles_enabled or text == "":
		return
	if _bubble == null:
		_bubble = Label3D.new()
		_bubble.name = "Bubble"
		_bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_bubble.font_size = 28
		_bubble.pixel_size = 0.0045
		_bubble.outline_size = 8
		_bubble.modulate = Color(1, 1, 1)
		_bubble.outline_modulate = Color(0, 0, 0)
		_bubble.position = Vector3(0, 2.15, 0)
		add_child(_bubble)
	_bubble.text = "%s\nSinngemäß: %s" % [text, meaning] if not meaning.is_empty() else text
	_bubble.visible = true
	_bubble_timer = 3.5


func _tick_bubble(delta: float) -> void:
	if _bubble != null and _bubble.visible:
		_bubble_timer -= delta
		if _bubble_timer <= 0.0:
			_bubble.visible = false


# ------------------------------------------------------------
# Phase 76: Kiez-Konflikt — Faustkampf gegen einen anderen NPC
# ------------------------------------------------------------

## Gegner für den Konflikt setzen (KiezConflictSystem, 1 Hz).
## Provozierte NPCs bleiben beim Spieler (ANGRIFF).
func start_brawl(target: Node3D) -> void:
	if target != brawl_target:
		_cancel_pending_melee_attack()
	brawl_target = target
	if _dead or provoked or in_vehicle:
		return
	stand_up()
	state = State.KAMPF


func stop_brawl() -> void:
	brawl_target = null
	_cancel_pending_melee_attack()
	if state == State.KAMPF:
		state = State.ALLTAG
		_pick_target()


func _cancel_pending_melee_attack() -> void:
	_melee_pending_target = null
	_melee_pending_clip = ""
	_melee_hit_timer = 0.0


func _tick_kampf(delta: float) -> void:
	_resolve_melee_attack(delta)
	var foe := brawl_target
	if foe == null or not is_instance_valid(foe) or (foe is NpcDummy and (foe as NpcDummy).is_dead()):
		brawl_target = null
		velocity.x = move_toward(velocity.x, 0.0, 8.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 8.0 * delta)
		_gravity_move(delta)
		_rig.update_locomotion(delta, 0.0)
		return
	var to := foe.global_position - global_position
	to.y = 0.0
	var d := to.length()
	var dir := to / maxf(d, 0.001)
	if d > 1.4:
		velocity.x = dir.x * 3.0
		velocity.z = dir.z * 3.0
		rotation.y = ProcAnim.damp_angle(rotation.y, atan2(dir.x, dir.z), 8.0, delta)
		_rig.update_locomotion(delta, 3.0)
	else:
		velocity.x = move_toward(velocity.x, 0.0, 8.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 8.0 * delta)
		_rig.update_locomotion(delta, 0.0)
	_gravity_move(delta)
	_rig.aim_head(foe.global_position + Vector3.UP * 1.5, delta * 8.0)
	if d < 1.9:
		if _melee_pending_target == null:
			if _attack_cooldown <= 0.0:
				_queue_melee_attack(foe)
			else:
				_rig.play_clip(str(AnimPoseLib.STATE_CLIPS.get("KAMPF", "fight_guard")), 0.2)
	else:
		_rig.stop_pose_clip(0.2)


func _queue_melee_attack(foe: Node3D) -> void:
	_attack_cooldown = KiezConflictLib.BRAWL_COOLDOWN
	var clip_name := "punch_r" if _rng.randf() < 0.78 else "kick_r"
	var event_time := 0.20 if clip_name == "punch_r" else 0.28
	if _rig is GLBHumanoidRig:
		(_rig as GLBHumanoidRig).play_clip(clip_name, 0.06, true)
		event_time = (_rig as GLBHumanoidRig).get_pose_event(
			clip_name, "hit", event_time)
	_melee_pending_target = foe
	_melee_pending_clip = clip_name if _rig is GLBHumanoidRig else ""
	var hit_margin := 0.15 if _rig is GLBHumanoidRig else 0.0
	_melee_hit_timer = maxf(event_time + hit_margin, 0.05)  # Event-Fehler-Fallback.


func _on_npc_pose_event(clip_name: String, event_name: String) -> void:
	if event_name == "hit" and clip_name == _melee_pending_clip and _melee_pending_target != null:
		# The authored hit frame is authoritative; the timer is only a fallback
		# for clips/rigs whose event signal could not be delivered.
		_melee_hit_timer = 0.0
		_resolve_melee_attack(0.0)


func _resolve_melee_attack(delta: float) -> void:
	if _melee_pending_target == null:
		return
	if not is_instance_valid(_melee_pending_target):
		_melee_pending_target = null
		_melee_pending_clip = ""
		return
	_melee_hit_timer -= delta
	if _melee_hit_timer > 0.0:
		return
	var foe := _melee_pending_target
	_melee_pending_target = null
	_melee_pending_clip = ""
	if foe is NpcDummy and (foe as NpcDummy).is_dead():
		return
	var to := foe.global_position - global_position
	to.y = 0.0
	if to.length() > 2.2:
		return
	var dir := to.normalized() if to.length_squared() > 0.0001 else Vector3.FORWARD
	NpcDummy.attacker_is_player = false   # NPC-Schaden ist kein Spielerschaden
	foe.call("apply_damage", brawl_damage, foe.global_position + Vector3.UP * 1.2, dir, "melee", false)
	if foe is CharacterBody3D:
		(foe as CharacterBody3D).velocity += dir * 2.0
