class_name PoliceHeliLib
extends RefCounted
## ============================================================
## PoliceHeliLib — Polizei-Heli-Verfolgung, reine Mathe (Phase 24)
## ------------------------------------------------------------
## GTA5 Police Maverick (GTA Wiki [1][2]): ab 3★ kreist ein Heli
## über dem Spieler, nachts Suchscheinwerfer. Feuer frei erst nach
## ~2,5 s Spotlight-Lock (ständiges Bewegen verhindert ihn). 2
## Schützen, 7 Schaden/Salve. Ab 5★ ein zweiter Heli. Abschießbar
## (RPG = 1 Treffer), Absturz erhöht Wanted. Rückzug bei <3★.
## Eine Wahrheit für Deploy/Orbit/Feuer — Physik UND Test.
## ============================================================

## Anzahl Helis je Wanted-Stern (GTA: ab 3★ einer, ab 5★ zwei).
const HELIS_FOR_LEVEL: Array[int] = [0, 0, 0, 1, 1, 2]
const ORBIT_RADIUS := 26.0        # m Kreis um den Spieler
const ALTITUDE := 40.0            # m über Grund (GTA: kein Höhenlimit)
const ORBIT_SPEED := 0.35         # rad/s Kreiswinkel
const CHASE_SPEED := 24.0         # m/s horizontale Annäherung
const SPOTLIGHT_LOCK := 2.5       # s bis Feuer frei (GTA: einige Sekunden)
const LOCK_DECAY := 2.0           # Lock-Abbau je s ohne Sichtkontakt
const FIRE_INTERVAL := 1.2        # s zwischen Salven
const FIRE_DAMAGE := 7.0          # Schaden pro Treffer (2 Schützen)
const FIRE_RANGE := 90.0          # m maximale Schussdistanz
const FIRE_SPREAD := 0.05         # Streuung (rad)
const HELI_HP := 150.0            # MG braucht viele Treffer, RPG einen
const INSTANT_DMG := 80.0         # Explosivgranate/RPG = sofortiger Absturz
const RESPAWN_COOLDOWN := 20.0    # s bis Ersatz-Heli nach Abschuss
const RETREAT_SPEED := 30.0       # m/s Rückzug
const DESPAWN_DIST := 240.0       # m Rückzug-Distanz bis Despawn
const CRASH_SPIN := 4.0           # rad/s Trudeln
const CRASH_GRAVITY := 9.8
const DOWNWASH_RADIUS := 6.0      # m Spotlight-Kegel-Bodenradius


## Wie viele Helis bei Sternstufe L (0–5)?
static func should_deploy(level: int) -> int:
	return HELIS_FOR_LEVEL[clampi(level, 0, 5)]


## Orbit-Position um den Spieler: Kreis in Höhe ALTITUDE, idx versetzt Phase.
static func orbit_pos(player_pos: Vector3, t: float, idx: int) -> Vector3:
	var ang := t * ORBIT_SPEED + float(idx) * PI
	var off := Vector3(cos(ang), 0.0, sin(ang)) * ORBIT_RADIUS
	return player_pos + off + Vector3(0, ALTITUDE, 0)


## Spotlight nur nachts aktiv (GTA: bei Nacht Scheinwerfer auf Spieler).
static func spotlight_active(hour: float) -> bool:
	return hour < 6.0 or hour > 20.0


## Feuer frei? Lock muss SPOTLIGHT_LOCK erreichen UND Sichtlinie bestehen.
static func should_fire(lock_time: float, has_los: bool, dist: float) -> bool:
	return has_los and lock_time >= SPOTLIGHT_LOCK and dist <= FIRE_RANGE


## Lock-Fortschritt: +dt mit Sicht, sonst -LOCK_DECAY·dt (GTA: bewegen bricht Lock).
static func advance_lock(lock_time: float, has_los: bool, dt: float) -> float:
	if has_los:
		return clampf(lock_time + dt, 0.0, SPOTLIGHT_LOCK)
	return clampf(lock_time - LOCK_DECAY * dt, 0.0, SPOTLIGHT_LOCK)


## Schaden mit Distanz-Abfall (nah voll, fern halbe).
static func fire_damage_at(dist: float) -> float:
	var t := clampf(dist / FIRE_RANGE, 0.0, 1.0)
	return FIRE_DAMAGE * lerpf(1.0, 0.5, t)


## Ist der Heli mit diesem Treffer sofort abgeschossen (RPG/Granate)?
static func is_instant_kill(damage: float) -> bool:
	return damage >= INSTANT_DMG
