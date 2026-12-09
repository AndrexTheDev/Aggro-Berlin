class_name GraphicsSettings
extends RefCounted
## ============================================================
## GraphicsSettings — Grafik-Einstellungen (Phase 78)
## ------------------------------------------------------------
## Schlüssel, Grenzen, 3 Presets und die Anwendung auf Viewport,
## Sonne, Umgebungen, Kamera und Engine. Game hält die Werte im
## Dictionary `gfx` (persistiert im Spielstand) und ruft apply().
##
## Das Preset "Mittel" entspricht exakt der bisherigen
## Projektkonfiguration (1280x720, MSAA 2x, Schatten 2048/120 m,
## Sichtweite 700 m, 60 FPS) — bestehende Tests bleiben gültig.
## ============================================================

const PRESET_NAMES: Array[String] = ["Niedrig", "Mittel", "Hoch"]
const DEFAULT_PRESET := 1
const DEFAULT_FOV := 75.0

## Alle Schlüssel mit Standardwerten. "Mittel" = Projekt-Default.
const DEFAULTS := {
	"preset": 1,                 # 0 Niedrig, 1 Mittel, 2 Hoch
	"resolution_scale": 1.0,     # 3D-Skalierung 0.5 .. 1.0
	"shadow_quality": 2,         # 0 aus, 1 niedrig, 2 mittel, 3 hoch
	"shadow_distance": 120.0,    # m
	"msaa": 1,                   # 0 aus, 1 = 2x, 2 = 4x, 3 = 8x
	"anisotropic": 2,            # 0 aus, 1 = 2x, 2 = 4x, 3 = 8x
	"fog": true,
	"glow": true,                # nur Umgebungen, die Glow von Haus aus nutzen
	"draw_distance": 700.0,      # m (Kamera-far)
	"npc_density": 1.0,          # 0.5 .. 1.5 (Passanten + Verkehr)
	"fps_cap": 60,               # 0 = unbegrenzt
	"vsync": true,
	"fov": 75.0,                 # Grad (Sichtfeld)
	"filter_enabled": true,      # einheitlicher Farbfilter (LookFilter)
	"filter_preset": 0,          # LookFilter.PRESET_NAMES
	"filter_strength": 1.0,      # 0 .. 1
	"vignette": 1.0,             # Faktor auf die vorhandene Vignette
	"grain": 0.0,                # Filmkorn 0 .. 0.3
}

## Was ein Preset überschreibt (Look/Farbe bleiben unberührt).
const PRESETS: Array[Dictionary] = [
	{"resolution_scale": 0.75, "shadow_quality": 1, "shadow_distance": 70.0, "msaa": 0,
		"anisotropic": 1, "fog": true, "glow": false, "draw_distance": 500.0,
		"npc_density": 0.6, "fps_cap": 60, "vsync": true},
	{"resolution_scale": 1.0, "shadow_quality": 2, "shadow_distance": 120.0, "msaa": 1,
		"anisotropic": 2, "fog": true, "glow": true, "draw_distance": 700.0,
		"npc_density": 1.0, "fps_cap": 60, "vsync": true},
	{"resolution_scale": 1.0, "shadow_quality": 3, "shadow_distance": 200.0, "msaa": 2,
		"anisotropic": 3, "fog": true, "glow": true, "draw_distance": 900.0,
		"npc_density": 1.4, "fps_cap": 60, "vsync": true},
]

## Grenzen der stetigen Werte.
const LIMITS := {
	"resolution_scale": [0.5, 1.0],
	"shadow_distance": [40.0, 250.0],
	"draw_distance": [300.0, 1000.0],
	"npc_density": [0.5, 1.5],
	"fov": [55.0, 100.0],
	"filter_strength": [0.0, 1.0],
	"vignette": [0.0, 1.5],
	"grain": [0.0, 0.3],
}

## Schatten-Atlas je Qualitätsstufe (0 = aus, Atlas bleibt 1024).
const SHADOW_SIZES: Array[int] = [1024, 1024, 2048, 4096]

const GROUP_LIGHT := "gfx_light"
const GROUP_ENV := "gfx_env"


