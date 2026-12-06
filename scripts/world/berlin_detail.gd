class_name BerlinDetail
extends RefCounted
## ============================================================
## BerlinDetail — Detaildaten für ein dichteres Berlin (Phase 12)
## ------------------------------------------------------------
## Ziel: "ganz Berlin, so detailreich wie möglich" — ohne einen
## einzigen Asset-Import. Die Detail-TAXONOMIE stammt aus freien
## Quellen (siehe docs/PHASE12_RESEARCH.md):
##  * OSM2World (MIT): welche Straßenmöbel/Dachformen real vorkommen
##    (bench, bollard, waste_basket, street_lamp, bus_stop, fence…)
##  * OSM Simple 3D Buildings: roof:shape-Taxonomie
##  * Geoportal Berlin LoD2 (dl-de/zero-2.0): reale Dachformen/Höhen
##    als Faktenreferenz — KEINE Geometrie-/Texturübernahme.
##  * OSM/Geofabrik (ODbL): nur Namens-/Lagenreferenz.
## ------------------------------------------------------------
## PERFORMANCE: reine Daten (kein Node, kein VRAM). Queries sind
## O(#Ortsteile) bzw. O(#Straßen) und laufen nur beim Chunk-Bau.
## ============================================================

## Dachformen nach OSM-Schema (nur die in Berlin häufigen).
enum Roof { FLAT, GABLED, HIPPED, MANSARD, SHED }

## Straßenmöbel nach OSM2World-Taxonomie, auf Berlin umgemünzt.
enum Prop {
	LITFASS,        # Litfaßsäule (Berlin-Klassiker)
	BVG_STOP,       # BVG-Haltestellenschild
	AMP,            # Ampel (Berliner Fußgängerampel)
	BENCH,          # Parkbank
	BIN,            # Abfallbehälter (orangefarben, BSR)
	BOLLARD,        # Poller (Berliner Bügel)
	BIKE_RACK,      # Fahrradständer
	SITE_FENCE,     # Bauzaun (Berlin = Dauerbaustelle)
	TICKET_MACHINE, # Parkscheinautomat
	KIOSK,          # Zeitungskiosk
	DOG_BAG,        # Hundekotbeutel-Spender
	HYDRANT,        # Unterflurhydrant-Schild
}

