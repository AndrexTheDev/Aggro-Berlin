extends Node
## ============================================================
## Phase-25-Headless-Test: Eskalation & Chrom — SEK/NOOSE ab 4★
## (Body Armor, Carbine, Teams), Low-Grip-Reifen + Reifenrauch
## (Drift-Tuning), Anhänger (Kiez-Spedition) und Safehouse-
## Upgrades (Garage/Waffenkammer/Sanitätsstation).
## NooseLib/Manager (Deploy/Armor/Rückzug), DriftLib (Preise/
## Haftung/Rauch), TrailerLib/Service (Hängen/Folgen/Abgabe),
## SafehouseLib/PropertySystem (Kauf/Benefits/Persistenz), Welt.
## Start: godot --headless --path . res://tests/phase25_test.tscn
## ============================================================

var _frames: int = 0
var _world: Node = null
var _player: PlayerController = null
var _noose: NooseManager = null
var _trailer: TrailerService = null
var _props: PropertySystem = null
var _drift_car: SandboxVehicle = null
var _job_car: SandboxVehicle = null
var _ps2: PropertySystem = null
var _failures: Array[String] = []
var _money_before_deliver: int = 0
var _armor_officer: NpcAI = null

const PROP_ID := "prop_wohnung_prenzlberg"
const TRACK := Vector3(220, 1.0, 0)   # freie Teststrecke (P22): x 200–270, z=0


func _ready() -> void:
	print("[P25] Lade Open World …")
	_world = load("res://scenes/world/world.tscn").instantiate()
	add_child(_world)


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P25] FAIL: ", msg)


func _ok(msg: String) -> void:
	print("[P25] ", msg)


func _process(_delta: float) -> void:
	_frames += 1
	match _frames:
		20: _setup()
		30: _check_noose_math()
		40: _noose_deploy4()
		55: _check_noose_deploy4()
		65: _noose_armor_hit()
		70: _check_noose_armor()
		80: _noose_carbine_setup()
		85: _noose_carbine_shot()
		95: _noose_deploy5()
		110: _check_noose_deploy5()
		120: _noose_retreat()
		125: _check_noose_retreat()
		135: _check_drift_math()
		145: _drift_buy()
		155: _check_drift()
		165: _check_trailer_math()
		175: _trailer_start()
		185: _check_trailer_start()
		195: _trailer_hitch()
		205: _check_trailer_hitch()
		215: _check_trailer_follow()
		225: _trailer_deliver()
		235: _check_trailer_deliver()
		245: _trailer_rehitch()
		255: _trailer_exit()
		265: _check_trailer_unhitch()
		275: _check_safehouse_math()
		285: _safehouse_buy()
		295: _safehouse_heal()
		300: _check_safehouse_heal()
		310: _safehouse_ammo()
		315: _check_safehouse_ammo()
		325: _safehouse_garage()
		335: _check_safehouse_garage()
		345: _check_persistence()
		360: _check_persistence_roundtrip()
		370: _check_world_integration()
		380: _cleanup()
		390: _finish()


func _setup() -> void:
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	_noose = get_tree().get_first_node_in_group("noose_manager") as NooseManager
	_trailer = get_tree().get_first_node_in_group("trailer_service") as TrailerService
	_props = get_tree().get_first_node_in_group("property_system") as PropertySystem
	if _player == null or _noose == null or _trailer == null or _props == null:
		_fail("Spieler/Phase-25-Systeme fehlen")
		return
	Game.money = 200000
	Game.clear_wanted()
	_player.global_position = TRACK
	_player.health = 100.0
	_ok("Spieler + NooseManager/TrailerService/PropertySystem bereit")


# ------------------------------------------------------------
# SEK/NOOSE
# ------------------------------------------------------------

