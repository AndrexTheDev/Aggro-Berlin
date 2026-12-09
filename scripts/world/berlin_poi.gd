class_name BerlinPOI
extends RefCounted
## ============================================================
## BerlinPOI — FESTER Katalog begehbarer Berliner Orte (Phase 9)
## ------------------------------------------------------------
## "Das reale Berlin, extrem überspitzt": Spätis, Dönerläden,
## Supermärkte, Polizeistationen, Bahnhöfe, U-Bahn, BER, Charité.
## Jeder Ort hat eine feste Position (Berlin bleibt Berlin), eine
## prozedurale Außenhülle + einen begehbaren Innenraum + Leben.
## ------------------------------------------------------------
## PERFORMANCE:
##  * Reine Daten (kein Node, kein VRAM). Queries O(#POIs = 16).
##  * ChunkGenerator räumt POI-Flächen frei (blocks()) — keine
##    Überlappung mit prozeduralen Häusern/Bäumen/Props.
##  * Muster adaptiert von PedAI (MIT) + building-generator (MIT):
##    distanz-basiertes Streaming, 1 Material pro Mesh-Gruppe.
## ============================================================

enum Type { SPAETI, DOENER, SUPERMARKT, POLIZEI, BAHNHOF, UBAHNHOF, FLUGHAFEN, KRANKENHAUS, WERKSTATT, REEDEREI, IMMOBILIEN, FLUGPLATZ, WAFFENLADEN, LAGERHALLE, TANKSTELLE, SCHROTTHANDEL, APOTHEKE, KLAMOTTEN }

