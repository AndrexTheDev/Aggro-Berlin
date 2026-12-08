class_name IntoxSystem
extends Node
## ============================================================
## IntoxSystem — Rausch & Kater (Phase 69)
## ------------------------------------------------------------
## 1-Hz-Kurven-Tick, keine Per-Frame-Arbeit: rechnet level/down
## aller Dosen, Toleranz-Abbau über Spielstunden und schreibt
## das Ergebnis als Skalare in die Verbraucher:
##   BodySystem  — relief, Tempo, Ausdauer-Regen/-Kosten, Streuung,
##                 Nahkampf, HUD-Status
##   Game        — fx_fov, fx_sway, fx_vignette, fx_tint, crime_aggro
##   DayNight    — fx_sat, fx_contrast (Environment-Adjustment)
## Dazu Herzschlag/Tinnitus (prozedurale Clips) und Vorrat mit
## arrestabhängiger Beschlagnahme laut separater Substanz-Policy.
## PERFORMANCE: 1 Node, 1 Hz, nur Skalare und Dictionaries.
## ============================================================

const TICK := 1.0
## Vorrat einwerfen (Fence-Käufe liegen auf Vorrat).
const TAKE_KEY := KEY_I

signal dose_taken(id: String)

## Vorrat: id -> Stück.
var stock: Dictionary = {}
## Aktive Dosen: [{"id": String, "t": float, "scale": float, "tol": float}].
var doses: Array = []
## Toleranz je Klasse (0..0,6).
var tolerance: Dictionary = {}
## Aktueller, geklemmter Effektvektor (IntoxLib.KEYS + „mixed").
var fx: Dictionary = {}

var _acc: float = 0.0
var _hours: float = 0.0
var _ticks: int = 0
var _player: PlayerController = null
var _body: BodySystem = null
var _mixed_hinted: bool = false
var _heartbeat_s: float = 0.0
var _tinnitus_s: float = 0.0
var _breath_s: float = 0.0


func _ready() -> void:
	add_to_group("intox_system")
	for c in IntoxLib.CLASSES:
		tolerance[c] = 0.0
	fx = IntoxLib.effects([])
	_hours = _game_hours()
	_find_refs()
	_apply()


func _physics_process(delta: float) -> void:
	_acc += delta
	if _acc < TICK:
		return
	var step := _acc
	_acc = 0.0
	force_tick(step)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and k.physical_keycode == TAKE_KEY and not Game.input_blocked():
			take_next()


func _find_refs() -> void:
	if not is_inside_tree():
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as PlayerController
	if _body == null or not is_instance_valid(_body):
		_body = get_tree().get_first_node_in_group("body_system") as BodySystem


## Spielstunden seit Spielstart (DayNight), sonst der letzte Stand.
func _game_hours() -> float:
	if not is_inside_tree():
		return _hours
	var dn := get_tree().get_first_node_in_group("day_night")
	if dn != null and dn.has_method("get_total_hours"):
		return float(dn.call("get_total_hours"))
	return _hours


## Ein Tick (auch direkt aus Tests aufrufbar).
func force_tick(delta: float) -> void:
	_find_refs()
	if _player != null and _player.is_dead():
		return
	# Toleranz baut sich über Spielzeit ab (−0,1 je Spielstunde).
	var hours := _game_hours()
	var dh := maxf(0.0, hours - _hours)
	_hours = hours
	for c in IntoxLib.CLASSES:
		tolerance[c] = IntoxLib.tolerance_decay(float(tolerance.get(c, 0.0)), dh)
	# Dosen altern; abgelaufene (Rausch und Kater vorbei) fallen raus.
	var kept: Array = []
	for raw in doses:
		var d: Dictionary = raw
		d["t"] = float(d.get("t", 0.0)) + delta
		var sub := IntoxLib.by_id(str(d.get("id", "")))
		if not sub.is_empty() and float(d["t"]) < IntoxLib.total_time(sub, float(d.get("tol", 0.0))):
			kept.append(d)
	doses = kept
	fx = IntoxLib.effects(doses)
	_apply()
	_feedback(delta)
	_ticks += 1


