class_name BerlinLandmarks
extends RefCounted
## ============================================================
## BerlinLandmarks — Prozedurale Code-Modelle der Berliner Wahrzeichen
## (Phase 7). Keine Imports: alles aus Box/Cylinder/Sphere-Meshes.
## ------------------------------------------------------------
## PERFORMANCE:
##  * Jede Landmarke = 1–2 gemergte Meshes (1–2 Draw Calls) + 1 Box-
##    Collider (Convex, kein Trimesh). Low-Poly (8–12 Segmente).
##  * Materialien aus MatLib geteilt (kein neues VRAM pro Instanz).
##  * LOD1 = EINE Silhouette (1 Draw Call), keine Kollision in der Ferne.
## ============================================================

## Baut die volle Landmarke (StaticBody + Meshes) für LOD0.
static func build(type: int) -> Node3D:
	var body := StaticBody3D.new()
	body.name = "Landmark"
	body.collision_layer = 1
	body.collision_mask = 0
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	match type:
		BerlinMap.LM.FERNSEHTURM:
			_turm(body)
			bs.size = Vector3(10, 140, 10)
			col.position = Vector3(0, 70, 0)
		BerlinMap.LM.BRANDENBURGER_TOR:
			_tor(body)
			bs.size = Vector3(42, 24, 14)
			col.position = Vector3(0, 12, 0)
		BerlinMap.LM.REICHSTAG:
			_reichstag(body)
			bs.size = Vector3(62, 26, 42)
			col.position = Vector3(0, 13, 0)
		BerlinMap.LM.DOM:
			_dom(body)
			bs.size = Vector3(42, 32, 42)
			col.position = Vector3(0, 16, 0)
		BerlinMap.LM.SIEGESSAEULE:
			_saeule(body)
			bs.size = Vector3(8, 50, 8)
			col.position = Vector3(0, 25, 0)
		BerlinMap.LM.FUNKTURM:
			_funkturm(body)
			bs.size = Vector3(18, 100, 18)
			col.position = Vector3(0, 50, 0)
		BerlinMap.LM.RATHAUS:
			_rathaus(body)
			bs.size = Vector3(52, 24, 32)
			col.position = Vector3(0, 12, 0)
		BerlinMap.LM.OBERBAUMBRUECKE:
			_bruecke(body)
			bs.size = Vector3(64, 32, 14)
			col.position = Vector3(0, 16, 0)
		BerlinMap.LM.CHECKPOINT:
			_checkpoint(body)
			bs.size = Vector3(8, 5, 6)
			col.position = Vector3(0, 2.5, 0)
		BerlinMap.LM.OLYMPIASTADION:
			_olympiastadion(body)
			bs.size = Vector3(120, 26, 96)
			col.position = Vector3(0, 13, 0)
		BerlinMap.LM.EASTSIDE_GALLERY:
			_eastside(body)
			bs.size = Vector3(120, 4, 2)
			col.position = Vector3(0, 2, 0)
		BerlinMap.LM.POTSDAMER_PLATZ:
			_potsdamer(body)
			bs.size = Vector3(70, 60, 60)
			col.position = Vector3(0, 30, 0)
		BerlinMap.LM.TEMPELHOFER_FELD:
			_tempelhof(body)
			bs.size = Vector3(150, 18, 40)
			col.position = Vector3(0, 9, 0)
		BerlinMap.LM.SCHLOSS_CHARLOTTENBURG:
			_schloss(body)
			bs.size = Vector3(90, 24, 34)
			col.position = Vector3(0, 12, 0)
		BerlinMap.LM.BIERPINSEL:
			_bierpinsel(body)
			bs.size = Vector3(16, 46, 16)
			col.position = Vector3(0, 23, 0)
	col.shape = bs
	body.add_child(col)
	_apply_real_scale(body, col, bs, type)
	return body


