extends Node
## ============================================================
## Phase-5-Headless-Test: Wanted-Level, NPC-FSM (Alltag/Panik/Flucht/
## Angriff), Polizei-Angriff + Spieler-Schaden, NPC-Pool-Budget,
## Raycast-Wheel-Fahrzeug (Fahren/Drift/Crash-Panel/Einstieg).
## Start: godot --headless --path . res://tests/phase5_test.tscn
## ============================================================

var _frames: int = 0
var _world: Node = null
var _player: PlayerController = null
var _failures: Array[String] = []
var _civ: NpcAI = null
var _police: NpcAI = null
var _pool: NpcPool = null
var _vehicle: SandboxVehicle = null
var _crash_barrel: RigidBody3D = null
var _health_before: float = 100.0


func _ready() -> void:
	print("[P5] Lade Safehouse-Szene …")
	var scene: PackedScene = load("res://scenes/world/safehouse.tscn")
	_world = scene.instantiate()
	add_child(_world)


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P5] FAIL: ", msg)


func _process(_delta: float) -> void:
	_frames += 1
	match _frames:
		30: _check_wanted_and_pool()
		40: _check_fsm_panic()
		110: _check_fsm_flee()
		120: _check_police()
		170: _check_police_damage()
		180: _check_vehicle_enter()
		210: _vehicle_throttle()
		245: _check_vehicle_drive_crash()
		250: _check_vehicle_teardown()
		270: _finish()


func _check_wanted_and_pool() -> void:
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	if _player == null:
		_fail("Kein Spieler")
		return
	# Wanted-Level aus Heat.
	Game.wanted_heat = 0.0
	Game.add_crime(45.0)
	if Game.wanted_level == 2:
		print("[P5] Wanted-Level OK (Heat 45 -> Level 2)")
	else:
		_fail("Wanted-Level falsch (%d)" % Game.wanted_level)
	# Decay: Heat abbauen -> Level sinkt.
	Game.wanted_heat = 5.0
	Game._process(1.0)
	if Game.wanted_level == 0:
		print("[P5] Wanted-Decay OK")
	else:
		_fail("Wanted-Decay wirkt nicht (%d)" % Game.wanted_level)
	# NPC-Pool-Budget.
	_pool = NpcPool.new()
	_world.add_child(_pool)
	_pool.force_manage()
	if _pool.get_active_count() >= NpcPool.MAX_CIV:
		print("[P5] NPC-Pool OK (%d Zivilisten)" % _pool.get_active_count())
	else:
		_fail("Pool hat zu wenige NPCs (%d)" % _pool.get_active_count())
	# Polizei erscheint bei hohem Wanted-Level.
	Game.add_crime(100.0)   # Level 5
	_pool.force_manage()
	if _pool.get_police_count() >= 1:
		print("[P5] Polizei-Spawn OK (%d bei Level %d)" % [_pool.get_police_count(), Game.wanted_level])
	else:
		_fail("Keine Polizei bei hohem Wanted-Level")
	Game.wanted_heat = 0.0
	Game.wanted_level = 0


func _check_fsm_panic() -> void:
	# Eigenständiger Zivilist für deterministischen FSM-Test.
	_civ = NpcAI.new()
	_civ.position = _player.global_position + Vector3(6, 0.1, 0)
	_world.add_child(_civ)
	if _civ.get_state() == NpcAI.State.ALLTAG:
		print("[P5] FSM Startzustand Alltag OK")
	else:
		_fail("FSM startet nicht in Alltag")
	Game.emit_danger(_civ.global_position, true)
	if _civ.get_state() == NpcAI.State.PANIK:
		print("[P5] FSM Panik OK (Gefahr wahrgenommen)")
	else:
		_fail("FSM nicht in Panik nach Gefahr")


func _check_fsm_flee() -> void:
	if _civ == null:
		return
	if _civ.get_state() == NpcAI.State.FLUCHT:
		print("[P5] FSM Flucht OK (nach Panik-Timer)")
	else:
		_fail("FSM nicht in Flucht (state=%d)" % _civ.get_state())


func _check_police() -> void:
	Game.add_crime(100.0)   # Level 5 -> Polizei aggressiv
	_police = NpcAI.new()
	_police.is_police = true
	_police.position = _player.global_position + Vector3(0, 0.1, -8)
	_world.add_child(_police)
	_health_before = _player.health


func _check_police_damage() -> void:
	if _police == null:
		return
	if _police.get_state() == NpcAI.State.ANGRIFF:
		print("[P5] Polizei FSM Angriff OK")
	else:
		_fail("Polizei nicht in Angriff (state=%d)" % _police.get_state())
	if _player.health < _health_before:
		print("[P5] Polizei-Schaden OK (%.0f -> %.0f)" % [_health_before, _player.health])
	else:
		_fail("Polizei hat Spieler nicht beschädigt")
	Game.wanted_heat = 0.0
	Game.wanted_level = 0


