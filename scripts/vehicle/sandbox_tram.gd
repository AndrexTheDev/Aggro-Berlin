class_name SandboxTram
extends AnimatableBody3D
## ============================================================
## SandboxTram — BVG MetroTram M10 (Phase 23)
## ------------------------------------------------------------
## GTA5-Metro (Grand Theft Wiki/GTABase): feste Schleife, hält an
## Stationen, stoppt bei Hindernis, unzerstörbar. Berlin: M10
## (Turmstr. ↔ Warschauer Str.), Flexity-Optik, BVG-Gelb.
## AnimatableBody3D auf Bogenlänge s (TramLib.pos_at) — kein
## PathFollow3D, kein Rad-Solver. Schiebt Autos weg (sync_to_physics),
## Fußgänger werden über eine Crush-Area geplättet (wie Panzer).
## KI fährt die Linie; Spieler darf kapern und selbst fahren
## (Sandbox-Freiheit — in GTA V nur Mitfahrt).
## ------------------------------------------------------------
## PERFORMANCE: 1 AnimatableBody, ~3 Draw Calls (Karosserie gelb,
## Fenster/Bogies dunkel, Stromabnehmer), 1 Box-Collider + 1 Area.
## ============================================================

enum Mode { AI, PLAYER }

var s: float = 0.0                 # Bogenlänge auf der Schleife
var speed: float = 0.0             # m/s entlang der Schiene
var mode: Mode = Mode.AI
var _state: int = 0                # 0 = Fahrt, 1 = Halt (Dwell)
var _dwell: float = 0.0
var _driver: PlayerController = null
var _entry_transition := false
var _entry_elapsed := 0.0
var _exit_transition_player: PlayerController = null
var _exit_transition_remaining := 0.0
const ENTRY_TRANSITION_DURATION := 0.52
var _camera: Camera3D = null
var _camera_rig: Node3D = null
var _camera_look: VehicleCameraLook = null
var _chase_camera_rotation := Vector3.ZERO
var _cockpit_root: Node3D = null
var _camera_view: int = 0 # 0 = chase, 1 = cab
var _exterior_visuals: Array[MeshInstance3D] = []
const CHASE_RIG_POSITION := Vector3(0, 1.0, 2.0)
const CHASE_CAMERA_POSITION := Vector3(0, 4.0, -18.0)
const CAB_EYE_POSITION := Vector3(0.0, 2.05, 8.15)
var _ai_ray: PhysicsRayQueryParameters3D = null
var _last_station: String = ""
# Phase 87 (Audio): Motor, Hupe, Türen.
var _audio: VehicleAudio = null
var _audio_timer: float = 0.0
var _audio_near: bool = false


func _init() -> void:
	collision_layer = 16
	collision_mask = 1 | 4 | 16     # ohne 8 (NPCs) — Crush-Area statt Klemmen
	# false: Transform wird sofort gesetzt (auch außerhalb Physik-Tick),
	# schiebt RigidBodies trotzdem über die Bewegungs-Delta-Geschwindigkeit.
	sync_to_physics = false


func _ready() -> void:
	add_to_group("tram")
	add_to_group("interactable_tram")
	add_to_group("surfable")   # Phase 81: Dach-Surfen
	_build_model()
	_ai_ray = PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.ZERO, 1 | 4 | 16)
	_ai_ray.exclude = [get_rid()]
	_apply_transform()
	_audio = VehicleAudio.new(self, "engine_tram")   # Phase 87 (Audio)
	_audio.max_distance = 110.0


