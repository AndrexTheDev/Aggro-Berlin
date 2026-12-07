class_name GoodsLib
extends RefCounted
## ============================================================
## GoodsLib — Beute & Schwarzware (Phase 72)
## ------------------------------------------------------------
## Reine Daten/Mathe: 7 Waren mit Grundpreis, Hitze und Kategorie,
## Traglast, Raub-Beute je POI, Bergung am Schrottplatz. Eine
## Wahrheit für Game, POIService, FenceSystem, ArrestService und
## Test (docs/RPG_CRIME_ARCHITECTURE.md §3.2).
## ============================================================

## Traglast in Stück. Kleidung kommt aus Phase 70 (carry je Teil).
## Hinweis: Das Start-Inventar (12 Schrott + 5 Elektronik = 17 Waren) liegt
## damit über der Traglast mit Rucksack (16) — der Spieler muss erst
## abgeben/verbauen. Doc-Wert (RPG_CRIME_ARCHITECTURE §3.2), nicht angepasst.
const CARRY_BASE := 12
## Doku-Wert: der Rucksack bringt +4 (WardrobeLib.carry_bonus).
const CARRY_BACKPACK := 4
## Ab dieser Hitze wird Ware bei Busted konfisziert.
const HOT_CONFISCATE := 2
## Juwelen gibt es höchstens einmal pro Spieltag (sonst Geld-Drucker).
const JEWELRY_PER_DAY := 1

## hot: 0 = harmlos, 1 = verdächtig, 2 = Beweismittel, 3 = heiß.
const GOODS: Array[Dictionary] = [
	{"id": "scrap_metal", "name": "Schrott", "base": 12, "hot": 0, "cat": "schrott"},
	{"id": "copper", "name": "Kupferkabel", "base": 45, "hot": 1, "cat": "schrott"},
	{"id": "electronics", "name": "Elektronik", "base": 60, "hot": 1, "cat": "technik"},
	{"id": "car_parts", "name": "Kfz-Teile", "base": 180, "hot": 2, "cat": "technik"},
	{"id": "cigarettes", "name": "Zigaretten (unversteuert)", "base": 90, "hot": 1, "cat": "schmuggel"},
	{"id": "meds", "name": "Apothekenware", "base": 140, "hot": 2, "cat": "schmuggel"},
	{"id": "jewelry", "name": "Juwelen", "base": 900, "hot": 3, "cat": "beute"},
]
const CATEGORIES: Array[String] = ["schrott", "technik", "schmuggel", "beute"]
const HOT_NAMES: Array[String] = ["harmlos", "verdächtig", "Beweismittel", "heiß"]

## Tägliche Bergung am Schrottplatz (gratis, aber heiß).
const SALVAGE := {"car_parts": 1, "copper": 2, "scrap_metal": 2}
## POI mit Schmuckabteilung (Juwelen statt Apothekenware).
const JEWELRY_POI := "supermarkt_kadewe"


static func by_id(id: String) -> Dictionary:
	for g in GOODS:
		if str(g["id"]) == id:
			return g
	return {}


static func is_good(id: String) -> bool:
	return not by_id(id).is_empty()


static func name_of(id: String) -> String:
	var g := by_id(id)
	return str(g["name"]) if not g.is_empty() else id


static func base_price(id: String) -> float:
	var g := by_id(id)
	return float(g["base"]) if not g.is_empty() else 0.0


static func hot_of(id: String) -> int:
	var g := by_id(id)
	return int(g["hot"]) if not g.is_empty() else 0


static func hot_name(id: String) -> String:
	return HOT_NAMES[clampi(hot_of(id), 0, HOT_NAMES.size() - 1)]


static func cat_of(id: String) -> String:
	var g := by_id(id)
	return str(g["cat"]) if not g.is_empty() else ""


## Stückzahl aller Waren im Inventar (Komponenten zählen nicht).
static func count(components: Dictionary) -> int:
	var n := 0
	for g in GOODS:
		n += maxi(0, int(components.get(str(g["id"]), 0)))
	return n


## Freie Plätze bis zur Traglast (nie negativ).
static func free_slots(components: Dictionary, limit: int) -> int:
	return maxi(0, limit - count(components))


## Ware, die bei Busted konfisziert wird (hot >= HOT_CONFISCATE).
static func confiscatable(components: Dictionary) -> Dictionary:
	var out := {}
	for g in GOODS:
		var id := str(g["id"])
		var have := int(components.get(id, 0))
		if int(g["hot"]) >= HOT_CONFISCATE and have > 0:
			out[id] = have
	return out


## "2× Kfz-Teile, 1× Juwelen" (für Hinweise).
static func summary(counts: Dictionary) -> String:
	var parts: Array[String] = []
	for g in GOODS:
		var id := str(g["id"])
		if int(counts.get(id, 0)) > 0:
			parts.append("%d× %s" % [int(counts[id]), str(g["name"])])
	return ", ".join(parts)


## Raub-Beute eines POI: {"cash": int, "goods": {id: n}}.
## Kasse → teils Bargeld, teils Ware. Deterministisch (kein Würfel).
## jewelry_today: an diesem Tag gab es schon Juwelen (Tageslimit).
static func loot_for(poi_id: String, jewelry_today: bool = false) -> Dictionary:
	var out := {"cash": 0, "goods": {}}
	var p := BerlinPOI.by_id(poi_id)
	if p.is_empty():
		return out
	match int(p["type"]):
		BerlinPOI.Type.SPAETI:
			out["cash"] = 40
			out["goods"] = {"cigarettes": 2}
		BerlinPOI.Type.SUPERMARKT:
			out["cash"] = 125
			var g := {"cigarettes": 2, "electronics": 1}
			if poi_id == JEWELRY_POI:
				if not jewelry_today:
					g["jewelry"] = JEWELRY_PER_DAY
			else:
				g["meds"] = 1
			out["goods"] = g
		BerlinPOI.Type.DOENER:
			out["cash"] = 120
		BerlinPOI.Type.APOTHEKE:
			out["cash"] = 90
			out["goods"] = {"meds": 2}
		BerlinPOI.Type.TANKSTELLE:
			out["cash"] = 150
			out["goods"] = {"cigarettes": 2}
		BerlinPOI.Type.KLAMOTTEN:
			# Phase 77: Klamottenladen — nur die Kasse, keine Hehler-Ware.
			out["cash"] = 110
	return out
