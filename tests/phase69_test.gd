extends Node
## ============================================================
## Phase-69-Headless-Test: Rausch & Kater — Katalog, Kurven (Anstieg/
## Plateau/Abfall, Kater), Effektvektor + Klemmen, Mischrausch, Toleranz,
## IntoxSystem (Einnahme, Vorrat, Zeit, Hinweise), Anbindung an
## BodySystem/Game/DayNight/PlayerController, POI- und Hehler-Menü,
## Busted/Respawn/Bett, Audio (Herzschlag/Tinnitus), Persistenz.
## Start: godot --headless --path . res://tests/phase69_test.tscn
## ============================================================

var _frames: int = 0
var _world: Node = null
var _player: PlayerController = null
var _body: BodySystem = null
var _ix: IntoxSystem = null
var _dn: DayNight = null
var _poi: POIService = null
var _fence: FenceSystem = null
var _failures: Array[String] = []
var _done: Dictionary = {}
## Jeder Check muss sich am Ende markieren — ein Laufzeitfehler bricht die
## Funktion vorher ab und würde sonst unbemerkt als "grün" durchgehen.
const CHECKS: Array[String] = [
	"setup", "catalog", "curve", "effects", "tolerance", "system", "time", "body",
	"world", "poi", "fence", "busted", "respawn", "audio", "save",
]

const TRACK := Vector3(220, 1.0, 0)


func _ready() -> void:
	print("[P69] Lade Open World …")
	_world = load("res://scenes/world/world.tscn").instantiate()
	add_child(_world)


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P69] FAIL: ", msg)


func _ok(msg: String) -> void:
	print("[P69] ", msg)


func _mark(id: String) -> void:
	_done[id] = true


func _near(a: float, b: float, eps: float = 0.0005) -> bool:
	return absf(a - b) <= eps


func _process(_delta: float) -> void:
	_frames += 1
	match _frames:
		20: _setup()
		30: _check_catalog()
		40: _check_curve()
		50: _check_effects()
		60: _check_tolerance()
		70: _check_system()
		80: _check_time()
		90: _check_body()
		100: _check_world()
		110: _check_poi()
		120: _check_fence()
		130: _check_busted()
		140: _check_respawn()
		150: _check_audio()
		160: _check_save()
		170: _finish()


## Ausgangszustand: nüchtern, unverletzt, keine Fahndung.
func _reset() -> void:
	_ix.reset()
	_body.reset()
	Game.clear_wanted()
	Game.crime_aggro = 0.0
	Game.shake_trauma = 0.0
	_player.health = 100.0
	_player.velocity = Vector3.ZERO


# ------------------------------------------------------------
# Setup
# ------------------------------------------------------------

func _setup() -> void:
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	_body = get_tree().get_first_node_in_group("body_system") as BodySystem
	_ix = get_tree().get_first_node_in_group("intox_system") as IntoxSystem
	_dn = get_tree().get_first_node_in_group("day_night") as DayNight
	_poi = get_tree().get_first_node_in_group("poi_service") as POIService
	_fence = get_tree().get_first_node_in_group("fence_system") as FenceSystem
	if _player == null or _body == null or _ix == null or _dn == null or _poi == null or _fence == null:
		_fail("Spieler/BodySystem/IntoxSystem/DayNight/POIService/FenceSystem fehlen")
		return
	# Deterministisch: nur explizite force_tick()-Aufrufe verändern den Zustand.
	_ix.set_physics_process(false)
	_body.set_physics_process(false)
	var cs := _player.get_clothing_system()
	if cs != null:
		cs.set_physics_process(false)
	_body.cold_stress = 0.0
	_body.cold_factor = 1.0
	_body.mobility = 1.0
	# Geladener Spielstand (Slice-Lauf) darf nichts mitbringen.
	Game.apply_phase69_save_data({})
	_dn.set_hour(12.0)
	_dn.set_day(0)
	_reset()   # setzt auch die Rausch-Uhr auf die eben gesetzte Spielzeit
	Game.money = 1000
	_player.global_position = TRACK
	_check_remappable_consumable_actions()
	_ok("Spieler + IntoxSystem bereit (Ticks angehalten, Zustand geleert)")
	_mark("setup")


func _check_remappable_consumable_actions() -> void:
	var expected_keys := {
		&"use_bandage": KEY_N,
		&"use_painkiller": KEY_B,
		&"take_substance": KEY_M,
	}
	var valid := true
	for action in expected_keys:
		var has_default := false
		if InputMap.has_action(action):
			for event in InputMap.action_get_events(action):
				if event is InputEventKey and (event as InputEventKey).physical_keycode == int(expected_keys[action]):
					has_default = true
					break
		if not has_default:
			valid = false
			_fail("Aktion %s fehlt oder hat falsche Standardtaste" % action)
		for conflicting_action in [&"pour_alcohol", &"ignite", &"lasso"]:
			if not InputMap.has_action(conflicting_action):
				continue
			for conflicting_event in InputMap.action_get_events(conflicting_action):
				if conflicting_event is InputEventKey and (conflicting_event as InputEventKey).physical_keycode == int(expected_keys[action]):
					valid = false
					_fail("Tastenkollision: %s und %s" % [action, conflicting_action])
	if valid:
		_ok("Verband/Schmerzmittel/Vorrat nutzen remappbar (N/B/M)")


# ------------------------------------------------------------
# Katalog
# ------------------------------------------------------------

func _check_catalog() -> void:
	var problems := IntoxLib.catalog_problems()
	if not problems.is_empty():
		_fail("Katalog-Probleme: %s" % ", ".join(problems))
		return
	if IntoxLib.SUBSTANCES.size() != 7 or IntoxLib.CLASSES.size() != 4 or IntoxLib.KEYS.size() != 13:
		_fail("Katalog-Umfang falsch (%d Substanzen, %d Klassen, %d Schlüssel)"
			% [IntoxLib.SUBSTANCES.size(), IntoxLib.CLASSES.size(), IntoxLib.KEYS.size()])
		return
	var illegal := IntoxLib.illegal_use_ids()
	if illegal.size() != 2 or illegal[0] != "speed" or illegal[1] != "pille":
		_fail("Illegale Substanzen falsch: %s" % ", ".join(illegal))
		return
	if IntoxLib.price_of("alk_bier") != 2 or IntoxLib.price_of("alk_korn") != 4 \
			or IntoxLib.price_of("beruhigung") != 18 or IntoxLib.price_of("koffein") != 6 \
			or IntoxLib.price_of("speed") != 35 or IntoxLib.price_of("pille") != 40 \
			or IntoxLib.price_of("tabak") != 8:
		_fail("Preise falsch")
		return
	if not IntoxLib.can_buy_at_retail("alk_bier") or not IntoxLib.can_buy_at_retail("tabak") \
			or IntoxLib.can_buy_at_retail("speed") or not IntoxLib.is_use_illegal("pille") \
			or not IntoxLib.can_buy_at_fence("speed") or IntoxLib.is_use_illegal("tabak") \
			or IntoxLib.confiscate_on_arrest("tabak") or not IntoxLib.confiscate_on_arrest("pille") \
			or IntoxLib.is_substance("koks") or IntoxLib.class_of("speed") != "stimulans" \
			or IntoxLib.class_of("pille") != "party" or IntoxLib.class_of("tabak") != "stimulans" \
			or IntoxLib.name_of("alk_bier") != "Sternburg Export":
		_fail("Substanz-Policy oder Stammdaten falsch")
		return
	# Policy-Dimensionen sind unabhängig: nicht strafbare Einnahme, Fence-Bezug
	# und keine Beschlagnahme lassen sich getrennt ausdrücken.
	var cannabis_policy := {
		"use_illegal": false,
		"purchase_channels": [IntoxLib.CHANNEL_FENCE],
		"confiscate_on_arrest": false,
	}
	if not IntoxLib.policy_problems(cannabis_policy).is_empty():
		_fail("Unabhängige Einnahme-/Verkaufs-/Beschlagnahme-Policy nicht darstellbar")
		return
	var invalid_policies: Array[Dictionary] = [
		{"use_illegal": false, "purchase_channels": [IntoxLib.CHANNEL_RETAIL, IntoxLib.CHANNEL_RETAIL], "confiscate_on_arrest": false},
		{"use_illegal": false, "purchase_channels": ["unbekannt"], "confiscate_on_arrest": false},
		{"purchase_channels": [IntoxLib.CHANNEL_RETAIL], "confiscate_on_arrest": false},
	]
	for invalid_policy in invalid_policies:
		if IntoxLib.policy_problems(invalid_policy).is_empty():
			_fail("Policy-Validator akzeptiert fehlerhafte Policy: %s" % str(invalid_policy))
			return
	var classes := {}
	for s in IntoxLib.SUBSTANCES:
		classes[str(s["class"])] = true
	if classes.size() != 4:
		_fail("Nicht alle 4 Klassen belegt")
		return
	_ok("Katalog OK (7 Substanzen, 4 Klassen, 13 Effekt-Schlüssel, illegal: Speed/Pille)")
	_mark("catalog")


