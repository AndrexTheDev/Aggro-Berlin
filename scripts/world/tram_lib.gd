class_name TramLib
extends RefCounted
## ============================================================
## TramLib — EINE Schienen-Rechnung (Phase 23)
## ------------------------------------------------------------
## BVG MetroTram M10 (U Turmstr. ↔ S+U Warschauer Str., 28 Haltestellen,
## ~46 min). Spiel: komprimierte Rechteck-Schleife auf dem Straßenraster
## (x ±512, z ±256), 8 Stationen mit echten M10-Namen.
## GTA5-Metro (Grand Theft Wiki/GTABase): feste Schleife, hält an
## Stationen, stoppt bei Hindernis, unzerstörbar. Reine Statik für
## headless Tests — komplett eigener Code (Idee: tram-atlas, MIT).
## ------------------------------------------------------------
## PERFORMANCE: nur Zahlen. Die Tram ist 1 AnimatableBody3D, die
## Schienen-Position kommt aus pos_at(s) — kein PathFollow3D, kein
## Physik-Solver pro Segment.
## ============================================================

## Rechteck-Schleife (geschlossener Zug), auf ROAD-Reihen/-Spalten.
const CORNERS: Array[Vector3] = [
	Vector3(-512, 0, -256),
	Vector3(512, 0, -256),
	Vector3(512, 0, 256),
	Vector3(-512, 0, 256),
]
const TOTAL_LEN := 3072.0       # 2·(1024+512)
const MAX_SPEED := 14.0         # m/s ≈ 50 km/h (Berliner Tram)
const ACCEL := 2.0              # m/s²
const BRAKE := 4.5              # m/s²
const DWELL := 4.0              # s Halt pro Station
const GAUGE := 0.7              # m halbe Spurweite (Schienen-Offset)
const TRAM_Y := 0.35            # m Bodenfreiheit Wagenkasten
const ACTIVE_DIST := 350.0      # m Spawn-Nähe zur Strecke
const DESPAWN_DIST := 450.0     # m Despawn (nur wenn nicht besetzt)

## 8 Stationen (Bogenlänge s + echter M10-Name).
const STATIONS: Array[Dictionary] = [
	{"s": 0.0, "name": "U Naturkundemuseum"},
	{"s": 512.0, "name": "S+U Hauptbahnhof"},
	{"s": 1024.0, "name": "U Eberswalder Str."},
	{"s": 1280.0, "name": "U Frankfurter Tor"},
	{"s": 1536.0, "name": "S+U Warschauer Str."},
	{"s": 2048.0, "name": "Bersarinplatz"},
	{"s": 2560.0, "name": "S Nordbahnhof"},
	{"s": 2816.0, "name": "Gedenkstätte Berliner Mauer"},
]


## Position auf der Schleife bei Bogenlänge s (wrap).
static func pos_at(s: float) -> Vector3:
	s = fposmod(s, TOTAL_LEN)
	var acc := 0.0
	for i in CORNERS.size():
		var a := CORNERS[i]
		var b := CORNERS[(i + 1) % CORNERS.size()]
		var seg_len := a.distance_to(b)
		if s <= acc + seg_len:
			var t := (s - acc) / seg_len
			return a.lerp(b, t)
		acc += seg_len
	return CORNERS[0]


## Fahrtrichtung (Einheitsvektor) bei Bogenlänge s.
static func dir_at(s: float) -> Vector3:
	s = fposmod(s, TOTAL_LEN)
	var acc := 0.0
	for i in CORNERS.size():
		var a := CORNERS[i]
		var b := CORNERS[(i + 1) % CORNERS.size()]
		var seg_len := a.distance_to(b)
		if s <= acc + seg_len:
			return (b - a).normalized()
		acc += seg_len
	return Vector3.RIGHT


## Gier-Winkel: Wagen-Forward ist +Z (Projekt-Konvention).
static func yaw_at(s: float) -> float:
	var d := dir_at(s)
	return atan2(d.x, d.z)


## Bogenlänge der nächsten Station strikt vor s (wrap).
static func next_station_s(s: float) -> float:
	s = fposmod(s, TOTAL_LEN)
	for st in STATIONS:
		var ss := float(st["s"])
		if ss > s + 0.01:
			return ss
	return float(STATIONS[0]["s"]) + TOTAL_LEN


## Index der Station, wenn s innerhalb tol davon liegt (sonst -1).
static func station_near(s: float, tol: float) -> int:
	s = fposmod(s, TOTAL_LEN)
	for i in STATIONS.size():
		var d := absf(fposmod(s - float(STATIONS[i]["s"]) + TOTAL_LEN * 0.5, TOTAL_LEN) - TOTAL_LEN * 0.5)
		if d <= tol:
			return i
	return -1


## Bremsweg aus Tempo (v²/2a) — KI bremst vor Station/Hindernis.
static func braking_distance(speed: float) -> float:
	return speed * speed / (2.0 * BRAKE)


## Muss die KI für eine Station in dist Metern bremsen?
static func should_stop_for_station(dist: float, speed: float) -> bool:
	return dist <= braking_distance(speed) + 0.5


## Kürzeste Distanz eines Punkts zur Schleife (für Streaming).
static func distance_to_route(p: Vector3) -> float:
	var best := 1e9
	for i in CORNERS.size():
		var a := CORNERS[i]
		var b := CORNERS[(i + 1) % CORNERS.size()]
		var ab := b - a
		var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		var closest := a + ab * t
		best = minf(best, Vector2(p.x - closest.x, p.z - closest.z).length())
	return best
