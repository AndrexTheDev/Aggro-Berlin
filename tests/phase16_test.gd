extends Node
## ============================================================
## Phase-16-Headless-Test: Straße & Zufall.
## Motorrad (Lean-Formel/Wheelie/Einsteigen/Fahrt/Aussteigen),
## BVG-Bus (Route/Fahrpreis/Tür-Interlock/board/alight),
## Taxi (rufen/Anfahrt/Skip-Trip-Fahrpreis/Pleite-Sperre),
## Zufalls-Events (Überfall zurückgeben/behalten, Tramper, Panne,
## Einweg, Persistenz), Crew im Fahrzeug (mitfahren/aussteigen).
## Start: godot --headless --path . res://tests/phase16_test.tscn
## ============================================================

var _frames: int = 0
var _world: Node = null
var _player: PlayerController = null
var _bike: SandboxBike = null
var _bus: TransitBus = null
var _taxi: TaxiService = null
var _events: RandomEventSystem = null
var _gang: GangSystem = null
var _pool: NpcPool = null
var _crew_car: SandboxVehicle = null
var _failures: Array[String] = []

## Flache Straßen-Zeile (road row z=0), frei von Gebäuden.
const ROAD := Vector3(400, 0, 0)
const EVENT_P := Vector3(520, 0.1, 0)


func _ready() -> void:
	print("[P16] Lade Open World …")
	_world = load("res://scenes/world/world.tscn").instantiate()
	add_child(_world)


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P16] FAIL: ", msg)


func _ok(msg: String) -> void:
	print("[P16] ", msg)


func _process(_delta: float) -> void:
	_frames += 1
	match _frames:
		20: _setup()
		30: _check_bike_math()
		40: _bike_enter()
		46: _check_bike_enter()
		50: _bike_throttle()
		120: _check_bike_speed()
		125: _bike_steer()
		155: _check_bike_lean()
		160: _check_bike_wheelie()
		170: _bike_exit()
		182: _check_bike_exit()
		184: _check_bike_teardown()
		190: _check_bus_lib()
		195: _check_bus_door_visuals()
		200: _check_bus_board()
		210: _check_bus_alight()
		220: _check_bus_fare_lock()
		223: _check_bus_death_detach()
		225: _check_bus_teardown()
		230: _check_taxi_call()
		242: _check_taxi_board()
		250: _check_taxi_broke()
		260: _event_mugging_return()
		266: _tap_key(KEY_E)
		274: _check_mugging_return()
		280: _event_mugging_keep()
		286: _tap_key(KEY_F)
		294: _check_mugging_keep()
		300: _event_hitchhiker()
		306: _tap_key(KEY_E)
		314: _check_hitchhiker()
		320: _event_breakdown()
		326: _tap_key(KEY_E)
		334: _check_breakdown()
		340: _check_event_persistence()
		350: _crew_setup()
		356: _crew_enter()
		362: _check_crew_board()
		370: _crew_exit()
		376: _check_crew_alight()
		390: _finish()


func _setup() -> void:
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	if _player == null:
		_fail("Kein Spieler")
		return
	Game.money = 500000
	Game.clear_wanted()
	_bike = get_tree().get_first_node_in_group("bike") as SandboxBike
	_bus = get_tree().get_first_node_in_group("transit_bus") as TransitBus
	_taxi = get_tree().get_first_node_in_group("taxi_service") as TaxiService
	_events = get_tree().get_first_node_in_group("random_event_system") as RandomEventSystem
	_gang = get_tree().get_first_node_in_group("gang_system") as GangSystem
	_pool = get_tree().get_first_node_in_group("npc_pool") as NpcPool
	if _bike == null or _bus == null or _taxi == null or _events == null or _gang == null or _pool == null:
		_fail("P16-Subsysteme fehlen in der Welt")
		return
	_player.global_position = ROAD + Vector3(0, 1.0, 6)
	_player.velocity = Vector3.ZERO
	_ok("Spieler + Straße-&-Zufall-Subsysteme bereit")


