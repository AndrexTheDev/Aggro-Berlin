extends Node
## ============================================================
## VoiceManager — Zentrale Simlinerisch-Stimmen-API (Autoload)
## ------------------------------------------------------------
## Einzige Anlaufstelle für NPCs, Fahrzeuge, Bahnhöfe, Spätis und
## Gameplay-Events. Minimal-API (eine Zeile pro Äußerung):
##   VoiceManager.say_npc(self, "spaeti_besitzer", "spaeti", "entspannt")
##   VoiceManager.broadcast_radio("police", "traffic", "", 0)
##   VoiceManager.announce_transit("Kotti", "M10")
## ------------------------------------------------------------
## Hör-/Sichtweiten-Budget (Anti-Audio-Brei):
##   * MAX_ACTIVE_VOICES (6) gleichzeitige NPC-Stimmen;
##   * MAX_VOICE_DISTANCE (40 m) zur Kamera — darüber: still;
##   * MAX_BUBBLES (6) Sprechblasen (SpeechBubbleController, Pooling);
##   * bei vollem Voice-Budget verliert die ÄLTESTE Stimme.
## Kurz-HUD (dezente Funk-/Radio-Zeilen für Simlish + Bedeutung): eigene
## CanvasLayer, nur während/kurz nach Durchsagen sichtbar.
## ============================================================

signal voice_started(speaker: Node3D, utterance_id: int, text: String)
signal voice_finished(speaker: Node3D, utterance_id: int)

const MAX_ACTIVE_VOICES := 6
const MAX_VOICE_DISTANCE := 40.0
const BUBBLE_EXTRA_S := 0.45   # Blase lebt etwas länger als der Ton

var _next_utterance_id := 1
var _auto_seed_counter := 0
var _active: Array = []   # {id, speaker, player, time_left}
var _bubbles: SpeechBubbleController = null
var _radio: RadioCommsSystem = null
var _hud_layer: CanvasLayer = null
var _hud_label: Label = null
var _hud_meaning_label: Label = null
var _hud_timer := 0.0
var _hud_channel := ""
var _ui_voice: Dictionary = {}   # {id, player} — nicht-räumliche Stimme (Cutscene/Telefon)
var _npc_voice_volume: float = 1.0
var _subtitles_enabled: bool = true


func _ready() -> void:
	_bubbles = SpeechBubbleController.new()
	_bubbles.name = "SpeechBubbleController"
	add_child(_bubbles)
	_radio = RadioCommsSystem.new()
	_radio.name = "RadioCommsSystem"
	add_child(_radio)
	_radio.broadcast_started.connect(_on_broadcast_started)
	_radio.broadcast_finished.connect(_on_broadcast_finished)
	_build_hud()
	_npc_voice_volume = float(Game.npc_voice_volume)
	_subtitles_enabled = bool(Game.gesture_subtitles_enabled)


## ------------------------------------------------------------
## Öffentliche API
## ------------------------------------------------------------