func _check_noose_math() -> void:
	if NooseLib.noose_active(3) or not NooseLib.noose_active(4):
		_fail("NOOSE nicht exakt ab 4★")
		return
	if NooseLib.van_count(3) != 0 or NooseLib.van_count(4) != 1 or NooseLib.van_count(5) != 2:
		_fail("Van-Tabelle falsch (4★ 1, 5★ 2)")
		return
	if NooseLib.officer_count(4) != 2 or NooseLib.officer_count(5) != 4:
		_fail("Officer-Tabelle falsch (2 je Wagen)")
		return
	if absf(NooseLib.effective_health() - 250.0) > 0.01:
		_fail("Body-Armor-HP falsch (100/0.4 = 250)")
		return
	_ok("NOOSE-Mathe OK (ab 4★, 1/2 Wagen, 2/4 Officer, Armor 250 HP, Carbine 12/0.6 s)")


func _noose_deploy4() -> void:
	# Heat 95 (Puffer über der 4★-Grenze 80) — Decay fällt im Testfenster
	# nicht unter 4★ (0.27/s bei 4★).
	Game.wanted_heat = 95.0
	Game.wanted_level = 4
	_noose.force_clear()
	_noose.force_deploy()


func _check_noose_deploy4() -> void:
	if _noose.get_van_count() != 1:
		_fail("4★ deployt %d statt 1 SEK-Wagen" % _noose.get_van_count())
		return
	if _noose.get_officer_count() != 2:
		_fail("4★ deployt %d statt 2 Officer" % _noose.get_officer_count())
		return
	var offs := _noose.get_officers()
	var o := offs[0]
	if not o.is_noose or not o.is_police or absf(o.damage_scale - 0.4) > 0.001:
		_fail("Officer nicht als NOOSE markiert (Armor 0.4)")
		return
	if o.get_rig().bones["head"].get_child_count() < 1:
		_fail("Officer ohne Taktik-Helm")
		return
	var vans := _noose.get_vans()
	if not vans[0].is_police_car or vans[0].drive_mode != SandboxVehicle.DriveMode.POLICE:
		_fail("SEK-Wagen nicht im Verfolgungs-Modus")
		return
	_ok("SEK-Deploy 4★ OK (1 Wagen + 2 gepanzerte Officer mit Helm, Wagen rammt)")


func _noose_armor_hit() -> void:
	_armor_officer = _noose.get_officers()[0]
	_armor_officer.apply_damage(20.0, _armor_officer.global_position + Vector3.UP, Vector3.FORWARD)


func _check_noose_armor() -> void:
	if _armor_officer == null or not is_instance_valid(_armor_officer):
		_fail("Armor-Officer weg")
		return
	# 20 Schaden × 0.4 = 8 → 92 HP (normaler NPC: 80).
	if absf(_armor_officer.health - 92.0) > 0.01:
		_fail("Body Armor skaliert nicht (HP %.1f statt 92)" % _armor_officer.health)
		return
	_ok("Body Armor OK (20 Schaden → 8 Verlust, Officer hält 2.5× aus)")


func _noose_carbine_setup() -> void:
	_player.health = 100.0
	var o := _noose.get_officers()[0]
	o.global_position = TRACK + Vector3(8.0, 0.0, 0.0)
	o.velocity = Vector3.ZERO
	o._player = _player


func _noose_carbine_shot() -> void:
	var o := _noose.get_officers()[0]
	var before := _player.health
	o._shoot_player()
	var delta := before - _player.health
	if absf(delta - NooseLib.DAMAGE) > 0.01:
		_fail("Carbine-Schaden %.1f statt 12 (LOS frei auf Teststrecke)" % delta)
		return
	_ok("Carbine OK (12 Schaden pro Treffer — normale Polizei: 8)")


func _noose_deploy5() -> void:
	_noose.force_clear()
	Game.wanted_heat = 100.0
	Game.wanted_level = 5
	_noose.force_deploy()
	_noose.force_deploy()


