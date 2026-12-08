class_name FenceLib
extends RefCounted
## ============================================================
## FenceLib — Hehler-Netz: Abgabeorte, Kurs, Schnitt, Würfel (P72)
## ------------------------------------------------------------
## Reine Daten/Mathe (kein Node): 6 Abgabeorte, Marktpreis
## (Tageskurs ±18 %, Sättigung −4 % je Stück), Auszahlung, Ruf-Schnitt
## über FactionLib.FENCE_CUTS, Zuverlässigkeits-Würfel (geseedet),
## Aufpasser-Zeitfenster, Positions-Validierung gegen Chunk-Daten.
## Eine Wahrheit für FenceSystem, Karten und Test
## (docs/RPG_CRIME_ARCHITECTURE.md §3.2).
## ============================================================

## Ergebnis eines Besuchs: OK, schlechter Kurs, Kontakt nicht da, Polizei-Tipp.
enum Outcome { OK, BAD_RATE, ABSENT, TIP }

## Tageskurs schwankt um ±18 %.
const TREND_AMP := 0.18
## Sättigung: −4 % je verkauftem Stück der letzten 2 Spieltage, Boden 60 %.
const SATURATION_STEP := 0.04
const SATURATION_FLOOR := 0.6
const SATURATION_DAYS := 2
## "Schlechter Kurs": Auszahlung ×0,7.
const BAD_RATE_FACTOR := 0.7
## "Kontakt nicht da": Spot für 6 Spielstunden zu.
const CLOSED_HOURS := 6.0
## "Polizei-Tipp": +20 Heat.
const TIP_HEAT := 20.0
## Verkauf trotz Aufpasser: +25 Heat (mind. 1★) und Spot 2 Tage verbrannt.
const WATCH_HEAT := 25.0
const BURN_DAYS := 2
## Jeder Deal erhöht die Zuverlässigkeit um 2 Prozentpunkte (bis 95 %).
const RELIABILITY_STEP := 0.02
const RELIABILITY_MAX := 0.95
## Aufpasser vertreiben kostet Ruf bei der Fraktion des Spots.
const LOOKOUT_CHASE_REP := -10.0
## Aufteilung der Pannen: 70 % schlechter Kurs, 20 % Kontakt nicht da,
## 10 % Polizei-Tipp (letzte beide nur bei Untergrund-Spots).
const MISHAP_BAD_RATE := 0.70
const MISHAP_ABSENT := 0.90
const CUT_MIN := 0.05
const CUT_MAX := 0.95

## Abstände für die Standort-Prüfung (Meter).
const SITE_BUILDING := 1.5
const SITE_TREE := 2.5
const SITE_PROP := 2.0
const SITE_ROAD := 9.0        # Fahrbahn (4 m) + Gehweg (4 m) + 1 m
const SITE_POI := 2.5
const SITE_DOOR := 4.0
const SEARCH_RADIUS := 14.0
const SEARCH_STEP := 2.0

## Abgabeorte. Schnitt = Spot-Schnitt bei neutralem Ruf; die Rufstufe
## verschiebt ihn über FactionLib.FENCE_CUTS (neutral ±0, akzeptiert
## −5 Pp., verbündet −12 Pp., unerwünscht/Todfeind = gesperrt).
## watch = [von, bis] in Spielstunden (leer = nie).
static var SPOTS: Array[Dictionary] = [
	{"id": "hof_kreuzberg", "name": "Hinterhof am Kotti", "kind": "Hinterhof", "district": "Kreuzberg",
		"faction": "links", "min_rep": -19.0, "cats": ["schrott", "technik", "beute"], "cut": 0.30,
		"reliability": 0.85, "watch": [18.0, 24.0], "underground": false, "max_per_day": 0,
		"salvage": false, "pos": Vector3(30, 0, 342)},
	{"id": "schrott_obsch", "name": "Schrottplatz Oberschöneweide", "kind": "Schrottplatz",
		"district": "Oberschöneweide", "faction": "", "min_rep": -100.0, "cats": ["schrott", "technik"],
		"cut": 0.35, "reliability": 0.95, "watch": [], "underground": false, "max_per_day": 0,
		"salvage": true, "pos": Vector3(976, 0, 816)},
	{"id": "spaeti_wedding", "name": "Späti-Bar Wedding", "kind": "Späti/Bar", "district": "Wedding",
		"faction": "klan", "min_rep": -19.0, "cats": ["schrott", "technik", "schmuggel", "beute"],
		"cut": 0.45, "reliability": 0.90, "watch": [], "underground": false, "max_per_day": 5,
		"salvage": false, "pos": Vector3(-202, 0, -468)},
	{"id": "keller_fhain", "name": "Untergrund Friedrichshain", "kind": "Untergrund",
		"district": "Friedrichshain", "faction": "links", "min_rep": 20.0, "cats": ["beute", "schmuggel"],
		"cut": 0.22, "reliability": 0.70, "watch": [20.0, 2.0], "underground": true, "max_per_day": 0,
		"salvage": false, "pos": Vector3(560, 0, 192)},
	{"id": "klan_treff", "name": "Klan-Treff Neukölln", "kind": "Klan-Treff", "district": "Neukölln",
		"faction": "klan", "min_rep": 0.0, "cats": ["schrott", "technik", "schmuggel", "beute"],
		"cut": 0.18, "reliability": 0.90, "watch": [], "underground": false, "max_per_day": 0,
		"salvage": false, "pos": Vector3(318, 0, 866)},
	{"id": "neo_treff", "name": "Neo-Treff Marzahn", "kind": "Neo-Treff", "district": "Marzahn",
		"faction": "neo", "min_rep": 0.0, "cats": ["technik", "schmuggel"], "cut": 0.22,
		"reliability": 0.80, "watch": [16.0, 22.0], "underground": false, "max_per_day": 0,
		"salvage": false, "pos": Vector3(976, 0, -144)},
]

