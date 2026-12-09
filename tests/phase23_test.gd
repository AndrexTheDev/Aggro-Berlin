extends Node
## ============================================================
## Phase-23-Headless-Test: Schiene & Ordnung — BVG-Tram M10,
## Polizei-Straßensperren/Nagelstreifen, Abschleppdienst.
## TramLib (Schleife/Stationen), SandboxTram (KI-Fahrt/Halt,
## Spieler-Fahren, unzerstörbar), PoliceLib (Decay/Chance/Autos),
## TrafficManager-Sperre (3★/5★, Spike, Reifenplatzer, Panzer immun),
## TowLib/TowService (Haken/Abgabe/Fail/Persistenz), Welt-Integration.
## Start: godot --headless --path . res://tests/phase23_test.tscn
## ============================================================

var _frames: int = 0
var _world: Node = null
var _player: PlayerController = null
var _tram_line: TramLine = null
var _tram: SandboxTram = null
var _tow: TowService = null
var _mgr: TrafficManager = null
var _spike_car: SandboxVehicle = null
var _failures: Array[String] = []


func _ready() -> void:
	print("[P23] Lade Open World …")
	_world = load("res://scenes/world/world.tscn").instantiate()
	add_child(_world)


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P23] FAIL: ", msg)


func _ok(msg: String) -> void:
	print("[P23] ", msg)


func _process(_delta: float) -> void:
	_frames += 1
	match _frames:
		20: _setup()
		30: _check_tram_math()
		40: _tram_spawn()
		50: _check_tram_spawn()
		60: _tram_ai()
		70: _check_tram_ai()
		80: _tram_drive()
		130: _check_tram_drive()
		135: _check_tram_indestructible()
		140: _check_tram_teardown()
		145: _check_police_math()
		155: _roadblock3()
		165: _check_roadblock3()
		175: _roadblock_clear_mid()
		185: _roadblock5()
		195: _check_roadblock5()
		205: _spike_burst()
		215: _check_spike()
		225: _roadblock_clear()
		235: _check_clear()
		245: _check_tow_math()
		255: _tow_start()
		265: _check_tow_start()
		275: _tow_hook()
		290: _check_tow_hook()
		295: _tow_deliver()
		310: _check_tow_deliver()
		315: _tow_fail()
		325: _check_tow_fail()
		335: _check_persistence()
		345: _check_wanted_decay()
		355: _check_world_integration()
		365: _finish()


func _setup() -> void:
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	_tram_line = get_tree().get_first_node_in_group("tram_line") as TramLine
	_tow = get_tree().get_first_node_in_group("tow_service") as TowService
	_mgr = get_tree().get_first_node_in_group("traffic_manager") as TrafficManager
	if _player == null or _tram_line == null or _tow == null or _mgr == null:
		_fail("Spieler/Phase-23-Systeme fehlen")
		return
	Game.money = 100000
	Game.clear_wanted()
	_player.global_position = Vector3(2, 1.0, 2)
	_ok("Spieler + TramLine/TowService/TrafficManager bereit")


# ------------------------------------------------------------
# Tram
# ------------------------------------------------------------

func _check_tram_math() -> void:
	var p0 := TramLib.pos_at(0.0)
	if p0.distance_to(TramLib.CORNERS[0]) > 0.01:
		_fail("pos_at(0) != erste Ecke")
		return
	if TramLib.pos_at(TramLib.TOTAL_LEN).distance_to(p0) > 0.01:
		_fail("Schleife schließt nicht (Wrap)")
		return
	if TramLib.pos_at(512.0).distance_to(Vector3(0, 0, -256)) > 0.01:
		_fail("pos_at(512) != Hauptbahnhof")
		return
	var d := TramLib.dir_at(100.0)
	if d.distance_to(Vector3.RIGHT) > 0.01:
		_fail("dir_at auf Segment A→B nicht +X")
		return
	if absf(TramLib.next_station_s(100.0) - 512.0) > 0.01:
		_fail("next_station_s falsch")
		return
	if TramLib.station_near(512.0, 2.0) != 1:
		_fail("station_near findet Hauptbahnhof nicht")
		return
	if TramLib.braking_distance(14.0) <= 0.0 or not TramLib.should_stop_for_station(5.0, 14.0):
		_fail("Bremsweg/Stop-Logik falsch")
		return
	if TramLib.distance_to_route(Vector3(0, 0, -256)) > 0.01:
		_fail("distance_to_route auf Strecke != 0")
		return
	_ok("Tram-Mathe OK (3072-m-Schleife, 8 Stationen, Wrap, Bremsweg %.1f m)" % TramLib.braking_distance(14.0))


