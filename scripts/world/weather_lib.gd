class_name WeatherLib
extends RefCounted
## Phase 93 — deterministic weather profiles, forecasts and quality budgets.

const CLEAR := 0
const CLOUDY := 1
const RAIN := 2
const FOG := 3
const STORM := 4
const WEATHER_COUNT := 5

const PROFILES := [
	{"name": "Klar", "overcast": 0.0, "fog": 0.0, "rain": 0.0},
	{"name": "Bewölkt", "overcast": 0.75, "fog": 0.0, "rain": 0.0},
	{"name": "Regen", "overcast": 0.82, "fog": 0.15, "rain": 0.62},
	{"name": "Nebel", "overcast": 0.68, "fog": 0.8, "rain": 0.0},
	{"name": "Sturm", "overcast": 1.0, "fog": 0.35, "rain": 1.0},
]

const RAIN_PARTICLE_BUDGETS := [180, 420, 720]
const MAX_WET_GRIP_LOSS := 0.25
const MIN_WHEEL_FRICTION_SLIP := 0.25
const FORECAST_SEQUENCE := [CLEAR, CLOUDY, RAIN, FOG, STORM, CLOUDY]


static func is_valid_weather(weather: int) -> bool:
	return weather >= CLEAR and weather < WEATHER_COUNT


static func profile(weather: int) -> Dictionary:
	if not is_valid_weather(weather):
		return PROFILES[CLEAR].duplicate()
	return PROFILES[weather].duplicate()


## Stable, seed-free six-hour forecast. Adjacent periods avoid identical states.
static func forecast_for_segment(segment: int) -> int:
	return FORECAST_SEQUENCE[posmod(segment, FORECAST_SEQUENCE.size())]


static func precipitation_visible(intensity: float, sheltered: bool) -> bool:
	return intensity > 0.01 and not sheltered


## Dry weather keeps full grip; rain and storms reduce tire grip, capped at 25%.
static func vehicle_grip_multiplier(weather: int) -> float:
	var rain := float(profile(weather).get("rain", 0.0))
	return vehicle_grip_multiplier_for_rain(rain)


static func vehicle_grip_multiplier_for_rain(intensity: float) -> float:
	return 1.0 - MAX_WET_GRIP_LOSS * clampf(intensity, 0.0, 1.0)


static func vehicle_wheel_friction_slip(base_slip: float, rain_intensity: float) -> float:
	return maxf(base_slip * vehicle_grip_multiplier_for_rain(rain_intensity), MIN_WHEEL_FRICTION_SLIP)


static func rain_budget(quality_preset: int) -> int:
	return RAIN_PARTICLE_BUDGETS[clampi(quality_preset, 0, RAIN_PARTICLE_BUDGETS.size() - 1)]


static func sanitize_state(data: Dictionary) -> Dictionary:
	var weather := int(data.get("weather", CLEAR))
	if not is_valid_weather(weather):
		weather = CLEAR
	return {
		"weather": weather,
		"segment": maxi(0, int(data.get("segment", 0))),
	}
