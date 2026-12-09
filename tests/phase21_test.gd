extends Node
## ============================================================
## Phase-21-Headless-Test: Nebenjobs, Renn-Serien, Jahreszeiten, Parks.
## SeasonLib (Tag/Jahreszeit/Regeln), DayNight-Tageszähler, VigilanteLib/
## Service (50×n², Fang/Fail), TaxiLib/Job (Tarif/Sterne/Serie), RaceLib-
## Mehrkurs + Serien-Champion, ParkLib (15 Parks, Mauerpark/Viktoriapark),
## ParkSystem-Specials (Flohmarkt/Karaoke/Wasserfall/Denkmal), Persistenz.
## Start: godot --headless --path . res://tests/phase21_test.tscn
## ============================================================

var _frames: int = 0
var _world: Node = null
var _player: PlayerController = null
var _parks: ParkSystem = null
var _dn: DayNight = null
var _vig: VigilanteService = null
var _taxi: TaxiJob = null
var _race: RaceSystem = null
var _race_car: SandboxVehicle = null
var _money_before: int = 0
var _failures: Array[String] = []


func _ready() -> void:
	print("[P21] Lade Open World …")
	_world = load("res://scenes/world/world.tscn").instantiate()
	add_child(_world)


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P21] FAIL: ", msg)


func _ok(msg: String) -> void:
	print("[P21] ", msg)


func _process(_delta: float) -> void:
	_frames += 1
	match _frames:
		20: _setup()
		30: _check_season_math()
		40: _check_season_rules()
		50: _check_daynight_season()
		60: _check_vigilante_math()
		70: _vigilante_start()
		80: _check_vigilante_active()
		90: _vigilante_arrest()
		100: _check_vigilante_arrest()
		110: _vigilante_exit()
		120: _check_vigilante_fail()
		130: _check_taxi_math()
		140: _taxi_start()
		150: _check_taxi_active()
		160: _taxi_pickup_deliver()
		170: _check_taxi_fare()
		180: _taxi_exit()
		190: _check_race_courses()
		200: _race_series()
		210: _check_race_series()
		220: _race_cleanup()
		230: _check_park_catalog()
		240: _mauerpark_enter()
		250: _check_mauerpark()
		260: _viktoriapark_enter()
		270: _check_viktoriapark()
		280: _vik_winter()
		290: _check_vik_winter()
		300: _check_persistence()
		310: _check_world_integration()
		320: _finish()


func _setup() -> void:
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	_parks = get_tree().get_first_node_in_group("park_system") as ParkSystem
	_dn = get_tree().get_first_node_in_group("day_night") as DayNight
	_vig = get_tree().get_first_node_in_group("vigilante_service") as VigilanteService
	_taxi = get_tree().get_first_node_in_group("taxi_job") as TaxiJob
	_race = get_tree().get_first_node_in_group("race_system") as RaceSystem
	if _player == null or _parks == null or _dn == null or _vig == null or _taxi == null or _race == null:
		_fail("Spieler/Systeme fehlen")
		return
	Game.money = 100000
	Game.clear_wanted()
	_ok("Spieler + Phase-21-Systeme bereit")


# ------------------------------------------------------------
# Jahreszeiten (SeasonLib + DayNight)
# ------------------------------------------------------------

func _check_season_math() -> void:
	if SeasonLib.day_from_hours(0.0) != 0 or SeasonLib.day_from_hours(15.0) != 1:
		_fail("Tag-aus-Stunden falsch")
		return
	if SeasonLib.season_for_day(0) != 0 or SeasonLib.season_for_day(8) != 1 \
			or SeasonLib.season_for_day(16) != 2 or SeasonLib.season_for_day(24) != 3 \
			or SeasonLib.season_for_day(32) != 0:
		_fail("Jahreszeit-aus-Tag falsch")
		return
	if not SeasonLib.is_sunday(6) or SeasonLib.is_sunday(7):
		_fail("Wochentag falsch (Tag 6 = So)")
		return
	if SeasonLib.civilian_factor(SeasonLib.Season.WINTER) >= SeasonLib.civilian_factor(SeasonLib.Season.SOMMER):
		_fail("Winter nicht weniger belebt als Sommer")
		return
	_ok("Season-Mathe OK (32-Tage-Jahr, 8/Jahreszeit, Tag 6 = So, Winter weniger Leben)")


