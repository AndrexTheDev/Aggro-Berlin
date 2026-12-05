extends Node
## ============================================================
## Phase-6-Headless-Test: Verkehr (Spurfolge/Budget/Despawn),
## Polizei-Verfolgung (Seek + Ramm-Schaden), Straßensperre ab Level 4.
## Start: godot --headless --path . res://tests/phase6_test.tscn
## ============================================================

const ROAD_POS := Vector3(256, 0.2, 256)   # Chunk (4,4) = ROAD-Zone

var _frames: int = 0
var _world: Node = null
var _player: PlayerController = null
var _mgr: TrafficManager = null
var _failures: Array[String] = []
var _spawn_xs: Array[float] = []
var _police_ref: SandboxVehicle = null
var _police_init_dist: float = 0.0
var _health_before: float = 100.0


func _ready() -> void:
	print("[P6] Lade Safehouse-Szene …")
	var scene: PackedScene = load("res://scenes/world/safehouse.tscn")
	_world = scene.instantiate()
	add_child(_world)


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P6] FAIL: ", msg)


func _process(_delta: float) -> void:
	_frames += 1
	match _frames:
		20: _setup()
		120: _check_traffic_move()
		130: _check_despawn()
		140: _check_police_spawn()
		220: _check_police_approach()
		230: _check_roadblock()
		245: _check_roadblock_clear()
		260: _finish()


func _setup() -> void:
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	if _player == null:
		_fail("Kein Spieler")
		return
	# Großer Boden-Collider für die Fahrzeug-Physik (ROAD-Region).
	var ground := StaticBody3D.new()
	ground.collision_layer = 1
	ground.collision_mask = 0
	ground.position = Vector3(256, -0.5, 256)
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1400, 1, 1400)
	col.shape = bs
	ground.add_child(col)
	_world.add_child(ground)
	# Spieler auf eine echte ROAD-Zone teleportieren.
	_player.global_position = ROAD_POS
	_player.velocity = Vector3.ZERO
	_mgr = TrafficManager.new()
	_world.add_child(_mgr)
	_mgr.force_manage()
	if _mgr.get_traffic_count() == TrafficManager.MAX_TRAFFIC:
		print("[P6] Verkehrs-Budget OK (%d Autos)" % _mgr.get_traffic_count())
	else:
		_fail("Verkehrs-Budget falsch (%d)" % _mgr.get_traffic_count())
	for v in _mgr._traffic:
		_spawn_xs.append(v.global_position.x)


func _check_traffic_move() -> void:
	var max_moved := 0.0
	var max_speed := 0.0
	for i in _mgr._traffic.size():
		var v: SandboxVehicle = _mgr._traffic[i]
		if i < _spawn_xs.size():
			max_moved = maxf(max_moved, absf(v.global_position.x - _spawn_xs[i]))
		max_speed = maxf(max_speed, v.get_speed())
	if max_moved > 0.8 and max_speed > 0.4:
		print("[P6] Verkehrs-KI OK (max Weg %.2f m, Speed %.2f m/s)" % [max_moved, max_speed])
	else:
		_fail("Verkehr bewegt sich nicht (Weg %.2f, Speed %.2f)" % [max_moved, max_speed])


func _check_despawn() -> void:
	# Weit weg teleportieren -> alle Autos despawnen + neu spawnen.
	_player.global_position = ROAD_POS + Vector3(400, 0, 0)
	_player.velocity = Vector3.ZERO
	_mgr.force_manage()
	var max_d := 0.0
	for v in _mgr._traffic:
		max_d = maxf(max_d, v.global_position.distance_to(_player.global_position))
	if _mgr.get_traffic_count() == TrafficManager.MAX_TRAFFIC and max_d < 150.0:
		print("[P6] Despawn/Reuse OK (alle Autos < 150 m zum neuen Spieler, max %.0f m)" % max_d)
	else:
		_fail("Despawn/Reuse fehlgeschlagen (count=%d, max_d=%.0f)" % [_mgr.get_traffic_count(), max_d])
	# Zurück für die Polizei-Tests.
	_player.global_position = ROAD_POS
	_player.velocity = Vector3.ZERO
	_mgr.force_manage()


func _check_police_spawn() -> void:
	Game.wanted_heat = 100.0
	Game.wanted_level = 5
	_mgr.force_manage()
	if _mgr.get_police_car_count() >= 1:
		print("[P6] Polizei-Verfolgung Spawn OK (%d Wagen bei Level 5)" % _mgr.get_police_car_count())
		_police_ref = _mgr._police[0]
		_police_init_dist = _police_ref.global_position.distance_to(_player.global_position)
	else:
		_fail("Keine Polizei-Wagen bei hohem Wanted-Level")


func _check_police_approach() -> void:
	if _police_ref == null or not is_instance_valid(_police_ref):
		_fail("Polizei-Referenz ungültig")
		return
	var d := _police_ref.global_position.distance_to(_player.global_position)
	if d < _police_init_dist - 0.5:
		print("[P6] Polizei-Seek OK (Distanz %.1f -> %.1f m, Speed %.2f)" % [_police_init_dist, d, _police_ref.get_speed()])
	else:
		_fail("Polizei nähert sich nicht (%.1f -> %.1f)" % [_police_init_dist, d])
	# Ramm-Schaden deterministisch prüfen (Aufprall > 4 m/s).
	_health_before = _player.health
	_police_ref._last_speed = 10.0
	_police_ref._on_body_entered(_player)
	if _player.health < _health_before:
		print("[P6] Polizei-Ramm-Schaden OK (%.0f -> %.0f)" % [_health_before, _player.health])
	else:
		_fail("Polizei-Ramm verursacht keinen Schaden")


func _check_roadblock() -> void:
	Game.wanted_heat = 100.0
	Game.wanted_level = 5
	_mgr.force_manage()
	if _mgr.has_roadblock():
		var barriers := 0
		for c in _mgr._roadblock.get_children():
			if c is StaticBody3D:
				barriers += 1
		if barriers >= 3:
			print("[P6] Straßensperre OK (%d Barrieren bei Level 5)" % barriers)
		else:
			_fail("Sperre hat zu wenige Barrieren (%d)" % barriers)
	else:
		_fail("Keine Straßensperre bei Level 5")


func _check_roadblock_clear() -> void:
	Game.wanted_heat = 0.0
	Game.wanted_level = 0
	_mgr.force_manage()
	if not _mgr.has_roadblock() and _mgr.get_police_car_count() == 0:
		print("[P6] Eskalation-Abbau OK (Sperre weg, Polizei weg)")
	else:
		_fail("Eskalation wird bei Level 0 nicht abgebaut")


func _finish() -> void:
	if _failures.is_empty():
		print("[P6] PASS — Alle Phase-6-Checks grün (Verkehr, Despawn, Polizei-Seek/Ramm, Straßensperre)")
		get_tree().quit(0)
	else:
		print("[P6] FAIL — %d Fehler: %s" % [_failures.size(), "; ".join(_failures)])
		get_tree().quit(1)
