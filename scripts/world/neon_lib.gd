class_name NeonLib
extends RefCounted
## ============================================================
## NeonLib — Neon-Unterboden, reine Mathe (Phase 26)
## ------------------------------------------------------------
## GTA V Los Santos Customs (GTA Wiki [6]): Neon-Layout $1000–3000
## + Farbe $650 (13 Farben). Berlin: Rundum-Kit €1500 einmalig +
## Farbe €650 (8 Farben). iGPU-Gesetz: KEIN Licht — ein dünnes
## emissives Quad unter dem Wagen (1 Draw Call, Schatten aus).
## Eine Wahrheit für Preise/Farben — Logik UND Test.
## ============================================================

const KIT_PRICE := 1500           # € Rundum-Layout (GTA "Front, Back and Sides")
const COLOR_PRICE := 650          # € je Farbe (GTA V $650)

## Neon-Farben (GTA-Auswahl: White/Blue/Mint/Lime/Yellow/Orange/Red/Purple).
static var COLORS: Array[Dictionary] = [
	{"id": "white", "name": "Weiß", "color": Color(0.95, 0.95, 0.98)},
	{"id": "blue", "name": "Blau", "color": Color(0.15, 0.35, 0.95)},
	{"id": "mint", "name": "Mint", "color": Color(0.35, 0.95, 0.75)},
	{"id": "lime", "name": "Lime", "color": Color(0.55, 0.95, 0.15)},
	{"id": "yellow", "name": "Gelb", "color": Color(0.95, 0.9, 0.15)},
	{"id": "orange", "name": "Orange", "color": Color(0.95, 0.5, 0.1)},
	{"id": "red", "name": "Rot", "color": Color(0.95, 0.12, 0.15)},
	{"id": "purple", "name": "Lila", "color": Color(0.65, 0.2, 0.95)},
]


## Preis für einen Farbkauf: Kit (einmalig) + Farbe. 0 bei unbekannter ID.
static func neon_price(has_kit: bool, id: String) -> int:
	if neon_color(id) == Color(0, 0, 0, 0):
		return 0
	return COLOR_PRICE + (0 if has_kit else KIT_PRICE)


## Farbe einer ID (transparent = unbekannt/aus).
static func neon_color(id: String) -> Color:
	for c in COLORS:
		if str(c["id"]) == id:
			return c["color"]
	return Color(0, 0, 0, 0)


## Name einer ID.
static func neon_name(id: String) -> String:
	for c in COLORS:
		if str(c["id"]) == id:
			return str(c["name"])
	return id