func _check_season_rules() -> void:
	# Wasserfall: nicht Winter, 9–21 Uhr.
	if not SeasonLib.waterfall_active(SeasonLib.Season.SOMMER, 12.0) \
			or SeasonLib.waterfall_active(SeasonLib.Season.WINTER, 12.0) \
			or SeasonLib.waterfall_active(SeasonLib.Season.SOMMER, 23.0):
		_fail("Wasserfall-Regel falsch")
		return
	# Karaoke: Sommer + Sonntag + ab 15 Uhr (Tag 13 = So in Sommer).
	if not SeasonLib.karaoke_active(SeasonLib.Season.SOMMER, 13, 16.0) \
			or SeasonLib.karaoke_active(SeasonLib.Season.SOMMER, 12, 16.0) \
			or SeasonLib.karaoke_active(SeasonLib.Season.WINTER, 13, 16.0):
		_fail("Karaoke-Regel falsch")
		return
	# Flohmarkt: ganzjährig So 10–18 (Tag 6 = So).
	if not SeasonLib.flea_market_active(6, 12.0) \
			or SeasonLib.flea_market_active(7, 12.0) \
			or SeasonLib.flea_market_active(6, 22.0):
		_fail("Flohmarkt-Regel falsch")
		return
	_ok("Saison-Regeln OK (Wasserfall Apr–Okt 9–21, Karaoke Sommer-So 15+, Flohmarkt So 10–18)")


func _check_daynight_season() -> void:
	_dn.set_day(13)
	if _dn.get_day() != 13 or SeasonLib.season_for_day(_dn.get_day()) != SeasonLib.Season.SOMMER:
		_fail("DayNight-Tag/Jahreszeit falsch")
		return
	if MatLib.get_mat("leaf").albedo_color != SeasonLib.LEAF_COLORS[SeasonLib.Season.SOMMER]:
		_fail("Sommer-Laub nicht gefärbt")
		return
	_dn.set_day(24)
	if MatLib.get_mat("leaf").albedo_color != SeasonLib.LEAF_COLORS[SeasonLib.Season.WINTER]:
		_fail("Winter-Laub nicht gefärbt (Laubwechsel)")
		return
	_ok("DayNight-Jahreszeiten OK (Tag 13 Sommer grün, Tag 24 Winter kahl — MatLib gefärbt)")


# ------------------------------------------------------------
# Vigilante (Polizei-Nebenjob)
# ------------------------------------------------------------

func _check_vigilante_math() -> void:
	if VigilanteLib.reward_for_level(1) != 50 or VigilanteLib.reward_for_level(3) != 450 \
			or VigilanteLib.reward_for_level(12) != 7200:
		_fail("Vigilante-Belohnung nicht 50×n²")
		return
	if VigilanteLib.time_for_level(1) <= VigilanteLib.time_for_level(5):
		_fail("Zeitlimit sinkt nicht mit Stufe")
		return
	if VigilanteLib.criminal_speed(1) >= VigilanteLib.criminal_speed(8):
		_fail("Verbrecher-Tempo steigt nicht")
		return
	_ok("Vigilante-Mathe OK (50×n², Zeit sinkt, Tempo steigt, 12 Stufen)")


func _vigilante_start() -> void:
	_player.global_position = Vector3(2, 1.0, 2)
	_player.velocity = Vector3.ZERO
	_vig.start()


func _check_vigilante_active() -> void:
	if not _vig.is_active() or _vig.get_state() != VigilanteService.State.CHASE:
		_fail("Vigilante nicht aktiv")
		return
	var car := _vig.get_police_car()
	if car == null or not car.is_driven():
		_fail("Polizeiwagen nicht spawned/gefahren")
		return
	if _vig.get_criminal_pos() == Vector3.ZERO:
		_fail("Kein Verbrecher-Auto")
		return
	_ok("Vigilante aktiv (Polizeiwagen gefahren, Verbrecher-Auto spawned)")


func _vigilante_arrest() -> void:
	_money_before = Game.money
	_vig.force_arrest()


