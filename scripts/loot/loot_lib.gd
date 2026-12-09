class_name LootLib
extends RefCounted
## ============================================================
## LootLib — Item-Katalog, Rucksäcke, Container und Loot-Tabellen (Phase 73)
## ------------------------------------------------------------
## Reine Daten/Mathe (kein Node, kein VRAM). Eine Wahrheit für
## GridInventory, Game, LootSystem, LootContainer/LootCrate, LootMenu
## und den Test (docs/PHASE73_LOOT_RESEARCH.md).
##
## DESIGN (Recherche: DayZ / Tarkov / ARC Raiders / Extractioncraft):
##  * Jedes Item hat eine feste Größe in Raster-Zellen (w × h), eine
##    Stapelgröße und eine Suchzeit. 90°-Rotation ist erlaubt.
##  * Container = eigener Typ × Ort. Jeder Typ hat eine eigene
##    Loot-Tabelle (unabhängige Würfe aus einem gewichteten Pool),
##    der Ort liefert Zusatz-Einträge, das Tier erhöht Seltenes.
##  * Leichen-Beute wird EINMAL bei Tod gewürfelt (LootLib.roll_corpse)
##    und am NPC gespeichert — nicht bei jedem Öffnen neu.
##  * Zerstörte Kisten geben ihren Inhalt frei (LootSystem.spill).
## ============================================================

const ICON_DIR := "res://assets/ui/loot_icons/"
const MODEL_DIR := "res://assets/models/loot/"

## Taschen-Raster (immer vorhanden). 6 × 4 = 24 Zellen — das Start-Inventar
## (19 Zellen, siehe Game._ready) passt hinein; die Traglast (12 Stück
## Waren) ist die zweite, unabhängige Grenze.
const POCKET_COLS := 6
const POCKET_ROWS := 4

## Datentabellen liegen in LootTables (reine Konstanten, 204 Zeilen) und
## werden hier nur weitergereicht — bestehende Aufrufer (LootLib.CONTAINERS,
## LootLib.CATS, LootLib.UI_ICONS …) funktionieren unverändert.
const CATS: Dictionary = LootTables.CATS
const ITEMS: Array[Dictionary] = LootTables.ITEMS
const BACKPACKS: Dictionary = LootTables.BACKPACKS
const CONTAINERS: Dictionary = LootTables.CONTAINERS
const TABLES: Dictionary = LootTables.TABLES
const LOC_EXTRA: Dictionary = LootTables.LOC_EXTRA
const CORPSE: Dictionary = LootTables.CORPSE
const DESTRUCTION: Dictionary = LootTables.DESTRUCTION
const UI_ICONS: Array[String] = LootTables.UI_ICONS

static var _by_id: Dictionary = {}
static var _icon_cache: Dictionary = {}


static func _index() -> Dictionary:
	if _by_id.is_empty():
		for it in ITEMS:
			_by_id[str(it["id"])] = it
	return _by_id


static func def(id: String) -> Dictionary:
	return _index().get(id, {})


static func is_item(id: String) -> bool:
	return _index().has(id)


static func item_ids() -> Array[String]:
	var out: Array[String] = []
	for it in ITEMS:
		out.append(str(it["id"]))
	return out


static func name_of(id: String) -> String:
	var d := def(id)
	return str(d.get("name", id))


static func cat_of(id: String) -> String:
	return str(def(id).get("cat", "teil"))


static func cat_color(cat: String) -> Color:
	var c: Dictionary = CATS.get(cat, {})
	return c.get("color", Color(0.8, 0.8, 0.8))


static func size_of(id: String) -> Vector2i:
	var d := def(id)
	return Vector2i(int(d.get("w", 1)), int(d.get("h", 1)))


static func stack_of(id: String) -> int:
	return int(def(id).get("stack", 1))


static func search_time(id: String) -> float:
	return float(def(id).get("search", 0.5))


static func describe(id: String) -> String:
	return str(def(id).get("desc", ""))


## Gewicht in Traglast-Stück: nur Waren (GoodsLib) wiegen etwas.
static func units_of(id: String) -> int:
	return 1 if GoodsLib.is_good(id) else 0


## Marktwert (nur Waren), sonst 0.
static func value_of(id: String) -> int:
	return int(GoodsLib.base_price(id)) if GoodsLib.is_good(id) else 0


static func is_backpack(id: String) -> bool:
	return BACKPACKS.has(id)


