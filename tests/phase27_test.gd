extends Node
## ============================================================
## Phase-27-Headless-Test: Gesetz & Scheinwerfer — Verhaftung/
## Busted (Fuß 1–2★ + Stillstand, Auto 60 s + Stillstand, Cop-
## Treffer-Reset, Kaution/Munition/Revier), Xenon + Kennzeichen
## (Emissive/Label3D, Sanitize, Roundtrip), Kleiderschrank/TV
## (Outfit-Material, 1 h) und Feuerwehr-Drehleiter (Reichweite).
## Start: godot --headless --path . res://tests/phase27_test.tscn
## ============================================================

var _frames: int = 0
var _world: Node = null
var _player: PlayerController = null
var _arrest: ArrestService = null
var _props: PropertySystem = null
var _fire: FireService = null
var _cop: NpcAI = null
var _car: SandboxVehicle = null
var _police_car: SandboxVehicle = null
var _test_fire: SandboxFire = null
var _failures: Array[String] = []
var _money_before: int = 0
var _hours_before: float = 0.0

const PROP_ID := "prop_wohnung_prenzlberg"
const TRACK := Vector3(220, 1.0, 0)
const STATION_MITTE := Vector3(-180, 1.0, 190)   # nächste Wache zur Teststrecke


func _ready() -> void:
	print("[P27] Lade Open World …")
	_world = load("res://scenes/world/world.tscn").instantiate()
	add_child(_world)


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P27] FAIL: ", msg)


func _ok(msg: String) -> void:
	print("[P27] ", msg)


func _process(_delta: float) -> void:
	_frames += 1
	match _frames:
		20: _setup()
		30: _check_arrest_math()
		40: _check_xenon_plate_math()
		50: _check_ladder_outfit_math()
		60: _foot_setup()
		80: _cop_hurt()
		85: _check_cop_hurt_reset()
		300: _check_foot_arrest()
		310: _car_setup()
		530: _check_car_arrest()
		540: _xenon_plate_buy()
		550: _check_xenon_plate()
		560: _outfit_setup()
		570: _check_outfit()
		580: _tv_watch()
		585: _check_tv()
		590: _check_persistence()
		600: _ladder_setup()
		640: _check_ladder_blocked()
		650: _ladder_raise()
		760: _check_ladder_success()
		770: _check_world()
		780: _finish()


func _setup() -> void:
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	_arrest = get_tree().get_first_node_in_group("arrest_service") as ArrestService
	_props = get_tree().get_first_node_in_group("property_system") as PropertySystem
	_fire = get_tree().get_first_node_in_group("fire_service") as FireService
	if _player == null or _arrest == null or _props == null or _fire == null:
		_fail("Spieler/Phase-27-Systeme fehlen")
		return
	Game.money = 200000
	Game.clear_wanted()
	_player.global_position = TRACK
	_player.health = 100.0
	_ok("Spieler + ArrestService/PropertySystem/FireService bereit")


# ------------------------------------------------------------
# Verhaftung — Mathe
# ------------------------------------------------------------

func _check_arrest_math() -> void:
	if not ArrestLib.can_arrest_foot(1, 2.5, 0.0) or not ArrestLib.can_arrest_foot(2, 3.0, 0.5):
		_fail("Fuß-Verhaftung bei 1–2★ + nah + Stillstand fehlt")
		return
	if ArrestLib.can_arrest_foot(3, 2.5, 0.0) or ArrestLib.can_arrest_foot(1, 4.0, 0.0) or ArrestLib.can_arrest_foot(1, 2.5, 2.0) or ArrestLib.can_arrest_foot(0, 2.5, 0.0):
		_fail("Fuß-Bedingungen zu lax (≥3★ / >3 m / Bewegung / 0★)")
		return
	if not ArrestLib.can_arrest_car(2, 60.0, 9.0, 0.5):
		_fail("Auto-Verhaftung bei 60 s + nah + Stillstand fehlt")
		return
	if ArrestLib.can_arrest_car(2, 59.0, 9.0, 0.0) or ArrestLib.can_arrest_car(2, 60.0, 11.0, 0.0) or ArrestLib.can_arrest_car(2, 60.0, 9.0, 2.0):
		_fail("Auto-Bedingungen zu lax (<60 s / >10 m / Bewegung)")
		return
	if ArrestLib.fine_for(2, 1000) != 200 or ArrestLib.fine_for(3, 150) != 150:
		_fail("Kaution falsch (100×Level, gedeckelt auf Konto)")
		return
	var st := ArrestLib.nearest_station(TRACK)
	if st.distance_to(STATION_MITTE) > 0.5:
		_fail("Nächstes Revier falsch (erwartet Mitte-Tür, bekam %s)" % str(st))
		return
	_ok("Arrest-Mathe OK (Fuß 1–2★/3 m, Auto 60 s/10 m, Kaution 100×L, Revier Mitte)")


