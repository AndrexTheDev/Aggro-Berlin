class_name TrafficManager
extends Node3D
## ============================================================
## TrafficManager — Verkehr & Polizei-Eskalation (Phase 6)
## ------------------------------------------------------------
## PERFORMANCE:
##  * Hartes Budget: max 6 Verkehrs-Autos + max 2 Polizei-Wagen.
##    Free-List-Reuse (kein queue_free im Betrieb -> keine GC-Spikes).
##  * Verwaltung nur 1 Hz, Distanz-Checks einfach; Autos fahren per
##    Seek-Servo + 1 Raycast (SandboxVehicle), kein Pfadfinder.
##  * Verkehr spawnt nur auf echten ROAD-Chunks (ChunkGenerator.zone_at),
##    despawn > 170 m. Polizei-Ziel = Wanted-Level - 2 (ab Level 3).
##  * Straßensperre ab Level 4: 3 Barrieren (StaticBody, Layer 1) quer
##    zur Straße, einmalig pro Eskalation; bei Level < 4 wieder frei.
## ============================================================

const MAX_TRAFFIC := 10
const MAX_POLICE_CARS := 2
const SPAWN_MIN := 40.0
const SPAWN_MAX := 90.0
const DESPAWN := 170.0
const LANE_OFFSET := 2.0
const ROADBLOCK_AHEAD := 42.0

var _traffic: Array[SandboxVehicle] = []
var _traffic_free: Array[SandboxVehicle] = []
var _police: Array[SandboxVehicle] = []
var _police_free: Array[SandboxVehicle] = []
var _roadblock: Node3D = null
var _player: Node3D = null
var _timer: float = 0.0
var _rng := RandomNumberGenerator.new()
## Seed für reproduzierbares Verkehrsgeschehen (Tests/Audit); Export überschreibbar.
@export var world_seed: int = 20261208
## Phase 23: GTA-Straßensperren — Polizeiautos + Nagelstreifen, Chance
## pro Takt, ab 3 Sternen. force_manage() baut deterministisch (Test).
var _roadblock_cars: Array[SandboxVehicle] = []
var _roadblock_force: bool = false
var _roadblock_timer: float = 0.0
var _spike_area: Area3D = null


func _ready() -> void:
	_rng.seed = world_seed
	_player = get_tree().get_first_node_in_group("player") as Node3D
	add_to_group("traffic_manager")


func _process(delta: float) -> void:
	_timer += delta
	if _timer < 1.0:
		return
	_timer = 0.0
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	if _player == null:
		return
	_manage()


func _manage() -> void:
	var ppos := _player.global_position
	_despawn_far(ppos)
	_spawn_traffic(ppos)
	_manage_police(ppos)
	_manage_roadblock(ppos)


# ------------------------------------------------------------
# Despawn (Free-List) + Reaktivierung
# ------------------------------------------------------------

func _despawn_far(ppos: Vector3) -> void:
	for i in range(_traffic.size() - 1, -1, -1):
		var v := _traffic[i]
		if not is_instance_valid(v) or v.global_position.distance_to(ppos) > DESPAWN:
			if is_instance_valid(v):
				_deactivate(v)
				_traffic_free.append(v)
			_traffic.remove_at(i)
	for i in range(_police.size() - 1, -1, -1):
		var v := _police[i]
		if not is_instance_valid(v) or v.global_position.distance_to(ppos) > DESPAWN:
			if is_instance_valid(v):
				_deactivate(v)
				_police_free.append(v)
			_police.remove_at(i)


func _deactivate(v: SandboxVehicle) -> void:
	v.process_mode = Node.PROCESS_MODE_DISABLED
	v.stop_audio()   # Phase 87: Motor-/Sirenen-Loop darf nicht weiterlaufen
	v.freeze = true
	v.visible = false
	v.collision_layer = 0
	v.collision_mask = 0
	v.linear_velocity = Vector3.ZERO
	v.angular_velocity = Vector3.ZERO
	v.drive_mode = SandboxVehicle.DriveMode.PLAYER


