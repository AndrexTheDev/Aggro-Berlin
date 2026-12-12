extends Node
## ============================================================
## Radio — Autoradio mit vier Sendern (Phase 86, Autoload)
## ------------------------------------------------------------
##   0  KiezFunk 98,2 — Untergrund-HipHop der 90er (90 BPM)
##   1  Kotti 130     — Techno/Elektro der 2000er (130 BPM)
##   2  Yaam Riddim   — Reggae/Dancehall (75 bzw. 96 BPM)
##   3  Eigene Dateien — MP3/OGG/WAV aus user://radio und res://music
## Prozedurale Tracks entstehen im Hintergrund-Thread (WorkerThreadPool),
## damit das Spiel nicht ruckelt; der nächste Track wird während der
## Wiedergabe vorgefertigt. Start beim Einsteigen, Stopp beim Aussteigen,
## Senderwechsel mit [U].
## ============================================================

signal station_changed(index: int, station: Dictionary)
signal track_changed(title: String)
signal radio_toggled(on: bool)

const BUS := "RadioMusic"
const BARS := 16
const CACHE_MAX := 2
const FILE_DIR := "user://radio"
const STATIONS := [
	{"id": "hiphop", "name": "KiezFunk 98,2 — Untergrund-HipHop", "short": "KIEZ 98,2", "genre": "hiphop"},
	{"id": "techno", "name": "Kotti 130 — Techno/Elektro", "short": "KOTTI 130", "genre": "techno"},
	{"id": "reggae", "name": "Yaam Riddim — Reggae/Dancehall", "short": "YAAM", "genre": "reggae"},
	{"id": "files", "name": "Eigene Dateien", "short": "DATEIEN", "genre": "files"},
]

var _player: AudioStreamPlayer = null
var _hud: Label = null
var _hud_timer: float = 0.0
var _station: int = 0
var _on: bool = false
var _title: String = ""
var _cache: Dictionary = {}   # Sender-ID -> Array[{stream, title, seed}]
var _busy: Dictionary = {}    # Sender-ID -> true, solange ein Track entsteht
var _seed: int = 0
var _files: Array[String] = []
var _file_idx: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_bus()
	_player = AudioStreamPlayer.new()
	_player.bus = BUS
	_player.volume_db = -7.0
	_player.finished.connect(_on_finished)
	add_child(_player)
	_build_hud()


func _process(delta: float) -> void:
	if _hud_timer > 0.0:
		_hud_timer -= delta
		if _hud_timer <= 0.0 and _hud != null:
			_hud.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if Gamepad.joypad_action_just_pressed(event, &"radio_next") and _on and not Game.input_blocked():
		next_station()


# ------------------------------------------------------------
# Öffentliche API
# ------------------------------------------------------------

## Der Spieler steigt in ein Fahrzeug ein: Radio läuft los.
func on_enter_vehicle(_vehicle: Node = null) -> void:
	_on = true
	radio_toggled.emit(true)
	_start()


## Der Spieler steigt aus: Radio aus.
func on_exit_vehicle(_vehicle: Node = null) -> void:
	_on = false
	if _player != null:
		_player.stop()
	radio_toggled.emit(false)


func is_on() -> bool:
	return _on


func current_station() -> int:
	return _station


func current_station_info() -> Dictionary:
	return STATIONS[_station]


func current_title() -> String:
	return _title


func get_stream() -> AudioStream:
	return _player.stream if _player != null else null


func is_generating() -> bool:
	return not _busy.is_empty()


func next_station() -> void:
	set_station((_station + 1) % STATIONS.size())


func set_station(index: int) -> void:
	_station = posmod(index, STATIONS.size())
	station_changed.emit(_station, STATIONS[_station])
	if _on:
		_start()


## Dateiliste neu einlesen (nach dem Kopieren neuer Dateien).
func rescan_files() -> int:
	_files = RadioFileStation.scan_all()
	_file_idx = 0
	return _files.size()


# ------------------------------------------------------------
# Wiedergabe
# ------------------------------------------------------------