## Phase 20: Maßstäbliche Höhe (ScaleLib). Kleine Strukturen (<8 m Ist)
## bleiben lebensgroß 1:1 (realistisch), hohe werden vertikal komprimiert
## (real ÷ VERTICAL_SCALE). Nur Y-Skalierung — Grundfläche bleibt.
static func _apply_real_scale(body: Node3D, col: CollisionShape3D, bs: BoxShape3D, type: int) -> void:
	var ist := bs.size.y
	if ist < 8.0:
		return
	var target := ScaleLib.landmark_height(type)
	var ratio := target / ist
	if absf(ratio - 1.0) < 0.02:
		return
	for ch in body.get_children():
		if ch is MeshInstance3D:
			(ch as MeshInstance3D).scale.y *= ratio
	bs.size.y = target
	col.position.y *= ratio


## LOD1-Silhouette: EIN gemergtes Mesh (1 Draw Call), keine Kollision.
static func build_silhouette(type: int) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	match type:
		BerlinMap.LM.FERNSEHTURM:
			_box(st, Transform3D(Basis(), Vector3(0, 60, 0)), Vector3(6, 120, 6))
			_box(st, Transform3D(Basis(), Vector3(0, 95, 0)), Vector3(20, 16, 20))
		BerlinMap.LM.BRANDENBURGER_TOR:
			_box(st, Transform3D(Basis(), Vector3(0, 11, 0)), Vector3(42, 22, 12))
		BerlinMap.LM.REICHSTAG:
			_box(st, Transform3D(Basis(), Vector3(0, 12, 0)), Vector3(60, 24, 40))
			_box(st, Transform3D(Basis(), Vector3(0, 30, 0)), Vector3(20, 12, 20))
		BerlinMap.LM.DOM:
			_box(st, Transform3D(Basis(), Vector3(0, 14, 0)), Vector3(40, 28, 40))
			_box(st, Transform3D(Basis(), Vector3(0, 34, 0)), Vector3(22, 12, 22))
		BerlinMap.LM.SIEGESSAEULE:
			_box(st, Transform3D(Basis(), Vector3(0, 22, 0)), Vector3(5, 44, 5))
		BerlinMap.LM.FUNKTURM:
			_box(st, Transform3D(Basis(), Vector3(0, 50, 0)), Vector3(14, 100, 14))
		BerlinMap.LM.RATHAUS:
			_box(st, Transform3D(Basis(), Vector3(0, 11, 0)), Vector3(50, 22, 30))
			_box(st, Transform3D(Basis(), Vector3(0, 30, 0)), Vector3(12, 40, 12))
		BerlinMap.LM.OBERBAUMBRUECKE:
			_box(st, Transform3D(Basis(), Vector3(0, 10, 0)), Vector3(62, 6, 12))
			_box(st, Transform3D(Basis(), Vector3(-26, 16, 0)), Vector3(10, 30, 10))
			_box(st, Transform3D(Basis(), Vector3(26, 16, 0)), Vector3(10, 30, 10))
		BerlinMap.LM.CHECKPOINT:
			_box(st, Transform3D(Basis(), Vector3(0, 2, 0)), Vector3(7, 4, 5))
		BerlinMap.LM.OLYMPIASTADION:
			_box(st, Transform3D(Basis(), Vector3(0, 11, 0)), Vector3(118, 22, 94))
		BerlinMap.LM.EASTSIDE_GALLERY:
			_box(st, Transform3D(Basis(), Vector3(0, 2, 0)), Vector3(120, 4, 1.4))
		BerlinMap.LM.POTSDAMER_PLATZ:
			_box(st, Transform3D(Basis(), Vector3(-18, 26, 0)), Vector3(22, 52, 22))
			_box(st, Transform3D(Basis(), Vector3(16, 20, 12)), Vector3(20, 40, 20))
			_box(st, Transform3D(Basis(), Vector3(4, 14, -18)), Vector3(26, 28, 18))
		BerlinMap.LM.TEMPELHOFER_FELD:
			_box(st, Transform3D(Basis(), Vector3(0, 8, 0)), Vector3(148, 16, 38))
		BerlinMap.LM.SCHLOSS_CHARLOTTENBURG:
			_box(st, Transform3D(Basis(), Vector3(0, 10, 0)), Vector3(88, 20, 32))
			_box(st, Transform3D(Basis(), Vector3(0, 26, 0)), Vector3(16, 16, 16))
		BerlinMap.LM.BIERPINSEL:
			_box(st, Transform3D(Basis(), Vector3(0, 16, 0)), Vector3(7, 32, 7))
			_box(st, Transform3D(Basis(), Vector3(0, 36, 0)), Vector3(16, 12, 16))
	return st.commit()


