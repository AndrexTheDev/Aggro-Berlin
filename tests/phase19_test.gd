extends Node
## ============================================================
## Phase-19-Headless-Test: Feuerwehr, KI-Rennen & Hangar-Garage.
## Feuerwehr (Stufen-Mathe, Wasserkanone, Zeitbonus, Timeout-Fail),
## KI-Rennen (2 Runden, 2 Gegner, Platzierung/Sieg-Bonus), Hangar
## (Heli/Flugzeug einlagern/herausholen), Werkstatt-Rabatt (−25 %).
## Start: godot --headless --path . res://tests/phase19_test.tscn
## ============================================================

var _frames: int = 0
var _world: Node = null
var _player: PlayerController = null
var _fire: FireService = null
var _race: RaceSystem = null
var _garage: GarageSystem = null
var _props: PropertySystem = null
var _race_car: SandboxVehicle = null
var _failures: Array[String] = []


func _ready() -> void:
	print("[P19] Lade Open World …")
	_world = load("res://scenes/world/world.tscn").instantiate()
	add_child(_world)


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P19] FAIL: ", msg)


func _ok(msg: String) -> void:
	print("[P19] ", msg)


func _process(_delta: float) -> void:
	_frames += 1
	match _frames:
		20: _setup()
		30: _check_fire_math()
		38: _check_fire_unit()
		46: _fire_start()
		54: _check_fire_start()
		62: _fire_spray_one()
		74: _check_fire_spray()
		82: _fire_clear_level()
		94: _check_fire_level()
		102: _fire_timeout()
		110: _check_fire_fail()
		118: _check_race_math()
		126: _race_board()
		134: _check_race_ai()
		140: _race_go_and_pass()
		148: _check_race_finish()
		156: _race_cleanup()
		166: _heli_store()
		174: _check_heli_store()
		182: _heli_retrieve()
		190: _plane_roundtrip()
		200: _check_plane()
		208: _garage_persistence()
		218: _tuning_discount()
		228: _check_discount()
		238: _check_persistence()
		248: _finish()


func _setup() -> void:
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	if _player == null:
		_fail("Kein Spieler")
		return
	Game.money = 500000
	Game.clear_wanted()
	_fire = get_tree().get_first_node_in_group("fire_service") as FireService
	_race = get_tree().get_first_node_in_group("race_system") as RaceSystem
	_garage = get_tree().get_first_node_in_group("garage_system") as GarageSystem
	_props = get_tree().get_first_node_in_group("property_system") as PropertySystem
	if _fire == null or _race == null or _garage == null or _props == null:
		_fail("P19-Subsysteme fehlen in der Welt")
		return
	# Test-Isolation: einen ggf. geladenen Spielstand für die assertierten
	# Zustände zurücksetzen (Siege/Bestzeit, Werkstatt-Besitz), damit der
	# Test unabhängig von vorherigen Läufen deterministisch ist.
	_race.load_save_data({"best_time": 0.0, "finished": 0, "wins": 0})
	_fire.load_save_data({"extinguished": 0, "best_level": 0})
	_props.owned.erase("prop_werkstatt_neukoelln")
	if _props.safehouse_id == "prop_werkstatt_neukoelln":
		_props.safehouse_id = ""
	_player.global_position = Vector3(2, 1.0, 2)
	_player.velocity = Vector3.ZERO
	_ok("Spieler + Feuerwehr/Rennen/Garage/Immobilien bereit (Zustand zurückgesetzt)")


# ------------------------------------------------------------
# Feuerwehr
# ------------------------------------------------------------

func _check_fire_math() -> void:
	if FireLib.reward_for_level(1) != 200 or FireLib.reward_for_level(2) != 450 \
			or FireLib.reward_for_level(3) != 800 or FireLib.reward_for_level(12) != 8450:
		_fail("Feuerwehr-Belohnung falsch (GTA-SA-Formel 50×(L+1)²)")
		return
	if FireLib.fires_for_level(1) != 3 or FireLib.fires_for_level(10) != FireLib.MAX_FIRES:
		_fail("Feuer-Anzahl pro Stufe falsch")
		return
	if FireLib.time_for_level(2) <= FireLib.time_for_level(1):
		_fail("Zeitlimit wächst nicht mit der Stufe")
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var fp := FireLib.fire_pos(Vector3(10, 0, 30), rng)
	var zmod := fposmod(fp.z, 256.0)
	if minf(zmod, 256.0 - zmod) > 4.5:
		_fail("Feuer liegt nicht auf einer Straßenzeile (z=%.1f)" % fp.z)
		return
	_ok("Feuerwehr-Mathe OK (200/450/800/8450 €, 3→7 Feuer, Feuer auf Straßenzeile)")


