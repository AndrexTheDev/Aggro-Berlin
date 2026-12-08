class_name FactionLib
extends RefCounted
## ============================================================
## FactionLib — Fraktionen, Kiez-Ruf, Präsenz (Phase 71)
## ------------------------------------------------------------
## Reine Daten/Mathe: 3 Fraktionen, Rufstufen, Spillover, Bezirks-
## Präsenz, Kontroll-Vektor, Ruf-Änderungen, Reaktionen der
## Fraktions-NPCs, Preis-Faktoren. Eine Wahrheit für FactionSystem,
## NpcAI, POIService, MissionSystem, KiezFon und Test
## (docs/RPG_CRIME_ARCHITECTURE.md §3.1).
## ============================================================

const REP_MIN := -100.0
const REP_MAX := 100.0

const IDS: Array[String] = ["neo", "links", "klan"]
const FACTIONS: Array[Dictionary] = [
	{"id": "neo", "name": "Neo-Nazis", "short": "NEO", "style": "neo", "color": Color(0.46, 0.40, 0.32),
	 "desc": "Rechtes Milieu, harte Schläger, revierorientiert"},
	{"id": "links", "name": "Linksautonome", "short": "LIN", "style": "links", "color": Color(0.78, 0.16, 0.12),
	 "desc": "Autonome Szene, Straßenkonfrontation, Gegenkultur"},
	{"id": "klan", "name": "Arabischer Familienklan", "short": "KLAN", "style": "klan", "color": Color(0.86, 0.66, 0.22),
	 "desc": "Organisierte Kriminalität: Schutz, Einfluss, illegale Geschäfte"},
]

## Symmetrische Beziehung: wie eine Rufänderung bei A auf B überschwappt.
## -1 = erbitterte Feinde, 0 = gleichgültig.
const RIVALRY := {
	"neo": {"links": -1.0, "klan": -0.5},
	"links": {"neo": -1.0, "klan": -0.2},
	"klan": {"neo": -0.5, "links": -0.2},
}
## Anteil der eigenen Rufänderung, der über RIVALRY weitergereicht wird.
const SPILL := 0.5
## Spillover pro Ereignis ist gedeckelt (Ruf wird nie „erkauft").
const SPILL_CAP := 60.0

## Rufstufen (Grenzen inklusive).
const TIER_FEIND := -60.0        # <= : Todfeind
const TIER_UNERWUENSCHT := -20.0 # <= : unerwünscht
const TIER_AKZEPTIERT := 20.0    # >= : akzeptiert
const TIER_VERBUENDET := 60.0    # >= : Verbündeter
enum Tier { FEIND, UNERWUENSCHT, NEUTRAL, AKZEPTIERT, VERBUENDET }
const TIER_NAMES: Array[String] = ["Todfeind", "Unerwünscht", "Neutral", "Akzeptiert", "Verbündet"]

## Bezirk -> Präsenz 0..1 (Rest = neutral). Schlüssel = BerlinMap.DISTRICTS[5].
const PRESENCE := {
	"Kreuzberg": {"links": 0.55, "klan": 0.15},
	"Friedrichshain": {"links": 0.50, "klan": 0.10, "neo": 0.05},
	"Neukölln": {"klan": 0.45, "links": 0.25, "neo": 0.05},
	"Prenzlauer Berg": {"links": 0.30},
	"Marzahn": {"neo": 0.50},
	"Hellersdorf": {"neo": 0.50},
	"Gropiusstadt": {"neo": 0.40, "klan": 0.10},
	"Spandau": {"neo": 0.35},
	"Moabit": {"klan": 0.35},
	"Wedding": {"klan": 0.30, "neo": 0.10},
	"Mitte": {"klan": 0.20, "links": 0.10},
	"Schöneberg": {"klan": 0.15, "links": 0.10},
	"Oberschöneweide": {"klan": 0.10},
}
## Ab dieser Präsenz ist ein Bezirk „eigener Kiez" einer Fraktion.
const PRESENCE_MIN := 0.2
## Ab dieser Präsenz schlägt der Ruf auf die Preise im Bezirk durch.
const DOMINANT_MIN := 0.3

## Ruf-Änderungen (jeder Aufrufer geht über FactionSystem.change).
const DELTA := {
	"injured": -12.0, "killed": -30.0, "spot_robbed": -20.0,
	"mission_done": 18.0, "mission_aborted": -8.0, "defended": 10.0,
	"look_own": 1.0, "look_rival": -2.0, "make_amends": 25.0,
}
const MAKE_AMENDS_COST := 1500

