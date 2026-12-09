class_name PropertyLib
extends RefCounted
## ============================================================
## PropertyLib — Immobilien-Katalog und Wirtschaftsrechnung (P15)
## ------------------------------------------------------------
## GTA5-Regeln (docs/PHASE15_RESEARCH.md):
##  * Kauf am „Zu verkaufen"-Schild vor dem Objekt
##  * jedes Objekt zahlt ein WÖCHENTLICHES Einkommen
##  * Rate hängt am Objekttyp, Break-even ist eine echte Rechnung
##  * Objekt ist Safehouse (Spawn-Punkt)
##  * ohne Instandhaltung verwahrlost es und die Rate sinkt
## ------------------------------------------------------------
## Reine Mathematik + Daten, keine Nodes — headless testbar.
## ============================================================

## Phase 74: BUDE/GARAGE/HAUS am ENDE ergänzt (Werte alter Spielstände
## bleiben gültig) — jede gekaufte Immobilie ist ein Versteck.
enum Kind { KNEIPE, SPAETI, WERKSTATT, HANGAR, WOHNUNG, CLUB, BUDE, GARAGE, HAUS }

## Eine Spielwoche in Spielstunden (DayNight: 48 min real = 24 h Spiel).
const WEEK_HOURS := 168.0
## Ab so vielen Spiel-Tagen ohne Instandhaltung beginnt der Verfall.
const SERVICE_GRACE_DAYS := 3.0
## Nach so vielen Tagen ist der Tiefpunkt erreicht.
const SERVICE_FULL_DAYS := 14.0
const MIN_UPKEEP := 0.35
const SERVICE_COST := 400
const RESALE_FACTOR := 0.6

## id, Name, Art, Position, Kaufpreis, Wochenrate, Bezirk.
## Lagen bewusst über die Karte verteilt, keine Wasserflächen.
static var CATALOG: Array[Dictionary] = [
	{
		"id": "prop_kneipe_kreuzberg", "name": "Zum nassen Stern — Eckkneipe",
		"kind": Kind.KNEIPE, "pos": Vector3(-60, 0, 300),
		"price": 42000, "weekly": 1400, "district": "Kreuzberg",
	},
	{
		"id": "prop_spaeti_wedding", "name": "Späti-Palast — 24/7 Umsatz",
		"kind": Kind.SPAETI, "pos": Vector3(-240, 0, -420),
		"price": 28000, "weekly": 950, "district": "Wedding",
	},
	{
		"id": "prop_werkstatt_neukoelln", "name": "Schrauberhalle — Karosserie & Seele",
		"kind": Kind.WERKSTATT, "pos": Vector3(180, 0, 480),
		"price": 65000, "weekly": 2300, "district": "Neukölln",
	},
	{
		"id": "prop_hangar_tempelhof", "name": "Hangar 3 — Tempelhofer Feld",
		"kind": Kind.HANGAR, "pos": Vector3(-420, 0, 620),
		"price": 150000, "weekly": 5200, "district": "Tempelhof",
	},
	{
		"id": "prop_wohnung_prenzlberg", "name": "Altbau-Bude — Prenzlauer Berg",
		"kind": Kind.WOHNUNG, "pos": Vector3(120, 0, -260),
		"price": 52000, "weekly": 1100, "district": "Prenzlauer Berg",
	},
	{
		"id": "prop_club_friedrichshain", "name": "Kellerclub — RAW-Gelände",
		"kind": Kind.CLUB, "pos": Vector3(420, 0, 120),
		"price": 180000, "weekly": 6400, "district": "Friedrichshain",
	},
	# Phase 22: Immobilien-Ausbau — weitere Werkstatt-Standorte neben
	# den bestehenden Tuning-Buden (POI werkstatt_spandau/marzahn).
	# Besitz schaltet automatisch den P19-Werkstatt-Rabatt frei.
	{
		"id": "prop_werkstatt_spandau", "name": "Havel-Schrauber — Spandau",
		"kind": Kind.WERKSTATT, "pos": Vector3(-1204, 0, -300),
		"price": 58000, "weekly": 2000, "district": "Spandau",
	},
	{
		"id": "prop_werkstatt_marzahn", "name": "Platten-Schmiede — Marzahn",
		"kind": Kind.WERKSTATT, "pos": Vector3(1036, 0, -180),
		"price": 54000, "weekly": 1900, "district": "Marzahn",
	},
	# Phase 74: vier Verstecke ohne Geschäftsmodell (Wochenrate 0 = Eigenbedarf).
	# Lagen geprüft: kein Wasser, ≥ 25 m zu anderen POIs, ≥ 40 m zu Landmarken,
	# nicht im Fahrbahn-Korridor (tests/phase74_test prüft das nach).
	{
		"id": "prop_bude_neukoelln", "name": "Hinterhof-Bude — Neukölln",
		"kind": Kind.BUDE, "pos": Vector3(340, 0, 690),
		"price": 7500, "weekly": 0, "district": "Neukölln",
	},
	{
		"id": "prop_garage_kreuzberg", "name": "Garage am Landwehrkanal",
		"kind": Kind.GARAGE, "pos": Vector3(-200, 0, 380),
		"price": 12000, "weekly": 0, "district": "Kreuzberg",
	},
	{
		"id": "prop_wohnung_charlotte", "name": "Altbau-Apartment — Charlottenburg",
		"kind": Kind.WOHNUNG, "pos": Vector3(-900, 0, 300),
		"price": 85000, "weekly": 1600, "district": "Charlottenburg",
	},
	{
		"id": "prop_villa_grunewald", "name": "Stadtvilla — Grunewald",
		"kind": Kind.HAUS, "pos": Vector3(-1076, 0, 320),
		"price": 320000, "weekly": 0, "district": "Grunewald",
	},
]


