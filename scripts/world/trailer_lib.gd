class_name TrailerLib
extends RefCounted
## ============================================================
## TrailerLib — Anhänger/Spedition, reine Mathe (Phase 25)
## ------------------------------------------------------------
## GTA Tow Hitch (Game8 [7], Games Wiki [8]): rückwärts in den
## Hooking-Slot → automatisch verbunden, Abhängen per Taste (auch
## während der Fahrt). Transport-Anhänger für Cargo. Berlin:
## Kiez-Spedition — Cargo-Anhänger an Wagen hängen, Fracht zu
## Ziel-POI liefern. Eine Wahrheit für Haken/Folgen/Belohnung.
## ============================================================

const HITCH_RANGE := 4.0          # m rückwärts an den Anhänger
const HITCH_MAX_SPEED := 3.0      # m/s langsam hängen
const FOLLOW_DIST := 5.5          # m Abstand hinter dem Wagen
const DROP_RADIUS := 9.0          # m Ziel-Abgaberadius
const DROP_MAX_SPEED := 2.0       # m/s Stillstand für Abgabe
const UNHITCH_SPEED := 16.0       # m/s harter Ruck löst den Haken
const TARGET_MIN := 80.0          # m minimale Ziel-Distanz
const TARGET_MAX := 180.0         # m maximale Ziel-Distanz (steigt mit Level)
const BASE_REWARD := 40           # € × (L+1)²
const TIME_BASE := 120.0          # s Zeitlimit Stufe 1
const TIME_PER_LEVEL := 20.0      # s + je Stufe


## Belohnung Stufe L: 40·(L+1)² (L1=160, L3=640).
static func reward_for_level(level: int) -> int:
	var l := maxi(1, level)
	return BASE_REWARD * (l + 1) * (l + 1)


## Zeitlimit Stufe L.
static func time_for_level(level: int) -> float:
	return TIME_BASE + TIME_PER_LEVEL * float(maxi(1, level) - 1)


## Hängen möglich (nah + langsam)?
static func can_hitch(dist: float, speed: float) -> bool:
	return dist <= HITCH_RANGE and speed <= HITCH_MAX_SPEED


## Abgabe möglich (in Zone + Stillstand)?
static func can_drop(dist: float, speed: float) -> bool:
	return dist <= DROP_RADIUS and speed <= DROP_MAX_SPEED


## Ziel-Position: Ring um den Spieler, auf Straße (Raster wie TowLib).
static func target_pos(player_pos: Vector3, rng: RandomNumberGenerator, level: int) -> Vector3:
	var l := maxi(1, level)
	var reach := lerpf(TARGET_MIN, TARGET_MAX, clampf(float(l - 1) / 5.0, 0.0, 1.0))
	var ang := rng.randf() * TAU
	var r := reach * rng.randf_range(0.7, 1.0)
	var p := player_pos + Vector3(cos(ang) * r, 0.0, sin(ang) * r)
	p.x = roundf(p.x / 4.0) * 4.0
	p.z = roundf(p.z / 4.0) * 4.0
	return p
