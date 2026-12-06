class_name Parachute
extends Node
## ============================================================
## Parachute — Freifall, Öffnen, Sinkflug, Flare, Landung (Phase 15)
## ------------------------------------------------------------
## Alle Zahlen kommen aus ParachuteLib — dieselben Funktionen speisen
## die Landeprognose im HUD. Der Spieler delegiert die Luft-Phase
## hierher, damit Freifall und Sinkflug EIN Zustandsautomat sind
## statt über den Controller verstreuter Bool-Flags.
## ------------------------------------------------------------
## GTA5-Treue: manuell öffnen, Öffnungszeit, Mindesthöhe, Einweg-Schirm,
## Flare für weiche Landung, Wasser ist gnädiger, Schirm ist zerstörbar.
## ------------------------------------------------------------
## PERFORMANCE: 1 Mesh (Kappe, nur sichtbar unter offener Kappe),
## 1 Boden-Ray alle 0,2 s, Landeprognose alle 0,25 s (40 Schritte).
## Keine Partikel, kein Post-Prozess.
## ============================================================

signal deployed
signal chute_cut(reason: String)
signal touchdown(damage: float, sink: float)

enum Phase { GROUNDED, FREEFALL, OPENING, CANOPY }

const ENTER_SINK := 18.0            # ab dieser Sinkrate gilt es als Freifall
const HEIGHT_CHECK := 0.2
const PREDICT_INTERVAL := 0.25
const CANOPY_RADIUS := 2.6
const CANOPY_UP := 3.2

var has_chute: bool = false
var _player: PlayerController = null
var _phase: int = Phase.GROUNDED
var _open_elapsed: float = 0.0
var _yaw: float = 0.0
var _pitch_in: float = 0.0
var _flare: bool = false
var _height_timer: float = 0.0
var _height: float = 0.0
var _predict_timer: float = 0.0
var _predicted: Vector3 = Vector3.ZERO
var _predict_valid: bool = false
var _canopy_mi: MeshInstance3D = null
var _ray: PhysicsRayQueryParameters3D = null
var _peak_sink: float = 0.0
## Echte Aufschlag-Sinkrate (vor move_and_slide). Der Peak aus dem
## Freefall darf eine weiche Kappen-Landung nicht als Sturz bewerten.
var _impact_sink: float = 0.0
var _cuts: int = 0


func setup(player: PlayerController) -> void:
	_player = player
	_ray = PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.ZERO, 1 | 4)
	_ray.exclude = [player.get_rid()]
	_build_canopy()


## Kappe: ein gemergtes Halbkugel-Stück aus Quadern, ein Draw Call.
## Bewusst simpel — sie ist 90 % der Zeit unsichtbar.
func _build_canopy() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 6:
		var a := float(i) / 6.0 * TAU
		var r := CANOPY_RADIUS * 0.72
		var at := Vector3(cos(a) * r, CANOPY_UP + 0.35, sin(a) * r)
		WorldStreamer._append_box(st, Transform3D(Basis(), at), Vector3(1.5, 0.30, 1.5))
	WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(0, CANOPY_UP + 0.75, 0)),
		Vector3(1.8, 0.35, 1.8))
	_canopy_mi = MeshInstance3D.new()
	_canopy_mi.mesh = st.commit()
	_canopy_mi.material_override = MatLib.get_mat("poi_yellow")
	_canopy_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_canopy_mi.visible = false
	_player.add_child(_canopy_mi)


# ------------------------------------------------------------
# Zustand
# ------------------------------------------------------------

func is_airborne() -> bool:
	return _phase != Phase.GROUNDED


func is_freefall() -> bool:
	return _phase == Phase.FREEFALL


func is_canopy() -> bool:
	return _phase == Phase.CANOPY or _phase == Phase.OPENING


func get_phase() -> int:
	return _phase


func open_fraction() -> float:
	if _phase == Phase.CANOPY:
		return 1.0
	if _phase == Phase.OPENING:
		return ParachuteLib.open_fraction(_open_elapsed)
	return 0.0


