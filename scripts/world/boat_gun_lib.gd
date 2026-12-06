class_name BoatGunLib
extends RefCounted
## ============================================================
## BoatGunLib — EINE Boots-MG-Rechnung (Phase 22)
## ------------------------------------------------------------
## GTA Online Weaponized Dinghy / Kurtz 31: MG-Turm am Bug, ~90°
## Schwenkbereich, verheerend gegen Personen/ungerüstete Boote,
## gleiche Fahrleistung wie die Basis-Variante. Predator-Rezept:
## MGs überhitzen nach Dauerfeuer und sperren kurz.
## Reine Statik für headless Tests — komplett eigener Code.
## ------------------------------------------------------------
## PERFORMANCE: nur Zahlen. Das MG ist Hitscan aus der Helm-Kamera
## (wie das WeaponSystem), kein Projektil-Body, kein Extra-Licht.
## ============================================================

const DAMAGE := 26.0            # Schaden pro Schuss (NPC in ~4 Treffern tot)
const FIRE_INTERVAL := 0.08     # s zwischen Schüssen (12,5/s)
const RANGE := 120.0            # m Hitscan-Reichweite
const HEAT_PER_SHOT := 0.08     # Hitze-Aufbau pro Schuss
const HEAT_DECAY := 0.35        # Hitze-Abbau pro Sekunde (nicht feuernd)
const OVERHEAT_COOLDOWN := 3.0  # s Sperre nach Überhitzung
const TURRET_ARC := 90.0        # ° Schwenkbereich zur Bugrichtung (±45°)
const ARMED_RENT_PRICE := 650   # € Miete Reederei (Charter nötig, 40 PS)
const ARMED_PRICE := 90000      # € Kauf WarStock


## Hitze nach einem Schuss (0..1, ab 1 = überhitzt).
static func heat_after_shot(heat: float) -> float:
	return clampf(heat + HEAT_PER_SHOT, 0.0, 1.0)


## Hitze-Abbau über delta Sekunden (nur wenn nicht gefeuert wird).
static func heat_decay(heat: float, delta: float) -> float:
	return maxf(0.0, heat - HEAT_DECAY * delta)


## Ist das MG überhitzt (Hitze >= 1)?
static func is_overheated(heat: float) -> bool:
	return heat >= 1.0


## Turm-Winkel zur Kamera begrenzen (±45° um den Bug, GTA-Schwenkbereich).
static func clamp_turret_yaw(local_yaw: float) -> float:
	var half := deg_to_rad(TURRET_ARC * 0.5)
	return clampf(local_yaw, -half, half)


## Schaden mit Reichweiten-Abfall (über 60 m halbe Wirkung).
static func damage_at_distance(dist: float) -> float:
	if dist <= 60.0:
		return DAMAGE
	return DAMAGE * clampf(1.0 - (dist - 60.0) / 120.0, 0.3, 1.0)
