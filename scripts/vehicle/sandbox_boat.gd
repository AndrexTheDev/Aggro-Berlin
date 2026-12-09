class_name SandboxBoat
extends RigidBody3D
## ============================================================
## SandboxBoat — Motorboot auf Spree/Kanal/Seen (Phase 13)
## ------------------------------------------------------------
## Auftrieb: vier Pontons als Kugelkalotten, Formel und Phasenordnung
## aus NikBellini/godot-ocean-packages (MIT):
##   volume = PI/3 · h² · (3r − h),  Kraft = Volumen · 9810 N/m³
## Kraft greift AM PONTON an -> das Boot rollt und stampft von selbst.
## Reihenfolge in _integrate_forces: Auftrieb -> Steuerung -> Antrieb,
## alles auf demselben PhysicsDirectBodyState3D.
## ------------------------------------------------------------
## Wellen kommen aus WaterLib — dieselbe Funktion wie im Shader,
## das Boot sitzt also auf der Fläche, die man sieht.
## ------------------------------------------------------------
## Berliner Regeln (BinSchStrO, siehe docs/PHASE13_RESEARCH.md):
##  * 10 km/h auf Spree/Kanal, 25 km/h in der Müggelspree-Fahrrinne
##  * bis 15 PS ohne Schein, darüber nur mit Charterbescheinigung
##  * 22–5 Uhr Verbrenner-Verbot auf den Seen
##  * Ausflugsschiffe haben Vorfahrt
## ------------------------------------------------------------
## PERFORMANCE: 1 Rumpf-Mesh + 1 Aufbau-Mesh (gemergt), 1 Box-Collider,
## 4 Pontons als reine Rechengrößen (keine Nodes, keine Shapes).
## ============================================================

signal boat_fined(amount: int, reason: String)

enum DriveMode { PLAYER, FERRY, MOORED }

const HULL_LENGTH := 6.4
const HULL_BEAM := 2.3
const HULL_HEIGHT := 1.1
const PONTOON_RADIUS := 0.62
## Schwerere Schiffe brauchen größere Pontons, sonst sinken sie:
## 4 Kugeln müssen das Gewicht tragen (Vollvolumen · 9810 N/m³).
var pontoon_radius: float = PONTOON_RADIUS
const BOAT_MASS := 780.0
const THRUST_15PS := 2600.0
const THRUST_40PS := 6400.0
const RUDDER_TORQUE := 2600.0
const WATER_DRAG := 2.4
const ANGULAR_DRAG := 3.2
const MAX_SPEED := 9.0
## So oft darf pro Fahrt ein Bußgeld kommen (nicht spammen).
const FINE_COOLDOWN := 12.0
const FINE_SPEED := 120
const FINE_RIGHT_OF_WAY := 250

var drive_mode: DriveMode = DriveMode.MOORED
var motor_ps: int = 15
var boat_id: String = ""
var boat_name: String = "Spree-Scholle"
## Phase 22: Bewaffnete Variante (Weaponized-Dinghy-Rezept) — Bug-MG,
## identische Fahrleistung, Überhitzung nach Dauerfeuer (BoatGunLib).
var armed: bool = false
var _gun: Node3D = null
var _gun_heat: float = 0.0
var _gun_lock: float = 0.0
var _gun_clock: float = 0.0
var _gun_shots: int = 0

var _driver: PlayerController = null
var _throttle: float = 0.0
var _rudder: float = 0.0
var _fine_timer: float = 0.0
var _pontoons: Array[Vector3] = []
var _mesh_root: Node3D = null
var _camera: Camera3D = null
var _helm: Node3D = null
var _camera_look: VehicleCameraLook = null
var _cockpit_root: Node3D = null
var _camera_view: int = 0 # 0 = helm/cockpit (legacy default), 1 = chase
const CHASE_CAMERA_POSITION := Vector3(0.0, 3.8, 9.5)
var _submerged: int = 0
var _last_speed: float = 0.0
var _warned_channel: bool = false
# Phase 87 (Audio): Motor (Fähren ohne Vorrang im Loop-Budget).
var _audio: VehicleAudio = null
var _audio_timer: float = 0.0
var _audio_near: bool = false
## Für Tests/Doku: letzter Grund, warum ein Bußgeld kam.
var last_fine_reason: String = ""