func _start() -> void:
	if not _on:
		return
	var id: String = STATIONS[_station]["id"]
	if id == "files":
		_play_next_file()
		return
	var list: Array = _cache.get(id, [])
	if list.is_empty():
		_player.stop()
		_show_hud("… %s lädt" % STATIONS[_station]["short"])
		_request(id)
	else:
		_play_cached(id)


func _play_cached(id: String) -> void:
	var list: Array = _cache[id]
	var entry: Dictionary = list[0]
	_title = entry["title"]
	_player.stream = entry["stream"]
	_player.play()
	track_changed.emit(_title)
	_show_hud("♪ %s — %s" % [STATIONS[_station]["short"], _title])
	if list.size() < CACHE_MAX:
		_request(id)


func _on_finished() -> void:
	if not _on:
		return
	var id: String = STATIONS[_station]["id"]
	if id == "files":
		_play_next_file()
		return
	var list: Array = _cache.get(id, [])
	if list.size() > 1:
		list.pop_front()   # gespielter Track ist raus, der nächste rückt nach
	_play_cached(id)


func _request(id: String) -> void:
	if _busy.has(id):
		return
	_busy[id] = true
	_seed += 1
	var genre := ""
	for st in STATIONS:
		if st["id"] == id:
			genre = st["genre"]
	WorkerThreadPool.add_task(_generate.bind(id, genre, _seed))


## Läuft im Worker-Thread: Track rendern, Ergebnis an den Hauptthread melden.
func _generate(id: String, genre: String, seed: int) -> void:
	var wav := RadioGenres.render_track(genre, seed, BARS, false)
	call_deferred("_on_generated", id, seed, wav)


func _on_generated(id: String, seed: int, wav: AudioStreamWAV) -> void:
	_busy.erase(id)
	if not _cache.has(id):
		_cache[id] = []
	var list: Array = _cache[id]
	list.append({"stream": wav, "title": RadioGenres.title(id, seed), "seed": seed})
	if _on and STATIONS[_station]["id"] == id and not _player.playing:
		_play_cached(id)


func _play_next_file() -> void:
	if _files.is_empty():
		rescan_files()
	if _files.is_empty():
		_title = "Keine Dateien in user://radio"
		_player.stop()
		track_changed.emit(_title)
		_show_hud("♪ %s — %s" % [STATIONS[_station]["short"], _title])
		return
	# Unlesbare Dateien überspringen (höchstens einmal durch die ganze Liste)
	for attempt in _files.size():
		var path := _files[_file_idx % _files.size()]
		_file_idx += 1
		var stream := RadioFileStation.load_stream(path)
		if stream == null:
			continue
		_title = path.get_file().get_basename()
		_player.stream = stream
		_player.play()
		track_changed.emit(_title)
		_show_hud("♪ %s — %s" % [STATIONS[_station]["short"], _title])
		return
	_title = "Dateien nicht lesbar"
	_player.stop()
	track_changed.emit(_title)
	_show_hud("♪ %s — %s" % [STATIONS[_station]["short"], _title])


# ------------------------------------------------------------
# Bus und HUD
# ------------------------------------------------------------

func _ensure_bus() -> void:
	if AudioServer.get_bus_index(BUS) >= 0:
		return
	AudioServer.add_bus()
	var idx := AudioServer.bus_count - 1
	AudioServer.set_bus_name(idx, BUS)
	AudioServer.set_bus_send(idx, "Master")
	var comp := AudioEffectCompressor.new()
	comp.threshold = -14.0
	comp.ratio = 3.0
	comp.attack_us = 2000.0
	comp.release_ms = 120.0
	AudioServer.add_bus_effect(idx, comp)


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	_hud = Label.new()
	_hud.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_hud.offset_left = -620.0
	_hud.offset_right = -24.0
	_hud.offset_top = -150.0
	_hud.offset_bottom = -120.0
	_hud.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hud.add_theme_font_size_override("font_size", 18)
	_hud.add_theme_color_override("font_color", Color(1.0, 0.85, 0.45, 0.97))
	_hud.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_hud.add_theme_constant_override("outline_size", 4)
	_hud.visible = false
	layer.add_child(_hud)


func _show_hud(text: String) -> void:
	if _hud == null:
		return
	_hud.text = text
	_hud.visible = true
	_hud_timer = 4.0
