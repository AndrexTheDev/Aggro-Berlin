class_name TrailerService
extends Node3D
## ============================================================
## TrailerService — Kiez-Spedition / Anhänger-Job (Phase 25)
## ------------------------------------------------------------
## GTA Tow Hitch (Game8/Games Wiki): rückwärts an den Anhänger
## (≤4 m, ≤3 m/s) → automatisch eingehängt, Fracht zur Zielzone,
## Abhängen auch während der Fahrt (Aussteigen) oder bei hartem
## Ruck (>16 m/s Crash). Belohnung 40×(L+1)². Muster: TowService.
## ------------------------------------------------------------
## PERFORMANCE: 1 Anhänger + 1 Zonen-Marker nur während des Jobs.
## 2 Distanz-Checks pro Physik-Tick, kein Joint-Solver.
## ============================================================

enum State { IDLE, TO_HITCH, HAULING }

var _state: State = State.IDLE
var _level: int = 1
var _trailer: SandboxTrailer = null
var _car: SandboxVehicle = null
var _zone_marker: MeshInstance3D = null
var _drop_pos: Vector3 = Vector3.ZERO
var _timer: float = 0.0
var _time_limit: float = 0.0
var _delivered: int = 0
var _earnings: int = 0
var _best_level: int = 0
var _player: PlayerController = null
var _rng := RandomNumberGenerator.new()
var _canvas: CanvasLayer = null
var _label: Label = null


func _ready() -> void:
	add_to_group("trailer_service")
	_rng.seed = 252526
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	_build_hud()


func _build_hud() -> void:
	_canvas = CanvasLayer.new()
	_canvas.layer = 12
	add_child(_canvas)
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 16)
	_label.position = Vector2(20, 510)
	_label.visible = false
	_canvas.add_child(_label)


## Vom KiezFon-Kontakt „Kiez-Spedition" (service: trailer) gerufen.
func start() -> void:
	if _state != State.IDLE:
		Game.show_hint("Spedition läuft schon — Fracht erst abliefern", 1.8)
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as PlayerController
	if _player == null:
		return
	var race := get_tree().get_first_node_in_group("race_system")
	if race != null and race.has_method("is_active") and race.call("is_active"):
		Game.show_hint("Erst das Rennen beenden — dann Fracht fahren", 2.2)
		return
	_level = 1
	_spawn_trailer()
	_next_target()
	_label.visible = true
	Game.show_hint("Spedition! Wagen nehmen, rückwärts an den Anhänger (langsam!) → Fracht zur blauen Zone", 4.0)


func _spawn_trailer() -> void:
	if _trailer != null and is_instance_valid(_trailer):
		_trailer.queue_free()
	_trailer = SandboxTrailer.new()
	_trailer.name = "KiezAnhänger"
	var host := get_tree().current_scene
	if host == null:
		host = get_parent()
	host.add_child(_trailer)
	_trailer.global_position = _player.global_position + Vector3(6.0, 0.9, 6.0)


func _next_target() -> void:
	_drop_pos = TrailerLib.target_pos(_player.global_position, _rng, _level)
	_spawn_zone()
	_time_limit = TrailerLib.time_for_level(_level)
	_timer = _time_limit
	_state = State.TO_HITCH
	_update_label()


func _spawn_zone() -> void:
	if _zone_marker != null and is_instance_valid(_zone_marker):
		_zone_marker.queue_free()
	_zone_marker = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = TrailerLib.DROP_RADIUS
	cm.bottom_radius = TrailerLib.DROP_RADIUS
	cm.height = 0.1
	cm.radial_segments = 24
	_zone_marker.mesh = cm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.2, 0.5, 0.95, 0.5)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_zone_marker.material_override = m
	_zone_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_zone_marker)
	_zone_marker.global_position = _drop_pos + Vector3(0, 0.06, 0)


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