# ------------------------------------------------------------
# Kurven
# ------------------------------------------------------------

func _check_curve() -> void:
	var bier := IntoxLib.by_id("alk_bier")   # onset 6, peak 40, duration 150, comedown 75
	if IntoxLib.level(bier, -5.0) != 0.0 or IntoxLib.level(bier, 0.0) != 0.0:
		_fail("level(): vor der Einnahme nicht 0")
		return
	if not _near(IntoxLib.level(bier, 3.0), 0.5):     # smoothstep(0, 6, 3)
		_fail("level(): Anstieg nicht smoothstep (%.3f bei 3 s)" % IntoxLib.level(bier, 3.0))
		return
	if not _near(IntoxLib.level(bier, 6.0), 1.0) or not _near(IntoxLib.level(bier, 26.0), 1.0) \
			or not _near(IntoxLib.level(bier, 45.9), 1.0):
		_fail("level(): Plateau nicht 1,0")
		return
	if not _near(IntoxLib.level(bier, 46.0 + 75.0), 0.5):   # linearer Abfall über 150 s
		_fail("level(): Abfall nicht linear (%.3f)" % IntoxLib.level(bier, 121.0))
		return
	if IntoxLib.level(bier, 196.0) != 0.0 or IntoxLib.level(bier, 400.0) != 0.0:
		_fail("level(): nach dem Rausch nicht 0")
		return
	# Kater: Anstieg über 25 % von 75 s, linearer Abfall.
	if IntoxLib.down_level(bier, 100.0) != 0.0 or IntoxLib.down_level(bier, 196.0) != 0.0:
		_fail("down_level(): vor dem Kater nicht 0")
		return
	if not _near(IntoxLib.down_level(bier, 196.0 + 75.0 * 0.25), 1.0):
		_fail("down_level(): Spitze nicht bei 25 %% der Kater-Dauer (%.3f)" % IntoxLib.down_level(bier, 214.75))
		return
	if not _near(IntoxLib.down_level(bier, 196.0 + 75.0 * 0.625), 0.5):
		_fail("down_level(): Abfall nicht linear (%.3f)" % IntoxLib.down_level(bier, 242.875))
		return
	if IntoxLib.down_level(bier, 271.0) != 0.0 or not _near(IntoxLib.total_time(bier), 271.0):
		_fail("down_level()/total_time(): Ende falsch (%.1f)" % IntoxLib.total_time(bier))
		return
	# Kater-Dauer × (1 + Toleranz), gedeckelt auf 120 s.
	if not _near(IntoxLib.down_duration(bier, 0.0), 75.0) or not _near(IntoxLib.down_duration(bier, 0.6), 120.0) \
			or not _near(IntoxLib.down_duration(IntoxLib.by_id("speed"), 0.6), 96.0) \
			or not _near(IntoxLib.down_duration(IntoxLib.by_id("pille"), 0.6), 120.0) \
			or not _near(IntoxLib.down_duration(IntoxLib.by_id("koffein"), 0.2), 24.0):
		_fail("down_duration(): Toleranz-Faktor/Deckel falsch")
		return
	_ok("Kurven OK (smoothstep-Anstieg, Plateau, linearer Abfall, Kater 25 %%/linear, Deckel 120 s)")
	_mark("curve")


# ------------------------------------------------------------
# Effektvektor + Klemmen + Mischrausch
# ------------------------------------------------------------

func _dose(id: String, t: float, scale: float = 1.0, tol: float = 0.0) -> Dictionary:
	return {"id": id, "t": t, "scale": scale, "tol": tol}


## Test-only helper: construct stock then consume it, bypassing storefront UX.
func _take_from_fence_stock(id: String) -> bool:
	return _ix.add_stock(id, 1) and _ix.take(id)


