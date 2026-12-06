class_name HydraulicLib
extends RefCounted
## ============================================================
## HydraulicLib — Lowrider-Hydraulik, reine Mathe (Phase 28)
## ------------------------------------------------------------
## GTA Online Benny's (GTA Wiki [5][6][7][8]): Hydraulik für
## Lowrider, Hop (Hüpfen) + Tilt (Neigen), 3 Leistungsstufen.
## Höhere Stufe = stärkerer Hop/Tilt, KEIN Top-Speed-Effekt.
## Berlin-Skala: €3000/€7000/€15000 statt GTA-Online-Inflation.
## Eine Wahrheit für Preis/Impuls — Logik UND Test.
## ============================================================

const MAX_LEVEL := 3
## Stufe 0 = keine Hydraulik (Serie).
static var STUFEN: Array[Dictionary] = [
	{"level": 1, "id": "standard", "name": "Standard-Hydraulik", "price": 3000, "hop": 2600.0, "tilt": 900.0},
	{"level": 2, "id": "custom", "name": "Custom-Hydraulik", "price": 7000, "hop": 4200.0, "tilt": 1500.0},
	{"level": 3, "id": "competition", "name": "Competition-Hydraulik", "price": 15000, "hop": 6200.0, "tilt": 2300.0},
]


## Preis einer Stufe (0 = Serie/unbekannt).
static func price(level: int) -> int:
	for s in STUFEN:
		if int(s["level"]) == level:
			return int(s["price"])
	return 0


## Name einer Stufe ("Serie" wenn 0/unbekannt).
static func name(level: int) -> String:
	for s in STUFEN:
		if int(s["level"]) == level:
			return str(s["name"])
	return "Serie"


## Aufwärts-Impuls beim Hop (Newton·s, skaliert mit Stufe).
static func hop_impulse(level: int) -> float:
	for s in STUFEN:
		if int(s["level"]) == level:
			return float(s["hop"])
	return 0.0


## Drehimpuls beim Tilt (skaliert mit Stufe).
static func tilt_impulse(level: int) -> float:
	for s in STUFEN:
		if int(s["level"]) == level:
			return float(s["tilt"])
	return 0.0


## Ist eine Stufe gültig (1–3)?
static func is_valid(level: int) -> bool:
	return level >= 1 and level <= MAX_LEVEL
