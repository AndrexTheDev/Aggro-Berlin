class_name TowLib
extends RefCounted
## ============================================================
## TowLib — EINE Abschlepp-Rechnung (Phase 23)
## ------------------------------------------------------------
## GTA5 Tonya „Pulling Favors" (GTA Wiki/VGFAQ): Abschleppwagen,
## Haken ans liegengebliebene Auto, zur Verwahrstelle bringen, Gold
## bei Zeit + ohne Abreißen. Spiel: Belohnung 50×(L+1)² (wie
## Feuerwehr/Rettung), Haken automatisch bei Nähe+Langsam, Abgabe
## in der Zone bei Stillstand. Reine Statik für headless Tests.
## ============================================================

const REWARD_BASE := 50         # 50 × (Level+1)²
const HOOK_RANGE := 6.5         # m — Haken greift automatisch
const HOOK_MAX_SPEED := 3.0     # m/s — nur langsam haken
const DROP_RADIUS := 9.0        # m Abgabezone
const DROP_MAX_SPEED := 1.5     # m/s — Stillstand für Abgabe
const TARGET_MIN := 60.0        # m Ziel-Pannenwagen min. Distanz
const TARGET_MAX := 140.0       # m max.
const FOLLOW_DIST := 5.5        # m abgeschlepptes Auto hinter dem Wagen
const TIME_BASE := 90.0         # s Zeitlimit Stufe 1
const TIME_PER_LEVEL := 15.0    # s + pro Stufe


## Belohnung für eine abgeschlossene Stufe.
static func reward_for_level(level: int) -> int:
	return REWARD_BASE * (level + 1) * (level + 1)


## Zeitlimit für eine Stufe.
static func time_for_level(level: int) -> float:
	return TIME_BASE + TIME_PER_LEVEL * float(level)


## Haken greift: nah genug + langsam genug.
static func can_hook(dist: float, truck_speed: float) -> bool:
	return dist <= HOOK_RANGE and truck_speed <= HOOK_MAX_SPEED


## Abgabe: in der Zone + Stillstand.
static func can_drop(dist_to_zone: float, truck_speed: float) -> bool:
	return dist_to_zone <= DROP_RADIUS and truck_speed <= DROP_MAX_SPEED


## Position des Pannenwagens: auf einer Straßenzeile, zufällige Distanz.
static func target_pos(player_pos: Vector3, rng: RandomNumberGenerator) -> Vector3:
	var row := int(round(player_pos.z / WorldChunk.CHUNK_SIZE))
	while row % 4 != 0:
		row += 1
	var along := rng.randf_range(TARGET_MIN, TARGET_MAX) * (1.0 if rng.randf() < 0.5 else -1.0)
	var side := rng.randf_range(-3.0, 3.0)
	return Vector3(player_pos.x + along, 0.0, row * WorldChunk.CHUNK_SIZE + side)
