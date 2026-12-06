class_name RaceLib
extends RefCounted
## ============================================================
## RaceLib — EINE Renn-Rechnung (Phase 18)
## ------------------------------------------------------------
## Reine Statik für den AVUS-Kiez-Rundkurs: Checkpoints der Reihe
## nach (kein Abkürzen), Zeitmessung, Medaillen nach Zeit, Belohnung,
## Start-Sprung-Strafe. Muster: dreed47/simworks + astra-racer +
## lapmates-3d (alle MIT, nur die Idee). Physik/Anzeige/Test teilen
## sich diese eine Wahrheit.
## ============================================================

## Der Kurs: ein Rechteck-Rundkurs auf den Straßenlinien x=0/256, z=0/256
## (Road-Chunks liegen bei coord % 4 == 0 → Welt-Position k * 256).
## Start/Ziel am Kiez (Ursprung). Checkpoints alle ~128 m.
static var COURSE: Array[Vector3] = [
	Vector3(0, 0, 128),
	Vector3(0, 0, 256),
	Vector3(128, 0, 256),
	Vector3(256, 0, 256),
	Vector3(256, 0, 128),
	Vector3(256, 0, 0),
	Vector3(128, 0, 0),
	Vector3(0, 0, 0),      # Ziel = Start
]

const START_POS := Vector3(0, 0, 0)
const START_RADIUS := 9.0       # Einfahrt ins Startfeld löst das Rennen aus
const CHECKPOINT_RADIUS := 13.0 # Tor-Durchfahrt-Radius (m)
const COUNTDOWN := 3.0          # 3-2-1-GO (s)
const MAX_TIME := 300.0         # Abbruch nach so viel Zeit (s) — 2 Runden
const COOLDOWN := 8.0           # Sperre nach Rennen, damit es nicht sofort re-triggeriert
const JUMP_START_DIST := 2.5    # Bewegung vor GO über diese Distanz = Strafe
const JUMP_START_PENALTY := 5.0 # +5 s (astra-racer-Muster)

## Phase 19: Rundenzählung + KI-Gegner.
const LAPS := 2                 # Runden bis zum Ziel
const AI_COUNT := 2             # KI-Gegner
const AI_SPEED := 19.0          # KI-Tempo (m/s), etwas langsamer als der Spieler
const AI_SPEED_VAR := 2.5       # pro Gegner ±Varianz
const WIN_BONUS := 500          # Zusatz für Platz 1

## Medaillen nach Gesamtzeit für 2 Runden (Gold/Silber/Bronze) + Belohnung.
const GOLD_TIME := 95.0
const SILVER_TIME := 120.0
const BRONZE_TIME := 150.0
const GOLD_CASH := 1000
const SILVER_CASH := 600
const BRONZE_CASH := 300


static func checkpoint_count() -> int:
	return COURSE.size()


## Medaille + Belohnung für eine Gesamtzeit (inkl. Strafen).
static func medal_for_time(t: float) -> Dictionary:
	if t <= GOLD_TIME:
		return {"medal": "gold", "cash": GOLD_CASH}
	if t <= SILVER_TIME:
		return {"medal": "silber", "cash": SILVER_CASH}
	if t <= BRONZE_TIME:
		return {"medal": "bronze", "cash": BRONZE_CASH}
	return {"medal": "ohne", "cash": 0}


## Start-Sprung-Strafe: Distanz, die vor GO zurückgelegt wurde.
static func jump_start_penalty(distance_before_go: float) -> float:
	if distance_before_go > JUMP_START_DIST:
		return JUMP_START_PENALTY
	return 0.0


## Kurslänge (Polyline über die Checkpoints, vom Start aus).
static func course_length() -> float:
	var total := 0.0
	var prev := START_POS
	for cp in COURSE:
		total += prev.distance_to(cp)
		prev = cp
	return total


## Phase 19: Gesamtdistanz über alle Runden.
static func total_distance() -> float:
	return course_length() * float(LAPS)


## Punkt auf der Kurs-Polyline bei Distanz d (vom Start aus). Für die KI.
static func point_at_distance(d: float) -> Vector3:
	var len := course_length()
	if len <= 0.0:
		return START_POS
	var rem := fposmod(d, len)
	var prev := START_POS
	for cp in COURSE:
		var seg := prev.distance_to(cp)
		if rem <= seg:
			var t := rem / maxf(seg, 0.001)
			return prev.lerp(cp, t)
		rem -= seg
		prev = cp
	return COURSE[COURSE.size() - 1]


## Fahrtrichtung (normiert) auf der Polyline bei Distanz d. Für die KI.
static func dir_at_distance(d: float) -> Vector3:
	var a := point_at_distance(d)
	var b := point_at_distance(d + 2.0)
	var dir := b - a
	dir.y = 0.0
	if dir.length() < 0.001:
		return Vector3.FORWARD
	return dir.normalized()


# ------------------------------------------------------------
# Phase 21: Mehrere Kurse + Serienwertung (opt-in über KiezFon).
# Der Standard-Kurs "kiez" bleibt exakt der P18/P19-Kurs (Kompatibilität).
# ------------------------------------------------------------

