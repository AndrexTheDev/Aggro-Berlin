class_name ModuleLibrary
extends RefCounted
## ============================================================
## ModuleLibrary — Prozeduraler Modul-/Rezept-Katalog (Phase 3)
## ------------------------------------------------------------
## PERFORMANCE:
##  * ALLE Module werden EINMALIG als geteilte Resources erzeugt
##    (static var). Waffen referenzieren sie nur -> kein Duplikat im RAM.
##  * Meshes kommen ab Phase 52 aus echten CC0-GLBs (SkinLib: Basisteile
##    = Pistol/SMG/Shotgun/Rifle-Receiver + Kenney-Blaster-Module); der
##    WeaponMeshAssembler montiert nur noch echte Modelle.
##    aus mesh_key. Rezepte sind reine Daten (Dictionary).
##  * Cross-Crafting: Unterlauf-Kettensäge/Flammenwerfer & Gravitations-
##    Manipulator entstehen aus Komponenten verschiedener Domänen.
## ============================================================

const COMPONENTS := ["scrap_metal", "spring", "gear", "electronics", "fuel_tank", "chain", "barrel_scrap", "lens", "cell"]
const COMPONENT_NAMES := {
	"scrap_metal": "Schrottmetall", "spring": "Feder", "gear": "Zahnrad",
	"electronics": "Elektronik", "fuel_tank": "Brennstofftank", "chain": "Kette",
	"barrel_scrap": "Lauf-Rohr", "lens": "Linse", "cell": "Energiezelle",
}

static var _catalog: Dictionary = {}
static var _by_slot: Dictionary = {}


