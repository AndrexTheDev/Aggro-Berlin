extends Node
## Phase 97.5 slice: separate breakable passenger-car window panes.

var _failures: Array[String] = []


func _ready() -> void:
	await get_tree().process_frame
	var skin := SkinLib.get_vehicle_skin("sedan")
	var sources: Array = skin.get("surface_sources", [])
	var source_has_windows := false
	for source in sources:
		source_has_windows = source_has_windows or str(source).to_lower().contains("window")
	_check("skin_window_metadata", source_has_windows, "skin merge should preserve source mesh names for window surfaces")
	var car := SandboxVehicle.new()
	car.vehicle_id = "personal"
	car.position = Vector3(300.0, 0.8, 300.0)
	add_child(car)
	await get_tree().physics_frame
	_check("six_independent_panes", car._window_hit_zones.size() == 6 and car._window_visuals.size() == 6, "passenger car should build six separate panes and hit zones")
	_check("opaque_window_surface_removed", car._chassis_mi.mesh.get_surface_count() < (skin["mesh"] as ArrayMesh).get_surface_count(), "opaque combined window surfaces should be removed so a broken pane becomes an opening")
	for i in car._window_hit_zones.size():
		_check("window_part_type_%d" % i, car._window_hit_zones[i].get_meta("vehicle_part_type", "") == "window", "window Area must route to glass damage rather than tire damage")
		_check("window_zone_raycast_%d" % i, _ray_hits_zone(car, i), "per-pane collision zone should be queryable on the vehicle-part layer")
	_check("crack_state", car.damage_window(0, 20.0, car._window_hit_zones[0].global_position, Vector3(0, 0, 1)) and car.get_window_state(0) == SandboxVehicle.WindowState.CRACKED and car._window_crack_visuals[0].visible, "partial damage should render localized spiderweb cracks")
	_check("neighbor_window_intact", car.get_window_state(1) == SandboxVehicle.WindowState.INTACT and car._window_visuals[1].visible, "a hit must not damage adjacent panes")
	_check("glass_breaks_to_opening", car.damage_window(0, 20.0, car._window_hit_zones[0].global_position, Vector3(0, 0, 1)) and car.get_window_state(0) == SandboxVehicle.WindowState.BROKEN and not car._window_visuals[0].visible and car._window_hit_zones[0].collision_layer == 0, "second hit should remove the pane and deactivate its hit zone")
	_check("projectile_aperture", car.is_broken_window_opening(car._window_hit_zones[0].global_position), "broken pane should expose a bounded projectile opening in the body collider")
	car.repair_windows()
	_check("window_repair", car.get_window_state(0) == SandboxVehicle.WindowState.INTACT and car._window_visuals[0].visible and car._window_hit_zones[0].collision_layer == SandboxVehicle.TIRE_HIT_LAYER, "repair API should restore the pane, hit zone, and health")
	var upgrades := car.get_upgrade_data()
	_check("window_damage_transient", not upgrades.has("window_health") and not upgrades.has("window_states"), "window damage should remain transient, not contaminate tuning saves")
	if _failures.is_empty():
		print("[P101] PASS — Separate glass panes, crack/break/opening states and repair")
	else:
		print("[P101] FAIL — %d errors: %s" % [_failures.size(), "; ".join(_failures)])
	car.queue_free()
	get_tree().quit(0 if _failures.is_empty() else 1)


func _ray_hits_zone(car: SandboxVehicle, index: int) -> bool:
	var zone := car._window_hit_zones[index]
	var outward := Vector3(0, 0, 1)
	match index:
		1: outward = Vector3(0, 0, -1)
		2, 4: outward = Vector3(-1, 0, 0)
		3, 5: outward = Vector3(1, 0, 0)
	var center := zone.global_position
	var query := PhysicsRayQueryParameters3D.create(center + outward, center - outward, SandboxVehicle.TIRE_HIT_LAYER)
	query.collide_with_areas = true
	query.collide_with_bodies = false
	var hit: Dictionary = car.get_world_3d().direct_space_state.intersect_ray(query)
	return not hit.is_empty() and hit.get("collider") == zone


func _check(label: String, condition: bool, detail: String) -> void:
	if condition:
		return
	_failures.append("%s: %s" % [label, detail])
	print("[P101] FAIL: %s — %s" % [label, detail])
