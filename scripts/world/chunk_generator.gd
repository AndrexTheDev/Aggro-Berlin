class_name ChunkGenerator
extends RefCounted
## ============================================================
## ChunkGenerator — Prozedurale Weltkarte Berlin/Brandenburg (Phase 4)
## ------------------------------------------------------------
## PERFORMANCE:
##  * Deterministisch aus (coord, seed): kein Zufalls-Drift, Cache valide.
##  * Generiert nur DATEN (WorldChunk), keine Nodes -> billig, kein VRAM.
##  * Binär-Cache auf Platte (user://chunks): einmal generieren, danach
##    nur noch laden (kein wiederholtes Noise/RNG beim Streamen).
##  * Zonen aus billigem Noise + Distanzfeldern (Spree-Mäander, Kanal,
##    Straßenraster, Stadtkern, Wald/Seen-Ring) — keine OSM-Imports nötig.
## ============================================================

const WORLD_SEED := 20261204
## Generierungs-Version: invalidiert den Platten-Cache, wenn sich die
## Erzeugungs-LOGIK ändert (z. B. Startbahn-Freihaltung), OHNE das
## Welt-Layout neu zu würfeln. Der RNG hängt nur am Layout-Seed.
const GEN_VERSION := 4  # Gebäude-Überlappung per Rotations-AABB abgewiesen (Re-Roll; unüberlappende Gebäude behalten ihre Layout-Position, nur der Platten-Cache ändert sich).


## Cache-Seed trägt Karten- UND Generierungs-Version: alte Caches werden
## bei Änderung verworfen (Berlin bleibt konsistent).
static func _cache_seed(world_seed: int) -> int:
	return world_seed + BerlinMap.MAP_VERSION * 1000003 + GEN_VERSION * 7919


## Layout-Seed: nur Karten-Version, NICHT GEN_VERSION. So bleibt das
## Welt-Layout stabil, auch wenn die Generierungs-Logik sich ändert.
static func _layout_seed(world_seed: int) -> int:
	return world_seed + BerlinMap.MAP_VERSION * 1000003


## Liefert einen Chunk aus dem Platten-Cache oder generiert ihn neu.
static func load_or_generate(coord: Vector2i, world_seed: int = WORLD_SEED) -> WorldChunk:
	var cs := _cache_seed(world_seed)
	var dir := "user://chunks"
	var path := "%s/%d_%d.bin" % [dir, coord.x, coord.y]
	if FileAccess.file_exists(path):
		var f := FileAccess.open(path, FileAccess.READ)
		if f != null:
			var bytes := f.get_buffer(f.get_length())
			f.close()
			var c := WorldChunk.from_binary(bytes)
			if c.seed == cs:
				return c
	var chunk := generate(coord, cs)
	DirAccess.make_dir_recursive_absolute(dir)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_buffer(chunk.to_binary())
		f.close()
	return chunk


## Zonen-Bestimmung aus der FESTEN Berlin-Karte (Phase 7, kein Noise).
## Berlin bleibt Berlin: identische Zone über jede Session hinweg.
static func zone_at(coord: Vector2i, _world_seed: int = WORLD_SEED) -> WorldChunk.Zone:
	return BerlinMap.zone_at(coord)


## Erzeugt die Chunk-Daten deterministisch.
static func generate(coord: Vector2i, world_seed: int = WORLD_SEED) -> WorldChunk:
	var c := WorldChunk.new()
	c.coord = coord
	c.seed = world_seed
	# Chunk (0,0) bleibt leer: hier steht die handgebaute Safehouse-Szene.
	if coord == Vector2i.ZERO:
		c.zone = WorldChunk.Zone.PARK
		return c
	c.zone = zone_at(coord, world_seed)
	var rng := RandomNumberGenerator.new()
	# Layout-Stabilität: der RNG hängt am Layout-Seed (Karten-Version),
	# nicht am Cache-Seed. GEN_VERSION invalidiert nur den Platten-Cache,
	# würfelt aber nicht die Welt neu — sonst stehen Häuser auf einst
	# freien Test-Flächen und POI-Life-Spots verschwinden.
	rng.seed = hash(Vector3i(coord.x, coord.y, _layout_seed(WORLD_SEED)))
	var half := WorldChunk.CHUNK_SIZE * 0.5
	var origin := c.world_origin()
	match c.zone:
		WorldChunk.Zone.ALTBAU:
			_buildings(c, rng, origin, half, rng.randi_range(3, 5), Vector2(9, 15), Vector2(12, 18), 0)
		WorldChunk.Zone.PLATTENBAU:
			_buildings(c, rng, origin, half, rng.randi_range(2, 3), Vector2(18, 28), Vector2(16, 26), 1)
		WorldChunk.Zone.INDUSTRIAL:
			_buildings(c, rng, origin, half, rng.randi_range(1, 2), Vector2(16, 24), Vector2(7, 11), 2)
			_props(c, rng, origin, half, rng.randi_range(4, 8))
			c.has_road = true
		WorldChunk.Zone.FOREST:
			_trees(c, rng, origin, half, rng.randi_range(45, 75))
		WorldChunk.Zone.LAKE:
			c.has_water = true
			_trees(c, rng, origin, half, rng.randi_range(6, 12))
		WorldChunk.Zone.PARK:
			_trees(c, rng, origin, half, rng.randi_range(18, 30))
			_props(c, rng, origin, half, rng.randi_range(1, 3))
		WorldChunk.Zone.ROAD:
			c.has_road = true
			if rng.randf() < 0.4:
				_buildings(c, rng, origin, half, 1, Vector2(10, 14), Vector2(10, 15), 0)
			_props(c, rng, origin, half, rng.randi_range(1, 3))
		WorldChunk.Zone.WATER:
			c.has_water = true
	return c


