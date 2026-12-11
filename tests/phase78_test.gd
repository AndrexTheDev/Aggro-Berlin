extends Node
## ============================================================
## Phase-78-Headless-Test: Grafik-Einstellungen + einheitlicher Farbfilter
## ------------------------------------------------------------
## Prüft: Standardwerte/Grenzen, 3 Presets, Anwendung auf Viewport,
## Sonne, Umgebungen, Kamera und Engine, Farbfilter (LUT, Grenzen,
## Rausch-Offset), einheitliche Abdeckung aller Umgebungen/Lichter,
## Overlay (Vignette, Filmkorn, Sichtfeld), Menü-Tab, Persistenz,
## NPC-Dichte, Grenzwerte, Takt (kein Rebuild im Leerlauf).
## Start: godot --headless --path . res://tests/phase78_test.tscn
## ============================================================

var _world: Node = null
var _player: PlayerController = null
var _menu: GraphicsMenu = null
var _dn: DayNight = null
var _failures: Array[String] = []
var _done: Dictionary = {}
var _steps: Array[Callable] = []
var _step: int = 0
var _wait_ms: int = 0
var _wait_frames: int = 0
var _ctrl_count: int = 0
## Jeder Check muss sich am Ende markieren — ein Laufzeitfehler bricht die
## Funktion vorher ab und würde sonst unbemerkt als "grün" durchgehen.
const CHECKS: Array[String] = [
	"setup", "defaults", "presets", "apply", "look", "unified", "overlay",
	"menu", "persist", "density", "bounds", "perf",
]


## Frischer Start: world.gd lädt beim Start user://save.bin — im CI liegt
## dort sonst der Stand eines früheren Tests desselben Jobs.
func _wipe_save() -> void:
	var d := DirAccess.open("user://")
	if d != null and d.file_exists(Game.SAVE_PATH.get_file()):
		d.remove(Game.SAVE_PATH.get_file())


func _ready() -> void:
	print("[P78] Lade Open World …")
	_wipe_save()
	_world = load("res://scenes/world/world.tscn").instantiate()
	add_child(_world)
	_steps = [
		_setup, _check_defaults, _check_presets, _check_apply, _check_look,
		_check_unified, _check_overlay_a, _check_overlay_b, _check_menu,
		_check_persist, _check_density, _check_bounds, _wait_perf, _check_perf,
		_finish,
	]
	# Mindestabstand zwischen zwei Schritten (ms) — der Test ist zeit-, nicht
	# frame-basiert, weil headless ohne VSync schneller als Echtzeit läuft.
	_wait_ms = 400


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P78] FAIL: ", msg)


func _ok(msg: String) -> void:
	print("[P78] ", msg)


func _mark(id: String) -> void:
	_done[id] = true


func _process(_delta: float) -> void:
	if _wait_frames > 0:
		_wait_frames -= 1
		return
	if Time.get_ticks_msec() < _wait_ms:
		return
	if _step >= _steps.size():
		return
	var fn := _steps[_step]
	_step += 1
	fn.call()


func _next(ms: int = 150) -> void:
	_wait_ms = Time.get_ticks_msec() + ms


func _frames(n: int) -> void:
	_wait_frames = n


func _near(a: float, b: float) -> bool:
	return absf(a - b) < 0.001


## Die vom DayNight-Zyklus gepflegte Welt-Umgebung.
func _world_env() -> Environment:
	for n in get_tree().get_nodes_in_group(GraphicsSettings.GROUP_ENV):
		var e: Environment = (n as WorldEnvironment).environment
		if e != null and e.has_meta("gfx_dynamic"):
			return e
	return null


func _gfx_is_default() -> bool:
	for key: String in GraphicsSettings.DEFAULTS:
		var a: Variant = Game.gfx.get(key)
		var b: Variant = GraphicsSettings.DEFAULTS[key]
		if typeof(a) == TYPE_FLOAT:
			if not _near(float(a), float(b)):
				return false
		elif a != b:
			return false
	return true


# ------------------------------------------------------------
# Setup + Standardwerte + Presets
# ------------------------------------------------------------

func _setup() -> void:
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	_menu = Game._gfx_menu
	_dn = get_tree().get_first_node_in_group("day_night") as DayNight
	if _player == null or _menu == null or _dn == null:
		_fail("Spieler/GraphicsMenu/DayNight fehlen (player=%s menu=%s dn=%s)" % [
			str(_player != null), str(_menu != null), str(_dn != null)])
		_finish()
		return
	Game.reset_gfx()
	_ok("Setup OK (Spieler, Grafik-Tab, DayNight gefunden)")
	_mark("setup")
	_next()


