class_name SandboxVehicle
extends VehicleBody3D
## ============================================================
## SandboxVehicle — Raycast-Wheel-Fahrzeug (Phase 5)
## ------------------------------------------------------------
## PERFORMANCE:
##  * VehicleBody3D + 4 VehicleWheel3D = Raycast-Federung (kein echter
##    Reifen-Collider, keine Concave-Meshes). Jolt-kompatibel.
##  * EIN Chassis-Mesh (gemergt) + 4 Rad-Meshes (geteilt) = ~5 Draw Calls.
##  * Drift = Rear-friction_slip senken (Handbremse), kein Extra-Body.
##  * Crash = 1 Impuls-Check + Panel aus Gore-Pool (max 12), kein Dauer-Scan.
##  * Fahrer-Modus: Spieler deaktiviert, eigene Kamera (make_current).
## ============================================================

const ENGINE_FORCE := 900.0
const MAX_STEER := 0.5
## Phase 36 (HL2/GTA-Parität): geschwindigkeitsabhängige Lenkbegrenzung —
## volle Sperre nur bis ~15 m/s; darüber linear fallend bis MIN_STEER_FACTOR
## bei STEER_SPEED_FALLOFF m/s. Verhindert Übersteuern/Ausbrechen bei Tempo.
const STEER_SPEED_FALLOFF := 55.0
const MIN_STEER_FACTOR := 0.28
const BRAKE_FORCE := 60.0
const HANDBRAKE_SLIP := 0.6
const GRIP_SLIP := 3.2
const TOW_SLIP := 0.6   # Phase 84: Reifen rutschen am Abschleppseil
const CRASH_SPEED := 10.0
const PANEL_COOLDOWN := 0.6
## Phase 37 (HL2/GTA-Kern): Ab dieser Geschwindigkeit ist ein Fahrzeug-
## Treffer ein kinetischer Fleisch-Impakt (Ragdoll-Katapult + Schaden).
## Darunter (Parkrempler) bleibt es bei Physik-Kontakt ohne Schaden.
const FLESH_MIN_SPEED := 5.0
## Pro-Opfer-Anti-Doppeltrigger: body_entered feuert pro Kontakt-Eintritt;
## eine Sekunde Gnadenfrist je Opfer schützt vor Mehrfach-Triggern bei
## engem Kontakt, erlaubt aber das Niedermähen einer Gruppe (GTA).
const FLESH_PER_VICTIM_GRACE := 1.0
const FLESH_MAX_TRACKED := 32
const TIRE_HIT_LAYER := 64 # dedizierte Hitscan-Zone, getrennt von Welt-/Interaktions-Layern
const TIRE_MAX_HEALTH := 40.0
const TIRE_DAMAGED_HEALTH := 20.0
const TIRE_BASE_RADIUS := 0.35
const WINDOW_MAX_HEALTH := 30.0
const WINDOW_CRACKED_HEALTH := 15.0
## Phase 87 (Audio): KI-Fahrzeuge klingen nur in Kameranähe (Loop-Budget).
const AI_AUDIO_RANGE := 45.0
const AI_SIREN_RANGE := 140.0

var _driver: PlayerController = null
var _weather_system: WeatherSystem
var _weather_system_checked := false
var _entry_transition := false
var _entry_elapsed := 0.0
var _exit_transition_player: PlayerController = null
var _exit_transition_remaining := 0.0
const ENTRY_TRANSITION_DURATION := 0.52
var _camera: Camera3D
var _camera_rig: Node3D
var _camera_look: VehicleCameraLook
var _interior_root: Node3D
var _camera_view: int = 0 # 0 = chase, 1 = cockpit
var _wheels: Array[VehicleWheel3D] = []
var _wheel_base_radii: Array[float] = []
var _rear_wheels: Array[VehicleWheel3D] = []
var _last_speed: float = 0.0
var _panel_cooldown: float = 0.0
var _flesh_hits: Dictionary = {}   # instance_id → Zeit (s) der letzten Impakt-Gutschrift
var _flesh_clock: float = 0.0
var _panel_slots: Array = []
var _panel_index: int = 0

# Phase 6: KI-Fahrmodi — Verkehr (Spurfolge) und Polizei-Verfolgung.
enum DriveMode { PLAYER, TRAFFIC, POLICE }
enum TireState { INTACT, DAMAGED, BURST, REMOVED }
enum WindowState { INTACT, CRACKED, BROKEN }
var drive_mode: DriveMode = DriveMode.PLAYER
## Phase 84: Abschleppseil — true, solange der Wagen am Seil hängt.
var towed: bool = false
var _towed_applied: bool = false
var is_police_car: bool = false
# Phase 11: Tuning-Upgrades (Motor/Lackierung/Panzerung), persistierbar.
var vehicle_id: String = ""
var engine_level: int = 0
var armor_level: int = 0
var paint_color: Color = Color(0, 0, 0)   # (0,0,0) = Standard-Lack (Metal/Polizei)
var _chassis_mi: MeshInstance3D = null
var _trunk: VehicleTrunk = null   # Phase 83: Kofferraum am Heck
# Phase 33: Low-Poly-Karosserie-Skin (CC0-GLB). Das Modell bringt seine
# Oberflächen-Materialien mit (eingebettete Colormap-Textur bzw. flache
# Farben); Lackierung läuft über Surface-Override-Materialien.
var _skinned: bool = false
var _paint_originals: Array = []
var cruise_speed: float = 9.0
## Phase 23: Nagelstreifen platzt Reifen → Tempo ×0,45 + Lenk-Zug.
var tires_burst: bool = false # Kompatibilitäts-Getter: true, sobald ein Rad geplatzt ist
var tire_health: Array[float] = [TIRE_MAX_HEALTH, TIRE_MAX_HEALTH, TIRE_MAX_HEALTH, TIRE_MAX_HEALTH]
var tire_states: Array[int] = [TireState.INTACT, TireState.INTACT, TireState.INTACT, TireState.INTACT]
var _tire_hit_zones: Array[Area3D] = []
var window_health: Array[float] = []
var window_states: Array[int] = []
var _window_hit_zones: Array[Area3D] = []
var _window_hit_sizes: Array[Vector3] = []
var _window_visuals: Array[MeshInstance3D] = []
var _window_pane_meshes: Array[ArrayMesh] = []
var _combined_window_visual: MeshInstance3D = null
var _window_crack_visuals: Array[MeshInstance3D] = []
var _window_crack_material: StandardMaterial3D = null
## Phase 24: Panzerfeste Reifen (Bulletproof Tires) — immun gegen Projektil/Spike.
var tires_bulletproof: bool = false
## Phase 25: Low-Grip-Reifen (Drift) + Reifenrauch-Farbe ("" = aus).
var tires_low_grip: bool = false
var tire_smoke_color: String = ""
var _smoke_mi: MeshInstance3D = null
var _smoke_mat: StandardMaterial3D = null
## Phase 26: Neon-Unterboden ("" = aus) + Felgen-Stil (WheelLib).
var neon_color_id: String = ""
var wheel_style: String = "stock"
# Phase 27: Xenon-Scheinwerfer + Kennzeichen-Text (Tuning, persistiert).
var xenon_color_id: String = ""
var plate_text: String = ""
var _xenon_mi: MeshInstance3D = null
var _xenon_mat: StandardMaterial3D = null
var _plate_mi: MeshInstance3D = null
var _plate_label: Label3D = null
# Phase 28: Verwahrstelle (is_impounded) + Lowrider-Hydraulik (0–3).
var is_impounded: bool = false
var hydraulic_level: int = 0
var _hydraulic_hold: float = 0.0
var _neon_mi: MeshInstance3D = null
var _neon_mat: StandardMaterial3D = null
var _wheel_vis: Array[MeshInstance3D] = []
var _lane_dir: Vector3 = Vector3.RIGHT   # Verkehrs-Fahrtrichtung (±X)
var _lane_z: float = 0.0                 # Spur-Mittenlinie (Welt-Z)
var _chase_target: Node3D = null         # Polizei-Ziel (Spieler)
var _ai_ray: PhysicsRayQueryParameters3D
# Phase 87 (Audio): Motor, Hupe, Reifen, Türen, Sirene.
var _audio: VehicleAudio = null
var _audio_timer: float = 0.0
var _audio_near: bool = false
var _siren_near: bool = false
var _last_throttle: float = 0.0
var _skid_active: bool = false
var _skid_intensity: float = 0.0


