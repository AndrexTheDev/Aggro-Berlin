class_name SandboxHeli
extends RigidBody3D
## ============================================================
## SandboxHeli — Hubschrauber mit Rotor-Physik (Phase 17)
## ------------------------------------------------------------
## RigidBody3D, Kräfte in _integrate_forces (wie das Flugzeug P15).
## Die EINZIGE Auftriebs-/Landungs-Rechnung liegt in HeliLib (Physik
## UND HUD). Muster: godot-aircraft-plugin/rotorlift (MIT, nur Idee)
## + Forum-Lehre: Auftrieb ZENTRAL (apply_central_force), sonst rollt
## der Heli unkontrolliert. Neigung nur über explizite Momente.
## ------------------------------------------------------------
## PERFORMANCE:
##  * 1 Rumpf-Mesh + 2 Rotor-Meshes (Haupt/Heck) = ~3 Draw Calls.
##  * 4 Kugel-Kufen-Collider (punktförmig, erlaubt Neigung).
##  * 1 Boden-Ray pro Physik-Tick (Landung + Höhe), kein Dauer-Scan.
##  * Selbst-Nivellierung = 1 Kreuzprodukt + 2 Dämpfungs-Momente.
## ============================================================

signal crashed(speed: float)
signal landed(descent_rate: float)
signal pilot_left

enum DriveMode { PARKED, PLAYER }

const FUSELAGE_LENGTH := 4.6
const FUSELAGE_WIDTH := 1.8
const FUSELAGE_HEIGHT := 1.7
const TAIL_LENGTH := 3.2
const SKID_HEIGHT := 1.0
const ROTOR_SPAN := 9.5
const EXIT_SIDE := 2.6
const BAIL_MIN_HEIGHT := 15.0
const CHASE_CAMERA_POSITION := Vector3(0.0, 4.5, 14.0)
const COCKPIT_EYE_POSITION := Vector3(0.0, 0.42, -1.45)

var drive_mode: DriveMode = DriveMode.PARKED
var heli_id: String = ""
var _driver: PlayerController = null
var _camera: Camera3D
var _camera_rig: Node3D
var _camera_look: VehicleCameraLook
var _model_visual: MeshInstance3D
var _cockpit_root: Node3D
var _camera_view: int = 0 # 0 = chase, 1 = cockpit
var _collective: float = 0.0
var _pitch_in: float = 0.0
var _roll_in: float = 0.0
var _yaw_in: float = 0.0
var _on_ground: bool = false
var _was_airborne: bool = false
var _height_cache: float = 0.0
var _last_speed: float = 0.0
var _last_sink: float = 0.0
var _crashed: bool = false
var _pending_crash: float = 0.0
var _ground_ray: PhysicsRayQueryParameters3D
var _main_rotor: MeshInstance3D = null
var _tail_rotor: MeshInstance3D = null
var _chute_given: bool = false
# Phase 87 (Audio): Rotor/Motor.
var _audio: VehicleAudio = null


func _init() -> void:
	mass = HeliLib.MASS
	collision_layer = 16          # vehicle
	collision_mask = 1 | 4 | 16
	linear_damp = 0.0
	angular_damp = 0.0
	inertia = HeliLib.INERTIA
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3.ZERO
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 4
	var pm := PhysicsMaterial.new()
	pm.friction = 0.4
	pm.bounce = 0.0
	physics_material_override = pm


func _ready() -> void:
	add_to_group("heli")
	add_to_group("vehicle")
	_build_mesh()
	_build_rotors()
	_build_colliders()
	_build_camera()
	_build_cockpit()
	_apply_camera_view()
	_audio = VehicleAudio.new(self, "engine_heli")   # Phase 87 (Audio)
	_audio.max_distance = 220.0
	_ground_ray = PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.ZERO, 1 | 4)
	_ground_ray.exclude = [get_rid()]
	body_entered.connect(_on_body_entered)


