class_name RadioAudio
extends RefCounted
## ============================================================
## RadioAudio — Klang-Erzeugung des Funk- und Durchsage-Systems
## ------------------------------------------------------------
## Aus RadioCommsSystem ausgelagert (2026-12-07, Audit „Monolith“): die
## Bus-Effekte und die kleinen PCM-Helfer (Beep, Gong, Statik, Stille,
## WAV-Zusammenbau) sind reine Funktionen ohne Systemzustand.
## ============================================================

const RATE := SimVoiceEngine.RATE

static func make_bandpass(cutoff_hz: float, resonance: float, filter_db: int) -> AudioEffectBandPassFilter:
	var f := AudioEffectBandPassFilter.new()
	f.cutoff_hz = cutoff_hz
	f.resonance = clampf(resonance, 0.0, 1.0)
	# FilterDB: 0=6 dB/Okt … 3=24 dB/Okt.
	f.db = clampi(filter_db, 0, 3)
	return f

static func make_lofi_crunch(drive: float, keep_hf_hz: float,
		post_gain_db: float) -> AudioEffectDistortion:
	var d := AudioEffectDistortion.new()
	d.mode = AudioEffectDistortion.MODE_LOFI
	d.drive = clampf(drive, 0.0, 1.0)
	d.keep_hf_hz = clampf(keep_hf_hz, 1.0, 20000.0)
	d.post_gain = clampf(post_gain_db, -80.0, 24.0)
	return d

static func make_compressor(threshold_db: float, ratio: float, attack_us: float,
		release_ms: float, gain_db: float) -> AudioEffectCompressor:
	var c := AudioEffectCompressor.new()
	c.threshold = clampf(threshold_db, -60.0, 0.0)
	c.ratio = clampf(ratio, 1.0, 48.0)
	c.attack_us = clampf(attack_us, 20.0, 2000.0)
	c.release_ms = clampf(release_ms, 20.0, 2000.0)
	c.gain = clampf(gain_db, -20.0, 20.0)
	return c

static func make_reverb(room: float, damping: float, wet: float, dry: float,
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

static func make_beep(freq: float, dur: float, amp: float) -> AudioStreamWAV:
	var n := maxi(int(dur * RATE), 16)
	var out := PackedInt32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		var env := (1.0 - exp(-t / 0.008)) * exp(-3.0 * t / dur)
		out[i] = int(clampf(sin(TAU * freq * t) * env * amp, -1.0, 0.999) * 32767.0)
	return to_wav(out)


static func make_gong(dur: float) -> AudioStreamWAV:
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
	return to_wav(out)


static func make_static(dur: float, amp: float) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4471
	var n := maxi(int(dur * RATE), 16)
	var out := PackedInt32Array()
	out.resize(n)
	for i in n:
		var prog := float(i) / float(n)
		var env := (1.0 - prog) * (1.0 - prog)
		out[i] = int(clampf((rng.randf() * 2.0 - 1.0) * env * amp, -1.0, 0.999) * 32767.0)
	return to_wav(out)


static func silence(dur: float) -> AudioStreamWAV:
	var n := maxi(int(dur * RATE), 1)
	var out := PackedInt32Array()
	out.resize(n)
	return to_wav(out)


static func concat_wavs(parts: Array) -> AudioStreamWAV:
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
	return to_wav(out)


static func to_wav(samples: PackedInt32Array) -> AudioStreamWAV:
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
