class_name RoadDetailLib
extends RefCounted
## ============================================================
## RoadDetailLib — Straßen-Detail, reine Daten/Mathe (Phase 31)
## ------------------------------------------------------------
## GTA V: Straßen mit Zebrastreifen, Haltelinien, Spurkanten,
## Bordsteinen + Street-Props (Hydrant/Bank/Mülleimer/Fahrradständer).
## Berlin: gemergt in die bestehenden Road-Meshes (wenige Draw Calls).
## Eine Wahrheit für Layout — Logik UND Test.
## ============================================================

const CURB_H := 0.12          # m Bordstein-Höhe
const CURB_W := 0.5           # m Bordstein-Breite
const STRIPE_W := 0.5         # m Zebrastreifen-Streifenbreite
const STRIPE_GAP := 0.5       # m Lücke zwischen Streifen
const CROSSWALK_N := 6        # Streifen pro Zebrastreifen

## Street-Prop-Arten.
enum Prop { HYDRANT, BENCH, BIN, BIKE_RACK, PLANTER }


## Kreuzung? (Raster: x%4==0 und y%4==0 → Nord-Süd trifft Ost-West.)
static func is_intersection(coord: Vector2i) -> bool:
	return coord.x % 4 == 0 and coord.y % 4 == 0


## Zebrastreifen-Offset (Mitte des i-ten Streifens) über die Straßenbreite.
static func stripe_offset(i: int) -> float:
	return (float(i) - float(CROSSWALK_N - 1) * 0.5) * (STRIPE_W + STRIPE_GAP)


## Prop-Auswahl aus einer seeded RNG (deterministisch pro Chunk).
static func pick_prop(rng: RandomNumberGenerator) -> int:
	return rng.randi_range(0, Prop.size() - 1)
