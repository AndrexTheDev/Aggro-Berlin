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

## Kategorien (Farbe = Item-Rahmen im Raster).
const CATS: Dictionary = {
	"teil": {"name": "Werkbank-Teil", "color": Color(0.62, 0.74, 0.9)},
	"ware": {"name": "Hehler-Ware", "color": Color(0.96, 0.76, 0.3)},
	"medizin": {"name": "Medizin", "color": Color(0.95, 0.45, 0.45)},
	"nahrung": {"name": "Nahrung", "color": Color(0.6, 0.85, 0.5)},
	"munition": {"name": "Munition", "color": Color(0.9, 0.6, 0.25)},
	"schutz": {"name": "Schutz", "color": Color(0.55, 0.65, 0.75)},
	"waffe": {"name": "Waffe", "color": Color(0.85, 0.4, 0.55)},
	"rucksack": {"name": "Rucksack", "color": Color(0.7, 0.6, 0.9)},
	"geld": {"name": "Bargeld", "color": Color(0.5, 0.95, 0.6)},
}

## Item-Katalog. w/h = Zellen, stack = Stapelgröße, search = Suchzeit (s).
## Die 9 Werkbank-Komponenten (ModuleLibrary.COMPONENTS) und die 7 Waren
## (GoodsLib.GOODS) behalten ihre IDs — Game.components bleibt die
## Stückzahl-Wahrheit, das Raster ist die räumliche Schicht darüber.
const ITEMS: Array[Dictionary] = [
	# --- Werkbank-Teile (9 Komponenten) ---
	{"id": "scrap_metal", "name": "Schrott", "cat": "teil", "w": 1, "h": 1, "stack": 10, "search": 0.35, "desc": "Rohstoff für fast jedes Modul."},
	{"id": "spring", "name": "Feder", "cat": "teil", "w": 1, "h": 1, "stack": 10, "search": 0.4, "desc": "Rückstoß, Verschluss, Aufzug."},
	{"id": "gear", "name": "Zahnrad", "cat": "teil", "w": 1, "h": 1, "stack": 10, "search": 0.4, "desc": "Getriebe und Mechanik."},
	{"id": "electronics", "name": "Elektronik", "cat": "teil", "w": 1, "h": 1, "stack": 10, "search": 0.5, "desc": "Platinen, Kabel, Sensoren."},
	{"id": "fuel_tank", "name": "Benzinkanister", "cat": "teil", "w": 2, "h": 1, "stack": 1, "search": 0.6, "desc": "Treibstoff für den Flammenwerfer-Aufsatz."},
	{"id": "chain", "name": "Kette", "cat": "teil", "w": 1, "h": 2, "stack": 5, "search": 0.5, "desc": "Kettensägen-Aufsatz."},
	{"id": "barrel_scrap", "name": "Rohr / Fass", "cat": "teil", "w": 2, "h": 2, "stack": 1, "search": 0.6, "desc": "Lauf, Rohr, Schweres Gerät."},
	{"id": "lens", "name": "Linse", "cat": "teil", "w": 1, "h": 1, "stack": 5, "search": 0.7, "desc": "Optik und Zielhilfe."},
	{"id": "cell", "name": "Batteriezelle", "cat": "teil", "w": 1, "h": 1, "stack": 10, "search": 0.5, "desc": "Strom für den Gravitations-Aufsatz."},
	# --- Hehler-Waren (ohne Komponenten-Status) ---
	{"id": "copper", "name": "Kupferkabel", "cat": "ware", "w": 1, "h": 1, "stack": 10, "search": 0.45, "desc": "Hehler zahlen gut dafür."},
	{"id": "car_parts", "name": "Kfz-Teile", "cat": "ware", "w": 2, "h": 2, "stack": 1, "search": 0.8, "desc": "Sammlerstücke vom Schrottplatz."},
	{"id": "cigarettes", "name": "Zigaretten", "cat": "ware", "w": 1, "h": 1, "stack": 5, "search": 0.4, "desc": "Unversteuert, immer gefragt."},
	{"id": "meds", "name": "Apothekenware", "cat": "ware", "w": 1, "h": 1, "stack": 5, "search": 0.6, "desc": "Rezeptpflichtig, heiß begehrt."},
	{"id": "jewelry", "name": "Juwelen", "cat": "ware", "w": 1, "h": 1, "stack": 1, "search": 1.4, "desc": "Sehr wertvoll, sehr heiß."},
	# --- Verbrauchsgüter ---
	{"id": "bandage", "name": "Verbandszeug", "cat": "medizin", "w": 1, "h": 1, "stack": 5, "search": 0.35, "desc": "Stillt Blutungen."},
	{"id": "painkiller", "name": "Schmerzmittel", "cat": "medizin", "w": 1, "h": 1, "stack": 5, "search": 0.4, "desc": "Verletzungen wirken schwächer."},
	{"id": "canned_food", "name": "Konserve", "cat": "nahrung", "w": 1, "h": 1, "stack": 3, "search": 0.35, "desc": "Macht satt: +20 HP."},
	{"id": "chocolate", "name": "Schokolade", "cat": "nahrung", "w": 1, "h": 1, "stack": 3, "search": 0.3, "desc": "Schneller Zucker: +10 HP."},
	{"id": "ammo_pack", "name": "Munitionspack", "cat": "munition", "w": 1, "h": 1, "stack": 5, "search": 0.5, "desc": "Füllt das Magazin der aktuellen Waffe."},
	{"id": "armor_vest", "name": "Schutzweste", "cat": "schutz", "w": 2, "h": 3, "stack": 1, "search": 1.0, "desc": "Rüstung auf 100 Punkte."},
	# --- Waffen (AmmuLib-IDs über weapon_id) ---
	{"id": "weapon_pistol", "name": "Pistole 9mm", "cat": "waffe", "w": 2, "h": 1, "stack": 1, "search": 1.2, "desc": "Handfeuerwaffe."},
	{"id": "weapon_mp", "name": "MP5 Maschinenpistole", "cat": "waffe", "w": 3, "h": 2, "stack": 1, "search": 1.5, "desc": "Dauerfeuer auf kurze Distanz."},
	{"id": "weapon_pump", "name": "Pumpgun", "cat": "waffe", "w": 4, "h": 1, "stack": 1, "search": 1.5, "desc": "Ein Schuss, ein Argument."},
	{"id": "weapon_ak", "name": "AK Sturmgewehr", "cat": "waffe", "w": 4, "h": 2, "stack": 1, "search": 1.8, "desc": "Das gute alte Sturmgewehr."},
	# --- Rucksäcke (im Rucksack-Slot: eigenes Raster) ---
	{"id": "bp_sport", "name": "Sportbeutel", "cat": "rucksack", "w": 2, "h": 2, "stack": 1, "search": 0.9, "desc": "Kleines Zusatzraster (3 × 2)."},
	{"id": "bp_kiez", "name": "Kiez-Rucksack", "cat": "rucksack", "w": 2, "h": 2, "stack": 1, "search": 1.1, "desc": "Solides Zusatzraster (4 × 3), +2 Traglast."},
	{"id": "bp_trek", "name": "Trekking-Rucksack", "cat": "rucksack", "w": 3, "h": 3, "stack": 1, "search": 1.4, "desc": "Großes Zusatzraster (5 × 4), +4 Traglast."},
	# --- Bargeld (wird beim Nehmen sofort zu Game.money) ---
	{"id": "cash", "name": "Bargeld", "cat": "geld", "w": 1, "h": 1, "stack": 9999, "search": 0.25, "desc": "Wird direkt aufs Konto gebucht."},
]