func _tram_spawn() -> void:
	_tram = _tram_line.force_spawn_tram(100.0)
	# s direkt nach dem Spawn prüfen — die KI rollt sonst schon weiter.
	if _tram != null and absf(_tram.get_s() - 100.0) > 0.01:
		_fail("Tram-s nicht gesetzt")


func _check_tram_spawn() -> void:
	if _tram == null or not is_instance_valid(_tram):
		_fail("Tram nicht gespawnt")
		return
	if not _tram.is_in_group("tram"):
		_fail("Tram-Gruppe fehlt")
		return
	if _tram.global_position.distance_to(TramLib.pos_at(_tram.get_s()) + Vector3(0, TramLib.TRAM_Y, 0)) > 0.1:
		_fail("Tram steht nicht auf der Schiene")
		return
	_ok("Tram-Spawn OK (M10 auf Schiene bei s=100, Gruppe tram)")


func _tram_ai() -> void:
	# Knapp vor Station Hauptbahnhof (s=512) → KI muss halten.
	_tram.set_s(511.5)
	_tram.speed = 0.3
	_tram._physics_process(0.1)


func _check_tram_ai() -> void:
	if not _tram.is_dwell():
		_fail("Tram hält nicht an der Station (KI)")
		return
	if _tram.get_last_station() != "S+U Hauptbahnhof":
		_fail("Falsche Station: %s" % _tram.get_last_station())
		return
	if absf(_tram.get_s() - 512.0) > 0.5:
		_fail("Tram nicht an Station eingerastet (s=%.1f)" % _tram.get_s())
		return
	_ok("Tram-KI OK (bremst vor Station, 4 s Halt, 'S+U Hauptbahnhof')")


func _tram_drive() -> void:
	_tram.set_s(200.0)
	_tram.on_interact(_player)
	if _tram.is_entry_transitioning():
		if not _player.is_interaction_locked() or not _player.visible:
			_fail("Tram-Einstieg muss Eingabe sperren und Animation sichtbar halten")
			return
		_tram._exit()
		if _tram.is_driven() or _player.is_interaction_locked() or not _player.visible:
			_fail("Tram-Einstiegsabbruch hat Spielerzustand nicht zurückgesetzt")
			return
		_tram.on_interact(_player)
	Input.action_press("move_forward")


func _check_tram_drive() -> void:
	Input.action_release("move_forward")
	if not _tram.is_driven():
		_fail("Tram nicht bestiegen")
		return
	if _tram.is_entry_transitioning() or _player.process_mode != Node.PROCESS_MODE_DISABLED or _player.visible:
		_fail("Tram-Einstieg wurde nicht sauber abgeschlossen")
		return
	if _tram.get_speed() <= 0.0 or absf(_tram.get_s() - 200.0) < 0.05:
		_fail("Spieler-Tram fährt nicht (v=%.2f, s=%.1f)" % [_tram.get_speed(), _tram.get_s()])
		return
	_tram._exit()
	var body_mesh := _player.get_body_mesh()
	var exit_anim_ok := (
		body_mesh == null
		or not body_mesh.is_vehicle_transition_active()
		or body_mesh.get_rig().get_pose_clip() == "exit_car"
	)
	if (
		_tram.is_driven()
		or _tram.mode != SandboxTram.Mode.AI
		or _player.process_mode != Node.PROCESS_MODE_INHERIT
		or _tram.is_exit_transitioning() != _player.is_interaction_locked()
		or not _player.visible
		or not exit_anim_ok
	):
		_fail("Ausstieg gibt Tram/Spielerzustand nicht sauber an KI zurück")
		return
	if _tram.is_exit_transitioning():
		_tram._advance_exit_transition(0.6)
	if _player.is_interaction_locked():
		_fail("Tram-Ausstiegs-Lock wurde nicht freigegeben")
		return
	_ok("Tram-Fahren OK (Übergang, zeitbegrenzter Lock, danach KI übernimmt)")


