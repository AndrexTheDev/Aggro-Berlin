class_name ValidationConfig
extends RefCounted
## ============================================================
## ValidationConfig — zentrale Konfiguration des Validierungs-
## Frameworks (Asset/Layout/Physik, Phase "Validate").
## ------------------------------------------------------------
## EINE Wahrheit für alle Schwellenwerte. Validatoren lesen AUS-
## SCHLIESSLICH von hier — wer einen Wert ändern will, ändert ihn
## hier (dokumentiert in docs/VALIDATION.md).
##
## Kategorien (Meta "validation_category" am Asset-Root):
##   vehicle · vehicle_2wheeler · pedestrian · building_small
##   building_large · prop_tree · prop_street · prop_world · road_segment
## Assets ohne Meta laufen nur durch generische Checks
## (Skala/Determinante), NICHT durch Größenprofile → keine
## False-Positives auf fremden Nodes.
## ============================================================

## Größenfaktor-Härte (User-Vorgabe): Ist/Soll-Mitte je Achse
## < 0.25 oder > 4.0 → immer ERROR, egal was das Profil erlaubt.
const SCALE_FACTOR_ERROR_MIN := 0.25
const SCALE_FACTOR_ERROR_MAX := 4.0

## Basis-Spaltenlängen eines Nodes (= lokale Skala). Darunter/darüber
## ist die Basis strukturell kaputt (Spiegelung/Explosion).
const ABS_SCALE_MIN := 0.001
const ABS_SCALE_MAX := 100.0

## y-Höhenübergang an Straßen/Gehwegen/Chunk-Grenzen — darüber = Befund.
const HEIGHT_TRANSITION_MAX := 0.15

## AABB-Überlappung mit Margin (m) für Layout-Checks.
const OVERLAP_MARGIN := 0.5

## Räumliche Hash-Zellgröße für paarweise Überlappung (m).
const SPATIAL_CELL := 32.0

## Collider-gegen-Visual-AABB Volumen-Verhältnis (Physik-Check):
##   < TINY  → „Collider winzig" (WARN)
##   > HUGE  → „Collider riesig" (WARN)
##   > HUGE_ERROR → (ERROR)
const COLLIDER_TINY_RATIO := 0.05
const COLLIDER_HUGE_RATIO := 4.0
const COLLIDER_HUGE_ERROR_RATIO := 8.0

## Raycast von oben (Spawn-Bodenprüfung).
const GROUND_RAY_UP := 60.0
const GROUND_RAY_DOWN := 120.0
## |Treffer-y − Spawn-y| darüber = WARN (Spawn schwebt/eingesunken).
const GROUND_HIT_MAX_DELTA := 1.5

## Capsule-Freiraum je Kategorie (Spawn-/Wegpunkt-Check).
const CLEARANCE_RADIUS := {"vehicle": 0.9, "pedestrian": 0.45, "default": 0.6}
const CLEARANCE_HEIGHT := {"vehicle": 2.0, "pedestrian": 1.8, "default": 1.6}

## Kategorie-Profile. Je Profil:
##   min / max         : erwartetes AABB-Intervall je Achse (lokaler Raum
##                       des Asset-Roots, X/Y/Z). Erwartete Ist-Spanne =
##                       [max/1.33 … min*1.33] → außerhalb = WARN.
##   check_factor      : false → Ist/Soll-Mitte-Faktor-Check entfällt
##                       (Strecken-Profile wie road_segment).
##   pivot_mode        : "ground_zero"     → Welt-AABB-Unterkante muss ≈ y=0 stehen
##                       "origin_relative" → LOKALE AABB-Unterkante muss
##                                          ≈ 0 am Ursprung liegen
##   max_pivot_offset  : tolerierter Abstand der AABB-Unterkante zur
##                       Pivot-Erwartung (m). Darüber = ERROR (>4x = ERROR,
##                       sonst WARN).
const PROFILES: Dictionary = {
	"vehicle": {
		"min": Vector3(1.4, 0.9, 2.8), "max": Vector3(2.3, 1.9, 5.0),
		"check_factor": true, "pivot_mode": "ground_zero", "max_pivot_offset": 0.55,
	},
	"vehicle_2wheeler": {
		# Motorrad/Moped (SandboxBike): schmale Silhouette, deutlich
		# kleiner als Pkw — war fälschlich als „vehicle“ getaggt.
		"min": Vector3(0.35, 1.0, 1.3), "max": Vector3(0.8, 2.3, 2.8),
		"check_factor": true, "pivot_mode": "ground_zero", "max_pivot_offset": 0.55,
	},
	"pedestrian": {
		# Tiefe z: 0.25 m statt 0.35 m. Die Profile stammen aus der Zeit der
		# prozeduralen Kastenfiguren; die GLB-Menschen (Phase 52) sind in der
		# Stand-Animation 0,24–0,40 m tief (22 Modelle vermessen, 2026-12-07).
		# Breite x bleibt 0.35 m: 0,46–0,58 m in der Stand-Animation.
		"min": Vector3(0.35, 1.2, 0.25), "max": Vector3(0.9, 2.2, 0.8),
		"check_factor": true, "pivot_mode": "origin_relative", "max_pivot_offset": 0.35,
	},
	"building_small": {
		"min": Vector3(8.0, 5.0, 5.5), "max": Vector3(17.0, 19.0, 12.0),
		"check_factor": true, "pivot_mode": "ground_zero", "max_pivot_offset": 0.1,
	},
	"building_large": {
		"min": Vector3(13.0, 6.0, 9.0), "max": Vector3(30.0, 28.0, 21.0),
		"check_factor": true, "pivot_mode": "ground_zero", "max_pivot_offset": 0.1,
	},
	"prop_tree": {
		"min": Vector3(0.5, 2.0, 0.5), "max": Vector3(7.0, 12.0, 7.0),
		"check_factor": true, "pivot_mode": "origin_relative", "max_pivot_offset": 0.2,
	},
	"prop_world": {
		"min": Vector3(0.5, 0.5, 0.5), "max": Vector3(10.0, 9.0, 10.0),
		"check_factor": false, "pivot_mode": "ground_zero", "max_pivot_offset": 0.25,
	},
	"prop_street": {
		"min": Vector3(0.1, 0.1, 0.1), "max": Vector3(1.6, 1.7, 1.6),
		# Factor bewusst aus: flache/gestreckte Props (liegender Reifen
		# 0.72×0.14×0.72, Heizkörper 1.2×0.9×0.2) erfüllen die
		# Würfel-Mitten-Heuristik strukturell nicht — wie road_segment.
		# Intervall- + Pivot-Checks bleiben aktiv.
		"check_factor": false, "pivot_mode": "origin_relative", "max_pivot_offset": 0.65,
	},
	"road_segment": {
		"min": Vector3(6.0, 0.01, 6.0), "max": Vector3(70.0, 0.6, 70.0),
		"check_factor": false, "pivot_mode": "origin_relative", "max_pivot_offset": 0.2,
	},
}


static func profile(category: String) -> Dictionary:
	return PROFILES.get(category, {})


static func known_categories() -> Array:
	return PROFILES.keys()
