class_name SoundLib
extends RefCounted
## ============================================================
## SoundLib — Prozedurale Sound-Synthese (Phase 38)
## ------------------------------------------------------------
## HL2 ist ohne Audio undenkbar; das Spiel war bisher komplett
## still. Statt Fremddaten (Lizenz/Größe) erzeugt SoundLib alle
## Clips mathematisch (22050 Hz, mono, 16-bit PCM): Fußschritte je
## Materialoberfläche ($surfaceprop-Parität), Schüsse je Waffentyp,
## Explosion, Rammstoß, Aufkommen, Fleisch ein Panik-Schrei (Phase 40) einen UI-Tick, einen Münz-Ding, einen Kassen-Chunk und den Auftrags-Erfolgs-Dreiklang (Phase 42: Pause/KiezFon/Geld/Auftrag).
## Phase 87 (Audio): die fehlenden Sounds — Motor-Schleifen (Auto, Motorrad,
## Tram, Boot, Heli, Flugzeug), Martinshorn, Hupe, Reifenquietschen, Türen,
## Nachladen, leerer Abzug, U-Bahn-Türen, Nahkampf-Hieb.
## ------------------------------------------------------------
## KOSTEN: einmalig ~300 KB PCM in _ready; geteilte Streams; 3D-
## Wiedergabe über gepoolte AudioStreamPlayer3D (max. 10, auto-free).
## Dauerschall (Motor, Sirene) läuft über Sound.attach_loop() mit eigenem
## Budget (MAX_LOOPS) — die Clips dafür sind nahtlose Schleifen.
## Keine Assets im Repo, keine Lizenzfragen, iGPU-Neutral.
## ============================================================

const RATE := 22050
## Make-up-Gain für den Einpol-Tiefpass (1. Ordnung): Weißes Rauschen
## verliert ~9 dB durch die Glättung — Kompensation, keine Verzerrung.
const NOISE_MAKEUP := 2.4
const BANDPASS_MAKEUP := 1.5

## Alle Clip-IDs (Reihenfolge = Erzeugungsreihenfolge in build_all).
const IDS := [
	"footstep_hard", "footstep_grass", "footstep_wood", "footstep_metal",
	"footstep_ice", "footstep_water",
	"shot_pistol", "shot_smg", "shot_shotgun", "shot_rifle",
	"explosion", "ram", "land", "flesh_hit",
	"scream",
	"ui_click",   # Phase 42: kurzer Menü-Tick (Pause/KiezFon auf-/zu)
	"coin_in",    # Phase 42 (Audio): Geld eingegangen (Auftragsbelohnung/Verkauf)
	"register",   # Phase 42 (Audio): Kauf (POI/Ammu-Nation/Börse) — Registrierkassen-Chunk
	"mission_pass", # Phase 42 (Audio): Auftrag erledigt — Erfolgs-Dreiklang (GTA-artig)
	"splash",            # Phase 61 (Komfort-Audio): Wassereintritts-Geräusch (Schwimmen P13)
	"explosion_underwater", # Phase 61 (Komfort-Audio): gedämpfte Detonation unter Wasser
	"grenade_throw",     # Phase 61 (Komfort-Audio): Wurf-Whoosh (Granatensystem P14)
	"heartbeat",         # Phase 69 (Rausch): Herzschlag bei Stimulanzien/Party
	"tinnitus",          # Phase 69 (Rausch): Ohrenklingeln bei Mischrausch/Kater
	"breath",            # Phase 69 (Rausch): Atem auf Sedativa / im Kater
	"pee_stream",                       # Phase 79: Pinkel-Strahl
	"ignite", "fire_crackle",            # Phase 80: Spur anzünden / Knistern
	# Phase 87 (Audio): Dauerschall — nahtlose Schleifen (LOOP_FORWARD).
	"engine_car", "engine_bike", "engine_tram", "engine_boat",
	"engine_heli", "engine_plane", "siren",
	# Phase 87 (Audio): Ereignis-Sounds.
	"horn", "tire_screech", "door_open", "door_close",
	"reload", "empty_click", "train_door", "melee_swing",
]

