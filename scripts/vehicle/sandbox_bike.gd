class_name SandboxBike
extends VehicleBody3D
## ============================================================
## SandboxBike — Motorrad mit Kurvenneigung + Wheelie (Phase 16)
## ------------------------------------------------------------
## VehicleBody3D mit 2 Rädern (vorne Lenkung, hinten Antrieb).
## Die EINZIGE Neigungs-/Wheelie-Rechnung liegt in BikeLib (Physik
## UND HUD). Muster: θ = atan(v²/(g·r)) aus nano13 (CC0, nur Idee) +
## kippsicheres Quad-Muster (CG tief, angular damping hoch).
## ------------------------------------------------------------
## PERFORMANCE:
##  * 2 VehicleWheel3D = 2 Raycasts, 1 Chassis-Mesh + 2 Rad-Meshes
##    + 1 Fahrer-Mesh = ~5 Draw Calls. Kein Extra-Body für den Fahrer.
##  * Neigung = 1 Roll-Moment/Tick (kein Quaternion-Solver), Wheelie
##    = 1 Nick-Moment/Tick. Selbstaufrichtung über Roll-Feder.
##  * Fahrer sitzt sichtbar; harter Crash wirft ihn ab (Gore-Pool).
## ============================================================

const ENGINE_FORCE := 1400.0
const MAX_STEER := 0.55
const BRAKE_FORCE := 40.0
const MASS := 220.0
const ROLL_INERTIA := 60.0
const PITCH_INERTIA := 90.0

var _driver: PlayerController = null
var _entry_transition := false
var _entry_elapsed := 0.0
var _entry_start_position := Vector3.ZERO
var _exit_transition_player: PlayerController = null
var _exit_transition_remaining := 0.0
const ENTRY_TRANSITION_DURATION := 0.52
var _camera: Camera3D
var _camera_rig: Node3D
var _camera_look: VehicleCameraLook
var _cockpit_root: Node3D
var _speed_display: Label3D
var _camera_view: int = 0 # 0 = chase, 1 = rider first person
var _chase_rig_position := Vector3(0, 0.7, 0)
var _chase_camera_position := Vector3(0, 1.9, -5.5)
var _chase_camera_rotation := Vector3.ZERO
var _cockpit_text_timer := 0.0
var _front_wheel: VehicleWheel3D
var _rear_wheel: VehicleWheel3D
var _last_speed: float = 0.0
var _lean: float = 0.0            # geglättete Ist-Neigung (rad)
var _wheelie: float = 0.0         # geglätteter Ist-Wheelie (rad)
var _rider: Node3D = null
var _panel_cooldown: float = 0.0
var vehicle_id: String = ""
# Phase 87 (Audio): Motor + Hupe.
var _audio: VehicleAudio = null
var _last_throttle: float = 0.0


func _ready() -> void:
	mass = MASS
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, -0.35, 0)   # tief = kippsicher
	collision_layer = 16
	collision_mask = 1 | 2 | 4 | 8 | 16
	can_sleep = true
	contact_monitor = true
	max_contacts_reported = 4
	angular_damp = 2.0
	body_entered.connect(_on_body_entered)
	add_to_group("vehicle")
	add_to_group("bike")
	_build_chassis()
	_build_wheels()
	_build_rider()
	_build_camera()
	_build_riding_cockpit()
	_audio = VehicleAudio.new(self, "engine_bike")   # Phase 87 (Audio)


func _build_chassis() -> void:
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.5, 0.7, 2.0)
	col.shape = bs
	col.position = Vector3(0, 0.55, 0)
	add_child(col)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Rahmen + Tank + Sitz (schmal, ein Mesh).
	_append_box(st, Transform3D(Basis(), Vector3(0, 0.5, 0)), Vector3(0.35, 0.3, 1.7))
	_append_box(st, Transform3D(Basis(), Vector3(0, 0.75, -0.2)), Vector3(0.4, 0.3, 0.7))   # Tank
	_append_box(st, Transform3D(Basis(), Vector3(0, 0.85, 0.5)), Vector3(0.35, 0.15, 0.6))   # Sitz
	_append_box(st, Transform3D(Basis(), Vector3(0, 0.95, -0.85)), Vector3(0.5, 0.1, 0.1))   # Lenker
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = MatLib.get_mat("gunmetal")
	add_child(mi)


