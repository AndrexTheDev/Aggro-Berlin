class_name ArrestService
extends Node
## ============================================================
## ArrestService — Verhaftung/Busted (Phase 27)
## ------------------------------------------------------------
## GTA V (GTA Wiki [1][3]): 1★ hält an, Fahrzeug-Verhaftung nach
## ~1 min Verfolgung OHNE Cop-Treffer + Stillstand. Busted =
## nächstes Revier, Kaution, Munition konfisziert, Wanted weg.
## Berlin: 0,5-s-Tick nur bei Wanted ≥1; zu Fuß 1–2★ + Officer ≤3 m
## + Stillstand, im Wagen 60 s Verfolgung + Streifenwagen ≤10 m +
## Stillstand → 3 s Countdown → Busted. Cop-Treffer resettet alles.
## ------------------------------------------------------------
## PERFORMANCE: 1 Node, kein Body/Mesh. Tick 0,5 s nur bei Wanted;
## Nähe-Scan über bestehende Gruppen (npc/vehicle), keine neuen Bodies.
## ============================================================

const TICK := 0.5

var _pursuit: float = 0.0          # s Verfolgung ohne Cop-Treffer
var _tick_acc: float = 0.0         # Akkumulator für den 0,5-s-Check
var _countdown: float = 0.0        # s laufende Festnahme
var _times: int = 0
var _fines: int = 0
var _player: PlayerController = null
var _canvas: CanvasLayer = null
var _label: Label = null


func _ready() -> void:
	add_to_group("arrest_service")
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	Game.police_hurt.connect(_on_police_hurt)
	_build_hud()


func _build_hud() -> void:
	_canvas = CanvasLayer.new()
	_canvas.layer = 12
	add_child(_canvas)
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 16)
	_label.position = Vector2(20, 600)
	_label.visible = false
	_canvas.add_child(_label)


## GTA "without hurting any cop": jeder Cop-Treffer wirft die
## Verfolgungs-Uhr zurück und bricht eine laufende Festnahme ab.
func _on_police_hurt() -> void:
	_pursuit = 0.0
	_countdown = 0.0
	_label.visible = false


func _physics_process(delta: float) -> void:
	if Game.wanted_level < 1:
		if _pursuit > 0.0 or _countdown > 0.0:
			_pursuit = 0.0
			_countdown = 0.0
			_label.visible = false
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as PlayerController
	if _player == null or _player.is_dead():
		return
	_pursuit += delta
	_tick_acc += delta
	if _tick_acc < TICK:
		return
	var step := _tick_acc
	_tick_acc = 0.0
	_evaluate(step)


## Ein 0,5-s-Schritt: Bedingungen prüfen, Countdown führen, ggf. Busted.
func _evaluate(step: float) -> void:
	var car := _driven_car()
	var ok := false
	if car != null:
		var pd := _nearest_police_car_dist(car.global_position)
		# "Stillstand" = horizontale Geschwindigkeit (Federungs-Bounce zählt nicht).
		var hspeed := Vector2(car.linear_velocity.x, car.linear_velocity.z).length()
		ok = ArrestLib.can_arrest_car(Game.wanted_level, _pursuit, pd, hspeed)
	else:
		var pd := _nearest_officer_dist(_player.global_position)
		var sp := Vector2(_player.velocity.x, _player.velocity.z).length()
		ok = ArrestLib.can_arrest_foot(Game.wanted_level, pd, sp)
	if ok:
		_countdown += step
		if _countdown >= ArrestLib.COUNTDOWN:
			_busted(car)
			return
	else:
		_countdown = 0.0
	_label.visible = _countdown > 0.0
	if _label.visible:
		_label.text = "🚔 Festnahme in %.1f s — stehen bleiben = aufgeben" % (ArrestLib.COUNTDOWN - _countdown)


func _busted(car: SandboxVehicle) -> void:
	var fine := ArrestLib.fine_for(Game.wanted_level, Game.money)
	Game.spend_money(fine)
	var station := ArrestLib.nearest_station(_player.global_position)
	if car != null:
		car._exit()
		# Phase 28: gefahrenen Wagen einziehen (GTA: Busted → Impound).
		var imp := get_tree().get_first_node_in_group("impound_service")
		if imp != null and imp.has_method("impound"):
			imp.call("impound", car)
	_player.arrest_respawn(station)
	Game.clear_wanted()
	_times += 1
	_fines += fine
	_pursuit = 0.0
	_countdown = 0.0
	_label.visible = false
	Game.show_hint("VERHAFTET — Kaution €%d, Munition konfisziert. Nächste Wache." % fine, 4.0)


func _driven_car() -> SandboxVehicle:
	for n in get_tree().get_nodes_in_group("vehicle"):
		var v := n as SandboxVehicle
		if v != null and v.is_driven():
			return v
	return null


func _nearest_officer_dist(pos: Vector3) -> float:
	var best := 1e9
	for n in get_tree().get_nodes_in_group("npc"):
		var ai := n as NpcAI
		if ai == null or not ai.is_police or ai.is_noose or ai.is_gang:
			continue
		if ai.process_mode == Node.PROCESS_MODE_DISABLED:
			continue
		best = minf(best, ai.global_position.distance_to(pos))
	return best


func _nearest_police_car_dist(pos: Vector3) -> float:
	var best := 1e9
	for n in get_tree().get_nodes_in_group("vehicle"):
		var v := n as SandboxVehicle
		if v != null and v.is_police_car:
			best = minf(best, v.global_position.distance_to(pos))
	return best


func get_save_data() -> Dictionary:
	return {"times": _times, "fines": _fines}


func load_save_data(d: Dictionary) -> void:
	_times = int(d.get("times", 0))
	_fines = int(d.get("fines", 0))


func get_pursuit_time() -> float:
	return _pursuit


func get_countdown() -> float:
	return _countdown


func get_times() -> int:
	return _times


func get_fines() -> int:
	return _fines
