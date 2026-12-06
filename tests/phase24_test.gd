extends Node
## ============================================================
## Phase-24-Headless-Test: Luft & Coup — Polizei-Heli (Police
## Maverick ab 3★), panzerfeste Reifen (Bulletproof Tires),
## Kurier-Nebenjob (GTA-SA-Courier) und Endgame-Heist „Kiez-Coup".
## PoliceHeliLib (Deploy/Orbit/Lock), PoliceHeli (Abschuss/Feuer/
## Rückzug), PoliceAir (Deploy 3★/5★), Bulletproof (Spike-Immunität,
## Tuning, Persistenz), CourierLib/Service (Level/Abgabe/Asset),
## HeistLib/Service (Crew-Cut/Setups/Finale/Payout), Welt-Integration.
## Start: godot --headless --path . res://tests/phase24_test.tscn
## ============================================================

var _frames: int = 0
var _world: Node = null
var _player: PlayerController = null
var _air: PoliceAir = null
var _courier: CourierService = null
var _heist: HeistService = null
var _bp_car: SandboxVehicle = null
var _failures: Array[String] = []
var _money_before_heist: int = 0
var _shoot_heat_gain: float = 0.0
var _loot_wanted: int = 0


func _ready() -> void:
	print("[P24] Lade Open World …")
	_world = load("res://scenes/world/world.tscn").instantiate()
	add_child(_world)


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P24] FAIL: ", msg)


func _ok(msg: String) -> void:
	print("[P24] ", msg)


func _process(_delta: float) -> void:
	_frames += 1
	match _frames:
		20: _setup()
		30: _check_heli_math()
		40: _heli_deploy3()
		55: _check_heli_deploy3()
		65: _heli_fire()
		75: _check_heli_fire()
		85: _heli_shootdown()
		95: _check_heli_shootdown()
		105: _heli_deploy5()
		120: _check_heli_deploy5()
		130: _heli_retreat()
		140: _check_heli_retreat()
		150: _check_bulletproof_math()
		160: _bulletproof_buy()
		170: _check_bulletproof()
		180: _check_courier_math()
		190: _courier_start()
		200: _check_courier_start()
		210: _courier_deliver()
		220: _check_courier_deliver()
		230: _courier_asset()
		240: _check_courier_asset()
		250: _check_heist_math()
		260: _heist_gate()
		270: _heist_setups()
		285: _check_heist_setups()
		295: _heist_finale()
		305: _check_heist_loot()
		315: _heist_escape()
		330: _check_heist_payout()
		340: _check_persistence()
		350: _check_world_integration()
		360: _finish()


func _setup() -> void:
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	_air = get_tree().get_first_node_in_group("police_air") as PoliceAir
	_courier = get_tree().get_first_node_in_group("courier_service") as CourierService
	_heist = get_tree().get_first_node_in_group("heist_service") as HeistService
	if _player == null or _air == null or _courier == null or _heist == null:
		_fail("Spieler/Phase-24-Systeme fehlen")
		return
	Game.money = 100000
	Game.clear_wanted()
	_player.global_position = Vector3(2, 1.0, 2)
	_player.health = 100.0
	_ok("Spieler + PoliceAir/CourierService/HeistService bereit")


# ------------------------------------------------------------
# Polizei-Heli
# ------------------------------------------------------------

func _check_heli_math() -> void:
	if PoliceHeliLib.should_deploy(2) != 0 or PoliceHeliLib.should_deploy(3) != 1 or PoliceHeliLib.should_deploy(5) != 2:
		_fail("Deploy-Tabelle falsch (ab 3★ 1, ab 5★ 2)")
		return
	var p := PoliceHeliLib.orbit_pos(Vector3.ZERO, 0.0, 0)
	if absf(p.y - PoliceHeliLib.ALTITUDE) > 0.01 or absf(Vector2(p.x, p.z).length() - PoliceHeliLib.ORBIT_RADIUS) > 0.01:
		_fail("Orbit-Position falsch (Höhe/Radius)")
		return
	if not PoliceHeliLib.spotlight_active(23.0) or PoliceHeliLib.spotlight_active(12.0):
		_fail("Spotlight nicht nur nachts")
		return
	if PoliceHeliLib.should_fire(1.0, true, 50.0) or not PoliceHeliLib.should_fire(2.5, true, 50.0):
		_fail("Feuer-Lock-Schwelle falsch (2,5 s)")
		return
	if not PoliceHeliLib.is_instant_kill(80.0) or PoliceHeliLib.is_instant_kill(20.0):
		_fail("RPG-Instant-Kill falsch")
		return
	_ok("Heli-Mathe OK (Deploy 3★/5★, Orbit 26 m/40 m, Spotlight nachts, Lock 2,5 s, RPG-Instant)")


