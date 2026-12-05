class_name BerlinMapOverlay
extends CanvasLayer
## ============================================================
## BerlinMapOverlay — Schnellkarte (N) außerhalb des Pause-Menüs
## ------------------------------------------------------------
## GTA5-Karten-Overlay: Vollkarte mittig, Welt läuft weiter, Spieler
## und Waffen sind blockiert (Game.map_active). Dieselbe Karte wie
## im Pause-Tab — kein zweiter Karten-Code, keine Extra-Textur.
## ------------------------------------------------------------
## PERFORMANCE: Control.draw nur bei Öffnung/Hover. Kein Per-Frame-
## Redraw, kein Shader. Eine Control-Instanz, wiederverwendet.
## ============================================================

var _root: Control = null
var _map: BerlinFullMap = null
var _title: Label = null


func _ready() -> void:
	layer = 16
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.02, 0.04, 0.82)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	_map = BerlinFullMap.new()
	_map.set_anchors_preset(Control.PRESET_CENTER)
	_map.offset_left = -520.0
	_map.offset_right = 520.0
	_map.offset_top = -320.0
	_map.offset_bottom = 320.0
	_root.add_child(_map)
	_title = Label.new()
	_title.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_title.offset_top = -34.0
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 14)
	_title.add_theme_color_override("font_color", Color(0.75, 0.8, 0.88))
	_title.text = "N oder Esc: Karte schließen   •   Maus über Ort = Name"
	_root.add_child(_title)


func open() -> void:
	Game.map_active = true
	visible = true
	_map.refresh()


func close() -> void:
	Game.map_active = false
	visible = false


func is_open() -> bool:
	return Game.map_active


func get_map() -> BerlinFullMap:
	return _map


func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("full_map"):
		if is_open():
			close()
		elif not Game.paused and not Game.cutscene_active:
			open()
	elif is_open() and Input.is_action_just_pressed("ui_cancel"):
		close()
