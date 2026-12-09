class_name IntoxLib
extends RefCounted
## ============================================================
## IntoxLib — Rausch & Kater: Daten und Kurven (Phase 69)
## ------------------------------------------------------------
## Reine Daten/Mathe (kein Node): 7 Substanzen in 4 Klassen,
## Rausch-Kurve (Anstieg/Plateau/Abfall), Kater-Kurve, Toleranz,
## Mischrausch, Klemmen, HUD-Text und Tönung. Eine Wahrheit für
## IntoxSystem, POI-/Hehler-Menüs und Test
## (docs/RPG_CRIME_ARCHITECTURE.md §3.5).
## ------------------------------------------------------------
## PERFORMANCE: alles Skalare und Dictionaries fester Größe;
## effects() läuft 1 Hz, keine Allokation im Kamera-Pfad.
## ============================================================

## Effekt-Schlüssel. speed (Tempo ±), stamina_regen (±), stamina_cost (±),
## pain (0..1 Unterdrückung der Verletzungs-Mali), spread (Waffen-Streuung ±),
## melee (Nahkampf-Schaden ±), aggro (Aggression ±), social (Preise/Sympathie ±),
## sway (Kamera), fov (Grad), sat/contrast (Environment-Offset),
## vignette (Alpha-Offset).
const KEYS: Array[String] = [
	"speed", "stamina_regen", "stamina_cost", "pain", "spread", "melee",
	"aggro", "social", "sway", "fov", "sat", "contrast", "vignette",
]
const CHANNEL_RETAIL := "retail"
const CHANNEL_FENCE := "fence"
const CHANNEL_CLUB := "club"
const PURCHASE_CHANNELS := [CHANNEL_RETAIL, CHANNEL_FENCE, CHANNEL_CLUB]

## Substanzen. onset/peak/duration/comedown in Echtsekunden.
## policy trennt strafbare Einnahme, Erwerbskanäle und Beschlagnahme bei Festnahme.
const SUBSTANCES: Array[Dictionary] = [
	{"id": "alk_bier", "name": "Sternburg Export", "class": "alkohol", "price": 2, "policy": {"use_illegal": false, "purchase_channels": ["retail"], "confiscate_on_arrest": false},
		"onset": 6.0, "peak": 40.0, "duration": 150.0, "comedown": 75.0,
		"fx": {"speed": -0.03, "stamina_regen": -0.15, "pain": 0.7, "spread": 0.15, "melee": 0.10,
			"sway": 0.25, "social": 0.15, "fov": -1.0, "sat": -0.03, "vignette": 0.05},
		"down": {"stamina_regen": -0.35, "spread": 0.05, "vignette": 0.15, "speed": -0.04, "sat": -0.02}},
	{"id": "alk_korn", "name": "Korn", "class": "alkohol", "price": 4, "policy": {"use_illegal": false, "purchase_channels": ["retail"], "confiscate_on_arrest": false},
		"onset": 4.0, "peak": 60.0, "duration": 180.0, "comedown": 110.0,
		"fx": {"speed": -0.05, "stamina_regen": -0.25, "pain": 0.6, "spread": 0.25, "melee": 0.15,
			"sway": 0.40, "social": 0.20, "fov": -2.0, "sat": -0.05, "vignette": 0.10},
		"down": {"stamina_regen": -0.45, "spread": 0.08, "vignette": 0.25, "speed": -0.06, "sat": -0.03}},
	{"id": "beruhigung", "name": "Beruhigungstabletten", "class": "sedativ", "price": 18, "policy": {"use_illegal": false, "purchase_channels": ["retail"], "confiscate_on_arrest": false},
		"onset": 12.0, "peak": 120.0, "duration": 240.0, "comedown": 45.0,
		"fx": {"speed": -0.06, "stamina_regen": -0.20, "pain": 0.5, "spread": -0.20, "sway": 0.05,
			"social": 0.05, "fov": -3.0, "sat": -0.05, "vignette": 0.10},
		"down": {"spread": 0.08, "sway": 0.10, "stamina_regen": -0.10}},
	{"id": "koffein", "name": "Koffein-Tabletten", "class": "stimulans", "price": 6, "policy": {"use_illegal": false, "purchase_channels": ["retail"], "confiscate_on_arrest": false},
		"onset": 5.0, "peak": 60.0, "duration": 150.0, "comedown": 20.0,
		"fx": {"stamina_regen": 0.25, "spread": 0.04, "fov": 1.0},
		"down": {"stamina_regen": -0.15}},
	{"id": "tabak", "name": "Zigaretten (Schachtel)", "class": "stimulans", "price": 8, "policy": {"use_illegal": false, "purchase_channels": ["retail"], "confiscate_on_arrest": false},
		"onset": 1.0, "peak": 12.0, "duration": 60.0, "comedown": 18.0,
		"fx": {"stamina_regen": -0.05, "sway": 0.04},
		"down": {"stamina_regen": -0.03}},
	{"id": "speed", "name": "Speed", "class": "stimulans", "price": 35, "policy": {"use_illegal": true, "purchase_channels": ["fence"], "confiscate_on_arrest": true},
		"onset": 3.0, "peak": 90.0, "duration": 200.0, "comedown": 60.0,
		"fx": {"speed": 0.08, "stamina_regen": 0.50, "stamina_cost": -0.20, "pain": 0.4, "spread": 0.08,
			"melee": 0.15, "aggro": 0.30, "sway": 0.08, "fov": 4.0, "contrast": 0.03},
		"down": {"stamina_regen": -0.50, "speed": -0.06, "sat": -0.04, "vignette": 0.20, "sway": 0.10}},
	{"id": "pille", "name": "Pille", "class": "party", "price": 40, "policy": {"use_illegal": true, "purchase_channels": ["fence"], "confiscate_on_arrest": true},
		"onset": 15.0, "peak": 150.0, "duration": 300.0, "comedown": 120.0,
		"fx": {"speed": 0.02, "stamina_cost": -0.30, "pain": 0.3, "spread": 0.12, "social": 0.40,
			"sway": 0.20, "fov": 6.0, "sat": 0.02, "contrast": -0.02},
		"down": {"stamina_regen": -0.60, "speed": -0.05, "sat": -0.06, "vignette": 0.25}},
]

