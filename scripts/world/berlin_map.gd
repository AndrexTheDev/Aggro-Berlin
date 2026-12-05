class_name BerlinMap
extends RefCounted
## ============================================================
## BerlinMap — FEST authorte Karte Berlin & Umland (Phase 7)
## ------------------------------------------------------------
## "Berlin bleibt Berlin": Die Stadt ist KEIN Zufalls-Noise mehr,
## sondern eine feste, in Code authorte Datenkarte. Jeder Chunk holt
## seine Zone aus dieser Karte -> identisch über jede Session hinweg.
## ------------------------------------------------------------
## PERFORMANCE:
##  * Reine Daten + billige Queries (O(#Bezirke ~18) pro Chunk, 4 Hz).
##  * Keine Nodes, kein VRAM. Landmarken-Positionen sind fix; der
##    Streamer instanziiert die Code-Modelle nur in der Nähe.
##  * MAP_VERSION invalidiert alte Binär-Caches automatisch.
##  * Komprimierter Maßstab (Stadt ~2,8 km), nicht 1:1 — stilisiert.
## ============================================================

const MAP_VERSION := 10  # Phase 12: Ortsteile + benannte Hauptstraßen (Cache-Invalidierung).
const CITY_RADIUS := 1500.0     # ab hier Umland (Wald/Seen/Brandenburg)
const RIVER_HALF_WIDTH := 26.0

enum LM { FERNSEHTURM, BRANDENBURGER_TOR, REICHSTAG, DOM, SIEGESSAEULE, FUNKTURM, RATHAUS, OBERBAUMBRUECKE, CHECKPOINT,
	OLYMPIASTADION, EASTSIDE_GALLERY, POTSDAMER_PLATZ, TEMPELHOFER_FELD, SCHLOSS_CHARLOTTENBURG, BIERPINSEL }

## Feste Bezirke: [center_x, center_z, half_w, half_d, Zone, Name].
## Nord = -Z, Süd = +Z, Ost = +X, West = -X (Spree fließt Ost->West).
static var DISTRICTS := [
	[0.0, 380.0, 320.0, 260.0, WorldChunk.Zone.ALTBAU, "Kreuzberg"],
	[-60.0, 40.0, 300.0, 240.0, WorldChunk.Zone.ALTBAU, "Mitte"],
	[260.0, -300.0, 300.0, 260.0, WorldChunk.Zone.ALTBAU, "Prenzlauer Berg"],
	[520.0, 160.0, 280.0, 240.0, WorldChunk.Zone.ALTBAU, "Friedrichshain"],
	[260.0, 760.0, 320.0, 280.0, WorldChunk.Zone.ALTBAU, "Neukölln"],
	[-760.0, 120.0, 320.0, 280.0, WorldChunk.Zone.ALTBAU, "Charlottenburg"],
	[-420.0, -160.0, 240.0, 200.0, WorldChunk.Zone.ALTBAU, "Moabit"],
	[-180.0, -560.0, 300.0, 260.0, WorldChunk.Zone.ALTBAU, "Wedding"],
	[-460.0, 560.0, 300.0, 280.0, WorldChunk.Zone.ALTBAU, "Schöneberg"],
	[760.0, 460.0, 300.0, 280.0, WorldChunk.Zone.PARK, "Treptow"],
	[1040.0, -220.0, 320.0, 300.0, WorldChunk.Zone.PLATTENBAU, "Marzahn"],
	[1380.0, -120.0, 300.0, 300.0, WorldChunk.Zone.PLATTENBAU, "Hellersdorf"],
	[460.0, 1120.0, 300.0, 280.0, WorldChunk.Zone.PLATTENBAU, "Gropiusstadt"],
	[980.0, 700.0, 300.0, 260.0, WorldChunk.Zone.INDUSTRIAL, "Oberschöneweide"],
	[-360.0, 160.0, 260.0, 180.0, WorldChunk.Zone.PARK, "Tiergarten"],
	[-1180.0, 420.0, 360.0, 360.0, WorldChunk.Zone.FOREST, "Grunewald"],
	[-1380.0, 820.0, 320.0, 300.0, WorldChunk.Zone.LAKE, "Wannsee"],
	[1420.0, 760.0, 340.0, 320.0, WorldChunk.Zone.LAKE, "Müggelsee"],
	[1180.0, 1080.0, 360.0, 320.0, WorldChunk.Zone.FOREST, "Köpenicker Forst"],
	[-1240.0, -260.0, 320.0, 300.0, WorldChunk.Zone.ALTBAU, "Spandau"],
]

## Spree-Mäander (fixe Stützpunkte, Welt-XZ), Ost -> West.
static var SPREE := PackedVector2Array([
	Vector2(1500, 700), Vector2(1000, 520), Vector2(640, 300),
	Vector2(360, 200), Vector2(120, 150), Vector2(-120, 110),
	Vector2(-420, 70), Vector2(-760, 40), Vector2(-1100, 90), Vector2(-1500, 160),
])
## Landwehrkanal (gerader Süd-Abzweig).
static var KANAL := PackedVector2Array([
	Vector2(-500, 420), Vector2(-100, 440), Vector2(300, 470), Vector2(700, 520),
])

