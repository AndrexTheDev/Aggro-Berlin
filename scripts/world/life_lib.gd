class_name LifeLib
extends RefCounted
## ============================================================
## LifeLib — Tagesplan für Berlins Leben, reine Mathematik (Phase 31)
## ------------------------------------------------------------
## GTA V: Passanten-/Verkehrsdichte folgt der Uhrzeit — nachts ruhig,
## morgens/abends Rush-Hour, tagsüber mittel. Berlin: Dichtekurve
## steuert die Ziel-Caps von NpcPool/TrafficManager + die Fern-Crowd.
## Eine Wahrheit für die Kurve — Logik UND Test.
## ============================================================

const NIGHT := 0.30           # Faktor nachts (0–6, 22–24 Uhr)
const DAY := 0.80             # Faktor tagsüber (ruhiger als Rush)
const RUSH := 1.00            # Faktor Rush-Hour (7–10, 16–19 Uhr)


## Dichte-Faktor für eine Spielstunde (0..1).
static func density(hour: float) -> float:
	var h := fposmod(hour, 24.0)
	if h < 6.0 or h >= 22.0:
		return NIGHT
	if is_rush(h):
		return RUSH
	return DAY


## Rush-Hour? (Berufsverkehr 7–10 und 16–19 Uhr.)
static func is_rush(hour: float) -> bool:
	var h := fposmod(hour, 24.0)
	return (h >= 7.0 and h < 10.0) or (h >= 16.0 and h < 19.0)


## Ziel-Anzahl Zivilisten für eine Basis-Cap + Uhrzeit.
static func civ_target(base: int, hour: float) -> int:
	return maxi(1, int(round(float(base) * density(hour))))


## Ziel-Anzahl Verkehrs-Autos für eine Basis-Cap + Uhrzeit.
static func traffic_target(base: int, hour: float) -> int:
	return maxi(1, int(round(float(base) * density(hour))))
