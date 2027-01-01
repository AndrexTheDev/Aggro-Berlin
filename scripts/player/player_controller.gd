class_name PlayerController
extends CharacterBody3D
## ============================================================
## PlayerController — Hybrid-1st/3rd-Person-Controller
## ------------------------------------------------------------
## PERFORMANCE:
##  * EIN CharacterBody3D für beide Kameras (kein Doppel-Body).
##  * Headbob/Sway/FOV rein prozedural (Sinus + Lerp) — keine
##    Animations-Assets, keine AnimationPlayer-Tracks im RAM.
##  * Mantling über 2 Raycasts statt teurer Shape-Casts.
##  * Tritt = eine Sphere-Query nur im Tritt-Frame (kein Dauer-Polling).
##  * Kamera-Umschaltung (V) blendet nur Mesh-Sichtbarkeit, kein
##    Szenen-Reload, keine Allokation.
## ============================================================

# --- Bewegungs-Tuning (Meter/Sekunden, Godot-Einheiten = Meter) ---
const WALK_SPEED := 4.2
const SPRINT_SPEED := 7.0
const CROUCH_SPEED := 2.0
const ACCEL_GROUND := 14.0
const ACCEL_AIR := 3.5
const FRICTION := 10.0
const JUMP_VELOCITY := 4.8
const COYOTE_TIME := 0.12
const JUMP_BUFFER := 0.12

# --- Körpermaße ---
const STAND_HEIGHT := 1.8
const CROUCH_HEIGHT := 1.0
const EYE_STAND := 1.62
const EYE_CROUCH := 0.92
const BODY_RADIUS := 0.35

# --- Kamera ---
const FOV_NORMAL := 75.0
const FOV_SPRINT := 84.0
const THIRD_PERSON_DISTANCES := [0.0, 2.15, 3.25, 5.1]
const THIRD_PERSON_SHOULDER := [0.0, 0.42, 0.48, 0.58]
const THIRD_PERSON_HEIGHT := [0.0, 0.00, 0.08, 0.24]
const CAM_SWITCH_SPEED := 10.0
const CONTROLLER_LOOK_SPEED := 2.2  # radians/second at full stick deflection.

# --- Tritt ---
const KICK_RANGE := 1.9
const KICK_RADIUS := 0.55
const KICK_IMPULSE := 9.0
const KICK_COOLDOWN := 0.45

# --- Mantling ---
const MANTLE_MIN := 0.7
const MANTLE_MAX := 2.1
const MANTLE_TIME := 0.42

enum CamMode { FIRST_PERSON, THIRD_PERSON_CLOSE, THIRD_PERSON_STANDARD, THIRD_PERSON_FAR }
const CAM_MODE_COUNT := 4
enum MoveState { NORMAL, MANTLING, SWIMMING, HOOD_SLIDE }

# --- Phase 13: Schwimmen/Tauchen (GTA5-Soll, siehe docs/PHASE13_RESEARCH.md) ---
const SWIM_SPEED := 2.6
const SWIM_SPRINT := 4.4
const SWIM_ACCEL := 4.5
const DIVE_SPEED := 2.2
## Ab dieser Wassertiefe über den Füßen ist Stehen unmöglich -> Schwimmen.
const SWIM_DEPTH := 1.35
## So tief liegen die Füße beim Schwimmen an der Oberfläche (Kopf bleibt frei).
const FLOAT_DEPTH := 1.15
const BREATH_BASE := 18.0
## Je 20 % Lungenkapazität +5 s (GTA5-Regel).
const BREATH_PER_STEP := 5.0
const DROWN_DPS := 18.0
const SWIM_STAMINA := 6.0
const STAMINA_REGEN := 1.2
## Lungenkapazität +2 % pro Minute unter Wasser.
const LUNG_GAIN_PER_SEC := 0.02 / 60.0

@export var cam_mode: CamMode = CamMode.FIRST_PERSON

var gravity: float = 9.8
var _coyote: float = 0.0
var _jump_buffer: float = 0.0
var _coop_jump_intent_pending := false
var _kick_cooldown: float = 0.0
var _kick_combo_index: int = 0
var _pending_kick: Dictionary = {}
var _kick_token: int = 0
const KICK_EVENT_TIMEOUT := 0.75
## Phase 37 (HL2/GTA-Kern): Fahr-Impakt-Betäubung. Während _hit_stun > 0
## ignoriert der Spieler Bewegungs-Input (Sturz-/Taumeln-Gefühl),
## Schwerkraft und Kamera-Shake laufen normal weiter.
var _hit_stun: float = 0.0
var _crouching: bool = false
var _sprinting: bool = false
var _move_state: MoveState = MoveState.NORMAL

# Phase 13: Wasserzustand. lung_capacity ist ein persistierter Stat.
var lung_capacity: float = 0.0
var _cover: CoverSystem = null
var _aim_assist: AimAssist = null
var _grenades: GrenadeSystem = null
var _parachute: Parachute = null
var _air_peak_sink: float = 0.0
var _breath: float = BREATH_BASE
var _swim_stamina: float = SWIM_STAMINA
var _diving: bool = false
var _head_under: bool = false
var _in_water: bool = false

# Mantling-Zwischenspeicher (keine Array-Allokation pro Frame).
var _mantle_t: float = 0.0
var _mantle_from: Vector3 = Vector3.ZERO
var _mantle_up: Vector3 = Vector3.ZERO
var _mantle_to: Vector3 = Vector3.ZERO
# Phase 97.3: kontextsensitive Hauben-Überquerung (fahrzeugrelativer Bogen).
var _slide_vehicle: SandboxVehicle = null
var _slide_from_local: Vector3 = Vector3.ZERO
var _slide_control_local: Vector3 = Vector3.ZERO
var _slide_to_local: Vector3 = Vector3.ZERO
var _slide_elapsed: float = 0.0
var _slide_duration: float = 0.82
var _slide_saved_collision_mask: int = 0

# Prozeduraler Headbob/Sway.
var _bob_phase: float = 0.0
var _bob_weight: float = 0.0
var _sway_offset: Vector2 = Vector2.ZERO
var _land_dip: float = 0.0
var _land_vel: float = 0.0
var _was_on_floor: bool = true
## Phase 38: Distanz-Akkumulator für Fußschritt-Cadenz.
var _step_acc: float = 0.0
var _kick_anim: float = 0.0
var _shake_time: float = 0.0

# Gecachte Node-Referenzen (kein get_node() im Hot-Path).
@onready var _collision: CollisionShape3D = $CollisionShape3D
@onready var _pivot: Node3D = $CameraPivot
@onready var _spring: SpringArm3D = $CameraPivot/SpringArm3D
@onready var _camera: Camera3D = $CameraPivot/SpringArm3D/Camera3D
@onready var _body_mesh: Node3D = $BodyMesh
@onready var _viewmodel: Node3D = $CameraPivot/SpringArm3D/Camera3D/Viewmodel
@onready var _grabber: Node3D = $Grabber
@onready var _mantle_front: RayCast3D = $MantleFront
@onready var _mantle_top: RayCast3D = $MantleTop

