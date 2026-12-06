class_name FlightLib
extends RefCounted
## ============================================================
## FlightLib — EINE Flugrechnung für Physik und Anzeige (Phase 15)
## ------------------------------------------------------------
## Muster aus godot-simplified-flightsim (MIT) und gd-flight (MIT),
## siehe docs/PHASE15_RESEARCH.md. Kein Fremdcode, eigene Rechnung.
## ------------------------------------------------------------
## Die drei übernommenen Kernideen:
##  1) Wind in Körperachsen zerlegen und QUADRIEREN — Auftrieb und
##     Widerstand wachsen quadratisch zur Geschwindigkeit.
##  2) Auftrieb an EINEM Punkt, Flügel symmetrisch angenommen.
##  3) Widerstand HINTER dem Schwerpunkt angreifen: das richtet das
##     Flugzeug von selbst in die Strömung aus (Federn am Pfeil) und
##     ersetzt die komplette Leitwerks-Aerodynamik.
## ------------------------------------------------------------
## PERFORMANCE: reine Mathematik, keine Nodes, keine Allokation pro
## Frame außer dem Ergebnis-Dictionary (einmal pro Flugzeug).
## ============================================================

const GRAVITY := 9.8
const MASS := 900.0
## Auftrieb pro (m/s)² bei Beiwert 1. Muss größer als der Front-Widerstand
## sein, sonst hebt das Flugzeug nie ab (harte Test-Invariante).
const LIFT_FACTOR := 14.0
## Grundauftrieb bei Anstellwinkel 0 (gewölbtes Profil) + Steigung bis Stall.
const CL_0 := 0.28
const CL_SLOPE := 0.90
const STALL_ANGLE := 0.2618          # 15°
## Widerstandsbeiwerte in Körperachsen: x = Seite, y = hoch/runter,
## z = Front. Front muss am kleinsten sein (Flügelform).
const DRAG := Vector3(1.6, 4.2, 0.42)
## Widerstand greift so weit HINTER dem Schwerpunkt an (Selbstaufrichtung).
const DRAG_POINT_DIST := 1.6
## Schub 4200→5000 N (2026-12-06, Tempelhof-Balance): R(v) ≈ 600+4,75·v+3,0·v² N
## (CI-Messwerte) fraß ~80 % des Schubs — der Vogel rotierte erst ~246 m weit,
## hinter dem 260-m-Bahnende. Mit 5000 N rotiert er bei ~160 m (gerechnet).
const THRUST := 5000.0
## Tempo-Deckel: bei absurdem Widerstand kippt der 60-Hz-Solver.
const MAX_SPEED := 75.0
## Trägheitsmomente EXPLIZIT setzen. Godot würde sie aus den Shapes
## schätzen (11 m Spannweite -> riesiges Roll-Trägheit), damit wäre
## das Flugverhalten nicht reproduzierbar. Mit festen Werten gilt:
## Ziel-Drehrate = Drehmoment / ANGULAR_DAMP, Zeitkonstante = I / DAMP.
const INERTIA := Vector3(3000.0, 4000.0, 2000.0)   # Nicken, Gieren, Rollen
const ANGULAR_DAMP := 6000.0
const PITCH_TORQUE := 3600.0    # -> 0,60 rad/s
const ROLL_TORQUE := 9000.0     # -> 1,50 rad/s
const YAW_TORQUE := 2400.0      # -> 0,40 rad/s
## Rollreibung am Boden (Bugrad + Reifen).
const ROLL_FRICTION := 0.02
## Ruder brauchen Fahrt. Unter 8 m/s ist kaum Wirkung.
const CONTROL_REF_SPEED := 25.0
const CONTROL_MIN := 0.10
## Härtester Aufschlag, den das Fahrwerk noch wegsteckt (m/s).
const MAX_LANDING_RATE := 4.5
const CRASH_SPEED := 22.0


