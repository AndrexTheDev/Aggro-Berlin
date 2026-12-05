class_name DecorLib
extends RefCounted
## ============================================================
## DecorLib — Safehouse-Deko, reine Mathe (Phase 28)
## ------------------------------------------------------------
## GTA Online Apartments/Mansions (GTA Wiki [9][10][11]): Interior-
## Style, Deko, Pflanzen, Beleuchtung. Berlin: Deko-Upgrade €4500 —
## Wandbilder, Topfpflanzen, Stehlampe (emissiv, KEIN Licht), Teppich.
## Nur im besessenen + aktiven Safehouse. Eine Wahrheit für Preis/
## Box-Layout — Logik UND Test.
## ============================================================

const PRICE := 4500               # € Deko-Paket (GTA-Online-Interior-Rezept)
const ID := "deko"


## Ist Deko in der Upgrade-Liste?
static func has_deco(list: Array) -> bool:
	return list.has(ID)


## Lampen-Farbe (emissiv, warm — kein echtes Licht, iGPU).
static func lamp_color() -> Color:
	return Color(1.0, 0.85, 0.55)


## Deko-Boxen relativ zur Raumgröße (pos = Raum-Mitte + Offset).
## Liefert Array[{pos, size, mat}] — SafehouseInterior merged sie.
static func decor_boxes(size: Vector3) -> Array[Dictionary]:
	var hx := size.x * 0.5
	var hz := size.z * 0.5
	return [
		# Wandbilder (2 Quads an der Rückwand, dunkler Rahmen + Bild).
		{"pos": Vector3(-hx + 0.3, 1.7, hz - 2.0), "size": Vector3(0.1, 1.0, 1.4), "mat": "poi_dark"},
		{"pos": Vector3(-hx + 0.35, 1.7, hz - 2.0), "size": Vector3(0.06, 0.8, 1.2), "mat": "poi_white"},
		{"pos": Vector3(hx - 0.3, 1.7, hz - 2.0), "size": Vector3(0.1, 1.0, 1.4), "mat": "poi_dark"},
		{"pos": Vector3(hx - 0.35, 1.7, hz - 2.0), "size": Vector3(0.06, 0.8, 1.2), "mat": "poi_white"},
		# Topfpflanzen (2 Ecken: Topf dunkel + Laub grün).
		{"pos": Vector3(-hx + 1.0, 0.3, -hz + 1.0), "size": Vector3(0.5, 0.6, 0.5), "mat": "poi_dark"},
		{"pos": Vector3(-hx + 1.0, 0.95, -hz + 1.0), "size": Vector3(0.7, 0.8, 0.7), "mat": "wood"},
		{"pos": Vector3(hx - 1.0, 0.3, -hz + 1.0), "size": Vector3(0.5, 0.6, 0.5), "mat": "poi_dark"},
		{"pos": Vector3(hx - 1.0, 0.95, -hz + 1.0), "size": Vector3(0.7, 0.8, 0.7), "mat": "wood"},
		# Teppich (Mitte, warm).
		{"pos": Vector3(0, 0.05, 0), "size": Vector3(3.0, 0.03, 2.2), "mat": "wood"},
	]