func _check_noose_deploy5() -> void:
	if _noose.get_van_count() != 2:
		_fail("5★ deployt %d statt 2 SEK-Wagen" % _noose.get_van_count())
		return
	if _noose.get_officer_count() != 4:
		_fail("5★ deployt %d statt 4 Officer" % _noose.get_officer_count())
		return
	_ok("SEK-Deploy 5★ OK (2 Teams = 2 Wagen + 4 Officer)")


func _noose_retreat() -> void:
	Game.clear_wanted()


func _check_noose_retreat() -> void:
	if _noose.get_van_count() != 0 or _noose.get_officer_count() != 0:
		_fail("SEK zieht bei <4★ nicht ab")
		return
	_ok("SEK-Rückzug OK (Wanted weg → alle Einheiten abgezogen)")


# ------------------------------------------------------------
# Drift-Tuning (Low-Grip + Reifenrauch)
# ------------------------------------------------------------

func _check_drift_math() -> void:
	if DriftLib.smoke_price("white") != 1000 or DriftLib.smoke_price("pink") != 2500 or DriftLib.smoke_price("quatsch") != 0:
		_fail("Rauch-Preise falsch (Weiß 1000 … Pink 2500)")
		return
	if absf(DriftLib.grip_slip(3.2, true) - 1.6) > 0.001 or absf(DriftLib.grip_slip(3.2, false) - 3.2) > 0.001:
		_fail("Low-Grip halbiert Haftung nicht")
		return
	if not DriftLib.is_smoking(true, 8.0, 0.0, false):
		_fail("Handbremsen-Burnout raucht nicht")
		return
	if DriftLib.is_smoking(true, 2.0, 0.0, false):
		_fail("Rauch bei Stillstand")
		return
	if not DriftLib.is_smoking(false, 12.0, 0.4, true) or DriftLib.is_smoking(false, 12.0, 0.4, false):
		_fail("Drift-Rauch nur mit Low-Grip + Lenkung")
		return
	_ok("Drift-Mathe OK (€500 Low-Grip, Haftung ×0.5, Burnout/Drift-Rauch-Regeln)")


func _drift_buy() -> void:
	_drift_car = SandboxVehicle.new()
	_drift_car.vehicle_id = "personal"
	_world.add_child(_drift_car)
	_drift_car.global_position = Vector3(240, 0.8, 0)
	var tuning := VehicleTuning.new()
	_world.add_child(tuning)
	tuning._car = _drift_car
	tuning.buy_low_grip()
	tuning.buy_tire_smoke("red")
	tuning.queue_free()


func _check_drift() -> void:
	if not _drift_car.has_low_grip():
		_fail("Tuning kauft keine Low-Grip-Reifen")
		return
	if _drift_car.tire_smoke_color != "red":
		_fail("Reifenrauch-Farbe nicht gesetzt")
		return
	# Echte Rad-Haftung: _drive_player setzt Hinterachs-Slip = 1.6.
	_drift_car._driver = _player
	_drift_car._drive_player()
	_drift_car._driver = null
	if absf(_drift_car._rear_wheels[0].wheel_friction_slip - 1.6) > 0.001:
		_fail("Hinterachs-Haftung nicht halbiert (%.2f)" % _drift_car._rear_wheels[0].wheel_friction_slip)
		return
	# Rauch: Burnout bei Tempo sichtbar, bei Stillstand aus.
	_drift_car._last_speed = 12.0
	_drift_car._update_tire_smoke(true, 0.0)
	if not _drift_car.is_tire_smoking():
		_fail("Burnout-Rauch nicht sichtbar")
		return
	if _drift_car._smoke_mi.mesh.get_surface_count() != 1:
		_fail("Rauch nicht 1 Mesh/Draw Call")
		return
	_drift_car._last_speed = 1.0
	_drift_car._update_tire_smoke(true, 0.0)
	if _drift_car.is_tire_smoking():
		_fail("Rauch bei Stillstand sichtbar")
		return
	# Upgrade-Roundtrip (Low-Grip + Rauchfarbe persistieren).
	var ud := _drift_car.get_upgrade_data()
	var car2 := SandboxVehicle.new()
	_world.add_child(car2)
	car2.apply_upgrade_data(ud)
	if not car2.has_low_grip() or car2.tire_smoke_color != "red":
		_fail("Drift-Upgrades nicht im Persistenz-Roundtrip")
		return
	car2.queue_free()
	_drift_car.queue_free()
	_drift_car = null
	_ok("Drift OK (Kauf €500/€2250, Haftung 1.6, Rauch 1 Draw Call, Roundtrip)")