static func _ensure() -> void:
	if not _catalog.is_empty():
		return
	var S := WeaponResource.Slot
	# --- Receiver (Basis-Identität) ---
	_reg(AttachmentModule.make("recv_pistol", "Pistolen-Receiver", S.RECEIVER, "recv_pistol", 0.8, {}, "Kompakte 9mm-Basis.", {"scrap_metal": 2, "spring": 1}))
	_reg(AttachmentModule.make("recv_rifle", "Gewehr-Receiver", S.RECEIVER, "recv_rifle", 1.6,
		{"damage": Vector2(1.4, 0), "fire_rate": Vector2(1.6, 0), "spread": Vector2(0.6, 0)}, "Sturmgewehr-Basis (5.56).", {"scrap_metal": 3, "spring": 1, "gear": 1}))
	_reg(AttachmentModule.make("recv_shotgun", "Schrot-Receiver", S.RECEIVER, "recv_shotgun", 1.8,
		{"damage": Vector2(2.2, 0), "fire_rate": Vector2(0.4, 0), "spread": Vector2(3.0, 0)}, "Schrotflinten-Basis (12/70).", {"scrap_metal": 3, "gear": 1}))
	# --- Läufe ---
	_reg(AttachmentModule.make("barrel_short", "Kurzlauf", S.BARREL, "barrel_short", 0.3,
		{"spread": Vector2(1.2, 0), "damage": Vector2(0.9, 0)}, "Wendig, mehr Streuung.", {"barrel_scrap": 1}))
	_reg(AttachmentModule.make("barrel_long", "Langlauf", S.BARREL, "barrel_long", 0.6,
		{"spread": Vector2(0.6, 0), "damage": Vector2(1.15, 0), "impulse": Vector2(1.2, 0)}, "Präzise, mehr Reichweite.", {"barrel_scrap": 2}))
	_reg(AttachmentModule.make("barrel_heavy", "Schwerlauf", S.BARREL, "barrel_heavy", 0.9,
		{"damage": Vector2(1.3, 0), "fire_rate": Vector2(0.85, 0)}, "Wuchtig, langsamer.", {"barrel_scrap": 2, "scrap_metal": 1}))
	# --- Unterlauf (Cross-Crafting!) ---
	_reg(AttachmentModule.make("under_grip", "Vertikalgriff", S.UNDERBARREL, "under_grip", 0.2,
		{"recoil": Vector2(0.7, 0), "spread": Vector2(0.85, 0)}, "Weniger Rückstoß.", {"scrap_metal": 1}))
	_reg(AttachmentModule.make("under_chainsaw", "Unterlauf-Kettensäge", S.UNDERBARREL, "under_chainsaw", 1.8,
		{"damage": Vector2(1.5, 0), "fire_rate": Vector2(0.8, 0)}, "Cross-Craft: Kette+Zahnrad. Nahkampf-Bonus.", {"chain": 1, "gear": 1, "scrap_metal": 2}))
	var flame := AttachmentModule.make("under_flamethrower", "Unterlauf-Flammenwerfer", S.UNDERBARREL, "under_flamethrower", 2.2,
		{"damage": Vector2(0.7, 0), "fire_rate": Vector2(3.0, 0), "spread": Vector2(2.0, 0), "range": Vector2(0.0, 9.0)}, "Cross-Craft: Tank+Elektronik. Kurze Reichweite, hoher Ausstoß.", {"fuel_tank": 1, "electronics": 1, "scrap_metal": 2})
	flame.ammo_override = WeaponResource.AmmoType.FUEL
	flame.mag_override = 100
	_reg(flame)
	# --- Magazin / Tank ---
	_reg(AttachmentModule.make("mag_standard", "Standardmagazin", S.MAGAZINE, "mag_standard", 0.2, {}, "12 Schuss.", {"scrap_metal": 1, "spring": 1}))
	_reg(AttachmentModule.make("mag_extended", "Verlängertes Magazin", S.MAGAZINE, "mag_extended", 0.4, {}, "30 Schuss.", {"scrap_metal": 2, "spring": 1}))
	var drum := AttachmentModule.make("mag_drum", "Trommelmagazin", S.MAGAZINE, "mag_drum", 0.8, {"fire_rate": Vector2(1.1, 0)}, "60 Schuss, schneller.", {"scrap_metal": 3, "spring": 2, "gear": 1})
	drum.mag_override = 60
	_reg(drum)
	var tank := AttachmentModule.make("tank_fuel", "Brennstofftank", S.MAGAZINE, "tank_fuel", 1.5, {}, "100 Fuel für Flammenwerfer.", {"fuel_tank": 1, "scrap_metal": 1})
	tank.ammo_override = WeaponResource.AmmoType.FUEL
	tank.mag_override = 100
	_reg(tank)
	var cell := AttachmentModule.make("cell_pack", "Energiezellen-Pack", S.MAGAZINE, "cell_pack", 1.0, {}, "20 Zellen für Manipulator.", {"cell": 2, "electronics": 1})
	cell.ammo_override = WeaponResource.AmmoType.CELL
	cell.mag_override = 20
	_reg(cell)
	# --- Visier ---
	_reg(AttachmentModule.make("sight_iron", "Kimme & Korn", S.SIGHT, "sight_iron", 0.05, {"spread": Vector2(0.9, 0)}, "Standard-Visier.", {}))
	_reg(AttachmentModule.make("sight_red_dot", "Rotpunktvisier", S.SIGHT, "sight_red_dot", 0.15,
		{"spread": Vector2(0.75, 0), "recoil": Vector2(0.9, 0)}, "Schnelle Zielerfassung.", {"lens": 1, "electronics": 1}))
	_reg(AttachmentModule.make("sight_scope", "Zielfernrohr", S.SIGHT, "sight_scope", 0.4,
		{"spread": Vector2(0.5, 0), "fire_rate": Vector2(0.95, 0)}, "Präzise auf Distanz.", {"lens": 2, "scrap_metal": 1}))
	# --- Mündung ---
	_reg(AttachmentModule.make("muzzle_brake", "Mündungsbremse", S.MUZZLE, "muzzle_brake", 0.15,
		{"recoil": Vector2(0.6, 0), "spread": Vector2(0.9, 0)}, "Weniger Rückstoß.", {"scrap_metal": 1}))
	_reg(AttachmentModule.make("muzzle_suppressor", "Schalldämpfer", S.MUZZLE, "muzzle_suppressor", 0.3,
		{"spread": Vector2(0.85, 0), "damage": Vector2(0.95, 0), "impulse": Vector2(0.8, 0)}, "Leiser, weniger Wucht.", {"scrap_metal": 2, "spring": 1}))
	_reg(AttachmentModule.make("muzzle_comp", "Kompensator", S.MUZZLE, "muzzle_comp", 0.2,
		{"recoil": Vector2(0.75, 0), "fire_rate": Vector2(1.05, 0)}, "Schnellere Feuerfolge.", {"scrap_metal": 1, "gear": 1}))
	# --- Spezial ---
	_reg(AttachmentModule.make("spec_bayonet", "Bajonett", S.SPECIAL, "spec_bayonet", 0.3, {"damage": Vector2(1.1, 0)}, "Nahkampf-Bonus.", {"scrap_metal": 1}))
	_reg(AttachmentModule.make("spec_laser", "Lasermodul", S.SPECIAL, "spec_laser", 0.1, {"spread": Vector2(0.7, 0)}, "Präziser.", {"electronics": 1, "lens": 1}))
	var grav := AttachmentModule.make("spec_gravity", "Gravitations-Kern", S.SPECIAL, "spec_gravity", 1.2, {}, "Cross-Craft: Elektronik+Federn. Macht die Waffe zum Manipulator.", {"electronics": 2, "spring": 2, "scrap_metal": 3})
	_reg(grav)
	# Slot-Index aufbauen.
	for id in _catalog:
		var m: AttachmentModule = _catalog[id]
		var s := int(m.slot)
		if not _by_slot.has(s):
			_by_slot[s] = []
		_by_slot[s].append(m)


