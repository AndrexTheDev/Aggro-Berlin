class_name RadioGenTechno
extends RefCounted
## ============================================================
## RadioGenTechno — 2000er Berliner Techno/Elektro, 130 BPM (Phase 86)
## ------------------------------------------------------------
## Kick auf jeder Eins, Rumble-Bass auf den Offbeats, 16tel-Hi-Hats, Clap
## auf 2 und 4, Acid-Linie (resonanter Sägezahn), Stabs mit Echo.
## Aufbau (16 Takte): Intro → Aufbau → Hauptteil → Break mit Riser → Drop.
## Ungerade Seeds spielen die Elektro-Variante (synkopierte Kick, Arpeggio).
## ============================================================

const BPM := 130.0
const KICK_MAIN := "x...x...x...x..."
const KICK_ELECTRO := "x.....x...x....."
const ACID := [45, 45, 57, 45, 48, 45, 52, 45, 45, 57, 45, 55, 45, 48, 50, 52]
const ACID_ACC := "x..x..x...x.x.x."
const ACID_SLIDE := "....x.......x..."
const STAB_PROG := [[57, 60, 64], [53, 57, 60], [55, 59, 62], [52, 55, 59]]
const ARP := [57, 60, 64, 69, 64, 60, 57, 52]


static func is_electro(seed: int) -> bool:
	return (seed % 2) == 1


static func render(seed: int, bars: int) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 6151 + 130
	var electro := is_electro(seed)
	var beat := 60.0 / BPM
	var step := beat / 4.0
	var total := bars * 4.0 * beat
	var drums := RadioSynth.buffer(total)
	var low := RadioSynth.buffer(total)    # Rumble-Bass
	var acid := RadioSynth.buffer(total)
	var stab := RadioSynth.buffer(total)
	var fx := RadioSynth.buffer(total)
	var kick := RadioSynth.kick(0.26, 165.0, 49.0, 0.6, rng)
	var clap := RadioSynth.clap(0.26, rng)
	var snr := RadioSynth.snare(0.2, 210.0, 0.9, rng)
	var hat := RadioSynth.hat(0.04, 110.0, rng)
	var ohat := RadioSynth.hat(0.16, 24.0, rng)
	var rumble := RadioSynth.bass(RadioSynth.hz(33), 0.12, 170.0, 1.8)
	var kicks: String = KICK_ELECTRO if electro else KICK_MAIN
	var kick_times := PackedFloat32Array()
	for bar in bars:
		var b16 := bar % 16
		var t0 := bar * 4.0 * beat
		var is_break := b16 == 12 or b16 == 13
		var has_clap := b16 >= 4
		var has_acid := b16 >= 8
		var acid_cut := 400.0
		if b16 >= 8:
			acid_cut = 500.0 + 1100.0 * (float(b16 - 8) / 8.0)   # Filter öffnet sich bis zum Drop
		if b16 == 12:
			RadioSynth.mix(fx, RadioSynth.riser(8.0 * beat, rng), t0, 0.5)
		for s in 16:
			var t := t0 + s * step
			if kicks[s] == "x" and not is_break:
				RadioSynth.mix(drums, kick, t, 1.0)
				kick_times.append(t)
			if (s == 4 or s == 12) and has_clap and not is_break:
				RadioSynth.mix(drums, snr if electro else clap, t, 0.55)
			if not is_break or b16 == 13:
				RadioSynth.mix(drums, hat, t, 0.24 if s % 4 == 2 else 0.13)
			if (s % 4) == 2 and has_clap and not is_break:
				RadioSynth.mix(drums, ohat, t, 0.2)
			if (s % 4) == 2 and not is_break and not electro:
				RadioSynth.mix(low, rumble, t, 0.7)
			if has_acid:
				var note := int(ACID[(s + bar * 3) % ACID.size()])
				var acc := ACID_ACC[s] == "x"
				var dur := step * (1.7 if ACID_SLIDE[s] == "x" else 0.9)
				RadioSynth.mix(acid, RadioSynth.acid(RadioSynth.hz(note), dur, acid_cut, acc), t, 0.42 if acc else 0.3)
		if has_acid and not is_break:
			var ch: Array = STAB_PROG[floori(bar / 2.0) % STAB_PROG.size()]
			var freqs := []
			for n in ch:
				freqs.append(RadioSynth.hz(int(n) + 12))
			var st := RadioSynth.chord(freqs, 0.2, 2400.0, 13.0, 0.005)
			RadioSynth.mix(stab, st, t0, 0.3)
			RadioSynth.mix(stab, st, t0 + 6.0 * step, 0.24)
			RadioSynth.mix(stab, st, t0 + 11.0 * step, 0.2)
		if electro and b16 >= 4:
			for k in 8:
				var n := int(ARP[(k + bar) % ARP.size()])
				RadioSynth.mix(acid, RadioSynth.lead(RadioSynth.hz(n + 12), step * 0.9, 0.0, 0.6),
						t0 + k * 2.0 * step, 0.22)
	RadioSynth.duck(low, kick_times, 0.75, 0.09)
	RadioSynth.duck(acid, kick_times, 0.45, 0.1)
	RadioSynth.delay(stab, step * 3.0, 0.42, 0.4, 2600.0)
	var out := RadioSynth.buffer(total)
	RadioSynth.mix(out, drums, 0.0, 1.0)
	RadioSynth.mix(out, low, 0.0, 0.8)
	RadioSynth.mix(out, acid, 0.0, 0.8)
	RadioSynth.mix(out, stab, 0.0, 0.9)
	RadioSynth.mix(out, fx, 0.0, 0.8)
	RadioSynth.master(out, 1.8, 0.93)
	return out