## Feste POIs: id, Name (überspitzt), Typ, Position, Größe (w,h,d), Bezirk.
## Tür zeigt nach -Z (wie die Gebäude-Hüllen des Streamers).
static var CATALOG: Array[Dictionary] = [
	{
		"id": "spaeti_kotti", "name": "Späti International — Bier & böse Blicke",
		"type": Type.SPAETI, "pos": Vector3(30, 0, 330), "size": Vector3(10, 4.5, 8),
		"district": "Kreuzberg",
	},
	{
		"id": "spaeti_wedding", "name": "Späti Zum goldenen Sterni",
		"type": Type.SPAETI, "pos": Vector3(-200, 0, -480), "size": Vector3(10, 4.5, 8),
		"district": "Wedding",
	},
	{
		"id": "spaeti_fhain", "name": "Späti 25h — wir schlafen nie",
		"type": Type.SPAETI, "pos": Vector3(560, 0, 180), "size": Vector3(10, 4.5, 8),
		"district": "Friedrichshain",
	},
	{
		"id": "doener_moritz", "name": "Mustafas Gemüsekebab — Schlange bis Spandau",
		"type": Type.DOENER, "pos": Vector3(140, 0, 420), "size": Vector3(12, 4.5, 9),
		"district": "Kreuzberg",
	},
	{
		"id": "doener_schoeneberg", "name": "Döner-Imbiss — mit allem und scharf",
		"type": Type.DOENER, "pos": Vector3(-460, 0, 620), "size": Vector3(12, 4.5, 9),
		"district": "Schöneberg",
	},
	{
		"id": "supermarkt_charlotte", "name": "Kaiser's Ruine — seit 2016 geschlossen, trotzdem offen",
		"type": Type.SUPERMARKT, "pos": Vector3(-640, 0, -40), "size": Vector3(22, 6, 16),
		"district": "Charlottenburg",
	},
	{
		"id": "supermarkt_prenzl", "name": "EDEKA Über-alles — Hafermilch-Paradies",
		"type": Type.SUPERMARKT, "pos": Vector3(300, 0, -340), "size": Vector3(22, 6, 16),
		"district": "Prenzlauer Berg",
	},
	{
		"id": "polizei_kotti", "name": "Abschnitt 53 — Kotti-Dauerbaustelle",
		"type": Type.POLIZEI, "pos": Vector3(90, 0, 480), "size": Vector3(18, 6, 14),
		"district": "Kreuzberg",
	},
	{
		"id": "polizei_mitte", "name": "Direktion Mitte — Formular A38 erforderlich",
		"type": Type.POLIZEI, "pos": Vector3(-180, 0, 200), "size": Vector3(18, 6, 14),
		"district": "Mitte",
	},
	{
		"id": "bahnhof_zoo", "name": "Bahnhof Zoo — Tauben zählen mit",
		"type": Type.BAHNHOF, "pos": Vector3(-700, 0, 140), "size": Vector3(40, 10, 24),
		"district": "Charlottenburg",
	},
	{
		"id": "bahnhof_hbf", "name": "Hauptbahnhof — Glasmonster, 40 Treppen",
		"type": Type.BAHNHOF, "pos": Vector3(-280, 0, -120), "size": Vector3(40, 10, 24),
		"district": "Moabit",
	},
	{
		"id": "bahnhof_ost", "name": "Ostbahnhof — Platte trifft Fernverkehr",
		"type": Type.BAHNHOF, "pos": Vector3(760, 0, 260), "size": Vector3(40, 10, 24),
		"district": "Friedrichshain",
	},
	{
		"id": "ubahn_kotti", "name": "U8 Kottbusser Tor — Ersatzverkehr seit 1987",
		"type": Type.UBAHNHOF, "pos": Vector3(60, 0, 390), "size": Vector3(24, 5, 12),
		"district": "Kreuzberg",
	},
	{
		"id": "ubahn_rosa", "name": "U2 Rosa-Luxemburg-Platz — Volksbühne voraus",
		"type": Type.UBAHNHOF, "pos": Vector3(120, 0, -80), "size": Vector3(24, 5, 12),
		"district": "Mitte",
	},
	{
		"id": "krankenhaus_charite", "name": "Charité — Wartezimmer des Grauens",
		"type": Type.KRANKENHAUS, "pos": Vector3(-320, 0, -220), "size": Vector3(24, 8, 16),
		"district": "Moabit",
	},
	{
		"id": "flughafen_ber", "name": "BER — Baustelle seit 2006, Eröffnung morgen",
		"type": Type.FLUGHAFEN, "pos": Vector3(1320, 0, 1240), "size": Vector3(60, 12, 30),
		"district": "Brandenburger Umland",
	},
	{
		"id": "werkstatt_kreuzberg", "name": "Kiez-Customs — Lack & Lügen",
		"type": Type.WERKSTATT, "pos": Vector3(-160, 0, 560), "size": Vector3(24, 7, 18),
		"district": "Kreuzberg",
	},
	{
		"id": "werkstatt_marzahn", "name": "Platten-Tuning Marzahn — Tieferlegung inklusive",
		"type": Type.WERKSTATT, "pos": Vector3(1000, 0, -180), "size": Vector3(26, 7, 20),
		"district": "Marzahn",
	},
	# Phase 12: dichter am realen Berlin — weitere echte Orte (überspitzt).
	{
		"id": "spaeti_alex", "name": "Späti Alex — Sternburg zum Turmpreis",
		"type": Type.SPAETI, "pos": Vector3(200, 0, -140), "size": Vector3(10, 4.5, 8),
		"district": "Mitte",
	},
	{
		"id": "doener_konnopke", "name": "Konnopke's Imbiss — unter der Hochbahn seit 1930",
		"type": Type.DOENER, "pos": Vector3(280, 0, -240), "size": Vector3(12, 4.5, 9),
		"district": "Prenzlauer Berg",
	},
	{
		"id": "supermarkt_kadewe", "name": "KaDeWe — Feinkostetage, 6. Stock, kein Entkommen",
		"type": Type.SUPERMARKT, "pos": Vector3(-660, 0, 280), "size": Vector3(22, 6, 16),
		"district": "Charlottenburg",
	},
	{
		"id": "polizei_lichtenberg", "name": "Abschnitt Lichtenberg — Platte, Akten, Kaffee kalt",
		"type": Type.POLIZEI, "pos": Vector3(840, 0, -60), "size": Vector3(18, 6, 14),
		"district": "Lichtenberg",
	},
	{
		"id": "bahnhof_alex", "name": "Bahnhof Alexanderplatz — Windkanal mit Fahrplan",
		"type": Type.BAHNHOF, "pos": Vector3(160, 0, -160), "size": Vector3(40, 10, 24),
		"district": "Mitte",
	},
	{
		"id": "ubahn_alex", "name": "U5 Alexanderplatz — tiefste Station, längste Rolltreppe",
		"type": Type.UBAHNHOF, "pos": Vector3(60, 0, -140), "size": Vector3(24, 5, 12),
		"district": "Mitte",
	},
	{
		"id": "krankenhaus_neukoelln", "name": "Klinikum Neukölln — Notaufnahme, Wartenummer 214",
		"type": Type.KRANKENHAUS, "pos": Vector3(300, 0, 860), "size": Vector3(24, 8, 16),
		"district": "Neukölln",
	},
	{
		"id": "werkstatt_spandau", "name": "Spandauer Schrauberbude — Rost ist auch Lack",
		"type": Type.WERKSTATT, "pos": Vector3(-1240, 0, -300), "size": Vector3(24, 7, 18),
		"district": "Spandau",
	},
	# Phase 13: echte Berliner Anleger (Stern+Kreis Hafen Treptow,
	# Dampferanlegestelle Friedrichshagen). Lage an der Spree bzw.
	# am Müggelsee, damit das Boot direkt zu Wasser kommt.
	{
		"id": "reederei_treptow", "name": "Hafen Treptow — Reederei, Boot mieten & Charter",
		"type": Type.REEDEREI, "pos": Vector3(520, 0, 330), "size": Vector3(20, 6, 14),
		"district": "Alt-Treptow",
	},
	{
		"id": "reederei_friedrichshagen", "name": "Dampferanlegestelle Friedrichshagen — Bölsche & Brücke 3",
		"type": Type.REEDEREI, "pos": Vector3(1180, 0, 640), "size": Vector3(18, 6, 14),
		"district": "Friedrichshagen",
	},
	# Phase 15: Flugplatz (Startbahn + Flugzeug) und kaufbare Immobilien.
	# Die Immobilien-Lagen kommen aus PropertyLib — eine Quelle, damit
	# Schild und Besitz nie auseinanderlaufen.
	{
		"id": "flugplatz_tempelhof", "name": "Flugplatz Tempelhofer Feld — Startbahn 09",
		"type": Type.FLUGPLATZ, "pos": Vector3(-420, 0, 700), "size": Vector3(24, 8, 18),
		"district": "Tempelhof",
	},
	{
		"id": "prop_kneipe_kreuzberg", "name": "Zum nassen Stern — Eckkneipe (zu verkaufen)",
		"type": Type.IMMOBILIEN, "pos": Vector3(-60, 0, 300), "size": Vector3(12, 6, 10),
		"district": "Kreuzberg",
	},
	{
		"id": "prop_spaeti_wedding", "name": "Späti-Palast (zu verkaufen)",
		"type": Type.IMMOBILIEN, "pos": Vector3(-240, 0, -420), "size": Vector3(10, 4.5, 8),
		"district": "Wedding",
	},
	{
		"id": "prop_werkstatt_neukoelln", "name": "Schrauberhalle (zu verkaufen)",
		"type": Type.IMMOBILIEN, "pos": Vector3(180, 0, 480), "size": Vector3(16, 6, 12),
		"district": "Neukölln",
	},
	{
		"id": "prop_hangar_tempelhof", "name": "Hangar 3 — Tempelhofer Feld (zu verkaufen)",
		"type": Type.IMMOBILIEN, "pos": Vector3(-420, 0, 620), "size": Vector3(26, 9, 20),
		"district": "Tempelhof",
	},
	{
		"id": "prop_wohnung_prenzlberg", "name": "Altbau-Bude Prenzlauer Berg (zu verkaufen)",
		"type": Type.IMMOBILIEN, "pos": Vector3(120, 0, -260), "size": Vector3(14, 12, 12),
		"district": "Prenzlauer Berg",
	},
	{
		"id": "prop_club_friedrichshain", "name": "Kellerclub RAW-Gelände (zu verkaufen)",
		"type": Type.IMMOBILIEN, "pos": Vector3(420, 0, 120), "size": Vector3(20, 7, 16),
		"district": "Friedrichshain",
	},
	# Phase 22: weitere kaufbare Werkstätten (Lagen aus PropertyLib).
	{
		"id": "prop_werkstatt_spandau", "name": "Havel-Schrauber Spandau (zu verkaufen)",
		"type": Type.IMMOBILIEN, "pos": Vector3(-1204, 0, -300), "size": Vector3(16, 6, 12),
		"district": "Spandau",
	},
	{
		"id": "prop_werkstatt_marzahn", "name": "Platten-Schmiede Marzahn (zu verkaufen)",
		"type": Type.IMMOBILIEN, "pos": Vector3(1036, 0, -180), "size": Vector3(16, 6, 12),
		"district": "Marzahn",
	},
	# Phase 74: Verstecke ohne Geschäftsmodell (Lagen aus PropertyLib, per
	# tests/phase74_test geprüft: Land, ≥ 25 m zu POIs, ≥ 40 m zu Landmarken,
	# nicht im Straßenkorridor).
	{
		"id": "prop_bude_neukoelln", "name": "Hinterhof-Bude Neukölln (zu verkaufen)",
		"type": Type.IMMOBILIEN, "pos": Vector3(340, 0, 690), "size": Vector3(8, 4, 7),
		"district": "Neukölln",
	},
	{
		"id": "prop_garage_kreuzberg", "name": "Garage am Landwehrkanal (zu verkaufen)",
		"type": Type.IMMOBILIEN, "pos": Vector3(-200, 0, 380), "size": Vector3(10, 5, 8),
		"district": "Kreuzberg",
	},
	{
		"id": "prop_wohnung_charlotte", "name": "Altbau-Apartment Charlottenburg (zu verkaufen)",
		"type": Type.IMMOBILIEN, "pos": Vector3(-900, 0, 300), "size": Vector3(14, 12, 12),
		"district": "Charlottenburg",
	},
	{
		"id": "prop_villa_grunewald", "name": "Stadtvilla Grunewald (zu verkaufen)",
		"type": Type.IMMOBILIEN, "pos": Vector3(-1076, 0, 320), "size": Vector3(18, 6, 14),
		"district": "Grunewald",
	},
	# Phase 31: Ammu-Nation (Waffenladen) — 2 Filialen, GTA-Waffenkette.
	{
		"id": "ammu_mitte", "name": "Ammu-Nation Mitte — Eisen & Argumente",
		"type": Type.WAFFENLADEN, "pos": Vector3(400, 0, 400), "size": Vector3(14, 5, 12),
		"district": "Mitte",
	},
	{
		"id": "ammu_neukoelln", "name": "Ammu-Nation Neukölln — Zielwasser seit 1990",
		"type": Type.WAFFENLADEN, "pos": Vector3(-400, 0, 380), "size": Vector3(14, 5, 12),
		"district": "Neukölln",
	},
	# Phase 73: Beute-Orte — Lagerhallen, Tankstellen, Schrotthandel, Apotheke.
	# Positionen geprüft (Land, nicht im Straßenraster, Abstand zu POIs/Landmarken/
	# Hehler-Spots); Industrie-Chunks haben eine Fahrbahn entlang X in der Mitte,
	# die Hallen liegen deshalb nördlich/südlich davon.
	{
		"id": "lager_obsch", "name": "Lagerhalle Oberschöneweide — 24 Paletten, 0 Fenster",
		"type": Type.LAGERHALLE, "pos": Vector3(976, 0, 874), "size": Vector3(28, 8, 16),
		"district": "Oberschöneweide",
	},
	{
		"id": "lager_wittenau", "name": "Lagerhalle Wittenau — Diebstahl lohnt sich",
		"type": Type.LAGERHALLE, "pos": Vector3(-944, 0, -618), "size": Vector3(28, 8, 16),
		"district": "Wittenau",
	},
	{
		"id": "schrott_lichtenberg", "name": "Schrotthandel Lichtenberg — Zahlt nur Bares",
		"type": Type.SCHROTTHANDEL, "pos": Vector3(700, 0, -110), "size": Vector3(24, 6, 18),
		"district": "Lichtenberg",
	},
	{
		"id": "tankstelle_neukoelln", "name": "Tankstelle Neukölln — Luft und Benzin",
		"type": Type.TANKSTELLE, "pos": Vector3(300, 0, 724), "size": Vector3(16, 5, 12),
		"district": "Neukölln",
	},
	{
		"id": "tankstelle_spandau", "name": "Tankstelle Spandau — Letzte Zapfsäule vor dem Wald",
		"type": Type.TANKSTELLE, "pos": Vector3(-1214, 0, -214), "size": Vector3(16, 5, 12),
		"district": "Spandau",
	},
	{
		"id": "apotheke_kotti", "name": "Apotheke am Kotti — Rezept? Welches Rezept?",
		"type": Type.APOTHEKE, "pos": Vector3(80, 0, 346), "size": Vector3(12, 4.5, 9),
		"district": "Kreuzberg",
	},
	# Phase 77: Klamottenläden (AP 9) — 3 Filialen in Altbau-Chunks.
	# Positionen geprüft (kein Wasser, abseits benannter Straßen, Abstand zu
	# POIs >= 40 m / Landmarken >= 60 m / Startbahn); GEN_VERSION 7 räumt die
	# Flächen im Chunk-Cache frei.
	{
		"id": "klamotten_neukoelln", "name": "Kiez-Klamotten Neukölln — Hoodies & Haltung",
		"type": Type.KLAMOTTEN, "pos": Vector3(384, 0, 716), "size": Vector3(10, 4.5, 8),
		"district": "Neukölln",
	},
	{
		"id": "klamotten_mitte", "name": "Textilhaus Mitte — Anzug von der Stange",
		"type": Type.KLAMOTTEN, "pos": Vector3(-112, 0, -52), "size": Vector3(10, 4.5, 8),
		"district": "Mitte",
	},
	{
		"id": "klamotten_kreuzberg", "name": "Secondhand Kreuzberg — Kapuze hoch, Blicke runter",
		"type": Type.KLAMOTTEN, "pos": Vector3(-112, 0, 384), "size": Vector3(10, 4.5, 8),
		"district": "Kreuzberg",
	},
]