# ------------------------------------------------------------
# Motorrad
# ------------------------------------------------------------

func _check_bike_math() -> void:
	# Bei Tempo 0 aufrecht.
	if absf(BikeLib.lean_angle(0.0, 0.5)) > 0.001:
		_fail("Lean bei Tempo 0 nicht null")
	# Wächst quadratisch mit der Geschwindigkeit.
	var l5 := BikeLib.lean_angle(5.0, 0.3)
	var l10 := BikeLib.lean_angle(10.0, 0.3)
	if not (l10 > l5 and l5 > 0.0):
		_fail("Lean wächst nicht mit Tempo (%.3f -> %.3f)" % [l5, l10])
	# Vorzeichen folgt der Lenkung.
	if not (BikeLib.lean_angle(8.0, -0.4) < 0.0):
		_fail("Lean-Vorzeichen folgt Lenkung nicht")
	# Begrenzt auf MAX_LEAN (kein Überschlag).
	if BikeLib.lean_angle(40.0, 0.55) > BikeLib.MAX_LEAN + 0.001:
		_fail("Lean überschreitet MAX_LEAN")
	# Kurvenradius: kleine Lenkung = großer Radius.
	if not (BikeLib.turn_radius(0.05) > BikeLib.turn_radius(0.5)):
		_fail("Kurvenradius-Logik falsch")
	# Wheelie-Bedingung: hartes Gas bei Tempo, nicht bei Stillstand.
	if BikeLib.wants_wheelie(1.0, 0.0):
		_fail("Wheelie bei Stillstand")
	if not BikeLib.wants_wheelie(1.0, 8.0):
		_fail("Wheelie bei Gas+Tempo fehlt")
	if BikeLib.wants_wheelie(0.2, 8.0):
		_fail("Wheelie ohne Gas")
	_ok("Motorrad-Mathe OK (Lean quadratisch, Vorzeichen, Cap, Wheelie-Gate)")


func _bike_enter() -> void:
	_bike.global_position = ROAD + Vector3(0, 1.2, 0)
	_bike.linear_velocity = Vector3.ZERO
	_bike.angular_velocity = Vector3.ZERO
	_bike.sleeping = false
	_bike.rotation = Vector3.ZERO
	_bike.on_interact(_player)
	if _bike.is_entry_transitioning():
		if not _player.is_interaction_locked() or not _player.visible:
			_fail("Motorrad-Einstieg muss Spieler sichtbar und Eingabe gesperrt halten")
			return
		_bike._exit()
		if _bike.is_driven() or _player.is_interaction_locked() or not _player.visible:
			_fail("Abbruch des Motorradeinstiegs hat Spielerzustand nicht zurückgesetzt")
			return
		_bike.on_interact(_player)


func _check_bike_enter() -> void:
	if not _bike.is_driven():
		_fail("Motorrad nicht bestiegen")
		return
	if _bike.is_entry_transitioning():
		if not _player.is_interaction_locked() or not _player.visible or _bike._rider.visible:
			_fail("Motorrad-Einstiegsübergang zeigt nicht Spieler statt Fahrer")
			return
		_bike._advance_entry_transition(0.6)
	if _player.process_mode != Node.PROCESS_MODE_DISABLED or _player.visible:
		_fail("Spieler nach Einstieg nicht deaktiviert")
		return
	if not _bike._rider.visible:
		_fail("Fahrer-Mesh nicht sichtbar")
	_ok("Motorrad-Einstieg OK (Übergang, Abbruch, Fahrer sichtbar)")


func _bike_throttle() -> void:
	Input.action_press("move_forward")


