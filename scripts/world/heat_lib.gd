class_name HeatLib
extends RefCounted
## ============================================================
## HeatLib — Fahndung & Abtauchen: reine Regeln (Phase 74)
## ------------------------------------------------------------
## Eine Wahrheit für Sichtlinie, Täterbeschreibung, Verdacht und
## Zeugen-Faktor (docs/RPG_CRIME_ARCHITECTURE.md §3.8).
## GTA-V-Rezept (gta.wiki „Wanted Level in GTA V"): Fahndung hängt an
## der Sichtlinie; ohne Sicht suchen Cops die letzte bekannte Position,
## Klamotten-/Fahrzeugwechsel senken die Wiedererkennung.
## Reine Statik — headless testbar, kein Node.
## ============================================================

## Sichtweite der Polizei-NPCs (m): tags / nachts.
const VISION_DAY := 60.0
const VISION_NIGHT := 40.0
## Sichtkegel (Grad, symmetrisch um die Blickrichtung).
const VISION_FOV_DEG := 140.0
## Rundumsicht in unmittelbarer Nähe (m).
const VISION_NEAR := 8.0
## So viele Sekunden ohne Sichtlinie, bis „abgetaucht" gilt.
const SEEN_HIDE_DELAY := 5.0
## Ab dieser Look-Ähnlichkeit gilt der Spieler als „derselbe Täter".
const SIMILARITY_HIT := 0.8
## Wiedererkennung kostet höchstens 3★ (Heat 60).
const RECOGNIZE_HEAT_CAP := 60.0
## Füllzeit des Verdachts bei gleichem Look (s).
const RECOGNIZE_TIME := 1.5
## Basis-Füllzeit bei abweichendem Look (s).
const BASE_SUSPICION_TIME := 12.0
## Verdacht klingt ohne Sicht mit 0,05/s ab.
const SUSPICION_DECAY := 0.05
## So viele Spieltage bleibt eine Täterbeschreibung gespeichert.
const DESCRIPTION_DAYS := 3
## Höchstzahl geprüfter Polizei-NPCs je Tick (Performance-Budget).
const MAX_COPS := 5
## Faktor auf die Look-Ähnlichkeit, wenn das Fahrzeug nicht zum
## gesuchten passt (Wagenwechsel oder Aussteigen).
const VEHICLE_MISMATCH := 0.65
## Nachtstunden (DayNight-Stunde): 20:00–06:00.
const NIGHT_FROM := 20.0
const NIGHT_UNTIL := 6.0

const SLOTS: Array[String] = ["top", "bottom", "head", "outer", "acc"]
const SLOT_WEIGHTS := {"top": 0.35, "head": 0.25, "bottom": 0.20, "outer": 0.15, "acc": 0.05}

const VEHICLE_NAMES := {
	"kiez_wagen_1": "Kombi", "kiez_suv": "SUV", "kiez_sport": "Sportwagen",
	"delivery": "Lieferwagen", "van": "Transporter", "hatchback": "Kompaktwagen",
	"sedan_sports": "Sportlimousine", "race": "Rennwagen", "sedan": "Limousine",
	"suv": "SUV", "sport": "Sportwagen", "truck": "LKW", "personal": "Privatwagen",
	"personal2": "Privatwagen",
}
const COLOR_NAMES: Array[Dictionary] = [
	{"name": "schwarz", "c": Color(0.05, 0.05, 0.05)},
	{"name": "weiß", "c": Color(0.9, 0.9, 0.9)},
	{"name": "rot", "c": Color(0.75, 0.1, 0.1)},
	{"name": "blau", "c": Color(0.1, 0.25, 0.75)},
	{"name": "grün", "c": Color(0.1, 0.55, 0.2)},
	{"name": "gelb", "c": Color(0.9, 0.8, 0.1)},
	{"name": "grau", "c": Color(0.5, 0.5, 0.5)},
	{"name": "orange", "c": Color(0.9, 0.45, 0.1)},
	{"name": "braun", "c": Color(0.4, 0.25, 0.12)},
]


static func slot_weight(slot: String) -> float:
	return float(SLOT_WEIGHTS.get(slot, 0.0))


