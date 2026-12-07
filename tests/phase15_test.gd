extends Node
## ============================================================
## Phase-15-Headless-Test: Flugzeug, Fallschirm, Immobilien.
## Alle Interaktionen über ECHTE Input-Aktionen. Kernbeweise:
##  * Auftrieb trägt das Gewicht bei Rotationstempo (Start ist möglich)
##  * Strömungsabriss bricht den Auftrieb ein
##  * echter Startlauf in isolierter Arena (y=400), echtes Abheben; Ablauf ab
##    Abheben condition-basiert (Physikschritte pro Frame variieren je Runner)
##  * Fallschaden existiert (vorher gab es keinen!) und der Schirm rettet
##  * Öffnen läuft über Zeit, nicht in einem Frame
##  * Landeprognose rechnet identisch zur Nachrechnung
##  * Immobilien zahlen wöchentlich, verwahrlosen und sind Safehouse
## Start: godot --headless --path . res://tests/phase15_test.tscn
## ============================================================

var _frames: int = 0
var _world: Node = null
var _player: PlayerController = null
var _failures: Array[String] = []

const ARENA := Vector3(200, 0, 200)
const ARENA_FLIGHT := Vector3(200, 400, 200)   # isolierte Startbahn-Arena (y=400)
const BAIL_ALT := 80.0
const FALL_HEIGHT := 60.0
var _plane: SandboxPlane = null
var _props: PropertySystem = null
var _airfield: Airfield = null
var _landing_damage: float = -1.0
var _landing_sink: float = -1.0
var _payout_seen: int = 0
var _hp_before_fall: float = 0.0
var _rotate_watch: int = 0  # 0 = warte auf Rotationstempo, 1 = Nase hoch, 2 = fertig
var _alt_base: float = 0.0  # Bodenhöhe der Flug-Arena (Wegpunkte: 400 im isolierten Startlauf)
var _liftoff_done: bool = false


func _ready() -> void:
	print("[P15] Lade Open World …")
	_world = load("res://scenes/world/world.tscn").instantiate()
	add_child(_world)


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P15] FAIL: ", msg)


func _ok(msg: String) -> void:
	print("[P15] ", msg)


func _process(_delta: float) -> void:
	_frames += 1
	if _rotate_watch < 2:
		_flight_watch()
	match _frames:
		20: _setup()
		30: _check_flight_math()
		36: _check_stall()
		42: _check_drag_stability()
		50: _check_airfield()
		70: _check_plane_board()
		80: _start_throttle()
		3000: _watchdog_fail()   # Abheben hängt → laut scheitern statt ewig rollen


## Der gesamte Ablauf nach dem Abheben ist WAYTPUNKT- statt FRAME-basiert:
## Godot läuft je nach Runner unterschiedlich viele Physik-Schritte pro
## gerendertem Frame (lauf1 lief ~150 m hinter lauf2/3) — ein fixer
## Frame-Zähler ist strukturell flaky. Die Kette startet erst, wenn der
## Vogel wirklich abgehoben hat (Zustand 2 des Rotations-Wächters).
func _after_liftoff() -> void:
	if _liftoff_done:
		return
	_liftoff_done = true
	_check_takeoff()
	await _check_gear_and_hud()
	_check_bail()
	await _wait_frames(16)
	_check_freefall()
	await _wait_frames(8)
	_press_deploy()
	await _wait_frames(6)
	_check_opening()
	await _wait_frames(90)
	_check_canopy()
	await _wait_frames(10)
	_check_prediction_parity()
	await _wait_frames(10)
	_press_flare()
	await _wait_frames(40)
	_check_flare()
	await _wait_frames(380)
	_check_soft_landing()
	await _wait_frames(10)
	_check_chute_consumed()
	await _wait_frames(8)
	_check_no_chute_deploy()
	await _wait_frames(8)
	_check_min_height()
	await _wait_frames(8)
	_start_hard_fall()
	await _wait_frames(120)
	_check_fall_damage()
	await _wait_frames(10)
	_check_cut()
	await _wait_frames(16)
	_check_water_landing()
	await _wait_frames(10)
	_check_property_math()
	await _wait_frames(8)
	_check_property_buy()
	await _wait_frames(10)
	_check_property_payout()
	await _wait_frames(12)
	_check_upkeep()
	await _wait_frames(10)
	_check_safehouse()
	await _wait_frames(10)
	_check_shop_chute()
	await _wait_frames(10)
	_check_persistence()
	await _wait_frames(15)
	_finish()


func _wait_frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _watchdog_fail() -> void:
	if _liftoff_done:
		return
	_fail("Startlauf hebt nie ab (Watchdog, 3000 Frames) [%s]" % _diag())
	_finish()


