extends Node
## ============================================================
## Phase-45-Headless-Test: HL2-Grafikpaket (Render-Pipeline)
##  (A) Projekteinstellungen: MSAA 2x, Aniso 4x, Debanding
##      (iGPU-sicher, gl_compatibility).
##  (B) Outdoor-Environment: Filmic-Tonemap, HDR-Glow NUR für
##      Lampen (Threshold >= 1.0), Distanz-Fog, HL2-Industrie-Ton
##      (Adjustment), KEIN SSAO/SSR/SDFGI/volumetrischer Fog.
##  (C) Kino-Vignette: Laufzeit-Textur, CanvasLayer 9 (unter dem HUD).
##  (D) Systeme intakt: Spieler, MatLib, WorldStreamer.
## Start: godot --headless --path . res://tests/phase45_test.tscn
## ============================================================

var _frames: int = 0
var _world: Node = null
var _failures: Array[String] = []


func _ready() -> void:
	print("[P45] Lade Open World …")
	_world = load("res://scenes/world/world.tscn").instantiate()
	add_child(_world)


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P45] FAIL: ", msg)


func _ok(msg: String) -> void:
	print("[P45] ", msg)


func _process(_delta: float) -> void:
	_frames += 1
	match _frames:
		20: _setup()
		30: _check_project_settings()
		40: _check_environment()
		50: _check_vignette()
		60: _check_systems()
		70: _finish()


func _setup() -> void:
	if get_tree().get_first_node_in_group("player") == null:
		_fail("Spieler fehlt")
		return
	_ok("Welt bereit")


## (A) Projekteinstellungen.
func _check_project_settings() -> void:
	var msaa: int = int(ProjectSettings.get_setting("rendering/anti_aliasing/quality/msaa_3d"))
	if msaa < 1:
		_fail("MSAA 3D nicht aktiv (%d)" % msaa)
		return
	var aniso_setting := "rendering/textures/default_filters/anisotropic_filtering_level"
	# Godot 4: Enum-Stufe (0 aus, 1 = 2x, 2 = 4x, 3 = 8x, 4 = 16x) — 4x ist Stufe 2.
	var aniso: int = int(ProjectSettings.get_setting(aniso_setting))
	if aniso != 2:
		_fail("Aniso-Filtering nicht 4x (Stufe %d)" % aniso)
		return
	if not bool(ProjectSettings.get_setting("rendering/anti_aliasing/quality/use_debanding")):
		_fail("Debanding aus — Farbstreifen im Himmel")
		return
	_ok("Projekteinstellungen OK (MSAA 2x, Aniso 4x, Debanding an)")


## (B) Outdoor-Environment (vom SafehouseBuilder erzeugt, DayNight-aktiv).
func _check_environment() -> void:
	var env: Environment = null
	var we := _world.find_children("*", "WorldEnvironment", true, false)
	if not we.is_empty():
		env = we[0].environment
	if env == null:
		_fail("Environment fehlt")
		return
	_check_env_tonemap_glow(env)
	_check_env_atmosphere(env)
	_check_igpu_law(env)


func _check_env_tonemap_glow(env: Environment) -> void:
	if env.tonemap_mode != Environment.TONE_MAPPER_FILMIC:
		_fail("Tonemap nicht Filmic (%d)" % env.tonemap_mode)
	if not env.glow_enabled:
		_fail("HDR-Glow für Lampen aus")
		return
	if env.glow_hdr_threshold < 1.0 or env.glow_intensity > 0.3:
		_fail("Glow nicht sparsam (threshold %.2f, intensity %.2f)"
			% [env.glow_hdr_threshold, env.glow_intensity])


func _check_env_atmosphere(env: Environment) -> void:
	if not env.fog_enabled or env.fog_density < 0.004:
		_fail("Distanz-Fog fehlt/zu dünn (%.4f)" % env.fog_density)
	if not env.adjustment_enabled:
		_fail("HL2-Industrie-Ton (Adjustment) fehlt")
	if env.adjustment_contrast > 1.2 or env.adjustment_saturation > 1.1:
		_fail("Adjustment zu hart (kontrast %.2f, sat %.2f)"
			% [env.adjustment_contrast, env.adjustment_saturation])


func _check_igpu_law(env: Environment) -> void:
	if env.ssao_enabled or env.ssr_enabled or env.sdfgi_enabled:
		_fail("iGPU-Gesetz verletzt (SSAO/SSR/SDFGI)")
	if env.volumetric_fog_enabled:
		_fail("iGPU-Gesetz verletzt (volumetrischer Fog)")
	if not env.ssao_enabled and not env.ssr_enabled and not env.sdfgi_enabled \
			and not env.volumetric_fog_enabled:
		_ok("Environment OK (Filmic, sparsames HDR-Glow, Fog, Industrie-Ton, iGPU intakt)")


## (C) Kino-Vignette (unter dem HUD, 1 2D-Draw-Call).
func _check_vignette() -> void:
	var game := get_node_or_null("/root/Game")
	if game == null:
		_fail("Game-Autoload fehlt")
		return
	var vig := game.get_node_or_null("VignetteLayer") as CanvasLayer
	if vig == null:
		_fail("VignetteLayer fehlt")
		return
	if vig.layer != 9:
		_fail("Vignette-Layer nicht unter dem HUD (9, war %d)" % vig.layer)
		return
	_ok("Vignette OK (Layer 9, unter dem HUD)")


## (D) Systeme intakt.
func _check_systems() -> void:
	if get_node_or_null("/root/MatLib") == null:
		_fail("MatLib fehlt")
		return
	var streamer := _world.get_node_or_null("WorldStreamer")
	if streamer == null or not streamer.has_method("get_active_count"):
		_fail("WorldStreamer nicht in World-Szene (Knoten umbenannt?)")
		return
	_ok("Systeme OK (MatLib + WorldStreamer)")


func _finish() -> void:
	if _failures.is_empty():
		print("[P45] PASS — HL2-Grafikpaket (Pipeline, Glow, Vignette, iGPU intakt)")
		get_tree().quit(0)
	else:
		print("[P45] FAIL — %d Fehler" % _failures.size())
		get_tree().quit(1)