func _check_bike_speed() -> void:
	if _bike.engine_force <= 0.0:
		_fail("Motorrad-Schub fehlt bei Gas (engine_force=%.1f)" % _bike.engine_force)
		return
	if _bike.get_speed() < 2.0:
		_fail("Motorrad beschleunigt nicht (speed=%.2f)" % _bike.get_speed())
		return
	_ok("Motorrad-Fahrt OK (Schub %.0f, Tempo %.1f m/s)" % [_bike.engine_force, _bike.get_speed()])


func _bike_steer() -> void:
	Input.action_press("move_left")


func _check_bike_lean() -> void:
	if absf(_bike.get_lean()) < 0.05:
		_fail("Motorrad neigt sich nicht in Kurve (lean=%.3f)" % _bike.get_lean())
		return
	_ok("Motorrad-Kurvenneigung OK (lean=%.2f rad)" % _bike.get_lean())


func _check_bike_wheelie() -> void:
	Input.action_release("move_left")
	if _bike.get_wheelie() < 0.05:
		_fail("Wheelie fehlt bei Gas+Tempo (wheelie=%.3f)" % _bike.get_wheelie())
		return
	_ok("Motorrad-Wheelie OK (pitch=%.2f rad)" % _bike.get_wheelie())


func _bike_exit() -> void:
	Input.action_release("move_forward")
	Input.action_press("interact")


func _check_bike_exit() -> void:
	Input.action_release("interact")
	if _bike.is_driven():
		_fail("Motorrad-Ausstieg fehlgeschlagen")
		return
	if _player.process_mode == Node.PROCESS_MODE_DISABLED or not _player.visible:
		_fail("Spieler nach Ausstieg nicht reaktiviert")
		return
	if _bike.is_exit_transitioning() != _player.is_interaction_locked():
		_fail("Motorrad-Ausstiegsanimation und Eingabe-Lock nicht synchron")
		return
	if _bike.is_exit_transitioning():
		_bike._advance_exit_transition(0.6)
	if _player.is_interaction_locked():
		_fail("Motorrad-Ausstiegs-Lock wurde nicht freigegeben")
		return
	_ok("Motorrad-Ausstieg OK (Übergang und zeitbegrenzter Eingabe-Lock)")


# ------------------------------------------------------------
# BVG-Bus
# ------------------------------------------------------------

func _check_bike_teardown() -> void:
	_bike.on_interact(_player)
	if _bike.is_entry_transitioning():
		_bike._advance_entry_transition(0.6)
	if not _bike.is_driven() or _player.process_mode != Node.PROCESS_MODE_DISABLED or _player.visible:
		_fail("Motorrad-Teardown-Test konnte den Fahrer nicht binden")
		return
	_player._player_dead = true
	_bike._physics_process(1.0 / 60.0)
	_player._player_dead = false
	if _bike.is_driven() or _player.process_mode != Node.PROCESS_MODE_INHERIT or not _player.visible:
		_fail("Motorrad löste Fahrer bei Tod nicht sauber aus")
		return
	_bike.on_interact(_player)
	if _bike.is_entry_transitioning():
		_bike._advance_entry_transition(0.6)
	if not _bike.is_driven():
		_fail("Motorrad konnte nach Todestest nicht erneut betreten werden")
		return
	_bike.queue_free()
	await get_tree().process_frame
	if (
		_player.process_mode != Node.PROCESS_MODE_INHERIT
		or not _player.visible
		or _player.get_camera() == null
		or not _player.get_camera().current
	):
		_fail("Entferntes Motorrad ließ Spieler verborgen oder ohne Kamera zurück")
		return
	_ok("Motorrad-Teardown gibt Fahrer und Spielerkamera frei")


func _check_bus_lib() -> void:
	# Richtungswechsel an den Enden.
	var nx := BusLib.next_index(3, 1, 4)
	if int(nx["idx"]) != 2 or int(nx["dir"]) != -1:
		_fail("Bus-Richtungswechsel falsch")
	# Fahrpreis + Tür-Interlock.
	if BusLib.fare() != 2:
		_fail("Bus-Fahrpreis falsch")
	if BusLib.can_board(true) or not BusLib.can_board(false):
		_fail("Bus-Tür-Interlock falsch")
	_ok("Bus-Mathe OK (Richtungswechsel, Fahrpreis, Tür-Interlock)")