func _build_flight_arena() -> void:
	# Isolierte, freigehaltene Bahn (y = 400, hoch über der Welt): Stadt-NPCs,
	# Gebäude, Landmarken und Bahn-Boden können den Startlauf nicht stören.
	# Gleiche Reibung wie der Bahn-Collider (Rollreibung), breite Platte.
	var body := StaticBody3D.new()
	body.name = "P15TestGround"
	body.collision_layer = 1
	var pm := PhysicsMaterial.new()
	pm.friction = 0.02
	pm.bounce = 0.0
	body.physics_material_override = pm
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(4000.0, 2.0, 4000.0)
	col.shape = bs
	col.position = Vector3(0.0, -1.0, 0.0)   # Oberkante bei y = 0 relativ zum Body
	body.add_child(col)
	_world.add_child(body)
	body.global_position = ARENA_FLIGHT


func _setup() -> void:
	_build_flight_arena()
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	if _player == null:
		_fail("Kein Spieler")
		return
	Game.money = 500000
	_props = get_tree().get_first_node_in_group("property_system") as PropertySystem
	_airfield = get_tree().get_first_node_in_group("airfield") as Airfield
	if _props == null or _airfield == null:
		_fail("PropertySystem/Airfield fehlen in der Welt")
		return
	if _player.get_parachute() == null:
		_fail("Fallschirm fehlt am Spieler")
		return
	_player.global_position = ARENA + Vector3.UP * 1.0
	_player.velocity = Vector3.ZERO
	_player.get_parachute().touchdown.connect(_on_touchdown)
	_ok("Spieler + Luft-/Eigentum-Subsysteme bereit")


func _on_touchdown(damage: float, sink: float) -> void:
	_landing_damage = damage
	_landing_sink = sink


func _release_all() -> void:
	for a in ["sprint", "crouch", "move_forward", "move_back", "move_left", "move_right",
			"cover", "target_switch", "kick", "interact", "landing_gear", "jump", "aim"]:
		Input.action_release(a)


## ECHTER Tastendruck für Aktionen, die in _unhandled_input hängen.
## Input.action_press setzt nur den Aktionszustand und erzeugt KEIN
## InputEvent — _unhandled_input wird dadurch nie ausgelöst.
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


func _revive() -> void:
	_player._player_dead = false
	_player.health = 100.0
	_player.process_mode = Node.PROCESS_MODE_INHERIT
	_player.visible = true


## Voll-Diagnosezeile für Flake-Analyse (erscheint nur in FAIL-Meldungen
## bzw. als Debug-Print bei niedrigen Frame-Nummern).
func _diag() -> String:
	if _plane == null or not is_instance_valid(_plane):
		return "plane=null"
	# Telemetrie + Engine-Timing (beweist Physik-Schritte pro Frame) und
	# ein Vorwärts-Raycast (nennt, was dem Vogel den Weg abschneidet).
	var ray := "ray=?"
	var space := get_viewport().world_3d.direct_space_state
	var origin := _plane.global_position + Vector3.UP * 1.0
	var fwd3 := -_plane.global_transform.basis.z
	var q := PhysicsRayQueryParameters3D.create(origin, origin + fwd3 * 60.0)
	q.exclude = [_plane.get_rid()]
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		ray = "ray=frei(60m)"
	else:
		var c: Object = hit.get("collider")
		ray = "ray=%s@%.0fm" % [str(c).left(80), (hit["position"] as Vector3).distance_to(origin)]
	var bodies := []
	for b in _plane.get_colliding_bodies():
		var s := str(b)
		bodies.append(s.left(60))
	return "pos=(%.1f,%.2f,%.1f) v_tot=%.1f fwd=%.1f km/h yaw=%.1f° aoa=%.2f° thr=%.2f crash=%s sleeping=%s bodies=[%s] phy=%d %s" % [
		_plane.global_position.x, _plane.global_position.y, _plane.global_position.z,
		_plane.linear_velocity.length() * 3.6, _plane.get_airspeed_kmh(),
		rad_to_deg(_plane.rotation.y), rad_to_deg(_plane.get_aoa()), _plane.get_throttle(), str(_plane.is_crashed()),
		str(_plane.sleeping), ",".join(bodies),
		Engine.get_physics_frames(), ray]


# ------------------------------------------------------------
# 1) Flug-Mathematik: Auftrieb, Stall, Selbstaufrichtung
# ------------------------------------------------------------