func _check_defaults() -> void:
	if not _gfx_is_default():
		_fail("Game.gfx entspricht nicht den Standardwerten: %s" % str(Game.gfx))
		return
	if GraphicsSettings.PRESET_NAMES.size() != 3:
		_fail("Es gibt nicht genau 3 Grafik-Presets (%d)" % GraphicsSettings.PRESET_NAMES.size())
		return
	var s := GraphicsSettings.sanitize({
		"resolution_scale": 9.0, "shadow_quality": 99, "msaa": -3, "fog": "x",
		"filter_strength": 5.0, "unknown_key": 1, "fov": 2,
	})
	if not _near(float(s["resolution_scale"]), 1.0) or int(s["shadow_quality"]) != 3 \
			or int(s["msaa"]) != 0 or not bool(s["fog"]) \
			or not _near(float(s["filter_strength"]), 1.0) or not _near(float(s["fov"]), 55.0):
		_fail("sanitize() klemmt falsch: %s" % str(s))
		return
	if s.has("unknown_key") or s.size() != GraphicsSettings.DEFAULTS.size():
		_fail("sanitize() behält unbekannte Schlüssel oder verliert welche")
		return
	var empty := GraphicsSettings.sanitize({})
	if empty != GraphicsSettings.sanitize(GraphicsSettings.DEFAULTS):
		_fail("sanitize({}) liefert nicht die Standardwerte")
		return
	_ok("Standardwerte + Grenzen OK (3 Presets, unbekannte Schlüssel verworfen, Typen geprüft)")
	_mark("defaults")
	_next()


func _check_presets() -> void:
	var prev: Dictionary = {}
	for i in GraphicsSettings.PRESET_NAMES.size():
		var p := GraphicsSettings.with_preset(Game.gfx, i)
		if p.size() != GraphicsSettings.DEFAULTS.size() or int(p["preset"]) != i:
			_fail("Preset %d unvollständig" % i)
			return
		if not prev.is_empty():
			for key: String in ["shadow_quality", "msaa", "draw_distance", "npc_density"]:
				if not (float(p[key]) > float(prev[key])):
					_fail("Preset-Staffelung falsch bei %s (Preset %d nicht > Vorgänger)" % [key, i])
					return
		prev = p
	Game.apply_gfx_preset(0)
	if int(Game.gfx["shadow_quality"]) != 1 or int(Game.gfx["preset"]) != 0:
		_fail("Preset Niedrig nicht übernommen")
		return
	Game.apply_gfx_preset(2)
	if int(Game.gfx["shadow_quality"]) != 3 or int(Game.gfx["preset"]) != 2:
		_fail("Preset Hoch nicht übernommen")
		return
	Game.reset_gfx()
	_ok("Presets OK (Niedrig < Mittel < Hoch bei Schatten, MSAA, Sichtweite, NPC-Dichte)")
	_mark("presets")
	_next()


# ------------------------------------------------------------
# Anwendung auf Viewport, Sonne, Kamera, Engine
# ------------------------------------------------------------

