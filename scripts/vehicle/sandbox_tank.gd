class_name SandboxTank
extends RigidBody3D
## ============================================================
## SandboxTank — Rhino-Panzer (Phase 22)
## ------------------------------------------------------------
## GTA5-Rhino (IGN/GTABase/Orcz): langsam, extrem robust, 120-mm-
## Kanone mit Explosivgeschoss, Ketten zermalmen Autos, Turm folgt
## der Kamera. RigidBody3D mit Kraft-Antrieb + Gier-Torque (auch
## Standdrehen), Bodenkontakt = Grip. Kugelschutz 95 %, Explosionen
## voll → 2–4 Treffer. Granate = Raycast-Flug (TankShell).
## Muster: kidscancode/topdown_tanks (MIT, Turm-Idee) — eigener Code.
## ------------------------------------------------------------
## PERFORMANCE: 1 RigidBody, ~4 Draw Calls (Wanne+Ketten gemergt,
## Turm, Rohr), 1 Box-Collider. Keine VehicleWheels, keine Partikel.
## ============================================================

const BARREL_LEN := 3.0
const HULL_SIZE := Vector3(3.4, 1.2, 6.2)
const CONTROLLER_LOOK_SPEED := 2.2
const CHASE_CAM_MOUNT_POSITION := Vector3(0, 5.4, 10.5)
const COCKPIT_EYE_POSITION := Vector3(0.0, 1.08, -0.78)

var tank_id: String = ""
var health: float = TankLib.TANK_HEALTH
var _driver: PlayerController = null
var _camera: Camera3D = null
var _turret: Node3D = null
var _hull_visual: MeshInstance3D = null
var _cockpit_root: Node3D = null
var _camera_view: int = 0 # 0 = chase, 1 = crew compartment
var _barrel: Node3D = null
var _reload: float = 0.0
var _last_speed: float = 0.0
var _throttle: float = 0.0
var _steer: float = 0.0
var _destroyed: bool = false
var _shells_fired: int = 0
var _cam_mount: Node3D = null
var _cam_yaw: float = 0.0
var _cam_pitch: float = -0.22
# Phase 87 (Audio): Ketten-/Motorlauf.
var _audio: VehicleAudio = null


func _init() -> void:
	mass = TankLib.TANK_MASS
	collision_layer = 16
	# OHNE 8 (NPCs): Fußgänger werden von der Crush-Zone geplättet,
	# nicht physikalisch eingeklemmt (kinematic Kapsel + 12 t Box
	# erzeugte sonst Depenetrations-Spikes bis 500 m/s).
	collision_mask = 1 | 4 | 16
	can_sleep = false
	contact_monitor = true
	max_contacts_reported = 4
	continuous_cd = true
	linear_damp = 0.4
	angular_damp = 2.0


func _ready() -> void:
	add_to_group("vehicle")
	add_to_group("tank")
	# Ketten gleiten längs (Reibung 0), Seitenhalt kommt aus der
	# Kraft-Regelung unten — sonst sperrt μ·N den 12-t-Kasten fest.
	var pm := PhysicsMaterial.new()
	pm.friction = 0.0
	pm.bounce = 0.0
	physics_material_override = pm
	_build_model()
	body_entered.connect(_on_body_entered)
	_audio = VehicleAudio.new(self, "engine_car")   # Phase 87 (Audio)
	_audio.base_pitch = 0.62
	_audio.max_distance = 90.0
	# Crush-Zone für Fußgänger (Area statt Körperkontakt — siehe _init).
	var zone := Area3D.new()
	zone.name = "CrushZone"
	zone.collision_layer = 0
	zone.collision_mask = 8
	zone.monitorable = false
	var zs := BoxShape3D.new()
	zs.size = Vector3(4.2, 1.8, 6.6)
	var zc := CollisionShape3D.new()
	zc.shape = zs
	zc.position = Vector3(0, 0.9, 0)
	zone.add_child(zc)
	add_child(zone)
	zone.body_entered.connect(_on_crush_zone_body)