## Ein Mesh aus Quadern — keine Fremdassets, ein Draw Call.
func _build_mesh() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Rumpf-Kabine
	WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(0, 0, 0)),
		Vector3(FUSELAGE_WIDTH, FUSELAGE_HEIGHT, FUSELAGE_LENGTH))
	# Nase / Cockpit (vorn = -Z)
	WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(0, -0.1, -FUSELAGE_LENGTH * 0.55)),
		Vector3(1.4, 1.2, 1.0))
	# Heckausleger (+Z)
	WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(0, 0.3, FUSELAGE_LENGTH * 0.5 + TAIL_LENGTH * 0.5)),
		Vector3(0.5, 0.5, TAIL_LENGTH))
	# Heckflosse
	WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(0, 0.9, FUSELAGE_LENGTH * 0.5 + TAIL_LENGTH)),
		Vector3(0.15, 1.4, 0.8))
	# Kufen (2 horizontale Schienen)
	for x in [-0.85, 0.85]:
		WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(x, -SKID_HEIGHT, 0)),
			Vector3(0.15, 0.15, FUSELAGE_LENGTH * 0.9))
		# Streben
		WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(x, -SKID_HEIGHT * 0.5, -0.8)),
			Vector3(0.12, SKID_HEIGHT, 0.12))
		WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(x, -SKID_HEIGHT * 0.5, 0.8)),
			Vector3(0.12, SKID_HEIGHT, 0.12))
	# Rotor-Mast
	WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(0, FUSELAGE_HEIGHT * 0.5 + 0.25, 0)),
		Vector3(0.25, 0.5, 0.25))
	_model_visual = MeshInstance3D.new()
	_model_visual.name = "HelicopterExterior"
	_model_visual.mesh = st.commit()
	_model_visual.material_override = MatLib.get_mat("poi_blue")
	_model_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_model_visual)


## Haupt- + Heckrotor als separate, drehbare Meshes.
func _build_rotors() -> void:
	_main_rotor = MeshInstance3D.new()
	var mb := BoxMesh.new()
	mb.size = Vector3(ROTOR_SPAN, 0.06, 0.35)
	_main_rotor.mesh = mb
	_main_rotor.material_override = MatLib.get_mat("gunmetal")
	_main_rotor.position = Vector3(0, FUSELAGE_HEIGHT * 0.5 + 0.55, 0)
	_main_rotor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_main_rotor)
	_tail_rotor = MeshInstance3D.new()
	var tb := BoxMesh.new()
	tb.size = Vector3(0.06, 1.6, 0.2)
	_tail_rotor.mesh = tb
	_tail_rotor.material_override = MatLib.get_mat("gunmetal")
	_tail_rotor.position = Vector3(0.15, 0.9, FUSELAGE_LENGTH * 0.5 + TAIL_LENGTH)
	_tail_rotor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_tail_rotor)


## 4 Kugel-Kufen (punktförmig, erlaubt Neigung — wie die Flugzeug-Räder).
func _build_colliders() -> void:
	_box_col(Vector3(0, 0, 0), Vector3(FUSELAGE_WIDTH, FUSELAGE_HEIGHT, FUSELAGE_LENGTH))
	_box_col(Vector3(0, 0.3, FUSELAGE_LENGTH * 0.5 + TAIL_LENGTH * 0.5), Vector3(0.5, 0.5, TAIL_LENGTH))
	var wr := 0.15
	var wy := -SKID_HEIGHT - 0.05 + wr
	for x in [-0.85, 0.85]:
		for z in [-1.6, 1.6]:
			_sphere_col(Vector3(x, wy, z), wr)


func _box_col(at: Vector3, size: Vector3) -> void:
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	col.shape = bs
	col.position = at
	add_child(col)


func _sphere_col(at: Vector3, radius: float) -> void:
	var col := CollisionShape3D.new()
	var sp := SphereShape3D.new()
	sp.radius = radius
	col.shape = sp
	col.position = at
	add_child(col)


func _build_camera() -> void:
	_camera_rig = Node3D.new()
	add_child(_camera_rig)
	_camera = Camera3D.new()
	_camera.position = CHASE_CAMERA_POSITION
	_camera.rotation.x = deg_to_rad(-10.0)
	_camera.far = 4000.0
	_camera_rig.add_child(_camera)
	_camera_look = VehicleCameraLook.new()
	_camera_look.setup(_camera_rig, _camera)


