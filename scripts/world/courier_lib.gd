class_name CourierLib
extends RefCounted
## ============================================================
## CourierLib — Kurier-Nebenjob, reine Mathe (Phase 24)
## ------------------------------------------------------------
## GTA San Andreas Courier (GTA Wiki [9], IGN [10]): BMX vor Roboi's
## Food Mart, 4 Level mit steigenden Zielen, Pakete in Ringe werfen,
## 20-s-Absteige-Karenz, Zahlung = Zeitbonus + $100/Restpaket, nach
## Level 4 wird der Laden zum Asset ($2000/Tag). Berlin: Kurier-Moped,
## einfahren in gelben Ring = abgegeben, Depot Späti Alex, €2000/Tag.
## Eine Wahrheit für Level/Reward/Ziele — Logik UND Test.
## ============================================================

## Level-Tabelle (GTA SA): Pakete, Ziele, Zeitlimit in Sekunden.
const LEVELS: Array[Dictionary] = [
	{"packages": 6, "dests": 3, "time": 180.0},
	{"packages": 6, "dests": 4, "time": 300.0},
	{"packages": 7, "dests": 5, "time": 300.0},
	{"packages": 8, "dests": 6, "time": 600.0},
]
const MAX_LEVEL := 4
const DELIVER_RADIUS := 7.0       # m Ring-Radius
const DELIVER_MAX_SPEED := 16.0   # m/s — einfahren, nicht durchrasen
const OFF_BIKE_GRACE := 20.0      # s Karenz nach Absteigen (GTA SA)
const ASSET_INCOME := 2000        # €/Tag nach Level 4 (GTA SA $2000)
const ASSET_CAP := 2000           # € maximal angesammelt
const SPARE_BONUS := 100          # € je übrigem Paket (GTA SA $100)
const BASE_PER_LEVEL := 150       # € Grundbonus je Level
const TIME_PER_LEVEL := 2         # € je Restsekunde × Level
const DEPOT_RADIUS := 9.0         # m Depot-Abholradius
const TARGET_MIN := 70.0          # m minimale Ziel-Distanz vom Depot
const TARGET_MAX := 160.0         # m maximale Ziel-Distanz (steigt mit Level)


## Level-Daten (1-basiert), geclampt.
static func level_data(level: int) -> Dictionary:
	return LEVELS[clampi(level, 1, MAX_LEVEL) - 1]


## Zahlung: Grundbonus + Zeitbonus (Level × Restsekunden) + Restpakete.
static func reward(level: int, time_left: float, spare_packages: int) -> int:
	var l := clampi(level, 1, MAX_LEVEL)
	var base := BASE_PER_LEVEL * l
	var time_bonus := TIME_PER_LEVEL * l * maxi(0, int(time_left))
	var spare := SPARE_BONUS * maxi(0, spare_packages)
	return base + time_bonus + spare


## Ist ein Paket abgegeben (im Ring + langsam genug)?
static func can_deliver(dist: float, speed: float) -> bool:
	return dist <= DELIVER_RADIUS and speed <= DELIVER_MAX_SPEED


## Ziel-Positionen: Ring um das Depot, auf Straßen (row%4==0 wie TowLib).
static func target_pos(depot: Vector3, rng: RandomNumberGenerator, idx: int, level: int) -> Vector3:
	var l := clampi(level, 1, MAX_LEVEL)
	var reach := lerpf(TARGET_MIN, TARGET_MAX, float(l - 1) / float(MAX_LEVEL - 1))
	# Gleichmäßig verteilen + Jitter, damit nicht alle Ziele cluster'n.
	var ang := (float(idx) / 6.0) * TAU + rng.randf_range(-0.4, 0.4)
	var r := reach * rng.randf_range(0.6, 1.0)
	var p := depot + Vector3(cos(ang) * r, 0.0, sin(ang) * r)
	# Auf nächste Straße schnappen (BerlinMap-Raster: x%4==0 oder z%4==0).
	p.x = roundf(p.x / 4.0) * 4.0
	p.z = roundf(p.z / 4.0) * 4.0
	return p


## Asset-Einkommen für vergangene Tage (gedeckelt).
static func asset_income(days_passed: int, pending: int) -> int:
	return mini(ASSET_CAP, pending + maxi(0, days_passed) * ASSET_INCOME)