func _build_wheels() -> void:
	_front_wheel = VehicleWheel3D.new()
	_front_wheel.position = Vector3(0, 0.0, -0.75)
	_front_wheel.wheel_radius = 0.33
	_front_wheel.wheel_rest_length = 0.2
	_front_wheel.suspension_travel = 0.2
	_front_wheel.suspension_stiffness = 60.0   # Phase 63: etwas straffer (Längslenker-Front)
	_front_wheel.suspension_max_force = 4000.0
	_front_wheel.damping_compression = 0.55    # Phase 63
	_front_wheel.damping_relaxation = 0.65     # Phase 63
	_front_wheel.wheel_friction_slip = 3.0
	_front_wheel.use_as_steering = true
	_front_wheel.use_as_traction = false
	add_child(_front_wheel)
	_add_wheel_vis(_front_wheel)
	_rear_wheel = VehicleWheel3D.new()
	_rear_wheel.position = Vector3(0, 0.0, 0.6)
	_rear_wheel.wheel_radius = 0.33
	_rear_wheel.wheel_rest_length = 0.2
	_rear_wheel.suspension_travel = 0.2
	_rear_wheel.suspension_stiffness = 65.0    # Phase 63: Heck stabilisiert bei Beschleunigung
	_rear_wheel.suspension_max_force = 4000.0
	_rear_wheel.damping_compression = 0.55     # Phase 63
	_rear_wheel.damping_relaxation = 0.65      # Phase 63
	_rear_wheel.wheel_friction_slip = 3.2
	_rear_wheel.use_as_steering = false
	_rear_wheel.use_as_traction = true
	add_child(_rear_wheel)
	_add_wheel_vis(_rear_wheel)


func _add_wheel_vis(w: VehicleWheel3D) -> void:
	var vis := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.33
	cm.bottom_radius = 0.33
	cm.height = 0.16
	cm.radial_segments = 12
	vis.mesh = cm
	vis.material_override = MatLib.get_mat("boots")
	vis.rotation_degrees = Vector3(0, 0, 90)
	w.add_child(vis)


## Sichtbarer Fahrer (prozedural, kein Asset) — sitzt auf dem Sitz.
func _build_rider() -> void:
	_rider = Node3D.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_box(st, Transform3D(Basis(), Vector3(0, 1.15, 0.45)), Vector3(0.4, 0.55, 0.3))   # Torso
	_append_box(st, Transform3D(Basis(), Vector3(0, 1.55, 0.45)), Vector3(0.25, 0.25, 0.25)) # Kopf/Helm
	_append_box(st, Transform3D(Basis(), Vector3(0, 1.2, 0.0)), Vector3(0.5, 0.15, 0.5))     # Arme zum Lenker
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = MatLib.get_mat("jacket")
	_rider.add_child(mi)
	_rider.visible = false
	add_child(_rider)


func _build_camera() -> void:
	_camera_rig = Node3D.new()
	_camera_rig.position = _chase_rig_position
	add_child(_camera_rig)
	_camera = Camera3D.new()
	_camera.position = _chase_camera_position
	_camera.fov = 72.0
	_camera.far = 700.0
	_camera_rig.add_child(_camera)
	_camera.look_at(_camera_rig.global_position, Vector3.UP)
	_chase_camera_rotation = _camera.rotation
	_camera_look = VehicleCameraLook.new()
	_camera_look.setup(_camera_rig, _camera)