## Prozedurales Pilotencockpit für den Helikopter.
func _build_cockpit() -> void:
	_cockpit_root = Node3D.new()
	_cockpit_root.name = "HelicopterCockpit"
	_cockpit_root.visible = false
	add_child(_cockpit_root)
	var dark := MatLib.get_mat("gunmetal")
	var panel := MatLib.get_mat("poi_blue")
	_add_cockpit_box("InstrumentPanel", Vector3(1.25, 0.26, 0.24), Vector3(0, -0.24, -2.02), dark)
	_add_cockpit_box("AvionicsScreen", Vector3(0.3, 0.13, 0.025), Vector3(0, -0.12, -2.16), panel)
	_add_cockpit_box("CyclicStick", Vector3(0.07, 0.42, 0.07), Vector3(0, -0.42, -1.84), dark)
	_add_cockpit_box("CyclicGrip", Vector3(0.36, 0.06, 0.075), Vector3(0, -0.23, -1.84), dark)
	_add_cockpit_box("CollectiveLever", Vector3(0.07, 0.42, 0.08), Vector3(-0.5, -0.42, -1.55), dark)
	_add_cockpit_box("CollectiveGrip", Vector3(0.22, 0.07, 0.12), Vector3(-0.5, -0.2, -1.55), panel)
	for side in [-1.0, 1.0]:
		_add_cockpit_box("CanopyPillar%s" % ("L" if side < 0.0 else "R"),
			Vector3(0.07, 1.05, 0.08), Vector3(side * 0.68, 0.53, -2.48), dark)
	_add_cockpit_box("CanopyHeader", Vector3(1.35, 0.08, 0.08), Vector3(0, 1.08, -2.48), dark)


func _add_cockpit_box(node_name: String, size: Vector3, at: Vector3, material: Material) -> void:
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
	var cockpit := _camera_view == 1
	if _model_visual != null:
		_model_visual.visible = not cockpit
	if _cockpit_root != null:
		_cockpit_root.visible = cockpit
	if _camera_rig != null:
		_camera_rig.position = COCKPIT_EYE_POSITION if cockpit else Vector3.ZERO
	if _camera != null:
		_camera.position = Vector3.ZERO if cockpit else CHASE_CAMERA_POSITION
		_camera.rotation = Vector3.ZERO if cockpit else Vector3(deg_to_rad(-10.0), 0.0, 0.0)
	if _camera_rig != null and _camera != null and _camera_look != null:
		_camera_rig.rotation = Vector3.ZERO
		_camera_look.setup(_camera_rig, _camera)


func cycle_camera_view() -> int:
	if _driver == null:
		return _camera_view
	_camera_view = 1 - _camera_view
	_apply_camera_view()
	return _camera_view


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if _crashed:
		return
	var xf := state.transform
	var v := state.linear_velocity
	_last_speed = v.length()
	_last_sink = maxf(0.0, -v.y)
	# --- 1) Auftrieb ZENTRAL + Widerstand (eine Wahrheit aus HeliLib) ---
	var collective := _collective if drive_mode == DriveMode.PLAYER else 0.0
	state.apply_central_force(HeliLib.lift_force(xf.basis, collective))
	state.apply_central_force(HeliLib.drag_force(xf.basis, v))
	state.apply_torque(-state.angular_velocity * HeliLib.ANGULAR_DAMP)
	# --- 2) Steuerung: zyklisch (Nicken/Rollen) + Heckrotor (Gieren) ---
	if drive_mode == DriveMode.PLAYER and _driver != null:
		_read_input()
		state.apply_torque(xf.basis.x * (_pitch_in * HeliLib.PITCH_TORQUE))
		state.apply_torque(-xf.basis.z * (_roll_in * HeliLib.ROLL_TORQUE))
		state.apply_torque(xf.basis.y * (_yaw_in * HeliLib.YAW_TORQUE))
		# Selbst-Nivellierung ohne zyklischen Input (schwebbar).
		if absf(_pitch_in) < 0.1 and absf(_roll_in) < 0.1:
			var level_tq := xf.basis.y.cross(Vector3.UP) * HeliLib.LEVEL_STIFFNESS
			state.apply_torque(level_tq)
			var av := state.angular_velocity
			state.apply_torque(-xf.basis.x * av.dot(xf.basis.x) * HeliLib.LEVEL_DAMP)
			state.apply_torque(-xf.basis.z * av.dot(xf.basis.z) * HeliLib.LEVEL_DAMP)
	# --- 3) Tempo-Deckel (Solver-Stabilität) ---
	if _last_speed > HeliLib.MAX_SPEED:
		state.linear_velocity = v.normalized() * HeliLib.MAX_SPEED


