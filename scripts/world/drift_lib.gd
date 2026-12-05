class_name DriftLib
extends RefCounted
## ============================================================
## DriftLib — Low-Grip-Reifen + Reifenrauch, Mathe (Phase 25)
## ------------------------------------------------------------
## GTA Online (GTA Wiki [4][5]): Low Grip Tires $500 (LS Car Meet)
## = weniger Traktion → Driften. Tire Smoke (Burnout-Rauch) in
## Farben $1000–2500. Berlin: Low-Grip €500 (halbe Haftung),
## Reifenrauch als Mesh-Quads (kein GPU-Partikel), Farben €1000–2500.
## Eine Wahrheit für Preise/Drift-Erkennung — Logik UND Test.
## ============================================================

const LOW_GRIP_PRICE := 500       # € (GTA Online $500)
const LOW_GRIP_FACTOR := 0.5      # Haftung ×0.5 → quer
const SMOKE_MIN_SPEED := 5.0      # m/s ab hier Burnout-Rauch
const SMOKE_DRIFT_SPEED := 10.0   # m/s ab hier Drift-Rauch (Low-Grip + Lenkung)
const SMOKE_STEER_MIN := 0.3      # Lenkeinschlag für Drift-Rauch

## Reifenrauch-Farben + Preise (GTA Online Tire Smoke [4]).
static var SMOKE_COLORS: Array[Dictionary] = [
	{"id": "white", "name": "Weiß", "price": 1000, "color": Color(0.9, 0.9, 0.9)},
	{"id": "black", "name": "Schwarz", "price": 1250, "color": Color(0.12, 0.12, 0.13)},
	{"id": "blue", "name": "Blau", "price": 1500, "color": Color(0.2, 0.4, 0.9)},
	{"id": "yellow", "name": "Gelb", "price": 1750, "color": Color(0.95, 0.85, 0.1)},
	{"id": "purple", "name": "Lila", "price": 1900, "color": Color(0.6, 0.2, 0.85)},
	{"id": "orange", "name": "Orange", "price": 2000, "color": Color(0.95, 0.5, 0.1)},
	{"id": "green", "name": "Grün", "price": 2150, "color": Color(0.2, 0.8, 0.3)},
	{"id": "red", "name": "Rot", "price": 2250, "color": Color(0.9, 0.15, 0.15)},
	{"id": "pink", "name": "Pink", "price": 2500, "color": Color(0.95, 0.4, 0.7)},
]


## Preis einer Rauchfarbe (0 wenn unbekannt).
static func smoke_price(id: String) -> int:
	for c in SMOKE_COLORS:
		if str(c["id"]) == id:
			return int(c["price"])
	return 0


## Farbe einer Rauch-ID (transparent = kein Rauch).
static func smoke_color(id: String) -> Color:
	for c in SMOKE_COLORS:
		if str(c["id"]) == id:
			return c["color"]
	return Color(0, 0, 0, 0)


## Burnout/Drift-Rauch aktiv? Handbrake+Tempo ODER Low-Grip+Lenkung+Tempo.
static func is_smoking(handbrake: bool, speed: float, steer: float, low_grip: bool) -> bool:
	if speed < SMOKE_MIN_SPEED:
		return false
	if handbrake:
		return true
	return low_grip and absf(steer) >= SMOKE_STEER_MIN and speed >= SMOKE_DRIFT_SPEED


## Effektive Haftung (GRIP_SLIP × Faktor bei Low-Grip).
static func grip_slip(base_slip: float, low_grip: bool) -> float:
	return base_slip * (LOW_GRIP_FACTOR if low_grip else 1.0)
