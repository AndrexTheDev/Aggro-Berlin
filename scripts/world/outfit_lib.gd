class_name OutfitLib
extends RefCounted
## ============================================================
## OutfitLib — Kleiderschrank-Outfits, reine Mathe (Phase 27)
## ------------------------------------------------------------
## GTA V Safehouse (GTA Wiki [8][9]): Kleiderschrank = Kleidung
## wechseln. Berlin: 4 Kiez-Looks als geteiltes Material auf den
## Player-Rig-Parts (NPCs unberührt), persistiert. "" = Standard.
## Eine Wahrheit für Looks/Material — Logik UND Test.
## ============================================================

static var OUTFITS: Array[Dictionary] = [
	{"id": "kiez_blau", "name": "Kiez-Blau", "color": Color(0.2, 0.35, 0.7)},
	{"id": "kreuzberg_rot", "name": "Kreuzberg-Rot", "color": Color(0.7, 0.15, 0.12)},
	{"id": "mitte_grau", "name": "Mitte-Grau", "color": Color(0.35, 0.35, 0.38)},
	{"id": "neon_gruen", "name": "Neon-Grün", "color": Color(0.2, 0.75, 0.3)},
]

static var _mats: Dictionary = {}


## Look-Dict einer ID ({} = Standard).
static func outfit_by_id(id: String) -> Dictionary:
	for o in OUTFITS:
		if str(o["id"]) == id:
			return o
	return {}


## Name eines Looks ("Standard" wenn leer/unbekannt).
static func outfit_name(id: String) -> String:
	var o := outfit_by_id(id)
	return str(o["name"]) if not o.is_empty() else "Standard"


## Nächster Look im Zyklus (Standard → blau → rot → grau → grün → Standard).
static func next_outfit_id(current: String) -> String:
	var ids: Array[String] = [""]
	for o in OUTFITS:
		ids.append(str(o["id"]))
	var idx := ids.find(current)
	if idx < 0:
		idx = 0
	return ids[(idx + 1) % ids.size()]


## Geteiltes Material eines Looks (null = Standard-MatLib „humanoid").
static func material_for(id: String) -> StandardMaterial3D:
	var o := outfit_by_id(id)
	if o.is_empty():
		return null
	if _mats.has(id):
		return _mats[id]
	var m := StandardMaterial3D.new()
	m.albedo_color = o["color"]
	m.roughness = 0.8
	_mats[id] = m
	return m