func _init() -> void:
	mass = BOAT_MASS
	collision_layer = 16      # vehicle
	collision_mask = 1 | 4 | 8 | 16
	linear_damp = 0.0         # Widerstand machen wir selbst (Wasser)
	angular_damp = 0.0
	can_sleep = false         # Wellen sollen weiter wirken
	contact_monitor = true
	max_contacts_reported = 4
	# Vier Pontons: Bug links/rechts, Heck links/rechts.
	var hl := HULL_LENGTH * 0.42
	var hb := HULL_BEAM * 0.42
	_pontoons = [
		# Pontons nahe der Rumpfmitte: sonst schwebt das Boot über dem
		# Wasser statt einzutauchen (origin = Spiegel + r − h).
		Vector3(-hb, -HULL_HEIGHT * 0.05, -hl),
		Vector3(hb, -HULL_HEIGHT * 0.05, -hl),
		Vector3(-hb, -HULL_HEIGHT * 0.05, hl),
		Vector3(hb, -HULL_HEIGHT * 0.05, hl),
	]


func _ready() -> void:
	add_to_group("boat")
	add_to_group("interactable_boat")
	_build_model()
	body_entered.connect(_on_body_entered)
	_audio = VehicleAudio.new(self, "engine_boat")   # Phase 87 (Audio)
	_audio.max_distance = 90.0


# ------------------------------------------------------------
# Modell (alles Code, 2 Meshes, geteilte Materialien)
# ------------------------------------------------------------

func _build_model() -> void:
	_mesh_root = Node3D.new()
	_mesh_root.name = "Model"
	add_child(_mesh_root)
	# Phase 52: echter CC0-Modelle-Rumpf (Kenney Watercraft Kit, eingebettete
	# Textur) statt Box-Segmenten. Fallback: prozedurale Boxen.
	var boat: Dictionary = SkinLib.get_vehicle_skin("boat_speed") if has_node("/root/SkinLib") else {}
	if not boat.is_empty():
		var hull := MeshInstance3D.new()
		hull.mesh = boat["mesh"]
		_mesh_root.add_child(hull)
	else:
		var hull_st := SurfaceTool.new()
		hull_st.begin(Mesh.PRIMITIVE_TRIANGLES)
		WorldStreamer._append_box(hull_st, Transform3D(Basis(), Vector3(0, 0, 0.4)), Vector3(HULL_BEAM, HULL_HEIGHT, HULL_LENGTH * 0.75))
		WorldStreamer._append_box(hull_st, Transform3D(Basis(), Vector3(0, 0.05, -HULL_LENGTH * 0.42)), Vector3(HULL_BEAM * 0.55, HULL_HEIGHT * 0.85, HULL_LENGTH * 0.22))
		var hull := MeshInstance3D.new()
		hull.mesh = hull_st.commit()
		hull.material_override = MatLib.get_mat("hull")
		_mesh_root.add_child(hull)
		var deck_st := SurfaceTool.new()
		deck_st.begin(Mesh.PRIMITIVE_TRIANGLES)
		WorldStreamer._append_box(deck_st, Transform3D(Basis(), Vector3(0, HULL_HEIGHT * 0.5, 0.3)), Vector3(HULL_BEAM * 0.92, 0.12, HULL_LENGTH * 0.7))
		WorldStreamer._append_box(deck_st, Transform3D(Basis(), Vector3(0, HULL_HEIGHT * 0.5 + 0.55, 0.9)), Vector3(HULL_BEAM * 0.7, 1.0, 1.6))
		WorldStreamer._append_box(deck_st, Transform3D(Basis(), Vector3(-HULL_BEAM * 0.46, HULL_HEIGHT * 0.5 + 0.35, 0.3)), Vector3(0.08, 0.6, HULL_LENGTH * 0.7))
		WorldStreamer._append_box(deck_st, Transform3D(Basis(), Vector3(HULL_BEAM * 0.46, HULL_HEIGHT * 0.5 + 0.35, 0.3)), Vector3(0.08, 0.6, HULL_LENGTH * 0.7))
		var deck := MeshInstance3D.new()
		deck.mesh = deck_st.commit()
		deck.material_override = MatLib.get_mat("deck")
		_mesh_root.add_child(deck)
	# Kollision: EINE Box, direkt am Body (Phase-12-Lehre).
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(HULL_BEAM, HULL_HEIGHT, HULL_LENGTH)
	col.shape = bs
	add_child(col)
	# Steuerstand-Kamera (nur aktiv, wenn jemand fährt).
	_helm = Node3D.new()
	_helm.position = Vector3(0, HULL_HEIGHT * 0.5 + 1.35, 0.6)
	add_child(_helm)
	_camera = Camera3D.new()
	_camera.fov = 78.0
	_camera.near = 0.08
	_camera.far = 700.0
	_helm.add_child(_camera)
	_camera_look = VehicleCameraLook.new()
	_camera_look.setup(_helm, _camera)
	_build_helm_cockpit()
	_apply_camera_view()
	if armed:
		_build_gun()


