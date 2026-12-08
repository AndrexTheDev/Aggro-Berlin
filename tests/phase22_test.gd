extends Node
## ============================================================
## Phase-22-Headless-Test: Panzer, bewaffnetes Boot, Immobilien-
## Ausbau, Feuer-Ausbreitung. TankLib (Mathe/Fahrt/Turm/Granate/
## Crush), BoatGunLib (Miete/Hitscan/Überhitzung), PropertyLib-
## Ausbau (8 Objekte, Hangar-Spawn, Werkstatt-Rabatt), FireLib-
## Spread (Fahrzeug-Brand, Generationen-Deckel, Rauch), WarStock
## (Kauf/Menü/Persistenz/Story-Routing), Welt-Integration.
## Start: godot --headless --path . res://tests/phase22_test.tscn
## ============================================================

var _frames: int = 0
var _world: Node = null
var _player: PlayerController = null
var _ws: WarStock = null
var _bs: BoatService = null
var _fire: FireService = null
var _props: PropertySystem = null
var _tank: SandboxTank = null
var _boat: SandboxBoat = null
var _npc: NpcDummy = null
var _victim: SandboxVehicle = null
var _drive_start: Vector3 = Vector3.ZERO
var _failures: Array[String] = []


func _ready() -> void:
	print("[P22] Lade Open World …")
	_world = load("res://scenes/world/world.tscn").instantiate()
	add_child(_world)


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P22] FAIL: ", msg)


func _ok(msg: String) -> void:
	print("[P22] ", msg)


func _process(_delta: float) -> void:
	_frames += 1
	match _frames:
		20: _setup()
		30: _check_tank_math()
		40: _tank_buy()
		50: _check_tank_delivery()
		55: _check_tank_controller_camera()
		60: _tank_drive_start()
		100: _check_tank_drive()
		110: _tank_fire()
		120: _check_tank_fire()
		130: _shell_kill_setup()
		150: _check_shell_kill()
		160: _crush_setup()
		200: _check_crush()
		210: _tank_cleanup()
		220: _check_boat_math()
		230: _armed_rent_setup()
		245: _check_armed_rent()
		250: _boat_fire_once()
		260: _check_boat_hit()
		265: _boat_overheat()
		270: _check_overheat()
		280: _check_property_catalog()
		290: _hangar_buy()
		300: _check_hangar()
		310: _check_workshop_discount()
		320: _check_poi_menu()
		330: _check_fire_math()
		340: _fire_start()
		350: _fire_spread()
		360: _check_fire_spread()
		370: _fire_cap()
		380: _check_fire_cap()
		390: _warstock_save()
		400: _check_warstock_save()
		410: _check_world_integration()
		420: _finish()


func _setup() -> void:
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	_ws = get_tree().get_first_node_in_group("warstock") as WarStock
	_bs = get_tree().get_first_node_in_group("boat_service") as BoatService
	_fire = get_tree().get_first_node_in_group("fire_service") as FireService
	_props = get_tree().get_first_node_in_group("property_system") as PropertySystem
	if _player == null or _ws == null or _bs == null or _fire == null or _props == null:
		_fail("Spieler/Phase-22-Systeme fehlen")
		return
	Game.money = 600000
	Game.clear_wanted()
	_ok("Spieler + WarStock/Boots/Feuer/Immobilien bereit")


# ------------------------------------------------------------
# Panzer: Mathe
# ------------------------------------------------------------

func _check_tank_math() -> void:
	if TankLib.damage_after_armor(100.0, "bullet") > 6.0:
		_fail("Kugelschutz zu schwach")
		return
	if TankLib.damage_after_armor(80.0, "explosion") < 79.0:
		_fail("Explosionen müssen voll wirken")
		return
	# GTA-Parität: 2–4 Explosionstreffer (80) bis 100 HP weg.
	var hp := TankLib.TANK_HEALTH
	var hits := 0
	while hp > 0.0 and hits < 10:
		hp = TankLib.health_after_hit(hp, 80.0, "explosion")
		hits += 1
	if hits < 2 or hits > 4:
		_fail("Panzer hält %d Explosionstreffer (Soll 2–4)" % hits)
		return
	if not TankLib.can_crush(900.0, 8.0) or TankLib.can_crush(900.0, 2.0) \
			or TankLib.can_crush(9000.0, 8.0):
		_fail("Crush-Bedingung falsch (leicht+schnell)")
		return
	var imp := TankLib.crush_impulse(900.0, 8.0, Vector3.RIGHT)
	if imp.x < 900.0 * 8.0 or imp.y <= 0.0:
		_fail("Crush-Impuls zu schwach / ohne Hoch-Anteil")
		return
	if TankLib.MAX_SPEED * 3.6 > 60.0:
		_fail("Panzer zu schnell (Rhino ist langsam)")
		return
	_ok("Tank-Mathe OK (95 %% Kugelschutz, %d Explosiv-Treffer, Crush nur leicht+schnell, %.0f km/h)" % [hits, TankLib.MAX_SPEED * 3.6])


