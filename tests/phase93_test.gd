extends Node
## Phase 93 — deterministic weather profiles, fades, persistence and budgets.

var _failures: Array[String] = []
var _weather: WeatherSystem
var _day_night: DayNight
var _environment: Environment
var _sun: DirectionalLight3D
var _ray_player: Node3D
var _base_fog_density := 0.0
var _base_sun_energy := 0.0


func _ready() -> void:
	_environment = Environment.new()
	_environment.fog_enabled = true
	_environment.fog_density = 0.01
	var world_environment := WorldEnvironment.new()
	world_environment.environment = _environment
	add_child(world_environment)
	_sun = DirectionalLight3D.new()
	add_child(_sun)
	_day_night = DayNight.new()
	add_child(_day_night)
	_ray_player = Node3D.new()
	_ray_player.name = "WeatherRayTestPlayer"
	_ray_player.add_to_group("player")
	add_child(_ray_player)
	await get_tree().process_frame
	_base_fog_density = _environment.fog_density
	_base_sun_energy = _sun.light_energy
	_weather = WeatherSystem.new()
	_weather.name = "TestWeather"
	add_child(_weather)
	await get_tree().process_frame
	_check_profiles_and_forecast()
	await _check_roof_ray()
	_check_transitions()
	await _check_ai_vehicle_grip()
	_check_save_restore()
	_check_quality_and_baseline()
	_check_day_night_integration()
	_weather.queue_free()
	if _failures.is_empty():
		print("[P93] PASS — Profile, Vorhersage, Blends, Save/Load und Qualitätsbudget grün")
	else:
		print("[P93] FAIL — %d Fehler: %s" % [_failures.size(), str(_failures)])
	get_tree().quit(0 if _failures.is_empty() else 1)


func _check(name: String, ok: bool, detail: String) -> void:
	if not ok:
		_failures.append("%s: %s" % [name, detail])
		print("[P93] FAIL: ", name, " — ", detail)


func _check_profiles_and_forecast() -> void:
	_check("weather_count", WeatherLib.WEATHER_COUNT == 5, "Klar, Wolken, Regen, Nebel, Sturm")
	_check(
		"rain_exposed",
		WeatherLib.precipitation_visible(0.7, false),
		"Regen muss im Freien sichtbar sein"
	)
	_check(
		"rain_sheltered",
		not WeatherLib.precipitation_visible(0.7, true),
		"Überdachungen müssen Regenpartikel stoppen"
	)
	_check(
		"clear_dry",
		not WeatherLib.precipitation_visible(0.0, false),
		"Klarwetter darf keine Partikel emittieren"
	)
	_check(
		"clear_profile",
		WeatherLib.profile(WeatherLib.CLEAR)["rain"] == 0.0,
		"Klarwetter muss niederschlagsfrei sein"
	)
	_check(
		"clear_vehicle_grip",
		is_equal_approx(WeatherLib.vehicle_grip_multiplier(WeatherLib.CLEAR), 1.0),
		"Klarwetter muss den normalen Fahrzeuggrip erhalten"
	)
	_check(
		"rain_vehicle_grip",
		is_equal_approx(WeatherLib.vehicle_grip_multiplier(WeatherLib.RAIN), 0.845),
		"Regen muss Grip proportional zum Niederschlag um 15,5 Prozent senken"
	)
	_check(
		"storm_vehicle_grip_cap",
		is_equal_approx(WeatherLib.vehicle_grip_multiplier(WeatherLib.STORM), 0.75),
		"Sturm darf den Nassgrip maximal um 25 Prozent senken"
	)
	_check(
		"grip_intensity_clamped",
		is_equal_approx(WeatherLib.vehicle_grip_multiplier_for_rain(2.0), 0.75),
		"Grip-Berechnung muss Intensität oberhalb des gültigen Bereichs begrenzen"
	)
	_check(
		"rain_wheel_slip",
		is_equal_approx(WeatherLib.vehicle_wheel_friction_slip(3.2, 0.62), 2.704),
		"Regenblend muss die Radreibung proportional senken"
	)
	_check(
		"wheel_slip_floor",
		is_equal_approx(WeatherLib.vehicle_wheel_friction_slip(0.1, 0.0), 0.25),
		"Radreibung muss den stabilen Mindestwert einhalten"
	)
	var expected := [
		WeatherLib.CLEAR,
		WeatherLib.CLOUDY,
		WeatherLib.RAIN,
		WeatherLib.FOG,
		WeatherLib.STORM,
		WeatherLib.CLOUDY,
		WeatherLib.CLEAR
	]
	var deterministic := true
	for segment in range(expected.size()):
		var forecast := WeatherLib.forecast_for_segment(segment)
		deterministic = deterministic and forecast == WeatherLib.forecast_for_segment(segment)
		_check(
			"forecast_slot_%d" % segment,
			forecast == expected[segment],
			"Feste Segmentfolge muss deterministisch und erwartbar bleiben"
		)
	for segment in range(-12, 24):
		_check(
			"forecast_range_%d" % segment,
			WeatherLib.is_valid_weather(WeatherLib.forecast_for_segment(segment)),
			"Vorhersage muss gültigen Zustand liefern"
		)
	_check(
		"forecast_deterministic",
		deterministic,
		"Gleicher Segmentindex muss denselben Wettertyp liefern"
	)
	_check(
		"invalid_weather",
		not _weather.set_weather(999, 0.0),
		"Ungültige Wetter-ID darf Zustand nicht ändern"
	)