## Rucksäcke: eigenes Raster + Traglast-Bonus (Stück).
const BACKPACKS: Dictionary = {
	"bp_sport": {"name": "Sportbeutel", "cols": 3, "rows": 2, "carry": 0},
	"bp_kiez": {"name": "Kiez-Rucksack", "cols": 4, "rows": 3, "carry": 2},
	"bp_trek": {"name": "Trekking-Rucksack", "cols": 5, "rows": 4, "carry": 4},
}

## Container-Typen. model = GLB in assets/models/loot ("" = prozedurale Box),
## w = Zielbreite des Modells, hit = Collider, solid = zerstörbar (LootCrate).
const CONTAINERS: Dictionary = {
	"crate": {"name": "Holzkiste", "cols": 5, "rows": 4, "model": "prop_crate_wood", "w": 0.95, "hit": Vector3(0.95, 0.95, 0.95), "mat": "wood", "solid": true, "search": 0.5},
	"crate_small": {"name": "Kiste", "cols": 3, "rows": 3, "model": "prop_crate_small", "w": 0.65, "hit": Vector3(0.65, 0.65, 0.65), "mat": "wood", "solid": true, "search": 0.4},
	"barrel": {"name": "Fass", "cols": 3, "rows": 3, "model": "prop_barrel_large", "w": 0.6, "hit": Vector3(0.6, 0.67, 0.6), "mat": "rust", "solid": true, "search": 0.5},
	"pallet": {"name": "Palette", "cols": 5, "rows": 4, "model": "pb_Pallet_Small", "w": 1.2, "hit": Vector3(1.2, 0.3, 1.2), "mat": "wood", "solid": true, "search": 0.5},
	"shelf": {"name": "Regal", "cols": 6, "rows": 4, "model": "dng_shelf_large", "w": 1.6, "hit": Vector3(1.6, 0.36, 0.4), "mat": "wood", "solid": false, "search": 0.6},
	"cabinet": {"name": "Schrank", "cols": 4, "rows": 4, "model": "fb_cabinet_medium", "w": 1.2, "hit": Vector3(1.2, 0.6, 0.6), "mat": "wood", "solid": false, "search": 0.6},
	"locker": {"name": "Spind", "cols": 3, "rows": 6, "model": "", "w": 0.6, "hit": Vector3(0.6, 1.8, 0.5), "mat": "metal", "solid": false, "search": 0.7},
	"fridge": {"name": "Kühlschrank", "cols": 4, "rows": 6, "model": "", "w": 0.7, "hit": Vector3(0.7, 1.8, 0.7), "mat": "poi_white", "solid": false, "search": 0.6},
	"toolbox": {"name": "Werkzeugkiste", "cols": 4, "rows": 2, "model": "pb_Box_B", "w": 0.6, "hit": Vector3(0.6, 0.4, 0.41), "mat": "rust", "solid": false, "search": 0.4},
	"dumpster": {"name": "Müllcontainer", "cols": 6, "rows": 4, "model": "prop_trash_dumpster", "w": 1.8, "hit": Vector3(1.8, 1.01, 1.12), "mat": "rust", "solid": false, "search": 0.8},
	"safe": {"name": "Tresor", "cols": 3, "rows": 3, "model": "", "w": 0.7, "hit": Vector3(0.7, 0.9, 0.7), "mat": "gunmetal", "solid": false, "search": 1.6},
	"medbox": {"name": "Sanitätskasten", "cols": 3, "rows": 2, "model": "", "w": 0.6, "hit": Vector3(0.6, 0.5, 0.35), "mat": "poi_white", "solid": false, "search": 0.4},
	# Beutel: 6 × 6 — muss den Inhalt einer Kiste (5 × 4) plus Zerstörungs-
	# Bonus fassen, sonst ginge Beute beim Aufreißen verloren.
	"bag": {"name": "Beutel", "cols": 6, "rows": 6, "model": "prop_hex_sack", "w": 0.6, "hit": Vector3(0.6, 0.37, 0.9), "mat": "wood", "solid": false, "search": 0.2},
	"corpse": {"name": "Leiche", "cols": 5, "rows": 4, "model": "", "w": 0.0, "hit": Vector3(1.4, 0.8, 1.4), "mat": "skin", "solid": false, "search": 0.5},
}

