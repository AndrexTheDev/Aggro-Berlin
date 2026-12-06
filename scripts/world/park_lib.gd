class_name ParkLib
extends RefCounted
## ============================================================
## ParkLib — EINE Park-Wahrheit (Phase 20)
## ------------------------------------------------------------
## Die 12 größten Berliner Parks + Görlitzer Park (kbO-Hotspot) +
## Phase 21: Mauerpark (Flohmarkt/Karaoke) & Viktoriapark (Wasserfall).
## Realflächen (Wikipedia/berlinstadtservice) → Spielgröße via ScaleLib
## (1:4 horizontal). Kriminalität = ECHTE PKS-Zahlen 2024 (Berliner
## Kurier 18.02.2025, Senatsantwort) + kbO-Verordnung 2026 (berlin.de).
## Kriminal-Index = Taten/ha normiert auf Görli (66,9/ha = 100).
## Reine Statik für headless Tests. Eine Wahrheit für Anzeige/System.
## ============================================================

## Normierungs-Anker: Görlitzer Park 936 Taten / 14 ha = 66,9/ha = Index 100.
const CRIME_ANCHOR_PER_HA := 66.86
const INDEX_HIGH := 3         # ab hier Dealer/Events
const INDEX_KBO := 50         # kbO-Hotspot (Polizei nachts)

## Lebensprofil-Arten (für ParkSystem).
enum Life { JOGGER, DOG, FAMILY, CYCLIST, DEALER, POLICE }

## Katalog: id, name, real_ha, pos, taten_2024, kbo, night_closed, profil.
## Profil = Gewichte [jogger, dog, family, cyclist] für die Belebung.
static var PARKS: Array = [
	{"id": "tempelhofer", "name": "Tempelhofer Feld", "ha": 300.0,
		"pos": Vector3(-120, 0, 760), "crimes": 101, "kbo": false, "night_closed": false,
		"profile": [3, 2, 4, 4]},
	{"id": "tiergarten", "name": "Großer Tiergarten", "ha": 210.0,
		"pos": Vector3(-360, 0, 160), "crimes": 48, "kbo": false, "night_closed": false,
		"profile": [4, 3, 3, 3]},
	{"id": "wuhlheide", "name": "Volkspark Wuhlheide", "ha": 166.0,
		"pos": Vector3(1050, 0, 850), "crimes": 30, "kbo": false, "night_closed": false,
		"profile": [3, 3, 4, 2]},
	{"id": "gaerten_welt", "name": "Gärten der Welt", "ha": 100.0,
		"pos": Vector3(1100, 0, -300), "crimes": 20, "kbo": false, "night_closed": false,
		"profile": [2, 2, 5, 1]},
	{"id": "britzer", "name": "Britzer Garten", "ha": 90.0,
		"pos": Vector3(400, 0, 1000), "crimes": 15, "kbo": false, "night_closed": false,
		"profile": [2, 3, 5, 1]},
	{"id": "treptower", "name": "Treptower Park", "ha": 88.0,
		"pos": Vector3(760, 0, 460), "crimes": 132, "kbo": false, "night_closed": false,
		"profile": [4, 3, 3, 3]},
	{"id": "rehberge", "name": "Volkspark Rehberge", "ha": 78.0,
		"pos": Vector3(-250, 0, -600), "crimes": 40, "kbo": false, "night_closed": false,
		"profile": [3, 3, 4, 2]},
	{"id": "schloss_charlottenburg", "name": "Schlosspark Charlottenburg", "ha": 55.0,
		"pos": Vector3(-950, 0, -100), "crimes": 10, "kbo": false, "night_closed": false,
		"profile": [2, 3, 4, 1]},
	{"id": "friedrichshain", "name": "Volkspark Friedrichshain", "ha": 52.0,
		"pos": Vector3(560, 0, 100), "crimes": 113, "kbo": false, "night_closed": false,
		"profile": [4, 3, 3, 3]},
	{"id": "hasenheide", "name": "Volkspark Hasenheide", "ha": 50.0,
		"pos": Vector3(260, 0, 680), "crimes": 98, "kbo": false, "night_closed": false,
		"profile": [3, 4, 3, 2]},
	{"id": "botanischer", "name": "Botanischer Garten Dahlem", "ha": 43.0,
		"pos": Vector3(-1100, 0, 700), "crimes": 5, "kbo": false, "night_closed": false,
		"profile": [1, 2, 4, 1]},
	{"id": "schoenholzer", "name": "Volkspark Schönholzer Heide", "ha": 35.0,
		"pos": Vector3(-350, 0, -950), "crimes": 15, "kbo": false, "night_closed": false,
		"profile": [3, 3, 4, 2]},
	# + Görlitzer Park: klein, aber DER Kriminalitäts-Hotspot (kbO, nachts zu).
	{"id": "goerlitzer", "name": "Görlitzer Park", "ha": 14.0,
		"pos": Vector3(480, 0, 350), "crimes": 936, "kbo": true, "night_closed": true,
		"profile": [1, 1, 1, 1]},
	# Phase 21: Mauerpark (Flohmarkt So + Bearpit-Karaoke Sommer, Hinterlandmauer).
	# 207 Taten 2024 (Senatsantwort Drucksache 19/26945, DWH FI) — v. a.
	# Taschendiebstahl am Flohmarkt + Eigentumsdelikte. 15 ha (Erweiterung 2020).
	{"id": "mauerpark", "name": "Mauerpark", "ha": 15.0,
		"pos": Vector3(-100, 0, -350), "crimes": 207, "kbo": false, "night_closed": false,
		"profile": [3, 3, 4, 3], "flea_market": true, "karaoke": true, "wall": true},
	# Phase 21: Viktoriapark (Kreuzberg, 12,8 ha, Wasserfall 24 m + Nationaldenkmal).
	# 25 Taten 2024 (Drucksache 19/25259, DWH FI) — ruhiger Park, wenig Kriminalität.
	{"id": "viktoriapark", "name": "Viktoriapark", "ha": 12.8,
		"pos": Vector3(200, 0, 520), "crimes": 25, "kbo": false, "night_closed": false,
		"profile": [2, 3, 4, 2], "waterfall": true, "monument": true},
]