## Auftriebsbeiwert über Anstellwinkel: linear bis zum Strömungsabriss,
## danach Einbruch Richtung flacher Platte. Vorzeichen bleibt erhalten.
static func lift_coeff(aoa: float) -> float:
	var a := absf(aoa)
	var s := 1.0 if aoa >= 0.0 else -1.0
	if a <= STALL_ANGLE:
		return CL_0 + s * (a / STALL_ANGLE) * CL_SLOPE
	var over := clampf((a - STALL_ANGLE) / (PI * 0.5 - STALL_ANGLE), 0.0, 1.0)
	return lerpf(CL_0 + s * CL_SLOPE, s * 0.40, over)


static func is_stalled(aoa: float) -> bool:
	return absf(aoa) > STALL_ANGLE


## Anstellwinkel: Winkel zwischen Rumpf-Vorwärts und Strömung.
## Sinkt das Flugzeug in seiner eigenen Hochachse, kommt die Luft von
## unten -> positiver Anstellwinkel -> Auftrieb.
static func angle_of_attack(basis: Basis, velocity: Vector3) -> float:
	var lv := basis.inverse() * velocity
	var fwd_speed := -lv.z
	if fwd_speed < 0.5:
		return 0.0
	return atan2(-lv.y, fwd_speed)


## Vorwärtsfahrt in km/h (fürs HUD).
static func airspeed_kmh(basis: Basis, velocity: Vector3) -> float:
	return maxf(0.0, -(basis.inverse() * velocity).z) * 3.6


## Ruderausschlag wirkt nur mit Fahrt über den Flächen.
static func control_effect(forward_speed: float) -> float:
	return clampf(forward_speed / CONTROL_REF_SPEED, CONTROL_MIN, 1.0)


## Alle Kräfte in einem Rutsch. Wird von der Physik UND von der
## Anzeige/Vorschau benutzt — eine Wahrheit.
static func forces(basis: Basis, velocity: Vector3, throttle: float) -> Dictionary:
	var lv := basis.inverse() * velocity
	var fwd_speed := maxf(0.0, -lv.z)
	var aoa := angle_of_attack(basis, velocity)
	var cl := lift_coeff(aoa)
	var lift := basis.y * (LIFT_FACTOR * fwd_speed * fwd_speed * cl)
	# Komponentenweises Quadrat erhält das Vorzeichen (kein w*w).
	var dv := Vector3(
		lv.x * absf(lv.x) * DRAG.x,
		lv.y * absf(lv.y) * DRAG.y,
		lv.z * absf(lv.z) * DRAG.z)
	var drag := basis * (-dv)
	var thrust := -basis.z * (clampf(throttle, 0.0, 1.0) * THRUST)
	return {
		"lift": lift,
		"drag": drag,
		"thrust": thrust,
		"drag_offset": basis * Vector3(0.0, 0.0, DRAG_POINT_DIST),
		"aoa": aoa,
		"forward_speed": fwd_speed,
		"stalled": is_stalled(aoa),
		"lift_coeff": cl,
	}


## Geschwindigkeit, bei der der Auftrieb das Gewicht trägt — im
## Horizontalflug (Anstellwinkel 0) und beim Rotieren mit 8°.
static func level_speed() -> float:
	return sqrt(MASS * GRAVITY / (LIFT_FACTOR * CL_0))


static func rotation_speed() -> float:
	var cl := lift_coeff(deg_to_rad(8.0))
	return sqrt(MASS * GRAVITY / (LIFT_FACTOR * cl))


## Theoretische Höchstgeschwindigkeit: Schub = Front-Widerstand.
static func top_speed() -> float:
	return sqrt(THRUST / DRAG.z)


## Landung: zu hart = Crash, auch wenn das Fahrwerk zuerst aufsetzt.
static func landing_is_safe(descent_rate: float, gear_down: bool) -> bool:
	var limit := MAX_LANDING_RATE if gear_down else MAX_LANDING_RATE * 0.45
	return descent_rate <= limit


## Aufschlagschaden in HP (0 bei weicher Landung).
static func landing_damage(descent_rate: float, gear_down: bool) -> float:
	if landing_is_safe(descent_rate, gear_down):
		return 0.0
	var over := descent_rate - (MAX_LANDING_RATE if gear_down else MAX_LANDING_RATE * 0.45)
	return clampf(over * 9.0, 0.0, 100.0)