## Ortsteile: [x, z, halbe Breite, halbe Tiefe, Zone, Name].
## Werden NACH den 20 Kernbezirken angehängt -> bestehende Bezirks-
## namen behalten Vorrang (erste Übereinstimmung gewinnt).
static var ORTSTEILE := [
	# Reinickendorf / Norden
	[-420.0, -880.0, 220.0, 200.0, WorldChunk.Zone.ALTBAU, "Reinickendorf"],
	[-700.0, -800.0, 200.0, 190.0, WorldChunk.Zone.ALTBAU, "Tegel"],
	[-500.0, -1140.0, 190.0, 170.0, WorldChunk.Zone.FOREST, "Frohnau"],
	[-640.0, -1020.0, 170.0, 150.0, WorldChunk.Zone.ALTBAU, "Hermsdorf"],
	[-880.0, -620.0, 180.0, 170.0, WorldChunk.Zone.INDUSTRIAL, "Wittenau"],
	# Pankow
	[300.0, -620.0, 200.0, 180.0, WorldChunk.Zone.ALTBAU, "Pankow"],
	[340.0, -780.0, 170.0, 150.0, WorldChunk.Zone.ALTBAU, "Niederschönhausen"],
	[500.0, -900.0, 180.0, 160.0, WorldChunk.Zone.PLATTENBAU, "Karow"],
	[520.0, -1120.0, 190.0, 170.0, WorldChunk.Zone.PARK, "Buch"],
	[640.0, -520.0, 200.0, 180.0, WorldChunk.Zone.PLATTENBAU, "Weißensee"],
	[480.0, -700.0, 150.0, 130.0, WorldChunk.Zone.PARK, "Blankenburg"],
	[-100.0, -420.0, 160.0, 140.0, WorldChunk.Zone.ALTBAU, "Gesundbrunnen"],
	# Lichtenberg / Osten
	[820.0, -40.0, 200.0, 180.0, WorldChunk.Zone.PLATTENBAU, "Lichtenberg"],
	[900.0, -420.0, 200.0, 180.0, WorldChunk.Zone.PLATTENBAU, "Hohenschönhausen"],
	[740.0, -260.0, 150.0, 140.0, WorldChunk.Zone.PLATTENBAU, "Fennpfuhl"],
	[960.0, 80.0, 170.0, 150.0, WorldChunk.Zone.ALTBAU, "Friedrichsfelde"],
	[900.0, 300.0, 180.0, 160.0, WorldChunk.Zone.ALTBAU, "Karlshorst"],
	[700.0, 260.0, 150.0, 130.0, WorldChunk.Zone.ALTBAU, "Rummelsburg"],
	[1200.0, 160.0, 170.0, 150.0, WorldChunk.Zone.ALTBAU, "Biesdorf"],
	[1320.0, 60.0, 160.0, 140.0, WorldChunk.Zone.ALTBAU, "Kaulsdorf"],
	[1440.0, 140.0, 170.0, 150.0, WorldChunk.Zone.ALTBAU, "Mahlsdorf"],
	# Treptow-Köpenick
	[880.0, 560.0, 170.0, 150.0, WorldChunk.Zone.INDUSTRIAL, "Niederschöneweide"],
	[700.0, 620.0, 150.0, 140.0, WorldChunk.Zone.ALTBAU, "Baumschulenweg"],
	[960.0, 800.0, 180.0, 160.0, WorldChunk.Zone.INDUSTRIAL, "Johannisthal"],
	[1020.0, 940.0, 180.0, 160.0, WorldChunk.Zone.ALTBAU, "Adlershof"],
	[1160.0, 640.0, 190.0, 170.0, WorldChunk.Zone.ALTBAU, "Köpenick"],
	[1320.0, 620.0, 170.0, 150.0, WorldChunk.Zone.ALTBAU, "Friedrichshagen"],
	[1140.0, 940.0, 170.0, 150.0, WorldChunk.Zone.FOREST, "Grünau"],
	[900.0, 1100.0, 170.0, 150.0, WorldChunk.Zone.ALTBAU, "Altglienicke"],
	[1020.0, 1220.0, 170.0, 150.0, WorldChunk.Zone.PARK, "Bohnsdorf"],
	# Neukölln / Süden
	[420.0, 940.0, 170.0, 150.0, WorldChunk.Zone.ALTBAU, "Britz"],
	[600.0, 1240.0, 190.0, 170.0, WorldChunk.Zone.ALTBAU, "Rudow"],
	[560.0, 1040.0, 150.0, 130.0, WorldChunk.Zone.ALTBAU, "Buckow"],
	# Tempelhof-Schöneberg
	[-100.0, 820.0, 180.0, 160.0, WorldChunk.Zone.ALTBAU, "Tempelhof"],
	[-160.0, 1010.0, 180.0, 160.0, WorldChunk.Zone.ALTBAU, "Mariendorf"],
	[-220.0, 1190.0, 180.0, 160.0, WorldChunk.Zone.ALTBAU, "Marienfelde"],
	[-100.0, 1340.0, 180.0, 160.0, WorldChunk.Zone.ALTBAU, "Lichtenrade"],
	# Steglitz-Zehlendorf
	[-620.0, 800.0, 190.0, 170.0, WorldChunk.Zone.ALTBAU, "Steglitz"],
	[-880.0, 920.0, 200.0, 180.0, WorldChunk.Zone.ALTBAU, "Zehlendorf"],
	[-1020.0, 700.0, 180.0, 160.0, WorldChunk.Zone.FOREST, "Dahlem"],
	[-1200.0, 780.0, 160.0, 140.0, WorldChunk.Zone.ALTBAU, "Nikolassee"],
	[-1320.0, 620.0, 170.0, 150.0, WorldChunk.Zone.PARK, "Gatow"],
	# Charlottenburg-Wilmersdorf
	[-680.0, 400.0, 190.0, 170.0, WorldChunk.Zone.ALTBAU, "Wilmersdorf"],
	[-840.0, 300.0, 160.0, 140.0, WorldChunk.Zone.ALTBAU, "Halensee"],
	[-880.0, 560.0, 170.0, 150.0, WorldChunk.Zone.ALTBAU, "Schmargendorf"],
	[-920.0, -60.0, 180.0, 160.0, WorldChunk.Zone.ALTBAU, "Westend"],
	[-900.0, -260.0, 170.0, 150.0, WorldChunk.Zone.ALTBAU, "Charlottenburg-Nord"],
	# Spandau
	[-1020.0, -420.0, 190.0, 170.0, WorldChunk.Zone.INDUSTRIAL, "Siemensstadt"],
	[-1140.0, -340.0, 170.0, 150.0, WorldChunk.Zone.ALTBAU, "Haselhorst"],
	[-1420.0, -180.0, 180.0, 160.0, WorldChunk.Zone.ALTBAU, "Staaken"],
	[-1300.0, -420.0, 170.0, 150.0, WorldChunk.Zone.PARK, "Wilhelmstadt"],
	# Mitte-Ergänzung
	[-420.0, 40.0, 130.0, 110.0, WorldChunk.Zone.PARK, "Hansaviertel"],
]