## Lässt einen NPC eine Berliner Sim-Äußerung samt Sprechblase
## ausgeben. Gibt eine utterance_id ≥ 0 zurück, oder -1 wenn der
## Sprecher ungültig / zu weit weg ist. voice_seed = 0 → Auto-Seed
## (deterministisch pro Aufruf-Reihenfolge). custom_text != "" steuert die
## Wortzahl der Simlish-Äußerung und wird separat als Klartext-Bedeutung gezeigt.
func say_npc(speaker_node: Node3D, archetype: String = "kiez_passant",
		context: String = "idle", mood: String = "neutral",
		voice_seed: int = 0, custom_text: String = "", subtitle_meaning: String = "") -> int:
	if speaker_node == null or not is_instance_valid(speaker_node):
		return -1
	if not _within_voice_range(speaker_node.global_position):
		return -1
	stop_speaking(speaker_node)
	# Anti-Audio-Brei: volles Budget → älteste Stimme verliert (barge-in).
	if _active.size() >= MAX_ACTIVE_VOICES:
		var oldest := _active[0] as Dictionary
		_end_utterance(int(oldest.get("id", -1)))

	var seed := voice_seed
	if seed == 0:
		seed = _auto_seed(archetype, context, mood)

	var built := BerlinDialogueBank.build_utterance(archetype, context, mood, seed, custom_text)
	var shown_text := str(built.get("text", ""))
	var meaning := subtitle_meaning if not subtitle_meaning.is_empty() else \
		BerlinDialogueBank.meaning_for(context, mood, custom_text)
	# VoiceManager ist die einzige Stelle, die den Engine-Render anstößt.
	var engine := SimVoiceEngine.new(seed, str(built.get("archetype", "kiez_passant")))
	var syl: Array = built.get("syllables", [])
	var stream := engine.render_utterance(syl, str(built.get("mood", "neutral")))
	if stream == null:
		return -1
	var dur := SimVoiceEngine.stream_duration_seconds(stream)

	var id := _next_utterance_id
	_next_utterance_id += 1
	var player := AudioStreamPlayer3D.new()
	player.stream = stream
	player.bus = Sound.EXTERIOR_BUS
	player.area_mask = Sound.get_acoustic_area_mask()
	player.unit_size = 3.2
	player.max_distance = 60.0
	player.volume_db = _npc_voice_volume_db()
	speaker_node.add_child(player)
	player.position = Vector3.ZERO
	player.play()

	_active.append({
		"id": id,
		"speaker": speaker_node,
		"player": player,
		"time_left": dur,
	})
	if _subtitles_enabled:
		_bubbles.acquire(speaker_node, str(built.get("bubble_tag", "")),
			shown_text, meaning, built.get("accent", Color.WHITE), dur + BUBBLE_EXTRA_S)
	# Phase 64: Lip-Sync (Visme-Engine im Rig; Timing = Stream-Dauer, Silben
	# aus der BerlinDialogueBank). Nur wenn der Sprecher den Handshake kann.
	if speaker_node.has_method("start_lipsync"):
		speaker_node.call("start_lipsync", syl, dur, seed)
	voice_started.emit(speaker_node, id, shown_text)
	return id


## Stoppt ALLE laufenden Äußerungen eines Sprechers (Blase + Ton).
## Der Sprecher darf schon freigegeben sein (Variant statt Node3D: ein Cast
## auf ein freigegebenes Objekt bricht die aufrufende Funktion ab).
func stop_speaking(speaker_node: Variant) -> void:
	if not is_instance_valid(speaker_node):
		return
	for i in range(_active.size() - 1, -1, -1):
		var entry := _active[i] as Dictionary
		if entry.get("speaker") == speaker_node:
			_end_utterance(int(entry.get("id", -1)))


## Nicht-räumliche Stimme für Cutscene-Untertitel, Telefon und HUD-Hinweise.
## Liefert {"id", "text", "duration"} — text ist Simlish. Eine laufende
## UI-Stimme wird ersetzt (stop_ui).
func say_ui(archetype: String = "kiez_passant", context: String = "idle",
		mood: String = "neutral", voice_seed: int = 0, min_words: int = 0,
		max_words: int = 0) -> Dictionary:
	var seed := voice_seed
	if seed == 0:
		seed = _auto_seed(archetype, context, mood)
	var built := BerlinDialogueBank.build_utterance(archetype, context, mood, seed, "", min_words, max_words)
	var engine := SimVoiceEngine.new(seed, str(built.get("archetype", "kiez_passant")))
	var syl: Array = built.get("syllables", [])
	var stream := engine.render_utterance(syl, str(built.get("mood", "neutral")))
	if stream == null:
		return {}
	stop_ui()
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.bus = "Master"
	player.volume_db = -3.0
	add_child(player)
	player.play()
	var id := _next_utterance_id
	_next_utterance_id += 1
	_ui_voice = {"id": id, "player": player}
	return {"id": id, "text": str(built.get("text", "")),
		"duration": SimVoiceEngine.stream_duration_seconds(stream)}


