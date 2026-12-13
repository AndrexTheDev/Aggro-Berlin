extends Node
## ============================================================
## Phase-86-Headless-Test: Prozedurale Radiosender + Ordner-Sender
## ------------------------------------------------------------
## Prüft: Senderliste und Tempi (90 / 130 / 75 bzw. 96 BPM), gerenderte
## Tracks (Länge, Pegel, Determinismus), Hintergrund-Erzeugung und
## Senderwechsel im Spieler, den Ordner-Sender (WAV + MP3) und die Taste.
## Start: godot --headless --path . res://tests/phase86_test.tscn
## ============================================================

const CHECKS: Array[String] = ["stations", "hiphop", "techno", "reggae", "determinism", "files", "key", "player", "vehicle"]
const TEST_DIR := "user://radio_test"
const DEADLINE_MS := 90000

var _frames: int = 0
var _step: int = 0
var _deadline: int = 0
var _exit_deadline: int = 0
var _failures: Array[String] = []
var _done: Dictionary = {}
var _saw_station_signal: bool = false
var _saw_track_signal: bool = false


func _ready() -> void:
	Radio.station_changed.connect(func(_i: int, _s: Dictionary) -> void: _saw_station_signal = true)
	Radio.track_changed.connect(func(_t: String) -> void: _saw_track_signal = true)


func _process(_delta: float) -> void:
	_frames += 1
	match _frames:
		5: _static_checks()
		10: _radio_on()
	if _step == 1 and (Radio.current_title() != "" or Time.get_ticks_msec() > _deadline):
		_step = 2
		_radio_check()
		_exit_deadline = Time.get_ticks_msec() + 60000
	# Vor dem Ende warten, bis kein Hintergrund-Track mehr entsteht.
	if _step == 2 and _frames > 40 and (not Radio.is_generating() or Time.get_ticks_msec() > _exit_deadline):
		_step = 3
		_finish()


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P86] FAIL: ", msg)


func _ok(msg: String) -> void:
	print("[P86] ", msg)


func _mark(id: String) -> void:
	_done[id] = true


# ------------------------------------------------------------
# Sender, Tempi, gerenderte Tracks
# ------------------------------------------------------------

func _static_checks() -> void:
	if not has_node("/root/Radio"):
		_fail("Autoload Radio fehlt")
		return
	var st: Array = Radio.STATIONS
	if st.size() != 4 or st[0]["id"] != "hiphop" or st[1]["id"] != "techno" \
			or st[2]["id"] != "reggae" or st[3]["id"] != "files":
		_fail("Senderliste falsch (%d Sender)" % st.size())
	else:
		_ok("Sender OK (%s | %s | %s | %s)" % [st[0]["short"], st[1]["short"], st[2]["short"], st[3]["short"]])
		_mark("stations")
	if RadioGenres.bpm_for("hiphop") != 90.0 or RadioGenres.bpm_for("techno") != 130.0 \
			or RadioGenres.bpm_for("reggae", 0) != 75.0 or RadioGenres.bpm_for("reggae", 2) != 96.0:
		_fail("Tempi falsch (HipHop %.0f, Techno %.0f, Reggae %.0f/%.0f)" % [
			RadioGenres.bpm_for("hiphop"), RadioGenres.bpm_for("techno"),
			RadioGenres.bpm_for("reggae", 0), RadioGenres.bpm_for("reggae", 2)])
	_check_track("hiphop", 1, "hiphop")
	_check_track("techno", 0, "techno")
	_check_track("reggae", 0, "reggae")
	_check_track("reggae", 2, "reggae")
	if RadioGenTechno.KICK_MAIN != "x...x...x...x...":
		_fail("Techno-Kick liegt nicht auf jeder Eins")
	if not RadioGenTechno.is_electro(1) or RadioGenTechno.is_electro(0):
		_fail("Elektro-Variante wird falsch gewählt")
	# Determinismus: gleicher Seed -> identische Bytes, anderer Seed -> andere
	var a := RadioGenres.render_track("techno", 3, 1)
	var b := RadioGenres.render_track("techno", 3, 1)
	var c := RadioGenres.render_track("techno", 4, 1)
	if a.data != b.data:
		_fail("Gleicher Seed ergibt unterschiedliche Tracks")
	elif a.data == c.data:
		_fail("Verschiedene Seeds ergeben denselben Track")
	else:
		_ok("Determinismus OK (%d Bytes, gleicher Seed = identisch)" % a.data.size())
		_mark("determinism")
	_check_files()
	_check_key()


