class_name PhysicsValidator
extends RefCounted
## ============================================================
## PhysicsValidator — Kollisions- und Freiraumprüfung (laufzeitnah).
## ------------------------------------------------------------
## Prüft (World3D des laufenden Baums, KEIN Editor):
##   1) Relevante Objekte (alle PhysicsBody3D): mindestens EIN
##      CollisionShape3D mit shape != null → sonst ERROR.
##   2) Collider-Größe vs. SICHTBARE Visual-AABB (gleiche Branch; nur
##      aktuell sichtbare Knoten — ein ausgeblendeter Fallschirm ist keine
##      Hülle): Ausdehnung der Collider (Union-AABB) < 5 % des
##      Hüllen-Volumens → „winzig“ (WARN); Summe aller Shapes > 4× →
##      „riesig“ (WARN), > 8× → ERROR. So werden Wand-Konstruktionen
##      (dünne Wände rund um ein Gebäude) nicht als „winzig“ gemeldet.
##      HeightMapShape3D (Terrain) wird nicht volumetrisch bewertet.
##   3) Spawn-/Wegpunkt-Freiraum: Capsule-Query
##      (PhysicsDirectSpaceState3D.collide_shape) am Spawn;
##      jede Kollision → ERROR (blockierter Raum). Der geprüfte
##      Körper selbst wird ausgeschlossen, deaktivierte Bodies
##      (collision_layer == 0, z. B. gepoolte NPCs) übersprungen.
##   4) Boden-Check: Raycast senkrecht von oben an jedem Spawn;
##      kein Treffer → ERROR, |Treffer-y − Spawn-y| > 1.5 m → WARN.
##
## Validierungs-Fixtures (Meta validation_fixture) werden komplett
## aus 3) und 4) ausgenommen — sie sind Positions-/Profil-Träger,
## keine Spawns.
## ============================================================

const QUERY_MASK := 1 | 2 | 4 | 8 | 16   # Welt, Spieler, Props, NPC, Fahrzeug


static func run(root: Node, cfg: ValidationConfig, report: ValidationReport) -> void:
	print("[VALIDATE] physics: starte Prüfung …")
	var world_3d: World3D = null
	if root.get_viewport() != null:
		world_3d = root.get_viewport().get_world_3d()
	if world_3d == null:
		report.error("physics", str(root.get_path()), null,
			"World3D nicht verfügbar — Physik-Checks nicht möglich", {})
		return
	var space := world_3d.direct_space_state

	# --- 1+2) Collider-Existenz & -Größe ---
	var bodies: Array[Node3D] = []
	_collect_bodies(root, bodies)
	var shape_count := 0
	for body in bodies:
		shape_count += _check_body(body, cfg, report)

	# --- 3+4) Spawn-Freiraum & Boden ---
	var candidates := _spawn_candidates(root)
	var clearance_hits := 0
	var ground_missing := 0
	for spawn in candidates:
		clearance_hits += _check_clearance(spawn, space, cfg, report)
		if not _check_ground(spawn, space, cfg, report):
			ground_missing += 1

	print("[VALIDATE] physics: %d Bodies, %d Shapes geprüft; Spawns: %d (Clearance-Treffer: %d, ohne Boden: %d)" % [
		bodies.size(), shape_count, candidates.size(), clearance_hits, ground_missing])


## ------------------------------------------------------------
## (1+2) Bodies
## ------------------------------------------------------------
static func _collect_bodies(node: Node, out: Array[Node3D]) -> void:
	if node is PhysicsBody3D:
		out.append(node as Node3D)
	for c in node.get_children():
		_collect_bodies(c, out)