func _build_riding_cockpit() -> void:
	_cockpit_root = Node3D.new()
	_cockpit_root.name = "RiderCockpit"
	_cockpit_root.visible = false
	add_child(_cockpit_root)
	var housing := MeshInstance3D.new()
	housing.name = "InstrumentHousing"
	var housing_mesh := BoxMesh.new()
	housing_mesh.size = Vector3(0.32, 0.15, 0.1)
	housing.mesh = housing_mesh
	housing.material_override = MatLib.get_mat("gunmetal")
	housing.position = Vector3(0, 1.12, -0.55)
	_cockpit_root.add_child(housing)
	var grip_material := MatLib.get_mat("boots")
	for side in [-1.0, 1.0]:
		var grip := MeshInstance3D.new()
		grip.name = "HandlebarGripL" if side < 0.0 else "HandlebarGripR"
		var grip_mesh := CylinderMesh.new()
		grip_mesh.top_radius = 0.055
		grip_mesh.bottom_radius = 0.055
		grip_mesh.height = 0.24
		grip.mesh = grip_mesh
		grip.material_override = grip_material
		grip.rotation.z = PI * 0.5
		grip.position = Vector3(side * 0.32, 0.97, -0.85)
		_cockpit_root.add_child(grip)
	_speed_display = Label3D.new()
	_speed_display.name = "SpeedDisplay"
	_speed_display.text = "0 km/h"
	_speed_display.font_size = 32
	_speed_display.pixel_size = 0.002
	_speed_display.modulate = Color(0.55, 0.95, 1.0)
	_speed_display.outline_size = 4
	_speed_display.position = Vector3(0, 1.15, -0.485)
	_cockpit_root.add_child(_speed_display)


func cycle_camera_view() -> int:
	if _driver == null:
		return _camera_view
	_camera_view = 1 - _camera_view
	_apply_camera_view()
	return _camera_view


func _apply_camera_view() -> void:
	var cockpit := _camera_view == 1
	_cockpit_root.visible = cockpit
	if cockpit:
		_camera_rig.position = Vector3(0, 1.48, 0.2)
		_camera.position = Vector3.ZERO
		_camera.rotation = Vector3(-0.32, 0.0, 0.0)
	else:
		_camera_rig.position = _chase_rig_position
		_camera.position = _chase_camera_position
		_camera.rotation = _chase_camera_rotation
	if _camera_look != null:
		_camera_look.setup(_camera_rig, _camera)


func _physics_process(delta: float) -> void:
	_advance_exit_transition(delta)
	if _entry_transition:
		_advance_entry_transition(delta)
	if _driver != null and is_instance_valid(_driver) and _driver.is_dead():
		_exit()
	if _driver != null and not Game.input_blocked() and Input.is_action_just_pressed("camera_toggle"):
		var view := cycle_camera_view()
		Game.show_hint("Motorrad-Cockpit" if view == 1 else "Motorrad-Verfolgerkamera", 1.5)
	if _camera_view == 1:
		_cockpit_text_timer -= delta
		if _cockpit_text_timer <= 0.0 and _speed_display != null:
			_cockpit_text_timer = 0.12
			_speed_display.text = "%d km/h" % int(round(_last_speed * 3.6))
	_panel_cooldown = maxf(0.0, _panel_cooldown - delta)
	_last_speed = linear_velocity.length()
	if _camera_look != null:
		_camera_look.update(delta, _driver != null and not Game.input_blocked())
	if _driver != null and not Game.input_blocked():
		_drive_player(delta)
	else:
		engine_force = 0.0
		brake = BRAKE_FORCE * 0.5
		steering = 0.0
		_last_throttle = 0.0
	# Phase 87 (Audio): Motor + Hupe.
	if _audio != null:
		var on := _driver != null
		var throttle := _last_throttle if on else 0.0
		_audio.tick(delta, on, VehicleAudio.car_rpm(_last_speed * 1.3, throttle),
			(0.35 + 0.65 * absf(throttle)) if on else 0.0)
		_audio.horn(on and not Game.input_blocked() and Input.is_action_pressed("horn"), delta)
	# Neigung + Wheelie als Momente (eine Wahrheit aus BikeLib).
	_apply_lean(delta)
	_apply_wheelie(delta)