# ------------------------------------------------------------
# Einzelmodelle (gemergte Meshes, geteilte Materialien)
# ------------------------------------------------------------

static func _turm(body: Node3D) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var shaft := CylinderMesh.new()
	shaft.top_radius = 2.5
	shaft.bottom_radius = 4.0
	shaft.height = 110.0
	shaft.radial_segments = 10
	st.append_from(shaft, 0, Transform3D(Basis(), Vector3(0, 55, 0)))
	var sphere := SphereMesh.new()
	sphere.radius = 11.0
	sphere.height = 22.0
	sphere.radial_segments = 12
	sphere.rings = 8
	st.append_from(sphere, 0, Transform3D(Basis(), Vector3(0, 92, 0)))
	var antenna := CylinderMesh.new()
	antenna.top_radius = 0.4
	antenna.bottom_radius = 1.0
	antenna.height = 30.0
	antenna.radial_segments = 6
	st.append_from(antenna, 0, Transform3D(Basis(), Vector3(0, 125, 0)))
	_add_mesh(body, st.commit(), "metal")


static func _tor(body: Node3D) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 6:
		var x := -17.5 + i * 7.0
		_box(st, Transform3D(Basis(), Vector3(x, 9, 0)), Vector3(2.5, 18, 2.5))
	_box(st, Transform3D(Basis(), Vector3(0, 20, 0)), Vector3(42, 4, 12))
	_box(st, Transform3D(Basis(), Vector3(0, 24, 0)), Vector3(10, 4, 6))   # Quadriga-Block
	_add_mesh(body, st.commit(), "concrete")


static func _reichstag(body: Node3D) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(st, Transform3D(Basis(), Vector3(0, 12, 0)), Vector3(60, 24, 40))
	for cx in [-26, 26]:
		for cz in [-16, 16]:
			_box(st, Transform3D(Basis(), Vector3(cx, 16, cz)), Vector3(8, 32, 8))
	_add_mesh(body, st.commit(), "facade_alt")
	var dome := SphereMesh.new()
	dome.radius = 12.0
	dome.height = 24.0
	dome.radial_segments = 12
	dome.rings = 8
	var dst := SurfaceTool.new()
	dst.begin(Mesh.PRIMITIVE_TRIANGLES)
	dst.append_from(dome, 0, Transform3D(Basis(), Vector3(0, 26, 0)))
	_add_mesh(body, dst.commit(), "glass")


static func _dom(body: Node3D) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(st, Transform3D(Basis(), Vector3(0, 13, 0)), Vector3(40, 26, 40))
	_add_mesh(body, st.commit(), "facade_alt")
	var dst := SurfaceTool.new()
	dst.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dome := SphereMesh.new()
	dome.radius = 13.0
	dome.height = 26.0
	dome.radial_segments = 12
	dome.rings = 8
	dst.append_from(dome, 0, Transform3D(Basis(), Vector3(0, 28, 0)))
	for cx in [-15, 15]:
		for cz in [-15, 15]:
			var small := SphereMesh.new()
			small.radius = 4.0
			small.height = 8.0
			small.radial_segments = 8
			small.rings = 6
			dst.append_from(small, 0, Transform3D(Basis(), Vector3(cx, 28, cz)))
	_add_mesh(body, dst.commit(), "roof")