static func _check_body(body: Node3D, cfg: ValidationConfig, report: ValidationReport) -> int:
	var shape_nodes := body.find_children("*", "CollisionShape3D", true, false)
	var shapes: Array[CollisionShape3D] = []
	for s in shape_nodes:
		var col := s as CollisionShape3D
		if col.shape != null:
			shapes.append(col)
	if shapes.is_empty():
		report.error("physics", body.get_path(), body.global_position,
			"PhysicsBody3D ohne CollisionShape3D (oder shape == null)",
			{"class": body.get_class()})
		return 0

	var combined := AssetValidator.combined_local_aabb(body, true)
	if int(combined["visuals"]) == 0:
		return shapes.size()
	var visual_aabb: AABB = combined["aabb"] as AABB
	var visual_volume := maxf(visual_aabb.size.x * visual_aabb.size.y * visual_aabb.size.z, 0.0001)

	# Volumen VERGLEICHEN über die Summe aller Shapes (Shell-Konstruktionen
	# haben viele dünne Wände — eine Einzel-Shape wäre immer „winzig“).
	var body_inv := body.global_transform.affine_inverse()
	var total_collider_volume := 0.0
	var evaluated := 0
	var union := AABB()
	var union_first := true
	for col in shapes:
		var local_box: Variant = _shape_aabb(col.shape)
		if local_box == null:
			continue   # nicht volumetrisch bewertbare Shapes (HeightMap …)
		var rel: Transform3D = body_inv * col.global_transform
		var placed: AABB = rel * (local_box as AABB)
		total_collider_volume += placed.size.x * placed.size.y * placed.size.z
		if union_first:
			union = placed
			union_first = false
		else:
			union = union.merge(placed)
		evaluated += 1
	if evaluated == 0:
		return shapes.size()
	var ratio := total_collider_volume / visual_volume
	# „Winzig" = die Collider spannen insgesamt nur einen kleinen Teil der
	# sichtbaren Hülle auf. Dafür zählt die Gesamt-Ausdehnung (Union-AABB),
	# nicht die Summe der Einzelvolumina: Wand-Konstruktionen (POI-Gebäude
	# aus wenigen dünnen Wänden) haben immer ein kleines Volumen, decken
	# aber die ganze Hülle ab. „Riesig" bleibt die Summen-Prüfung.
	var union_volume := maxf(union.size.x * union.size.y * union.size.z, 0.0001)
	var union_ratio := union_volume / visual_volume
	var metrics := {"ratio": ratio, "union_ratio": union_ratio, "collider_volume": total_collider_volume,
		"union_volume": union_volume, "visual_volume": visual_volume, "shapes": evaluated}
	if union_ratio < cfg.COLLIDER_TINY_RATIO:
		report.warn("physics", body.get_path(), body.global_position,
			"Collider winzig gegenüber Mesh (%.1f%% der Hülle, %d Shapes)" % [union_ratio * 100.0, evaluated], metrics)
	elif ratio > cfg.COLLIDER_HUGE_ERROR_RATIO:
		report.error("physics", body.get_path(), body.global_position,
			"Collider riesig gegenüber Mesh (%.1fx Volumen)" % ratio, metrics)
	elif ratio > cfg.COLLIDER_HUGE_RATIO:
		report.warn("physics", body.get_path(), body.global_position,
			"Collider riesig gegenüber Mesh (%.1fx Volumen)" % ratio, metrics)
	return shapes.size()


static func _shape_aabb(shape: Shape3D) -> Variant:
	if shape is BoxShape3D:
		var s := (shape as BoxShape3D).size
		return AABB(-s * 0.5, s)
	elif shape is SphereShape3D:
		var r := (shape as SphereShape3D).radius
		return AABB(Vector3(-r, -r, -r), Vector3(2.0 * r, 2.0 * r, 2.0 * r))
	elif shape is CylinderShape3D:
		var cy := shape as CylinderShape3D
		return AABB(Vector3(-cy.radius, -cy.height * 0.5, -cy.radius), Vector3(2.0 * cy.radius, cy.height, 2.0 * cy.radius))
	elif shape is CapsuleShape3D:
		var cp := shape as CapsuleShape3D
		return AABB(Vector3(-cp.radius, -cp.height * 0.5, -cp.radius), Vector3(2.0 * cp.radius, cp.height, 2.0 * cp.radius))
	elif shape is ConcavePolygonShape3D:
		var faces := (shape as ConcavePolygonShape3D).get_faces()
		if faces.is_empty():
			return null
		var mn: Vector3 = faces[0]
		var mx: Vector3 = faces[0]
		for p in faces:
			mn = mn.min(p)
			mx = mx.max(p)
		return AABB(mn, mx - mn)
	return null   # HeightMapShape3D & Co.: bewusst nicht bewertet


