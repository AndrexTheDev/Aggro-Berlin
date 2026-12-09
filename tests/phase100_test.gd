extends Node
## Phase 97.5 slice: independent firearm damage for each passenger-car tire.

var _failures: Array[String] = []


func _ready() -> void:
	await get_tree().process_frame
	var car := SandboxVehicle.new()
	car.vehicle_id = "personal"
	car.position = Vector3(300.0, 0.8, 300.0)
	add_child(car)
	await get_tree().physics_frame
	_check("four_hit_zones", car._tire_hit_zones.size() == 4, "each simulated wheel needs one separately queryable tire zone")
	for i in car._tire_hit_zones.size():
		_check("zone_metadata_%d" % i, int(car._tire_hit_zones[i].get_meta("vehicle_part_index", -1)) == i, "hit zone should identify its own wheel index")
		_check("zone_layer_%d" % i, car._tire_hit_zones[i].collision_layer == SandboxVehicle.TIRE_HIT_LAYER, "tire zones must use the dedicated hitscan layer")
		_check("ray_targets_zone_%d" % i, _ray_hits_zone(car._tire_hit_zones[i]), "dedicated area ray should resolve to this wheel, not the chassis")
	car.set_wheel_style("offroad")
	_check("wheel_style_baseline", is_equal_approx(car._wheels[0].wheel_radius, 0.42), "custom wheel radius should be used as the tire's physical baseline")
	var independent_car := SandboxVehicle.new()
	independent_car.vehicle_id = "personal2"
	independent_car.position = Vector3(320.0, 0.8, 300.0)
	add_child(independent_car)
	await get_tree().physics_frame
	_check("damage_accumulates", car.damage_tire(0, 10.0) and is_equal_approx(car.get_tire_health(0), 30.0), "tire health should decrease only on the selected wheel")
	_check("partial_tire_damage", car.damage_tire(0, 20.0) and car.get_tire_state(0) == SandboxVehicle.TireState.DAMAGED and car._wheels[0].wheel_radius < 0.42, "repeated hits should visibly deflate and reduce grip/radius before burst")
	car.set_wheel_style("sport")
	_check("style_survives_damage", is_equal_approx(car._wheels[0].wheel_radius, 0.32 * 0.88), "changing wheel style should preserve the damaged-tire radius modifier")
	_check("localized_burst", car.damage_tire(0, 10.0) and car.get_tire_state(0) == SandboxVehicle.TireState.BURST and car.get_burst_tire_count() == 1, "enough hits should burst one tire, not all four")
	_check("other_wheels_intact", car.get_tire_state(1) == SandboxVehicle.TireState.INTACT and car.get_tire_health(1) == SandboxVehicle.TIRE_MAX_HEALTH and independent_car.get_tire_health(0) == SandboxVehicle.TIRE_MAX_HEALTH, "unhit wheels and other cars must remain undamaged")
	_check("legacy_aggregate", car.tires_burst and car.has_burst_tires(), "existing all-tire status APIs should reflect any burst wheel")
	_check("burst_can_be_removed", car.damage_tire(0, 1.0) and car.get_tire_state(0) == SandboxVehicle.TireState.REMOVED, "a further hit on a burst tire should remove that wheel's visible assembly")
	_check("removed_wheel_physics", not car._wheel_vis[0].visible and car._wheels[0].wheel_radius < 0.21 and car._wheels[0].wheel_friction_slip < 0.4, "removed tire should hide its wheel visual and leave a low-grip rim-like raycast radius")
	_check("removed_wheel_aggregate", car.tires_burst and car.get_burst_tire_count() == 1, "removed wheel must remain represented in compatibility aggregates")
	var vehicle_snapshot := GarageLib.snapshot(car)
	var saved_upgrades: Dictionary = vehicle_snapshot.get("upgrades", {})
	independent_car.apply_upgrade_data(saved_upgrades)
	_check("damage_not_loaded", independent_car.get_tire_state(0) == SandboxVehicle.TireState.INTACT and independent_car._wheel_vis[0].visible, "loading tuning data should not recreate transient tire destruction")
	car.repair_tires()
	_check("repair_restores_removed", car.get_tire_state(0) == SandboxVehicle.TireState.INTACT and car._wheel_vis[0].visible and is_equal_approx(car._wheels[0].wheel_radius, 0.32), "repair should restore a removed wheel assembly, physics and selected wheel style")
	_check("repair_restores_all", not car.tires_burst and car.get_tire_state(0) == SandboxVehicle.TireState.INTACT and is_equal_approx(car._wheels[0].wheel_radius, 0.32), "existing repair should restore all wheel health and the selected wheel style")
	car.damage_tire(2, SandboxVehicle.TIRE_MAX_HEALTH)
	car.set_bulletproof_tires(true)
	_check("bulletproof_repairs", car.get_burst_tire_count() == 0 and car.get_tire_health(2) == SandboxVehicle.TIRE_MAX_HEALTH, "installing bulletproof tires should preserve the existing repair-on-upgrade behavior")
	_check("bulletproof_blocks_projectiles", not car.damage_tire(1, SandboxVehicle.TIRE_MAX_HEALTH) and car.get_tire_state(1) == SandboxVehicle.TireState.INTACT, "bulletproof upgrade must block firearm damage")
	car.set_bulletproof_tires(false)
	car.burst_tires()
	_check("spike_compatibility", car.get_burst_tire_count() == 4, "legacy spike-strip call should still burst all four wheels")
	car.repair_tires()
	var upgrades := car.get_upgrade_data()
	_check("transient_damage", not upgrades.has("tire_health") and not upgrades.has("tire_states"), "transient tire damage should not leak into tuning upgrade saves")
	if _failures.is_empty():
		print("[P100] PASS — Localized tire hit zones, physical degradation, compatibility and repair")
	else:
		print("[P100] FAIL — %d errors: %s" % [_failures.size(), "; ".join(_failures)])
	car.queue_free()
	independent_car.queue_free()
	get_tree().quit(0 if _failures.is_empty() else 1)


func _ray_hits_zone(zone: Area3D) -> bool:
	var center := zone.global_position
	var query := PhysicsRayQueryParameters3D.create(center + Vector3(-1.0, 0.0, 0.0), center + Vector3(1.0, 0.0, 0.0), SandboxVehicle.TIRE_HIT_LAYER)
	query.collide_with_areas = true
	query.collide_with_bodies = false
	var hit: Dictionary = zone.get_world_3d().direct_space_state.intersect_ray(query)
	return not hit.is_empty() and hit.get("collider") == zone


func _check(label: String, condition: bool, detail: String) -> void:
	if condition:
		return
	_failures.append("%s: %s" % [label, detail])
	print("[P100] FAIL: %s — %s" % [label, detail])
