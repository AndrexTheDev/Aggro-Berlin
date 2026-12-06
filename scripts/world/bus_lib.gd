class_name BusLib
extends RefCounted
## ============================================================
## BusLib — EINE Bus-Rechnung (Phase 16)
## ------------------------------------------------------------
## Reine Statik für Route/Halt/Fahrpreis (Physik + Anzeige + Test).
## Berlin-BVG statt GTA5-Downtown-Cab: feste Linien auf festen
## Straßen-Zeilen, Haltestellen, Fahrpreis, Tür-Interlock (nur am
## Halt einsteigbar). Muster aus dem bestehenden TransitSystem (Bahn).
## ============================================================

const SPEED := 11.0            # Bus-Tempo (m/s) — langsamer als die Bahn
const STOP_TIME := 6.0         # Sekunden Tür offen am Halt
const FARE := 2                # € Kurzstrecke (BVG-nah)
const VIS_DIST := 520.0        # Sichtbarkeit
const ARRIVE_RADIUS := 1.2     # ab hier gilt der Halt als erreicht (m)

## Feste BVG-Buslinien (Berlin). Haltestellen sind feste Welt-Punkte auf
## Straßen-Zeilen (road row = Vielfaches von 64). Kein Zufall, reproduzierbar.
static var LINES := [
	{
		"id": "M41", "name": "M41 · Hauptbahnhof ↔ Sonnenallee",
		"stops": [
			{"name": "Hauptbahnhof", "pos": Vector3(-128, 0, -128)},
			{"name": "Brandenburger Tor", "pos": Vector3(0, 0, -128)},
			{"name": "Potsdamer Platz", "pos": Vector3(128, 0, -128)},
			{"name": "Kottbusser Tor", "pos": Vector3(256, 0, -128)},
		],
	},
	{
		"id": "100", "name": "100 · Zoo ↔ Alexanderplatz",
		"stops": [
			{"name": "Zoo", "pos": Vector3(-320, 0, 64)},
			{"name": "Großer Stern", "pos": Vector3(-192, 0, 64)},
			{"name": "Reichstag", "pos": Vector3(-64, 0, 64)},
			{"name": "Alexanderplatz", "pos": Vector3(128, 0, 64)},
		],
	},
]


static func line_by_id(id: String) -> Dictionary:
	for l in LINES:
		if str(l["id"]) == id:
			return l
	return {}


## Nächster Halt-Index in Fahrtrichtung (mit Richtungswechsel an den Enden).
static func next_index(idx: int, dir: int, count: int) -> Dictionary:
	var next := idx + dir
	var nd := dir
	if next < 0 or next >= count:
		nd = -dir
		next = idx + nd
	return {"idx": clampi(next, 0, count - 1), "dir": nd}


## Fahrpreis (konstant, wie BVG-Kurzstrecke).
static func fare() -> int:
	return FARE


## Tür-Interlock: einsteigen nur am Halt.
static func can_board(moving: bool) -> bool:
	return not moving


## Ziel-Rotation (Yaw) aus Fahrtrichtung. Forward des Busses ist +X.
static func yaw_from_dir(dir: Vector3) -> float:
	return atan2(-dir.z, dir.x)