var _capsule: CapsuleShape3D
var _pitch: float = 0.0
var _cam_dist: float = 0.0
var _fov_target: float = FOV_NORMAL
var _kick_query: PhysicsShapeQueryParameters3D = null
var _kick_shape: SphereShape3D = null
var _weapon_system: WeaponSystem = null
# Phase 68: Körperzustand (Ausdauer, Verletzungen, Blutung) — 4-Hz-Tick.
var _body: BodySystem = null
var _clothing: ClothingSystem = null
var _faction: FactionSystem = null
var _pee: PeeSystem = null   # Phase 79
var _surf: SurfSystem = null   # Phase 81: Dach-Surfen
var _lasso: LassoSystem = null   # Phase 84: Lasso/Abschleppseil
var _mantle_anchor: Node3D = null   # Phase 81: Fahrzeug, an dem das Kletterziel hängt
var _mantle_local: Vector3 = Vector3.ZERO
var _mantle_dur: float = MANTLE_TIME
# Phase 5: Spieler-Gesundheit (Polizei/NPC-Angriffe), Respawn bei Tod.
var health: float = 100.0
var _player_dead: bool = false
var _interaction_locked: bool = false
var _last_insult_time_msec: int = -10000
## Phase 56: Spieler-Tod mit physikalischem Leichen-Ragdoll (GLB-Skelett-Drive).
var _death_ragdoll: Ragdoll = null
var _pre_death_cam_mode: CamMode = CamMode.FIRST_PERSON
## Phase 59: Abtrennbare Glieder (wie NPCs, LIMBS aus npc_dummy).
const SEVER_LIMBS := ["head", "arm_l", "forearm_l", "arm_r", "forearm_r", "thigh_l", "shin_l", "thigh_r", "shin_r"]
var _respawn_timer: float = 0.0
var _spawn_pos: Vector3 = Vector3.ZERO


func _ready() -> void:
	gravity = ProjectSettings.get_setting("physics/3d/default_gravity")
	floor_max_angle = deg_to_rad(50.0)
	floor_snap_length = 0.3
	_capsule = _collision.shape as CapsuleShape3D
	_capsule.height = STAND_HEIGHT
	_capsule.radius = BODY_RADIUS
	_pivot.position.y = EYE_STAND
	_spring.spring_length = 0.0
	_spring.margin = 0.15
	_camera.fov = FOV_NORMAL
	_camera.near = 0.06
	_camera.far = 220.0
	_apply_cam_mode()
	# Grabber verdrahten, NACHDEM die @onready-Kamera steht (Kind-_ready lief schon).
	_grabber.setup(self, _camera)
	# Physik-Layer: Spieler auf Layer 2, kollidiert mit Welt(1)+Props(4)+NPC(8)+Fahrzeuge(16).
	collision_layer = 2
	collision_mask = 1 | 4 | 8 | 16
	add_to_group("player")   # Gore-LOD + NPC-Aim finden den Spieler darüber.
	_spawn_pos = global_position
	# Phase 3: Waffensystem (FP/TP identisch, Hitscan, Manipulator).
	_weapon_system = WeaponSystem.new()
	add_child(_weapon_system)
	_weapon_system.setup(self, _camera, _viewmodel, _body_mesh, _grabber)
	var player_mesh := _body_mesh as PlayerBodyMesh
	if player_mesh != null and not player_mesh.action_event.is_connected(_on_body_action_event):
		player_mesh.action_event.connect(_on_body_action_event)
	# Phase 14: Kampf-Feel — Deckung, Ziel-Assist, Granaten.
	_cover = CoverSystem.new()
	add_child(_cover)
	_cover.setup(self)
	_aim_assist = AimAssist.new()
	add_child(_aim_assist)
	_aim_assist.setup(self, _camera)
	_aim_assist.strength = Game.aim_assist_strength
	_grenades = GrenadeSystem.new()
	add_child(_grenades)
	_grenades.setup(self, _camera)
	# Phase 15: Fallschirm + Fallschaden. Der Schirm owns die Luft-Phase.
	_parachute = Parachute.new()
	add_child(_parachute)
	_parachute.setup(self)
	# Phase 68: Körperzustand (Ausdauer, Verletzungen, Blutung).
	_body = BodySystem.new()
	_body.name = "BodySystem"
	add_child(_body)
	# Phase 70: Klamotten (Slots, Look-Signatur, Kälteschutz, Menü).
	_clothing = ClothingSystem.new()
	_clothing.name = "ClothingSystem"
	add_child(_clothing)
	# Phase 71: Kiez-Ruf (3 Fraktionen) + Kontroll-Vektor je Bezirk.
	_faction = FactionSystem.new()
	_faction.name = "FactionSystem"
	add_child(_faction)
	# Phase 79: Pinkeln (Postal 2) — [K] halten.
	_pee = PeeSystem.new()
	_pee.name = "PeeSystem"
	add_child(_pee)
	_pee.setup(self, _camera)
	# Phase 81: Dach-Surfen. Die eingebaute Plattform-Mitnahme darf Tram und
	# S-Bahn (Ebene 16) NICHT zusätzlich tragen — das macht SurfSystem exakt.
	_surf = SurfSystem.new()
	_surf.name = "SurfSystem"
	add_child(_surf)
	_surf.setup(self)
	platform_floor_layers = 1 | 4 | 8
	# Phase 84: Lasso (Figuren) und Abschleppseil (Fahrzeuge) — [I].
	_lasso = LassoSystem.new()
	_lasso.name = "LassoSystem"
	add_child(_lasso)
	_lasso.setup(self, _camera)


func _unhandled_input(event: InputEvent) -> void:
	if _interaction_locked or Game.input_blocked():
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		# Kamera-Look aus, solange ein Objekt per RMB gedreht wird (HL2-Prinzip).
		if _grabber.is_rotating():
			return
		var motion := event as InputEventMouseMotion
		rotate_y(-motion.relative.x * Game.mouse_sensitivity)
		var dy := motion.relative.y * Game.mouse_sensitivity
		if Game.invert_y:
			dy = -dy
		_pitch = clampf(_pitch - dy, -1.45, 1.45)
		_pivot.rotation.x = _pitch
		# Sway: Viewmodel hinkt der Maus nach (prozedural, kein Asset).
		_sway_offset.x = clampf(_sway_offset.x - motion.relative.x * 0.0004, -0.03, 0.03)
		_sway_offset.y = clampf(_sway_offset.y + motion.relative.y * 0.0004, -0.03, 0.03)
	elif Gamepad.joypad_action_just_pressed(event, &"camera_toggle"):
		cam_mode = next_camera_mode(int(cam_mode))
		_apply_cam_mode()
	elif Gamepad.joypad_action_just_pressed(event, &"insult"):
		_try_insult()
	elif Gamepad.joypad_action_just_pressed(event, &"kick"):
		# Kontext-Regel: F ist am Boden der Tritt, in der Luft der
		# Fallschirm (GTA5-Belegung). Kein Doppelbelegen einer Taste.
		if _parachute != null and _parachute.is_airborne():
			if _parachute.is_canopy():
				_parachute.cut("manuell")
			else:
				_parachute.try_deploy()
		else:
			_try_kick()
	elif Gamepad.joypad_action_just_pressed(event, &"jump"):
		if not _in_water:
			_jump_buffer = JUMP_BUFFER
			_coop_jump_intent_pending = CoopSession.is_connected_to_host()
	elif Gamepad.joypad_action_just_pressed(event, &"crouch"):
		if not _in_water:
			_toggle_crouch()


## Phase 96: gezielte Geste auf das anvisierte NPC-Ziel. Die InputMap-Aktion
## "insult" ist absichtlich separat, damit Tastatur-/Pad-Belegung remappbar ist.
func _try_insult() -> bool:
	if _player_dead or _in_water or _parachute.is_airborne():
		return false
	var now := Time.get_ticks_msec()
	if now - _last_insult_time_msec < 1200:
		return false
	_last_insult_time_msec = now
	var authored_line := TauntDialogue.player_line(now)
	var voice := get_node_or_null("/root/VoiceManager")
	var voiced := false
	if voice != null:
		voiced = int(voice.call("say_npc", self, "kiez_passant", "taunt",
			"genervt", now, authored_line)) >= 0
	if Game.gesture_subtitles_enabled and not voiced:
		Game.show_hint(authored_line, 1.8)
	var body_mesh := _body_mesh as PlayerBodyMesh
	if body_mesh != null:
		body_mesh.play_gesture_animation()
	var from := _camera.global_position
	var to := from + (-_camera.global_transform.basis.z) * NpcAI.INSULT_MAX_RANGE
	# World/Props/Vehicles block insults; NPCs are the only valid reaction targets.
	var query := PhysicsRayQueryParameters3D.create(from, to, 1 | 4 | 8 | 16, [get_rid()])
	query.collide_with_areas = true
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return true
	var target := hit.get("collider") as NpcAI
	if target != null and is_instance_valid(target):
		target.on_insult(self)
	return true