func _check_effects() -> void:
	var zero := IntoxLib.effects([])
	for k in IntoxLib.KEYS:
		if not zero.has(k) or float(zero[k]) != 0.0:
			_fail("effects([]): Schlüssel %s fehlt/ungleich 0" % k)
			return
	if zero.has("mixed"):
		_fail("effects([]): Mischrausch ohne Substanzen")
		return
	# Plateau: Effektvektor = Katalog-fx (ungeskaliert).
	var fx := IntoxLib.effects([_dose("alk_bier", 26.0)])
	var cat: Dictionary = IntoxLib.by_id("alk_bier")["fx"]
	for k in cat:
		if not _near(float(fx[k]), float(cat[k])):
			_fail("effects(): Plateau ≠ Katalog-fx (%s: %.3f statt %.3f)" % [str(k), float(fx[k]), float(cat[k])])
			return
	if fx.has("mixed") or IntoxLib.is_mixed([_dose("alk_bier", 26.0)]):
		_fail("effects(): eine Substanz ist kein Mischrausch")
		return
	# Toleranz skaliert die Wirkung.
	var half := IntoxLib.effects([_dose("alk_bier", 26.0, 0.4)])
	if not _near(float(half["spread"]), 0.06) or not _near(float(half["sway"]), 0.10):
		_fail("effects(): Toleranz-Skalierung falsch (spread %.3f)" % float(half["spread"]))
		return
	# Kater addiert sich: Rausch vorbei (t = 196 + 18,75), Kater auf dem Höhepunkt.
	var kater := IntoxLib.effects([_dose("alk_bier", 214.75)])
	if float(kater["stamina_regen"]) >= 0.0 or not _near(float(kater["stamina_regen"]), -0.35):
		_fail("effects(): Kater liefert nicht den down-Vektor (%.3f)" % float(kater["stamina_regen"]))
		return
	# Klemmen: 6× Bier (Plattform) — speed −0,18 → −0,15, spread 0,9 → 0,5,
	# sway 1,5 → 0,6, fov −6 → −5, sat −0,18 → −0,10, pain 4,2 → 1,0.
	var many: Array = []
	for i in 6:
		many.append(_dose("alk_bier", 26.0))
	var m := IntoxLib.effects(many)
	if not _near(float(m["speed"]), -0.15) or not _near(float(m["spread"]), 0.50) \
			or not _near(float(m["sway"]), 0.60) or not _near(float(m["fov"]), -5.0) \
			or not _near(float(m["sat"]), -0.10) or not _near(float(m["pain"]), 1.0) \
			or not _near(float(m["vignette"]), 0.30):
		_fail("effects(): Klemmen greifen nicht (%s)" % str(m))
		return
	# Mischrausch: 3 verschiedene Substanzen → spread +0,20, sway +0,30, stamina_regen −0,30.
	var mix := IntoxLib.effects([_dose("koffein", 30.0), _dose("beruhigung", 30.0), _dose("pille", 30.0)])
	if not _near(float(mix.get("mixed", 0.0)), 1.0):
		_fail("effects(): Mischrausch-Flag fehlt")
		return
	if not _near(float(mix["spread"]), 0.04 - 0.20 + 0.12 + 0.20) or not _near(float(mix["sway"]), 0.05 + 0.20 + 0.30) \
			or not _near(float(mix["stamina_regen"]), 0.25 - 0.20 - 0.30):
		_fail("effects(): Mischrausch-Zuschlag falsch (spread %.3f, sway %.3f, regen %.3f)"
			% [float(mix["spread"]), float(mix["sway"]), float(mix["stamina_regen"])])
		return
	if IntoxLib.is_mixed([_dose("koffein", 30.0), _dose("beruhigung", 30.0)]) \
			or IntoxLib.is_mixed([_dose("koffein", 30.0), _dose("koffein", 30.0), _dose("beruhigung", 30.0)]):
		_fail("effects(): Mischrausch schon bei 2 verschiedenen Substanzen")
		return
	# Jeder Schlüssel bleibt bei beliebiger Mischung innerhalb der Klemmen.
	var all_doses: Array = []
	for s in IntoxLib.SUBSTANCES:
		for i in 3:
			all_doses.append(_dose(str(s["id"]), 30.0))
	var worst := IntoxLib.effects(all_doses)
	for k in IntoxLib.CLAMPS:
		var lim: Array = IntoxLib.CLAMPS[k]
		var v := float(worst[k])
		if v < float(lim[0]) - 0.0001 or v > float(lim[1]) + 0.0001:
			_fail("effects(): %s außerhalb der Klemme (%.3f)" % [str(k), v])
			return
	if float(worst["contrast"]) > 0.05 or float(worst["sat"]) > 0.02 or float(worst["vignette"]) > 0.45:
		_fail("effects(): Deckel für Farbe/Vignette verletzt")
		return
	# Tönung: ohne Rausch transparent, mit Rausch Klassenfarbe.
	if IntoxLib.tint_for([]).a != 0.0 or IntoxLib.tint_for([_dose("alk_bier", 300.0)]).a != 0.0:
		_fail("tint_for(): ohne Rausch nicht transparent")
		return
	var tint := IntoxLib.tint_for([_dose("alk_bier", 26.0)])
	var base: Color = IntoxLib.CLASS_TINT["alkohol"]   # RGB der Klasse, Alpha kommt aus dem Rausch-Level
	if not _near(tint.r, base.r) or not _near(tint.g, base.g) or not _near(tint.b, base.b) \
			or not _near(tint.a, IntoxLib.TINT_ALPHA):
		_fail("tint_for(): Farbe/Alpha falsch (%s statt %s)" % [str(tint), str(base)])
		return
	_ok("Effekte OK (Plateau = Katalog, Kater addiert, Klemmen, Mischrausch ab 3, Tönung)")
	_mark("effects")


# ------------------------------------------------------------
# Toleranz + Ableitungen
# ------------------------------------------------------------

func _check_tolerance() -> void:
	if not _near(IntoxLib.tolerance_after(0.0), 0.2) or not _near(IntoxLib.tolerance_after(0.4), 0.6) \
			or not _near(IntoxLib.tolerance_after(0.6), 0.6) or not _near(IntoxLib.tolerance_after(0.0, 2), 0.4):
		_fail("tolerance_after() falsch")
		return
	if not _near(IntoxLib.tolerance_decay(0.6, 2.0), 0.4) or IntoxLib.tolerance_decay(0.2, 5.0) != 0.0 \
			or IntoxLib.tolerance_decay(0.6, -3.0) != 0.6:
		_fail("tolerance_decay() falsch")
		return
	if not _near(IntoxLib.effect_scale(0.0), 1.0) or not _near(IntoxLib.effect_scale(0.6), 0.4) \
			or not _near(IntoxLib.effect_scale(0.9), 0.4):
		_fail("effect_scale() falsch (min. 40 %)")
		return
	if not _near(IntoxLib.price_factor(0.0), 1.0) or not _near(IntoxLib.price_factor(0.4), 0.8) \
			or not _near(IntoxLib.price_factor(2.0), IntoxLib.SOCIAL_PRICE_MIN) \
			or not _near(IntoxLib.price_factor(-1.0), IntoxLib.SOCIAL_PRICE_MAX):
		_fail("price_factor() falsch")
		return
	if not _near(IntoxLib.heat_factor(0.0), 1.0) or not _near(IntoxLib.heat_factor(0.3), 1.3) \
			or not _near(IntoxLib.heat_factor(5.0), 2.0):
		_fail("heat_factor() falsch")
		return
	_ok("Toleranz OK (+0,2/Dosis, max. 0,6, −0,1/Spielstunde, Wirkung ≥ 40 %%, Preise/Heat)")
	_mark("tolerance")


# ------------------------------------------------------------
# IntoxSystem: Einnahme, Vorrat, Verbraucher
# ------------------------------------------------------------