func _check_flight_math() -> void:
	# Harte Invariante aus der Recherche: Front-Widerstand muss kleiner
	# als der Auftrieb sein, sonst hebt der Vogel nie ab.
	if FlightLib.DRAG.z >= FlightLib.LIFT_FACTOR:
		_fail("Front-Widerstand >= Auftrieb — Start unmöglich")
		return
	var rot := FlightLib.rotation_speed()
	var lvl := FlightLib.level_speed()
	if rot <= 5.0 or rot > 60.0:
		_fail("Rotationstempo unplausibel: %.1f m/s" % rot)
		return
	if lvl <= rot:
		_fail("Horizontalflug-Tempo sollte über dem Rotationstempo liegen")
		return
	# Nase 8° hoch, Strömung waagerecht -> Anstellwinkel 8°.
	var basis := Basis().rotated(Vector3.RIGHT, deg_to_rad(8.0))
	var vel := Vector3(0, 0, -rot)
	var f := FlightLib.forces(basis, vel, 1.0)
	var aoa := float(f["aoa"])
	if absf(rad_to_deg(aoa) - 8.0) > 0.5:
		_fail("Anstellwinkel falsch berechnet: %.2f° statt 8°" % rad_to_deg(aoa))
		return
	var lift: float = Vector3(f["lift"]).y
	var weight := FlightLib.MASS * FlightLib.GRAVITY
	if lift < weight * 0.95:
		_fail("Auftrieb trägt das Gewicht nicht (%.0f N < %.0f N)" % [lift, weight])
		return
	_ok("Flugrechnung: Rotation %.1f m/s, Reiseflug %.1f m/s, AoA %.1f°, Auftrieb %.0f N trägt %.0f N" % [
		rot, lvl, rad_to_deg(aoa), lift, weight])
	var top := FlightLib.top_speed()
	if top > FlightLib.MAX_SPEED * 1.6:
		_fail("Theoretisches Top-Tempo %.1f weit über dem Deckel %.1f" % [top, FlightLib.MAX_SPEED])
		return
	_ok("Tempo-Deckel sinnvoll (Theorie %.1f m/s, Deckel %.1f m/s)" % [top, FlightLib.MAX_SPEED])


func _check_stall() -> void:
	var below := FlightLib.lift_coeff(FlightLib.STALL_ANGLE * 0.9)
	var at := FlightLib.lift_coeff(FlightLib.STALL_ANGLE)
	var above := FlightLib.lift_coeff(FlightLib.STALL_ANGLE * 2.0)
	if not (below < at and above < at):
		_fail("Auftrieb bricht am Stall nicht ein (%.3f / %.3f / %.3f)" % [below, at, above])
		return
	if not FlightLib.is_stalled(FlightLib.STALL_ANGLE * 1.5):
		_fail("Stall-Erkennung greift nicht")
		return
	if FlightLib.control_effect(2.0) >= FlightLib.control_effect(30.0):
		_fail("Ruderwirkung skaliert nicht mit der Fahrt")
		return
	_ok("Strömungsabriss: Beiwert %.2f -> %.2f -> %.2f, Ruder braucht Fahrt" % [below, at, above])


func _check_drag_stability() -> void:
	# Widerstand muss HINTER dem Schwerpunkt angreifen (+Z = hinten,
	# weil vorwärts -Z ist). Das ist die ganze Selbstaufrichtung.
	var basis := Basis()
	var f := FlightLib.forces(basis, Vector3(0, 0, -40.0), 0.0)
	var off: Vector3 = f["drag_offset"]
	if off.z <= 0.0:
		_fail("Widerstand greift nicht hinter dem Schwerpunkt an (z = %.2f)" % off.z)
		return
	var side := FlightLib.forces(basis, Vector3(12.0, 0, -40.0), 0.0)
	if Vector3(side["drag"]).x >= 0.0:
		_fail("Seitenwind erzeugt keine Gegenkraft")
		return
	_ok("Selbstaufrichtung: Widerstand %.2f m hinter CG, Seitenwind wird abgebremst" % off.z)
	if not FlightLib.landing_is_safe(3.0, true):
		_fail("Weiche Landung mit Fahrwerk gilt als Crash")
		return
	if FlightLib.landing_is_safe(12.0, true):
		_fail("Harter Aufschlag gilt als sichere Landung")
		return
	if FlightLib.landing_is_safe(3.0, false):
		_fail("Ohne Fahrwerk sollte die Toleranz enger sein")
		return
	# Ziel-Drehraten müssen aus Moment/Dämpfung folgen (reproduzierbar).
	var pitch_rate := FlightLib.PITCH_TORQUE / FlightLib.ANGULAR_DAMP
	if pitch_rate < 0.2 or pitch_rate > 1.2:
		_fail("Nick-Drehrate unplausibel: %.2f rad/s" % pitch_rate)
		return
	_ok("Landetoleranz ok, Nickrate %.2f rad/s aus Moment/Dämpfung" % pitch_rate)


# ------------------------------------------------------------
# 2) Flugplatz und echter Startlauf
# ------------------------------------------------------------

func _check_airfield() -> void:
	if BerlinPOI.by_id("flugplatz_tempelhof").is_empty():
		_fail("Flugplatz-POI fehlt")
		return
	_player.global_position = _airfield.get_runway_center() + Vector3.UP * 1.0
	_player.velocity = Vector3.ZERO
	_ok("Flugplatz-POI da, Spieler an der Bahn")


