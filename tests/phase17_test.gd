extends Node
## ============================================================
## Phase-17-Headless-Test: Hubschrauber & Luftmissionen.
## Heli (Auftrieb/Schweben/Kollektiv/Zyklisch/Heckrotor/Landung),
## Flugschule (Rundflug-Ringe + Präzisionssprung mit Medaillen),
## neue Zufalls-Events (Bike-Diebstahl, Geldtransporter), Persistenz.
## Start: godot --headless --path . res://tests/phase17_test.tscn
## ============================================================

var _frames: int = 0
var _world: Node = null
var _player: PlayerController = null
var _airfield: Airfield = null
var _school: FlightSchool = null
var _events: RandomEventSystem = null
var _heli: SandboxHeli = null
var _heli_start_alt: float = 0.0
var _failures: Array[String] = []

const EVENT_P := Vector3(520, 0.1, 0)


func _ready() -> void:
	print("[P17] Lade Open World …")
	_world = load("res://scenes/world/world.tscn").instantiate()
	add_child(_world)


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P17] FAIL: ", msg)


func _ok(msg: String) -> void:
	print("[P17] ", msg)


func _process(_delta: float) -> void:
	_frames += 1
	match _frames:
		20: _setup()
		30: _check_heli_math()
		40: _heli_enter()
		46: _check_heli_enter()
		50: _heli_collective()
		170: _check_heli_rise()
		175: _heli_cyclic()
		205: _check_heli_cyclic()
		210: _heli_exit()
		220: _check_heli_exit()
		230: _ring_start()
		240: _ring_pass(0)
		248: _ring_pass(1)
		256: _ring_pass(2)
		264: _ring_pass(3)
		272: _ring_pass(4)
		280: _check_ring_complete()
		290: _jump_start()
		296: _check_jump_setup()
		302: _jump_land()
		310: _check_jump_score()
		320: _event_bike_theft()
		326: _tap_key(KEY_E)
		334: _check_bike_theft()
		340: _event_money_truck()
		346: _tap_key(KEY_E)
		354: _check_money_truck()
		360: _check_persistence()
		380: _finish()


func _setup() -> void:
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	if _player == null:
		_fail("Kein Spieler")
		return
	Game.money = 500000
	Game.clear_wanted()
	_airfield = get_tree().get_first_node_in_group("airfield") as Airfield
	_school = get_tree().get_first_node_in_group("flight_school") as FlightSchool
	_events = get_tree().get_first_node_in_group("random_event_system") as RandomEventSystem
	if _airfield == null or _school == null or _events == null:
		_fail("P17-Subsysteme fehlen in der Welt")
		return
	# Spieler zum Helipad bringen, damit der Heli streamt.
	_player.global_position = _airfield.get_helipad() + Vector3(6, 1.0, 6)
	_player.velocity = Vector3.ZERO
	_ok("Spieler + Heli-/Flugschul-Subsysteme bereit")


# ------------------------------------------------------------
# Hubschrauber
# ------------------------------------------------------------

func _check_heli_math() -> void:
	# Schweben: Auftrieb bei hover_collective = Gewicht.
	var hc := HeliLib.hover_collective()
	var lift := HeliLib.lift_force(Basis(), hc)
	if absf(lift.y - HeliLib.MASS * HeliLib.GRAVITY) > 1.0:
		_fail("Schweben-Auftrieb != Gewicht (%.1f vs %.1f)" % [lift.y, HeliLib.MASS * HeliLib.GRAVITY])
		return
	# Kollektiv 0 = kein Auftrieb, Kollektiv 1 = MAX_LIFT.
	if HeliLib.lift_force(Basis(), 0.0).length() > 0.01:
		_fail("Kollektiv 0 erzeugt Auftrieb")
		return
	if absf(HeliLib.lift_force(Basis(), 1.0).y - HeliLib.MAX_LIFT) > 1.0:
		_fail("Kollektiv 1 != MAX_LIFT")
		return
	# Landung: weich = sicher, hart = Crash + Schaden.
	if not HeliLib.landing_is_safe(3.0) or HeliLib.landing_is_safe(8.0):
		_fail("Landungs-Sicherheit falsch")
		return
	if HeliLib.landing_damage(3.0) != 0.0 or HeliLib.landing_damage(8.0) <= 0.0:
		_fail("Landungs-Schaden falsch")
		return
	# Widerstand wirkt entgegen der Bewegung.
	var drag := HeliLib.drag_force(Basis(), Vector3(10, 0, 0))
	if drag.x >= 0.0:
		_fail("Widerstand wirkt nicht entgegen Bewegung")
		return
	_ok("Heli-Mathe OK (Schweben=Kollektiv %.2f, Auftrieb, Landung, Widerstand)" % hc)


func _heli_enter() -> void:
	_airfield._process(0.5)   # Heli-Streaming erzwingen (Spieler ist nah)
	_heli = _airfield.get_heli()
	if _heli == null:
		_fail("Heli nicht gespawnt")
		return
	_heli.global_position = _airfield.get_helipad() + Vector3(0, 1.25, 0)
	_heli.linear_velocity = Vector3.ZERO
	_heli.angular_velocity = Vector3.ZERO
	_heli.sleeping = false
	_heli.on_interact(_player)


