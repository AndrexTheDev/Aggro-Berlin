extends Node
## ============================================================
## Phase-26-Headless-Test: Wasser & Zuflucht — SEK-Tränengas
## (Wolke auf Deckung, DoT, Ablauf), Neon-Unterboden + Felgen
## (Kit/Farbe, Stile, Roundtrip), Boots-Spedition (Trailer+Boot,
## Launch/Aufladen/Depot, GTA-6-Besteig-Regel) und Safehouse-
## Innenräume (Bett speichert+6 h, Fahndungs-Block, Waffenschrank).
## Start: godot --headless --path . res://tests/phase26_test.tscn
## ============================================================

var _frames: int = 0
var _world: Node = null
var _player: PlayerController = null
var _noose: NooseManager = null
var _haul: BoatHaulService = null
var _props: PropertySystem = null
var _chrome_car: SandboxVehicle = null
var _job_car: SandboxVehicle = null
var _ps2: PropertySystem = null
var _failures: Array[String] = []
var _money_before_deliver: int = 0
var _hours_before_sleep: float = 0.0

const PROP_ID := "prop_wohnung_prenzlberg"
const TRACK := Vector3(220, 1.0, 0)
const SHORE := Vector3(520, 1.0, 314)   # Reederei Treptow, Depotzone


func _ready() -> void:
	print("[P26] Lade Open World …")
	_world = load("res://scenes/world/world.tscn").instantiate()
	add_child(_world)


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P26] FAIL: ", msg)


func _ok(msg: String) -> void:
	print("[P26] ", msg)


func _process(_delta: float) -> void:
	_frames += 1
	match _frames:
		20: _setup()
		30: _check_gas_math()
		40: _gas_throw()
		50: _gas_damage()
		60: _gas_max()
		70: _gas_expire()
		75: _check_gas_expire()
		80: _gas_cleanup()
		90: _check_chrome_math()
		100: _chrome_buy()
		110: _check_chrome()
		160: _check_boat_math()
		170: _boat_start()
		180: _check_boat_start()
		190: _boat_hitch()
		200: _check_boat_hitch()
		210: _boat_launch_setup()
		220: _check_boat_launch()
		230: _boat_reload_setup()
		240: _check_boat_reload()
		250: _boat_deliver_setup()
		260: _check_boat_deliver()
		270: _boat_exit()
		280: _check_boat_exit()
		290: _check_interior_math()
		300: _interior_buy()
		305: _check_interior()
		310: _bed_sleep()
		315: _check_bed_sleep()
		320: _bed_wanted()
		325: _check_bed_wanted()
		330: _locker_refill()
		335: _check_locker()
		340: _check_persistence()
		350: _check_persistence_roundtrip()
		360: _check_world_integration()
		370: _cleanup()
		380: _finish()


func _setup() -> void:
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	_noose = get_tree().get_first_node_in_group("noose_manager") as NooseManager
	_haul = get_tree().get_first_node_in_group("boat_haul_service") as BoatHaulService
	_props = get_tree().get_first_node_in_group("property_system") as PropertySystem
	if _player == null or _noose == null or _haul == null or _props == null:
		_fail("Spieler/Phase-26-Systeme fehlen")
		return
	Game.money = 200000
	Game.clear_wanted()
	_player.global_position = TRACK
	_player.health = 100.0
	_ok("Spieler + NooseManager/BoatHaulService/PropertySystem bereit")


# ------------------------------------------------------------
# Tränengas
# ------------------------------------------------------------

func _check_gas_math() -> void:
	if not TearGasLib.should_throw(15.0, true, 0.0):
		_fail("Wurf bei Deckung + 15 m + Cooldown 0 fehlt")
		return
	if TearGasLib.should_throw(25.0, true, 0.0) or TearGasLib.should_throw(15.0, false, 0.0) or TearGasLib.should_throw(15.0, true, 3.0):
		_fail("Wurf-Bedingungen zu lax (20 m / Deckung / Cooldown)")
		return
	if TearGasLib.cloud_active(0.3) or not TearGasLib.cloud_active(1.0) or TearGasLib.cloud_active(7.0):
		_fail("Wolken-Fenster falsch (0.5 s Zünder + 6 s Leben)")
		return
	if not TearGasLib.in_cloud(3.0) or TearGasLib.in_cloud(5.0):
		_fail("Wolken-Radius falsch (4 m)")
		return
	_ok("Gas-Mathe OK (≤20 m + Deckung + 8 s Cooldown, Zünder 0.5 s, Radius 4 m, Leben 6 s)")