func _ready() -> void:
	mass = 900.0
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, -0.3, 0)
	collision_layer = 16          # vehicle
	collision_mask = 1 | 2 | 4 | 8 | 16
	can_sleep = true
	contact_monitor = true
	max_contacts_reported = 4
	body_entered.connect(_on_body_entered)
	add_to_group("vehicle")   # Phase 8: Lieferaufträge finden fahrende Wagen.
	# KI-Hindernis-Raycast (Welt/Props/Fahrzeuge), gecacht — keine Allokation pro Tick.
	_ai_ray = PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.ZERO, 1 | 4 | 16)
	_ai_ray.exclude = [get_rid()]
	_build_chassis()
	_build_wheels()
	_build_tire_hit_zones()
	_build_camera()
	_build_passenger_interior()
	# Phase 87 (Audio): Motor-Schleife + Ereignis-Sounds. Der Prüftakt der
	# KI-Fahrzeuge ist nach Instanz-ID versetzt (keine Lastspitzen).
	_audio = VehicleAudio.new(self, "engine_car")
	_audio.base_pitch = _engine_pitch_for(vehicle_id)
	_audio_timer = fmod(float(get_instance_id()), 10.0) * 0.05
	# Phase 83: Kofferraum am Heck (E öffnet das Beute-Menü).
	_trunk = VehicleTrunk.new()
	_trunk.vehicle = self
	_trunk.vehicle_id = vehicle_id
	_trunk.position = Vector3(0, 0.6, 1.95)
	add_child(_trunk)
	# Abwerfbare Karosserie-Panels (Positionen am Chassis).
	_panel_slots = [
		{"pos": Vector3(0, 0.55, -1.5), "size": Vector3(1.5, 0.1, 0.8)},   # Motorhaube
		{"pos": Vector3(-0.9, 0.5, 0.0), "size": Vector3(0.1, 0.6, 1.4)},  # Tür links
		{"pos": Vector3(0.9, 0.5, 0.0), "size": Vector3(0.1, 0.6, 1.4)},   # Tür rechts
		{"pos": Vector3(0, 0.55, 1.5), "size": Vector3(1.5, 0.1, 0.7)},    # Kofferraum
	]


static func skin_role_for_vehicle_id(id: String, police: bool = false) -> String:
	if police:
		return "police"
	var key := id.to_lower()
	if key.contains("taxi"):
		return "taxi"
	if key.contains("suv_lux"):
		return "suv_luxury"
	if key.contains("suv"):
		return "suv"
	if key.contains("sedan_sport"):
		return "sedan_sports"
	if key.contains("hatchback"):
		return "hatchback_sports"
	if key.contains("lfw") or key.contains("firetruck") or key.contains("feuerwehr"):
		return "firetruck"
	if key.contains("rtw") or key.contains("ambulance") or key.contains("rettung"):
		return "ambulance"
	if key.contains("garbage") or key.contains("muell"):
		return "garbage_truck"
	if key.contains("tow") or key.contains("truck_flat"):
		return "truck_flat"
	if key.contains("truck") or key.contains("lkw"):
		return "truck"
	if key.contains("delivery_flat"):
		return "delivery_flat"
	if key.contains("deliver") or key.contains("liefer"):
		return "delivery"
	if key.contains("van") or key.contains("transporter"):
		return "van"
	if key.contains("race_future"):
		return "race_future"
	if key.contains("race") or key.contains("renner"):
		return "race"
	if key.contains("sport") or key.contains("flitzer"):
		return "sport"
	return "sedan"


func _build_chassis() -> void:
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.8, 0.9, 3.6)
	col.shape = bs
	col.position = Vector3(0, 0.45, 0)
	add_child(col)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_box(st, Transform3D(Basis(), Vector3(0, 0.35, 0)), Vector3(1.8, 0.5, 3.6))
	_append_box(st, Transform3D(Basis(), Vector3(0, 0.85, 0.2)), Vector3(1.5, 0.55, 1.8))
	var mi := MeshInstance3D.new()
	# Phase 33: Low-Poly-Karosserie (CC0-GLB) statt 2-Box-Körper; Collider/
	# Räder/Physik bleiben unverändert. Fallback: prozedurales Mesh.
	var role := skin_role_for_vehicle_id(vehicle_id, is_police_car)
	var skin: Dictionary = SkinLib.get_vehicle_skin(role) if has_node("/root/SkinLib") else {}
	var window_surface_indices: Array[int] = []
	if not skin.is_empty():
		mi.mesh = skin["mesh"]
		var surface_sources: Array = skin.get("surface_sources", [])
		for i in surface_sources.size():
			var surface_name := str(surface_sources[i]).to_lower()
			if surface_name.contains("__glass_pane__"):
				window_surface_indices.append(i)
		_skinned = true
	else:
		mi.mesh = st.commit()
		mi.material_override = MatLib.get_mat("police" if is_police_car else "metal")
	add_child(mi)
	_chassis_mi = mi
	if not window_surface_indices.is_empty():
		_build_breakable_windows(window_surface_indices)
	_apply_paint()
	if is_police_car and not _skinned:
		# Blaues Lichtdach (1 kleines Mesh, geteiltes Polizei-Material).
		var bar := MeshInstance3D.new()
		var bb := BoxMesh.new()
		bb.size = Vector3(0.9, 0.12, 0.3)
		bar.mesh = bb
		bar.material_override = MatLib.get_mat("police")
		bar.position = Vector3(0, 1.18, 0.2)
		add_child(bar)


func _build_wheels() -> void:
	var positions := [
		Vector3(-0.9, 0.0, -1.2), Vector3(0.9, 0.0, -1.2),   # vorne (Lenkung)
		Vector3(-0.9, 0.0, 1.3), Vector3(0.9, 0.0, 1.3),     # hinten (Antrieb)
	]
	# Phase 63 (Feel-Tuning): leichte Achs-Spreizung — steifere Heckachse
	# (55) gegen Wanken, weichere Front (45) gegen Untersteuern; mehr
	# Rebound-Dämpfung (0.65) und Kompression (0.55) für ruhigere Schlag-
	# bebdämpfung ohne Komfortverlust. Reines Feel-Tuning (nicht headless
	# verifizierbar); Phase-36/37-Regressionen bleiben grün.
	for i in 4:
		var w := VehicleWheel3D.new()
		w.position = positions[i]
		w.wheel_radius = 0.35
		w.wheel_rest_length = 0.25
		w.suspension_travel = 0.25
		w.suspension_stiffness = 45.0 if i < 2 else 55.0   # Phase 63: Front weich / Heck steif
		w.suspension_max_force = 6000.0
		w.damping_compression = 0.55   # Phase 63: weniger Einfederungsschlag
		w.damping_relaxation = 0.65    # Phase 63: weniger Wallow nach Bodenwellen
		w.wheel_friction_slip = GRIP_SLIP
		w.use_as_steering = i < 2
		w.use_as_traction = i >= 2
		add_child(w)
		_wheels.append(w)
		_wheel_base_radii.append(w.wheel_radius)
		if i >= 2:
			_rear_wheels.append(w)
		# Rad-Visual: echtes Kenney-Rad-GLB (geteiltes Mesh); Fallback Cylinder.
		var vis := MeshInstance3D.new()
		var wheel_kind := "default"
		if is_police_car:
			wheel_kind = "dark"
		elif vehicle_id.contains("race") or vehicle_id.contains("sport") or vehicle_id.contains("flitzer"):
			wheel_kind = "racing"
		elif vehicle_id.contains("truck") or vehicle_id.contains("lkw") or vehicle_id.contains("tow") or vehicle_id.contains("lfw") or vehicle_id.contains("rtw"):
			wheel_kind = "truck"
		var wheel: Dictionary = SkinLib.get_wheel_skin(wheel_kind) if has_node("/root/SkinLib") else {}
		if not wheel.is_empty():
			vis.mesh = wheel["mesh"]
		else:
			var cm := CylinderMesh.new()
			cm.top_radius = 0.35
			cm.bottom_radius = 0.35
			cm.height = 0.25
			cm.radial_segments = 12
			vis.mesh = cm
			vis.material_override = MatLib.get_mat("boots")
			vis.rotation_degrees = Vector3(0, 0, 90)
		w.add_child(vis)
		_wheel_vis.append(vis)


func _build_tire_hit_zones() -> void:
	for i in _wheels.size():
		var zone := Area3D.new()
		zone.name = "TireHitZone_%d" % i
		zone.set_meta("vehicle_part_index", i)
		zone.set_meta("vehicle_part_type", "tire")
		zone.collision_layer = TIRE_HIT_LAYER
		zone.collision_mask = 0
		zone.monitoring = false
		zone.monitorable = true
		zone.position = _wheels[i].position
		var shape_node := CollisionShape3D.new()
		var shape := SphereShape3D.new()
		shape.radius = 0.32
		shape_node.shape = shape
		zone.add_child(shape_node)
		add_child(zone)
		_tire_hit_zones.append(zone)