## Vom Flugzeug-Ausstieg in der Luft aufgerufen.
func enter_freefall(initial_velocity: Vector3) -> void:
	_phase = Phase.FREEFALL
	_open_elapsed = 0.0
	_peak_sink = maxf(0.0, -initial_velocity.y)
	_yaw = _player.rotation.y
	_player.velocity = initial_velocity
	_update_camera_far(true)


## Normaler Sturz von einem Dach: der Controller meldet hohe Sinkrate.
func check_auto_freefall(sink: float) -> void:
	if _phase != Phase.GROUNDED:
		return
	if sink >= ENTER_SINK:
		enter_freefall(_player.velocity)


func height_above_ground() -> float:
	_ray.from = _player.global_position
	_ray.to = _player.global_position + Vector3.DOWN * 4000.0
	var hit := _player.get_world_3d().direct_space_state.intersect_ray(_ray)
	if hit.is_empty():
		return _player.global_position.y
	return _player.global_position.y - float(hit["position"].y)


## [F] — öffnet den Schirm. Ohne Schirm passiert nichts (GTA5-Regel).
func try_deploy() -> bool:
	if _phase == Phase.CANOPY or _phase == Phase.OPENING:
		return false
	if not has_chute:
		Game.show_hint("Kein Fallschirm — Späti oder Flughafen", 1.8)
		return false
	_height = height_above_ground()
	if not ParachuteLib.can_deploy(has_chute, _height):
		Game.show_hint("Zu tief — der Schirm geht nicht mehr rechtzeitig auf", 1.8)
		return false
	if _phase == Phase.GROUNDED:
		enter_freefall(_player.velocity)
	_phase = Phase.OPENING
	_open_elapsed = 0.0
	deployed.emit()
	Game.show_hint("Schirm öffnet — Shift = Präzisionslandung, F = kappen", 2.4)
	return true


## [F] unter offener Kappe kappt den Schirm (Einweg, GTA5-Regel).
func cut(reason: String) -> void:
	if _phase == Phase.GROUNDED:
		return
	var had := is_canopy()
	_phase = Phase.FREEFALL
	_open_elapsed = 0.0
	_canopy_mi.visible = false
	if had:
		has_chute = false
		_cuts += 1
		chute_cut.emit(reason)
		Game.show_hint("Schirm gekappt — du fällst!", 2.0)


## Beschuss/Explosion zerstört den Schirm (GTA5-Regel).
func damage_chute() -> void:
	if is_canopy():
		cut("zerstört")


# ------------------------------------------------------------
# Luft-Physik — wird vom Controller aufgerufen
# ------------------------------------------------------------

func process_air(delta: float) -> void:
	_height_timer -= delta
	if _height_timer <= 0.0:
		_height_timer = HEIGHT_CHECK
		_height = height_above_ground()

	var mv := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	_pitch_in = -mv.y     # W (mv.y = -1) -> +1 = schneller sinken
	_flare = Input.is_action_pressed("sprint") and is_canopy()
	var sharp := Input.is_action_pressed("crouch")
	if absf(mv.x) > 0.05:
		_yaw -= mv.x * ParachuteLib.turn_rate(sharp) * delta
	_player.rotation.y = _yaw

	if _phase == Phase.OPENING:
		_open_elapsed += delta
		if _open_elapsed >= ParachuteLib.OPEN_TIME:
			_phase = Phase.CANOPY
			_open_elapsed = ParachuteLib.OPEN_TIME

	var frac := open_fraction()
	_canopy_mi.visible = frac > 0.15
	if _canopy_mi.visible:
		# Kappe wächst mit dem Öffnungsgrad — sichtbares Öffnen.
		var s := lerpf(0.25, 1.0, frac)
		_canopy_mi.scale = Vector3(s, s, s)
		_canopy_mi.rotation.y = -_yaw + _player.rotation.y

	var target := ParachuteLib.target_velocity(_yaw, frac, _pitch_in, _flare)
	_player.velocity = ParachuteLib.step_velocity(_player.velocity, target, delta)
	_peak_sink = maxf(_peak_sink, -_player.velocity.y)
	_impact_sink = maxf(0.0, -_player.velocity.y)
	_player.move_and_slide()

	if is_canopy():
		_predict_timer -= delta
		if _predict_timer <= 0.0:
			_predict_timer = PREDICT_INTERVAL
			_update_prediction(frac)

	if _player.is_on_floor():
		_touchdown()


