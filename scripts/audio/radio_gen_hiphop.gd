class_name RadioGenHipHop
extends RefCounted
## ============================================================
## RadioGenHipHop — 90er Berliner Untergrund-HipHop (Phase 86)
## ------------------------------------------------------------
## Boom-Bap mit Swing (90 BPM), staubige Rhodes-Akkorde, Sub-Bass auf den
## Kick-Schlägen, Vinyl-Knistern, Scratch und Orchester-Hit im Hook.
## Aufbau: 2 Takte Intro, dann abwechselnd 4 Takte Strophe / 4 Takte Hook.
## ============================================================

const BPM := 90.0
const SWING := 0.16
const KICKS := ["x..x..x...x.x...", "x.....x..x..x...", "x..x....x.x....."]
const HATS := ["x.x.x.x.x.x.x.x.", "x.x.x.xxx.x.x.xx"]
## Akkordfolge in A-Moll: Am7 – Fmaj7 – Dm7 – Em7 (MIDI)
const PROG := [[57, 60, 64, 67], [53, 57, 60, 64], [50, 53, 57, 60], [52, 55, 59, 62]]
const LEAD := [69, 72, 74, 76, 74, 72, 69, 67]
const LEAD_STEPS := [0, 3, 6, 8, 11, 14]


static func render(seed: int, bars: int) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 7919 + 90
	var beat := 60.0 / BPM
	var total := bars * 4.0 * beat
	var drums := RadioSynth.buffer(total)
	var music := RadioSynth.buffer(total)
	var fx := RadioSynth.buffer(total)
	var kick := RadioSynth.kick(0.34, 140.0, 46.0, 0.45, rng)
	var snr := RadioSynth.snare(0.24, 185.0, 0.8, rng)
	var hat := RadioSynth.hat(0.05, 90.0, rng)
	var ohat := RadioSynth.hat(0.22, 16.0, rng)
	var stab := RadioSynth.chord([69, 76, 81, 84], 0.4, 2600.0, 8.0, 0.006)
	var kicks: String = KICKS[seed % KICKS.size()]
	var hats: String = HATS[floori(seed / 2.0) % HATS.size()]
	var kick_times := PackedFloat32Array()
	for bar in bars:
		var t0 := bar * 4.0 * beat
		var intro := bar < 2
		var hook := bar >= 2 and (floori((bar - 2) / 4.0) % 2) == 1
		var fill := bar == bars - 1   # letzter Takt: Schlagzeug setzt aus
		for s in 16:
			var t := t0 + RadioSynth.step_s(BPM, s, SWING)
			if kicks[s] == "x" and not (fill and s >= 12):
				RadioSynth.mix(drums, kick, t, 0.95)
				kick_times.append(t)
			if (s == 4 or s == 12) and not fill:
				RadioSynth.mix(drums, snr, t, 0.8)
			if hats[s] == "x":
				RadioSynth.mix(drums, hat, t, 0.3 if s % 4 == 0 else 0.2)
			if s == 14 and bar % 4 == 3:
				RadioSynth.mix(drums, ohat, t, 0.22)
		if intro:
			if bar == 1:
				RadioSynth.mix(fx, RadioSynth.scratch(0.35, rng), t0 + 3.0 * beat, 0.4)
			continue
		var chord: Array = PROG[bar % PROG.size()]
		# Bass auf den Kick-Schlägen: Grundton eine Oktave tiefer
		for s in 16:
			if kicks[s] == "x":
				var note := int(chord[0]) - 12
				RadioSynth.mix(music, RadioSynth.bass(RadioSynth.hz(note), 0.22, 320.0, 1.4),
						t0 + RadioSynth.step_s(BPM, s, SWING), 0.75)
		# Rhodes-Akkord: auf 1 und auf dem "und" von 3
		var freqs := []
		for n in chord:
			freqs.append(RadioSynth.hz(int(n)))
		var rh := RadioSynth.chord(freqs, 1.1, 1100.0, 2.6, 0.003)
		RadioSynth.mix(music, rh, t0, 0.38)
		RadioSynth.mix(music, rh, t0 + RadioSynth.step_s(BPM, 10, SWING), 0.26)
		if hook:
			if (bar - 2) % 4 == 0:
				RadioSynth.mix(fx, stab, t0, 0.5)
			for k in LEAD_STEPS.size():
				var n := int(LEAD[(k + bar) % LEAD.size()])
				RadioSynth.mix(music, RadioSynth.lead(RadioSynth.hz(n), 0.26, 0.006, 0.35),
						t0 + RadioSynth.step_s(BPM, LEAD_STEPS[k], SWING), 0.3)
		if bar % 8 == 7:
			RadioSynth.mix(fx, RadioSynth.scratch(0.3, rng), t0 + 3.0 * beat, 0.4)
	RadioSynth.duck(music, kick_times, 0.4, 0.14)
	# Vinyl-Knistern: 8-Sekunden-Schleife, über den ganzen Track gekachelt
	var cr := RadioSynth.crackle(8.0, 9.0, 0.5, rng)
	var pos := 0.0
	while pos < total:
		RadioSynth.mix(fx, cr, pos, 0.45)
		pos += 8.0
	var out := RadioSynth.buffer(total)
	RadioSynth.mix(out, drums, 0.0, 1.0)
	RadioSynth.mix(out, music, 0.0, 0.9)
	RadioSynth.mix(out, fx, 0.0, 1.0)
	RadioSynth.master(out, 1.5, 0.9)
	return out
