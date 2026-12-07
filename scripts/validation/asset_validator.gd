class_name AssetValidator
extends RefCounted
## ============================================================
## AssetValidator — prozedurale Asset-Prüfung (Größe, Skala,
## Spiegelung, Pivot/Bodenkontakt).
## ------------------------------------------------------------
## Prüft:
##   1) JEDE Node3D im Baum: basis.determinant() <= 0 → ERROR
##      (Spiegelung/180°-Flipped Basis statt Skalierung)
##      Basis-Spaltenlängen (= lokale Skala) <= 0.001 bzw.
##      >= 100 → ERROR.
##   2) Getaggte Asset-Roots (Meta "validation_category"):
##      combined AABB über ALLE VisualInstance3D-Kinder
##      (MultiMeshInstance3D eingeschlossen); Vergleich gegen
##      Kategorie-Profil (Soll-Maße + Toleranz):
##      Skelett-Meshes (MeshInstance3D mit Knochen-Gewichten) werden in
##      der AKTUELLEN Pose gemessen — get_aabb() liefert dort nur die
##      Ruhepose (Arme abgespreizt, 1,1–1,35 m breit statt ~0,5 m).
##        * Ist/Soll-Mitte < 0.25 oder > 4.0 → ERROR
##        * außerhalb Profil-Intervall (±33 % Slack) → WARN
##        * Pivot-/Bodenkontakt: Abweichung der AABB-Unterkante
##          > max_pivot_offset → WARN (>4x → ERROR)
##        * getaggtes Asset ohne VisualInstance3D → ERROR
##   3) MultiMesh-Instanzen (Bäume): Skala/Determinante je Instance.
##      Profil-Durchmesser der gebackenen Mesh-AABB vs. Profil → WARN.
## ============================================================


static func run(root: Node, cfg: ValidationConfig, report: ValidationReport) -> void:
	print("[VALIDATE] asset: starte Prüfung …")
	_check_all_nodes(root, cfg, report)
	var tagged := []
	_walk(root, func(n: Node):
		if n is Node3D and n.has_meta("validation_category"):
			tagged.append(n))
	for asset in tagged:
		_check_asset(asset as Node3D, cfg, report)
	print("[VALIDATE] asset: %d getaggte Assets geprüft" % tagged.size())


## ------------------------------------------------------------
## (1) Determinante / Basis-Skala für ALLE Node3D
## ------------------------------------------------------------
static func _check_all_nodes(root: Node, cfg: ValidationConfig, report: ValidationReport) -> void:
	_walk(root, func(n: Node):
		if not (n is Node3D):
			return
		# VehicleWheel3D: der Engine-Simulationscode überschreibt die lokale
		# Basis jedes Wheels pro Physik-Schritt absichtlich mit einem
		# gespiegelten Frame (Basis aus [right, up, fwd] mit fwd = up × right
		# ⇒ det ≈ −1; siehe vehicle_body_3d.cpp → m_worldTransform). Die
		# Autoren können diese Basis nicht kontrollieren — ein det <= 0 hier
		# ist Engine-Design, kein Asset-Fehler, und würde sonst 12+
		# Fehlalarme pro Fahrzeug erzeugen — kein Asset-Pivot-Problem.
		if n is VehicleWheel3D:
			return
		var n3 := n as Node3D
		var b := n3.basis
		var det := b.determinant()
		if det <= 0.0:
			report.error("asset", n3.get_path(), n3.global_position,
				"basis.determinant() <= 0 — gespiegelte/verdrehte Basis",
				{"det": det, "node": n3.get_class()})
		var s := b.get_scale()
		if s.x <= cfg.ABS_SCALE_MIN or s.y <= cfg.ABS_SCALE_MIN or s.z <= cfg.ABS_SCALE_MIN \
				or s.x >= cfg.ABS_SCALE_MAX or s.y >= cfg.ABS_SCALE_MAX or s.z >= cfg.ABS_SCALE_MAX:
			report.error("asset", n3.get_path(), n3.global_position,
				"Basis-Skala außerhalb [0.001, 100]",
				{"scale": [s.x, s.y, s.z], "node": n3.get_class()})
	)


