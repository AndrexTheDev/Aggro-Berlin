class_name SandboxPlane
extends RigidBody3D
## ============================================================
## SandboxPlane — steuerbares Kleinflugzeug (Phase 15)
## ------------------------------------------------------------
## Alle Aerodynamik kommt aus FlightLib (eine Wahrheit für Physik
## und HUD). Dieses Skript macht nur: Eingabe lesen, Kräfte anwenden,
## Fahrwerk/Landung prüfen, Ein-/Ausstieg, Absprung mit Fallschirm.
## ------------------------------------------------------------
## PERFORMANCE: 1 gemergtes Mesh (Rumpf + Flügel + Leitwerk),
## 3 primitive Collider (Box Rumpf, Box Flügel, Box Leitwerk) —
## Primitive statt Trimesh, weil Trimesh↔Trimesh nicht kollidiert.
## Schatten aus. Kein Fahrwerk-Raycast pro Rad: EINE Boden-Abfrage.
## ============================================================

signal crashed(speed: float)
signal landed(descent_rate: float)
signal pilot_left

enum DriveMode { PARKED, PLAYER }

const FUSELAGE_LENGTH := 8.2
const FUSELAGE_RADIUS := 0.75
const WING_SPAN := 11.0
const WING_CHORD := 1.6
const TAIL_SPAN := 3.4
const GEAR_HEIGHT := 1.45
const EXIT_SIDE := 2.4
const BAIL_MIN_HEIGHT := 15.0

var drive_mode: DriveMode = DriveMode.PARKED
var plane_id: String = ""
var gear_down: bool = true
var _driver: PlayerController = null
var _camera: Camera3D = null
var _camera_rig: Node3D = null
var _camera_look: VehicleCameraLook = null
var _model_visual: MeshInstance3D = null
var _cockpit_root: Node3D = null
var _camera_view: int = 0 # 0 = chase (legacy default), 1 = cockpit
const CHASE_CAMERA_POSITION := Vector3(0.0, 4.2, 16.0)
const COCKPIT_EYE_POSITION := Vector3(0.0, 0.52, -1.25)
var _throttle: float = 0.0
var _pitch_in: float = 0.0
var _roll_in: float = 0.0
var _yaw_in: float = 0.0
var _ground_ray: PhysicsRayQueryParameters3D = null
var _on_ground: bool = true
var _last_aoa: float = 0.0
var _last_speed: float = 0.0
var _last_sink: float = 0.0
var _was_airborne: bool = false
var _crashed: bool = false
var _chute_given: bool = false
# Phase 87 (Audio): Propeller/Motor.
var _audio: VehicleAudio = null
var _height_cache: float = 0.0
var _pending_crash: float = 0.0


func _init() -> void:
	mass = FlightLib.MASS
	collision_layer = 16          # vehicle
	collision_mask = 1 | 4 | 16
	# Godots linear_damp wäre ein unsichtbarer Extra-Widerstand und
	# würde die FlightLib-Rechnung verfälschen.
	linear_damp = 0.0
	angular_damp = 0.0
	inertia = FlightLib.INERTIA
	# Schwerpunkt explizit auf den Ursprung. Godot würde ihn aus den
	# Shapes schätzen (11 m Flügel + Leitwerk) — dadurch stand der Vogel
	# mit 8,6° Nase-hoch am Boden, der Auftrieb bekam eine Rückwärts-
	# komponente und der Startlauf kam nie auf Rotationstempo.
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3.ZERO
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 4
	# Fahrwerk ROLLT. Mit Godots Standard-Reibung 1.0 liegt die
	# Haftreibung bei ~8800 N und der Schub (4200 N) bewegt nichts —
	# genau so ist der erste Startlauf fehlgeschlagen.
	var pm := PhysicsMaterial.new()
	pm.friction = 0.02
	pm.bounce = 0.0
	physics_material_override = pm