## Innenraum-Steuerstand für das Motorboot; vollständig prozedural, ohne neue Assets.
func _build_helm_cockpit() -> void:
	_cockpit_root = Node3D.new()
	_cockpit_root.name = "HelmCockpit"
	_helm.add_child(_cockpit_root)
	var dark := MatLib.get_mat("gunmetal")
	var trim := MatLib.get_mat("deck")
	var display := MatLib.get_mat("poi_blue")
	_add_helm_box("Dashboard", Vector3(1.25, 0.22, 0.34), Vector3(0, -0.72, -0.42), dark)
	_add_helm_box("InstrumentScreen", Vector3(0.34, 0.16, 0.025), Vector3(-0.28, -0.57, -0.58), display)
	_add_helm_box("ThrottleConsole", Vector3(0.22, 0.16, 0.32), Vector3(0.58, -0.77, -0.35), trim)
	_add_helm_box("ThrottleLever", Vector3(0.055, 0.28, 0.055), Vector3(0.58, -0.56, -0.39), dark)
	var wheel := MeshInstance3D.new()
	wheel.name = "HelmWheel"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.22
	torus.outer_radius = 0.255
	wheel.mesh = torus
	wheel.position = Vector3(0, -0.42, -0.33)
	wheel.rotation.x = PI * 0.5
	wheel.material_override = dark
	wheel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cockpit_root.add_child(wheel)
	for spoke_index in 3:
		var spoke := MeshInstance3D.new()
		spoke.name = "HelmSpoke%d" % spoke_index
		var spoke_mesh := BoxMesh.new()
		spoke_mesh.size = Vector3(0.035, 0.25, 0.035)
		spoke.mesh = spoke_mesh
		spoke.position = wheel.position
		spoke.rotation.z = TAU * float(spoke_index) / 3.0
		spoke.rotation.x = PI * 0.5
		spoke.material_override = dark
		_cockpit_root.add_child(spoke)


func _add_helm_box(node_name: String, size: Vector3, at: Vector3, material: Material) -> void:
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
	var cockpit := _camera_view == 0
	if _cockpit_root != null:
		_cockpit_root.visible = cockpit
	if _camera != null:
		_camera.position = Vector3.ZERO if cockpit else CHASE_CAMERA_POSITION
		_camera.rotation = Vector3.ZERO if cockpit else Vector3(deg_to_rad(-12.0), 0.0, 0.0)
	if _helm != null:
		_helm.rotation = Vector3.ZERO
	if _camera_look != null:
		_camera_look.setup(_helm, _camera)


func cycle_camera_view() -> int:
	if _driver == null:
		return _camera_view
	_camera_view = 1 - _camera_view
	_apply_camera_view()
	return _camera_view


## Phase 22: MG-Turm am Bug — Schild + Rohr in EINEM Mesh (1 Draw Call).
func _build_gun() -> void:
	if _gun != null:
		return
	_gun = Node3D.new()
	_gun.name = "BugMG"
	_gun.position = Vector3(0, HULL_HEIGHT * 0.5 + 0.45, -HULL_LENGTH * 0.30)
	add_child(_gun)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Abgeschirmter Turm (Weaponized-Dinghy-Optik) + Rohr nach -Z.
	WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(0, 0.1, 0.15)), Vector3(0.7, 0.5, 0.5))
	WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(0, 0.28, -0.1)), Vector3(0.5, 0.3, 0.35))
	WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(0, 0.28, -0.65)), Vector3(0.09, 0.09, 0.9))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = MatLib.get_mat("gunmetal")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_gun.add_child(mi)


