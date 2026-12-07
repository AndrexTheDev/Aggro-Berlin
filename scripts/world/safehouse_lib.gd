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
	# Phase 74: Tier-1-Verstecke (Bude/Garage) haben erst mit diesem
	# Upgrade einen Kleiderschrank (Architektur §3.7).
	{"id": "spind", "name": "Kleiderspind", "price": 1500,
		"desc": "Kleiderschrank für Bude/Garage — wechselt Look & löscht die Täterbeschreibung"},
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


## Phase 74: Interior-Streaming für weitere gekaufte Objekte (m).
const STREAM_IN := 60.0
const STREAM_OUT := 90.0


## Lokale Spot-Positionen (relativ zum Gebäude-Zentrum) — eine Wahrheit
## für SafehouseInterior UND Tests.
##  * Versteck (Bude/Garage/Wohnung/Haus): Bett hinten links, Waffenschrank
##    hinten rechts, Stash rechte Wand, TV linke Wand, Kleiderschrank vorne
##    rechts; die Tür (−Z, Mitte) und die POI-Beute (vordere Ecken) bleiben frei.
##  * Business (Kneipe/Späti/Club/Werkstatt/Hangar): wie bisher (Tresen
##    vorne, Tisch hinten), Stash vorne rechts.
static func layout(p: Dictionary) -> Dictionary:
	var size: Vector3 = p.get("size", Vector3(14, 12, 12))
	var hx := size.x * 0.5
	var hz := size.z * 0.5
	if PropertyLib.is_hideout(str(p.get("id", ""))):
		return {
			"bed": Vector3(-hx + 1.6, 0.0, hz - 1.5),
			"locker": Vector3(hx - 1.1, 0.0, hz - 0.9),
			"stash": Vector3(hx - 0.8, 0.0, 0.6),
			"tv": Vector3(-hx + 0.9, 0.0, -0.6),
			"wardrobe": Vector3(hx - 1.2, 0.0, -hz + 2.6),
		}
	return {
		"bed": Vector3(-hx + 2.6, 0.0, hz - 2.8),
		"locker": Vector3(hx - 1.7, 0.0, hz - 1.5),
		"stash": Vector3(hx - 0.8, 0.0, -hz + 0.9),
		"tv": Vector3(-hx + 1.4, 0.0, 0.5),
		"wardrobe": Vector3(hx - 1.7, 0.0, -hz + 2.2),
	}


## Bett hinten links im POI-Inneren (Tresen/Tisch bleiben frei).
## p = BerlinPOI-Dict (hat "size"); PropertyLib-Dicts bekommen den
## Altbau-Default (14×12), damit beide Quellen funktionieren.
static func bed_pos(p: Dictionary) -> Vector3:
	return (p["pos"] as Vector3) + (layout(p)["bed"] as Vector3)


## Waffenschrank hinten rechts im POI-Inneren.
static func locker_pos(p: Dictionary) -> Vector3:
	return (p["pos"] as Vector3) + (layout(p)["locker"] as Vector3)


# ------------------------------------------------------------
# Phase 27: Kleiderschrank + TV im Safehouse
# ------------------------------------------------------------

## TV-Zeitvertreib spult 1 h vor (GTA: TV schauen im Safehouse).
const TV_HOURS := 1.0


## Kleiderschrank vorne rechts (Tresen bleibt frei).
static func wardrobe_pos(p: Dictionary) -> Vector3:
	return (p["pos"] as Vector3) + (layout(p)["wardrobe"] as Vector3)


## TV an der linken Wand (Mitte).
static func tv_pos(p: Dictionary) -> Vector3:
	return (p["pos"] as Vector3) + (layout(p)["tv"] as Vector3)


## Stash-Kiste (Phase 74) — Beute lagern, bei Busted sicher.
static func stash_pos(p: Dictionary) -> Vector3:
	return (p["pos"] as Vector3) + (layout(p)["stash"] as Vector3)