static func _reg(m: AttachmentModule) -> void:
	_catalog[m.id] = m


static func get_module(id: String) -> AttachmentModule:
	_ensure()
	return _catalog.get(id, null)


static func for_slot(slot: WeaponResource.Slot) -> Array:
	_ensure()
	return _by_slot.get(int(slot), [])


## Standard-Pistole (Startwaffe des Spielers).
static func build_default_pistol() -> WeaponResource:
	_ensure()
	var w := WeaponResource.new()
	w.display_name = "Spree-9 Pistole"
	w.set_module(WeaponResource.Slot.RECEIVER, get_module("recv_pistol"))
	w.set_module(WeaponResource.Slot.BARREL, get_module("barrel_short"))
	w.set_module(WeaponResource.Slot.MAGAZINE, get_module("mag_standard"))
	w.set_module(WeaponResource.Slot.SIGHT, get_module("sight_iron"))
	w.ammo_type = WeaponResource.AmmoType.BULLET_9MM
	w.reload()
	w.durability = w.base_durability
	return w


## Gravitations-Manipulator (craftbar, koppelt an Gore/Zerstörung).
static func build_manipulator() -> WeaponResource:
	_ensure()
	var w := WeaponResource.new()
	w.display_name = "Gravitations-Manipulator"
	w.is_manipulator = true
	w.base_damage = 0.0
	w.base_fire_rate = 1.0
	w.base_weight = 3.5
	w.base_magazine = 20
	w.base_range = 18.0
	w.ammo_type = WeaponResource.AmmoType.CELL
	w.set_module(WeaponResource.Slot.RECEIVER, get_module("recv_rifle"))
	w.set_module(WeaponResource.Slot.BARREL, get_module("barrel_heavy"))
	w.set_module(WeaponResource.Slot.MAGAZINE, get_module("cell_pack"))
	w.set_module(WeaponResource.Slot.SPECIAL, get_module("spec_gravity"))
	w.reload()
	w.durability = w.base_durability
	return w


## Rezept des Gravitations-Manipulators (für die Werkbank-Anzeige).
static func manipulator_recipe() -> Dictionary:
	return {"electronics": 2, "spring": 2, "scrap_metal": 3, "cell": 2}
