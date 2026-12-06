class_name Buoyancy
extends Node
## ============================================================
## Buoyancy — HL2-artiger Auftrieb für Prop-RigidBodies (Phase 46)
## ------------------------------------------------------------
## HL2 (Havok VPhysics) ließ Fässer/Kisten/Reifen in Wasser treiben —
## wir wenden dieselbe Physik auf unsere grabbaren Props an: ein
## Pontton-Kraftfeld an EINEM Auftrieb-Punkt pro Body (nicht pro Form),
## identisch zur Trümmer-Physik (Destruction-Phase 13) — EINE Wahrheit
## für „was schwimmt, was nicht“.
## ------------------------------------------------------------
## PERFORMANCE (iGPU-Gesetz):
##  * Props registrieren sich per Gruppe "buoyant" (nur Fässer, Kisten,
##    Stühle, Reifen — Eisen/Stahl sinken physikalisch korrekt).
##  * Scan alle 0,5 s (Group-Refresh), Kräfte nur auf Körper IM Wasser.
##  * Maximal ca. ein Dutzend Prop-Bodies weltweit — ~3 Force-Calls je
##    Body, 0 Constraint-Solver, 0 Allokation pro Frame.
##  * Schlafende Körper werden übersprungen; im Wasser wird can_sleep
##    temporär deaktiviert (sonst schläft der Ponton-Träger ein) und
##    am Ufer wieder freigegeben.
## ============================================================

const SCAN_INTERVAL := 0.5
const WATER_DRAG := 0.6
const CURRENT_PULL := 0.5
const ANGULAR_DRAG := 0.25
const RADIUS_DEFAULT := 0.35

var _bodies: Array[RigidBody3D] = []
var _scan_timer: float = 0.0
var _radii: Dictionary = {}          # body_id -> Auftriebs-Radius (m)
var _forced_awake: Dictionary = {}   # body_id -> true, wenn can_sleep gestoppt wurde


func _physics_process(delta: float) -> void:
	_scan_timer -= delta
	if _scan_timer <= 0.0:
		_scan_timer = SCAN_INTERVAL
		_rescan()
	if _bodies.is_empty():
		return
	for body in _bodies:
		if body == null or not is_instance_valid(body):
			continue
		_apply(body)


func _rescan() -> void:
	_bodies.clear()
	_radii.clear()
	for b in get_tree().get_nodes_in_group("buoyant"):
		if b is RigidBody3D and is_instance_valid(b):
			_bodies.append(b)
			_radii[b.get_instance_id()] = _radius_of(b)


func _apply(body: RigidBody3D) -> void:
	var xz := Vector2(body.global_position.x, body.global_position.z)
	if not WaterLib.is_water(xz):
		_restore_sleep(body)
		return
	var id := body.get_instance_id()
	if body.sleeping:
		body.sleeping = false
	if body.can_sleep:
		body.can_sleep = false
		_forced_awake[id] = true
	var radius := float(_radii.get(id, RADIUS_DEFAULT))
	var force := WaterLib.pontoon_force(body.global_position, radius,
		body.linear_velocity, WaterLib.t)
	if force != 0.0:
		body.apply_central_force(Vector3.UP * force)
	# Widerstand gegen Wasser-Längsbewegung + leichte Schwall-Drift.
	body.apply_central_force(-body.linear_velocity * body.mass * WATER_DRAG)
	body.apply_central_force(WaterLib.current_at(xz) * body.mass * CURRENT_PULL)
	body.apply_torque(-body.angular_velocity * body.mass * ANGULAR_DRAG)


func _restore_sleep(body: RigidBody3D) -> void:
	var id := body.get_instance_id()
	if _forced_awake.has(id):
		body.can_sleep = true
		_forced_awake.erase(id)


func _radius_of(body: RigidBody3D) -> float:
	if body.has_meta("buoy_radius"):
		return float(body.get_meta("buoy_radius"))
	for c in body.get_children():
		if c is CollisionShape3D and (c as CollisionShape3D).shape != null:
			var shape: Shape3D = (c as CollisionShape3D).shape
			if shape is CylinderShape3D:
				return maxf(0.12, (shape as CylinderShape3D).radius)
			if shape is BoxShape3D:
				var bs := (shape as BoxShape3D).size
				return maxf(0.12, maxf(bs.x, bs.z) * 0.5)
			if shape is SphereShape3D:
				return maxf(0.12, (shape as SphereShape3D).radius)
			if shape is CapsuleShape3D:
				return maxf(0.12, (shape as CapsuleShape3D).radius)
	return RADIUS_DEFAULT