# ------------------------------------------------------------
# Einnahme / Vorrat
# ------------------------------------------------------------

## Vorrat auffüllen (Kauf). Unbekannte Substanz → false.
func add_stock(id: String, n: int = 1) -> bool:
	if not IntoxLib.is_substance(id) or n <= 0:
		return false
	stock[id] = int(stock.get(id, 0)) + n
	_apply()
	return true


func stock_count(id: String) -> int:
	return int(stock.get(id, 0))


## Eine Dosis aus dem Vorrat nehmen. Leerer Vorrat → false.
func take(id: String) -> bool:
	_find_refs()   # der Rausch muss sofort im BodySystem ankommen
	var sub := IntoxLib.by_id(id)
	if sub.is_empty() or int(stock.get(id, 0)) <= 0:
		return false
	stock[id] = int(stock.get(id, 0)) - 1
	if int(stock[id]) <= 0:
		stock.erase(id)
	var cls := str(sub["class"])
	# Toleranz bei der Einnahme (vor dieser Dosis) bestimmt Wirkung und Kater.
	var tol := float(tolerance.get(cls, 0.0))
	tolerance[cls] = IntoxLib.tolerance_after(tol)
	doses.append({"id": id, "t": 0.0, "scale": IntoxLib.effect_scale(tol), "tol": tol})
	# Speed bei wenig HP: einmalig −5 HP, nie tödlich.
	if id == "speed" and _player != null and is_instance_valid(_player) \
			and _player.health < IntoxLib.SPEED_HP_BELOW:
		_player.health = maxf(1.0, _player.health - IntoxLib.SPEED_HP_COST)
		Game.show_hint("Speed bei wenig HP — Herzrasen, −%d HP" % int(IntoxLib.SPEED_HP_COST), 2.0)
	fx = IntoxLib.effects(doses)
	_apply()
	var st := status()
	Game.show_hint("%s genommen — %s" % [str(sub["name"]), st if st != "" else "Rausch setzt ein"], 2.2)
	Game.tutorial_hint("intox")
	dose_taken.emit(id)
	# Spieler-Emote ist an die erfolgreiche Einnahme gekoppelt (auch POI-Käufe
	# laufen über take()); fehlende Clip-Zuordnungen bleiben folgenlos.
	if _player != null and is_instance_valid(_player):
		var player_mesh := _player.get_body_mesh()
		if player_mesh != null:
			player_mesh.play_substance_animation(id)
	return true


## Kaufen und sofort konsumieren (POI-Menüs, legale Substanzen).
func buy_and_take(id: String) -> bool:
	if not IntoxLib.can_buy_at_retail(id):
		return false
	if not add_stock(id, 1):
		return false
	return take(id)


## Nächste Substanz aus dem Vorrat (Katalog-Reihenfolge). "" = nichts da.
func take_next() -> String:
	for id in IntoxLib.ids():
		if int(stock.get(id, 0)) > 0 and take(id):
			return id
	return ""


# ------------------------------------------------------------
# Zurücksetzen
# ------------------------------------------------------------

## Festnahme: nur laut Substanz-Policy konfiszierbare Ware/Dosen weg.
## Nicht beschlagnahmbare Bestände bleiben erhalten, auch wenn sie auf Vorrat liegen.
## Liefert die beschlagnahmten Mengen (id -> Stück).
func confiscate_for_arrest() -> Dictionary:
	_find_refs()
	var taken := {}
	for key in stock.keys():
		var id := str(key)
		if IntoxLib.confiscate_on_arrest(id):
			var count := int(stock.get(id, 0))
			if count > 0:
				taken[id] = count
			stock.erase(id)
	var kept: Array = []
	for raw in doses:
		var d: Dictionary = raw
		var id := str(d.get("id", ""))
		if IntoxLib.confiscate_on_arrest(id):
			taken[id] = int(taken.get(id, 0)) + 1
		else:
			kept.append(d)
	doses = kept
	fx = IntoxLib.effects(doses)
	_apply()
	return taken


