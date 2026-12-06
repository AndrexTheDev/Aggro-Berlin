class_name WaterLib
extends RefCounted
## ============================================================
## WaterLib — Eine Wahrheit für Grafik UND Physik (Phase 13)
## ------------------------------------------------------------
## Kernlehre aus ocean3d-lite (MIT): "what you see is what bodies
## feel" — EINE Wellenfunktion treibt die Oberfläche im Shader und
## den Auftrieb im Code. Deshalb stehen die Wellenparameter hier
## und werden 1:1 in water.gdshader gespiegelt.
## ------------------------------------------------------------
## Gewässer bleiben die handgesetzten Polylinien aus BerlinMap
## (Spree/Landwehrkanal) plus die See-Bezirke. Keine Geodaten.
## ------------------------------------------------------------
## PERFORMANCE: reine Funktionen, keine Nodes, keine Allokation im
## Hot-Path. Wellen = 2 Sinus (grob, Mesh) — die feine Kräuselung
## lebt NUR in der Normalen des Shaders (Amplitude 0.012 m, für
## Auftrieb vernachlässigbar) und kostet die Physik nichts.
## ============================================================

## Geteilte Wellenzeit — wird von MatLib._process fortgeschrieben und
## ist exakt die sync_time des Shaders. Tests dürfen sie direkt setzen.
static var t: float = 0.0

enum Body { NONE, SPREE, KANAL, SEE }

## Wasserspiegel in Weltkoordinaten (bestand: Wasserfläche lag bei 0.06).
const LEVEL := 0.06
## Sohltiefen (negativ = unter Null). Spieler kann hier stehen/tauchen.
const BED_SPREE := -4.0
const BED_KANAL := -3.0
const BED_SEE := -9.0
const BED_LAND := 0.0

## Zwei grobe Wellen: [richtung_x, richtung_z, amplitude, wellenlänge, speed]
## MÜSSEN mit water.gdshader übereinstimmen (dort gleiche Zahlen).
const WAVE_A := [1.0, 0.0, 0.060, 16.0, 0.90]
const WAVE_B := [0.6, 0.8, 0.035, 8.0, 1.45]
## Feine Kräuselung nur für die Shader-Normale (Physik ignoriert sie).
const RIPPLE_AMP := 0.012

## Strömung der Spree (m/s) — treibt Schwimmer und Trümmer flussabwärts.
const CURRENT_SPREE := 0.55
const CURRENT_KANAL := 0.18
## Tempolimits aus der Binnenschifffahrtsstraßen-Ordnung (km/h).
const LIMIT_SPREE := 10.0
const LIMIT_CHANNEL := 25.0
const LIMIT_SEE := 20.0
## Fahrrinne: so nah an der Mittellinie muss ein Motorboot bleiben.
const CHANNEL_HALF := 14.0
## Nachtverbot für Verbrenner auf den Seen (22–5 Uhr).
const NIGHT_BAN_FROM := 22.0
const NIGHT_BAN_TO := 5.0

## Auftrieb-Koeffizient ρ·g (N/m³) — aus NikBellini/godot-ocean-packages (MIT).
const BUOYANCY_COEFF := 9810.0


# ------------------------------------------------------------
# Gewässer-Zuordnung
# ------------------------------------------------------------

## Welches Gewässer liegt hier? Reihenfolge wie BerlinMap.zone_at.
static func body_at(p: Vector2) -> int:
	if BerlinMap.near_spree(p):
		return Body.SPREE
	if BerlinMap.near_kanal(p):
		return Body.KANAL
	for d in BerlinMap.DISTRICTS:
		if int(d[4]) == WorldChunk.Zone.LAKE:
			if absf(p.x - d[0]) <= d[2] and absf(p.y - d[1]) <= d[3]:
				return Body.SEE
	return Body.NONE


static func is_water(p: Vector2) -> bool:
	return body_at(p) != Body.NONE


## Wassertiefe an der Stelle (0 = kein Wasser).
static func depth_at(p: Vector2) -> float:
	match body_at(p):
		Body.SPREE: return LEVEL - BED_SPREE
		Body.KANAL: return LEVEL - BED_KANAL
		Body.SEE: return LEVEL - BED_SEE
	return 0.0


## Sohle (Oberkante der Boden-Kollision) — auch für Land gültig.
static func bed_y(p: Vector2) -> float:
	match body_at(p):
		Body.SPREE: return BED_SPREE
		Body.KANAL: return BED_KANAL
		Body.SEE: return BED_SEE
	return BED_LAND


# ------------------------------------------------------------
# Wellen (identisch zum Shader)
# ------------------------------------------------------------

## Wellenhöhe relativ zum Wasserspiegel. Siehe water.gdshader.
static func wave_height(p: Vector2, t: float) -> float:
	var ka := TAU / float(WAVE_A[3])
	var kb := TAU / float(WAVE_B[3])
	var ha := float(WAVE_A[2]) * sin((p.x * float(WAVE_A[0]) + p.y * float(WAVE_A[1])) * ka + t * float(WAVE_A[4]))
	var hb := float(WAVE_B[2]) * sin((p.x * float(WAVE_B[0]) + p.y * float(WAVE_B[1])) * kb + t * float(WAVE_B[4]))
	return ha + hb


