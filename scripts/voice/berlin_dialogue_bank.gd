class_name BerlinDialogueBank
extends RefCounted
## ============================================================
## BerlinDialogueBank — Datengetriebene Berliner Kiez-Phrasen-Bank
## ------------------------------------------------------------
## Zwei Darstellungsmodi für jede Äußerung (konfigurierbar):
##   * lesbarer Kiez-Klartext   -> field "text"   (immer gefüllt)
##   * optionaler Simlinerisch-
##     Lautschrift-Prefix       -> field "simlish" (Tag + Text)
## Die Sprechblase zeigt standardmäßig beides (Tag klein, Text groß).
## ------------------------------------------------------------
## Determinismus: Gleiche voice_seed + Archetyp + Kontext + Stimmung
## erzeugt IMMER denselben Text, dieselbe Silbenfolge und dieselbe
## geschätzte Dauer (FNV-1a via hash()). Kein Zufall ohne Seed.
## ------------------------------------------------------------
## PERFORMANCE: reine RefCounted-Statik, keine Nodes, keine
## Ressourcen-Loads. build_utterance() ist O(Silben) — Aufruf nur
## beim Äußerungsstart, niemals pro Frame.
## ============================================================

const ARCHETYPE_IDS := [
	"kiez_passant", "spaeti_besitzer", "clubgaenger", "rentner_fenster",
	"polizei_berlin", "ordnungsamt", "kurier_radler",
]
const CONTEXT_IDS := ["traffic", "theft", "spaeti", "weather", "police", "bump", "idle"]
const MOOD_IDS := ["neutral", "genervt", "panisch", "empört", "entspannt", "ansage"]

const CONTEXT_LABEL := {
	"traffic": "VERKEHR", "theft": "DIEBSTAHL", "spaeti": "SPÄTI",
	"weather": "WETTER", "police": "POLIZEI", "bump": "REMPLER", "idle": "KIEZ",
}

## Daten liegen in BerlinDialogueData (reine Tabellen, 347 Zeilen) und werden
## hier nur weitergereicht — bestehende Aufrufer (BerlinDialogueBank.LINES,
## BerlinDialogueBank.ARCHETYPE_PROFILE) funktionieren unveraendert.
const ARCHETYPE_PROFILE := BerlinDialogueData.ARCHETYPE_PROFILE
const LINES := BerlinDialogueData.LINES

## Stimmungs-Modulation: Tonhöhe, Tempo, Dynamik, Anstubser (Prefix).
const MOOD_TUNING := {
	"neutral":   {"pitch_shift": 1.00, "tempo_mul": 1.00, "dyn": 1.00, "prefix": ""},
	"genervt":   {"pitch_shift": 0.96, "tempo_mul": 1.10, "dyn": 1.30, "prefix": "Ey, "},
	"panisch":   {"pitch_shift": 1.22, "tempo_mul": 1.30, "dyn": 1.65, "prefix": "EY! "},
	"empört":    {"pitch_shift": 1.08, "tempo_mul": 0.97, "dyn": 1.55, "prefix": ""},
	"entspannt": {"pitch_shift": 0.92, "tempo_mul": 0.84, "dyn": 0.70, "prefix": ""},
	"ansage":    {"pitch_shift": 0.88, "tempo_mul": 0.74, "dyn": 0.55, "prefix": ""},
}

## Rahmen-Farben für Stimmungen (Sprechblasen-Tag).
const MOOD_COLOR := {
	"neutral":   Color(0.66, 0.74, 0.82),
	"genervt":   Color(1.00, 0.72, 0.32),
	"panisch":   Color(1.00, 0.38, 0.32),
	"empört":    Color(1.00, 0.55, 0.16),
	"entspannt": Color(0.52, 0.90, 0.55),
	"ansage":    Color(0.52, 0.78, 1.00),
}

## Simlinerisch-Silbenbausteine nach Vokalklasse. Diphthonge separat.
const SIMLISH_POOLS := {
	"a":  ["na", "da", "ba", "ka", "pa", "ma", "ta", "ra"],
	"e":  ["ne", "de", "be", "ke", "pe", "me", "te", "re"],
	"i":  ["ni", "di", "bi", "ki", "pi", "mi", "ti", "ri"],
	"o":  ["no", "do", "bo", "ko", "po", "mo", "to", "ro"],
	"u":  ["nu", "du", "bu", "ku", "pu", "mu", "tu", "ru"],
	"ei": ["nei", "dei", "bei", "kei", "mei", "tei"],
	"au": ["nau", "dau", "bau", "kau", "mau", "tau"],
	"eu": ["neu", "deu", "beu", "keu", "meu"],
}
## Berliner Silben-Anker für den fallenden Ausklang.
const SIMLISH_ANCHORS := ["wa", "ey", "icke"]



## ------------------------------------------------------------
## Öffentliche API
## ------------------------------------------------------------

static func archetype_ids() -> Array:
	return ARCHETYPE_IDS.duplicate()

static func context_ids() -> Array:
	return CONTEXT_IDS.duplicate()

static func mood_ids() -> Array:
	return MOOD_IDS.duplicate()

static func archetype_profile(archetype: String) -> Dictionary:
	if ARCHETYPE_PROFILE.has(archetype):
		return (ARCHETYPE_PROFILE[archetype] as Dictionary).duplicate()
	return (ARCHETYPE_PROFILE["kiez_passant"] as Dictionary).duplicate()

static func mood_tuning(mood: String) -> Dictionary:
	if MOOD_TUNING.has(mood):
		return (MOOD_TUNING[mood] as Dictionary).duplicate()
	return (MOOD_TUNING["neutral"] as Dictionary).duplicate()

