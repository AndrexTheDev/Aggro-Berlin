class_name TerrainLib
extends RefCounted
## ============================================================
## TerrainLib — EINE Terrain-Wahrheit (Phase 20)
## ------------------------------------------------------------
## Berlin ist flach (~34 m üNN); Erhebungen nur an den Rändern.
## Der Kern (Straßen/Bebauung/Wasser/POIs/Startbahn) bleibt FLACH (0),
## nur FOREST/PARK bekommen sanfte, maßstäbliche Höhenzüge (ScaleLib).
## Heightmap ohne Compute/Fremd-Shader (Muster: HTerrain MIT, nur Idee).
## Kantenglättung: Höhe läuft gegen 0 an Rändern zu flachen Nachbarn,
## damit keine Klippen zwischen Terrain- und Stadt-Chunks entstehen.
## ============================================================

const MAX_HEIGHT := 34.0
const FADE_WIDTH := 26.0      # m, Übergang gegen flache Nachbarn
const GRID := 9               # Heightmap-Raster pro Chunk (9×9 Vertices)
const NOISE_AMP := 1.6        # sanfte Bodenwellen (m)

## Erhebungs-Zentren: [x, z, Gipfelhöhe Spiel-m, Radius m].
## Tief in Wald/Park gelegt; reale ÜNN-Werte ÷ VERTICAL_SCALE (ScaleLib).
static var _HILLS := [
	[-1180.0, 420.0, 33.0, 260.0],   # Teufelsberg (Grunewald)
	[-1050.0, 350.0, 25.0, 160.0],   # Drachenberg (Grunewald)
	[1300.0, 950.0, 31.0, 260.0],    # Großer Müggelberg (Köpenick)
	[1500.0, -350.0, 31.0, 240.0],   # Ahrensfelder Berge (Marzahn)
	[560.0, 100.0, 10.0, 90.0],      # Mont Klamott (Volkspark Friedrichshain)
	[200.0, 520.0, 12.0, 100.0],     # Kreuzberg/Hasenheide
]

static var _noise: FastNoiseLite = null


static func _get_noise() -> FastNoiseLite:
	if _noise == null:
		_noise = FastNoiseLite.new()
		_noise.seed = 20261204
		_noise.frequency = 0.012
		_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	return _noise


## Nur diese Zonen bekommen Terrain (Kern/Straßen/Wasser bleiben flach).
static func is_terrain_zone(zone: int) -> bool:
	return zone == WorldChunk.Zone.FOREST or zone == WorldChunk.Zone.PARK


## Terrain-Eignung der 4 orthogonalen Nachbar-Chunks [x-, x+, z-, z+].
## Generator UND Streamer nutzen dieselbe Funktion → konsistente Höhen.
static func neighbors_for(coord: Vector2i) -> Array:
	return [
		is_terrain_zone(BerlinMap.zone_at(coord + Vector2i(-1, 0))),
		is_terrain_zone(BerlinMap.zone_at(coord + Vector2i(1, 0))),
		is_terrain_zone(BerlinMap.zone_at(coord + Vector2i(0, -1))),
		is_terrain_zone(BerlinMap.zone_at(coord + Vector2i(0, 1))),
	]


## Kontinuierliches Höhenfeld (ohne Zonen-/Kantenprüfung) aus Hügeln + Noise.
static func elevation_field(world: Vector3) -> float:
	var h := 0.0
	for hill in _HILLS:
		var dx := world.x - float(hill[0])
		var dz := world.z - float(hill[1])
		var d := sqrt(dx * dx + dz * dz)
		var r := float(hill[3])
		if d < r:
			# Kosinus-Glocke: Gipfel im Zentrum, 0 am Radius.
			h += float(hill[2]) * 0.5 * (1.0 + cos(PI * d / r))
	h += _get_noise().get_noise_2d(world.x, world.z) * NOISE_AMP
	return clampf(h, 0.0, MAX_HEIGHT)


## Höhe eines Punktes im Chunk mit Kantenglättung.
## local ∈ [-32, 32] relativ zum Chunk-Ursprung; neighbors = [x-, x+, z-, z+]
## (true = Nachbar ist Terrain-Zone). An Rändern zu flachen Nachbarn → 0.
static func height(local: Vector3, origin: Vector3, zone: int, neighbors: Array) -> float:
	if not is_terrain_zone(zone):
		return 0.0
	var half := WorldChunk.CHUNK_SIZE * 0.5
	var fade := 1.0
	# x- Rand (local.x = -half)
	if not bool(neighbors[0]):
		fade = minf(fade, smoothstep(0.0, FADE_WIDTH, local.x + half))
	# x+ Rand (local.x = +half)
	if not bool(neighbors[1]):
		fade = minf(fade, smoothstep(0.0, FADE_WIDTH, half - local.x))
	# z- Rand
	if not bool(neighbors[2]):
		fade = minf(fade, smoothstep(0.0, FADE_WIDTH, local.z + half))
	# z+ Rand
	if not bool(neighbors[3]):
		fade = minf(fade, smoothstep(0.0, FADE_WIDTH, half - local.z))
	if fade <= 0.0:
		return 0.0
	return elevation_field(origin + local) * fade


## Baut ein GRID×GRID Höhenraster (row-major, z-Zeilen) für Mesh + Collider.
## Liefert {data: PackedFloat32Array, max: float, varied: bool}.
static func build_grid(origin: Vector3, zone: int, neighbors: Array) -> Dictionary:
	var data := PackedFloat32Array()
	data.resize(GRID * GRID)
	var max_h := 0.0
	var half := WorldChunk.CHUNK_SIZE * 0.5
	var step := WorldChunk.CHUNK_SIZE / float(GRID - 1)
	for iz in GRID:
		for ix in GRID:
			var local := Vector3(-half + ix * step, 0.0, -half + iz * step)
			var h := height(local, origin, zone, neighbors)
			data[iz * GRID + ix] = h
			max_h = maxf(max_h, h)
	return {"data": data, "max": max_h, "varied": max_h > 0.15}


## Höhe an einer Weltposition für Objekt-Platzierung (Bäume/Props).
## Nutzt die Chunk-Zone + Nachbarn (einmalig, nicht pro Vertex).
static func height_at(world: Vector3, zone: int, neighbors: Array) -> float:
	var origin := Vector3(roundf(world.x / WorldChunk.CHUNK_SIZE) * WorldChunk.CHUNK_SIZE, 0.0,
		roundf(world.z / WorldChunk.CHUNK_SIZE) * WorldChunk.CHUNK_SIZE)
	var local := world - origin
	return height(local, origin, zone, neighbors)