## ------------------------------------------------------------
## (2) Getaggte Assets — Profil, Faktor, Pivot
## ------------------------------------------------------------
static func _check_asset(asset: Node3D, cfg: ValidationConfig, report: ValidationReport) -> void:
	var cat := str(asset.get_meta("validation_category"))
	var path := asset.get_path()
	var p := cfg.profile(cat)
	if p.is_empty():
		report.warn("asset", path, asset.global_position,
			"unbekannte validation_category '%s' — Profil-Check übersprungen" % cat,
			{"category": cat})
		return

	# MultiMesh-Assets (Bäume): eigenes, leiseres Verfahren.
	if asset is MultiMeshInstance3D:
		_check_multimesh(asset as MultiMeshInstance3D, p, cfg, report)
		return

	var combined := combined_local_aabb(asset)
	if int(combined["visuals"]) == 0:
		report.error("asset", path, asset.global_position,
			"getaggtes Asset ohne VisualInstance3D-Kinder",
			{"category": cat})
		return
	var local_aabb: AABB = combined["aabb"] as AABB
	var size := local_aabb.size
	var pmin: Vector3 = p["min"] as Vector3
	var pmax: Vector3 = p["max"] as Vector3
	var mid := (pmin + pmax) * 0.5

	# Faktor-Härte (0.25 / 4.0) — immer ERROR.
	if bool(p.get("check_factor", true)):
		for i in 3:
			var f: float = size[i] / maxf(mid[i], 0.0001)
			if f < cfg.SCALE_FACTOR_ERROR_MIN or f > cfg.SCALE_FACTOR_ERROR_MAX:
				report.error("asset", path, asset.global_position,
					"Größenfaktor Achse %d außerhalb [0.25, 4.0]" % i,
					{"category": cat, "axis": i, "factor": f, "size": _v3(size), "soll_mid": _v3(mid)})

	# Profil-Intervall mit 33 % Slack → WARN (keine Achsen-Fehler erzeugt).
	var slack_lo := pmin * 0.75
	var slack_hi := pmax * 1.33
	var off := []
	for i in 3:
		if size[i] < slack_lo[i] or size[i] > slack_hi[i]:
			off.append("xyz[%d]=%.2f∉[%.2f, %.2f]" % [i, size[i], slack_lo[i], slack_hi[i]])
	if not off.is_empty():
		report.warn("asset", path, asset.global_position,
			"Asset außerhalb Profil-Toleranz: %s" % ", ".join(off),
			{"category": cat, "size": _v3(size), "soll_min": _v3(pmin), "soll_max": _v3(pmax)})

	# Pivot-/Bodenkontakt.
	var max_pivot := float(p.get("max_pivot_offset", 0.5))
	if str(p.get("pivot_mode", "origin_relative")) == "ground_zero":
		var world_aabb := local_aabb
		world_aabb = asset.global_transform * world_aabb
		var deviation := absf(world_aabb.position.y)
		_report_pivot(report, asset, deviation, max_pivot, "Welt-AABB-Unterkante ≠ y=0", {"category": cat, "min_y": world_aabb.position.y})
	else:
		var deviation := absf(local_aabb.position.y)
		_report_pivot(report, asset, deviation, max_pivot, "lokale AABB-Unterkante ≠ Ursprung (Pivot verschoben?)", {"category": cat, "local_min_y": local_aabb.position.y})


static func _report_pivot(report: ValidationReport, asset: Node3D, deviation: float, max_pivot: float, message: String, metrics: Dictionary) -> void:
	if deviation <= max_pivot:
		return
	metrics["deviation"] = deviation
	metrics["max_pivot_offset"] = max_pivot
	if deviation > max_pivot * 4.0:
		report.error("asset", asset.get_path(), asset.global_position, message, metrics)
	else:
		report.warn("asset", asset.get_path(), asset.global_position, message, metrics)