func _heli_deploy3() -> void:
	# Heat 75 (Puffer über der 3★-Grenze 60) — Decay soll im Testfenster
	# nicht unter 3★ fallen und den Heli retreat lassen.
	Game.wanted_heat = 75.0
	Game.wanted_level = 3
	_air.force_clear()
	_air.force_deploy()


func _check_heli_deploy3() -> void:
	if _air.get_heli_count() != 1:
		_fail("3★ deployt %d statt 1 Heli" % _air.get_heli_count())
		return
	var helis := _air.get_helis()
	if helis.is_empty() or not is_instance_valid(helis[0]):
		_fail("Kein Heli-Objekt")
		return
	if helis[0].global_position.y < 20.0:
		_fail("Heli fliegt nicht in Höhe")
		return
	_ok("Heli-Deploy 3★ OK (1 PoliceHeli kreist über Spieler, Höhe %.0f m)" % helis[0].global_position.y)


func _heli_fire() -> void:
	var helis := _air.get_helis()
	if helis.is_empty():
		return
	var h := helis[0]
	# Nah an den Spieler, damit Trefferwahrscheinlichkeit hoch.
	h.global_position = _player.global_position + Vector3(8, 12, 0)
	_player.health = 100.0
	for i in range(12):
		h.force_fire()


func _check_heli_fire() -> void:
	if _player.health >= 100.0:
		_fail("Heli-Feuer trifft Spieler nicht (HP %.0f)" % _player.health)
		return
	_ok("Heli-Feuer OK (Spotlight-Lock → Schützen treffen, HP %.0f nach Salven)" % _player.health)


func _heli_shootdown() -> void:
	Game.wanted_heat = 75.0
	Game.wanted_level = 3
	var helis := _air.get_helis()
	if helis.is_empty():
		return
	var before := Game.wanted_heat
	helis[0].apply_damage(PoliceHeliLib.HELI_HP, helis[0].global_position, Vector3.DOWN, "bullet", false)
	# Heat-Gewinn synchron erfassen (add_crime passiert im apply_damage).
	_shoot_heat_gain = Game.wanted_heat - before


func _check_heli_shootdown() -> void:
	var helis := _air.get_helis()
	if helis.is_empty() or not helis[0].is_crashing():
		_fail("Heli trudelt nicht nach Abschuss")
		return
	if _shoot_heat_gain < 19.0:
		_fail("Abschießen erhöht Wanted nicht (+%.0f Heat)" % _shoot_heat_gain)
		return
	_ok("Heli-Abschuss OK (HP 0 → Trudeln, Abschießen +%.0f Heat wie GTA)" % _shoot_heat_gain)


func _heli_deploy5() -> void:
	_air.force_clear()
	Game.wanted_heat = 100.0
	Game.wanted_level = 5
	_air.force_deploy()
	_air.force_deploy()


func _check_heli_deploy5() -> void:
	if _air.get_heli_count() != 2:
		_fail("5★ deployt %d statt 2 Helis" % _air.get_heli_count())
		return
	_ok("Heli-Deploy 5★ OK (2 PoliceHelis — GTA „usually two\")")