func _check_tram_teardown() -> void:
	_tram.on_interact(_player)
	if not _tram.is_driven():
		_fail("Tram-Teardown-Test konnte Spieler nicht übernehmen")
		return
	if _tram.is_entry_transitioning():
		_tram._finish_entry_transition()
	if _player.process_mode != Node.PROCESS_MODE_DISABLED or _player.visible:
		_fail("Tram-Teardown-Testfahrer wurde vor Entfernung nicht korrekt gebunden")
		return
	_player._player_dead = true
	_tram._physics_process(1.0 / 60.0)
	_player._player_dead = false
	if not _player.visible or _player.process_mode != Node.PROCESS_MODE_INHERIT or _tram.is_driven():
		_fail("Tram löste Fahrer bei Tod nicht sauber aus")
		return
	_tram.on_interact(_player)
	if _tram.is_entry_transitioning():
		_tram._finish_entry_transition()
	if not _tram.is_driven():
		_fail("Tram konnte nach Todestest nicht erneut betreten werden")
		return
	_tram.queue_free()
	await get_tree().process_frame
	if (
		_player.process_mode != Node.PROCESS_MODE_INHERIT
		or not _player.visible
		or _player.is_interaction_locked()
		or _player.get_camera() == null
		or not _player.get_camera().current
	):
		_fail("Entfernte Tram ließ Spieler/Steuerung in inkonsistentem Zustand zurück")
		return
	_ok("Tram-Teardown gibt Fahrer frei und übergibt Fahrmodus zurück an KI")


func _check_tram_indestructible() -> void:
	_tram.apply_damage(9999.0, _tram.global_position, Vector3.UP, "explosion", true)
	if not is_instance_valid(_tram) or not _tram.is_in_group("tram"):
		_fail("Tram zerstört (GTA: unzerstörbar)")
		return
	_ok("Tram unzerstörbar OK (9999 Explosionsschaden wirkungslos, wie GTA-Metro)")


# ------------------------------------------------------------
# Polizei: Mathe + Straßensperren + Nagelstreifen
# ------------------------------------------------------------

func _check_police_math() -> void:
	if absf(PoliceLib.decay_rate(1) - 20.0 / 30.0) > 0.001 \
			or absf(PoliceLib.decay_rate(5) - 20.0 / 90.0) > 0.001:
		_fail("Decay-Tabelle falsch (30/90 s)")
		return
	if PoliceLib.decay_rate(5) >= PoliceLib.decay_rate(1):
		_fail("Hoher Stern muss langsamer abbauen")
		return
	if absf(PoliceLib.roadblock_chance(3) - 0.12) > 0.001 \
			or absf(PoliceLib.roadblock_chance(5) - 0.30) > 0.001:
		_fail("Sperren-Chance falsch (12/30 %)")
		return
	if PoliceLib.roadblock_cars(3) != 2 or PoliceLib.roadblock_cars(5) != 4:
		_fail("Sperren-Autos falsch (2/4)")
		return
	if not PoliceLib.has_spike_strip(3) or PoliceLib.has_spike_strip(2):
		_fail("Nagelstreifen-Schwelle falsch (ab 3★)")
		return
	if not PoliceLib.spike_immune(true) or PoliceLib.spike_immune(false):
		_fail("Kettenfahrzeug-Immunität falsch")
		return
	_ok("Polizei-Mathe OK (Decay 30–90 s/Stern, Chance 12/18/30 %, 2/4 Autos, Spike ab 3★)")


func _roadblock3() -> void:
	Game.wanted_heat = 60.0
	Game.wanted_level = 3
	_mgr.force_manage()


func _check_roadblock3() -> void:
	if not _mgr.has_roadblock():
		_fail("Keine Sperre bei 3★ (GTA5: ab 3)")
		return
	if _mgr.get_roadblock_car_count() != 2:
		_fail("3★-Sperre hat %d statt 2 Autos" % _mgr.get_roadblock_car_count())
		return
	if not _mgr.has_spike_strip():
		_fail("3★-Sperre ohne Nagelstreifen")
		return
	var barriers := 0
	for c in _mgr._roadblock.get_children():
		if c is StaticBody3D:
			barriers += 1
	if barriers < 3:
		_fail("Barrieren fehlen (%d) — P6-Vertrag" % barriers)
		return
	_ok("Sperre 3★ OK (2 Polizeiautos + 3 Barrieren + Nagelstreifen)")


