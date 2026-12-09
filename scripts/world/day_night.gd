class_name DayNight
extends Node
## ============================================================
## DayNight — GTA5-Tag/Nacht-Zyklus + prozeduraler Himmel (P10)
## ------------------------------------------------------------
##  * 48 Echtminuten = 24 Spielstunden (wie GTA5). Start 09:00.
##  * ProceduralSkyMaterial (eingebaut, 1 Draw Call) statt BG_COLOR:
##    Himmel + Sonnenscheibe + Horizont, keine Asset-Textur.
##  * Sonne wandert (Ost->West), Energie/Farbe/Himmel/Ambient/Fog
##    werden über Keyframes interpoliert (Tag/Dämmerung/Nacht).
##  * Nachts: Fenster-Emission an (MatLib.set_night_mode), Laternen
##    leuchten (emissives Material, kein Extra-Licht).
## ------------------------------------------------------------
## PERFORMANCE: Sonnen-Rotation pro Frame (1 Transform), Farb-Lerp
## nur 2 Hz. Keine zusätzlichen Lichter, kein Post-Prozess.
## ============================================================

const DAY_LENGTH := 2880.0   # 48 min real = 24 h Spiel
const START_HOUR := 9.0
## Phase 35/66 (HL2-Look): Grundwerte des Color-Adjustments.
const BASE_SAT := 1.08
const BASE_CONTRAST := 1.12
## Phase 69 (Rausch): Deckel aus den Tests phase35/phase45 (sat <= 1.1,
## Kontrast <= 1.2). 1,099/1,199 statt 1,10/1,20: die Properties sind
## 32-Bit-Floats, float32(1.1) ist aber größer als das double-Literal 1.1 —
## der Test-Vergleich `> 1.1` würde bei exakt 1,10 fehlschlagen.
const SAT_CAP := 1.099
const CONTRAST_CAP := 1.199

var hour: float = START_HOUR
var _elapsed: float = 0.0
var _sun: DirectionalLight3D = null
var _env: Environment = null
var _sky: ProceduralSkyMaterial = null
var _timer: float = 0.0
var _night: bool = false
## Phase 93: weather manager supplies bounded atmospheric blends.
var weather_overcast: float = 0.0
var weather_fog: float = 0.0
var _base_fog_density: float = 0.0
## Phase 21: Spieltag-Offset (Save) + Jahreszeiten-Wechsel.
var day_offset: int = 0
var _last_day: int = -1
## Phase 69 (Rausch): Offsets auf Sättigung/Kontrast (IntoxSystem, 1 Hz).
var fx_sat: float = 0.0
var fx_contrast: float = 0.0

## Keyframes: [Stunde, Sonnen-Energie, Sonnen-Farbe, Himmel oben,
## Horizont, Ambient-Farbe, Ambient-Energie, Fog-Farbe].
static var KEYS := [
	[0.0, 0.18, Color(0.5, 0.6, 0.9), Color(0.02, 0.03, 0.08), Color(0.05, 0.06, 0.12), Color(0.20, 0.22, 0.35), 0.35, Color(0.04, 0.05, 0.09)],
	[5.0, 0.18, Color(0.5, 0.6, 0.9), Color(0.02, 0.03, 0.08), Color(0.05, 0.06, 0.12), Color(0.20, 0.22, 0.35), 0.35, Color(0.04, 0.05, 0.09)],
	[6.5, 0.8, Color(1.0, 0.55, 0.3), Color(0.2, 0.25, 0.5), Color(0.9, 0.5, 0.3), Color(0.5, 0.42, 0.4), 0.45, Color(0.5, 0.4, 0.4)],
	[8.0, 1.25, Color(1.0, 0.96, 0.88), Color(0.25, 0.45, 0.75), Color(0.65, 0.75, 0.85), Color(0.55, 0.6, 0.7), 0.6, Color(0.6, 0.68, 0.78)],
	[17.0, 1.25, Color(1.0, 0.96, 0.88), Color(0.25, 0.45, 0.75), Color(0.65, 0.75, 0.85), Color(0.55, 0.6, 0.7), 0.6, Color(0.6, 0.68, 0.78)],
	[19.5, 0.8, Color(1.0, 0.5, 0.25), Color(0.18, 0.2, 0.45), Color(0.95, 0.45, 0.25), Color(0.5, 0.4, 0.38), 0.45, Color(0.5, 0.38, 0.35)],
	[21.0, 0.18, Color(0.5, 0.6, 0.9), Color(0.02, 0.03, 0.08), Color(0.05, 0.06, 0.12), Color(0.20, 0.22, 0.35), 0.35, Color(0.04, 0.05, 0.09)],
	[24.0, 0.18, Color(0.5, 0.6, 0.9), Color(0.02, 0.03, 0.08), Color(0.05, 0.06, 0.12), Color(0.20, 0.22, 0.35), 0.35, Color(0.04, 0.05, 0.09)],
]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("day_night")   # Phase 11: KiezFon-Uhr findet den Zyklus.
	_find_refs()
	_setup_sky()
	_apply()
	_check_season()