func _check_apply() -> void:
	var root := get_tree().root
	var sun := get_tree().get_first_node_in_group(GraphicsSettings.GROUP_LIGHT) as DirectionalLight3D
	var cam := _player.get_camera()
	if sun == null or cam == null:
		_fail("Sonne/Kamera nicht gefunden")
		return
	var want_msaa := [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X]
	# Niedrig = 2x, Mittel = 4x, Hoch = 8x (MSAA: aus, 2x, 4x).
	var want_aniso := [Viewport.ANISOTROPY_2X, Viewport.ANISOTROPY_4X, Viewport.ANISOTROPY_8X]
	for i in GraphicsSettings.PRESET_NAMES.size():
		Game.apply_gfx_preset(i)
		var p: Dictionary = GraphicsSettings.PRESETS[i]
		var q := int(p["shadow_quality"])
		var want_mode := DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if q >= 3 \
			else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		if not _near(root.scaling_3d_scale, float(p["resolution_scale"])) \
				or int(root.msaa_3d) != int(want_msaa[i]) \
				or int(root.anisotropic_filtering_level) != int(want_aniso[i]):
			_fail("Preset %d: Viewport nicht gesetzt (scale %.2f, msaa %d, aniso %d)" % [
				i, root.scaling_3d_scale, int(root.msaa_3d), int(root.anisotropic_filtering_level)])
			return
		if sun.shadow_enabled != (q > 0) or sun.directional_shadow_mode != want_mode \
				or not _near(sun.directional_shadow_max_distance, float(p["shadow_distance"])):
			_fail("Preset %d: Sonne falsch (an %s, mode %d, dist %.0f)" % [
				i, str(sun.shadow_enabled), int(sun.directional_shadow_mode),
				sun.directional_shadow_max_distance])
			return
		if not _near(cam.far, float(p["draw_distance"])) or Engine.max_fps != 60:
			_fail("Preset %d: Kamera/Engine falsch (far %.0f, fps %d)" % [i, cam.far, Engine.max_fps])
			return
	Game.set_gfx("shadow_quality", 0)
	if sun.shadow_enabled:
		_fail("Schatten lassen sich nicht abschalten")
		return
	Game.set_gfx("fps_cap", 0)
	if Engine.max_fps != 0:
		_fail("FPS-Limit 'unbegrenzt' nicht übernommen (%d)" % Engine.max_fps)
		return
	Game.set_gfx("vsync", false)
	Game.reset_gfx()
	if Engine.max_fps != 60 or not _near(root.scaling_3d_scale, 1.0) or not sun.shadow_enabled:
		_fail("Standardwerte nach reset_gfx() nicht wiederhergestellt")
		return
	_ok("Anwendung OK (3 Presets auf Viewport, Sonne, Kamera, Engine; Schatten aus; FPS unbegrenzt)")
	_mark("apply")
	_next()


# ------------------------------------------------------------
# Farbfilter
# ------------------------------------------------------------

func _check_look() -> void:
	var env := _world_env()
	if env == null:
		_fail("Welt-Umgebung nicht gefunden")
		return
	Game.reset_gfx()
	if not env.adjustment_enabled or not _near(env.adjustment_saturation, DayNight.BASE_SAT) \
			or not _near(env.adjustment_contrast, DayNight.BASE_CONTRAST) \
			or not _near(env.adjustment_brightness, 1.0):
		_fail("Standard-Look verändert die Basiswerte (sat %.3f, kon %.3f, hell %.3f)" % [
			env.adjustment_saturation, env.adjustment_contrast, env.adjustment_brightness])
		return
	var lut := env.adjustment_color_correction as Texture2D
	if lut == null or lut.get_width() != LookFilter.LUT_SIZE or lut.get_height() != 1:
		_fail("Farbtabelle fehlt oder hat falsche Größe")
		return
	# Kiez: kühle Schatten (blau > rot), warme Lichter (rot > blau).
	var sh := LookFilter.lut_pixel(0.1, 0)
	var hi := LookFilter.lut_pixel(0.9, 0)
	if not (sh.b > sh.r) or not (hi.r > hi.b):
		_fail("Farbstimmung 'Kiez' ohne kühle Schatten/warme Lichter (%.3f/%.3f, %.3f/%.3f)" % [
			sh.r, sh.b, hi.r, hi.b])
		return
	if not (LookFilter.lut_pixel(0.1, 1).b > sh.b):
		_fail("'Kino' ist nicht stärker als 'Kiez'")
		return
	for v: float in [0.0, 0.25, 0.5, 0.75, 1.0]:
		var n := LookFilter.lut_pixel(v, 3)
		var z := LookFilter.lut_pixel(v, 0, 0.0)
		if not _near(n.r, v) or not _near(n.g, v) or not _near(n.b, v) \
				or not _near(z.r, v) or not _near(z.g, v) or not _near(z.b, v):
			_fail("Neutral/Stärke 0 ist nicht identisch (v=%.2f)" % v)
			return
	for preset in LookFilter.PRESETS.size():
		for st: float in [0.0, 0.5, 1.0]:
			var sat := LookFilter.saturation(DayNight.BASE_SAT, preset, st)
			var con := LookFilter.contrast(DayNight.BASE_CONTRAST, preset, st)
			if sat > 1.1 or con > 1.2 or sat < 0.5 or con < 0.5:
				_fail("Farbfilter außerhalb der Grenzen (Preset %d, Stärke %.1f: %.3f/%.3f)" % [
					preset, st, sat, con])
				return
	if not (LookFilter.contrast(DayNight.BASE_CONTRAST, 1, 1.0) > DayNight.BASE_CONTRAST):
		_fail("'Kino' erhöht den Kontrast nicht")
		return
	if not (LookFilter.saturation(DayNight.BASE_SAT, 2, 1.0) < DayNight.BASE_SAT):
		_fail("'Retro' senkt die Sättigung nicht")
		return
	Game.set_gfx("filter_enabled", false)
	if env.adjustment_color_correction != null or not _near(env.adjustment_saturation, DayNight.BASE_SAT):
		_fail("Filter aus: Farbtabelle bleibt oder Basiswerte verändert")
		return
	Game.set_gfx("filter_enabled", true)
	Game.set_gfx("filter_strength", 0.0)
	if env.adjustment_color_correction == null or not _near(env.adjustment_saturation, DayNight.BASE_SAT):
		_fail("Stärke 0: Farbtabelle fehlt oder Basiswerte verändert")
		return
	Game.set_gfx("filter_strength", 1.0)
	# Rausch-Offset des DayNight-Zyklus (Phase 69) bleibt wirksam.
	_dn.fx_sat = 0.3
	_dn.refresh_look()
	if not _near(env.adjustment_saturation, DayNight.SAT_CAP):
		_fail("Rausch-Offset Sättigung greift nicht (%.4f)" % env.adjustment_saturation)
		return
	_dn.fx_sat = 0.0
	_dn.fx_contrast = 0.05
	_dn.refresh_look()
	if not _near(env.adjustment_contrast, DayNight.BASE_CONTRAST + 0.05):
		_fail("Rausch-Offset Kontrast greift nicht (%.4f)" % env.adjustment_contrast)
		return
	_dn.fx_contrast = 0.0
	_dn.refresh_look()
	Game.reset_gfx()
	_ok("Farbfilter OK (LUT 256x1, 4 Stimmungen, Grenzen, Rausch-Offset, aus/an, Stärke 0)")
	_mark("look")
	_next()


