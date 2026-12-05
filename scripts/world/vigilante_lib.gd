class_name VigilanteLib
extends RefCounted
## ============================================================
## VigilanteLib — EINE Vigilante-Rechnung (Phase 21)
## ------------------------------------------------------------
## GTA-Vice-City-Vigilante (IGN/GTA Wiki): Polizei-Nebenjob, 12 Stufen,
## Belohnung 50×n², Zeitlimit pro Stufe, Verbrecherfahrzeug flieht,
## Aussteigen = Abbruch, Fail → Reset auf Stufe 1. Stufe 12 = Bonus.
## Reine Statik für headless Tests. Eine Wahrheit für Service/Test.
## Muster: GTA-Mechanik (Daten, kein Code) — komplett eigener Code.
## ------------------------------------------------------------
## PERFORMANCE: nur Zahlen. Der Service hält 1 Polizeiwagen + 1
## Verbrecher-Auto (Transform-animiert wie die Renn-KI, kein Physik-Body).
## ============================================================

const MAX_LEVEL := 12
const BASE_REWARD := 50         # 50 × n² (GTA Vice City)
const CATCH_RADIUS := 10.0      # m — so nah muss der Spieler ans Ziel
const CATCH_HOLD := 2.0         # s im Radius = verhaftet (rammen/stoppen)
const ESCAPE_DIST := 450.0      # m — weiter weg = entkommen (Fail)
const LEVEL12_BONUS := 2000     # Zusatz-Bonus nach Stufe 12 (GTA: Rüstung+)


## Belohnung für eine Stufe (50 × n²).
static func reward_for_level(n: int) -> int:
	return BASE_REWARD * n * n


## Zeitlimit pro Stufe (sinkt mit Stufe, Minimum 60 s).
static func time_for_level(n: int) -> float:
	return maxf(60.0, 180.0 - 10.0 * float(n - 1))


## Tempo des Verbrecher-Autos (steigt mit Stufe, Deckel 28 m/s).
static func criminal_speed(n: int) -> float:
	return minf(16.0 + 1.5 * float(n - 1), 28.0)


## Flucht-Zielpunkt: eine Straßenkreuzung (Raster k×256), weg vom Spieler.
## Wählt deterministisch-ish aus einem Kandidatenring die größte Distanz.
static func flee_target(from: Vector3, player: Vector3, rng: RandomNumberGenerator) -> Vector3:
	var best := from
	var best_d := -1.0
	for i in 6:
		var gx := roundf(from.x / 256.0) + float(rng.randi_range(-2, 2))
		var gz := roundf(from.z / 256.0) + float(rng.randi_range(-2, 2))
		var cand := Vector3(gx * 256.0, 0.0, gz * 256.0)
		var d := cand.distance_to(player)
		if d > best_d:
			best_d = d
			best = cand
	return best