func _check_bus_door_visuals() -> void:
	var bus_state: Dictionary = _bus._buses["M41"]
	var door := bus_state["door"] as TransitDoor
	if door.get_panel_instance_count() != 4 or not door.is_open() or door.get_open_ratio() < 0.99:
		_fail("Bus-Schiebetüren initial offen/Panelzahl falsch")
		return
	door.set_open(false)
	var closing_started := door.is_animating() and not door.is_open() and door.collision_layer == 0
	door.set_open(false, false)
	var closed_instantly := door.get_open_ratio() < 0.01
	door.set_open(true)
	var opening_started := door.is_animating() and door.is_open() and door.collision_layer == 32
	if not closing_started or not closed_instantly or not opening_started:
		_fail("Bus-Tür-Tween und Interlock müssen bei Richtungswechsel reagieren")
		return
	_ok("Bus-Schiebetüren visualisiert (4 Leaf-Instanzen), Öffnen/Schließen getweened")


func _check_bus_board() -> void:
	Game.money = 100
	_bus.force_arrive("M41")
	_bus.board("M41")
	if not _bus.is_riding() or not Game.transit_riding or Game.money != 98:
		_fail("Bus-Einstieg falsch (riding=%s money=%d)" % [_bus.is_riding(), Game.money])
		return
	if not _check_bus_camera_axis_repeat():
		_fail("Bus-Kamera-Achse wiederholt vor Neutralstellung oder löst danach nicht erneut aus")
		return
	var body_mesh := _player.get_body_mesh()
	var transition_started := body_mesh != null and body_mesh.is_vehicle_transition_active()
	if transition_started != _player.is_interaction_locked():
		_fail("Bus-Einstieganimation und Eingabe-Lock müssen gemeinsam starten")
		return
	_bus.alight()
	if not _bus.is_riding() or not Game.transit_riding:
		_fail("Sofortiges Aussteigen unterbrach den Bus-Einstiegsübergang")
		return
	_bus._advance_player_transition(0.6)
	if _player.is_interaction_locked():
		_fail("Bus-Einstieg ließ den Spieler dauerhaft gesperrt")
		return
	_ok("Bus-Einstieg OK (M41, −€2, Fahrt-Flag, Übergang löst Eingabe-Lock)")


func _check_bus_camera_axis_repeat() -> bool:
	var original_events: Array[InputEvent] = []
	for input_event in InputMap.action_get_events(&"camera_toggle"):
		if input_event is InputEventJoypadButton or input_event is InputEventJoypadMotion:
			original_events.append(input_event.duplicate())
	for input_event in InputMap.action_get_events(&"camera_toggle").duplicate():
		if input_event is InputEventJoypadButton or input_event is InputEventJoypadMotion:
			InputMap.action_erase_event(&"camera_toggle", input_event)
	var axis_binding := InputEventJoypadMotion.new()
	axis_binding.axis = JOY_AXIS_RIGHT_X
	axis_binding.axis_value = 1.0
	axis_binding.device = -1
	InputMap.action_add_event(&"camera_toggle", axis_binding)
	Gamepad.joypad_binding_changed.emit(&"camera_toggle")
	var axis_input := InputEventJoypadMotion.new()
	axis_input.axis = JOY_AXIS_RIGHT_X
	axis_input.axis_value = 1.0
	var neutral := axis_input.duplicate() as InputEventJoypadMotion
	neutral.axis_value = 0.0
	Gamepad._input(neutral)
	Gamepad._input(axis_input)
	_bus._unhandled_input(axis_input)
	var first_press_switches := not _bus._ride_cabin_view
	Gamepad._input(axis_input)
	_bus._unhandled_input(axis_input)
	var repeat_suppressed := not _bus._ride_cabin_view
	Gamepad._input(neutral)
	Gamepad._input(axis_input)
	_bus._unhandled_input(axis_input)
	var repress_works := _bus._ride_cabin_view
	Gamepad._input(neutral)
	for input_event in InputMap.action_get_events(&"camera_toggle").duplicate():
		if input_event is InputEventJoypadButton or input_event is InputEventJoypadMotion:
			InputMap.action_erase_event(&"camera_toggle", input_event)
	for input_event in original_events:
		InputMap.action_add_event(&"camera_toggle", input_event)
	Gamepad.joypad_binding_changed.emit(&"camera_toggle")
	return first_press_switches and repeat_suppressed and repress_works


