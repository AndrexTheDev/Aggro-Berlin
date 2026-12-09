class_name RadioSynth
extends RefCounted
## ============================================================
## RadioSynth — Bausteine der prozeduralen Musik (Phase 86)
## ------------------------------------------------------------
## Oszillatoren, Filter, Hüllkurven, Drum-One-Shots und Effekte auf
## PackedFloat32Array (mono, 22050 Hz, Wertebereich etwa ±1).
## Alle Funktionen sind statisch und ohne Zustand: gleiche Eingaben
## (inkl. RNG-Seed) ergeben immer dieselben Samples.
## ============================================================

const RATE := 22050


## Leerer Puffer mit fester Länge (Sekunden).
static func buffer(seconds: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(maxi(1, int(seconds * RATE)))
	b.fill(0.0)
	return b


## Mischt src (ab Index 0) mit gain an die Stelle at (Sekunden) in dst.
static func mix(dst: PackedFloat32Array, src: PackedFloat32Array, at: float, gain: float = 1.0) -> void:
	var o := maxi(0, int(at * RATE))
	var n := mini(src.size(), dst.size() - o)
	for i in n:
		dst[o + i] += src[i] * gain


## Zeit eines 16tel-Schritts in Sekunden; swing verzögert die ungeraden Schritte.
static func step_s(bpm: float, step: int, swing: float = 0.0) -> float:
	var s := 60.0 / bpm / 4.0
	var t := step * s
	if swing > 0.0 and (step % 2) == 1:
		t += s * swing
	return t


## MIDI-Note -> Frequenz (A4 = 69 = 440 Hz).
static func hz(midi: int) -> float:
	return 440.0 * pow(2.0, (midi - 69) / 12.0)


## Weißes Rauschen.
static func noise(rng: RandomNumberGenerator, dur: float) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var b := PackedFloat32Array()
	b.resize(n)
	for i in n:
		b[i] = rng.randf() * 2.0 - 1.0
	return b


# ------------------------------------------------------------
# Filter (arbeiten im übergebenen Puffer)
# ------------------------------------------------------------

static func lowpass(b: PackedFloat32Array, hz: float) -> void:
	var a := 1.0 - exp(-TAU * hz / RATE)
	var y := 0.0
	for i in b.size():
		y += a * (b[i] - y)
		b[i] = y


static func highpass(b: PackedFloat32Array, hz: float) -> void:
	var a := 1.0 - exp(-TAU * hz / RATE)
	var y := 0.0
	for i in b.size():
		y += a * (b[i] - y)
		b[i] -= y


## Resonanter Tiefpass (Zustandsvariablenfilter) mit Hüllkurve auf der Grenzfrequenz.
static func svf_lowpass(b: PackedFloat32Array, base_hz: float, env_hz: float, res: float, decay: float) -> void:
	var low := 0.0
	var band := 0.0
	var top := RATE * 0.16   # Stabilitätsgrenze des Filters
	for i in b.size():
		var t := float(i) / RATE
		var f := 2.0 * sin(PI * minf(base_hz + env_hz * exp(-t * decay), top) / RATE)
		low += f * band
		var high := b[i] - low - res * band
		band += f * high
		b[i] = low


# ------------------------------------------------------------
# Drum-One-Shots
# ------------------------------------------------------------

## Kick: Sinus mit Tonhöhenabfall (f0 -> f1), kurzem Klick, exponentiellem Abklingen.
static func kick(dur: float, f0: float, f1: float, click: float, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var b := PackedFloat32Array()
	b.resize(n)
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		ph += TAU * (f1 + (f0 - f1) * exp(-t * 38.0)) / RATE
		b[i] = sin(ph) * exp(-t * (5.5 / dur)) * minf(1.0, t * 900.0)
	var cn := mini(n, int(0.004 * RATE))
	for i in cn:
		b[i] += (rng.randf() * 2.0 - 1.0) * click * (1.0 - float(i) / cn)
	return b


## Snare: Ton (mit kurzem Pitch-Drop) plus Rauschen.
static func snare(dur: float, tone_hz: float, noise_amp: float, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var b := PackedFloat32Array()
	b.resize(n)
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		ph += TAU * tone_hz * (1.0 + 0.6 * exp(-t * 60.0)) / RATE
		b[i] = sin(ph) * exp(-t * 22.0) * 0.6 + (rng.randf() * 2.0 - 1.0) * exp(-t * 16.0) * noise_amp
	return b


## Clap: drei kurze Rauschschläge, dann der Nachhall.
static func clap(dur: float, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var b := PackedFloat32Array()
	b.resize(n)
	var burst := 0.011
	for i in n:
		var t := float(i) / RATE
		var e := 0.0
		if t < burst:
			e = exp(-t * 240.0)
		elif t < 2.0 * burst:
			e = exp(-(t - burst) * 240.0)
		elif t < 3.0 * burst:
			e = exp(-(t - 2.0 * burst) * 240.0)
		else:
			e = 0.85 * exp(-(t - 3.0 * burst) * 26.0)
		b[i] = (rng.randf() * 2.0 - 1.0) * e
	highpass(b, 500.0)
	lowpass(b, 3500.0)
	return b


## Hi-Hat: hochpassgefiltertes Rauschen mit schnellem Abklingen.
static func hat(dur: float, decay: float, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var b := PackedFloat32Array()
	b.resize(n)
	for i in n:
		b[i] = (rng.randf() * 2.0 - 1.0) * exp(-float(i) / RATE * decay)
	highpass(b, 6000.0)
	highpass(b, 4000.0)
	return b


## Rimshot: kurzer Doppelton.
static func rim() -> PackedFloat32Array:
	var n := int(0.06 * RATE)
	var b := PackedFloat32Array()
	b.resize(n)
	for i in n:
		var t := float(i) / RATE
		b[i] = (sin(TAU * 1700.0 * t) + 0.6 * sin(TAU * 420.0 * t)) * exp(-t * 90.0) * 0.7
	return b


# ------------------------------------------------------------
# Tonale Stimmen
# ------------------------------------------------------------

## Bass: Sägezahn + Sinus durch Tiefpass, weich übersteuert (runder Sub).
static func bass(freq: float, dur: float, cutoff: float, drive: float) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var b := PackedFloat32Array()
	b.resize(n)
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		ph += freq / RATE
		if ph >= 1.0:
			ph -= 1.0
		var env := minf(1.0, t * 400.0) * minf(1.0, (dur - t) * 60.0)
		var x := (ph * 2.0 - 1.0) * 0.55 + sin(TAU * ph) * 0.8
		b[i] = x * drive * env
	lowpass(b, cutoff)
	for i in n:
		b[i] = b[i] / (1.0 + absf(b[i]))
	return b


## Akkord: je Note zwei verstimmte Sägezähne durch Tiefpass, exponentielles Abklingen.
static func chord(freqs: Array, dur: float, cutoff: float, decay: float, detune: float = 0.004) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var b := PackedFloat32Array()
	b.resize(n)
	var m := freqs.size()
	var ph := PackedFloat32Array()
	ph.resize(m * 2)
	ph.fill(0.0)
	var inv := 1.0 / RATE
	for i in n:
		var t := float(i) * inv
		var s := 0.0
		for k in m:
			var f := float(freqs[k])
			var p0 := ph[k * 2] + f * (1.0 - detune) * inv
			var p1 := ph[k * 2 + 1] + f * (1.0 + detune) * inv
			if p0 >= 1.0:
				p0 -= 1.0
			if p1 >= 1.0:
				p1 -= 1.0
			ph[k * 2] = p0
			ph[k * 2 + 1] = p1
			s += (p0 * 2.0 - 1.0) + (p1 * 2.0 - 1.0)
		b[i] = s / (m * 2.0) * minf(1.0, t * 300.0) * exp(-t * decay)
	lowpass(b, cutoff)
	return b


## Orgel: additive Sinus-Teiltöne (1, 2, 3) mit schnellem Abklingen.
static func organ(freqs: Array, dur: float, decay: float) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var b := PackedFloat32Array()
	b.resize(n)
	var m := freqs.size()
	var inv := 1.0 / RATE
	for i in n:
		var t := float(i) * inv
		var s := 0.0
		for k in m:
			var w := TAU * float(freqs[k]) * t
			s += sin(w) + 0.5 * sin(w * 2.0) + 0.25 * sin(w * 3.0)
		b[i] = s / m * 0.55 * minf(1.0, t * 500.0) * exp(-t * decay)
	return b


## Lead: Sinus mit Obertonanteil und einschwingendem Vibrato.
static func lead(freq: float, dur: float, vib: float = 0.0, bright: float = 0.3) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var b := PackedFloat32Array()
	b.resize(n)
	var ph := 0.0
	var inv := 1.0 / RATE
	for i in n:
		var t := float(i) * inv
		ph += TAU * freq * (1.0 + vib * sin(TAU * 5.5 * t) * minf(1.0, t * 4.0)) * inv
		var env := minf(1.0, t * 60.0) * minf(1.0, (dur - t) * 25.0)
		b[i] = (sin(ph) + bright * sin(ph * 2.0) + bright * 0.5 * sin(ph * 3.0)) * env * 0.6
	return b


## Acid-Note: Sägezahn durch resonanten Tiefpass; accent = mehr Filterhub.
static func acid(freq: float, dur: float, cutoff: float, accent: bool) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var b := PackedFloat32Array()
	b.resize(n)
	var ph := 0.0
	var tail := 0.004 * RATE
	for i in n:
		ph += freq / RATE
		if ph >= 1.0:
			ph -= 1.0
		b[i] = (ph * 2.0 - 1.0) * minf(1.0, float(n - i) / tail)
	svf_lowpass(b, cutoff, 2200.0 if accent else 1100.0, 0.28, 26.0)
	return b


# ------------------------------------------------------------
# Effekte und Geräusche
# ------------------------------------------------------------

## Scratch: Rauschen durch Bandpass, dessen Frequenz schnell auf- und abwandert.
static func scratch(dur: float, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var b := PackedFloat32Array()
	b.resize(n)
	var low := 0.0
	var band := 0.0
	for i in n:
		var t := float(i) / RATE
		var f := 2.0 * sin(PI * (900.0 + 1800.0 * absf(sin(TAU * 7.0 * t))) / RATE)
		low += f * band
		var high := (rng.randf() * 2.0 - 1.0) - low - 0.35 * band
		band += f * high
		b[i] = band * minf(1.0, t * 200.0) * minf(1.0, (dur - t) * 40.0)
	return b


## Vinyl-Knistern: seltene Impulse (density pro Sekunde) plus leises Rauschen.
static func crackle(dur: float, density: float, amp: float, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var b := PackedFloat32Array()
	b.resize(n)
	var p := density / RATE
	for i in n:
		if rng.randf() < p:
			b[i] = (rng.randf() * 2.0 - 1.0) * amp
		else:
			b[i] = (rng.randf() * 2.0 - 1.0) * amp * 0.02
	lowpass(b, 5000.0)
	return b


## Riser: Rauschen, dessen Filter mit der Zeit immer weiter öffnet.
static func riser(dur: float, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var b := PackedFloat32Array()
	b.resize(n)
	var y := 0.0
	for i in n:
		var k := float(i) / n
		var a := 1.0 - exp(-TAU * (200.0 + 7000.0 * k * k) / RATE)
		y += a * ((rng.randf() * 2.0 - 1.0) - y)
		b[i] = y * k * k * 1.5
	return b


## Echo (Dub-Delay) auf dem ganzen Puffer; time in Sekunden, feedback/wet 0..1.
static func delay(b: PackedFloat32Array, time: float, feedback: float, wet: float, lp_hz: float = 2500.0) -> void:
	var d := maxi(1, int(time * RATE))
	var n := b.size()
	var line := PackedFloat32Array()
	line.resize(d)
	line.fill(0.0)
	var w := 0
	var y := 0.0
	var a := 1.0 - exp(-TAU * lp_hz / RATE)
	for i in n:
		y += a * (line[w] - y)   # jedes Echo wird dumpfer
		line[w] = b[i] + y * feedback
		b[i] += y * wet
		w += 1
		if w >= d:
			w = 0


## Sidechain: dämpft den Puffer nach jedem Kick (times in Sekunden) kurz ab.
static func duck(b: PackedFloat32Array, times: PackedFloat32Array, depth: float, release: float) -> void:
	var n := b.size()
	var k := 0
	var g := 1.0
	var rel := exp(-1.0 / (release * RATE))
	var inv := 1.0 / RATE
	for i in n:
		var t := float(i) * inv
		while k < times.size() and times[k] <= t:
			g = 1.0 - depth
			k += 1
		b[i] *= g
		g = 1.0 - (1.0 - g) * rel


## Summenbearbeitung: weiches Übersteuern, dann Spitzen auf target_peak normieren.
static func master(b: PackedFloat32Array, drive: float, target_peak: float = 0.92) -> void:
	var peak := 0.0
	for i in b.size():
		var x := b[i] * drive
		var y := x / (1.0 + absf(x))
		b[i] = y
		peak = maxf(peak, absf(y))
	if peak > 0.0001:
		var g := target_peak / peak
		for i in b.size():
			b[i] *= g


## Puffer als 16-bit-Mono-WAV; loop = Endlosschleife über den ganzen Track.
static func to_wav(b: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var n := b.size()
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i in n:
		bytes.encode_s16(i * 2, int(clampf(b[i], -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = bytes
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = n
	return wav