## Bricht die nicht-räumliche Stimme ab (Cutscene-Ende, Telefon auflegen).
func stop_ui() -> void:
	if _ui_voice.is_empty():
		return
	var player: Variant = _ui_voice.get("player")
	if player != null and is_instance_valid(player):
		(player as Node).queue_free()
	_ui_voice = {}


## Autoradio / KiezFunk: context = "traffic" | "weather" | "kiez".
## priority: 0 = Kanal-Default (CarRadio=1); >0 erzwingt Reihenfolge.
func broadcast_radio(channel: String = "car_radio", context: String = "traffic",
		custom_text: String = "", priority: int = 0) -> int:
	match channel:
		"police", "police_dispatch":
			return _radio.play_police_dispatch(custom_text, 0, priority)
		"transit", "bvg", "s_bahn", "pa":
			return _radio.announce_transit("", "S7", custom_text, 0, priority)
		_:
			return _radio.play_car_radio(context, custom_text, 0, priority)


## BVG/S-Bahn-Ansage: station = String oder Knoten (Name/meta station_name).
func announce_transit(station_or_node: Variant, line_name: String = "S7",
		custom_text: String = "") -> int:
	return _radio.announce_transit(station_or_node, line_name, custom_text)


## Für Tests/Diagnose.
func get_active_voice_count() -> int:
	return _active.size()


func set_subtitles_enabled(enabled: bool) -> void:
	_subtitles_enabled = enabled
	if not enabled and _bubbles != null:
		_bubbles.release_all()


func set_npc_voice_volume(volume: float) -> void:
	_npc_voice_volume = clampf(volume, 0.0, 1.0)
	var volume_db := _npc_voice_volume_db()
	for entry_variant in _active:
		var entry := entry_variant as Dictionary
		var player: Variant = entry.get("player")
		if is_instance_valid(player) and player is AudioStreamPlayer3D:
			(player as AudioStreamPlayer3D).volume_db = volume_db


func _npc_voice_volume_db() -> float:
	if _npc_voice_volume <= 0.0:
		return -80.0
	return -4.0 + linear_to_db(_npc_voice_volume)


func get_npc_voice_volume_db() -> float:
	return _npc_voice_volume_db()


func get_radio_system() -> RadioCommsSystem:
	return _radio

func get_bubble_controller() -> SpeechBubbleController:
	return _bubbles

func get_radio_hud_text() -> String:
	return _hud_label.text if _hud_label != null else ""

func get_radio_hud_meaning() -> String:
	return _hud_meaning_label.text if _hud_meaning_label != null else ""

func is_radio_hud_visible() -> bool:
	return _hud_layer != null and _hud_layer.visible


## ------------------------------------------------------------
## Lifecycle & HUD
## ------------------------------------------------------------

func _process(delta: float) -> void:
	# Abgelaufene Äußerungen freigeben + tote Sprecher entsorgen.
	for i in range(_active.size() - 1, -1, -1):
		var entry := _active[i] as Dictionary
		# Erst Gültigkeit prüfen, dann casten: ein Cast auf ein freigegebenes
		# Objekt bricht die ganze Funktion ab (die Stimme bliebe sonst hängen).
		var raw_speaker: Variant = entry.get("speaker")
		if not is_instance_valid(raw_speaker):
			_end_utterance(int(entry.get("id", -1)))
			continue
		var speaker := raw_speaker as Node3D
		if speaker == null or not speaker.is_inside_tree():
			_end_utterance(int(entry.get("id", -1)))
			continue
		var t_left := float(entry.get("time_left", 0.0)) - delta
		if t_left <= 0.0:
			_end_utterance(int(entry.get("id", -1)))
		else:
			entry["time_left"] = t_left
	# Funk-/Radio-Zeile: nach der Durchsage kurz einblenden, dann aus.
	if _hud_timer > 0.0:
		_hud_timer -= delta
		if _hud_timer <= 0.0 and _hud_layer != null:
			_hud_layer.visible = false


