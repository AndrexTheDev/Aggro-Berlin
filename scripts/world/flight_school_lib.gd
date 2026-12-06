class_name FlightSchoolLib
extends RefCounted
## ============================================================
## FlightSchoolLib — EINE Flugschul-Rechnung (Phase 17)
## ------------------------------------------------------------
## Reine Statik für Ring-Kurs und Sprung-Bewertung (Physik + Anzeige
## + Test). Muster: dreed47/simworks (MIT, Flug-Ringe) + GTA-SA-
## Flugschule „Parachute onto Target" (Medaillen nach Position).
## ============================================================

const RING_COUNT := 5
const RING_RADIUS := 9.0        # Erkennungs-Radius zum Durchfliegen (m)
const RING_SPACING := 55.0      # Abstand der Ringe (m)
const RING_HEIGHT := 45.0       # Kurs-Höhe über Grund (m)
const JUMP_HEIGHT := 80.0       # Absprunghöhe über dem Ziel (m)
const RING_REWARD := 800        # € für den ganzen Rundflug
## Sprung-Medaillen nach Distanz zum Zielzentrum (GTA-SA Position Score).
const GOLD_DIST := 3.0
const SILVER_DIST := 8.0
const BRONZE_DIST := 20.0
const GOLD_CASH := 600
const SILVER_CASH := 400
const BRONZE_CASH := 200

enum Challenge { NONE, RINGS, JUMP }


## Ring-Positionen: ein gerader Kurs auf +X ab dem Basispunkt, auf Höhe.
static func ring_positions(base: Vector3) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for i in RING_COUNT:
		out.append(base + Vector3(float(i) * RING_SPACING, RING_HEIGHT, 0.0))
	return out


## Sprung-Bewertung: Distanz zum Zentrum -> Medaille + Belohnung.
static func jump_score(distance: float) -> Dictionary:
	if distance <= GOLD_DIST:
		return {"medal": "gold", "cash": GOLD_CASH}
	if distance <= SILVER_DIST:
		return {"medal": "silber", "cash": SILVER_CASH}
	if distance <= BRONZE_DIST:
		return {"medal": "bronze", "cash": BRONZE_CASH}
	return {"medal": "daneben", "cash": 0}


## Horizontal-Distanz zum Ziel (Höhe zählt nicht — nur die Matte).
static func jump_distance(land_pos: Vector3, target: Vector3) -> float:
	var d := land_pos - target
	d.y = 0.0
	return d.length()