# ------------------------------------------------------------
# Physik: Auftrieb -> Steuerung -> Antrieb
# ------------------------------------------------------------

func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	var delta := state.step
	var t := WaterLib.t
	var xf := state.transform
	_last_speed = state.linear_velocity.length()
	_fine_timer = maxf(0.0, _fine_timer - delta)
	_submerged = 0
	var xz := Vector2(xf.origin.x, xf.origin.z)
	var in_water := WaterLib.is_water(xz)

	# --- 1) Auftrieb an vier Pontons ---
	if in_water:
		for p in _pontoons:
			var world := xf * p
			# Punktgeschwindigkeit inkl. Rotation (Bug/Heck unterschiedlich).
			var offset := world - xf.origin
			var pv := state.linear_velocity + state.angular_velocity.cross(offset)
			var force := WaterLib.pontoon_force(world, pontoon_radius, pv, t)
			if force > 0.0:
				_submerged += 1
				state.apply_force(Vector3.UP * force, offset)
		# Horizontaler Widerstand + Winkel-Dämpfung (statt linear_damp).
		var hv := Vector3(state.linear_velocity.x, 0.0, state.linear_velocity.z)
		state.apply_central_force(-hv * WATER_DRAG * mass * 0.1)
		state.apply_torque(-state.angular_velocity * ANGULAR_DRAG * mass * 0.05)
		# Strömung schiebt das Boot flussabwärts.
		state.apply_central_force(WaterLib.current_at(xz) * mass * 0.35)
	else:
		# Auf Land: nichts tun (Godot-Gravitation zieht es auf den Boden).
		pass

	# --- 2) Steuerung ---
	if drive_mode == DriveMode.PLAYER and _driver != null:
		_read_player_input()
	elif drive_mode == DriveMode.FERRY:
		_throttle = 0.55
		_rudder = 0.0

	# --- 3) Antrieb (nur wenn Pontons im Wasser sind) ---
	if in_water and _submerged > 0 and absf(_throttle) > 0.01:
		var thrust := THRUST_15PS if motor_ps <= 15 else THRUST_40PS
		# Bug zeigt nach -Z (wie alle Fahrzeuge im Projekt).
		var fwd := -xf.basis.z
		var force := fwd * (_throttle * thrust)
		# Schub am Heck -> Bug hebt sich leicht (realistisch).
		state.apply_force(force, xf.basis * Vector3(0, -HULL_HEIGHT * 0.2, HULL_LENGTH * 0.4))
		if _last_speed > MAX_SPEED:
			state.linear_velocity = state.linear_velocity.normalized() * MAX_SPEED
	if in_water and absf(_rudder) > 0.01:
		# Ruder wirkt nur bei Fahrt (wie ein echtes Boot).
		var effect := clampf(_last_speed / 3.0, 0.15, 1.0)
		state.apply_torque(Vector3.UP * (-_rudder * RUDDER_TORQUE * effect))

	if drive_mode == DriveMode.PLAYER and _driver != null:
		_check_rules(xz)


func _read_player_input() -> void:
	if Game.input_blocked():
		_throttle = 0.0
		_rudder = 0.0
		return
	var fwd := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	_throttle = -fwd.y
	_rudder = fwd.x


## Berliner Schifffahrtsregeln: Tempolimit, Fahrrinne, Nachtverbot.
func _check_rules(xz: Vector2) -> void:
	if _fine_timer > 0.0:
		return
	var kmh := _last_speed * 3.6
	var limit := WaterLib.speed_limit_kmh(xz)
	if limit > 0.0 and kmh > limit + 2.0:
		_fine(FINE_SPEED, "Zu schnell: %.0f km/h statt %.0f" % [kmh, limit])
		return
	var hour := _current_hour()
	if WaterLib.motor_banned(xz, hour) and absf(_throttle) > 0.05:
		_fine(FINE_SPEED, "Nachtverbot für Verbrenner auf dem See (22–5 Uhr)")
		return
	if motor_ps > 15 and not Game.charter_license:
		_fine(FINE_SPEED, "Über 15 PS ohne Charterbescheinigung")
		return
	# Fahrrinne: Motorboote sollen in der Mitte bleiben.
	var b := WaterLib.body_at(xz)
	if b == WaterLib.Body.SPREE and motor_ps > 15:
		if WaterLib.channel_distance(xz) > WaterLib.CHANNEL_HALF and not _warned_channel:
			_warned_channel = true
			Game.show_hint("Fahrrinne verlassen — Motorboote bleiben in der Mitte", 2.5)


