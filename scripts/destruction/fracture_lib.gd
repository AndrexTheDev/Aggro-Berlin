class_name FractureLib
extends RefCounted
## ============================================================
## FractureLib — deterministische Scherben aus Box-Zellen (P12)
## ------------------------------------------------------------
## Red Faction trennt "Material entfernen" von "in Stücke brechen"
## (Muster: the-dunk/Godot-Destruction, MIT). Wir brechen eine
## achsenparallele Box in kleinere, leicht verzerrte konvexe Klötze.
## ------------------------------------------------------------
## WARUM KEIN MESH-BOOLEAN / VORONOI-CSG:
##  * Geo-Mod-Autor Slagel warnt vor T-Joints und Splitter-Dreiecken;
##    achsenparallele Box-Zellen erzeugen diese Klasse Fehler nicht.
##  * VoronoiShatter (MIT) clippt per CSG und rät selbst zu Pre-Shatter;
##    CSG zur Laufzeit ist auf iGPU/GL-Compatibility zu teuer.
##  * Box + kleine Eck-Verzerrung (<25 % der Halbkante) bleibt konvex
##    -> ConvexPolygonShape3D ist exakt, kein V-HACD nötig.
## ------------------------------------------------------------
## PERFORMANCE: reine Daten + ein Mesh pro Scherben-Größenklasse,
## Meshes werden gecacht (geteilt). Keine Allokation im Dauerlauf.
## ============================================================

## Eck-Verzerrung als Anteil der Halbkante (hält die Form konvex).
const JITTER := 0.22
## Unter dieser Kantenlänge wird kein eigener Körper mehr erzeugt
## (Muster: globaler Mindestvolumen-Schwellwert bei Godot-Destruction).
const MIN_EDGE := 0.16

static var _mesh_cache: Dictionary = {}


## Zerlegt eine Box in bis zu cuts.x*cuts.y*cuts.z Scherben.
## Liefert Array von Dictionary {center, size, points} in LOKALEN Koordinaten.
static func split_box(size: Vector3, cuts: Vector3i, rng: RandomNumberGenerator) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var cx := maxi(1, cuts.x)
	var cy := maxi(1, cuts.y)
	var cz := maxi(1, cuts.z)
	var cell := Vector3(size.x / float(cx), size.y / float(cy), size.z / float(cz))
	if cell.x < MIN_EDGE or cell.y < MIN_EDGE or cell.z < MIN_EDGE:
		# Zu klein zum Weiterbrechen: ein einziger Klotz.
		out.append(_shard(Vector3.ZERO, size, rng))
		return out
	var half := size * 0.5
	for ix in cx:
		for iy in cy:
			for iz in cz:
				var c := Vector3(
					-half.x + cell.x * (float(ix) + 0.5),
					-half.y + cell.y * (float(iy) + 0.5),
					-half.z + cell.z * (float(iz) + 0.5))
				# Leicht variierende Größe (Fugen look), bleibt innerhalb der Zelle.
				var s := cell * rng.randf_range(0.82, 0.98)
				out.append(_shard(c, s, rng))
	return out


## Eine Scherbe: 8 verzerrte Ecken -> konvex, Mesh + Collider-Punkte identisch.
static func _shard(center: Vector3, size: Vector3, rng: RandomNumberGenerator) -> Dictionary:
	var h := size * 0.5
	var pts: Array[Vector3] = []
	for i in 8:
		var sx := -1.0 if (i & 1) == 0 else 1.0
		var sy := -1.0 if (i & 2) == 0 else 1.0
		var sz := -1.0 if (i & 4) == 0 else 1.0
		var corner := Vector3(sx * h.x, sy * h.y, sz * h.z)
		# Nur NACH INNEN verzerren -> Konvexität bleibt garantiert.
		var j := Vector3(
			rng.randf_range(0.0, JITTER) * h.x * sx,
			rng.randf_range(0.0, JITTER) * h.y * sy,
			rng.randf_range(0.0, JITTER) * h.z * sz)
		pts.append(corner - j)
	return {"center": center, "size": size, "points": pts}


## Mesh für eine Scherbe (aus den 8 Punkten, CW-Winding wie der Rest des Projekts).
static func shard_mesh(points: Array[Vector3]) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Box-Topologie: Index-Bits (x=1, y=2, z=4).
	var faces := [
		[Vector3(0, 0, 1), [1, 5, 7, 3]],
		[Vector3(0, 0, -1), [4, 0, 2, 6]],
		[Vector3(1, 0, 0), [5, 4, 6, 7]],
		[Vector3(-1, 0, 0), [0, 1, 3, 2]],
		[Vector3(0, 1, 0), [3, 7, 6, 2]],
		[Vector3(0, -1, 0), [0, 4, 5, 1]],
	]
	var order := [0, 2, 1, 0, 3, 2]
	for face in faces:
		st.set_normal(face[0])
		var idx: Array = face[1]
		var v0: Vector3 = points[idx[0]]
		var u_axis := ((points[idx[1]] as Vector3) - v0).normalized()
		var v_axis := ((points[idx[3]] as Vector3) - v0).normalized()
		for k in 6:
			var lv: Vector3 = points[idx[order[k]]]
			st.set_uv(Vector2((lv - v0).dot(u_axis), (lv - v0).dot(v_axis)) * 0.25)
			st.add_vertex(lv)
	return st.commit()


## Geteiltes, unverzerrtes Klotz-Mesh (für den Trümmer-Pool: 1 Mesh, viele Instanzen).
static func unit_shard_mesh(key: String, size: Vector3) -> ArrayMesh:
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	var shard := _shard(Vector3.ZERO, size, rng)
	var mesh := shard_mesh(shard["points"])
	_mesh_cache[key] = mesh
	return mesh


## Volumen einer Box (Budget-Entscheidung: weiterbrechen oder nicht).
static func box_volume(size: Vector3) -> float:
	return absf(size.x * size.y * size.z)


## Wie viele Schnitte pro Achse für ein gegebenes Zielstückzahl-Budget?
## (Muster Destronoi MIT: Fragmentzahl wächst exponentiell -> hart deckeln.)
static func cuts_for(size: Vector3, target_pieces: int) -> Vector3i:
	var longest := maxf(size.x, maxf(size.y, size.z))
	if longest <= 0.0 or target_pieces <= 1:
		return Vector3i.ONE
	# Grob gleichmäßige Klötze: Kantenverhältnis bestimmt die Schnitte.
	var n := clampi(int(round(pow(float(target_pieces), 1.0 / 3.0))), 1, 3)
	var cx := clampi(int(round(size.x / longest * float(n))), 1, 3)
	var cy := clampi(int(round(size.y / longest * float(n))), 1, 3)
	var cz := clampi(int(round(size.z / longest * float(n))), 1, 3)
	return Vector3i(maxi(1, cx), maxi(1, cy), maxi(1, cz))