static func submit_coop_movement_intent(
	session: CoopSessionService,
	world_direction: Vector3,
	jump_pressed := false,
	movement_mode: int = CoopSessionService.MovementMode.WALK
) -> int:
	if (
		session == null
		or not session.is_connected_to_host()
		or not is_finite(world_direction.x)
		or not is_finite(world_direction.y)
		or not is_finite(world_direction.z)
	):
		return 0
	var planar_direction := Vector2(world_direction.x, world_direction.z)
	if planar_direction.length_squared() > 1.0:
		planar_direction = planar_direction.normalized()
	return session.request_movement_input(planar_direction, jump_pressed, movement_mode)


func _apply_controller_look(delta: float) -> void:
	var look := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	if look.length_squared() < 0.0001:
		return
	var look_speed := CONTROLLER_LOOK_SPEED * Game.controller_sensitivity
	rotate_y(-look.x * look_speed * delta)
	var dy := look.y
	if Game.invert_y:
		dy = -dy
	_pitch = clampf(_pitch - dy * look_speed * delta, -1.45, 1.45)
	_pivot.rotation.x = _pitch


func _physics_process(delta: float) -> void:
	if _interaction_locked:
		velocity = Vector3.ZERO
		move_and_slide()
		return
	if Game.input_blocked():
		return   # Menüs/Overlay/Cutscene/Fahrt: keine Bewegung hinter der UI.
	if _player_dead:
		_respawn_timer -= delta
		if _respawn_timer <= 0.0:
			_respawn()
		return
	_apply_controller_look(delta)
	if _move_state == MoveState.MANTLING:
		_process_mantle(delta)
		return
	if _move_state == MoveState.HOOD_SLIDE:
		_process_hood_slide(delta)
		return
	# Phase 13: Wasser hat Vorrang vor der normalen Bewegung.
	if _update_water_state():
		# Phase 15: Ein Sturz ins Wasser muss die Luft-Phase beenden,
		# sonst bleibt der Schirm offen und die Kamera auf Weitblick.
		if _parachute != null and _parachute.is_airborne():
			_parachute.force_water_landing()
		elif _air_peak_sink > 0.0:
			resolve_landing(_air_peak_sink, 0.0, false)
		_air_peak_sink = 0.0
		_process_swim(delta)
		return

	# Phase 15: Freifall/Sinkflug haben Vorrang vor normaler Bewegung.
	if _parachute != null and _parachute.is_airborne():
		if is_in_water():
			_parachute.force_water_landing()
		else:
			_parachute.process_air(delta)
			return
	elif not is_on_floor():
		# Ohne Schirm zählt die höchste Sinkrate des Sturzes.
		_air_peak_sink = maxf(_air_peak_sink, -velocity.y)
		_parachute.check_auto_freefall(-velocity.y)
		if _parachute.is_airborne():
			return

	# Phase 14: Ziel-Zustand und Deckung.
	var aiming := Input.is_action_pressed("aim") and not Game.input_blocked()
	if _aim_assist != null:
		_aim_assist.set_aiming(aiming)
	if _cover != null:
		if _cover.is_in_cover():
			_cover.set_peeking(aiming)
			if Input.is_action_just_pressed("jump"):
				_cover.leave("überstiegen")
				_jump_buffer = 0.14   # normales Mantling übernimmt
			else:
				_process_cover(delta, aiming)
				return
		elif is_in_water():
			_cover.leave("Wasser")

	_kick_cooldown = maxf(0.0, _kick_cooldown - delta)
	_jump_buffer = maxf(0.0, _jump_buffer - delta)

	# --- Input-Richtung (kamera-relativ, nur Yaw) ---
	_hit_stun = maxf(0.0, _hit_stun - delta)
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if _hit_stun > 0.0:
		input_dir = Vector2.ZERO   # Phase 37: taumeln, keine Kontrolle
	var wish_dir := (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y))
	wish_dir.y = 0.0
	wish_dir = wish_dir.normalized()

	_sprinting = Input.is_action_pressed("sprint") and input_dir.y < -0.1 and not _crouching
	# Phase 68: erschöpft (Ausdauer 0) → kein Sprint.
	if _body != null and not _body.can_sprint():
		_sprinting = false
	var speed := WALK_SPEED
	if _sprinting:
		speed = SPRINT_SPEED
	elif _crouching:
		speed = CROUCH_SPEED
	if _body != null:
		# Phase 68: Verletzungen/Erschöpfung/Klamotten bremsen (min. 70 %).
		speed *= _body.speed_factor()
		if _sprinting:
			_body.spend(BodyLib.COST_SPRINT * _body.sprint_cost_factor() * delta)

	# --- Horizontale Beschleunigung / Reibung ---
	var hv := Vector3(velocity.x, 0.0, velocity.z)
	if is_on_floor():
		if wish_dir.length_squared() > 0.001:
			hv = hv.move_toward(wish_dir * speed, ACCEL_GROUND * delta)
		else:
			hv = hv.move_toward(Vector3.ZERO, FRICTION * delta)
	else:
		if wish_dir.length_squared() > 0.001:
			hv = hv.move_toward(wish_dir * speed, ACCEL_AIR * delta)
	velocity.x = hv.x
	velocity.z = hv.z

	# --- Schwerkraft + Coyote-Time ---
	if is_on_floor():
		_coyote = COYOTE_TIME
		velocity.y = maxf(velocity.y, 0.0)
	else:
		_coyote = maxf(0.0, _coyote - delta)
		velocity.y -= gravity * delta

	# --- Sprung (mit Buffer + Coyote) oder Mantling-Versuch ---
	if _jump_buffer > 0.0:
		if _coyote > 0.0 and _sprinting and _try_start_hood_slide():
			_jump_buffer = 0.0
		elif _coyote > 0.0:
			velocity.y = JUMP_VELOCITY
			_jump_buffer = 0.0
			_coyote = 0.0
			if _body != null:
				_body.spend(BodyLib.COST_JUMP)   # Phase 68
		elif _try_mantle():
			_jump_buffer = 0.0

	move_and_slide()
	# Only bounded horizontal intent plus movement mode and one-shot jump edge are sent online.
	if CoopSession.is_connected_to_host():
		var coop_movement_mode := CoopSessionService.MovementMode.WALK
		if _crouching:
			coop_movement_mode = CoopSessionService.MovementMode.CROUCH
		elif _sprinting:
			coop_movement_mode = CoopSessionService.MovementMode.SPRINT
		if (
			submit_coop_movement_intent(
				CoopSession, wish_dir, _coop_jump_intent_pending, coop_movement_mode
			)
			> 0
		):
			_coop_jump_intent_pending = false
	else:
		_coop_jump_intent_pending = false

	# --- Phase 38: Fußschritte (HL2: $surfaceprop → Material-Sound) ---
	# Oberflächen-Tag vom Boden-Collider (WorldStreamer-Meta) bzw.
	# PhysikMaterial-Umkehrmap; Cadenz distanzbasiert (kein Timer).
	if is_on_floor():
		var _h_speed := Vector2(velocity.x, velocity.z).length()
		if _h_speed > 1.0:
			_step_acc += _h_speed * delta
			var _stride := 2.1 if _h_speed <= WALK_SPEED * 1.3 else 3.0
			if _step_acc >= _stride:
				_step_acc = 0.0
				_play_footstep()
		else:
			_step_acc = 0.0

	# --- Lande-Dip (prozeduraler Feder-Dämpfer) ---
	if is_on_floor() and not _was_on_floor:
		_land_vel = -clampf(absf(velocity.y) * 0.02, 0.02, 0.12)
		# Phase 15: Fallschaden. Vorher gab es keinen — ein Sturz vom
		# Dach war folgenlos und ein Fallschirm damit reine Dekoration.
		resolve_landing(_air_peak_sink, 0.0, false)
		# Phase 38: Aufkommen-Sound (Lautstärke ∝ Sinkrate).
		if _air_peak_sink > 0.5:
			Sound.play_land(global_position, _air_peak_sink / 9.0)
		_air_peak_sink = 0.0
	if is_on_floor():
		_air_peak_sink = 0.0
	_was_on_floor = is_on_floor()