func _check_system() -> void:
	_reset()
	if _ix.status() != "" or not _ix.active_ids().is_empty() or _ix.is_mixed():
		_fail("Nüchterner Zustand nicht leer")
		return
	if _ix.take("alk_bier") or _ix.add_stock("koks") or _ix.take("gibtsnicht") or _ix.add_stock("speed", 0):
		_fail("take()/add_stock() akzeptieren Unbekanntes/leeren Vorrat")
		return
	if _ix.buy_and_take("speed") or _ix.stock_count("speed") != 0 or not _ix.doses.is_empty():
		_fail("Retail-Kauf akzeptiert eine Fence-only-Substanz")
		return
	# Retail: kaufen & sofort konsumieren (Späti).
	if not _ix.buy_and_take("alk_bier") or _ix.stock_count("alk_bier") != 0 or _ix.doses.size() != 1:
		_fail("buy_and_take() legt keine Dosis an")
		return
	var first: Dictionary = _ix.doses[0]
	if not _near(float(first["scale"]), 1.0) or not _near(float(first["tol"]), 0.0) \
			or not _near(float(_ix.tolerance["alkohol"]), 0.2):
		_fail("Erste Dosis: Toleranz bei Einnahme falsch (%s)" % str(first))
		return
	# Zweite Dosis: Toleranz 0,2 → Wirkung ×0,8, Kater ×1,2.
	_ix.buy_and_take("alk_bier")
	var second: Dictionary = _ix.doses[1]
	if not _near(float(second["scale"]), 0.8) or not _near(float(second["tol"]), 0.2) \
			or not _near(float(_ix.tolerance["alkohol"]), 0.4) or _ix.stock_count("alk_bier") != 0:
		_fail("Zweite Dosis: Toleranz/Skalierung falsch (%s)" % str(second))
		return
	# 30 s später: beide im Plateau (Summe der Level 1,8).
	_ix.force_tick(30.0)
	var lv := 1.8
	if not _near(_body.relief, 1.0) or not _near(_body.intox_regen, 1.0 - 0.15 * lv) \
			or not _near(_body.intox_speed, -0.03 * lv) or not _near(_body.intox_spread, 0.15 * lv) \
			or not _near(_body.intox_melee, 1.0 + 0.10 * lv):
		_fail("BodySystem-Skalare falsch (relief %.2f, regen %.2f, speed %.3f, spread %.3f, melee %.3f)"
			% [_body.relief, _body.intox_regen, _body.intox_speed, _body.intox_spread, _body.intox_melee])
		return
	if not _near(_ix.social(), 0.15 * lv) or not _near(Game.fx_fov, -1.0 * lv) \
			or not _near(Game.fx_sway, 0.25 * lv) or not _near(Game.fx_vignette, 0.05 * lv) \
			or not _near(_dn.fx_sat, -0.03 * lv) or _dn.fx_contrast != 0.0 or Game.crime_aggro != 0.0:
		_fail("Game/DayNight-Skalare falsch (fov %.2f, sway %.2f, vign %.3f, sat %.3f)"
			% [Game.fx_fov, Game.fx_sway, Game.fx_vignette, _dn.fx_sat])
		return
	if _ix.status() != "Rausch: Sternburg Export" or not _body.hud_text().contains("Rausch: Sternburg Export"):
		_fail("HUD-Status falsch („%s“ / „%s“)" % [_ix.status(), _body.hud_text()])
		return
	if not _near(Game.fx_tint.a, minf(IntoxLib.TINT_ALPHA_MAX, IntoxLib.TINT_ALPHA * lv)):
		_fail("Tönung falsch (%s)" % str(Game.fx_tint))
		return
	# Illegal: Vorrat, take_next(), Speed bei wenig HP (einmalig −5, nie tödlich).
	_reset()
	_ix.add_stock("speed", 2)
	if _ix.stock_count("speed") != 2 or not _ix.status().contains("Vorrat: Speed ×2"):
		_fail("Vorrat/HUD-Text falsch („%s“)" % _ix.status())
		return
	_player.health = 20.0
	if _ix.take_next() != "speed" or _ix.stock_count("speed") != 1 or not _near(_player.health, 15.0):
		_fail("take_next()/Speed-HP-Regel falsch (HP %.1f, Vorrat %d)" % [_player.health, _ix.stock_count("speed")])
		return
	_player.health = 3.0
	if not _ix.take("speed") or not _near(_player.health, 1.0) or _ix.take("speed"):
		_fail("Speed bei 3 HP muss auf 1 HP landen und darf nicht erneut kosten (HP %.1f)" % _player.health)
		return
	_player.health = 100.0
	if _ix.take_next() != "":
		_fail("take_next() ohne Vorrat liefert nicht „“")
		return
	_ix.add_stock("speed", 2)
	var take_action: StringName = &"take_substance"
	var original_joypad_events: Array[InputEvent] = []
	for input_event in InputMap.action_get_events(take_action):
		if input_event is InputEventJoypadButton or input_event is InputEventJoypadMotion:
			original_joypad_events.append(input_event.duplicate())
	for input_event in InputMap.action_get_events(take_action).duplicate():
		if input_event is InputEventJoypadButton or input_event is InputEventJoypadMotion:
			InputMap.action_erase_event(take_action, input_event)
	var axis_binding := InputEventJoypadMotion.new()
	axis_binding.axis = JOY_AXIS_RIGHT_X
	axis_binding.axis_value = 1.0
	axis_binding.device = -1
	InputMap.action_add_event(take_action, axis_binding)
	Gamepad.joypad_binding_changed.emit(take_action)
	var axis_input := InputEventJoypadMotion.new()
	axis_input.axis = JOY_AXIS_RIGHT_X
	axis_input.axis_value = 1.0
	var neutral := axis_input.duplicate() as InputEventJoypadMotion
	neutral.axis_value = 0.0
	Gamepad._input(neutral)
	Gamepad._input(axis_input)
	_ix._unhandled_input(axis_input)
	Gamepad._input(axis_input)
	_ix._unhandled_input(axis_input)
	var axis_repeat_suppressed := _ix.stock_count("speed") == 1
	Gamepad._input(neutral)
	Gamepad._input(axis_input)
	_ix._unhandled_input(axis_input)
	var axis_repress_works := _ix.stock_count("speed") == 0
	Gamepad._input(neutral)
	for input_event in InputMap.action_get_events(take_action).duplicate():
		if input_event is InputEventJoypadButton or input_event is InputEventJoypadMotion:
			InputMap.action_erase_event(take_action, input_event)
	for input_event in original_joypad_events:
		InputMap.action_add_event(take_action, input_event)
	Gamepad.joypad_binding_changed.emit(take_action)
	if not axis_repeat_suppressed or not axis_repress_works:
		_fail("Vorrat verbraucht bei Achsen-Halte-Repeat mehrfach oder reagiert nach Neutralstellung nicht")
		return
	_ok("System OK (Einnahme, Toleranz, Vorrat, Speed-HP-Regel, Achsen-Repeat-Schutz, " \
		+ "Body/Game/DayNight-Skalare, HUD)")
	_mark("system")


# ------------------------------------------------------------
# Zeit: Dosen altern, Kater, Toleranz-Abbau, Mischrausch-Hinweis
# ------------------------------------------------------------

