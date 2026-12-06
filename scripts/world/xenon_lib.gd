class_name XenonLib
extends RefCounted
## ============================================================
## XenonLib — Xenon-Scheinwerfer, reine Mathe (Phase 27)
## ------------------------------------------------------------
## GTA V Los Santos Customs: Xenon-Farben = Neon-Farben, $650 pro
## Farbe (GTA Wiki Lights). Berlin: €650, 8 Farben (NeonLib),
## 2 Emissive-Quads vorn — KEIN echtes Licht (iGPU-Gesetz).
## Eine Wahrheit für Preis/Farbe — Logik UND Test.
## ============================================================

const PRICE := 650                # € pro Farbe (GTA V $650)


## Preis einer Xenon-Farbe (0 = unbekannt/aus).
static func price(id: String) -> int:
	if id == "" or NeonLib.neon_color(id) == Color(0, 0, 0, 0):
		return 0
	return PRICE


## Farbe einer ID (transparent = unbekannt/aus) — geteilt mit Neon.
static func color(id: String) -> Color:
	return NeonLib.neon_color(id)


## Name einer ID.
static func xenon_name(id: String) -> String:
	return NeonLib.neon_name(id)