func _check_plane_board() -> void:
	if not _airfield.has_plane():
		_fail("Flugzeug nicht gestreamt (Spieler steht an der Bahn)")
		return
	_plane = _airfield.get_plane()
	var space := get_viewport().world_3d.direct_space_state
	var c := _airfield.get_runway_center()
	var q := PhysicsRayQueryParameters3D.create(c + Vector3.UP * 20, c - Vector3.UP * 40, 1)
	if space.intersect_ray(q).is_empty():
		_fail("Startbahn hat keine Kollision")
		return
	_player.global_position = _plane.global_position + Vector3(2.0, 0.0, 0.0)
	_plane.on_interact(_player)
	if not _plane.is_driven():
		_fail("Einsteigen fehlgeschlagen")
		return
	if not _player.get_parachute().has_chute:
		_fail("Beim Einsteigen wurde kein Fallschirm ausgegeben (GTA5-Regel)")
		return
	# Nase muss die Bahn entlang zeigen (+X), nicht heraus.
	var fwd := -_plane.global_transform.basis.z
	if fwd.x < 0.8:
		_fail("Flugzeug zeigt nicht die Bahn entlang (fwd = %s)" % str(fwd.round()))
		return
	_ok("Eingestiegen, Bahn hat Kollision, Schirm bekommen, Nase auf +X")


func _start_throttle() -> void:
	_release_all()
	# Startlauf in der Arena (y=400): physikalisch identisch zum Stadtstart,
	# aber ohne NPCs/Bebauung/Bias. Spieler bleibt im Vogel (deaktiviert).
	_alt_base = ARENA_FLIGHT.y
	_plane.global_position = ARENA_FLIGHT + Vector3(0.0, 1.65, 0.0)
	_plane.rotation = Vector3(0.0, -PI * 0.5, 0.0)   # Bug nach +X
	_plane.linear_velocity = Vector3.ZERO
	_plane.angular_velocity = Vector3.ZERO
	_plane.set_throttle(1.0)


## Rotations-Wächter (Phase 15, Determinismus): der Startlauf wird nach
## PHYSIK statt nach Frame-Zählern gefahren. Der alte Test drückte S bei
## 85 % des Rotationstempos — das reichte zum Rotations-Check, aber bei
## ~92 km/h trug der Auftrieb das Gewicht noch nicht und der Vogel
## schaufelte sich mit dem Rumpfschwanz ins Deck, während der Solver die
## Fahrt deckelte (unter Last laufen mehr Physik-Schritte pro Frame,
## daher flaky je nach CI-Runner). Richtig: bei rotation_speed rotieren
## (8° Anstellwinkel trägt), nach dem Abheben S sofort loslassen,
## sonst nickt der Vogel über 15° AoA in den Strömungsabriss.
func _flight_watch() -> void:
	if _frames < 81 or _plane == null or not is_instance_valid(_plane):
		return
	var rot_kmh := FlightLib.rotation_speed() * 3.6
	if _rotate_watch == 0:
		if _plane.get_airspeed_kmh() >= rot_kmh:
			Input.action_press("move_back")   # S = Nase hoch
			_rotate_watch = 1
			_ok("Rotation eingeleitet bei %.1f km/h (Rotationstempo %.1f, Bahnlänge %.0f m)" % [_plane.get_airspeed_kmh(), rot_kmh, ARENA_FLIGHT.distance_to(_plane.global_position)])
	elif _rotate_watch == 1:
		if _plane.get_altitude() >= _alt_base + 3.0:
			Input.action_release("move_back")
			_rotate_watch = 2
			_ok("Abgehoben bei %.1f km/h — S losgelassen (Bahnlänge %.0f m)" % [_plane.get_airspeed_kmh(), ARENA_FLIGHT.distance_to(_plane.global_position)])
			_after_liftoff()   # async: kompletter Absprung→Finale-Pfad


func _check_takeoff() -> void:
	Input.action_release("move_back")
	if _plane == null or not is_instance_valid(_plane):
		_fail("Flugzeug verschwunden")
		return
	var alt := _plane.get_altitude() - _alt_base
	if alt < 2.5:
		_fail("Flugzeug hebt nicht ab (Höhe %.2f m über Bahn, Fahrt %.1f km/h, AoA %.1f°) [%s]" % [
			alt, _plane.get_airspeed_kmh(), rad_to_deg(_plane.get_aoa()), _diag()])
		return
	_ok("Abgehoben: Höhe %.2f m über Bahn, %.1f km/h, AoA %.1f°" % [
		alt, _plane.get_airspeed_kmh(), rad_to_deg(_plane.get_aoa())])
	# Timing-Härtung: Vorwärtsfahrt sofort stoppen, damit der Vogel im
	# Frame-Abstand bis zum Absprung-Test nicht in Häuser hinter dem
	# Bahnende fliegt (unter Last laufen mehr Physik-Schritte pro Frame).
	# Der Absprung-Test teleportiert ihn danach frisch auf Absprunghöhe.
	_plane.linear_velocity = Vector3.ZERO
	_plane.angular_velocity = Vector3.ZERO


func _check_gear_and_hud() -> void:
	var was := _plane.gear_down
	Input.action_press("landing_gear")
	await get_tree().process_frame
	await get_tree().process_frame
	Input.action_release("landing_gear")
	if _plane.gear_down == was:
		_fail("L schaltet das Fahrwerk nicht [%s]" % _diag())
		return
	_plane.toggle_gear()
	Game._update_air_hud()
	var hud := Game._air_label.text if Game._air_label != null else ""
	if hud.find("HÖHE") < 0 or hud.find("FAHRT") < 0:
		_fail("Luft-HUD zeigt Höhe/Fahrt nicht: '%s'" % hud)
		return
	_ok("Fahrwerk per L, Luft-HUD zeigt Höhe/Fahrt/Gas")