func _activate(v: SandboxVehicle, pos: Vector3, rot_y: float) -> void:
	v.process_mode = Node.PROCESS_MODE_INHERIT
	v.freeze = false
	v.visible = true
	v.collision_layer = 16
	v.collision_mask = 1 | 2 | 4 | 8 | 16
	v.global_position = pos
	v.rotation = Vector3(0, rot_y, 0)
	v.linear_velocity = Vector3.ZERO
	v.angular_velocity = Vector3.ZERO
	v.sleeping = false


# ------------------------------------------------------------
# Verkehr auf ROAD-Chunks
# ------------------------------------------------------------

func _spawn_traffic(ppos: Vector3) -> void:
	# Phase 31: Tagesplan — Rush-Hour voll, nachts weniger Verkehr.
	var target := LifeLib.traffic_target(int(round(MAX_TRAFFIC * Game.gfx_npc_density())), _current_hour())   # Phase 78
	# Überschüssige Autos (Nacht) despawnen.
	while _traffic.size() > target:
		var excess: SandboxVehicle = _traffic.pop_back()
		_deactivate(excess)
	var guard := 0
	while _traffic.size() < target and guard < 150:
		guard += 1
		var row := _pick_road_row(ppos)
		if row == 999999:
			return
		var dir_sign := 1.0 if _rng.randf() < 0.5 else -1.0
		# Rechtsverkehr: +X fährt auf Spur z-2, -X auf Spur z+2.
		var lane_z := row * WorldChunk.CHUNK_SIZE - dir_sign * LANE_OFFSET
		var along := _rng.randf_range(SPAWN_MIN, SPAWN_MAX) * (1.0 if _rng.randf() < 0.5 else -1.0)
		var sx := ppos.x + along
		var coord := Vector2i(int(round(sx / WorldChunk.CHUNK_SIZE)), row)
		if ChunkGenerator.zone_at(coord) != WorldChunk.Zone.ROAD:
			continue
		var pos := Vector3(sx, 0.6, lane_z)
		if pos.distance_to(ppos) < SPAWN_MIN * 0.5:
			continue
		# Abstand nur INNERHALB einer Spur: Gegenverkehr auf der Nachbarsspur
		# (LANE_OFFSET 2 m, also 4 m Abstand) ist legal und löste mit der
		# früheren 3D-Distanzregel massenhaft Rejects aus (phase6: Füllrate
		# bricht ein). Gleiche Spur (|dz| < 1 m) verlangt 8 m — sonst
		# wanderten zwei Wagen ~1.7 m Abstand auf einer Lane (PhysicsValidator:
		# Spawn-Freiraum belegt). Guard 150 statt 60, damit Rejects
		# aufgeholt werden — Rush-Hour-Dichte (phase6) bleibt erreichbar.
		var too_close := false
		for tv in _traffic:
			if is_instance_valid(tv):
				if absf(tv.global_position.z - lane_z) < 1.0 \
						and absf(tv.global_position.x - sx) < 8.0:
					too_close = true
					break
		if too_close:
			continue
		var v := _get_free(_traffic_free, false)
		# Forward (+Z) auf ±X ausrichten: +X -> rot +90°, -X -> rot -90°.
		var rot_y := PI * 0.5 if dir_sign > 0.0 else -PI * 0.5
		_activate(v, pos, rot_y)
		v.setup_traffic(Vector3(dir_sign, 0, 0), lane_z)
		_traffic.append(v)


## Wählt eine nahe ROAD-Zeile (coord.y % 4 == 0), die nicht Wasser ist.
func _pick_road_row(ppos: Vector3) -> int:
	var prow := int(round(ppos.z / WorldChunk.CHUNK_SIZE))
	var candidates: Array[int] = []
	for r in range(prow - 3, prow + 4):
		if r % 4 == 0:
			candidates.append(r)
	if candidates.is_empty():
		return 999999
	return candidates[_rng.randi_range(0, candidates.size() - 1)]