static func _buildings(c: WorldChunk, rng: RandomNumberGenerator, origin: Vector3, half: float, count: int, wrange: Vector2, hrange: Vector2, module: int) -> void:
	# Überlappungs-Guard (LayoutValidator building↔building): platzierte
	# Gebäude (rotations-AABB wie im Validator) merken und kollidierende
	# Kandidaten neu würfeln. Sonst stehen Gebäude ineinander — die
	# Platzierung hatte bisher keinerlei Abstands-Check.
	var placed: Array = []
	for i in count:
		var w := rng.randf_range(wrange.x, wrange.y)
		var h := rng.randf_range(hrange.x, hrange.y)
		var d := rng.randf_range(wrange.x * 0.7, wrange.y * 0.7)
		var ok := false
		var px := origin.x
		var pz := origin.z
		var rot := 0.0
		for _try in range(8):
			px = origin.x + rng.randf_range(-half + w * 0.6, half - w * 0.6)
			pz = origin.z + rng.randf_range(-half + d * 0.6, half - d * 0.6)
			# Phase 9: POI-Flächen freihalten (Späti/Bahnhof/BER brauchen Platz).
			if BerlinPOI.blocks(Vector2(px, pz), maxf(w, d) * 0.5) \
					or Airfield.blocks_runway(Vector2(px, pz), maxf(w, d) * 0.5):
				continue
			rot = 0.0 if rng.randf() < 0.7 else PI * 0.5
			var cr := absf(cos(rot))
			var sr := absf(sin(rot))
			var ex := cr * w * 0.5 + sr * d * 0.5
			var ez := sr * w * 0.5 + cr * d * 0.5
			var fits := true
			for pl in placed:
				if absf(px - pl[0]) < ex + pl[2] + 1.0 \
						and absf(pz - pl[1]) < ez + pl[3] + 1.0:
					fits = false
					break
			if fits:
				ok = true
				break
		if not ok:
			# Kein freier Platz im Chunk — Gebäude entfällt (wie beim
			# POI-/Startbahn-Fall: lieber weniger Gebäude als überlappende).
			continue
		var ex_f := absf(cos(rot)) * w * 0.5 + absf(sin(rot)) * d * 0.5
		var ez_f := absf(sin(rot)) * w * 0.5 + absf(cos(rot)) * d * 0.5
		placed.append([px, pz, ex_f, ez_f])
		c.buildings.append_array([px, pz, w, h, d, rot, float(module), 1.0])


static func _trees(c: WorldChunk, rng: RandomNumberGenerator, origin: Vector3, half: float, count: int) -> void:
	# Phase 20: Bäume sitzen auf der Terrain-Höhe (Kern bleibt flach = 0).
	var neighbors := TerrainLib.neighbors_for(c.coord)
	for i in count:
		var px := origin.x + rng.randf_range(-half + 2, half - 2)
		var pz := origin.z + rng.randf_range(-half + 2, half - 2)
		if BerlinPOI.blocks(Vector2(px, pz), 2.0) \
				or Airfield.blocks_runway(Vector2(px, pz), 2.0):
			continue
		var local := Vector3(px - origin.x, 0.0, pz - origin.z)
		var py := TerrainLib.height(local, origin, c.zone, neighbors)
		c.trees.append(Vector3(px, py, pz))


static func _props(c: WorldChunk, rng: RandomNumberGenerator, origin: Vector3, half: float, count: int) -> void:
	for i in count:
		var typ := float(rng.randi_range(0, 2))
		var px := origin.x + rng.randf_range(-half + 3, half - 3)
		var pz := origin.z + rng.randf_range(-half + 3, half - 3)
		if BerlinPOI.blocks(Vector2(px, pz), 2.0) \
				or Airfield.blocks_runway(Vector2(px, pz), 2.0):
			continue
		c.props.append_array([typ, px, 0.5, pz])