func _gas_throw() -> void:
	_player.health = 100.0
	_noose.throw_gas(_player.global_position)


func _gas_damage() -> void:
	if _noose.get_cloud_count() != 1:
		_fail("Wolke nicht gespawnt")
		return
	var cloud: SandboxGasCloud = _noose._clouds[0]
	cloud.force_tick()
	if absf(_player.health - 97.0) > 0.01:
		_fail("Gas-DoT falsch (%.1f statt 97)" % _player.health)
		return
	if not cloud._mi.visible:
		_fail("Wolke nach Zünder nicht sichtbar")
		return
	_ok("Gas-Wolke OK (Zünder, 3 Schaden/Takt, 1 Mesh sichtbar)")


func _gas_max() -> void:
	_noose.throw_gas(_player.global_position)
	_noose.throw_gas(_player.global_position)
	if _noose.get_cloud_count() != TearGasLib.MAX_CLOUDS:
		_fail("Max-2-Wolken-Limit greift nicht (%d)" % _noose.get_cloud_count())
		return
	_ok("Gas-Limit OK (max 2 Wolken, älteste fliegt raus)")


func _gas_expire() -> void:
	for c in _noose._clouds:
		if is_instance_valid(c):
			c.age = TearGasLib.total_life() + 0.1


func _check_gas_expire() -> void:
	if _noose.get_cloud_count() != 0:
		_fail("Wolken laufen nicht ab")
		return
	_ok("Gas-Ablauf OK (Wolken dissipieren nach Zünder + Leben)")


func _gas_cleanup() -> void:
	_noose.force_clear()
	_player.health = 100.0


# ------------------------------------------------------------
# Neon + Felgen
# ------------------------------------------------------------

func _check_chrome_math() -> void:
	if NeonLib.neon_price(false, "blue") != 2150 or NeonLib.neon_price(true, "blue") != 650 or NeonLib.neon_price(false, "quatsch") != 0:
		_fail("Neon-Preise falsch (Kit 1500 + Farbe 650)")
		return
	if WheelLib.style_price("sport") != 800 or WheelLib.style_price("chrome") != 1200 or WheelLib.style_price("offroad") != 1000 or WheelLib.style_price("lowrider") != 900 or WheelLib.style_price("stock") != 0:
		_fail("Felgen-Preise falsch")
		return
	if absf(float(WheelLib.style_by_id("offroad")["radius"]) - 0.42) > 0.001:
		_fail("Offroad-Radius falsch (0.42)")
		return
	_ok("Chrom-Mathe OK (Neon Kit+Farbe 2150/650, Felgen 800–1200, Offroad 0.42)")


func _chrome_buy() -> void:
	_chrome_car = SandboxVehicle.new()
	_chrome_car.vehicle_id = "personal"
	_world.add_child(_chrome_car)
	_chrome_car.global_position = Vector3(240, 0.8, 0)
	var tuning := VehicleTuning.new()
	_world.add_child(tuning)
	tuning._car = _chrome_car
	tuning.buy_neon("purple")
	tuning.buy_wheels("offroad")
	tuning.queue_free()


func _check_chrome() -> void:
	if not _chrome_car.has_neon() or _chrome_car.neon_color_id != "purple":
		_fail("Neon nicht installiert/sichtbar")
		return
	if _chrome_car._neon_mi.mesh.get_surface_count() != 1:
		_fail("Neon nicht 1 Draw Call")
		return
	if _chrome_car.wheel_style != "offroad" or absf(_chrome_car._wheels[0].wheel_radius - 0.42) > 0.001:
		_fail("Felgen-Stil nicht angewandt (Radius 0.42)")
		return
	if _chrome_car._wheel_vis[0].material_override != WheelLib.material_for("offroad"):
		_fail("Felgen-Material nicht geteilt")
		return
	var ud := _chrome_car.get_upgrade_data()
	var car2 := SandboxVehicle.new()
	_world.add_child(car2)
	car2.apply_upgrade_data(ud)
	if not car2.has_neon() or car2.wheel_style != "offroad":
		_fail("Neon/Felgen nicht im Persistenz-Roundtrip")
		return
	car2.queue_free()
	_chrome_car.queue_free()
	_chrome_car = null
	_ok("Chrom OK (Neon lila 1 Draw Call, Offroad-Felgen, Roundtrip)")


