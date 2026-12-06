class_name FireLib
extends RefCounted
## ============================================================
## FireLib — EINE Feuerwehr-Rechnung (Phase 19)
## ------------------------------------------------------------
## Reine Statik: Stufen-Belohnung (GTA-SA-Formel 50×(L+1)²),
## Zeitlimit pro Stufe, Feuer-Anzahl, Wasser-Reichweite/Lösch-Rate.
## GTA-Soll: Firefighter (GTA SA) — Wasserkanone per Attack-Button,
## Zeitbonus pro gelöscht, Fehlschlag bei Timeout/Aussteigen.
## Muster: the-game-of-life (MIT, Nebenjob fahren→Aktion→Belohnung).
## ============================================================

const REWARD_BASE := 50         # 50 × (Level+1)² (GTA San Andreas)
const WATER_RANGE := 20.0       # Wasserkanone-Reichweite (m)
const EXTINGUISH_RATE := 1.4    # Lösch-Fortschritt pro Sekunde
const FIRE_HEALTH := 2.0        # "Gesundheit" eines Feuers
const TIME_BONUS := 12.0        # Zeitbonus pro gelöschtem Feuer (s)
const FIRE_MIN := 50.0          # Feuer-Spawn min. Distanz (m)
const FIRE_MAX := 140.0         # max. Distanz (m)
const MAX_FIRES := 7
# Phase 22: Feuer-Ausbreitung (GTA-SA-Firefighter-Rezept) — hart
# budgetiert: nur während des Einsatzes, max. 2 Generationen, 12 total.
const SPREAD_INTERVAL := 8.0    # s zwischen Ausbreitungs-Versuchen
const SPREAD_RADIUS := 18.0     # m Umkreis (Fahrzeuge werden bevorzugt)
const MAX_GENERATION := 2       # Enkel-Feuer breiten sich nicht weiter aus
const MAX_TOTAL_FIRES := 12     # hartes Budget inkl. Fahrzeug-Brände
const VEHICLE_BURNOUT := 30.0   # s bis ein brennendes Auto ausbrennt (Explosion)


## Belohnung für eine abgeschlossene Stufe (GTA-SA-Formel).
static func reward_for_level(level: int) -> int:
	return REWARD_BASE * (level + 1) * (level + 1)


## Anzahl Feuer pro Stufe (mehr werden es nie als MAX_FIRES).
static func fires_for_level(level: int) -> int:
	return mini(2 + level, MAX_FIRES)


## Zeitlimit für eine Stufe.
static func time_for_level(level: int) -> float:
	return 60.0 + 18.0 * float(level)


## Darf dieses Feuer sich ausbreiten? (Generation + Gesamt-Budget)
static func can_spread(generation: int, total_fires: int) -> bool:
	return generation < MAX_GENERATION and total_fires < MAX_TOTAL_FIRES


## Ausbreitungs-Ziel: Ring 6..SPREAD_RADIUS m um den Herd (Bodenpunkt).
static func spread_pos(origin: Vector3, rng: RandomNumberGenerator) -> Vector3:
	var ang := rng.randf_range(0.0, TAU)
	var dist := rng.randf_range(6.0, SPREAD_RADIUS)
	return Vector3(origin.x + cos(ang) * dist, 0.0, origin.z + sin(ang) * dist)


## Feuer-Position: auf einer Straßenzeile, zufällige Distanz/Richtung.
static func fire_pos(player_pos: Vector3, rng: RandomNumberGenerator) -> Vector3:
	var row := int(round(player_pos.z / WorldChunk.CHUNK_SIZE))
	while row % 4 != 0:
		row += 1
	var along := rng.randf_range(FIRE_MIN, FIRE_MAX) * (1.0 if rng.randf() < 0.5 else -1.0)
	var side := rng.randf_range(-4.0, 4.0)
	return Vector3(player_pos.x + along, 0.0, row * WorldChunk.CHUNK_SIZE + side)