func _update_prediction(frac: float) -> void:
	var ground_y := _player.global_position.y - _height
	var res := ParachuteLib.predict_landing(_player.global_position, _player.velocity,
		_yaw, frac, _pitch_in, _flare, ground_y)
	_predicted = res["point"]
	_predict_valid = bool(res["hit"])


## Schadensrelevante Sinkrate: mit offener Kappe die echte Aufschlag-
## rate (der Freefall-Peak vor dem Öffnen ist abgebremst), ohne Kappe
## der Peak des Sturzes (die Aufschlag-Frame-Rate kann schon genullt sein).
func _landing_sink() -> float:
	if open_fraction() > 0.5:
		return _impact_sink
	return _peak_sink


func _touchdown() -> void:
	var sink := _landing_sink()
	var frac := open_fraction()
	var in_water := WaterLib.is_water(Vector2(_player.global_position.x, _player.global_position.z))
	var dmg := ParachuteLib.landing_damage(sink, frac, _flare, in_water)
	var was_canopy := is_canopy()
	_phase = Phase.GROUNDED
	_canopy_mi.visible = false
	_open_elapsed = 0.0
	_predict_valid = false
	_update_camera_far(false)
	# Einweg: nach der Landung ist der Schirm weg (GTA5-Regel).
	if was_canopy:
		has_chute = false
	_player.velocity = Vector3.ZERO
	_peak_sink = 0.0
	_impact_sink = 0.0
	touchdown.emit(dmg, sink)
	if dmg > 0.0:
		_player.apply_damage(dmg, _player.global_position, Vector3.DOWN, "fall", false)
		Game.add_shake(clampf(dmg / 60.0, 0.1, 0.9))
		Game.show_hint("Harte Landung — %.0f HP (Shift = Präzisionslandung)" % dmg, 2.6)
	elif was_canopy:
		Game.show_hint("Weich gelandet — Schirm verbraucht", 2.0)
	# Landung im Wasser: der Spieler soll weiterschwimmen, nicht stehen.
	if in_water:
		_player.force_water_check()


## Weitblick nur in der Luft — am Boden bleibt das iGPU-Budget klein.
func _update_camera_far(airborne: bool) -> void:
	var cam := _player.get_camera()
	if cam != null:
		cam.far = 4000.0 if airborne else 220.0


## Wasserlandung: kein Bodenkontakt, aber der Sturz ist vorbei.
func force_water_landing() -> void:
	if _phase == Phase.GROUNDED:
		return
	var sink := _landing_sink()
	var frac := open_fraction()
	var dmg := ParachuteLib.landing_damage(sink, frac, _flare, true)
	var was_canopy := is_canopy()
	_phase = Phase.GROUNDED
	_canopy_mi.visible = false
	_open_elapsed = 0.0
	_predict_valid = false
	_update_camera_far(false)
	if was_canopy:
		has_chute = false
	_peak_sink = 0.0
	touchdown.emit(dmg, sink)
	if dmg > 0.0:
		_player.apply_damage(dmg, _player.global_position, Vector3.DOWN, "fall", false)
	Game.show_hint("Wasserlandung", 1.6)
	_player.force_water_check()


func get_predicted_landing() -> Vector3:
	return _predicted


func has_prediction() -> bool:
	return _predict_valid


func get_height() -> float:
	return _height


func get_peak_sink() -> float:
	return _peak_sink


func get_cut_count() -> int:
	return _cuts


## Nach dem Tod sauber am Boden starten (kein Geister-Sinkflug).
func reset_on_respawn() -> void:
	_phase = Phase.GROUNDED
	_open_elapsed = 0.0
	_peak_sink = 0.0
	_impact_sink = 0.0
	_predict_valid = false
	_canopy_mi.visible = false
	_update_camera_far(false)


func get_save_data() -> Dictionary:
	return {"chute": has_chute}


func load_save_data(d: Dictionary) -> void:
	has_chute = bool(d.get("chute", false))
