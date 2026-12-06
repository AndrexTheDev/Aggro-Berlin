extends Node
## ============================================================
## Phase-18-Headless-Test: Rennen, Garagen & Rettungsdienst.
## Rennen (Medaillen/Start-Sprung/Countdown/geordnete Tore/Bestzeit),
## Garage (einlagern/herausholen/Upgrades/Persistenz), Rettungsdienst
## (Patient abholen → Krankenhaus, Stufen-Belohnung, Timeout-Fehlschlag).
## Start: godot --headless --path . res://tests/phase18_test.tscn
## ============================================================

var _frames: int = 0
var _world: Node = null
var _player: PlayerController = null
var _race: RaceSystem = null
var _garage: GarageSystem = null
var _medic: MedicService = null
var _race_car: SandboxVehicle = null
var _failures: Array[String] = []


func _ready() -> void:
	print("[P18] Lade Open World …")
	_world = load("res://scenes/world/world.tscn").instantiate()
	add_child(_world)


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P18] FAIL: ", msg)


func _ok(msg: String) -> void:
	print("[P18] ", msg)


func _process(_delta: float) -> void:
	_frames += 1
	match _frames:
		20: _setup()
		30: _check_race_math()
		40: _race_board()
		48: _check_race_trigger()
		52: _race_go()
		56: _race_pass_all()
		62: _check_race_finish()
		70: _race_cleanup()
		80: _garage_store()
		86: _check_garage_store()
		92: _garage_retrieve()
		98: _check_garage_retrieve()
		104: _garage_persistence()
		112: _medic_start()
		118: _check_medic_start()
		124: _medic_pickup()
		130: _check_medic_pickup()
		136: _medic_deliver()
		142: _check_medic_deliver()
		148: _medic_fail()
		154: _check_medic_fail()
		160: _check_persistence()
		170: _finish()


func _setup() -> void:
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	if _player == null:
		_fail("Kein Spieler")
		return
	Game.money = 500000
	Game.clear_wanted()
	_race = get_tree().get_first_node_in_group("race_system") as RaceSystem
	_garage = get_tree().get_first_node_in_group("garage_system") as GarageSystem
	_medic = get_tree().get_first_node_in_group("medic_service") as MedicService
	if _race == null or _garage == null or _medic == null:
		_fail("P18-Subsysteme fehlen in der Welt")
		return
	# Spieler an den Kiez (Rennstart) bringen.
	_player.global_position = Vector3(2, 1.0, 2)
	_player.velocity = Vector3.ZERO
	_ok("Spieler + Rennen/Garage/Rettung-Subsysteme bereit")


# ------------------------------------------------------------
# Rennen
# ------------------------------------------------------------

func _check_race_math() -> void:
	# Phase 19: Medaillen gelten jetzt für 2 Runden (95/120/150 s).
	if RaceLib.medal_for_time(80.0)["medal"] != "gold" \
			or RaceLib.medal_for_time(100.0)["medal"] != "silber" \
			or RaceLib.medal_for_time(130.0)["medal"] != "bronze" \
			or RaceLib.medal_for_time(200.0)["cash"] != 0:
		_fail("Renn-Medaillen falsch")
		return
	if RaceLib.jump_start_penalty(1.0) != 0.0 or RaceLib.jump_start_penalty(4.0) != 5.0:
		_fail("Start-Sprung-Strafe falsch")
		return
	if RaceLib.checkpoint_count() != 8 or RaceLib.course_length() < 900.0:
		_fail("Kurs-Geometrie falsch (n=%d, L=%.0f)" % [RaceLib.checkpoint_count(), RaceLib.course_length()])
		return
	_ok("Renn-Mathe OK (Medaillen, Start-Sprung +5s, 8 Tore, %.0f m Kurs)" % RaceLib.course_length())


func _race_board() -> void:
	_race_car = SandboxVehicle.new()
	_race_car.vehicle_id = "race_test"
	_world.add_child(_race_car)
	_race_car.global_position = RaceLib.START_POS + Vector3(0, 0.8, 0)
	_race_car.on_interact(_player)


func _check_race_trigger() -> void:
	if not _race_car.is_driven():
		_fail("Rennwagen nicht bestiegen")
		return
	# Einfahrt ins Startfeld muss den Countdown auslösen (auto _physics_process).
	if _race.get_state() != RaceSystem.State.COUNTDOWN:
		_fail("Einfahrt startet Countdown nicht (state=%d)" % _race.get_state())
		return
	if _race.get_gate_count() != 8:
		_fail("Tore nicht gespawnt (%d)" % _race.get_gate_count())
		return
	_ok("Renn-Start OK (Einfahrt → Countdown, 8 Tore)")