func _check_xenon_plate_math() -> void:
	if XenonLib.price("blue") != 650 or XenonLib.price("unbekannt") != 0:
		_fail("Xenon-Preis falsch (650 / unbekannt 0)")
		return
	if XenonLib.color("blue") != NeonLib.neon_color("blue"):
		_fail("Xenon-Farbe nicht mit Neon geteilt")
		return
	if PlateLib.sanitize("b-ag!2600xyz") != "BAG2600X":
		_fail("Sanitize falsch (Sonderzeichen raus, max 8, Großbuchstaben): %s" % PlateLib.sanitize("b-ag!2600xyz"))
		return
	if PlateLib.sanitize("   ") != "" or PlateLib.is_valid("!!!") or not PlateLib.is_valid("ag 2600"):
		_fail("Sanitize/Valid leerer/ungültiger Text falsch")
		return
	_ok("Xenon/Plate-Mathe OK (€650 = Neon-Farben, 8 Zeichen A–Z/0–9/Space)")


func _check_ladder_outfit_math() -> void:
	if absf(LadderLib.spray_height(0) - 1.5) > 0.001 or absf(LadderLib.spray_height(3) - 9.0) > 0.001:
		_fail("Leiter-Höhe falsch (1.5 / 9.0)")
		return
	if absf(LadderLib.spray_range(0) - 20.0) > 0.001 or absf(LadderLib.spray_range(1) - 24.0) > 0.001 or absf(LadderLib.spray_range(3) - 32.0) > 0.001:
		_fail("Leiter-Reichweite falsch (20/24/32)")
		return
	if LadderLib.next_level(3) != 0 or LadderLib.next_level(0) != 1:
		_fail("Leiter-Stufenzyklus falsch (3→0, 0→1)")
		return
	if OutfitLib.next_outfit_id("") != "kiez_blau" or OutfitLib.next_outfit_id("neon_gruen") != "":
		_fail("Outfit-Zyklus falsch (Standard→blau, grün→Standard)")
		return
	if OutfitLib.material_for("") != null or OutfitLib.material_for("kiez_blau") == null:
		_fail("Outfit-Material falsch (Standard null, Look gesetzt)")
		return
	if OutfitLib.material_for("kiez_blau") != OutfitLib.material_for("kiez_blau"):
		_fail("Outfit-Material nicht geteilt (Cache)")
		return
	_ok("Leiter/Outfit-Mathe OK (1.5+2.5/Stufe, 20+4/Stufe, 4 Looks geteilt)")


# ------------------------------------------------------------
# Verhaftung — zu Fuß
# ------------------------------------------------------------

func _foot_setup() -> void:
	_player.global_position = TRACK
	_player.velocity = Vector3.ZERO
	_player.health = 100.0
	var ws := _player.get_weapon_system()
	ws.equip(ModuleLibrary.build_default_pistol())
	_cop = NpcAI.new()
	_cop.is_police = true
	_world.add_child(_cop)
	_cop.global_position = TRACK + Vector3(2.0, 0.1, 0)
	_cop.state = NpcAI.State.ANGRIFF
	Game.add_crime(25.0)   # Level 1
	_money_before = Game.money
	_ok("Fuß-Setup: Officer 2 m, 1★, Pistole geladen")


func _cop_hurt() -> void:
	# GTA "without hurting any cop": Treffer wirft die Verfolgungsuhr zurück.
	_cop.apply_damage(5.0, _cop.global_position + Vector3.UP, Vector3.FORWARD, "bullet", false)


func _check_cop_hurt_reset() -> void:
	if _arrest.get_pursuit_time() > 1.0 or _arrest.get_countdown() > 0.0:
		_fail("Cop-Treffer resettet Verfolgung/Countdown nicht")
		return
	_ok("Cop-Treffer-Reset OK (Verfolgungsuhr zurück auf 0)")