func _build_model() -> void:
	# Wanne + Ketten in EINEM Mesh (police-Material, dunkel).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(0, 0.7, 0)), HULL_SIZE)
	WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(-1.7, 0.35, 0)), Vector3(0.7, 0.9, 6.4))
	WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(1.7, 0.35, 0)), Vector3(0.7, 0.9, 6.4))
	_hull_visual = MeshInstance3D.new()
	_hull_visual.name = "TankExteriorHull"
	_hull_visual.mesh = st.commit()
	_hull_visual.material_override = MatLib.get_mat("police")
	_hull_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_hull_visual)
	# Kollision: EINE Box direkt am Body.
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(4.0, 1.6, 6.4)
	col.shape = bs
	col.position = Vector3(0, 0.8, 0)
	add_child(col)
	# Turm (dreht) + Rohr (nickt).
	_turret = Node3D.new()
	_turret.name = "Turret"
	_turret.position = Vector3(0, 1.5, 0.2)
	add_child(_turret)
	var tst := SurfaceTool.new()
	tst.begin(Mesh.PRIMITIVE_TRIANGLES)
	WorldStreamer._append_box(tst, Transform3D(Basis(), Vector3(0, 0.25, 0)), Vector3(2.0, 0.7, 2.4))
	var tm := MeshInstance3D.new()
	tm.mesh = tst.commit()
	tm.material_override = MatLib.get_mat("gunmetal")
	tm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_turret.add_child(tm)
	_barrel = Node3D.new()
	_barrel.name = "Barrel"
	_barrel.position = Vector3(0, 0.35, -1.0)
	_turret.add_child(_barrel)
	var bm := CylinderMesh.new()
	bm.top_radius = 0.12
	bm.bottom_radius = 0.16
	bm.height = BARREL_LEN
	bm.radial_segments = 8
	var bmi := MeshInstance3D.new()
	bmi.mesh = bm
	bmi.rotation.x = PI * 0.5
	bmi.position = Vector3(0, 0, -BARREL_LEN * 0.5)
	bmi.material_override = MatLib.get_mat("gunmetal")
	bmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_barrel.add_child(bmi)
	# Verfolger-Kamera auf Maus-Mount (Maus zielt, Turm folgt — Rhino).
	_cam_mount = Node3D.new()
	_cam_mount.position = CHASE_CAM_MOUNT_POSITION
	add_child(_cam_mount)
	_camera = Camera3D.new()
	_camera.fov = 78.0
	_camera.near = 0.1
	_camera.far = 700.0
	_camera.rotation.x = _cam_pitch
	_cam_mount.add_child(_camera)
	_build_crew_compartment()
	_apply_camera_view()


func _build_crew_compartment() -> void:
	_cockpit_root = Node3D.new()
	_cockpit_root.name = "CrewCompartment"
	_cockpit_root.visible = false
	add_child(_cockpit_root)
	var dark := MatLib.get_mat("gunmetal")
	var sight := StandardMaterial3D.new()
	sight.albedo_color = Color(0.05, 0.14, 0.16)
	sight.emission_enabled = true
	sight.emission = Color(0.02, 0.2, 0.22)
	_add_tank_cab_box("CabinFloor", Vector3(2.5, 0.12, 4.0), Vector3(0, 0.42, 0.1), dark)
	_add_tank_cab_box("DriverSeat", Vector3(0.72, 0.7, 0.25), Vector3(0, 0.63, 0.25), dark)
	_add_tank_cab_box("OpticsPanel", Vector3(1.0, 0.25, 0.18), Vector3(0, 0.78, -1.55), dark)
	_add_tank_cab_box("PeriscopeSight", Vector3(0.42, 0.12, 0.025), Vector3(0, 0.82, -1.66), sight)
	_add_tank_cab_box("LeftDriveGrip", Vector3(0.08, 0.36, 0.08), Vector3(-0.42, 0.78, -0.5), dark)
	_add_tank_cab_box("RightDriveGrip", Vector3(0.08, 0.36, 0.08), Vector3(0.42, 0.78, -0.5), dark)
	_add_tank_cab_box("VisionSlit", Vector3(1.45, 0.1, 0.08), Vector3(0, 1.28, -2.15), dark)


func _add_tank_cab_box(node_name: String, size: Vector3, at: Vector3, material: Material) -> void:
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
	if _hull_visual != null:
		_hull_visual.visible = not cockpit
	if _turret != null:
		_turret.visible = not cockpit
	if _cockpit_root != null:
		_cockpit_root.visible = cockpit
	if _cam_mount != null:
		_cam_mount.position = COCKPIT_EYE_POSITION if cockpit else CHASE_CAM_MOUNT_POSITION
	if _camera != null:
		_camera.position = Vector3.ZERO
		_camera.fov = 72.0 if cockpit else 78.0
		_camera.rotation.x = _cam_pitch


