class_name BoatHaulService
extends Node3D
## ============================================================
## BoatHaulService — Boots-Spedition (Phase 26)
## ------------------------------------------------------------
## GTA 6 (gta.guide/ShowGamer/GameRant): Boot auf Trailer kann nicht
## bestiegen werden — rückwärts die Rampe ins Wasser, Boot lösen,
## besteigen; wieder aufladen = Zwei-Wege-System. Berlin: Trailer+Boot
## spawnen, an Wagen hängen (≤4 m/≤3 m/s), zur Spree-Launchzone
## (≤14 m/≤2 m/s) → Boot zu Wasser, zurück an den Trailer (≤7 m/≤2 m/s)
## = aufgeladen, zur Reederei Treptow (≤9 m/≤2 m/s) → 60×(L+1)².
## Aussteigen hängt ab (Job läuft weiter, P25-Muster).
## ------------------------------------------------------------
## PERFORMANCE: 1 Trailer + 1 Boot + 2 Zonen-Marker nur während des
## Jobs. 3 Distanz-Checks pro Physik-Tick, kein Joint-Solver.
## ============================================================

enum State { IDLE, TO_HITCH, TO_WATER, LAUNCHED, TO_DEPOT }

var _state: State = State.IDLE
var _level: int = 1
var _trailer: SandboxBoatTrailer = null
var _boat: SandboxBoat = null
var _car: SandboxVehicle = null
var _launch_marker: MeshInstance3D = null
var _depot_marker: MeshInstance3D = null
var _launch_pos: Vector3 = Vector3.ZERO
var _loaded: bool = true
var _timer: float = 0.0
var _delivered: int = 0
var _earnings: int = 0
var _best_level: int = 0
var _player: PlayerController = null
var _canvas: CanvasLayer = null
var _label: Label = null


func _ready() -> void:
	add_to_group("boat_haul_service")
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	_build_hud()


func _build_hud() -> void:
	_canvas = CanvasLayer.new()
	_canvas.layer = 12
	add_child(_canvas)
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 16)
	_label.position = Vector2(20, 570)
	_label.visible = false
	_canvas.add_child(_label)


## Vom KiezFon-Kontakt „Boots-Spedition" (service: boat_haul) gerufen.
func start() -> void:
	if _state != State.IDLE:
		Game.show_hint("Boots-Spedition läuft schon — erst abliefern", 1.8)
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as PlayerController
	if _player == null:
		return
	var race := get_tree().get_first_node_in_group("race_system")
	if race != null and race.has_method("is_active") and race.call("is_active"):
		Game.show_hint("Erst das Rennen beenden — dann Boote fahren", 2.2)
		return
	_level = 1
	_spawn_pair()
	_next_launch()
	_spawn_markers()
	_label.visible = true
	Game.show_hint("Boots-Spedition! Wagen nehmen, Trailer hängen → Boot zur blauen Wasserzone, dann aufgeladen zur gelben Reederei", 4.5)


func _spawn_pair() -> void:
	if _trailer != null and is_instance_valid(_trailer):
		_trailer.queue_free()
	if _boat != null and is_instance_valid(_boat):
		_boat.queue_free()
	var host := get_tree().current_scene
	if host == null:
		host = get_parent()
	_trailer = SandboxBoatTrailer.new()
	_trailer.name = "BootsTrailer"
	host.add_child(_trailer)
	_trailer.global_position = _player.global_position + Vector3(6.0, 0.9, 6.0)
	_boat = SandboxBoat.new()
	_boat.name = "SpeditionsBoot"
	host.add_child(_boat)
	_load_boat_on_trailer()


## Boot sitzt eingefroren auf dem Trailer-Bett (GTA: nicht besteigbar).
func _load_boat_on_trailer() -> void:
	_loaded = true
	_boat.freeze = true
	_boat.drive_mode = SandboxBoat.DriveMode.MOORED
	_boat.global_position = _trailer.global_position + Vector3.UP * BoatTrailerLib.BOAT_UP
	_boat.rotation.y = _trailer.rotation.y
	_boat.linear_velocity = Vector3.ZERO
	_boat.angular_velocity = Vector3.ZERO