## Clips, die als Dauerschall laufen (müssen nahtlos schleifen).
const LOOP_IDS := [
	"engine_car", "engine_bike", "engine_tram", "engine_boat",
	"engine_heli", "engine_plane", "siren",
]


## Alle Clips erzeugen (id -> AudioStreamWAV).
static func build_all() -> Dictionary:
	var out := {}
	out["footstep_hard"]  = _wav(_mix(_noise(0.07, 0.55, 900.0, 11), _tone(75.0, 48.0, 0.09, 0.50)))
	out["footstep_grass"] = _wav(_noise(0.09, 0.62, 700.0, 12))
	out["footstep_wood"]  = _wav(_mix(_tone(190.0, 130.0, 0.08, 0.55), _noise(0.03, 0.30, 3000.0, 13)))
	out["footstep_metal"] = _wav(_mix(_tone(330.0, 320.0, 0.12, 0.30, "square"), _tone(520.0, 505.0, 0.09, 0.20)))
	out["footstep_ice"]   = _wav(_mix(_noise(0.06, 0.38, 2500.0, 14), _tone(2400.0, 1800.0, 0.05, 0.12)))
	out["footstep_water"] = _wav(_mix(_bandpass(0.11, 0.42, 800.0, 15), _tone(600.0, 300.0, 0.09, 0.22)))
	out["shot_pistol"]    = _wav(_mix(_noise(0.06, 0.45, 4500.0, 21), _tone(210.0, 70.0, 0.12, 0.40, "triangle")))
	out["shot_smg"]       = _wav(_mix(_noise(0.05, 0.37, 5000.0, 22), _tone(240.0, 80.0, 0.10, 0.36, "triangle")))
	out["shot_shotgun"]   = _wav(_mix(_noise(0.10, 0.43, 3200.0, 23), _tone(130.0, 55.0, 0.16, 0.44)))
	out["shot_rifle"]     = _wav(_mix(_noise(0.07, 0.38, 3800.0, 24), _tone(170.0, 60.0, 0.15, 0.40, "triangle")))
	out["explosion"]      = _wav(_mix(_noise(1.10, 0.55, 500.0, 31), _tone(60.0, 32.0, 1.15, 0.55)))
	out["ram"]            = _wav(_mix(_noise(0.09, 0.50, 600.0, 32), _tone(95.0, 55.0, 0.18, 0.48)))
	out["land"]           = _wav(_mix(_noise(0.06, 0.42, 800.0, 33), _tone(80.0, 50.0, 0.12, 0.42)))
	out["flesh_hit"]      = _wav(_mix(_noise(0.05, 0.48, 900.0, 34), _tone(140.0, 85.0, 0.10, 0.40)))
	out["scream"]         = _wav(_mix(_scream_voice(0.95, 0.58), _bandpass(0.95, 0.34, 1300.0, 35)))
	# Phase 42: UI-Tick — 35-ms-Dreieck 1.4→0.98 kHz, leises Glistening-Rauch-Rauschen.
	out["ui_click"]      = _wav(_mix(_tone(1400.0, 980.0, 0.035, 0.26, "triangle"), _noise(0.012, 0.16, 6500.0, 41)))
	# Phase 42 (Audio): Geld eingegangen — heller Ding (E6 + C7, schnell abklingend).
	out["coin_in"]      = _wav(_mix(_tone(1568.0, 1568.0, 0.05, 0.28, "triangle"), _tone(2637.0, 2637.0, 0.22, 0.17)))
	# Registrierkassen-Chunk: tiefer Klick + mechanisches Knacken.
	out["register"]     = _wav(_mix(_tone(190.0, 95.0, 0.09, 0.40), _noise(0.045, 0.26, 2500.0, 44)))
	# Erfolgs-Dreiklang: C5 → E5 → G5, je 0,30 s + 0,06 s Luft, weicher Ausklang.
	out["mission_pass"] = _wav(_mix(_mission_pass(1.3, 0.58), _bandpass(1.3, 0.06, 4200.0, 45)))
	# Phase 61 (Komfort-Audio): Wassereintritt — kurzes Aufklatschen (2.2 kHz) + tief abfallender Nachschwörmer-Ton (420→150 Hz).
	out["splash"] = _wav(_mix(_mix(_bandpass(0.08, 0.62, 2200.0, 51), _bandpass(0.28, 0.38, 850.0, 52)), _tone(420.0, 150.0, 0.32, 0.30)))
	# Explosion unter Wasser: alles Tiefpass (<250 Hz), längerer Ausklang, fast ohne Obertöne.
	out["explosion_underwater"] = _wav(_mix(_noise(1.35, 0.50, 230.0, 53), _tone(46.0, 21.0, 1.45, 0.60)))
	# Granatenwurf: Whoosh — kurzes Bandpassrauschen (1.8 kHz) + ansteigender Ton (180→420 Hz).
	out["grenade_throw"] = _wav(_mix(_bandpass(0.22, 0.30, 1800.0, 54), _tone(180.0, 420.0, 0.18, 0.18)))
	# Phase 69 (Rausch): Herzschlag — „lub-dub", zwei tiefe Schläge; Tinnitus —
	# zwei eng liegende Sinustöne (5,2/5,27 kHz), weicher Einstieg, langes Ausklingen.
	out["heartbeat"] = _wav(_heartbeat(0.52, 0.85))
	out["tinnitus"] = _wav(_tinnitus(1.8, 0.16))
	out["breath"] = _wav(_breath(1.3, 0.50))
	# Phase 79: Pinkel-Strahl — leises, helles Rauschen (wird alle 0,28 s
	# nachgelegt, solange die Taste gehalten wird).
	out["pee_stream"] = _wav(_mix(_bandpass(0.30, 0.20, 1500.0, 61), _noise(0.30, 0.05, 6000.0, 62)))
	# Phase 80: Zünden ("Whoomp") + Knistern einer brennenden Spur.
	out["ignite"] = _wav(_mix(_noise(0.55, 0.42, 700.0, 71), _tone(95.0, 40.0, 0.5, 0.32)))
	out["fire_crackle"] = _wav(_mix(_noise(0.9, 0.20, 1200.0, 72), _bandpass(0.9, 0.16, 2600.0, 73)))
	# Phase 87 (Audio): Motor-Schleifen. Die Tonhöhe steuert die Drehzahl
	# (Sound-Player.pitch_scale), die Lautstärke die Last — beides in VehicleAudio.
	out["engine_car"]   = _loop_wav(_engine_loop(0.4, 50.0, 0.50, [1.0, 0.55, 0.38, 0.22, 0.14, 0.08], 0.10, 81))
	out["engine_bike"]  = _loop_wav(_engine_loop(0.4, 80.0, 0.46, [1.0, 0.70, 0.50, 0.35, 0.20], 0.08, 82))
	out["engine_tram"]  = _loop_wav(_engine_loop(0.4, 120.0, 0.30, [0.6, 1.0, 0.5, 0.3, 0.2, 0.12, 0.08], 0.05, 83, 0.10, 880.0, 0.07))
	out["engine_boat"]  = _loop_wav(_engine_loop(0.4, 40.0, 0.55, [1.0, 0.6, 0.3, 0.15], 0.16, 84))
	out["engine_heli"]  = _loop_wav(_engine_loop(0.4, 20.0, 0.42, [1.0, 0.5, 0.3], 0.42, 85, 0.45))
	out["engine_plane"] = _loop_wav(_engine_loop(0.4, 90.0, 0.46, [1.0, 0.8, 0.6, 0.4, 0.25, 0.15], 0.14, 86))
	out["siren"]        = _loop_wav(_martinshorn(1.0, 440.0, 586.0, 0.42))
	# Phase 87 (Audio): Ereignis-Sounds.
	out["horn"]         = _wav(_sustain([420.0, 500.0], 0.36, 0.62))
	out["tire_screech"] = _wav(_skid(0.55, 0.50, 87))
	out["door_open"]    = _wav(_at(_mix(_noise(0.012, 0.36, 3200.0, 88), _tone(900.0, 620.0, 0.03, 0.16)), _tone(180.0, 120.0, 0.09, 0.34), 0.05))
	out["door_close"]   = _wav(_at(_tone(130.0, 70.0, 0.15, 0.52), _noise(0.016, 0.38, 2600.0, 89), 0.10))
	out["reload"]       = _wav(_reload())
	out["empty_click"]  = _wav(_mix(_noise(0.012, 0.36, 4200.0, 95), _tone(1100.0, 800.0, 0.03, 0.16)))
	out["train_door"]   = _wav(_train_door())
	out["melee_swing"]  = _wav(_whoosh(0.24, 0.42, 1300.0, 97))
	return out