static func backpack(id: String) -> Dictionary:
	return BACKPACKS.get(id, {"name": "", "cols": 0, "rows": 0, "carry": 0})


static func backpack_carry(id: String) -> int:
	return int(backpack(id)["carry"])


## Waffen-Item -> AmmuLib-ID ("weapon_pistol" -> "pistol").
static func weapon_id(item_id: String) -> String:
	return item_id.trim_prefix("weapon_") if item_id.begins_with("weapon_") else ""


static func is_weapon(id: String) -> bool:
	return weapon_id(id) != ""


static func container(ctype: String) -> Dictionary:
	return CONTAINERS.get(ctype, CONTAINERS["crate"])


static func container_name(ctype: String) -> String:
	return str(container(ctype)["name"])


## POI-Typ -> Orts-Schlüssel (LOC_EXTRA) für die Beute der Innenräume.
static func loc_for_type(type: int) -> String:
	match type:
		BerlinPOI.Type.POLIZEI: return "polizei"
		BerlinPOI.Type.KRANKENHAUS: return "klinik"
		BerlinPOI.Type.APOTHEKE: return "apotheke"
		BerlinPOI.Type.SPAETI, BerlinPOI.Type.SUPERMARKT, BerlinPOI.Type.KLAMOTTEN: return "laden"
		BerlinPOI.Type.DOENER: return "gastro"
		BerlinPOI.Type.LAGERHALLE: return "lager"
		BerlinPOI.Type.TANKSTELLE: return "tankstelle"
		BerlinPOI.Type.SCHROTTHANDEL, BerlinPOI.Type.WERKSTATT: return "schrott"
		BerlinPOI.Type.WAFFENLADEN: return "waffen"
		BerlinPOI.Type.IMMOBILIEN: return "altbau"
		BerlinPOI.Type.BAHNHOF, BerlinPOI.Type.UBAHNHOF, BerlinPOI.Type.FLUGHAFEN: return "bahnhof"
		BerlinPOI.Type.REEDEREI, BerlinPOI.Type.FLUGPLATZ: return "industrie"
	return "buero"


## Beute-Stufe je POI-Typ (2 = mehr Würfe, seltene Stücke wahrscheinlicher).
static func tier_for_type(type: int) -> int:
	match type:
		BerlinPOI.Type.POLIZEI, BerlinPOI.Type.WAFFENLADEN, BerlinPOI.Type.FLUGHAFEN: return 2
		BerlinPOI.Type.LAGERHALLE, BerlinPOI.Type.SCHROTTHANDEL: return 2
	return 1


static func icon_of(id: String) -> String:
	return id


## Icon-Textur (weiße Glyphe, im UI eingefärbt). null, wenn nicht importiert.
static func icon_tex(id: String) -> Texture2D:
	if _icon_cache.has(id):
		return _icon_cache[id] as Texture2D
	var path := ICON_DIR + icon_of(id) + ".webp"
	var t := load(path) as Texture2D
	if t == null and FileAccess.file_exists(path):
		# Ohne Import (Export ohne .import) direkt aus der Datei laden.
		var img := Image.load_from_file(path)
		if img != null and not img.is_empty():
			t = ImageTexture.create_from_image(img)
	_icon_cache[id] = t
	return t


## IDs nach Fläche absteigend, dann alphabetisch (deterministisches Packen).
static func sorted_ids(counts: Dictionary) -> Array[String]:
	var ids: Array[String] = []
	for id in counts:
		if int(counts[id]) > 0 and is_item(str(id)):
			ids.append(str(id))
	ids.sort_custom(func(a: String, b: String) -> bool:
		var sa := size_of(a)
		var sb := size_of(b)
		var aa := sa.x * sa.y
		var ab := sb.x * sb.y
		if aa != ab:
			return aa > ab
		return a < b)
	return ids


## Benötigte Zellenzahl für Stückzahlen (ohne Layout — nur Fläche).
static func area_for(counts: Dictionary) -> int:
	var n := 0
	for id in counts:
		var c := int(counts[id])
		if c <= 0 or not is_item(str(id)):
			continue
		var s := size_of(str(id))
		n += int(ceil(float(c) / float(stack_of(str(id))))) * s.x * s.y
	return n


