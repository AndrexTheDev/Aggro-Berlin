class_name LookFilter
extends RefCounted
## ============================================================
## LookFilter — einheitlicher Farbfilter über ALLE Assets (Phase 78)
## ------------------------------------------------------------
## Die Welt besteht aus vielen Quellen (prozedurale Materialien,
## CC0-GLBs, Figuren-Skins). Damit das Bild wie EIN Spiel wirkt,
## legt dieser Filter eine gemeinsame Farbstimmung über das
## fertige Bild — nicht über einzelne Materialien:
##  * Sättigung/Kontrast/Helligkeit (Environment-Adjustment)
##  * Farbtabelle (LUT 256x1): kühle Schatten, warme Lichter,
##    leichte S-Kurve, angehobene Schwarztöne
##  * Vignette + Filmkorn (Canvas-Overlay, ohne Screen-Texture)
## Jedes Asset durchläuft denselben Filter, weil er nach dem
## Rendern der 3D-Szene angewendet wird. Nichts wird pro Asset
## umgefärbt — Tests, die Materialwerte prüfen, bleiben gültig.
## ------------------------------------------------------------
## GRENZEN: Sättigung <= 1.099, Kontrast <= 1.199 (Tests phase35/45).
## Das Standard-Preset "Kiez" lässt die DayNight-Basiswerte
## unverändert (Faktor 1.0) — bestehende Tests bleiben gültig.
## ============================================================

const PRESET_NAMES: Array[String] = ["Kiez", "Kino", "Retro", "Neutral"]
const DEFAULT_PRESET := 0
const LUT_SIZE := 256
## Deckel aus den Tests phase35/phase45 (sat <= 1.1, Kontrast <= 1.2);
## 1,099/1,199 statt 1,10/1,20 wegen float32 (siehe DayNight).
const SAT_CAP := 1.099
const CONTRAST_CAP := 1.199

## Je Preset: Faktoren auf die DayNight-Basiswerte (sat/contrast),
## Helligkeit, S-Kurven-Anteil, Schwarz-Anhebung und die Tönung
## für Schatten bzw. Lichter (RGB-Versatz je Kanal).
## "Kiez"  = Standard: kühle Schatten, warme Lichter, dezent.
## "Kino"  = stärkerer Teal/Orange-Kontrast, mehr Zeichnung.
## "Retro" = PS2-Anmutung: flacher, entsättigt, angehobene Schwarztöne.
## "Neutral" = keine Farbstimmung (nur Sättigung/Kontrast der Basis).
const PRESETS: Array[Dictionary] = [
	{"sat": 1.0, "contrast": 1.0, "brightness": 1.0, "curve": 0.10, "lift": 0.012,
		"shadow": Vector3(-0.018, 0.004, 0.026), "highlight": Vector3(0.022, 0.006, -0.022)},
	{"sat": 1.015, "contrast": 1.06, "brightness": 1.0, "curve": 0.22, "lift": 0.02,
		"shadow": Vector3(-0.034, 0.008, 0.040), "highlight": Vector3(0.040, 0.012, -0.040)},
	{"sat": 0.86, "contrast": 0.94, "brightness": 1.03, "curve": 0.0, "lift": 0.07,
		"shadow": Vector3(0.006, 0.014, -0.008), "highlight": Vector3(-0.012, 0.006, 0.014)},
	{"sat": 1.0, "contrast": 1.0, "brightness": 1.0, "curve": 0.0, "lift": 0.0,
		"shadow": Vector3(0.0, 0.0, 0.0), "highlight": Vector3(0.0, 0.0, 0.0)},
]

## Filmkorn: Hash-Rauschen pro Pixel, 24 Wechsel pro Sekunde. Kein
## Textur-Read, kein hint_screen_texture -> ein billiger Alpha-Blend.
const GRAIN_SHADER := """
shader_type canvas_item;
uniform float grain : hint_range(0.0, 1.0) = 0.0;
void fragment() {
	float n = fract(sin(dot(floor(FRAGCOORD.xy) + floor(TIME * 24.0) * vec2(37.0, 17.0), vec2(12.9898, 78.233))) * 43758.5453);
	float g = (n - 0.5) * grain;
	COLOR = vec4(vec3(step(0.0, g)), abs(g));
}
"""

static var _lut_cache: Dictionary = {}
static var _shader: Shader = null