static func _saeule(body: Node3D) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var col := CylinderMesh.new()
	col.top_radius = 2.5
	col.bottom_radius = 3.5
	col.height = 42.0
	col.radial_segments = 10
	st.append_from(col, 0, Transform3D(Basis(), Vector3(0, 21, 0)))
	_box(st, Transform3D(Basis(), Vector3(0, 1.5, 0)), Vector3(10, 3, 10))
	_add_mesh(body, st.commit(), "concrete")
	var gst := SurfaceTool.new()
	gst.begin(Mesh.PRIMITIVE_TRIANGLES)
	var statue := CylinderMesh.new()
	statue.top_radius = 0.5
	statue.bottom_radius = 2.5
	statue.height = 8.0
	statue.radial_segments = 8
	gst.append_from(statue, 0, Transform3D(Basis(), Vector3(0, 46, 0)))
	_add_mesh(body, gst.commit(), "accent")


static func _funkturm(body: Node3D) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Vereinfachter Gitterturm: 4 konvergierende Streben + Plattform.
	for cx in [-1, 1]:
		for cz in [-1, 1]:
			var bottom := Vector3(cx * 8, 0, cz * 8)
			var top := Vector3(cx * 2, 90, cz * 2)
			_strut(st, bottom, top, 1.0)
	_box(st, Transform3D(Basis(), Vector3(0, 70, 0)), Vector3(10, 4, 10))
	var antenna := CylinderMesh.new()
	antenna.top_radius = 0.3
	antenna.bottom_radius = 0.8
	antenna.height = 20.0
	antenna.radial_segments = 6
	st.append_from(antenna, 0, Transform3D(Basis(), Vector3(0, 100, 0)))
	_add_mesh(body, st.commit(), "metal")


static func _rathaus(body: Node3D) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(st, Transform3D(Basis(), Vector3(0, 11, 0)), Vector3(50, 22, 30))
	_box(st, Transform3D(Basis(), Vector3(0, 30, 0)), Vector3(12, 40, 12))
	_box(st, Transform3D(Basis(), Vector3(0, 52, 0)), Vector3(6, 6, 6))
	_add_mesh(body, st.commit(), "brick")


static func _bruecke(body: Node3D) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(st, Transform3D(Basis(), Vector3(0, 8, 0)), Vector3(62, 4, 12))
	for cx in [-26, 26]:
		_box(st, Transform3D(Basis(), Vector3(cx, 16, 0)), Vector3(10, 30, 10))
		_box(st, Transform3D(Basis(), Vector3(cx, 33, 0)), Vector3(6, 6, 6))
	_add_mesh(body, st.commit(), "brick")


static func _checkpoint(body: Node3D) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(st, Transform3D(Basis(), Vector3(0, 2, 0)), Vector3(6, 4, 4))
	_box(st, Transform3D(Basis(), Vector3(4, 3, 0)), Vector3(0.5, 6, 0.5))
	_box(st, Transform3D(Basis(), Vector3(4, 5.5, 0)), Vector3(3, 1.5, 0.3))
	_add_mesh(body, st.commit(), "concrete")


# ------------------------------------------------------------
# Helfer
# ------------------------------------------------------------

# ------------------------------------------------------------
# Phase 12: sechs weitere Ikonen (100 % Code, gemergte Meshes)
# ------------------------------------------------------------