## ------------------------------------------------------------
## (3) MultiMesh — Grundkontrolle + Mesh-Profil
## ------------------------------------------------------------
static func _check_multimesh(mmi: MultiMeshInstance3D, p: Dictionary, cfg: ValidationConfig, report: ValidationReport) -> void:
	var path := mmi.get_path()
	var cat := str(mmi.get_meta("validation_category"))
	var mm := mmi.multimesh
	if mm == null:
		report.error("asset", path, mmi.global_position, "MultiMeshInstance3D ohne multimesh", {"category": cat})
		return
	if mm.mesh != null:
		var mesh_size: Vector3 = mm.mesh.get_aabb().size
		var pmin: Vector3 = p["min"] as Vector3
		var pmax: Vector3 = p["max"] as Vector3
		# Gebackenes Mesh darf maximal die Profil-Spanne sprengen; sonst
		# ist das Quell-Asset unbrauchbar groß/klein.
		if mesh_size.x < pmin.x * 0.25 or mesh_size.y < pmin.y * 0.25 or mesh_size.z < pmin.z * 0.25 \
				or mesh_size.x > pmax.x * 2.0 or mesh_size.y > pmax.y * 2.0 or mesh_size.z > pmax.z * 2.0:
			report.warn("asset", path, mmi.global_position,
				"Quell-Mesh außerhalb Profil-Spanne",
				{"category": cat, "mesh_size": _v3(mesh_size), "soll_min": _v3(pmin), "soll_max": _v3(pmax)})
	var n := mm.get_instance_count()
	for i in n:
		var t := mm.get_instance_transform(i)
		var b := t.basis
		var det := b.determinant()
		if det <= 0.0:
			report.error("asset", path, mmi.global_position,
				"MultiMesh-Instance %d: Determinante <= 0" % i, {"instance": i, "det": det})
			continue
		var s := b.get_scale()
		if s.x <= cfg.ABS_SCALE_MIN or s.y <= cfg.ABS_SCALE_MIN or s.z <= cfg.ABS_SCALE_MIN \
				or s.x >= cfg.ABS_SCALE_MAX or s.y >= cfg.ABS_SCALE_MAX or s.z >= cfg.ABS_SCALE_MAX:
			report.error("asset", path, mmi.global_position,
				"MultiMesh-Instance %d: Skala außerhalb [0.001, 100]" % i,
				{"instance": i, "scale": _v3(s)})


## ------------------------------------------------------------
## Hilfsfunktionen
## ------------------------------------------------------------

## Combined AABB aller VisualInstance3D-Kinder, ausgedrückt im
## lokalen Raum von `node`. Liefert {aabb, visuals, empty}.
## only_visible = true zählt nur, was aktuell sichtbar ist (Physik-Check:
## Collider gegen das, was man sieht — ein ausgeblendeter Fallschirm ist
## keine sichtbare Hülle). Der Asset-Check misst die Geometrie unabhängig
## von der Sichtbarkeit, damit auch gepoolte/versteckte Objekte geprüft werden.
static func combined_local_aabb(node: Node3D, only_visible: bool = false) -> Dictionary:
	var root_inv := node.global_transform.affine_inverse()
	var acc := AABB()
	var first := true
	var visuals := 0
	var empty := 0
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back() as Node
		if cur is VisualInstance3D:
			var vi := cur as VisualInstance3D
			if not only_visible or vi.is_visible_in_tree():
				var la: Variant = _visual_local_aabb(vi, root_inv)
				if la == null:
					empty += 1
				else:
					if first:
						acc = la
						first = false
					else:
						acc = acc.merge(la)
					visuals += 1
		for c in cur.get_children():
			stack.append(c)
	return {"aabb": acc, "visuals": visuals, "empty": empty}


## AABB eines VisualInstance3D im lokalen Raum des Asset-Roots (root_inv)
## oder null, wenn die Geometrie leer ist.
static func _visual_local_aabb(vi: VisualInstance3D, root_inv: Transform3D) -> Variant:
	var a := vi.get_aabb()
	if vi is MeshInstance3D:
		var posed: Variant = _skinned_pose_aabb(vi as MeshInstance3D, root_inv)
		if posed != null:
			return posed
	if a.size.length_squared() == 0.0:
		return null
	return (root_inv * vi.global_transform) * a


