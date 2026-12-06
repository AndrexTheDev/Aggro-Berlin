class_name RandomEventLib
extends RefCounted
## ============================================================
## RandomEventLib — EINE Zufalls-Event-Rechnung (Phase 16)
## ------------------------------------------------------------
## GTA5 Random Events (GTABase/GameFAQs): blauer Blip (Hilfe) / roter
## Blip (Feind), Auslösung durch Annäherung, straßennah, Einweg pro
## Spawn. Berlin-Style: Überfall, Tramper, Panne. Reine Statik für
## Belohnung/Trigger (Physik + Anzeige + Test).
## ============================================================

const TRIGGER_RADIUS := 18.0     # ab hier löst das Event aus (m)
const ABORT_RADIUS := 90.0       # weiter weg = Event bricht ab (m)
const SPAWN_MIN := 45.0          # Spawn-Distanz vom Spieler (m)
const SPAWN_MAX := 110.0
const COOLDOWN := 25.0           # Sekunden bis zum nächsten Event nach Abschluss
const BLIP_BLUE := Color(0.25, 0.6, 1.0)
const BLIP_RED := Color(1.0, 0.3, 0.25)

enum Kind { MUGGING, HITCHHIKER, BREAKDOWN, BIKE_THEFT, MONEY_TRUCK }

## Katalog der Event-Typen (Berlin-Style). Belohnungen wie GTA5:
## Überfall: zurückgeben = wenig Geld + Wanted-frei, behalten = viel + Wanted.
## Tramper: Trinkgeld. Panne: Reparatur-Belohnung.
## Phase 17: Bike-Diebstahl (zurückgeben), Geldtransporter (ausrauben + Wanted).
static var CATALOG := [
	{"kind": Kind.MUGGING, "title": "Überfall am Geldautomaten", "blip": BLIP_RED,
		"reward_return": 120, "reward_keep": 600, "wanted_keep": 1,
		"desc": "Ein Dieb klaut eine Brieftasche. Stell ihn und gib sie zurück — oder behalte sie."},
	{"kind": Kind.HITCHHIKER, "title": "Tramper am Straßenrand", "blip": BLIP_BLUE,
		"reward": 90, "desc": "Ein Tramper will zum nächsten Ort. Fahr ihn hin (E)."},
	{"kind": Kind.BREAKDOWN, "title": "Liegengebliebener Wagen", "blip": BLIP_BLUE,
		"reward": 150, "desc": "Ein Wagen hat eine Panne. Repariere ihn (E)."},
	{"kind": Kind.BIKE_THEFT, "title": "Geklauter Kiez-Bock", "blip": BLIP_BLUE,
		"reward": 200, "desc": "Ein Dieb hat ein Bike geklaut. Stell ihn und gib es zurück (E)."},
	{"kind": Kind.MONEY_TRUCK, "title": "Geldtransporter", "blip": BLIP_RED,
		"reward": 1500, "wanted": 2, "desc": "Ein gepanzerter Transporter voll Cash. Ausrauben (E) — aber die Bullen kommen."},
]


static func entry(kind: int) -> Dictionary:
	for e in CATALOG:
		if int(e["kind"]) == kind:
			return e
	return {}


## Ausgelöst? Spieler innerhalb des Trigger-Radius.
static func in_trigger(player_pos: Vector3, event_pos: Vector3) -> bool:
	return player_pos.distance_to(event_pos) <= TRIGGER_RADIUS


## Abgebrochen? Spieler zu weit weg.
static func should_abort(player_pos: Vector3, event_pos: Vector3) -> bool:
	return player_pos.distance_to(event_pos) > ABORT_RADIUS


## Belohnung für Überfall: zurückgeben (wenig, kein Wanted) oder behalten (viel, Wanted).
static func mugging_reward(keep: bool) -> Dictionary:
	var e := entry(Kind.MUGGING)
	if keep:
		return {"cash": int(e["reward_keep"]), "wanted": int(e["wanted_keep"])}
	return {"cash": int(e["reward_return"]), "wanted": 0}


## Spawn-Position auf einer nahen Straßen-Zeile (road row = Vielfaches von 64),
## seitlich versetzt, damit das Event straßennah liegt (GTA5: nicht beim Fliegen).
static func spawn_pos(player_pos: Vector3, rng: RandomNumberGenerator) -> Vector3:
	var row := int(round(player_pos.z / WorldChunk.CHUNK_SIZE))
	# Nächste ROAD-Zeile (coord.y % 4 == 0).
	while row % 4 != 0:
		row += 1
	var along := rng.randf_range(SPAWN_MIN, SPAWN_MAX) * (1.0 if rng.randf() < 0.5 else -1.0)
	var side := rng.randf_range(-3.0, 3.0)
	return Vector3(player_pos.x + along, 0.1, row * WorldChunk.CHUNK_SIZE + side)