func cycle_camera_view() -> int:
	if _driver == null or _destroyed:
		return _camera_view
	_camera_view = 1 - _camera_view
	_apply_camera_view()
	return _camera_view


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if _destroyed:
		return
	var hv := Vector3(state.linear_velocity.x, 0.0, state.linear_velocity.z)
	_last_speed = hv.length()
	var grounded := state.get_contact_count() > 0
	# Eingabe.
	if _driver != null and not Game.input_blocked():
		var iv := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		_throttle = -iv.y
		_steer = iv.x
	else:
		_throttle = 0.0
		_steer = 0.0
	var fwd := -state.transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	# Antrieb (Kraft, Tempo-Deckel nur unter Gas — Ausrollen bremst nicht).
	if absf(_throttle) > 0.01:
		state.apply_central_force(fwd * (_throttle * TankLib.ENGINE_FORCE))
		var cap := TankLib.MAX_SPEED if _throttle >= 0.0 else TankLib.REVERSE_SPEED
		if _last_speed > cap:
			var capped := hv.normalized() * cap
			state.linear_velocity = Vector3(capped.x, state.linear_velocity.y, capped.z)
	# Gier (Standdrehen langsamer als Fahrt-Drehen).
	if absf(_steer) > 0.01:
		var factor := 0.45 + 0.55 * clampf(_last_speed / TankLib.MAX_SPEED, 0.0, 1.0)
		state.apply_torque(Vector3.UP * (-_steer * TankLib.TURN_TORQUE * factor))
	# Seitenhalt der Ketten: Queranteil der Fahrt aktiv wegregeln
	# (längs gleitet der Panzer frei, quer packt die Kette).
	if grounded:
		var right := state.transform.basis.x
		var lat := hv.dot(right)
		state.apply_central_force(-right * (lat * mass * 3.0))


func _process(delta: float) -> void:
	_reload = maxf(0.0, _reload - delta)
	# Phase 87 (Audio): Motor läuft, solange der Fahrer drin sitzt.
	if _audio != null:
		var on := _driver != null and not _destroyed
		_audio.tick(delta, on, VehicleAudio.car_rpm(_last_speed, _throttle if on else 0.0),
			(0.5 + 0.5 * absf(_throttle)) if on else 0.0)
	if _driver == null or _destroyed:
		return
	if not Game.input_blocked():
		_apply_controller_camera_look(delta)
	_aim_turret()
	if Game.input_blocked():
		return
	if Input.is_action_just_pressed("camera_toggle"):
		var view := cycle_camera_view()
		Game.show_hint("Panzer-Crewraum" if view == 1 else "Verfolgerkamera", 1.2)
	if Input.is_action_just_pressed("interact"):
		_exit()
	elif Input.is_action_just_pressed("throw"):
		fire()


## Rechter Stick: dieselbe Kamera-/Turmsteuerung wie Maus-Look (nur beim Fahren).
func _apply_controller_camera_look(delta: float) -> void:
	var look := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	if look.length_squared() < 0.0001:
		return
	var look_speed := CONTROLLER_LOOK_SPEED * Game.controller_sensitivity
	_cam_yaw -= look.x * look_speed * delta
	var pitch_input := look.y
	if Game.invert_y:
		pitch_input = -pitch_input
	_cam_pitch = clampf(_cam_pitch - pitch_input * look_speed * delta, -0.9, 0.35)
	_cam_mount.rotation.y = _cam_yaw
	_camera.rotation.x = _cam_pitch


## Maus-Look bleibt parallel verfügbar; Maus und Stick nutzen dasselbe Ziel.
func _unhandled_input(event: InputEvent) -> void:
	if _driver == null or _destroyed or Game.input_blocked():
		return
	var mm := event as InputEventMouseMotion
	if mm == null:
		return
	_cam_yaw -= mm.relative.x * 0.0022
	_cam_pitch = clampf(_cam_pitch - mm.relative.y * 0.0022, -0.9, 0.35)
	_cam_mount.rotation.y = _cam_yaw
	_camera.rotation.x = _cam_pitch


## Turm yaw + Rohr pitch folgen der Kamera (GTA-Rhino-Rezept).
## Konvergenz: Rohr zielt auf den Punkt, den die Kamera auf 80 m
## anvisiert — so trifft die Granate, wo das Fadenkreuz zeigt.
func _aim_turret() -> void:
	if _camera == null or _turret == null:
		return
	var cam_fwd := -_camera.global_transform.basis.z
	var aim_point := _camera.global_position + cam_fwd * 80.0
	var dir := (aim_point - _barrel.global_position).normalized()
	var local := global_transform.basis.inverse() * dir
	var yaw := atan2(-local.x, -local.z)
	_turret.rotation.y = yaw
	var pitch := clampf(asin(clampf(dir.y, -1.0, 1.0)), -0.5, 0.2)
	_barrel.rotation.x = pitch


## Test-Hook: Kamera-Winkel setzen und Turm sofort ausrichten.
func aim_for_test(yaw: float, pitch: float) -> void:
	_cam_yaw = yaw
	_cam_pitch = clampf(pitch, -0.9, 0.35)
	if _cam_mount != null:
		_cam_mount.rotation.y = _cam_yaw
	if _camera != null:
		_camera.rotation.x = _cam_pitch
	_aim_turret()