# ------------------------------------------------------------
# Boots-Spedition
# ------------------------------------------------------------

func _check_boat_math() -> void:
	if BoatTrailerLib.reward_for_level(1) != 240 or BoatTrailerLib.reward_for_level(3) != 960:
		_fail("Belohnung falsch (60×(L+1)²)")
		return
	if absf(BoatTrailerLib.time_for_level(1) - 150.0) > 0.01 or absf(BoatTrailerLib.time_for_level(3) - 200.0) > 0.01:
		_fail("Zeitlimit falsch (150+25/Level)")
		return
	if not BoatTrailerLib.can_launch(12.0, 1.0) or BoatTrailerLib.can_launch(16.0, 1.0) or BoatTrailerLib.can_launch(12.0, 4.0):
		_fail("Launch-Regel falsch (≤14 m, ≤2 m/s)")
		return
	if not BoatTrailerLib.can_load(6.0, 1.0) or BoatTrailerLib.can_load(9.0, 1.0):
		_fail("Auflade-Regel falsch (≤7 m, ≤2 m/s)")
		return
	var depot := BoatTrailerLib.depot_pos()
	if depot.distance_to(Vector3(520, 0, 314)) > 12.0:
		_fail("Depot nicht vor der Reederei Treptow")
		return
	_ok("Boots-Mathe OK (240/960 €, Launch 14/2, Laden 7/2, Depot Treptow)")


func _boat_start() -> void:
	_player.global_position = SHORE
	_haul.start()
	_job_car = SandboxVehicle.new()
	_world.add_child(_job_car)
	_job_car.global_position = SHORE + Vector3(2.0, 0.8, 0)
	_job_car.on_interact(_player)


func _check_boat_start() -> void:
	if not _haul.is_active() or _haul.get_state() != BoatHaulService.State.TO_HITCH:
		_fail("Boots-Spedition startet nicht")
		return
	var t := _haul.get_trailer()
	var b := _haul.get_boat()
	if t == null or b == null or not is_instance_valid(t) or not is_instance_valid(b):
		_fail("Trailer/Boot fehlen")
		return
	if not b.freeze or not _haul.is_loaded():
		_fail("Boot sitzt nicht eingefroren auf dem Trailer")
		return
	# GTA-6-Regel: Boot auf Trailer nicht besteigbar.
	b.on_interact(_player)
	if b.has_driver():
		_fail("Boot auf Trailer besteigbar (GTA-6-Regel verletzt)")
		return
	_ok("Boots-Start OK (Trailer+Boot gespawnt, Boot eingefroren, Besteigen blockiert)")


func _boat_hitch() -> void:
	var t := _haul.get_trailer()
	_job_car.global_position = t.global_position + Vector3(2.0, 0.0, 0.0)
	_job_car.linear_velocity = Vector3.ZERO
	_job_car.angular_velocity = Vector3.ZERO


func _check_boat_hitch() -> void:
	if not _haul.get_trailer().is_hitched():
		_fail("Trailer hängt nicht")
		return
	if _haul.get_state() != BoatHaulService.State.TO_WATER:
		_fail("Nach Hängen nicht TO_WATER")
		return
	_ok("Hängen OK (≤4 m/≤3 m/s → auto-connect, TO_WATER)")


func _boat_launch_setup() -> void:
	_job_car.global_position = _haul.get_launch_pos() + Vector3(6.0, 0.8, 0.0)
	_job_car.linear_velocity = Vector3.ZERO
	_job_car.angular_velocity = Vector3.ZERO


func _check_boat_launch() -> void:
	if _haul.get_state() != BoatHaulService.State.LAUNCHED:
		_fail("Launch nicht ausgelöst (Trailer an Wasserzone + Stillstand)")
		return
	var b := _haul.get_boat()
	if b.freeze or _haul.is_loaded():
		_fail("Boot nach Launch nicht frei")
		return
	var lp := _haul.get_launch_pos()
	if Vector2(b.global_position.x - lp.x, b.global_position.z - lp.z).length() > 4.0:
		_fail("Boot nicht an der Launchzone")
		return
	_ok("Launch OK (Boot zu Wasser gelassen, frei schwimmend, GTA-6-Rampe)")