func _heli_retreat() -> void:
	# Deterministisch gegen Runner-Geschwindigkeit: Auf langsamen CI-Runners
	# kann Heat-Decay die Helis schon vor diesem Frame auf Level < 3 gebracht
	# haben — dann stehen sie längst auf RETREAT und sind beim Despawn-
	# Abstand verschwunden; "Helis ziehen bei 0★ nicht zurück (0)" war
	# frame-/runner-abhängig (flaky). Darum: frisch definierter Zustand —
	# 5★, 2 aktive Helis, dann clear_wanted → RETREAT auf beiden.
	_air.force_clear()
	Game.wanted_heat = 100.0
	Game.wanted_level = 5
	_air.force_deploy()
	_air.force_deploy()
	Game.clear_wanted()


func _check_heli_retreat() -> void:
	var retreating := 0
	for h in _air.get_helis():
		if is_instance_valid(h) and h.is_retreating():
			retreating += 1
	if retreating < 2:
		_fail("Helis ziehen bei 0★ nicht zurück (%d)" % retreating)
		return
	_air.force_clear()
	_ok("Heli-Rückzug OK (0★ → beide Helis retreat, GTA-Rezept)")


# ------------------------------------------------------------
# Panzerfeste Reifen
# ------------------------------------------------------------

func _check_bulletproof_math() -> void:
	if not PoliceLib.spike_immune(false, true) or PoliceLib.spike_immune(false, false):
		_fail("Bulletproof-Spike-Immunität falsch")
		return
	if not PoliceLib.spike_immune(true, false):
		_fail("Ketten-Immunität kaputt")
		return
	if VehicleTuning.TIRE_PRICE != 4000:
		_fail("Bulletproof-Preis nicht €4000 (GTA V)")
		return
	_ok("Bulletproof-Mathe OK (spike_immune tracked/bulletproof, Preis €4000)")


func _bulletproof_buy() -> void:
	_bp_car = SandboxVehicle.new()
	_bp_car.vehicle_id = "personal"
	_world.add_child(_bp_car)
	_bp_car.global_position = Vector3(210, 0.8, 210)
	var tuning := VehicleTuning.new()
	_world.add_child(tuning)
	tuning._car = _bp_car
	Game.money = 10000
	tuning.buy_tires()
	tuning.queue_free()


func _check_bulletproof() -> void:
	if not _bp_car.has_bulletproof_tires():
		_fail("Tuning kauft keine panzerfesten Reifen")
		return
	_bp_car.burst_tires()
	if _bp_car.has_burst_tires():
		_fail("Nagelstreifen platzt Bulletproof-Reifen")
		return
	var ud := _bp_car.get_upgrade_data()
	if not bool(ud.get("tires_bulletproof", false)):
		_fail("Bulletproof nicht im Upgrade-Block")
		return
	var car2 := SandboxVehicle.new()
	_world.add_child(car2)
	car2.apply_upgrade_data(ud)
	if not car2.has_bulletproof_tires():
		_fail("Bulletproof-Roundtrip fehlgeschlagen")
		return
	car2.queue_free()
	_bp_car.queue_free()
	_ok("Bulletproof OK (Kauf → Spike-immun, Upgrade-Persistenz Roundtrip)")


# ------------------------------------------------------------
# Kurier
# ------------------------------------------------------------

func _check_courier_math() -> void:
	var l1 := CourierLib.level_data(1)
	if int(l1["dests"]) != 3 or int(l1["packages"]) != 6:
		_fail("Level-1-Tabelle falsch (3 Ziele/6 Pakete)")
		return
	var l4 := CourierLib.level_data(4)
	if int(l4["dests"]) != 6 or int(l4["time"]) != 600:
		_fail("Level-4-Tabelle falsch (6 Ziele/600 s)")
		return
	var r := CourierLib.reward(1, 60.0, 2)
	if r != 150 + 2 * 60 + 2 * 100:
		_fail("Reward-Formel falsch (%d)" % r)
		return
	if not CourierLib.can_deliver(5.0, 10.0) or CourierLib.can_deliver(5.0, 20.0):
		_fail("Abgabe-Bedingung falsch (Ring + langsam)")
		return
	if CourierLib.asset_income(1, 0) != 2000 or CourierLib.asset_income(5, 0) != 2000:
		_fail("Asset-Einkommen nicht €2000/Tag gedeckelt")
		return
	_ok("Kurier-Mathe OK (4 Level GTA-SA, Reward 150·L+2·L·t+100·Rest, Asset €2000/Tag)")