func _check_time() -> void:
	_reset()
	_ix.buy_and_take("koffein")   # 5 + 60 + 150 = 215 s Rausch, 20 s Kater
	var ticks := _ix.get_tick_count()
	_ix.force_tick(1.0)
	if _ix.get_tick_count() != ticks + 1 or not _near(float(_ix.doses[0]["t"]), 1.0):
		_fail("force_tick() altert die Dosis nicht")
		return
	for i in 240:
		_ix.force_tick(1.0)
	if not _ix.doses.is_empty() or float(_ix.fx["stamina_regen"]) != 0.0 or _ix.status() != "":
		_fail("Dosis nach 241 s nicht abgelaufen (%d Dosen, Status „%s“)" % [_ix.doses.size(), _ix.status()])
		return
	# Kater-Status: 10 s nach Rausch-Ende (t = 225) → „Kater 0:10".
	_reset()
	_ix.buy_and_take("koffein")
	for i in 225:
		_ix.force_tick(1.0)
	if not _ix.status().begins_with("Kater 0:10") or not _near(float(_ix.fx["stamina_regen"]), -0.15 * (1.0 - 5.0 / 15.0)):
		_fail("Kater-Status/Effekt falsch („%s“, regen %.3f)" % [_ix.status(), float(_ix.fx["stamina_regen"])])
		return
	# Toleranz: 3 Dosen → 0,6; 2 Spielstunden später 0,4; nach 10 h wieder 0.
	_reset()
	for i in 3:
		_ix.buy_and_take("koffein")
	_ix.force_tick(1.0)
	if not _near(float(_ix.tolerance["stimulans"]), 0.6):
		_fail("Toleranz nach 3 Dosen nicht 0,6 (%.2f)" % float(_ix.tolerance["stimulans"]))
		return
	_dn.advance_hours(2.0)
	_ix.force_tick(1.0)
	if not _near(float(_ix.tolerance["stimulans"]), 0.4, 0.001):
		_fail("Toleranz nach 2 Spielstunden nicht 0,4 (%.3f)" % float(_ix.tolerance["stimulans"]))
		return
	_dn.advance_hours(10.0)
	_ix.force_tick(1.0)
	if float(_ix.tolerance["stimulans"]) != 0.0:
		_fail("Toleranz nach 12 Spielstunden nicht 0 (%.3f)" % float(_ix.tolerance["stimulans"]))
		return
	# Mischrausch: 3 verschiedene Substanzen → Hinweis + Zuschlag.
	_reset()
	_ix.buy_and_take("koffein")
	_ix.buy_and_take("beruhigung")
	_take_from_fence_stock("pille")
	_ix.force_tick(60.0)
	if not _ix.is_mixed() or _ix.active_ids().size() != 3 or Game._current_hint != "Mischrausch — Kopf schwirrt":
		_fail("Mischrausch-Hinweis fehlt („%s“)" % Game._current_hint)
		return
	if not _near(float(_ix.fx["spread"]), 0.16) or not _near(float(_ix.fx["sway"]), 0.55) \
			or not _ix.status().contains("Mischrausch"):
		_fail("Mischrausch-Effekt/Status falsch („%s“)" % _ix.status())
		return
	_ok("Zeit OK (Alterung, Ablauf, Kater 0:10, Toleranz −0,1/Spielstunde, Mischrausch-Hinweis)")
	_mark("time")


# ------------------------------------------------------------
# BodySystem: Regen, Kosten, Tempo, Streuung, Nahkampf, Schmerz
# ------------------------------------------------------------

func _check_body() -> void:
	_reset()
	# Regen nüchtern: 16/s stehend.
	_body.stamina = 50.0
	_body._rest_s = 0.0
	_body.force_tick(1.0)
	if not _near(_body.stamina, 66.0, 0.01):
		_fail("Regen nüchtern falsch (%.2f statt 66)" % _body.stamina)
		return
	# Speed: +50 % Regen, +8 % Tempo, Streuung +8 %, Nahkampf +15 %.
	_take_from_fence_stock("speed")
	_ix.force_tick(30.0)
	_body.stamina = 50.0
	_body._rest_s = 0.0
	_body.force_tick(1.0)
	if not _near(_body.stamina, 74.0, 0.01):
		_fail("Regen auf Speed falsch (%.2f statt 74)" % _body.stamina)
		return
	if not _near(_body.speed_factor(), 1.08) or not _near(_body.spread_factor(), 1.08) \
			or not _near(_body.melee_factor(), 1.15) or not _near(_body.effective_relief(), 0.4):
		_fail("Speed-Modifikatoren falsch (Tempo %.3f, Streuung %.3f, Nahkampf %.3f, Linderung %.2f)"
			% [_body.speed_factor(), _body.spread_factor(), _body.melee_factor(), _body.effective_relief()])
		return
	# Pille: Ausdauer-Kosten −30 % (gilt für jeden spend()).
	_reset()
	_take_from_fence_stock("pille")
	_ix.force_tick(60.0)
	_body.stamina = 100.0
	_body.spend(10.0)
	if not _near(_body.stamina, 93.0, 0.01):
		_fail("Ausdauer-Kosten auf Pille falsch (%.2f statt 93)" % _body.stamina)
		return
	# Beruhigung: Streuung −20 % (ruhiger).
	_reset()
	_ix.buy_and_take("beruhigung")
	_ix.force_tick(60.0)
	if not _near(_body.spread_factor(), 0.80):
		_fail("Streuung auf Beruhigung falsch (%.3f statt 0,80)" % _body.spread_factor())
		return
	# Bier: Schmerzdämpfung 0,7 → Verletzungs-Mali × (1 − 0,7 × 0,7).
	_reset()
	_ix.buy_and_take("alk_bier")
	_ix.force_tick(30.0)
	_body.injuries = BodyLib.add_injury([], BodyLib.injury_for_hit(60.0, "bullet", Vector3(0.0, 1.0, 0.0)))
	var malus := (0.30 * BodyLib.leg_sev(_body.injuries) + 0.05 * BodyLib.torso_sev(_body.injuries)) * 0.51
	if not _near(_body.effective_relief(), 0.7) \
			or not _near(_body.speed_factor(), (1.0 - malus) * (1.0 + _body.intox_speed), 0.001):
		_fail("Schmerzdämpfung falsch (Linderung %.2f, Tempo %.3f)" % [_body.effective_relief(), _body.speed_factor()])
		return
	_ok("Körper OK (Regen +50 %% auf Speed, Kosten −30 %% auf Pille, Streuung ±, Nahkampf, Schmerz 0,7)")
	_mark("body")


# ------------------------------------------------------------
# Welt: FOV, Sway, Vignette, Tönung, Environment, Heat
# ------------------------------------------------------------