func _find_refs() -> void:
	var root := get_tree().current_scene
	if root == null:
		root = get_parent()
	for s in root.find_children("*", "DirectionalLight3D", true, false):
		_sun = s as DirectionalLight3D
		if _sun != null:
			_sun.add_to_group(GraphicsSettings.GROUP_LIGHT)   # Phase 78
		break
	for we in root.find_children("*", "WorldEnvironment", true, false):
		var wenv := we as WorldEnvironment
		_env = wenv.environment
		if _env != null:
			_base_fog_density = _env.fog_density
			wenv.add_to_group(GraphicsSettings.GROUP_ENV)   # Phase 78
			# Phase 78: diese Umgebung pflegt den Look selbst (2 Hz, mit
			# Rausch-Offset) — GraphicsSettings fasst dort nur Nebel/Glow an.
			_env.set_meta("gfx_dynamic", true)
		break


func _setup_sky() -> void:
	if _env == null:
		return
	_sky = ProceduralSkyMaterial.new()
	_sky.sky_top_color = Color(0.25, 0.45, 0.75)
	_sky.sky_horizon_color = Color(0.65, 0.75, 0.85)
	_sky.ground_bottom_color = Color(0.10, 0.11, 0.12)
	_sky.ground_horizon_color = Color(0.55, 0.58, 0.62)
	# Phase 34: schärfere, realistischere Sonnenscheibe + engerer Glow-Falloff
	# (rein visuell im Himmel, kein neues Licht/Post-Prozess -> iGPU-sicher).
	_sky.sun_angle_max = 8.0
	_sky.sun_curve = 0.06
	var sky := Sky.new()
	sky.sky_material = _sky
	_env.background_mode = Environment.BG_SKY
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	# Phase 35 (HL2-Look): leicht entsättigter, kontrastreicher Industrie-Ton
	# (kühl/grau wie City 17), kein Post-Prozess-Overhead (nur Color-Adjustment).
	_env.adjustment_enabled = true
	# Phase 66 (HL2 City-17-Kühle): stärker als 1.06/1.08, aber unter der
	# Test-Decke (phases 35/45: sat <= 1.1, kontrast <= 1.2). Sat 1.08,
	# Kontrast 1.12 — keine Post-Prozesse, nur Color-Adjustment (iGPU-neutral).
	_env.adjustment_saturation = BASE_SAT
	_env.adjustment_contrast = BASE_CONTRAST


func _process(delta: float) -> void:
	if not Game.paused:
		_elapsed += delta
	hour = fmod(START_HOUR + _elapsed / DAY_LENGTH * 24.0, 24.0)
	_update_sun()
	_timer += delta
	if _timer >= 0.5:
		_timer = 0.0
		_apply()


## Sonnenstand aus Uhrzeit (Aufgang 6 h, Untergang 22 h, Bogen Ost->West).
func _update_sun() -> void:
	if _sun == null:
		return
	var day_t := clampf((hour - 6.0) / 16.0, 0.0, 1.0)
	var elev := sin(day_t * PI) * 62.0
	var azim := lerpf(-110.0, 110.0, day_t)
	if hour < 6.0 or hour > 22.0:
		elev = 28.0   # Mond: flacher Bogen
		azim = 150.0
	_sun.rotation = Vector3(deg_to_rad(-elev), deg_to_rad(azim), 0.0)


