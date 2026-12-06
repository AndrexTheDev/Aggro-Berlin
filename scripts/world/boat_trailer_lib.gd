class_name BoatTrailerLib
extends RefCounted
## ============================================================
## BoatTrailerLib — Bootstrailer/Boots-Spedition, Mathe (Phase 26)
## ------------------------------------------------------------
## GTA 6 (gta.guide/ShowGamer/GameRant [1][2][3]): Boot auf Trailer
## kann NICHT bestiegen werden — rückwärts die Rampe ins Wasser,
## Boot lösen, besteigen. Wieder aufladen = Zwei-Wege-System.
## Berlin: Boots-Spedition — Trailer+Boot spawnen, an Wagen hängen,
## zur Spree-Launchzone, Boot zu Wasser, zurück laden, zur Reederei
## Treptow liefern → 60×(L+1)². Eine Wahrheit für alle Schwellen.
## ============================================================

const HITCH_RANGE := 4.0          # m Wagen → Trailer (wie P25)
const HITCH_MAX_SPEED := 3.0      # m/s langsam hängen
const FOLLOW_DIST := 6.5          # m Abstand hinter dem Wagen (Boot ist länger)
const LAUNCH_RADIUS := 14.0       # m Trailer → Wasserzone
const LAUNCH_MAX_SPEED := 2.0     # m/s Stillstand für Launch
const LOAD_RADIUS := 7.0          # m Boot → Trailer zum Aufladen
const LOAD_MAX_SPEED := 2.0       # m/s Boot langsam
const DROP_RADIUS := 9.0          # m Depot-Abgaberadius
const DROP_MAX_SPEED := 2.0       # m/s Stillstand für Abgabe
const UNHITCH_SPEED := 16.0       # m/s harter Ruck löst den Haken
const BOAT_UP := 1.15             # m Boot sitzt über dem Trailer-Bett
const BASE_REWARD := 60           # € × (L+1)² (L1=240, L3=960)
const TIME_BASE := 150.0          # s Zeitlimit Stufe 1
const TIME_PER_LEVEL := 25.0      # s + je Stufe
const DEPOT_ID := "reederei_treptow"


## Belohnung Stufe L: 60·(L+1)².
static func reward_for_level(level: int) -> int:
	var l := maxi(1, level)
	return BASE_REWARD * (l + 1) * (l + 1)


## Zeitlimit Stufe L.
static func time_for_level(level: int) -> float:
	return TIME_BASE + TIME_PER_LEVEL * float(maxi(1, level) - 1)


## Hängen möglich (nah + langsam)?
static func can_hitch(dist: float, speed: float) -> bool:
	return dist <= HITCH_RANGE and speed <= HITCH_MAX_SPEED


## Launch möglich (Trailer an der Wasserzone + Stillstand)?
static func can_launch(dist: float, speed: float) -> bool:
	return dist <= LAUNCH_RADIUS and speed <= LAUNCH_MAX_SPEED


## Aufladen möglich (Boot nah am Trailer + langsam)?
static func can_load(dist: float, speed: float) -> bool:
	return dist <= LOAD_RADIUS and speed <= LOAD_MAX_SPEED


## Abgabe möglich (Trailer in Depotzone + Stillstand)?
static func can_drop(dist: float, speed: float) -> bool:
	return dist <= DROP_RADIUS and speed <= DROP_MAX_SPEED


## Depot-Zone vor der Reederei Treptow (Tür zeigt nach -Z).
static func depot_pos() -> Vector3:
	var p := BerlinPOI.by_id(DEPOT_ID)
	if p.is_empty():
		return Vector3(520, 0, 314)
	return BerlinPOI.door_pos(p) + Vector3(0, 0, -6.0)