## Kanone abfeuern (LMB). Liefert false wenn am Nachladen.
func fire() -> bool:
	if _destroyed or _reload > 0.0 or _driver == null:
		return false
	var muzzle := _barrel.global_transform.origin + _barrel.global_transform.basis * Vector3(0, 0, -BARREL_LEN)
	var dir := -_barrel.global_transform.basis.z
	var shell := TankShell.new()
	shell.velocity = dir * TankLib.SHELL_SPEED
	shell.exclude = [get_rid()]
	var host := get_tree().current_scene
	if host == null:
		host = get_parent()
	host.add_child(shell)
	shell.global_position = muzzle
	_reload = TankLib.RELOAD_TIME
	_shells_fired += 1
	Game.add_shake(0.35)
	return true


func _on_body_entered(body: Node) -> void:
	if _destroyed or _driver == null:
		return
	# Ketten zermalmen leichtere Fahrzeuge: Impuls + Brand.
	if body is RigidBody3D and body != self:
		var rb := body as RigidBody3D
		if TankLib.can_crush(rb.mass, _last_speed):
			var dir := (rb.global_position - global_position).normalized()
			rb.apply_central_impulse(TankLib.crush_impulse(rb.mass, _last_speed, dir))
			if rb is SandboxVehicle or rb is SandboxBoat:
				_ignite(rb)
			Game.add_shake(0.3)


## Fußgänger in der Crush-Zone: plätten statt einklemmen (GTA-Rhino).
func _on_crush_zone_body(body: Node) -> void:
	if _destroyed or _driver == null:
		return
	if _last_speed >= TankLib.CRUSH_MIN_SPEED and body.has_method("apply_damage"):
		var dir := (body as Node3D).global_position - global_position
		NpcDummy.attacker_is_player = true   # Phase 71: Panzer wird vom Spieler gefahren
		body.call("apply_damage", 90.0, global_position, dir.normalized(), "ram", true)
		NpcDummy.attacker_is_player = false


## Opfer entzündet sich (Kind-Feuer wandert mit, Generation 1).
func _ignite(victim: Node3D) -> void:
	for ch in victim.get_children():
		if ch is SandboxFire:
			return
	var f := SandboxFire.new()
	f.generation = 1
	f.burn_out = FireLib.VEHICLE_BURNOUT
	victim.add_child(f)
	f.position = Vector3(0, 0.8, 0)


# ------------------------------------------------------------
# Schaden / Ein-/Ausstieg
# ------------------------------------------------------------

func apply_damage(amount: float, _hit_pos: Vector3, _dir: Vector3, type: String = "bullet", _can_dismember: bool = false) -> void:
	if _destroyed:
		return
	health -= TankLib.damage_after_armor(amount, type)
	if health <= 0.0:
		_destroyed = true
		if _driver != null:
			_exit()
		Gore.explode(global_position, 6.0, 60.0, 80.0)
		queue_free()


func on_interact(player: Node) -> void:
	if _driver != null or _destroyed:
		return
	var p := player as PlayerController
	if p == null:
		return
	_driver = p
	_camera_view = 0
	_cam_yaw = 0.0
	_cam_pitch = -0.22
	_cam_mount.rotation.y = 0.0
	_camera.rotation.x = _cam_pitch
	_apply_camera_view()
	p.process_mode = Node.PROCESS_MODE_DISABLED
	p.visible = false
	_camera.make_current()
	Game.show_hint("Panzer: WASD/LS fahren | Maus/RS zielen | LMB/RT Kanone | V Kamera | E aussteigen", 4.0)


func _exit() -> void:
	if _driver == null:
		return
	var p := _driver
	_driver = null
	_camera_view = 0
	_apply_camera_view()
	p.process_mode = Node.PROCESS_MODE_INHERIT
	p.visible = true
	p.global_position = global_position + global_transform.basis.x * 3.0 + Vector3.UP * 1.0
	p.get_camera().make_current()
	Game.show_hint("Ausgestiegen", 1.2)


# ------------------------------------------------------------
# Test-/Status-Getter + Save
# ------------------------------------------------------------

func is_driven() -> bool:
	return _driver != null


func _exit_tree() -> void:
	if _audio != null:
		_audio.stop_all()


func get_speed() -> float:
	return _last_speed


func get_health() -> float:
	return health


func get_reload() -> float:
	return _reload


func get_turret_yaw() -> float:
	if _turret != null:
		return _turret.rotation.y
	return 0.0


func get_shells_fired() -> int:
	return _shells_fired


func get_interact_hint() -> String:
	if _driver != null:
		return "[E] Aussteigen"
	return "[E] Panzer besteigen"


func get_save_data() -> Dictionary:
	return {"id": tank_id, "pos": global_position, "rot": global_rotation.y, "health": health}


func apply_save_data(data: Dictionary) -> void:
	if data.is_empty():
		return
	tank_id = str(data.get("id", tank_id))
	global_position = data.get("pos", global_position)
	rotation.y = float(data.get("rot", 0.0))
	health = float(data.get("health", health))