func _build_breakable_windows(surface_indices: Array[int]) -> void:
	var source_mesh := _chassis_mi.mesh as ArrayMesh
	if source_mesh == null or surface_indices.is_empty():
		return
	var removed := {}
	for surface_index in surface_indices:
		removed[surface_index] = true
	var shell := ArrayMesh.new()
	for surface_index in source_mesh.get_surface_count():
		if removed.has(surface_index):
			continue
		var new_surface := shell.get_surface_count()
		shell.add_surface_from_arrays(source_mesh.surface_get_primitive_type(surface_index), source_mesh.surface_get_arrays(surface_index))
		shell.surface_set_material(new_surface, source_mesh.surface_get_material(surface_index))
	_chassis_mi.mesh = shell
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.10, 0.19, 0.22, 0.42)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.18
	glass.metallic = 0.12
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	_combined_window_visual = MeshInstance3D.new()
	_combined_window_visual.name = "BreakableWindowGlass"
	_combined_window_visual.material_override = glass
	_combined_window_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_combined_window_visual)
	for source_index in surface_indices:
		var pane_mesh := ArrayMesh.new()
		pane_mesh.add_surface_from_arrays(source_mesh.surface_get_primitive_type(source_index), source_mesh.surface_get_arrays(source_index))
		var pane_bounds := pane_mesh.get_aabb()
		if pane_bounds.size.length_squared() < 0.0001:
			continue
		var pane_name := "WindowPane_%d" % _window_visuals.size()
		_window_pane_meshes.append(pane_mesh)
		# Lightweight visibility proxy preserves per-pane state without a draw call.
		var pane_proxy := MeshInstance3D.new()
		pane_proxy.name = pane_name
		add_child(pane_proxy)
		_window_visuals.append(pane_proxy)
		_window_crack_visuals.append(null)
		var size := pane_bounds.size
		size.x = maxf(size.x, 0.10)
		size.y = maxf(size.y, 0.10)
		size.z = maxf(size.z, 0.10)
		var zone := Area3D.new()
		zone.name = "%sHitZone" % pane_name
		zone.set_meta("vehicle_part_index", _window_hit_zones.size())
		zone.set_meta("vehicle_part_type", "window")
		zone.collision_layer = TIRE_HIT_LAYER
		zone.collision_mask = 0
		zone.monitoring = false
		zone.monitorable = true
		zone.position = pane_bounds.position + pane_bounds.size * 0.5
		var shape_node := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		shape_node.shape = shape
		zone.add_child(shape_node)
		add_child(zone)
		_window_hit_zones.append(zone)
		_window_hit_sizes.append(size)
		window_health.append(WINDOW_MAX_HEALTH)
		window_states.append(WindowState.INTACT)
	_rebuild_window_visual_mesh()


func _rebuild_window_visual_mesh() -> void:
	if _combined_window_visual == null:
		return
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	for i in _window_pane_meshes.size():
		if i < window_states.size() and window_states[i] == WindowState.BROKEN:
			continue
		var pane := _window_pane_meshes[i]
		if pane.get_surface_count() == 0:
			continue
		var arrays := pane.surface_get_arrays(0)
		var pane_vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var pane_normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		vertices.append_array(pane_vertices)
		if pane_normals.size() == pane_vertices.size():
			normals.append_array(pane_normals)
		else:
			for _vertex in pane_vertices:
				normals.append(Vector3.UP)
	if vertices.is_empty():
		_combined_window_visual.mesh = null
		_combined_window_visual.visible = false
		return
	var mesh_arrays := []
	mesh_arrays.resize(Mesh.ARRAY_MAX)
	mesh_arrays[Mesh.ARRAY_VERTEX] = vertices
	mesh_arrays[Mesh.ARRAY_NORMAL] = normals
	var combined_mesh := ArrayMesh.new()
	combined_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, mesh_arrays)
	_combined_window_visual.mesh = combined_mesh
	_combined_window_visual.visible = true


func _ensure_window_crack_visual(index: int) -> MeshInstance3D:
	var crack := _window_crack_visuals[index]
	if crack != null:
		return crack
	if _window_crack_material == null:
		_window_crack_material = StandardMaterial3D.new()
		_window_crack_material.albedo_color = Color(0.72, 0.88, 0.92, 0.85)
		_window_crack_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_window_crack_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_window_crack_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	crack = MeshInstance3D.new()
	crack.name = "%sCracks" % _window_visuals[index].name
	crack.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	crack.material_override = _window_crack_material
	add_child(crack)
	_window_crack_visuals[index] = crack
	return crack


func _build_crack_mesh(world_position: Vector3, world_normal: Vector3) -> ArrayMesh:
	var normal := global_transform.basis.inverse() * world_normal.normalized()
	if normal.length_squared() < 0.001:
		normal = Vector3.FORWARD
	normal = normal.normalized()
	var tangent := normal.cross(Vector3.UP)
	if tangent.length_squared() < 0.01:
		tangent = normal.cross(Vector3.RIGHT)
	tangent = tangent.normalized()
	var bitangent := normal.cross(tangent).normalized()
	var center := to_local(world_position) + normal * 0.004
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_LINES)
	for spoke in 8:
		var angle := TAU * float(spoke) / 8.0
		var direction := tangent * cos(angle) + bitangent * sin(angle)
		var end := center + direction * 0.22
		st.add_vertex(center)
		st.add_vertex(end)
		var branch_origin := center + direction * 0.12
		var branch_dir := (direction * 0.28 + bitangent * (0.72 if spoke % 2 == 0 else -0.72)).normalized()
		st.add_vertex(branch_origin)
		st.add_vertex(branch_origin + branch_dir * 0.09)
	return st.commit()


func _build_camera() -> void:
	# Yaw-Mount am bisherigen Look-Ziel: Stick-Orbit erhält denselben Startblick.
	_camera_rig = Node3D.new()
	_camera_rig.position = Vector3(0, 0.5, 0)
	add_child(_camera_rig)
	_camera = Camera3D.new()
	_camera.position = Vector3(0, 2.7, -7.0)
	_camera.fov = 70.0
	_camera.far = 700.0
	_camera_rig.add_child(_camera)
	_camera.look_at(_camera_rig.global_position, Vector3.UP)
	_camera_look = VehicleCameraLook.new()
	_camera_look.setup(_camera_rig, _camera)


func _supports_passenger_cockpit() -> bool:
	# Linienbusse und Straßenbahnen besitzen eigene Fahrgast-/Führerstände.
	# Alle straßengebundenen Utility-Fahrzeuge erhalten ein angepasstes Nutzfahrzeug-Cockpit.
	return not vehicle_id.contains("bus") and not vehicle_id.contains("tram")


func _is_utility_cab() -> bool:
	for utility_type in ["rtw", "ambulance", "rettung", "lfw", "firetruck", "feuerwehr", "tow", "truck", "lkw", "garbage", "muell", "van", "transporter", "delivery", "liefer"]:
		if vehicle_id.contains(utility_type):
			return true
	return false