func _check_bail() -> void:
	# Absprung in der Luft: Spieler muss in den Freifall, nicht teleportiert.
	var c := _airfield.get_runway_center()
	_plane.global_position = Vector3(c.x, BAIL_ALT, c.z)
	_plane.linear_velocity = Vector3(0, 0, -18.0)
	Input.action_press("interact")


func _check_freefall() -> void:
	Input.action_release("interact")
	var ch := _player.get_parachute()
	if _plane.is_driven():
		_fail("E hat das Flugzeug nicht verlassen")
		return
	if not ch.is_airborne():
		_fail("Absprung in der Luft landet nicht im Freifall")
		return
	if _player.global_position.y < 20.0:
		_fail("Absprung hat den Spieler auf den Boden teleportiert (y = %.1f)" % _player.global_position.y)
		return
	_ok("Absprung: Freifall in %.0f m Höhe, Schirm bereit" % _player.global_position.y)


# ------------------------------------------------------------
# 3) Fallschirm: Öffnen, Sinkflug, Prognose, Flare, Landung
# ------------------------------------------------------------

func _press_deploy() -> void:
	_hp_before_fall = _player.health
	_tap_key(KEY_F)   # F = Fallschirm in der Luft (Kontext-Regel)


func _check_opening() -> void:
	var ch := _player.get_parachute()
	if not ch.is_canopy():
		_fail("F öffnet den Schirm nicht")
		return
	var frac := ch.open_fraction()
	# Nach ~0,1 s darf er NICHT voll offen sein — das Öffnen muss über
	# Zeit laufen, nicht in einem Frame durchspringen.
	if frac >= 0.99:
		_fail("Schirm war sofort voll offen — Öffnungszeit fehlt")
		return
	if frac <= 0.0:
		_fail("Öffnungsgrad bleibt bei 0")
		return
	_ok("Schirm öffnet über Zeit (%.0f %% nach ~0,1 s)" % (frac * 100.0))


func _check_canopy() -> void:
	var ch := _player.get_parachute()
	if ch.open_fraction() < 0.99:
		_fail("Schirm wird nicht vollständig offen (%.2f)" % ch.open_fraction())
		return
	var sink := -_player.velocity.y
	var want := ParachuteLib.sink_rate(1.0, ch._pitch_in, false)
	if absf(sink - want) > 2.5:
		_fail("Sinkrate weicht von der Lib ab (%.2f vs %.2f)" % [sink, want])
		return
	if sink > ParachuteLib.FREEFALL_SINK * 0.5:
		_fail("Schirm bremst nicht (Sinken %.1f m/s)" % sink)
		return
	_ok("Kappe voll offen, Sinkrate %.2f m/s (Lib sagt %.2f)" % [sink, want])


## PARITÄT: Die Landeprognose muss mit denselben Funktionen rechnen
## wie der echte Flug. Wir spielen die Integration Schritt für Schritt
## nach und vergleichen mit predict_landing.
func _check_prediction_parity() -> void:
	var ch := _player.get_parachute()
	if not ch.has_prediction():
		_fail("Keine Landeprognose berechnet")
		return
	var origin := _player.global_position
	var vel := _player.velocity
	var yaw: float = ch._yaw
	var pitch: float = ch._pitch_in
	var ground_y := origin.y - ch.get_height()
	var res := ParachuteLib.predict_landing(origin, vel, yaw, 1.0, pitch, false, ground_y)
	var p := origin
	var v := vel
	var t := 0.0
	var landed := false
	for i in ParachuteLib.PREDICT_STEPS:
		var target := ParachuteLib.target_velocity(yaw, 1.0, pitch, false)
		v = ParachuteLib.step_velocity(v, target, ParachuteLib.PREDICT_STEP)
		p += v * ParachuteLib.PREDICT_STEP
		t += ParachuteLib.PREDICT_STEP
		if p.y <= ground_y:
			p.y = ground_y
			landed = true
			break
	if not landed or not bool(res["hit"]):
		_fail("Prognose erreicht den Boden nicht")
		return
	var err := Vector3(res["point"]).distance_to(p)
	if err > 0.001:
		_fail("Landeprognose weicht von der Nachrechnung ab (%.5f m)" % err)
		return
	if absf(float(res["time"]) - t) > 0.0001:
		_fail("Prognosezeit weicht ab")
		return
	_ok("Landeprognose-Parität: Fehler %.6f m über %.1f s" % [err, t])


func _press_flare() -> void:
	_release_all()
	Input.action_press("sprint")   # Shift = Präzisionslandung


