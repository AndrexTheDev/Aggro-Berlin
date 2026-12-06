extends Node
## ============================================================
## Phase-28-Headless-Test: Ordnung & Chrom — Verwahrstelle/Impound
## (Busted → Wagen eingezogen, €250 auslösen / Klauen = 2★),
## Lowrider-Hydraulik (Hop/Tilt, 3 Stufen, Roundtrip), Abschlepp-
## Seilwinde (Ziel aus 12 m heranziehen → Haken) und Safehouse-Deko
## (Upgrade → Interior-Möbel, Roundtrip).
## Start: godot --headless --path . res://tests/phase28_test.tscn
## ============================================================

var _frames: int = 0
var _world: Node = null
var _player: PlayerController = null
var _impound: ImpoundService = null
var _tow: TowService = null
var _props: PropertySystem = null
var _car: SandboxVehicle = null
var _failures: Array[String] = []
var _money_before: int = 0
var _winch_dist0: float = 0.0

const PROP_ID := "prop_wohnung_prenzlberg"
const TRACK := Vector3(220, 1.0, 0)


func _ready() -> void:
	print("[P28] Lade Open World …")
	_world = load("res://scenes/world/world.tscn").instantiate()
	add_child(_world)


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P28] FAIL: ", msg)


func _ok(msg: String) -> void:
	print("[P28] ", msg)


func _process(_delta: float) -> void:
	_frames += 1
	match _frames:
		20: _setup()
		30: _check_impound_math()
		40: _check_hydraulic_math()
		50: _check_winch_decor_math()
		60: _impound_direct()
		70: _check_impound()
		80: _pay_release()
		90: _check_release()
		100: _steal_setup()
		110: _check_steal()
		120: _hydraulic_buy()
		130: _check_hydraulic()
		138: _hydraulic_hop()
		142: _check_hop()
		148: _hydraulic_tilt()
		152: _check_tilt()
		160: _winch_setup()
		200: _check_winching()
		280: _check_hooked()
		290: _decor_buy()
		300: _check_decor()
		310: _check_persistence()
		320: _check_world()
		330: _finish()


func _setup() -> void:
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	_impound = get_tree().get_first_node_in_group("impound_service") as ImpoundService
	_tow = get_tree().get_first_node_in_group("tow_service") as TowService
	_props = get_tree().get_first_node_in_group("property_system") as PropertySystem
	if _player == null or _impound == null or _tow == null or _props == null:
		_fail("Spieler/Phase-28-Systeme fehlen")
		return
	Game.money = 200000
	Game.clear_wanted()
	_player.global_position = TRACK
	_player.health = 100.0
	_ok("Spieler + ImpoundService/TowService/PropertySystem bereit")


# ------------------------------------------------------------
# Mathe
# ------------------------------------------------------------

func _check_impound_math() -> void:
	if ImpoundLib.release_cost() != 250 or ImpoundLib.steal_heat() != 50.0:
		_fail("Impound-Mathe falsch (€250 / Heat 50 → 2★)")
		return
	if ImpoundLib.lot_slot(0).distance_to(ImpoundLib.LOT_POS) > 1.0:
		_fail("Lot-Slot 0 nicht am Hof")
		return
	if ImpoundLib.lot_slot(1).x <= ImpoundLib.lot_slot(0).x:
		_fail("Lot-Slots nicht versetzt")
		return
	_ok("Impound-Mathe OK (€250, Klauen 2★, Hof neben Wache Mitte)")


func _check_hydraulic_math() -> void:
	if HydraulicLib.price(1) != 3000 or HydraulicLib.price(3) != 15000 or HydraulicLib.price(0) != 0:
		_fail("Hydraulik-Preise falsch (3000/15000/0)")
		return
	if HydraulicLib.hop_impulse(3) <= HydraulicLib.hop_impulse(1) or HydraulicLib.tilt_impulse(3) <= HydraulicLib.tilt_impulse(1):
		_fail("Hop/Tilt skaliert nicht mit Stufe")
		return
	if HydraulicLib.hop_impulse(0) != 0.0 or not HydraulicLib.is_valid(2) or HydraulicLib.is_valid(4):
		_fail("Hydraulik Stufe 0 / Valid falsch")
		return
	_ok("Hydraulik-Mathe OK (3 Stufen, Hop/Tilt skaliert, kein Stufe-0-Effekt)")


