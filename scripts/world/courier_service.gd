class_name CourierService
extends Node3D
## ============================================================
## CourierService — Kurier-Nebenjob (Phase 24)
## ------------------------------------------------------------
## GTA San Andreas Courier (GTA Wiki [9], IGN [10]): Moped vor dem
## Depot, Pakete in gelbe Ringe liefern (einfahren = abgegeben),
## 4 Level mit steigenden Zielen, 20-s-Absteige-Karenz, Zahlung =
## Zeitbonus + Restpaket-Bonus. Nach Level 4 wird das Depot zum
## Asset (€2000/Tag, am Marker abholen). Berlin: Späti Alex = Depot.
## Eine Wahrheit in CourierLib. Muster: TowService/TaxiJob.
## ------------------------------------------------------------
## PERFORMANCE: 1 Moped + N Ring-Meshes (unshaded, transparent) nur
## während des Jobs. 2 Distanz-Checks pro Physik-Tick. Asset-Check 1 Hz.
## ============================================================

enum State { IDLE, DELIVERING, RETURN }

var _state: State = State.IDLE
var _level: int = 1
var _bike: SandboxBike = null
var _rings: Array[MeshInstance3D] = []
var _targets: Array[Vector3] = []
var _delivered: int = 0
var _packages: int = 0
var _timer: float = 0.0
var _grace: float = 0.0
var _depot_pos: Vector3 = Vector3.ZERO
var _depot_marker: MeshInstance3D = null
var _runs: int = 0
var _earnings: int = 0
var _asset_unlocked: bool = false
var _asset_pending: int = 0
var _last_asset_day: int = 0
var _player: PlayerController = null
var _rng := RandomNumberGenerator.new()
var _canvas: CanvasLayer = null
var _label: Label = null
var _asset_tick: float = 0.0


func _ready() -> void:
	add_to_group("courier_service")
	_rng.seed = 242424
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	var depot := BerlinPOI.by_id("spaeti_alex")
	_depot_pos = BerlinPOI.door_pos(depot) if not depot.is_empty() else Vector3(200, 0, -140)
	_build_hud()
	_build_depot_marker()


func _build_hud() -> void:
	_canvas = CanvasLayer.new()
	_canvas.layer = 12
	add_child(_canvas)
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 16)
	_label.position = Vector2(20, 420)
	_label.visible = false
	_canvas.add_child(_label)


func _build_depot_marker() -> void:
	_depot_marker = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = CourierLib.DEPOT_RADIUS
	cm.bottom_radius = CourierLib.DEPOT_RADIUS
	cm.height = 0.1
	cm.radial_segments = 24
	_depot_marker.mesh = cm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.2, 0.9, 0.4, 0.35)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_depot_marker.material_override = m
	_depot_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_depot_marker.visible = false
	add_child(_depot_marker)
	_depot_marker.global_position = _depot_pos + Vector3(0, 0.06, 0)


## Vom KiezFon-Kontakt „Kiez-Kurier" (service: courier) gerufen.
func start() -> void:
	if _state != State.IDLE:
		Game.show_hint("Kurier-Job läuft schon — erst zurück zum Depot", 1.8)
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as PlayerController
	if _player == null:
		return
	var race := get_tree().get_first_node_in_group("race_system")
	if race != null and race.has_method("is_active") and race.call("is_active"):
		Game.show_hint("Erst das Rennen beenden — dann kurieren", 2.2)
		return
	_level = 1
	_runs = 0
	_spawn_bike()
	_start_level()
	_label.visible = true
	Game.show_hint("Kurier-Job! Fahr die gelben Ringe an (langsam!), dann zurück zum Depot (grün)", 4.0)