func _check_fire_unit() -> void:
	var f := SandboxFire.new()
	add_child(f)
	if f.is_out():
		_fail("Neues Feuer ist schon aus")
		return
	if f.take_water(1.0):
		_fail("Feuer zu früh aus (1.0 < 2.0 Gesundheit)")
		return
	if not f.take_water(1.5) or not f.is_out():
		_fail("Feuer geht nicht aus bei 0 Gesundheit")
		return
	f.queue_free()
	_ok("SandboxFire OK (prozedurale Flammen, take_water löscht bei 0)")


func _fire_start() -> void:
	_fire.start()


func _check_fire_start() -> void:
	if not _fire.is_active():
		_fail("Feuerwehr-Einsatz nicht aktiv")
		return
	var truck := _fire.get_truck()
	if truck == null or not truck.is_driven():
		_fail("Feuerwehrwagen nicht gespawnt/bestiegen")
		return
	if _fire.get_fire_count() != FireLib.fires_for_level(1):
		_fail("Falsche Feuer-Anzahl (%d)" % _fire.get_fire_count())
		return
	# Rennen darf während des Einsatzes nicht auslösen (Dienstwagen im Startfeld).
	if _race.is_active():
		_fail("Rennen startet trotz laufendem Feuerwehr-Einsatz")
		return
	_ok("Feuerwehr-Start OK (roter Wagen bestiegen, 3 Feuer, kein Renn-Konflikt)")


func _fire_spray_one() -> void:
	# Wagen ans erste Feuer stellen und Wasserkanone (LMB) halten.
	var truck := _fire.get_truck()
	var fires: Array = _fire.get("_fires")
	var f := fires[0] as SandboxFire
	truck.global_position = f.global_position + Vector3(3, 0.8, 0)
	truck.linear_velocity = Vector3.ZERO
	Input.action_press("throw")
	for i in 4:
		_fire._physics_process(0.5)


func _check_fire_spray() -> void:
	Input.action_release("throw")
	if _fire.get_extinguished() < 1:
		_fail("Wasserkanone löscht nicht (extinguished=%d)" % _fire.get_extinguished())
		return
	if _fire.get_fire_count() >= FireLib.fires_for_level(1):
		_fail("Gelöschtes Feuer nicht entfernt (%d übrig)" % _fire.get_fire_count())
		return
	_ok("Wasserkanone OK (LMB hält → Feuer aus, +%.0f s Zeitbonus)" % FireLib.TIME_BONUS)


func _fire_clear_level() -> void:
	# Restliche Feuer löschen → Stufe 2 muss starten.
	var truck := _fire.get_truck()
	Input.action_press("throw")
	for guard in 12:
		if _fire.get_level() >= 2:
			break      # Stufe 2 erreicht — nicht weiterlöschen
		var fires: Array = _fire.get("_fires")
		if fires.is_empty():
			break
		var f := fires[0] as SandboxFire
		truck.global_position = f.global_position + Vector3(3, 0.8, 0)
		truck.linear_velocity = Vector3.ZERO
		for i in 4:
			_fire._physics_process(0.5)
	Input.action_release("throw")


func _check_fire_level() -> void:
	if _fire.get_level() != 2:
		_fail("Stufe nicht aufgestiegen (level=%d)" % _fire.get_level())
		return
	if _fire.get_fire_count() != FireLib.fires_for_level(2):
		_fail("Stufe 2 hat nicht mehr Feuer (%d)" % _fire.get_fire_count())
		return
	if _fire.get_best_level() < 1:
		_fail("Beste Stufe nicht gespeichert")
		return
	_ok("Feuerwehr-Stufen OK (Stufe 1 → 2, 4 neue Feuer, Belohnung kassiert)")


func _fire_timeout() -> void:
	_fire.set("_timer", 0.01)
	_fire._physics_process(0.5)


func _check_fire_fail() -> void:
	if _fire.is_active():
		_fail("Timeout bricht Einsatz nicht ab")
		return
	if _fire.get_fire_count() != 0:
		_fail("Feuer nach Abbruch nicht entfernt")
		return
	# Ausstieg für die folgenden Tests.
	var truck := _fire.get_truck()
	if truck != null and truck.is_driven():
		truck._exit()
		if truck.is_exit_transitioning():
			truck._advance_exit_transition(0.6)
	if truck != null:
		truck.global_position = Vector3(600, 1.0, 600)
	_player.global_position = Vector3(2, 1.0, 2)
	_player.velocity = Vector3.ZERO
	_ok("Feuerwehr-Fail OK (Timeout → Einsatz abgebrochen, Feuer weg)")


# ------------------------------------------------------------
# KI-Rennen (2 Runden, 2 Gegner, Platzierung)
# ------------------------------------------------------------

