class_name RadioGenReggae
extends RefCounted
## ============================================================
## RadioGenReggae — Reggae/Dancehall (Phase 86)
## ------------------------------------------------------------
## Offbeat-Skank (Orgel) mit Dub-Echo, Sub-Bass, Melodica-Lead im Refrain.
## Drei Varianten je nach Seed: One-Drop (75 BPM), Steppers (75 BPM),
## Dancehall/Dembow (96 BPM).
## ============================================================

const BPM_ROOTS := 75.0
const BPM_DANCEHALL := 96.0
## Akkordfolge: C – Am – F – G (MIDI)
const PROG := [[60, 64, 67], [57, 60, 64], [53, 57, 60], [55, 59, 62]]
const LEAD := [72, 76, 79, 76, 74, 72, 69, 72]
const LEAD_STEPS := [0, 4, 6, 8, 12, 14]
const VARIANTS := ["One-Drop", "Steppers", "Dancehall"]


static func variant(seed: int) -> int:
	return posmod(seed, 3)


static func bpm_for(seed: int) -> float:
	return BPM_DANCEHALL if variant(seed) == 2 else BPM_ROOTS


static func variant_name(seed: int) -> String:
	return VARIANTS[variant(seed)]


static func render(seed: int, bars: int) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 4409 + 75
	var v := variant(seed)
	var bpm := bpm_for(seed)
	var beat := 60.0 / bpm
	var step := beat / 4.0
	var total := bars * 4.0 * beat
	var drums := RadioSynth.buffer(total)
	var low := RadioSynth.buffer(total)
	var skank := RadioSynth.buffer(total)
	var lead := RadioSynth.buffer(total)
	var kick := RadioSynth.kick(0.3, 120.0, 44.0, 0.25, rng)
	var snr := RadioSynth.snare(0.2, 200.0, 0.7, rng)
	var rim := RadioSynth.rim()
	var hat := RadioSynth.hat(0.045, 80.0, rng)
	for bar in bars:
		var t0 := bar * 4.0 * beat
		var ch: Array = PROG[bar % PROG.size()]
		var root := RadioSynth.hz(int(ch[0]) - 24)
		for s in 16:
			var t := t0 + s * step
			if v == 0:      # One-Drop: Kick auf 3, Snare auf 4, Rim auf 2
				if s == 8:
					RadioSynth.mix(drums, kick, t, 0.95)
				if s == 12:
					RadioSynth.mix(drums, snr, t, 0.7)
				if s == 4:
					RadioSynth.mix(drums, rim, t, 0.35)
			elif v == 1:    # Steppers: Kick auf 1 und 3, Snare auf 2 und 4
				if s == 0 or s == 8:
					RadioSynth.mix(drums, kick, t, 0.95)
				if s == 4 or s == 12:
					RadioSynth.mix(drums, snr, t, 0.7)
			else:           # Dancehall (Dembow): Kick 1, "und" von 2, "und" von 3
				if s == 0 or s == 6 or s == 11:
					RadioSynth.mix(drums, kick, t, 0.95)
				if s == 4 or s == 8 or s == 12 or s == 14:
					RadioSynth.mix(drums, snr, t, 0.6)
			if s % 2 == 0:
				RadioSynth.mix(drums, hat, t, 0.2 if s % 4 == 0 else 0.13)
			if s % 4 == 2:   # Skank auf den Offbeats
				var freqs := []
				for n in ch:
					freqs.append(RadioSynth.hz(int(n)))
				RadioSynth.mix(skank, RadioSynth.organ(freqs, 0.13, 20.0), t, 0.34)
			var bass_hit := false
			if v == 2:
				bass_hit = s == 0 or s == 6 or s == 11
			else:
				bass_hit = s == 0 or s == 8 or s == 10 or s == 14
			if bass_hit:
				var f := root
				if s == 10 or s == 14:
					f = root * 1.5   # Quinte
				RadioSynth.mix(low, RadioSynth.bass(f, step * 1.8, 210.0, 1.2), t, 0.8)
		# Refrain (Melodica) in den Takten 4–11
		var b16 := bar % 16
		if b16 >= 4 and b16 < 12:
			for k in LEAD_STEPS.size():
				var n := int(LEAD[(k + bar * 2) % LEAD.size()])
				RadioSynth.mix(lead, RadioSynth.lead(RadioSynth.hz(n), step * 1.6, 0.008, 0.25),
						t0 + LEAD_STEPS[k] * step, 0.26)
	RadioSynth.delay(skank, step * 3.0, 0.45, 0.5, 1800.0)
	RadioSynth.delay(lead, step * 3.0, 0.35, 0.3, 2400.0)
	var out := RadioSynth.buffer(total)
	RadioSynth.mix(out, drums, 0.0, 1.0)
	RadioSynth.mix(out, low, 0.0, 0.9)
	RadioSynth.mix(out, skank, 0.0, 0.8)
	RadioSynth.mix(out, lead, 0.0, 0.8)
	RadioSynth.master(out, 1.25, 0.9)
	return out