func _spawn_bike() -> void:
	if _bike != null and is_instance_valid(_bike):
		_bike.queue_free()
	_bike = SandboxBike.new()
	_bike.vehicle_id = "courier_job"
	_bike.name = "KurierMoped"
	var host := get_tree().current_scene
	if host == null:
		host = get_parent()
	host.add_child(_bike)
	_bike.global_position = _player.global_position + Vector3(3.0, 0.6, 0)
	# Paket-Rack (gelber Kasten hinten, 1 Mesh).
	var rack := MeshInstance3D.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(0, 0.7, 1.1)), Vector3(0.7, 0.6, 0.7))
	rack.mesh = st.commit()
	rack.material_override = MatLib.get_mat("poi_yellow")
	rack.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bike.add_child(rack)
	_bike.on_interact(_player)


func _start_level() -> void:
	var data := CourierLib.level_data(_level)
	_packages = int(data["packages"])
	_delivered = 0
	_timer = float(data["time"])
	_grace = CourierLib.OFF_BIKE_GRACE
	_targets.clear()
	_clear_rings()
	var n := int(data["dests"])
	for i in range(n):
		var p := CourierLib.target_pos(_depot_pos, _rng, i, _level)
		_targets.append(p)
		_spawn_ring(p)
	_state = State.DELIVERING
	_depot_marker.visible = false
	_update_label()


func _spawn_ring(pos: Vector3) -> void:
	var ring := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = CourierLib.DELIVER_RADIUS
	cm.bottom_radius = CourierLib.DELIVER_RADIUS
	cm.height = 0.12
	cm.radial_segments = 24
	ring.mesh = cm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.95, 0.8, 0.1, 0.45)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = m
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)
	ring.global_position = pos + Vector3(0, 0.07, 0)
	_rings.append(ring)


func _clear_rings() -> void:
	for r in _rings:
		if is_instance_valid(r):
			r.queue_free()
	_rings.clear()


func _physics_process(delta: float) -> void:
	if _state == State.IDLE:
		_asset_tick += delta
		if _asset_tick >= 1.0:
			_asset_tick = 0.0
			_check_asset()
		return
	if _bike == null or not is_instance_valid(_bike):
		_fail("Moped weg — Kurier-Job abgebrochen")
		return
	# 20-s-Karenz nach Absteigen (GTA SA).
	if not _bike.is_driven():
		_grace -= delta
		if _grace <= 0.0:
			_fail("Zu lange abgestiegen — Kurier-Job abgebrochen")
			return
	else:
		_grace = CourierLib.OFF_BIKE_GRACE
	_timer -= delta
	if _timer <= 0.0:
		_fail("Zeit abgelaufen — Kurier-Job abgebrochen")
		return
	var bpos := _bike.global_position
	var bspd := _bike.get_speed()
	if _state == State.DELIVERING:
		for i in range(_targets.size()):
			var ring := _rings[i] if i < _rings.size() else null
			if ring == null or not is_instance_valid(ring):
				continue
			if CourierLib.can_deliver(bpos.distance_to(_targets[i]), bspd):
				_deliver_package(i)
				break
		if _delivered >= _targets.size():
			_state = State.RETURN
			_depot_marker.visible = true
			Game.show_hint("Alle Pakete raus! Zurück zum Depot (grüner Ring)", 2.5)
	elif _state == State.RETURN:
		if bpos.distance_to(_depot_pos) <= CourierLib.DEPOT_RADIUS and bspd <= CourierLib.DELIVER_MAX_SPEED:
			_complete_level()
			return
	_update_label()


func _deliver_package(idx: int) -> void:
	_delivered += 1
	_packages -= 1
	if idx < _rings.size() and is_instance_valid(_rings[idx]):
		_rings[idx].queue_free()
		_rings.remove_at(idx)
	_targets.remove_at(idx)
	Game.show_hint("Paket abgegeben! (%d/%d)" % [_delivered, _delivered + _targets.size()], 1.2)


func _complete_level() -> void:
	var reward := CourierLib.reward(_level, _timer, _packages)
	Game.add_money(reward)
	_runs += 1
	_earnings += reward
	Game.show_mission_passed("Kurier Level %d" % _level, "+€ %d  ·  %d Pakete übrig" % [reward, _packages])
	if _level >= CourierLib.MAX_LEVEL:
		_asset_unlocked = true
		_last_asset_day = _current_day()
		Game.show_hint("Depot ist jetzt dein Asset — €2000/Tag, am grünen Ring abholen!", 4.0)
		_end()
		return
	_level += 1
	_start_level()