func _check_flare() -> void:
	var ch := _player.get_parachute()
	if not ch.is_airborne():
		_fail("Vor dem Flare-Test schon gelandet")
		return
	var sink := -_player.velocity.y
	if sink > ParachuteLib.OPEN_SINK:
		_fail("Flare senkt die Sinkrate nicht (%.2f m/s)" % sink)
		return
	_ok("Flare drückt Sinkrate auf %.2f m/s (neutral %.1f)" % [sink, ParachuteLib.OPEN_SINK])
	Input.action_release("sprint")
	# Der Wert des Flare zeigt sich bei hartem Aufschlag: ohne Flare
	# Schaden, mit Flare keiner. Das ist die eigentliche Regel.
	var hard := ParachuteLib.landing_damage(9.0, 1.0, false, false)
	var flared := ParachuteLib.landing_damage(9.0, 1.0, true, false)
	if hard <= 0.0 or flared != 0.0:
		_fail("Flare rettet harte Landung nicht (%.0f vs %.0f HP)" % [hard, flared])
		return
	_ok("Flare-Wert: %.0f HP ohne vs 0 HP mit Präzisionslandung" % hard)


func _check_soft_landing() -> void:
	_release_all()
	var ch := _player.get_parachute()
	if ch.is_airborne():
		_fail("Nach %.1f s Sinkflug immer noch in der Luft (Höhe %.1f m)" % [
			(float(_frames) - 1082.0) / 60.0, ch.get_height()])
		return
	if _landing_damage < 0.0:
		_fail("Keine Landung registriert")
		return
	if _landing_damage > 0.0:
		_fail("Normale Kappen-Landung kostet HP (%.0f bei %.2f m/s)" % [_landing_damage, _landing_sink])
		return
	_ok("Weich gelandet: 0 HP Schaden (Aufschlag %.2f m/s)" % _landing_sink)


func _check_chute_consumed() -> void:
	var ch := _player.get_parachute()
	if ch.is_airborne():
		_fail("Nach der Landung noch in der Luft")
		return
	if ch.has_chute:
		_fail("Schirm ist nicht verbraucht (GTA5: Einweg)")
		return
	_ok("Schirm nach Landung verbraucht (Einweg-Regel)")


func _check_no_chute_deploy() -> void:
	_revive()
	var ch := _player.get_parachute()
	ch.has_chute = false
	_player.global_position = ARENA + Vector3.UP * 80.0
	_player.velocity = Vector3.ZERO
	ch.enter_freefall(Vector3.ZERO)
	if ch.try_deploy():
		_fail("Ohne Schirm lässt sich einer öffnen")
		return
	_ok("Ohne Schirm hilft kein Knopfdruck (GTA5-Regel)")


func _check_min_height() -> void:
	var ch := _player.get_parachute()
	ch.has_chute = true
	_player.global_position = ARENA + Vector3.UP * 4.0
	_player.velocity = Vector3.ZERO
	ch.enter_freefall(Vector3.ZERO)
	if ch.try_deploy():
		_fail("Schirm öffnet unter der Mindesthöhe")
		return
	_ok("Mindesthöhe erzwungen: unter %.0f m öffnet er nicht" % ParachuteLib.MIN_OPEN_HEIGHT)


# ------------------------------------------------------------
# 4) Fallschaden — der Bestandsfund
# ------------------------------------------------------------

func _start_hard_fall() -> void:
	_revive()
	var ch := _player.get_parachute()
	ch.has_chute = false
	ch.reset_on_respawn()
	_player.health = 100.0
	_hp_before_fall = 100.0
	_player.global_position = ARENA + Vector3.UP * FALL_HEIGHT
	_player.velocity = Vector3(0, -25.0, 0)
	_release_all()


func _check_fall_damage() -> void:
	var lost := _hp_before_fall - _player.health
	if lost <= 0.0:
		_fail("Sturz aus %.0f m kostet keine HP — Fallschaden fehlt (Höhe jetzt %.1f)" % [
			FALL_HEIGHT, _player.global_position.y])
		return
	_ok("Fallschaden wirkt: %.0f HP verloren (vorher gab es keinen)" % lost)
	var without := ParachuteLib.landing_damage(20.0, 0.0, false, false)
	var with := ParachuteLib.landing_damage(20.0, 1.0, true, false)
	if without <= with:
		_fail("Schirm reduziert den Schaden nicht")
		return
	_ok("Schirm schützt: %.0f HP ohne vs %.0f HP mit Flare" % [without, with])


func _check_cut() -> void:
	_revive()
	var ch := _player.get_parachute()
	ch.reset_on_respawn()
	ch.has_chute = true
	_player.global_position = ARENA + Vector3.UP * 80.0
	_player.velocity = Vector3.ZERO
	ch.enter_freefall(Vector3.ZERO)
	if not ch.try_deploy():
		_fail("Schirm lässt sich für Kapp-Test nicht öffnen")
		return
	_tap_key(KEY_F)
	# Input.parse_input_event wird erst im nächsten Input-Flush verarbeitet —
	# ein paar Frames warten, sonst prüfen wir vor dem Kappen.
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	if ch.is_canopy():
		_fail("F kappt den Schirm nicht")
		return
	if ch.has_chute:
		_fail("Gekappter Schirm bleibt im Inventar")
		return
	if ch.get_cut_count() < 1:
		_fail("Kapp-Zähler zählt nicht")
		return
	_ok("Schirm gekappt: Freifall, Schirm weg")
	ch.has_chute = true
	ch.enter_freefall(Vector3.ZERO)
	ch.try_deploy()
	ch.damage_chute()
	if ch.is_canopy():
		_fail("Beschuss zerstört den Schirm nicht")
		return
	_ok("Beschuss/Explosion kappt den Schirm (GTA5-Regel)")
	ch.reset_on_respawn()
	_player.global_position = ARENA + Vector3.UP * 1.0
	_player.velocity = Vector3.ZERO