## Tod/Respawn: Rausch und Kater weg, Vorrat bleibt.
func clear_all() -> void:
	_find_refs()
	doses = []
	_reset_feedback()
	fx = IntoxLib.effects([])
	_apply()


## Bett: Rausch ausschlafen. Liefert true, wenn etwas ausgeschlafen wurde.
func sleep_off() -> bool:
	var had := not doses.is_empty()
	clear_all()
	return had


## Alles leeren (Tests, Neustart).
func reset() -> void:
	stock = {}
	doses = []
	for c in IntoxLib.CLASSES:
		tolerance[c] = 0.0
	_hours = _game_hours()   # Uhr neu einlesen (Tests setzen die Spielzeit)
	_reset_feedback()
	fx = IntoxLib.effects([])
	_apply()


func _reset_feedback() -> void:
	_mixed_hinted = false
	_heartbeat_s = 0.0
	_tinnitus_s = 0.0
	_breath_s = 0.0


# ------------------------------------------------------------
# Abfragen
# ------------------------------------------------------------

func social() -> float:
	return float(fx.get("social", 0.0))


func aggro() -> float:
	return float(fx.get("aggro", 0.0))


func is_mixed() -> bool:
	return IntoxLib.is_mixed(doses)


func active_ids() -> Array[String]:
	var out: Array[String] = []
	for raw in doses:
		var d: Dictionary = raw
		var sub := IntoxLib.by_id(str(d.get("id", "")))
		if sub.is_empty():
			continue
		if IntoxLib.level(sub, float(d.get("t", 0.0))) * float(d.get("scale", 1.0)) > IntoxLib.ACTIVE_EPS:
			var id := str(d["id"])
			if not out.has(id):
				out.append(id)
	return out


func status() -> String:
	return IntoxLib.status_text(doses, stock)


func get_tick_count() -> int:
	return _ticks


# ------------------------------------------------------------
# Verbraucher
# ------------------------------------------------------------

## Effektvektor in die Verbraucher schreiben (nur Skalare, kein alloc).
func _apply() -> void:
	if _body != null and is_instance_valid(_body):
		_body.relief = float(fx.get("pain", 0.0))
		_body.intox_speed = float(fx.get("speed", 0.0))
		_body.intox_regen = maxf(0.0, 1.0 + float(fx.get("stamina_regen", 0.0)))
		_body.intox_cost = maxf(0.0, 1.0 + float(fx.get("stamina_cost", 0.0)))
		_body.intox_spread = float(fx.get("spread", 0.0))
		_body.intox_melee = maxf(0.0, 1.0 + float(fx.get("melee", 0.0)))
		_body.intox_status = status()
	Game.fx_fov = float(fx.get("fov", 0.0))
	Game.fx_sway = float(fx.get("sway", 0.0))
	Game.fx_vignette = float(fx.get("vignette", 0.0))
	Game.fx_tint = IntoxLib.tint_for(doses)
	Game.crime_aggro = clampf(float(fx.get("aggro", 0.0)), 0.0, IntoxLib.AGGRO_HEAT_MAX)
	var dn: DayNight = null
	if is_inside_tree():
		dn = get_tree().get_first_node_in_group("day_night") as DayNight
	if dn != null:
		dn.fx_sat = float(fx.get("sat", 0.0))
		dn.fx_contrast = float(fx.get("contrast", 0.0))