## Waffen-Anzeigename -> Schuss-Kategorie (für play_shot).
static func shot_kind_for(name: String) -> String:
	var n := name.to_lower()
	if n.contains("shotgun") or n.contains("pump") or n.contains("flinte") or n.contains("jagd"):
		return "shotgun"
	if n.contains("mp") or n.contains("smg") or n.contains("maschine") or n.contains("mac") or n.contains("uzi") or n.contains("k-pistole"):
		return "smg"
	if n.contains("sturm") or n.contains("assault") or n.contains("rifle") or n.contains("gewehr") or n.contains("ak") or n.contains("karabiner"):
		return "rifle"
	return "pistol"


## Oberflächen-Key -> Fußschritt-Stream-ID.
static func footstep_id_for(surface: String) -> String:
	match surface:
		"grass", "dirt":
			return "footstep_grass"
		"wood":
			return "footstep_wood"
		"metal":
			return "footstep_metal"
		"ice":
			return "footstep_ice"
		"water":
			return "footstep_water"
		_:
			return "footstep_hard"


## PhysikMatLib-Reibung -> Oberflächen-Key (Fußschritte).
static func surface_for_friction(f: float) -> String:
	if absf(f - 0.06) < 0.02:
		return "ice"
	if absf(f - 0.38) < 0.02:
		return "metal"
	if absf(f - 0.62) < 0.02:
		return "wood"
	if absf(f - 0.80) < 0.02:
		return "grass"   # grass 0,80
	if absf(f - 0.75) < 0.02:
		return "grass"   # dirt 0,75 — weich wie Gras
	if absf(f - 1.10) < 0.02:
		return "rubber"
	if absf(f - 0.95) < 0.02:
		return "flesh"
	return "hard"       # asphalt .92, concrete .86, brick .78, plaster .74, default .70