static var _chunk_cache: Dictionary = {}


# ------------------------------------------------------------
# Stammdaten
# ------------------------------------------------------------

static func by_id(id: String) -> Dictionary:
	for s in SPOTS:
		if str(s["id"]) == id:
			return s
	return {}


static func name_of(id: String) -> String:
	var s := by_id(id)
	return str(s["name"]) if not s.is_empty() else id


## Kauft der Spot diese Ware (über ihre Kategorie)?
## Phase 69: Untergrund- und Klan-Kontakte bedienen den Fence-Erwerbskanal.
static func sells_drugs(spot: Dictionary) -> bool:
	return bool(spot.get("underground", false)) or str(spot.get("faction", "")) == "klan"


static func buys(spot: Dictionary, good_id: String) -> bool:
	var cats: Array = spot.get("cats", [])
	return cats.has(GoodsLib.cat_of(good_id))


## Nächster Abgabeort zu einer Position: {"spot": Dictionary, "dist": float}.
static func nearest(pos: Vector3, resolved: Dictionary = {}) -> Dictionary:
	var best := {}
	var best_d := 1e9
	for s in SPOTS:
		var p: Vector3 = resolved.get(str(s["id"]), s["pos"])
		var d := Vector2(pos.x - p.x, pos.z - p.z).length()
		if d < best_d:
			best_d = d
			best = s
	return {"spot": best, "dist": best_d}


## Aufpasser-Zeitfenster aktiv? (von..bis, Mitternachts-Übergang möglich)
static func watched(spot: Dictionary, hour: float) -> bool:
	var w: Array = spot.get("watch", [])
	if w.size() < 2:
		return false
	var from := float(w[0])
	var to := float(w[1])
	if from <= to:
		return hour >= from and hour < to
	return hour >= from or hour < to


static func watch_text(spot: Dictionary) -> String:
	var w: Array = spot.get("watch", [])
	if w.size() < 2:
		return "nie"
	return "%d–%d Uhr" % [int(w[0]), int(w[1])]


# ------------------------------------------------------------
# Ruf: Zugang + Schnitt
# ------------------------------------------------------------

## Effektiver Schnitt. 1.0 = gesperrt (unerwünscht/Todfeind bei
## Fraktions-Spots). Neutrale Spots haben immer ihren Fest-Schnitt.
static func cut_for(spot: Dictionary, rep: float) -> float:
	var base := float(spot.get("cut", 0.3))
	if str(spot.get("faction", "")) == "":
		return base
	var t := FactionLib.tier(rep)
	if t < FactionLib.Tier.NEUTRAL:
		return 1.0
	var shift := FactionLib.FENCE_CUTS[t] - FactionLib.FENCE_CUTS[FactionLib.Tier.NEUTRAL]
	return clampf(base + shift, CUT_MIN, CUT_MAX)


## "" = Zugang frei, sonst der Grund (für das Menü).
static func access_problem(spot: Dictionary, rep: float) -> String:
	var fid := str(spot.get("faction", ""))
	if fid == "":
		return ""
	var need := float(spot.get("min_rep", -100.0))
	if rep < need:
		return "Gesperrt — braucht Ruf ≥ %d bei %s (du: %d)" % [int(need), FactionLib.name_of(fid), int(rep)]
	return ""


# ------------------------------------------------------------
# Markt (reine Mathe, deterministisch)
# ------------------------------------------------------------

## Tageskurs × Sättigung. sold_recent = Stück derselben Ware in den
## letzten 2 Spieltagen.
static func market_price(good_id: String, day: int, sold_recent: int) -> float:
	var base := GoodsLib.base_price(good_id)
	var trend := 1.0 + TREND_AMP * sin(float(day) * 0.9 + float(posmod(hash(good_id), 628)) / 100.0)
	var saturation := maxf(SATURATION_FLOOR, 1.0 - SATURATION_STEP * float(sold_recent))
	return base * trend * saturation


## Auszahlung in Euro (ganzzahlig).
static func payout(price: float, cut: float, reliability_factor: float) -> int:
	return int(round(price * (1.0 - cut) * reliability_factor))


## Auszahlung für n Stück am Stück (jedes Stück sättigt den Markt weiter).
static func quote(good_id: String, n: int, day: int, sold_recent: int, cut: float, factor: float) -> int:
	var total := 0
	for i in n:
		total += payout(market_price(good_id, day, sold_recent + i), cut, factor)
	return total