func _build_passenger_interior() -> void:
	if not _supports_passenger_cockpit():
		return
	_interior_root = Node3D.new()
	_interior_root.name = "PassengerCockpit"
	_interior_root.visible = false
	add_child(_interior_root)
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.055, 0.065, 0.075)
	dark.roughness = 0.92
	var trim := StandardMaterial3D.new()
	trim.albedo_color = Color(0.19, 0.17, 0.14)
	trim.metallic = 0.12
	trim.roughness = 0.68
	var screen := StandardMaterial3D.new()
	screen.albedo_color = Color(0.04, 0.12, 0.14)
	screen.emission_enabled = true
	screen.emission = Color(0.02, 0.16, 0.19)
	var utility_cab := _is_utility_cab()
	var dash_y := 1.12 if utility_cab else 0.9
	var dash_z := 0.55 if utility_cab else 0.32
	_add_cockpit_box("Dashboard", Vector3(1.55 if utility_cab else 1.34, 0.26 if utility_cab else 0.22, 0.48), Vector3(0, dash_y, dash_z), dark)
	_add_cockpit_box("InstrumentPanel", Vector3(0.62 if utility_cab else 0.52, 0.16 if utility_cab else 0.13, 0.025), Vector3(-0.28, dash_y + 0.15, dash_z - 0.15), screen)
	_add_cockpit_box("CenterConsole", Vector3(0.28 if utility_cab else 0.24, 0.34 if utility_cab else 0.28, 0.62 if utility_cab else 0.56), Vector3(0.38, 0.65 if utility_cab else 0.58, 0.0), trim)
	_add_cockpit_box("DriverSeat", Vector3(0.68, 0.9 if utility_cab else 0.82, 0.25), Vector3(-0.39, 0.82 if utility_cab else 0.66, -0.68), dark)
	_add_cockpit_box("PassengerSeat", Vector3(0.68, 0.9 if utility_cab else 0.82, 0.25), Vector3(0.39, 0.82 if utility_cab else 0.66, -0.68), dark)
	_add_cockpit_box("DriverDoor", Vector3(0.14, 0.5, 1.2), Vector3(-0.85, 0.8, 0.0), trim)
	_add_cockpit_box("PassengerDoor", Vector3(0.14, 0.5, 1.2), Vector3(0.85, 0.8, 0.0), trim)
	var wheel := MeshInstance3D.new()
	wheel.name = "SteeringWheel"
	var wheel_mesh := TorusMesh.new()
	wheel_mesh.inner_radius = 0.16
	wheel_mesh.outer_radius = 0.205
	wheel_mesh.rings = 8
	wheel_mesh.ring_segments = 16
	wheel.mesh = wheel_mesh
	wheel.material_override = dark
	wheel.position = Vector3(-0.38, 1.29 if utility_cab else 1.08, 0.28 if utility_cab else 0.08)
	wheel.rotation.x = PI * 0.5
	_interior_root.add_child(wheel)
	_add_cockpit_box("WindshieldHeader", Vector3(1.65 if utility_cab else 1.45, 0.14, 0.12), Vector3(0, 1.72 if utility_cab else 1.48, 0.9 if utility_cab else 0.62), dark)
	_add_cockpit_box("Hood", Vector3(1.65 if utility_cab else 1.34, 0.14, 0.82), Vector3(0, 0.82 if utility_cab else 0.74, 1.55 if utility_cab else 1.1), trim)
	if utility_cab:
		_add_cockpit_box("GearSelector", Vector3(0.09, 0.34, 0.09), Vector3(0.54, 0.84, 0.16), dark)
		_add_cockpit_box("UtilityRadio", Vector3(0.28, 0.22, 0.12), Vector3(0.38, 1.0, 0.12), screen)
		_add_cockpit_box("CabArmrest", Vector3(0.16, 0.12, 0.7), Vector3(-0.82, 0.93, -0.05), trim)


func _add_cockpit_box(node_name: String, size: Vector3, at: Vector3, material: Material) -> void:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = node_name
	var box := BoxMesh.new()
	box.size = size
	mesh_instance.mesh = box
	mesh_instance.material_override = material
	mesh_instance.position = at
	_interior_root.add_child(mesh_instance)


func cycle_camera_view() -> int:
	if _driver == null:
		return _camera_view
	if _supports_passenger_cockpit():
		_camera_view = 1 - _camera_view
	else:
		_camera_view = 0
	_apply_camera_view()
	return _camera_view


func _apply_camera_view() -> void:
	var cockpit := _camera_view == 1 and _interior_root != null
	if _interior_root != null:
		_interior_root.visible = cockpit
	if _chassis_mi != null:
		_chassis_mi.visible = not cockpit
	if cockpit:
		_camera_rig.position = Vector3(-0.38, 1.42, -0.08) if _is_utility_cab() else Vector3(-0.38, 1.17, -0.34)
		_camera.position = Vector3.ZERO
		_camera.rotation = Vector3(0.0, PI, 0.0)
	else:
		_camera_rig.position = Vector3(0, 0.5, 0)
		_camera.position = Vector3(0, 2.7, -7.0)
		_camera.rotation = Vector3(-0.30, PI, 0.0)
	if _camera_look != null:
		_camera_look.setup(_camera_rig, _camera)


func _physics_process(delta: float) -> void:
	_advance_exit_transition(delta)
	if _entry_transition:
		_advance_entry_transition(delta)
	if _driver != null and is_instance_valid(_driver) and _driver.is_dead():
		_exit()
	if _driver != null and not _entry_transition and not Game.input_blocked() and Input.is_action_just_pressed("camera_toggle"):
		var view := cycle_camera_view()
		Game.show_hint("Cockpitkamera" if view == 1 else "Verfolgerkamera", 1.5)
	_panel_cooldown = maxf(0.0, _panel_cooldown - delta)
	_flesh_clock += delta
	_last_speed = linear_velocity.length()
	_tick_audio(delta)
	if _camera_look != null:
		_camera_look.update(delta, _driver != null and not Game.input_blocked())
	# Phase 25: Reifenrauch nur unter Spieler-Kontrolle (KI raucht nicht).
	if drive_mode != DriveMode.PLAYER and _smoke_mi != null:
		_smoke_mi.visible = false
	if towed:
		# Phase 84: Abschleppseil — Antrieb, Bremse und Lenkung ruhen, die Reifen
		# rutschen, damit der Wagen in jede Richtung mitgeht. Die Zugkraft kommt
		# vom LassoSystem.
		engine_force = 0.0
		brake = 0.0
		steering = 0.0
		for w in _wheels:
			w.wheel_friction_slip = TOW_SLIP
		_towed_applied = true
		return
	if _towed_applied:
		for w in _wheels:
			w.wheel_friction_slip = GRIP_SLIP
		_towed_applied = false
	match drive_mode:
		DriveMode.PLAYER:
			_drive_player()
		DriveMode.TRAFFIC:
			_drive_traffic()
		DriveMode.POLICE:
			_drive_police()
	# Phase 36: Lenkbegrenzung nach Tempo (zentral, gilt für Spieler + KI).
	var steer_scale := clampf(1.0 - _last_speed / STEER_SPEED_FALLOFF, MIN_STEER_FACTOR, 1.0)
	steering *= steer_scale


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
	var p := _driver
	p.set_interaction_locked(false)
	p.process_mode = Node.PROCESS_MODE_DISABLED
	p.visible = false
	_camera.make_current()
	Game.show_hint("Fahrzeug: WASD/LS fahren | RS Blick | V Ansicht | Space Handbremse | H Hupe | E aussteigen | U Radio", 3.5)
	if _audio != null:
		_audio.base_pitch = _engine_pitch_for(vehicle_id)
		_audio.door(true)
	if has_node("/root/Radio"):
		get_node("/root/Radio").call("on_enter_vehicle", self)


func _cancel_entry_transition() -> void:
	if not _entry_transition:
		return
	_entry_transition = false
	_entry_elapsed = 0.0
	var p := _driver
	_driver = null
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


func _weather_rain_intensity() -> float:
	if _weather_system != null and not is_instance_valid(_weather_system):
		_weather_system = null
		_weather_system_checked = false
	if not _weather_system_checked:
		_weather_system = get_tree().get_first_node_in_group("weather_system") as WeatherSystem
		_weather_system_checked = true
	return _weather_system.get_rain_intensity() if _weather_system != null else 0.0


func _apply_ai_weather_grip() -> void:
	var rain_intensity := _weather_rain_intensity()
	for i in _wheels.size():
		var slip := GRIP_SLIP
		if i < tire_states.size():
			match tire_states[i]:
				TireState.DAMAGED:
					slip *= 0.72
				TireState.BURST:
					slip = minf(slip, 0.65)
				TireState.REMOVED:
					slip = minf(slip, 0.3)
		_wheels[i].wheel_friction_slip = WeatherLib.vehicle_wheel_friction_slip(slip, rain_intensity)