## Phase 21: Viktoriapark-Hügel (Kreuzberg) als Park-Detail-Kuppel.
## Real 66 m üNN → Spiel ~12 m (ScaleLib vertikal 1:2,6); der Wasserfall
## fällt ~9 m (real 24 m). Eigene Kuppel statt TerrainLib (der Chunk ist
## ROAD/ALTBAU und bleibt flach) — so bleibt P20-Terrain unverändert.
const VIK_MOUND_H := 10.0       # Gipfelhöhe Spiel-m
const VIK_MOUND_R := 42.0       # Radius m
const VIK_FALL_H := 9.0         # Wasserfall-Sturzhöhe Spiel-m (real 24 m / 2.6)


## Höhe der Viktoriapark-Kuppel an einer Weltposition (0 außerhalb).
static func vik_height(world: Vector3) -> float:
	var p := by_id("viktoriapark")
	if p.is_empty():
		return 0.0
	var c: Vector3 = p["pos"]
	var dx := world.x - c.x
	var dz := world.z - c.z
	var d := sqrt(dx * dx + dz * dz)
	if d >= VIK_MOUND_R:
		return 0.0
	return VIK_MOUND_H * 0.5 * (1.0 + cos(PI * d / VIK_MOUND_R))


static func count() -> int:
	return PARKS.size()


static func by_id(id: String) -> Dictionary:
	for p in PARKS:
		if str(p["id"]) == id:
			return p
	return {}


## Spiel-Seitenlänge des Parks (quadratisch, aus realer Fläche ÷ 4).
static func game_side(p: Dictionary) -> float:
	return ScaleLib.park_side_from_ha(float(p["ha"]))