func _check_world() -> void:
	_reset()
	if Game.fx_fov != 0.0 or Game.fx_sway != 0.0 or Game.fx_vignette != 0.0 or Game.fx_tint.a != 0.0 \
			or Game.crime_aggro != 0.0 or Game.get_shake_offset(1.0) != Vector3.ZERO:
		_fail("Nüchtern: FX-Skalare nicht neutral")
		return
	Game._process(0.016)
	if not _near(Game._vignette_rect.modulate.a, 1.0) or Game._fx_tint.visible:
		_fail("Nüchtern: Vignette/Tönung sichtbar")
		return
	# 3 Bier: Level-Summe 1,0 + 0,8 + 0,6 = 2,4 → sway 0,6, fov −2,4, sat −0,072.
	for i in 3:
		_ix.buy_and_take("alk_bier")
	_ix.force_tick(30.0)
	if not _near(Game.fx_sway, 0.60) or not _near(Game.fx_fov, -2.4) or not _near(Game.fx_vignette, 0.12):
		_fail("3 Bier: FX-Skalare falsch (sway %.2f, fov %.2f, vign %.3f)" % [Game.fx_sway, Game.fx_fov, Game.fx_vignette])
		return
	if Game.get_shake_offset(1.3).length() < 0.005:
		_fail("Rausch-Sway kommt nicht in get_shake_offset an")
		return
	_player._process(0.016)
	if not _near(_player._fov_target, PlayerController.FOV_NORMAL + Game.fx_fov):
		_fail("FOV-Ziel ignoriert den Rausch (%.2f)" % _player._fov_target)
		return
	Game._process(0.016)
	if not _near(Game._vignette_rect.modulate.a, 1.12) or not Game._fx_tint.visible \
			or not Game._fx_tint.color.is_equal_approx(Game.fx_tint):
		_fail("Vignette/Tönung nicht übernommen (alpha %.3f, sichtbar %s)"
			% [Game._vignette_rect.modulate.a, str(Game._fx_tint.visible)])
		return
	_dn._apply()
	var env := _dn._env
	if env == null:
		_fail("Environment fehlt")
		return
	if not _near(env.adjustment_saturation, 1.08 - 0.072) or not _near(env.adjustment_contrast, 1.12):
		_fail("Environment-Adjustment falsch (sat %.4f, kontrast %.4f)"
			% [env.adjustment_saturation, env.adjustment_contrast])
		return
	# Deckel: 6× Pille (sat +0,02 Klemme) und 6× Speed (Kontrast +0,05 Klemme)
	# bleiben unter den Test-Decken aus phase35/phase45 (sat <= 1.1, Kontrast <= 1.2).
	_reset()
	for i in 6:
		_take_from_fence_stock("pille")
	_ix.force_tick(60.0)
	_dn._apply()
	if env.adjustment_saturation > 1.1 or not _near(env.adjustment_saturation, DayNight.SAT_CAP):
		_fail("Sättigungs-Deckel greift nicht (sat %.4f)" % env.adjustment_saturation)
		return
	_reset()
	for i in 6:
		_take_from_fence_stock("speed")
	_ix.force_tick(60.0)
	_dn._apply()
	if env.adjustment_contrast > 1.2 or not _near(env.adjustment_contrast, DayNight.BASE_CONTRAST + 0.05):
		_fail("Kontrast-Deckel greift nicht (kontrast %.4f)" % env.adjustment_contrast)
		return
	# Aggression: Speed +30 % Heat pro Straftat; raise_heat_to ohne Faktor.
	_reset()
	_take_from_fence_stock("speed")
	_ix.force_tick(30.0)
	if not _near(Game.crime_aggro, 0.3):
		_fail("crime_aggro auf Speed falsch (%.3f)" % Game.crime_aggro)
		return
	Game.wanted_heat = 0.0
	Game.add_crime(10.0)
	if not _near(Game.wanted_heat, 13.0, 0.001) or Game.wanted_level != 0:
		_fail("add_crime() ohne Aggression-Faktor (%.2f statt 13)" % Game.wanted_heat)
		return
	Game.wanted_heat = 0.0
	Game.raise_heat_to(30.0)
	if not _near(Game.wanted_heat, 30.0, 0.001) or Game.wanted_level != 1:
		_fail("raise_heat_to() falsch (%.2f, Level %d)" % [Game.wanted_heat, Game.wanted_level])
		return
	Game.clear_wanted()
	Game.raise_heat_to(0.0)
	Game._last_crime_time = -1000000.0
	_reset()
	_dn._apply()
	if not _near(env.adjustment_saturation, DayNight.BASE_SAT) or not _near(env.adjustment_contrast, DayNight.BASE_CONTRAST):
		_fail("Nüchtern: Adjustment nicht auf den Grundwerten")
		return
	_ok("Welt OK (FOV, Sway, Vignette, Tönung, Adjustment ≤ Decken, Heat +30 %% auf Speed)")
	_mark("world")


# ------------------------------------------------------------
# POI-Menü: Kauf + sofortiger Konsum, Rausch-Sympathie drückt Preise
# ------------------------------------------------------------

func _poi_button(prefix: String) -> Button:
	for ch in _poi._list.get_children():
		if ch is Button and (ch as Button).text.begins_with(prefix):
			return ch as Button
	return null


func _check_poi() -> void:
	_reset()
	Game.money = 1000
	_poi.open_for("spaeti_kotti")
	var beer := _poi_button("Sternburg Export (0,5 l) — € ")
	var korn := _poi_button("Korn — € ")
	var koffein := _poi_button("Koffein-Tabletten — € ")
	var tabak := _poi_button("Zigaretten (Schachtel) — € ")
	if beer == null or korn == null or koffein == null or tabak == null:
		_fail("Späti-Menü ohne Substanz-Buttons (Bier %s, Korn %s, Koffein %s, Tabak %s)"
			% [str(beer != null), str(korn != null), str(koffein != null), str(tabak != null)])
		return
	# Button-Format wie in phase71_test (Bier: „… — € 2  (+10 HP)").
	if beer.text != "Sternburg Export (0,5 l) — € %d  (+10 HP)" % _poi._price(2) \
			or korn.text != "Korn — € %d" % _poi._price(IntoxLib.price_of("alk_korn")) \
			or koffein.text != "Koffein-Tabletten — € %d" % _poi._price(IntoxLib.price_of("koffein")):
		_fail("Substanz-Button-Preise falsch („%s“ / „%s“ / „%s“)" % [beer.text, korn.text, koffein.text])
		return
	var f0 := _poi._price_factor()
	var korn_price := _poi._price(IntoxLib.price_of("alk_korn"))
	korn.pressed.emit()   # baut das Menü neu auf — Button-Referenzen danach neu holen
	if _ix.doses.size() != 1 or str(_ix.doses[0]["id"]) != "alk_korn" or Game.money != 1000 - korn_price:
		_fail("Korn-Kauf konsumiert nicht (Dosen %d, Geld %d)" % [_ix.doses.size(), Game.money])
		return
	# Korn im Plateau: social 0,20 → Preisfaktor ×0,9.
	_ix.force_tick(30.0)
	var f1 := _poi._price_factor()
	if not _near(f1, f0 * 0.9, 0.001):
		_fail("Rausch-Sympathie drückt Preise nicht (%.3f → %.3f)" % [f0, f1])
		return
	_poi._rebuild()
	if _poi_button("Korn — € ") == null or _poi_button("Sternburg Export (0,5 l) — € ") == null:
		_fail("Substanz-Buttons nach dem Kauf weg")
		return
	_poi_button("Sternburg Export (0,5 l) — € ").pressed.emit()
	if _ix.doses.size() != 2 or _ix.stock_count("alk_korn") != 0:
		_fail("Sternburg-Kauf konsumiert nicht (Dosen %d)" % _ix.doses.size())
		return
	var tobacco_button := _poi_button("Zigaretten (Schachtel) — € ")
	var tobacco_price := _poi._price(IntoxLib.price_of("tabak"))
	var money_before_tobacco := Game.money
	if tobacco_button == null:
		_fail("Späti-Menü ohne Tabak nach einem Kauf")
		return
	tobacco_button.pressed.emit()
	if _ix.doses.size() != 3 or str(_ix.doses[2]["id"]) != "tabak" \
			or Game.money != money_before_tobacco - tobacco_price:
		_fail("Zigaretten-Kauf konsumiert nicht korrekt (Dosen %d, Geld %d)" % [_ix.doses.size(), Game.money])
		return
	# Döner: Bier; Supermarkt: Beruhigung.
	_poi.open_for("doener_moritz")
	if _poi_button("Sternburg Export — € ") == null:
		_fail("Döner-Menü ohne Bier")
		return
	_poi.open_for("supermarkt_kadewe")
	if _poi_button("Beruhigungstabletten — € ") == null:
		_fail("Supermarkt-Menü ohne Beruhigungstabletten")
		return
	_poi.close()
	_reset()
	_ok("POI OK (Späti: Bier/Korn/Koffein, Döner: Bier, Supermarkt: Beruhigung, Preise ×0,9 durch Sympathie)")
	_mark("poi")


# ------------------------------------------------------------
# Hehler-Menü: illegale Substanzen nur bei Untergrund-/Klan-Kontakten
# ------------------------------------------------------------

func _fence_button(prefix: String) -> Button:
	for ch in _fence._list.get_children():
		if ch is Button and (ch as Button).text.begins_with(prefix):
			return ch as Button
	return null