func _check_vehicle_enter() -> void:
	_vehicle = SandboxVehicle.new()
	_vehicle.position = Vector3(6, 0.6, 6)
	_world.add_child(_vehicle)
	_vehicle.on_interact(_player)
	if not _vehicle.is_driven():
		_fail("Fahrzeug-Einstieg fehlgeschlagen")
		return
	if _vehicle.is_entry_transitioning():
		if not _player.is_interaction_locked() or not _player.visible:
			_fail("Einstiegsanimation muss Spieler sichtbar und Eingabe gesperrt halten")
			return
		# E während des Einstiegs bricht sauber ab und erlaubt einen neuen Versuch.
		_vehicle._exit()
		if _vehicle.is_driven() or _player.is_interaction_locked() or not _player.visible:
			_fail("Abbruch des Einstiegs hat Spieler-/Fahrerzustand nicht zurückgesetzt")
			return
		_vehicle.on_interact(_player)
	if _vehicle.is_entry_transitioning():
		print("[P5] Fahrzeug-Einstieg blendet enter_car ein; Abbruch/erneuter Einstieg OK")
	else:
		print("[P5] Fahrzeug-Einstieg nutzt synchronen Fallback (Clip nicht verfügbar)")


func _vehicle_throttle() -> void:
	Input.action_press("move_forward")


func _check_vehicle_drive_crash() -> void:
	if _vehicle == null:
		return
	if _vehicle.is_entry_transitioning():
		_fail("Einstiegsanimation endete nicht innerhalb des Übergangsfensters")
		return
	if _player.process_mode != Node.PROCESS_MODE_DISABLED or _player.visible:
		_fail("Fahrerzustand wurde nach Einstieg nicht verborgen/deaktiviert")
		return
	Input.action_release("move_forward")
	if _vehicle.get_speed() > 0.2:
		print("[P5] Fahrzeug-Antrieb OK (Speed %.2f m/s)" % _vehicle.get_speed())
	else:
		_fail("Fahrzeug bewegt sich nicht (%.2f) pos=%s" % [_vehicle.get_speed(), str(_vehicle.global_position)])
	# Crash: Panel abwerfen (Gore-Pool).
	_crash_barrel = PropFactory.spawn_barrel(_world, _vehicle.global_position + Vector3(0, 0.5, -3))
	_vehicle._last_speed = 15.0
	_vehicle._panel_cooldown = 0.0
	_vehicle._on_body_entered(_crash_barrel)
	var panel_active := false
	for p in Gore._panels:
		if p.visible:
			panel_active = true
	if panel_active:
		print("[P5] Crash-Panel OK (Karosserie-Teil abgeworfen)")
	else:
		_fail("Kein Panel bei Crash abgeworfen")
	# Ausstieg.
	_vehicle._exit()
	var body_mesh := _player.get_body_mesh()
	var exit_anim_ok := body_mesh == null or not body_mesh.is_vehicle_transition_active() \
		or body_mesh.get_rig().get_pose_clip() == "exit_car"
	var exit_lock_matches := _vehicle.is_exit_transitioning() == _player.is_interaction_locked()
	if not _vehicle.is_driven() and _player.process_mode == Node.PROCESS_MODE_INHERIT \
		and exit_lock_matches and exit_anim_ok:
		if _vehicle.is_exit_transitioning():
			_vehicle._advance_exit_transition(0.6)
		if _player.is_interaction_locked():
			_fail("Fahrzeug-Ausstiegs-Lock wurde nicht freigegeben")
			return
		print("[P5] Fahrzeug-Ausstieg OK (Übergang und zeitbegrenzter Eingabe-Lock)")
	else:
		_fail("Ausstieg fehlgeschlagen (clip=%s locked=%s)" % [
			body_mesh.get_rig().get_pose_clip() if body_mesh != null else "no body mesh",
			_player.is_interaction_locked(),
		])


func _check_vehicle_teardown() -> void:
	var transient_vehicle := SandboxVehicle.new()
	transient_vehicle.position = _player.global_position + Vector3(3.0, 0.6, 0.0)
	_world.add_child(transient_vehicle)
	transient_vehicle.on_interact(_player)
	if not transient_vehicle.is_driven():
		_fail("Teardown-Testfahrzeug konnte Spieler nicht übernehmen")
		return
	if transient_vehicle.is_entry_transitioning():
		transient_vehicle._finish_entry_transition()
	if _player.process_mode != Node.PROCESS_MODE_DISABLED or _player.visible:
		_fail("Teardown-Testfahrer wurde vor Entfernung nicht korrekt gebunden")
		return
	_player._player_dead = true
	transient_vehicle._physics_process(1.0 / 60.0)
	_player._player_dead = false
	if (
		transient_vehicle.is_driven()
		or _player.process_mode != Node.PROCESS_MODE_INHERIT
		or not _player.visible
	):
		_fail("Fahrzeug löste Fahrer bei Tod nicht sauber aus")
		return
	transient_vehicle.on_interact(_player)
	if transient_vehicle.is_entry_transitioning():
		transient_vehicle._finish_entry_transition()
	if not transient_vehicle.is_driven():
		_fail("Fahrzeug konnte nach Todestest nicht erneut betreten werden")
		return
	transient_vehicle.queue_free()
	await get_tree().process_frame
	if (
		_player.process_mode != Node.PROCESS_MODE_INHERIT
		or not _player.visible
		or _player.is_interaction_locked()
		or _player.get_camera() == null
		or not _player.get_camera().current
	):
		_fail("Entferntes Fahrzeug ließ Spieler verborgen, gesperrt oder ohne Kamera zurück")
		return
	print("[P5] Fahrzeug-Teardown gibt Fahrer und Spielerkamera frei")


func _finish() -> void:
	if _failures.is_empty():
		print("[P5] PASS — Alle Phase-5-Checks grün (Wanted, FSM, Polizei, Pool, Fahrzeug)")
		get_tree().quit(0)
	else:
		print("[P5] FAIL — %d Fehler: %s" % [_failures.size(), "; ".join(_failures)])
		get_tree().quit(1)