func _check_bus_alight() -> void:
	_bus.force_arrive("M41")
	_bus.alight()
	if _bus.is_riding() or Game.transit_riding:
		_fail("Bus-Ausstieg fehlgeschlagen")
		return
	var body_mesh := _player.get_body_mesh()
	var transition_started := body_mesh != null and body_mesh.is_vehicle_transition_active()
	if transition_started != _player.is_interaction_locked():
		_fail("Bus-Ausstiegsanimation und Eingabe-Lock müssen gemeinsam starten")
		return
	_bus._advance_player_transition(0.6)
	if _player.is_interaction_locked():
		_fail("Bus-Ausstieg ließ den Spieler dauerhaft gesperrt")
		return
	_ok("Bus-Ausstieg OK (am Halt raus, Übergang löst Eingabe-Lock)")


func _check_bus_fare_lock() -> void:
	Game.money = 0
	_bus.force_arrive("M41")
	_bus.board("M41")
	if _bus.is_riding():
		_fail("Bus-Fahrpreis-Sperre fehlt")
		Game.transit_riding = false
		return
	_ok("Bus-Fahrpreis-Sperre OK (€0 → kein Einstieg)")


func _check_bus_death_detach() -> void:
	Game.money = 20
	_bus.force_arrive("M41")
	_bus.board("M41")
	if not _bus.is_riding():
		_fail("Bus-Todestest konnte nicht einsteigen")
		return
	var death_position := _player.global_position
	_player._player_dead = true
	_bus._physics_process(0.01)
	_player._player_dead = false
	if _bus.is_riding() or Game.transit_riding:
		_fail("Bus hielt die Fahrt trotz Tod aktiv")
		return
	if _player.global_position.distance_to(death_position) > 0.01:
		_fail("Bus koppelte den Spieler nach dem Tod weiter an")
		return
	_ok("Bus-Tod löst Fahrt und Kopplung vor dem Respawn")


func _check_bus_teardown() -> void:
	Game.money = 20
	_bus.force_arrive("M41")
	_bus.board("M41")
	if not _bus.is_riding() or not Game.transit_riding:
		_fail("Bus-Teardown-Test konnte nicht einsteigen")
		return
	_bus.queue_free()
	await get_tree().process_frame
	if (
		Game.transit_riding
		or _player.is_interaction_locked()
		or not _player.visible
		or _player.process_mode != Node.PROCESS_MODE_INHERIT
	):
		_fail("Bus-Teardown hinterließ Spieler im gesperrten/unsichtbaren Zustand")
		return
	_bus = null
	_ok("Bus-Teardown stellt Spieler und Fahrt-Flag wieder her")


# ------------------------------------------------------------
# Taxi
# ------------------------------------------------------------

func _check_taxi_call() -> void:
	Game.money = 500000
	_player.global_position = ROAD + Vector3(0, 1.0, 6)
	_taxi.call_taxi()
	if _taxi.get_state() != TaxiService.State.EN_ROUTE:
		_fail("Taxi nicht unterwegs (state=%d)" % _taxi.get_state())
		return
	if _taxi.get_fare() <= TaxiService.BASE_FARE:
		_fail("Taxi-Fahrpreis nicht distanzabhängig (fare=%d)" % _taxi.get_fare())
		return
	_taxi.force_arrive()
	if not _taxi.is_waiting():
		_fail("Taxi kommt nicht an")
		return
	_ok("Taxi-Ruf OK (Anfahrt, Distanz-Fahrpreis €%d, wartet)" % _taxi.get_fare())


