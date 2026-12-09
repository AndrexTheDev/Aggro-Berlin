class_name LootTables
extends RefCounted
## ============================================================
## LootTables — reine Datentabellen des Loot-Systems
## ------------------------------------------------------------
## Aus LootLib ausgelagert (2026-12-07, Audit „Monolith“): Kategorien,
## Items, Rucksäcke, Container, Loot-Tabellen, Fundort-Zusätze, Leichen-
## und Zerstörungs-Pools sowie UI-Icons. LootLib reicht sie als const
## weiter, damit Aufrufer (LootLib.CONTAINERS usw.) unverändert bleiben.
## ============================================================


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
	{"id": "schnaps", "name": "Schnapsflasche", "cat": "nahrung", "w": 1, "h": 2, "stack": 3, "search": 0.4, "desc": "Hochprozentig. Brennt wie Zunder — [T] gießt eine Spur."},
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
		["copper", 4, 1, 1], ["cell", 3, 1, 2], ["chain", 2, 1, 1], ["schnaps", 2, 1, 1]]},
	"pallet": {"rolls": Vector2i(2, 4), "pool": [
		["scrap_metal", 10, 2, 4], ["barrel_scrap", 4, 1, 1], ["copper", 5, 1, 2], ["car_parts", 2, 1, 1],
		["chain", 3, 1, 1], ["gear", 3, 1, 2], ["canned_food", 2, 1, 2]]},
	"shelf": {"rolls": Vector2i(2, 5), "pool": [
		["canned_food", 8, 1, 3], ["chocolate", 6, 1, 2], ["cigarettes", 4, 1, 2], ["bandage", 3, 1, 1],
		["painkiller", 2, 1, 1], ["electronics", 4, 1, 2], ["cell", 4, 1, 2], ["lens", 2, 1, 1],
		["copper", 3, 1, 2], ["meds", 1.5, 1, 1], ["bp_sport", 1, 1, 1], ["schnaps", 3, 1, 1]]},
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
	"gastro": [["fridge", "canned_food", 8, 1, 3], ["shelf", "chocolate", 4, 1, 2], ["cabinet", "cash", 3, 10, 60],
		["shelf", "schnaps", 5, 1, 2]],
	"lager": [["crate", "scrap_metal", 4, 1, 3], ["crate", "copper", 4, 1, 2], ["crate", "car_parts", 3, 1, 1],
		["pallet", "copper", 4, 1, 2], ["pallet", "car_parts", 3, 1, 1], ["shelf", "electronics", 3, 1, 2],
		["barrel", "fuel_tank", 4, 1, 1]],
	"tankstelle": [["shelf", "cigarettes", 6, 1, 3], ["shelf", "chocolate", 4, 1, 2], ["barrel", "fuel_tank", 10, 1, 1],
		["shelf", "schnaps", 4, 1, 1],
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