## Feste Landmarken: [pos_x, pos_z, LM-Typ, rot_y, Name].
static var LANDMARKS := [
	[40.0, -20.0, LM.FERNSEHTURM, 0.0, "Fernsehturm (Alexanderplatz)"],
	[-300.0, 150.0, LM.BRANDENBURGER_TOR, 0.0, "Brandenburger Tor"],
	[-360.0, 60.0, LM.REICHSTAG, 0.0, "Reichstag"],
	[-120.0, 60.0, LM.DOM, 0.0, "Berliner Dom"],
	[-430.0, 160.0, LM.SIEGESSAEULE, 0.0, "Siegessäule"],
	[-860.0, 220.0, LM.FUNKTURM, 0.0, "Funkturm"],
	[90.0, 60.0, LM.RATHAUS, 0.0, "Rotes Rathaus"],
	[430.0, 210.0, LM.OBERBAUMBRUECKE, 0.0, "Oberbaumbrücke"],
	[-40.0, 360.0, LM.CHECKPOINT, 0.0, "Checkpoint Charlie"],
	# Phase 12: sechs weitere Berliner Ikonen (alle als Code-Modelle).
	[-1000.0, -100.0, LM.OLYMPIASTADION, 0.0, "Olympiastadion"],
	[620.0, 320.0, LM.EASTSIDE_GALLERY, 0.0, "East Side Gallery"],
	[-240.0, 260.0, LM.POTSDAMER_PLATZ, 0.0, "Potsdamer Platz"],
	[-120.0, 760.0, LM.TEMPELHOFER_FELD, 0.0, "Tempelhofer Feld"],
	[-900.0, -160.0, LM.SCHLOSS_CHARLOTTENBURG, 0.0, "Schloss Charlottenburg"],
	[-700.0, 700.0, LM.BIERPINSEL, 0.0, "Bierpinsel (Steglitz)"],
]


## Phase 12: Kernbezirke + Ortsteile. Reihenfolge bleibt erhalten,
## damit bestehende Bezirksnamen Vorrang behalten (erster Treffer).
static var _all_districts: Array = []


static func all_districts() -> Array:
	if _all_districts.is_empty():
		_all_districts = DISTRICTS + BerlinDetail.ORTSTEILE
	return _all_districts


## Zone eines Chunks aus der FESTEN Karte (deterministisch, kein Noise).
static func zone_at(coord: Vector2i) -> WorldChunk.Zone:
	if coord == Vector2i.ZERO:
		return WorldChunk.Zone.PARK   # Safehouse-Platz bleibt frei.
	var p := Vector2(coord.x * WorldChunk.CHUNK_SIZE, coord.y * WorldChunk.CHUNK_SIZE)
	# Wasser zuerst (Spree/Kanal), dann Straßenraster, dann Bezirk, dann Umland.
	if _near_polyline(p, SPREE, RIVER_HALF_WIDTH) or _near_polyline(p, KANAL, 16.0):
		return WorldChunk.Zone.WATER
	if coord.x % 4 == 0 or coord.y % 4 == 0:
		return WorldChunk.Zone.ROAD
	# Phase 12: benannte Hauptstraßen sind echte Fahrbahnen.
	if BerlinDetail.on_arterial(p):
		return WorldChunk.Zone.ROAD
	for d in all_districts():
		if absf(p.x - d[0]) <= d[2] and absf(p.y - d[1]) <= d[3]:
			return d[4] as WorldChunk.Zone
	# Umland: ab Stadtgrenze Wald, sonst Park/Fields (fest, nicht zufällig).
	if p.length() > CITY_RADIUS:
		return WorldChunk.Zone.FOREST
	return WorldChunk.Zone.PARK


## Bezirksname an einer Weltposition (für HUD). "Umland" außerhalb.
static func district_name(pos: Vector3) -> String:
	var p := Vector2(pos.x, pos.z)
	for d in all_districts():
		if absf(p.x - d[0]) <= d[2] and absf(p.y - d[1]) <= d[3]:
			return d[5]
	if p.length() > CITY_RADIUS:
		return "Brandenburger Umland"
	return "Stadtrand"


## Landmarken, deren Position in diesem Chunk liegt (für Streamer-Spawn).
static func landmarks_in_chunk(coord: Vector2i) -> Array:
	var origin := Vector2(coord.x * WorldChunk.CHUNK_SIZE, coord.y * WorldChunk.CHUNK_SIZE)
	var half := WorldChunk.CHUNK_SIZE * 0.5
	var out: Array = []
	for lm in LANDMARKS:
		if absf(lm[0] - origin.x) <= half and absf(lm[1] - origin.y) <= half:
			out.append(lm)
	return out


## Nächste Landmarke + Distanz (für HUD-Kompass), oder leer.
static func nearest_landmark(pos: Vector3) -> Dictionary:
	var best: Dictionary = {}
	var best_d := 1e9
	for lm in LANDMARKS:
		var d := Vector2(pos.x - lm[0], pos.z - lm[1]).length()
		if d < best_d:
			best_d = d
			best = {"name": lm[4], "dist": d, "pos": Vector3(lm[0], 0, lm[1])}
	return best


## Abstand Punkt -> Polyline (kleinstes Segment-Abstandsmaß).
## Phase 13: öffentliche Gewässer-Abfragen für WaterLib (eine Wahrheit
## für Zone, Grafik und Physik — keine zweite Polylinien-Definition).
static func near_spree(p: Vector2) -> bool:
	return _near_polyline(p, SPREE, RIVER_HALF_WIDTH)


static func near_kanal(p: Vector2) -> bool:
	return _near_polyline(p, KANAL, 16.0)


static func _near_polyline(p: Vector2, line: PackedVector2Array, threshold: float) -> bool:
	for i in range(line.size() - 1):
		if _dist_to_segment(p, line[i], line[i + 1]) <= threshold:
			return true
	return false


static func _dist_to_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var len2 := ab.length_squared()
	if len2 < 0.0001:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / len2, 0.0, 1.0)
	return p.distance_to(a + ab * t)