const CLASSES: Array[String] = ["alkohol", "sedativ", "stimulans", "party"]

## Harte Klemmen des Effektvektors (docs/RPG_CRIME_ARCHITECTURE.md §3.5).
## sat/contrast sind Offsets auf 1,08/1,12 (DayNight) — Deckel 1,10/1,20
## aus den Tests phase35/phase45.
const CLAMPS := {
	"speed": [-0.15, 0.15],
	"spread": [-0.30, 0.50],
	"fov": [-5.0, 8.0],
	"sat": [-0.10, 0.02],
	"contrast": [-0.08, 0.05],
	"vignette": [0.0, 0.45],
	"sway": [0.0, 0.60],
}

## Toleranz je Klasse: +0,2 pro Dosis (max. 0,6), −0,1 je Spielstunde.
## 0,6 / 0,1 = 6 Spielstunden — so lange braucht die volle Toleranz zum
## Abbau (Doc: „innerhalb von 6 Spielstunden").
const TOLERANCE_STEP := 0.2
const TOLERANCE_MAX := 0.6
const TOLERANCE_DECAY := 0.1
## Wirkung × (1 − Toleranz), nie unter 40 %.
const MIN_EFFECT := 0.4
## Kater: Anstieg auf 1 über 25 % der Kater-Dauer, dann linearer Abfall.
const DOWN_SHARE := 0.25
## Kater-Dauer = comedown × (1 + Toleranz), aber nie länger als 2 min real
## (Leitplanke §6: „Kater ≤ 2 min real").
const DOWN_MAX_S := 120.0

## Mischrausch ab 3 verschiedenen aktiven Substanzen.
const MIX_MIN := 3
const MIX_FX := {"spread": 0.20, "sway": 0.30, "stamina_regen": -0.30}
## Ab diesem Rausch-Level gilt eine Substanz als „aktiv".
const ACTIVE_EPS := 0.1

## Speed bei HP < 25: einmalig −5 HP (nie tödlich).
const SPEED_HP_BELOW := 25.0
## Phase 74: HP-kritischer Herzschlag (Architektur §3.4) — unabhängig vom Rausch.
const CRIT_HP := 20.0
const SPEED_HP_COST := 5.0

## Soziale Wirkung → Preis-Faktor in POI-Menüs (Sympathie drückt Preise).
const SOCIAL_PRICE := 0.5
const SOCIAL_PRICE_MIN := 0.75
const SOCIAL_PRICE_MAX := 1.10
## Aggression → Faktor auf den Heat einer Straftat.
const AGGRO_HEAT_MAX := 1.0

## Tönung je Klasse (ein ColorRect, kein Shader) — gewichtetes Mittel der
## aktiven Substanzen, Alpha = TINT_ALPHA × Summe der Rausch-Level.
const CLASS_TINT := {
	"alkohol": Color(1.0, 0.72, 0.35),
	"sedativ": Color(0.45, 0.55, 0.85),
	"stimulans": Color(0.85, 0.95, 1.0),
	"party": Color(0.95, 0.45, 0.9),
}
const TINT_ALPHA := 0.10
const TINT_ALPHA_MAX := 0.22


