class_name SurfSystem
extends Node
## ============================================================
## SurfSystem — Dach-Surfen auf Tram und S-Bahn (Phase 81)
## ------------------------------------------------------------
##  * Wer auf dem Dach eines fahrenden Zuges steht, wird exakt
##    mitgenommen (Position UND Drehung), nicht nur per Tempo.
##  * Beim Abspringen bleibt der Schwung des Zuges erhalten.
##  * Fahrtwind: ungeduckt treibt er einen bei Tempo vom Dach.
##  * Aufstieg über Dachleitern (SurfLadder, Taste E).
## PERFORMANCE: 1 Raycast pro Physik-Tick, 1 HUD-Label.
## ============================================================

const REACH := 0.4            # m unter den Füßen, in denen das Dach zählt
const WIND_MIN_SPEED := 5.0   # darunter kein Fahrtwind
const WIND_REF_SPEED := 14.0  # Tempo, ab dem der volle Schub wirkt
const WIND_DRIFT := 0.9       # m/s Abdrift bei vollem Schub (ungeduckt)
const INHERIT := 1.0          # Anteil des Zug-Tempos beim Verlassen
const MASK := 16              # Fahrzeug-Ebene

var _player: PlayerController = null
var _body: Node3D = null
var _prev: Transform3D = Transform3D.IDENTITY
var _vel: Vector3 = Vector3.ZERO
var _time: float = 0.0
var _leaves: int = 0
var _ray: PhysicsRayQueryParameters3D
var _wind_ray: PhysicsRayQueryParameters3D
var _canvas: CanvasLayer
var _label: Label


func setup(player: PlayerController) -> void:
	_player = player
	_ray = PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.ZERO, MASK)
	_wind_ray = PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.ZERO, 1 | 4 | 8 | 16)
	_wind_ray.exclude = [player.get_rid()]
	# Nach Fahrzeugen UND Spieler laufen: der Zug hat sich in diesem Tick
	# bereits bewegt, der Spieler ist schon gelaufen — die Differenz ist exakt.
	process_physics_priority = 100
	_build_hud()


func _physics_process(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		return
	if _body != null and not is_instance_valid(_body):
		_body = null
		_vel = Vector3.ZERO
		_time = 0.0
	if Game.transit_riding or _player.is_dead() or _player.is_mantling():
		_drop(false)
		_update_hud()
		return
	_ray.from = _player.global_position + Vector3.UP * 0.5
	_ray.to = _player.global_position - Vector3.UP * REACH
	var hit := _player.get_world_3d().direct_space_state.intersect_ray(_ray)
	var body: Node3D = null
	if not hit.is_empty():
		var c: Object = hit.get("collider")
		if c is Node3D and (c as Node).is_in_group("surfable"):
			body = c
	if body == null:
		_drop(true)
		_update_hud()
		return
	if body != _body:
		# Neues Dach: ab jetzt mitnehmen (erster Tick noch ohne Differenz).
		_body = body
		_prev = body.global_transform
		_vel = Vector3.ZERO
		_time = 0.0
		Game.show_hint("Dach-Surfen — [C] ducken gegen den Fahrtwind", 2.5)
		_update_hud()
		return
	var cur := body.global_transform
	var d := cur * _prev.affine_inverse()
	_prev = cur
	var p := _player.global_position
	var np := d * p
	_vel = (np - p) / maxf(delta, 0.0001)
	_player.global_position = np
	var yaw := atan2(-d.basis.x.z, d.basis.x.x)
	if absf(yaw) > 0.000001:
		_player.global_rotate(Vector3.UP, yaw)
	_time += delta
	_wind(delta)
	_update_hud()


## Zug verlassen: Schwung mitnehmen (nur beim echten Verlassen).
func _drop(inherit: bool) -> void:
	if _body == null:
		return
	_body = null
	_leaves += 1
	if inherit and INHERIT > 0.0:
		var v := _player.velocity
		v.x += _vel.x * INHERIT
		v.z += _vel.z * INHERIT
		_player.velocity = v
	_vel = Vector3.ZERO
	_time = 0.0


## Fahrtwind: ungeduckt treibt er den Spieler entgegen der Fahrtrichtung
## vom Dach. Nicht in Geometrie drücken (1 Raycast, nur bei Tempo).
func _wind(delta: float) -> void:
	if _player.is_crouching():
		return
	var flat := Vector3(_vel.x, 0.0, _vel.z)
	var sp := flat.length()
	if sp <= WIND_MIN_SPEED:
		return
	var f := clampf((sp - WIND_MIN_SPEED) / (WIND_REF_SPEED - WIND_MIN_SPEED), 0.0, 1.3)
	var push := -flat / sp * WIND_DRIFT * f * f * delta
	_wind_ray.from = _player.global_position + Vector3.UP * 0.7
	_wind_ray.to = _wind_ray.from + push.normalized() * 0.6
	if _player.get_world_3d().direct_space_state.intersect_ray(_wind_ray).is_empty():
		_player.global_position += push


func _build_hud() -> void:
	_canvas = CanvasLayer.new()
	_canvas.layer = 12
	add_child(_canvas)
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 16)
	_label.position = Vector2(20, 414)
	_label.visible = false
	_canvas.add_child(_label)


func _update_hud() -> void:
	var on := _body != null
	if _label.visible != on:
		_label.visible = on
	if on:
		_label.text = "Dach-Surfen · %.0f km/h · [C] ducken gegen den Fahrtwind" % (
			Vector2(_vel.x, _vel.z).length() * 3.6)


# ------------------------------------------------------------
# Test-/Skript-API
# ------------------------------------------------------------

func is_surfing() -> bool:
	return _body != null


func surf_body() -> Node3D:
	return _body


func surf_velocity() -> Vector3:
	return _vel


func surf_time() -> float:
	return _time


func leave_count() -> int:
	return _leaves
