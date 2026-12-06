class_name RadioCommsSystem
extends Node
## ============================================================
## RadioCommsSystem — Berliner Funk-, BVG-/S-Bahn- & Autoradio-Kanäle
## ------------------------------------------------------------
## Drei dedizierte Audio-Busse mit Effektketten (werden beim Start
## per AudioServer angelegt, falls nicht vorhanden; idempotent):
##   * PoliceDispatch — Funk: BandPass 1.5 kHz · LOFI-Crunch · Kompressor
##   * TransitPA      — Bahnsteig: Reverb + BandPass 950 Hz · Kompressor
##   * CarRadio       — KiezFunk 98,2: EQ6 (Mitten +5 dB) · Kompressor
## Priorität (hart): Polizei (3) > BVG/S-Bahn (2) > Autoradio (1).
## Höherpriorisierte Durchsage UNTERbricht (pro channel-Player), die
## unterbrochene Meldung wartet als nächstes (LIFO-Resume nach allen
## höheren Durchsagen). Ruhepausen werden nicht gemischt.
## HUD-Hinweis: Signals broadcast_started / broadcast_finished —
## VoiceManager rendert daraus die dezente Funk-/Radio-Textzeile.
## ------------------------------------------------------------
## PERFORMANCE: 1 AudioStreamPlayer je Bus + geteiltes Beep/Gong/
## Statik; Äußerungen werden pro Text gecacht (max. 24 Streams).
## Determinismus: eigener RNG mit festem Seed (Initialwert s. u.).
## ============================================================

signal broadcast_started(channel: String, tag: String, text: String)
signal broadcast_finished(channel: String, text: String)
signal broadcast_preempted(channel: String, text: String)

const PRIO_RADIO := 1
const PRIO_TRANSIT := 2
const PRIO_POLICE := 3
const MAX_QUEUE := 6
const MAX_VOICE_CACHE := 24
const RATE := SimVoiceEngine.RATE


# ------------------------------------------------------------
# Berliner Durchsage-Texte (Klartext, Kiez-Flavour, kein TTS nötig)
# ------------------------------------------------------------
const POLICE_LINES := [
	"Leitstelle: Alle Einheiten — Alex, bitte melden. Dit war mal wieder nix.",
	"Leitstelle: Verfolgung, Richtung Südost — Zivilstreife folgt.",
	"Streife 3-12: Anfrage Koppel — Einheiten vor Ort.",
	"Leitstelle: SEV auf der A100 — alle Einheiten achtsam fahren.",
	"Streife 7-30: Kontrolle — dit Fahrzeug wartet am Alex.",
	"Leitstelle: 090-090-090, Meldung in Mitte — Break.",
]
const TRANSIT_TEMPLATES := [
	"Zurückbleiben bitte! Nächster Halt: %s.",
	"Achtung am Bahnsteig — nächster Halt: %s. Türen schließen selbständig.",
	"Wegen einer Störung im Betriebsablauf: %s mit Verspätung ca. zehn Minuten."
		+ " Wir bitten, um Entschuldigung.",
	"In Richtung %s — nächster Halt: %s.",
	"Umstieg geschlossen — bitte nutzen Sie den Ausgang Süd.",
]
const CAR_RADIO_TRAFFIC := [
	"Jawoll, hier der Stau-Ticker: Die A100 steht komplett, die A115 brennt"
		+ " auch schon wieder — wir berichten morgen früh.",
	"Achtung, alle Autofahrer: AVUS total gesperrt. Nutzt den Kiez oder dit Fahrrad, Bloque.",
	"Verkehrslage Berlin: Von Nord nach Süd Stau, von Ost nach West Stau — typisch, wa.",
	"Der Alex ist dicht wie immer — Umleitung über den Wedding, dit dauert höchstens länger.",
]
const CAR_RADIO_WEATHER := [
	"Das Wetter: 8 Grad, Niesel und grauer Himmel. Hauptsache, ihr seid wach.",
	"Sonnenschein ab morgen früh? In Berlin? Dit kann dauern, sag ick dir ehrlich.",
	"Wetter heute Abend: Regen mit 80 Prozent Chance — dit wird wieder ‘n Festival für Tauben.",
]
const CAR_RADIO_KIEZ := [
	"Kiez-News: Späti Mehmet hat wieder bis um Mitternacht auf — dit reicht dit ruhige Leben.",
	"Kiez-News: S-Bahn-Ersatzverkehr auf der Strecke Alex–Spandau. Busse fahren. Meistens.",
	"Kiez-News: Neue Graffiti-Crew gesichtet am Ostkreuz — dit Wetter hat sie erwischt.",
	"Kiez-News: Dit Licht am Potsdamer Platz — immer noch an. Immer noch hübsch.",
]