func _check_vigilante_arrest() -> void:
	if _vig.get_arrested() < 1 or _vig.get_level() != 2:
		_fail("Verhaftung nicht gezählt (arrested=%d, level=%d)" % [_vig.get_arrested(), _vig.get_level()])
		return
	if Game.money <= _money_before:
		_fail("Keine Belohnung ausgezahlt")
		return
	_ok("Vigilante-Verhaftung OK (+€ %d, Stufe 2, Statistik)" % (Game.money - _money_before))


func _vigilante_exit() -> void:
	var car := _vig.get_police_car()
	if car != null and car.is_driven():
		car._exit()
		if car.is_exit_transitioning():
			car._advance_exit_transition(0.6)


func _check_vigilante_fail() -> void:
	if _vig.is_active() or _vig.get_level() != 1:
		_fail("Aussteigen bricht Vigilante nicht ab / Reset fehlt")
		return
	_ok("Vigilante-Fail OK (Aussteigen = Abbruch, Reset auf Stufe 1)")


# ------------------------------------------------------------
# Taxi-Schicht (Fahrer-Nebenjob)
# ------------------------------------------------------------

func _check_taxi_math() -> void:
	if TaxiLib.fare_for_distance(0.0) != 3 or TaxiLib.fare_for_distance(2000.0) != 7:
		_fail("Taxi-Tarif falsch")
		return
	if TaxiLib.tip_for_streak(0) != 20 or TaxiLib.tip_for_streak(10) != 220 or TaxiLib.tip_for_streak(20) != 220:
		_fail("Trinkgeld-Serie falsch (Deckel nach 10)")
		return
	if TaxiLib.stars(1.0, 0) != 5 or TaxiLib.stars(1.0, 3) != 2 or TaxiLib.stars(0.05, 0) != 3:
		_fail("Sterne-Bewertung falsch")
		return
	if TaxiLib.streak_after(3, 5) != 4 or TaxiLib.streak_after(3, 2) != 0:
		_fail("Serie halten/brechen falsch")
		return
	_ok("Taxi-Mathe OK (Tarif, Trinkgeld-Serie max 10, Sterne aus Zeit+Schaden)")


func _taxi_start() -> void:
	_taxi.start()


func _check_taxi_active() -> void:
	if not _taxi.is_active() or _taxi.get_state() != TaxiJob.State.TO_FARE:
		_fail("Taxi-Schicht nicht aktiv")
		return
	var t := _taxi.get_taxi()
	if t == null or not t.is_driven():
		_fail("Taxi nicht spawned/gefahren")
		return
	if _taxi.get_pickup_pos() == Vector3.ZERO:
		_fail("Kein Fahrgast-Abholpunkt")
		return
	_ok("Taxi-Schicht aktiv (Taxi gefahren, Fahrgast wartet)")


func _taxi_pickup_deliver() -> void:
	_money_before = Game.money
	_taxi.force_pickup()
	_taxi.force_deliver()


func _check_taxi_fare() -> void:
	if _taxi.get_fares() < 1:
		_fail("Fahrt nicht gezählt")
		return
	if _taxi.get_last_stars() != 5:
		_fail("Saubere Schnellfahrt nicht 5 Sterne (got %d)" % _taxi.get_last_stars())
		return
	if Game.money <= _money_before:
		_fail("Fahrpreis + Trinkgeld nicht ausgezahlt")
		return
	if _taxi.get_streak() != 1:
		_fail("Serie nicht gestartet")
		return
	_ok("Taxi-Fahrt OK (5 Sterne, +€ %d inkl. Trinkgeld, Serie 1)" % (Game.money - _money_before))


func _taxi_exit() -> void:
	var t := _taxi.get_taxi()
	if t != null and t.is_driven():
		t._exit()
		if t.is_exit_transitioning():
			t._advance_exit_transition(0.6)


# ------------------------------------------------------------
# Renn-Serien ( Mehrkurs + Championat)
# ------------------------------------------------------------

func _check_race_courses() -> void:
	if RaceLib.course_ids().size() != 3:
		_fail("Nicht 3 Kurse")
		return
	if RaceLib.course_length_for("airport") < 1000.0 or RaceLib.course_length_for("park") < 900.0:
		_fail("Kurslängen falsch")
		return
	if str(RaceLib.medal_for_time_for("airport", 50.0)["medal"]) != "gold":
		_fail("Kurs-Medaillen falsch")
		return
	if RaceLib.series_points_for_rank(1) != 10 or RaceLib.series_points_for_rank(2) != 6 or RaceLib.series_points_for_rank(3) != 3:
		_fail("Serienpunkte falsch")
		return
	_ok("Renn-Kurse OK (Kiez/Tempelhof/Tiergarten, Medaillen, Punkte 10/6/3)")