func _check_fence() -> void:
	_reset()
	Game.money = 1000
	var sells := {}
	for s in FenceLib.SPOTS:
		sells[str(s["id"])] = FenceLib.sells_drugs(s)
	# Untergrund (keller_fhain) und beide Klan-Kontakte (klan_treff, spaeti_wedding).
	if not sells["keller_fhain"] or not sells["klan_treff"] or not sells["spaeti_wedding"] \
			or sells["hof_kreuzberg"] or sells["schrott_obsch"] or sells["neo_treff"]:
		_fail("sells_drugs() falsch: %s" % str(sells))
		return
	# Kontakt zugänglich machen (frischer Zustand, neutraler Ruf).
	_fence._state["klan_treff"] = _fence._fresh_state(FenceLib.by_id("klan_treff"))
	var fs := get_tree().get_first_node_in_group("faction_system") as FactionSystem
	if fs != null:
		fs.rep["klan"] = 0.0
	_fence.open_for("klan_treff")
	var buy_speed := _fence_button("Speed kaufen — € 35 (Vorrat 0)")
	var buy_pille := _fence_button("Pille kaufen — € 40 (Vorrat 0)")
	if buy_speed == null or buy_pille == null:
		_fail("Klan-Treff ohne Substanz-Kauf (Speed %s, Pille %s)" % [str(buy_speed != null), str(buy_pille != null)])
		return
	if _fence_button("Speed einwerfen") != null:
		_fail("Einwerfen-Button ohne Vorrat")
		return
	buy_speed.pressed.emit()
	if Game.money != 965 or _ix.stock_count("speed") != 1 or not _ix.doses.is_empty():
		_fail("Speed-Kauf legt nicht auf Vorrat (Geld %d, Vorrat %d, Dosen %d)"
			% [Game.money, _ix.stock_count("speed"), _ix.doses.size()])
		return
	var take_speed := _fence_button("Speed einwerfen (Vorrat 1)")
	if take_speed == null:
		_fail("Einwerfen-Button fehlt nach dem Kauf")
		return
	take_speed.pressed.emit()
	if _ix.stock_count("speed") != 0 or _ix.doses.size() != 1 or str(_ix.doses[0]["id"]) != "speed":
		_fail("Einwerfen konsumiert nicht (Vorrat %d, Dosen %d)" % [_ix.stock_count("speed"), _ix.doses.size()])
		return
	# Zu wenig Geld → kein Kauf.
	Game.money = 10
	_fence_button("Pille kaufen").pressed.emit()
	if _ix.stock_count("pille") != 0 or Game.money != 10:
		_fail("Kauf ohne Geld möglich")
		return
	_fence.open_for("hof_kreuzberg")
	if _fence_button("Speed kaufen") != null or _fence_button("Pille kaufen") != null:
		_fail("Normaler Hehler verkauft Substanzen")
		return
	_fence.close()
	Game.money = 1000
	_reset()
	_ok("Hehler OK (Untergrund/Klan verkaufen Speed/Pille auf Vorrat, einwerfen, andere Spots nicht)")
	_mark("fence")


# ------------------------------------------------------------
# Busted: illegale Substanzen weg, legale bleiben
# ------------------------------------------------------------

func _check_busted() -> void:
	_reset()
	_ix.add_stock("speed", 2)
	_ix.add_stock("pille", 1)
	_ix.take("speed")
	_ix.buy_and_take("alk_bier")
	_ix.add_stock("tabak", 2)   # kontrolliert: legale Vorräte bleiben bei Arrest erhalten
	var taken := _ix.confiscate_for_arrest()
	if int(taken.get("speed", 0)) != 2 or int(taken.get("pille", 0)) != 1 or taken.has("alk_bier") \
			or taken.has("tabak"):
		_fail("confiscate_for_arrest() liefert falsche Mengen (%s)" % str(taken))
		return
	if _ix.stock.size() != 1 or _ix.stock_count("tabak") != 2 \
			or _ix.stock_count("speed") != 0 or _ix.stock_count("pille") != 0 \
			or _ix.doses.size() != 1 or str(_ix.doses[0]["id"]) != "alk_bier" \
			or not _near(_body.relief, 0.0) or not _near(_body.intox_spread, 0.0):
		_fail("Nach Konfiszierung: Vorrat/Dosen/Skalare falsch (%d Dosen, relief %.2f)"
			% [_ix.doses.size(), _body.relief])
		return
	# Verhaftung über den PlayerController.
	_reset()
	_ix.add_stock("pille", 1)
	_ix.take("pille")
	_ix.buy_and_take("koffein")
	_player.arrest_respawn(TRACK)
	if not _ix.stock.is_empty() or _ix.doses.size() != 1 or str(_ix.doses[0]["id"]) != "koffein":
		_fail("arrest_respawn() konfisziert nicht (Vorrat %d, Dosen %d)" % [_ix.stock.size(), _ix.doses.size()])
		return
	if int(_player.last_confiscated.get("pille", 0)) != 1:
		_fail("last_confiscated falsch (%s)" % str(_player.last_confiscated))
		return
	var arrest := get_tree().get_first_node_in_group("arrest_service") as ArrestService
	if arrest == null or arrest._drug_text({"speed": 2, "pille": 1, "alk_bier": 3}) != "Speed ×2, Pille ×1":
		_fail("ArrestService._drug_text() falsch")
		return
	_reset()
	_ok("Busted OK (illegale Substanzen weg, legale bleiben, Mengen für den Hinweis)")
	_mark("busted")


# ------------------------------------------------------------
# Respawn + Bett
# ------------------------------------------------------------

func _check_respawn() -> void:
	_reset()
	_ix.add_stock("speed", 1)
	_ix.buy_and_take("alk_bier")
	_ix.buy_and_take("koffein")
	_ix.force_tick(30.0)
	_player._respawn()
	# Rausch und Kater weg; der Vorrat bleibt und steht als einziger Teil in der Statuszeile.
	if not _ix.doses.is_empty() or _ix.stock_count("speed") != 1 or float(_ix.fx["sway"]) != 0.0 \
			or Game.fx_fov != 0.0 or _body.intox_status != "Vorrat: Speed ×1" \
			or not _near(_body.intox_regen, 1.0):
		_fail("Respawn lässt Rausch nicht verschwinden (%d Dosen, Vorrat %d)" % [_ix.doses.size(), _ix.stock_count("speed")])
		return
	_player.global_position = TRACK
	# Bett: Rausch ausschlafen, Toleranz nach 6 Spielstunden weg.
	_ix.stock = {}   # Vorrat leeren, damit der Status-Text nur den Rausch zeigt
	_ix.buy_and_take("alk_korn")
	_ix.force_tick(30.0)
	var spot := SafehouseSpot.new()
	spot.kind = "bed"
	_world.add_child(spot)
	spot.global_position = TRACK
	spot.on_interact(_player)
	spot.queue_free()
	if not _ix.doses.is_empty() or _ix.status() != "":
		_fail("Bett lässt den Rausch nicht ausklingen (%d Dosen)" % _ix.doses.size())
		return
	_ix.force_tick(1.0)
	if float(_ix.tolerance["alkohol"]) != 0.0:
		_fail("Toleranz nach 6 h Schlaf nicht abgebaut (%.3f)" % float(_ix.tolerance["alkohol"]))
		return
	_player.global_position = TRACK
	Game.raise_heat_to(0.0)
	Game._last_crime_time = -1000000.0
	_reset()
	_ok("Respawn/Bett OK (Rausch weg, Vorrat bleibt, Toleranz nach 6 h Schlaf 0)")
	_mark("respawn")