## Harte Stöße reißen den Haken ab (GTA: erratic driving, TowService-Muster).
func _on_car_hit(_body: Node) -> void:
	if _state == State.HAULING and _car != null and _car.get_speed() > TrailerLib.UNHITCH_SPEED:
		_unhitch("Haken abgerissen — zu hart gefahren!")


func _hitch() -> void:
	if _trailer == null or not is_instance_valid(_trailer):
		return
	_trailer.hitch()
	_state = State.HAULING
	Game.show_hint("Anhänger dran! Fracht zur blauen Zone — vorsichtig fahren", 2.5)


func _unhitch(reason: String) -> void:
	if _trailer != null and is_instance_valid(_trailer):
		_trailer.unhitch()
	_state = State.TO_HITCH
	Game.show_hint(reason, 2.5)


func _deliver() -> void:
	var reward := TrailerLib.reward_for_level(_level)
	Game.add_money(reward)
	_delivered += 1
	_earnings += reward
	_best_level = maxi(_best_level, _level)
	Game.show_mission_passed("Spedition Stufe %d" % _level, "+€ %d  ·  Fracht abgeliefert" % reward)
	_level += 1
	# Nächste Ladung: Anhänger frisch neben den Spieler stellen.
	if _trailer != null and is_instance_valid(_trailer):
		_trailer.unhitch()
		_trailer.global_position = _player.global_position + Vector3(6.0, 0.9, 6.0)
	_next_target()


func _physics_process(delta: float) -> void:
	if _state == State.IDLE:
		return
	if _trailer == null or not is_instance_valid(_trailer):
		_fail("Anhänger verloren — Spedition abgebrochen")
		return
	_timer -= delta
	if _timer <= 0.0:
		_fail("Zeit abgelaufen — Spedition abgebrochen")
		return
	var car := _find_driven_car()
	if car == null:
		# Zu Fuß: Aussteigen hängt ab (GTA: detach anytime), Job läuft weiter.
		if _state == State.HAULING:
			_unhitch("Anhänger abgehängt — wieder einsteigen und neu hängen")
		_update_label()
		return
	var cpos := car.global_position
	var cspd := car.get_speed()
	if _state == State.TO_HITCH:
		if TrailerLib.can_hitch(cpos.distance_to(_trailer.global_position), cspd):
			_hitch()
	elif _state == State.HAULING:
		# Anhänger folgt kinematisch hinter dem Wagen (TowService-Muster).
		var fwd := car.global_transform.basis.z
		_trailer.global_position = cpos - fwd * TrailerLib.FOLLOW_DIST + Vector3.UP * 0.5
		_trailer.rotation.y = car.rotation.y
		if TrailerLib.can_drop(cpos.distance_to(_drop_pos), cspd):
			_deliver()
			return
	_update_label()


func _fail(reason: String) -> void:
	Game.show_hint(reason, 3.0)
	if _trailer != null and is_instance_valid(_trailer):
		_trailer.queue_free()
	_trailer = null
	if _zone_marker != null and is_instance_valid(_zone_marker):
		_zone_marker.queue_free()
	_zone_marker = null
	if _car != null and is_instance_valid(_car) and _car.body_entered.is_connected(_on_car_hit):
		_car.body_entered.disconnect(_on_car_hit)
	_car = null
	_state = State.IDLE
	_level = 1
	_label.visible = false


func _update_label() -> void:
	if _state == State.TO_HITCH:
		_label.text = "Spedition L%d: Wagen nehmen → rückwärts an Anhänger  ·  %.0f s" % [_level, _timer]
	elif _state == State.HAULING:
		_label.text = "Spedition L%d: → blaue Zone  ·  %.0f s  ·  %d geliefert" % [_level, _timer, _delivered]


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


func get_trailer() -> SandboxTrailer:
	return _trailer


func get_drop_pos() -> Vector3:
	return _drop_pos


func is_hitched() -> bool:
	return _trailer != null and is_instance_valid(_trailer) and _trailer.is_hitched()


func is_active() -> bool:
	return _state != State.IDLE
