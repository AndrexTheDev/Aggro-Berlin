class_name SurfSystem
extends Node
## ============================================================
## SurfSystem — Dach-Surfen auf Tram, S-Bahn und Heli (Phase 81)
## ------------------------------------------------------------
##  * Wer auf dem Dach eines fahrenden Fahrzeugs steht, wird exakt
##    mitgenommen (Position UND Drehung), nicht nur per Tempo.
##  * Beim Abspringen bleibt der Schwung des Fahrzeugs erhalten.
##  * Fahrtwind: ungeduckt treibt er einen bei Tempo vom Dach.
##  * Aufstieg über Dachleitern (SurfLadder, Taste E).
## ------------------------------------------------------------
## Die Dachprüfung rechnet im KOORDINATENSYSTEM des Fahrzeugs: Dach
## ist die Oberkante seiner Collider-Boxen. Das ist exakt und hängt
## nicht davon ab, wann die Physik-Engine den bewegten Körper sieht —
## nötig, weil der Zug beim Losfahren dreht und die Tram springt.
## PERFORMANCE: ein paar AABB-Tests pro Physik-Tick, kein Raycast
## (nur der Fahrtwind prüft 1 Strahl), 1 HUD-Label.
## ============================================================

const REACH := 0.4            # m unter der Dachkante, in denen das Dach zählt
const LIFT := 0.35            # m über der Dachkante, die noch als „steht“ gelten
const EDGE := 0.1             # m Überstand an den Dachkanten
const MAX_SPEED := 45.0       # Deckel für den übernommenen Schwung (m/s)
const WIND_MIN_SPEED := 5.0   # darunter kein Fahrtwind
const WIND_REF_SPEED := 14.0  # Tempo, ab dem der volle Schub wirkt
const WIND_DRIFT := 0.9       # m/s Abdrift bei vollem Schub (ungeduckt)
const INHERIT := 1.0          # Anteil des Fahrzeug-Tempos beim Verlassen
const NO_ROOF := -1.0e9

var _player: PlayerController = null
var _body: Node3D = null
var _prev: Transform3D = Transform3D.IDENTITY
var _vel: Vector3 = Vector3.ZERO
var _time: float = 0.0
var _leaves: int = 0
var _boxes: Dictionary = {}          # Instanz-ID -> Array[AABB] (Dachflächen, lokal)
var _surfables: Array[Node] = []
var _tick: int = 0
var _wind_ray: PhysicsRayQueryParameters3D
var _canvas: CanvasLayer
var _label: Label


func setup(player: PlayerController) -> void:
	_player = player
	_wind_ray = PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.ZERO, 1 | 4 | 8 | 16)
	_wind_ray.exclude = [player.get_rid()]
	# Nach Fahrzeugen UND Spieler laufen: das Fahrzeug hat sich in diesem
	# Tick bereits bewegt, der Spieler ist schon gelaufen — die Differenz ist exakt.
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
	# 1) Mitnahme: der Bewegung des Fahrzeugs seit dem letzten Tick folgen.
	if _body != null:
		_carry(delta)
	# 2) Steht der Spieler (noch) auf einem surfbaren Dach?
	var body := _roof_under()
	if body == null:
		_drop(true)
		_update_hud()
		return
	if body != _body:
		# Neues Dach: ab jetzt mitnehmen (dieser Tick noch ohne Differenz).
		_body = body
		_prev = body.global_transform
		_vel = Vector3.ZERO
		_time = 0.0
		Game.show_hint("Dach-Surfen — [C] ducken gegen den Fahrtwind", 2.5)
		_update_hud()
		return
	# 3) Auf der Dachfläche halten (die Physik sieht den Körper evtl. später).
	_hold_on_roof()
	_time += delta
	_wind(delta)
	_update_hud()


## Position UND Drehung des Spielers an die Fahrzeugbewegung koppeln.
func _carry(delta: float) -> void:
	var cur := _body.global_transform
	var d := cur * _prev.affine_inverse()
	_prev = cur
	var p := _player.global_position
	var np := d * p
	var v := (np - p) / maxf(delta, 0.0001)
	if v.length() > MAX_SPEED:
		v = v.normalized() * MAX_SPEED
	_vel = v
	_player.global_position = np
	var yaw := atan2(-d.basis.x.z, d.basis.x.x)
	if absf(yaw) > 0.000001:
		_player.global_rotate(Vector3.UP, yaw)


## Surf bares Fahrzeug, unter dessen Dachfläche der Spieler steht (oder null).
func _roof_under() -> Node3D:
	_tick += 1
	if _tick >= 30 or _surfables.is_empty():
		_tick = 0
		_surfables = get_tree().get_nodes_in_group("surfable")
	for n in _surfables:
		var b := n as Node3D
		if b == null or not is_instance_valid(b) or not b.is_inside_tree():
			continue
		var local := b.global_transform.affine_inverse() * _player.global_position
		if _roof_top(b, local) > NO_ROOF:
			return b
	return null


## Höhe der Dachkante unter dem Punkt (Fahrzeug-Koordinaten) oder NO_ROOF.
func _roof_top(body: Node3D, local: Vector3) -> float:
	var best := NO_ROOF
	for box in _roof_boxes(body):
		var aabb := box as AABB
		if local.x < aabb.position.x - EDGE or local.x > aabb.end.x + EDGE:
			continue
		if local.z < aabb.position.z - EDGE or local.z > aabb.end.z + EDGE:
			continue
		if local.y < aabb.end.y - REACH or local.y > aabb.end.y + LIFT:
			continue
		best = maxf(best, aabb.end.y)
	return best


## Dachflächen (Oberkanten der Collider-Boxen) in Fahrzeug-Koordinaten, gecacht.
func _roof_boxes(body: Node3D) -> Array:
	var key := body.get_instance_id()
	if _boxes.has(key):
		return _boxes[key]
	var out: Array = []
	var inv := body.global_transform.affine_inverse()
	for c in body.get_children():
		var cs := c as CollisionShape3D
		if cs == null or cs.shape == null or cs.disabled:
			continue
		var a := _shape_box(cs.shape)
		if a.size == Vector3.ZERO:
			continue
		out.append((inv * cs.global_transform) * a)
	_boxes[key] = out
	return out


func _shape_box(shape: Shape3D) -> AABB:
	if shape is BoxShape3D:
		var s := (shape as BoxShape3D).size
		return AABB(-s * 0.5, s)
	if shape is ConvexPolygonShape3D:
		var pts: PackedVector3Array = (shape as ConvexPolygonShape3D).points
		if pts.is_empty():
			return AABB()
		var a := AABB(pts[0], Vector3.ZERO)
		for p in pts:
			a = a.expand(p)
		return a
	var mesh := shape.get_debug_mesh()
	if mesh != null:
		return mesh.get_aabb()
	return AABB()


## Der Spieler kann nicht in der Dachfläche stecken: Füße auf die Kante setzen.
func _hold_on_roof() -> void:
	var local := _body.global_transform.affine_inverse() * _player.global_position
	var top := _roof_top(_body, local)
	if top > NO_ROOF and local.y < top:
		local.y = top + 0.02
		_player.global_position = _body.global_transform * local


## Fahrzeug verlassen: Schwung mitnehmen (nur beim echten Verlassen).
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