## Spieler-Steuerung (WASD + Handbremse/Drift + E Ausstieg).
func _drive_player() -> void:
	if _entry_transition:
		engine_force = 0.0
		brake = BRAKE_FORCE
		steering = 0.0
		if not Game.input_blocked() and Input.is_action_just_pressed("interact"):
			_exit()
		return
	if _driver == null or Game.input_blocked():
		engine_force = 0.0
		brake = 2.0
		steering = 0.0
		_last_throttle = 0.0
		_skid_active = false
		if _smoke_mi != null:
			_smoke_mi.visible = false
		return
	var throttle := Input.get_axis("move_back", "move_forward")
	var steer := Input.get_axis("move_right", "move_left")
	_last_throttle = throttle
	# Geschwindigkeitsabhängige Kraft (weniger Schub bei Tempo).
	var speed_factor := clampf(1.0 - _last_speed / 40.0, 0.2, 1.0)
	# Phase 11: Motor-Tuning (+25 % Schub pro Stufe).
	engine_force = throttle * ENGINE_FORCE * (1.0 + float(engine_level) * 0.25) * speed_factor
	steering = steer * MAX_STEER
	# Ein defektes Rad kostet Antrieb/Grip; asymmetrischer Frontschaden zieht die Lenkung.
	var burst_count := get_burst_tire_count()
	if burst_count > 0:
		engine_force *= maxf(PoliceLib.BURST_SPEED_FACTOR, 1.0 - 0.1375 * float(burst_count))
		var front_pull := (1.0 if tire_states[0] in [TireState.BURST, TireState.REMOVED] else 0.0) - (1.0 if tire_states[1] in [TireState.BURST, TireState.REMOVED] else 0.0)
		steering = clampf(steering + front_pull * PoliceLib.BURST_STEER_PULL, -MAX_STEER, MAX_STEER)
	var handbrake := Input.is_action_pressed("jump")
	brake = 0.0
	if absf(throttle) < 0.1:
		brake = BRAKE_FORCE * 0.3
	# Phase 25: Low-Grip halbiert die Hinterachs-Haftung (Drift-Tuning).
	var rain_intensity := _weather_rain_intensity()
	var grip := DriftLib.grip_slip(GRIP_SLIP, tires_low_grip)
	for i in _wheels.size():
		var w := _wheels[i]
		var slip := HANDBRAKE_SLIP if i >= 2 and handbrake else grip
		if tire_states[i] == TireState.DAMAGED:
			slip *= 0.72
		elif tire_states[i] == TireState.BURST:
			slip = minf(slip, 0.65)
		elif tire_states[i] == TireState.REMOVED:
			slip = minf(slip, 0.3)
		w.wheel_friction_slip = WeatherLib.vehicle_wheel_friction_slip(slip, rain_intensity)
		if i >= 2:
			w.brake = BRAKE_FORCE if handbrake else 0.0
	_update_tire_smoke(handbrake, steer)
	# Phase 87 (Audio): Reifenquietschen — Handbrems-Drift, hartes Einlenken
	# bei Tempo, durchdrehende Low-Grip-Reifen.
	_skid_active = (handbrake and _last_speed > 4.0) \
		or (absf(steer) > 0.35 and _last_speed > 15.0) \
		or (tires_low_grip and absf(throttle) > 0.8 and _last_speed < 6.0)
	_skid_intensity = clampf(_last_speed / 18.0, 0.35, 1.0)
	# Phase 28: Lowrider-Hydraulik (B tippen = Hop, B + WASD = Tilt).
	_tick_hydraulic(get_physics_process_delta_time(), throttle, steer)
	if Input.is_action_just_pressed("interact"):
		_exit()


## Phase 28: Hydraulik-Steuerung. Hop = Aufwärts-Impuls, Tilt = Drehimpuls.
## Kein Top-Speed-Effekt (GTA: Hydraulik ändert nur Federung/Show).
func _tick_hydraulic(delta: float, throttle: float, steer: float) -> void:
	if hydraulic_level <= 0:
		return
	if Input.is_action_just_pressed("hydraulic"):
		hydraulic_hop()
	if Input.is_action_pressed("hydraulic"):
		_hydraulic_hold += delta
		# Richtung halten → Neigen (Front/Heck via throttle, Seite via steer).
		if absf(throttle) > 0.2 or absf(steer) > 0.2:
			hydraulic_tilt(Vector2(steer, throttle))
	else:
		_hydraulic_hold = 0.0


## Phase 28: Hop (Hüpfen) — zentraler Aufwärts-Impuls, skaliert mit Stufe.
func hydraulic_hop() -> void:
	if hydraulic_level <= 0:
		return
	apply_central_impulse(Vector3.UP * HydraulicLib.hop_impulse(hydraulic_level))


## Phase 28: Tilt (Neigen) — Drehimpuls um Quer-/Längsachse.
func hydraulic_tilt(dir: Vector2) -> void:
	if hydraulic_level <= 0:
		return
	var t := HydraulicLib.tilt_impulse(hydraulic_level)
	# dir.x = Seite (Rollen um Z), dir.y = Front/Heck (Nicken um X).
	var axis := global_transform.basis.x * (-dir.y) + global_transform.basis.z * dir.x
	if axis.length() > 0.001:
		apply_torque_impulse(axis.normalized() * t)


## Verkehrs-KI: folgt der Spur (±X), bremst bei Hindernis voraus.
## 1 Seek-Servo + 1 Raycast pro Tick — kein Pfadfinder, keine Allokation.
func _drive_traffic() -> void:
	_apply_ai_weather_grip()
	var ahead := global_position + _lane_dir * 25.0
	ahead.z = _lane_z
	steering = _seek_steer(ahead)
	var speed_factor := clampf(1.0 - _last_speed / cruise_speed, 0.0, 1.0)
	if _obstacle_ahead():
		engine_force = 0.0
		brake = BRAKE_FORCE
	else:
		engine_force = ENGINE_FORCE * 0.45 * speed_factor
		brake = 0.0


## Polizei-KI: verfolgt den Spieler (Seek), rammt bei Kontakt.
func _drive_police() -> void:
	_apply_ai_weather_grip()
	if _chase_target == null or not is_instance_valid(_chase_target):
		_chase_target = get_tree().get_first_node_in_group("player") as Node3D
	if _chase_target == null:
		engine_force = 0.0
		brake = BRAKE_FORCE
		return
	var target := _chase_target.global_position
	var d := global_position.distance_to(target)
	steering = _seek_steer(target)
	var speed_factor := clampf(1.0 - _last_speed / 22.0, 0.15, 1.0)
	if d > 4.0:
		engine_force = ENGINE_FORCE * 0.8 * speed_factor
		brake = 0.0
	else:
		engine_force = 0.0
		brake = BRAKE_FORCE


## Lenkwinkel-Servo: signed_angle zwischen Fahrzeug-Forward (-Z) und Ziel.
func _seek_steer(target: Vector3) -> float:
	var to := target - global_position
	to.y = 0.0
	if to.length() < 0.1:
		return 0.0
	# Vorwärts ist +Z (Godot VehicleBody: positiver Antrieb schiebt entlang +Z).
	var fwd := global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var ang := fwd.signed_angle_to(to.normalized(), Vector3.UP)
	return clampf(-ang * 2.0, -MAX_STEER, MAX_STEER)


## Hindernis voraus? Ein gecachter Raycast (9 m), nur für Verkehrs-KI.
func _obstacle_ahead() -> bool:
	var fwd := global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var from := global_position + Vector3.UP * 0.5 + fwd * 2.0
	_ai_ray.from = from
	_ai_ray.to = from + fwd * 9.0
	var hit := get_world_3d().direct_space_state.intersect_ray(_ai_ray)
	return not hit.is_empty()


## Verkehrs-Setup (vom TrafficManager): Spurrichtung + Mittenlinie.
func setup_traffic(lane_dir: Vector3, lane_z: float) -> void:
	drive_mode = DriveMode.TRAFFIC
	_lane_dir = lane_dir.normalized()
	_lane_z = lane_z


## Polizei-Setup (vom TrafficManager): Verfolgungsziel.
func setup_police(target: Node3D) -> void:
	drive_mode = DriveMode.POLICE
	is_police_car = true
	_chase_target = target


## Schadensvertrag der dedizierten Projektil-Hitzone (Radindex: vorne links/rechts, hinten links/rechts).
func damage_tire(index: int, damage: float) -> bool:
	if index < 0 or index >= tire_states.size() or damage <= 0.0 or tires_bulletproof:
		return false
	if tire_states[index] == TireState.REMOVED:
		return false
	if tire_states[index] == TireState.BURST:
		# A further localized hit can knock the already-ruined tire off its rim.
		tire_states[index] = TireState.REMOVED
		_apply_tire_state(index)
		_sync_tire_aggregate()
		if _driver != null:
			Game.show_hint("Reifen %s abgenommen" % _tire_name(index), 1.6)
			Game.add_shake(0.16)
		return true
	tire_health[index] = maxf(0.0, tire_health[index] - damage)
	if tire_health[index] <= 0.0:
		tire_states[index] = TireState.BURST
	elif tire_health[index] <= TIRE_DAMAGED_HEALTH:
		tire_states[index] = TireState.DAMAGED
	_apply_tire_state(index)
	_sync_tire_aggregate()
	if _driver != null:
		var status := "geplatzt" if tire_states[index] == TireState.BURST else "beschädigt"
		Game.show_hint("Reifen %s %s" % [_tire_name(index), status], 1.6)
		Game.add_shake(0.12 if tire_states[index] == TireState.BURST else 0.04)
	return true


