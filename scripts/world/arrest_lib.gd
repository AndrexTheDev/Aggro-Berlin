class_name ArrestLib
extends RefCounted
## ============================================================
## ArrestLib — Verhaftung/Busted, reine Mathe (Phase 27)
## ------------------------------------------------------------
## GTA V (GTA Wiki [1][3]): 1★ Polizei hält an (hold at gunpoint),
## Fahrzeug-Verhaftung erst nach ~1 min Verfolgung OHNE einen Cop
## zu verletzen + Stillstand. Busted = nächstes Revier, Kaution,
## Munition + Panzerung konfisziert. Berlin: ArrestService.
## Eine Wahrheit für Bedingungen/Kaution/Revier — Logik UND Test.
## ============================================================

const FOOT_RANGE := 3.0           # m Officer → Spieler (zu Fuß)
const FOOT_MAX_LEVEL := 2         # zu Fuß nur 1–2★ (≥3 schießt tödlich)
const CAR_RANGE := 10.0           # m Streifenwagen → Spieler-Wagen
const CAR_PURSUIT_TIME := 60.0    # s Verfolgung ohne Cop-Treffer (GTA ~1 min)
const STOP_SPEED := 1.0           # m/s "Stillstand"
const COUNTDOWN := 3.0            # s bis Busted
const FINE_BASE := 100            # € Kaution × Level
const SURRENDER_RANGE := 4.0      # m Officer → Spieler beim Ergeben (Phase 29)
const RESIST_COOLDOWN := 2.0      # s Sperre nach Widerstand (Phase 30)


## Zu Fuß verhaftbar: 1–2★, Officer nah, Spieler steht.
static func can_arrest_foot(level: int, dist: float, speed: float) -> bool:
	return level >= 1 and level <= FOOT_MAX_LEVEL and dist <= FOOT_RANGE and speed <= STOP_SPEED


## Im Wagen verhaftbar: ≥1★, 60 s Verfolgung, Streifenwagen nah, Wagen steht.
static func can_arrest_car(level: int, pursuit: float, dist: float, speed: float) -> bool:
	return level >= 1 and pursuit >= CAR_PURSUIT_TIME and dist <= CAR_RANGE and speed <= STOP_SPEED


## Phase 29: Ergeben (GTA VI) — 1–2★, Officer nah, Stillstand, Profil
## ≤ Violent, kein Cop-Treffer in dieser Verfolgung. Waffe holstern
## prüft der Service (Fäuste). Ergibt sofort Busted ohne Countdown.
static func can_surrender(level: int, tier: int, dist: float, speed: float, cop_hurt: bool) -> bool:
	return level >= 1 and level <= FOOT_MAX_LEVEL and not cop_hurt \
		and ProfileLib.can_surrender(tier) and dist <= SURRENDER_RANGE and speed <= STOP_SPEED


## Phase 30: Widerstand (GTA IV/V/VI) — losreißen während der Festnahme
## erhöht das Wanted um 1 Stern. Ziel-Heat = Mitte des nächsten Bands
## (decay-robust, wie ImpoundLib.STEAL_HEAT), gecappt bei 5★/100.
static func resist_heat(level: int) -> float:
	var next := mini(5, level + 1)
	return minf(100.0, float(next) * 20.0 + 10.0)


## Kaution: 100 × Level, gedeckelt auf Kontostand (nie negativ).
static func fine_for(level: int, money: int) -> int:
	return mini(maxi(0, money), FINE_BASE * maxi(1, level))


## Nächstes Revier (BerlinPOI Typ POLIZEI) → Tür-Position (Respawn).
static func nearest_station(pos: Vector3) -> Vector3:
	var best := Vector3.ZERO
	var best_d := 1e9
	for p in BerlinPOI.CATALOG:
		if int(p["type"]) == BerlinPOI.Type.POLIZEI:
			var door := BerlinPOI.door_pos(p)
			var d := door.distance_to(pos)
			if d < best_d:
				best_d = d
				best = door
	if best_d > 1e8:
		return pos + Vector3(0, 1.0, 6.0)
	return best + Vector3(0, 1.0, 0)