func _build_model() -> void:
	# Karosserie: 3 echte Kenney-Wagenträger ("train-electric-city-a", CC0),
	# normalisiert auf je 5.7 m -> 17.1 m Gelenkwagen. Fallback: BVG-Boxen.
	var car: Dictionary = SkinLib.get_vehicle_skin("tram_car") if has_node("/root/SkinLib") else {}
	if not car.is_empty():
		for i in 3:
			var z := (float(i) - 1.0) * 6.0
			var mi := MeshInstance3D.new()
			mi.mesh = car["mesh"]
			mi.position = Vector3(0, 0, z)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
			_exterior_visuals.append(mi)
	else:
		var body_st := SurfaceTool.new()
		body_st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 3:
			var z := (float(i) - 1.0) * 6.0
			WorldStreamer._append_box(body_st, Transform3D(Basis(), Vector3(0, 1.5, z)), Vector3(2.4, 2.6, 5.7))
		var body := MeshInstance3D.new()
		body.mesh = body_st.commit()
		body.material_override = MatLib.get_mat("poi_yellow")
		body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(body)
		_exterior_visuals.append(body)
		var dark_st := SurfaceTool.new()
		dark_st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 3:
			var z := (float(i) - 1.0) * 6.0
			WorldStreamer._append_box(dark_st, Transform3D(Basis(), Vector3(-1.21, 1.9, z)), Vector3(0.04, 0.9, 5.0))
			WorldStreamer._append_box(dark_st, Transform3D(Basis(), Vector3(1.21, 1.9, z)), Vector3(0.04, 0.9, 5.0))
			WorldStreamer._append_box(dark_st, Transform3D(Basis(), Vector3(0, 0.35, z)), Vector3(2.0, 0.5, 2.2))
		var dark := MeshInstance3D.new()
		dark.mesh = dark_st.commit()
		dark.material_override = MatLib.get_mat("poi_dark")
		dark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(dark)
		_exterior_visuals.append(dark)
	# Stromabnehmer (Kenney-GLB bringt keinen mit): 1 schlankes GLB-Rad-Motiv
	# wäre falsch — Stromabnehmer bleibt Symbol-Geometrie (kein Fahrzeugteil).
	var pa_st := SurfaceTool.new()
	pa_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	WorldStreamer._append_box(pa_st, Transform3D(Basis(), Vector3(0, 3.0, 0)), Vector3(0.1, 0.5, 0.1))
	WorldStreamer._append_box(pa_st, Transform3D(Basis(), Vector3(0, 3.3, 0)), Vector3(1.4, 0.06, 0.1))
	var pa := MeshInstance3D.new()
	pa.mesh = pa_st.commit()
	pa.material_override = MatLib.get_mat("gunmetal")
	pa.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pa)
	_exterior_visuals.append(pa)
	# Kollision: EINE Box direkt am Body.
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(2.4, 3.0, 18.0)
	col.shape = bs
	col.position = Vector3(0, 1.5, 0)
	add_child(col)
	# Crush-Area für Fußgänger (Mask 8) — Tram plättet, prallt nicht ab.
	var zone := Area3D.new()
	zone.collision_layer = 0
	zone.collision_mask = 8
	zone.monitorable = false
	var zs := BoxShape3D.new()
	zs.size = Vector3(2.6, 2.0, 18.4)
	var zc := CollisionShape3D.new()
	zc.shape = zs
	zc.position = Vector3(0, 1.0, 0)
	zone.add_child(zc)
	add_child(zone)
	zone.body_entered.connect(_on_crush_body)
	# Phase 81: Dachleitern an beiden Stirnseiten (E klettert aufs Dach).
	for end in [-1.0, 1.0]:
		var ladder := SurfLadder.new()
		ladder.vehicle = self
		ladder.size = Vector3(1.2, 3.0, 0.4)
		ladder.position = Vector3(0.0, 1.5, float(end) * 9.4)
		ladder.roof_local = Vector3(0.0, 3.06, float(end) * 7.8)
		add_child(ladder)
	# Yaw-Mount am bisherigen Look-Ziel; Startansicht bleibt unverändert.
	_camera_rig = Node3D.new()
	_camera_rig.position = CHASE_RIG_POSITION
	add_child(_camera_rig)
	_camera = Camera3D.new()
	_camera.position = CHASE_CAMERA_POSITION
	_camera.fov = 72.0
	_camera.far = 700.0
	_camera_rig.add_child(_camera)
	_camera.look_at(_camera_rig.global_position, Vector3.UP)
	_chase_camera_rotation = _camera.rotation
	_camera_look = VehicleCameraLook.new()
	_camera_look.setup(_camera_rig, _camera)
	_build_driver_cab()
	_apply_camera_view()


## Tram-cab geometry for the bidirectional M10; no new external assets.
func _build_driver_cab() -> void:
	_cockpit_root = Node3D.new()
	_cockpit_root.name = "DriverCab"
	_cockpit_root.position = Vector3(0, 0, 8.15)
	_cockpit_root.rotation.y = PI
	_cockpit_root.visible = false
	add_child(_cockpit_root)
	var dark := MatLib.get_mat("gunmetal")
	var signal_color := MatLib.get_mat("poi_yellow")
	_add_cab_box("DriverDashboard", Vector3(1.8, 0.32, 0.28), Vector3(0, -0.72, -0.52), dark)
	_add_cab_box("RouteDisplay", Vector3(0.42, 0.16, 0.025), Vector3(0, -0.51, -0.67), signal_color)
	_add_cab_box("ControlColumn", Vector3(0.075, 0.44, 0.075), Vector3(0, -0.49, -0.38), dark)
	_add_cab_box("ControlBar", Vector3(0.5, 0.07, 0.08), Vector3(0, -0.28, -0.38), dark)
	_add_cab_box("BrakeHandle", Vector3(0.08, 0.34, 0.08), Vector3(-0.62, -0.5, -0.3), dark)
	_add_cab_box("CabWindowHeader", Vector3(1.7, 0.1, 0.1), Vector3(0, 0.82, -1.45), dark)
	for side in [-1.0, 1.0]:
		_add_cab_box("CabWindowPillar%s" % ("L" if side < 0.0 else "R"),
			Vector3(0.09, 1.5, 0.1), Vector3(side * 0.82, 0.12, -1.45), dark)


