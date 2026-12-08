class_name WeatherSystem
extends Node3D
## Phase 93 — deterministic weather state, transition, atmosphere and bounded rain.

signal weather_changed(weather: int, label: String)
signal blend_changed(overcast: float, fog: float, rain: float)

const TRANSITION_SECONDS := 12.0
const FORECAST_HOURS := 6.0
const FOLLOW_INTERVAL := 0.25
const VISUAL_UPDATE_INTERVAL := 0.1

var current_weather: int = WeatherLib.CLEAR
var _blend := Vector3.ZERO  # overcast, fog, rain
var _from_blend := Vector3.ZERO
var _target_blend := Vector3.ZERO
var _transition_elapsed := 0.0
var _transition_duration := 0.0
var _forecast_segment := -1
var _follow_timer := 0.0
var _shelter_timer := 0.0
var _sheltered := false
var _visual_timer := 0.0
var _day_night: DayNight
var _rain: GPUParticles3D
var _rain_material: ParticleProcessMaterial
var _rain_mesh: QuadMesh
var _player: Node3D
var _enabled := true


func _ready() -> void:
	add_to_group("weather_system")
	_day_night = get_tree().get_first_node_in_group("day_night") as DayNight
	_player = get_tree().get_first_node_in_group("player") as Node3D
	_build_rain()
	if _day_night != null:
		_day_night.weather_overcast = 0.0
		_day_night.weather_fog = 0.0
	_apply_visuals()


func _physics_process(delta: float) -> void:
	if Game.paused or not _enabled:
		return
	_shelter_timer += delta
	if _shelter_timer >= 0.5:
		_shelter_timer = 0.0
		var was_sheltered := _sheltered
		_sheltered = _has_roof_overhead()
		if was_sheltered != _sheltered:
			_apply_visuals()


func _process(delta: float) -> void:
	if Game.paused or not _enabled:
		return
	if _day_night != null:
		var segment := _calendar_forecast_segment()
		if segment != _forecast_segment:
			_forecast_segment = segment
			set_weather(WeatherLib.forecast_for_segment(segment), TRANSITION_SECONDS)
	advance_weather(delta)
	_follow_timer += delta
	if _follow_timer >= FOLLOW_INTERVAL:
		_follow_timer = 0.0
		_follow_player()


func advance_weather(delta: float) -> void:
	if delta <= 0.0 or _transition_duration <= 0.0:
		return
	_transition_elapsed = minf(_transition_elapsed + delta, _transition_duration)
	var t := _smooth(_transition_elapsed / _transition_duration)
	_blend = _from_blend.lerp(_target_blend, t)
	_visual_timer += delta
	if _visual_timer >= VISUAL_UPDATE_INTERVAL or _transition_elapsed >= _transition_duration:
		_visual_timer = 0.0
		_apply_visuals()
	if _transition_elapsed >= _transition_duration:
		_transition_duration = 0.0


func set_weather(weather: int, transition_seconds: float = TRANSITION_SECONDS) -> bool:
	if not WeatherLib.is_valid_weather(weather):
		return false
	var profile := WeatherLib.profile(weather)
	var next_blend := Vector3(
		float(profile["overcast"]), float(profile["fog"]), float(profile["rain"])
	)
	current_weather = weather
	_from_blend = _blend
	_target_blend = next_blend
	_transition_elapsed = 0.0
	_transition_duration = maxf(0.0, transition_seconds)
	if _transition_duration <= 0.0:
		_blend = _target_blend
		_apply_visuals()
	weather_changed.emit(current_weather, str(profile["name"]))
	return true


func get_weather() -> int:
	return current_weather


func get_weather_name() -> String:
	return str(WeatherLib.profile(current_weather)["name"])


func get_blend() -> Vector3:
	return _blend


func get_rain_intensity() -> float:
	return _blend.z if _enabled else 0.0


func set_enabled(enabled: bool) -> void:
	_enabled = enabled
	if not enabled:
		_blend = Vector3.ZERO
		_from_blend = Vector3.ZERO
		_target_blend = Vector3.ZERO
		_transition_duration = 0.0
		current_weather = WeatherLib.CLEAR
		_apply_visuals()