## Schild-/Kartenfarbe pro Typ (Minimap + Schildband an der Fassade).
static func color_for(type: int) -> Color:
	match type:
		Type.SPAETI: return Color(0.15, 0.75, 0.35)
		Type.DOENER: return Color(0.9, 0.3, 0.15)
		Type.SUPERMARKT: return Color(0.95, 0.8, 0.15)
		Type.POLIZEI: return Color(0.2, 0.45, 0.95)
		Type.BAHNHOF: return Color(0.85, 0.2, 0.2)
		Type.UBAHNHOF: return Color(0.95, 0.78, 0.1)
		Type.FLUGHAFEN: return Color(0.6, 0.75, 0.95)
		Type.KRANKENHAUS: return Color(0.95, 0.35, 0.4)
		Type.WERKSTATT: return Color(0.15, 0.8, 0.85)
		Type.REEDEREI: return Color(0.25, 0.6, 0.85)
		Type.IMMOBILIEN: return Color(0.95, 0.55, 0.15)
		Type.FLUGPLATZ: return Color(0.7, 0.8, 0.95)
		Type.WAFFENLADEN: return Color(0.85, 0.3, 0.5)
		Type.LAGERHALLE: return Color(0.75, 0.78, 0.82)
		Type.TANKSTELLE: return Color(0.95, 0.45, 0.2)
		Type.SCHROTTHANDEL: return Color(0.7, 0.5, 0.35)
		Type.APOTHEKE: return Color(0.95, 0.3, 0.35)
		Type.KLAMOTTEN: return Color(0.8, 0.4, 0.95)
	return Color(0.8, 0.8, 0.8)