func _check_heli_enter() -> void:
	if _heli == null:
		return
	if not _heli.is_driven():
		_fail("Heli nicht bestiegen")
		return
	if _player.process_mode != Node.PROCESS_MODE_DISABLED or _player.visible:
		_fail("Spieler beim Fliegen nicht deaktiviert")
		return
	_ok("Heli-Einstieg OK (Spieler deaktiviert, Kamera übernimmt)")


func _heli_collective() -> void:
	_heli_start_alt = _heli.get_altitude()
	Input.action_press("sprint")   # Shift = Kollektiv hoch


func _check_heli_rise() -> void:
	if _heli.get_collective() <= HeliLib.hover_collective():
		_fail("Kollektiv nicht über Schweben (%.2f)" % _heli.get_collective())
		return
	if _heli.get_altitude() <= _heli_start_alt + 0.5:
		_fail("Heli steigt nicht (alt %.2f -> %.2f)" % [_heli_start_alt, _heli.get_altitude()])
		return
	_ok("Heli-Abflug OK (Kollektiv %.2f, Höhe %.1f -> %.1f m)" % [
		_heli.get_collective(), _heli_start_alt, _heli.get_altitude()])


func _heli_cyclic() -> void:
	Input.action_press("move_forward")   # W = zyklisch vor (Nase runter)


func _check_heli_cyclic() -> void:
	var pitch := HeliLib.pitch_of(_heli.global_transform.basis)
	if absf(pitch) < 0.03:
		_fail("Heli neigt sich nicht zyklisch (pitch=%.3f)" % pitch)
		return
	_ok("Heli-Zyklisch OK (Nickwinkel %.2f rad bei W)" % pitch)


func _heli_exit() -> void:
	Input.action_release("move_forward")
	Input.action_release("sprint")
	Input.action_press("interact")


func _check_heli_exit() -> void:
	Input.action_release("interact")
	if _heli.is_driven():
		_fail("Heli-Ausstieg fehlgeschlagen")
		return
	if _player.process_mode == Node.PROCESS_MODE_DISABLED or not _player.visible:
		_fail("Spieler nach Ausstieg nicht reaktiviert")
		return
	_ok("Heli-Ausstieg OK (Spieler zurück)")


# ------------------------------------------------------------
# Flugschule: Rundflug
# ------------------------------------------------------------

func _ring_start() -> void:
	_school.start_ring_course()
	if _school.get_state() != FlightSchool.State.RINGS:
		_fail("Rundflug nicht gestartet")
		return
	# Heli zurück aufs Pad und wieder einsteigen.
	_heli.global_position = _airfield.get_helipad() + Vector3(0, 1.25, 0)
	_heli.linear_velocity = Vector3.ZERO
	_heli.set_collective(0.0)
	_heli.on_interact(_player)
	_ok("Rundflug gestartet (5 Ringe, Heli bereit)")


func _ring_pass(i: int) -> void:
	var pos := _school._ring_positions[i]
	_heli.global_position = pos
	_heli.linear_velocity = Vector3.ZERO
	_school._physics_process(0.016)


func _check_ring_complete() -> void:
	if _school.get_ring_idx() < FlightSchoolLib.RING_COUNT:
		_fail("Nicht alle Ringe durchflogen (idx=%d)" % _school.get_ring_idx())
		return
	if _school.get_state() != FlightSchool.State.IDLE:
		_fail("Rundflug nicht abgeschlossen")
		return
	if not _school._completed.has("rings"):
		_fail("Rundflug nicht als bestanden markiert")
		return
	_ok("Rundflug OK (5/5 Ringe, +€%d, bestanden)" % FlightSchoolLib.RING_REWARD)


# ------------------------------------------------------------
# Flugschule: Präzisionssprung
# ------------------------------------------------------------

func _jump_start() -> void:
	# Heli verlassen, damit der Spieler zu Fuß springen kann.
	if _heli.is_driven():
		_heli._exit()
	Game.money = 1000
	_school.start_jump()


func _check_jump_setup() -> void:
	if _school.get_state() != FlightSchool.State.JUMP:
		_fail("Sprung nicht gestartet")
		return
	var ch := _player.get_parachute()
	if ch == null or not ch.has_chute:
		_fail("Sprung ohne Schirm")
		return
	if _player.global_position.y < _school.get_jump_target().y + 40.0:
		_fail("Spieler nicht in Absprunghöhe")
		return
	_ok("Sprung-Setup OK (Höhe %.0f m, Schirm dabei)" % _player.global_position.y)


func _jump_land() -> void:
	# Nahe am Zentrum landen (1 m Versatz -> Gold) und den echten
	# Touchdown-Handler der Flugschule aufrufen (Integrationspunkt).
	_player.global_position = _school.get_jump_target() + Vector3(1.0, 0.5, 0)
	_player.velocity = Vector3.ZERO
	_school._on_jump_touchdown(0.0, 5.0)