## Loot-Tabellen je Container-Typ: rolls = [min, max] unabhängige Würfe,
## pool = [id, Gewicht, min, max].
const TABLES: Dictionary = {
	"crate": {"rolls": Vector2i(2, 4), "pool": [
		["scrap_metal", 10, 1, 3], ["spring", 5, 1, 2], ["gear", 5, 1, 2], ["chain", 3, 1, 1],
		["barrel_scrap", 3, 1, 1], ["copper", 4, 1, 2], ["electronics", 3, 1, 1], ["fuel_tank", 2, 1, 1],
		["lens", 1, 1, 1], ["cell", 3, 1, 2], ["bandage", 2, 1, 1], ["canned_food", 3, 1, 2],
		["chocolate", 3, 1, 2], ["cigarettes", 2, 1, 1], ["bp_sport", 1, 1, 1], ["bp_kiez", 0.5, 1, 1],
		["cash", 3, 5, 40], ["weapon_pistol", 0.4, 1, 1]]},
	"crate_small": {"rolls": Vector2i(1, 2), "pool": [
		["scrap_metal", 8, 1, 2], ["spring", 5, 1, 1], ["gear", 5, 1, 1], ["cell", 4, 1, 2],
		["copper", 4, 1, 1], ["electronics", 3, 1, 1], ["bandage", 3, 1, 1], ["chocolate", 4, 1, 1],
		["canned_food", 3, 1, 1], ["cash", 3, 5, 25], ["lens", 1.5, 1, 1], ["cigarettes", 2, 1, 1]]},
	"barrel": {"rolls": Vector2i(1, 3), "pool": [
		["fuel_tank", 6, 1, 1], ["barrel_scrap", 6, 1, 1], ["scrap_metal", 8, 1, 2],
		["copper", 4, 1, 1], ["cell", 3, 1, 2], ["chain", 2, 1, 1]]},
	"pallet": {"rolls": Vector2i(2, 4), "pool": [
		["scrap_metal", 10, 2, 4], ["barrel_scrap", 4, 1, 1], ["copper", 5, 1, 2], ["car_parts", 2, 1, 1],
		["chain", 3, 1, 1], ["gear", 3, 1, 2], ["canned_food", 2, 1, 2]]},
	"shelf": {"rolls": Vector2i(2, 5), "pool": [
		["canned_food", 8, 1, 3], ["chocolate", 6, 1, 2], ["cigarettes", 4, 1, 2], ["bandage", 3, 1, 1],
		["painkiller", 2, 1, 1], ["electronics", 4, 1, 2], ["cell", 4, 1, 2], ["lens", 2, 1, 1],
		["copper", 3, 1, 2], ["meds", 1.5, 1, 1], ["bp_sport", 1, 1, 1]]},
	"cabinet": {"rolls": Vector2i(1, 3), "pool": [
		["bandage", 5, 1, 1], ["painkiller", 4, 1, 1], ["electronics", 5, 1, 2], ["lens", 3, 1, 1],
		["cell", 4, 1, 2], ["cigarettes", 3, 1, 1], ["cash", 3, 10, 60], ["jewelry", 0.6, 1, 1],
		["meds", 2, 1, 1], ["chocolate", 3, 1, 2]]},
	"locker": {"rolls": Vector2i(1, 3), "pool": [
		["bandage", 4, 1, 1], ["painkiller", 2, 1, 1], ["ammo_pack", 5, 1, 2], ["armor_vest", 1.2, 1, 1],
		["cash", 4, 10, 80], ["cigarettes", 3, 1, 1], ["chocolate", 3, 1, 1], ["weapon_pistol", 1.5, 1, 1],
		["bp_kiez", 1, 1, 1], ["bp_trek", 0.3, 1, 1], ["canned_food", 2, 1, 1], ["cell", 2, 1, 2]]},
	"fridge": {"rolls": Vector2i(2, 3), "pool": [
		["canned_food", 10, 1, 3], ["chocolate", 8, 1, 2], ["meds", 1, 1, 1]]},
	"toolbox": {"rolls": Vector2i(2, 3), "pool": [
		["spring", 8, 1, 3], ["gear", 8, 1, 3], ["chain", 5, 1, 2], ["lens", 3, 1, 1],
		["electronics", 5, 1, 2], ["cell", 5, 1, 2], ["barrel_scrap", 3, 1, 1], ["scrap_metal", 6, 1, 3],
		["fuel_tank", 2, 1, 1]]},
	"dumpster": {"rolls": Vector2i(1, 3), "pool": [
		["scrap_metal", 10, 1, 3], ["copper", 6, 1, 3], ["barrel_scrap", 3, 1, 1], ["chain", 2, 1, 1],
		["canned_food", 3, 1, 1], ["cigarettes", 1, 1, 1], ["cash", 2, 5, 30], ["cell", 2, 1, 2],
		["gear", 2, 1, 1], ["spring", 2, 1, 1], ["bp_sport", 1, 1, 1]]},
	"safe": {"rolls": Vector2i(2, 3), "pool": [
		["cash", 10, 50, 250], ["jewelry", 4, 1, 1], ["electronics", 3, 1, 2], ["cigarettes", 3, 1, 2],
		["meds", 2, 1, 1], ["weapon_pistol", 2, 1, 1]]},
	"medbox": {"rolls": Vector2i(1, 2), "pool": [
		["bandage", 10, 1, 2], ["painkiller", 8, 1, 2], ["meds", 3, 1, 1]]},
	"bag": {"rolls": Vector2i(0, 0), "pool": []},
	"corpse": {"rolls": Vector2i(0, 0), "pool": []},
}

