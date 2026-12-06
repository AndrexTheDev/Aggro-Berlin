class_name WeaponResource
extends Resource
## ============================================================
## WeaponResource — Datenmodell einer Waffe (Phase 3)
## ------------------------------------------------------------
## PERFORMANCE:
##  * Reines Resource-Datenobjekt (kein Node, kein Mesh). Stats werden
##    bei Bedarf aus Basis + Modul-Modifikatoren berechnet (O(#Module),
##    max 7). Kein Per-Frame-Update, keine Allokation im Feuer-Hot-Path.
##  * Module sind geteilte Resources aus der ModuleLibrary -> eine
##    Modul-Definition im RAM, beliebig viele Waffen referenzieren sie.
##  * Tuning ist EIN Skalar (-1..1), der mehrere Stats trade-off-artig
##    verschiebt (Feuerrate/Streuung/Rückstoß rauf, Schaden runter).
## ============================================================

enum AmmoType { NONE, BULLET_9MM, BULLET_RIFLE, SHELL, FUEL, CELL }
enum Slot { RECEIVER, BARREL, UNDERBARREL, MAGAZINE, SIGHT, MUZZLE, SPECIAL }

const SLOT_NAMES := ["Receiver", "Lauf", "Unterlauf", "Magazin/Tank", "Visier", "Mündung", "Spezial"]
const STAT_KEYS := ["damage", "impulse", "fire_rate", "spread", "recoil", "weight", "durability", "magazine", "range"]

@export var display_name: String = "Waffe"
@export var base_damage: float = 20.0
@export var base_impulse: float = 6.0
@export var base_fire_rate: float = 4.0        # Schuss/Sekunde
@export var base_spread: float = 0.02          # Streuung (rad)
@export var base_recoil: float = 0.03          # Kamera-Kick (rad)
@export var base_weight: float = 2.0           # kg
@export var base_durability: float = 100.0
@export var base_magazine: int = 12
@export var base_range: float = 60.0           # Hitscan-Reichweite (m)
@export var ammo_type: AmmoType = AmmoType.BULLET_9MM
@export var projectile_speed: float = 0.0      # 0 = Hitscan
@export var is_manipulator: bool = false       # Gravitations-Manipulator
@export var tuning: float = 0.0                # -1..1 (Aggressivität)
@export var modules: Dictionary = {}           # Slot(int) -> AttachmentModule
## Phase 35: true, wenn der Spieler die Waffe an der Werkbank verändert hat
## (Module/Tuning). Dann zeigt das Visual den modularen Assembler (sichtbare
## Aufsätze), sonst den Low-Poly-Skin. Standard-Waffen bleiben beim Skin.
@export var is_customized: bool = false
@export var current_ammo: int = 12
@export var durability: float = 100.0


func _init() -> void:
	durability = base_durability
	current_ammo = base_magazine


## Basiswert eines Stats (vor Modifikatoren).
func _base(key: String) -> float:
	match key:
		"damage": return base_damage
		"impulse": return base_impulse
		"fire_rate": return base_fire_rate
		"spread": return base_spread
		"recoil": return base_recoil
		"weight": return base_weight
		"durability": return base_durability
		"magazine": return float(base_magazine)
		"range": return base_range
	return 0.0


## Berechneter Stat: Basis * Produkt(Mult) + Summe(Add) über alle Module, dann Tuning.
func get_stat(key: String) -> float:
	var v := _base(key)
	for slot in modules:
		var m: AttachmentModule = modules[slot]
		if m == null:
			continue
		if key == "weight":
			v += m.mass_add
		elif m.modifiers.has(key):
			var mod: Vector2 = m.modifiers[key]   # x = Mult, y = Add
			v = v * mod.x + mod.y
	return _apply_tuning(key, v)


## Tuning verschiebt Stats trade-off-artig (ein Skalar, mehrere Wirkungen).
func _apply_tuning(key: String, v: float) -> float:
	var t := clampf(tuning, -1.0, 1.0)
	match key:
		"fire_rate": return v * (1.0 + 0.40 * t)
		"spread": return v * (1.0 + 0.50 * t)
		"recoil": return v * (1.0 + 0.60 * t)
		"damage": return v * (1.0 - 0.15 * t)
	return v


func get_magazine_size() -> int:
	for slot in modules:
		var m: AttachmentModule = modules[slot]
		if m != null and m.mag_override >= 0:
			return m.mag_override
	return int(get_stat("magazine"))


func get_ammo_type() -> AmmoType:
	for slot in modules:
		var m: AttachmentModule = modules[slot]
		if m != null and m.ammo_override >= 0:
			return m.ammo_override as AmmoType
	return ammo_type


func has_module(slot: Slot) -> bool:
	return modules.has(int(slot)) and modules[int(slot)] != null


func set_module(slot: Slot, module: AttachmentModule) -> void:
	if module == null:
		modules.erase(int(slot))
	else:
		modules[int(slot)] = module


## Feuer-Cooldown aus Feuerrate (Sekunden zwischen Schüssen).
func get_fire_interval() -> float:
	return 1.0 / maxf(get_stat("fire_rate"), 0.1)


## Haltbarkeit pro Schuss (Verschleiß). Bei 0 ist die Waffe kaputt.
func consume_durability(amount: float = 0.5) -> void:
	durability = maxf(0.0, durability - amount)


func is_broken() -> bool:
	return durability <= 0.0


func reload() -> void:
	current_ammo = get_magazine_size()


func summary() -> String:
	return "%s | Schd %.0f | Rate %.1f/s | Streu %.3f | Rück %.3f | Gew %.1f kg | Halt %.0f | Mag %d | Tuning %+.2f" % [
		display_name, get_stat("damage"), get_stat("fire_rate"), get_stat("spread"),
		get_stat("recoil"), get_stat("weight"), durability, get_magazine_size(), tuning]
