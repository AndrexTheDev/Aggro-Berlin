class_name BerlinFacade
extends RefCounted
## ============================================================
## BerlinFacade — Fassaden- und Dachdetails aus Code (Phase 12)
## ------------------------------------------------------------
## Macht aus Kisten echte Berliner Häuser: Sattel-/Mansarddach
## (Altbau), Flachdach mit Attika (Platte), Shed-Dach (Industrie),
## dazu Traufgesims, Balkone/Loggien, Erdgeschoss-Schaufenster und
## Schornstein. Dachformen-Taxonomie: OSM Simple 3D Buildings;
## Detailauswahl nach OSM2World (MIT) und Geoportal-LoD2-Fakten.
## ------------------------------------------------------------
## PERFORMANCE: Details werden pro Haus in WENIGE Meshes gemergt
## (Dach 1, Balkone 1, Gesims/Schaufenster 1). Keine neuen Materialien
## (alles aus MatLib). Keine Extra-Draw-Calls für die Fassade selbst.
## ============================================================

## Budget-Schalter (perf_probe / schwache Hardware).
static var enabled: bool = true


## Dach-Prisma (Sattel/Mansard/Shed). Basis liegt auf y = size.y.
static func roof_mesh(size: Vector3, roof_type: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := size.x
	var d := size.z
	var h := size.y
	match roof_type:
		BerlinDetail.Roof.FLAT:
			# Attika: umlaufender Rand auf dem Flachdach.
			_box(st, Vector3(0, h + 0.35, -d * 0.5 + 0.15), Vector3(w, 0.7, 0.3))
			_box(st, Vector3(0, h + 0.35, d * 0.5 - 0.15), Vector3(w, 0.7, 0.3))
			_box(st, Vector3(-w * 0.5 + 0.15, h + 0.35, 0), Vector3(0.3, 0.7, d))
			_box(st, Vector3(w * 0.5 - 0.15, h + 0.35, 0), Vector3(0.3, 0.7, d))
		BerlinDetail.Roof.SHED:
			# Pultdach: eine schräge Fläche (Industriehalle).
			var rh := 1.8
			var a := Vector3(-w * 0.5, h, -d * 0.5)
			var b := Vector3(w * 0.5, h, -d * 0.5)
			var c := Vector3(w * 0.5, h + rh, d * 0.5)
			var e := Vector3(-w * 0.5, h + rh, d * 0.5)
			_quad(st, a, e, c, b, Vector3(0, 1, -0.4).normalized())
			_box(st, Vector3(0, h + rh * 0.5, d * 0.5 - 0.15), Vector3(w, rh, 0.3))
		BerlinDetail.Roof.MANSARD:
			# Mansard: steile untere, flache obere Böschung.
			_gable(st, w, d, h, 2.6, 0.42)
			_gable(st, w * 0.62, d * 0.42, h + 2.6, 1.1, 0.0)
		_:
			_gable(st, w, d, h, 2.8, 0.0)
	return st.commit()


## Satteldach: First entlang X. optional inset (Mansard-Oberteil).
static func _gable(st: SurfaceTool, w: float, d: float, h: float, rh: float, _inset: float) -> void:
	var a := Vector3(-w * 0.5, h, -d * 0.5)
	var b := Vector3(w * 0.5, h, -d * 0.5)
	var c := Vector3(w * 0.5, h, d * 0.5)
	var e := Vector3(-w * 0.5, h, d * 0.5)
	var r1 := Vector3(-w * 0.5, h + rh, 0)
	var r2 := Vector3(w * 0.5, h + rh, 0)
	var nf := Vector3(0, d * 0.5, -rh).normalized()
	var nb := Vector3(0, d * 0.5, rh).normalized()
	_quad(st, a, r1, r2, b, nf)          # vordere Böschung
	_quad(st, c, r2, r1, e, nb)          # hintere Böschung
	_tri(st, a, e, r1, Vector3(-1, 0, 0))  # Giebel links
	_tri(st, c, b, r2, Vector3(1, 0, 0))   # Giebel rechts


## Liefert Detail-Meshes mit Ankerpunkt: {mesh, mat, anchor}.
## Der Anker ist die Fassadenstelle, an der das Detail hängt — stirbt
## die Zelle dort, wird das Detail ausgeblendet (Geo-Mod-Lehre:
## keine Details/Decals auf entfernten Flächen schweben lassen).
static func build_details(size: Vector3, module: int, seed_value: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not enabled:
		return out
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var w := size.x
	var h := size.y
	var d := size.z
	var roof_type := BerlinDetail.roof_for(module, rng)
	out.append({"mesh": roof_mesh(size, roof_type), "mat": "roof", "anchor": Vector3(0, h, 0)})

	# Traufgesims + Erdgeschoss-Schaufenster in EINEM Mesh.
	var trim := SurfaceTool.new()
	trim.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(trim, Vector3(0, h - 0.35, -d * 0.5 - 0.12), Vector3(w + 0.3, 0.5, 0.35))
	_box(trim, Vector3(0, 3.1, -d * 0.5 - 0.1), Vector3(w * 0.92, 0.35, 0.3))
	_box(trim, Vector3(0, 1.5, -d * 0.5 - 0.06), Vector3(w * 0.8, 2.4, 0.12))
	out.append({"mesh": trim.commit(), "mat": "poi_dark", "anchor": Vector3(0, 1.5, -d * 0.5)})

	# Balkone (Altbau) bzw. Loggien-Streifen (Platte).
	var bal := SurfaceTool.new()
	bal.begin(Mesh.PRIMITIVE_TRIANGLES)
	var has_balcony := false
	if module == 0:
		var rows := int(floor((h - 4.0) / 3.2))
		for r in clampi(rows, 0, 4):
			var y := 4.6 + float(r) * 3.2
			for c in 3:
				var x := -w * 0.28 + float(c) * w * 0.28
				_box(bal, Vector3(x, y, -d * 0.5 - 0.5), Vector3(2.0, 0.16, 1.0))
				_box(bal, Vector3(x, y + 0.5, -d * 0.5 - 0.95), Vector3(2.0, 0.9, 0.1))
				has_balcony = true
	elif module == 1:
		# Plattenbau: durchgehende Loggien-Bänder (typische Platte).
		var rows := int(floor((h - 3.0) / 3.0))
		for r in clampi(rows, 0, 6):
			var y := 3.4 + float(r) * 3.0
			_box(bal, Vector3(w * 0.22, y, -d * 0.5 - 0.35), Vector3(w * 0.42, 0.18, 0.7))
			_box(bal, Vector3(w * 0.22, y + 0.45, -d * 0.5 - 0.65), Vector3(w * 0.42, 0.8, 0.08))
			has_balcony = true
	if has_balcony:
		out.append({"mesh": bal.commit(), "mat": "concrete", "anchor": Vector3(0, h * 0.5, -d * 0.5)})

	# Schornstein / Dachaufbau (nicht bei Industrie).
	if module != 2 and roof_type != BerlinDetail.Roof.FLAT:
		var ch := SurfaceTool.new()
		ch.begin(Mesh.PRIMITIVE_TRIANGLES)
		_box(ch, Vector3(w * 0.25, h + 2.2, 0.6), Vector3(0.9, 2.6, 0.9))
		out.append({"mesh": ch.commit(), "mat": "brick", "anchor": Vector3(w * 0.25, h, 0.6)})
	return out


# ------------------------------------------------------------
# Geometrie-Helfer (CW-Winding wie im restlichen Projekt)
# ------------------------------------------------------------

## Weltmaß-UVs wie WorldStreamer._append_box (1 Kachel = 4 m).
## WICHTIG: SurfaceTool verbietet Vertices mit/ohne UV in einer Surface
## -> jede neue Fläche muss UVs setzen, sonst 144 Engine-Fehler.
static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
	st.set_normal(n)
	var verts := [a, b, c, d]
	var u_axis := (b - a).normalized()
	var v_axis := (d - a).normalized()
	var order := [0, 2, 1, 0, 3, 2]
	for i in 6:
		var lv: Vector3 = verts[order[i]]
		st.set_uv(Vector2((lv - a).dot(u_axis), (lv - a).dot(v_axis)) * 0.25)
		st.add_vertex(lv)


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> void:
	st.set_normal(n)
	var u_axis := (b - a).normalized()
	var v_axis := (c - a).normalized()
	for lv in [a, c, b]:
		st.set_uv(Vector2((lv - a).dot(u_axis), (lv - a).dot(v_axis)) * 0.25)
		st.add_vertex(lv)


static func _box(st: SurfaceTool, center: Vector3, size: Vector3) -> void:
	WorldStreamer._append_box(st, Transform3D(Basis(), center), size)