## Sichtbare Hülle eines Skelett-MeshInstance3D in der AKTUELLEN Pose.
## Rechnung wie in GLBHumanoidRig.extract_part():
##   p' = Summe_i w_i * (pose_i * rest_i^-1) * p      (Skelett-Raum)
## Ergebnis im lokalen Raum des Asset-Roots (root_inv); null, wenn das
## Mesh keine Knochen-Gewichte hat oder kein Skelett gefunden wird
## (dann gilt die normale AABB).
static func _skinned_pose_aabb(mi: MeshInstance3D, root_inv: Transform3D) -> Variant:
	var src: Mesh = mi.mesh
	if src == null or not _has_bone_weights(src):
		return null   # normales Mesh (Kleidung, Hut, Wunde …): normale AABB
	var skel := _find_skeleton(mi)
	if skel == null:
		return null
	var n_bones := skel.get_bone_count()
	if n_bones <= 0:
		return null
	var mats: Array[Transform3D] = []
	mats.resize(n_bones)
	for i in n_bones:
		mats[i] = skel.get_bone_global_pose(i) * skel.get_bone_global_rest(i).affine_inverse()
	var to_root := root_inv * skel.global_transform
	var acc := AABB()
	var first := true
	for s in src.get_surface_count():
		var arr: Array = src.surface_get_arrays(s)
		# Null-sicher: ein fehlendes Array darf NICHT in eine typisierte
		# Variable geschrieben werden (Skriptfehler „Nil -> Packed…“).
		var verts_raw: Variant = arr[Mesh.ARRAY_VERTEX]
		var bones_raw: Variant = arr[Mesh.ARRAY_BONES]
		var weights_raw: Variant = arr[Mesh.ARRAY_WEIGHTS]
		if verts_raw == null or bones_raw == null or weights_raw == null:
			continue
		var verts: PackedVector3Array = verts_raw
		var bones_arr: PackedInt32Array = bones_raw
		var weights: PackedFloat32Array = weights_raw
		if verts.is_empty():
			continue
		var influence: int = bones_arr.size() / verts.size()
		if influence <= 0:
			continue
		for vi in verts.size():
			var p := verts[vi]
			var sp := Vector3.ZERO
			for k in influence:
				var w := weights[vi * influence + k]
				if w <= 0.0:
					continue
				var bi := bones_arr[vi * influence + k]
				if bi < 0 or bi >= n_bones:
					continue
				sp += w * (mats[bi] * p)
			if first:
				acc = AABB(sp, Vector3.ZERO)
				first = false
			else:
				acc = acc.expand(sp)
	if first:
		return null
	return to_root * acc


## Hat mindestens eine Oberfläche Knochen-Gewichte (ARRAY_BONES)?
static func _has_bone_weights(src: Mesh) -> bool:
	for s in src.get_surface_count():
		var arr: Array = src.surface_get_arrays(s)
		var bones_raw: Variant = arr[Mesh.ARRAY_BONES]
		var weights_raw: Variant = arr[Mesh.ARRAY_WEIGHTS]
		if bones_raw != null and weights_raw != null:
			return true
	return false


## Skeleton3D zu einem MeshInstance3D: über den skeleton-Pfad, sonst der
## nächste Skeleton3D-Vorfahre, sonst der erste im Zweig des Elternknotens.
static func _find_skeleton(mi: MeshInstance3D) -> Skeleton3D:
	var path := mi.get_skeleton_path()
	if not path.is_empty():
		var n := mi.get_node_or_null(path)
		if n is Skeleton3D:
			return n as Skeleton3D
	var up := mi.get_parent()
	while up != null:
		if up is Skeleton3D:
			return up as Skeleton3D
		up = up.get_parent()
	var parent := mi.get_parent()
	if parent == null:
		return null
	var stack: Array[Node] = [parent]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is Skeleton3D:
			return n as Skeleton3D
		for c in n.get_children():
			stack.append(c)
	return null


static func _walk(root: Node, visit: Callable) -> void:
	visit.call(root)
	for c in root.get_children():
		_walk(c, visit)


static func _v3(v: Vector3) -> Array:
		return [v.x, v.y, v.z]