func _drive_player(delta: float) -> void:
	if _entry_transition:
		engine_force = 0.0
		brake = BRAKE_FORCE
		steering = 0.0
		_last_throttle = 0.0
		if not Game.input_blocked() and Input.is_action_just_pressed("interact"):
			_exit()
		return
	var throttle := Input.get_axis("move_back", "move_forward")
	var steer := Input.get_axis("move_right", "move_left")
	_last_throttle = throttle
	var speed_factor := clampf(1.0 - _last_speed / BikeLib.TOP_SPEED, 0.15, 1.0)
	engine_force = throttle * ENGINE_FORCE * speed_factor
	steering = steer * MAX_STEER
	brake = 0.0
	if absf(throttle) < 0.1:
		brake = BRAKE_FORCE * 0.3
	# Ziel-Neigung aus BikeLib, geglättet.
	var target_lean := BikeLib.lean_angle(_last_speed, steer * MAX_STEER)
	_lean = move_toward(_lean, target_lean, BikeLib.LEAN_RESPONSE * delta)
	var target_wheelie := BikeLib.wheelie_angle(throttle, _last_speed)
	_wheelie = move_toward(_wheelie, target_wheelie, BikeLib.WHEELIE_RESPONSE * delta)
	if Input.is_action_just_pressed("interact"):
		_exit()


## Roll-Feder: zieht das Motorrad aufrecht, steuert aber die Ziel-Neigung an.
func _apply_lean(delta: float) -> void:
	var roll := BikeLib.roll_of(global_transform.basis)
	var roll_vel := angular_velocity.dot(global_transform.basis.z)
	var target := _lean
	var torque := (target - roll) * BikeLib.LEAN_STIFFNESS - roll_vel * BikeLib.LEAN_DAMPING
	apply_torque(global_transform.basis.z * torque * ROLL_INERTIA * delta)


## Wheelie: Nick-Moment hebt das Vorderrad, begrenzt (kein Überschlag).
func _apply_wheelie(delta: float) -> void:
	if _wheelie <= 0.01:
		return
	var pitch := asin(clampf(-global_transform.basis.z.y, -1.0, 1.0))
	var err := _wheelie - pitch
	apply_torque(global_transform.basis.x * err * 30.0 * PITCH_INERTIA * delta)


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
	_rider.visible = true
	_camera.make_current()
	Game.show_hint("Motorrad: WASD/LS fahren | RS Blick | V Ansicht | Gas = Wheelie | Space Bremse | E absteigen", 3.5)


func _cancel_entry_transition() -> void:
	if not _entry_transition:
		return
	_entry_transition = false
	_entry_elapsed = 0.0
	var p := _driver
	_driver = null
	_camera_view = 0
	_apply_camera_view()
	_rider.visible = false
	if p != null and is_instance_valid(p):
		p.set_interaction_locked(false)
		p.process_mode = Node.PROCESS_MODE_INHERIT
		p.visible = true
		p.global_position = _entry_start_position
		p.velocity = Vector3.ZERO
		var body_mesh := p.get_body_mesh()
		if body_mesh != null:
			body_mesh.cancel_action_animation()
		var player_camera := p.get_camera()
		if player_camera != null:
			player_camera.make_current()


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
	_camera_view = 0
	_apply_camera_view()
	_entry_start_position = p.global_position
	_entry_elapsed = 0.0
	_entry_transition = true
	p.set_interaction_locked(true)
	var body_mesh := p.get_body_mesh()
	if body_mesh == null or not body_mesh.play_vehicle_transition(true):
		_finish_entry_transition()
	else:
		Game.show_hint("Motorrad-Einstieg… [E] abbrechen", ENTRY_TRANSITION_DURATION + 0.3)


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
	p.set_interaction_locked(false)
	p.process_mode = Node.PROCESS_MODE_INHERIT
	p.visible = true
	_rider.visible = false
	p.global_position = _entry_start_position if was_entering else global_position + global_transform.basis.x * 1.6 + Vector3.UP * 0.5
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
	engine_force = 0.0
	brake = BRAKE_FORCE
	_last_throttle = 0.0
	if _audio != null:
		_audio.tick(0.0, false, 0.0, 0.0)   # Phase 87: Motor aus
	Game.show_hint("Einstieg abgebrochen" if was_entering else "Abgestiegen", 1.0)