## Reaktion eines Fraktions-NPCs auf den Spieler.
enum Reaction { IGNORIEREN, POEBELN, HELFEN, ANGRIFF }

## Preis-Faktor in Läden des Bezirks je Rufstufe (FEIND = Wucher).
const SHOP_FACTORS: Array[float] = [1.5, 1.3, 1.0, 0.9, 0.8]
## Fraktions-Leistungen: FEIND/UNERWÜNSCHT = gesperrt (0.0).
const SERVICE_FACTORS: Array[float] = [0.0, 0.0, 1.0, 0.9, 0.8]
## Hehler-Schnitt je Rufstufe (Phase 72): gesperrt, gesperrt, 30 %, 25 %, 18 %.
const FENCE_CUTS: Array[float] = [1.0, 1.0, 0.30, 0.25, 0.18]

## Sprechblasen-Anlässe (Phase 87): alles Simlish, keine echte Sprache.
const LINE_KINDS := {
	"taunt": {"context": "bump", "mood": "genervt"},
	"greet": {"context": "idle", "mood": "entspannt"},
	"warn": {"context": "police", "mood": "genervt"},
	"join": {"context": "idle", "mood": "empört"},
}
## Klangbild je Fraktion (Archetyp der Simlish-Stimme).
const VOICE := {"neo": "clubgaenger", "links": "kurier_radler", "klan": "kiez_passant"}


# ------------------------------------------------------------
# Stammdaten
# ------------------------------------------------------------

static func by_id(id: String) -> Dictionary:
	for f in FACTIONS:
		if str(f["id"]) == id:
			return f
	return {}


static func name_of(id: String) -> String:
	var f := by_id(id)
	return str(f["name"]) if not f.is_empty() else id


static func short_of(id: String) -> String:
	var f := by_id(id)
	return str(f["short"]) if not f.is_empty() else id.to_upper()


static func style_of(id: String) -> String:
	var f := by_id(id)
	return str(f["style"]) if not f.is_empty() else ""


static func color_of(id: String) -> Color:
	var f := by_id(id)
	var c: Color = f["color"] if not f.is_empty() else Color(0.5, 0.5, 0.5)
	return c


## Erzrivale (RIVALRY == -1): dessen Stil im Kiez reizt die Fraktion.
static func arch_rival(id: String) -> String:
	var rivals: Dictionary = RIVALRY.get(id, {})
	for other in rivals.keys():
		if float(rivals[other]) <= -0.999:
			return str(other)
	return ""


# ------------------------------------------------------------
# Ruf
# ------------------------------------------------------------

static func clamp_rep(v: float) -> float:
	return clampf(v, REP_MIN, REP_MAX)


static func tier(rep: float) -> int:
	if rep <= TIER_FEIND:
		return Tier.FEIND
	if rep <= TIER_UNERWUENSCHT:
		return Tier.UNERWUENSCHT
	if rep >= TIER_VERBUENDET:
		return Tier.VERBUENDET
	if rep >= TIER_AKZEPTIERT:
		return Tier.AKZEPTIERT
	return Tier.NEUTRAL


static func tier_name(rep: float) -> String:
	return TIER_NAMES[tier(rep)]


static func default_rep() -> Dictionary:
	var out := {}
	for id in IDS:
		out[id] = 0.0
	return out


## Rufänderung für alle Fraktionen: {"neo": Δ, "links": Δ, "klan": Δ}
## (geklemmt auf [REP_MIN, REP_MAX]; Spillover = Δ × RIVALRY × SPILL,
## je Ereignis auf ±SPILL_CAP gedeckelt).
static func apply_change(rep: Dictionary, id: String, delta: float) -> Dictionary:
	var out := {}
	for f in IDS:
		out[f] = 0.0
	if not IDS.has(id):
		return out
	var own_before := float(rep.get(id, 0.0))
	out[id] = clamp_rep(own_before + delta) - own_before
	var rivals: Dictionary = RIVALRY.get(id, {})
	for other in rivals.keys():
		var spill := clampf(delta * float(rivals[other]) * SPILL, -SPILL_CAP, SPILL_CAP)
		var before := float(rep.get(str(other), 0.0))
		out[str(other)] = clamp_rep(before + spill) - before
	return out


static func shop_factor(rep: float) -> float:
	return SHOP_FACTORS[tier(rep)]


static func service_factor(rep: float) -> float:
	return SERVICE_FACTORS[tier(rep)]