## Bodenkontakt + Landung + Höhe. MUSS in _physics_process (Space nicht gelockt).
func _physics_process(_delta: float) -> void:
	if _crashed:
		return
	# Phase 87 (Audio): Rotor läuft, solange der Pilot drin sitzt.
	if _audio != null:
		var on := drive_mode == DriveMode.PLAYER and _driver != null
		_audio.tick(_delta, on, clampf(0.45 + 0.55 * _collective, 0.0, 1.0), 0.6 + 0.4 * _collective)
	_ground_ray.from = global_position
	_ground_ray.to = global_position + Vector3.DOWN * (SKID_HEIGHT + 0.35)
	var hit := get_world_3d().direct_space_state.intersect_ray(_ground_ray)
	_on_ground = not hit.is_empty()
	_ground_ray.to = global_position + Vector3.DOWN * 4000.0
	var far := get_world_3d().direct_space_state.intersect_ray(_ground_ray)
	_height_cache = global_position.y - (float(far["position"].y) if not far.is_empty() else 0.0)
	if _pending_crash > 0.0:
		var sp := _pending_crash
		_pending_crash = 0.0
		_crash(sp)
		return
	if _on_ground and _was_airborne:
		_was_airborne = false
		landed.emit(_last_sink)
		if not HeliLib.landing_is_safe(_last_sink):
			_crash(_last_sink)
	elif not _on_ground:
		_was_airborne = true


func _read_input() -> void:
	if Game.input_blocked():
		_pitch_in = 0.0
		_roll_in = 0.0
		_yaw_in = 0.0
		return
	# Kollektiv: Shift hoch, Strg runter (wie Flugzeug-Gas).
	if Input.is_action_pressed("sprint"):
		_collective = clampf(_collective + HeliLib.COLLECTIVE_RATE * get_physics_process_delta_time(), 0.0, 1.0)
	if Input.is_action_pressed("crouch"):
		_collective = clampf(_collective - HeliLib.COLLECTIVE_RATE * get_physics_process_delta_time(), 0.0, 1.0)
	var mv := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	_roll_in = mv.x
	_pitch_in = mv.y      # W = -1 -> Nase runter (vorwärts), S = +1 -> Nase hoch
	_yaw_in = 0.0
	if Input.is_action_pressed("cover"):
		_yaw_in = -1.0    # Q = Heckrotor links
	if Input.is_action_pressed("target_switch"):
		_yaw_in = 1.0     # X = Heckrotor rechts


func _on_body_entered(body: Node) -> void:
	if _crashed or drive_mode != DriveMode.PLAYER:
		return
	if _last_speed > HeliLib.CRASH_SPEED and not _on_ground:
		if body is StaticBody3D or body is Destructible:
			_pending_crash = _last_speed


func _crash(speed: float) -> void:
	if _crashed:
		return
	_crashed = true
	crashed.emit(speed)
	if _audio != null:
		_audio.stop_all()   # Phase 87: Rotor verstummt
	Gore.explode(global_position, 6.0, 60.0)
	Game.emit_danger(global_position, true)
	if _driver != null:
		var p := _driver
		_driver = null
		_camera_view = 0
		_apply_camera_view()
		drive_mode = DriveMode.PARKED
		p.process_mode = Node.PROCESS_MODE_INHERIT
		p.visible = true
		p.global_position = global_position + Vector3.UP * 2.0
		p.apply_damage(70.0, p.global_position, Vector3.UP, "explosion", false)
		Game.show_hint("Bruchlandung — der Heli ist Schrott", 3.0)