## Asset: Tageseinkommen ansammeln + am Depot abholen.
func _check_asset() -> void:
	if not _asset_unlocked:
		return
	var day := _current_day()
	if day > _last_asset_day:
		_asset_pending = CourierLib.asset_income(day - _last_asset_day, _asset_pending)
		_last_asset_day = day
	if _asset_pending > 0 and _player != null and is_instance_valid(_player):
		if _player.global_position.distance_to(_depot_pos) <= CourierLib.DEPOT_RADIUS:
			_depot_marker.visible = true
			# Abholen per E (interact) — hier automatisch bei Nähe + Stillstand.
			if _player.velocity.length() < 1.0:
				Game.add_money(_asset_pending)
				Game.show_hint("Kurier-Asset eingesammelt: +€ %d" % _asset_pending, 2.5)
				_asset_pending = 0
				_depot_marker.visible = false
		else:
			_depot_marker.visible = _asset_pending > 0


func _current_day() -> int:
	var dn := get_tree().get_first_node_in_group("day_night")
	if dn != null and dn.has_method("get_day"):
		return int(dn.call("get_day"))
	return 0


func _fail(reason: String) -> void:
	Game.show_hint(reason, 3.0)
	_end()


func _end() -> void:
	if _bike != null and is_instance_valid(_bike):
		if _bike.is_driven():
			_bike._exit()
		_bike.queue_free()
	_bike = null
	_clear_rings()
	_targets.clear()
	_state = State.IDLE
	_level = 1
	_label.visible = false
	_depot_marker.visible = _asset_unlocked and _asset_pending > 0


func _update_label() -> void:
	if _state == State.DELIVERING:
		_label.text = "Kurier L%d: %d/%d Pakete  ·  %.0f s  ·  %d übrig" % [_level, _delivered, _delivered + _targets.size(), _timer, _packages]
	elif _state == State.RETURN:
		_label.text = "Kurier L%d: → Depot (grün)  ·  %.0f s" % [_level, _timer]


# ------------------------------------------------------------
# Persistenz + Test-/Status-Getter
# ------------------------------------------------------------

func get_save_data() -> Dictionary:
	return {
		"runs": _runs, "earnings": _earnings,
		"asset_unlocked": _asset_unlocked, "asset_pending": _asset_pending,
		"last_asset_day": _last_asset_day,
	}


func load_save_data(d: Dictionary) -> void:
	_runs = int(d.get("runs", 0))
	_earnings = int(d.get("earnings", 0))
	_asset_unlocked = bool(d.get("asset_unlocked", false))
	_asset_pending = int(d.get("asset_pending", 0))
	_last_asset_day = int(d.get("last_asset_day", 0))
	_depot_marker.visible = _asset_unlocked and _asset_pending > 0


func get_state() -> State:
	return _state


func get_level() -> int:
	return _level


func get_delivered() -> int:
	return _delivered


func get_packages() -> int:
	return _packages


func get_runs() -> int:
	return _runs


func get_earnings() -> int:
	return _earnings


func is_asset_unlocked() -> bool:
	return _asset_unlocked


func get_asset_pending() -> int:
	return _asset_pending


func get_bike() -> SandboxBike:
	return _bike


func get_depot_pos() -> Vector3:
	return _depot_pos


func get_target_count() -> int:
	return _targets.size()


func is_active() -> bool:
	return _state != State.IDLE


## Test-Helfer: Ziel-Positionen + sofortige Abgabe.
func get_targets() -> Array[Vector3]:
	return _targets


func force_deliver(idx: int) -> void:
	if idx >= 0 and idx < _targets.size():
		_deliver_package(idx)


func force_complete() -> void:
	_complete_level()