## Phase 31: Spielstunde für den Tagesplan (Default 8 Uhr = Rush, wenn
## keine DayNight im Baum ist — hält Tests deterministisch bei voller Dichte).
func _current_hour() -> float:
	var dn := get_tree().get_first_node_in_group("day_night")
	if dn != null and dn.has_method("get_hour"):
		return float(dn.call("get_hour"))
	return 8.0


# ------------------------------------------------------------
# Polizei-Verfolgung (ab Wanted-Level 3)
# ------------------------------------------------------------

func _manage_police(ppos: Vector3) -> void:
	var target := clampi(Game.wanted_level - 2, 0, MAX_POLICE_CARS)
	# Überschüssige Wagen despawnen.
	while _police.size() > target:
		var v: SandboxVehicle = _police.pop_back()
		_deactivate(v)
		_police_free.append(v)
	var guard := 0
	while _police.size() < target and guard < 12:
		guard += 1
		var ang := _rng.randf() * TAU
		var rad := _rng.randf_range(30.0, 50.0)
		var pos := ppos + Vector3(cos(ang) * rad, 0.6, sin(ang) * rad)
		var v := _get_free(_police_free, true)
		# Wagen gleich zum Spieler ausrichten (Forward -Z), damit die
		# Verfolgung sofort greift statt erst umständlich zu drehen.
		var to_p := ppos - pos
		var rot_y := atan2(to_p.x, to_p.z)
		_activate(v, pos, rot_y)
		v.setup_police(_player)
		_police.append(v)


# ------------------------------------------------------------
# Straßensperre (ab Wanted-Level 4)
# ------------------------------------------------------------

func _manage_roadblock(ppos: Vector3) -> void:
	var level := Game.wanted_level
	# Unter 3 Sternen: alles abbauen (GTA5: Sperren ab 3★).
	if level < 3:
		_clear_roadblock()
		_roadblock_timer = 0.0
		return
	# Bestehende Sperre: bleibt solange nah; Autos verfolgen bei Annäherung.
	if _roadblock != null and is_instance_valid(_roadblock):
		_activate_roadblock_cars(ppos)
		if _roadblock.global_position.distance_to(ppos) < PoliceLib.ROADBLOCK_KEEP:
			return
		_clear_roadblock()
	# Neue Sperre: force (Test) oder Chance-Wurf im Takt (GTA 12/18/30 %).
	if _roadblock_force:
		_build_roadblock(ppos)
		return
	_roadblock_timer += 1.0
	if _roadblock_timer >= PoliceLib.ROADBLOCK_COOLDOWN:
		_roadblock_timer = 0.0
		if _rng.randf() < PoliceLib.roadblock_chance(level):
			_build_roadblock(ppos)


func _clear_roadblock() -> void:
	if _roadblock != null and is_instance_valid(_roadblock):
		_roadblock.queue_free()
	_roadblock = null
	_roadblock_cars.clear()
	_spike_area = null


## Polizisten steigen nach: nahe Sperren-Wagen nehmen die Verfolgung auf.
func _activate_roadblock_cars(ppos: Vector3) -> void:
	for v in _roadblock_cars:
		if v != null and is_instance_valid(v) and v.drive_mode != SandboxVehicle.DriveMode.POLICE:
			if v.global_position.distance_to(ppos) < 28.0:
				v.setup_police(_player)


