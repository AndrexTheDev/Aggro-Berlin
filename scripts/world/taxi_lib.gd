class_name TaxiLib
extends RefCounted
## ============================================================
## TaxiLib — EINE Taxi-Schicht-Rechnung (Phase 21)
## ------------------------------------------------------------
## GTA-V-Taxi-Work (r/GTAV) + GTA-IV-Taxi: Fahrer-Modus, Fahrpreis
## nach Distanz, Trinkgeld wächst mit aufeinanderfolgenden Fahrten
## (Serie, max nach 10), sinkt bei Zeitverzug und Schaden. Bewertung
## 1–5 Sterne aus Restzeit + Schaden; gute Fahrt (≥4 Sterne) hält die
## Serie, schlechte (≤2 Sterne) bricht sie. Reine Statik für headless
## Tests. Muster: Jaludex/VibeTaxi-Godot (MIT, Taxi-Idee) — eigener Code.
## ------------------------------------------------------------
## PERFORMANCE: nur Zahlen. Der Job hält 1 Taxi + 1 Fahrgast-NPC (Pool)
## nur während der Schicht. Erkennung = 2 Distanz-Checks pro Physik-Tick.
## ============================================================

const BASE_FARE := 3            # € Grundpreis
const PER_KM := 2               # € pro km
const PICKUP_RADIUS := 9.0      # m — Fahrgast abholen
const DELIVER_RADIUS := 11.0    # m — Ziel erreichen
const TIME_BASE := 90.0         # s Grundzeit pro Fahrt
const TIME_PER_KM := 25.0       # s pro km
const TIP_BASE := 20            # € Trinkgeld-Basis
const TIP_STREAK_STEP := 20     # € + pro Serien-Fahrt
const TIP_MAX_STREAK := 10      # Serie deckelt nach 10 Fahrten (GTA V)
const CRASH_SPEED := 8.0        # m/s — Aufprall darüber zählt als Schaden


## Fahrpreis aus Distanz (Grundpreis + km-Tarif).
static func fare_for_distance(d: float) -> int:
	return BASE_FARE + int(ceilf(d / 1000.0 * PER_KM))


## Zeitlimit für eine Fahrt (Grundzeit + km).
static func time_for_distance(d: float) -> float:
	return TIME_BASE + d / 1000.0 * TIME_PER_KM


## Trinkgeld-Basis aus der Serie (wächst bis 10 Fahrten).
static func tip_for_streak(streak: int) -> int:
	return TIP_BASE + mini(streak, TIP_MAX_STREAK) * TIP_STREAK_STEP


## Sterne 1–5 aus Restzeit-Quote und Schaden (GTA: Zeit + Crash).
static func stars(time_left_ratio: float, damage: int) -> int:
	var s := 5
	s -= mini(damage, 3)                 # jeder Crash bis zu 3 Sterne Abzug
	if time_left_ratio < 0.10:
		s -= 2
	elif time_left_ratio < 0.25:
		s -= 1
	return clampi(s, 1, 5)


## End-Trinkgeld: Basis × Sterne/5 (Schaden/Zeitverzug mindern Sterne).
static func tip_final(streak: int, time_left_ratio: float, damage: int) -> int:
	return int(roundf(float(tip_for_streak(streak)) * float(stars(time_left_ratio, damage)) / 5.0))


## Serie halten? Gute Fahrt (≥4 Sterne) erhöht, schlechte (≤2) bricht sie.
static func streak_after(streak: int, star_rating: int) -> int:
	if star_rating <= 2:
		return 0
	if star_rating >= 4:
		return mini(streak + 1, TIP_MAX_STREAK)
	return streak


## Nächster Fahrgast-Abholpunkt: ein Straßenpunkt 120–420 m entfernt.
static func pickup_pos(from: Vector3, rng: RandomNumberGenerator) -> Vector3:
	var ang := rng.randf() * TAU
	var dist := rng.randf_range(120.0, 420.0)
	var p := from + Vector3(cos(ang) * dist, 0.0, sin(ang) * dist)
	# Auf das Straßenraster (k×256) schnappen, damit der Fahrgast an der Straße steht.
	p.x = roundf(p.x / 256.0) * 256.0
	p.z = roundf(p.z / 256.0) * 256.0
	return p