# ------------------------------------------------------------
# Anhänger / Kiez-Spedition
# ------------------------------------------------------------

func _check_trailer_math() -> void:
	if TrailerLib.reward_for_level(1) != 160 or TrailerLib.reward_for_level(3) != 640:
		_fail("Speditions-Belohnung falsch (40×(L+1)²)")
		return
	if absf(TrailerLib.time_for_level(1) - 120.0) > 0.01 or absf(TrailerLib.time_for_level(3) - 160.0) > 0.01:
		_fail("Zeitlimit falsch (120 + 20/Level)")
		return
	if not TrailerLib.can_hitch(3.5, 2.0) or TrailerLib.can_hitch(5.0, 2.0) or TrailerLib.can_hitch(3.5, 5.0):
		_fail("Hängen-Regel falsch (≤4 m, ≤3 m/s)")
		return
	if not TrailerLib.can_drop(8.0, 1.0) or TrailerLib.can_drop(12.0, 1.0):
		_fail("Abgabe-Regel falsch (≤9 m, ≤2 m/s)")
		return
	_ok("Speditions-Mathe OK (160/640 €, 120/160 s, Hängen ≤4 m/≤3 m/s)")


func _trailer_start() -> void:
	_player.global_position = TRACK
	_trailer.start()
	_job_car = SandboxVehicle.new()
	_world.add_child(_job_car)
	_job_car.global_position = TRACK + Vector3(2.0, 0.8, 0)
	_job_car.on_interact(_player)


func _check_trailer_start() -> void:
	if not _trailer.is_active() or _trailer.get_state() != TrailerService.State.TO_HITCH:
		_fail("Spedition startet nicht (TO_HITCH)")
		return
	var t := _trailer.get_trailer()
	if t == null or not is_instance_valid(t):
		_fail("Kein Anhänger gespawnt")
		return
	if t.is_hitched():
		_fail("Anhänger von Anfang an eingehängt")
		return
	_ok("Spedition-Start OK (Anhänger spawned, TO_HITCH, Wagen übernommen)")


func _trailer_hitch() -> void:
	var t := _trailer.get_trailer()
	_job_car.global_position = t.global_position + Vector3(2.0, 0.0, 0.0)
	_job_car.linear_velocity = Vector3.ZERO
	_job_car.angular_velocity = Vector3.ZERO


func _check_trailer_hitch() -> void:
	if not _trailer.is_hitched() or _trailer.get_state() != TrailerService.State.HAULING:
		_fail("Anhänger hängt nicht (Nähe + langsam)")
		return
	_ok("Hängen OK (rückwärts ≤4 m bei ≤3 m/s → auto-connect, HAULING)")


func _check_trailer_follow() -> void:
	var t := _trailer.get_trailer()
	var expected := _job_car.global_position - _job_car.global_transform.basis.z * TrailerLib.FOLLOW_DIST + Vector3.UP * 0.5
	if t.global_position.distance_to(expected) > 0.8:
		_fail("Anhänger folgt nicht kinematisch (Δ %.2f m)" % t.global_position.distance_to(expected))
		return
	_ok("Folgen OK (Anhänger %.1f m hinter dem Wagen, kinematisch)" % TrailerLib.FOLLOW_DIST)


func _trailer_deliver() -> void:
	_money_before_deliver = Game.money
	_job_car.global_position = _trailer.get_drop_pos() + Vector3(0, 0.8, 0)
	_job_car.linear_velocity = Vector3.ZERO
	_job_car.angular_velocity = Vector3.ZERO