func _check_taxi_board() -> void:
	var before := Game.money
	var fare := _taxi.get_fare()
	_taxi.board("taxi")
	if Game.money != before - fare:
		_fail("Taxi-Fahrpreis nicht abgebucht (money=%d, erwartet %d)" % [Game.money, before - fare])
		return
	# Skip-Trip: Spieler am Ziel-POI.
	var dest := BerlinPOI.nearest(_player.global_position)
	if dest.is_empty():
		_fail("Taxi-Ziel fehlt")
		return
	_ok("Taxi-Skip-Trip OK (−€%d, am Ziel %s)" % [fare, str(dest["name"])])


func _check_taxi_broke() -> void:
	Game.money = 0
	_taxi.call_taxi()
	if _taxi.get_state() == TaxiService.State.EN_ROUTE:
		_fail("Taxi fährt trotz Pleite")
		return
	_ok("Taxi-Pleite-Sperre OK (€0 → abgelehnt)")


# ------------------------------------------------------------
# Zufalls-Events
# ------------------------------------------------------------

func _event_mugging_return() -> void:
	Game.clear_wanted()
	Game.money = 1000
	_events.force_spawn(RandomEventLib.Kind.MUGGING, EVENT_P)
	_player.global_position = EVENT_P + Vector3(0, 1.0, 0)
	_events._process(1.0)   # Trigger-Check erzwingen (1 Hz)
	if _events.get_state() != RandomEventSystem.State.TRIGGERED:
		_fail("Überfall nicht ausgelöst (state=%d)" % _events.get_state())


func _check_mugging_return() -> void:
	if Game.money != 1120:
		_fail("Überfall-zurückgeben-Belohnung falsch (money=%d)" % Game.money)
		return
	if Game.wanted_level != 0:
		_fail("Überfall-zurückgeben gibt Wanted")
		return
	_ok("Überfall zurückgeben OK (+€120, kein Wanted)")


func _event_mugging_keep() -> void:
	Game.clear_wanted()
	Game.money = 1000
	_events.force_spawn(RandomEventLib.Kind.MUGGING, EVENT_P)
	_player.global_position = EVENT_P + Vector3(0, 1.0, 0)
	_events._process(1.0)


func _check_mugging_keep() -> void:
	if Game.money != 1600:
		_fail("Überfall-behalten-Belohnung falsch (money=%d)" % Game.money)
		return
	if Game.wanted_level < 1:
		_fail("Überfall-behalten gibt kein Wanted")
		return
	_ok("Überfall behalten OK (+€600, Wanted %d)" % Game.wanted_level)
	Game.clear_wanted()


func _event_hitchhiker() -> void:
	Game.money = 1000
	_events.force_spawn(RandomEventLib.Kind.HITCHHIKER, EVENT_P)
	_player.global_position = EVENT_P + Vector3(0, 1.0, 0)
	_events._process(1.0)


func _check_hitchhiker() -> void:
	if Game.money != 1090:
		_fail("Tramper-Trinkgeld falsch (money=%d)" % Game.money)
		return
	_ok("Tramper OK (+€90, mitgenommen)")


func _event_breakdown() -> void:
	Game.money = 1000
	_events.force_spawn(RandomEventLib.Kind.BREAKDOWN, EVENT_P)
	_player.global_position = EVENT_P + Vector3(0, 1.0, 0)
	_events._process(1.0)


func _check_breakdown() -> void:
	if Game.money != 1150:
		_fail("Pannen-Belohnung falsch (money=%d)" % Game.money)
		return
	_ok("Panne OK (+€150, repariert)")