func _race_series() -> void:
	_money_before = Game.money
	_race_car = SandboxVehicle.new()
	_race_car.vehicle_id = "p21_race"
	_world.add_child(_race_car)
	_race_car.global_position = RaceLib.START_POS + Vector3(0, 0.8, 0)
	_race_car.on_interact(_player)
	_race.start_series()
	# 3 Rennen synchron durchfahren (Teleport + echter Tick wie P18).
	for r in 3:
		_race.force_start(_race_car)
		_race.force_go()
		var c := RaceLib.course_data(_race.get_course_id())
		for lap in int(c["laps"]):
			for cp in (c["course"] as Array):
				_race_car.global_position = cp + Vector3(0, 0.8, 0)
				_race_car.linear_velocity = Vector3.ZERO
				_race._physics_process(0.016)


func _check_race_series() -> void:
	# Nach 3 Siegen: Champion-Bonus gezahlt, Serie zurückgesetzt.
	if Game.money <= _money_before + RaceLib.SERIES_BONUS:
		_fail("Champion-Bonus nicht gezahlt (Δ€ %d)" % (Game.money - _money_before))
		return
	if _race.is_series_active() or _race.get_series_points() != 0 or _race.get_course_id() != "kiez":
		_fail("Serie nach Championat nicht zurückgesetzt")
		return
	_ok("Renn-Serie OK (3 Kurse, Champion +€ %d, Reset auf Kiez)" % RaceLib.SERIES_BONUS)


func _race_cleanup() -> void:
	if _race_car != null:
		if _race_car.is_driven():
			_race_car._exit()
		_race_car.queue_free()
		_race_car = null
	_player.global_position = Vector3(2, 1.0, 2)
	_player.velocity = Vector3.ZERO


# ------------------------------------------------------------
# Neue Parks (Mauerpark + Viktoriapark)
# ------------------------------------------------------------

func _check_park_catalog() -> void:
	if ParkLib.count() != 15:
		_fail("Nicht 15 Parks (%d)" % ParkLib.count())
		return
	var mp := ParkLib.by_id("mauerpark")
	var vp := ParkLib.by_id("viktoriapark")
	if mp.is_empty() or vp.is_empty():
		_fail("Mauerpark/Viktoriapark fehlen")
		return
	if ParkLib.crime_index(mp) != 21:
		_fail("Mauerpark-Index falsch (207/15 ha → 21, got %d)" % ParkLib.crime_index(mp))
		return
	if ParkLib.crime_index(vp) != 3:
		_fail("Viktoriapark-Index falsch (25/12.8 ha → 3, got %d)" % ParkLib.crime_index(vp))
		return
	var c: Vector3 = vp["pos"]
	if absf(ParkLib.vik_height(c) - ParkLib.VIK_MOUND_H) > 0.01:
		_fail("Kuppel-Gipfel nicht %d m" % int(ParkLib.VIK_MOUND_H))
		return
	if ParkLib.vik_height(c + Vector3(ParkLib.VIK_MOUND_R, 0, 0)) != 0.0:
		_fail("Kuppel-Rand nicht 0")
		return
	_ok("Park-Katalog OK (15 Parks, Mauerpark Index 21, Viktoriapark 3, Kuppel 10 m)")


func _mauerpark_enter() -> void:
	_player.global_position = ParkLib.by_id("mauerpark")["pos"]
	_player.velocity = Vector3.ZERO
	_parks.force_enter("mauerpark")
	# Sommer-Sonntag 16 Uhr → Flohmarkt + Karaoke.
	_dn.set_day(13)
	_dn.set_hour(16.0)
	_parks._update_life()
	_parks.refresh_specials()