## Absolute Oberfläche inkl. Welle.
static func surface_y(p: Vector2, t: float) -> float:
	return LEVEL + wave_height(p, t)


## Oberflächengefälle (für Boot-Neigung / Wellen-Schub).
static func surface_normal(p: Vector2, t: float) -> Vector3:
	var e := 0.5
	var hx := wave_height(p + Vector2(e, 0), t) - wave_height(p - Vector2(e, 0), t)
	var hz := wave_height(p + Vector2(0, e), t) - wave_height(p - Vector2(0, e), t)
	return Vector3(-hx / (2.0 * e), 1.0, -hz / (2.0 * e)).normalized()


# ------------------------------------------------------------
# Strömung, Regeln, Ufer
# ------------------------------------------------------------

## Flussrichtung (fließt von Ost nach West, siehe BerlinMap.SPREE).
static func current_at(p: Vector2) -> Vector3:
	var b := body_at(p)
	if b == Body.NONE:
		return Vector3.ZERO
	if b == Body.SEE:
		return Vector3.ZERO   # Seen stehen.
	var line := BerlinMap.SPREE if b == Body.SPREE else BerlinMap.KANAL
	var strength := CURRENT_SPREE if b == Body.SPREE else CURRENT_KANAL
	var best := 1e9
	var dir := Vector2(-1, 0)
	for i in range(line.size() - 1):
		var a: Vector2 = line[i]
		var c: Vector2 = line[i + 1]
		var d := _dist_to_segment(p, a, c)
		if d < best:
			best = d
			dir = (c - a).normalized()
	return Vector3(dir.x, 0.0, dir.y) * strength


## Abstand zur Mittellinie (Fahrrinne). Groß = weit draußen.
static func channel_distance(p: Vector2) -> float:
	var b := body_at(p)
	if b == Body.NONE or b == Body.SEE:
		return 0.0
	var line := BerlinMap.SPREE if b == Body.SPREE else BerlinMap.KANAL
	var best := 1e9
	for i in range(line.size() - 1):
		best = minf(best, _dist_to_segment(p, line[i], line[i + 1]))
	return best


## Erlaubte Höchstgeschwindigkeit in km/h an dieser Stelle.
static func speed_limit_kmh(p: Vector2) -> float:
	match body_at(p):
		Body.SPREE:
			# Müggelspree (Osten) hat in der Fahrrinne 25 km/h.
			if p.x > 700.0 and channel_distance(p) <= CHANNEL_HALF:
				return LIMIT_CHANNEL
			return LIMIT_SPREE
		Body.KANAL: return LIMIT_SPREE
		Body.SEE: return LIMIT_SEE
	return 0.0


## Verbrenner verboten? (Nachtverbot auf den Seen, 22–5 Uhr.)
static func motor_banned(p: Vector2, hour: float) -> bool:
	if body_at(p) != Body.SEE:
		return false
	return hour >= NIGHT_BAN_FROM or hour < NIGHT_BAN_TO


## Nächstgelegener Uferpunkt (zum Aussteigen aus dem Wasser).
## Sucht radial nach außen, bis kein Wasser mehr — billig und ohne
## Vorhaltung, nur beim Ausstieg aufgerufen.
static func shore_point(from: Vector2, max_radius: float = 90.0) -> Vector3:
	if not is_water(from):
		return Vector3(from.x, BED_LAND, from.y)
	var best := Vector3(from.x, BED_LAND, from.y)
	var best_d := 1e9
	# 12 Richtungen × 6 Ringe = 72 Abfragen, nur bei Bedarf.
	for ring in range(1, 7):
		var r := max_radius * float(ring) / 6.0
		for k in 12:
			var a := float(k) / 12.0 * TAU
			var p := from + Vector2(cos(a), sin(a)) * r
			if not is_water(p):
				var d := from.distance_to(p)
				if d < best_d:
					best_d = d
					best = Vector3(p.x, BED_LAND, p.y)
		if best_d < 1e8:
			return best
	return best


static func _dist_to_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var len2 := ab.length_squared()
	if len2 < 0.0001:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / len2, 0.0, 1.0)
	return p.distance_to(a + ab * t)


# ------------------------------------------------------------
# Auftrieb (Kugelkalotte, aus NikBellini/godot-ocean-packages, MIT)
# ------------------------------------------------------------

## Verdrängtes Volumen einer Kugelkalotte.
## depth = Eintauchtiefe ab Unterkante der Kugel (0 … 2·radius).
static func pontoon_volume(radius: float, depth: float) -> float:
	var h := clampf(depth, 0.0, radius * 2.0)
	return PI / 3.0 * h * h * (3.0 * radius - h)


## Auftriebskraft eines Pontons (nach oben), inkl. Dämpfung beim Auftauchen.
static func pontoon_force(world_pos: Vector3, radius: float, point_vel: Vector3, t: float) -> float:
	var surface := surface_y(Vector2(world_pos.x, world_pos.z), t)
	var depth := surface - (world_pos.y - radius)
	if depth <= 0.0:
		return 0.0
	var vol := pontoon_volume(radius, depth)
	var lift := vol * BUOYANCY_COEFF
	# Vertikal dämpfen: beim Aufsteigen stärker (sonst springt das Boot).
	var vy := point_vel.y
	var damp := -vy * (180.0 if vy > 0.0 else 90.0) - vy * absf(vy) * 40.0
	return lift + damp