func _on_body_entered(body: Node) -> void:
	if _panel_cooldown > 0.0 or _last_speed < BikeLib.CRASH_SPEED:
		return
	_panel_cooldown = 0.8
	Game.add_shake(0.6)
	if body is Destructible and has_node("/root/Destruction"):
		var contact := global_position + global_transform.basis.z * 1.2
		get_node("/root/Destruction").carve(contact, clampf(_last_speed * 0.14, 1.0, 2.8), _last_speed / 14.0)
	# Harter Crash wirft den Fahrer ab.
	if _driver != null and _last_speed > BikeLib.CRASH_SPEED * 1.4:
		var p := _driver
		_exit()
		p.apply_damage(18.0, p.global_position + Vector3.UP, Vector3.UP, "crash", false)
		Game.show_hint("Abgeworfen! Harter Aufprall.", 2.0)


func is_driven() -> bool:
	return _driver != null


func _exit_tree() -> void:
	if _entry_transition:
		_cancel_entry_transition()
	elif _driver != null and is_instance_valid(_driver):
		var p := _driver
		_driver = null
		_camera_view = 0
		_apply_camera_view()
		p.global_position = global_position + global_transform.basis.x * 1.6 + Vector3.UP * 0.5
		p.velocity = Vector3.ZERO
		p.process_mode = Node.PROCESS_MODE_INHERIT
		p.visible = true
		_rider.visible = false
		var player_camera := p.get_camera()
		if player_camera != null:
			player_camera.make_current()
	if _exit_transition_player != null and is_instance_valid(_exit_transition_player):
		_exit_transition_player.set_interaction_locked(false)
		var body_mesh := _exit_transition_player.get_body_mesh()
		if body_mesh != null:
			body_mesh.cancel_action_animation()
	_exit_transition_player = null
	_exit_transition_remaining = 0.0
	if _audio != null:
		_audio.stop_all()


func get_speed() -> float:
	return _last_speed


func get_lean() -> float:
	return _lean


func get_wheelie() -> float:
	return _wheelie


static func _append_box(st: SurfaceTool, xf: Transform3D, size: Vector3) -> void:
	var h := size * 0.5
	var faces := [
		[Vector3(0, 0, 1), [Vector3(-h.x, -h.y, h.z), Vector3(h.x, -h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z)]],
		[Vector3(0, 0, -1), [Vector3(h.x, -h.y, -h.z), Vector3(-h.x, -h.y, -h.z), Vector3(-h.x, h.y, -h.z), Vector3(h.x, h.y, -h.z)]],
		[Vector3(1, 0, 0), [Vector3(h.x, -h.y, h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(h.x, h.y, h.z)]],
		[Vector3(-1, 0, 0), [Vector3(-h.x, -h.y, -h.z), Vector3(-h.x, -h.y, h.z), Vector3(-h.x, h.y, h.z), Vector3(-h.x, h.y, -h.z)]],
		[Vector3(0, 1, 0), [Vector3(-h.x, h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(h.x, h.y, -h.z), Vector3(-h.x, h.y, -h.z)]],
		[Vector3(0, -1, 0), [Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, -h.y, h.z), Vector3(-h.x, -h.y, h.z)]],
	]
	var tri_order := [0, 2, 1, 0, 3, 2]
	for face in faces:
		st.set_normal(xf.basis * face[0])
		var verts: Array = face[1]
		for i in 6:
			st.add_vertex(xf * verts[tri_order[i]])