# ------------------------------------------------------------
# Panzer: Kauf/Lieferung + Fahrt
# ------------------------------------------------------------

func _tank_buy() -> void:
	_player.global_position = Vector3(2, 1.0, 2)
	_player.rotation.y = 0.0
	# Test-Strecke (Straße z=0, x 200–270, freier Block ohne Spawn-Props)
	# von Verkehr freiräumen —
	# sonst trifft die Granate ein Kiez-Auto und die Explosion wirft
	# den Panzer selbst umher (nicht deterministisch).
	for v in get_tree().get_nodes_in_group("vehicle"):
		var vn := v as Node3D
		if vn != null and vn.global_position.distance_to(Vector3(235, 0, 0)) < 130.0:
			vn.global_position += Vector3(0, 0, 600)
	var before := Game.money
	if not _ws.buy_tank():
		_fail("Panzer-Kauf fehlgeschlagen")
		return
	if Game.money != before - TankLib.TANK_PRICE:
		_fail("Panzer-Preis falsch abgebucht")
		return
	_tank = _ws.get_tank()


func _check_tank_delivery() -> void:
	if _tank == null or not is_instance_valid(_tank):
		_fail("Panzer nicht geliefert")
		return
	if not _tank.is_in_group("tank") or not _tank.is_in_group("vehicle"):
		_fail("Panzer-Gruppen fehlen")
		return
	if not _ws.tank_owned:
		_fail("Besitz nicht registriert")
		return
	# Auf die freie Straße (z=0) setzen, Nase nach +X, einsteigen.
	_tank.global_position = Vector3(200, 0.2, 0)
	_tank.rotation.y = -PI * 0.5
	_tank.linear_velocity = Vector3.ZERO
	_tank.on_interact(_player)
	if not _tank.is_driven():
		_fail("Panzer-Einstieg fehlgeschlagen")
		return
	_ok("WarStock-Kauf OK (€ %d, geliefert, bestiegen, Besitz registriert)" % TankLib.TANK_PRICE)


func _check_tank_controller_camera() -> void:
	var yaw_before := _tank._cam_yaw
	var pitch_before := _tank._cam_pitch
	Input.action_press("look_right")
	_tank._apply_controller_camera_look(0.1)
	Input.action_release("look_right")
	Input.action_press("look_down")
	_tank._apply_controller_camera_look(0.1)
	Input.action_release("look_down")
	var controller_camera_ok := _tank._cam_yaw < yaw_before \
		and _tank._cam_pitch < pitch_before
	var pitch_clamped := _tank._cam_pitch >= -0.9 and _tank._cam_pitch <= 0.35
	_tank.aim_for_test(yaw_before, pitch_before)
	if controller_camera_ok and pitch_clamped:
		_ok("Panzerkamera: rechter Stick bewegt Yaw/Pitch, Clamp und Turmziel bleiben gekoppelt")
	else:
		_fail("Panzerkamera reagiert nicht korrekt auf rechten Stick oder Pitch-Clamp")


func _tank_drive_start() -> void:
	_drive_start = _tank.global_position
	Input.action_press("move_forward")


func _check_tank_drive() -> void:
	Input.action_release("move_forward")
	var moved := _tank.global_position.distance_to(_drive_start)
	if _tank.get_speed() < 1.5 or moved < 0.8:
		_fail("Panzer fährt nicht (v=%.2f, Weg=%.2f)" % [_tank.get_speed(), moved])
		return
	if _tank.get_speed() > TankLib.MAX_SPEED + 0.5:
		_fail("Tempo-Deckel greift nicht")
		return
	_ok("Panzer-Fahrt OK (v=%.1f m/s, %.1f m Strecke, Deckel %.0f m/s)" % [_tank.get_speed(), moved, TankLib.MAX_SPEED])