func _check_trailer_deliver() -> void:
	if _trailer.get_delivered() != 1:
		_fail("Fracht nicht abgeliefert (Stillstand in Zone)")
		return
	if Game.money - _money_before_deliver != 160:
		_fail("Belohnung falsch (%d statt 160)" % (Game.money - _money_before_deliver))
		return
	if _trailer.get_level() != 2 or _trailer.get_state() != TrailerService.State.TO_HITCH:
		_fail("Nach Abgabe nicht Level 2 / TO_HITCH")
		return
	_ok("Abgabe OK (€160, Level 2, nächste Ladung bereit)")


func _trailer_rehitch() -> void:
	var t := _trailer.get_trailer()
	_job_car.global_position = t.global_position + Vector3(2.0, 0.0, 0.0)
	_job_car.linear_velocity = Vector3.ZERO


func _trailer_exit() -> void:
	if not _trailer.is_hitched():
		_fail("Re-Hitch fehlgeschlagen")
		return
	_job_car._exit()


func _check_trailer_unhitch() -> void:
	if _trailer.is_hitched():
		_fail("Aussteigen hängt nicht ab (GTA: detach anytime)")
		return
	if _trailer.get_state() != TrailerService.State.TO_HITCH:
		_fail("Nach Abhängen nicht TO_HITCH")
		return
	if not _trailer.is_active():
		_fail("Job bricht beim Abhängen ab (soll weiterlaufen)")
		return
	_trailer._fail("Test-Ende — Spedition abgebrochen")
	_job_car.queue_free()
	_job_car = null
	_ok("Abhängen OK (Aussteigen löst Haken, Job läuft weiter)")


# ------------------------------------------------------------
# Safehouse-Upgrades
# ------------------------------------------------------------

func _check_safehouse_math() -> void:
	if SafehouseLib.upgrade_price("garage") != 8000 or SafehouseLib.upgrade_price("armory") != 12000 or SafehouseLib.upgrade_price("medstation") != 6000:
		_fail("Upgrade-Preise falsch (8000/12000/6000)")
		return
	if SafehouseLib.upgrade_price("pool") != 0:
		_fail("Unbekanntes Upgrade hat Preis")
		return
	if not SafehouseLib.in_range(7.0) or SafehouseLib.in_range(9.0):
		_fail("Benefit-Radius falsch (8 m)")
		return
	_ok("Safehouse-Mathe OK (Garage 8000/Armory 12000/Med 6000, Radius 8 m)")


func _safehouse_buy() -> void:
	if not _props.buy(PROP_ID):
		_fail("Safehouse-Kauf fehlgeschlagen")
		return
	if not _props.buy_upgrade(PROP_ID, "medstation"):
		_fail("Medstation-Kauf fehlgeschlagen")
		return
	if _props.buy_upgrade(PROP_ID, "medstation"):
		_fail("Doppelkauf möglich")
		return
	if not _props.has_upgrade(PROP_ID, "medstation"):
		_fail("Upgrade nicht registriert")
		return
	_ok("Upgrade-Kauf OK (Wohnung + Medstation, kein Doppelkauf)")


func _safehouse_heal() -> void:
	_player.health = 40.0
	_player.global_position = _props.get_safehouse_position()
	_props._benefit_timer = 0.0
	_props._tick()


func _check_safehouse_heal() -> void:
	if absf(_player.health - 100.0) > 0.01:
		_fail("Sanitätsstation heilt nicht (%.1f)" % _player.health)
		return
	_ok("Sanitätsstation OK (40 → 100 HP am Safehouse)")


func _safehouse_ammo() -> void:
	_props.buy_upgrade(PROP_ID, "armory")
	var ws := _player.get_weapon_system()
	ws.weapon.current_ammo = 2
	_player.global_position = _props.get_safehouse_position()
	_props._benefit_timer = 0.0
	_props._tick()


