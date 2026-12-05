class_name ProfileSystem
extends Node
## ============================================================
## ProfileSystem — Criminal-Profile-HUD (Phase 29)
## ------------------------------------------------------------
## GTA VI (GTA Wiki [3]): Profil-Stufe persistent anzeigen. Berlin:
## HUD-Slot 660, zeigt die Stufe (ab Hardened), färbt nach Gewalt.
## Reagiert auf Game.profile_changed (kein Dauer-Polling).
## PERFORMANCE: 1 Node + CanvasLayer + Label, Update nur bei Signal.
## ============================================================

var _canvas: CanvasLayer = null
var _label: Label = null
var _probation_label: Label = null   # Phase 30: Bewährungs-HUD (Slot 690)
var _probation_timer: float = 0.0


func _ready() -> void:
	add_to_group("profile_system")
	Game.profile_changed.connect(_on_profile_changed)
	Game.probation_changed.connect(_on_probation_changed)
	_build_hud()
	_refresh()
	_refresh_probation()


func _build_hud() -> void:
	_canvas = CanvasLayer.new()
	_canvas.layer = 12
	add_child(_canvas)
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 16)
	_label.position = Vector2(20, 660)
	_canvas.add_child(_label)
	# Phase 30: Bewährungs-Zeile (Slot 690), nur bei aktiver Bewährung.
	_probation_label = Label.new()
	_probation_label.add_theme_font_size_override("font_size", 16)
	_probation_label.position = Vector2(20, 690)
	_probation_label.add_theme_color_override("font_color", Color(0.55, 0.8, 1.0))
	_probation_label.visible = false
	_canvas.add_child(_probation_label)


func _on_profile_changed(_tier: int) -> void:
	_refresh()


func _on_probation_changed(_active: bool) -> void:
	_refresh_probation()


## Phase 30: Bewährungs-HUD — Tick nur bei aktiver Bewährung (gedrosselt).
func _physics_process(delta: float) -> void:
	if not Game.probation_active:
		return
	_probation_timer += delta
	if _probation_timer < 0.25:
		return
	_probation_timer = 0.0
	_refresh_probation()


func _refresh_probation() -> void:
	_probation_label.visible = Game.probation_active
	if Game.probation_active:
		_probation_label.text = ProbationLib.hud_text(Game.probation_remaining)


func _refresh() -> void:
	var tier := Game.profile_tier()
	# Professional = unauffällig (aus), ab Hardened sichtbar.
	_label.visible = tier >= ProfileLib.Tier.HARDENED
	_label.text = "Criminal-Profile: %s" % ProfileLib.tier_name(tier)
	_label.add_theme_color_override("font_color", _tier_color(tier))


func _tier_color(tier: int) -> Color:
	match tier:
		ProfileLib.Tier.HARDENED: return Color(0.95, 0.8, 0.3)
		ProfileLib.Tier.VIOLENT: return Color(0.95, 0.5, 0.2)
		ProfileLib.Tier.PSYCHO: return Color(0.9, 0.2, 0.2)
		ProfileLib.Tier.IRREDEEMABLE: return Color(0.6, 0.1, 0.15)
	return Color(0.5, 0.9, 0.6)


func get_label() -> Label:
	return _label


func get_probation_label() -> Label:
	return _probation_label