func _process(delta: float) -> void:
	if Game.workbench_active or Game.mission_menu_active or Game.travel_menu_active or Game.weapon_wheel_active or Game.transit_riding:
		return
	# --- Feder-Dämpfer für Lande-Dip (billige Physik-Animation) ---
	_land_vel += (-_land_dip * 90.0 - _land_vel * 12.0) * delta
	_land_dip += _land_vel * delta

	# --- Headbob: nur in Ego + am Boden + in Bewegung ---
	var h_speed := Vector2(velocity.x, velocity.z).length()
	var moving := h_speed > 0.5 and is_on_floor()
	_bob_weight = lerpf(_bob_weight, 1.0 if moving else 0.0, delta * 8.0)
	if moving:
		_bob_phase += delta * h_speed * 1.6
	# Phase 68: Humpeln — stärkere, asymmetrische Schrittwippe bei Beinverletzung.
	var limp := _body.limp_amount() if _body != null else 0.0
	var bob_y := sin(_bob_phase * 2.0) * 0.028 * _bob_weight * (1.0 + limp * 0.9)
	var bob_x := cos(_bob_phase) * 0.016 * _bob_weight * (1.0 + limp * 1.5)

	# --- Sway abklingen lassen ---
	_sway_offset = _sway_offset.lerp(Vector2.ZERO, delta * 8.0)

	# --- Kamera-Position (Ego: Pivot-Augenhöhe + Bob; 3rd: SpringArm) ---
	var eye_target := EYE_CROUCH if _crouching else EYE_STAND
	var cam_index := clampi(int(cam_mode), 0, CAM_MODE_COUNT - 1)
	var shoulder_offset := float(THIRD_PERSON_SHOULDER[cam_index])
	var camera_height := float(THIRD_PERSON_HEIGHT[cam_index])
	_pivot.position.y = lerpf(_pivot.position.y, eye_target + bob_y + _land_dip + camera_height, delta * 12.0)
	_pivot.position.x = lerpf(_pivot.position.x, bob_x + shoulder_offset, delta * 12.0)

	# --- Kamera-Shake (Explosionen/Tritte), trauma^2 aus Game ---
	_shake_time += delta
	var shake := Game.get_shake_offset(_shake_time)
	_pivot.position.x += shake.x
	_pivot.position.y += shake.y
	_pivot.rotation.z = shake.z * 0.5
	# Phase 68: Verletzungs-/Erschöpfungs-Sway (Arm/Kopf) — billiger Sinus.
	if _body != null:
		var sway_amt := _body.aim_sway()
		if sway_amt > 0.0:
			_pivot.position.x += sin(_shake_time * 1.7) * sway_amt * 0.012
			_pivot.rotation.z += sin(_shake_time * 1.1) * sway_amt * 0.02

	# --- Kamera-Distanz weich umschalten ---
	var dist_target := camera_distance_for_mode(cam_index)
	_cam_dist = lerpf(_cam_dist, dist_target, delta * CAM_SWITCH_SPEED)
	_spring.spring_length = _cam_dist

	# --- FOV: Sprint-Boost + sanfte Rückkehr ---
	_fov_target = (FOV_SPRINT if _sprinting else FOV_NORMAL) + Game.fx_fov + Game.gfx_fov_offset()   # Phase 69: Rausch, Phase 78: Sichtfeld
	_camera.fov = lerpf(_camera.fov, _fov_target, delta * 6.0)

	# --- Tritt-Animation (Viewmodel-Bein) ---
	if _kick_anim > 0.0:
		_kick_anim = maxf(0.0, _kick_anim - delta * 3.0)

	# --- Viewmodel prozedural animieren (nur Ego; Third Person: unsichtbar -> 0 Kosten) ---
	if cam_mode == CamMode.FIRST_PERSON:
		_viewmodel.update_pose(delta, _bob_phase, _bob_weight, _sway_offset, _kick_anim, h_speed)


## Wechselt Sichtbarkeit: Ego = Kopf aus (wirft weiter Schatten!), Viewmodel an.
func _apply_cam_mode() -> void:
	var first := cam_mode == CamMode.FIRST_PERSON
	# A viewmodel does not tick in third person; cancel now instead of freezing
	# an action halfway and resuming it when the player returns to first person.
	if _body_mesh != null:
		_body_mesh.cancel_action_animation()
	elif _viewmodel != null:
		_viewmodel.cancel_action()
	_body_mesh.set_first_person(first)
	_viewmodel.visible = first
	if _weapon_system != null:
		_weapon_system.set_first_person(first)


# ------------------------------------------------------------
# Phase 13: Schwimmen / Tauchen
# ------------------------------------------------------------

## Prüft, ob geschwommen werden muss. Automatischer Übergang wie GTA5:
## sobald das Wasser zu tief zum Stehen ist, wird geschwommen.
func _update_water_state() -> bool:
	var xz := Vector2(global_position.x, global_position.z)
	var was := _in_water
	_in_water = false
	_head_under = false
	# Phase 81: unter dem Flussbett (S-Bahn-Tunnel) ist kein Wasser.
	if not WaterLib.is_water(xz) or global_position.y < WaterLib.bed_y(xz) - 1.0:
		if was:
			_leave_water()
		return false
	var surface := WaterLib.surface_y(xz, WaterLib.t)
	var depth := surface - global_position.y
	_head_under = (global_position.y + EYE_STAND) < surface
	if depth < SWIM_DEPTH and is_on_floor():
		# Flaches Wasser: man läuft durch (wie GTA5 im Seichten).
		if was:
			_leave_water()
		return false
	_in_water = true
	if not was:
		_enter_water()
	return true


func _enter_water() -> void:
	Sound.play_splash(global_position)   # Phase 61: Wasser-Eintrittsgeräusch
	_move_state = MoveState.SWIMMING
	_diving = false
	_breath = get_breath_max()
	_swim_stamina = SWIM_STAMINA
	# Steh-Kapsel wiederherstellen, falls geduckt ins Wasser gefallen.
	_crouching = false
	_capsule.height = STAND_HEIGHT
	_collision.position.y = STAND_HEIGHT * 0.5
	# Eintrittsgeschwindigkeit kappen (hydro-Warnung: sonst schießt
	# der Auftrieb den Körper wie eine Rakete wieder heraus).
	velocity.y = clampf(velocity.y, -6.0, 4.0)
	Game.show_hint("Schwimmen: Shift schneller | C tauchen | Space ans Ufer", 3.0)


func _leave_water() -> void:
	_move_state = MoveState.NORMAL
	_diving = false
	_in_water = false
	_head_under = false
	_breath = get_breath_max()


