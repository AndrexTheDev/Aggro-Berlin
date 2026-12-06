class_name VigilanteService
extends Node3D
## ============================================================
## VigilanteService — Polizei-Nebenjob (Phase 21)
## ------------------------------------------------------------
## GTA-Vice-City-Vigilante: Polizeiwagen rufen (KiezFon) → Verbrecher-
## Auto jagen → rammen/stoppen (Fang-Radius halten) → verhaftet.
## 12 Stufen, Belohnung 50×n², Zeitlimit, Aussteigen = Abbruch,
## Fail → Reset auf Stufe 1, Stufe 12 = Legend-Bonus. Eine Wahrheit
## in VigilanteLib. Muster: GTA-Mechanik (Daten) + MedicService-Pattern.
## ------------------------------------------------------------
## PERFORMANCE: 1 Polizeiwagen (SandboxVehicle) + 1 Verbrecher-Auto
## (Transform-animiert wie die Renn-KI, kein Physik-Body) nur während
## des Jobs. Erkennung = 2 Distanz-Checks pro Physik-Tick.
## ============================================================

enum State { IDLE, CHASE }

var _state: State = State.IDLE
var _level: int = 1
var _timer: float = 0.0
var _catch_hold: float = 0.0
var _police: SandboxVehicle = null
var _crim: Node3D = null
var _crim_target: Vector3 = Vector3.ZERO
var _arrested: int = 0
var _best_level: int = 0
var _player: PlayerController = null
var _rng := RandomNumberGenerator.new()
var _canvas: CanvasLayer = null
var _label: Label = null


func _ready() -> void:
	add_to_group("vigilante_service")
	_rng.seed = 777001
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	_build_hud()


func _build_hud() -> void:
	_canvas = CanvasLayer.new()
	_canvas.layer = 12
	add_child(_canvas)
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 16)
	_label.position = Vector2(20, 300)
	_label.visible = false
	_canvas.add_child(_label)


## Vom KiezFon-Kontakt „Polizei-Revier" (service: vigilante) gerufen.
func start() -> void:
	if _state != State.IDLE:
		Game.show_hint("Vigilante läuft schon — erst abschließen", 1.8)
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as PlayerController
	if _player == null:
		return
	_level = 1
	_spawn_police()
	_spawn_criminal()
	_timer = VigilanteLib.time_for_level(_level)
	_state = State.CHASE
	_label.visible = true
	_update_label()
	Game.show_hint("Vigilante! Verbrecher jagen (rot) — rammen/stoppen. Nicht aussteigen!", 3.5)


func _spawn_police() -> void:
	if _police != null and is_instance_valid(_police):
		_police.queue_free()
	_police = SandboxVehicle.new()
	_police.vehicle_id = "vigilante"
	_police.name = "VigilanteWagen"
	_police.is_police_car = true
	var host := get_tree().current_scene
	if host == null:
		host = get_parent()
	host.add_child(_police)
	_police.global_position = _player.global_position + Vector3(4.0, 0.8, 0)
	_police.set_paint(Color(0.88, 0.90, 0.96))
	# Blaulicht-Balken auf dem Dach (prozedural, emissiv, kein Extra-Licht).
	var bar := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.9, 0.14, 0.3)
	bar.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.1, 0.2, 0.9)
	m.emission_enabled = true
	m.emission = Color(0.1, 0.3, 1.0)
	m.emission_energy_multiplier = 0.8
	bar.material_override = m
	bar.position = Vector3(0, 1.5, 0)
	_police.add_child(bar)
	_police.on_interact(_player)


func _spawn_criminal() -> void:
	if _crim != null and is_instance_valid(_crim):
		_crim.queue_free()
	_crim = _build_criminal_car()
	add_child(_crim)
	var start := _player.global_position + Vector3(60.0, 0.5, 40.0)
	_crim.global_position = start
	_crim_target = VigilanteLib.flee_target(start, _player.global_position, _rng)


func _build_criminal_car() -> Node3D:
	var t := Node3D.new()
	t.name = "Verbrecher"
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(0, 0.5, 0)), Vector3(1.8, 0.6, 4.0))
	WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(0, 1.0, 0.2)), Vector3(1.5, 0.5, 2.0))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.85, 0.12, 0.1)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	t.add_child(mi)
	return t


