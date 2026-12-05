class_name BikeLib
extends RefCounted
## ============================================================
## BikeLib — EINE Motorrad-Rechnung (Phase 16)
## ------------------------------------------------------------
## Reine Statik für Physik UND HUD/Test (eine Wahrheit, wie WaterLib/
## FlightLib). Muster: Motorrad-Neigung θ = atan(v²/(g·r)) aus dem
## CC0-Repo nano13/GodotFirstPersonController (nur die Idee, eigener
## Code). Stabile, kippsichere Umsetzung: Neigung als Zielwinkel,
## Wheelie als begrenzter Nick-Winkel, Selbstaufrichtung.
## ============================================================

const GRAVITY := 9.8
const WHEELBASE := 1.35          # Radstand (m)
const MAX_LEAN := 0.70           # ~40° maximale Kurvenneigung (rad)
const LEAN_RESPONSE := 6.0       # wie schnell die Neigung dem Ziel folgt (1/s)
const LEAN_STIFFNESS := 14.0     # Aufricht-Feder (1/s²)
const LEAN_DAMPING := 5.0        # Roll-Dämpfung (1/s)
const WHEELIE_MIN_SPEED := 3.0   # ab hier darf das Vorderrad hoch (m/s)
const WHEELIE_MAX_PITCH := 0.45  # ~26° maximaler Wheelie-Winkel (rad)
const WHEELIE_RESPONSE := 3.0    # wie schnell der Wheelie hochkommt (1/s)
const TOP_SPEED := 34.0          # m/s (~122 km/h)
const CRASH_SPEED := 14.0        # harter Aufprall = Abwurf (m/s)


## Kurvenradius aus Lenkung (rad). Kleine Lenkung = riesiger Radius (geradeaus).
static func turn_radius(steer: float) -> float:
	var s := absf(sin(steer))
	if s < 0.001:
		return 10000.0
	return WHEELBASE / s


## Ziel-Neigungswinkel in der Kurve. Vorzeichen = Lenkrichtung, wächst
## quadratisch mit der Geschwindigkeit. Bei Tempo 0 aufrecht.
static func lean_angle(speed: float, steer: float) -> float:
	if speed < 0.5:
		return 0.0
	var r := turn_radius(steer)
	var theta := atan(speed * speed / (GRAVITY * r))
	return clampf(theta, 0.0, MAX_LEAN) * signf(steer)


## Wheelie-Bedingung: hartes Gas bei Tempo hebt das Vorderrad.
static func wants_wheelie(throttle: float, speed: float) -> bool:
	return throttle > 0.7 and speed >= WHEELIE_MIN_SPEED and speed < TOP_SPEED * 0.6


## Ziel-Nickwinkel (Wheelie). Positiv = Nase hoch.
static func wheelie_angle(throttle: float, speed: float) -> float:
	if not wants_wheelie(throttle, speed):
		return 0.0
	return WHEELIE_MAX_PITCH


## Roll-Winkel aus dem Basis-Transform (für Selbstaufrichtung/HUD).
static func roll_of(basis: Basis) -> float:
	return atan2(basis.x.y, basis.y.y)


## HUD-Geschwindigkeit in km/h.
static func speed_kmh(speed: float) -> float:
	return speed * 3.6