func _check_water_landing() -> void:
	var dry := ParachuteLib.landing_damage(30.0, 0.0, false, false)
	var wet := ParachuteLib.landing_damage(30.0, 0.0, false, true)
	if wet >= dry:
		_fail("Wasserlandung ist nicht gnädiger (%.0f vs %.0f)" % [wet, dry])
		return
	if ParachuteLib.landing_damage(30.0, 1.0, false, true) != 0.0:
		_fail("Wasserlandung mit Schirm sollte schmerzfrei sein")
		return
	_ok("Wasserlandung: %.0f HP trocken vs %.0f HP Wasser, mit Schirm 0" % [dry, wet])


# ------------------------------------------------------------
# 5) Immobilien
# ------------------------------------------------------------

func _check_property_math() -> void:
	if PropertyLib.CATALOG.size() < 6:
		_fail("Zu wenige Immobilien im Katalog")
		return
	for p in PropertyLib.CATALOG:
		var id := str(p["id"])
		var weekly := float(p["weekly"])
		var be := PropertyLib.break_even_weeks(id)
		# Phase 74: Verstecke ohne Einkommen (weekly 0) haben kein Break-even
		# (break_even_weeks -> 0.0); price/0 waere inf und der Vergleich falsch.
		var want := 0.0 if weekly <= 0.0 else float(p["price"]) / weekly
		if absf(be - want) > 0.001:
			_fail("Break-even falsch bei %s" % id)
			return
		var poi := BerlinPOI.by_id(id)
		if poi.is_empty():
			_fail("Immobilie %s hat kein POI-Schild" % id)
			return
		if Vector3(poi["pos"]).distance_to(Vector3(p["pos"])) > 0.01:
			_fail("POI-Schild und Besitz liegen auseinander bei %s" % id)
			return
	if PropertyLib.upkeep_factor(0.0) < 0.999:
		_fail("Frisch gewartet sollte volle Rate geben")
		return
	if PropertyLib.upkeep_factor(30.0) > PropertyLib.MIN_UPKEEP + 0.001:
		_fail("Verfall unterschreitet den Tiefpunkt")
		return
	_ok("Immobilien-Rechnung: %d Objekte, Break-even korrekt, Schild-Lagen identisch" % PropertyLib.CATALOG.size())


func _check_property_buy() -> void:
	var id := "prop_kneipe_kreuzberg"
	var price := int(PropertyLib.by_id(id)["price"])
	var before := Game.money
	if not _props.buy(id):
		_fail("Kauf fehlgeschlagen")
		return
	if Game.money != before - price:
		_fail("Kauf zieht falschen Preis ab (%d)" % (before - Game.money))
		return
	if not _props.is_owned(id):
		_fail("Besitz nicht registriert")
		return
	if _props.buy(id):
		_fail("Doppelkauf möglich")
		return
	Game.money = 10
	if _props.buy("prop_club_friedrichshain"):
		_fail("Kauf ohne Geld möglich")
		return
	Game.money = 500000
	_ok("Kauf: € %d abgebucht, Besitz registriert, Doppelkauf und Pleite blockiert" % price)


func _check_property_payout() -> void:
	var dn := get_tree().get_first_node_in_group("day_night")
	if dn == null:
		_fail("DayNight fehlt — keine Wochenzeit")
		return
	var id := "prop_kneipe_kreuzberg"
	var rec: Dictionary = _props.owned[id]
	var now := float(dn.call("get_total_hours"))
	rec["hours_bought"] = now - PropertyLib.WEEK_HOURS - 1.0
	rec["hours_service"] = now
	_props.owned[id] = rec
	var before := Game.money
	_payout_seen = 0
	_props.payout.connect(func(a: int, _w: int) -> void: _payout_seen = a, CONNECT_ONE_SHOT)
	_props._tick()
	var want := PropertyLib.weekly_payout(id, 0.0)
	if _payout_seen != want:
		_fail("Wochenauszahlung falsch (%d statt %d)" % [_payout_seen, want])
		return
	if Game.money != before + want:
		_fail("Miete nicht gutgeschrieben")
		return
	var mid := Game.money
	_props._tick()
	if Game.money != mid:
		_fail("Wochenrate wird pro Tick statt pro Woche gezahlt")
		return
	_ok("Wochenmiete: € %d einmalig, kein Doppelzahlen im selben Wochenfenster" % want)


