class_name WardrobeLib
extends RefCounted
## ============================================================
## WardrobeLib — Klamotten-Katalog + Aggregat-Mathe (Phase 70)
## ------------------------------------------------------------
## Reine Daten/Mathe: 5 Slots, Stück-Katalog mit Werten, Sets,
## Look-Signatur, Stil-Vektor. Eine Wahrheit für Menü, System,
## KiezFon und Test. Klamotten sind eine lesbare Entscheidung:
## warm/ungewöhnlich/teuer schützt vor Kälte, macht aber
## auffällig oder unbeweglich (docs/RPG_CRIME_ARCHITECTURE.md §3.3).
## ============================================================

const SLOTS: Array[String] = ["top", "bottom", "head", "outer", "acc"]
const SLOT_NAMES := {
	"top": "Oberteil", "bottom": "Hose", "head": "Kopf",
	"outer": "Jacke", "acc": "Accessoire",
}
## Stil-Tags (Milieu): "zivil", "business", "neo", "links", "klan", "kriminal".
const STYLES: Array[String] = ["zivil", "business", "neo", "links", "klan", "kriminal"]
const STYLE_NAMES := {
	"zivil": "Zivil", "business": "Business", "neo": "Neo", "links": "Links",
	"klan": "Klan", "kriminal": "Kriminell",
}

## Wärmebedarf je Jahreszeit (SeasonLib.Season: Frühling, Sommer, Herbst, Winter).
const SEASON_NEED: Array[int] = [5, 2, 6, 9]
const NIGHT_NEED := 2
const NIGHT_FROM := 20.0
const NIGHT_UNTIL := 7.0
## Fehlende Wärme geteilt durch diese Spanne = Kältestress 0..1.
const COLD_SPAN := 4.0
const MOBILITY_MIN := 0.90
const MOBILITY_MAX := 1.05
## Nahkampfschutz-Deckel (Klamotten schützen nie vor Kugeln).
const ARMOR_MAX := 0.15
const CONCEAL_MAX := 0.80
const SET_CONSPICUOUS := 0.10
const SET_CONCEAL := 0.10
## Business-Look: 5 % Rabatt in Läden.
const BUSINESS_PRICE := 0.95
const SKIN_COLOR := Color(0.82, 0.64, 0.52)