func _check_foot_arrest() -> void:
	if _arrest.get_times() != 1:
		_fail("Fuß-Verhaftung nicht ausgelöst (times=%d, countdown=%.2f)" % [_arrest.get_times(), _arrest.get_countdown()])
		return
	if Game.wanted_level != 0:
		_fail("Fahndung nach Busted nicht gelöscht")
		return
	if Game.money != _money_before - 100:
		_fail("Kaution 1★ falsch (erwartet −100, bekam %d)" % (Game.money - _money_before))
		return
	if _player.global_position.distance_to(STATION_MITTE) > 3.0:
		_fail("Busted-Respawn nicht am nächsten Revier (%s)" % str(_player.global_position))
		return
	var ws := _player.get_weapon_system()
	if ws.weapon != null and ws.weapon.current_ammo != 0:
		_fail("Munition nach Busted nicht konfisziert")
		return
	if absf(_player.health - 100.0) > 0.01:
		_fail("HP nach Busted nicht 100")
		return
	_ok("Fuß-Busted OK (Kaution €100, Munition weg, Revier Mitte, Wanted 0, HP 100)")


# ------------------------------------------------------------
# Verhaftung — im Fahrzeug
# ------------------------------------------------------------

func _car_setup() -> void:
	Game.clear_wanted()
	_player.global_position = TRACK
	_car = SandboxVehicle.new()
	_car.vehicle_id = "personal"
	_world.add_child(_car)
	_car.global_position = TRACK + Vector3(0, 0.8, 0)
	_police_car = SandboxVehicle.new()
	_police_car.vehicle_id = "polizei"
	_police_car.is_police_car = true
	_world.add_child(_police_car)
	_police_car.global_position = TRACK + Vector3(8.0, 0.8, 0)
	_police_car.freeze = true   # parkierter Streifenwagen (Test-Determinismus)
	_car.on_interact(_player)
	Game.add_crime(45.0)   # Level 2
	_arrest._pursuit = 61.0   # 60 s Verfolgung simulieren (ohne Cop-Treffer)
	_money_before = Game.money
	_ok("Auto-Setup: Wagen steht, Streifenwagen 8 m, 2★, 61 s Verfolgung")


func _check_car_arrest() -> void:
	if _arrest.get_times() != 2:
		_fail("Auto-Verhaftung nicht ausgelöst (times=%d, countdown=%.2f, speed=%.2f)" % [_arrest.get_times(), _arrest.get_countdown(), _car.get_speed()])
		return
	if _car.is_driven():
		_fail("Spieler nach Auto-Busted nicht ausgestiegen")
		return
	if Game.money != _money_before - 200:
		_fail("Kaution 2★ falsch (erwartet −200)")
		return
	if _arrest.get_fines() != 300:
		_fail("Kautions-Summe falsch (erwartet 300)")
		return
	if Game.wanted_level != 0 or _player.global_position.distance_to(STATION_MITTE) > 3.0:
		_fail("Auto-Busted: Wanted/Revier falsch")
		return
	_ok("Auto-Busted OK (60 s + Stillstand, Kaution €200, ausgestiegen, Revier)")


# ------------------------------------------------------------
# Xenon + Kennzeichen
# ------------------------------------------------------------

func _xenon_plate_buy() -> void:
	var tuning := VehicleTuning.new()
	_world.add_child(tuning)
	tuning._car = _car
	_money_before = Game.money
	if not tuning.buy_xenon("blue"):
		_fail("Xenon-Kauf fehlgeschlagen")
	if not tuning.buy_plate("ag 2600!"):
		_fail("Kennzeichen-Kauf fehlgeschlagen")
	if tuning.buy_plate("!!!"):
		_fail("Ungültiges Kennzeichen wurde akzeptiert")
	tuning.queue_free()


