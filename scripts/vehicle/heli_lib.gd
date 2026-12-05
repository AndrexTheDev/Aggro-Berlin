class_name HeliLib
extends RefCounted
## ============================================================
## HeliLib — EINE Hubschrauber-Rechnung (Phase 17)
## ------------------------------------------------------------
## Reine Statik für Physik UND HUD/Test (eine Wahrheit, wie FlightLib).
## Muster aus godot-aircraft-plugin/rotorlift (MIT, nur Idee) + die
## Forum-Lehre: Auftrieb ZENTRAL angreifen (apply_central_force),
## sonst rollt der Heli unkontrolliert. Neigung nur über Momente.
## ------------------------------------------------------------
## Kernideen:
##  1) Kollektiv steuert Auftriebsstärke entlang der Hochachse.
##     Schweben wenn Auftrieb = Gewicht (hover_collective).
##  2) Zyklisch neigt den Rumpf -> Auftriebsvektor kippt -> Horizontalflug.
##  3) Heckrotor giert. Selbst-Nivellierung hält den Heli schwebbar.
## ============================================================

const GRAVITY := 9.8
const MASS := 1200.0
## Maximaler Auftrieb bei Kollektiv 1. Schweben liegt bei ~0.53.
const LIFT_FACTOR := 1.9
const MAX_LIFT := MASS * GRAVITY * LIFT_FACTOR
## Tempo-Deckel (Solver-Stabilität, wie beim Flugzeug).
const MAX_SPEED := 55.0
## Widerstandsbeiwerte in Körperachsen (x=Seite, y=hoch, z=Front).
const DRAG := Vector3(2.6, 3.6, 2.0)
## Trägheitsmomente EXPLIZIT (Godot würde sie aus den Shapes schätzen).
const INERTIA := Vector3(4200.0, 5200.0, 3200.0)   # Nicken, Gieren, Rollen
const ANGULAR_DAMP := 7000.0
const PITCH_TORQUE := 5200.0    # zyklisch vor/zurück
const ROLL_TORQUE := 5200.0     # zyklisch links/rechts
const YAW_TORQUE := 4200.0      # Heckrotor
## Selbst-Nivellierung (Stabilitätshilfe): ohne Input waagerecht.
const LEVEL_STIFFNESS := 5200.0
const LEVEL_DAMP := 2600.0
## Kollektiv-Änderung pro Sekunde (Shift hoch / Strg runter).
const COLLECTIVE_RATE := 0.6
## Härtester Aufschlag, den die Kufen wegstecken (m/s).
const MAX_LANDING_RATE := 5.0
const CRASH_SPEED := 18.0


## Auftrieb entlang der Körper-Hochachse. Kollektiv 0..1.
static func lift_force(basis: Basis, collective: float) -> Vector3:
	return basis.y * (clampf(collective, 0.0, 1.0) * MAX_LIFT)


## Kollektiv-Stellung, bei der Auftrieb = Gewicht (Schweben).
static func hover_collective() -> float:
	return 1.0 / LIFT_FACTOR


## Widerstand: komponentenweises Quadrat in Körperachsen (Vorzeichen bleibt).
static func drag_force(basis: Basis, velocity: Vector3) -> Vector3:
	var lv := basis.inverse() * velocity
	var dv := Vector3(
		lv.x * absf(lv.x) * DRAG.x,
		lv.y * absf(lv.y) * DRAG.y,
		lv.z * absf(lv.z) * DRAG.z)
	return basis * (-dv)


## Nickwinkel (Nase hoch = positiv) aus dem Basis-Transform.
static func pitch_of(basis: Basis) -> float:
	return asin(clampf(-basis.z.y, -1.0, 1.0))


## Rollwinkel aus dem Basis-Transform.
static func roll_of(basis: Basis) -> float:
	return atan2(basis.x.y, basis.y.y)


## Landung: zu hart = Crash.
static func landing_is_safe(descent_rate: float) -> bool:
	return descent_rate <= MAX_LANDING_RATE


## Aufschlagschaden in HP (0 bei weicher Landung).
static func landing_damage(descent_rate: float) -> float:
	if landing_is_safe(descent_rate):
		return 0.0
	return clampf((descent_rate - MAX_LANDING_RATE) * 9.0, 0.0, 100.0)


## HUD-Geschwindigkeit in km/h.
static func speed_kmh(speed: float) -> float:
	return speed * 3.6