## Der Filter muss JEDE Umgebung und JEDES Licht der Szene erreichen.
func _check_unified() -> void:
	var envs := get_tree().root.find_children("*", "WorldEnvironment", true, false)
	var lights := get_tree().root.find_children("*", "DirectionalLight3D", true, false)
	if envs.is_empty() or lights.is_empty():
		_fail("Keine Umgebung/Lichter in der Szene")
		return
	var env_in := 0
	for n in envs:
		if not n.is_in_group(GraphicsSettings.GROUP_ENV):
			continue
		env_in += 1
		var e: Environment = (n as WorldEnvironment).environment
		if e == null or not e.adjustment_enabled or e.adjustment_color_correction == null:
			_fail("Umgebung %s ohne einheitlichen Farbfilter" % str(n.get_path()))
			return
	var light_in := 0
	for n in lights:
		if n.is_in_group(GraphicsSettings.GROUP_LIGHT):
			light_in += 1
	if env_in != envs.size() or light_in != lights.size():
		_fail("Nicht alle Umgebungen/Lichter angemeldet (%d/%d, %d/%d)" % [
			env_in, envs.size(), light_in, lights.size()])
		return
	# Filmkorn-Overlay
	Game.set_gfx("grain", 0.12)
	var gr := Game._grain_rect
	var gm := gr.material as ShaderMaterial if gr != null else null
	if gr == null or gm == null or not gr.visible \
			or not _near(float(gm.get_shader_parameter("grain")), 0.12):
		_fail("Filmkorn-Overlay reagiert nicht")
		return
	Game.set_gfx("grain", 0.0)
	if gr != null and gr.visible:
		_fail("Filmkorn-Overlay bleibt sichtbar")
		return
	_ok("Einheitlich OK (%d Umgebungen, %d Lichter; Filmkorn an/aus)" % [env_in, light_in])
	_mark("unified")
	_next()


func _check_overlay_a() -> void:
	Game.set_gfx("vignette", 0.5)
	Game.fx_vignette = 0.12   # Phase 69: Rausch addiert weiter
	Game.set_gfx("fov", 90.0)
	_frames(3)
	_next(50)