func set_quality_preset(preset: int) -> void:
	if _rain != null:
		_rain.amount = WeatherLib.rain_budget(preset)


func get_save_data() -> Dictionary:
	return {"weather": current_weather, "segment": maxi(0, _forecast_segment)}


func load_save_data(data: Dictionary) -> void:
	var clean := WeatherLib.sanitize_state(data)
	_forecast_segment = int(clean["segment"])
	if _day_night != null:
		_forecast_segment = _calendar_forecast_segment()
	var profile := WeatherLib.profile(int(clean["weather"]))
	current_weather = int(clean["weather"])
	_blend = Vector3(float(profile["overcast"]), float(profile["fog"]), float(profile["rain"]))
	_from_blend = _blend
	_target_blend = _blend
	_transition_elapsed = 0.0
	_transition_duration = 0.0
	_apply_visuals()
	weather_changed.emit(current_weather, str(profile["name"]))


func _build_rain() -> void:
	_rain = GPUParticles3D.new()
	_rain.name = "Rain"
	_rain.amount = WeatherLib.rain_budget(int(Game.gfx.get("preset", 1)))
	_rain.lifetime = 1.1
	_rain.fixed_fps = 30
	_rain.local_coords = true
	_rain.emitting = false
	_rain.visibility_aabb = AABB(Vector3(-30, -24, -30), Vector3(60, 48, 60))
	_rain_material = ParticleProcessMaterial.new()
	_rain_material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	_rain_material.emission_box_extents = Vector3(24.0, 10.0, 24.0)
	_rain_material.direction = Vector3(0.0, -1.0, 0.0)
	_rain_material.gravity = Vector3(0.0, -19.0, 0.0)
	_rain_material.initial_velocity_min = 13.0
	_rain_material.initial_velocity_max = 18.0
	_rain_material.spread = 5.0
	_rain.process_material = _rain_material
	_rain_mesh = QuadMesh.new()
	_rain_mesh.size = Vector2(0.018, 0.34)
	var rain_look := StandardMaterial3D.new()
	rain_look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rain_look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rain_look.albedo_color = Color(0.72, 0.82, 0.92, 0.42)
	rain_look.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_rain_mesh.material = rain_look
	_rain.draw_pass_1 = _rain_mesh
	add_child(_rain)


func _apply_visuals() -> void:
	if _day_night != null:
		_day_night.weather_overcast = _blend.x if _enabled else 0.0
		_day_night.weather_fog = _blend.y if _enabled else 0.0
	if _rain != null:
		_rain.emitting = _enabled and WeatherLib.precipitation_visible(_blend.z, _sheltered)
		if _blend.z > 0.01:
			_rain.amount_ratio = clampf(_blend.z, 0.0, 1.0)
	blend_changed.emit(_blend.x, _blend.y, get_rain_intensity())


func _has_roof_overhead() -> bool:
	if _player == null or not is_instance_valid(_player) or not _player.is_inside_tree():
		return false
	var world := get_world_3d()
	if world == null:
		return false
	var start := _player.global_position + Vector3(0.0, 1.0, 0.0)
	var query := PhysicsRayQueryParameters3D.create(start, start + Vector3.UP * 60.0, 1)
	query.collide_with_areas = false
	var collision_player := _player as CollisionObject3D
	if collision_player != null:
		query.exclude = [collision_player.get_rid()]
	var hit := world.direct_space_state.intersect_ray(query)
	return not hit.is_empty()


func _calendar_forecast_segment() -> int:
	if _day_night == null:
		return 0
	var absolute_hours := float(_day_night.get_day()) * 24.0 + _day_night.get_hour()
	return int(floor(absolute_hours / FORECAST_HOURS))


func _follow_player() -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	if _player != null:
		global_position = _player.global_position + Vector3(0.0, 7.0, 0.0)


func _smooth(t: float) -> float:
	var clamped := clampf(t, 0.0, 1.0)
	return clamped * clamped * (3.0 - 2.0 * clamped)