## ------------------------------------------------------------
## Chunk-prop placement (Jolt-backed, called after physics sync)
## ------------------------------------------------------------
## `placement_ground` metadata marks only terrain/ground colliders as valid
## support. A building roof or another prop hit by the ray is an obstruction,
## not a substitute ground surface.
static func validate_prop_placement(
	space: PhysicsDirectSpaceState3D,
	candidate: Vector3,
	yaw_rad: float,
	footprint_half: Vector2,
	clearance_size: Vector3,
	ground_mask: int,
	obstacle_mask: int,
	max_slope_deg: float = 12.0,
	corner_tolerance_m: float = 0.05,
	align_to_normal: bool = false,
	exclude_rids: Array[RID] = []
) -> Dictionary:
	if footprint_half.x <= 0.0 or footprint_half.y <= 0.0 or clearance_size.x <= 0.0 or clearance_size.y <= 0.0 or clearance_size.z <= 0.0:
		return {"ok": false, "reason": "invalid_bounds"}

	var center_from := candidate + Vector3.UP * 64.0
	var center_to := candidate - Vector3.UP * 32.0
	var center_hit := _placement_ground_hit(space, center_from, center_to, ground_mask, exclude_rids)
	if center_hit.is_empty():
		return {"ok": false, "reason": "no_ground_center"}

	var center_position: Vector3 = center_hit["position"]
	var center_normal: Vector3 = (center_hit["normal"] as Vector3).normalized()
	var slope_deg := rad_to_deg(center_normal.angle_to(Vector3.UP))
	if slope_deg > max_slope_deg:
		return {"ok": false, "reason": "slope_too_steep", "slope_deg": slope_deg}

	var placement_basis := _placement_basis(center_normal if align_to_normal else Vector3.UP, yaw_rad)
	var corner_offsets := [
		Vector3(-footprint_half.x, 0.0, -footprint_half.y),
		Vector3(footprint_half.x, 0.0, -footprint_half.y),
		Vector3(-footprint_half.x, 0.0, footprint_half.y),
		Vector3(footprint_half.x, 0.0, footprint_half.y),
	]
	var support_y := center_position.y
	var max_corner_delta := 0.0
	for local_offset in corner_offsets:
		var world_offset: Vector3 = placement_basis * local_offset
		var corner_base := Vector3(candidate.x, center_position.y, candidate.z) + world_offset
		# Start well above the previous surface. This is deliberately much more
		# than Jolt's 0.05 m minimum to avoid a same-surface self-hit.
		var corner_hit := _placement_ground_hit(
			space,
			Vector3(corner_base.x, corner_base.y + 2.0, corner_base.z),
			Vector3(corner_base.x, corner_base.y - 2.0, corner_base.z),
			ground_mask,
			exclude_rids
		)
		if corner_hit.is_empty():
			return {"ok": false, "reason": "unsupported_corner", "supported_corners": 0}
		var corner_position: Vector3 = corner_hit["position"]
		var corner_delta := absf(corner_position.y - corner_base.y)
		max_corner_delta = maxf(max_corner_delta, corner_delta)
		if corner_delta > corner_tolerance_m:
			return {
				"ok": false,
				"reason": "unsupported_corner",
				"corner_delta_m": corner_delta,
				"max_corner_delta_m": max_corner_delta,
			}
		support_y = maxf(support_y, corner_position.y)

	# Expand the actual shape dimensions instead of relying on Jolt's shape
	# margin (which may shrink query shapes). Keep a 0.05 m gap to the support.
	var clearance := 0.1
	var box := BoxShape3D.new()
	box.size = clearance_size + Vector3.ONE * clearance
	var box_origin := Vector3(candidate.x, support_y + clearance_size.y * 0.5 + clearance, candidate.z)
	if align_to_normal:
		box_origin = Vector3(candidate.x, center_position.y, candidate.z) + center_normal * (clearance_size.y * 0.5 + clearance)
	var params := PhysicsShapeQueryParameters3D.new()
	params.shape = box
	params.transform = Transform3D(placement_basis, box_origin)
	params.collision_mask = obstacle_mask
	params.collide_with_bodies = true
	params.collide_with_areas = true
	params.margin = 0.0
	params.exclude = exclude_rids.duplicate()
	var overlaps := space.intersect_shape(params, 16)
	if not overlaps.is_empty():
		return {"ok": false, "reason": "overlap", "overlap_count": overlaps.size()}

	return {
		"ok": true,
		"reason": "ok",
		"ground_y": center_position.y if align_to_normal else support_y,
		"center_ground_y": center_position.y,
		"normal": center_normal,
		"basis": placement_basis,
		"slope_deg": slope_deg,
		"max_corner_delta_m": max_corner_delta,
	}


static func _placement_basis(up: Vector3, yaw: float) -> Basis:
	var surface_up := up.normalized()
	var forward := Basis(Vector3.UP, yaw) * Vector3(0.0, 0.0, -1.0)
	forward = (forward - surface_up * forward.dot(surface_up)).normalized()
	if forward.length_squared() < 0.0001:
		forward = Vector3.FORWARD
	var right := forward.cross(surface_up).normalized()
	var back := right.cross(surface_up).normalized()
	return Basis(right, surface_up, back).orthonormalized()


