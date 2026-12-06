class_name GrenadeLib
extends RefCounted
## ============================================================
## GrenadeLib — EINE Flugrechnung für Vorschau und Wurf (Phase 14)
## ------------------------------------------------------------
## Kernregel aus der Wurf-Recherche: die Bogen-Vorschau muss exakt
## dem echten Flug entsprechen. Deshalb rechnen BEIDE aus dieser
## einen Funktion — die Parität wird im Test geprüft, nicht behauptet.
## ------------------------------------------------------------
## PERFORMANCE: reine Mathematik, keine Nodes. Vorschau = 24 Punkte,
## nur solange die Wurf-Taste gehalten wird. Der echte Wurf ist ein
## RigidBody3D, dessen Startgeschwindigkeit aus derselben Formel kommt.
## ============================================================

const GRAVITY := 9.8
const THROW_SPEED := 17.0
const LOB_UP := 0.32            # Anteil Aufwärts-Anteil beim Wurf
const FUSE_TIME := 3.0
const PREVIEW_POINTS := 24
const PREVIEW_STEP := 0.08
const BLAST_RADIUS := 5.0
const BLAST_FORCE := 90.0
const BOUNCE_KEEP := 0.42       # Restgeschwindigkeit nach Aufschlag
const MAX_BOUNCES := 2
const START_PRICE := 45


## Startgeschwindigkeit aus Blickrichtung — identisch für Vorschau/Wurf.
static func launch_velocity(dir: Vector3, power: float = 1.0) -> Vector3:
	var d := dir.normalized()
	var v := d * THROW_SPEED * power
	v.y += THROW_SPEED * LOB_UP * power
	return v


## Position nach t Sekunden (ballistisch, ohne Luftwiderstand).
static func point_at(origin: Vector3, vel: Vector3, t: float) -> Vector3:
	return origin + vel * t + Vector3(0, -0.5 * GRAVITY * t * t, 0)


## Vorschau-Punkte bis zum ersten Aufschlag (oder Ende des Budgets).
## Liefert {points: PackedVector3Array, landing: Vector3, hit: bool}.
static func preview(space: PhysicsDirectSpaceState3D, origin: Vector3, dir: Vector3,
		power: float = 1.0, exclude: Array[RID] = []) -> Dictionary:
	var vel := launch_velocity(dir, power)
	var pts := PackedVector3Array()
	var prev := origin
	var landing := origin
	var hit := false
	var q := PhysicsRayQueryParameters3D.create(origin, origin, 1 | 4 | 16)
	q.exclude = exclude
	for i in PREVIEW_POINTS:
		var t := float(i + 1) * PREVIEW_STEP
		var p := point_at(origin, vel, t)
		q.from = prev
		q.to = p
		var res := space.intersect_ray(q)
		if not res.is_empty():
			landing = res["position"]
			pts.append(landing)
			hit = true
			break
		pts.append(p)
		landing = p
		prev = p
	return {"points": pts, "landing": landing, "hit": hit}


## Aufschlagsgeschwindigkeit nach n Abprallern (für den echten Wurf).
static func bounce_velocity(vel: Vector3, normal: Vector3) -> Vector3:
	var reflected := vel.bounce(normal)
	return reflected * BOUNCE_KEEP