func _check_winch_decor_math() -> void:
	if not WinchLib.can_winch(12.0) or WinchLib.can_winch(20.0) or WinchLib.can_winch(5.0):
		_fail("Winch-Bedingungen falsch (≤15 m, >Haken 6.5)")
		return
	if absf(WinchLib.winch_step(12.0, 1.0) - 8.0) > 0.001 or WinchLib.winch_step(7.0, 5.0) < TowLib.HOOK_RANGE:
		_fail("Winch-Schritt falsch (4 m/s, nicht unter Haken-Reichweite)")
		return
	if not WinchLib.cable_visible(12.0, true) or WinchLib.cable_visible(12.0, false):
		_fail("Kabel-Sichtbarkeit falsch")
		return
	if DecorLib.PRICE != 4500 or DecorLib.decor_boxes(Vector3(14, 12, 12)).size() < 5 or not DecorLib.has_deco(["deko"]):
		_fail("Deko-Mathe falsch (€4500, Boxen, has_deco)")
		return
	_ok("Winch/Deko-Mathe OK (15 m/4 m/s, Deko €4500 mit Boxen)")


# ------------------------------------------------------------
# Verwahrstelle
# ------------------------------------------------------------

func _impound_direct() -> void:
	_car = SandboxVehicle.new()
	_car.vehicle_id = "personal"
	_world.add_child(_car)
	_car.global_position = TRACK + Vector3(0, 0.8, 0)
	_impound.impound(_car)


func _check_impound() -> void:
	if not _impound.has_car() or not _car.is_impounded or not _car.freeze:
		_fail("Wagen nicht eingezogen (freeze/is_impounded/has_car)")
		return
	if _car.global_position.distance_to(ImpoundLib.lot_slot(0)) > 1.0:
		_fail("Wagen nicht am Verwahrstellen-Hof")
		return
	if not _impound._label.visible:
		_fail("Impound-HUD nicht sichtbar")
		return
	_ok("Impound OK (Wagen eingefroren am Hof, HUD an)")


func _pay_release() -> void:
	_money_before = Game.money
	_impound.pay_release()


func _check_release() -> void:
	if Game.money != _money_before - 250:
		_fail("Auslösen kostet nicht €250")
		return
	if _impound.has_car() or _car.is_impounded or _car.freeze:
		_fail("Wagen nach Auslösen nicht frei")
		return
	if Game.wanted_level != 0:
		_fail("Auslösen gibt Wanted (soll keins)")
		return
	_ok("Auslösen OK (€250, Wagen frei, kein Wanted)")


func _steal_setup() -> void:
	_impound.impound(_car)
	_car.on_interact(_player)   # ins Auto steigen = klauen


func _check_steal() -> void:
	if Game.wanted_level != 2:
		_fail("Klauen gibt nicht 2★ (level=%d)" % Game.wanted_level)
		return
	if _car.is_impounded or _car.freeze or not _car.is_driven():
		_fail("Wagen nach Klauen nicht frei/besteigbar")
		return
	_ok("Klauen OK (2★ Fahndung, Wagen frei + bestiegen)")


# ------------------------------------------------------------
# Hydraulik
# ------------------------------------------------------------

func _hydraulic_buy() -> void:
	_car._exit()
	Game.clear_wanted()
	_car.global_position = TRACK + Vector3(0, 0.8, 0)
	_car.freeze = false
	_car.linear_velocity = Vector3.ZERO
	var tuning := VehicleTuning.new()
	_world.add_child(tuning)
	tuning._car = _car
	_money_before = Game.money
	if not tuning.buy_hydraulic(2):
		_fail("Hydraulik-Kauf fehlgeschlagen")
	tuning.queue_free()


func _check_hydraulic() -> void:
	if _car.hydraulic_level != 2 or not _car.has_hydraulic():
		_fail("Hydraulik-Stufe nicht 2")
		return
	if Game.money != _money_before - 7000:
		_fail("Custom-Hydraulik kostet nicht €7000")
		return
	var car2 := SandboxVehicle.new()
	car2.vehicle_id = "personal"
	_world.add_child(car2)
	car2.global_position = TRACK + Vector3(0, 0.8, 12)
	car2.apply_upgrade_data(_car.get_upgrade_data())
	if car2.hydraulic_level != 2:
		_fail("Hydraulik-Roundtrip fehlgeschlagen")
		return
	car2.queue_free()
	_ok("Hydraulik OK (Stufe 2, €7000, Roundtrip)")


func _hydraulic_hop() -> void:
	_car.linear_velocity = Vector3.ZERO
	_car.hydraulic_hop()


func _check_hop() -> void:
	if _car.linear_velocity.y <= 0.5:
		_fail("Hop gibt keinen Aufwärts-Impuls (vy=%.2f)" % _car.linear_velocity.y)
		return
	_ok("Hop OK (Aufwärts-Impuls vy=%.2f m/s)" % _car.linear_velocity.y)