## Nagelstreifen beschädigt alle vier Räder, erhält den alten Aufrufvertrag.
func burst_tires() -> void:
	if tires_bulletproof:
		return
	for i in tire_states.size():
		tire_health[i] = 0.0
		tire_states[i] = TireState.BURST
		_apply_tire_state(i)
	_sync_tire_aggregate()
	if _driver != null:
		Game.show_hint("Alle Reifen geplatzt! Tempo raus — Werkstatt hilft", 2.5)
		Game.add_shake(0.25)


func repair_tires() -> void:
	for i in tire_states.size():
		tire_health[i] = TIRE_MAX_HEALTH
		tire_states[i] = TireState.INTACT
		_apply_tire_state(i)
	_sync_tire_aggregate()


func _apply_tire_state(index: int) -> void:
	if index < 0 or index >= _wheels.size():
		return
	var wheel := _wheels[index]
	var base_radius := _wheel_base_radii[index] if index < _wheel_base_radii.size() else TIRE_BASE_RADIUS
	var tire_scale := 1.0
	match tire_states[index]:
		TireState.DAMAGED:
			tire_scale = 0.88
			wheel.wheel_friction_slip = GRIP_SLIP * 0.72
		TireState.BURST:
			tire_scale = 0.68
			wheel.wheel_friction_slip = 0.65
		TireState.REMOVED:
			# Keep raycast suspension alive at a rim-like radius, but remove
			# tire grip and its wheel/tire mesh to avoid an unstable missing wheel.
			tire_scale = 0.5
			wheel.wheel_friction_slip = 0.3
		_:
			wheel.wheel_friction_slip = GRIP_SLIP
	wheel.wheel_radius = base_radius * tire_scale
	if index < _wheel_vis.size():
		_wheel_vis[index].visible = tire_states[index] != TireState.REMOVED
		_wheel_vis[index].scale = Vector3.ONE * tire_scale


func _sync_tire_aggregate() -> void:
	tires_burst = get_burst_tire_count() > 0


func _tire_name(index: int) -> String:
	return ["vorn links", "vorn rechts", "hinten links", "hinten rechts"][clampi(index, 0, 3)]


func get_tire_state(index: int) -> int:
	return tire_states[index] if index >= 0 and index < tire_states.size() else -1


func get_tire_health(index: int) -> float:
	return tire_health[index] if index >= 0 and index < tire_health.size() else 0.0


func get_burst_tire_count() -> int:
	var count := 0
	for state in tire_states:
		if state == TireState.BURST or state == TireState.REMOVED:
			count += 1
	return count


func has_burst_tires() -> bool:
	return get_burst_tire_count() > 0


func damage_window(index: int, damage: float, hit_position: Vector3, hit_normal: Vector3) -> bool:
	if index < 0 or index >= window_states.size() or damage <= 0.0 or window_states[index] == WindowState.BROKEN:
		return false
	window_health[index] = maxf(0.0, window_health[index] - damage)
	if window_health[index] <= 0.0:
		window_states[index] = WindowState.BROKEN
		_window_visuals[index].visible = false
		if _window_crack_visuals[index] != null:
			_window_crack_visuals[index].visible = false
		_window_hit_zones[index].collision_layer = 0
		_rebuild_window_visual_mesh()
		if has_node("/root/Destruction"):
			get_node("/root/Destruction").spawn_debris_at(hit_position, "glass", 3)
	elif window_health[index] <= WINDOW_CRACKED_HEALTH:
		window_states[index] = WindowState.CRACKED
		var crack := _ensure_window_crack_visual(index)
		crack.mesh = _build_crack_mesh(hit_position, hit_normal)
		crack.visible = true
	return true


func repair_windows() -> void:
	for i in window_states.size():
		window_health[i] = WINDOW_MAX_HEALTH
		window_states[i] = WindowState.INTACT
		_window_visuals[i].visible = true
		if _window_crack_visuals[i] != null:
			_window_crack_visuals[i].queue_free()
			_window_crack_visuals[i] = null
		_window_hit_zones[i].collision_layer = TIRE_HIT_LAYER
	_rebuild_window_visual_mesh()


func is_broken_window_opening(world_position: Vector3) -> bool:
	for i in window_states.size():
		if window_states[i] != WindowState.BROKEN:
			continue
		var local := _window_hit_zones[i].to_local(world_position)
		var half := _window_hit_sizes[i] * 0.5 + Vector3(0.06, 0.06, 0.06)
		if absf(local.x) <= half.x and absf(local.y) <= half.y and absf(local.z) <= half.z:
			return true
	return false


func get_window_state(index: int) -> int:
	return window_states[index] if index >= 0 and index < window_states.size() else -1


## Phase 24: Panzerfeste Reifen (Tuning-Upgrade, immun gegen Nagelstreifen).
func set_bulletproof_tires(v: bool) -> void:
	tires_bulletproof = v
	if v:
		# Kompatibel zum alten Gesamtzustand: Upgrade montieren = Reifen intakt.
		for i in tire_states.size():
			tire_health[i] = TIRE_MAX_HEALTH
			tire_states[i] = TireState.INTACT
			_apply_tire_state(i)
	_sync_tire_aggregate()


func has_bulletproof_tires() -> bool:
	return tires_bulletproof


## Phase 25: Low-Grip-Reifen (Drift-Tuning, halbe Hinterachs-Haftung).
func set_low_grip(v: bool) -> void:
	tires_low_grip = v


func has_low_grip() -> bool:
	return tires_low_grip


## Phase 25: Reifenrauch-Farbe setzen ("" = aus). Baut das Rauch-Mesh
## lazy (3 Quads in EINEM Mesh = 1 Draw Call, SandboxFire-Muster).
func set_tire_smoke(id: String) -> void:
	tire_smoke_color = id
	if id == "":
		if _smoke_mi != null:
			_smoke_mi.visible = false
		return
	if _smoke_mi == null:
		_build_tire_smoke()
	var c := DriftLib.smoke_color(id)
	_smoke_mat.albedo_color = Color(c.r, c.g, c.b, 0.45)


func _build_tire_smoke() -> void:
	_smoke_mi = MeshInstance3D.new()
	_smoke_mi.name = "TireSmoke"
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Je Hinterrad eine aufsteigende Quad-Säule (hinten = -Z, Vorwärts +Z).
	for side in [-1.0, 1.0]:
		var x := float(side) * 0.95
		SandboxFire._append_quad(st, Vector3(x, 0.7, -1.5), 0.55)
		SandboxFire._append_quad(st, Vector3(x, 1.4, -1.7), 0.75)
		SandboxFire._append_quad(st, Vector3(x, 2.2, -1.9), 0.95)
	_smoke_mi.mesh = st.commit()
	_smoke_mat = StandardMaterial3D.new()
	_smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_smoke_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_smoke_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_smoke_mi.material_override = _smoke_mat
	_smoke_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_smoke_mi.visible = false
	add_child(_smoke_mi)


## Burnout/Drift-Erkennung (DriftLib) — Rauch nur wenn Farbe gekauft.
func _update_tire_smoke(handbrake: bool, steer: float) -> void:
	if _smoke_mi == null:
		return
	_smoke_mi.visible = tire_smoke_color != "" and DriftLib.is_smoking(handbrake, _last_speed, steer, tires_low_grip)


func is_tire_smoking() -> bool:
	return _smoke_mi != null and _smoke_mi.visible


## Phase 26: Neon-Unterboden — 1 dünne Box unter dem Chassis, unshaded
## + Alpha (KEIN Licht, iGPU-Gesetz). "" = aus. Lazy gebaut.
func set_neon(id: String) -> void:
	neon_color_id = id
	if id == "":
		if _neon_mi != null:
			_neon_mi.visible = false
		return
	if _neon_mi == null:
		_neon_mi = MeshInstance3D.new()
		_neon_mi.name = "NeonUnderglow"
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(0, 0.12, 0)), Vector3(2.5, 0.02, 4.7))
		_neon_mi.mesh = st.commit()
		_neon_mat = StandardMaterial3D.new()
		_neon_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_neon_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_neon_mi.material_override = _neon_mat
		_neon_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_neon_mi)
	var c := NeonLib.neon_color(id)
	_neon_mat.albedo_color = Color(c.r, c.g, c.b, 0.5)
	_neon_mi.visible = true


func has_neon() -> bool:
	return _neon_mi != null and _neon_mi.visible