static func fence_cut(rep: float) -> float:
	return FENCE_CUTS[tier(rep)]


## Reaktion eines Fraktions-NPCs (eigener Kiez = Präsenz ≥ PRESENCE_MIN).
## - Todfeind: Angriff nachts / mit Erzrivalen-Stil sofort, tags Pöbelei.
## - Unerwünscht: Pöbelei (eigener Stil des Spielers besänftigt).
## - Provokation (Spieler hat ihn getroffen): Angriff — außer Verbündete.
## - Verbündet: hilft (folgt, greift Polizei ab 2★ an).
static func reaction(rep: float, own_kiez: bool, night: bool, look_style: String,
		own_style: String, rival_style: String, provoked: bool) -> int:
	var t := tier(rep)
	if provoked:
		return Reaction.ANGRIFF if t != Tier.VERBUENDET else Reaction.IGNORIEREN
	match t:
		Tier.FEIND:
			if own_kiez and (night or look_style == rival_style):
				return Reaction.ANGRIFF
			return Reaction.POEBELN if own_kiez else Reaction.IGNORIEREN
		Tier.UNERWUENSCHT:
			if own_kiez and look_style != own_style:
				return Reaction.POEBELN
			return Reaction.IGNORIEREN
		Tier.VERBUENDET:
			return Reaction.HELFEN
	return Reaction.IGNORIEREN


# ------------------------------------------------------------
# Präsenz + Kontrolle
# ------------------------------------------------------------

static func presence(district: String, id: String) -> float:
	var row: Variant = PRESENCE.get(district, {})
	if not (row is Dictionary):
		return 0.0
	return float((row as Dictionary).get(id, 0.0))


## Live-Präsenz aus dem Kontroll-Vektor (Start = PRESENCE).
static func live_presence(control: Dictionary, district: String, id: String) -> float:
	var row: Variant = control.get(district, {})
	if row is Dictionary and (row as Dictionary).has(id):
		return float((row as Dictionary)[id])
	return presence(district, id)


## Fraktionen, die im Bezirk präsent sind (≥ min_presence).
static func factions_in(district: String, control: Dictionary = {}, min_presence: float = PRESENCE_MIN) -> Array[String]:
	var out: Array[String] = []
	for id in IDS:
		if live_presence(control, district, id) >= min_presence:
			out.append(id)
	return out


## Stärkste Fraktion im Bezirk ab DOMINANT_MIN ("" = neutrales Viertel).
static func dominant(district: String, control: Dictionary = {}) -> String:
	var best := ""
	var best_v := DOMINANT_MIN
	for id in IDS:
		var v := live_presence(control, district, id)
		if v >= best_v:
			best = id
			best_v = v
	return best


static func default_control() -> Dictionary:
	var out := {}
	for district in PRESENCE.keys():
		var src: Dictionary = PRESENCE[district]
		var row := {}
		for id in IDS:
			row[id] = float(src.get(id, 0.0))
		out[str(district)] = row
	return out


## Kontrolle verschieben (Fraktions-Aufträge, Kiez-Konflikte): ±0,03…0,05.
static func shift_control(control: Dictionary, district: String, id: String, delta: float) -> void:
	if not control.has(district):
		var fresh := {}
		for f in IDS:
			fresh[f] = presence(district, f)
		control[district] = fresh
	var row: Dictionary = control[district]
	row[id] = clampf(float(row.get(id, 0.0)) + delta, 0.0, 1.0)


# ------------------------------------------------------------
# Texte
# ------------------------------------------------------------

## Sprechblasen-Text (kind = taunt/greet/warn/join), deterministisch je seed.
## Der Text ist immer Simlish (SimlishPhrase), nie echte Sprache.
static func line(kind: String, id: String, seed: int) -> String:
	var spec := voice_spec(kind, id)
	if spec.is_empty():
		return ""
	return str(SimlishPhrase.phrase(str(spec["archetype"]), str(spec["context"]),
		str(spec["mood"]), seed)["text"])


## Stimme + Anlass für NpcAI: {archetype, context, mood} oder {} (unbekannt).
static func voice_spec(kind: String, id: String) -> Dictionary:
	if not LINE_KINDS.has(kind):
		return {}
	var spec: Dictionary = LINE_KINDS[kind]
	return {
		"archetype": str(VOICE.get(id, "kiez_passant")),
		"context": str(spec["context"]),
		"mood": str(spec["mood"]),
	}
