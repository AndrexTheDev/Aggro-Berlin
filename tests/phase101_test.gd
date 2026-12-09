extends Node
## Phase 97.5 slice: separate breakable passenger-car window panes.

var _failures: Array[String] = []


func _ready() -> void:
	await get_tree().process_frame
	var skin := SkinLib.get_vehicle_skin("sedan")
	var sources: Array = skin.get("surface_sources", [])
	var source_has_windows := false
	for source in sources:
		source_has_windows = source_has_windows or str(source).to_lower().contains("__glass_pane__")
	_check("skin_window_metadata", source_has_windows, "skin merge should classify named or atlas-mapped glass as separate pane surfaces")
	var road_roles := ["sedan", "police", "taxi", "suv", "sport", "ambulance", "firetruck", "garbage_truck", "delivery", "delivery_flat", "hatchback_sports", "suv_luxury", "sedan_sports", "truck", "truck_flat", "van", "race", "race_future"]
	for role in road_roles:
		_check("production_skin_role_%s" % role, SandboxVehicle.skin_role_for_vehicle_id(role, role == "police") == role, "production vehicle-id routing should resolve to the audited skin role")
		var role_skin := SkinLib.get_vehicle_skin(role)
		var role_sources: Array = role_skin.get("surface_sources", [])
		var pane_count := 0
		for source in role_sources:
			if str(source).to_lower().contains("__glass_pane__"):
				pane_count += 1
		_check("atlas_glass_coverage_%s" % role, pane_count >= 1, "every road-vehicle skin must expose its actual glass triangles as separate pane surfaces")
		_check("pane_count_budget_%s" % role, pane_count <= 12, "per-pane damage must remain within the 12-surface extraction budget")
	var car := SandboxVehicle.new()
	car.vehicle_id = "personal"
	car.position = Vector3(300.0, 0.8, 300.0)
	add_child(car)
	await get_tree().physics_frame
	car.set_engine_level(2)
	car.set_wheel_style("sport")
	_check("independent_actual_panes", car._window_hit_zones.size() >= 4 and car._window_hit_zones.size() == car._window_visuals.size(), "passenger car should build independently hittable pane meshes from its source geometry")
	_check("single_combined_glass_surface", car._combined_window_visual != null and car._combined_window_visual.mesh is ArrayMesh and (car._combined_window_visual.mesh as ArrayMesh).get_surface_count() == 1, "intact panes should share one transparent mesh surface per vehicle")
	_check("opaque_window_surface_removed", car._chassis_mi.mesh.get_surface_count() < (skin["mesh"] as ArrayMesh).get_surface_count(), "opaque combined window surfaces should be removed so a broken pane becomes an opening")
	for i in car._window_hit_zones.size():
		_check("window_part_type_%d" % i, car._window_hit_zones[i].get_meta("vehicle_part_type", "") == "window", "window Area must route to glass damage rather than tire damage")
		_check("window_zone_raycast_%d" % i, _ray_hits_zone(car, i), "per-pane collision zone should be queryable on the vehicle-part layer")
	_check("crack_state", car.damage_window(0, 20.0, car._window_hit_zones[0].global_position, Vector3(0, 0, 1)) and car.get_window_state(0) == SandboxVehicle.WindowState.CRACKED and car._window_crack_visuals[0].visible, "partial damage should render localized spiderweb cracks")
	_check("neighbor_window_intact", car.get_window_state(1) == SandboxVehicle.WindowState.INTACT and car._window_visuals[1].visible, "a hit must not damage adjacent panes")
	_check("glass_breaks_to_opening", car.damage_window(0, 20.0, car._window_hit_zones[0].global_position, Vector3(0, 0, 1)) and car.get_window_state(0) == SandboxVehicle.WindowState.BROKEN and not car._window_visuals[0].visible and car._window_hit_zones[0].collision_layer == 0, "second hit should remove the pane and deactivate its hit zone")
	_check("broken_pane_rebuild_keeps_single_surface", car._combined_window_visual.mesh is ArrayMesh and (car._combined_window_visual.mesh as ArrayMesh).get_surface_count() == 1, "breaking a pane should rebuild remaining glass without adding draw surfaces")
	_check("projectile_aperture", car.is_broken_window_opening(car._window_hit_zones[0].global_position), "broken pane should expose a bounded projectile opening in the body collider")
	car.damage_tire(0, SandboxVehicle.TIRE_MAX_HEALTH)
	var garage_snapshot := GarageLib.snapshot(car)
	var saved_vehicle_upgrades: Dictionary = garage_snapshot.get("upgrades", {})
	_check("garage_snapshot_transient_damage", not saved_vehicle_upgrades.has("window_health") and not saved_vehicle_upgrades.has("window_states") and not saved_vehicle_upgrades.has("tire_health") and not saved_vehicle_upgrades.has("tire_states"), "garage/save snapshots should intentionally exclude transient broken-glass and tire states")
	var restored_car := SandboxVehicle.new()
	restored_car.vehicle_id = car.vehicle_id
	restored_car.position = Vector3(340.0, 0.8, 300.0)
	add_child(restored_car)
	await get_tree().physics_frame
	restored_car.apply_upgrade_data(saved_vehicle_upgrades)
	var restored_tires_intact := true
	for tire_index in 4:
		restored_tires_intact = restored_tires_intact and restored_car.get_tire_state(tire_index) == SandboxVehicle.TireState.INTACT
	_check("garage_load_restores_tuning_only", restored_car.get_window_state(0) == SandboxVehicle.WindowState.INTACT and restored_tires_intact and restored_car.engine_level == 2 and restored_car.wheel_style == "sport", "garage restore should preserve tuning while starting transient glass and tire damage clean")
	car.repair_windows()
	_check("window_repair", car.get_window_state(0) == SandboxVehicle.WindowState.INTACT and car._window_visuals[0].visible and car._window_hit_zones[0].collision_layer == SandboxVehicle.TIRE_HIT_LAYER, "repair API should restore the pane, hit zone, and health")
	var upgrades := car.get_upgrade_data()
	_check("window_damage_transient", not upgrades.has("window_health") and not upgrades.has("window_states"), "window damage should remain transient, not contaminate tuning saves")
	var atlas_car := SandboxVehicle.new()
	atlas_car.vehicle_id = "van"
	atlas_car.position = Vector3(320.0, 0.8, 300.0)
	add_child(atlas_car)
	await get_tree().physics_frame
	_check("atlas_vehicle_actual_panes", atlas_car._window_hit_zones.size() >= 4, "UV-classified atlas glass should become localized real pane geometry on a van")
	_check("atlas_pane_hit_zone", not atlas_car._window_hit_zones.is_empty() and _ray_hits_zone(atlas_car, 0), "an atlas-derived pane must be independently hitscan-queryable")
	if not atlas_car._window_hit_zones.is_empty():
		var atlas_center := atlas_car._window_hit_zones[0].global_position
		_check("atlas_pane_breaks", atlas_car.damage_window(0, 30.0, atlas_center, Vector3.FORWARD) and atlas_car.get_window_state(0) == SandboxVehicle.WindowState.BROKEN and not atlas_car._window_visuals[0].visible, "destroying an atlas pane must remove its actual source triangles rather than leave an opaque body behind")
		_check("atlas_single_glass_surface", atlas_car._combined_window_visual.mesh is ArrayMesh and (atlas_car._combined_window_visual.mesh as ArrayMesh).get_surface_count() == 1, "atlas pane destruction should preserve one combined glass surface")
		_check("atlas_projectile_aperture", atlas_car.is_broken_window_opening(atlas_center), "a broken atlas-derived pane should mark only its bounded opening as transparent to follow-up raycasts")
		_check("atlas_neighbor_intact", atlas_car.get_window_state(1) == SandboxVehicle.WindowState.INTACT, "breaking one atlas pane must not destroy adjacent glass")
		atlas_car.repair_windows()
		_check("atlas_pane_repair", atlas_car.get_window_state(0) == SandboxVehicle.WindowState.INTACT and atlas_car._window_visuals[0].visible, "repair must restore the original atlas-derived pane")
	if _failures.is_empty():
		print("[P101] PASS — Separate glass panes, crack/break/opening states and repair")
	else:
		print("[P101] FAIL — %d errors: %s" % [_failures.size(), "; ".join(_failures)])
	car.queue_free()
	atlas_car.queue_free()
	restored_car.queue_free()
	get_tree().quit(0 if _failures.is_empty() else 1)


func _ray_hits_zone(car: SandboxVehicle, index: int) -> bool:
	var zone := car._window_hit_zones[index]
	var shape_node := zone.get_child(0) as CollisionShape3D
	var pane_shape := shape_node.shape as BoxShape3D
	var size := pane_shape.size
	var outward := Vector3.RIGHT
	var distance := size.x
	if size.y < distance:
		outward = Vector3.UP
		distance = size.y
	if size.z < distance:
		outward = Vector3.BACK
		distance = size.z
	var center := zone.global_position
	var ray_distance := maxf(distance, 0.1)
	var query := PhysicsRayQueryParameters3D.create(center + outward * ray_distance, center - outward * ray_distance, SandboxVehicle.TIRE_HIT_LAYER)
	query.collide_with_areas = true
	query.collide_with_bodies = false
	var hit: Dictionary = car.get_world_3d().direct_space_state.intersect_ray(query)
	return not hit.is_empty() and hit.get("collider") == zone


func _check(label: String, condition: bool, detail: String) -> void:
	if condition:
		return
	_failures.append("%s: %s" % [label, detail])
	print("[P101] FAIL: %s — %s" % [label, detail])
