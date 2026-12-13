class_name MeleeLib
extends RefCounted
## ============================================================
## MeleeLib — Nahkampf: reine Daten + Mathe (Phase 75)
## ------------------------------------------------------------
## docs/RPG_CRIME_ARCHITECTURE.md §3.6. Nahkampf ist wuchtig, leise und
## alltagstauglich: Fäuste, Flasche, Rohr, Schlagstock, Baseballschläger.
## Jeder Treffer kostet Ausdauer, macht Lärm in der Nähe und etwas Heat
## (Zeugen-Faktor aus Phase 74). Reine Statik — headless testbar.
## ============================================================

const FISTS := "fists"

## arc = halber Öffnungswinkel (rad), durability = Treffer (−1 = unendlich),
## noise = Lärm-Radius (m), heat = Heat je Treffer auf eine Person.
const MELEE: Array[Dictionary] = [
	{"id": "fists", "name": "Fäuste", "damage": 14.0, "range": 1.6, "arc": 0.60,
		"cooldown": 0.45, "stamina": 6.0, "knock": 3.0, "durability": -1,
		"noise": 8.0, "heat": 4.0, "kind": "blunt", "price": 0},
	{"id": "flasche", "name": "Flasche", "damage": 22.0, "range": 1.7, "arc": 0.55,
		"cooldown": 0.60, "stamina": 7.0, "knock": 2.0, "durability": 3,
		"noise": 14.0, "heat": 6.0, "kind": "blunt", "price": 2},
	{"id": "rohr", "name": "Rohr", "damage": 30.0, "range": 2.0, "arc": 0.70,
		"cooldown": 0.75, "stamina": 9.0, "knock": 5.0, "durability": 40,
		"noise": 16.0, "heat": 8.0, "kind": "blunt", "price": 0},
	{"id": "stock", "name": "Schlagstock", "damage": 26.0, "range": 2.0, "arc": 0.65,
		"cooldown": 0.55, "stamina": 8.0, "knock": 4.0, "durability": 80,
		"noise": 12.0, "heat": 6.0, "kind": "blunt", "price": 180},
	{"id": "schlaeger", "name": "Baseballschläger", "damage": 34.0, "range": 2.2, "arc": 0.75,
		"cooldown": 0.85, "stamina": 10.0, "knock": 7.0, "durability": 60,
		"noise": 18.0, "heat": 8.0, "kind": "blunt", "price": 220},
]

## Verkaufsorte: Späti (Flasche), Ammu-Nation (Schlagstock/Schläger),
## Schrottplatz & Lagerhalle (Rohr, kostenlos).
const SHOP_SPAETI: Array[String] = ["flasche"]
const SHOP_AMMU: Array[String] = ["stock", "schlaeger"]
const PICKUP_SCHROTT: Array[String] = ["rohr"]

## Ab diesem Lärm-Radius reagieren NPCs in der Nähe (Panik/Flucht).
const NOISE_ALERT := 12.0


static func by_id(id: String) -> Dictionary:
	for m in MELEE:
		if str(m["id"]) == id:
			return m
	return {}


static func ids() -> Array[String]:
	var out: Array[String] = []
	for m in MELEE:
		out.append(str(m["id"]))
	return out


static func is_melee(id: String) -> bool:
	return not by_id(id).is_empty()


static func price_of(id: String) -> int:
	var m := by_id(id)
	return int(m.get("price", 0))


## Maximale Treffer (−1 = unendlich).
static func max_uses(id: String) -> int:
	var m := by_id(id)
	return int(m.get("durability", -1))


## Schaden eines Hiebs mit Körper-/Rausch-Faktor (Erschöpfung ×0,7).
static func damage_for(id: String, factor: float = 1.0) -> float:
	var m := by_id(id)
	if m.is_empty():
		return 0.0
	return float(m["damage"]) * maxf(0.0, factor)


## Liegt das Ziel im Hiebbogen? forward/to werden auf die XZ-Ebene gelegt.
static func in_arc(forward: Vector3, to: Vector3, reach: float, arc: float) -> bool:
	var f := Vector2(forward.x, forward.z)
	var t := Vector2(to.x, to.z)
	var d := t.length()
	if d > reach:
		return false
	if d < 0.05 or f.length() < 0.05:
		return true
	return absf(f.normalized().angle_to(t / d)) <= arc


## Verbleibende Treffer nach einem Hieb (0 = zerbrochen, −1 = unendlich).
static func uses_after(id: String, left: int) -> int:
	if max_uses(id) < 0:
		return -1
	return maxi(0, left - 1)


## Existing hit clips: powerful melee impacts use a full-body stagger; lighter
## impacts and ordinary low-damage hits keep the hit-location reaction.
static func hit_reaction_clip(id: String, damage: float, local_hit_y: float) -> String:
	if id != "" and not is_melee(id):
		return ""
	if damage >= 25.0:
		return "stagger_back" if id != "" else ""
	if local_hit_y >= 1.35:
		return "hit_head"
	if local_hit_y >= 0.70:
		return "hit_gut"
	return "stagger_back"


## HUD-Text: „Baseballschläger (12 Treffer)" / „Fäuste".
static func summary(id: String, left: int) -> String:
	var m := by_id(id)
	if m.is_empty():
		return ""
	if max_uses(id) < 0:
		return str(m["name"])
	return "%s (%d Treffer)" % [str(m["name"]), maxi(0, left)]
