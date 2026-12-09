class_name SpeechBubbleController
extends Node
## ============================================================
## SpeechBubbleController — Gepoolte 3D→Screen-Sprechblasen.
## ------------------------------------------------------------
## Bindet Blasen an sprechende Node3D (anchor = global_position +
## ANCHOR_OFFSET), projiziert in den Screen-Raum, clampt an den
## Bildschirmrand, blendet bei Distanz/Kamera-Rückseite aus und
## schiebt überlappende Blasen auseinander (sortiert nach Y).
## ------------------------------------------------------------
## Object Pooling: MAX_BUBBLES vorbereitete Controls; acquire()
## recyclet versteckte, nie queue_free im Verkehr; _process() ist
## no-op, sobald keine Blase aktiv ist (kein Dauer-Polling).
## ============================================================

const BUBBLE_SCENE := "res://scenes/ui/speech_bubble_3d.tscn"
const MAX_BUBBLES := 6
const ANCHOR_OFFSET := Vector3(0.0, 2.2, 0.0)
const FAR_DISTANCE := 60.0          # darüber: komplett ausblenden
const NEAR_FADE := 22.0             # ab hier lineare Alpha-Abnahme bis FAR
const EDGE_MARGIN := 8.0
const STACK_GAP := 6.0
const FADE_IN_S := 0.12
const FADE_OUT_S := 0.18

var _layer: CanvasLayer = null
var _pool: Array[Control] = []
var _active: Array[Dictionary] = []   # {id, speaker, node, tag, text, time_left, fade}
var _scene: PackedScene = null
var _next_id: int = 1


func _ready() -> void:
	_layer = CanvasLayer.new()
	_layer.name = "SpeechBubbleLayer"
	_layer.layer = 9   # über 3D, unter HUD (10) und Menüs (20)
	add_child(_layer)


## Blase für einen Sprecher anfordern. Gibt die Blasen-ID zurück
## (≥ 0) oder -1 bei ungültigem Sprecher. Bei vollem Pool wird die
## weitausliegendste aktive Blase freigegeben (relevanteste gewinnt).
func acquire(speaker: Node3D, tag: String, text: String, meaning: String, accent: Color, duration: float) -> int:
	if speaker == null or not is_instance_valid(speaker):
		return -1
	if _active.size() >= MAX_BUBBLES:
		var farthest := _farthest_active_index()
		_release_index(farthest)
	var bubble := _obtain_bubble()
	var tag_lbl := bubble.get_node("VBox/Tag") as Label
	var text_lbl := bubble.get_node("VBox/Text") as Label
	var meaning_lbl := bubble.get_node("VBox/Meaning") as Label
	tag_lbl.text = tag
	tag_lbl.add_theme_color_override("font_color", accent)
	text_lbl.text = text
	meaning_lbl.text = "SINNGEMÄSS · %s" % meaning
	meaning_lbl.visible = not meaning.strip_edges().is_empty()
	# Rahmen der Stimmung färben (geteilte StyleBox duplizieren).
	var panel_style := bubble.get_theme_stylebox("panel")
	if panel_style is StyleBoxFlat:
		var sb := (panel_style as StyleBoxFlat).duplicate() as StyleBoxFlat
		sb.border_color = accent
		bubble.add_theme_stylebox_override("panel", sb)
	bubble.visible = true
	bubble.modulate.a = 0.0
	var id := _next_id
	_next_id += 1
	_active.append({
		"id": id,
		"speaker": speaker,
		"node": bubble,
		"text": text,
		"meaning": meaning,
		"time_left": maxf(duration, 0.4),
		"fade": 0.0,
	})
	return id


## Blasen eines Sprechers freigeben (Abbruch/Wechsel/Despawn).
## Der Sprecher darf schon freigegeben sein (Variant statt Node3D: ein Cast
## auf ein freigegebenes Objekt bricht die aufrufende Funktion ab).
func release_speaker(speaker: Variant) -> void:
	if not is_instance_valid(speaker):
		return
	for i in range(_active.size() - 1, -1, -1):
		if _active[i].get("speaker") == speaker:
			_release_index(i)


func release_id(id: int) -> void:
	for i in range(_active.size() - 1, -1, -1):
		if int(_active[i].get("id", -1)) == id:
			_release_index(i)


func release_all() -> void:
	for i in range(_active.size() - 1, -1, -1):
		_release_index(i)


func get_active_count() -> int:
	return _active.size()


## Für Tests/Diagnose: Text der aktiven Blase eines Sprechers (oder "").
func bubble_text_for(speaker: Variant) -> String:
	if not is_instance_valid(speaker):
		return ""
	for entry in _active:
		if entry.get("speaker") == speaker:
			return str(entry.get("text", ""))
	return ""


func bubble_meaning_for(speaker: Variant) -> String:
	if not is_instance_valid(speaker):
		return ""
	for entry in _active:
		if entry.get("speaker") == speaker:
			return str(entry.get("meaning", ""))
	return ""


func bubble_node_for(speaker: Variant) -> Control:
	if not is_instance_valid(speaker):
		return null
	for entry in _active:
		if entry.get("speaker") == speaker:
			var raw: Variant = entry.get("node")
			if is_instance_valid(raw):
				return raw as Control
	return null


