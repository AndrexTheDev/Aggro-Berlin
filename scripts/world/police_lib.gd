class_name PoliceLib
extends RefCounted
## ============================================================
## PoliceLib — EINE Polizei-Eskalations-Rechnung (Phase 23)
## ------------------------------------------------------------
## GTA5 (GTA Wiki/Grand Theft Wiki): Straßensperren ab 3 Sternen,
## Spawn-Chance 12/18/30 % (3/4/5★), 2 Fahrzeuge bei 3★ / 4 bei 4-5★,
## Spike Strips platzen Reifen (Kettenfahrzeuge immun). Wanted-Abbau
## pro Stern: 30/45/60/75/90 s. Reine Statik für headless Tests.
## ============================================================

## Heat pro Stern (Game: Level = Heat/20).
const HEAT_PER_STAR := 20.0
## Sekunden, die ein Stern abbauert (GTA5-Tabelle).
const DECAY_SECONDS: Array[float] = [30.0, 45.0, 60.0, 75.0, 90.0]
## Reifenplatzer: Tempo-Faktor + konstanter Lenk-Zug (GTA: veer).
const BURST_SPEED_FACTOR := 0.45
const BURST_STEER_PULL := 0.06
const ROADBLOCK_AHEAD := 48.0     # m vor dem Spieler
const ROADBLOCK_KEEP := 130.0     # m — Sperre bleibt, solange Spieler nah
const ROADBLOCK_COOLDOWN := 6.0   # s zwischen Spawn-Würfen


## Heat-Abbau pro Sekunde für das aktuelle Level (stufenabhängig).
## Level 0: schneller Rest-Abbau (3/s, wie bisher).
static func decay_rate(level: int) -> float:
	if level <= 0:
		return 3.0
	var idx := clampi(level - 1, 0, DECAY_SECONDS.size() - 1)
	return HEAT_PER_STAR / DECAY_SECONDS[idx]


## Spawn-Chance einer Sperre pro Takt (GTA5: 12/18/30 %).
static func roadblock_chance(level: int) -> float:
	match level:
		3: return 0.12
		4: return 0.18
		5: return 0.30
	return 0.0


## Anzahl Polizeiautos in der Sperre (3★: 2, 4-5★: 4).
static func roadblock_cars(level: int) -> int:
	if level >= 4:
		return 4
	if level == 3:
		return 2
	return 0


## Nagelstreifen ab 3 Sternen (GTA: optional — hier immer für Klarheit).
static func has_spike_strip(level: int) -> bool:
	return level >= 3


## Kettenfahrzeuge (Rhino) und panzerfeste Reifen sind immun (GTA [8]).
static func spike_immune(is_tracked: bool, is_bulletproof: bool = false) -> bool:
	return is_tracked or is_bulletproof


## Tempo-Faktor bei geplatzten Reifen.
static func burst_speed_factor() -> float:
	return BURST_SPEED_FACTOR
