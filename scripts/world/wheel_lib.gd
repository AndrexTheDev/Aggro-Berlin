class_name WheelLib
extends RefCounted
## ============================================================
## WheelLib — Felgen-Kategorien, reine Mathe (Phase 26)
## ------------------------------------------------------------
## GTA V Los Santos Customs (GTA Wiki [7]): Felgen-Typen (Sport,
## Lowrider, Offroad, Chrome …) sind kosmetisch. Berlin: 4 Stile +
## Serie — ändern Rad-Visual (Radius/Breite/Material) und die
## Physics-Radgröße minimal (Offroad größer). Materialien werden
## statisch geteilt (1 Material pro Stil, alle Wagen).
## Eine Wahrheit für Preise/Stile — Logik UND Test.
## ============================================================

## Stil-Katalog: id, Name, Preis, Radius, Breite, Farbe, Metallic.
## Phase 49 (HL2-Finish): fester roughness pro Stil — polierter Felgenstahl
## statt Einheitswert (0.35): Chrome 0.22, Sport 0.30, weißwand 0.6,
## Gummi matt 0.85–0.90.
static var STYLES: Array[Dictionary] = [
	{"id": "stock", "name": "Serie", "price": 0, "radius": 0.35, "width": 0.25,
		"color": Color(0.08, 0.08, 0.09), "metallic": 0.0, "roughness": 0.85},
	{"id": "sport", "name": "Sport", "price": 800, "radius": 0.32, "width": 0.30,
		"color": Color(0.05, 0.05, 0.07), "metallic": 0.6, "roughness": 0.30},
	{"id": "chrome", "name": "Chrome", "price": 1200, "radius": 0.35, "width": 0.25,
		"color": Color(0.85, 0.87, 0.9), "metallic": 1.0, "roughness": 0.22},
	{"id": "offroad", "name": "Offroad", "price": 1000, "radius": 0.42, "width": 0.34,
		"color": Color(0.1, 0.09, 0.08), "metallic": 0.0, "roughness": 0.90},
	{"id": "lowrider", "name": "Lowrider (Whitewall)", "price": 900, "radius": 0.33, "width": 0.22,
		"color": Color(0.92, 0.9, 0.85), "metallic": 0.2, "roughness": 0.60},
]

static var _mats: Dictionary = {}


## Stil-Dict einer ID (Serie wenn unbekannt).
static func style_by_id(id: String) -> Dictionary:
	for s in STYLES:
		if str(s["id"]) == id:
			return s
	return STYLES[0]


## Preis eines Stils (0 = Serie/unbekannt).
static func style_price(id: String) -> int:
	return int(style_by_id(id)["price"])


## Geteiltes Material eines Stils (statischer Cache — 1 pro Stil).
static func material_for(id: String) -> StandardMaterial3D:
	var sid := str(style_by_id(id)["id"])
	if _mats.has(sid):
		return _mats[sid]
	var s := style_by_id(sid)
	var m := StandardMaterial3D.new()
	m.albedo_color = s["color"]
	m.metallic = float(s["metallic"])
	# Phase 49: per-Stil-Finish; alter Fallback-Wert 0.7 bleibt gültig.
	m.roughness = float(s.get("roughness", 0.7))
	_mats[sid] = m
	return m