func _add_cab_box(node_name: String, size: Vector3, at: Vector3, material: Material) -> void:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = node_name
	var box := BoxMesh.new()
	box.size = size
	mesh_instance.mesh = box
	mesh_instance.position = at
	mesh_instance.material_override = material
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cockpit_root.add_child(mesh_instance)


func _apply_camera_view() -> void:
	var cab := _camera_view == 1
	for visual in _exterior_visuals:
		if is_instance_valid(visual):
			visual.visible = not cab
	if _cockpit_root != null:
		_cockpit_root.visible = cab
	if _camera_rig != null:
		_camera_rig.position = CAB_EYE_POSITION if cab else CHASE_RIG_POSITION
		_camera_rig.rotation = Vector3(0, PI, 0) if cab else Vector3.ZERO
	if _camera != null:
		_camera.position = Vector3.ZERO if cab else CHASE_CAMERA_POSITION
		_camera.rotation = Vector3.ZERO if cab else _chase_camera_rotation
	if _camera_rig != null and _camera != null and _camera_look != null:
		_camera_look.setup(_camera_rig, _camera)


func cycle_camera_view() -> int:
	if _driver == null:
		return _camera_view
	_camera_view = 1 - _camera_view
	_apply_camera_view()
	return _camera_view


func _physics_process(delta: float) -> void:
	_advance_exit_transition(delta)
	if _entry_transition:
		_advance_entry_transition(delta)
	if _driver != null and is_instance_valid(_driver) and _driver.is_dead():
		_exit()
	if _camera_look != null:
		_camera_look.update(delta, mode == Mode.PLAYER and _driver != null and not Game.input_blocked())
	if mode == Mode.PLAYER and _driver != null:
		_drive_player(delta)
	else:
		_drive_ai(delta)
	s = fposmod(s + speed * delta, TramLib.TOTAL_LEN)
	_apply_transform()
	# Phase 87 (Audio): Motor heult mit dem Tempo, Hupe für den Fahrer.
	# KI-Trams klingen nur in Kameranähe (Loop-Budget).
	if _audio != null:
		_audio_timer -= delta
		if _audio_timer <= 0.0:
			_audio_timer = 0.5
			var cam := get_viewport().get_camera_3d()
			_audio_near = cam != null and global_position.distance_to(cam.global_position) <= 150.0
		_audio.tick(delta, absf(speed) > 0.3 and _audio_near,
			clampf(absf(speed) / TramLib.MAX_SPEED, 0.0, 1.0), 0.6)
		_audio.horn(_driver != null and not Game.input_blocked() and Input.is_action_pressed("horn"), delta)


func _apply_transform() -> void:
	var p := TramLib.pos_at(s)
	global_position = Vector3(p.x, TramLib.TRAM_Y, p.z)
	rotation.y = TramLib.yaw_at(s)


## KI: Fahrt → Bremsen vor Station/Hindernis → 4 s Halt → weiter.
func _drive_ai(delta: float) -> void:
	if _state == 1:
		speed = 0.0
		_dwell -= delta
		if _dwell <= 0.0:
			_state = 0
			Sound.play_door(global_position, false)   # Phase 87: Türen schließen
		return
	var target := TramLib.next_station_s(s)
	var dist := target - s
	# Hindernis voraus? (1 Ray, mask Welt/Props/Fahrzeuge)
	var dir := TramLib.dir_at(s)
	var from := global_position + Vector3.UP * 0.8 + dir * 9.5
	_ai_ray.from = from
	_ai_ray.to = from + dir * (TramLib.braking_distance(speed) + 6.0)
	var hit := get_world_3d().direct_space_state.intersect_ray(_ai_ray)
	if not hit.is_empty() or TramLib.should_stop_for_station(dist, speed):
		speed = maxf(0.0, speed - TramLib.BRAKE * delta)
	else:
		speed = minf(TramLib.MAX_SPEED, speed + TramLib.ACCEL * delta)
	# Ankunft an der Station.
	if dist < 1.0 and speed <= 0.4:
		s = fposmod(target, TramLib.TOTAL_LEN)
		speed = 0.0
		_state = 1
		_dwell = TramLib.DWELL
		Sound.play_train_door(global_position)   # Phase 87: Türen öffnen (Piepen, Druckluft)
		_last_station = str(TramLib.STATIONS[TramLib.station_near(s, 2.0)]["name"])
		_apply_transform()