func _current_hour() -> float:
	var dn := get_tree().get_first_node_in_group("day_night") if is_inside_tree() else null
	if dn != null and dn.has_method("get_hour"):
		return float(dn.call("get_hour"))
	return 12.0


func _fine(amount: int, reason: String) -> void:
	_fine_timer = FINE_COOLDOWN
	last_fine_reason = reason
	Game.money = maxi(0, Game.money - amount)
	Game.show_hint("Bußgeld €%d — %s" % [amount, reason], 3.5)
	Game.add_crime(6.0)
	boat_fined.emit(amount, reason)


func _on_body_entered(body: Node) -> void:
	# Ausflugsschiffe haben Vorfahrt: Zusammenstoß kostet Geld + Fahndung.
	if drive_mode == DriveMode.PLAYER and body is SandboxBoat:
		var other := body as SandboxBoat
		if other.drive_mode == DriveMode.FERRY and _fine_timer <= 0.0:
			_fine(FINE_RIGHT_OF_WAY, "Ausflugsschiff hat Vorfahrt")


# ------------------------------------------------------------
# Ein-/Ausstieg (gleicher Vertrag wie SandboxVehicle)
# ------------------------------------------------------------

func on_interact(player: Node) -> void:
	if _driver != null:
		return
	# Phase 26: Boot auf dem Trailer kann nicht bestiegen werden
	# (GTA-6-Regel) — erst zu Wasser lassen.
	if freeze:
		Game.show_hint("Boot sitzt auf dem Trailer — erst zu Wasser lassen!", 2.5)
		return
	var p := player as PlayerController
	if p == null:
		return
	if motor_ps > 15 and not Game.charter_license:
		Game.show_hint("Über 15 PS nur mit Charterbescheinigung (Reederei)", 3.0)
		return
	_driver = p
	drive_mode = DriveMode.PLAYER
	_camera_view = 0
	_apply_camera_view()
	p.process_mode = Node.PROCESS_MODE_DISABLED
	p.visible = false
	_camera.make_current()
	Game.show_hint("Boot: W/S Gas | A/D Ruder | RS Blick | V Kamera | E ablegen — Limit beachten!", 3.5)


func _exit() -> void:
	if _driver == null:
		return
	var p := _driver
	_driver = null
	_camera_view = 0
	_apply_camera_view()
	drive_mode = DriveMode.MOORED
	p.process_mode = Node.PROCESS_MODE_INHERIT
	p.visible = true
	# Seitlich neben dem Boot absetzen; im Wasser schwimmt er weiter.
	p.global_position = global_position + global_transform.basis.x * (HULL_BEAM * 0.5 + 0.8) + Vector3.UP * 0.6
	p.get_camera().make_current()
	_throttle = 0.0
	_rudder = 0.0
	Game.show_hint("Abgelegt", 1.2)


func _process(delta: float) -> void:
	if _camera_look != null:
		_camera_look.update(delta, _driver != null and not Game.input_blocked())
	# Phase 87 (Audio): Motor läuft, solange Gas gegeben wird. Fähren haben
	# im Loop-Budget keinen Vorrang und klingen nur in Kameranähe.
	if _audio != null:
		_audio_timer -= delta
		if _audio_timer <= 0.0:
			_audio_timer = 0.5
			var cam := get_viewport().get_camera_3d()
			_audio_near = cam != null and global_position.distance_to(cam.global_position) <= 110.0
		_audio.priority = _driver != null
		_audio.tick(delta, absf(_throttle) > 0.02 and (_driver != null or _audio_near),
			clampf(_last_speed / MAX_SPEED, 0.0, 1.0), 0.4 + 0.6 * absf(_throttle))
	if _driver != null and not Game.input_blocked() and Input.is_action_just_pressed("camera_toggle"):
		cycle_camera_view()
	if _driver != null and not Game.input_blocked() and Input.is_action_just_pressed("interact"):
		_exit()
		return
	if armed:
		_gun_tick(delta)


# ------------------------------------------------------------
# Phase 22: Bug-MG (Hitscan wie WeaponSystem, Hitze wie Predator)
# ------------------------------------------------------------