func _check_track(genre: String, seed: int, id: String) -> void:
	var bars := 2
	var buf := RadioGenres.render(genre, seed, bars)
	var expect := int(bars * 4.0 * (60.0 / RadioGenres.bpm_for(genre, seed)) * RadioSynth.RATE)
	if absi(buf.size() - expect) > 2:
		_fail("%s: Tracklänge %d statt %d Samples" % [genre, buf.size(), expect])
		return
	var peak := 0.0
	var sq := 0.0
	for i in buf.size():
		var x := absf(buf[i])
		peak = maxf(peak, x)
		sq += x * x
	var rms := sqrt(sq / buf.size())
	if rms < 0.02 or peak > 0.96:
		_fail("%s: Pegel außerhalb (RMS %.3f, Spitze %.3f)" % [genre, rms, peak])
		return
	_ok("%s OK (Seed %d, %.0f BPM, %d Samples, RMS %.3f, Spitze %.2f)" % [
		genre, seed, RadioGenres.bpm_for(genre, seed), buf.size(), rms, peak])
	_mark(id)


# ------------------------------------------------------------
# Ordner-Sender
# ------------------------------------------------------------

func _check_files() -> void:
	DirAccess.make_dir_recursive_absolute(TEST_DIR)
	_write_wav(TEST_DIR.path_join("b_test.wav"))
	_write_mp3(TEST_DIR.path_join("a_test.mp3"))
	var note := FileAccess.open(TEST_DIR.path_join("notiz.txt"), FileAccess.WRITE)
	note.store_string("keine Audiodatei")
	note.close()
	var found := RadioFileStation.scan(TEST_DIR)
	if found.size() != 2 or not found[0].ends_with("a_test.mp3") or not found[1].ends_with("b_test.wav"):
		_fail("Ordner-Scan findet %d statt 2 Audiodateien" % found.size())
	else:
		var wav := RadioFileStation.load_stream(found[1])
		var mp3 := RadioFileStation.load_stream(found[0])
		if wav == null:
			_fail("WAV aus dem Ordner lädt nicht")
		elif mp3 == null:
			_fail("MP3 aus dem Ordner lädt nicht")
		else:
			_ok("Ordner-Sender OK (MP3 + WAV gefunden und geladen, TXT ignoriert)")
			_mark("files")
	for f in found:
		DirAccess.remove_absolute(f)
	DirAccess.remove_absolute(TEST_DIR.path_join("notiz.txt"))
	DirAccess.remove_absolute(TEST_DIR)


## 0,25 s Sinus, 16-bit mono, 22050 Hz — RIFF-Header von Hand.
func _write_wav(path: String) -> void:
	var n := 5512
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		data.encode_s16(i * 2, int(sin(TAU * 440.0 * i / 22050.0) * 16000.0))
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer("RIFF".to_ascii_buffer())
	f.store_32(36 + data.size())
	f.store_buffer("WAVEfmt ".to_ascii_buffer())
	f.store_32(16)
	f.store_16(1)        # PCM
	f.store_16(1)        # mono
	f.store_32(22050)
	f.store_32(44100)    # Byte-Rate
	f.store_16(2)        # Block-Align
	f.store_16(16)       # Bits
	f.store_buffer("data".to_ascii_buffer())
	f.store_32(data.size())
	f.store_buffer(data)
	f.close()


## Vier stumme MPEG-1-Layer-III-Frames (128 kbit/s, 44,1 kHz, je 417 Byte).
func _write_mp3(path: String) -> void:
	var zeros := PackedByteArray()
	zeros.resize(413)
	var f := FileAccess.open(path, FileAccess.WRITE)
	for k in 4:
		f.store_buffer(PackedByteArray([0xFF, 0xFB, 0x90, 0x00]))
		f.store_buffer(zeros)
	f.close()