func _process_swim(delta: float) -> void:
	var xz := Vector2(global_position.x, global_position.z)
	var surface := WaterLib.surface_y(xz, WaterLib.t)
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var wish := (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y))
	wish.y = 0.0
	wish = wish.normalized()

	# Ausdauer: Sprint verbraucht, sonst regeneriert sie.
	var want_sprint := Input.is_action_pressed("sprint") and wish.length_squared() > 0.01
	_sprinting = want_sprint and _swim_stamina > 0.0
	if _sprinting:
		_swim_stamina = maxf(0.0, _swim_stamina - delta)
	else:
		_swim_stamina = minf(SWIM_STAMINA, _swim_stamina + delta * STAMINA_REGEN)
	var speed := SWIM_SPRINT if _sprinting else SWIM_SPEED

	# Tauchen umschalten (C). Nur möglich, wenn Wasser über dem Kopf ist.
	if Input.is_action_just_pressed("crouch"):
		if _diving:
			_diving = false
		elif WaterLib.depth_at(xz) > STAND_HEIGHT + 0.6:
			# BUGFIX: vorher wurde die aktuelle Eintauchtiefe geprüft —
			# an der Oberfläche ist der Kopf aber immer frei, deshalb
			# war Tauchen unerreichbar. Entscheidend ist die Wassertiefe.
			_diving = true
			velocity.y = -2.5
			Game.show_hint("Unter Wasser: W tiefer | S auftauchen | C zurück", 2.5)

	var hv := Vector3(velocity.x, 0.0, velocity.z)
	hv = hv.move_toward(wish * speed, SWIM_ACCEL * delta)
	# Strömung treibt mit (Spree fließt nach Westen).
	hv += WaterLib.current_at(xz) * delta * 2.0
	velocity.x = hv.x
	velocity.z = hv.z

	if _diving:
		# GTA5: unter Wasser ist die Steuerung invertiert — vorwärts
		# taucht tiefer, zurück steigt auf.
		var vert := -input_dir.y * DIVE_SPEED
		if absf(input_dir.y) < 0.1:
			# Ohne Eingabe: Kopf knapp unter der Oberfläche halten,
			# sonst treibt man sofort wieder auf und taucht nie.
			var hold := surface - (EYE_STAND + 0.45)
			vert = clampf((hold - global_position.y) * 2.0, -DIVE_SPEED, DIVE_SPEED)
		velocity.y = lerpf(velocity.y, vert, delta * 4.0)
		# Grund nicht durchtauchen.
		var bed := WaterLib.bed_y(xz)
		if global_position.y < bed + 0.4 and velocity.y < 0.0:
			velocity.y = 0.0
		# Nur auftauchen, wenn man sich auch nach oben bewegt — sonst
		# bricht der Tauchgang schon beim Abtauchen wieder ab.
		if not _head_under and velocity.y > 0.2:
			_diving = false
	else:
		# An der Oberfläche halten: Feder auf Zielhöhe, Wellen inklusive.
		var target := surface - FLOAT_DEPTH
		velocity.y = lerpf(velocity.y, (target - global_position.y) * 3.5, delta * 6.0)

	# Luft: unter Wasser verbrauchen, oben sofort auffüllen.
	if _head_under:
		_breath = maxf(0.0, _breath - delta)
		lung_capacity = clampf(lung_capacity + LUNG_GAIN_PER_SEC * delta, 0.0, 1.0)
		if _breath <= 0.0:
			apply_damage(DROWN_DPS * delta, global_position, Vector3.ZERO, "drown", false)
	else:
		_breath = minf(get_breath_max(), _breath + delta * 6.0)

	# Ausstieg: Space am Ufer (GTA5: an Kante/Steg herausklettern).
	if Input.is_action_just_pressed("jump"):
		if exit_water():
			return

	move_and_slide()
	# Sicherheitsnetz: wenn wir doch auf Grund stehen und es flach ist,
	# zurück in den Normalmodus.
	if is_on_floor() and surface - global_position.y < SWIM_DEPTH:
		_leave_water()


## Ans Ufer klettern. Öffentlich, damit Tests und Cutscenes denselben
## Weg nehmen wie die Space-Taste (kein zweiter Ausstiegs-Code).
## In Deckung: nur entlanggleiten, ducken bei niedriger Deckung.
## Kein freies Weglaufen — genau das macht ein Deckungssystem aus.
func _process_cover(delta: float, aiming: bool) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = maxf(velocity.y, 0.0)
	velocity.x = 0.0
	velocity.z = 0.0
	move_and_slide()
	_cover.slide(delta)
	# _toggle_crouch prüft selbst die Deckenfreiheit (bestehende Logik).
	if (_cover.is_low_cover() and not aiming) != _crouching:
		_toggle_crouch()


## Phase 38: Einen Fußschritt spielen — Oberfläche aus dem
## Boden-Collider (WorldStreamer-Meta / PhysikMatLib-Umkehrmap).
func _play_footstep() -> void:
	var surf := "hard"
	var col := Sound.floor_collider(self)
	if col != null:
		surf = Sound.surface_for(col)
	Sound.play_footstep(global_position, surf)


## Eine Landung auswerten — egal ob mit Schirm oder ohne.
func resolve_landing(sink: float, open_frac: float, flare: bool) -> void:
	if sink <= 0.0:
		return
	# Phase 36: Körper-Dip für jede harte Landung (auch ohne Schaden).
	var bm := get_node_or_null("BodyMesh")
	if bm != null and bm.has_method("get_rig") and sink > 4.0:
		var rig: HumanoidRig = bm.call("get_rig")
		if rig != null:
			rig.land_dip(clampf(sink * 0.12, 0.3, 1.5))
	var in_water := WaterLib.is_water(Vector2(global_position.x, global_position.z))
	var dmg := ParachuteLib.landing_damage(sink, open_frac, flare, in_water)
	if dmg <= 0.0:
		return
	apply_damage(dmg, global_position, Vector3.DOWN, "fall", false)
	Game.add_shake(clampf(dmg / 60.0, 0.1, 0.9))
	Game.show_hint("Aufschlag — %.0f HP" % dmg, 2.0)


func get_parachute() -> Parachute:
	return _parachute


## Nach einer Wasserlandung sofort in den Schwimmzustand wechseln.
func force_water_check() -> void:
	_update_water_state()


func is_crouching() -> bool:
	return _crouching


func is_in_cover() -> bool:
	return _cover != null and _cover.is_in_cover()


func get_cover() -> CoverSystem:
	return _cover


func get_aim_assist() -> AimAssist:
	return _aim_assist


func get_grenades() -> GrenadeSystem:
	return _grenades


func is_aiming() -> bool:
	return Input.is_action_pressed("aim") and not Game.input_blocked()


func exit_water() -> bool:
	var xz := Vector2(global_position.x, global_position.z)
	if not WaterLib.is_water(xz):
		_leave_water()
		return true
	var shore := WaterLib.shore_point(xz)
	if Vector2(shore.x, shore.z).distance_to(xz) > 90.0:
		Game.show_hint("Kein Ufer in Reichweite", 1.5)
		return false
	global_position = shore + Vector3.UP * 0.2
	velocity = Vector3.ZERO
	_leave_water()
	Game.show_hint("An Land", 1.2)
	return true


## Luftvorrat in Sekunden: Basis + 5 s je 20 % Lungenkapazität.
func get_breath_max() -> float:
	return BREATH_BASE + floorf(lung_capacity / 0.2) * BREATH_PER_STEP


func get_breath_ratio() -> float:
	return clampf(_breath / get_breath_max(), 0.0, 1.0)


func is_in_water() -> bool:
	return _in_water


func is_underwater() -> bool:
	return _in_water and _head_under


func is_diving() -> bool:
	return _diving