## Würfe aus einem gewichteten Pool. Seltenes (Gewicht ≤ 2) steigt mit dem Tier.
static func roll_pool(pool: Array, rolls: int, rng: RandomNumberGenerator, tier: int = 1) -> Dictionary:
	var out: Dictionary = {}
	if pool.is_empty() or rolls <= 0:
		return out
	var weights: Array[float] = []
	var total := 0.0
	for e in pool:
		var w := float(e[1])
		if w <= 2.0:
			w *= 1.0 + 0.5 * float(maxi(tier - 1, 0))
		weights.append(w)
		total += w
	for _i in rolls:
		var pick := rng.randf() * total
		var acc := 0.0
		var idx := pool.size() - 1
		for i in pool.size():
			acc += weights[i]
			if pick <= acc:
				idx = i
				break
		var e: Array = pool[idx]
		var n := rng.randi_range(int(e[2]), int(e[3]))
		if n > 0:
			var id := str(e[0])
			out[id] = int(out.get(id, 0)) + n
	return out


## Container-Inhalt würfeln: Typ-Tabelle + Orts-Zusätze, Tier skaliert Würfe.
static func roll_container(ctype: String, loc: String, rng: RandomNumberGenerator, tier: int = 1) -> Dictionary:
	var t: Dictionary = TABLES.get(ctype, TABLES["crate"])
	var pool: Array = (t["pool"] as Array).duplicate()
	for e in LOC_EXTRA.get(loc, []):
		if str(e[0]) == "" or str(e[0]) == ctype:
			pool.append([e[1], e[2], e[3], e[4]])
	var r: Vector2i = t["rolls"]
	var rolls := rng.randi_range(r.x, r.y)
	if tier > 1:
		rolls = int(ceil(float(rolls) * (1.0 + 0.25 * float(tier - 1))))
	return roll_pool(pool, rolls, rng, tier)


static func roll_corpse(kind: String, rng: RandomNumberGenerator) -> Dictionary:
	var t: Dictionary = CORPSE.get(kind, CORPSE["civ"])
	var r: Vector2i = t["rolls"]
	return roll_pool(t["pool"], rng.randi_range(r.x, r.y), rng, 1)


static func roll_destruction(kind: String, rng: RandomNumberGenerator) -> Dictionary:
	var t: Dictionary = DESTRUCTION.get(kind, DESTRUCTION["crate"])
	var r: Vector2i = t["rolls"]
	return roll_pool(t["pool"], rng.randi_range(r.x, r.y), rng, 1)


## Fehlende Asset-Dateien (Icons je Item, Modelle je Container) — für den Test.
static func missing_assets() -> Array[String]:
	var out: Array[String] = []
	for id in item_ids():
		if not FileAccess.file_exists(ICON_DIR + icon_of(id) + ".webp"):
			out.append("icon:" + id)
	for id in UI_ICONS:
		if not FileAccess.file_exists(ICON_DIR + id + ".webp"):
			out.append("icon:" + id)
	for ctype in CONTAINERS:
		var m := str(CONTAINERS[ctype]["model"])
		if m != "" and not FileAccess.file_exists(MODEL_DIR + m + ".glb"):
			out.append("model:" + m)
	return out


## Alle Tabellen-IDs sind bekannte Items (Validator für den Test).
## Pool-Eintrag = [id, Gewicht, min, max]; LOC_EXTRA = [Container-Typ, id,
## Gewicht, min, max] — dort liegt die Item-ID also an Index 1.
static func unknown_table_ids() -> Array[String]:
	var out: Array[String] = []
	var check := func(pool: Array, id_at: int) -> void:
		for e in pool:
			var id := str(e[id_at])
			if not is_item(id) and not out.has(id):
				out.append(id)
	for ctype in TABLES:
		check.call(TABLES[ctype]["pool"], 0)
	for loc in LOC_EXTRA:
		check.call(LOC_EXTRA[loc], 1)
	for kind in CORPSE:
		check.call(CORPSE[kind]["pool"], 0)
	for kind in DESTRUCTION:
		check.call(DESTRUCTION[kind]["pool"], 0)
	return out


## Container-Typen in den Orts-Zusätzen, die es nicht gibt (Validator).
## "" = gilt für alle Containertypen.
static func unknown_loc_types() -> Array[String]:
	var out: Array[String] = []
	for loc in LOC_EXTRA:
		for e in LOC_EXTRA[loc]:
			var ctype := str(e[0])
			if ctype != "" and not CONTAINERS.has(ctype) and not out.has(ctype):
				out.append(ctype)
	return out