## Stück-Katalog. Werte: warmth (Kälteschutz), mobility (Tempo-Faktor),
## armor (Nahkampf-Schutz 0..0.15), conspicuous (0..1 Blicke/Verdacht),
## conceal (0..1 Tarnung), carry (+Traglast), price (€).
## sleeve = Anteil der Armlänge, den der Ärmel bedeckt; coat = wie weit
## ein Mantel unter die Taille reicht (m); mesh = Aufsatz am Rig.
const PIECES: Array[Dictionary] = [
	{"id": "top_tshirt", "slot": "top", "name": "T-Shirt", "price": 15, "warmth": 1, "mobility": 1.00, "armor": 0.00, "conspicuous": 0.10, "conceal": 0.00, "style": "zivil", "color": Color(0.80, 0.80, 0.78), "sleeve": 0.40},
	{"id": "top_hoodie", "slot": "top", "name": "Kapuzenpulli", "price": 45, "warmth": 3, "mobility": 1.00, "armor": 0.03, "conspicuous": 0.25, "conceal": 0.10, "style": "links", "color": Color(0.16, 0.16, 0.18), "sleeve": 0.95, "mesh": "hood"},
	{"id": "top_polo", "slot": "top", "name": "Polo-Shirt", "price": 35, "warmth": 2, "mobility": 1.00, "armor": 0.00, "conspicuous": 0.08, "conceal": 0.00, "style": "zivil", "color": Color(0.20, 0.30, 0.55), "sleeve": 0.45},
	{"id": "top_hemd", "slot": "top", "name": "Hemd", "price": 55, "warmth": 2, "mobility": 0.99, "armor": 0.00, "conspicuous": 0.05, "conceal": 0.00, "style": "business", "color": Color(0.90, 0.90, 0.92), "sleeve": 0.95},
	{"id": "bottom_jeans", "slot": "bottom", "name": "Jeans", "price": 40, "warmth": 2, "mobility": 0.98, "armor": 0.02, "conspicuous": 0.10, "conceal": 0.00, "style": "zivil", "color": Color(0.18, 0.24, 0.38)},
	{"id": "bottom_cargo", "slot": "bottom", "name": "Cargohose", "price": 60, "warmth": 3, "mobility": 1.00, "armor": 0.03, "conspicuous": 0.20, "conceal": 0.00, "style": "neo", "color": Color(0.32, 0.34, 0.26), "carry": 2},
	{"id": "bottom_jogging", "slot": "bottom", "name": "Jogginghose", "price": 35, "warmth": 2, "mobility": 1.03, "armor": 0.00, "conspicuous": 0.20, "conceal": 0.00, "style": "links", "color": Color(0.22, 0.22, 0.24)},
	{"id": "bottom_anzug", "slot": "bottom", "name": "Anzughose", "price": 90, "warmth": 2, "mobility": 0.97, "armor": 0.00, "conspicuous": 0.05, "conceal": 0.00, "style": "business", "color": Color(0.12, 0.12, 0.14)},
	{"id": "head_none", "slot": "head", "name": "Ohne Kopfbedeckung", "price": 0, "warmth": 0, "mobility": 1.00, "armor": 0.00, "conspicuous": 0.00, "conceal": 0.00, "style": "zivil", "color": Color(0, 0, 0, 0)},
	{"id": "head_muetze", "slot": "head", "name": "Mütze", "price": 12, "warmth": 2, "mobility": 1.00, "armor": 0.00, "conspicuous": 0.10, "conceal": 0.15, "style": "links", "color": Color(0.60, 0.12, 0.10), "mesh": "cap"},
	{"id": "head_brille", "slot": "head", "name": "Sonnenbrille", "price": 25, "warmth": 0, "mobility": 1.00, "armor": 0.00, "conspicuous": 0.15, "conceal": 0.20, "style": "klan", "color": Color(0.05, 0.05, 0.05), "mesh": "glasses"},
	{"id": "head_kapuze", "slot": "head", "name": "Kapuze hoch", "price": 0, "warmth": 1, "mobility": 0.99, "armor": 0.00, "conspicuous": 0.30, "conceal": 0.30, "style": "links", "color": Color(0.16, 0.16, 0.18), "mesh": "hood_up"},
	{"id": "head_sturm", "slot": "head", "name": "Sturmhaube", "price": 30, "warmth": 2, "mobility": 0.99, "armor": 0.02, "conspicuous": 0.80, "conceal": 0.60, "style": "kriminal", "color": Color(0.08, 0.08, 0.08), "mesh": "mask"},
	{"id": "outer_none", "slot": "outer", "name": "Ohne Jacke", "price": 0, "warmth": 0, "mobility": 1.00, "armor": 0.00, "conspicuous": 0.00, "conceal": 0.00, "style": "zivil", "color": Color(0, 0, 0, 0)},
	{"id": "outer_bomber", "slot": "outer", "name": "Bomberjacke", "price": 90, "warmth": 4, "mobility": 0.99, "armor": 0.06, "conspicuous": 0.35, "conceal": 0.00, "style": "neo", "color": Color(0.30, 0.33, 0.26)},
	{"id": "outer_leder", "slot": "outer", "name": "Lederjacke", "price": 160, "warmth": 3, "mobility": 0.99, "armor": 0.08, "conspicuous": 0.30, "conceal": 0.00, "style": "klan", "color": Color(0.14, 0.10, 0.08)},
	{"id": "outer_regen", "slot": "outer", "name": "Regenjacke", "price": 60, "warmth": 2, "mobility": 1.00, "armor": 0.02, "conspicuous": 0.10, "conceal": 0.05, "style": "zivil", "color": Color(0.75, 0.70, 0.20)},
	{"id": "outer_daunen", "slot": "outer", "name": "Daunenjacke", "price": 120, "warmth": 6, "mobility": 0.96, "armor": 0.05, "conspicuous": 0.15, "conceal": 0.00, "style": "zivil", "color": Color(0.25, 0.28, 0.34)},
	{"id": "outer_mantel", "slot": "outer", "name": "Mantel", "price": 220, "warmth": 5, "mobility": 0.95, "armor": 0.04, "conspicuous": 0.05, "conceal": 0.00, "style": "business", "color": Color(0.20, 0.20, 0.22), "coat": 0.38},
	{"id": "acc_none", "slot": "acc", "name": "Ohne Accessoire", "price": 0, "warmth": 0, "mobility": 1.00, "armor": 0.00, "conspicuous": 0.00, "conceal": 0.00, "style": "zivil", "color": Color(0, 0, 0, 0)},
	{"id": "acc_rucksack", "slot": "acc", "name": "Rucksack", "price": 35, "warmth": 0, "mobility": 0.99, "armor": 0.00, "conspicuous": 0.20, "conceal": 0.00, "style": "links", "color": Color(0.22, 0.26, 0.20), "mesh": "backpack", "carry": 4},
	{"id": "acc_kette", "slot": "acc", "name": "Goldkette", "price": 300, "warmth": 0, "mobility": 1.00, "armor": 0.00, "conspicuous": 0.40, "conceal": 0.00, "style": "klan", "color": Color(0.90, 0.72, 0.20), "mesh": "chain"},
	{"id": "acc_bauch", "slot": "acc", "name": "Bauchtasche", "price": 15, "warmth": 0, "mobility": 1.00, "armor": 0.00, "conspicuous": 0.30, "conceal": 0.00, "style": "zivil", "color": Color(0.10, 0.10, 0.12), "mesh": "pouch", "carry": 1},
]