func get_swim_stamina_ratio() -> float:
	return clampf(_swim_stamina / SWIM_STAMINA, 0.0, 1.0)


func _toggle_crouch() -> void:
	if _crouching:
		# Aufstehen nur wenn kein Decken-Hindernis (ein Raycast, gecacht).
		var space := get_world_3d().direct_space_state
		var from := global_position + Vector3.UP * CROUCH_HEIGHT
		var to := global_position + Vector3.UP * (STAND_HEIGHT + 0.1)
		var q := PhysicsRayQueryParameters3D.create(from, to, 1, [get_rid()])
		if space.intersect_ray(q).is_empty():
			_crouching = false
			_capsule.height = STAND_HEIGHT
			_collision.position.y = STAND_HEIGHT * 0.5
	else:
		_crouching = true
		_capsule.height = CROUCH_HEIGHT
		_collision.position.y = CROUCH_HEIGHT * 0.5


## Sprint-Sprung vor einer langsamen/stationären Sandbox-Limousine kann in
## eine kurze, kollisionsbewahrende Hauben-Überquerung übergehen.
func _try_start_hood_slide() -> bool:
	if not is_on_floor() or _in_water or _player_dead or _move_state != MoveState.NORMAL:
		return false
	var best: SandboxVehicle = null
	var best_path: Dictionary = {}
	var best_distance := INF
	for node in get_tree().get_nodes_in_group("vehicle"):
		var vehicle := node as SandboxVehicle
		if vehicle == null or not is_instance_valid(vehicle):
			continue
		var path := vehicle.get_hood_slide_path(self)
		if path.is_empty():
			continue
		var d := global_position.distance_to(vehicle.global_position)
		if d < best_distance:
			best = vehicle
			best_path = path
			best_distance = d
	if best == null:
		return false
	_slide_vehicle = best
	_slide_from_local = best_path["from"]
	_slide_control_local = best_path["control"]
	_slide_to_local = best_path["to"]
	_slide_elapsed = 0.0
	_slide_duration = float(best_path.get("duration", 0.82))
	_slide_saved_collision_mask = collision_mask
	# During the bounded traversal, ignore only the supporting vehicle body;
	# world, props and NPC collisions remain active and can safely abort it.
	collision_mask = collision_mask & ~16
	_move_state = MoveState.HOOD_SLIDE
	_jump_buffer = 0.0
	_coyote = 0.0
	velocity = Vector3.ZERO
	if _body != null:
		_body.spend(BodyLib.COST_MANTLE)
	var body_mesh := _body_mesh as PlayerBodyMesh
	if body_mesh != null:
		body_mesh.play_traversal_animation("slide", _slide_duration)
	return true


func _process_hood_slide(delta: float) -> void:
	if _slide_vehicle == null or not is_instance_valid(_slide_vehicle):
		_finish_hood_slide()
		return
	if _slide_vehicle.linear_velocity.length() > 5.0:
		_finish_hood_slide()
		return
	_slide_elapsed += delta
	var t := clampf(_slide_elapsed / maxf(_slide_duration, 0.1), 0.0, 1.0)
	var eased := smoothstep(0.0, 1.0, t)
	var inv := 1.0 - eased
	var local_pos := _slide_from_local * (inv * inv) \
		+ _slide_control_local * (2.0 * inv * eased) \
		+ _slide_to_local * (eased * eased)
	var target := _slide_vehicle.global_transform * local_pos
	var motion := target - global_position
	if motion.length_squared() > 0.000001 and move_and_collide(motion) != null:
		_finish_hood_slide()
		return
	if t >= 1.0:
		_finish_hood_slide()


func _finish_hood_slide() -> void:
	if _move_state != MoveState.HOOD_SLIDE:
		return
	collision_mask = _slide_saved_collision_mask
	var body_mesh := _body_mesh as PlayerBodyMesh
	if body_mesh != null:
		body_mesh.cancel_action_animation()
	_slide_vehicle = null
	_slide_elapsed = 0.0
	_move_state = MoveState.NORMAL
	velocity = Vector3.ZERO


## Mantling: Front-Raycast trifft Wand, Top-Raycast findet Kante.
func _try_mantle() -> bool:
	_mantle_front.force_raycast_update()
	if not _mantle_front.is_colliding():
		return false
	var wall_point := _mantle_front.get_collision_point()
	# Top-Raycast von über dem Kopf nach unten auf die Kante.
	_mantle_top.global_position = wall_point + Vector3.UP * 0.3 - _mantle_front.get_collision_normal() * 0.1
	_mantle_top.force_raycast_update()
	if not _mantle_top.is_colliding():
		return false
	var ledge := _mantle_top.get_collision_point()
	var height := ledge.y - global_position.y
	if height < MANTLE_MIN or height > MANTLE_MAX:
		return false
	# Ziel: auf der Kante stehen, leicht nach vorne versetzt.
	var fwd := -_mantle_front.get_collision_normal()
	fwd.y = 0.0
	fwd = fwd.normalized()
	_mantle_from = global_position
	_mantle_up = Vector3(global_position.x, ledge.y + 0.05, global_position.z)
	_mantle_to = ledge + fwd * 0.45 + Vector3.UP * 0.05
	_mantle_t = 0.0
	_mantle_anchor = null
	_mantle_dur = MANTLE_TIME
	_move_state = MoveState.MANTLING
	velocity = Vector3.ZERO
	if _body != null:
		_body.spend(BodyLib.COST_MANTLE)   # Phase 68
	return true


func _process_mantle(delta: float) -> void:
	# Phase 70: unbewegliche Klamotten (Mantel, Daunenjacke) verlangsamen das Hochziehen.
	var mob := _body.mobility if _body != null else 1.0
	_mantle_t += delta / (_mantle_dur / clampf(mob, 0.9, 1.05))
	var t := clampf(_mantle_t, 0.0, 1.0)
	# Zweiphasige Kurve: erst hoch (0-0.55), dann vor (0.45-1.0), smoothstep.
	var up_t := smoothstep(0.0, 0.6, t)
	var fwd_t := smoothstep(0.4, 1.0, t)
	if _mantle_anchor != null and is_instance_valid(_mantle_anchor):
		# Phase 81: Leiter-Aufstieg im Fahrzeug-Raum — das Ziel wandert mit
		# dem Zug mit, der Weg führt außen hoch und dann aufs Dach.
		var xf := _mantle_anchor.global_transform
		var lf := xf.affine_inverse() * _mantle_from
		var lu := Vector3(lf.x, _mantle_local.y, lf.z)
		global_position = xf * lf.lerp(lu, up_t).lerp(_mantle_local, fwd_t)
	else:
		var pos := _mantle_from.lerp(_mantle_up, up_t)
		pos = pos.lerp(_mantle_to, fwd_t)
		# Bewegung über move_and_collide statt Teleport -> keine Tunneling-Fehler.
		var motion := pos - global_position
		if motion.length_squared() > 0.000001:
			move_and_collide(motion)
	if t >= 1.0:
		_move_state = MoveState.NORMAL
		velocity = Vector3.ZERO
		_mantle_anchor = null
		_mantle_dur = MANTLE_TIME


## Phase 81: Über eine Dachleiter aufs Fahrzeugdach klettern. `local` ist
## der Zielpunkt in Fahrzeug-Koordinaten (wandert mit dem Fahrzeug mit).
func climb_to(anchor: Node3D, local: Vector3) -> bool:
	if _player_dead or anchor == null or not is_instance_valid(anchor):
		return false
	if _move_state == MoveState.MANTLING or is_in_water():
		return false
	_mantle_anchor = anchor
	_mantle_local = local
	_mantle_from = global_position
	_mantle_t = 0.0
	_mantle_dur = 1.0
	_move_state = MoveState.MANTLING
	velocity = Vector3.ZERO
	return true