func _ready() -> void:
	add_to_group("plane")
	_build_mesh()
	_build_colliders()
	_build_camera()
	_build_cockpit()
	_apply_camera_view()
	_audio = VehicleAudio.new(self, "engine_plane")   # Phase 87 (Audio)
	_audio.max_distance = 240.0
	_ground_ray = PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.ZERO, 1 | 4)
	_ground_ray.exclude = [get_rid()]
	body_entered.connect(_on_body_entered)


## Ein Mesh aus Quadern — keine Fremdassets, ein Draw Call.
func _build_mesh() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Rumpf
	WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(0, 0, 0)),
		Vector3(FUSELAGE_RADIUS * 2.0, FUSELAGE_RADIUS * 1.8, FUSELAGE_LENGTH))
	# Nase
	WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(0, 0, -FUSELAGE_LENGTH * 0.55)),
		Vector3(0.9, 0.9, 1.2))
	# Tragfläche
	WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(0, 0.35, -0.3)),
		Vector3(WING_SPAN, 0.22, WING_CHORD))
	# Höhenleitwerk
	WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(0, 0.35, FUSELAGE_LENGTH * 0.45)),
		Vector3(TAIL_SPAN, 0.18, 0.9))
	# Seitenleitwerk
	WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(0, 1.0, FUSELAGE_LENGTH * 0.45)),
		Vector3(0.18, 1.5, 1.1))
	# Fahrwerk (nur sichtbar wenn ausgefahren — wir bauen es immer,
	# es ist Teil desselben Meshs und kostet nichts extra).
	# Hauptfahrwerk knapp HINTER dem Schwerpunkt (z = +0.3), Bugrad vorn.
	# Liegt es vor dem Schwerpunkt, kippt der Vogel auf den Rumpfschwanz
	# und steht mit ~8° Nase-hoch — der Startlauf schafft dann kein Tempo.
	for x in [-1.4, 1.4]:
		WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(x, -GEAR_HEIGHT * 0.6, 0.3)),
			Vector3(0.25, GEAR_HEIGHT, 0.25))
	WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(0, -GEAR_HEIGHT * 0.6, -FUSELAGE_LENGTH * 0.4)),
		Vector3(0.22, GEAR_HEIGHT, 0.22))
	_model_visual = MeshInstance3D.new()
	_model_visual.name = "AircraftExterior"
	_model_visual.mesh = st.commit()
	_model_visual.material_override = MatLib.get_mat("poi_white")
	_model_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_model_visual)


func _build_colliders() -> void:
	_box_col(Vector3.ZERO, Vector3(FUSELAGE_RADIUS * 2.0, FUSELAGE_RADIUS * 1.8, FUSELAGE_LENGTH))
	_box_col(Vector3(0, 0.35, -0.3), Vector3(WING_SPAN, 0.3, WING_CHORD))
	_box_col(Vector3(0, 0.7, FUSELAGE_LENGTH * 0.45), Vector3(TAIL_SPAN, 1.4, 1.1))
	# Fahrwerk als KUGELN (punktförmiger Kontakt), nicht als Boxen.
	# Boxen erzeugen Flächenkontakte mit 4+ Stützpunkten — der Solver
	# projiziert dann JEDES Nickmoment weg (angvel bleibt 0, kein Abheben).
	# Drei Punkte (2 Haupt + 1 Bug) erlauben Rotation um die Hauptachse.
	var wr := 0.18
	var wy := -GEAR_HEIGHT - 0.1 + wr
	_sphere_col(Vector3(-1.4, wy, 0.3), wr)
	_sphere_col(Vector3(1.4, wy, 0.3), wr)
	_sphere_col(Vector3(0, wy, -FUSELAGE_LENGTH * 0.4), wr)


func _box_col(at: Vector3, size: Vector3) -> void:
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	col.shape = bs
	col.position = at
	add_child(col)   # direkt am Body (Phase-12-Lehre)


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