## Sets = Presets mit kleinem Bonus (nur wenn ALLE Stücke getragen werden).
const SETS: Array[Dictionary] = [
	{"id": "kiez", "name": "Kiez", "pieces": {"top": "top_hoodie", "bottom": "bottom_jeans", "head": "head_muetze", "outer": "outer_none", "acc": "acc_rucksack"}},
	{"id": "business", "name": "Business", "pieces": {"top": "top_hemd", "bottom": "bottom_anzug", "head": "head_none", "outer": "outer_mantel", "acc": "acc_none"}},
	{"id": "tarnung", "name": "Tarnung", "pieces": {"top": "top_tshirt", "bottom": "bottom_jeans", "head": "head_kapuze", "outer": "outer_regen", "acc": "acc_none"}},
	{"id": "neo_kiez", "name": "Neo-Kiez", "pieces": {"top": "top_hoodie", "bottom": "bottom_cargo", "head": "head_brille", "outer": "outer_bomber", "acc": "acc_bauch"}},
	{"id": "links_kiez", "name": "Links-Kiez", "pieces": {"top": "top_hoodie", "bottom": "bottom_jogging", "head": "head_muetze", "outer": "outer_none", "acc": "acc_rucksack"}},
	{"id": "klan_kiez", "name": "Klan-Kiez", "pieces": {"top": "top_tshirt", "bottom": "bottom_jeans", "head": "head_brille", "outer": "outer_leder", "acc": "acc_kette"}},
]

## Alt-Looks (Phase 27) -> Set mit gleichem Farbton auf dem Oberteil.
const LEGACY_SETS := {
	"kiez_blau": "kiez",
	"kreuzberg_rot": "links_kiez",
	"mitte_grau": "business",
	"neon_gruen": "kiez",
}

static var _mats: Dictionary = {}


# ------------------------------------------------------------
# Katalog
# ------------------------------------------------------------

static func piece(id: String) -> Dictionary:
	for p in PIECES:
		if str(p["id"]) == id:
			return p
	return {}


static func piece_name(id: String) -> String:
	var p := piece(id)
	return str(p["name"]) if not p.is_empty() else id


static func is_none(id: String) -> bool:
	return id.ends_with("_none")