## Werte prüfen, auf Typen/Grenzen klemmen, unbekannte Schlüssel verwerfen.
## Alte Spielstände ohne Grafik-Block liefern die Standardwerte.
static func sanitize(d: Dictionary) -> Dictionary:
	var out := {}
	for key: String in DEFAULTS:
		var def: Variant = DEFAULTS[key]
		var v: Variant = d.get(key, def)
		if typeof(v) != typeof(def) and not (typeof(def) == TYPE_FLOAT and typeof(v) == TYPE_INT):
			v = def
		if typeof(def) == TYPE_FLOAT and LIMITS.has(key):
			v = clampf(float(v), float(LIMITS[key][0]), float(LIMITS[key][1]))
		out[key] = v
	out["preset"] = clampi(int(out["preset"]), 0, PRESETS.size() - 1)
	out["shadow_quality"] = clampi(int(out["shadow_quality"]), 0, 3)
	out["msaa"] = clampi(int(out["msaa"]), 0, 3)
	out["anisotropic"] = clampi(int(out["anisotropic"]), 0, 3)
	out["filter_preset"] = clampi(int(out["filter_preset"]), 0, LookFilter.PRESETS.size() - 1)
	return out


## Preset auf die aktuellen Werte anwenden (Look/Farbe bleiben erhalten).
static func with_preset(gfx: Dictionary, idx: int) -> Dictionary:
	var out := gfx.duplicate()
	out["preset"] = idx
	if idx >= 0 and idx < PRESETS.size():
		for key: String in PRESETS[idx]:
			out[key] = PRESETS[idx][key]
	return out


## Farbfilter auf eine Umgebung legen (Basiswerte wie im DayNight-Zyklus).
static func apply_look(env: Environment, gfx: Dictionary) -> void:
	LookFilter.apply_env(env, DayNight.BASE_SAT, DayNight.BASE_CONTRAST, 0.0, 0.0,
		bool(gfx["filter_enabled"]), int(gfx["filter_preset"]), float(gfx["filter_strength"]))


## Alles anwenden: Viewport, Sonne, Umgebungen, Kamera, Engine.
## Lichter/Umgebungen melden sich über die Gruppen gfx_light/gfx_env an.
static func apply(tree: SceneTree, gfx: Dictionary) -> void:
	if tree == null or tree.root == null:
		return
	var root := tree.root
	root.scaling_3d_scale = float(gfx["resolution_scale"])
	root.msaa_3d = int(gfx["msaa"]) as Viewport.MSAA
	root.anisotropic_filtering_level = int(gfx["anisotropic"]) as Viewport.AnisotropicFiltering
	var q := int(gfx["shadow_quality"])
	RenderingServer.directional_shadow_atlas_set_size(SHADOW_SIZES[q], true)
	for node in tree.get_nodes_in_group(GROUP_LIGHT):
		var sun := node as DirectionalLight3D
		if sun == null:
			continue
		sun.shadow_enabled = q > 0
		sun.directional_shadow_mode = (DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if q >= 3
			else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS) as DirectionalLight3D.ShadowMode
		sun.directional_shadow_max_distance = float(gfx["shadow_distance"])
	for node in tree.get_nodes_in_group(GROUP_ENV):
		var we := node as WorldEnvironment
		if we == null or we.environment == null:
			continue
		var env := we.environment
		env.fog_enabled = bool(gfx["fog"])
		if not env.has_meta("gfx_glow_default"):
			env.set_meta("gfx_glow_default", env.glow_enabled)
		env.glow_enabled = bool(gfx["glow"]) and bool(env.get_meta("gfx_glow_default"))
		# Der DayNight-Zyklus pflegt seine Umgebung selbst (2 Hz, mit
		# Rausch-Offset) — dort nur Nebel/Glow anfassen.
		if not env.has_meta("gfx_dynamic"):
			apply_look(env, gfx)
	var player := tree.get_first_node_in_group("player") as PlayerController
	if player != null and player.get_camera() != null:
		player.get_camera().far = float(gfx["draw_distance"])
	Engine.max_fps = int(gfx["fps_cap"])
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if bool(gfx["vsync"])
		else DisplayServer.VSYNC_DISABLED)