func _courier_start() -> void:
	_player.global_position = Vector3(2, 1.0, 2)
	_courier.start()


func _check_courier_start() -> void:
	if not _courier.is_active():
		_fail("Kurier-Job startet nicht")
		return
	if _courier.get_bike() == null or not _courier.get_bike().is_driven():
		_fail("Kurier-Moped nicht bestiegen")
		return
	if _courier.get_target_count() != 3:
		_fail("Level 1 hat %d statt 3 Ziele" % _courier.get_target_count())
		return
	_ok("Kurier-Start OK (Moped bestiegen, 3 Ziel-Ringe, Depot Späti Alex)")


func _courier_deliver() -> void:
	while _courier.get_target_count() > 0:
		_courier.force_deliver(0)


func _check_courier_deliver() -> void:
	if _courier.get_delivered() != 3:
		_fail("Pakete werden nicht abgegeben (%d)" % _courier.get_delivered())
		return
	if _courier.get_state() != CourierService.State.RETURN:
		_fail("Nach allen Paketen nicht im RETURN-Status")
		return
	_ok("Kurier-Abgabe OK (3 Pakete in Ringen → RETURN zum Depot)")


func _courier_asset() -> void:
	# Level 1 abschließen, dann bis Level 4 durchspielen → Asset.
	_courier.force_complete()
	_courier.force_complete()
	_courier.force_complete()
	_courier.force_complete()


func _check_courier_asset() -> void:
	if not _courier.is_asset_unlocked():
		_fail("Level 4 schaltet Depot-Asset nicht frei")
		return
	if _courier.get_runs() < 4:
		_fail("Kurier-Runs nicht gezählt (%d)" % _courier.get_runs())
		return
	if _courier.get_earnings() <= 0:
		_fail("Kurier-Verdienst nicht gezählt")
		return
	if _courier.is_active():
		_fail("Nach Level 4 nicht zurück in IDLE")
		return
	_ok("Kurier-Asset OK (4 Level → Depot-Asset €2000/Tag, %d Runs, € %d)" % [_courier.get_runs(), _courier.get_earnings()])


# ------------------------------------------------------------
# Heist
# ------------------------------------------------------------

func _check_heist_math() -> void:
	if HeistLib.payout(false) != 42500 or HeistLib.payout(true) != 47500:
		_fail("Payout falsch (85% von 50000 = 42500, Elite +5000)")
		return
	if HeistLib.crew_cut_amount() != 7500:
		_fail("Crew-Cut nicht 15% (7500)")
		return
	if not HeistLib.is_elite(200.0, true) or HeistLib.is_elite(400.0, true) or HeistLib.is_elite(200.0, false):
		_fail("Elite-Bedingung falsch (<300 s + lebendig)")
		return
	if HeistLib.unlocked(5) or not HeistLib.unlocked(6):
		_fail("Unlock-Gate falsch (6 Story-Aufträge)")
		return
	if not HeistLib.all_setups_done([true, true, true]) or HeistLib.all_setups_done([true, false, true]):
		_fail("Setup-Gate falsch")
		return
	_ok("Heist-Mathe OK (Payout €42500/€47500 Elite, Crew-Cut 15%, Unlock 6 Aufträge)")


func _heist_gate() -> void:
	_heist._missions_override = 0
	if HeistLib.can_start_finale([true, true, true], _heist._missions_completed(), 100):
		_fail("Finale startet ohne 6 Story-Aufträge")
		return
	_heist._missions_override = 6
	_ok("Heist-Gate OK (Finale gesperrt bei <6 Aufträgen, offen bei 6)")


func _heist_setups() -> void:
	# Alle 3 Setups abschließen (Fluchtwagen/Bohrer/Ausgucken).
	_heist.force_finish_setup(0)
	_heist.force_finish_setup(1)
	_heist.force_finish_setup(2)