func _roadblock_clear_mid() -> void:
	Game.wanted_heat = 0.0
	Game.wanted_level = 0
	_mgr.force_manage()


func _roadblock5() -> void:
	Game.wanted_heat = 100.0
	Game.wanted_level = 5
	_mgr.force_manage()


func _check_roadblock5() -> void:
	if not _mgr.has_roadblock() or _mgr.get_roadblock_car_count() != 4:
		_fail("5★-Sperre hat %d statt 4 Autos" % _mgr.get_roadblock_car_count())
		return
	_ok("Sperre 5★ OK (4 Polizeiautos, GTA-Eskalation)")


func _spike_burst() -> void:
	_spike_car = SandboxVehicle.new()
	_world.add_child(_spike_car)
	_spike_car.global_position = Vector3(300, 0.8, 300)
	_mgr._on_spike_hit(_spike_car)


func _check_spike() -> void:
	if _spike_car == null or not _spike_car.has_burst_tires():
		_fail("Nagelstreifen platzt Reifen nicht")
		return
	if PoliceLib.BURST_SPEED_FACTOR >= 1.0:
		_fail("Reifenplatzer bremst nicht")
		return
	# Panzer (SandboxTank) ist kein SandboxVehicle → immun (kein burst_tires).
	var tank := SandboxTank.new()
	_world.add_child(tank)
	tank.global_position = Vector3(320, 0.8, 320)
	_mgr._on_spike_hit(tank)
	if tank.has_method("has_burst_tires"):
		_fail("Panzer wäre anfällig für Nagelstreifen")
		tank.queue_free()
		return
	tank.queue_free()
	_ok("Nagelstreifen OK (Reifen platzen → Tempo ×%.2f + Lenk-Zug; Panzer immun)" % PoliceLib.BURST_SPEED_FACTOR)


func _roadblock_clear() -> void:
	Game.wanted_heat = 0.0
	Game.wanted_level = 0
	_mgr.force_manage()
	if _spike_car != null and is_instance_valid(_spike_car):
		_spike_car.queue_free()
		_spike_car = null


func _check_clear() -> void:
	if _mgr.has_roadblock() or _mgr.get_roadblock_car_count() != 0:
		_fail("Sperre wird bei 0★ nicht abgebaut")
		return
	_ok("Eskalation-Abbau OK (Sperre + Autos weg bei 0★)")


# ------------------------------------------------------------
# Abschleppdienst
# ------------------------------------------------------------

func _check_tow_math() -> void:
	if TowLib.reward_for_level(1) != 200 or TowLib.reward_for_level(3) != 800:
		_fail("Belohnung falsch (50×(L+1)²)")
		return
	if TowLib.time_for_level(1) <= TowLib.time_for_level(0):
		_fail("Zeitlimit steigt nicht mit Stufe")
		return
	if not TowLib.can_hook(5.0, 1.0) or TowLib.can_hook(20.0, 1.0) or TowLib.can_hook(5.0, 10.0):
		_fail("Haken-Bedingung falsch (nah + langsam)")
		return
	if not TowLib.can_drop(3.0, 0.5) or TowLib.can_drop(30.0, 0.5) or TowLib.can_drop(3.0, 8.0):
		_fail("Abgabe-Bedingung falsch (Zone + Stillstand)")
		return
	_ok("Tow-Mathe OK (50×(L+1)², Haken nah+langsam, Abgabe Zone+Stillstand)")


func _tow_start() -> void:
	_player.global_position = Vector3(2, 1.0, 2)
	_tow.start()


func _check_tow_start() -> void:
	if not _tow.is_active():
		_fail("Abschleppdienst startet nicht")
		return
	var truck := _tow.get_truck()
	if truck == null or not truck.is_driven():
		_fail("Abschleppwagen nicht gespawnt/bestiegen")
		return
	if _tow.get_target() == null or not is_instance_valid(_tow.get_target()):
		_fail("Pannenwagen fehlt")
		return
	if _tow.get_drop_pos().distance_to(Vector3(-160, 0, 576)) > 0.1:
		_fail("Abgabezone nicht neben Werkstatt Kreuzberg")
		return
	_ok("Abschlepp-Start OK (Oranger Wagen bestiegen, Pannenwagen + Abgabezone)")


func _tow_hook() -> void:
	var truck := _tow.get_truck()
	var target := _tow.get_target()
	truck.global_position = target.global_position + Vector3(0, 0, 2.0)
	truck.linear_velocity = Vector3.ZERO