func _boat_reload_setup() -> void:
	var b := _haul.get_boat()
	var t := _haul.get_trailer()
	b.global_position = t.global_position + Vector3(3.0, 0.5, 0.0)
	b.linear_velocity = Vector3.ZERO
	b.angular_velocity = Vector3.ZERO


func _check_boat_reload() -> void:
	if _haul.get_state() != BoatHaulService.State.TO_DEPOT or not _haul.is_loaded():
		_fail("Boot nicht aufgeladen (≤7 m/≤2 m/s am Trailer)")
		return
	if not _haul.get_boat().freeze:
		_fail("Boot nach Aufladen nicht eingefroren")
		return
	_ok("Aufladen OK (Zwei-Wege-System: Boot zurück auf Trailer, TO_DEPOT)")


func _boat_deliver_setup() -> void:
	_money_before_deliver = Game.money
	_job_car.global_position = BoatTrailerLib.depot_pos() + Vector3(0, 0.8, 0)
	_job_car.linear_velocity = Vector3.ZERO
	_job_car.angular_velocity = Vector3.ZERO


func _check_boat_deliver() -> void:
	if _haul.get_delivered() != 1:
		_fail("Boot nicht abgeliefert")
		return
	if Game.money - _money_before_deliver != 240:
		_fail("Belohnung falsch (%d statt 240)" % (Game.money - _money_before_deliver))
		return
	if _haul.get_level() != 2 or _haul.get_state() != BoatHaulService.State.TO_HITCH:
		_fail("Nach Abgabe nicht Level 2 / TO_HITCH")
		return
	_ok("Depot-Abgabe OK (€240, Level 2, neues Paar bereit)")


func _boat_exit() -> void:
	_job_car._exit()


func _check_boat_exit() -> void:
	if _haul.get_trailer().is_hitched():
		_fail("Aussteigen hängt nicht ab")
		return
	if not _haul.is_active():
		_fail("Job bricht beim Aussteigen ab (soll weiterlaufen)")
		return
	_haul._fail("Test-Ende — Boots-Spedition abgebrochen")
	_job_car.queue_free()
	_job_car = null
	_ok("Abhängen OK (Aussteigen löst Haken, Job läuft weiter)")


# ------------------------------------------------------------
# Safehouse-Innenraum
# ------------------------------------------------------------

func _check_interior_math() -> void:
	if absf(SafehouseLib.BED_SLEEP_HOURS - 6.0) > 0.01:
		_fail("Bett-Schlaf nicht 6 h (GTA Michael)")
		return
	var p := BerlinPOI.by_id(PROP_ID)
	var bed := SafehouseLib.bed_pos(p)
	var locker := SafehouseLib.locker_pos(p)
	var pos: Vector3 = p["pos"]
	var size: Vector3 = p["size"]
	if absf(bed.x - pos.x) > size.x * 0.5 or absf(bed.z - pos.z) > size.z * 0.5:
		_fail("Bett außerhalb des Innenraums")
		return
	if absf(locker.x - pos.x) > size.x * 0.5 or absf(locker.z - pos.z) > size.z * 0.5:
		_fail("Schrank außerhalb des Innenraums")
		return
	_ok("Innenraum-Mathe OK (Bett 6 h, Bett/Schrank im Gebäude)")


func _interior_buy() -> void:
	if not _props.buy(PROP_ID):
		_fail("Safehouse-Kauf fehlgeschlagen")


func _check_interior() -> void:
	var it := _props.get_interior()
	if it == null or not is_instance_valid(it):
		_fail("Innenraum nicht möbliert")
		return
	if _find_spot(it, "bed") == null or _find_spot(it, "locker") == null:
		_fail("Bett-/Schrank-Spots fehlen")
		return
	_ok("Innenraum OK (Bett + Waffenschrank im begehbaren POI-Raum)")


func _find_spot(it: SafehouseInterior, kind: String) -> SafehouseSpot:
	for ch in it.get_children():
		if ch is SafehouseSpot and (ch as SafehouseSpot).kind == kind:
			return ch
	return null


func _bed_sleep() -> void:
	_player.health = 40.0
	Game.clear_wanted()
	var dn := get_tree().get_first_node_in_group("day_night")
	_hours_before_sleep = float(dn.call("get_total_hours"))
	var spot := _find_spot(_props.get_interior(), "bed")
	spot.on_interact(_player)