var _players: Dictionary = {}     # channel -> AudioStreamPlayer
var _queue: Array = []              # Prio desc, FIFO bei Gleichstand
var _interrupted: Array = []      # LIFO-Stapel pausierter niedrigerer Durchsagen
var _current: Dictionary = {}     # {id, channel, tag, text, prio, time_left, total}
var _next_id: int = 1
var _rng := RandomNumberGenerator.new()
var _voice_cache: Dictionary = {}   # cache_key -> AudioStreamWAV
var _beep_stream: AudioStreamWAV = null
var _gong_stream: AudioStreamWAV = null
var _static_stream: AudioStreamWAV = null
var _next_id_internal := 0


func _ready() -> void:
	_rng.seed = 20261204
	_setup_buses()
	_beep_stream = _make_beep(1240.0, 0.075, 0.42)
	_gong_stream = _make_gong(0.55)
	_static_stream = _make_static(0.16, 0.10)
	for channel in ["PoliceDispatch", "TransitPA", "CarRadio"]:
		if not _players.has(channel):
			var p := AudioStreamPlayer.new()
			p.name = "Radio_%s" % channel
			p.bus = channel
			p.volume_db = 0.0
			add_child(p)
			_players[channel] = p


## ------------------------------------------------------------
## Öffentliche API (für VoiceManager & Gameplay)
## ------------------------------------------------------------

## Polizei-Einsatzfunk: kurzer Roger-Beep, gedrängtes Sprachtempo.
func play_police_dispatch(text: String = "", seed: int = 0,
		priority: int = 0) -> int:
	var line := text.strip_edges()
	if line.is_empty():
		line = POLICE_LINES[_pick(POLICE_LINES)]
	var effective := _effective_prio(priority, PRIO_POLICE)
	return _enqueue("PoliceDispatch", "POLIZEI", line, effective, true, false, seed)


## BVG/S-Bahn: Gong-Vorlauf, halliger Bahnsteig-Charakter.
## station: String oder Object (Node → Name/meta "station_name").
func announce_transit(station_or_node: Variant, line_name: String = "S7",
		custom_text: String = "", seed: int = 0, priority: int = 0) -> int:
	var station := _station_name(station_or_node)
	var line := line_name.strip_edges()
	if line.is_empty():
		line = "S7"
	var line_label := line.to_upper()
	var text := custom_text.strip_edges()
	if text.is_empty():
		var idx := _pick(TRANSIT_TEMPLATES)
		match idx:
			2:
				text = TRANSIT_TEMPLATES[idx] % line_label
			3:
				text = TRANSIT_TEMPLATES[idx] % [line_label, station]
			4:
				text = TRANSIT_TEMPLATES[idx]
			_:
				text = TRANSIT_TEMPLATES[idx] % station
	var effective := _effective_prio(priority, PRIO_TRANSIT)
	return _enqueue("TransitPA", line_label, text, effective, false, true, seed)


## Autoradio (KiezFunk 98,2): warmer Moderatoren-Einwurf. context:
## "traffic" | "weather" | "kiez" (unbekannt → traffic).
func play_car_radio(context: String = "traffic", custom_text: String = "",
		seed: int = 0, priority: int = 0) -> int:
	var text := custom_text.strip_edges()
	if text.is_empty():
		match context:
			"weather":
				text = CAR_RADIO_WEATHER[_pick(CAR_RADIO_WEATHER)]
			"kiez":
				text = CAR_RADIO_KIEZ[_pick(CAR_RADIO_KIEZ)]
			_:
				text = CAR_RADIO_TRAFFIC[_pick(CAR_RADIO_TRAFFIC)]
	var effective := _effective_prio(priority, PRIO_RADIO)
	return _enqueue("CarRadio", "RADIO", text, effective, false, false, seed)


## Priorität der Queue (Tests/Diagnose).
func get_queue_size() -> int:
	return _queue.size()

func get_interrupted_count() -> int:
	return _interrupted.size()

func current_channel() -> String:
	return str(_current.get("channel", ""))

func is_busy() -> bool:
	return not _current.is_empty() or not _queue.is_empty()