func _process(delta: float) -> void:
	if _active.is_empty():
		return
	var cam := get_viewport().get_camera_3d()
	var viewport_size := get_viewport().get_visible_rect().size
	# Distanz-Alpha + Projektion + Lebenszeit.
	for i in range(_active.size() - 1, -1, -1):
		var entry := _active[i]
		# Erst Gültigkeit prüfen, dann casten: ein Cast auf ein freigegebenes
		# Objekt bricht die ganze Funktion ab (die Blase bliebe sonst hängen).
		var raw_speaker: Variant = entry.get("speaker")
		if not is_instance_valid(raw_speaker):
			_release_index(i)
			continue
		var speaker := raw_speaker as Node3D
		if speaker == null or not speaker.is_inside_tree():
			_release_index(i)
			continue
		var raw_bubble: Variant = entry.get("node")
		if not is_instance_valid(raw_bubble):
			_release_index(i)
			continue
		var bubble := raw_bubble as Control
		var anchor := speaker.global_position + ANCHOR_OFFSET
		var screen := Vector2(-1.0, -1.0)
		var dist := 0.0
		var behind := false
		if cam != null:
			behind = cam.is_position_behind(anchor)
			dist = anchor.distance_to(cam.global_position)
			if not behind:
				screen = cam.unproject_position(anchor)
		# Lebenszeit ticken + Blende berechnen.
		var t_left := float(entry.get("time_left", 0.0)) - delta
		entry["time_left"] = t_left
		var fade := float(entry.get("fade", 0.0))
		var target_alpha := 1.0
		if cam != null and behind:
			target_alpha = 0.0
		elif dist > NEAR_FADE:
			target_alpha = clampf(1.0 - (dist - NEAR_FADE) / (FAR_DISTANCE - NEAR_FADE), 0.0, 1.0)
		if t_left <= FADE_OUT_S:
			target_alpha = minf(target_alpha, clampf(t_left / FADE_OUT_S, 0.0, 1.0))
		var fade_speed := (1.0 / FADE_IN_S) if target_alpha > fade else (1.0 / FADE_OUT_S)
		fade = move_toward(fade, target_alpha, fade_speed * delta)
		entry["fade"] = fade
		bubble.modulate.a = fade
		# Position (hinter Kamera oder zu weit weg → verstecken).
		if cam != null and (screen.x < 0.0 or dist > FAR_DISTANCE):
			bubble.visible = false
		else:
			if cam != null:
				var size := bubble.get_combined_minimum_size()
				var pos := screen - Vector2(size.x * 0.5, size.y + 14.0)
				pos.x = clampf(pos.x, EDGE_MARGIN,
					maxf(viewport_size.x - size.x - EDGE_MARGIN, EDGE_MARGIN))
				pos.y = clampf(pos.y, EDGE_MARGIN,
					maxf(viewport_size.y - size.y - EDGE_MARGIN, EDGE_MARGIN))
				bubble.position = pos
			bubble.visible = fade > 0.02
		_active[i] = entry
	# Lebenszeit abgelaufen → freigeben.
	for i in range(_active.size() - 1, -1, -1):
		if float(_active[i].get("time_left", 0.0)) <= -FADE_OUT_S:
			_release_index(i)
	_separate_overlaps(viewport_size)


## Überlappende Blasen vertikal auseinanderschieben (6² Vergleiche).
func _separate_overlaps(viewport_size: Vector2) -> void:
	var items: Array = []
	for entry in _active:
		var raw: Variant = entry.get("node")
		if not is_instance_valid(raw):
			continue
		var b := raw as Control
		if b != null and b.visible:
			items.append(b)
	if items.size() < 2:
		return
	items.sort_custom(func(a: Control, b: Control) -> bool: return a.position.y < b.position.y)
	for i in range(1, items.size()):
		var prev: Control = items[i - 1]
		var cur: Control = items[i]
		var min_y := prev.position.y + prev.size.y + STACK_GAP
		if cur.position.y < min_y:
			var new_y := minf(min_y, maxf(viewport_size.y - cur.size.y - EDGE_MARGIN, EDGE_MARGIN))
			cur.position.y = new_y


## ------------------------------------------------------------
## Pooling / Inhalt
## ------------------------------------------------------------

func _obtain_bubble() -> Control:
	for i in range(_pool.size() - 1, -1, -1):
		var b := _pool[i]
		_pool.remove_at(i)
		return b
	if _scene == null:
		_scene = load(BUBBLE_SCENE) as PackedScene
	var created := _scene.instantiate() as Control
	_layer.add_child(created)
	return created


func _release_index(index: int) -> void:
	if index < 0 or index >= _active.size():
		return
	var entry := _active[index]
	var raw: Variant = entry.get("node")
	if is_instance_valid(raw):
		var bubble := raw as Control
		if bubble != null:
			bubble.visible = false
			bubble.modulate.a = 0.0
			_pool.append(bubble)
	_active.remove_at(index)


func _farthest_active_index() -> int:
	var cam := get_viewport().get_camera_3d()
	var ref := Vector3.ZERO
	if cam != null:
		ref = cam.global_position
	var best := 0
	var best_d := -1.0
	for i in _active.size():
		var raw: Variant = _active[i].get("speaker")
		if not is_instance_valid(raw):
			return i
		var speaker := raw as Node3D
		if speaker == null or not speaker.is_inside_tree():
			return i
		var d := speaker.global_position.distance_to(ref)
		if d > best_d:
			best_d = d
			best = i
	return best
