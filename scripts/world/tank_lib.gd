class_name TankLib
extends RefCounted
## ============================================================
## TankLib — EINE Panzer-Rechnung (Phase 22)
## ------------------------------------------------------------
## GTA5-Rhino (IGN/GTABase/Orcz): ~60 t, langsam aber extrem robust,
## 120-mm-Kanone mit Explosivgeschoss (ein Treffer zerlegt ungeschützte
## Fahrzeuge), Ketten zermalmen Autos, Turm folgt der Kamera.
## Spiel-Parität: Kugeln nur 5 % Schaden (praktisch kugelsicher),
## Explosionen voll → 2–4 Treffer bis zum Aus (GTA: 4 Raketen).
## Reine Statik für headless Tests. Muster: kidscancode/topdown_tanks
## (MIT, Turm-zielt-Idee) — komplett eigener Code.
## ------------------------------------------------------------
## PERFORMANCE: nur Zahlen. Der Panzer ist 1 RigidBody + ~4 Draw Calls,
## die Granate ein Raycast-Flug (kein Physik-Body pro Schuss).
## ============================================================

const TANK_MASS := 12000.0      # kg Spielwert (Rhino ~60 t, komprimiert)
const ENGINE_FORCE := 90000.0   # N Antriebskraft
const MAX_SPEED := 12.0         # m/s ≈ 43 km/h (Rhino: langsam)
const REVERSE_SPEED := 5.0      # m/s rückwärts
const TURN_TORQUE := 60000.0    # N·m Gier (Standdrehen langsamer)
const SHELL_SPEED := 70.0       # m/s Granaten-Flug (gerade Linie)
const SHELL_LIFE := 4.0         # s maximale Flugzeit
const SHELL_RADIUS := 8.0       # m Explosionsradius
const SHELL_DAMAGE := 160.0     # Schaden im Zentrum (NPCs tot, Autos zerlegt)
const SHELL_FORCE := 30.0       # Explosions-Impuls (Gore-Δv im Zentrum, m/s)
const RELOAD_TIME := 2.5        # s Nachladen
const BULLET_FACTOR := 0.05     # Kugelschutz: nur 5 % Schaden
const EXPLOSION_FACTOR := 1.0   # Explosionen wirken voll (2–4 Treffer)
const TANK_HEALTH := 100.0
const CRUSH_MIN_SPEED := 5.0    # m/s — ab hier zermalmen die Ketten
const CRUSH_MASS_RATIO := 0.5   # nur Bodies unter dieser Masse gelten als Opfer
const TANK_PRICE := 250000      # € (WarStock)
const DELIVERY_DIST := 10.0     # m Lieferung vor den Spieler


## Schaden nach Panzerung: Kugeln fast wirkungslos, Explosionen voll.
static func damage_after_armor(amount: float, type: String) -> float:
	if type == "explosion" or type == "ram":
		return amount * EXPLOSION_FACTOR
	return amount * BULLET_FACTOR


## Verbleibende HP nach einem Treffer (für Tests/Anzeige).
static func health_after_hit(health: float, amount: float, type: String) -> float:
	return health - damage_after_armor(amount, type)


## Zermalmt der Panzer dieses Opfer? (leichter + schnell genug)
static func can_crush(victim_mass: float, tank_speed: float) -> bool:
	return tank_speed >= CRUSH_MIN_SPEED and victim_mass < TANK_MASS * CRUSH_MASS_RATIO


## Crush-Impuls: skaliert mit Tempo und Opfer-Masse (weggeschleudert).
static func crush_impulse(victim_mass: float, tank_speed: float, dir: Vector3) -> Vector3:
	var d := dir.normalized()
	return d * victim_mass * tank_speed * 1.5 + Vector3.UP * victim_mass * tank_speed * 0.3


## Mündungsposition: Rohr-Spitze in Weltkoordinaten (Turm yaw + Rohr pitch).
static func muzzle_position(turret_origin: Vector3, yaw: float, pitch: float, barrel_len: float) -> Vector3:
	var dir := Vector3(-sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch))
	return turret_origin + dir * barrel_len


## Lieferzeit/Preis-Helfer für WarStock (eine Wahrheit).
static func delivery_position(player_pos: Vector3, player_basis: Basis) -> Vector3:
	var fwd := -player_basis.z
	fwd.y = 0.0
	if fwd.length() < 0.01:
		fwd = Vector3.FORWARD
	return player_pos + fwd.normalized() * DELIVERY_DIST + Vector3(0, 1.2, 0)