## Spieler: W/S Gas/Bremse entlang der Schiene (kein Lenken nötig).
func _drive_player(delta: float) -> void:
	if _entry_transition:
		speed = maxf(0.0, speed - TramLib.BRAKE * delta)
		if not Game.input_blocked() and Input.is_action_just_pressed("interact"):
			_exit()
		return
	if Game.input_blocked():
		speed = maxf(0.0, speed - TramLib.BRAKE * delta)
		return
	if Input.is_action_just_pressed("camera_toggle"):
		cycle_camera_view()
	var throttle := Input.get_axis("move_back", "move_forward")
	if throttle > 0.1:
		speed = minf(TramLib.MAX_SPEED, speed + TramLib.ACCEL * delta)
	elif throttle < -0.1:
		speed = maxf(0.0, speed - TramLib.BRAKE * delta)
	else:
		speed = maxf(0.0, speed - TramLib.ACCEL * 0.4 * delta)
	if Input.is_action_just_pressed("interact"):
		_exit()


func _on_crush_body(body: Node) -> void:
	if speed >= 3.0 and body.has_method("apply_damage"):
		var dir := (body as Node3D).global_position - global_position
		NpcDummy.attacker_is_player = _driver != null   # Phase 71: nur in Spielerhand
		body.call("apply_damage", 200.0, global_position, dir.normalized(), "ram", true)
		NpcDummy.attacker_is_player = false


# ------------------------------------------------------------
# Ein-/Ausstieg + Unzerstörbarkeit
# ------------------------------------------------------------

func _start_exit_transition(p: PlayerController) -> void:
	var body_mesh := p.get_body_mesh()
	if body_mesh != null and body_mesh.play_vehicle_transition(false):
		p.set_interaction_locked(true)
		_exit_transition_player = p
		_exit_transition_remaining = ENTRY_TRANSITION_DURATION


func _advance_exit_transition(delta: float) -> void:
	if _exit_transition_remaining <= 0.0:
		return
	if _exit_transition_player == null or not is_instance_valid(_exit_transition_player):
		_exit_transition_player = null
		_exit_transition_remaining = 0.0
		return
	if _exit_transition_player.is_dead():
		_exit_transition_player.set_interaction_locked(false)
		var body_mesh := _exit_transition_player.get_body_mesh()
		if body_mesh != null:
			body_mesh.cancel_action_animation()
		_exit_transition_player = null
		_exit_transition_remaining = 0.0
		return
	_exit_transition_remaining = maxf(0.0, _exit_transition_remaining - delta)
	if _exit_transition_remaining <= 0.0:
		_exit_transition_player.set_interaction_locked(false)
		_exit_transition_player = null


func _advance_entry_transition(delta: float) -> void:
	if _driver == null or not is_instance_valid(_driver) or _driver.is_dead():
		_cancel_entry_transition()
		return
	_entry_elapsed += delta
	if _entry_elapsed >= ENTRY_TRANSITION_DURATION:
		_finish_entry_transition()


func _finish_entry_transition() -> void:
	if not _entry_transition or _driver == null or not is_instance_valid(_driver):
		return
	_entry_transition = false
	_entry_elapsed = 0.0
	_driver.set_interaction_locked(false)
	_driver.process_mode = Node.PROCESS_MODE_DISABLED
	_driver.visible = false
	_camera.make_current()
	Game.show_hint("Tram M10: W/S Gas/Bremse | RS Blick | V Kamera | E aussteigen", 3.5)


func _cancel_entry_transition() -> void:
	if not _entry_transition:
		return
	_entry_transition = false
	_entry_elapsed = 0.0
	var p := _driver
	_driver = null
	mode = Mode.AI
	_camera_view = 0
	_apply_camera_view()
	if p != null and is_instance_valid(p):
		p.set_interaction_locked(false)
		p.process_mode = Node.PROCESS_MODE_INHERIT
		p.visible = true
		var body_mesh := p.get_body_mesh()
		if body_mesh != null:
			body_mesh.cancel_action_animation()
		p.get_camera().make_current()