static func type_name(type: int) -> String:
	match type:
		Type.SPAETI: return "Späti"
		Type.DOENER: return "Dönerladen"
		Type.SUPERMARKT: return "Supermarkt"
		Type.POLIZEI: return "Polizeistation"
		Type.BAHNHOF: return "Bahnhof"
		Type.UBAHNHOF: return "U-Bahnhof"
		Type.FLUGHAFEN: return "Flughafen"
		Type.KRANKENHAUS: return "Krankenhaus"
		Type.WERKSTATT: return "Tuning-Werkstatt"
		Type.REEDEREI: return "Reederei / Bootsverleih"
		Type.IMMOBILIEN: return "Immobilie"
		Type.FLUGPLATZ: return "Flugplatz"
		Type.WAFFENLADEN: return "Ammu-Nation"
		Type.LAGERHALLE: return "Lagerhalle"
		Type.TANKSTELLE: return "Tankstelle"
		Type.SCHROTTHANDEL: return "Schrotthandel"
		Type.APOTHEKE: return "Apotheke"
		Type.KLAMOTTEN: return "Klamottenladen"
	return "Ort"


## Materialname des Schildbands pro Typ (MatLib-Cache, geteilt).
static func sign_mat(type: int) -> String:
	match type:
		Type.SPAETI: return "poi_green"
		Type.DOENER: return "poi_red"
		Type.SUPERMARKT: return "poi_yellow"
		Type.POLIZEI: return "poi_blue"
		Type.BAHNHOF: return "poi_red"
		Type.UBAHNHOF: return "poi_yellow"
		Type.FLUGHAFEN: return "poi_white"
		Type.KRANKENHAUS: return "poi_red"
		Type.WERKSTATT: return "poi_cyan"
		Type.IMMOBILIEN: return "poi_yellow"
		Type.FLUGPLATZ: return "poi_white"
		Type.WAFFENLADEN: return "poi_red"
		Type.LAGERHALLE: return "poi_dark"
		Type.TANKSTELLE: return "poi_yellow"
		Type.SCHROTTHANDEL: return "poi_dark"
		Type.APOTHEKE: return "poi_red"
		Type.KLAMOTTEN: return "poi_violet"
	return "poi_white"