func _check_xenon_plate() -> void:
	if not _car.has_xenon() or _car.xenon_color_id != "blue":
		_fail("Xenon nicht montiert/sichtbar")
		return
	if not _car.has_plate() or _car.plate_text != "AG 2600":
		_fail("Kennzeichen falsch (erwartet AG 2600, bekam '%s')" % _car.plate_text)
		return
	if Game.money != _money_before - 650 - 600:
		_fail("Xenon+Plate-Preis falsch (erwartet −1250)")
		return
	var car2 := SandboxVehicle.new()
	car2.vehicle_id = "personal"
	_world.add_child(car2)
	car2.global_position = TRACK + Vector3(0, 0.8, 12)
	car2.apply_upgrade_data(_car.get_upgrade_data())
	if not car2.has_xenon() or car2.xenon_color_id != "blue" or not car2.has_plate() or car2.plate_text != "AG 2600":
		_fail("Xenon/Plate-Roundtrip fehlgeschlagen")
		return
	car2.queue_free()
	_ok("Xenon/Plate OK (€650+€600, Emissive-Quads + Label3D, Roundtrip)")


# ------------------------------------------------------------
# Kleiderschrank + TV
# ------------------------------------------------------------

func _outfit_setup() -> void:
	if not _props.buy(PROP_ID):
		_fail("Safehouse-Kauf fehlgeschlagen")
		return
	var it := _props.get_interior()
	if it == null:
		_fail("Innenraum fehlt")
		return
	var spot := _find_spot(it, "wardrobe")
	if spot == null:
		_fail("Kleiderschrank-Spot fehlt")
		return
	spot.on_interact(_player)
	# Phase 70: Der Kleiderschrank öffnet jetzt ein Menü (Slots, Sets, Kauf);
	# der alte Look-Wechsel läuft über den Adapter Game.set_outfit (Alt-Spielstände).
	if not Game.travel_menu_active:
		_fail("Kleiderschrank-Menü öffnet nicht")
		return
	Game.set_outfit("kiez_blau")
	Game.travel_menu_active = false


func _check_outfit() -> void:
	var cs := _player.get_clothing_system()
	if cs == null or Game.outfit_id != "kiez":
		_fail("Alt-Look kiez_blau nicht als Set kiez übernommen (%s)" % Game.outfit_id)
		return
	var want: Color = OutfitLib.outfit_by_id("kiez_blau")["color"]
	if cs.get_top_color() != want:
		_fail("Alt-Farbton liegt nicht auf dem Oberteil")
		return
	var rig := _player.get_body_mesh().get_rig()
	if rig == null:
		_fail("Player-Rig fehlt")
		return
	var all_ok := true
	for mi in rig.find_children("*", "MeshInstance3D", true, false):
		if (mi as MeshInstance3D).material_override == null:
			all_ok = false
	if not all_ok:
		_fail("Klamotten-Material fehlt am Player-Rig")
		return
	Game.set_outfit(OutfitLib.next_outfit_id("kiez_blau"))
	if Game.outfit_id != "links_kiez" or cs.active_set() != "links_kiez":
		_fail("Look-Wechsel über den Adapter falsch (%s)" % Game.outfit_id)
		return
	_ok("Kleiderschrank OK (blau → rot, Material am Player-Rig, NPCs unberührt)")


func _tv_watch() -> void:
	var it := _props.get_interior()
	var spot := _find_spot(it, "tv")
	if spot == null:
		_fail("TV-Spot fehlt")
		return
	var dn := get_tree().get_first_node_in_group("day_night")
	_hours_before = dn.call("get_total_hours")
	spot.on_interact(_player)


func _check_tv() -> void:
	var dn := get_tree().get_first_node_in_group("day_night")
	var delta_h: float = float(dn.call("get_total_hours")) - _hours_before
	if delta_h < 0.99 or delta_h > 1.2:
		_fail("TV-Zeitvertreib falsch (erwartet +1 h, bekam %.3f)" % delta_h)
		return
	_ok("TV OK (+1 h Zeitvertreib, Miete/Wochen laufen mit)")