func _check_event_persistence() -> void:
	# Einweg: alle 3 Typen erledigt, 4 Abschlüsse (Überfall 2×).
	var sd := _events.get_save_data()
	var resolved: Dictionary = sd.get("resolved", {})
	if not (resolved.has(0) and resolved.has(1) and resolved.has(2)):
		_fail("Einweg-Markierung fehlt (resolved=%s)" % str(resolved))
		return
	if int(sd.get("count", 0)) != 4:
		_fail("Event-Zähler falsch (count=%d)" % int(sd.get("count", 0)))
		return
	# Round-Trip: laden stellt den Stand wieder her.
	_events._resolved_kinds = {}
	_events._resolved_count = 0
	_events.load_save_data(sd)
	if _events.get_resolved_count() != 4:
		_fail("Event-Persistenz-Laden fehlgeschlagen")
		return
	_ok("Event-Einweg + Persistenz OK (3 Typen, 4 Abschlüsse, Round-Trip)")


# ------------------------------------------------------------
# Crew im Fahrzeug
# ------------------------------------------------------------

func _crew_setup() -> void:
	_player.global_position = ROAD + Vector3(0, 1.0, 6)
	var n1 := _pool.spawn_npc(_player.global_position + Vector3(3, 0.1, 3), false)
	var n2 := _pool.spawn_npc(_player.global_position + Vector3(5, 0.1, 3), false)
	_gang.recruit(n1)
	_gang.recruit(n2)
	if _gang.get_member_count() != 2:
		_fail("Crew-Setup: Gang nicht 2/3 (%d)" % _gang.get_member_count())
		return
	_crew_car = SandboxVehicle.new()
	_world.add_child(_crew_car)
	_crew_car.global_position = ROAD + Vector3(0, 0.8, 0)
	_ok("Crew-Setup OK (2 Mitglieder, Wagen bereit)")


func _crew_enter() -> void:
	_crew_car.on_interact(_player)
	_gang._update_crew_vehicle()


func _check_crew_board() -> void:
	if not _crew_car.is_driven():
		_fail("Crew-Wagen nicht bestiegen")
		return
	if _gang.get_crew_in_vehicle() != 2:
		_fail("Crew nicht mit eingestiegen (%d im Wagen)" % _gang.get_crew_in_vehicle())
		return
	_ok("Crew-Einstieg OK (2 Mitglieder fahren mit)")


func _crew_exit() -> void:
	_crew_car._exit()
	_gang._update_crew_vehicle()


func _check_crew_alight() -> void:
	if _gang.get_crew_in_vehicle() != 0:
		_fail("Crew nicht ausgestiegen (%d noch im Wagen)" % _gang.get_crew_in_vehicle())
		return
	var following := true
	for m in _gang.get_members():
		if is_instance_valid(m) and m.state != NpcAI.State.FOLLOW:
			following = false
	if not following:
		_fail("Crew folgt nach Ausstieg nicht")
		return
	_ok("Crew-Ausstieg OK (ausgestiegen, folgt wieder)")


func _tap_key(keycode: int) -> void:
	var down := InputEventKey.new()
	down.physical_keycode = keycode
	down.pressed = true
	Input.parse_input_event(down)
	await get_tree().process_frame
	await get_tree().process_frame
	var up := InputEventKey.new()
	up.physical_keycode = keycode
	up.pressed = false
	Input.parse_input_event(up)
	await get_tree().process_frame


func _finish() -> void:
	for a in ["move_forward", "move_back", "move_left", "move_right", "interact", "kick", "jump"]:
		Input.action_release(a)
	if FileAccess.file_exists(Game.SAVE_PATH):
		DirAccess.remove_absolute(Game.SAVE_PATH)
	if _failures.is_empty():
		print("[P16] PASS — alle Checks bestanden (0 Fehler)")
		get_tree().quit(0)
	else:
		print("[P16] FAIL — %d Fehler" % _failures.size())
		get_tree().quit(1)