## Zuverlässigkeits-Würfel, geseedet über (spot_id, day, visit_index).
## reliability < 100 % → Panne: schlechter Kurs; bei Untergrund-Spots
## zusätzlich "Kontakt nicht da" und "Polizei-Tipp".
static func roll_visit(spot_id: String, day: int, visit_index: int, reliability: float,
		underground: bool) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s|%d|%d" % [spot_id, day, visit_index])
	if rng.randf() < reliability:
		return Outcome.OK
	if not underground:
		return Outcome.BAD_RATE
	var m := rng.randf()
	if m < MISHAP_BAD_RATE:
		return Outcome.BAD_RATE
	if m < MISHAP_ABSENT:
		return Outcome.ABSENT
	return Outcome.TIP


## Absolute Spieluhr (Tag × 24 + Stunde) — überlebt Save/Load, weil der
## Spieltag persistiert wird (phase21.day).
static func clock(day: int, hour: float) -> float:
	return float(day) * 24.0 + hour


static func is_closed(closed_until: float, day: int, hour: float) -> bool:
	return closed_until > clock(day, hour)


static func clock_text(until: float) -> String:
	var day := int(floor(until / 24.0))
	var hour := fmod(until, 24.0)
	return "Tag %d, %02d:%02d Uhr" % [day, int(hour), int(fmod(hour, 1.0) * 60.0)]


# ------------------------------------------------------------
# Standorte (gegen Chunk-Daten validiert)
# ------------------------------------------------------------

## Chunk, in dem der Punkt liegt. Chunks sind ZENTRIERT auf coord × CHUNK_SIZE
## (world_origin) — deshalb runden, nicht abrunden (sonst prüft site_ok die
## Gebäude des Nachbarn).
static func _chunk_at(p: Vector2) -> WorldChunk:
	var coord := Vector2i(roundi(p.x / WorldChunk.CHUNK_SIZE), roundi(p.y / WorldChunk.CHUNK_SIZE))
	var data: WorldChunk = _chunk_cache.get(coord) as WorldChunk
	if data == null:
		data = ChunkGenerator.load_or_generate(coord)
		_chunk_cache[coord] = data
	return data


static func clear_cache() -> void:
	_chunk_cache.clear()


## Ist der Platz frei? An Land, nicht im Gebäude, nicht auf Fahrbahn/
## Gehweg, nicht im POI-Gebäude, nicht vor einer Tür, nicht auf Baum/Prop.
static func site_ok(p: Vector2) -> bool:
	if WaterLib.is_water(p):
		return false
	for poi in BerlinPOI.CATALOG:
		var pp: Vector3 = poi["pos"]
		var s: Vector3 = poi["size"]
		if absf(p.x - pp.x) < s.x * 0.5 + SITE_POI and absf(p.y - pp.z) < s.z * 0.5 + SITE_POI:
			return false
		var door := BerlinPOI.door_pos(poi)
		if p.distance_to(Vector2(door.x, door.z)) < SITE_DOOR:
			return false
	var data := _chunk_at(p)
	var o := data.world_origin()
	if data.has_road and (absf(p.x - o.x) < SITE_ROAD or absf(p.y - o.z) < SITE_ROAD):
		return false
	for i in data.building_count():
		var b := i * 8
		var rot: float = data.buildings[b + 5]
		var cr := absf(cos(rot))
		var sr := absf(sin(rot))
		var ex := cr * data.buildings[b + 2] * 0.5 + sr * data.buildings[b + 4] * 0.5 + SITE_BUILDING
		var ez := sr * data.buildings[b + 2] * 0.5 + cr * data.buildings[b + 4] * 0.5 + SITE_BUILDING
		if absf(p.x - data.buildings[b]) < ex and absf(p.y - data.buildings[b + 1]) < ez:
			return false
	for t in data.trees:
		if Vector2(t.x, t.z).distance_to(p) < SITE_TREE:
			return false
	for i in data.prop_count():
		var q := i * 4
		if Vector2(data.props[q + 1], data.props[q + 3]).distance_to(p) < SITE_PROP:
			return false
	return true


## Feste Soll-Position → tatsächlicher Standort. Liegt der Soll-Platz
## frei, bleibt er unverändert; sonst sucht eine deterministische
## Ring-Suche den nächsten freien Platz im selben Kiez.
static func resolve_position(nominal: Vector3) -> Vector3:
	var p := Vector2(nominal.x, nominal.z)
	if site_ok(p):
		return Vector3(p.x, 0.0, p.y)
	var rings := int(SEARCH_RADIUS / SEARCH_STEP)
	for r in range(1, rings + 1):
		var n := 8 * r
		for i in n:
			var a := TAU * float(i) / float(n)
			var c := p + Vector2(cos(a), sin(a)) * float(r) * SEARCH_STEP
			if site_ok(c):
				return Vector3(c.x, 0.0, c.y)
	return Vector3(nominal.x, 0.0, nominal.z)