## Bus-Layout für Tests/Diagnose: {name: {volume_db, effects: [String]}}.
func get_bus_layout() -> Dictionary:
	var out := {}
	for channel in ["PoliceDispatch", "TransitPA", "CarRadio"]:
		var idx := AudioServer.get_bus_index(channel)
		if idx == -1:
			continue
		var effects: Array = []
		for i in AudioServer.get_bus_effect_count(idx):
			var ef := AudioServer.get_bus_effect(idx, i)
			if ef != null:
				effects.append(ef.get_class())
		out[channel] = {
			"volume_db": AudioServer.get_bus_volume_db(idx),
			"send": AudioServer.get_bus_send(idx),
			"effects": effects,
		}
	return out


## Test-Hilfe: beendet die laufende Durchsage sofort (restliche
## Queue wird normal weiterverarbeitet). Kein „Hack“ im Spielpfad —
## Gameplay nutzt nie diese Funktion.
func debug_skip_current() -> void:
	if _current.is_empty():
		return
	_end_current("skipped")


## Queue leeren (Tests/Reset). Laufende Durchsage wird nicht abgewürgt.
func clear_queue() -> void:
	_queue.clear()
	_interrupted.clear()


func stop_all() -> void:
	clear_queue()
	for channel in _players:
		(_players[channel] as AudioStreamPlayer).stop()
	_current = {}


## ------------------------------------------------------------
## Prioritäts-Queue & Wiedergabe
## ------------------------------------------------------------

func _enqueue(channel: String, tag: String, text: String, prio: int, beep: bool,
		gong: bool, seed: int) -> int:
	var stream := _render_line(channel, text, seed)
	if stream == null:
		return -1
	var parts: Array = []
	if beep and _beep_stream != null:
		parts.append(_beep_stream)
		parts.append(_silence(0.06))
	if gong and _gong_stream != null:
		parts.append(_gong_stream)
		parts.append(_silence(0.08))
	parts.append(stream)
	if beep and _static_stream != null:
		parts.append(_silence(0.05))
		parts.append(_static_stream)
	var full := _concat_wavs(parts) if parts.size() > 1 else stream
	var item := {
		"id": _next_id,
		"channel": channel,
		"tag": tag,
		"text": text,
		"prio": prio,
		"stream": full,
		"total": SimVoiceEngine.stream_duration_seconds(full),
	}
	_next_id += 1
	# Hartes Limit: bei Überlauf verwirft die Queue den
	# niedrigstpriorisierten Eintrag (nie die Polizei).
	if _queue.size() >= MAX_QUEUE:
		var worst := _worst_queue_index()
		var worst_prio := int(_queue[worst].get("prio", 0))
		if prio > worst_prio:
			_queue.remove_at(worst)
		else:
			return -1
	# Stabile Einfügung: hinter allen Items mit >= prio (FIFO bei Gleichstand).
	var insert_at := _queue.size()
	for i in _queue.size():
		if int(_queue[i].get("prio", 0)) < prio:
			insert_at = i
			break
	_queue.insert(insert_at, item)
	_preempt_if_needed(prio)
	_pump()
	return int(item["id"])


func _preempt_if_needed(incoming_prio: int) -> void:
	if _current.is_empty():
		return
	var current_prio := int(_current.get("prio", 0))
	if incoming_prio <= current_prio:
		return
	var paused := _current.duplicate()
	_interrupted.push_back(paused)
	broadcast_preempted.emit(str(paused.get("channel", "")), str(paused.get("text", "")))
	_stop_current_playback()
	_current = {}


func _pump() -> void:
	if not _current.is_empty():
		return
	var item: Dictionary = {}
	if not _queue.is_empty():
		item = _queue.pop_front()
	elif not _interrupted.is_empty():
		item = _interrupted.pop_back()
	else:
		return
	var channel := str(item.get("channel", ""))
	var player := _players.get(channel) as AudioStreamPlayer
	if player == null:
		return
	player.stream = item.get("stream") as AudioStreamWAV
	player.play()
	item["time_left"] = float(item.get("total", 1.0))
	_current = item
	broadcast_started.emit(channel, str(item.get("tag", "")), str(item.get("text", "")))


func _process(delta: float) -> void:
	if _current.is_empty():
		return
	var t_left := float(_current.get("time_left", 0.0)) - delta
	_current["time_left"] = t_left
	# Die Uhr ist die harte Wahrheit (finished-Signal ist reiner Bonus).
	if t_left <= 0.0:
		_end_current("done")


func _stop_current_playback() -> void:
	var channel := str(_current.get("channel", ""))
	var player := _players.get(channel) as AudioStreamPlayer
	if player != null:
		player.stop()


func _end_current(_reason: String) -> void:
	var channel := str(_current.get("channel", ""))
	var text := str(_current.get("text", ""))
	_stop_current_playback()
	_current = {}
	broadcast_finished.emit(channel, text)
	_pump()