func is_entry_transitioning() -> bool:
	return _entry_transition


func is_exit_transitioning() -> bool:
	return _exit_transition_remaining > 0.0


func on_interact(player: Node) -> void:
	if _driver != null:
		return
	var p := player as PlayerController
	if p == null or p.is_dead() or p.is_interaction_locked() or p.process_mode == Node.PROCESS_MODE_DISABLED:
		return
	_driver = p
	mode = Mode.PLAYER
	_state = 0
	_camera_view = 0
	_apply_camera_view()
	_entry_elapsed = 0.0
	_entry_transition = true
	p.set_interaction_locked(true)
	var body_mesh := p.get_body_mesh()
	if body_mesh == null or not body_mesh.play_vehicle_transition(true):
		_finish_entry_transition()
	else:
		Game.show_hint("Tram-Einstieg… [E] abbrechen", ENTRY_TRANSITION_DURATION + 0.3)


func _exit() -> void:
	if _driver == null:
		return
	var p := _driver
	var was_entering := _entry_transition
	_entry_transition = false
	_entry_elapsed = 0.0
	_driver = null
	_camera_view = 0
	_apply_camera_view()
	mode = Mode.AI
	p.set_interaction_locked(false)
	p.process_mode = Node.PROCESS_MODE_INHERIT
	p.visible = true
	p.global_position = global_position + global_transform.basis.x * 2.5 + Vector3.UP * 0.6
	p.velocity = Vector3.ZERO
	var body_mesh := p.get_body_mesh()
	if was_entering:
		if body_mesh != null:
			body_mesh.cancel_action_animation()
	else:
		_start_exit_transition(p)
	var player_camera := p.get_camera()
	if player_camera != null:
		player_camera.make_current()
	if _audio != null and not was_entering:
		_audio.tick(0.0, false, 0.0, 0.0)
	Game.show_hint("Tram-Einstieg abgebrochen" if was_entering else "Tram verlassen — KI fährt die Linie weiter", 1.5)


func _exit_tree() -> void:
	if _entry_transition:
		_cancel_entry_transition()
	elif _driver != null:
		_restore_driver_on_teardown()
	if _exit_transition_player != null and is_instance_valid(_exit_transition_player):
		_exit_transition_player.set_interaction_locked(false)
		var body_mesh := _exit_transition_player.get_body_mesh()
		if body_mesh != null:
			body_mesh.cancel_action_animation()
	_exit_transition_player = null
	_exit_transition_remaining = 0.0
	if _audio != null:
		_audio.stop_all()


func _restore_driver_on_teardown() -> void:
	var p := _driver
	_driver = null
	mode = Mode.AI
	if p == null or not is_instance_valid(p):
		return
	p.global_position = global_position + global_transform.basis.x * 2.5 + Vector3.UP * 0.6
	p.velocity = Vector3.ZERO
	p.process_mode = Node.PROCESS_MODE_INHERIT
	p.visible = true
	p.set_interaction_locked(false)
	var body_mesh := p.get_body_mesh()
	if body_mesh != null:
		body_mesh.cancel_action_animation()
	var player_camera := p.get_camera()
	if player_camera != null:
		player_camera.make_current()


## GTA-Tram ist unzerstörbar — Schaden wirkungslos.
func apply_damage(_amount: float, _hit_pos: Vector3, _dir: Vector3, _type: String = "bullet", _can_dismember: bool = false) -> void:
	pass


# ------------------------------------------------------------
# Test-/Status-Getter
# ------------------------------------------------------------

func is_driven() -> bool:
	return _driver != null


func get_s() -> float:
	return s


func get_speed() -> float:
	return speed


func is_dwell() -> bool:
	return _state == 1


func get_next_station_name() -> String:
	var idx := TramLib.station_near(TramLib.next_station_s(s), 2.0)
	if idx >= 0:
		return str(TramLib.STATIONS[idx]["name"])
	return str(TramLib.STATIONS[0]["name"])


func get_last_station() -> String:
	return _last_station


func set_s(new_s: float) -> void:
	s = fposmod(new_s, TramLib.TOTAL_LEN)
	speed = 0.0
	_state = 0
	_apply_transform()


## Phase 81: Dachleiter am Heck (i = 0) bzw. an der Front (i = 1).
func get_ladder(i: int = 0) -> SurfLadder:
	var n := 0
	for c in get_children():
		if c is SurfLadder:
			if n == i:
				return c
			n += 1
	return null


func get_interact_hint() -> String:
	if _driver != null:
		return "[E] Aussteigen"
	return "[E] Tram M10 besteigen"
