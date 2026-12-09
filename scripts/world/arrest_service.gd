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
var _cop_hurt: bool = false        # Phase 29: Cop-Treffer blockiert Ergeben
var _resist_cooldown: float = 0.0  # Phase 30: Sperre nach Widerstand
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
	_cop_hurt = true
	_label.visible = false


func _physics_process(delta: float) -> void:
	if Game.wanted_level < 1:
		if _pursuit > 0.0 or _countdown > 0.0 or _cop_hurt:
			_pursuit = 0.0
			_countdown = 0.0
			_cop_hurt = false
			_label.visible = false
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as PlayerController
	if _player == null or _player.is_dead():
		return
	_resist_cooldown = maxf(0.0, _resist_cooldown - delta)
	# Phase 29: Ergeben (Y) — sofort Busted ohne Countdown/Eskalation.
	if Input.is_action_just_pressed("surrender"):
		try_surrender()
		if Game.wanted_level < 1:
			return
	_pursuit += delta
	_tick_acc += delta
	if _tick_acc < TICK:
		return
	var step := _tick_acc
	_tick_acc = 0.0
	_evaluate(step)


## Phase 29: Ergeben (Y) — on foot + Fäuste + Stillstand + Officer nah
## + 1–2★ + Profil ≤ Violent + kein Cop-Treffer → sofort Busted.
func try_surrender() -> bool:
	if _player == null or _player.is_dead() or _driven_car() != null:
		return false
	var ws := _player.get_weapon_system()
	if ws != null and ws.weapon != null:
		Game.show_hint("Ergeben: erst Waffe holstern (Fäuste)", 2.0)
		return false
	var dist := _nearest_officer_dist(_player.global_position)
	var sp := Vector2(_player.velocity.x, _player.velocity.z).length()
	if not ArrestLib.can_surrender(Game.wanted_level, Game.profile_tier(), dist, sp, _cop_hurt):
		if Game.wanted_level >= 1:
			Game.show_hint("Ergeben nicht möglich — zu weit weg, zu viel Heat oder Cop getroffen", 2.5)
		return false
	Game.show_hint("Du ergibst dich …", 1.5)
	_busted(null)
	return true


## Phase 30: Widerstand — losreißen während der Festnahme. Bricht den
## Countdown ab und erhöht das Wanted um 1 Stern (GTA: resist → +1★).
func _resist_arrest() -> void:
	_countdown = 0.0
	_pursuit = 0.0
	_resist_cooldown = ArrestLib.RESIST_COOLDOWN
	_label.visible = false
	var target := ArrestLib.resist_heat(Game.wanted_level)
	Game.raise_heat_to(target)   # Phase 69: Zielwert, kein Rausch-Faktor
	Game.show_hint("Widerstand! Losgerissen — Fahndung +1★.", 2.5)


## Ein 0,5-s-Schritt: Bedingungen prüfen, Countdown führen, ggf. Busted.
func _evaluate(step: float) -> void:
	# Phase 29: ab Psycho verhaftet die Polizei nicht mehr (schießt tödlich).
	if not ProfileLib.can_arrest(Game.profile_tier()):
		_countdown = 0.0
		_label.visible = false
		return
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
		# Phase 30: Widerstand (GTA IV/V/VI) — loslaufen während laufender
		# Festnahme reißt los, kostet aber +1★. Nur zu Fuß, mit Cooldown.
		if not ok and _countdown > 0.0 and sp > ArrestLib.STOP_SPEED and _resist_cooldown <= 0.0:
			_resist_arrest()
			return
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
	# Phase 29: Waffe in der Hand → Asservatenkammer (vor dem Respawn,
	# damit serialize noch die echte Waffe sieht).
	var cf := get_tree().get_first_node_in_group("confiscation_service")
	var confiscated := false
	if cf != null and cf.has_method("confiscate"):
		cf.call("confiscate", _player)
		confiscated = cf.has_method("has_weapon") and bool(cf.call("has_weapon"))
	# Phase 72: heiße Ware (ab "Beweismittel") wird konfisziert; der
	# Stash im Versteck bleibt unangetastet.
	var taken := Game.confiscate_hot_goods()
	var station := ArrestLib.nearest_station(_player.global_position)
	if car != null:
		car._exit()
		# Phase 28: gefahrenen Wagen einziehen (GTA: Busted → Impound).
		var imp := get_tree().get_first_node_in_group("impound_service")
		if imp != null and imp.has_method("impound"):
			imp.call("impound", car)
	_player.arrest_respawn(station)
	# Phase 69: pro Policy beschlagnahmbare Substanzen (Vorrat + laufender Rausch).
	var drugs := _player.last_confiscated
	var extra := ""
	if not drugs.is_empty():
		extra = " Substanzen beschlagnahmt (%s)." % _drug_text(drugs)
	Game.clear_wanted()
	Game.start_probation()   # Phase 30: Bewährung nach Busted
	_times += 1
	_fines += fine
	_pursuit = 0.0
	_countdown = 0.0
	_cop_hurt = false
	_label.visible = false
	if not taken.is_empty():
		Game.show_hint("VERHAFTET — Kaution €%d, heiße Ware beschlagnahmt (%s).%s Nächste Wache."
			% [fine, GoodsLib.summary(taken), extra], 4.5)
	elif confiscated:
		Game.show_hint("VERHAFTET — Kaution €%d, Waffe beschlagnahmt (Asservatenkammer).%s Nächste Wache."
			% [fine, extra], 4.0)
	else:
		Game.show_hint("VERHAFTET — Kaution €%d, Munition konfisziert.%s Nächste Wache." % [fine, extra], 4.0)


## Beschlagnahme-Hinweis aus einem {id: Stück}-Dict gemäß Policy.
func _drug_text(drugs: Dictionary) -> String:
	var parts: Array[String] = []
	for id in IntoxLib.ids():
		var n := int(drugs.get(id, 0))
		if n > 0 and IntoxLib.confiscate_on_arrest(id):
			parts.append("%s ×%d" % [IntoxLib.name_of(id), n])
	return ", ".join(parts)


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