## Look-Ähnlichkeit 0..1: Summe der Gewichte gleicher Slots. Fehlende
## oder leere Einträge zählen als „unbekannt" = 0.
static func similarity(a: Array, b: Array) -> float:
	var sum := 0.0
	var n := mini(a.size(), b.size())
	for i in n:
		if i >= SLOTS.size():
			break
		var id_a := str(a[i])
		var id_b := str(b[i])
		if id_a == "" or id_b == "" or id_a != id_b:
			continue
		sum += slot_weight(SLOTS[i])
	return clampf(sum, 0.0, 1.0)


## Fahrzeug-Faktor: 1,0 wenn das gesuchte Fahrzeug (oder „zu Fuß")
## zum aktuellen passt, sonst VEHICLE_MISMATCH.
static func vehicle_factor(desc_vehicle: String, cur_vehicle: String) -> float:
	return 1.0 if desc_vehicle == cur_vehicle else VEHICLE_MISMATCH


static func is_night(hour: float) -> bool:
	return hour >= NIGHT_FROM or hour < NIGHT_UNTIL


## Kann ein Cop den Spieler sehen? Distanz + Winkel zur Blickrichtung.
static func can_see(dist: float, angle_deg: float, night: bool) -> bool:
	var reach := VISION_NIGHT if night else VISION_DAY
	if dist > reach:
		return false
	return dist <= VISION_NEAR or angle_deg <= VISION_FOV_DEG * 0.5


## Zeugen-Faktor auf die Heat einer Straftat: ≥ 1 Cop oder ≥ 2 Zivilisten
## = 1,0; 1 Zivilist = 0,5; keine Zeugen = 0,25.
static func witness_factor(cops: int, civs: int) -> float:
	if cops >= 1 or civs >= 2:
		return 1.0
	if civs == 1:
		return 0.5
	return 0.25


## Verdachts-Rate (1/s). Bei gleichem Look füllt sich der Verdacht in
## RECOGNIZE_TIME; sonst langsam (Basis 12 s; außerhalb des Tatbezirks
## halbiert, auffälliger Look schneller, Tarnung langsamer, große
## Entfernung langsamer). Bei laufender Fahndung (level ≥ 1) = 0.
static func suspicion_rate(sim: float, conspicuous: float, conceal: float,
		same_district: bool, confidence: float, dist: float, level: int) -> float:
	if level >= 1 or confidence <= 0.0:
		return 0.0
	if sim >= SIMILARITY_HIT:
		return 1.0 / RECOGNIZE_TIME
	var t := BASE_SUSPICION_TIME
	if not same_district:
		t *= 0.5
	t /= 1.0 + 1.5 * clampf(conspicuous, 0.0, 1.0)
	t *= maxf(0.25, 1.0 - 2.5 * clampf(conceal, 0.0, 1.0))
	t *= lerpf(1.6, 1.0, clampf(1.0 - dist / VISION_DAY, 0.0, 1.0))
	return 1.0 / maxf(t, 0.5)


## Konfidenz einer neuen Beschreibung aus der Zeugenlage.
static func witness_confidence(cops: int, civs: int) -> float:
	if cops >= 1:
		return 1.0
	if civs >= 2:
		return 0.75
	return 0.5


static func color_name(c: Color) -> String:
	if c.r < 0.02 and c.g < 0.02 and c.b < 0.02:
		return "Standard"
	var best := "grau"
	var best_d := 1e9
	for e in COLOR_NAMES:
		var cc: Color = e["c"]
		var d := Vector3(c.r - cc.r, c.g - cc.g, c.b - cc.b).length_squared()
		if d < best_d:
			best_d = d
			best = str(e["name"])
	return best


## Signatur „id|rrggbb" → „Kombi (rot)".
static func vehicle_text(sig: String) -> String:
	if sig == "":
		return ""
	var parts := sig.split("|")
	var model := str(VEHICLE_NAMES.get(parts[0], "Wagen"))
	var hex := parts[1] if parts.size() > 1 else "000000"
	return "%s (%s)" % [model, color_name(Color.from_string("#" + hex, Color(0, 0, 0)))]


## HUD-Text der Beschreibung: „Kapuzenpulli, Jeans, Mütze · Kombi (rot)".
static func describe(look: Array, vehicle: String) -> String:
	var parts: Array[String] = []
	for i in look.size():
		if i >= SLOTS.size():
			break
		var id := str(look[i])
		if id == "" or id.ends_with("_none"):
			continue
		parts.append(WardrobeLib.piece_name(id))
	var v := vehicle_text(vehicle)
	if v != "":
		parts.append(v)
	return ", ".join(parts) if not parts.is_empty() else "unbekannt"