func _check_jump_score() -> void:
	if Game.money != 1600:
		_fail("Sprung-Gold-Belohnung falsch (money=%d)" % Game.money)
		return
	if not _school._completed.has("jump"):
		_fail("Sprung nicht als bestanden markiert")
		return
	# Medaillen-Logik (eine Wahrheit).
	if FlightSchoolLib.jump_score(1.0)["medal"] != "gold" \
			or FlightSchoolLib.jump_score(6.0)["medal"] != "silber" \
			or FlightSchoolLib.jump_score(15.0)["medal"] != "bronze" \
			or FlightSchoolLib.jump_score(30.0)["cash"] != 0:
		_fail("Sprung-Medaillen falsch")
		return
	_player.get_parachute().reset_on_respawn()
	_ok("Präzisionssprung OK (1 m -> Gold +€600, Medaillen korrekt)")


# ------------------------------------------------------------
# Neue Zufalls-Events
# ------------------------------------------------------------

func _event_bike_theft() -> void:
	Game.clear_wanted()
	Game.money = 1000
	_events.force_spawn(RandomEventLib.Kind.BIKE_THEFT, EVENT_P)
	_player.global_position = EVENT_P + Vector3(0, 1.0, 0)
	_events._process(1.0)
	if _events.get_state() != RandomEventSystem.State.TRIGGERED:
		_fail("Bike-Diebstahl nicht ausgelöst")


func _check_bike_theft() -> void:
	if Game.money != 1200:
		_fail("Bike-Diebstahl-Belohnung falsch (money=%d)" % Game.money)
		return
	if Game.wanted_level != 0:
		_fail("Bike zurückgeben gibt Wanted")
		return
	_ok("Bike-Diebstahl OK (+€200, kein Wanted)")


func _event_money_truck() -> void:
	Game.clear_wanted()
	Game.money = 1000
	_events.force_spawn(RandomEventLib.Kind.MONEY_TRUCK, EVENT_P)
	_player.global_position = EVENT_P + Vector3(0, 1.0, 0)
	_events._process(1.0)


func _check_money_truck() -> void:
	if Game.money != 2500:
		_fail("Geldtransporter-Belohnung falsch (money=%d)" % Game.money)
		return
	if Game.wanted_level < 2:
		_fail("Geldtransporter gibt zu wenig Wanted (%d)" % Game.wanted_level)
		return
	_ok("Geldtransporter OK (+€1500, Wanted %d)" % Game.wanted_level)
	Game.clear_wanted()


# ------------------------------------------------------------
# Persistenz
# ------------------------------------------------------------

func _check_persistence() -> void:
	var sd := _school.get_save_data()
	var comp: Dictionary = sd.get("completed", {})
	if not (comp.has("rings") and comp.has("jump")):
		_fail("Flugschul-Persistenz unvollständig")
		return
	_school._completed = {}
	_school.load_save_data(sd)
	if _school.get_completed_count() != 2:
		_fail("Flugschul-Laden fehlgeschlagen")
		return
	# Neue Events sind im Einweg-Katalog erfasst.
	var esd := _events.get_save_data()
	var resolved: Dictionary = esd.get("resolved", {})
	if not (resolved.has(RandomEventLib.Kind.BIKE_THEFT) and resolved.has(RandomEventLib.Kind.MONEY_TRUCK)):
		_fail("Neue Events nicht persistiert")
		return
	# Heli-Save-Roundtrip über Game (Schlüssel "heli" im Luft-Block).
	var air := Game.get_air_save_data()
	var hd: Dictionary = air.get("heli", {})
	if hd.is_empty():
		_fail("Heli fehlt im Spielstand")
		return
	Game.apply_air_save_data(air)
	if not _airfield.has_heli():
		_fail("Heli nach Laden weg")
		return
	# Helipad ist von Chunk-Bebauung freigehalten (statischer Gate-Check).
	var pad := _airfield.get_helipad()
	if not Airfield.blocks_runway(Vector2(pad.x, pad.z), 2.0):
		_fail("Helipad nicht von Bebauung freigehalten")
		return
	_ok("Persistenz OK (Flugschule 2/2, Events Einweg, Heli-Save, Pad freigehalten)")


func _tap_key(keycode: int) -> void:
	var down := InputEventKey.new()
	down.physical_keycode = keycode
	down.pressed = true
	Input.parse_input_event(down)
	await get_tree().process_frame
	await get_tree().process_frame
	var up := InputEventKey.new()
	up.physical_keycode = keycode
	up.pressed = false
	Input.parse_input_event(up)
	await get_tree().process_frame


func _finish() -> void:
	for a in ["sprint", "crouch", "move_forward", "move_back", "move_left", "move_right", "interact", "kick"]:
		Input.action_release(a)
	if FileAccess.file_exists(Game.SAVE_PATH):
		DirAccess.remove_absolute(Game.SAVE_PATH)
	if _failures.is_empty():
		print("[P17] PASS — alle Checks bestanden (0 Fehler)")
		get_tree().quit(0)
	else:
		print("[P17] FAIL — %d Fehler" % _failures.size())
		get_tree().quit(1)