# ------------------------------------------------------------
# Audio-Rendering & Bus-Setup
# ------------------------------------------------------------

func _render_line(channel: String, text: String, seed: int) -> AudioStreamWAV:
	var effective_seed := seed if seed != 0 else _next_seed()
	var cache_key := "%s:%d:%s" % [channel, effective_seed, text]
	if _voice_cache.has(cache_key):
		return _voice_cache[cache_key] as AudioStreamWAV
	var archetype := "polizei_berlin"
	var overrides: Dictionary = {}
	match channel:
		"PoliceDispatch":
			archetype = "polizei_berlin"
			overrides = {"tempo": 7.6, "base_hz": 96.0, "span_hz": 7.0}
		"TransitPA":
			archetype = "spaeti_besitzer"
			overrides = {"tempo": 4.9, "base_hz": 138.0, "span_hz": 9.0}
		_:
			archetype = "spaeti_besitzer"
			overrides = {"tempo": 5.8, "base_hz": 124.0, "span_hz": 14.0}
	var built := BerlinDialogueBank.build_utterance(archetype, "idle", "ansage", effective_seed, text)
	var engine := SimVoiceEngine.new(effective_seed, archetype, overrides)
	var syl: Array = built.get("syllables", [])
	var stream := engine.render_utterance(syl, "ansage")
	if _voice_cache.size() >= MAX_VOICE_CACHE:
		var keys := _voice_cache.keys()
		_voice_cache.erase(keys[0])
	_voice_cache[cache_key] = stream
	return stream


func _station_name(station_or_node: Variant) -> String:
	if station_or_node is String:
		var s := (station_or_node as String).strip_edges()
		return s if not s.is_empty() else "Kottbusser Tor"
	if station_or_node is Object:
		var obj := station_or_node as Object
		if obj.has_meta("station_name"):
			return str(obj.get_meta("station_name"))
		if obj is Node:
			return (obj as Node).name
	return "Kottbusser Tor"


func _effective_prio(override_prio: int, channel_default: int) -> int:
	return override_prio if override_prio > 0 else channel_default


func _pick(lines: Array) -> int:
	return int(_rng.randf() * float(lines.size()))

func _next_seed() -> int:
	_next_id_internal += 1
	return hash("radio-seed:%d:%d" % [20261204, _next_id_internal])


func _setup_buses() -> void:
	_ensure_bus("PoliceDispatch", -7.0, [
		_make_bandpass(1500.0, 0.75, 2),   # FILTER_18DB
		_make_lofi_crunch(0.32, 3400.0, -2.5),
		_make_compressor(-26.0, 6.0, 80.0, 90.0, 4.0),
	])
	_ensure_bus("TransitPA", -9.0, [
		_make_bandpass(950.0, 0.45, 1),   # FILTER_12DB
		_make_reverb(0.82, 0.42, 0.34, 0.78, 40.0),
		_make_compressor(-22.0, 3.0, 140.0, 220.0, 2.0),
	])
	var eq := AudioEffectEQ6.new()
	eq.set_band_gain_db(0, -9.0)
	eq.set_band_gain_db(1, -4.0)
	eq.set_band_gain_db(2, 1.0)
	eq.set_band_gain_db(3, 5.0)
	eq.set_band_gain_db(4, 2.0)
	eq.set_band_gain_db(5, -7.0)
	_ensure_bus("CarRadio", -5.0, [
		eq,
		_make_compressor(-18.0, 4.5, 250.0, 180.0, 3.0),
	])


func _ensure_bus(bus_name: String, volume_db: float, effects: Array) -> int:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		var new_idx := AudioServer.bus_count
		AudioServer.add_bus(new_idx)
		idx = new_idx
		AudioServer.set_bus_name(idx, bus_name)
	AudioServer.set_bus_volume_db(idx, volume_db)
	AudioServer.set_bus_send(idx, "Master")
	if AudioServer.get_bus_effect_count(idx) == 0:
		for ef in effects:
			if ef is AudioEffect:
				AudioServer.add_bus_effect(idx, ef as AudioEffect)
	return idx


func _make_bandpass(cutoff_hz: float, resonance: float, filter_db: int) -> AudioEffectBandPassFilter:
	var f := AudioEffectBandPassFilter.new()
	f.cutoff_hz = cutoff_hz
	f.resonance = clampf(resonance, 0.0, 1.0)
	# FilterDB: 0=6 dB/Okt … 3=24 dB/Okt.
	f.db = clampi(filter_db, 0, 3)
	return f