## Prozeduraler Kleinflugzeug-Steuerstand, ohne zusätzliche Drittanbieter-Assets.
func _build_cockpit() -> void:
	_cockpit_root = Node3D.new()
	_cockpit_root.name = "AircraftCockpit"
	_cockpit_root.visible = false
	add_child(_cockpit_root)
	var dark := MatLib.get_mat("gunmetal")
	var trim := MatLib.get_mat("poi_blue")
	var panel := MeshInstance3D.new()
	panel.name = "InstrumentPanel"
	var panel_mesh := BoxMesh.new()
	panel_mesh.size = Vector3(1.3, 0.3, 0.18)
	panel.mesh = panel_mesh
	panel.position = Vector3(0.0, 0.08, -2.12)
	panel.material_override = dark
	panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cockpit_root.add_child(panel)
	for index in 3:
		var instrument := MeshInstance3D.new()
		instrument.name = "FlightInstrument%d" % index
		var face := CylinderMesh.new()
		face.top_radius = 0.105
		face.bottom_radius = 0.105
		face.height = 0.035
		face.radial_segments = 16
		instrument.mesh = face
		instrument.rotation.x = PI * 0.5
		instrument.position = Vector3(-0.4 + float(index) * 0.4, 0.12, -2.215)
		instrument.material_override = trim
		instrument.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_cockpit_root.add_child(instrument)
	var yoke := MeshInstance3D.new()
	yoke.name = "ControlYoke"
	var yoke_rim := TorusMesh.new()
	yoke_rim.inner_radius = 0.19
	yoke_rim.outer_radius = 0.23
	yoke.mesh = yoke_rim
	yoke.rotation.x = PI * 0.5
	yoke.position = Vector3(0.0, 0.02, -1.78)
	yoke.material_override = dark
	yoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cockpit_root.add_child(yoke)
	var column := MeshInstance3D.new()
	column.name = "YokeColumn"
	var column_mesh := BoxMesh.new()
	column_mesh.size = Vector3(0.07, 0.07, 0.38)
	column.mesh = column_mesh
	column.position = Vector3(0.0, -0.12, -1.98)
	column.material_override = dark
	_cockpit_root.add_child(column)
	var ledge := MeshInstance3D.new()
	ledge.name = "CockpitCoaming"
	var ledge_mesh := BoxMesh.new()
	ledge_mesh.size = Vector3(1.35, 0.11, 0.16)
	ledge.mesh = ledge_mesh
	ledge.position = Vector3(0.0, 0.34, -2.16)
	ledge.material_override = dark
	_cockpit_root.add_child(ledge)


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

	# --- 1) Aerodynamik aus EINER Quelle ---
	var f := FlightLib.forces(xf.basis, v, _throttle if drive_mode == DriveMode.PLAYER else 0.0)
	_last_aoa = f["aoa"]
	state.apply_central_force(f["lift"])
	# Widerstand HINTER dem Schwerpunkt -> richtet sich selbst aus.
	state.apply_force(f["drag"], f["drag_offset"])
	state.apply_central_force(f["thrust"])
	state.apply_torque(-state.angular_velocity * FlightLib.ANGULAR_DAMP)

	# --- 2) Steuerung (Bodenkontakt kommt aus _physics_process,
	#         denn in _integrate_forces ist der Space gelockt) ---
	if drive_mode == DriveMode.PLAYER and _driver != null:
		_read_input()
		var eff := FlightLib.control_effect(f["forward_speed"])
		# Nicken: S = Nase hoch (Stick-Logik wie in der Flug-Recherche).
		# Am Boden Heckfreiheit begrenzen: über ~12° würde der Rumpf-
		# schwanz aufsetzen und der Vogel in den Stall überdrehen. Ein
		# echtes Flugzeug rotiert auch nur bis zum Hecksporn-Winkel.
		var pitch_tq := _pitch_in * FlightLib.PITCH_TORQUE * eff
		# Heckfreiheit: solange der Vogel niedrig ist, Nase nur bis ~12°.
		# Darüber würde der Rumpfschwanz in den Boden graben und der
		# Solver schleudert ihn weg (Penetrations-Explosion). Erst ab
		# sicherer Höhe volle Nick-Autorität — wie ein echter Abflug.
		var pitch_ang := asin(clampf(-xf.basis.z.y, -1.0, 1.0))
		if _height_cache < 4.0 and _pitch_in > 0.0 and pitch_ang > deg_to_rad(12.0):
			pitch_tq = 0.0
		state.apply_torque(xf.basis.x * pitch_tq)
		state.apply_torque(-xf.basis.z * (_roll_in * FlightLib.ROLL_TORQUE * eff))
		state.apply_torque(xf.basis.y * (_yaw_in * FlightLib.YAW_TORQUE * eff))
		if _on_ground:
			# Bugrad lenkt am Boden mit dem Seitenruder.
			state.apply_torque(Vector3.UP * (_yaw_in * FlightLib.YAW_TORQUE * 0.6))
			# Rollreibung, damit der Vogel nicht ewig rollt.
			var hv := Vector3(v.x, 0.0, v.z)
			state.apply_central_force(-hv * mass * FlightLib.ROLL_FRICTION)

	# --- 3) Tempo-Deckel (Solver-Stabilität) ---
	if _last_speed > FlightLib.MAX_SPEED:
		state.linear_velocity = v.normalized() * FlightLib.MAX_SPEED


