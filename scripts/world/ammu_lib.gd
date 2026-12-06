class_name AmmuLib
extends RefCounted
## ============================================================
## AmmuLib — Ammu-Nation/Waffenladen, reine Daten/Mathe (Phase 31)
## ------------------------------------------------------------
## GTA V/VI (GTA Playbook/GTABase [Ammu-2][Ammu-3]): Waffenladen
## verkauft Waffen, Munition, Schutzweste ($250). Gekaufte Waffen
## sind „owned" (im Locker recoverbar). Berlin: 4 Waffen mit eigenen
## Stats, Munitions-Refill, Schutzweste als Rüstungs-Stat.
## Eine Wahrheit für Sortiment/Preise/Rüstung — Logik UND Test.
## ============================================================

const AMMO_PRICE := 24        # € Munitions-Pack (füllt aktuelle Waffe)
const ARMOR_PRICE := 250      # € Schutzweste (GTA-V-Preis)
const ARMOR_MAX := 100.0      # Rüstungspunkte
const ARMOR_ABSORB := 0.5     # max. Anteil Schaden, den Rüstung schluckt

## Sortiment (GTA-Preise angelehnt: Pistole $550, MP teurer, AK am teuersten).
const WEAPONS := [
	{"id": "pistol", "name": "Pistole 9mm", "price": 550, "damage": 20.0, "fire_rate": 4.0, "mag": 12, "range": 60.0},
	{"id": "mp", "name": "MP5 Maschinenpistole", "price": 1200, "damage": 16.0, "fire_rate": 9.0, "mag": 30, "range": 50.0},
	{"id": "pump", "name": "Pumpgun", "price": 1500, "damage": 45.0, "fire_rate": 1.2, "mag": 6, "range": 25.0},
	{"id": "ak", "name": "AK Sturmgewehr", "price": 2500, "damage": 28.0, "fire_rate": 7.0, "mag": 30, "range": 80.0},
]


## Waffen-Dict per ID (leer wenn unbekannt).
static func weapon_by_id(id: String) -> Dictionary:
	for w in WEAPONS:
		if str(w["id"]) == id:
			return w
	return {}


## Waffe bauen (Pistolen-Basis + eigene Stats, eigener Name).
static func build_weapon(id: String) -> WeaponResource:
	var w := ModuleLibrary.build_default_pistol()
	var d := weapon_by_id(id)
	if d.is_empty():
		return w
	w.display_name = str(d["name"])
	w.base_damage = float(d["damage"])
	w.base_fire_rate = float(d["fire_rate"])
	w.base_magazine = int(d["mag"])
	w.base_range = float(d["range"])
	w.current_ammo = int(d["mag"])
	return w


## Schadensreduktion durch Rüstung (0..ARMOR_ABSORB, skaliert mit Punkten).
static func armor_reduction(armor: float) -> float:
	return clampf(armor / ARMOR_MAX, 0.0, 1.0) * ARMOR_ABSORB