func _check_overlay_b() -> void:
	if Game._vignette_rect == null or not _near(Game._vignette_rect.modulate.a, 0.56):
		_fail("Vignette falsch (%.3f statt 0.56)" % (Game._vignette_rect.modulate.a if Game._vignette_rect != null else -1.0))
		return
	if not _near(Game.gfx_fov_offset(), 15.0):
		_fail("Sichtfeld-Offset falsch (%.1f statt 15)" % Game.gfx_fov_offset())
		return
	Game.fx_vignette = 0.0
	Game.reset_gfx()
	if not _near(Game.gfx_fov_offset(), 0.0):
		_fail("Sichtfeld-Offset nach Reset nicht 0")
		return
	_ok("Overlay OK (Vignette 0.5 x Rausch 1.12 = 0.56; Sichtfeld +15 Grad)")
	_mark("overlay")
	_frames(3)
	_next(50)


# ------------------------------------------------------------
# Menü + Persistenz + Dichte + Grenzen
# ------------------------------------------------------------

func _check_menu() -> void:
	for key: String in GraphicsSettings.DEFAULTS:
		if key != "preset" and not _menu.has_control(key):
			_fail("Menü ohne Bedienelement für '%s'" % key)
			return
	if _menu.preset_button_count() != 3:
		_fail("Menü ohne 3 Preset-Knöpfe")
		return
	if not _menu.follow_focus:
		_fail("Grafikmenü scrollt Controller-Fokus nicht in den sichtbaren Bereich")
		return
	var focused_sliders := 0
	for key: String in _menu.control_keys():
		var control := _menu._controls[key] as Control
		if control is HSlider:
			focused_sliders += 1
			if control.focus_mode != Control.FOCUS_ALL:
				_fail("Grafikregler '%s' ist nicht per Controller fokussierbar" % key)
				return
	if focused_sliders == 0:
		_fail("Grafikmenü enthält keine fokussierbaren Regler")
		return
	_menu.simulate("shadow_quality", 3)
	_menu.simulate("resolution_scale", 0.8)
	_menu.simulate("fog", false)
	_menu.simulate("filter_preset", 2)
	_menu.simulate("fps_cap", 3)
	_menu.simulate("grain", 0.1)
	if int(Game.gfx["shadow_quality"]) != 3 or not _near(float(Game.gfx["resolution_scale"]), 0.8) \
			or bool(Game.gfx["fog"]) or int(Game.gfx["filter_preset"]) != 2 \
			or int(Game.gfx["fps_cap"]) != 0 or not _near(float(Game.gfx["grain"]), 0.1):
		_fail("Menü-Änderungen landen nicht in Game.gfx: %s" % str(Game.gfx))
		return
	_menu.press_preset(0)
	if int(Game.gfx["preset"]) != 0 or int(Game.gfx["shadow_quality"]) != 1 \
			or int(Game.gfx["filter_preset"]) != 2:
		_fail("Preset-Knopf wirkt falsch (Preset %d, Schatten %d, Filter %d)" % [
			int(Game.gfx["preset"]), int(Game.gfx["shadow_quality"]), int(Game.gfx["filter_preset"])])
		return
	var s := _menu._controls["resolution_scale"] as HSlider
	if not _near(s.value, 75.0):
		_fail("Menü zeigt Preset-Werte nicht an (Slider %.1f statt 75)" % s.value)
		return
	Game.reset_gfx()
	_menu.refresh()
	_ok("Menü OK (%d Bedienelemente + 3 Presets; jede Änderung wirkt sofort)" % _menu.control_keys().size())
	_mark("menu")
	_next()


func _check_persist() -> void:
	var old_sens := Game.mouse_sensitivity
	var old_inv := Game.invert_y
	Game.set_gfx("shadow_quality", 3)
	var saved := Game.get_settings()
	if not saved.has("graphics") or int(saved["graphics"]["shadow_quality"]) != 3:
		_fail("get_settings() enthält den Grafik-Block nicht")
		return
	Game.reset_gfx()
	Game.apply_settings(saved)
	if int(Game.gfx["shadow_quality"]) != 3:
		_fail("Grafik-Block übersteht den Settings-Zyklus nicht")
		return
	# Alter Spielstand ohne Grafik-Block -> Standardwerte.
	Game.apply_settings({"mouse_sensitivity": 0.004, "invert_y": true})
	if not _gfx_is_default():
		_fail("Ohne Grafik-Block landen keine Standardwerte")
		return
	if not _near(Game.mouse_sensitivity, 0.004) or not Game.invert_y:
		_fail("Maus-Einstellungen durch Grafik-Block beschädigt")
		return
	Game.mouse_sensitivity = old_sens
	Game.invert_y = old_inv
	Game.reset_gfx()
	_ok("Persistenz OK (Grafik-Block im Spielstand, alte Spielstände bleiben kompatibel)")
	_mark("persist")
	_next()