func _race_go() -> void:
	_race.force_go()
	if _race.get_state() != RaceSystem.State.RUNNING:
		_fail("GO startet Rennen nicht")


func _race_pass_all() -> void:
	# Phase 19: alle Tore über LAPS Runden durchfahren (Teleport + echter Tick).
	for lap in RaceLib.LAPS:
		for i in RaceLib.COURSE.size():
			_race_car.global_position = RaceLib.COURSE[i] + Vector3(0, 0.8, 0)
			_race_car.linear_velocity = Vector3.ZERO
			_race._physics_process(0.016)


func _check_race_finish() -> void:
	if _race.get_state() != RaceSystem.State.IDLE:
		_fail("Rennen nicht abgeschlossen (state=%d, cp=%d)" % [_race.get_state(), _race.get_cp_idx()])
		return
	if _race.get_best_time() <= 0.0:
		_fail("Keine Bestzeit gespeichert")
		return
	if _race.get_gate_count() != 0:
		_fail("Tore nach Rennen nicht freigegeben")
		return
	_ok("Renn-Ziel OK (%d Runden, Bestzeit %.2f s, Tore freigegeben)" % [RaceLib.LAPS, _race.get_best_time()])


func _race_cleanup() -> void:
	# Spieler aussteigen lassen und Rennwagen entfernen (für Garage-Test).
	if _race_car.is_driven():
		_race_car._exit()
	_race_car.queue_free()
	_race_car = null
	_player.global_position = Vector3(2, 1.0, 2)
	_player.velocity = Vector3.ZERO


# ------------------------------------------------------------
# Garage
# ------------------------------------------------------------

func _garage_store() -> void:
	Game.money = 1000
	var car := SandboxVehicle.new()
	car.vehicle_id = "garage_test"
	_world.add_child(car)
	car.global_position = _player.global_position + Vector3(2, 0.8, 0)
	car.set_engine_level(2)
	car.set_paint(Color(0.9, 0.1, 0.1))
	_garage.store_current()


func _check_garage_store() -> void:
	if _garage.get_count() != 1:
		_fail("Garage nicht belegt (count=%d)" % _garage.get_count())
		return
	var snap: Dictionary = _garage.get_roster()[0]
	if str(snap.get("id", "")) != "garage_test" or str(snap.get("type", "")) != "car":
		_fail("Snapshot falsch")
		return
	_ok("Garage-Einlagern OK (1/6, Snapshot Typ+ID+Upgrades)")


func _garage_retrieve() -> void:
	var v := _garage.retrieve(0)
	if v == null:
		_fail("Herausholen liefert null")
		return
	# Upgrades/Lack müssen erhalten sein.
	var car := v as SandboxVehicle
	if car == null or car.vehicle_id != "garage_test" or car.engine_level != 2:
		_fail("Herausholen verliert Upgrades/ID")
		return
	if car.paint_color != Color(0.9, 0.1, 0.1):
		_fail("Herausholen verliert Lack")
		return
	car.queue_free()


func _check_garage_retrieve() -> void:
	if _garage.get_count() != 0:
		_fail("Slot nach Herausholen nicht frei")
		return
	_ok("Garage-Herausholen OK (Motor 2 + roter Lack erhalten, Slot frei)")


func _garage_persistence() -> void:
	# Nochmal einlagern und Save/Load-Roundtrip.
	var car := SandboxVehicle.new()
	car.vehicle_id = "garage_persist"
	_world.add_child(car)
	car.global_position = _player.global_position + Vector3(2, 0.8, 0)
	_garage.store_current()
	var sd := _garage.get_save_data()
	_garage.load_save_data({"roster": []})
	if _garage.get_count() != 0:
		_fail("Garage-Laden leert nicht")
		return
	_garage.load_save_data(sd)
	if _garage.get_count() != 1:
		_fail("Garage-Roundtrip fehlgeschlagen")
		return
	# Aufräumen.
	_garage.retrieve(0).queue_free()
	_ok("Garage-Persistenz OK (Roster-Roundtrip)")


# ------------------------------------------------------------
# Rettungsdienst
# ------------------------------------------------------------

func _medic_start() -> void:
	Game.money = 1000
	_medic.start()