## Benannte Hauptstraßen (Faktenreferenz OSM/Geoportal, Lage stilisiert).
## width = halbe Fahrbahnbreite in Weltmetern.
static var STREETS := [
	{"name": "Unter den Linden", "width": 9.0, "pts": PackedVector2Array([Vector2(-300, 150), Vector2(-200, 110), Vector2(-120, 60)])},
	{"name": "Karl-Marx-Allee", "width": 11.0, "pts": PackedVector2Array([Vector2(60, -10), Vector2(240, 40), Vector2(420, 110), Vector2(560, 170)])},
	{"name": "Frankfurter Allee", "width": 10.0, "pts": PackedVector2Array([Vector2(560, 170), Vector2(700, 200), Vector2(860, 240)])},
	{"name": "Schönhauser Allee", "width": 8.0, "pts": PackedVector2Array([Vector2(180, -120), Vector2(240, -260), Vector2(300, -400)])},
	{"name": "Prenzlauer Allee", "width": 8.0, "pts": PackedVector2Array([Vector2(120, -100), Vector2(200, -240), Vector2(280, -380)])},
	{"name": "Greifswalder Straße", "width": 8.0, "pts": PackedVector2Array([Vector2(300, -200), Vector2(380, -340), Vector2(440, -460)])},
	{"name": "Landsberger Allee", "width": 10.0, "pts": PackedVector2Array([Vector2(400, -120), Vector2(620, -200), Vector2(860, -260)])},
	{"name": "Kurfürstendamm", "width": 11.0, "pts": PackedVector2Array([Vector2(-520, 170), Vector2(-660, 190), Vector2(-800, 220), Vector2(-920, 250)])},
	{"name": "Kaiserdamm", "width": 10.0, "pts": PackedVector2Array([Vector2(-760, 60), Vector2(-900, -20), Vector2(-1020, -60)])},
	{"name": "Heerstraße", "width": 10.0, "pts": PackedVector2Array([Vector2(-920, -40), Vector2(-1080, -20), Vector2(-1240, 10)])},
	{"name": "Müllerstraße", "width": 9.0, "pts": PackedVector2Array([Vector2(-180, -420), Vector2(-200, -560), Vector2(-220, -700)])},
	{"name": "Seestraße", "width": 8.0, "pts": PackedVector2Array([Vector2(-260, -520), Vector2(-380, -560), Vector2(-500, -590)])},
	{"name": "Friedrichstraße", "width": 8.0, "pts": PackedVector2Array([Vector2(-60, -120), Vector2(-50, 40), Vector2(-40, 200), Vector2(-30, 340)])},
	{"name": "Potsdamer Straße", "width": 9.0, "pts": PackedVector2Array([Vector2(-240, 260), Vector2(-300, 400), Vector2(-360, 520)])},
	{"name": "Tempelhofer Damm", "width": 10.0, "pts": PackedVector2Array([Vector2(-100, 620), Vector2(-120, 800), Vector2(-150, 980)])},
	{"name": "Hermannstraße", "width": 9.0, "pts": PackedVector2Array([Vector2(200, 640), Vector2(260, 800), Vector2(300, 960)])},
	{"name": "Sonnenallee", "width": 9.0, "pts": PackedVector2Array([Vector2(180, 560), Vector2(320, 640), Vector2(460, 720)])},
	{"name": "Warschauer Straße", "width": 8.0, "pts": PackedVector2Array([Vector2(520, 220), Vector2(540, 320), Vector2(560, 420)])},
	{"name": "Alt-Moabit", "width": 8.0, "pts": PackedVector2Array([Vector2(-460, -100), Vector2(-340, -120), Vector2(-220, -130)])},
	{"name": "Adlergestell", "width": 10.0, "pts": PackedVector2Array([Vector2(900, 600), Vector2(1020, 760), Vector2(1140, 920)])},
	{"name": "Berliner Straße (Spandau)", "width": 9.0, "pts": PackedVector2Array([Vector2(-1240, -200), Vector2(-1250, -320), Vector2(-1260, -440)])},
	{"name": "A 100 Stadtring", "width": 13.0, "pts": PackedVector2Array([
		Vector2(-500, -200), Vector2(-200, -380), Vector2(200, -360), Vector2(520, -120),
		Vector2(620, 200), Vector2(500, 520), Vector2(100, 660), Vector2(-300, 560),
		Vector2(-520, 260), Vector2(-500, -200)])},
]


