class_name NooseLib
extends RefCounted
## ============================================================
## NooseLib — SEK/NOOSE-Eskalation, reine Mathe (Phase 25)
## ------------------------------------------------------------
## GTA5 NOOSE TRU (GTA Wiki [1][2]): ab 4★ taktische Teams in SUVs
## (3 Officer: 1 Fahrer + 2 schießend), Body Armor (halten mehr
## aus), Carbine Rifles, aggressiveres Rammen. Ab 5★ mehr NOOSE.
## Berlin: SEK — dunkler Wagen, gepanzerte Officer, Carbine.
## Eine Wahrheit für Deploy/Armor/Schaden — Logik UND Test.
## ============================================================

const START_LEVEL := 4            # NOOSE/SEK ab 4★ (GTA)
const ARMOR_SCALE := 0.4          # Schaden ×0.4 = Body Armor (≈2.5× HP)
const DAMAGE := 12.0              # Carbine (normale Polizei: 8)
const FIRE_INTERVAL := 0.6        # s (normale Polizei: 0.8)
const SPEED := 4.2                # m/s aggressiver (normal: 3.2)
const ENGAGE_DIST := 28.0         # m Officer-Engagement
const OFFICERS_PER_VAN := 2       # 2 schießende Officer je Wagen (GTA: 2 seitlich)
const VANS_FOR_LEVEL: Array[int] = [0, 0, 0, 0, 1, 2]   # 4★ 1, 5★ 2
const VAN_SPEED := 13.0           # m/s SEK-Wagen (rammt aggressiv)
const DESPAWN_DIST := 160.0       # m Rückzug-Distanz


## SEK aktiv ab 4★?
static func noose_active(level: int) -> bool:
	return level >= START_LEVEL


## Anzahl SEK-Wagen je Sternstufe.
static func van_count(level: int) -> int:
	return VANS_FOR_LEVEL[clampi(level, 0, 5)]


## Anzahl Officer (2 je Wagen).
static func officer_count(level: int) -> int:
	return van_count(level) * OFFICERS_PER_VAN


## Effektive Officer-HP durch Body Armor (100 / 0.4 = 250).
static func effective_health() -> float:
	return 100.0 / ARMOR_SCALE