static func pieces_for_slot(slot: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p in PIECES:
		if str(p["slot"]) == slot:
			out.append(p)
	return out


static func set_by_id(id: String) -> Dictionary:
	for s in SETS:
		if str(s["id"]) == id:
			return s
	return {}


## Anzeigename eines Sets. (Nicht „set_name": das ist eine native Object-Methode.)
static func look_name(id: String) -> String:
	var s := set_by_id(id)
	return str(s["name"]) if not s.is_empty() else "Kiez"


## Start-Look (Set „kiez").
static func default_equipped() -> Dictionary:
	var s := set_by_id("kiez")
	var out: Dictionary = {}
	var pieces: Dictionary = s["pieces"]
	for slot in SLOTS:
		out[slot] = str(pieces[slot])
	return out


## Stücke, die jeder besitzt: alle „Ohne"-Stücke + das Start-Set.
static func default_owned() -> Array[String]:
	var out: Array[String] = []
	for p in PIECES:
		if is_none(str(p["id"])):
			out.append(str(p["id"]))
	var s := set_by_id("kiez")
	var pieces: Dictionary = s["pieces"]
	for slot in SLOTS:
		var id := str(pieces[slot])
		if not out.has(id):
			out.append(id)
	return out


## Angelegte Stücke vervollständigen (unbekannte/leere Slots -> Start-Look).
static func normalize(equipped: Dictionary) -> Dictionary:
	var fallback := default_equipped()
	var out := {}
	for slot in SLOTS:
		var id := str(equipped.get(slot, ""))
		var p := piece(id)
		if p.is_empty() or str(p["slot"]) != slot:
			id = str(fallback[slot])
		out[slot] = id
	return out


# ------------------------------------------------------------
# Aggregate
# ------------------------------------------------------------

static func warmth(equipped: Dictionary) -> int:
	var sum := 0
	for slot in SLOTS:
		var p := piece(str(equipped.get(slot, "")))
		if not p.is_empty():
			sum += int(p["warmth"])
	return sum


static func is_night(hour: float) -> bool:
	return hour < NIGHT_UNTIL or hour >= NIGHT_FROM


## Wärmebedarf: Winter 9, Herbst 6, Frühling 5, Sommer 2; nachts +2.
static func warmth_needed(season: int, hour: float) -> int:
	var need: int = SEASON_NEED[clampi(season, 0, SEASON_NEED.size() - 1)]
	if is_night(hour):
		need += NIGHT_NEED
	return need


static func cold_stress(equipped: Dictionary, season: int, hour: float) -> float:
	return clampf(float(warmth_needed(season, hour) - warmth(equipped)) / COLD_SPAN, 0.0, 1.0)


static func mobility(equipped: Dictionary) -> float:
	var f := 1.0
	for slot in SLOTS:
		var p := piece(str(equipped.get(slot, "")))
		if not p.is_empty():
			f *= float(p["mobility"])
	return clampf(f, MOBILITY_MIN, MOBILITY_MAX)


## Nahkampfschutz: 1 - Π(1 - a_i), gedeckelt (Klamotten halten keine Kugeln auf).
static func armor(equipped: Dictionary) -> float:
	var keep := 1.0
	for slot in SLOTS:
		var p := piece(str(equipped.get(slot, "")))
		if not p.is_empty():
			keep *= 1.0 - float(p["armor"])
	return minf(ARMOR_MAX, 1.0 - keep)


## Id des Sets, dessen Stücke vollständig getragen werden (sonst "").
static func active_set(equipped: Dictionary) -> String:
	for s in SETS:
		var pieces: Dictionary = s["pieces"]
		var all := true
		for slot in SLOTS:
			if str(equipped.get(slot, "")) != str(pieces[slot]):
				all = false
				break
		if all:
			return str(s["id"])
	return ""


## Set-Bonus: {"set", "conspicuous", "conceal", "price"}.
static func set_bonus(equipped: Dictionary) -> Dictionary:
	var s := active_set(equipped)
	var out := {"set": s, "conspicuous": 0.0, "conceal": 0.0, "price": 1.0}
	if s == "kiez" or s == "business":
		out["conspicuous"] = -SET_CONSPICUOUS
	elif s == "tarnung":
		out["conceal"] = SET_CONCEAL
	if s == "business":
		out["price"] = BUSINESS_PRICE
	return out


static func conspicuous(equipped: Dictionary) -> float:
	var sum := 0.0
	for slot in SLOTS:
		var p := piece(str(equipped.get(slot, "")))
		if not p.is_empty():
			sum += float(p["conspicuous"])
	var bonus := set_bonus(equipped)
	return clampf(sum + float(bonus["conspicuous"]), 0.0, 1.0)


static func conceal(equipped: Dictionary) -> float:
	var keep := 1.0
	for slot in SLOTS:
		var p := piece(str(equipped.get(slot, "")))
		if not p.is_empty():
			keep *= 1.0 - float(p["conceal"])
	var bonus := set_bonus(equipped)
	return clampf(1.0 - keep + float(bonus["conceal"]), 0.0, CONCEAL_MAX)


## Preis-Faktor in Läden (Business-Look: -5 %).
static func price_factor(equipped: Dictionary) -> float:
	var bonus := set_bonus(equipped)
	return float(bonus["price"])


static func carry_bonus(equipped: Dictionary) -> int:
	var sum := 0
	for slot in SLOTS:
		var p := piece(str(equipped.get(slot, "")))
		if not p.is_empty():
			sum += int(p.get("carry", 0))
	return sum


## Anteil je Stil-Tag (nur getragene Stücke, „Ohne" zählt nicht).
static func style_vector(equipped: Dictionary) -> Dictionary:
	var counts := {}
	var total := 0
	for slot in SLOTS:
		var p := piece(str(equipped.get(slot, "")))
		if p.is_empty() or is_none(str(p["id"])):
			continue
		var st := str(p["style"])
		counts[st] = int(counts.get(st, 0)) + 1
		total += 1
	var out := {}
	if total == 0:
		return out
	for st in counts.keys():
		out[st] = float(counts[st]) / float(total)
	return out


## Dominanter Stil (Gleichstand -> "zivil").
static func dominant_style(equipped: Dictionary) -> String:
	var vec := style_vector(equipped)
	if vec.is_empty():
		return "zivil"
	var best := ""
	var best_share := 0.0
	var ties := 0
	for st in STYLES:
		var share := float(vec.get(st, 0.0))
		if share > best_share + 0.0001:
			best = st
			best_share = share
			ties = 1
		elif share > 0.0 and absf(share - best_share) <= 0.0001:
			ties += 1
	if ties > 1:
		return "zivil"
	return best


## Look-Signatur: Stück-IDs in Slot-Reihenfolge (Kern der Täterbeschreibung).
static func look_signature(equipped: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for slot in SLOTS:
		out.append(str(equipped.get(slot, "")))
	return out


# ------------------------------------------------------------
# Migration + Materialien
# ------------------------------------------------------------

## Alter outfit_id (Phase 27) -> {"set": String, "tint": Color}.
## Bekannte Set-IDs bleiben Sets (ohne Farbton); "" und unbekannt -> Kiez.
static func migrate_legacy(outfit_id: String) -> Dictionary:
	var id := outfit_id
	if not set_by_id(id).is_empty():
		return {"set": id, "tint": Color(0, 0, 0, 0)}
	if not LEGACY_SETS.has(id):
		id = ""
	var set_id := str(LEGACY_SETS.get(id, "kiez"))
	var tint := Color(0, 0, 0, 0)
	var o := OutfitLib.outfit_by_id(id)
	if not o.is_empty():
		tint = o["color"]
	return {"set": set_id, "tint": tint}


## Farbe eines Stücks (tint mit Alpha > 0.5 überschreibt das Oberteil).
static func color_for(piece_id: String, tint: Color = Color(0, 0, 0, 0)) -> Color:
	if tint.a > 0.5:
		return tint
	var p := piece(piece_id)
	if p.is_empty():
		return SKIN_COLOR
	var c: Color = p["color"]
	return c


## Geteiltes Material für eine Farbe (Cache über key).
static func material_for_color(color: Color, key: String) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.8
	_mats[key] = m
	return m


## Geteiltes Material eines Stücks (für das prozedurale Rig + Aufsätze).
static func material_for(piece_id: String, tint: Color = Color(0, 0, 0, 0)) -> StandardMaterial3D:
	var c := color_for(piece_id, tint)
	return material_for_color(c, "%s#%s" % [piece_id, c.to_html()])