# ------------------------------------------------------------
# Synthese-Innereien
# ------------------------------------------------------------

static func _wav(samples: PackedInt32Array) -> AudioStreamWAV:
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


static func _mix(a: PackedInt32Array, b: PackedInt32Array) -> PackedInt32Array:
	var n := maxi(a.size(), b.size())
	var out := PackedInt32Array()
	out.resize(n)
	for i in n:
		var va := float(a[i]) if i < a.size() else 0.0
		var vb := float(b[i]) if i < b.size() else 0.0
		var s := (va + vb) / 32768.0
		out[i] = int(clampf(s, -1.0, 0.999) * 32767.0)
	return out


static func _tone(freq_a: float, freq_b: float, dur: float, amp: float, shape: String = "sine") -> PackedInt32Array:
	var n := int(dur * RATE)
	var out := PackedInt32Array()
	out.resize(n)
	# Phase 42 (Detail): 2-ms-Fade-out ans Clipende — garantiert klickfreies Ausklingen.
	var fade_s := 0.002
	for i in n:
		var t := float(i) / RATE
		var freq := lerpf(freq_a, freq_b, t / dur)
		var tail := minf(1.0, (float(n - i) / RATE) / fade_s)
		var env := exp(-4.0 * t / dur) * tail
		var ph := 2.0 * PI * freq * t
		var s: float
		match shape:
			"square":
				s = signf(sin(ph))
			"triangle":
				s = asin(sin(ph)) * (2.0 / PI)
			_:
				s = sin(ph)
		out[i] = int(clampf(s * env * amp, -1.0, 1.0) * 32767.0)
	return out


