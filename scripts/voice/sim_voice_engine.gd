class_name SimVoiceEngine
extends RefCounted
## ============================================================
## SimVoiceEngine — Prozedurale „Simlinerisch“-Stimmen (Phase Audio)
## ------------------------------------------------------------
## Rendert Silbenfolgen als mono 16-bit-PCM (22050 Hz, wie SoundLib):
## Grundfrequenz mit Silben-Wanderung, Obertöne 1–6 mit Formant-Tilt,
## Vibrato + Am-Flutter (Sims-Feel), Atem-Rauschanteil (grain),
## fallende Berliner End-Silbe (-18 %, längeres Abklingen).
## ------------------------------------------------------------
## Determinismus: Gleiche (voice_seed, Archetyp) -> gleiche Stimme;
## gleiche Silbenliste -> identische PCM-Bytes. Kein Seed -> niemals
## wiederholbar; voice_seed = 0 bedeutet „Auto“ (siehe VoiceManager).
## ------------------------------------------------------------
## KOSTEN: einmalig ~1 WAV-Allokation pro Äußerung (32–220 KB);
## Synthese O(samples) ≈ 44k–180k Ops — nur bei Äußerungsstart.
## Kein Node, kein Bus nötig; Wiedergabe macht der VoiceManager.
## ============================================================

const RATE := 22050
## 6 Obertöne, Gewichtung fällt mit tilt ab (1 = neutral, >1 = heller).
const HARMONIC_WEIGHTS := [1.0, 0.58, 0.38, 0.24, 0.13, 0.07]
const MIN_SYLLABLE_S := 0.085
const MAX_SYLLABLE_S := 0.40

var voice_seed: int = 0
var archetype: String = "kiez_passant"
var profile: Dictionary = {}


func _init(p_voice_seed: int = 0, p_archetype: String = "kiez_passant",
		p_overrides: Dictionary = {}) -> void:
	voice_seed = p_voice_seed
	if BerlinDialogueBank.ARCHETYPE_PROFILE.has(p_archetype):
		archetype = p_archetype
	else:
		archetype = "kiez_passant"
	profile = compute_profile(voice_seed, archetype)
	for k in p_overrides:
		profile[k] = p_overrides[k]


## Deterministisches Stimmprofil aus Seed + Archetyp (±16 % Grundton,
## ±10 % Tempo, Formant-Tilt, Vibrato, Grain — Berliner Stimmen-Palette).
static func compute_profile(seed: int, arch: String) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("simvoice:%d:%s" % [seed, arch])
	var base := BerlinDialogueBank.archetype_profile(arch)
	var span := float(base.get("span_hz", 15.0))
	return {
		"base_hz": float(base.get("base_hz", 118.0)) * (0.88 + rng.randf() * 0.32),
		"span_hz": span,
		"tempo": float(base.get("tempo", 5.6)) * (0.92 + rng.randf() * 0.22),
		"grain": float(base.get("grain", 0.32)),
		"pause": float(base.get("pause", 0.16)),
		"emphasis": float(base.get("emphasis", 0.5)),
		"vibrato_hz": 4.2 + rng.randf() * 3.2,
		"vibrato_depth": 5.0 + rng.randf() * 9.0,
		"breath": 0.05 + rng.randf() * 0.07,
		"tilt": 0.85 + rng.randf() * 0.35,
		"flutter_hz": 3.0 + rng.randf() * 1.6,
	}


## Silben-Dauer (s) für gegebenes Tempo. Geteilte Konstante mit
## BerlinDialogueBank.estimate_duration — hält Schätzung und Render
## in derselben Größenordnung.
static func syllable_duration(tempo: float, stressed: bool) -> float:
	var base := clampf(0.37 / clampf(tempo, 0.5, 20.0), MIN_SYLLABLE_S, MAX_SYLLABLE_S)
	# Betonung = länger ziehen; Kurzsilben-Lücke zum nächsten Silbenkern.
	return base * (1.16 if stressed else 0.92)