static func mood_color(mood: String) -> Color:
	return MOOD_COLOR.get(mood, MOOD_COLOR["neutral"])


## Haupt-Einstieg: baut eine vollständige Äußerung (Klartext + Tag +
## Silben + Dauer-Schätzung). custom_text != "" schlägt die Bank
## (Stimmungs-Prefix wird dann NICHT vorangestellt — so steht der
## Text GENAU so in der Blase, wie der Aufrufer ihn vorgibt).
static func build_utterance(archetype: String, context: String, mood: String,
		voice_seed: int, custom_text: String = "") -> Dictionary:
	var arch := archetype if ARCHETYPE_PROFILE.has(archetype) else "kiez_passant"
	var ctx := context if CONTEXT_IDS.has(context) else "idle"
	var md := mood if MOOD_TUNING.has(mood) else "neutral"

	var rng := RandomNumberGenerator.new()
	rng.seed = utterance_seed(voice_seed, arch, ctx, md)

	var seed_text := custom_text.strip_edges()
	var mood_cfg := mood_tuning(md)
	var text: String
	if seed_text.is_empty():
		var lines: Array = (LINES[arch] as Dictionary)[ctx]
		text = lines[int(rng.randf() * float(lines.size()))]
		var prefix := str(mood_cfg.get("prefix", ""))
		if not prefix.is_empty():
			text = prefix + text
	else:
		text = seed_text

	var syllables := _simlish_for(text, rng)
	var tag := "-".join(syllables)
	var tempo := float(archetype_profile(arch).get("tempo", 5.6)) \
		* float(mood_cfg.get("tempo_mul", 1.0))
	var duration := estimate_duration(syllables.size(), tempo)

	return {
		"archetype": arch,
		"context": ctx,
		"mood": md,
		"text": text,
		"simlish": "[%s] • „%s“" % [tag, text],
		"simlish_tag": tag,
		"syllables": syllables,
		"syllable_count": syllables.size(),
		"duration": duration,
		"pitch_scale": float(mood_cfg.get("pitch_shift", 1.0)),
		"tempo": tempo,
		"accent": mood_color(md),
		"bubble_tag": "%s · %s · %s" % [
			str(CONTEXT_LABEL.get(ctx, "KIEZ")),
			md.to_upper(),
			tag],
	}


## Dauer-Schätzung für N Silben bei gegebenem Tempo (Finite-garantiert,
## niemals NaN). Etwas großzügiger als der Engine-Render (Angriff/Ausklang).
static func estimate_duration(syllable_count: int, tempo: float) -> float:
	tempo = clampf(tempo, 0.5, 20.0)
	var n := maxi(syllable_count, 1)
	var per := clampf(0.37 / tempo, 0.085, 0.42)
	var dur := float(n) * per + float(maxi(n - 1, 0)) * 0.018
	return clampf(dur, 0.30, 9.0)


## Deterministischer Seed aus (voice_seed, Archetyp, Kontext, Stimmung).
static func utterance_seed(voice_seed: int, archetype: String,
		context: String, mood: String) -> int:
	return hash("bb:%d:%s:%s:%s" % [voice_seed, archetype, context, mood])


## ------------------------------------------------------------
## Simlinerisch-Lautschrift (intern + für Tests)
## ------------------------------------------------------------

## Erzeugt die Simlish-Silbenliste zu einem Klartext. Heuristik:
## Vokalgruppen je Wort, Diphthonge ei/au/eu, Klassenzuordnung,
## 30 % Chance auf den Berliner Fall-Anker "wa" am Ende.
static func simlish_syllables(text: String, seed: int = 0) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("simlish:%d:%s" % [seed, text])
	return _simlish_for(text.to_lower(), rng)

static func _simlish_for(text: String, rng: RandomNumberGenerator) -> Array:
	var out: Array = []
	var words := text.to_lower().split(" ", false)
	for w in words:
		var groups := _vowel_groups(w)
		if groups.is_empty():
			continue
		var count := clampi(groups.size(), 1, 3)
		for i in count:
			var cls := _classify(groups[mini(i, groups.size() - 1)])
			var pool: Array = SIMLISH_POOLS.get(cls, SIMLISH_POOLS["a"])
			out.append(pool[int(rng.randf() * float(pool.size()))])
	if out.is_empty():
		out.append("nah")
	if rng.randf() < 0.30:
		out[out.size() - 1] = SIMLISH_ANCHORS[int(rng.randf() * float(SIMLISH_ANCHORS.size()))]
	return out

static func _vowel_groups(word: String) -> Array:
	var groups: Array = []
	var cur := ""
	var in_v := false
	var vowels := "aäeioöuüy"
	for i in word.length():
		var c := word[i]
		var is_v := vowels.contains(c)
		if is_v:
			if in_v:
				cur += c
			else:
				cur = c
				in_v = true
		elif in_v:
			groups.append(cur)
			cur = ""
			in_v = false
	if in_v:
		groups.append(cur)
	return groups

static func _classify(group: String) -> String:
	var g := group
	if g.begins_with("ei") or g.begins_with("ai") or g.begins_with("ey"):
		return "ei"
	if g.begins_with("au"):
		return "au"
	if g.begins_with("eu") or g.begins_with("äu"):
		return "eu"
	var c := g.substr(0, 1)
	match c:
		"a", "ä":
			return "a"
		"e":
			return "e"
		"i", "y":
			return "i"
		"o", "ö":
			return "o"
		"u", "ü":
			return "u"
		_:
			return "a"
