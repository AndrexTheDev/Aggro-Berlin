class_name GraphicsMenu
extends ScrollContainer
## ============================================================
## GraphicsMenu — Grafik-Einstellungen im Pausenmenü (Phase 78)
## ------------------------------------------------------------
## Drei Presets (Niedrig/Mittel/Hoch), Einzelwerte für Bild und
## Leistung sowie der einheitliche Farbfilter (LookFilter). Jede
## Änderung geht über Game.set_gfx()/apply_gfx_preset() und wirkt
## sofort; die Werte landen im Spielstand.
## ============================================================

const SHADOW_LABELS: Array[String] = ["Aus", "Niedrig", "Mittel", "Hoch"]
const MSAA_LABELS: Array[String] = ["Aus", "2x", "4x", "8x"]
const ANISO_LABELS: Array[String] = ["Aus", "2x", "4x", "8x"]
const FPS_LABELS: Array[String] = ["30", "60", "120", "Unbegrenzt"]
const FPS_VALUES: Array[int] = [30, 60, 120, 0]

var _controls: Dictionary = {}       # key -> Control
var _refreshers: Dictionary = {}     # key -> Callable
var _percent: Dictionary = {}        # key -> true (Slider zeigt Prozent)
var _preset_buttons: Array[Button] = []
var _updating: bool = false


func _ready() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	follow_focus = true
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 6)
	add_child(box)

	box.add_child(_header("Preset"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	var group := ButtonGroup.new()
	for i in GraphicsSettings.PRESET_NAMES.size():
		var b := Button.new()
		b.text = GraphicsSettings.PRESET_NAMES[i]
		b.toggle_mode = true
		b.button_group = group
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_on_preset.bind(i))
		row.add_child(b)
		_preset_buttons.append(b)

	box.add_child(_header("Bild"))
	_slider(box, "resolution_scale", "Renderauflösung", 0.5, 1.0, 0.05, true)
	_option(box, "shadow_quality", "Schatten", SHADOW_LABELS, [])
	_slider(box, "shadow_distance", "Schatten-Distanz (m)", 40.0, 250.0, 10.0, false)
	_option(box, "msaa", "Kantenglättung", MSAA_LABELS, [])
	_option(box, "anisotropic", "Texturschärfe", ANISO_LABELS, [])
	_slider(box, "draw_distance", "Sichtweite (m)", 300.0, 1000.0, 25.0, false)
	_check(box, "fog", "Nebel")
	_check(box, "glow", "Glow (Safehouse)")
	_slider(box, "fov", "Sichtfeld (Grad)", 55.0, 100.0, 1.0, false)
	_slider(box, "npc_density", "NPC-Dichte", 0.5, 1.5, 0.05, true)
	_option(box, "fps_cap", "FPS-Limit", FPS_LABELS, FPS_VALUES)
	_check(box, "vsync", "VSync")

	box.add_child(_header("Farbfilter (einheitlicher Look)"))
	_check(box, "filter_enabled", "Filter aktiv")
	_option(box, "filter_preset", "Farbstimmung", LookFilter.PRESET_NAMES, [])
	_slider(box, "filter_strength", "Filter-Stärke", 0.0, 1.0, 0.05, true)
	_slider(box, "vignette", "Vignette", 0.0, 1.5, 0.05, true)
	_slider(box, "grain", "Filmkorn", 0.0, 0.3, 0.01, true)

	var reset := Button.new()
	reset.text = "Standard wiederherstellen"
	reset.pressed.connect(func() -> void:
		Game.reset_gfx()
		refresh())
	box.add_child(reset)
	refresh()


func _header(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", Color(0.95, 0.8, 0.35))
	l.add_theme_font_size_override("font_size", 15)
	return l


func _row(parent: Control, label: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var l := Label.new()
	l.text = label
	l.custom_minimum_size = Vector2(170, 0)
	row.add_child(l)
	parent.add_child(row)
	return row


func _slider(parent: Control, key: String, label: String, lo: float, hi: float,
		step: float, percent: bool) -> void:
	var row := _row(parent, label)
	var s := HSlider.new()
	s.focus_mode = Control.FOCUS_ALL
	var k := 100.0 if percent else 1.0
	s.min_value = lo * k
	s.max_value = hi * k
	s.step = step * k
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var val := Label.new()
	val.custom_minimum_size = Vector2(64, 0)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(s)
	row.add_child(val)
	if percent:
		_percent[key] = true
	s.value_changed.connect(func(v: float) -> void:
		if _updating:
			return
		var real := v / k
		Game.set_gfx(key, real)
		val.text = _fmt(key, real))
	_controls[key] = s
	_refreshers[key] = func() -> void:
		var real := float(Game.gfx[key])
		s.set_value_no_signal(real * k)
		val.text = _fmt(key, real)


func _option(parent: Control, key: String, label: String, labels: Array[String],
		values: Array) -> void:
	var row := _row(parent, label)
	var o := OptionButton.new()
	o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for i in labels.size():
		o.add_item(labels[i], i)
	row.add_child(o)
	o.item_selected.connect(func(idx: int) -> void:
		if _updating:
			return
		Game.set_gfx(key, values[idx] if not values.is_empty() else idx))
	_controls[key] = o
	_refreshers[key] = func() -> void:
		var cur: Variant = Game.gfx[key]
		var idx := values.find(cur) if not values.is_empty() else int(cur)
		o.select(clampi(idx, 0, labels.size() - 1))


func _check(parent: Control, key: String, label: String) -> void:
	var c := CheckBox.new()
	c.text = label
	c.toggled.connect(func(on: bool) -> void:
		if _updating:
			return
		Game.set_gfx(key, on))
	parent.add_child(c)
	_controls[key] = c
	_refreshers[key] = func() -> void:
		c.set_pressed_no_signal(bool(Game.gfx[key]))


func _fmt(key: String, v: float) -> String:
	if _percent.has(key):
		return "%d %%" % int(round(v * 100.0))
	if key == "fov":
		return "%d°" % int(round(v))
	return "%d" % int(round(v))


func _on_preset(idx: int) -> void:
	if _updating:
		return
	Game.apply_gfx_preset(idx)
	refresh()


## Alle Bedienelemente aus Game.gfx neu setzen (beim Öffnen des Menüs).
func refresh() -> void:
	_updating = true
	for key: String in _refreshers:
		(_refreshers[key] as Callable).call()
	var p := int(Game.gfx["preset"])
	for i in _preset_buttons.size():
		_preset_buttons[i].set_pressed_no_signal(i == p)
	_updating = false


# ------------------------------------------------------------
# Test-API
# ------------------------------------------------------------

func has_control(key: String) -> bool:
	return _controls.has(key)


func control_keys() -> Array:
	return _controls.keys()


func preset_button_count() -> int:
	return _preset_buttons.size()


## Bedienelement wie durch einen Klick verstellen (löst die Signale aus).
func simulate(key: String, value: Variant) -> void:
	var c: Control = _controls.get(key)
	if c is HSlider:
		(c as HSlider).value = float(value) * (100.0 if _percent.has(key) else 1.0)
	elif c is OptionButton:
		var idx := int(value)
		(c as OptionButton).select(idx)
		(c as OptionButton).emit_signal("item_selected", idx)
	elif c is CheckBox:
		(c as CheckBox).button_pressed = bool(value)


func press_preset(idx: int) -> void:
	_preset_buttons[idx].emit_signal("pressed")