## Nächste benannte Straße + Abstand (für Straßenschilder).
static func nearest_street(p: Vector2) -> Dictionary:
	var best: Dictionary = {}
	var best_d := 1e9
	for s in STREETS:
		var d := _dist_to_polyline(p, s["pts"])
		if d < best_d:
			best_d = d
			best = s
	if best.is_empty():
		return {}
	return {"name": str(best["name"]), "dist": best_d, "width": float(best["width"])}


## Liegt der Punkt auf einer benannten Hauptstraße? (Chunk-Zone ROAD)
static func on_arterial(p: Vector2) -> bool:
	for s in STREETS:
		if _dist_to_polyline(p, s["pts"]) <= float(s["width"]):
			return true
	return false


static func _dist_to_polyline(p: Vector2, pts: PackedVector2Array) -> float:
	var best := 1e9
	for i in range(pts.size() - 1):
		var a := pts[i]
		var b := pts[i + 1]
		var ab := b - a
		var len2 := ab.length_squared()
		var t := 0.0 if len2 <= 0.0 else clampf((p - a).dot(ab) / len2, 0.0, 1.0)
		var d := p.distance_to(a + ab * t)
		if d < best:
			best = d
	return best


## Dachform je Bautyp (Altbau = Sattel/Mansard, Platte = Flach, Industrie = Shed).
static func roof_for(module: int, rng: RandomNumberGenerator) -> int:
	match module:
		0:
			return Roof.MANSARD if rng.randf() < 0.3 else Roof.GABLED
		1:
			return Roof.FLAT
		2:
			return Roof.SHED
	return Roof.FLAT


## Wie viele Straßenmöbel-Stück in einem Straßen-Chunk stehen (Budget!).
static func prop_budget() -> int:
	return 5


## Deterministische Möbelauswahl für einen Chunk (OSM2World-Taxonomie).
static func props_for(seed_value: int) -> Array[int]:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var out: Array[int] = []
	var pool := [Prop.LITFASS, Prop.BVG_STOP, Prop.AMP, Prop.BENCH, Prop.BIN,
		Prop.BOLLARD, Prop.BIKE_RACK, Prop.SITE_FENCE, Prop.TICKET_MACHINE,
		Prop.KIOSK, Prop.DOG_BAG, Prop.HYDRANT]
	for i in prop_budget():
		out.append(int(pool[rng.randi_range(0, pool.size() - 1)]))
	return out


## Berlin-Typfarben der Möbel (BSR-Orange, BVG-Gelb, Ampel-Rot …).
static func prop_material(type: int) -> String:
	match type:
		Prop.LITFASS: return "poi_green"
		Prop.BVG_STOP: return "poi_yellow"
		Prop.AMP: return "poi_dark"
		Prop.BENCH: return "wood"
		Prop.BIN: return "poi_red"
		Prop.BOLLARD: return "metal"
		Prop.BIKE_RACK: return "metal"
		Prop.SITE_FENCE: return "poi_red"
		Prop.TICKET_MACHINE: return "poi_dark"
		Prop.KIOSK: return "poi_yellow"
		Prop.DOG_BAG: return "poi_green"
		Prop.HYDRANT: return "poi_red"
	return "metal"


static func prop_name(type: int) -> String:
	match type:
		Prop.LITFASS: return "Litfaßsäule"
		Prop.BVG_STOP: return "BVG-Haltestelle"
		Prop.AMP: return "Ampel"
		Prop.BENCH: return "Parkbank"
		Prop.BIN: return "BSR-Abfallbehälter"
		Prop.BOLLARD: return "Poller"
		Prop.BIKE_RACK: return "Fahrradständer"
		Prop.SITE_FENCE: return "Bauzaun"
		Prop.TICKET_MACHINE: return "Parkscheinautomat"
		Prop.KIOSK: return "Zeitungskiosk"
		Prop.DOG_BAG: return "Hundekotbeutel-Spender"
		Prop.HYDRANT: return "Hydrantenschild"
	return "Straßenmöbel"


## Zerstörbar? Bauzaun/Kiosk/Litfaßsäule ja — Ampelmast/Poller auch.
static func prop_destructible(type: int) -> bool:
	match type:
		Prop.BENCH, Prop.BOLLARD, Prop.HYDRANT: return false
	return true