# ------------------------------------------------------------
# Panzer: Turm + Kanone
# ------------------------------------------------------------

func _tank_fire() -> void:
	_tank.aim_for_test(0.3, -0.1)
	if not _tank.fire():
		_fail("Kanone feuert nicht")
		return
	if _tank.fire():
		_fail("Nachladen wird ignoriert (Dauerfeuer möglich)")
		return


func _check_tank_fire() -> void:
	if _tank.get_shells_fired() != 1:
		_fail("Schusszähler falsch (%d)" % _tank.get_shells_fired())
		return
	if _tank.get_reload() <= 0.0:
		_fail("Nachladezeit nicht gesetzt")
		return
	if absf(_tank.get_turret_yaw() - 0.3) > 0.15:
		_fail("Turm folgt der Kamera nicht (yaw=%.2f)" % _tank.get_turret_yaw())
		return
	_ok("Kanone OK (Turm folgt Kamera, 1 Schuss, Nachladen %.1f s sperrt)" % TankLib.RELOAD_TIME)


func _shell_kill_setup() -> void:
	Game.clear_wanted()
	# NPC auf der Straße, Granate fliegt gerade Linie auf ihn zu.
	_npc = NpcDummy.new()
	_world.add_child(_npc)
	_npc.global_position = Vector3(260, 0.0, 0)
	var shell := TankShell.new()
	_world.add_child(shell)
	shell.global_position = Vector3(248, 1.0, 0)
	shell.velocity = Vector3(TankLib.SHELL_SPEED, 0, 0)


func _check_shell_kill() -> void:
	if _npc == null or not is_instance_valid(_npc):
		_fail("NPC verschwunden ohne Treffer")
		return
	if not _npc.is_dead():
		_fail("Explosivgeschoss tötet NPC nicht (hp=%.0f)" % _npc.health)
		return
	Game.clear_wanted()
	_ok("Granaten-Flug OK (70 m/s gerade Linie, Treffer → Explosion → NPC tot)")


# ------------------------------------------------------------
# Panzer: Ketten zermalmen Autos
# ------------------------------------------------------------

func _crush_setup() -> void:
	_victim = SandboxVehicle.new()
	_world.add_child(_victim)
	_victim.global_position = _tank.global_position + Vector3(9, 0.8, 0)
	_tank.linear_velocity = Vector3(10.0, 0, 0)


func _check_crush() -> void:
	if _victim == null or not is_instance_valid(_victim):
		_fail("Opfer-Auto weg")
		return
	var pushed := _victim.linear_velocity.length() > 2.0 \
		or _victim.global_position.distance_to(_tank.global_position) > 12.0
	if not pushed:
		_fail("Ketten schleudern Auto nicht weg")
		return
	var burning := false
	for ch in _victim.get_children():
		if ch is SandboxFire:
			burning = true
			if (ch as SandboxFire).burn_out <= 0.0:
				_fail("Fahrzeug-Brand ohne Ausbrenn-Countdown")
				return
	if not burning:
		_fail("Zermalmtes Auto brennt nicht")
		return
	_ok("Crush OK (Auto weggeschleudert + Brand mit %.0f s Countdown)" % FireLib.VEHICLE_BURNOUT)


func _tank_cleanup() -> void:
	if _tank != null and _tank.is_driven():
		_tank._exit()
	if _npc != null and is_instance_valid(_npc):
		Gore.unregister_corpse(_npc)
		_npc.queue_free()
		_npc = null


# ------------------------------------------------------------
# Bewaffnetes Boot: Mathe + Miete + MG
# ------------------------------------------------------------

func _check_boat_math() -> void:
	var heat := 0.0
	var shots := 0
	while not BoatGunLib.is_overheated(heat) and shots < 50:
		heat = BoatGunLib.heat_after_shot(heat)
		shots += 1
	if shots < 10 or shots > 16:
		_fail("Überhitzung nach %d Schüssen (Soll ~13 = 4 s Dauerfeuer)" % shots)
		return
	if BoatGunLib.heat_decay(0.5, 1.0) >= 0.5:
		_fail("Hitze baut nicht ab")
		return
	var half := deg_to_rad(BoatGunLib.TURRET_ARC * 0.5)
	if absf(BoatGunLib.clamp_turret_yaw(2.0) - half) > 0.001:
		_fail("Turm-Arc nicht auf ±45° begrenzt")
		return
	if BoatGunLib.damage_at_distance(10.0) <= BoatGunLib.damage_at_distance(150.0):
		_fail("Kein Schadensabfall auf Distanz")
		return
	_ok("Boots-MG-Mathe OK (%d Schüsse bis Überhitzung, ±45° Arc, Distanz-Abfall)" % shots)