## Hinweis beim Mischrausch + Audio (Herzschlag bei Stimulanzien/Party,
## Tinnitus bei Mischrausch und Kater).
func _feedback(delta: float) -> void:
	var mixed := is_mixed()
	if mixed and not _mixed_hinted:
		Game.show_hint("Mischrausch — Kopf schwirrt", 2.5)
	_mixed_hinted = mixed
	var stim := clampf(IntoxLib.class_level(doses, ["stimulans", "party"]), 0.0, 1.0)
	# Phase 74: HP-kritischer Herzschlag (Architektur §3.4) — HP ≤ 20 pulsiert
	# auch ohne Rausch; je näher an 0, desto schneller und lauter.
	var crit := 0.0
	if _player != null and is_instance_valid(_player) and _player.health > 0.0 \
			and _player.health <= IntoxLib.CRIT_HP:
		crit = clampf(1.0 - _player.health / IntoxLib.CRIT_HP, 0.0, 1.0)
	var beat := stim if stim > 0.15 else 0.0
	if crit > 0.0:
		beat = maxf(beat, 0.45 + 0.55 * crit)
	if beat > 0.0:
		_heartbeat_s -= delta
		if _heartbeat_s <= 0.0:
			_heartbeat_s = lerpf(1.1, 0.55, beat)
			Sound.play_heartbeat(lerpf(-16.0, -8.0, beat))
	else:
		_heartbeat_s = 0.0
	if mixed or float(fx.get("vignette", 0.0)) >= 0.2:
		_tinnitus_s -= delta
		if _tinnitus_s <= 0.0:
			_tinnitus_s = 9.0
			Sound.play_tinnitus()
	else:
		_tinnitus_s = 0.0
	# Atem: ruhig und langsam auf Sedativa, flacher und schneller im Kater.
	var calm := clampf(IntoxLib.class_level(doses, ["sedativ"]), 0.0, 1.0)
	var kater := IntoxLib.down_max(doses)
	if calm > 0.15 or kater > 0.3:
		_breath_s -= delta
		if _breath_s <= 0.0:
			_breath_s = 3.4 if kater <= 0.3 else 2.2
			Sound.play_breath()
	else:
		_breath_s = 0.0


# ------------------------------------------------------------
# Persistenz (Game-Block „phase69")
# ------------------------------------------------------------

func get_save_data() -> Dictionary:
	return {
		"doses": doses.duplicate(true),
		"tolerance": tolerance.duplicate(),
		"stock": stock.duplicate(),
		"hours": _hours,
	}


func load_save_data(d: Dictionary) -> void:
	doses = []
	var raw: Variant = d.get("doses", [])
	var saved: Array = raw if raw is Array else []
	for e in saved:
		if not (e is Dictionary):
			continue
		var dose: Dictionary = e
		var id := str(dose.get("id", ""))
		if not IntoxLib.is_substance(id):
			continue
		doses.append({
			"id": id,
			"t": maxf(0.0, float(dose.get("t", 0.0))),
			"scale": clampf(float(dose.get("scale", 1.0)), IntoxLib.MIN_EFFECT, 1.0),
			"tol": clampf(float(dose.get("tol", 0.0)), 0.0, IntoxLib.TOLERANCE_MAX),
		})
	var raw_tol: Variant = d.get("tolerance", {})
	var saved_tol: Dictionary = raw_tol if raw_tol is Dictionary else {}
	for c in IntoxLib.CLASSES:
		tolerance[c] = clampf(float(saved_tol.get(c, 0.0)), 0.0, IntoxLib.TOLERANCE_MAX)
	stock = {}
	var raw_stock: Variant = d.get("stock", {})
	var saved_stock: Dictionary = raw_stock if raw_stock is Dictionary else {}
	for key in saved_stock:
		var id := str(key)
		var n := int(saved_stock[key])
		if IntoxLib.is_substance(id) and n > 0:
			stock[id] = n
	_hours = float(d.get("hours", _game_hours()))
	_reset_feedback()
	fx = IntoxLib.effects(doses)
	_apply()