static func by_id(id: String) -> Dictionary:
	for p in CATALOG:
		if str(p["id"]) == id:
			return p
	return {}


## Nächster POI + Distanz (für HUD/Streaming). Leer, wenn Katalog leer.
static func nearest(pos: Vector3) -> Dictionary:
	var best: Dictionary = {}
	var best_d := 1e9
	for p in CATALOG:
		var d := pos.distance_to(p["pos"])
		if d < best_d:
			best_d = d
			best = p
	return best


## Freizuhalender Radius um einen POI (Hülle + Gehweg).
static func clear_radius(p: Dictionary) -> float:
	var s: Vector3 = p["size"]
	return maxf(s.x, s.z) * 0.5 + 8.0


## True, wenn eine Weltposition zu nah an einem POI liegt (Chunk-Räumung).
static func blocks(pos: Vector2, margin: float = 0.0) -> bool:
	for p in CATALOG:
		var pp: Vector3 = p["pos"]
		var r := clear_radius(p) + margin
		if absf(pos.x - pp.x) <= r and absf(pos.y - pp.z) <= r:
			return true
	return false


## Ist dieser POI ein Schnellreise-Ziel mit Schienen/Flugzeug?
static func is_travel(type: int) -> bool:
	return type == Type.BAHNHOF or type == Type.UBAHNHOF or type == Type.FLUGHAFEN


## Fahrpreis (GTA5-orientiert: Schnellreise kostet Geld).
static func travel_price(type: int) -> int:
	match type:
		Type.UBAHNHOF: return 4
		Type.BAHNHOF: return 5
		Type.FLUGHAFEN: return 89
	return 0


## Türposition (Welt) — Spieler landet beim Schnellreise davor.
static func door_pos(p: Dictionary) -> Vector3:
	var pos: Vector3 = p["pos"]
	var s: Vector3 = p["size"]
	return pos + Vector3(0, 0, -s.z * 0.5 - 3.0)