func _check_heist_setups() -> void:
	var done := _heist.get_setup_done()
	if not HeistLib.all_setups_done(done):
		_fail("Setups nicht alle erledigt (%s)" % str(done))
		return
	_ok("Heist-Setups OK (Fluchtwagen/Bohrer/Ausgucken erledigt, Finale bereit)")


func _heist_finale() -> void:
	_money_before_heist = Game.money
	_heist.start_finale()
	_heist.force_grab_loot()
	# Wanted synchron erfassen — Decay würde 80 (4★-Grenze) sonst auf 3★ ziehen.
	_loot_wanted = Game.wanted_level


func _check_heist_loot() -> void:
	if _heist.get_state() != HeistService.State.FINALE_ESCAPE:
		_fail("Beute-Griff geht nicht in ESCAPE-Status")
		return
	if _loot_wanted < 4:
		_fail("Beute-Griff gibt keine 4★ (lvl %d)" % _loot_wanted)
		return
	_ok("Heist-Beute OK (Tresor → Beute secured → 4★ Alarm, Flucht zum Versteck)")


func _heist_escape() -> void:
	_player.global_position = HeistLib.HIDEOUT_POS + Vector3(0, 1.0, 0)
	_player.health = 100.0


func _check_heist_payout() -> void:
	if _heist.get_completed() < 1:
		_fail("Coup nicht abgeschlossen (completed=%d)" % _heist.get_completed())
		return
	var gained := Game.money - _money_before_heist
	if gained < 42500:
		_fail("Payout nicht gutgeschrieben (+€ %d)" % gained)
		return
	if Game.wanted_level != 0:
		_fail("Fahndung nach Coup nicht verfällt")
		return
	if _heist.is_active():
		_fail("Nach Coup nicht zurück in IDLE")
		return
	_ok("Heist-Payout OK (+€ %d, Elite %d, Fahndung verfällt, Crew taucht unter)" % [gained, _heist.get_elite_count()])


# ------------------------------------------------------------
# Persistenz + Welt
# ------------------------------------------------------------

func _check_persistence() -> void:
	var sd := Game.get_phase24_save_data()
	var cd: Dictionary = sd.get("courier", {})
	var hd: Dictionary = sd.get("heist", {})
	if int(cd.get("runs", 0)) < 4 or int(hd.get("completed", 0)) < 1:
		_fail("Phase-24-Statistik nicht im Save")
		return
	_courier.load_save_data({})
	_heist.load_save_data({})
	if _courier.get_runs() != 0 or _heist.get_completed() != 0:
		_fail("Leerer Save setzt Statistik nicht zurück")
		return
	Game.apply_phase24_save_data(sd)
	if _courier.get_runs() < 4 or _heist.get_completed() < 1:
		_fail("Phase-24-Roundtrip fehlgeschlagen")
		return
	_ok("Persistenz OK (Kurier + Heist im Spielstand, Roundtrip)")


func _check_world_integration() -> void:
	if get_tree().get_first_node_in_group("police_air") == null \
			or get_tree().get_first_node_in_group("courier_service") == null \
			or get_tree().get_first_node_in_group("heist_service") == null:
		_fail("Phase-24-Systeme nicht in der Welt")
		return
	if StorySystem.contact_by_id("courier").is_empty() or StorySystem.contact_by_id("heist").is_empty():
		_fail("Kurier/Lasse-Kontakt fehlt im KiezFon")
		return
	if HeistLib.SETUPS.size() != 3:
		_fail("Heist hat keine 3 Setups")
		return
	_ok("Welt-Integration OK (PoliceAir/Courier/Heist live, KiezFon-Kontakte, 3 Setups)")


func _finish() -> void:
	if _failures.is_empty():
		print("[P24] PASS — alle Checks grün (Polizei-Heli, Bulletproof-Reifen, Kurier, Kiez-Coup)")
		get_tree().quit(0)
	else:
		print("[P24] FAIL — %d Fehler" % _failures.size())
		get_tree().quit(1)