func _hydraulic_tilt() -> void:
	_car.angular_velocity = Vector3.ZERO
	_car.hydraulic_tilt(Vector2(1.0, 0.0))


func _check_tilt() -> void:
	if _car.angular_velocity.length() <= 0.01:
		_fail("Tilt gibt keinen Drehimpuls")
		return
	_ok("Tilt OK (Drehimpuls %.2f rad/s)" % _car.angular_velocity.length())


# ------------------------------------------------------------
# Seilwinde
# ------------------------------------------------------------

func _winch_setup() -> void:
	_tow.start()
	if not _tow.is_active():
		_fail("Abschleppdienst startet nicht")
		return
	var truck := _tow.get_truck()
	var target := _tow.get_target()
	target.global_position = truck.global_position + Vector3(12.0, 0.8, 0)
	target.linear_velocity = Vector3.ZERO
	_winch_dist0 = truck.global_position.distance_to(target.global_position)
	Input.action_press("throw")
	_ok("Winch-Setup: Pannenwagen 12 m, Winde (LMB) an")


func _check_winching() -> void:
	var truck := _tow.get_truck()
	var target := _tow.get_target()
	var d := truck.global_position.distance_to(target.global_position)
	if not _tow.is_winching():
		_fail("Winde nicht aktiv beim Ziehen")
		return
	if d >= _winch_dist0 - 1.0:
		_fail("Ziel wurde nicht herangezogen (d=%.2f, start=%.2f)" % [d, _winch_dist0])
		return
	_ok("Winde OK (Ziel herangezogen %.1f → %.1f m)" % [_winch_dist0, d])


func _check_hooked() -> void:
	Input.action_release("throw")
	if _tow.get_state() != TowService.State.TOWING:
		_fail("Nach Winde nicht am Haken (state=%d)" % _tow.get_state())
		return
	_ok("Seilwinde OK (aus 12 m herangezogen → automatisch am Haken)")


# ------------------------------------------------------------
# Safehouse-Deko
# ------------------------------------------------------------

func _decor_buy() -> void:
	if not _props.buy(PROP_ID):
		_fail("Safehouse-Kauf fehlgeschlagen")
		return
	_money_before = Game.money
	if not _props.buy_upgrade(PROP_ID, "deko"):
		_fail("Deko-Kauf fehlgeschlagen")


func _check_decor() -> void:
	if Game.money != _money_before - 4500:
		_fail("Deko kostet nicht €4500")
		return
	var it := _props.get_interior()
	if it == null or not it.has_decor():
		_fail("Interior hat keine Deko")
		return
	if not _props.has_upgrade(PROP_ID, "deko"):
		_fail("Deko-Upgrade nicht registriert")
		return
	_ok("Deko OK (€4500, Interior möbliert mit Bildern/Pflanzen/Lampe)")


# ------------------------------------------------------------
# Persistenz + Welt
# ------------------------------------------------------------

func _check_persistence() -> void:
	_car._exit()
	_impound.impound(_car)
	var d := Game.get_phase28_save_data()
	var imp: Dictionary = d.get("impound", {})
	if not bool(imp.get("active", false)) or str(imp.get("id", "")) != "personal":
		_fail("phase28-Save falsch: %s" % str(d))
		return
	_impound.pay_release()
	Game.apply_phase28_save_data({"impound": {"active": true, "id": "personal", "upgrades": {}}})
	if not _impound.has_car():
		_fail("phase28-Load spawnt keinen eingezogenen Wagen")
		return
	_impound.pay_release()
	_ok("Persistenz OK (phase28-Key: Impound-Snapshot + Roundtrip)")


func _check_world() -> void:
	if _impound._label.position.y != 630.0:
		_fail("Impound-HUD nicht auf Slot 630")
		return
	if not InputMap.has_action("hydraulic"):
		_fail("hydraulic-Input-Action fehlt")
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
	if not save.has("phase28"):
		_fail("phase28 fehlt im Gesamt-Save")
		return
	_ok("Welt-Integration OK (ImpoundService-Gruppe, HUD 630, hydraulic-Action, Save-Key)")


func _finish() -> void:
	if _failures.is_empty():
		print("[P28] PASS — alle Checks grün (Verwahrstelle, Hydraulik, Seilwinde, Safehouse-Deko)")
		get_tree().quit(0)
	else:
		print("[P28] FAIL — %d Fehler" % _failures.size())
		get_tree().quit(1)