## Phase 74: Möbel je Immobilie: [Modell, Zielbreite (m), x, y, z, Drehung]
## (lokal zum Gebäude-Zentrum). Modelle: KayKit/Quaternius CC0 aus
## assets/models/loot/ (CREDITS.md) — 1 Draw Call je Stück.
static func furniture(p: Dictionary) -> Array:
	var id := str(p.get("id", ""))
	var size: Vector3 = p.get("size", Vector3(14, 12, 12))
	var hx := size.x * 0.5
	var hz := size.z * 0.5
	var L := layout(p)
	var bed: Vector3 = L["bed"]
	var kind := int(PropertyLib.by_id(id).get("kind", -1))
	var out: Array = []
	if not PropertyLib.is_hideout(id):
		# Business: bis zu 3 Requisiten vorne links (Tresen bleibt frei).
		var a := Vector3(-hx + 0.9, 0.0, -hz + 0.9)
		var b := Vector3(-hx + 0.9, 0.0, -hz + 2.0)
		var c := Vector3(-hx + 2.1, 0.0, -hz + 0.8)
		match kind:
			PropertyLib.Kind.KNEIPE:
				out = [["food_crate_carrots", 0.7, a], ["food_crate_potatoes", 0.7, b],
					["prop_bottle_brown", 0.12, Vector3(0.6, 0.55, 2.0)]]
			PropertyLib.Kind.SPAETI:
				out = [["food_crate_potatoes", 0.7, a], ["food_crate_empty", 0.7, b],
					["prop_bottle_brown", 0.12, Vector3(0.6, 0.55, 2.0)]]
			PropertyLib.Kind.WERKSTATT, PropertyLib.Kind.HANGAR:
				out = [["pb_Pallet_Large", 1.4, b], ["pb_Barrel_C", 0.6, a],
					["pb_Box_C", 0.6, c]]
			PropertyLib.Kind.CLUB:
				out = [["fb_couch", 2.0, b], ["fb_table_low", 1.3, c], ["fb_lamp_standing", 0.5, a]]
			_:
				out = [["fb_armchair", 1.0, b], ["fb_table_small", 0.8, c], ["fb_lamp_table", 0.35, a]]
		return out
	match kind:
		PropertyLib.Kind.BUDE:
			out = [
				["fb_table_small", 0.8, Vector3(0.4, 0.0, 2.2)],
				["fb_chair_stool", 0.45, Vector3(0.4, 0.0, 1.4)],
				["fb_shelf_A_big", 1.4, Vector3(-0.9, 1.2, hz - 0.45)],
				["fb_pillow_A", 0.5, bed + Vector3(0.0, 0.45, 0.7)],
				["fb_book_set", 0.4, Vector3(0.3, 0.8, 2.25)],
				["prop_bottle_brown", 0.12, Vector3(0.6, 0.8, 2.0)],
				["food_crate_empty", 0.7, Vector3(-0.6, 0.0, -0.4)],
			]
		PropertyLib.Kind.GARAGE:
			out = [
				["fb_table_medium_long", 2.2, Vector3(0.2, 0.0, 2.9)],
				["fb_chair_stool", 0.45, Vector3(0.2, 0.0, 1.8)],
				["pb_Pallet_Large", 1.4, Vector3(0.8, 0.0, 0.2)],
				["pb_Box_C", 0.6, Vector3(0.7, 0.18, 0.3)],
				["pb_Barrel_C", 0.6, Vector3(-0.9, 0.0, 0.4)],
				["prop_crate_stack", 1.3, Vector3(-2.4, 0.0, -1.9)],
				["fb_lamp_standing", 0.5, Vector3(hx - 1.1, 0.0, 1.9)],
				["fb_pillow_A", 0.5, bed + Vector3(0.0, 0.45, 0.7)],
			]
		PropertyLib.Kind.HAUS:
			out = [
				["fb_couch", 2.0, Vector3(3.0, 0.0, 4.4), PI],
				["fb_couch", 2.0, Vector3(5.6, 0.0, 4.4), PI],
				["fb_table_low", 1.3, Vector3(3.6, 0.0, 3.1)],
				["fb_armchair", 1.0, Vector3(6.6, 0.0, 2.6)],
				["fb_armchair", 1.0, Vector3(0.9, 0.0, 3.0)],
				["fb_table_medium_long", 2.2, Vector3(-2.5, 0.0, -1.8)],
				["fb_chair_A", 0.55, Vector3(-3.2, 0.0, -0.7), PI],
				["fb_chair_B", 0.55, Vector3(-1.8, 0.0, -0.7), PI],
				["fb_chair_A", 0.55, Vector3(-3.2, 0.0, -2.9)],
				["fb_chair_B", 0.55, Vector3(-1.8, 0.0, -2.9)],
				["furn_table_round", 1.5, Vector3(3.2, 0.0, -1.6)],
				["fb_rug_rectangle_A", 2.6, Vector3(2.4, 0.0, 1.6)],
				["fb_rug_rectangle_A", 2.6, Vector3(-2.5, 0.0, -1.8)],
				["fb_lamp_standing", 0.5, Vector3(hx - 1.0, 0.0, 4.6)],
				["fb_lamp_standing", 0.5, Vector3(-hx + 0.8, 0.0, 2.6)],
				["fb_pictureframe_large_A", 1.0, Vector3(-1.0, 1.2, hz - 0.35)],
				["fb_pictureframe_large_A", 1.0, Vector3(4.0, 1.2, hz - 0.35)],
				["fb_cabinet_medium", 1.4, Vector3(-3.2, 0.0, hz - 0.6)],
				["fb_cabinet_small", 0.8, Vector3(-1.6, 0.0, hz - 0.6)],
				["fb_cactus_medium_A", 0.6, Vector3(-hx + 0.7, 0.0, -4.6)],
				["fb_cactus_medium_A", 0.6, Vector3(hx - 0.7, 0.0, -2.6)],
				["fb_lamp_table", 0.35, Vector3(3.2, 0.5, -1.6)],
				["fb_book_set", 0.4, Vector3(-2.5, 0.73, -1.8)],
				["fb_pillow_A", 0.5, bed + Vector3(-0.5, 0.45, 0.6)],
			]
		_:
			# Wohnung (Altbau-Apartment, Prenzlauer Berg): Mittelklasse.
			out = [
				["fb_couch", 2.0, Vector3(2.4, 0.0, 3.4), PI],
				["fb_table_low", 1.3, Vector3(2.4, 0.0, 2.1)],
				["fb_armchair", 1.0, Vector3(4.3, 0.0, 2.2)],
				["furn_table_round", 1.5, Vector3(-2.2, 0.0, -1.6)],
				["fb_chair_A", 0.55, Vector3(-2.2, 0.0, -0.5), PI],
				["fb_chair_B", 0.55, Vector3(-1.0, 0.0, -1.6)],
				["fb_rug_rectangle_A", 2.6, Vector3(1.0, 0.0, 0.4)],
				["fb_lamp_standing", 0.5, Vector3(hx - 1.1, 0.0, 3.6)],
				["fb_pictureframe_large_A", 1.0, Vector3(0.5, 1.2, hz - 0.35)],
				["fb_cabinet_medium", 1.4, Vector3(-2.4, 0.0, hz - 0.6)],
				["fb_cactus_medium_A", 0.6, Vector3(-hx + 0.7, 0.0, -3.4)],
				["fb_lamp_table", 0.35, Vector3(-2.2, 0.5, -1.6)],
				["fb_book_set", 0.4, Vector3(-1.9, 0.5, -1.9)],
				["fb_pillow_A", 0.5, bed + Vector3(-0.5, 0.45, 0.6)],
			]
	return out