## Olympiastadion: Oval-Ring aus 16 Segmenten + Flutlichtmasten.
static func _olympiastadion(body: Node3D) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 16:
		var a := float(i) / 16.0 * TAU
		var x := cos(a) * 56.0
		var z := sin(a) * 44.0
		var xf := Transform3D(Basis(Vector3.UP, -a), Vector3(x, 11.0, z))
		_box(st, xf, Vector3(24, 22, 10))
	_add_mesh(body, st.commit(), "concrete")
	var mast := SurfaceTool.new()
	mast.begin(Mesh.PRIMITIVE_TRIANGLES)
	for c in [Vector2(-52, -40), Vector2(52, -40), Vector2(-52, 40), Vector2(52, 40)]:
		_box(mast, Transform3D(Basis(), Vector3(c.x, 20, c.y)), Vector3(1.6, 40, 1.6))
		_box(mast, Transform3D(Basis(), Vector3(c.x, 40, c.y)), Vector3(7, 3, 2))
	_add_mesh(body, mast.commit(), "metal")
	# Rasen (Innenfeld).
	var pitch := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(96, 64)
	pitch.mesh = pm
	pitch.material_override = MatLib.get_mat("pine")
	pitch.position = Vector3(0, 0.06, 0)
	pitch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(pitch)


## East Side Gallery: Mauersegmente mit Farbflächen (Graffiti-Andeutung).
static func _eastside(body: Node3D) -> void:
	var wall := SurfaceTool.new()
	wall.begin(Mesh.PRIMITIVE_TRIANGLES)
	var paint := SurfaceTool.new()
	paint.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 30:
		var x := -59.0 + float(i) * 4.0
		_box(wall, Transform3D(Basis(), Vector3(x, 1.8, 0)), Vector3(3.8, 3.6, 0.5))
		# Jedes dritte Segment bekommt eine bemalte Fläche.
		if i % 3 == 0:
			_box(paint, Transform3D(Basis(), Vector3(x, 1.9, -0.3)), Vector3(3.4, 2.6, 0.08))
	_add_mesh(body, wall.commit(), "concrete")
	_add_mesh(body, paint.commit(), "poi_cyan")


## Potsdamer Platz: drei Hochhaus-Körper + Zeltdach (Sony Center).
static func _potsdamer(body: Node3D) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(st, Transform3D(Basis(), Vector3(-18, 26, 0)), Vector3(22, 52, 22))
	_box(st, Transform3D(Basis(), Vector3(16, 20, 12)), Vector3(20, 40, 20))
	_box(st, Transform3D(Basis(), Vector3(4, 14, -18)), Vector3(26, 28, 18))
	_add_mesh(body, st.commit(), "metal")
	# Zeltdach: flacher Kegel aus 8 Segmenten.
	var tent := SurfaceTool.new()
	tent.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 8:
		var a := float(i) / 8.0 * TAU
		var xf := Transform3D(Basis(Vector3.UP, -a), Vector3(cos(a) * 14.0, 30.0, sin(a) * 14.0 + 2.0))
		_box(tent, xf, Vector3(12, 0.6, 9))
	_add_mesh(body, tent.commit(), "poi_white")


## Tempelhofer Feld: langgestreckter Flughafen-Kopf + Rollfeld.
static func _tempelhof(body: Node3D) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(st, Transform3D(Basis(), Vector3(0, 8, 0)), Vector3(148, 16, 34))
	_box(st, Transform3D(Basis(), Vector3(0, 17, 0)), Vector3(60, 3, 30))
	for i in 6:
		var x := -60.0 + float(i) * 24.0
		_box(st, Transform3D(Basis(), Vector3(x, 4, -18)), Vector3(14, 8, 3))
	_add_mesh(body, st.commit(), "facade_platte")
	var field := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(220, 150)
	field.mesh = pm
	field.material_override = MatLib.get_mat("asphalt")
	field.position = Vector3(0, 0.05, 95)
	field.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(field)