func _check_medic_start() -> void:
	if _medic.get_state() != MedicService.State.TO_PATIENT:
		_fail("Rettungsdienst nicht gestartet")
		return
	var amb := _medic.get_ambulance()
	if amb == null or not amb.is_driven():
		_fail("Krankenwagen nicht bestiegen")
		return
	if _medic.get_patient_pos() == Vector3.ZERO:
		_fail("Kein Patient gespawnt")
		return
	_ok("Rettungsdienst-Start OK (RTW bestiegen, Patient markiert)")


func _medic_pickup() -> void:
	var amb := _medic.get_ambulance()
	amb.global_position = _medic.get_patient_pos()
	amb.linear_velocity = Vector3.ZERO
	_medic._physics_process(0.016)


func _check_medic_pickup() -> void:
	if _medic.get_state() != MedicService.State.TO_HOSPITAL:
		_fail("Patient nicht aufgenommen (state=%d)" % _medic.get_state())
		return
	_ok("Patient abgeholt OK (→ Krankenhaus, Zeitbonus)")


func _medic_deliver() -> void:
	var amb := _medic.get_ambulance()
	amb.global_position = _medic.get_hospital_pos()
	amb.linear_velocity = Vector3.ZERO
	_medic._physics_process(0.016)


func _check_medic_deliver() -> void:
	if Game.money != 1050:
		_fail("Stufe-1-Belohnung falsch (money=%d, erwartet 1050)" % Game.money)
		return
	if _medic.get_rescued() != 1 or _medic.get_level() != 2:
		_fail("Stufe/Statistik falsch (rescued=%d, level=%d)" % [_medic.get_rescued(), _medic.get_level()])
		return
	if _medic.get_state() != MedicService.State.TO_PATIENT:
		_fail("Nächste Stufe nicht gestartet")
		return
	# Belohnungs-Formel (50 × Level²).
	if MedicLib.reward_for_level(1) != 50 or MedicLib.reward_for_level(2) != 200 or MedicLib.reward_for_level(3) != 450:
		_fail("Stufen-Belohnungs-Formel falsch")
		return
	_ok("Rettungsdienst-Lieferung OK (+€50 Stufe 1, Stufe 2, 50×L² korrekt)")


func _medic_fail() -> void:
	# Timeout erzwingen: Timer auf 0, dann Tick → Fehlschlag.
	_medic._timer = 0.01
	_medic._physics_process(0.1)


func _check_medic_fail() -> void:
	if _medic.get_state() != MedicService.State.IDLE:
		_fail("Timeout löst keinen Fehlschlag aus")
		return
	if _medic.get_level() != 1:
		_fail("Fehlschlag setzt Stufe nicht zurück")
		return
	_ok("Rettungsdienst-Fehlschlag OK (Timeout → IDLE, Stufe zurück auf 1)")


# ------------------------------------------------------------
# Persistenz + Kontakte
# ------------------------------------------------------------

func _check_persistence() -> void:
	var p18 := Game.get_phase18_save_data()
	if not (p18.has("race") and p18.has("garage") and p18.has("medic")):
		_fail("P18-Save-Block unvollständig")
		return
	var race_d: Dictionary = p18["race"]
	if float(race_d.get("best_time", 0.0)) <= 0.0:
		_fail("Bestzeit nicht im Spielstand")
		return
	var medic_d: Dictionary = p18["medic"]
	if int(medic_d.get("rescued", 0)) != 1:
		_fail("Rettungs-Statistik nicht im Spielstand")
		return
	Game.apply_phase18_save_data(p18)
	if _race.get_best_time() <= 0.0 or _medic.get_rescued() != 1:
		_fail("P18-Laden fehlgeschlagen")
		return
	# KiezFon-Kontakte vorhanden.
	var has_garage := false
	var has_medic := false
	for c in StorySystem.CONTACTS:
		if str(c["id"]) == "garage":
			has_garage = true
		if str(c["id"]) == "medic":
			has_medic = true
	if not (has_garage and has_medic):
		_fail("KiezFon-Kontakte fehlen")
		return
	_ok("Persistenz OK (Bestzeit/Garage/Rettung im Stand, KiezFon-Kontakte da)")


func _finish() -> void:
	for a in ["sprint", "crouch", "move_forward", "move_back", "move_left", "move_right", "interact", "kick"]:
		Input.action_release(a)
	if FileAccess.file_exists(Game.SAVE_PATH):
		DirAccess.remove_absolute(Game.SAVE_PATH)
	if _failures.is_empty():
		print("[P18] PASS — alle Checks bestanden (0 Fehler)")
		get_tree().quit(0)
	else:
		print("[P18] FAIL — %d Fehler" % _failures.size())
		get_tree().quit(1)