# ------------------------------------------------------------
# Katalog
# ------------------------------------------------------------

static func by_id(id: String) -> Dictionary:
	for s in SUBSTANCES:
		if str(s["id"]) == id:
			return s
	return {}


static func is_substance(id: String) -> bool:
	return not by_id(id).is_empty()


static func name_of(id: String) -> String:
	var s := by_id(id)
	return str(s["name"]) if not s.is_empty() else id


static func class_of(id: String) -> String:
	var s := by_id(id)
	return str(s["class"]) if not s.is_empty() else ""


static func price_of(id: String) -> int:
	var s := by_id(id)
	return int(s["price"]) if not s.is_empty() else 0


static func policy_for(id: String) -> Dictionary:
	var s := by_id(id)
	var policy: Variant = s.get("policy", {})
	return policy if policy is Dictionary else {}


static func is_use_illegal(id: String) -> bool:
	return bool(policy_for(id).get("use_illegal", false))


static func can_buy_at_retail(id: String) -> bool:
	var channels: Variant = policy_for(id).get("purchase_channels", [])
	return channels is Array and channels.has(CHANNEL_RETAIL)


static func can_buy_at_fence(id: String) -> bool:
	var channels: Variant = policy_for(id).get("purchase_channels", [])
	return channels is Array and channels.has(CHANNEL_FENCE)


static func confiscate_on_arrest(id: String) -> bool:
	return bool(policy_for(id).get("confiscate_on_arrest", false))


static func ids() -> Array[String]:
	var out: Array[String] = []
	for s in SUBSTANCES:
		out.append(str(s["id"]))
	return out


static func illegal_use_ids() -> Array[String]:
	var out: Array[String] = []
	for s in SUBSTANCES:
		if is_use_illegal(str(s["id"])):
			out.append(str(s["id"]))
	return out


static func fence_ids() -> Array[String]:
	var out: Array[String] = []
	for s in SUBSTANCES:
		if can_buy_at_fence(str(s["id"])):
			out.append(str(s["id"]))
	return out


