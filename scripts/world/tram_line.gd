class_name TramLine
extends Node3D
## ============================================================
## TramLine — BVG M10 Schleife: Schienen, Stationen, Tram (Phase 23)
## ------------------------------------------------------------
## Baut die Rechteck-Schleife (TramLib.CORNERS) als Schienen + 8
## Stations-Unterstände (2 gemergte Meshes, immer da). Streamt die
## Tram nur in Nähe (350/450 m). Die Tram fährt die Linie (KI),
## Spieler darf kapern. Eine Wahrheit in TramLib.
## ------------------------------------------------------------
## PERFORMANCE: 2 Surfaces Infrastruktur (~300 Tris), 1 Tram nur
## in Nähe. Streaming-Check 2 Hz, 1 Distanz-Rechnung zur Schleife.
## ============================================================

var _tram: SandboxTram = null
var _tram_s: float = 0.0
var _timer: float = 0.0
var _player: Node3D = null
var _canvas: CanvasLayer = null
var _label: Label = null


func _ready() -> void:
	add_to_group("tram_line")
	_player = get_tree().get_first_node_in_group("player") as Node3D
	_build_rails()
	_build_stations()
	_build_hud()


## Schienen: 2 dünne Stränge je Segment, EIN gemergtes Mesh.
func _build_rails() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in TramLib.CORNERS.size():
		var a := TramLib.CORNERS[i]
		var b := TramLib.CORNERS[(i + 1) % TramLib.CORNERS.size()]
		var dir := (b - a).normalized()
		var perp := Vector3(-dir.z, 0, dir.x) * TramLib.GAUGE
		var mid := (a + b) * 0.5
		var length := a.distance_to(b)
		var basis := Basis().looking_at(dir, Vector3.UP)
		for side in [-1.0, 1.0]:
			var sf := float(side)
			var center := mid + perp * sf + Vector3(0, 0.04, 0)
			# Schiene als lange dünne Box entlang der Segmentrichtung.
			var xf := Transform3D(basis, center)
			WorldStreamer._append_box(st, xf, Vector3(0.12, 0.08, length))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = MatLib.get_mat("gunmetal")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## 8 Stations-Unterstände (Bahnsteig + Dach + Pfosten), EIN Mesh.
func _build_stations() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for station in TramLib.STATIONS:
		var p := TramLib.pos_at(float(station["s"]))
		var dir := TramLib.dir_at(float(station["s"]))
		var perp := Vector3(-dir.z, 0, dir.x)
		var side := p + perp * 3.2     # Bahnsteig neben dem Gleis
		WorldStreamer._append_box(st, Transform3D(Basis(), side + Vector3(0, 0.15, 0)), Vector3(3.0, 0.3, 8.0))
		WorldStreamer._append_box(st, Transform3D(Basis(), side + Vector3(0, 2.6, 0)), Vector3(3.0, 0.12, 8.0))
		WorldStreamer._append_box(st, Transform3D(Basis(), side + Vector3(-1.3, 1.4, -3.5)), Vector3(0.15, 2.4, 0.15))
		WorldStreamer._append_box(st, Transform3D(Basis(), side + Vector3(-1.3, 1.4, 3.5)), Vector3(0.15, 2.4, 0.15))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = MatLib.get_mat("poi_yellow")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _build_hud() -> void:
	_canvas = CanvasLayer.new()
	_canvas.layer = 12
	add_child(_canvas)
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 16)
	_label.position = Vector2(20, 390)
	_label.visible = false
	_canvas.add_child(_label)


func _process(delta: float) -> void:
	_timer += delta
	if _timer >= 0.5:
		_timer = 0.0
		_stream()
	_update_hud()


## Tram nur in Nähe streamen (sie fährt weiter, auch wenn fern).
func _stream() -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	if _player == null:
		return
	var d := TramLib.distance_to_route(_player.global_position)
	if d <= TramLib.ACTIVE_DIST:
		if _tram == null or not is_instance_valid(_tram):
			_tram = SandboxTram.new()
			add_child(_tram)
			_tram.set_s(_tram_s)
	elif d > TramLib.DESPAWN_DIST:
		if _tram != null and is_instance_valid(_tram) and not _tram.is_driven():
			_tram_s = _tram.get_s()
			_tram.queue_free()
			_tram = null


func _update_hud() -> void:
	var should := _tram != null and is_instance_valid(_tram) and _tram.is_driven()
	if _label.visible != should:
		_label.visible = should
	if should:
		_label.text = "Tram M10 · %.0f km/h · nächste: %s" % [
			_tram.get_speed() * 3.6, _tram.get_next_station_name()]


# ------------------------------------------------------------
# Test-/Status-Getter
# ------------------------------------------------------------

func get_tram() -> SandboxTram:
	return _tram


func has_tram() -> bool:
	return _tram != null and is_instance_valid(_tram)


func force_spawn_tram(at_s: float) -> SandboxTram:
	if _tram != null and is_instance_valid(_tram):
		_tram.queue_free()
	_tram = SandboxTram.new()
	add_child(_tram)
	_tram.set_s(at_s)
	_tram_s = at_s
	return _tram