func _build_roadblock(ppos: Vector3) -> void:
	var row := _pick_road_row(ppos)
	if row == 999999:
		return
	var road_z := row * WorldChunk.CHUNK_SIZE
	var block_x := ppos.x + PoliceLib.ROADBLOCK_AHEAD
	var root := Node3D.new()
	root.name = "Roadblock"
	root.position = Vector3(block_x, 0, road_z)
	# 3 Beton-Barrieren quer zur Fahrtrichtung (P6-Vertrag bleibt).
	for zoff in [-2.6, 0.0, 2.6]:
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		body.position = Vector3(0, 0.5, zoff)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.6, 1.0, 2.4)
		mi.mesh = bm
		mi.material_override = MatLib.get_mat("hazard")
		body.add_child(mi)
		var col := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(0.6, 1.0, 2.4)
		col.shape = bs
		body.add_child(col)
		root.add_child(body)
	# Phase 23: quer gestellte Polizeiautos (3★: 2, 4-5★: 4).
	var n := PoliceLib.roadblock_cars(Game.wanted_level)
	for i in n:
		var v := SandboxVehicle.new()
		v.is_police_car = true
		v.drive_mode = SandboxVehicle.DriveMode.TRAFFIC
		v.cruise_speed = 0.0
		var zoff := -3.0 + float(i) * (6.0 / maxf(1.0, float(n - 1)))
		v.position = Vector3(1.6, 0.6, zoff)
		v.rotation.y = PI * 0.5     # quer zur Straße (Länge blockt)
		root.add_child(v)
		_roadblock_cars.append(v)
	# Phase 23: Nagelstreifen hinter den Barrieren (Area, trifft Fahrzeuge).
	if PoliceLib.has_spike_strip(Game.wanted_level):
		var area := Area3D.new()
		area.name = "SpikeStrip"
		area.collision_layer = 0
		area.collision_mask = 16
		area.position = Vector3(-3.0, 0.1, 0)
		var smi := MeshInstance3D.new()
		var sbm := BoxMesh.new()
		sbm.size = Vector3(0.5, 0.08, 8.0)
		smi.mesh = sbm
		smi.material_override = MatLib.get_mat("hazard")
		area.add_child(smi)
		var scol := CollisionShape3D.new()
		var sbs := BoxShape3D.new()
		sbs.size = Vector3(0.8, 0.4, 8.0)
		scol.shape = sbs
		area.add_child(scol)
		area.body_entered.connect(_on_spike_hit)
		root.add_child(area)
		_spike_area = area
	add_child(root)
	_roadblock = root
	Game.show_hint("Straßensperre! Nagelstreifen — ausweichen oder Reifen platzen", 2.5)


## Nagelstreifen platzt Reifen (nur SandboxVehicle; Panzer/Tram immun).
func _on_spike_hit(body: Node) -> void:
	if body is SandboxVehicle:
		(body as SandboxVehicle).burst_tires()


# ------------------------------------------------------------
# Pool-Helfer + Status-Getter
# ------------------------------------------------------------

const CIVIL_IDS := ["kiez_wagen_1", "kiez_suv", "kiez_sport", "delivery", "van", "hatchback", "sedan_sports", "race"]

func _get_free(free_list: Array, police: bool) -> SandboxVehicle:
	for i in range(free_list.size() - 1, -1, -1):
		var v: SandboxVehicle = free_list[i]
		if v.is_police_car == police:
			free_list.remove_at(i)
			return v
	var v := SandboxVehicle.new()
	v.is_police_car = police
	# Phase 52: ziviler Verkehr bekommt echte GLB-Karosserien (Vielfalt).
	if not police:
		v.vehicle_id = CIVIL_IDS[randi() % CIVIL_IDS.size()]
	add_child(v)
	return v


func get_traffic_count() -> int:
	return _traffic.size()


func get_police_car_count() -> int:
	return _police.size()


func has_roadblock() -> bool:
	return _roadblock != null and is_instance_valid(_roadblock)


func force_manage() -> void:
	_roadblock_force = true
	_manage()
	_roadblock_force = false


## Phase 23: Test-/Status-Getter für die Straßensperre.
func get_roadblock_car_count() -> int:
	return _roadblock_cars.size()


func has_spike_strip() -> bool:
	return _spike_area != null and is_instance_valid(_spike_area)