static func _noise(dur: float, amp: float, cutoff_hz: float, seed: int) -> PackedInt32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var n := int(dur * RATE)
	var out := PackedInt32Array()
	out.resize(n)
	var lp := 0.0
	var k := 1.0 - exp(-2.0 * PI * cutoff_hz / float(RATE))
	for i in n:
		var t := float(i) / RATE
		var env := exp(-5.0 * t / dur)
		var white := rng.randf() * 2.0 - 1.0
		lp += (white - lp) * k
		out[i] = int(clampf(lp * NOISE_MAKEUP * env * amp, -1.0, 1.0) * 32767.0)
	return out


## Panik-Schrei (Phase 40): fallende Stimmkontur mit Vibrato, 3 Obertöne,
## schnell einsetzende, langsam nachlassende Hüllkurve. Die Stimm-Spur
## ist Seed-frei deterministisch; die "Atem"-Spur kommt aus _bandpass
## darüber. Länge 0,95 s — ein kurzer, erschrockener Aufschrei, kein
## Gesang, keine Melodie.
static func _scream_voice(dur: float, amp: float) -> PackedInt32Array:
	var n := int(dur * RATE)
	var out := PackedInt32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		var prog := t / dur
		# Absteigende Kontur (760 → 470 Hz, leicht beschleunigt) + Vibrato.
		var freq := lerpf(760.0, 470.0, pow(prog, 1.3)) + sin(TAU * 8.5 * t) * 55.0
		phase += TAU * freq / RATE
		# Hüllkurve: schneller Attack (~60 ms), exponenzieller Abfall.
		var env := (1.0 - exp(-16.0 * t)) * exp(-3.4 * prog)
		var s := sin(phase) * 0.72 + sin(phase * 2.0 + 0.6) * 0.22 + sin(phase * 3.0 + 1.7) * 0.10
		out[i] = int(clampf(s * env * amp, -1.0, 1.0) * 32767.0)
	return out


static func _bandpass(dur: float, amp: float, cutoff_hz: float, seed: int) -> PackedInt32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var n := int(dur * RATE)
	var out := PackedInt32Array()
	out.resize(n)
	var k := 1.0 - exp(-2.0 * PI * cutoff_hz / float(RATE))
	var lp := 0.0
	# Phase 42 (Detail): 4-ms-Attack, sonst startet das weiße Rauschen
	# unbewertet und man hört einen Knacks am Clipanfang.
	var attack_s := 0.004
	for i in n:
		var t := float(i) / RATE
		var env := exp(-5.5 * t / dur) * minf(1.0, t / attack_s)
		var white := rng.randf() * 2.0 - 1.0
		lp += (white - lp) * k
		var hp := white - lp   # Hochpass-Anteil
		out[i] = int(clampf(hp * BANDPASS_MAKEUP * env * amp, -1.0, 1.0) * 32767.0)
	return out

