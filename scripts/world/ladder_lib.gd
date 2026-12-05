class_name LadderLib
extends RefCounted
## ============================================================
## LadderLib — Feuerwehr-Drehleiter, reine Mathe (Phase 27)
## ------------------------------------------------------------
## GTA V Feuerwehrwagen: Wasserkanone. Berlin: Drehleiter mit
## 3 Stufen — höherer Sprüh-Ursprung (+2.5 m/Stufe) und mehr
## Reichweite (+4 m/Stufe), Taste G (landing_gear) schaltet durch.
## Eine Wahrheit für Höhe/Reichweite/Stufen — Logik UND Test.
## ============================================================

const MAX_LEVEL := 3              # Stufen 0 (eingefahren) bis 3
const BASE_HEIGHT := 1.5          # m Sprüh-Ursprung eingefahren
const HEIGHT_PER_LEVEL := 2.5     # m Höhe je Stufe
const RANGE_BONUS := 4.0          # m Reichweite je Stufe


## Sprüh-Ursprung-Höhe über dem Wagen.
static func spray_height(level: int) -> float:
	return BASE_HEIGHT + HEIGHT_PER_LEVEL * float(clampi(level, 0, MAX_LEVEL))


## Wasserkanonen-Reichweite (FireLib-Basis + Bonus).
static func spray_range(level: int) -> float:
	return FireLib.WATER_RANGE + RANGE_BONUS * float(clampi(level, 0, MAX_LEVEL))


## Nächste Stufe (0→1→2→3→0, Taste G).
static func next_level(level: int) -> int:
	return (clampi(level, 0, MAX_LEVEL) + 1) % (MAX_LEVEL + 1)