func _next_launch() -> void:
	var bs := get_tree().get_first_node_in_group("boat_service")
	if bs != null and bs.has_method("water_spot_near"):
		_launch_pos = bs.call("water_spot_near", _player.global_position)
	else:
		_launch_pos = _player.global_position + Vector3(40.0, 0.4, 0.0)
	_timer = BoatTrailerLib.time_for_level(_level)
	_state = State.TO_HITCH
	_update_label()


func _spawn_markers() -> void:
	_launch_marker = _make_zone(_launch_pos, Color(0.2, 0.5, 0.95, 0.5), BoatTrailerLib.LAUNCH_RADIUS)
	_depot_marker = _make_zone(BoatTrailerLib.depot_pos(), Color(0.95, 0.8, 0.1, 0.5), BoatTrailerLib.DROP_RADIUS)


func _make_zone(at: Vector3, col: Color, radius: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = 0.1
	cm.radial_segments = 24
	mi.mesh = cm
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.global_position = at + Vector3(0, 0.08, 0)
	return mi


## Findet den Wagen, den der Spieler gerade fährt (beliebiges Auto).
func _find_driven_car() -> SandboxVehicle:
	if _car != null and is_instance_valid(_car) and _car.is_driven():
		return _car
	if _car != null and is_instance_valid(_car) and _car.body_entered.is_connected(_on_car_hit):
		_car.body_entered.disconnect(_on_car_hit)
	_car = null
	for v in get_tree().get_nodes_in_group("vehicle"):
		var sv := v as SandboxVehicle
		if sv != null and sv.is_driven():
			_car = sv
			if not _car.body_entered.is_connected(_on_car_hit):
				_car.body_entered.connect(_on_car_hit)
			return _car
	return null


func _on_car_hit(_body: Node) -> void:
	if _trailer != null and _trailer.is_hitched() and _car != null and _car.get_speed() > BoatTrailerLib.UNHITCH_SPEED:
		_trailer.unhitch()
		Game.show_hint("Haken abgerissen — zu hart gefahren!", 2.5)


func _launch() -> void:
	_loaded = false
	_boat.freeze = false
	_boat.global_position = _launch_pos
	_boat.drive_mode = SandboxBoat.DriveMode.MOORED
	_boat.linear_velocity = Vector3.ZERO
	_state = State.LAUNCHED
	Game.show_hint("Boot zu Wasser! Fahr es raus — zum Aufladen zurück an den Trailer (langsam)", 3.5)


func _reload_boat() -> void:
	_load_boat_on_trailer()
	_state = State.TO_DEPOT
	Game.show_hint("Boot aufgeladen! Zur gelben Depotzone an der Reederei Treptow", 3.0)


func _deliver() -> void:
	var reward := BoatTrailerLib.reward_for_level(_level)
	Game.add_money(reward)
	_delivered += 1
	_earnings += reward
	_best_level = maxi(_best_level, _level)
	Game.show_mission_passed("Boots-Spedition Stufe %d" % _level, "+€ %d  ·  Boot abgeliefert" % reward)
	_level += 1
	# Nächste Ladung: Paar frisch neben den Spieler, neue Wasserzone.
	_trailer.unhitch()
	_trailer.global_position = _player.global_position + Vector3(6.0, 0.9, 6.0)
	_load_boat_on_trailer()
	_next_launch()
	if _launch_marker != null and is_instance_valid(_launch_marker):
		_launch_marker.global_position = _launch_pos + Vector3(0, 0.08, 0)


func _physics_process(delta: float) -> void:
	if _state == State.IDLE:
		return
	if _trailer == null or not is_instance_valid(_trailer) or _boat == null or not is_instance_valid(_boat):
		_fail("Trailer/Boot verloren — Boots-Spedition abgebrochen")
		return
	_timer -= delta
	if _timer <= 0.0:
		_fail("Zeit abgelaufen — Boots-Spedition abgebrochen")
		return
	var car := _find_driven_car()
	var spd := car.get_speed() if car != null else 0.0
	# Hängen in jedem Zustand möglich (Aussteigen hat abgehängt).
	if car != null and not _trailer.is_hitched():
		if BoatTrailerLib.can_hitch(car.global_position.distance_to(_trailer.global_position), spd):
			_trailer.hitch()
			Game.show_hint("Boots-Trailer dran!", 1.8)
	elif car == null and _trailer.is_hitched():
		_trailer.unhitch()   # geparkt — Job läuft weiter (Spieler z.B. im Boot)
	# Kinematisches Folgen (TowService-Muster).
	if _trailer.is_hitched() and car != null:
		var fwd := car.global_transform.basis.z
		_trailer.global_position = car.global_position - fwd * BoatTrailerLib.FOLLOW_DIST + Vector3.UP * 0.5
		_trailer.rotation.y = car.rotation.y
	if _loaded:
		_boat.global_position = _trailer.global_position + Vector3.UP * BoatTrailerLib.BOAT_UP
		_boat.rotation.y = _trailer.rotation.y
	match _state:
		State.TO_HITCH:
			if _trailer.is_hitched():
				_state = State.TO_WATER
		State.TO_WATER:
			if BoatTrailerLib.can_launch(_trailer.global_position.distance_to(_launch_pos), spd):
				_launch()
		State.LAUNCHED:
			var bspd := _boat.linear_velocity.length()
			if BoatTrailerLib.can_load(_boat.global_position.distance_to(_trailer.global_position), bspd):
				_reload_boat()
		State.TO_DEPOT:
			if _trailer.is_hitched() and BoatTrailerLib.can_drop(_trailer.global_position.distance_to(BoatTrailerLib.depot_pos()), spd):
				_deliver()
				return
	_update_label()


func _fail(reason: String) -> void:
	Game.show_hint(reason, 3.0)
	if _trailer != null and is_instance_valid(_trailer):
		_trailer.queue_free()
	_trailer = null
	if _boat != null and is_instance_valid(_boat):
		_boat.queue_free()
	_boat = null
	if _launch_marker != null and is_instance_valid(_launch_marker):
		_launch_marker.queue_free()
	_launch_marker = null
	if _depot_marker != null and is_instance_valid(_depot_marker):
		_depot_marker.queue_free()
	_depot_marker = null
	if _car != null and is_instance_valid(_car) and _car.body_entered.is_connected(_on_car_hit):
		_car.body_entered.disconnect(_on_car_hit)
	_car = null
	_loaded = true
	_state = State.IDLE
	_level = 1
	_label.visible = false


func _update_label() -> void:
	match _state:
		State.TO_HITCH:
			_label.text = "Boots-Spedition L%d: Wagen nehmen → Trailer hängen  ·  %.0f s" % [_level, _timer]
		State.TO_WATER:
			_label.text = "Boots-Spedition L%d: → blaue Wasserzone (Boot zu Wasser)  ·  %.0f s" % [_level, _timer]
		State.LAUNCHED:
			_label.text = "Boots-Spedition L%d: Boot zurück an den Trailer laden  ·  %.0f s" % [_level, _timer]
		State.TO_DEPOT:
			_label.text = "Boots-Spedition L%d: → gelbe Reederei-Depotzone  ·  %.0f s  ·  %d geliefert" % [_level, _timer, _delivered]


# ------------------------------------------------------------
# Persistenz + Test-/Status-Getter
# ------------------------------------------------------------

func get_save_data() -> Dictionary:
	return {"delivered": _delivered, "earnings": _earnings, "best_level": _best_level}


func load_save_data(d: Dictionary) -> void:
	_delivered = int(d.get("delivered", 0))
	_earnings = int(d.get("earnings", 0))
	_best_level = int(d.get("best_level", 0))


func get_state() -> State:
	return _state


func get_level() -> int:
	return _level


func get_delivered() -> int:
	return _delivered


func get_earnings() -> int:
	return _earnings


func get_trailer() -> SandboxBoatTrailer:
	return _trailer


func get_boat() -> SandboxBoat:
	return _boat


func get_launch_pos() -> Vector3:
	return _launch_pos


func is_loaded() -> bool:
	return _loaded


func is_active() -> bool:
	return _state != State.IDLE