func _armed_rent_setup() -> void:
	Game.charter_license = false
	if _bs.rent_boat(Vector3(360, 0, 200), false, true) != null:
		_fail("Bewaffnetes Boot ohne Charter vermietet")
		return
	Game.charter_license = true
	_boat = _bs.rent_boat(Vector3(360, 0, 200), false, true)


func _check_armed_rent() -> void:
	if _boat == null or not is_instance_valid(_boat):
		_fail("Bewaffnetes Boot nicht geliefert")
		return
	if not _boat.is_armed() or _boat.motor_ps != 40:
		_fail("Boot nicht bewaffnet / falsche PS")
		return
	if _boat.get_node_or_null("BugMG") == null:
		_fail("Bug-MG-Turm fehlt")
		return
	if not WaterLib.is_water(Vector2(_boat.global_position.x, _boat.global_position.z)):
		_fail("Boot liegt nicht im Wasser")
		return
	# NPC auf das Vorschiff (steht auf der Boots-Kollision, sinkt nicht),
	# Kamera leicht nach unten — deterministischer Hitscan-Treffer.
	_npc = NpcDummy.new()
	_world.add_child(_npc)
	_npc.global_position = _boat.global_position + Vector3(0, 0.7, -2.5)
	_boat._camera.rotation.x = -0.15
	_ok("Bewaffnete Miete OK (Charter-Pflicht, 40 PS, Bug-MG, liegt im Wasser)")


func _boat_fire_once() -> void:
	_boat.fire_gun_for_test()


func _check_boat_hit() -> void:
	if _boat.get_gun_shots() != 1:
		_fail("MG-Schusszähler falsch")
		return
	if _npc == null or not is_instance_valid(_npc) or _npc.health >= NpcDummy.MAX_HEALTH:
		_fail("Bug-MG trifft NPC nicht (Hitscan)")
		return
	_ok("Bug-MG OK (Hitscan aus Helm-Kamera, NPC hp=%.0f)" % _npc.health)


func _boat_overheat() -> void:
	# Deterministisch: Hitze/Zähler zurücksetzen (zwischen den Test-
	# Frames baut _gun_tick sonst Hitze ab).
	_boat._gun_heat = 0.0
	_boat._gun_shots = 0
	for i in 16:
		_boat.fire_gun_for_test()


func _check_overheat() -> void:
	if _boat.get_gun_lock() <= 0.0:
		_fail("MG überhitzt nicht (Predator-Rezept)")
		return
	if _boat.get_gun_shots() != 13:
		_fail("Überhitzung bei %d statt 13 Schüssen" % _boat.get_gun_shots())
		return
	if _npc != null and is_instance_valid(_npc):
		_npc.queue_free()
		_npc = null
	_ok("Überhitzung OK (13 Schüsse → %.0f s Sperre, Hitze resettet)" % BoatGunLib.OVERHEAT_COOLDOWN)


# ------------------------------------------------------------
# Immobilien-Ausbau
# ------------------------------------------------------------

func _check_property_catalog() -> void:
	# Phase 74: 8 Business-Objekte + 4 Verstecke (Bude/Garage/Wohnung/Haus).
	if PropertyLib.CATALOG.size() != 12:
		_fail("Katalog hat %d statt 12 Objekte" % PropertyLib.CATALOG.size())
		return
	for p in PropertyLib.CATALOG:
		var id := str(p["id"])
		var poi := BerlinPOI.by_id(id)
		if poi.is_empty():
			_fail("Immobilie %s ohne POI-Schild" % id)
			return
		if Vector3(poi["pos"]).distance_to(Vector3(p["pos"])) > 0.01:
			_fail("Schild/Besitz-Lage auseinander bei %s" % id)
			return
	var workshops := 0
	for p in PropertyLib.CATALOG:
		if int(p["kind"]) == PropertyLib.Kind.WERKSTATT:
			workshops += 1
	if workshops != 3:
		_fail("%d statt 3 Werkstatt-Standorte" % workshops)
		return
	_ok("Immobilien-Katalog OK (12 Objekte, 3 Werkstätten, Schild-Lagen identisch)")