func _check_roof_ray() -> void:
	await get_tree().physics_frame
	var exposed_before := not _weather._has_roof_overhead()
	var roof := StaticBody3D.new()
	roof.name = "WeatherRayTestRoof"
	var roof_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(8.0, 0.5, 8.0)
	roof_shape.shape = box
	roof.add_child(roof_shape)
	roof.position = Vector3(0.0, 5.0, 0.0)
	add_child(roof)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var sheltered := _weather._has_roof_overhead()
	roof.queue_free()
	await get_tree().physics_frame
	await get_tree().physics_frame
	var exposed_after := not _weather._has_roof_overhead()
	_check(
		"roof_ray_open_sky",
		exposed_before and exposed_after,
		"Aufwärtsstrahl muss ohne Dach frei bleiben"
	)
	_check(
		"roof_ray_shelter",
		sheltered,
		"Kollidierbares Dach über dem Spieler muss den Regenstrahl blockieren"
	)


func _check_transitions() -> void:
	_weather.set_weather(WeatherLib.CLEAR, 0.0)
	_weather.set_weather(WeatherLib.CLOUDY, 4.0)
	_weather.advance_weather(2.0)
	var midway := _weather.get_blend().x > 0.0 and _weather.get_blend().x < 0.75
	_check("fade_midpoint", midway, "Wolkenblend muss stufenlos interpolieren")
	_weather.advance_weather(2.0)
	_check(
		"fade_complete",
		is_equal_approx(_weather.get_blend().x, 0.75),
		"Übergang muss den Zielwert erreichen"
	)
	_weather.set_weather(WeatherLib.STORM, 0.0)
	_check(
		"storm_rain",
		is_equal_approx(_weather.get_rain_intensity(), 1.0),
		"Sturmprofil muss Niederschlag aktivieren"
	)


func _check_ai_vehicle_grip() -> void:
	var vehicle := SandboxVehicle.new()
	vehicle.drive_mode = SandboxVehicle.DriveMode.TRAFFIC
	add_child(vehicle)
	await get_tree().process_frame
	_weather.set_weather(WeatherLib.RAIN, 0.0)
	var rain_intensity := vehicle._weather_rain_intensity()
	vehicle._apply_ai_weather_grip()
	var rain_slip := vehicle._wheels[0].wheel_friction_slip
	vehicle.tire_states[0] = SandboxVehicle.TireState.DAMAGED
	vehicle._apply_ai_weather_grip()
	var damaged_rain_slip := vehicle._wheels[0].wheel_friction_slip
	vehicle.tire_states[0] = SandboxVehicle.TireState.INTACT
	_weather.set_weather(WeatherLib.CLEAR, 0.0)
	vehicle._apply_ai_weather_grip()
	var dry_slip := vehicle._wheels[0].wheel_friction_slip
	_check(
		"ai_vehicle_wet_grip",
		(
			is_equal_approx(rain_slip, 2.704)
			and is_equal_approx(damaged_rain_slip, 1.94688)
			and is_equal_approx(dry_slip, 3.2)
		),
		(
			"AI-Grip mismatch: %.3f/%.3f/%.3f, rain %.3f, system %s"
			% [
				rain_slip,
				damaged_rain_slip,
				dry_slip,
				rain_intensity,
				str(vehicle._weather_system != null),
			]
		)
	)
	vehicle.queue_free()
	await get_tree().process_frame


