class_name ImpoundLib
extends RefCounted
## ============================================================
## ImpoundLib — Verwahrstelle, reine Mathe (Phase 28)
## ------------------------------------------------------------
## GTA V/Online (PC Gamer/GTA Wiki [1][2][3]): Bei Busted wird das
## Personal Vehicle zur Verwahrstelle gebracht. Auslösen = $250
## (kein Wanted), selbst klauen = sofort 2★. Berlin: €250 / 2★,
## Hof neben der Wache Mitte. Eine Wahrheit für Gebühr/Heat/Slot.
## ============================================================

const FEE := 250                  # € Auslösen (GTA $250)
const STEAL_WANTED := 2           # ★ beim Klauen (GTA: instant 2-star)
const STEAL_HEAT := 50.0          # Heat → Level 2 (Mitte des 2★-Bands 40–60,
                                  # robust gegen den sofort einsetzenden Decay)
## Verwahrstellen-Hof neben der Wache Mitte (−180,0,200).
const LOT_POS := Vector3(-160.0, 0.0, 218.0)
const SLOT_SPACING := 5.0         # m Abstand zwischen eingezogenen Wagen


## Auslöse-Gebühr (konstant, GTA $250).
static func release_cost() -> int:
	return FEE


## Heat beim Klauen (→ 2★).
static func steal_heat() -> float:
	return STEAL_HEAT


## Position eines Verwahrstellen-Slots (Reihe hinter dem Hof-Tor).
static func lot_slot(index: int) -> Vector3:
	return LOT_POS + Vector3(float(index) * SLOT_SPACING, 0.8, 0.0)


## Schalter-Position (E zum Auslösen), vor dem Hof.
static func counter_pos() -> Vector3:
	return LOT_POS + Vector3(-4.0, 0.0, -4.0)