## Policy-Integrität getrennt von Effekt-/Katalogwerten.
static func policy_problems(policy: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if typeof(policy.get("use_illegal", null)) != TYPE_BOOL:
		out.append("use_illegal fehlt oder ist kein Bool")
	if typeof(policy.get("confiscate_on_arrest", null)) != TYPE_BOOL:
		out.append("confiscate_on_arrest fehlt oder ist kein Bool")
	var channels: Variant = policy.get("purchase_channels", null)
	if not (channels is Array):
		out.append("purchase_channels fehlt oder ist kein Array")
	elif channels.is_empty():
		out.append("purchase_channels ist leer")
	else:
		var seen_channels := {}
		for raw_channel in channels:
			var channel := str(raw_channel)
			if not PURCHASE_CHANNELS.has(channel):
				out.append("unbekannter purchase_channel: %s" % channel)
			elif seen_channels.has(channel):
				out.append("doppelter purchase_channel: %s" % channel)
			seen_channels[channel] = true
	return out


## Katalog-Integrität (leer = alles in Ordnung).
static func catalog_problems() -> Array[String]:
	var out: Array[String] = []
	var seen := {}
	for s in SUBSTANCES:
		var id := str(s.get("id", ""))
		if id == "":
			out.append("Substanz ohne id")
			continue
		if seen.has(id):
			out.append("doppelte id: %s" % id)
		seen[id] = true
		if str(s.get("name", "")) == "":
			out.append("%s: kein Name" % id)
		if not CLASSES.has(str(s.get("class", ""))):
			out.append("%s: unbekannte Klasse" % id)
		var raw_policy: Variant = s.get("policy", {})
		if not raw_policy is Dictionary:
			out.append("%s: policy fehlt oder ist kein Dictionary" % id)
		else:
			for problem in policy_problems(raw_policy):
				out.append("%s: %s" % [id, problem])
		if int(s.get("price", 0)) <= 0:
			out.append("%s: price <= 0" % id)
		for k in ["onset", "peak", "duration", "comedown"]:
			if float(s.get(k, 0.0)) <= 0.0:
				out.append("%s: %s <= 0" % [id, k])
		for vec in ["fx", "down"]:
			var d: Variant = s.get(vec, {})
			if not (d is Dictionary) or (d as Dictionary).is_empty():
				out.append("%s: %s fehlt/leer" % [id, vec])
				continue
			for key in (d as Dictionary):
				if not KEYS.has(str(key)):
					out.append("%s: unbekannter %s-Schlüssel %s" % [id, vec, str(key)])
	return out


# ------------------------------------------------------------
# Kurven (rein)
# ------------------------------------------------------------

## Rausch-Level einer Dosis: t = Sekunden seit Einnahme.
## Anstieg über onset (smoothstep), Plateau 1,0 über peak, linearer
## Abfall über duration auf 0.
static func level(sub: Dictionary, t: float) -> float:
	var onset := float(sub["onset"])
	var peak := float(sub["peak"])
	var duration := float(sub["duration"])
	if t <= 0.0:
		return 0.0
	if t < onset:
		return smoothstep(0.0, onset, t)
	if t < onset + peak:
		return 1.0
	if t < onset + peak + duration:
		return 1.0 - (t - onset - peak) / duration
	return 0.0


## Kater-Dauer: comedown × (1 + Toleranz), gedeckelt auf DOWN_MAX_S.
static func down_duration(sub: Dictionary, tol: float = 0.0) -> float:
	return minf(DOWN_MAX_S, float(sub["comedown"]) * (1.0 + clampf(tol, 0.0, TOLERANCE_MAX)))


## Kater-Level einer Dosis: startet nach dem Rausch, Anstieg auf 1 über
## 25 % der Kater-Dauer, dann linearer Abfall auf 0.
static func down_level(sub: Dictionary, t: float, tol: float = 0.0) -> float:
	var start := float(sub["onset"]) + float(sub["peak"]) + float(sub["duration"])
	var d := down_duration(sub, tol)
	var u := t - start
	if u <= 0.0 or u >= d:
		return 0.0
	var rise := d * DOWN_SHARE
	if u < rise:
		return smoothstep(0.0, rise, u)
	return 1.0 - (u - rise) / (d - rise)


## Gesamtdauer einer Dosis (Rausch + Kater).
static func total_time(sub: Dictionary, tol: float = 0.0) -> float:
	return float(sub["onset"]) + float(sub["peak"]) + float(sub["duration"]) + down_duration(sub, tol)


## Effektvektor auf die harten Klemmen begrenzen (pain auf 0..1).
static func clamp_fx(fx: Dictionary) -> Dictionary:
	var out := fx.duplicate()
	for k in CLAMPS:
		var lim: Array = CLAMPS[k]
		out[k] = clampf(float(out.get(k, 0.0)), float(lim[0]), float(lim[1]))
	out["pain"] = clampf(float(out.get("pain", 0.0)), 0.0, 1.0)
	return out


## Effektvektor aller Dosen: Σ level × fx × scale + Σ down × down_fx,
## bei Mischrausch zusätzlich MIX_FX; danach geklemmt.
## Dosis: {"id": String, "t": float, "scale": float, "tol": float}
## (scale = Wirkung bei Einnahme, tol = Toleranz bei Einnahme).
static func effects(doses: Array) -> Dictionary:
	var out := {}
	for k in KEYS:
		out[k] = 0.0
	var active := {}
	for raw in doses:
		var d: Dictionary = raw
		var id := str(d.get("id", ""))
		var sub := by_id(id)
		if sub.is_empty():
			continue
		var t := float(d.get("t", 0.0))
		var tol := float(d.get("tol", 0.0))
		var lv := level(sub, t) * float(d.get("scale", 1.0))
		if lv > ACTIVE_EPS:
			active[id] = true
		if lv > 0.0:
			var fx: Dictionary = sub["fx"]
			for k in fx:
				out[k] = float(out.get(k, 0.0)) + lv * float(fx[k])
		var dn := down_level(sub, t, tol)
		if dn > 0.0:
			var down: Dictionary = sub["down"]
			for k in down:
				out[k] = float(out.get(k, 0.0)) + dn * float(down[k])
	if active.size() >= MIX_MIN:
		for k in MIX_FX:
			out[k] = float(out.get(k, 0.0)) + float(MIX_FX[k])
		out["mixed"] = 1.0
	return clamp_fx(out)


## Anzahl verschiedener aktiver Substanzen (Rausch-Level > ACTIVE_EPS).
static func active_count(doses: Array) -> int:
	var active := {}
	for raw in doses:
		var d: Dictionary = raw
		var sub := by_id(str(d.get("id", "")))
		if sub.is_empty():
			continue
		if level(sub, float(d.get("t", 0.0))) * float(d.get("scale", 1.0)) > ACTIVE_EPS:
			active[str(d["id"])] = true
	return active.size()


static func is_mixed(doses: Array) -> bool:
	return active_count(doses) >= MIX_MIN


## Höchster Kater-Level über alle Dosen (0 = kein Kater).
static func down_max(doses: Array) -> float:
	var top := 0.0
	for raw in doses:
		var d: Dictionary = raw
		var sub := by_id(str(d.get("id", "")))
		if sub.is_empty():
			continue
		top = maxf(top, down_level(sub, float(d.get("t", 0.0)), float(d.get("tol", 0.0))))
	return top


## Σ Rausch-Level (× scale) aller Dosen der angegebenen Klassen.
static func class_level(doses: Array, classes: Array) -> float:
	var sum := 0.0
	for raw in doses:
		var d: Dictionary = raw
		var sub := by_id(str(d.get("id", "")))
		if sub.is_empty() or not classes.has(str(sub["class"])):
			continue
		sum += level(sub, float(d.get("t", 0.0))) * float(d.get("scale", 1.0))
	return sum


# ------------------------------------------------------------
# Toleranz
# ------------------------------------------------------------

static func tolerance_after(tol: float, n: int = 1) -> float:
	return clampf(tol + TOLERANCE_STEP * float(n), 0.0, TOLERANCE_MAX)


static func tolerance_decay(tol: float, hours: float) -> float:
	return clampf(tol - TOLERANCE_DECAY * maxf(0.0, hours), 0.0, TOLERANCE_MAX)


## Wirkung × (1 − Toleranz), nie unter MIN_EFFECT.
static func effect_scale(tol: float) -> float:
	return maxf(MIN_EFFECT, 1.0 - clampf(tol, 0.0, TOLERANCE_MAX))


# ------------------------------------------------------------
# Ableitungen für die Systeme
# ------------------------------------------------------------

## Preis-Faktor aus sozialer Wirkung (Sympathie drückt Preise).
static func price_factor(social: float) -> float:
	return clampf(1.0 - SOCIAL_PRICE * social, SOCIAL_PRICE_MIN, SOCIAL_PRICE_MAX)


## Heat-Faktor aus Aggression (Straftaten fallen mehr auf).
static func heat_factor(aggro: float) -> float:
	return 1.0 + clampf(aggro, 0.0, AGGRO_HEAT_MAX)


## Tönung (ColorRect): gewichtetes Mittel der Klassen-Farben, Alpha aus
## der Summe der Rausch-Level. Ohne Rausch: transparent.
static func tint_for(doses: Array) -> Color:
	var r := 0.0
	var g := 0.0
	var b := 0.0
	var sum := 0.0
	for raw in doses:
		var d: Dictionary = raw
		var sub := by_id(str(d.get("id", "")))
		if sub.is_empty():
			continue
		var lv := level(sub, float(d.get("t", 0.0))) * float(d.get("scale", 1.0))
		if lv <= 0.0:
			continue
		var c: Color = CLASS_TINT[str(sub["class"])]
		r += c.r * lv
		g += c.g * lv
		b += c.b * lv
		sum += lv
	if sum <= 0.001:
		return Color(0.0, 0.0, 0.0, 0.0)
	return Color(r / sum, g / sum, b / sum, minf(TINT_ALPHA_MAX, TINT_ALPHA * sum))


## HUD-Text: „Rausch: Speed, Pille · Kater 1:32 · Mischrausch · Vorrat: …".
static func status_text(doses: Array, stock: Dictionary = {}) -> String:
	var seen := {}
	var down_left := 0.0
	for raw in doses:
		var d: Dictionary = raw
		var sub := by_id(str(d.get("id", "")))
		if sub.is_empty():
			continue
		var t := float(d.get("t", 0.0))
		var tol := float(d.get("tol", 0.0))
		if level(sub, t) * float(d.get("scale", 1.0)) > ACTIVE_EPS:
			seen[str(d["id"])] = true
		if down_level(sub, t, tol) > 0.05:
			down_left = maxf(down_left, total_time(sub, tol) - t)
	var names: Array[String] = []
	var have: Array[String] = []
	for s in SUBSTANCES:
		var id := str(s["id"])
		if seen.has(id):
			names.append(str(s["name"]))
		var n := int(stock.get(id, 0))
		if n > 0:
			have.append("%s ×%d" % [str(s["name"]), n])
	var parts: Array[String] = []
	if not names.is_empty():
		parts.append("Rausch: " + ", ".join(names))
	if down_left > 0.0:
		var secs := int(ceil(down_left))
		parts.append("Kater %d:%02d" % [int(float(secs) / 60.0), secs % 60])
	if seen.size() >= MIX_MIN:
		parts.append("Mischrausch")
	if not have.is_empty():
		parts.append("Vorrat: " + ", ".join(have))
	return " · ".join(parts)