func _check_race_math() -> void:
	if RaceLib.LAPS != 2 or RaceLib.AI_COUNT != 2:
		_fail("Runden/KI-Konstanten falsch")
		return
	if absf(RaceLib.total_distance() - RaceLib.course_length() * 2.0) > 0.01:
		_fail("Gesamtdistanz ≠ Kurs × Runden")
		return
	if RaceLib.point_at_distance(0.0).distance_to(RaceLib.START_POS) > 0.01:
		_fail("point_at_distance(0) ≠ Start")
		return
	var mid := RaceLib.point_at_distance(RaceLib.course_length() * 0.5)
	if mid.distance_to(RaceLib.START_POS) < 100.0:
		_fail("KI-Punkt auf halber Strecke unplausibel")
		return
	_ok("Renn-Mathe OK (2 Runden, %.0f m gesamt, KI-Polyline stimmt)" % RaceLib.total_distance())


func _race_board() -> void:
	_race_car = SandboxVehicle.new()
	_race_car.vehicle_id = "p19_race"
	_world.add_child(_race_car)
	_race_car.global_position = RaceLib.START_POS + Vector3(0, 0.8, 0)
	_race_car.on_interact(_player)


func _check_race_ai() -> void:
	if _race.get_state() != RaceSystem.State.COUNTDOWN:
		_fail("Einfahrt startet Countdown nicht (state=%d)" % _race.get_state())
		return
	if _race.get_ai_count() != RaceLib.AI_COUNT:
		_fail("KI-Gegner nicht gespawnt (%d)" % _race.get_ai_count())
		return
	if _race.get_gate_count() != 8:
		_fail("Tore nicht gespawnt (%d)" % _race.get_gate_count())
		return
	_ok("KI-Renn-Start OK (Countdown, 2 Gegner, 8 Tore)")


func _race_go_and_pass() -> void:
	_race.force_go()
	for lap in RaceLib.LAPS:
		for i in RaceLib.COURSE.size():
			_race_car.global_position = RaceLib.COURSE[i] + Vector3(0, 0.8, 0)
			_race_car.linear_velocity = Vector3.ZERO
			_race._physics_process(0.016)


func _check_race_finish() -> void:
	if _race.get_state() != RaceSystem.State.IDLE:
		_fail("Rennen nach 2 Runden nicht beendet (state=%d, lap=%d, cp=%d)" % [
			_race.get_state(), _race.get_lap(), _race.get_cp_idx()])
		return
	if _race.get_best_time() <= 0.0:
		_fail("Keine Bestzeit gespeichert")
		return
	if _race.get_last_rank() != 1 or _race.get_wins() != 1:
		_fail("Platzierung/Sieg falsch (rank=%d, wins=%d)" % [_race.get_last_rank(), _race.get_wins()])
		return
	if _race.get_ai_count() != 0 or _race.get_gate_count() != 0:
		_fail("KI/Tore nach Rennen nicht freigegeben")
		return
	_ok("KI-Renn-Ziel OK (2 Runden, Platz 1 + Sieg-Bonus, KI/Tore weg)")


func _race_cleanup() -> void:
	if _race_car.is_driven():
		_race_car._exit()
	_race_car.queue_free()
	_race_car = null
	_player.global_position = Vector3(2, 1.0, 2)
	_player.velocity = Vector3.ZERO


# ------------------------------------------------------------
# Hangar-Garage (Heli + Flugzeug)
# ------------------------------------------------------------

func _heli_store() -> void:
	var heli := SandboxHeli.new()
	heli.heli_id = "hangar_heli"
	_world.add_child(heli)
	heli.global_position = _player.global_position + Vector3(2, 0.8, 0)
	_garage.store_current()


func _check_heli_store() -> void:
	if _garage.get_count() != 1:
		_fail("Heli nicht eingelagert (count=%d)" % _garage.get_count())
		return
	var snap: Dictionary = _garage.get_roster()[0]
	if str(snap.get("type", "")) != "heli" or str(snap.get("id", "")) != "hangar_heli":
		_fail("Heli-Snapshot falsch (%s)" % str(snap))
		return
	_ok("Hangar-Einlagern OK (Heli-Snapshot Typ+ID+Zustand)")


func _heli_retrieve() -> void:
	var v := _garage.retrieve(0)
	var heli := v as SandboxHeli
	if heli == null or heli.heli_id != "hangar_heli":
		_fail("Heli-Herausholen falsch (v=%s)" % str(v))
		return
	heli.queue_free()
	if _garage.get_count() != 0:
		_fail("Slot nach Heli-Herausholen nicht frei")
		return
	_ok("Hangar-Herausholen OK (Heli instanziiert, Slot frei)")


func _plane_roundtrip() -> void:
	var plane := SandboxPlane.new()
	plane.plane_id = "hangar_plane"
	_world.add_child(plane)
	plane.global_position = _player.global_position + Vector3(2, 0.8, 0)
	_garage.store_current()