## Bodenkontakt, Landung und Aufschlag-Prüfung. MUSS in
## _physics_process liegen: in _integrate_forces ist der Space gelockt
## und jeder Raycast würde fehlschlagen. EINE Abfrage statt vier Rad-Rays.
func _physics_process(_delta: float) -> void:
	if _crashed:
		return
	# Phase 87 (Audio): Propeller läuft, solange der Pilot drin sitzt.
	if _audio != null:
		var on := drive_mode == DriveMode.PLAYER and _driver != null
		_audio.tick(_delta, on, clampf(0.3 + 0.7 * _throttle, 0.0, 1.0), 0.35 + 0.65 * _throttle)
	_ground_ray.from = global_position
	_ground_ray.to = global_position + Vector3.DOWN * (GEAR_HEIGHT + 0.35)
	var hit := get_world_3d().direct_space_state.intersect_ray(_ground_ray)
	_on_ground = not hit.is_empty()
	# Höhe für Absprung-Entscheidung gleich mitnehmen (eine Abfrage).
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
		if not FlightLib.landing_is_safe(_last_sink, gear_down):
			_crash(_last_sink)
	elif not _on_ground:
		_was_airborne = true


func _read_input() -> void:
	if Game.input_blocked():
		_pitch_in = 0.0
		_roll_in = 0.0
		_yaw_in = 0.0
		return
	# Gas: Shift hoch, Strg runter (crouch ist am Boden belegt, im
	# Flugzeug ist der Spieler deaktiviert — kein Konflikt).
	if Input.is_action_pressed("sprint"):
		_throttle = clampf(_throttle + 0.55 * get_physics_process_delta_time(), 0.0, 1.0)
	if Input.is_action_pressed("crouch"):
		_throttle = clampf(_throttle - 0.55 * get_physics_process_delta_time(), 0.0, 1.0)
	var mv := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	_roll_in = mv.x
	_pitch_in = mv.y      # W = -1 -> Nase runter, S = +1 -> Nase hoch
	_yaw_in = 0.0
	if Input.is_action_pressed("cover"):
		_yaw_in = -1.0    # Q = Seitenruder links (im Flug, nicht in Deckung)
	if Input.is_action_pressed("target_switch"):
		_yaw_in = 1.0     # X = Seitenruder rechts