func is_mantling() -> bool:
	return _move_state == MoveState.MANTLING


func is_hood_sliding() -> bool:
	return _move_state == MoveState.HOOD_SLIDE


## Nahkampf-Tritt: FP sofort, TP am `hit`-Event des Kick-Clips; ein gecachter
## Sphere-Query prüft das Trefferfenster einmalig, nie im Dauer-Polling.
func _try_kick() -> void:
	if _kick_cooldown > 0.0 or _move_state == MoveState.MANTLING or _player_dead \
			or not _pending_kick.is_empty():
		return
	_kick_cooldown = KICK_COOLDOWN
	_kick_anim = 1.0
	if _body != null:
		_body.spend(BodyLib.COST_KICK)
	var melee := _body.intox_melee if _body != null else 1.0
	_kick_combo_index += 1
	var clip := PlayerBodyMesh.kick_clip_for(_kick_combo_index - 1)
	_kick_token += 1
	var token := _kick_token
	var animated := false
	var player_mesh := _body_mesh as PlayerBodyMesh
	if player_mesh != null:
		_pending_kick = {"clip": clip, "melee": melee, "token": token}
		animated = player_mesh.play_kick_animation(_kick_combo_index - 1)
	if animated:
		_fallback_pending_kick(token)
	else:
		_pending_kick.clear()
		_resolve_kick(melee)


func _on_body_action_event(clip_name: String, event_name: String) -> void:
	if _pending_kick.is_empty() or event_name != "hit":
		return
	if str(_pending_kick.get("clip", "")) == clip_name:
		_complete_pending_kick()


func _fallback_pending_kick(token: int) -> void:
	await get_tree().create_timer(KICK_EVENT_TIMEOUT).timeout
	if int(_pending_kick.get("token", -1)) == token:
		_complete_pending_kick()


func _complete_pending_kick() -> void:
	var melee := float(_pending_kick.get("melee", 1.0))
	_pending_kick.clear()
	_resolve_kick(melee)


func _resolve_kick(melee: float) -> void:
	if _player_dead:
		return
	if _kick_query == null:
		_kick_shape = SphereShape3D.new()
		_kick_shape.radius = KICK_RADIUS
		_kick_query = PhysicsShapeQueryParameters3D.new()
		_kick_query.shape = _kick_shape
		_kick_query.collision_mask = 4 | 8 | 16  # Props, NPCs, Fahrzeuge
		_kick_query.collide_with_bodies = true
		_kick_query.exclude = [get_rid()]
	var space := get_world_3d().direct_space_state
	var center := global_position + (-global_transform.basis.z) * KICK_RANGE * 0.6 + Vector3.UP * 0.5
	_kick_query.transform = Transform3D(Basis(), center)
	var hits := space.intersect_shape(_kick_query, 8)
	for hit in hits:
		var collider: Object = hit.get("collider")
		if collider is RigidBody3D:
			var rb := collider as RigidBody3D
			var dir := rb.global_position - global_position
			dir.y = 0.0
			dir = dir.normalized() + Vector3.UP * 0.35
			rb.apply_central_impulse(dir.normalized() * KICK_IMPULSE * rb.mass * melee)
			Game.show_hint("Tritt!", 0.4)
		elif collider is Node and collider.has_method("on_kicked"):
			collider.call("on_kicked", global_position, melee)
			# Phase 10: Getretener NPC = Gang-Ziel.
			if collider is Node3D and (collider as Node).is_in_group("npc"):
				Game.notify_enemy(collider as Node3D)


## Vom Grabber aufgerufen: Spieler soll gehaltenes Objekt nicht wegschubsen.
static func next_camera_mode(mode: int) -> int:
	return posmod(mode + 1, CAM_MODE_COUNT)


static func camera_distance_for_mode(mode: int) -> float:
	return float(THIRD_PERSON_DISTANCES[clampi(mode, 0, CAM_MODE_COUNT - 1)])


func get_camera() -> Camera3D:
	return _camera


func is_first_person() -> bool:
	return cam_mode == CamMode.FIRST_PERSON


func get_viewmodel_kick() -> float:
	return _kick_anim


## Phase 3: Waffensystem-Zugriff (für die Werkbank zum Ausrüsten).
func get_weapon_system() -> WeaponSystem:
	return _weapon_system


## Phase 68: Körperzustand (Ausdauer, Verletzungen, Blutung).
func get_body_system() -> BodySystem:
	return _body


## Phase 70: Klamotten (Kleiderschrank, Look-Signatur, Kälteschutz).
func get_clothing_system() -> ClothingSystem:
	return _clothing


## Phase 71: Kiez-Ruf.
func get_pee_system() -> PeeSystem:
	return _pee


func get_surf_system() -> SurfSystem:
	return _surf


func get_lasso_system() -> LassoSystem:
	return _lasso


func get_faction_system() -> FactionSystem:
	return _faction


## Phase 27: Körper-Rig-Zugriff (Kleiderschrank-Outfit).
func get_body_mesh() -> PlayerBodyMesh:
	return _body_mesh as PlayerBodyMesh


## Phase 69: bei der letzten Verhaftung beschlagnahmte Substanzen (id -> Stück).
var last_confiscated: Dictionary = {}

## Phase 27: Busted-Respawn am Revier (ArrestService): volle HP, Munition
## konfisziert (GTA: ammo + armor weg), Position/Velocity hart gesetzt.
func arrest_respawn(station_pos: Vector3) -> void:
	_player_dead = false
	_respawn_timer = 0.0
	health = 100.0
	if _body != null:
		_body.reset()   # Phase 68: Verletzungen/Ausdauer weg
	# Phase 69: bei Busted greifen die Beschlagnahmeregeln pro Substanz.
	last_confiscated = {}
	var ix := get_tree().get_first_node_in_group("intox_system")
	if ix != null and ix.has_method("confiscate_for_arrest"):
		var taken: Variant = ix.call("confiscate_for_arrest")
		if taken is Dictionary:
			last_confiscated = taken
	global_position = station_pos
	velocity = Vector3.ZERO
	_air_peak_sink = 0.0
	if _parachute != null:
		_parachute.reset_on_respawn()
	var ws := get_weapon_system()
	if ws != null and ws.weapon != null:
		ws.weapon.current_ammo = 0
	Game.armor = 0.0   # Phase 31: Schutzweste bei Busted konfisziert (GTA)


## Phase 59: Dismemberment für den SPIELER (GTA/HL2-Kern) — gleiche Schwellen
## wie NPCs (scharfe/explosive Treffer, amount >= 35.0), gleiche Abtrennung am
## GLB-Rig (extract_part → Gore.spawn_part, Fallback spawn_chunk). Kopf-Abtrennung
## erzwingt den Tod. Respawn stellt alles wieder her (reset_bind_pose in _respawn).
func _try_sever_limb(hit_pos: Vector3, dir: Vector3, amount: float, can_dismember: bool) -> String:
	if not can_dismember or amount < 35.0:
		return ""
	var bm := get_node_or_null("BodyMesh")
	if bm == null or not bm.has_method("get_rig"):
		return ""
	var rig: HumanoidRig = bm.call("get_rig")
	if rig == null:
		return ""
	var best := ""
	var best_d := 0.45
	for limb in SEVER_LIMBS:
		if rig.is_severed(limb):
			continue
		var att: Node3D = rig.bones.get(limb)
		if att == null:
			continue
		var d: float = att.global_position.distance_to(hit_pos)
		if d < best_d:
			best_d = d
			best = limb
	if best == "":
		return ""
	var info: Dictionary = rig.sever(best)
	if info.is_empty():
		return ""
	var mass_hint: float = 6.0 if best == "head" else (10.0 if best in ["thigh_l", "thigh_r"] else (6.0 if best in ["shin_l", "shin_r"] else 4.0))
	var impulse := dir * 5.0 + Vector3.UP * 3.0
	var part_done := false
	var glb := rig as GLBHumanoidRig
	if glb != null:
		var part: Dictionary = glb.extract_part(best)
		if not part.is_empty():
			var pbody := Gore.spawn_part(part, impulse * mass_hint, mass_hint)
			if pbody != null:
				var sz: Vector3 = part.get("aabb_s", Vector3(0.2, 0.2, 0.2))
				Gore.add_cut_cap(pbody, clampf(minf(sz.x, sz.z) * 0.42, 0.02, 0.12))
			part_done = true
	if not part_done:
		Gore.spawn_chunk(best, rig.bones[best].global_transform, impulse * mass_hint)
	Gore.burst_arterial(info["pos"], dir)
	Gore.burst_blood(info["pos"], Vector3.UP)
	Gore.burst_mist(info["pos"], dir)
	rig.add_wound(rig.to_local(info["pos"]), 0.14)
	if best == "head":
		Gore.spawn_bone_shards(info["pos"], 6, dir * 4.0 + Vector3.UP * 2.5)
	else:
		Gore.expose_guts(rig, rig.to_local(info["pos"]), dir, 3)
	Game.add_shake(0.35)
	return best