func _check_key() -> void:
	if not InputMap.has_action("radio_next"):
		_fail("Eingabeaktion radio_next fehlt")
		return
	var found := false
	for ev in InputMap.action_get_events("radio_next"):
		if ev is InputEventKey and (ev as InputEventKey).physical_keycode == 85:
			found = true
	if not found:
		_fail("radio_next liegt nicht auf U")
	else:
		_ok("Eingabe OK (radio_next auf U)")
		_mark("key")


# ------------------------------------------------------------
# Spieler: Hintergrund-Erzeugung, Senderwechsel, Fahrzeug
# ------------------------------------------------------------

func _radio_on() -> void:
	Radio.on_enter_vehicle(null)
	if not Radio.is_on():
		_fail("Radio geht beim Einsteigen nicht an")
		return
	Radio.set_station(1)
	_deadline = Time.get_ticks_msec() + DEADLINE_MS
	_step = 1


func _radio_check() -> void:
	if Radio.current_title() == "" or Radio.get_stream() == null:
		_fail("Track wurde nicht im Hintergrund erzeugt (Titel '%s')" % Radio.current_title())
	else:
		_ok("Spieler OK (Techno-Titel '%s' nach %d Frames, %d Samples)" % [
			Radio.current_title(), _frames, (Radio.get_stream() as AudioStreamWAV).data.size()])
		_mark("player")
	var original_joypad_events: Array[InputEvent] = []
	for input_event in InputMap.action_get_events(&"radio_next"):
		if input_event is InputEventJoypadButton or input_event is InputEventJoypadMotion:
			original_joypad_events.append(input_event.duplicate())
	for input_event in InputMap.action_get_events(&"radio_next").duplicate():
		if input_event is InputEventJoypadButton or input_event is InputEventJoypadMotion:
			InputMap.action_erase_event(&"radio_next", input_event)
	var axis_binding := InputEventJoypadMotion.new()
	axis_binding.axis = JOY_AXIS_RIGHT_Y
	axis_binding.axis_value = 1.0
	axis_binding.device = -1
	InputMap.action_add_event(&"radio_next", axis_binding)
	Gamepad.joypad_binding_changed.emit(&"radio_next")
	Radio.set_station(1)
	var axis_input := InputEventJoypadMotion.new()
	axis_input.axis = JOY_AXIS_RIGHT_Y
	axis_input.axis_value = 1.0
	var neutral := axis_input.duplicate() as InputEventJoypadMotion
	neutral.axis_value = 0.0
	Gamepad._input(neutral)
	Gamepad._input(axis_input)
	Radio._unhandled_input(axis_input)
	Gamepad._input(axis_input)
	Radio._unhandled_input(axis_input)
	var repeat_suppressed := Radio.current_station() == 2
	Gamepad._input(neutral)
	Gamepad._input(axis_input)
	Radio._unhandled_input(axis_input)
	var repress_works := Radio.current_station() == 3
	Gamepad._input(neutral)
	for input_event in InputMap.action_get_events(&"radio_next").duplicate():
		if input_event is InputEventJoypadButton or input_event is InputEventJoypadMotion:
			InputMap.action_erase_event(&"radio_next", input_event)
	for input_event in original_joypad_events:
		InputMap.action_add_event(&"radio_next", input_event)
	Gamepad.joypad_binding_changed.emit(&"radio_next")
	if not repeat_suppressed or not repress_works or not _saw_station_signal or not _saw_track_signal:
		_fail("Radio-Achse wiederholt Senderwechsel bei gehaltenem Stick oder reagiert nach Neutralstellung nicht")
	Radio.on_exit_vehicle(null)
	if Radio.is_on():
		_fail("Radio geht beim Aussteigen nicht aus")
	else:
		_ok("Fahrzeug OK (an beim Einsteigen, aus beim Aussteigen)")
		_mark("vehicle")


func _finish() -> void:
	for id in CHECKS:
		if not _done.has(id):
			_fail("Check nicht abgeschlossen: %s" % id)
	if _failures.is_empty():
		print("[P86] PASS — alle Checks grün (Sender, HipHop, Techno, Reggae, Determinismus, Ordner, Taste, Spieler, Fahrzeug)")
		get_tree().quit(0)
	else:
		print("[P86] FAIL — %d Fehler" % _failures.size())
		get_tree().quit(1)