## Phase 27: Xenon-Scheinwerfer (XenonLib) — 2 Emissive-Quads vorn (+Z),
## EIN Mesh, unshaded, KEIN echtes Licht (iGPU-Gesetz). "" = aus.
func set_xenon(id: String) -> void:
	xenon_color_id = id
	if id == "" or XenonLib.color(id) == Color(0, 0, 0, 0):
		if _xenon_mi != null:
			_xenon_mi.visible = false
		return
	if _xenon_mi == null:
		_xenon_mi = MeshInstance3D.new()
		_xenon_mi.name = "XenonHeadlights"
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for sx in [-0.6, 0.6]:
			WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(sx, 0.45, 1.81)), Vector3(0.32, 0.14, 0.04))
		_xenon_mi.mesh = st.commit()
		_xenon_mat = StandardMaterial3D.new()
		_xenon_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_xenon_mi.material_override = _xenon_mat
		_xenon_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_xenon_mi)
	_xenon_mat.albedo_color = XenonLib.color(id)
	_xenon_mi.visible = true


func has_xenon() -> bool:
	return _xenon_mi != null and _xenon_mi.visible


## Phase 27: Kennzeichen (PlateLib) — weiße Platte + Label3D hinten (−Z).
## Text A–Z/0–9/Space, max 8 Zeichen. "" = keine Platte (idle-neutral).
func set_plate(text: String) -> void:
	plate_text = PlateLib.sanitize(text)
	if plate_text == "":
		if _plate_mi != null:
			_plate_mi.visible = false
		if _plate_label != null:
			_plate_label.visible = false
		return
	if _plate_mi == null:
		_plate_mi = MeshInstance3D.new()
		_plate_mi.name = "LicensePlate"
		var bm := BoxMesh.new()
		bm.size = Vector3(0.52, 0.16, 0.03)
		_plate_mi.mesh = bm
		_plate_mi.material_override = MatLib.get_mat("poi_white")
		_plate_mi.position = Vector3(0, 0.35, -1.81)
		_plate_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_plate_mi)
		_plate_label = Label3D.new()
		_plate_label.font = load("res://assets/fonts/Rubik-Bold.ttf")   # Kennzeichen (OFL) — sonst Engine-Font
		_plate_label.font_size = 32
		_plate_label.pixel_size = 0.003
		_plate_label.modulate = Color(0.05, 0.05, 0.05)
		_plate_label.outline_size = 0
		_plate_label.position = Vector3(0, 0.35, -1.84)
		_plate_label.rotation.y = PI   # Schrift zeigt nach hinten (−Z)
		add_child(_plate_label)
	_plate_label.text = plate_text
	_plate_mi.visible = true
	_plate_label.visible = true


func has_plate() -> bool:
	return _plate_mi != null and _plate_mi.visible


## Phase 28: Lowrider-Hydraulik-Stufe (0 = Serie, 1–3 = HydraulicLib).
func set_hydraulic(level: int) -> void:
	hydraulic_level = clampi(level, 0, HydraulicLib.MAX_LEVEL)


func has_hydraulic() -> bool:
	return hydraulic_level > 0


## Phase 26: Felgen-Stil (WheelLib) — Rad-Visual + Physics-Radius.
func set_wheel_style(id: String) -> void:
	var s := WheelLib.style_by_id(id)
	wheel_style = str(s["id"])
	var mat := WheelLib.material_for(wheel_style)
	for i in _wheel_vis.size():
		var vis := _wheel_vis[i]
		var cm := CylinderMesh.new()
		cm.top_radius = float(s["radius"])
		cm.bottom_radius = float(s["radius"])
		cm.height = float(s["width"])
		cm.radial_segments = 12
		vis.mesh = cm
		vis.material_override = mat
		if i < _wheels.size():
			if i < _wheel_base_radii.size():
				_wheel_base_radii[i] = float(s["radius"])
			_apply_tire_state(i)


## Einstieg (vom Greifer-E aufgerufen, wenn Fahrzeug nah).
func on_interact(player: Node) -> void:
	if _driver != null:
		return
	var p := player as PlayerController
	if p == null or p.is_dead() or p.is_interaction_locked() or p.process_mode == Node.PROCESS_MODE_DISABLED:
		return
	# Phase 28: eingezogenen Wagen besteigen = klauen → 2★ (GTA-Regel).
	if is_impounded:
		var svc := get_tree().get_first_node_in_group("impound_service")
		if svc != null and svc.has_method("steal"):
			svc.call("steal", self)
	_driver = p
	_camera_view = 0
	_apply_camera_view()
	_entry_elapsed = 0.0
	_entry_transition = true
	p.set_interaction_locked(true)
	var body_mesh := p.get_body_mesh()
	if body_mesh == null or not body_mesh.play_vehicle_transition(true):
		# Procedural rigs without the GLB action clip retain the old immediate
		# transition rather than leaving the player locked in an unavailable pose.
		_finish_entry_transition()
	else:
		Game.show_hint("Einsteigen… [E] abbrechen", ENTRY_TRANSITION_DURATION + 0.3)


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
	p.global_position = global_position + global_transform.basis.x * 2.2 + Vector3.UP * 0.5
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
	_skid_active = false
	Game.show_hint("Einstieg abgebrochen" if was_entering else "Ausgestiegen", 1.0)
	# Phase 87 (Audio): nur eine abgeschlossene Fahrt hat eine Tür zu schließen.
	if not was_entering:
		if _audio != null:
			_audio.door(false)
			_audio.tick(0.0, false, 0.0, 0.0)
		if has_node("/root/Radio"):
			get_node("/root/Radio").call("on_exit_vehicle", self)


func _on_body_entered(body: Node) -> void:
	# Phase 37 (HL2/GTA-Kern): Fahrzeug trifft Fleisch. Ein ~1,4-t-Sedan bei
	# Tempo ist kein Rempler, sondern ein kinetischer Wurf — Spieler und
	# NPCs werden per apply_damage("ram") katapultiert. Gilt für ALLE
	# Fahrmodi (vorher galt Schadens-Logik nur für die Polizei).
	# Pro Opfer 1 s Gnadenfrist (body_entered feuert pro Kontakt-Eintritt);
	# Niedermähen einer Gruppe bleibt möglich und bremst den Wagen.
	if _last_speed >= FLESH_MIN_SPEED and (body is PlayerController or (body is CharacterBody3D and body.is_in_group("npc"))):
		var key := body.get_instance_id()
		var last: float = float(_flesh_hits.get(key, -10.0))
		if _flesh_clock - last >= FLESH_PER_VICTIM_GRACE:
			if _flesh_hits.size() >= FLESH_MAX_TRACKED:
				_flesh_hits.clear()   # grob entsorgen (wenige Opfer, selten)
			_flesh_hits[key] = _flesh_clock
			var b3d := body as Node3D
			var dir: Vector3 = (b3d.global_position - global_position).normalized()
			dir.y = maxf(dir.y, 0.3)
			dir = dir.normalized()
			if body is PlayerController:
				var dmg := clampf(10.0 + _last_speed * 1.6, 18.0, 65.0)
				body.apply_damage(dmg, b3d.global_position + Vector3.UP, dir, "ram", false)
				Game.add_shake(0.6)
				Sound.play_flesh_hit(b3d.global_position)   # Phase 38
				Game.emit_danger(b3d.global_position, true)   # Phase 39: Zeugen geraten in Panik
				linear_velocity *= 0.72
			else:
				var dmg2 := clampf(16.0 + _last_speed * 2.6, 25.0, 140.0)
				var can_dismember := _last_speed >= 16.0
				# Phase 71: nur ein vom Spieler gefahrenes Fahrzeug zählt für den Kiez-Ruf.
				NpcDummy.attacker_is_player = _driver != null
				body.call("apply_damage", dmg2, b3d.global_position + Vector3.UP * 0.5, dir, "ram", can_dismember)
				NpcDummy.attacker_is_player = false
				Sound.play_flesh_hit(b3d.global_position)   # Phase 38
				Game.emit_danger(b3d.global_position, true)   # Phase 39: Zeugen geraten in Panik
				linear_velocity *= 0.78
	if _panel_cooldown > 0.0 or _last_speed < CRASH_SPEED:
		return
	_panel_cooldown = PANEL_COOLDOWN
	_detach_panel()
	Game.add_shake(0.5)
	Sound.play_ram(global_position)   # Phase 38: Crash-Sound (Panel-Treffer).
	Game.emit_danger(global_position, true)   # Phase 39: lauter Crash — Zeugen geraten in Panik
	# Phase 12: mit Tempo in eine Wand fahren reißt ein Loch hinein.
	if body is Destructible and has_node("/root/Destruction"):
		var contact := global_position + global_transform.basis.z * 2.0
		get_node("/root/Destruction").carve(contact, clampf(_last_speed * 0.16, 1.2, 3.4), _last_speed / 12.0)
	if body is RigidBody3D:
		var rb := body as RigidBody3D
		var dir := (rb.global_position - global_position).normalized()
		rb.apply_central_impulse(dir * _last_speed * rb.mass * 0.5)


