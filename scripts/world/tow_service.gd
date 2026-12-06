class_name TowService
extends Node3D
## ============================================================
## TowService — Abschleppdienst / Tonya-Nebenjob (Phase 23)
## ------------------------------------------------------------
## GTA5 „Pulling Favors" (GTA Wiki/VGFAQ): Abschleppwagen rufen
## (KiezFon), Haken ans liegengebliebene Auto, zur Verwahrstelle
## bringen. Spiel: Haken automatisch (Nähe + langsam), Ziel folgt
## kinematisch, Abgabe in der Zone bei Stillstand → 50×(L+1)².
## Harte Stöße reißen den Haken ab (GTA). Aussteigen = Abbruch.
## Eine Wahrheit in TowLib. Muster: TaxiJob/Feuerwehr.
## ------------------------------------------------------------
## PERFORMANCE: 1 Abschleppwagen + 1 Pannenwagen + 1 Zonen-Marker
## nur während des Jobs. 2 Distanz-Checks pro Physik-Tick.
## ============================================================

enum State { IDLE, TO_TARGET, TOWING }

var _state: State = State.IDLE
var _level: int = 1
var _truck: SandboxVehicle = null
var _target: SandboxVehicle = null
var _zone_marker: MeshInstance3D = null
var _drop_pos: Vector3 = Vector3.ZERO
var _hooked: bool = false
var _timer: float = 0.0
var _time_limit: float = 0.0
var _towed: int = 0
var _earnings: int = 0
var _best_level: int = 0
var _player: PlayerController = null
var _rng := RandomNumberGenerator.new()
var _canvas: CanvasLayer = null
var _label: Label = null
# Phase 28: Seilwinde (WinchLib) — Kabel-Mesh, nur beim Ziehen sichtbar.
var _cable: MeshInstance3D = null
var _winching: bool = false


func _ready() -> void:
	add_to_group("tow_service")
	_rng.seed = 232323
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	# Abgabezone neben der Kiez-Customs Werkstatt Kreuzberg.
	var workshop := BerlinPOI.by_id("werkstatt_kreuzberg")
	var base: Vector3 = workshop.get("pos", Vector3(-160, 0, 560))
	_drop_pos = base + Vector3(0, 0, 16)
	_build_hud()


func _build_hud() -> void:
	_canvas = CanvasLayer.new()
	_canvas.layer = 12
	add_child(_canvas)
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 16)
	_label.position = Vector2(20, 360)
	_label.visible = false
	_canvas.add_child(_label)


## Vom KiezFon-Kontakt „Abschleppdienst" (service: tow) gerufen.
func start() -> void:
	if _state != State.IDLE:
		Game.show_hint("Abschleppdienst läuft schon — erst aussteigen", 1.8)
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as PlayerController
	if _player == null:
		return
	var race := get_tree().get_first_node_in_group("race_system")
	if race != null and race.has_method("is_active") and race.call("is_active"):
		Game.show_hint("Erst das Rennen beenden — dann abschleppen", 2.2)
		return
	_level = 1
	_spawn_truck()
	_spawn_zone()
	_next_target()
	_label.visible = true
	Game.show_hint("Abschleppdienst! Pannenwagen (orange) holen → zur Abgabezone (gelb). Langsam haken!", 4.0)


func _spawn_truck() -> void:
	if _truck != null and is_instance_valid(_truck):
		_truck.queue_free()
	_truck = SandboxVehicle.new()
	_truck.vehicle_id = "tow_job"
	_truck.name = "Abschlepper"
	var host := get_tree().current_scene
	if host == null:
		host = get_parent()
	host.add_child(_truck)
	_truck.global_position = _player.global_position + Vector3(4.0, 0.8, 0)
	_truck.set_paint(Color(0.9, 0.45, 0.1))   # Abschlepp-Orange
	# Kranarm (prozedural, 1 Mesh).
	var arm := MeshInstance3D.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(0, 1.3, 1.6)), Vector3(0.2, 0.2, 2.2))
	WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(0, 0.9, 2.6)), Vector3(0.15, 0.8, 0.15))
	arm.mesh = st.commit()
	arm.material_override = MatLib.get_mat("gunmetal")
	_truck.add_child(arm)
	_truck.body_entered.connect(_on_truck_hit)
	_truck.on_interact(_player)


func _spawn_zone() -> void:
	if _zone_marker != null and is_instance_valid(_zone_marker):
		_zone_marker.queue_free()
	_zone_marker = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = TowLib.DROP_RADIUS
	cm.bottom_radius = TowLib.DROP_RADIUS
	cm.height = 0.1
	cm.radial_segments = 24
	_zone_marker.mesh = cm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.95, 0.8, 0.1, 0.5)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_zone_marker.material_override = m
	_zone_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_zone_marker)
	_zone_marker.global_position = _drop_pos + Vector3(0, 0.06, 0)


func _next_target() -> void:
	if _target != null and is_instance_valid(_target):
		_target.queue_free()
	_hooked = false
	_target = SandboxVehicle.new()
	_target.vehicle_id = "tow_target"
	_target.drive_mode = SandboxVehicle.DriveMode.TRAFFIC
	_target.cruise_speed = 0.0
	var host := get_tree().current_scene
	if host == null:
		host = get_parent()
	host.add_child(_target)
	_target.global_position = TowLib.target_pos(_player.global_position, _rng) + Vector3(0, 0.8, 0)
	_target.set_paint(Color(0.85, 0.3, 0.1))
	_time_limit = TowLib.time_for_level(_level)
	_timer = _time_limit
	_state = State.TO_TARGET
	_update_label()


