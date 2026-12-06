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

enum Kind { KNEIPE, SPAETI, WERKSTATT, HANGAR, WOHNUNG, CLUB }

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
static func weeks_elapsed(hours_since: float) -> int:
	return int(floor(hours_since / WEEK_HOURS))


static func total_weekly(ids: Array) -> int:
	var sum := 0
	for id in ids:
		var p := by_id(str(id))
		if not p.is_empty():
			sum += int(p["weekly"])
	return sum