func _hangar_buy() -> void:
	if not _props.buy("prop_hangar_tempelhof"):
		_fail("Hangar-Kauf fehlgeschlagen")
		return


func _check_hangar() -> void:
	if not _props.has_personal_aircraft():
		_fail("Hangar-Kauf spawnt keine Fluggeräte")
		return
	var heli := _props.get_personal_heli()
	var plane := _props.get_personal_plane()
	if heli.heli_id != "personal_heli" or plane.plane_id != "personal_plane":
		_fail("Persönliche Fluggeräte-IDs falsch")
		return
	# Außerhalb der Startbahn (z 689–711) und des Helipads (−380/752).
	if heli.global_position.z > 680.0 or plane.global_position.z > 680.0:
		_fail("Fluggeräte stehen auf der Startbahn")
		return
	if not _props.sell("prop_hangar_tempelhof"):
		_fail("Hangar-Verkauf fehlgeschlagen")
		return
	if _props.has_personal_aircraft():
		_fail("Verkauf entfernt die Fluggeräte nicht")
		return
	_ok("Hangar OK (Kauf → Heli + Flieger vor dem Tor, Verkauf → weg)")


func _check_workshop_discount() -> void:
	var tuning := get_node_or_null("/root/Tuning")
	if tuning == null:
		_fail("Tuning-Autoload fehlt")
		return
	if not _props.buy("prop_werkstatt_spandau"):
		_fail("Werkstatt-Kauf Spandau fehlgeschlagen")
		return
	if absf(float(tuning.call("discount_factor")) - 0.75) > 0.001:
		_fail("Neue Werkstatt gibt keinen P19-Rabatt")
		return
	_ok("Werkstatt-Ausbau OK (Spandau gekauft → 25 % Tuning-Rabatt wie P19)")


func _check_poi_menu() -> void:
	var poi := get_tree().get_first_node_in_group("poi_service")
	if poi == null:
		_fail("POIService fehlt")
		return
	poi.call("open_for", "reederei_treptow")
	var found := false
	var list: VBoxContainer = poi.get("_list")
	for ch in list.get_children():
		if ch is Button and str((ch as Button).text).begins_with("Bewaffnetes Boot"):
			found = true
	poi.call("close")
	if not found:
		_fail("Reederei-Menü ohne bewaffnetes Boot")
		return
	if Game.travel_menu_active:
		_fail("Menü schließt nicht sauber")
		return
	_ok("Reederei-Menü OK (Bewaffnetes Boot buchbar, Esc sauber)")


# ------------------------------------------------------------
# Feuer-Ausbreitung
# ------------------------------------------------------------

func _check_fire_math() -> void:
	if not FireLib.can_spread(0, 3) or FireLib.can_spread(2, 3) or FireLib.can_spread(0, 12):
		_fail("Spread-Budget falsch (Generation/Total)")
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 22
	for i in 20:
		var p := FireLib.spread_pos(Vector3(100, 5, 100), rng)
		var d := Vector2(p.x - 100.0, p.z - 100.0).length()
		if d < 5.9 or d > FireLib.SPREAD_RADIUS + 0.1 or p.y != 0.0:
			_fail("Spread-Ziel außerhalb des Rings")
			return
	_ok("Feuer-Mathe OK (max. Gen 2, Budget 12, Ring 6–%.0f m)" % FireLib.SPREAD_RADIUS)


func _fire_start() -> void:
	_player.global_position = Vector3(2, 1.0, 2)
	_fire.start()
	if not _fire.is_active():
		_fail("Feuerwehr-Einsatz startet nicht")
		return
	# Auto neben das erste Feuer stellen (Ausbreitungs-Ziel).
	var fires := _fire.get_fires()
	var car := SandboxVehicle.new()
	_world.add_child(car)
	car.global_position = fires[0].global_position + Vector3(3, 0.8, 0)


func _fire_spread() -> void:
	_fire.force_spread_tick()