func _physics_process(delta: float) -> void:
	if _state == State.IDLE:
		return
	# Aussteigen = Abbruch (GTA-Regel).
	if _police == null or not is_instance_valid(_police) or not _police.is_driven():
		_fail("Polizeiwagen verlassen — Vigilante abgebrochen")
		return
	_timer -= delta
	if _timer <= 0.0:
		_fail("Zeit abgelaufen — Verbrecher entkommen")
		return
	_move_criminal(delta)
	var d := _police.global_position.distance_to(_crim.global_position)
	if d > VigilanteLib.ESCAPE_DIST:
		_fail("Verbrecher entkommen — zu weit weg")
		return
	if d <= VigilanteLib.CATCH_RADIUS:
		_catch_hold += delta
		if _catch_hold >= VigilanteLib.CATCH_HOLD:
			_arrest()
	else:
		_catch_hold = 0.0
	_update_label()


func _move_criminal(delta: float) -> void:
	if _crim == null or not is_instance_valid(_crim):
		return
	var to := _crim_target - _crim.global_position
	to.y = 0.0
	var dist := to.length()
	if dist < 8.0:
		_crim_target = VigilanteLib.flee_target(_crim.global_position, _police.global_position, _rng)
		return
	var dir := to / dist
	var speed := VigilanteLib.criminal_speed(_level)
	_crim.global_position += dir * minf(speed * delta, dist)
	_crim.rotation.y = atan2(-dir.z, dir.x) + PI * 0.5


func _arrest() -> void:
	var reward := VigilanteLib.reward_for_level(_level)
	Game.add_money(reward)
	_arrested += 1
	_best_level = maxi(_best_level, _level)
	Game.show_mission_passed("Vigilante Stufe %d" % _level, "+€ %d  ·  Verbrecher verhaftet" % reward)
	if _level >= VigilanteLib.MAX_LEVEL:
		Game.add_money(VigilanteLib.LEVEL12_BONUS)
		Game.show_hint("Vigilante-Legende! Alle 12 Stufen — Bonus +€ %d" % VigilanteLib.LEVEL12_BONUS, 4.0)
		_end()
		return
	_level += 1
	_spawn_criminal()
	_timer = VigilanteLib.time_for_level(_level)
	_catch_hold = 0.0
	_update_label()


func _fail(reason: String) -> void:
	Game.show_hint(reason, 3.0)
	_free_criminal()
	_state = State.IDLE
	_level = 1
	_catch_hold = 0.0
	_label.visible = false


func _end() -> void:
	_free_criminal()
	_state = State.IDLE
	_label.visible = false


func _free_criminal() -> void:
	if _crim != null and is_instance_valid(_crim):
		_crim.queue_free()
	_crim = null


func _update_label() -> void:
	if _state == State.CHASE:
		_label.text = "Vigilante L%d: Verbrecher jagen  ·  %.0f s  ·  Festnahme %.0f/%.0f s" % [
			_level, _timer, _catch_hold, VigilanteLib.CATCH_HOLD]


# ------------------------------------------------------------
# Persistenz + Test-/Status-Getter
# ------------------------------------------------------------

func get_save_data() -> Dictionary:
	return {"arrested": _arrested, "best_level": _best_level}


func load_save_data(d: Dictionary) -> void:
	_arrested = int(d.get("arrested", 0))
	_best_level = int(d.get("best_level", 0))


func get_state() -> State:
	return _state


func get_level() -> int:
	return _level


func get_timer() -> float:
	return _timer


func get_arrested() -> int:
	return _arrested


func get_best_level() -> int:
	return _best_level


func get_police_car() -> SandboxVehicle:
	return _police


func get_criminal_pos() -> Vector3:
	if _crim != null and is_instance_valid(_crim):
		return _crim.global_position
	return Vector3.ZERO


func is_active() -> bool:
	return _state != State.IDLE


## Test-Hook: sofort verhaften (ohne Fang-Haltezeit).
func force_arrest() -> void:
	if _state == State.CHASE:
		_arrest()