static func _placement_ground_hit(
	space: PhysicsDirectSpaceState3D,
	from: Vector3,
	to: Vector3,
	collision_mask: int,
	exclude_rids: Array[RID]
) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to, collision_mask, exclude_rids)
	query.collide_with_areas = false
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return {}
	var collider := hit.get("collider") as Object
	if collider == null or not collider.has_meta("placement_ground") or not bool(collider.get_meta("placement_ground")):
		return {}
	return hit


## ------------------------------------------------------------
## (3+4) Spawn-Freiraum & Boden
## ------------------------------------------------------------
static func _spawn_candidates(root: Node) -> Array[Node3D]:
	var out: Array[Node3D] = []
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back() as Node
		if n is VehicleBody3D or n is CharacterBody3D:
			var n3 := n as Node3D
			var is_fixture := n3.has_meta("validation_fixture") and bool(n3.get_meta("validation_fixture"))
			if not is_fixture and n3 is CollisionObject3D and (n3 as CollisionObject3D).collision_layer != 0:
				out.append(n3)
		for c in n.get_children():
			stack.append(c)
	return out


static func _clearance_for(spawn: Node3D, cfg: ValidationConfig) -> Dictionary:
	var cat := "vehicle" if spawn is VehicleBody3D else "pedestrian"
	return {
		"radius": float(cfg.CLEARANCE_RADIUS.get(cat, cfg.CLEARANCE_RADIUS["default"])),
		"height": float(cfg.CLEARANCE_HEIGHT.get(cat, cfg.CLEARANCE_HEIGHT["default"])),
	}


static func _check_clearance(spawn: Node3D, space: PhysicsDirectSpaceState3D, cfg: ValidationConfig, report: ValidationReport) -> int:
	var spec := _clearance_for(spawn, cfg)
	var radius := float(spec["radius"])
	var height := float(spec["height"])
	var capsule := CapsuleShape3D.new()
	capsule.radius = radius
	capsule.height = height
	var params := PhysicsShapeQueryParameters3D.new()
	params.shape = capsule
	params.transform = Transform3D(Basis(), spawn.global_position + Vector3(0.0, height * 0.5 + 0.05, 0.0))
	params.collision_mask = QUERY_MASK
	params.collide_with_areas = false
	if spawn is CollisionObject3D:
		var exclude_rids: Array[RID] = [(spawn as CollisionObject3D).get_rid()]
		params.exclude = exclude_rids
	# collide_shape liefert PackedVector3Array (Kontaktpunkte) — die eigentliche
	# Freiraum-Entscheidung. intersect_shape liefert die Collider dazu (nur
	# Diagnose-Namen, bewusst defensiv).
	var points: PackedVector3Array = space.collide_shape(params, 8)
	if points.is_empty():
		return 0
	var names: Array = []
	var intersections: Array = space.intersect_shape(params, 8)
	for entry in intersections:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var col: Object = entry.get("collider") as Object
		names.append(str(col.get_path()) if col != null else "?")
	report.error("physics", spawn.get_path(), spawn.global_position,
		"Spawn-/Wegpunkt-Freiraum belegt (Capsule r=%.2f h=%.2f, %d Kontaktpunkte)" % [radius, height, points.size()],
		{"contacts": points.size(), "colliders": names})
	return points.size()


static func _check_ground(spawn: Node3D, space: PhysicsDirectSpaceState3D, cfg: ValidationConfig, report: ValidationReport) -> bool:
	var from := spawn.global_position + Vector3(0.0, cfg.GROUND_RAY_UP, 0.0)
	var to := spawn.global_position - Vector3(0.0, cfg.GROUND_RAY_DOWN, 0.0)
	var params := PhysicsRayQueryParameters3D.create(from, to, QUERY_MASK)
	if spawn is CollisionObject3D:
		var exclude_rids: Array[RID] = [(spawn as CollisionObject3D).get_rid()]
		params.exclude = exclude_rids
	var hit := space.intersect_ray(params)
	if hit.is_empty():
		report.error("physics", spawn.get_path(), spawn.global_position,
			"kein Boden unter Spawn-Punkt (Raycast von oben, %.0f m)" % cfg.GROUND_RAY_UP, {})
		return false
	var hit_y: float = float(hit["position"].y)
	var delta: float = hit_y - spawn.global_position.y
	if absf(delta) > cfg.GROUND_HIT_MAX_DELTA:
		var collider: Object = hit.get("collider") as Object
		report.warn("physics", spawn.get_path(), spawn.global_position,
			"Spawn %.2f m %s der Trefferhöhe (Boden?)" % [absf(delta), "über" if delta < 0.0 else "unter"],
			{"hit_y": hit_y, "spawn_y": spawn.global_position.y, "delta": delta,
			 "collider": str(collider.get_path()) if collider != null else ""})
	return true