func _check_bed_sleep() -> void:
	if absf(_player.health - 100.0) > 0.01:
		_fail("Bett heilt nicht (%.1f)" % _player.health)
		return
	var dn := get_tree().get_first_node_in_group("day_night")
	var dh := float(dn.call("get_total_hours")) - _hours_before_sleep
	if dh < 5.9 or dh > 6.3:
		_fail("Bett spult nicht 6 h vor (Δ %.2f)" % dh)
		return
	if not FileAccess.file_exists("user://save.bin"):
		_fail("Bett speichert nicht")
		return
	_ok("Bett OK (40→100 HP, +6 h echte Zeit, Spielstand gespeichert)")


func _bed_wanted() -> void:
	Game.wanted_heat = 30.0
	Game.wanted_level = 1
	_player.health = 55.0
	var dn := get_tree().get_first_node_in_group("day_night")
	_hours_before_sleep = float(dn.call("get_total_hours"))
	var spot := _find_spot(_props.get_interior(), "bed")
	spot.on_interact(_player)


func _check_bed_wanted() -> void:
	if absf(_player.health - 55.0) > 0.01:
		_fail("Bett bei Fahndung nicht blockiert (heilt trotzdem)")
		return
	var dn := get_tree().get_first_node_in_group("day_night")
	var dh := float(dn.call("get_total_hours")) - _hours_before_sleep
	if dh > 0.3:
		_fail("Bett bei Fahndung spult Zeit vor")
		return
	Game.clear_wanted()
	_ok("Fahndungs-Block OK (bei Wanted kein Schlaf — GTA-Regel)")


func _locker_refill() -> void:
	var ws := _player.get_weapon_system()
	ws.weapon.current_ammo = 2
	var spot := _find_spot(_props.get_interior(), "locker")
	spot.on_interact(_player)


func _check_locker() -> void:
	var ws := _player.get_weapon_system()
	if ws.weapon.current_ammo != ws.weapon.get_magazine_size():
		_fail("Waffenschrank lädt nicht nach (%d)" % ws.weapon.current_ammo)
		return
	_ok("Waffenschrank OK (Magazin aufgefüllt)")


# ------------------------------------------------------------
# Persistenz + Welt-Integration
# ------------------------------------------------------------

func _check_persistence() -> void:
	var p26 := Game.get_phase26_save_data()
	var bh: Dictionary = p26.get("boat_haul", {})
	if int(bh.get("delivered", 0)) != 1:
		_fail("phase26-Key/Boots-Statistik fehlt")
		return
	var data := _props.get_save_data()
	_ps2 = PropertySystem.new()
	_world.add_child(_ps2)
	_ps2.load_save_data(data)
	_ok("Persistenz OK (phase26-Key, Besitz-Save geladen)")


func _check_persistence_roundtrip() -> void:
	var it2 := _ps2.get_interior()
	if it2 == null or not is_instance_valid(it2):
		_fail("Innenraum nicht aus Save wiederhergestellt")
		return
	_ps2.sell(PROP_ID)
	if _ps2.get_interior() != null:
		_fail("Verkauf räumt Innenraum nicht ab")
		return
	_ps2.queue_free()
	_ps2 = null
	_ok("Innenraum-Roundtrip OK (Save → Möbel wieder da, Verkauf räumt ab)")


func _check_world_integration() -> void:
	var found := false
	for c in StorySystem.CONTACTS:
		if str(c.get("service", "")) == "boat_haul":
			found = true
	if not found:
		_fail("KiezFon-Kontakt Boots-Spedition fehlt")
		return
	if absf(_haul._label.position.y - 570.0) > 0.01:
		_fail("HUD-Slot 570 falsch")
		return
	if get_tree().get_first_node_in_group("boat_haul_service") == null:
		_fail("boat_haul_service-Gruppe fehlt")
		return
	_ok("Welt-Integration OK (KiezFon Boots-Spedition, HUD 570, Gruppe)")


func _cleanup() -> void:
	_props.sell(PROP_ID)
	Game.clear_wanted()
	_player.global_position = TRACK
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://save.bin"))


func _finish() -> void:
	if _failures.is_empty():
		print("[P26] PASS — alle Checks grün (Tränengas, Neon/Felgen, Boots-Spedition, Safehouse-Innenraum)")
		get_tree().quit(0)
	else:
		print("[P26] FAIL — %d Fehler" % _failures.size())
		get_tree().quit(1)