## Herzschlag (Phase 69): „lub-dub" — Schlag 1 bei 0 s (62→40 Hz), Schlag 2
## bei 0,24 s (72→46 Hz, 72 % Pegel). Kurze Hüllkurve, kein Rauschen.
static func _heartbeat(dur: float, amp: float) -> PackedInt32Array:
	var n := int(dur * RATE)
	var out := PackedInt32Array()
	out.resize(n)
	var hit := 0.16
	for i in n:
		var t := float(i) / RATE
		var s := 0.0
		for k in 2:
			var lt := t - float(k) * 0.24
			if lt < 0.0 or lt > hit:
				continue
			var f0 := 62.0 if k == 0 else 72.0
			var f1 := 40.0 if k == 0 else 46.0
			var env := (1.0 - exp(-90.0 * lt)) * exp(-26.0 * lt)
			s += sin(TAU * lerpf(f0, f1, lt / hit) * lt) * env * (1.0 if k == 0 else 0.72)
		out[i] = int(clampf(s * amp, -1.0, 1.0) * 32767.0)
	return out


## Tinnitus (Phase 69): zwei eng liegende hohe Sinustöne (Schwebung), weicher
## Einstieg über 0,5 s, exponentielles Ausklingen. Unter 11 kHz (Nyquist).
static func _tinnitus(dur: float, amp: float) -> PackedInt32Array:
	var n := int(dur * RATE)
	var out := PackedInt32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		var env := minf(1.0, t / 0.5) * exp(-3.2 * t / dur)
		var s := sin(TAU * 5200.0 * t) * 0.6 + sin(TAU * 5270.0 * t) * 0.4
		out[i] = int(clampf(s * env * amp, -1.0, 1.0) * 32767.0)
	return out


## Atem (Phase 69): leises Ausatmen — Bandpass-Rauschen (900 Hz) mit weichem
## Einstieg (0,35 s) und langem Abfall. Kein Ton, kein Knack am Clipanfang.
static func _breath(dur: float, amp: float) -> PackedInt32Array:
	var src := _bandpass(dur, 1.0, 900.0, 69)
	var n := src.size()
	var out := PackedInt32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		var env := minf(1.0, t / 0.35) * exp(-3.0 * t / dur)
		out[i] = int(clampf(float(src[i]) / 32767.0 * env * amp, -1.0, 1.0) * 32767.0)
	return out


## Erfolgs-Dreiklang (GTA-artiges Auftrags-Stingermotiv): C5 → E5 → G5,
## je 0,30 s plus 0,06 s Luft; Attack schnell, Abfall exponenziell.
## Schleifen-Clip: wie _wav, aber LOOP_FORWARD über die ganze Länge.
static func _loop_wav(samples: PackedInt32Array) -> AudioStreamWAV:
	var wav := _wav(samples)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = samples.size()
	return wav


## Rauschen für Schleifen: die ersten 30 ms werden mit der Fortsetzung
## hinter dem Clipende überblendet — so schließt sich der Loop nahtlos.
static func _loop_noise(dur: float, amp: float, cutoff_hz: float, seed: int) -> PackedInt32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var n := int(dur * RATE)
	var xf := mini(int(0.03 * RATE), int(float(n) * 0.25))
	var raw := PackedFloat32Array()
	raw.resize(n + xf)
	var lp := 0.0
	var k := 1.0 - exp(-2.0 * PI * cutoff_hz / float(RATE))
	for i in n + xf:
		lp += ((rng.randf() * 2.0 - 1.0) - lp) * k
		raw[i] = lp * NOISE_MAKEUP
	var out := PackedInt32Array()
	out.resize(n)
	for i in n:
		var v := raw[i]
		if i < xf:
			v = lerpf(raw[n + i], raw[i], float(i) / float(xf))
		out[i] = int(clampf(v * amp, -1.0, 1.0) * 32767.0)
	return out