## Schloss Charlottenburg: Barock-Flügel + Mittelkuppel + Seitenflügel.
static func _schloss(body: Node3D) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(st, Transform3D(Basis(), Vector3(0, 10, 0)), Vector3(88, 20, 30))
	_box(st, Transform3D(Basis(), Vector3(-42, 8, 16)), Vector3(18, 16, 22))
	_box(st, Transform3D(Basis(), Vector3(42, 8, 16)), Vector3(18, 16, 22))
	_add_mesh(body, st.commit(), "facade_alt")
	var cup := SurfaceTool.new()
	cup.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(cup, Transform3D(Basis(), Vector3(0, 24, 0)), Vector3(16, 10, 16))
	var dome := SphereMesh.new()
	dome.radius = 8.0
	dome.height = 12.0
	dome.radial_segments = 10
	dome.rings = 5
	cup.append_from(dome, 0, Transform3D(Basis(), Vector3(0, 32, 0)))
	_add_mesh(body, cup.commit(), "roof")


## Bierpinsel: Futuristischer Turm auf schlankem Schaft (Steglitz-Ikone).
static func _bierpinsel(body: Node3D) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(st, Transform3D(Basis(), Vector3(0, 16, 0)), Vector3(7, 32, 7))
	_add_mesh(body, st.commit(), "concrete")
	var head := SurfaceTool.new()
	head.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Drei gestapelte, rotierte Kisten = "Pinsel"-Kopf.
	_box(head, Transform3D(Basis(Vector3.UP, 0.3), Vector3(0, 33, 0)), Vector3(15, 5, 15))
	_box(head, Transform3D(Basis(Vector3.UP, 0.7), Vector3(0, 38, 0)), Vector3(13, 5, 13))
	_box(head, Transform3D(Basis(Vector3.UP, 1.1), Vector3(0, 43, 0)), Vector3(10, 5, 10))
	_add_mesh(body, head.commit(), "poi_red")


static func _add_mesh(body: Node3D, mesh: Mesh, mat: String) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = MatLib.get_mat(mat)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	body.add_child(mi)


## Strebe (schmale Box) zwischen zwei Punkten für den Funkturm.
static func _strut(st: SurfaceTool, a: Vector3, b: Vector3, thickness: float) -> void:
	var mid := (a + b) * 0.5
	var dir := (b - a)
	var length := dir.length()
	var basis := Basis()
	if length > 0.001:
		var up := dir.normalized()
		var right := Vector3.UP.cross(up)
		if right.length() < 0.001:
			right = Vector3.RIGHT
		right = right.normalized()
		var fwd := right.cross(up).normalized()
		basis = Basis(right, up, fwd)
	_box(st, Transform3D(basis, mid), Vector3(thickness, length, thickness))


## Box in SurfaceTool (CW-Winding wie Godot), für Merge-Geometrie.
static func _box(st: SurfaceTool, xf: Transform3D, size: Vector3) -> void:
	var h := size * 0.5
	var faces := [
		[Vector3(0, 0, 1), [Vector3(-h.x, -h.y, h.z), Vector3(h.x, -h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z)]],
		[Vector3(0, 0, -1), [Vector3(h.x, -h.y, -h.z), Vector3(-h.x, -h.y, -h.z), Vector3(-h.x, h.y, -h.z), Vector3(h.x, h.y, -h.z)]],
		[Vector3(1, 0, 0), [Vector3(h.x, -h.y, h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(h.x, h.y, h.z)]],
		[Vector3(-1, 0, 0), [Vector3(-h.x, -h.y, -h.z), Vector3(-h.x, -h.y, h.z), Vector3(-h.x, h.y, h.z), Vector3(-h.x, h.y, -h.z)]],
		[Vector3(0, 1, 0), [Vector3(-h.x, h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(h.x, h.y, -h.z), Vector3(-h.x, h.y, -h.z)]],
		[Vector3(0, -1, 0), [Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, -h.y, h.z), Vector3(-h.x, -h.y, h.z)]],
	]
	var tri_order := [0, 2, 1, 0, 3, 2]
	for face in faces:
		st.set_normal(xf.basis * face[0])
		var verts: Array = face[1]
		for i in 6:
			st.add_vertex(xf * verts[tri_order[i]])