## Halbe Seitenlänge (Ausdehnung vom Zentrum).
static func half_extent(p: Dictionary) -> float:
	return game_side(p) * 0.5


## Taten pro Hektar (reale Dichte).
static func crimes_per_ha(p: Dictionary) -> float:
	return float(p["crimes"]) / maxf(float(p["ha"]), 0.01)


## Kriminal-Index 0..100 (normiert auf Görli).
static func crime_index(p: Dictionary) -> int:
	return int(clampf(roundf(crimes_per_ha(p) / CRIME_ANCHOR_PER_HA * 100.0), 0.0, 100.0))


## Textuelle Kriminalitätsstufe fürs HUD.
static func crime_label(p: Dictionary) -> String:
	var idx := crime_index(p)
	if idx >= INDEX_KBO:
		return "sehr hoch (kbO)"
	if idx >= INDEX_HIGH:
		return "erhöht"
	if idx >= 1:
		return "niedrig"
	return "sehr niedrig"


## Liegt eine Weltposition in diesem Park (quadratisch)?
static func contains(p: Dictionary, world: Vector3) -> bool:
	var h := half_extent(p)
	var c: Vector3 = p["pos"]
	return absf(world.x - c.x) <= h and absf(world.z - c.z) <= h


## Park an einer Weltposition (erster Treffer) oder leer.
static func park_at(world: Vector3) -> Dictionary:
	for p in PARKS:
		if contains(p, world):
			return p
	return {}


## Anzahl Dealer für einen Park (index-skaliert, hartes Budget).
static func dealer_count(p: Dictionary, night: bool) -> int:
	var idx := crime_index(p)
	if idx < INDEX_HIGH:
		return 0
	var base := int(clampf(float(idx) / 25.0, 0.0, 4.0))
	if night and bool(p["kbo"]):
		base = maxi(base - 1, 0)   # nachts Polizei statt Dealer im kbO
	return base


## Anzahl Polizei für einen Park (index-skaliert, kbO nachts mehr).
static func police_count(p: Dictionary, night: bool) -> int:
	var idx := crime_index(p)
	if idx >= INDEX_KBO:
		return 3 if night else 2
	if idx >= INDEX_HIGH:
		return 1
	return 0


## Zivil-Dichte-Faktor (0..1) je Tageszeit + Kriminalität + Jahreszeit.
## season optional (Default Sommer = 1.0, rückwärtskompatibel zu P20).
static func civilian_factor(p: Dictionary, hour: float, season: int = SeasonLib.Season.SOMMER) -> float:
	var night := hour < 6.0 or hour > 20.5
	var base := SeasonLib.civilian_factor(season)
	if night:
		base = 0.25
	elif hour < 9.0:
		base = 0.7   # morgens Jogger
	elif hour > 18.0:
		base = 0.6
	# Hohe Kriminalität senkt die Zivil-Dichte (besonders nachts).
	var idx := crime_index(p)
	if idx >= INDEX_KBO:
		base *= 0.3 if night else 0.6
	elif idx >= INDEX_HIGH:
		base *= 0.8
	return base


## Wählt eine Lebensform aus dem Profil (gewichtet) + Tageszeit.
static func pick_life(p: Dictionary, hour: float, rng: RandomNumberGenerator) -> int:
	var prof: Array = p["profile"]
	var weights := [float(prof[0]), float(prof[1]), float(prof[2]), float(prof[3])]
	# Morgens mehr Jogger, mittags Familien, abends Gassi/Rad.
	if hour < 9.0:
		weights[0] *= 2.0
	elif hour > 18.0:
		weights[1] *= 1.5
		weights[3] *= 1.5
	var total := 0.0
	for w in weights:
		total += w
	var r := rng.randf() * total
	var acc := 0.0
	for i in weights.size():
		acc += weights[i]
		if r <= acc:
			return i   # Life.JOGGER/DOG/FAMILY/CYCLIST
	return Life.FAMILY