## Motor-Schleife: Grundton f0 mit Obertönen (Amplituden in `harmonics`),
## exakt ganzzahlige Perioden in `dur` → nahtloser Loop. `chop` ist die
## Tiefe des Amplituden-Pulses bei halber Grundfrequenz (Kolben-Feuerfolge,
## Rotorblatt), `rough` mischt Rauschen bei, `whine_hz` ein Pfeifen (E-Motor).
static func _engine_loop(dur: float, f0: float, amp: float, harmonics: Array, rough: float,
		seed: int, chop: float = 0.18, whine_hz: float = 0.0, whine_amp: float = 0.0) -> PackedInt32Array:
	var n := int(dur * RATE)
	var periods := roundf(f0 * dur)
	var base := periods / dur
	var norm := 0.0
	for h in harmonics:
		norm += absf(float(h))
	var noise := _loop_noise(dur, rough, 900.0, seed) if rough > 0.0 else PackedInt32Array()
	var out := PackedInt32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		var s := 0.0
		for h in harmonics.size():
			s += sin(TAU * base * float(h + 1) * t + float(h) * 0.7) * float(harmonics[h])
		s /= norm
		var pulse := 1.0 - chop + chop * sin(TAU * base * 0.5 * t)
		s *= pulse
		if whine_hz > 0.0:
			s += sin(TAU * whine_hz * t) * whine_amp
		if not noise.is_empty():
			s += float(noise[i]) / 32767.0 * pulse
		out[i] = int(clampf(s * amp, -1.0, 1.0) * 32767.0)
	return out


## Martinshorn (Schleife): zwei Töne im Wechsel, je eine halbe Schleife.
## Die Phase läuft durchgehend; beide Töne haben ganzzahlige Perioden in
## der Schleife → nahtloser Loop ohne Knacken.
static func _martinshorn(dur: float, f_a: float, f_b: float, amp: float) -> PackedInt32Array:
	var n := int(dur * RATE)
	var half := int(float(n) * 0.5)
	var out := PackedInt32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var freq := f_a if i < half else f_b
		phase += TAU * freq / float(RATE)
		var s := sin(phase) * 0.62 + sin(phase * 2.0) * 0.26 + sin(phase * 3.0) * 0.12
		out[i] = int(clampf(s * amp, -1.0, 1.0) * 32767.0)
	return out


## Dauerton mit weichem Ein-/Ausschwingen (Hupe, Tür-Piepen).
static func _sustain(freqs: Array, dur: float, amp: float, attack: float = 0.008, release: float = 0.03) -> PackedInt32Array:
	var n := int(dur * RATE)
	var out := PackedInt32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		var env := minf(1.0, t / attack) * minf(1.0, (float(n - i) / RATE) / release)
		var s := 0.0
		for f in freqs:
			var ph := TAU * float(f) * t
			s += sin(ph) + 0.35 * sin(ph * 2.0) + 0.18 * sin(ph * 3.0)
		out[i] = int(clampf(s * env * amp / float(freqs.size()), -1.0, 1.0) * 32767.0)
	return out


## Reifenquietschen: Bandpass-Rauschen (2,3 kHz) + jaulender Ton (~1,95 kHz)
## mit Vibrato; 30 ms Einstieg, 150 ms Ausklang.
static func _skid(dur: float, amp: float, seed: int) -> PackedInt32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var n := int(dur * RATE)
	var out := PackedInt32Array()
	out.resize(n)
	var k := 1.0 - exp(-2.0 * PI * 2300.0 / float(RATE))
	var lp := 0.0
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		var env := minf(1.0, t / 0.03) * minf(1.0, (float(n - i) / RATE) / 0.15) * (0.75 + 0.25 * sin(TAU * 23.0 * t))
		var white := rng.randf() * 2.0 - 1.0
		lp += (white - lp) * k
		var hiss := (white - lp) * BANDPASS_MAKEUP * 0.55
		var freq := 1950.0 + 140.0 * sin(TAU * 5.5 * t) + 60.0 * sin(TAU * 31.0 * t)
		phase += TAU * freq / float(RATE)
		var squeal := sin(phase) * 0.5 + sin(phase * 2.01) * 0.12
		out[i] = int(clampf((hiss + squeal) * env * amp, -1.0, 1.0) * 32767.0)
	return out


