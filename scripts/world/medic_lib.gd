class_name MedicLib
extends RefCounted
## ============================================================
## MedicLib — EINE Rettungsdienst-Rechnung (Phase 18)
## ------------------------------------------------------------
## Reine Statik: Stufen-Belohnung (quadratisch, GTA-VC-Formel
## 50 × Level²), Zeitlimit pro Stufe, Zeitbonus beim Abholen.
## GTA-Soll: Paramedic (GTA III/VC/SA) — Patient abholen, ins
## Krankenhaus liefern, Zeitlimit, Fehlschlag bei Timeout/Aussteigen.
## Muster: EAGLEYECORP/the-game-of-life (MIT, Taxi abholen→liefern).
## ============================================================

const REWARD_BASE := 50         # 50 × Level² (GTA Vice City)
const PICKUP_RADIUS := 6.0      # so nah muss der Krankenwagen an den Patienten
const DELIVER_RADIUS := 11.0    # so nah an die Krankenhaus-Tür
const PICKUP_BONUS := 20.0      # Zeitbonus beim Abholen (s)
const PATIENT_MIN := 60.0       # Patienten-Spawn min. Distanz (m)
const PATIENT_MAX := 160.0      # max. Distanz (m)


## Belohnung für eine abgeschlossene Stufe (quadratisch).
static func reward_for_level(level: int) -> int:
	return REWARD_BASE * level * level


## Zeitlimit für eine Stufe (höhere Stufen = etwas mehr Zeit, aber
## Patienten spawnen weiter weg).
static func time_for_level(level: int) -> float:
	return 80.0 + 10.0 * float(level)


## Patienten-Position: auf einer Straßenzeile, zufällige Distanz/Richtung.
static func patient_pos(player_pos: Vector3, rng: RandomNumberGenerator) -> Vector3:
	var row := int(round(player_pos.z / WorldChunk.CHUNK_SIZE))
	while row % 4 != 0:
		row += 1
	var along := rng.randf_range(PATIENT_MIN, PATIENT_MAX) * (1.0 if rng.randf() < 0.5 else -1.0)
	var side := rng.randf_range(-3.0, 3.0)
	return Vector3(player_pos.x + along, 0.1, row * WorldChunk.CHUNK_SIZE + side)
