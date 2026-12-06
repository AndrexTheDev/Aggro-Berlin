class_name SafehouseLib
extends RefCounted
## ============================================================
## SafehouseLib — Safehouse-Upgrades, reine Mathe (Phase 25)
## ------------------------------------------------------------
## GTA Online (GTA Wiki [9][10], Mansions [11]): Apartments mit
## Garage (Fahrzeug-Spawn), Mansions mit Armory/Workshop als
## Kauf-Upgrades. Berlin: 3 Safehouse-Upgrades — Garage (Personal-
## Wagen), Waffenkammer (Munition), Sanitätsstation (Heilung).
## Eine Wahrheit für Preise/Benefits — Logik UND Test.
## ============================================================

const BENEFIT_RADIUS := 8.0       # m Nähe zum Safehouse für Benefits
const HEAL_COOLDOWN := 30.0       # s zwischen Heal/Ammo-Refills
const GARAGE_OFFSET := Vector3(6, 0.8, 4)   # Wagen-Spawn relativ zum Safehouse

## Upgrade-Katalog (id → Preis + Name + Beschreibung).
static var UPGRADES: Array[Dictionary] = [
	{"id": "garage", "name": "Garage", "price": 8000,
		"desc": "Personal-Wagen steht am Safehouse bereit"},
	{"id": "armory", "name": "Waffenkammer", "price": 12000,
		"desc": "Munition wird am Safehouse aufgefüllt"},
	{"id": "medstation", "name": "Sanitätsstation", "price": 6000,
		"desc": "Volle Heilung am Safehouse"},
	{"id": "deko", "name": "Deko-Paket", "price": 4500,
		"desc": "Wandbilder, Pflanzen & Stehlampe (GTA-Interior-Stil)"},
]


## Preis eines Upgrades (0 wenn unbekannt).
static func upgrade_price(id: String) -> int:
	for u in UPGRADES:
		if str(u["id"]) == id:
			return int(u["price"])
	return 0


## Name eines Upgrades.
static func upgrade_name(id: String) -> String:
	for u in UPGRADES:
		if str(u["id"]) == id:
			return str(u["name"])
	return id


## Ist ein Upgrade in der Liste?
static func has_upgrade(list: Array, id: String) -> bool:
	return list.has(id)


## Ist der Spieler nah genug für Benefits?
static func in_range(dist: float) -> bool:
	return dist <= BENEFIT_RADIUS


# ------------------------------------------------------------
# Phase 26: Safehouse-Innenraum (Bett + Waffenschrank)
# ------------------------------------------------------------

## Bett-Schlaf spult die Zeit vor (GTA V: Michael 6 h) [8][9].
const BED_SLEEP_HOURS := 6.0


## Bett hinten links im POI-Inneren (Tresen/Tisch bleiben frei).
## p = BerlinPOI-Dict (hat "size"); PropertyLib-Dicts bekommen den
## Altbau-Default (14×12), damit beide Quellen funktionieren.
static func bed_pos(p: Dictionary) -> Vector3:
	var pos: Vector3 = p["pos"]
	var size: Vector3 = p.get("size", Vector3(14, 12, 12))
	return pos + Vector3(-size.x * 0.5 + 2.6, 0.0, size.z * 0.5 - 2.8)


## Waffenschrank hinten rechts im POI-Inneren.
static func locker_pos(p: Dictionary) -> Vector3:
	var pos: Vector3 = p["pos"]
	var size: Vector3 = p.get("size", Vector3(14, 12, 12))
	return pos + Vector3(size.x * 0.5 - 1.7, 0.0, size.z * 0.5 - 1.5)


# ------------------------------------------------------------
# Phase 27: Kleiderschrank + TV im Safehouse
# ------------------------------------------------------------

## TV-Zeitvertreib spult 1 h vor (GTA: TV schauen im Safehouse).
const TV_HOURS := 1.0


## Kleiderschrank vorne rechts (Tresen bleibt frei).
static func wardrobe_pos(p: Dictionary) -> Vector3:
	var pos: Vector3 = p["pos"]
	var size: Vector3 = p.get("size", Vector3(14, 12, 12))
	return pos + Vector3(size.x * 0.5 - 1.7, 0.0, -size.z * 0.5 + 2.2)


## TV an der linken Wand (Mitte).
static func tv_pos(p: Dictionary) -> Vector3:
	var pos: Vector3 = p["pos"]
	var size: Vector3 = p.get("size", Vector3(14, 12, 12))
	return pos + Vector3(-size.x * 0.5 + 1.4, 0.0, 0.5)