## Phase 56: Spielertod als echtes Leichen-Event — das GLB-Modell des Spielers
## fällt physikalisch (Ragdoll-Pool, Skelett-Drive wie NPC-Leichen), die Kamera
## zieht auf Third-Person (eigenes Leichenbild sehen, GTA-„Wasted"), Blutpfütze
## an der Todesstelle. Respawn löst Ragdoll + Pose-Overrides.
func _enter_death(dir: Vector3, hit_pos: Vector3) -> void:
	_finish_hood_slide()
	# Death can happen in third person too, where the viewmodel is hidden and
	# would otherwise retain a frozen action until a later camera switch.
	if _body_mesh != null:
		(_body_mesh as PlayerBodyMesh).cancel_action_animation()
	_player_dead = true
	_respawn_timer = 2.0
	_pre_death_cam_mode = cam_mode
	if cam_mode == CamMode.FIRST_PERSON:
		cam_mode = CamMode.THIRD_PERSON_STANDARD
		_apply_cam_mode()
	var bm := get_node_or_null("BodyMesh")
	var rig: HumanoidRig = null
	if bm != null and bm.has_method("get_rig"):
		rig = bm.call("get_rig")
	var death_pos := global_position
	if rig != null:
		var glb := rig as GLBHumanoidRig
		if glb != null:
			glb.pause_anim()
		_death_ragdoll = Gore.acquire_ragdoll()
		if _death_ragdoll != null:
			_death_ragdoll.sync_from_rig(rig)
			_death_ragdoll.activate()
			rig.visible = true
			_death_ragdoll.apply_impulse_at(hit_pos, dir * 6.0 + Vector3.UP * 2.5)
		else:
			# Pool leer: Pose-Animation statt Physik (Niemand bleibt steif stehen).
			rig.start_death_fall(1.0 if dir.z >= 0.0 else -1.0, "back")
	Gore.spawn_blood_pool(Vector3(death_pos.x, 0.03, death_pos.z), randf_range(1.4, 2.0))
	Game.add_shake(0.5)
	Game.show_hint("Ausgeschaltet — Respawn …", 2.0)


## Phase 5: Schaden durch Polizei/NPCs. Bei 0 HP -> kurzer Tod + Respawn.
func apply_damage(amount: float, _hit_pos: Vector3, dir: Vector3, _type: String = "bullet", _can_dismember: bool = false) -> void:
	if _player_dead:
		return
	# Phase 31: Schutzweste schluckt einen Teil des Schadens (GTA Armor).
	if Game.armor > 0.0:
		var absorb := amount * AmmuLib.armor_reduction(Game.armor)
		Game.armor = maxf(0.0, Game.armor - absorb)
		amount -= absorb
	# Phase 70: Klamotten dämpfen nur Nahkampf/Tritt (max. 15 %), nie Kugeln.
	if _clothing != null and (_type == "kick" or _type == "melee" or _type.begins_with("melee:")):
		amount *= 1.0 - _clothing.armor()
	health -= amount
	# Phase 68: Verletzung aus dem Treffer ableiten (Region/Art/Schwere).
	if _body != null:
		_body.on_hit(amount, _type, _hit_pos)
	# Phase 37: Fahrzeug-Impakt katapultiert den Spieler (größerer Kick
	# als eine Kugel) + kurzes Taumel-Fenster ohne Bewegungs-Input.
	if _type == "ram":
		var h := Vector2(dir.x, dir.z)
		if h.length_squared() > 0.0001:
			h = h.normalized()
			var kick := clampf(amount * 0.30, 4.0, 16.0)
			velocity.x = h.x * kick
			velocity.z = h.y * kick
			velocity.y = maxf(velocity.y, 2.2)
			_hit_stun = 1.1
	Game.add_shake(0.25)
	velocity += dir * amount * 0.03
	# Phase 36: sichtbare Hit-Reaktion (nur Third-Person-Mesh).
	# (Reine Vertikal-Treffer wie Sturz/Ertrinken lösen keinen Rückstoß aus.)
	var bm := get_node_or_null("BodyMesh")
	if bm != null and bm.has_method("get_rig") and Vector2(dir.x, dir.z).length_squared() > 0.0001:
		var rig: HumanoidRig = bm.call("get_rig")
		if rig != null:
			rig.flinch(dir, clampf(amount * 0.02 + 0.15, 0.2, 0.9))
	var severed := _try_sever_limb(_hit_pos, dir, amount, _can_dismember)
	if severed == "head":
		health = 0.0
	if health <= 0.0:
		_enter_death(dir, _hit_pos)
		health = 0.0


func _respawn() -> void:
	_player_dead = false
	if _death_ragdoll != null:
		_death_ragdoll.deactivate()
		Gore.release_ragdoll(_death_ragdoll)
		_death_ragdoll = null
	var bm := get_node_or_null("BodyMesh")
	if bm != null and bm.has_method("get_rig"):
		var rig: HumanoidRig = bm.call("get_rig")
		if rig != null:
			rig.reset_bind_pose()   # Pose-Overrides lösen + IDLE spielen
	if cam_mode != _pre_death_cam_mode:
		cam_mode = _pre_death_cam_mode
		_apply_cam_mode()
	health = 100.0
	if _body != null:
		_body.reset()   # Phase 68
	# Phase 69: Tod/Respawn — Rausch und Kater weg, Vorrat bleibt.
	var ix := get_tree().get_first_node_in_group("intox_system")
	if ix != null and ix.has_method("clear_all"):
		ix.call("clear_all")
	Game.armor = 0.0   # Phase 31: Schutzweste bei Wasted weg (GTA)
	# Phase 15: gekauftes Safehouse wird zum Startpunkt (GTA5-Regel).
	var target := _spawn_pos
	var ps := get_tree().get_first_node_in_group("property_system")
	if ps != null and ps.has_method("get_safehouse_position"):
		var sp: Vector3 = ps.call("get_safehouse_position")
		if sp != Vector3.ZERO:
			target = sp
	global_position = target
	velocity = Vector3.ZERO
	_air_peak_sink = 0.0
	if _parachute != null:
		_parachute.reset_on_respawn()
	Game.show_hint("Respawn", 1.0)


func is_dead() -> bool:
	return _player_dead


func set_interaction_locked(locked: bool) -> void:
	_interaction_locked = locked
	if locked:
		velocity = Vector3.ZERO


func is_interaction_locked() -> bool:
	return _interaction_locked