## Tempelhof-Sprint: 256×512-Rechteck auf den Straßenlinien westlich des
## Flugplatzes, 1 Runde (längerer Sprint). Start/Ziel bei (-256, 768).
static var _AIRPORT_COURSE: Array[Vector3] = [
	Vector3(-256, 0, 512),
	Vector3(-256, 0, 256),
	Vector3(0, 0, 256),
	Vector3(0, 0, 512),
	Vector3(0, 0, 768),
	Vector3(-256, 0, 768),   # Ziel = Start
]

## Tiergarten-Runde: 256×256-Schleife durch den Park (PARK-Zone, scenisch),
## 2 Runden. Start/Ziel bei (-256, 0).
static var _PARK_COURSE: Array[Vector3] = [
	Vector3(-256, 0, 256),
	Vector3(-512, 0, 256),
	Vector3(-512, 0, 0),
	Vector3(-256, 0, 0),     # Ziel = Start
]

static var COURSES := {
	"kiez": {"name": "AVUS-Kiez-Ring", "start": START_POS, "course": COURSE,
		"laps": LAPS, "max_time": MAX_TIME,
		"gold": GOLD_TIME, "silber": SILVER_TIME, "bronze": BRONZE_TIME,
		"gold_cash": GOLD_CASH, "silber_cash": SILVER_CASH, "bronze_cash": BRONZE_CASH,
		"ai_count": AI_COUNT, "ai_speed": AI_SPEED},
	"airport": {"name": "Tempelhof-Sprint", "start": Vector3(-256, 0, 768), "course": _AIRPORT_COURSE,
		"laps": 1, "max_time": 220.0,
		"gold": 85.0, "silber": 105.0, "bronze": 130.0,
		"gold_cash": 1200, "silber_cash": 700, "bronze_cash": 350,
		"ai_count": 2, "ai_speed": 19.0},
	"park": {"name": "Tiergarten-Runde", "start": Vector3(-256, 0, 0), "course": _PARK_COURSE,
		"laps": 2, "max_time": 300.0,
		"gold": 110.0, "silber": 135.0, "bronze": 165.0,
		"gold_cash": 1000, "silber_cash": 600, "bronze_cash": 300,
		"ai_count": 2, "ai_speed": 19.0},
}

## Serien-Reihenfolge + Punkte für Platz 1/2/3 + Champion-Bonus.
static var SERIES_ORDER := ["kiez", "airport", "park"]
const SERIES_POINTS := [10, 6, 3]
const SERIES_BONUS := 1500        # Champion (≥ SERIES_WIN_POINTS nach 3 Rennen)
const SERIES_PARTICIPATION := 300 # Trostpflaster nach 3 Rennen ohne Sieg
const SERIES_WIN_POINTS := 20     # von max 30 (3× Platz 1)


static func course_ids() -> Array:
	return COURSES.keys()


static func course_data(id: String) -> Dictionary:
	return COURSES.get(id, COURSES["kiez"])


## Kurslänge für einen beliebigen Kurs (Polyline vom Start aus).
static func course_length_for(id: String) -> float:
	var c := course_data(id)
	var total := 0.0
	var prev: Vector3 = c["start"]
	for cp in (c["course"] as Array):
		total += prev.distance_to(cp)
		prev = cp
	return total


static func total_distance_for(id: String) -> float:
	return course_length_for(id) * float(course_data(id)["laps"])


## Punkt auf der Kurs-Polyline eines Kurses bei Distanz d (für die KI).
static func point_at_distance_for(id: String, d: float) -> Vector3:
	var c := course_data(id)
	var cps: Array = c["course"]
	var start: Vector3 = c["start"]
	var len := course_length_for(id)
	if len <= 0.0:
		return start
	var rem := fposmod(d, len)
	var prev := start
	for cp in cps:
		var seg := prev.distance_to(cp)
		if rem <= seg:
			var t := rem / maxf(seg, 0.001)
			return prev.lerp(cp, t)
		rem -= seg
		prev = cp
	return cps[cps.size() - 1]


static func dir_at_distance_for(id: String, d: float) -> Vector3:
	var a := point_at_distance_for(id, d)
	var b := point_at_distance_for(id, d + 2.0)
	var dir := b - a
	dir.y = 0.0
	if dir.length() < 0.001:
		return Vector3.FORWARD
	return dir.normalized()


## Medaille + Belohnung für einen Kurs (eigene Gold/Silber/Bronze-Zeiten).
static func medal_for_time_for(id: String, t: float) -> Dictionary:
	var c := course_data(id)
	if t <= float(c["gold"]):
		return {"medal": "gold", "cash": int(c["gold_cash"])}
	if t <= float(c["silber"]):
		return {"medal": "silber", "cash": int(c["silber_cash"])}
	if t <= float(c["bronze"]):
		return {"medal": "bronze", "cash": int(c["bronze_cash"])}
	return {"medal": "ohne", "cash": 0}


## Serienpunkte für eine Platzierung (1→10, 2→6, 3→3).
static func series_points_for_rank(rank: int) -> int:
	return SERIES_POINTS[clampi(rank - 1, 0, 2)]