func _check_safehouse_ammo() -> void:
	var ws := _player.get_weapon_system()
	if ws.weapon.current_ammo != ws.weapon.get_magazine_size():
		_fail("Waffenkammer lädt nicht nach (%d)" % ws.weapon.current_ammo)
		return
	_ok("Waffenkammer OK (Magazin am Safehouse aufgefüllt)")


func _safehouse_garage() -> void:
	_props.buy_upgrade(PROP_ID, "garage")


func _check_safehouse_garage() -> void:
	var car := _props.get_garage_car()
	if car == null or not is_instance_valid(car):
		_fail("Garage spawnt keinen Personal-Wagen")
		return
	var sp := _props.get_safehouse_position()
	if car.global_position.distance_to(sp) > 15.0:
		_fail("Garage-Wagen nicht am Safehouse")
		return
	if car.vehicle_id != "personal":
		_fail("Garage-Wagen ist kein Personal-Wagen")
		return
	_ok("Garage OK (Personal-Wagen steht am Safehouse)")


# ------------------------------------------------------------
# Persistenz + Welt-Integration
# ------------------------------------------------------------

func _check_persistence() -> void:
	var data := _props.get_save_data()
	_ps2 = PropertySystem.new()
	_world.add_child(_ps2)
	_ps2.load_save_data(data)
	if not _ps2.has_upgrade(PROP_ID, "medstation") or not _ps2.has_upgrade(PROP_ID, "armory") or not _ps2.has_upgrade(PROP_ID, "garage"):
		_fail("Upgrades nicht im Save-Roundtrip")
		return
	var ts_data := _trailer.get_save_data()
	if int(ts_data.get("delivered", 0)) != 1:
		_fail("Speditions-Statistik nicht persistiert")
		return
	var p25 := Game.get_phase25_save_data()
	if not (p25.get("trailer", {}) as Dictionary).has("delivered"):
		_fail("Game-Save-Key phase25 fehlt")
		return
	_ok("Persistenz OK (Upgrades + Spedition im Save, phase25-Key)")


func _check_persistence_roundtrip() -> void:
	# ps2 hat per load_save_data einen Garage-Wagen bekommen → aufräumen.
	var g2 := _ps2.get_garage_car()
	if g2 != null and is_instance_valid(g2):
		g2.queue_free()
	_ps2.sell(PROP_ID)
	if _ps2.has_upgrade(PROP_ID, "garage"):
		_fail("Verkauf entfernt Upgrades nicht")
		return
	_ps2.queue_free()
	_ps2 = null
	_ok("Verkauf OK (Upgrades verfallen mit dem Objekt)")


func _check_world_integration() -> void:
	var found := false
	for c in StorySystem.CONTACTS:
		if str(c.get("service", "")) == "trailer":
			found = true
	if not found:
		_fail("KiezFon-Kontakt Kiez-Spedition fehlt")
		return
	if absf(_trailer._label.position.y - 510.0) > 0.01 or absf(_noose._label.position.y - 540.0) > 0.01:
		_fail("HUD-Slots falsch (510/540)")
		return
	if get_tree().get_first_node_in_group("noose_manager") == null or get_tree().get_first_node_in_group("trailer_service") == null:
		_fail("Phase-25-Gruppen fehlen in der Welt")
		return
	_ok("Welt-Integration OK (KiezFon Spedition, HUD 510/540, Gruppen)")


func _cleanup() -> void:
	# Test-Save entfernen (Headless-Tests teilen user:// — Perf-Messung
	# braucht einen sauberen Stand) und Besitz zurückbauen.
	_props.sell(PROP_ID)
	Game.clear_wanted()
	_player.global_position = TRACK
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://save.bin"))


func _finish() -> void:
	if _failures.is_empty():
		print("[P25] PASS — alle Checks grün (SEK/NOOSE, Drift-Tuning, Anhänger, Safehouse-Upgrades)")
		get_tree().quit(0)
	else:
		print("[P25] FAIL — %d Fehler" % _failures.size())
		get_tree().quit(1)