## Wirft ein Karosserie-Panel ab (Gore-Pool, radialer Impuls).
func _detach_panel() -> void:
	if _panel_slots.is_empty():
		return
	var slot: Dictionary = _panel_slots[_panel_index % _panel_slots.size()]
	_panel_index += 1
	var xf := global_transform * Transform3D(Basis(), slot["pos"])
	var impulse := global_transform.basis.x * 60.0 + Vector3.UP * 80.0 + global_transform.basis.z * 40.0
	Gore.spawn_panel(slot["size"], xf, impulse * 8.0)


func is_driven() -> bool:
	return _driver != null


## ------------------------------------------------------------
## Phase 87 (Audio)
## ------------------------------------------------------------

## Motor/Sirene/Hupe/Reifen. KI-Fahrzeuge klingen nur in Kameranähe
## (Loop-Budget); Spielermotor und Sirenen haben Vorrang.
func _tick_audio(delta: float) -> void:
	if _audio == null:
		return
	if drive_mode == DriveMode.PLAYER:
		var on := _driver != null
		var throttle := _last_throttle if on else 0.0
		_audio.tick(delta, on, VehicleAudio.car_rpm(_last_speed, throttle),
			(0.35 + 0.65 * absf(throttle)) if on else 0.0)
		_audio.horn(on and not Game.input_blocked() and Input.is_action_pressed("horn"), delta)
		_audio.skid(on and _skid_active, _skid_intensity, delta)
		_audio.siren(false)
		return
	_audio_timer -= delta
	if _audio_timer <= 0.0:
		_audio_timer = 0.5
		_audio_near = _near_camera(AI_AUDIO_RANGE)
		_siren_near = _near_camera(AI_SIREN_RANGE)
		_audio.base_pitch = _engine_pitch_for(vehicle_id)
	var police := drive_mode == DriveMode.POLICE
	var moving := _last_speed > 0.4
	# Polizei: Sirene statt Motor (spart einen Loop-Slot je Wagen).
	_audio.tick(delta, _audio_near and moving and not police,
		VehicleAudio.car_rpm(_last_speed, 0.5 if moving else 0.0), 0.55)
	_audio.siren(police and _siren_near)


func _near_camera(range_m: float) -> bool:
	if not is_inside_tree():
		return false
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return false   # Headless/Tests: KI-Fahrzeuge bleiben stumm
	return global_position.distance_to(cam.global_position) <= range_m


## Grund-Tonhöhe des Motors nach Fahrzeugtyp (LKW tiefer, Sportwagen höher).
func _engine_pitch_for(id: String) -> float:
	if id.contains("truck") or id.contains("lkw") or id.contains("firetruck") \
			or id.contains("feuerwehr") or id.contains("ambulance") or id.contains("rettung") \
			or id.contains("garbage") or id.contains("muell") or id.contains("tow") \
			or id.contains("van") or id.contains("transporter") or id.contains("deliver") \
			or id.contains("liefer"):
		return 0.80
	if id.contains("race") or id.contains("renner") or id.contains("sport") or id.contains("flitzer"):
		return 1.18
	return 1.0


## Dauerschall beenden (Pooling/Despawn durch den TrafficManager).
func stop_audio() -> void:
	if _audio != null:
		_audio.stop_all()


## Audio-Status (Tests/Diagnose).
func get_audio() -> VehicleAudio:
	return _audio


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
	if p == null or not is_instance_valid(p):
		return
	p.global_position = global_position + global_transform.basis.x * 2.2 + Vector3.UP * 0.5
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


## Phase 83: Kofferraum (legt ihn beim ersten Aufruf an, gleicht die ID ab).
func get_trunk() -> VehicleTrunk:
	if _trunk == null:
		_trunk = VehicleTrunk.new()
		_trunk.vehicle = self
		_trunk.position = Vector3(0, 0.6, 1.95)
		add_child(_trunk)
	if _trunk.vehicle_id != vehicle_id:
		_trunk.set_vehicle_id(vehicle_id)
	return _trunk


func get_speed() -> float:
	return _last_speed


## Hauben-Interaktionsvertrag für PlayerController. Die Aktion ist nur an der
## Fahrzeugfront, bei geradem Sprintanlauf und quasi stehendem Auto verfügbar.
## Punkte sind fahrzeuglokal, damit Physikbewegungen während des kurzen Clips
## nicht zu Weltkoordinaten-Drift führen.
func get_hood_slide_path(player: CharacterBody3D) -> Dictionary:
	if player == null or not is_instance_valid(player):
		return {}
	for no_hood_type in ["bus", "tram", "rtw", "ambulance", "lfw", "firetruck", "tow", "truck", "lkw", "garbage", "muell", "van", "transporter", "delivery"]:
		if vehicle_id.contains(no_hood_type):
			return {}
	if linear_velocity.length() > 2.0 or _last_speed > 2.0:
		return {}
	var local_player := to_local(player.global_position)
	if local_player.z < -3.15 or local_player.z > -2.0 or absf(local_player.x) > 0.78:
		return {}
	var local_velocity := global_transform.basis.inverse() * player.velocity
	if local_velocity.z < 2.4 or absf(local_velocity.x) > local_velocity.z * 0.65:
		return {}
	var side := 1.0 if local_player.x >= 0.0 else -1.0
	return {
		"from": local_player,
		"control": Vector3(local_player.x * 0.35, local_player.y + 2.0, -1.35),
		"to": Vector3(side * 1.38, local_player.y, -1.18),
		"duration": 0.82,
	}


# ------------------------------------------------------------
# Phase 11: Tuning-Upgrades (Motor / Lackierung / Panzerung)
# ------------------------------------------------------------

func set_engine_level(level: int) -> void:
	engine_level = clampi(level, 0, 3)


func set_armor_level(level: int) -> void:
	armor_level = clampi(level, 0, 2)
	mass = 900.0 + float(armor_level) * 250.0   # Panzerung = mehr Masse


func set_paint(color: Color) -> void:
	paint_color = color
	_apply_paint()


func _apply_paint() -> void:
	if _chassis_mi == null:
		return
	# Phase 33/52: Skin-Karosserie — Modell-Lackierung per Default (alle
	# Surface-Overrides leer), Wunsch-Lack tönt die Oberflächen ein.
	if _skinned and _chassis_mi.mesh != null:
		var n := _chassis_mi.mesh.get_surface_count()
		if paint_color == Color(0, 0, 0):
			for i in n:
				_chassis_mi.set_surface_override_material(i, null)
			return
		if _paint_originals.is_empty():
			for i in n:
				_paint_originals.append(_chassis_mi.mesh.surface_get_material(i))
		for i in n:
			var orig: Material = _paint_originals[i]
			var sm := StandardMaterial3D.new()
			if orig is StandardMaterial3D:
				sm = (orig as StandardMaterial3D).duplicate()
			sm.albedo_color = paint_color
			_chassis_mi.set_surface_override_material(i, sm)
		return
	if paint_color == Color(0, 0, 0):
		_chassis_mi.material_override = MatLib.get_mat("police" if is_police_car else "metal")
	else:
		var m := StandardMaterial3D.new()
		m.albedo_color = paint_color
		m.metallic = 0.6
		m.roughness = 0.35
		_chassis_mi.material_override = m


func get_upgrade_data() -> Dictionary:
	return {"engine": engine_level, "armor": armor_level, "tires_bulletproof": tires_bulletproof,
		"tires_low_grip": tires_low_grip, "tire_smoke": tire_smoke_color,
		"neon": neon_color_id, "wheels": wheel_style,
		"xenon": xenon_color_id, "plate": plate_text,
		"hydraulic": hydraulic_level,
		"paint": [paint_color.r, paint_color.g, paint_color.b]}


func apply_upgrade_data(d: Dictionary) -> void:
	set_engine_level(int(d.get("engine", 0)))
	set_armor_level(int(d.get("armor", 0)))
	set_bulletproof_tires(bool(d.get("tires_bulletproof", false)))
	set_low_grip(bool(d.get("tires_low_grip", false)))
	set_tire_smoke(str(d.get("tire_smoke", "")))
	set_neon(str(d.get("neon", "")))
	set_wheel_style(str(d.get("wheels", "stock")))
	set_xenon(str(d.get("xenon", "")))
	set_plate(str(d.get("plate", "")))
	set_hydraulic(int(d.get("hydraulic", 0)))
	var p: Array = d.get("paint", [0.0, 0.0, 0.0])
	set_paint(Color(float(p[0]), float(p[1]), float(p[2])))


## Box append (CW-Winding) für das Chassis-Merge.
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