## Keyframe-Interpolation für Licht/Himmel/Ambient/Fog + Nacht-Flag.
func _apply() -> void:
	var k0: Array = KEYS[0]
	var k1: Array = KEYS[KEYS.size() - 1]
	for i in range(KEYS.size() - 1):
		if hour >= KEYS[i][0] and hour <= KEYS[i + 1][0]:
			k0 = KEYS[i]
			k1 = KEYS[i + 1]
			break
	var span := float(k1[0]) - float(k0[0])
	var t := 0.0 if span <= 0.0 else (hour - float(k0[0])) / span
	var overcast := clampf(weather_overcast, 0.0, 1.0)
	var fog_blend := clampf(weather_fog, 0.0, 1.0)
	var sun_color: Color = (k0[2] as Color).lerp(k1[2] as Color, t)
	var sky_top: Color = (k0[3] as Color).lerp(k1[3] as Color, t)
	var sky_horizon: Color = (k0[4] as Color).lerp(k1[4] as Color, t)
	var ambient_color: Color = (k0[5] as Color).lerp(k1[5] as Color, t)
	if _sun != null:
		_sun.light_energy = lerpf(float(k0[1]), float(k1[1]), t) * lerpf(1.0, 0.78, overcast)
		_sun.light_color = sun_color.lerp(Color(0.72, 0.77, 0.84), overcast * 0.35)
	if _sky != null:
		_sky.sky_top_color = sky_top.lerp(Color(0.29, 0.34, 0.42), overcast * 0.78)
		_sky.sky_horizon_color = sky_horizon.lerp(Color(0.48, 0.52, 0.58), overcast * 0.7)
	if _env != null:
		_env.ambient_light_color = ambient_color.lerp(Color(0.42, 0.45, 0.5), overcast * 0.42)
		_env.ambient_light_energy = lerpf(float(k0[6]), float(k1[6]), t) * lerpf(1.0, 0.88, overcast)
		var base_fog_color: Color = (k0[7] as Color).lerp(k1[7] as Color, t)
		_env.fog_light_color = base_fog_color.lerp(Color(0.48, 0.52, 0.59), maxf(overcast * 0.35, fog_blend * 0.65))
		_env.fog_density = _base_fog_density + fog_blend * 0.012
		# Phase 69: Rausch-Offset auf das vorhandene Adjustment (kein Post-Prozess).
		# Phase 78: Der einheitliche Farbfilter (LookFilter) überlagert die
		# Basiswerte; das Standard-Preset "Kiez" lässt sie unverändert.
		_env.fog_enabled = bool(Game.gfx["fog"])
		LookFilter.apply_env(_env, BASE_SAT, BASE_CONTRAST, fx_sat, fx_contrast,
			bool(Game.gfx["filter_enabled"]), int(Game.gfx["filter_preset"]),
			float(Game.gfx["filter_strength"]))
	var night := hour < 6.0 or hour > 20.5
	if night != _night:
		_night = night
		MatLib.set_night_mode(night)
	_check_season()


## Phase 21: Jahreszeiten-Wechsel bei Tageswechsel (Laub/Gras färben).
func _check_season() -> void:
	var d := get_day()
	if d != _last_day:
		_last_day = d
		SeasonLib.apply(SeasonLib.season_for_day(d))


## Test-/API-Helfer: Uhrzeit setzen und sofort anwenden.
func set_hour(h: float) -> void:
	hour = fmod(h, 24.0)
	_elapsed = (hour - START_HOUR) / 24.0 * DAY_LENGTH
	_update_sun()
	_apply()


## Phase 26: Zeit ECHT vorspulen (Bett-Schlaf) — _elapsed wächst,
## Wochen/Miete bleiben korrekt (set_hour wrappt sonst über Mitternacht).
func advance_hours(h: float) -> void:
	_elapsed += h / 24.0 * DAY_LENGTH
	hour = fmod(START_HOUR + _elapsed / DAY_LENGTH * 24.0, 24.0)
	_update_sun()
	_apply()
	_check_season()


func is_night() -> bool:
	return _night


## Phase 78: Look sofort neu anwenden (nach Änderung der Grafikeinstellungen).
func refresh_look() -> void:
	_apply()


## Phase 11: Uhrzeit für die KiezFon-Anzeige.
## Absolute Spielstunden seit Spielstart (Phase 15: Immobilien-Wochen).
## hour ist modulo 24 — für Wochenintervalle braucht man die Summe.
func get_total_hours() -> float:
	return _elapsed / DAY_LENGTH * 24.0


func get_hour() -> float:
	return hour


## Phase 21: Spieltag (0 = Start, ein Montag im Frühling).
func get_day() -> int:
	return day_offset + SeasonLib.day_from_hours(get_total_hours())


## Spieltag setzen (Save/Load + Tests) — hält die Uhrzeit, verschiebt den Tag.
func set_day(d: int) -> void:
	day_offset = d - SeasonLib.day_from_hours(get_total_hours())
	_check_season()


func get_sun() -> DirectionalLight3D:
	return _sun