func _gun_tick(delta: float) -> void:
	_gun_lock = maxf(0.0, _gun_lock - delta)
	_gun_clock = maxf(0.0, _gun_clock - delta)
	var firing := _driver != null and not Game.input_blocked() \
		and Input.is_action_pressed("throw") and _gun_lock <= 0.0
	if not firing:
		_gun_heat = BoatGunLib.heat_decay(_gun_heat, delta)
		return
	_aim_gun()
	if _gun_clock <= 0.0:
		_fire_gun()


## Turm schwenkt zur Kamera, begrenzt auf ±45° um den Bug (GTA-Arc).
func _aim_gun() -> void:
	if _gun == null or _camera == null:
		return
	var cam_fwd := -_camera.global_transform.basis.z
	var local := global_transform.basis.inverse() * cam_fwd
	var yaw := atan2(-local.x, -local.z)
	_gun.rotation.y = BoatGunLib.clamp_turret_yaw(yaw)


func _fire_gun() -> void:
	_gun_clock = BoatGunLib.FIRE_INTERVAL
	_gun_shots += 1
	_gun_heat = BoatGunLib.heat_after_shot(_gun_heat)
	if BoatGunLib.is_overheated(_gun_heat):
		_gun_lock = BoatGunLib.OVERHEAT_COOLDOWN
		_gun_heat = 0.0
		Game.show_hint("MG überhitzt — %.0f s Pause" % BoatGunLib.OVERHEAT_COOLDOWN, 2.0)
	var from := _camera.global_position
	var dir := -_camera.global_transform.basis.z
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * BoatGunLib.RANGE, 1 | 4 | 8 | 16)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	Gore.burst_spark(_gun.global_position + Vector3(0, 0.3, 0), dir)
	Game.emit_danger(from, true)
	if hit.is_empty():
		return
	var collider: Object = hit.get("collider")
	var dist := from.distance_to(hit["position"])
	var dmg := BoatGunLib.damage_at_distance(dist)
	if collider is Node and collider.has_method("apply_damage"):
		# Phase 71: Spielerschaden markieren (Kiez-Ruf), nur für NPCs.
		var is_npc := (collider as Node).is_in_group("npc")
		NpcDummy.attacker_is_player = is_npc
		collider.call("apply_damage", dmg, hit["position"], dir, "bullet", false)
		NpcDummy.attacker_is_player = false
		if is_npc and collider is Node3D:
			Game.notify_enemy(collider as Node3D)
	if collider is RigidBody3D:
		(collider as RigidBody3D).apply_central_impulse(dir * 2.0 * (collider as RigidBody3D).mass)


func has_driver() -> bool:
	return _driver != null


func _exit_tree() -> void:
	if _audio != null:
		_audio.stop_all()


func is_driven() -> bool:
	return _driver != null


func get_speed_kmh() -> float:
	return _last_speed * 3.6


func get_submerged_pontoons() -> int:
	return _submerged


func get_interact_hint() -> String:
	if _driver != null:
		return "[E] Ablegen"
	return "[E] Boot besteigen (%d PS)" % motor_ps


func get_save_data() -> Dictionary:
	return {
		"id": boat_id,
		"pos": global_position,
		"rot": global_rotation.y,
		"ps": motor_ps,
		"armed": armed,
	}


func apply_save_data(data: Dictionary) -> void:
	if data.is_empty():
		return
	motor_ps = int(data.get("ps", motor_ps))
	global_position = data.get("pos", global_position)
	rotation.y = float(data.get("rot", 0.0))
	armed = bool(data.get("armed", armed))
	if armed and is_inside_tree():
		_build_gun()


# ------------------------------------------------------------
# Phase 22: Test-/Status-Getter für das Bug-MG
# ------------------------------------------------------------

func is_armed() -> bool:
	return armed


func get_gun_heat() -> float:
	return _gun_heat


func get_gun_lock() -> float:
	return _gun_lock


func get_gun_shots() -> int:
	return _gun_shots


func get_gun_yaw() -> float:
	if _gun != null:
		return _gun.rotation.y
	return 0.0


## Test-Hook: einen MG-Schuss sofort abgeben (ohne Input).
func fire_gun_for_test() -> void:
	if armed and _gun_lock <= 0.0:
		_fire_gun()