func _on_truck_hit(_body: Node) -> void:
	# Harte Stöße reißen den Haken ab (GTA: erratic driving).
	if _hooked and _truck != null and _truck.get_speed() > 12.0:
		_unhook("Haken abgerissen — zu hart gefahren!")


func _hook() -> void:
	_hooked = true
	_target.freeze = true
	_state = State.TOWING
	Game.show_hint("Auto am Haken! Zur gelben Abgabezone — vorsichtig fahren", 2.5)


func _unhook(reason: String) -> void:
	_hooked = false
	if _target != null and is_instance_valid(_target):
		_target.freeze = false
	_state = State.TO_TARGET
	Game.show_hint(reason, 2.5)


func _deliver() -> void:
	var reward := TowLib.reward_for_level(_level)
	Game.add_money(reward)
	_towed += 1
	_earnings += reward
	_best_level = maxi(_best_level, _level)
	Game.show_mission_passed("Abschleppdienst Stufe %d" % _level, "+€ %d  ·  Auto abgeliefert" % reward)
	if _target != null and is_instance_valid(_target):
		_target.queue_free()
	_target = null
	_hooked = false
	_level += 1
	_next_target()


func _physics_process(delta: float) -> void:
	if _state == State.IDLE:
		return
	if _truck == null or not is_instance_valid(_truck) or not _truck.is_driven():
		_fail("Ausgestiegen — Abschleppdienst abgebrochen")
		return
	_timer -= delta
	if _timer <= 0.0:
		_fail("Zeit abgelaufen — Abschleppdienst abgebrochen")
		return
	var tpos := _truck.global_position
	var tspd := _truck.get_speed()
	if _state == State.TO_TARGET:
		if _target != null and is_instance_valid(_target):
			var dist := tpos.distance_to(_target.global_position)
			# Phase 28: Seilwinde — LMB halten zieht das Ziel aus ≤15 m heran.
			var pulling := Input.is_action_pressed("throw")
			_winching = pulling and WinchLib.can_winch(dist)
			if _winching:
				var new_dist := WinchLib.winch_step(dist, delta)
				var dir := (tpos - _target.global_position).normalized()
				_target.global_position += dir * (dist - new_dist)
				_target.linear_velocity = Vector3.ZERO
				_show_cable(tpos + Vector3(0, 1.0, 0), _target.global_position + Vector3(0, 0.5, 0))
			elif _cable != null:
				_cable.visible = false
			if TowLib.can_hook(tpos.distance_to(_target.global_position), tspd):
				_hook()
				if _cable != null:
					_cable.visible = false
	elif _state == State.TOWING:
		# Abgeschlepptes Auto folgt kinematisch hinter dem Wagen.
		if _target != null and is_instance_valid(_target):
			var fwd := _truck.global_transform.basis.z
			_target.global_position = tpos - fwd * TowLib.FOLLOW_DIST + Vector3.UP * 0.5
			_target.rotation.y = _truck.rotation.y
		if TowLib.can_drop(tpos.distance_to(_drop_pos), tspd):
			_deliver()
			return
	_update_label()


func _fail(reason: String) -> void:
	Game.show_hint(reason, 3.0)
	if _truck != null and is_instance_valid(_truck):
		_truck.queue_free()
	_truck = null
	if _target != null and is_instance_valid(_target):
		_target.queue_free()
	_target = null
	if _zone_marker != null and is_instance_valid(_zone_marker):
		_zone_marker.queue_free()
	_zone_marker = null
	_hooked = false
	_state = State.IDLE
	_level = 1
	_label.visible = false


## Phase 28: Kabel-Mesh (dünne Box von Wagen zu Ziel, wie Feuerwehr-Strahl).
func _show_cable(from: Vector3, to: Vector3) -> void:
	if _cable == null or not is_instance_valid(_cable):
		_cable = MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.05, 0.05, 1.0)
		_cable.mesh = bm
		_cable.material_override = MatLib.get_mat("gunmetal")
		_cable.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_cable)
	var mid := (from + to) * 0.5
	var dist := from.distance_to(to)
	_cable.visible = true
	_cable.global_position = mid
	_cable.look_at(to, Vector3.UP)
	_cable.scale = Vector3(1.0, 1.0, maxf(dist, 0.1))


func is_winching() -> bool:
	return _winching


func _update_label() -> void:
	if _state == State.TO_TARGET:
		_label.text = "Abschleppen L%d: Pannenwagen holen (LMB = Winde)  ·  %.0f s" % [_level, _timer]
	elif _state == State.TOWING:
		_label.text = "Abschleppen L%d: → Abgabezone  ·  %.0f s  ·  %d abgeliefert" % [_level, _timer, _towed]


# ------------------------------------------------------------
# Persistenz + Test-/Status-Getter
# ------------------------------------------------------------

func get_save_data() -> Dictionary:
	return {"towed": _towed, "earnings": _earnings, "best_level": _best_level}


func load_save_data(d: Dictionary) -> void:
	_towed = int(d.get("towed", 0))
	_earnings = int(d.get("earnings", 0))
	_best_level = int(d.get("best_level", 0))


func get_state() -> State:
	return _state


func get_level() -> int:
	return _level


func get_towed() -> int:
	return _towed


func get_earnings() -> int:
	return _earnings


func get_truck() -> SandboxVehicle:
	return _truck


func get_target() -> SandboxVehicle:
	return _target


func is_hooked() -> bool:
	return _hooked


func get_drop_pos() -> Vector3:
	return _drop_pos


func is_active() -> bool:
	return _state != State.IDLE