func _on_body_entered(body: Node) -> void:
	if _crashed or drive_mode != DriveMode.PLAYER:
		return
	# Frontalaufschlag in ein Gebäude/ein Fahrzeug = Crash.
	if _last_speed > FlightLib.CRASH_SPEED and not _on_ground:
		if body is StaticBody3D or body is Destructible:
			# Signal kommt aus dem Query-Flush: Crash erst im nächsten
			# Physik-Frame ausführen (Gore.explode raycastet selbst).
			_pending_crash = _last_speed


func _crash(speed: float) -> void:
	if _crashed:
		return
	_crashed = true
	crashed.emit(speed)
	if _audio != null:
		_audio.stop_all()   # Phase 87: Propeller verstummt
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
		Game.show_hint("Bruchlandung — das war's mit dem Vogel", 3.0)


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
	# GTA5: beim Einsteigen in ein Flugzeug bekommt man einen Schirm.
	if p.get_parachute() != null and not p.get_parachute().has_chute:
		p.get_parachute().has_chute = true
		_chute_given = true
	Game.show_hint("Flugzeug: Shift/Strg Gas | W/S Nicken | A/D Rollen | Q/X Gieren | RS Blick | V Kamera | L Fahrwerk | E raus", 5.0)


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
	# Frische Höhe (einmaliges Ereignis, _process ist nicht Space-gelockt).
	var height := _height_at(global_position)
	var side := global_transform.basis.x * EXIT_SIDE
	var exit_pos: Vector3
	if height > BAIL_MIN_HEIGHT:
		# Absprung: UNTER dem Vogel fallen lassen. Sonst steht der Spieler
		# auf der Flügeloberfläche (is_on_floor) und landet sofort.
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


## Gecachte Höhe aus _physics_process — kein Raycast aus _process heraus.
func get_height_above_ground() -> float:
	return _height_cache


## Frische Boden-Höhe an einem Punkt (nur für einmalige Ereignisse wie
## den Absprung — nicht pro Frame). _process/_physics_process erlaubt
## Raycasts, nur _integrate_forces nicht.
func _height_at(pos: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(pos, pos + Vector3.DOWN * 4000.0)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return pos.y
	return pos.y - (hit["position"] as Vector3).y


func _process(delta: float) -> void:
	if _camera_look != null:
		_camera_look.update(delta, drive_mode == DriveMode.PLAYER and _driver != null and not Game.input_blocked())
	if _driver == null or Game.input_blocked():
		return
	if Input.is_action_just_pressed("camera_toggle"):
		cycle_camera_view()
	if Input.is_action_just_pressed("interact"):
		_exit()
	elif Input.is_action_just_pressed("landing_gear"):
		toggle_gear()


func toggle_gear() -> void:
	if _on_ground:
		Game.show_hint("Fahrwerk lässt sich am Boden nicht einfahren", 1.6)
		return
	gear_down = not gear_down
	Game.show_hint("Fahrwerk %s" % ("ausgefahren" if gear_down else "eingefahren"), 1.2)


func is_driven() -> bool:
	return _driver != null


func is_crashed() -> bool:
	return _crashed


func get_throttle() -> float:
	return _throttle


func set_throttle(v: float) -> void:
	_throttle = clampf(v, 0.0, 1.0)


func get_aoa() -> float:
	return _last_aoa


func is_stalled() -> bool:
	return FlightLib.is_stalled(_last_aoa)


func get_airspeed_kmh() -> float:
	return FlightLib.airspeed_kmh(global_transform.basis, linear_velocity)


func get_altitude() -> float:
	return global_position.y


func get_interact_hint() -> String:
	if _crashed:
		return "Wrack"
	if _driver != null:
		return "[E] Aussteigen / abspringen"
	return "[E] Flugzeug besteigen"


func get_save_data() -> Dictionary:
	return {
		"id": plane_id,
		"pos": [global_position.x, global_position.y, global_position.z],
		"gear": gear_down,
		"crashed": _crashed,
	}


func apply_save_data(d: Dictionary) -> void:
	gear_down = bool(d.get("gear", true))
	_crashed = bool(d.get("crashed", false))