## Hieb-Whoosh: Bandpass-Rauschen, dessen Mittenfrequenz nach oben wandert;
## Hüllkurve schwillt an und klingt ab.
static func _whoosh(dur: float, amp: float, cutoff_hz: float, seed: int) -> PackedInt32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var n := int(dur * RATE)
	var out := PackedInt32Array()
	out.resize(n)
	var lp := 0.0
	for i in n:
		var prog := float(i) / float(n)
		var env := sin(PI * pow(prog, 0.6))
		var cutoff := cutoff_hz * (0.6 + 0.9 * prog)
		var k := 1.0 - exp(-2.0 * PI * cutoff / float(RATE))
		var white := rng.randf() * 2.0 - 1.0
		lp += (white - lp) * k
		out[i] = int(clampf((white - lp) * BANDPASS_MAKEUP * env * amp, -1.0, 1.0) * 32767.0)
	return out


## Legt `add` an der Stelle `offset_s` über `base` (für mehrteilige Clips).
static func _at(base: PackedInt32Array, add: PackedInt32Array, offset_s: float) -> PackedInt32Array:
	var off := int(offset_s * RATE)
	var n := maxi(base.size(), off + add.size())
	var out := PackedInt32Array()
	out.resize(n)
	for i in n:
		var v := float(base[i]) if i < base.size() else 0.0
		var j := i - off
		if j >= 0 and j < add.size():
			v += float(add[j])
		out[i] = int(clampf(v / 32768.0, -1.0, 0.999) * 32767.0)
	return out


## Nachladen (0,95 s): Magazin lösen → raus → rein → Schlitten zurück → vor.
static func _reload() -> PackedInt32Array:
	var out := _mix(_noise(0.02, 0.30, 3500.0, 91), _tone(900.0, 600.0, 0.03, 0.15))
	out = _at(out, _bandpass(0.08, 0.18, 1800.0, 92), 0.10)
	out = _at(out, _mix(_tone(240.0, 150.0, 0.06, 0.38), _noise(0.03, 0.30, 2600.0, 93)), 0.45)
	out = _at(out, _mix(_noise(0.035, 0.34, 3200.0, 94), _tone(520.0, 380.0, 0.04, 0.20)), 0.72)
	out = _at(out, _mix(_tone(300.0, 180.0, 0.05, 0.42), _noise(0.025, 0.36, 3800.0, 96)), 0.84)
	return out


## U-Bahn-Türen (1,3 s): drei Piepen → Druckluft → Einrasten.
static func _train_door() -> PackedInt32Array:
	var beep := _sustain([880.0], 0.12, 0.40, 0.004, 0.02)
	var out := PackedInt32Array()
	out.resize(int(0.6 * RATE))
	out = _at(out, beep, 0.0)
	out = _at(out, beep, 0.20)
	out = _at(out, beep, 0.40)
	out = _at(out, _bandpass(0.50, 0.34, 3200.0, 98), 0.58)
	out = _at(out, _mix(_tone(120.0, 70.0, 0.16, 0.50), _noise(0.04, 0.30, 1500.0, 99)), 1.05)
	return out


static func _mission_pass(dur: float, amp: float) -> PackedInt32Array:
	var n := int(dur * RATE)
	var out := PackedInt32Array()
	out.resize(n)
	var notes := [523.25, 659.25, 783.99]
	var note_len := 0.30
	var step := note_len + 0.06
	for i in n:
		var t := float(i) / RATE
		var s := 0.0
		for k in notes.size():
			var lt := t - float(k) * step
			if lt < 0.0 or lt >= note_len:
				continue
			var prog := lt / note_len
			var env := (1.0 - exp(-30.0 * lt)) * exp(-2.4 * prog)
			s += (sin(TAU * notes[k] * lt) * 0.64 + sin(TAU * notes[k] * 2.0 * lt) * 0.24 + sin(TAU * notes[k] * 3.0 * lt + 1.7) * 0.12) * env
		out[i] = int(clampf(s * amp / 3.0, -1.0, 1.0) * 32767.0)
	return out