# ------------------------------------------------------------
# Ein-/Ausstieg, Absprung
# ------------------------------------------------------------

func on_interact(player: Node) -> void:
	if _crashed:
		Game.show_hint("Wrack — nicht mehr flugfähig", 1.6)
		return
	if _driver != null:
		_exit()
		return
	var p := player as PlayerController
	if p == null:
		return
	_driver = p
	drive_mode = DriveMode.PLAYER
	_camera_view = 0
	_apply_camera_view()
	p.process_mode = Node.PROCESS_MODE_DISABLED
	p.visible = false
	_camera.make_current()
	if p.get_parachute() != null and not p.get_parachute().has_chute:
		p.get_parachute().has_chute = true
		_chute_given = true
	Game.show_hint("Heli: Shift/Strg steigen/sinken | W/S vor/zurück | A/D seitlich | Q/X drehen | RS Blick | V Kamera | E raus", 5.0)


func _exit() -> void:
	if _driver == null:
		return
	var p := _driver
	_driver = null
	_camera_view = 0
	_apply_camera_view()
	drive_mode = DriveMode.PARKED
	p.process_mode = Node.PROCESS_MODE_INHERIT
	p.visible = true
	var height := _height_at(global_position)
	var side := global_transform.basis.x * EXIT_SIDE
	var exit_pos: Vector3
	if height > BAIL_MIN_HEIGHT:
		exit_pos = global_position + side + Vector3.DOWN * 3.0
	else:
		exit_pos = global_position + side + Vector3.UP * 0.5
	p.global_position = exit_pos
	p.velocity = linear_velocity
	if height > BAIL_MIN_HEIGHT:
		var ch := p.get_parachute()
		if ch != null:
			ch.enter_freefall(linear_velocity)
		Game.show_hint("Freifall! [F] öffnet den Fallschirm", 3.0)
	else:
		p.get_camera().make_current()
	pilot_left.emit()


func get_height_above_ground() -> float:
	return _height_cache


func _exit_tree() -> void:
	if _audio != null:
		_audio.stop_all()


func _height_at(pos: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(pos, pos + Vector3.DOWN * 4000.0)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return pos.y
	return pos.y - (hit["position"] as Vector3).y


func _process(delta: float) -> void:
	# Rotoren drehen (Hauptrotor schneller mit Kollektiv).
	var spin := 2.0 + _collective * 18.0
	if drive_mode != DriveMode.PLAYER:
		spin = 1.0
	if _main_rotor != null:
		_main_rotor.rotation.y += spin * delta
	if _tail_rotor != null:
		_tail_rotor.rotation.x += spin * 2.5 * delta
	if _driver == null:
		return
	if _camera_look != null:
		_camera_look.update(delta, drive_mode == DriveMode.PLAYER and not Game.input_blocked())
	if Game.input_blocked():
		return
	if Input.is_action_just_pressed("camera_toggle"):
		cycle_camera_view()
	if Input.is_action_just_pressed("interact"):
		_exit()


func is_driven() -> bool:
	return _driver != null


func is_crashed() -> bool:
	return _crashed


func get_collective() -> float:
	return _collective


func set_collective(v: float) -> void:
	_collective = clampf(v, 0.0, 1.0)


func get_altitude() -> float:
	return global_position.y


func get_speed_kmh() -> float:
	return HeliLib.speed_kmh(_last_speed)


func get_interact_hint() -> String:
	if _crashed:
		return "Wrack"
	if _driver != null:
		return "[E] Aussteigen / abspringen"
	return "[E] Hubschrauber besteigen"


func get_save_data() -> Dictionary:
	return {
		"id": heli_id,
		"pos": [global_position.x, global_position.y, global_position.z],
		"crashed": _crashed,
	}


func apply_save_data(d: Dictionary) -> void:
	_crashed = bool(d.get("crashed", false))