func _check_plane() -> void:
	if _garage.get_count() != 1:
		_fail("Flugzeug nicht eingelagert (count=%d)" % _garage.get_count())
		return
	var snap: Dictionary = _garage.get_roster()[0]
	if str(snap.get("type", "")) != "plane":
		_fail("Flugzeug-Snapshot-Typ falsch (%s)" % str(snap.get("type", "")))
		return
	var v := _garage.retrieve(0)
	var plane := v as SandboxPlane
	if plane == null or plane.plane_id != "hangar_plane":
		_fail("Flugzeug-Herausholen falsch")
		return
	plane.queue_free()
	_ok("Hangar-Flugzeug OK (Gruppe plane durchsucht, Snapshot + Spawn)")


func _garage_persistence() -> void:
	var heli := SandboxHeli.new()
	heli.heli_id = "persist_heli"
	_world.add_child(heli)
	heli.global_position = _player.global_position + Vector3(2, 0.8, 0)
	_garage.store_current()
	var sd := _garage.get_save_data()
	_garage.load_save_data({"roster": []})
	if _garage.get_count() != 0:
		_fail("Garage-Laden leert nicht")
		return
	_garage.load_save_data(sd)
	if _garage.get_count() != 1 or str(_garage.get_roster()[0].get("type", "")) != "heli":
		_fail("Heli-Roster-Roundtrip fehlgeschlagen")
		return
	_garage.retrieve(0).queue_free()
	_ok("Hangar-Persistenz OK (Heli-Roster-Roundtrip)")


# ------------------------------------------------------------
# Werkstatt-Rabatt (−25 % bei Immobilien-Besitz)
# ------------------------------------------------------------

func _tuning_discount() -> void:
	var p := BerlinPOI.by_id("werkstatt_kreuzberg")
	var car := SandboxVehicle.new()
	car.vehicle_id = "discount_test"
	_world.add_child(car)
	car.global_position = Vector3(p["pos"]) + Vector3(3, 0.8, 0)
	Tuning.open_for("werkstatt_kreuzberg")


func _check_discount() -> void:
	if Tuning.get_target_car() == null:
		_fail("Tuning findet den Wagen nicht")
		return
	if Tuning.owns_workshop():
		_fail("Werkstatt gilt als besessen, obwohl nicht gekauft")
		return
	if Tuning.engine_price() != 400:
		_fail("Preis ohne Rabatt falsch (%d)" % Tuning.engine_price())
		return
	if not _props.buy("prop_werkstatt_neukoelln"):
		_fail("Werkstatt-Kauf fehlgeschlagen")
		return
	if not Tuning.owns_workshop():
		_fail("Werkstatt-Besitz nicht erkannt")
		return
	if Tuning.engine_price() != 300 or Tuning.armor_price() != 450 or Tuning.paint_price() >= 150:
		_fail("Rabatt-Preise falsch (motor=%d, panzer=%d, lack=%d)" % [
			Tuning.engine_price(), Tuning.armor_price(), Tuning.paint_price()])
		return
	var money_before := Game.money
	if not Tuning.buy_engine() or Game.money != money_before - 300:
		_fail("Rabattierter Kauf bucht falsch ab")
		return
	Tuning.close()
	_ok("Werkstatt-Rabatt OK (−25 %%: Motor 300, Panzer 450, Lack %d, Kauf korrekt)" % Tuning.paint_price())


# ------------------------------------------------------------
# Persistenz + Abschluss
# ------------------------------------------------------------

func _check_persistence() -> void:
	var sd := Game.get_phase19_save_data()
	var fire_d: Dictionary = sd.get("fire", {})
	if int(fire_d.get("extinguished", 0)) < 3 or int(fire_d.get("best_level", 0)) < 1:
		_fail("Feuerwehr-Statistik nicht im Save (%s)" % str(fire_d))
		return
	_fire.load_save_data({"extinguished": 0, "best_level": 0})
	if _fire.get_extinguished() != 0:
		_fail("Feuerwehr-Laden setzt nicht zurück")
		return
	_fire.load_save_data(fire_d)
	if _fire.get_extinguished() < 3:
		_fail("Feuerwehr-Roundtrip fehlgeschlagen")
		return
	var race_d: Dictionary = Game.get_phase18_save_data().get("race", {})
	if int(race_d.get("wins", 0)) != 1:
		_fail("Renn-Siege nicht im Save (%s)" % str(race_d))
		return
	_ok("Persistenz OK (Feuerwehr-Statistik + Renn-Siege im Spielstand)")


func _finish() -> void:
	if _failures.is_empty():
		print("[P19] PASS — alle Checks grün (Feuerwehr, KI-Rennen, Hangar, Rabatt)")
		get_tree().quit(0)
	else:
		print("[P19] FAIL — %d Fehler" % _failures.size())
		get_tree().quit(1)