func _check_persistence() -> void:
	var d := Game.get_phase27_save_data()
	var a: Dictionary = d.get("arrest", {})
	# Phase 70: outfit_id ist jetzt die aktive Set-ID (Alt-Looks werden migriert).
	if int(a.get("times", 0)) != 2 or int(a.get("fines", 0)) != 300 or str(d.get("outfit", "")) != "links_kiez":
		_fail("phase27-Save falsch: %s" % str(d))
		return
	Game.apply_phase27_save_data({"arrest": {"times": 5, "fines": 999}, "outfit": "mitte_grau"})
	if _arrest.get_times() != 5 or _arrest.get_fines() != 999 or Game.outfit_id != "business":
		_fail("phase27-Load-Roundtrip fehlgeschlagen (%s)" % Game.outfit_id)
		return
	Game.set_outfit("")
	var cs := _player.get_clothing_system()
	var rig := _player.get_body_mesh().get_rig()
	if rig == null or cs == null or Game.outfit_id != "kiez" \
			or cs.get_top_color() != WardrobeLib.color_for("top_hoodie"):
		_fail("Standard-Look stellt das Kiez-Set nicht wieder her")
		return
	var all_ok2 := true
	for mi in rig.find_children("*", "MeshInstance3D", true, false):
		if (mi as MeshInstance3D).material_override == null:
			all_ok2 = false
	if not all_ok2:
		_fail("Klamotten-Material fehlt nach dem Rückwechsel")
		return
	_ok("Persistenz OK (phase27-Key: Arrest-Statistik + Look, Roundtrip, Alt-Looks migriert)")


func _find_spot(it: SafehouseInterior, kind: String) -> SafehouseSpot:
	for ch in it.get_children():
		if ch is SafehouseSpot and (ch as SafehouseSpot).kind == kind:
			return ch
	return null


# ------------------------------------------------------------
# Feuerwehr-Drehleiter
# ------------------------------------------------------------

func _ladder_setup() -> void:
	if _car != null and _car.is_driven():
		_car._exit()
	_fire.start()
	if not _fire.is_active():
		_fail("Feuerwehr-Einsatz startet nicht")
		return
	_fire.set_ladder(0)
	var truck := _fire.get_truck()
	_test_fire = SandboxFire.new()
	_world.add_child(_test_fire)
	_test_fire.global_position = truck.global_position + Vector3(22.0, 0, 0)
	_fire.get_fires().append(_test_fire)   # Service besprüht nur seine Liste
	Input.action_press("throw")
	_ok("Leiter-Setup: Herd 22 m (außerhalb 20 m ohne Leiter), Kanone an")


func _check_ladder_blocked() -> void:
	Input.action_release("throw")
	if _test_fire == null or not is_instance_valid(_test_fire) or _test_fire.is_out():
		_fail("Herd 22 m wurde OHNE Leiter gelöscht (Reichweite 20 m verletzt)")
		return
	_ok("Leiter Stufe 0 OK (22 m außer Reichweite — Herd brennt weiter)")


func _ladder_raise() -> void:
	_fire.set_ladder(1)
	Input.action_press("throw")


func _check_ladder_success() -> void:
	Input.action_release("throw")
	var gone := _test_fire == null or not is_instance_valid(_test_fire) or _test_fire.is_out()
	if not gone:
		_fail("Herd 22 m mit Leiter Stufe 1 (24 m) nicht gelöscht")
		return
	if _fire.get_ladder_level() != 1:
		_fail("Leiter-Stufe nicht 1")
		return
	_ok("Drehleiter OK (Stufe 1 = 24 m Reichweite + 4 m Höhe, Herd gelöscht)")


func _check_world() -> void:
	if _arrest._label.position.y != 600.0:
		_fail("Arrest-HUD nicht auf Slot 600")
		return
	Game.save_game()
	var f := FileAccess.open(Game.SAVE_PATH, FileAccess.READ)
	if f == null:
		_fail("Save-Datei nicht lesbar")
		return
	var spb := StreamPeerBuffer.new()
	spb.data_array = f.get_buffer(f.get_length())
	f.close()
	var save: Dictionary = spb.get_var()
	if not save.has("phase27"):
		_fail("phase27 fehlt im Gesamt-Save")
		return
	_ok("Welt-Integration OK (ArrestService-Gruppe, HUD 600, Save-Key phase27)")


func _finish() -> void:
	# Test-Hygiene (wie P25/P26): Save nicht liegen lassen — P28 kauft
	# dasselbe Safehouse und würde sonst an der Persistenz hängen bleiben.
	if FileAccess.file_exists(Game.SAVE_PATH):
		DirAccess.remove_absolute(Game.SAVE_PATH)
	if _failures.is_empty():
		print("[P27] PASS — alle Checks grün (Verhaftung, Xenon/Kennzeichen, Kleiderschrank/TV, Drehleiter)")
		get_tree().quit(0)
	else:
		print("[P27] FAIL — %d Fehler" % _failures.size())
		get_tree().quit(1)