## Orts-Zusätze: [Container-Typ ("" = alle), id, Gewicht, min, max].
const LOC_EXTRA: Dictionary = {
	"polizei": [["locker", "ammo_pack", 8, 1, 3], ["locker", "armor_vest", 3, 1, 1], ["locker", "weapon_pistol", 3, 1, 1],
		["locker", "weapon_mp", 1, 1, 1], ["cabinet", "ammo_pack", 4, 1, 2]],
	"klinik": [["cabinet", "meds", 6, 1, 2], ["cabinet", "bandage", 6, 1, 2], ["cabinet", "painkiller", 6, 1, 2],
		["fridge", "meds", 6, 1, 2]],
	"apotheke": [["shelf", "meds", 8, 1, 3], ["shelf", "painkiller", 6, 1, 2], ["shelf", "bandage", 6, 1, 2],
		["cabinet", "meds", 8, 1, 3], ["cabinet", "painkiller", 6, 1, 2]],
	"laden": [["shelf", "canned_food", 6, 1, 2], ["shelf", "chocolate", 6, 1, 2], ["shelf", "cigarettes", 6, 1, 3],
		["fridge", "canned_food", 6, 1, 3], ["fridge", "chocolate", 6, 1, 2], ["cabinet", "cash", 4, 10, 80]],
	"gastro": [["fridge", "canned_food", 8, 1, 3], ["shelf", "chocolate", 4, 1, 2], ["cabinet", "cash", 3, 10, 60]],
	"lager": [["crate", "scrap_metal", 4, 1, 3], ["crate", "copper", 4, 1, 2], ["crate", "car_parts", 3, 1, 1],
		["pallet", "copper", 4, 1, 2], ["pallet", "car_parts", 3, 1, 1], ["shelf", "electronics", 3, 1, 2],
		["barrel", "fuel_tank", 4, 1, 1]],
	"tankstelle": [["shelf", "cigarettes", 6, 1, 3], ["shelf", "chocolate", 4, 1, 2], ["barrel", "fuel_tank", 10, 1, 1],
		["cabinet", "cash", 5, 20, 120], ["crate", "car_parts", 3, 1, 1]],
	"schrott": [["crate", "scrap_metal", 8, 2, 4], ["crate", "copper", 6, 1, 3], ["crate", "car_parts", 6, 1, 2],
		["pallet", "scrap_metal", 8, 2, 4], ["pallet", "car_parts", 6, 1, 2], ["barrel", "copper", 6, 1, 3],
		["barrel", "barrel_scrap", 4, 1, 1], ["toolbox", "gear", 3, 1, 2], ["toolbox", "chain", 3, 1, 2]],
	"baustelle": [["toolbox", "gear", 4, 1, 2], ["toolbox", "spring", 4, 1, 2], ["toolbox", "chain", 4, 1, 2],
		["crate", "barrel_scrap", 5, 1, 1], ["crate", "scrap_metal", 5, 1, 3]],
	"waffen": [["locker", "ammo_pack", 10, 2, 4], ["locker", "armor_vest", 3, 1, 1], ["locker", "weapon_pistol", 3, 1, 1],
		["locker", "weapon_mp", 2, 1, 1], ["cabinet", "ammo_pack", 8, 1, 3], ["safe", "weapon_pump", 2, 1, 1],
		["safe", "weapon_ak", 1, 1, 1]],
	"altbau": [["cabinet", "jewelry", 0.5, 1, 1], ["cabinet", "cash", 3, 20, 150], ["crate", "bp_kiez", 1, 1, 1]],
	"platte": [["locker", "bp_trek", 0.4, 1, 1], ["cabinet", "cash", 2, 10, 60]],
	"industrie": [["crate", "car_parts", 2, 1, 1], ["crate", "copper", 3, 1, 2], ["pallet", "copper", 3, 1, 2],
		["pallet", "car_parts", 2, 1, 1]],
	"bahnhof": [["locker", "cash", 3, 10, 60], ["locker", "cigarettes", 3, 1, 2], ["shelf", "chocolate", 4, 1, 2]],
	"buero": [["cabinet", "electronics", 4, 1, 2], ["cabinet", "cash", 3, 10, 80]],
}