static func _p(preset: int) -> Dictionary:
	return PRESETS[clampi(preset, 0, PRESETS.size() - 1)]


## Sättigung: DayNight-Basis (inkl. Rausch-Offset) × Preset-Faktor.
static func saturation(base_sat: float, preset: int, strength: float = 1.0) -> float:
	var m := lerpf(1.0, float(_p(preset)["sat"]), clampf(strength, 0.0, 1.0))
	return clampf(base_sat * m, 0.5, SAT_CAP)


## Kontrast: DayNight-Basis (inkl. Rausch-Offset) × Preset-Faktor.
static func contrast(base_contrast: float, preset: int, strength: float = 1.0) -> float:
	var m := lerpf(1.0, float(_p(preset)["contrast"]), clampf(strength, 0.0, 1.0))
	return clampf(base_contrast * m, 0.5, CONTRAST_CAP)


static func brightness(preset: int, strength: float = 1.0) -> float:
	return lerpf(1.0, float(_p(preset)["brightness"]), clampf(strength, 0.0, 1.0))


## Ein Kanal der Farbtabelle: Eingabe v (0..1, sRGB) -> Ausgabe (0..1).
## Die Engine wendet die Tabelle auf sRGB-kodierte Werte an (post.glsl:
## linear_to_srgb -> BCS -> apply_color_correction), deshalb rechnen
## die Kurven direkt im Anzeige-Farbraum.
static func lut_channel(v: float, channel: int, preset: int, strength: float) -> float:
	var p := _p(preset)
	var s := clampf(strength, 0.0, 1.0)
	var smooth := v * v * (3.0 - 2.0 * v)
	var out := lerpf(v, lerpf(v, smooth, float(p["curve"])), s)
	var shadow: Vector3 = p["shadow"]
	var highlight: Vector3 = p["highlight"]
	out += lerpf(shadow[channel], highlight[channel], v) * s
	out += float(p["lift"]) * (1.0 - v) * (1.0 - v) * s
	return clampf(out, 0.0, 1.0)


## Farbtabellen-Pixel für einen Grauwert v (Test-/Debug-Helfer).
static func lut_pixel(v: float, preset: int, strength: float = 1.0) -> Color:
	return Color(lut_channel(v, 0, preset, strength), lut_channel(v, 1, preset, strength),
		lut_channel(v, 2, preset, strength), 1.0)


## Farbtabelle als 256x1-Textur (gecacht je Preset/Stärke).
static func lut_for(preset: int, strength: float = 1.0) -> ImageTexture:
	var key := "%d_%.2f" % [clampi(preset, 0, PRESETS.size() - 1), clampf(strength, 0.0, 1.0)]
	if _lut_cache.has(key):
		return _lut_cache[key]
	var img := Image.create(LUT_SIZE, 1, false, Image.FORMAT_RGBA8)
	for i in LUT_SIZE:
		img.set_pixel(i, 0, lut_pixel(float(i) / float(LUT_SIZE - 1), preset, strength))
	var tex := ImageTexture.create_from_image(img)
	_lut_cache[key] = tex
	return tex


## Filter auf eine Umgebung anwenden. base_sat/base_contrast kommen vom
## DayNight-Zyklus, fx_* sind dessen Rausch-Offsets. Ist der Filter
## ausgeschaltet, bleiben die Basiswerte und die Farbtabelle entfällt.
static func apply_env(env: Environment, base_sat: float, base_contrast: float,
		fx_sat: float = 0.0, fx_contrast: float = 0.0, enabled: bool = true,
		preset: int = DEFAULT_PRESET, strength: float = 1.0) -> void:
	if env == null:
		return
	env.adjustment_enabled = true
	if not enabled:
		env.adjustment_brightness = 1.0
		env.adjustment_saturation = clampf(base_sat + fx_sat, 0.5, SAT_CAP)
		env.adjustment_contrast = clampf(base_contrast + fx_contrast, 0.5, CONTRAST_CAP)
		env.adjustment_color_correction = null
		return
	env.adjustment_brightness = brightness(preset, strength)
	env.adjustment_saturation = saturation(base_sat + fx_sat, preset, strength)
	env.adjustment_contrast = contrast(base_contrast + fx_contrast, preset, strength)
	env.adjustment_color_correction = lut_for(preset, strength)


static func grain_shader() -> Shader:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = GRAIN_SHADER
	return _shader