func _end_utterance(id: int) -> void:
	for i in range(_active.size() - 1, -1, -1):
		var entry := _active[i] as Dictionary
		if int(entry.get("id", -1)) != id:
			continue
		# Sprecher und Player können schon freigegeben sein (Despawn) — erst
		# prüfen, dann casten (ein Cast auf ein freigegebenes Objekt bricht
		# die Funktion ab und der Eintrag bliebe in der Liste).
		var raw_speaker: Variant = entry.get("speaker")
		var raw_player: Variant = entry.get("player")
		var speaker: Node3D = null
		var player: AudioStreamPlayer3D = null
		if is_instance_valid(raw_speaker):
			speaker = raw_speaker as Node3D
		if is_instance_valid(raw_player):
			player = raw_player as AudioStreamPlayer3D
		if player != null:
			player.stop()
			player.queue_free()
		if speaker != null and _bubbles != null:
			_bubbles.release_speaker(speaker)
		if speaker != null and speaker.has_method("stop_lipsync"):
			speaker.call("stop_lipsync")
		_active.remove_at(i)
		if speaker != null:
			voice_finished.emit(speaker, id)
		return


func _within_voice_range(pos: Vector3) -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return true   # Headless/Tests: kein Abstands-Filter
	return pos.distance_to(cam.global_position) <= MAX_VOICE_DISTANCE


func _auto_seed(archetype: String, context: String, mood: String) -> int:
	_auto_seed_counter += 1
	return hash("vm:%s:%s:%s:%d" % [archetype, context, mood, _auto_seed_counter])


func _build_hud() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.layer = 11   # über HUD (10), unter Menüs (20)
	_hud_layer.visible = false
	add_child(_hud_layer)
	_hud_label = Label.new()
	_hud_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_hud_label.position = Vector2(-430, 40)
	_hud_label.size = Vector2(860, 26)
	_hud_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_hud_label.add_theme_font_size_override("font_size", 14)
	_hud_label.add_theme_color_override("font_color", Color(0.75, 0.9, 1.0, 0.96))
	_hud_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_hud_label.add_theme_constant_override("outline_size", 4)
	_hud_layer.add_child(_hud_label)
	_hud_meaning_label = Label.new()
	_hud_meaning_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_hud_meaning_label.position = Vector2(-500, 68)
	_hud_meaning_label.size = Vector2(1000, 24)
	_hud_meaning_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud_meaning_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_hud_meaning_label.add_theme_font_size_override("font_size", 12)
	_hud_meaning_label.add_theme_color_override("font_color", Color(0.88, 0.91, 0.94, 0.98))
	_hud_meaning_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_hud_meaning_label.add_theme_constant_override("outline_size", 4)
	_hud_layer.add_child(_hud_meaning_label)


func _on_broadcast_started(channel: String, tag: String, text: String, meaning: String) -> void:
	if _hud_label == null:
		return
	_hud_channel = channel
	var prefix := "[RADIO]"
	match channel:
		"PoliceDispatch":
			prefix = "[POLIZEI]"
		"TransitPA":
			prefix = "[BVG %s]" % tag
		"CarRadio":
			prefix = "[RADIO KiezFunk 98,2]"
	_hud_label.text = "%s %s" % [prefix, text]
	_hud_meaning_label.text = "SINNGEMÄSS · %s" % meaning
	_hud_label.add_theme_color_override("font_color", _hud_color_for(channel))
	_hud_timer = 3.2   # kurz über das Durchsage-Ende hinaus sichtbar
	if _hud_layer != null:
		_hud_layer.visible = true


func _on_broadcast_finished(channel: String, _text: String) -> void:
	if _hud_label != null and _hud_channel == channel:
		_hud_timer = maxf(_hud_timer, 1.4)


func _hud_color_for(channel: String) -> Color:
	match channel:
		"PoliceDispatch":
			return Color(0.55, 0.72, 1.0, 0.97)
		"TransitPA":
			return Color(0.62, 0.95, 0.78, 0.97)
		_:
			return Color(1.0, 0.85, 0.45, 0.97)