func _make_lofi_crunch(drive: float, keep_hf_hz: float,
		post_gain_db: float) -> AudioEffectDistortion:
	var d := AudioEffectDistortion.new()
	d.mode = AudioEffectDistortion.MODE_LOFI
	d.drive = clampf(drive, 0.0, 1.0)
	d.keep_hf_hz = clampf(keep_hf_hz, 1.0, 20000.0)
	d.post_gain = clampf(post_gain_db, -80.0, 24.0)
	return d

func _make_compressor(threshold_db: float, ratio: float, attack_us: float,
		release_ms: float, gain_db: float) -> AudioEffectCompressor:
	var c := AudioEffectCompressor.new()
	c.threshold = clampf(threshold_db, -60.0, 0.0)
	c.ratio = clampf(ratio, 1.0, 48.0)
	c.attack_us = clampf(attack_us, 20.0, 2000.0)
	c.release_ms = clampf(release_ms, 20.0, 2000.0)
	c.gain = clampf(gain_db, -20.0, 20.0)
	return c

func _make_reverb(room: float, damping: float, wet: float, dry: float,
		predelay_ms: float) -> AudioEffectReverb:
	var r := AudioEffectReverb.new()
	r.room_size = clampf(room, 0.0, 1.0)
	r.damping = clampf(damping, 0.0, 1.0)
	r.wet = clampf(wet, 0.0, 1.0)
	r.dry = clampf(dry, 0.0, 1.0)
	r.spread = 0.85
	r.predelay_msec = clampf(predelay_ms, 20.0, 500.0)
	return r


# --- Kleine PCM-Helfer (Beep/Gong/Statik, 22050 Hz mono) ---

func _make_beep(freq: float, dur: float, amp: float) -> AudioStreamWAV:
	var n := maxi(int(dur * RATE), 16)
	var out := PackedInt32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		var env := (1.0 - exp(-t / 0.008)) * exp(-3.0 * t / dur)
		out[i] = int(clampf(sin(TAU * freq * t) * env * amp, -1.0, 0.999) * 32767.0)
	return _to_wav(out)


func _make_gong(dur: float) -> AudioStreamWAV:
	var n := maxi(int(dur * RATE), 16)
	var out := PackedInt32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		var prog := t / dur
		var env := (1.0 - exp(-t / 0.01)) * exp(-2.6 * prog)
		var s := sin(TAU * 660.0 * t) * 0.55 + sin(TAU * 990.0 * t + 0.4) * 0.3
		s += sin(TAU * 1320.0 * t + 1.1) * 0.15
		out[i] = int(clampf(s * env * 0.5, -1.0, 0.999) * 32767.0)
	return _to_wav(out)


func _make_static(dur: float, amp: float) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4471
	var n := maxi(int(dur * RATE), 16)
	var out := PackedInt32Array()
	out.resize(n)
	for i in n:
		var prog := float(i) / float(n)
		var env := (1.0 - prog) * (1.0 - prog)
		out[i] = int(clampf((rng.randf() * 2.0 - 1.0) * env * amp, -1.0, 0.999) * 32767.0)
	return _to_wav(out)


func _silence(dur: float) -> AudioStreamWAV:
	var n := maxi(int(dur * RATE), 1)
	var out := PackedInt32Array()
	out.resize(n)
	return _to_wav(out)


func _concat_wavs(parts: Array) -> AudioStreamWAV:
	var total := 0
	var decoded: Array = []
	for part in parts:
		var wav := part as AudioStreamWAV
		if wav == null:
			decoded.append(PackedInt32Array())
			continue
		var data := wav.data
		var frames := data.size() / 2
		var chunk := PackedInt32Array()
		chunk.resize(frames)
		for i in frames:
			chunk[i] = data.decode_s16(i * 2)
		decoded.append(chunk)
		total += frames
	var out := PackedInt32Array()
	out.resize(total)
	var pos := 0
	for chunk in decoded:
		for i in (chunk as PackedInt32Array).size():
			out[pos + i] = chunk[i]
		pos += (chunk as PackedInt32Array).size()
	return _to_wav(out)


func _to_wav(samples: PackedInt32Array) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, samples[i])
	wav.data = bytes
	return wav


func _worst_queue_index() -> int:
	var worst := 0
	var worst_prio := int(_queue[0].get("prio", 0))
	for i in range(1, _queue.size()):
		var p := int(_queue[i].get("prio", 0))
		if p < worst_prio:
			worst_prio = p
			worst = i
	return worst