## Leichen-Beute je NPC-Art (einmal bei Tod gewürfelt).
const CORPSE: Dictionary = {
	"civ": {"rolls": Vector2i(1, 3), "pool": [
		["cash", 8, 5, 60], ["cigarettes", 6, 1, 2], ["chocolate", 5, 1, 1], ["canned_food", 3, 1, 1],
		["bandage", 3, 1, 1], ["spring", 2, 1, 1], ["gear", 2, 1, 1], ["electronics", 2, 1, 1],
		["cell", 2, 1, 2], ["scrap_metal", 3, 1, 2], ["bp_sport", 0.8, 1, 1], ["jewelry", 0.3, 1, 1],
		["weapon_pistol", 0.3, 1, 1]]},
	"cop": {"rolls": Vector2i(2, 3), "pool": [
		["ammo_pack", 10, 1, 3], ["bandage", 5, 1, 1], ["cash", 4, 10, 80], ["painkiller", 2, 1, 1],
		["armor_vest", 1.5, 1, 1], ["weapon_pistol", 3, 1, 1], ["cell", 2, 1, 2], ["electronics", 1, 1, 1],
		["bp_kiez", 0.5, 1, 1], ["weapon_mp", 0.3, 1, 1]]},
	"klan": {"rolls": Vector2i(2, 3), "pool": [
		["scrap_metal", 6, 1, 3], ["spring", 4, 1, 2], ["gear", 4, 1, 2], ["chain", 3, 1, 1],
		["electronics", 4, 1, 2], ["cigarettes", 4, 1, 2], ["cash", 4, 10, 100], ["meds", 2, 1, 1],
		["weapon_pistol", 2, 1, 1], ["weapon_mp", 1, 1, 1], ["bp_kiez", 1, 1, 1], ["barrel_scrap", 2, 1, 1],
		["cell", 2, 1, 2]]},
	"neo": {"rolls": Vector2i(2, 3), "pool": [
		["electronics", 8, 1, 3], ["cell", 6, 1, 2], ["lens", 4, 1, 1], ["cigarettes", 3, 1, 2],
		["cash", 5, 20, 150], ["meds", 3, 1, 1], ["weapon_mp", 1.5, 1, 1], ["weapon_pump", 1, 1, 1],
		["bp_trek", 0.5, 1, 1], ["jewelry", 1, 1, 1], ["ammo_pack", 3, 1, 2]]},
	"links": {"rolls": Vector2i(2, 3), "pool": [
		["meds", 5, 1, 1], ["cigarettes", 5, 1, 2], ["cash", 4, 10, 80], ["bandage", 4, 1, 2],
		["electronics", 3, 1, 1], ["cell", 2, 1, 2], ["scrap_metal", 3, 1, 2], ["canned_food", 3, 1, 1],
		["bp_sport", 1, 1, 1]]},
}

## Bonus-Beute für zerstörte Kisten/Fässer (zusätzlich zum Inhalt).
const DESTRUCTION: Dictionary = {
	"crate": {"rolls": Vector2i(1, 2), "pool": [
		["scrap_metal", 10, 1, 2], ["spring", 3, 1, 1], ["gear", 3, 1, 1], ["copper", 2, 1, 1],
		["cell", 1, 1, 1], ["barrel_scrap", 2, 1, 1]]},
	"barrel": {"rolls": Vector2i(1, 1), "pool": [
		["fuel_tank", 5, 1, 1], ["barrel_scrap", 6, 1, 1], ["scrap_metal", 6, 1, 2], ["copper", 2, 1, 1]]},
	"pallet": {"rolls": Vector2i(1, 2), "pool": [
		["scrap_metal", 10, 1, 3], ["copper", 4, 1, 1], ["barrel_scrap", 2, 1, 1], ["chain", 2, 1, 1]]},
}

## UI-Icons des Loot-Menüs (keine Items).
const UI_ICONS: Array[String] = ["ui_search", "ui_unknown", "ui_rotate", "ui_drop", "ui_trash",
	"ui_use", "ui_bag", "ui_corpse", "ui_cash", "ui_take", "ui_parts"]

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