func _check_fire_spread() -> void:
	if _fire.get_spread_count() < 1:
		_fail("Feuer breitet sich nicht aus")
		return
	if _fire.get_fire_count() != FireLib.fires_for_level(1) + 1:
		_fail("Falsche Feuer-Anzahl nach Spread (%d)" % _fire.get_fire_count())
		return
	var vehicle_fire: SandboxFire = null
	for f in _fire.get_fires():
		if f.get_parent() is SandboxVehicle:
			vehicle_fire = f
	if vehicle_fire == null:
		_fail("Ausbreitung springt nicht aufs Auto über")
		return
	if vehicle_fire.generation != 1 or vehicle_fire.burn_out <= 0.0:
		_fail("Fahrzeug-Brand ohne Generation/Countdown")
		return
	if vehicle_fire.get("_smoke") == null:
		_fail("Rauch-Säule fehlt (Mesh, keine Partikel)")
		return
	if not vehicle_fire.take_water(3.0) or not vehicle_fire.is_out():
		_fail("Fahrzeug-Brand nicht löschbar")
		return
	_ok("Ausbreitung OK (Herd → Auto, Gen 1, Rauch-Mesh, Wasser löscht)")


func _fire_cap() -> void:
	for f in _fire.get_fires():
		f.generation = FireLib.MAX_GENERATION
	_fire.force_spread_tick()


func _check_fire_cap() -> void:
	if _fire.get_spread_count() != 1:
		_fail("Generationen-Deckel greift nicht (Spreads=%d)" % _fire.get_spread_count())
		return
	var truck := _fire.get_truck()
	_fire._fail("Test-Ende")
	if truck != null and is_instance_valid(truck):
		truck._exit()
	if _fire.is_active() or _fire.get_fire_count() != 0:
		_fail("Einsatz-Abbruch räumt nicht auf")
		return
	_ok("Budget OK (Gen-2-Feuer breiten sich nicht weiter aus, Abbruch sauber)")


# ------------------------------------------------------------
# WarStock: Menü, Boot-Kauf, Persistenz, Story-Routing
# ------------------------------------------------------------

func _warstock_save() -> void:
	_player.global_position = Vector3(360, 1.0, 200)
	if not _ws.buy_boat():
		_fail("Boot-Kauf fehlgeschlagen")
		return
	_ws.open_menu()


func _check_warstock_save() -> void:
	var wb := _ws.get_boat()
	if wb == null or not is_instance_valid(wb) or not wb.is_armed():
		_fail("WarStock-Boot nicht bewaffnet geliefert")
		return
	if not _ws.is_menu_open() or not Game.travel_menu_active:
		_fail("WarStock-Menü öffnet nicht (Input-Block)")
		return
	_ws.close()
	if Game.travel_menu_active:
		_fail("WarStock-Menü schließt nicht")
		return
	var sd := Game.get_phase22_save_data()
	var ws_data: Dictionary = sd.get("warstock", {})
	if not bool(ws_data.get("tank", false)) or not bool(ws_data.get("armed_boat", false)):
		_fail("Besitz nicht im Spielstand")
		return
	_ws.load_save_data({})
	if _ws.tank_owned or _ws.armed_boat_owned:
		_fail("Leerer Spielstand setzt Besitz nicht zurück")
		return
	Game.apply_phase22_save_data(sd)
	if not _ws.tank_owned or not _ws.armed_boat_owned:
		_fail("Phase-22-Roundtrip fehlgeschlagen")
		return
	get_node("/root/Story").call_contact("warstock")
	if not _ws.is_menu_open():
		_fail("KiezFon-Routing zu WarStock fehlt")
		return
	_ws.close()
	_ok("WarStock OK (Boot bewaffnet, Menü, Besitz-Roundtrip, KiezFon-Routing)")


func _check_world_integration() -> void:
	if get_tree().get_first_node_in_group("warstock") == null \
			or get_tree().get_first_node_in_group("fire_service") == null:
		_fail("Phase-22-Systeme nicht in der Welt")
		return
	if BerlinPOI.by_id("prop_werkstatt_spandau").is_empty() \
			or BerlinPOI.by_id("prop_werkstatt_marzahn").is_empty():
		_fail("Neue Werkstatt-Schilder fehlen in der Welt")
		return
	var c := StorySystem.contact_by_id("warstock")
	if c.is_empty():
		_fail("Kiez-Warstock-Kontakt fehlt")
		return
	_ok("Welt-Integration OK (WarStock/Feuer live, 2 neue Schilder, Kontakt da)")


func _finish() -> void:
	if _failures.is_empty():
		print("[P22] PASS — alle Checks grün (Panzer, Bug-MG, Hangar/Werkstätten, Feuer-Ausbreitung, WarStock)")
		get_tree().quit(0)
	else:
		print("[P22] FAIL — %d Fehler" % _failures.size())
		get_tree().quit(1)
