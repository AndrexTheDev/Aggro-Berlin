class_name FerryTraffic
extends Node
## ============================================================
## FerryTraffic — Berliner Ausflugsschiffe auf der Spree (Phase 13)
## ------------------------------------------------------------
## Vorlage: Stern und Kreisschifffahrt, 32 Fahrgastschiffe auf 80
## Anlegestellen. Hier: 2 Dampfer auf der festen Spree-Polylinie,
## die an Anlegern kurz halten. Ausflugsschiffe haben Vorfahrt —
## wer als Spieler hineinrast, zahlt Bußgeld (SandboxBoat).
## ------------------------------------------------------------
## PERFORMANCE: maximal 2 Boote, nur aktiv wenn der Spieler in der
## Nähe ist (Streaming-Prinzip). Route = bestehende BerlinMap.SPREE,
## keine zweite Datenquelle. Kein Pathfinding: Polylinie + Lookahead.
## ============================================================

const MAX_FERRIES := 2
const ACTIVE_DIST := 260.0
const STOP_TIME := 4.0
const ARRIVE_DIST := 12.0
## Anlegestellen als Index in die SPREE-Polylinie (Hafen Treptow,
## Mitte/Oberbaum, Friedrichshagen-Richtung).
const STOPS := [2, 4, 6]

var _ferries: Array[SandboxBoat] = []
var _next_stop: Array[int] = []
var _wait: Array[float] = []
var _player: Node3D = null
var _tick: float = 0.0


func _ready() -> void:
	add_to_group("ferry_traffic")
	_player = get_tree().get_first_node_in_group("player") as Node3D


func _process(delta: float) -> void:
	_tick += delta
	if _tick < 0.25:
		return
	var step := _tick
	_tick = 0.0
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	if _player == null:
		return
	# Dampfer nur in Spielernähe vorhalten (wie NPC-/Verkehrs-Pool).
	var near := false
	for f in _ferries:
		if is_instance_valid(f) and f.global_position.distance_to(_player.global_position) < ACTIVE_DIST:
			near = true
			break
	if _ferries.is_empty():
		near = true
	if not near:
		return
	if _ferries.size() < MAX_FERRIES:
		_spawn_ferry()
	_advance(step)


func _spawn_ferry() -> void:
	var idx := _ferries.size()
	var line := BerlinMap.SPREE
	var start_i := 1 + idx * 4
	if start_i >= line.size():
		start_i = 1
	var p: Vector2 = line[start_i]
	var b := SandboxBoat.new()
	b.boat_id = "ferry_%d" % idx
	b.boat_name = "MS Stern von Treptow" if idx == 0 else "MS Müggelsee"
	b.motor_ps = 40
	b.drive_mode = SandboxBoat.DriveMode.FERRY
	# Fahrgastschiff: schwerer und träger, aber die Pontons müssen das
	# Gewicht tragen (4 × Vollvolumen × 9810 N/m³ > Gewicht).
	b.mass = 2200.0
	b.pontoon_radius = 0.85
	b.position = Vector3(p.x, WaterLib.LEVEL + 0.3, p.y)
	add_child(b)
	_ferries.append(b)
	_next_stop.append(idx % STOPS.size())
	_wait.append(0.0)


func _advance(delta: float) -> void:
	var line := BerlinMap.SPREE
	for i in _ferries.size():
		var f := _ferries[i]
		if not is_instance_valid(f):
			continue
		if f.has_driver():
			continue      # Spieler hat den Dampfer gekapert.
		if _wait[i] > 0.0:
			_wait[i] = maxf(0.0, _wait[i] - delta)
			f.linear_velocity = f.linear_velocity * 0.85
			continue
		var stop_i: int = STOPS[_next_stop[i]]
		var target: Vector2 = line[clampi(stop_i, 0, line.size() - 1)]
		var pos := Vector2(f.global_position.x, f.global_position.z)
		if pos.distance_to(target) < ARRIVE_DIST:
			_wait[i] = STOP_TIME
			_next_stop[i] = (_next_stop[i] + 1) % STOPS.size()
			continue
		# Bug auf das Ziel drehen und sanft vorausschieben.
		var want := (target - pos).normalized()
		var fwd := Vector3(-f.global_transform.basis.z.x, 0.0, -f.global_transform.basis.z.z).normalized()
		var want3 := Vector3(want.x, 0.0, want.y)
		var angle := fwd.signed_angle_to(want3, Vector3.UP)
		f.angular_velocity = Vector3(0, clampf(angle * 1.2, -0.5, 0.5), 0)
		f.linear_velocity = Vector3(want.x, f.linear_velocity.y, want.y) * 2.4


func get_ferry_count() -> int:
	var n := 0
	for f in _ferries:
		if is_instance_valid(f):
			n += 1
	return n


## Nächste Anlegestelle (für HUD/Hinweise).
func get_stop_names() -> Array[String]:
	return ["Hafen Treptow", "Oberbaumbrücke", "Rummelsburger Bucht"]