func _check_density() -> void:
	Game.set_gfx("npc_density", 0.5)
	if not _near(Game.gfx_npc_density(), 0.5):
		_fail("NPC-Dichte nicht übernommen")
		return
	var half := LifeLib.civ_target(int(round(NpcPool.MAX_CIV * 0.5)), 12.0)
	var full := LifeLib.civ_target(NpcPool.MAX_CIV, 12.0)
	var cars_half := LifeLib.traffic_target(int(round(TrafficManager.MAX_TRAFFIC * 0.5)), 12.0)
	var cars_full := LifeLib.traffic_target(TrafficManager.MAX_TRAFFIC, 12.0)
	if not (half < full) or not (cars_half < cars_full):
		_fail("NPC-/Verkehrsdichte wirkt nicht (Passanten %d/%d, Autos %d/%d)" % [
			half, full, cars_half, cars_full])
		return
	Game.reset_gfx()
	_ok("Dichte OK (Passanten %d statt %d, Verkehr %d statt %d bei 50 %%)" % [half, full, cars_half, cars_full])
	_mark("density")
	_next()


func _check_bounds() -> void:
	for key: String in GraphicsSettings.LIMITS:
		var lo := float(GraphicsSettings.LIMITS[key][0])
		var hi := float(GraphicsSettings.LIMITS[key][1])
		Game.set_gfx(key, lo - 10.0)
		if not _near(float(Game.gfx[key]), lo):
			_fail("Untergrenze bei %s greift nicht (%.3f statt %.3f)" % [key, float(Game.gfx[key]), lo])
			return
		Game.set_gfx(key, hi + 10.0)
		if not _near(float(Game.gfx[key]), hi):
			_fail("Obergrenze bei %s greift nicht (%.3f statt %.3f)" % [key, float(Game.gfx[key]), hi])
			return
	Game.set_gfx("resolution_scale", 0.5)
	Game.set_gfx("draw_distance", 1000.0)
	if not _near(get_tree().root.scaling_3d_scale, 0.5) \
			or not _near(_player.get_camera().far, 1000.0):
		_fail("Extremwerte kommen nicht in der Engine an")
		return
	Game.set_gfx("fov", 200.0)
	if not _near(float(Game.gfx["fov"]), 100.0):
		_fail("Sichtfeld wird nicht geklemmt")
		return
	Game.reset_gfx()
	if not _gfx_is_default() or not _near(get_tree().root.scaling_3d_scale, 1.0) \
			or Engine.max_fps != 60 or not _near(_player.get_camera().far, 700.0):
		_fail("Nach Reset nicht wieder im Standard")
		return
	_ok("Grenzwerte OK (alle 8 stetigen Werte geklemmt; Engine folgt; Reset stellt wieder her)")
	_mark("bounds")
	_next()


# ------------------------------------------------------------
# Takt
# ------------------------------------------------------------

func _wait_perf() -> void:
	_ctrl_count = _menu.control_keys().size()
	_frames(90)
	_next(100)


func _check_perf() -> void:
	if _menu.control_keys().size() != _ctrl_count or not _gfx_is_default() \
			or Game._grain_rect.visible or Engine.max_fps != 60:
		_fail("Zustand verändert sich im Leerlauf (Bedienelemente %d -> %d)" % [
			_ctrl_count, _menu.control_keys().size()])
		return
	_ok("Takt OK (Menü und Einstellungen im Leerlauf unverändert)")
	_mark("perf")
	_next()


func _finish() -> void:
	var missing: Array[String] = []
	for id in CHECKS:
		if not _done.has(id):
			missing.append(id)
	if not missing.is_empty():
		_fail("Checks nicht abgeschlossen (Laufzeitfehler?): %s" % ", ".join(missing))
	# Standard wiederherstellen, damit spätere Tests im selben Job sauber starten.
	if _dn != null:
		_dn.fx_sat = 0.0
		_dn.fx_contrast = 0.0
	Game.fx_vignette = 0.0
	Game.reset_gfx()
	_wipe_save()
	if _failures.is_empty():
		print("[P78] PASS — alle Checks grün (Standardwerte, Presets, Anwendung, Farbfilter, Einheitlichkeit, Overlay, Menü, Persistenz, Dichte, Grenzen, Takt)")
		get_tree().quit(0)
	else:
		print("[P78] FAIL — %d Fehler" % _failures.size())
		get_tree().quit(1)