func _check_mauerpark() -> void:
	if _parks.get_active_park_id() != "mauerpark" or not _parks.is_park_built():
		_fail("Mauerpark nicht aktiv/gebaut")
		return
	if _parks.get_special_node("Flohmarkt") == null or _parks.get_special_node("Amphitheater") == null \
			or _parks.get_special_node("Hinterlandmauer") == null:
		_fail("Mauerpark-Specials fehlen (Stände/Amphitheater/Mauer)")
		return
	if not _parks.is_market_open():
		_fail("Flohmarkt am Sommer-Sonntag nicht offen")
		return
	if not SeasonLib.karaoke_active(_parks._season(), _parks._day(), _parks._hour()):
		_fail("Karaoke am Sommer-Sonntag 16 Uhr nicht aktiv")
		return
	# Montag → Flohmarkt zu.
	_dn.set_day(14)
	_parks.refresh_specials()
	if _parks.is_market_open():
		_fail("Flohmarkt am Montag noch offen")
		return
	_ok("Mauerpark OK (Stände/Amphitheater/Mauer, Flohmarkt So offen/Mo zu, Karaoke Sommer-So)")


func _viktoriapark_enter() -> void:
	var vp: Vector3 = ParkLib.by_id("viktoriapark")["pos"]
	_player.global_position = vp + Vector3(0, ParkLib.vik_height(vp) + 1.0, 0)
	_player.velocity = Vector3.ZERO
	_parks.force_enter("viktoriapark")
	_dn.set_day(13)
	_dn.set_hour(12.0)
	_parks._update_life()
	_parks.refresh_specials()


func _check_viktoriapark() -> void:
	if _parks.get_active_park_id() != "viktoriapark" or not _parks.is_park_built():
		_fail("Viktoriapark nicht aktiv/gebaut")
		return
	if _parks.get_special_node("VikWasserfall") == null or _parks.get_special_node("Nationaldenkmal") == null:
		_fail("Wasserfall/Denkmal fehlen")
		return
	if not _parks.is_waterfall_on():
		_fail("Wasserfall im Sommer 12 Uhr nicht an")
		return
	if _parks.get_npc_count() < 1:
		_fail("Viktoriapark ohne Bewohner")
		return
	_ok("Viktoriapark OK (Kuppel/Wasserfall/Denkmal, Sommer an, Bewohner auf Hügel)")


func _vik_winter() -> void:
	_dn.set_day(24)
	_dn.set_hour(12.0)
	_parks.refresh_specials()


func _check_vik_winter() -> void:
	if _parks.is_waterfall_on():
		_fail("Wasserfall im Winter noch an (real Apr–Okt)")
		return
	_ok("Viktoriapark-Winter OK (Wasserfall aus, Felsen/Denkmal bleiben)")


# ------------------------------------------------------------
# Persistenz + Welt-Integration
# ------------------------------------------------------------

func _check_persistence() -> void:
	_dn.set_day(13)
	var sd := Game.get_phase21_save_data()
	if int(sd.get("day", -1)) != 13:
		_fail("Spieltag nicht im Save")
		return
	if int((sd.get("vigilante", {}) as Dictionary).get("arrested", 0)) < 1:
		_fail("Vigilante-Statistik nicht im Save")
		return
	if int((sd.get("taxi", {}) as Dictionary).get("fares", 0)) < 1:
		_fail("Taxi-Statistik nicht im Save")
		return
	Game.apply_phase21_save_data(sd)
	if _dn.get_day() != 13 or _vig.get_arrested() < 1 or _taxi.get_fares() < 1:
		_fail("Phase-21-Roundtrip fehlgeschlagen")
		return
	_ok("Persistenz OK (Spieltag, Vigilante-Verhaftungen, Taxi-Fahrten im Spielstand)")


func _check_world_integration() -> void:
	if get_tree().get_first_node_in_group("vigilante_service") == null \
			or get_tree().get_first_node_in_group("taxi_job") == null:
		_fail("Nebenjobs nicht in der Welt")
		return
	if get_tree().get_first_node_in_group("race_system") == null \
			or get_tree().get_first_node_in_group("day_night") == null:
		_fail("Renn-Serie/DayNight fehlen")
		return
	_ok("Welt-Integration OK (Vigilante/Taxi/Renn-Serie/DayNight live)")


func _finish() -> void:
	if _failures.is_empty():
		print("[P21] PASS — alle Checks grün (Nebenjobs, Renn-Serien, Jahreszeiten, 15 Parks, Specials)")
		get_tree().quit(0)
	else:
		print("[P21] FAIL — %d Fehler" % _failures.size())
		get_tree().quit(1)
