class_name ParachuteLib
extends RefCounted
## ============================================================
## ParachuteLib — EINE Schirm-Rechnung für Flug und Landeprognose
## ------------------------------------------------------------
## GTA5-Regeln (docs/PHASE15_RESEARCH.md):
##  * manuell öffnen, nie automatisch
##  * Öffnen dauert — unter Mindesthöhe rettet der Schirm nicht mehr
##  * Freifall ist steuerbar, nicht nur Flattern
##  * vor = schneller sinken, zurück = langsamer
##  * Flare (Shift) macht die Landung weich; ohne Flare tut es weh
##  * Einweg: nach der Landung ist der Schirm weg
## ------------------------------------------------------------
## Dieselbe Funktion speist die Spieler-Physik und die Landeprognose
## im HUD. Die Parität wird im Test geprüft, nicht behauptet.
## ------------------------------------------------------------
## PERFORMANCE: reine Mathematik. Die Prognose läuft nur mit offenem
## Schirm und nur alle 0,25 s, 40 Schritte zu 0,2 s.
## ============================================================

const OPEN_TIME := 0.9              # Sekunden bis voll offen
const MIN_OPEN_HEIGHT := 12.0       # darunter öffnet er nicht mehr rechtzeitig
const FREEFALL_SINK := 52.0         # Endgeschwindigkeit im freien Fall
const FREEFALL_GLIDE := 12.0        # Körperlage lenkt horizontal
const OPEN_SINK := 5.0              # Sinkrate voll offen, neutral
const OPEN_GLIDE := 7.0             # Vorwärtsfahrt voll offen
const PITCH_SINK_GAIN := 3.4        # W = schneller, S = langsamer
const PITCH_GLIDE_GAIN := 4.0
const FLARE_SINK := 1.5             # Präzisionslandung
const FLARE_GLIDE := 2.6
const TURN_SOFT := 0.85             # rad/s
const TURN_SHARP := 1.90
const RESPONSE := 2.6               # Trägheit der Kappe (1/s)
const PREDICT_STEP := 0.2
const PREDICT_STEPS := 40
const PRICE := 350
## Ab dieser Sinkrate tut die Landung weh (m/s).
const HARD_LANDING := 7.0
const FREEFALL_DAMAGE_START := 12.0  # ohne Schirm: ab hier Schaden
const FREEFALL_LETHAL := 26.0


## Öffnungsgrad 0..1 über die Zeit. Läuft über delta, NICHT über eine
## Schleife in einem Frame (klassischer Fallschirm-Anfängerfehler).
static func open_fraction(elapsed: float) -> float:
	return clampf(elapsed / OPEN_TIME, 0.0, 1.0)


## Sinkrate: interpoliert zwischen Freifall und offener Kappe.
## pitch_in: -1 = zurück (bremsen), +1 = vor (schneller).
static func sink_rate(open_frac: float, pitch_in: float, flare: bool) -> float:
	var open_sink := OPEN_SINK + clampf(pitch_in, -1.0, 1.0) * PITCH_SINK_GAIN
	if flare:
		open_sink = FLARE_SINK
	open_sink = maxf(0.8, open_sink)
	return lerpf(FREEFALL_SINK, open_sink, clampf(open_frac, 0.0, 1.0))


## Vorwärtsfahrt unter der Kappe.
static func glide_speed(open_frac: float, pitch_in: float, flare: bool) -> float:
	var open_glide := OPEN_GLIDE + clampf(pitch_in, -1.0, 1.0) * PITCH_GLIDE_GAIN
	if flare:
		open_glide = FLARE_GLIDE
	open_glide = maxf(0.5, open_glide)
	return lerpf(FREEFALL_GLIDE, open_glide, clampf(open_frac, 0.0, 1.0))


static func turn_rate(sharp: bool) -> float:
	return TURN_SHARP if sharp else TURN_SOFT


## Zielgeschwindigkeit — DIE eine Wahrheit für Physik und Prognose.
static func target_velocity(yaw: float, open_frac: float, pitch_in: float, flare: bool) -> Vector3:
	var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	return fwd * glide_speed(open_frac, pitch_in, flare) \
		+ Vector3.DOWN * sink_rate(open_frac, pitch_in, flare)


## Ein Integrationsschritt. Sowohl der Spieler als auch die Prognose
## benutzen genau diese Zeile.
static func step_velocity(current: Vector3, target: Vector3, delta: float) -> Vector3:
	return current.lerp(target, clampf(delta * RESPONSE, 0.0, 1.0))


## Landeprognose: integriert mit denselben Funktionen bis zur Bodenhöhe.
## Liefert {point, time, hit}. Nur bei offenem Schirm sinnvoll.
static func predict_landing(origin: Vector3, vel: Vector3, yaw: float, open_frac: float,
		pitch_in: float, flare: bool, ground_y: float) -> Dictionary:
	var p := origin
	var v := vel
	var t := 0.0
	for i in PREDICT_STEPS:
		var target := target_velocity(yaw, open_frac, pitch_in, flare)
		v = step_velocity(v, target, PREDICT_STEP)
		p += v * PREDICT_STEP
		t += PREDICT_STEP
		if p.y <= ground_y:
			p.y = ground_y
			return {"point": p, "time": t, "hit": true}
	return {"point": p, "time": t, "hit": false}


## Landeschaden. Mit Schirm + Flare = 0. Ohne Schirm zählt die
## Aufschlaggeschwindigkeit; Wasser ist gnädiger (GTA5-Regel).
static func landing_damage(sink: float, open_frac: float, flare: bool, in_water: bool) -> float:
	if in_water:
		# Wasser federt: halber Schaden, und mit Schirm gar keiner.
		if open_frac > 0.5:
			return 0.0
		return clampf((sink - FREEFALL_DAMAGE_START) * 2.0, 0.0, 45.0)
	if open_frac > 0.5:
		if flare:
			return 0.0
		if sink <= HARD_LANDING:
			return 0.0
		return clampf((sink - HARD_LANDING) * 6.0, 0.0, 60.0)
	# Ohne Schirm: linear zwischen Beginn und tödlich.
	if sink <= FREEFALL_DAMAGE_START:
		return 0.0
	var f := clampf((sink - FREEFALL_DAMAGE_START) / (FREEFALL_LETHAL - FREEFALL_DAMAGE_START), 0.0, 1.0)
	return lerpf(8.0, 100.0, f)


## Ohne Schirm gibt es keine Rettung — der Knopfdruck allein hilft nicht.
static func can_deploy(has_chute: bool, height_above_ground: float) -> bool:
	return has_chute and height_above_ground > MIN_OPEN_HEIGHT