# ------------------------------------------------------------
# Audio
# ------------------------------------------------------------

func _check_audio() -> void:
	_reset()
	for id in ["heartbeat", "tinnitus", "breath"]:
		if not SoundLib.IDS.has(id) or SoundLib.IDS.size() != 43:
			_fail("SoundLib.IDS ohne %s (Umfang %d)" % [id, SoundLib.IDS.size()])
			return
		var s: Variant = SoundLib.build_all().get(id)
		if not (s is AudioStreamWAV) or (s as AudioStreamWAV).data.size() <= 0 \
				or (s as AudioStreamWAV).mix_rate != 22050:
			_fail("Clip %s kein gültiger AudioStreamWAV" % id)
			return
	var snd := get_node_or_null("/root/Sound")
	if snd == null or snd.call("get_stream", "heartbeat") == null or snd.call("get_stream", "tinnitus") == null:
		_fail("Sound-Autoload ohne Herzschlag/Tinnitus")
		return
	var counts: Dictionary = snd.call("get_play_counts")
	var hb := int(counts.get("heartbeat", 0))
	var tn := int(counts.get("tinnitus", 0))
	# Speed: Herzschlag (Stimulans-Level > 0,15).
	_take_from_fence_stock("speed")
	_ix.force_tick(1.0)
	counts = snd.call("get_play_counts")
	if int(counts.get("heartbeat", 0)) != hb + 1 or int(counts.get("tinnitus", 0)) != tn:
		_fail("Herzschlag auf Speed fehlt (%d → %d)" % [hb, int(counts.get("heartbeat", 0))])
		return
	# Mischrausch (alle drei im Plateau): Tinnitus.
	_reset()
	_ix.buy_and_take("koffein")
	_ix.buy_and_take("beruhigung")
	_take_from_fence_stock("pille")
	_ix.force_tick(60.0)
	counts = snd.call("get_play_counts")
	if int(counts.get("tinnitus", 0)) != tn + 1:
		_fail("Tinnitus bei Mischrausch fehlt (%d → %d)" % [tn, int(counts.get("tinnitus", 0))])
		return
	var hb2 := int(counts.get("heartbeat", 0))
	var br2 := int(counts.get("breath", 0))
	# Beruhigung: ruhiger Atem (Sedativ-Level > 0,15).
	_reset()
	_ix.buy_and_take("beruhigung")
	_ix.force_tick(60.0)
	counts = snd.call("get_play_counts")
	if int(counts.get("breath", 0)) != br2 + 1:
		_fail("Atem auf Beruhigung fehlt (%d → %d)" % [br2, int(counts.get("breath", 0))])
		return
	# Nüchtern: nichts.
	_reset()
	_ix.force_tick(1.0)
	counts = snd.call("get_play_counts")
	if int(counts.get("heartbeat", 0)) != hb2 or int(counts.get("tinnitus", 0)) != tn + 1 \
			or int(counts.get("breath", 0)) != br2 + 1:
		_fail("Audio nüchtern: unerwartete Wiedergabe")
		return
	_ok("Audio OK (28 Clips, Herzschlag auf Speed, Tinnitus bei Mischrausch, Atem auf Beruhigung, nüchtern still)")
	_mark("audio")


# ------------------------------------------------------------
# Persistenz
# ------------------------------------------------------------

func _check_save() -> void:
	_reset()
	_ix.add_stock("pille", 2)
	_ix.take("pille")
	_ix.buy_and_take("alk_bier")
	_ix.force_tick(30.0)
	var data := Game.get_phase69_save_data()
	var raw: Variant = data.get("intox", {})
	if not (raw is Dictionary) or not (raw as Dictionary).has("doses"):
		_fail("phase69-Save-Block fehlt/leer (%s)" % str(data))
		return
	_ix.reset()
	if not _ix.doses.is_empty():
		_fail("reset() leert nicht")
		return
	Game.apply_phase69_save_data(data)
	if _ix.doses.size() != 2 or _ix.stock_count("pille") != 1 \
			or not _near(float(_ix.tolerance["party"]), 0.2) or not _near(float(_ix.tolerance["alkohol"]), 0.2) \
			or not _near(float(_ix.doses[0]["t"]), 30.0):
		_fail("Save-Roundtrip falsch (%d Dosen, Vorrat %d, party %.2f)"
			% [_ix.doses.size(), _ix.stock_count("pille"), float(_ix.tolerance["party"])])
		return
	if not _near(_body.relief, 1.0) or not _near(_body.intox_spread, 0.27):
		_fail("Nach dem Laden: BodySystem-Skalare falsch (relief %.2f, spread %.3f)" % [_body.relief, _body.intox_spread])
		return
	# Alter Spielstand (leerer Block): nüchtern, keine Toleranz.
	Game.apply_phase69_save_data({})
	if not _ix.doses.is_empty() or not _ix.stock.is_empty() or float(_ix.tolerance["party"]) != 0.0 \
			or Game.fx_fov != 0.0 or _dn.fx_sat != 0.0:
		_fail("Leerer phase69-Block stellt nicht den Default her")
		return
	# Müll im Spielstand wird verworfen.
	Game.apply_phase69_save_data({"intox": {"doses": [{"id": "koks", "t": 5.0}, "quatsch", {"id": "speed", "t": -3.0}],
		"tolerance": {"alkohol": 9.0, "sedativ": -1.0}, "stock": {"koks": 4, "pille": 2, "speed": -1}}})
	if _ix.doses.size() != 1 or str(_ix.doses[0]["id"]) != "speed" or float(_ix.doses[0]["t"]) != 0.0 \
			or not _near(float(_ix.tolerance["alkohol"]), IntoxLib.TOLERANCE_MAX) or float(_ix.tolerance["sedativ"]) != 0.0 \
			or _ix.stock_count("pille") != 2 or _ix.stock_count("koks") != 0 or _ix.stock_count("speed") != 0:
		_fail("Ungültige Save-Daten nicht bereinigt (%d Dosen, Vorrat %s)" % [_ix.doses.size(), str(_ix.stock)])
		return
	_reset()
	Game.raise_heat_to(0.0)
	Game._last_crime_time = -1000000.0
	_dn._apply()
	_ok("Persistenz OK (Roundtrip, Default bei altem Spielstand, Bereinigung ungültiger Daten)")
	_mark("save")


# ------------------------------------------------------------
# Abschluss
# ------------------------------------------------------------

func _finish() -> void:
	_reset()
	_poi.close()
	_fence.close()
	Game.raise_heat_to(0.0)
	Game._last_crime_time = -1000000.0
	var missing: Array[String] = []
	for id in CHECKS:
		if not _done.has(id):
			missing.append(id)
	if not missing.is_empty():
		_fail("Checks nicht abgeschlossen (Laufzeitfehler?): %s" % ", ".join(missing))
	if _failures.is_empty():
		print("[P69] PASS — alle Checks grün (Katalog, Kurven, Effekte, Toleranz, System, Zeit, Körper, Welt, POI, Hehler, Busted, Respawn, Audio, Save)")
		get_tree().quit(0)
	else:
		print("[P69] FAIL — %d Fehler" % _failures.size())
		get_tree().quit(1)