func _check_tow_hook() -> void:
	if not _tow.is_hooked():
		_fail("Haken greift nicht bei Nähe")
		return
	if _tow.get_state() != TowService.State.TOWING:
		_fail("Status nicht TOWING")
		return
	var truck := _tow.get_truck()
	var target := _tow.get_target()
	var behind := truck.global_position - truck.global_transform.basis.z * TowLib.FOLLOW_DIST
	if target.global_position.distance_to(behind) > 2.0:
		_fail("Abgeschlepptes Auto folgt nicht hinter dem Wagen")
		return
	_ok("Haken OK (Auto eingefroren + folgt kinematisch hinter dem Abschlepper)")


func _tow_deliver() -> void:
	var truck := _tow.get_truck()
	truck.global_position = _tow.get_drop_pos() + Vector3(0, 0.8, 0)
	truck.linear_velocity = Vector3.ZERO


func _check_tow_deliver() -> void:
	if _tow.get_towed() < 1:
		_fail("Abgabe zählt nicht (towed=%d)" % _tow.get_towed())
		return
	if _tow.get_level() != 2:
		_fail("Stufe steigt nicht nach Abgabe (%d)" % _tow.get_level())
		return
	_ok("Abgabe OK (Stillstand in Zone → € %d, Stufe 2, nächster Pannenwagen)" % TowLib.reward_for_level(1))


func _tow_fail() -> void:
	var truck := _tow.get_truck()
	if truck != null and is_instance_valid(truck):
		truck._exit()


func _check_tow_fail() -> void:
	if _tow.is_active():
		_fail("Aussteigen bricht den Job nicht ab")
		return
	_ok("Abbruch OK (Aussteigen beendet Abschleppdienst, Statistik bleibt)")


# ------------------------------------------------------------
# Persistenz + Wanted-Decay + Welt
# ------------------------------------------------------------

func _check_persistence() -> void:
	var sd := Game.get_phase23_save_data()
	var tow_data: Dictionary = sd.get("tow", {})
	if int(tow_data.get("towed", 0)) < 1:
		_fail("Abschlepp-Statistik nicht im Save")
		return
	_tow.load_save_data({})
	if _tow.get_towed() != 0:
		_fail("Leerer Save setzt Statistik nicht zurück")
		return
	Game.apply_phase23_save_data(sd)
	if _tow.get_towed() < 1:
		_fail("Phase-23-Roundtrip fehlgeschlagen")
		return
	_ok("Persistenz OK (Abschlepp-Statistik im Spielstand, Roundtrip)")


func _check_wanted_decay() -> void:
	Game.wanted_heat = 100.0
	Game.wanted_level = 5
	Game._process(1.0)
	var drop5 := 100.0 - Game.wanted_heat
	Game.wanted_heat = 20.0
	Game.wanted_level = 1
	Game._process(1.0)
	var drop1 := 20.0 - Game.wanted_heat
	Game.clear_wanted()
	if drop5 >= drop1 or drop5 <= 0.0:
		_fail("Wanted-Abbau nicht stufenabhängig (5★ %.3f vs 1★ %.3f)" % [drop5, drop1])
		return
	_ok("Wanted-Decay OK (5★ baut %.3f/s ab, 1★ %.3f/s — GTA5: höhere Sterne langsamer)" % [drop5, drop1])


func _check_world_integration() -> void:
	if get_tree().get_first_node_in_group("tram_line") == null \
			or get_tree().get_first_node_in_group("tow_service") == null:
		_fail("Phase-23-Systeme nicht in der Welt")
		return
	if StorySystem.contact_by_id("tow").is_empty():
		_fail("Abschleppdienst-Kontakt fehlt im KiezFon")
		return
	if TramLib.STATIONS.size() != 8:
		_fail("M10 hat keine 8 Stationen")
		return
	_ok("Welt-Integration OK (TramLine/TowService live, KiezFon-Kontakt, 8 M10-Stationen)")


func _finish() -> void:
	if _failures.is_empty():
		print("[P23] PASS — alle Checks grün (Tram M10, Straßensperren/Nagelstreifen, Abschleppdienst)")
		get_tree().quit(0)
	else:
		print("[P23] FAIL — %d Fehler" % _failures.size())
		get_tree().quit(1)