func _check_upkeep() -> void:
	var id := "prop_kneipe_kreuzberg"
	var dn := get_tree().get_first_node_in_group("day_night")
	var now := float(dn.call("get_total_hours"))
	var rec: Dictionary = _props.owned[id]
	rec["hours_service"] = now - 20.0 * 24.0
	_props.owned[id] = rec
	var days := _props.days_since_service(id)
	if days < 19.0:
		_fail("Service-Alter falsch berechnet (%.1f Tage)" % days)
		return
	var full := int(PropertyLib.by_id(id)["weekly"])
	var reduced := PropertyLib.weekly_payout(id, days)
	if reduced >= full:
		_fail("Verwahrlosung senkt die Rate nicht")
		return
	if reduced < int(round(full * PropertyLib.MIN_UPKEEP)) - 1:
		_fail("Rate fällt unter den Tiefpunkt")
		return
	if not _props.service(id):
		_fail("Instandhaltung fehlgeschlagen")
		return
	if _props.days_since_service(id) > 0.1:
		_fail("Service setzt das Alter nicht zurück")
		return
	_ok("Verfall: € %d -> € %d nach 20 Tagen, Instandhaltung stellt volle Rate her" % [full, reduced])


func _check_safehouse() -> void:
	var id := "prop_werkstatt_neukoelln"
	if not _props.buy(id):
		_fail("Safehouse-Kauf fehlgeschlagen")
		return
	if not _props.set_safehouse(id):
		_fail("Safehouse lässt sich nicht setzen")
		return
	var sp := _props.get_safehouse_position()
	if sp == Vector3.ZERO:
		_fail("Safehouse-Position ist leer")
		return
	_revive()
	_player.global_position = ARENA + Vector3.UP * 1.0
	_player._respawn()
	if _player.global_position.distance_to(sp) > 0.5:
		_fail("Respawn landet nicht im Safehouse (%s)" % str(_player.global_position))
		return
	if _props.set_safehouse("nicht_vorhanden"):
		_fail("Nicht besessenes Objekt kann Safehouse werden")
		return
	_ok("Safehouse: Respawn am gekauften Objekt, Fremdes abgelehnt")


func _check_shop_chute() -> void:
	var svc := get_tree().get_first_node_in_group("poi_service")
	if svc == null or not svc.has_method("_buy_chute"):
		_fail("Fallschirm-Kauf fehlt im POI-Service")
		return
	var ch := _player.get_parachute()
	ch.has_chute = false
	Game.money = 1000
	svc.call("_buy_chute")
	if not ch.has_chute:
		_fail("Späti verkauft keinen Fallschirm")
		return
	if Game.money != 1000 - ParachuteLib.PRICE:
		_fail("Schirm-Kauf zieht falschen Preis ab (%d)" % Game.money)
		return
	var mid := Game.money
	svc.call("_buy_chute")
	if Game.money != mid:
		_fail("Zweiter Schirm wird berechnet, obwohl einer da ist")
		return
	_ok("Fallschirm-Kauf: € %d, kein Doppelkauf" % ParachuteLib.PRICE)


func _check_persistence() -> void:
	var ch := _player.get_parachute()
	ch.has_chute = true
	var data := Game.get_air_save_data()
	if not data.has("property") or not data.has("chute"):
		_fail("Spielstand hat keinen Luft-/Eigentums-Block")
		return
	var pd: Dictionary = data["property"]
	var owned_before := _props.get_owned_ids().size()
	var income_before := _props.total_income
	var safe_before := _props.safehouse_id
	if (pd.get("owned", {}) as Dictionary).size() != owned_before:
		_fail("Besitz nicht vollständig gespeichert")
		return
	ch.has_chute = false
	_props.owned = {}
	_props.safehouse_id = ""
	_props.total_income = 0
	Game.apply_air_save_data(data)
	if not ch.has_chute:
		_fail("Schirm-Besitz nicht geladen")
		return
	if _props.get_owned_ids().size() != owned_before:
		_fail("Besitz nicht geladen (%d statt %d)" % [_props.get_owned_ids().size(), owned_before])
		return
	if _props.safehouse_id != safe_before:
		_fail("Safehouse nicht geladen")
		return
	if _props.total_income != income_before:
		_fail("Gesamteinnahmen nicht geladen")
		return
	_props.load_save_data({"owned": {"geist_objekt": {"hours_bought": 0.0}}, "safehouse": "geist_objekt"})
	if _props.is_owned("geist_objekt"):
		_fail("Unbekannte Immobilien-ID wird übernommen")
		return
	if _props.safehouse_id != "":
		_fail("Geister-Safehouse bleibt gesetzt")
		return
	_ok("Persistenz: %d Objekte + Safehouse + Einnahmen + Schirm gespeichert/geladen, Geister-IDs ignoriert" % owned_before)
	_release_all()


func _finish() -> void:
	if FileAccess.file_exists(Game.SAVE_PATH):
		DirAccess.remove_absolute(Game.SAVE_PATH)
	if _failures.is_empty():
		print("[P15] PASS — alle Checks bestanden (0 Fehler)")
		get_tree().quit(0)
	else:
		print("[P15] FAIL — %d Fehler" % _failures.size())
		get_tree().quit(1)