static func by_id(id: String) -> Dictionary:
	for p in CATALOG:
		if str(p["id"]) == id:
			return p
	return {}


static func kind_name(k: int) -> String:
	match k:
		Kind.KNEIPE: return "Kneipe"
		Kind.SPAETI: return "Späti"
		Kind.WERKSTATT: return "Werkstatt"
		Kind.HANGAR: return "Hangar"
		Kind.WOHNUNG: return "Wohnung"
		Kind.CLUB: return "Club"
		Kind.BUDE: return "Bude"
		Kind.GARAGE: return "Garage"
		Kind.HAUS: return "Stadtvilla"
	return "Objekt"


## Instandhaltungs-Faktor 0,35..1,0 über die Tage seit dem letzten Service.
static func upkeep_factor(days_since_service: float) -> float:
	if days_since_service <= SERVICE_GRACE_DAYS:
		return 1.0
	var span := SERVICE_FULL_DAYS - SERVICE_GRACE_DAYS
	var f := clampf((days_since_service - SERVICE_GRACE_DAYS) / span, 0.0, 1.0)
	return lerpf(1.0, MIN_UPKEEP, f)


## Tatsächliche Wochenrate nach Verfall.
static func weekly_payout(id: String, days_since_service: float) -> int:
	var p := by_id(id)
	if p.is_empty():
		return 0
	return int(round(float(p["weekly"]) * upkeep_factor(days_since_service)))


## Break-even in Wochen bei gepflegtem Objekt.
static func break_even_weeks(id: String) -> float:
	var p := by_id(id)
	if p.is_empty():
		return 0.0
	var w := float(p["weekly"])
	if w <= 0.0:
		return 0.0
	return float(p["price"]) / w


static func resale_value(id: String) -> int:
	var p := by_id(id)
	if p.is_empty():
		return 0
	return int(round(float(p["price"]) * RESALE_FACTOR))


## Wie viele Wochen seit dem Kauf vergangen sind (Spielstunden → Wochen).
## Negativer Eingang (Uhr zurueckgestellt, aelterer Spielstand) wird auf 0
## geclampt — "noch nicht gekauft" statt negativer Wochen.
static func weeks_elapsed(hours_since: float) -> int:
	return int(floor(maxf(0.0, hours_since) / WEEK_HOURS))


static func total_weekly(ids: Array) -> int:
	var sum := 0
	for id in ids:
		var p := by_id(str(id))
		if not p.is_empty():
			sum += int(p["weekly"])
	return sum


# ------------------------------------------------------------
# Phase 74: Versteck-Stufen — jede gekaufte Immobilie ist ein Versteck
# ------------------------------------------------------------

## Tier: 1 = Bude/Garage, 2 = Wohnung, 3 = Haus, 0 = Business
## (Kneipe/Späti/Club/Werkstatt/Hangar).
static func tier_of_kind(k: int) -> int:
	match k:
		Kind.BUDE, Kind.GARAGE:
			return 1
		Kind.WOHNUNG:
			return 2
		Kind.HAUS:
			return 3
	return 0


## Versteck ohne Geschäftsmodell (Bude/Garage/Wohnung/Haus)?
static func is_hideout(id: String) -> bool:
	var p := by_id(id)
	if p.is_empty():
		return false
	var k := int(p["kind"])
	return k == Kind.BUDE or k == Kind.GARAGE or k == Kind.WOHNUNG or k == Kind.HAUS


static func tier(id: String) -> int:
	var p := by_id(id)
	return tier_of_kind(int(p["kind"])) if not p.is_empty() else 0


## Stash-Raster (Spalten, Zeilen): 20 / 40 / 80 Zellen, Business 30.
static func stash_dims(id: String) -> Vector2i:
	match tier(id):
		1:
			return Vector2i(5, 4)
		2:
			return Vector2i(8, 5)
		3:
			return Vector2i(10, 8)
	return Vector2i(6, 5)


static func stash_cells(id: String) -> int:
	var d := stash_dims(id)
	return d.x * d.y


## Abtauch-Faktor im eigenen Versteck: ×2 (Bude/Garage/Business), ×3 (Wohnung), ×4 (Haus).
static func hide_factor(id: String) -> float:
	match tier(id):
		2:
			return 3.0
		3:
			return 4.0
	return 2.0


## Bett-Schlafdauer (Spielstunden): Schlafsack 3 h, Wohnung/Business 6 h, Haus 8 h.
static func bed_hours(id: String) -> float:
	match tier(id):
		1:
			return 3.0
		3:
			return 8.0
	return 6.0


## Kleiderschrank vorhanden? Tier 1 nur mit dem Upgrade „spind".
static func has_wardrobe(id: String, upgrades: Array = []) -> bool:
	if tier(id) != 1:
		return true
	return SafehouseLib.has_upgrade(upgrades, "spind")


## Stellplätze ohne Upgrade (die Garage bringt einen mit).
static func garage_included(id: String) -> int:
	var p := by_id(id)
	if p.is_empty():
		return 0
	return 1 if int(p["kind"]) == Kind.GARAGE else 0


## Stellplätze durch das Upgrade „garage" (Haus: 2, Bude/Garage: 0).
static func garage_upgrade_slots(id: String) -> int:
	match tier(id):
		1:
			return 0
		2:
			return 1
		3:
			return 2
	return 1


## Stellplätze gesamt (für PropertySystem._refresh_garage_car).
static func garage_slots(id: String, upgrades: Array = []) -> int:
	var n := garage_included(id)
	if SafehouseLib.has_upgrade(upgrades, "garage"):
		n += garage_upgrade_slots(id)
	return n
