class_name CrowdLib
extends RefCounted
## ============================================================
## CrowdLib — Fern-Passanten (MultiMesh), reine Mathematik (Phase 31)
## ------------------------------------------------------------
## GTA V: die Stadt wirkt belebt durch viele Passanten. Berlin: ein
## MultiMesh (1 Draw Call) mit einfachen Humanoiden auf Gehwegen um
## den Spieler (40–120 m), Anzahl nach LifeLib-Dichte. Interaktive
## NPCs bleiben der NpcPool (nah); die Crowd ist die belebte Ferne.
## Eine Wahrheit für Budget/Radius — Logik UND Test.
## ============================================================

const MAX := 120              # max. Fern-Passanten (1 MultiMesh)
const RADIUS_MIN := 40.0      # m Mindestabstand (nah = echte NPCs)
const RADIUS_MAX := 120.0     # m Maximalabstand (Despawn darüber)
const RELOCATE_DIST := 25.0   # m Spieler-Bewegung → neu platzieren


## Anzahl Fern-Passanten für einen Dichte-Faktor (0..1).
static func count_for(density: float) -> int:
	return clampi(int(round(float(MAX) * clampf(density, 0.0, 1.0))), 0, MAX)


## Zufällige Gehweg-Position um den Spieler (Ring RADIUS_MIN..RADIUS_MAX).
static func ring_pos(center: Vector3, rng: RandomNumberGenerator) -> Vector3:
	var ang := rng.randf_range(0.0, TAU)
	var rad := rng.randf_range(RADIUS_MIN, RADIUS_MAX)
	return center + Vector3(cos(ang) * rad, 0.0, sin(ang) * rad)
