class_name WorldChunk
extends Resource
## ============================================================
## WorldChunk — Binär serialisierbare Chunk-Daten (Phase 4)
## ------------------------------------------------------------
## PERFORMANCE:
##  * Reines Daten-Resource (keine Nodes). Wird bei Bedarf generiert und
##    als PackedByteArray auf die Platte gecacht (user://chunks/*.bin).
##  * Binärformat via StreamPeerBuffer: kompakt, kein JSON-Overhead,
##    schnelles Laden/Serialisieren ohne GC-Spikes (Packed-Arrays).
##  * Gebäude/Bäume/Props als Packed-Arrays -> zusammenhängender Speicher,
##    keine tausenden kleinen Dictionaries im RAM.
##  * Deterministisch aus (coord, seed): gleicher Chunk = gleiche Daten,
##    daher ist der Cache jederzeit reproduzierbar/validierbar.
## ============================================================

enum Zone { ALTBAU, PLATTENBAU, FOREST, LAKE, INDUSTRIAL, ROAD, WATER, PARK }

const ZONE_NAMES := ["Altbau", "Plattenbau", "Kiefernwald", "See", "Industrie-Brache", "Landstraße", "Spree/Kanal", "Park"]
const CHUNK_SIZE := 64.0

@export var coord: Vector2i = Vector2i.ZERO
@export var zone: Zone = Zone.ALTBAU
@export var seed: int = 0
# Gebäude: pro Eintrag [pos.x, pos.z, size.x, size.y, size.z, rot_y, module_typ, interior_flag]
@export var buildings: PackedFloat32Array = PackedFloat32Array()
# Bäume: xyz-Positionen (Kiefern)
@export var trees: PackedVector3Array = PackedVector3Array()
# Props: pro Eintrag [typ, pos.x, pos.y, pos.z]; typ 0-2 Physikprops, 3 Ruine, 4 Wrack, 5 Treehouse (statische Welt-Features).
@export var props: PackedFloat32Array = PackedFloat32Array()
@export var has_water: bool = false
@export var has_road: bool = false


func building_count() -> int:
	return buildings.size() / 8


func tree_count() -> int:
	return trees.size()


func prop_count() -> int:
	return props.size() / 4


## Serialisiert den Chunk kompakt in ein PackedByteArray.
func to_binary() -> PackedByteArray:
	var spb := StreamPeerBuffer.new()
	spb.put_32(coord.x)
	spb.put_32(coord.y)
	spb.put_8(int(zone))
	spb.put_32(seed)
	spb.put_8(1 if has_water else 0)
	spb.put_8(1 if has_road else 0)
	spb.put_32(buildings.size())
	for f in buildings:
		spb.put_float(f)
	spb.put_32(trees.size())
	for v in trees:
		spb.put_float(v.x)
		spb.put_float(v.y)
		spb.put_float(v.z)
	spb.put_32(props.size())
	for f in props:
		spb.put_float(f)
	return spb.data_array


## Rekonstruiert einen Chunk aus Binärdaten (Cache-Load).
static func from_binary(bytes: PackedByteArray) -> WorldChunk:
	var spb := StreamPeerBuffer.new()
	spb.data_array = bytes
	var c := WorldChunk.new()
	c.coord = Vector2i(spb.get_32(), spb.get_32())
	c.zone = spb.get_8() as Zone
	c.seed = spb.get_32()
	c.has_water = spb.get_8() == 1
	c.has_road = spb.get_8() == 1
	var bn := spb.get_32()
	c.buildings.resize(bn)
	for i in bn:
		c.buildings[i] = spb.get_float()
	var tn := spb.get_32()
	c.trees.resize(tn)
	for i in tn:
		c.trees[i] = Vector3(spb.get_float(), spb.get_float(), spb.get_float())
	var pn := spb.get_32()
	c.props.resize(pn)
	for i in pn:
		c.props[i] = spb.get_float()
	return c


## Welt-Position des Chunk-Ursprungs (Zentrum).
func world_origin() -> Vector3:
	return Vector3(coord.x * CHUNK_SIZE, 0.0, coord.y * CHUNK_SIZE)