## Haupt-Einstieg: Silbenliste -> AudioStreamWAV (22050 Hz mono 16-bit).
func render_utterance(syllables: Array, mood: String = "neutral") -> AudioStreamWAV:
	var mood_cfg := BerlinDialogueBank.mood_tuning(mood)
	var tempo := float(profile.get("tempo", 5.6)) * float(mood_cfg.get("tempo_mul", 1.0))
	var pitch_shift := float(mood_cfg.get("pitch_shift", 1.0))
	var dyn := float(mood_cfg.get("dyn", 1.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("simvoice-render:%d:%s:%s" % [voice_seed, archetype, "-".join(syllables)])
	var stress_every := 2 + rng.randi() % 3
	var stress_offset := rng.randi() % stress_every

	var out := PackedInt32Array()
	for i in syllables.size():
		var stressed := (i % stress_every) == stress_offset
		var is_last := i == syllables.size() - 1
		var f0 := float(profile.get("base_hz", 118.0)) * pitch_shift
		f0 *= 1.17 if stressed else 0.94
		if is_last:
			f0 *= 0.84    # fallende Berliner Endung
		f0 += rng.randf_range(-0.35, 0.35) * float(profile.get("span_hz", 15.0))
		f0 = clampf(f0, 55.0, 520.0)
		var seg := _synth_syllable(f0, syllable_duration(tempo, stressed), dyn,
			stressed, is_last, rng)
		out = _append(out, seg)
		if not is_last:
			var pause := 0.014 + (0.042 if rng.randf() < float(profile.get("pause", 0.16)) else 0.0)
			out = _append(out, _silence(pause))
	return _to_wav(out)


## Dauer in Sekunden des erzeugten Streams (ohne Node-Zugriff).
static func stream_duration_seconds(stream: AudioStreamWAV) -> float:
	if stream == null:
		return 0.0
	var bytes_per_frame := 1 if stream.format == AudioStreamWAV.FORMAT_8_BITS else 2
	var chans := 2 if stream.stereo else 1
	return float(stream.data.size()) / float(bytes_per_frame * chans * stream.mix_rate)


## ------------------------------------------------------------
## Synthese-Innereien
## ------------------------------------------------------------

func _synth_syllable(f0: float, dur: float, dyn: float, stressed: bool,
		is_last: bool, rng: RandomNumberGenerator) -> PackedInt32Array:
	var n := maxi(int(dur * RATE), 64)
	var out := PackedInt32Array()
	out.resize(n)
	var vib_hz := float(profile.get("vibrato_hz", 5.4))
	var vib_depth := float(profile.get("vibrato_depth", 9.0))
	var flutter_hz := float(profile.get("flutter_hz", 3.6))
	var breath := float(profile.get("breath", 0.08))
	var tilt := float(profile.get("tilt", 1.0))
	var grain := float(profile.get("grain", 0.3))
	var formant := float(profile.get("formant", 1.0)) if profile.has("formant") else 1.0
	# Betonung = mehr Dynamik; Endsilbe klingt länger aus (deutscher Auslaut).
	var amp := 0.40 * (1.22 if stressed else 1.0) * dyn
	var decay_k := 1.15 if is_last else 2.15
	var phase := 0.0
	var harmonic_phase: Array = []
	for k in 7:
		harmonic_phase.append(rng.randf() * TAU)
	for i in n:
		var t := float(i) / RATE
		var prog := float(i) / float(n)
		# Vibrato + leichtes Frequenz-Abdriften (lebendige Stimme).
		var freq := f0 * (1.0 + sin(TAU * vib_hz * t) * vib_depth / 240.0)
		phase += TAU * freq / RATE
		var attack := 1.0 - exp(-t / 0.011)
		var env := attack * exp(-decay_k * pow(prog, 1.35))
		var flutter := 1.0 + 0.12 * sin(TAU * flutter_hz * t + 1.3)
		var s := 0.0
		for k in 6:
			var w: float = HARMONIC_WEIGHTS[k]
			if k >= 2:
				w *= pow(tilt, float(k - 1) * 0.9)   # Formant-Tilt über Obertöne
				w *= (0.75 + 0.5 * formant) if k <= 3 else 1.0
			# 2. Oberton minimal inharmonisch (brummige Berliner Kehle).
			var ratio := float(k + 1) * (1.008 if k == 1 else 1.0)
			s += sin(phase * ratio + float(harmonic_phase[k])) * w
		# Atem-Grain (Rauschen, tongebunden).
		s += (rng.randf() * 2.0 - 1.0) * breath * grain * (0.6 + 0.4 * env)
		s *= amp * env * flutter
		# Weiches Clipping hält die Stimme präsent, ohne hart zu zerren.
		out[i] = int(clampf(tanh(s * 1.18) / tanh(1.18), -1.0, 0.999) * 32767.0)
	return out


func _silence(dur: float) -> PackedInt32Array:
	var n := maxi(int(dur * RATE), 1)
	var out := PackedInt32Array()
	out.resize(n)   # resize füllt mit 0 (Stille)
	return out


func _append(dst: PackedInt32Array, src: PackedInt32Array) -> PackedInt32Array:
	if src.is_empty():
		return dst
	var out := PackedInt32Array()
	out.resize(dst.size() + src.size())
	for i in dst.size():
		out[i] = dst[i]
	for j in src.size():
		out[dst.size() + j] = src[j]
	return out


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