func _check_save_restore() -> void:
	_weather.set_weather(WeatherLib.FOG, 0.0)
	var saved := _weather.get_save_data()
	_weather.set_weather(WeatherLib.CLEAR, 0.0)
	_weather.load_save_data(saved)
	_check(
		"save_restore",
		_weather.get_weather() == WeatherLib.FOG and is_equal_approx(_weather.get_blend().y, 0.8),
		"Gespeicherter Wettertyp und Nebelblend müssen restaurieren"
	)
	var sanitized := WeatherLib.sanitize_state({"weather": 900, "segment": -8})
	_weather.load_save_data({"weather": 900, "segment": -8})
	var loaded_segment := int(_weather.get_save_data()["segment"])
	_check(
		"save_sanitize",
		(
			_weather.get_weather() == WeatherLib.CLEAR
			and int(sanitized["segment"]) == 0
			and loaded_segment >= 0
		),
		"Ungültige Save-Werte müssen zu Klarwetter und einem gültigen Segment führen"
	)


func _check_day_night_integration() -> void:
	_weather.set_enabled(true)
	_weather.set_weather(WeatherLib.CLOUDY, 0.0)
	_day_night.refresh_look()
	var cloudy_dimmed := _sun.light_energy < _base_sun_energy
	_weather.set_weather(WeatherLib.FOG, 0.0)
	_day_night.refresh_look()
	var fog_density_increased := _environment.fog_density > _base_fog_density
	_weather.set_weather(WeatherLib.CLEAR, 0.0)
	_day_night.refresh_look()
	_check(
		"day_night_weather",
		(
			cloudy_dimmed
			and fog_density_increased
			and is_equal_approx(_sun.light_energy, _base_sun_energy)
			and is_equal_approx(_environment.fog_density, _base_fog_density)
		),
		"Wetter muss Sonne/Nebel integrieren und bei Klarwetter exakt den Basiszustand restaurieren"
	)


func _check_quality_and_baseline() -> void:
	_weather.set_weather(WeatherLib.CLEAR, 0.0)
	_check(
		"no_weather_baseline",
		(
			_weather.get_blend() == Vector3.ZERO
			and not (_weather.get_node("Rain") as GPUParticles3D).emitting
		),
		"Klarwetter muss ohne Regen und Modifier starten"
	)
	_weather.set_quality_preset(0)
	var low_budget := (_weather.get_node("Rain") as GPUParticles3D).amount
	_weather.set_quality_preset(2)
	var high_budget := (_weather.get_node("Rain") as GPUParticles3D).amount
	_check(
		"quality_budget",
		(
			low_budget == WeatherLib.rain_budget(0)
			and high_budget == WeatherLib.rain_budget(2)
			and high_budget > low_budget
		),
		"Niederschlagspartikel müssen dem Grafikpreset folgen"
	)
	_weather.set_weather(WeatherLib.RAIN, 0.0)
	_weather.set_enabled(false)
	_check(
		"disable_cleanup",
		(
			_weather.get_weather() == WeatherLib.CLEAR
			and is_equal_approx(_weather.get_rain_intensity(), 0.0)
			and not (_weather.get_node("Rain") as GPUParticles3D).emitting
		),
		"Deaktivieren muss Effekte und Modifier vollständig entfernen"
	)
