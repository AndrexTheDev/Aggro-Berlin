class_name SimlishPhrase
extends RefCounted
## ============================================================
## SimlishPhrase — prozeduraler Simlish-Satzbau (Phase 87)
## ------------------------------------------------------------
## Erzeugt Äußerungen aus erfundenen Silben: keine echte Sprache, weder
## gesprochen noch geschrieben. Ein Satz besteht aus einem Ausruf (je nach
## Stimmung) und mehreren Wörtern; jedes Wort aus 1–3 Silben mit einem
## gemeinsamen Vokal (das macht sie wortartig) und einem Archetyp-eigenen
## Klangbild (Polizei hart, Rentner weich, Kurier schnell …).
##
## Keine echten Wörter: Jedes Wort wird gegen SimlishAvoid geprüft (alle
## Wörter aus Häufigkeitslisten von 100+ Sprachen, die das Silbenmuster
## erfüllen) und ist mindestens 3 Zeichen lang. Ein- und zweisilbige
## Kombinationen sind in irgendeiner Sprache fast immer echte Wörter:
## Findet der Generator nach GROW_AFTER Versuchen nichts, wächst das Wort
## um eine weitere Silbe (bis MAX_SYLLABLES). Das Sicherheitsnetz am Ende
## hängt "ng" an, bis das Wort garantiert nicht mehr auf der Liste steht.
##
## Determinismus: gleiche (Archetyp, Kontext, Stimmung, Seed) -> gleicher Satz.
## ============================================================

## Silben-Anfänge (Konsonanten)
const ONSETS := ["b", "d", "g", "k", "m", "n", "p", "r", "s", "t", "w", "z", "l", "f",
	"h", "j", "v", "ch", "sh", "br", "kr", "tr", "gl", "bl", "pl", "sk", "st", "fl", "dr", "gr"]
## Silben-Vokale (inkl. Doppellaute und Längen)
const VOWELS := ["a", "e", "i", "o", "u", "ei", "au", "eu", "oo", "ee", "ai"]
## Silben-Endungen (leer = offene Silbe, dreifach = meist offen)
const CODAS := ["", "", "", "n", "m", "l", "r", "s", "t", "k", "ng", "sch"]
## Mindestlänge eines Wortes (zwei Buchstaben sind in vielen Sprachen Wörter).
const MIN_WORD_LEN := 3
## Höchstzahl an Neuwürfen je Wort.
const MAX_TRIES := 80
## Höchstzahl an Neuwürfen je Ausruf (Ausrufe haben nur eine Silbe und
## darum einen viel kleineren gültigen Raum als Wörter).
const MAX_TRIES_EXCLAIM := 400
## Nach so vielen Fehlversuchen wächst das Wort um eine Silbe.
const GROW_AFTER := 10
## So viele Silben hat ein Wort höchstens (die Sperrliste deckt 1–3 ab).
const MAX_SYLLABLES := 3
## Sicherheitsnetz: so oft wird "ng" angehängt, bis das Wort nicht mehr auf
## der Sperrliste steht (sie enthält kein Wort mit "ngng" — der Generator
## tools/simlish_avoid_build.py filtert solche Wörter heraus).
const SAFE_APPENDS := 4
## Wortzahl je Kontext: [min, max]
const LENGTH := {
	"traffic": [5, 8], "theft": [3, 5], "spaeti": [4, 6], "weather": [4, 6],
	"police": [4, 7], "bump": [2, 3], "taunt": [2, 5], "idle": [3, 5],
}
## Klangbild je Archetyp: bevorzugte Anfänge und Vokale
const FLAVOR := {
	"kiez_passant": {"onset": ["k", "z", "w", "b", "t", "n"], "vowel": ["a", "e", "i"]},
	"spaeti_besitzer": {"onset": ["s", "p", "t", "k", "d"], "vowel": ["a", "o", "ei"]},
	"clubgaenger": {"onset": ["ch", "l", "m", "j", "v"], "vowel": ["oo", "u", "ee"]},
	"rentner_fenster": {"onset": ["m", "n", "l", "r", "w"], "vowel": ["o", "u", "au"]},
	"polizei_berlin": {"onset": ["k", "r", "t", "sh", "st", "g"], "vowel": ["a", "e", "i"]},
	"ordnungsamt": {"onset": ["p", "f", "s", "t", "k"], "vowel": ["e", "i", "au"]},
	"kurier_radler": {"onset": ["br", "tr", "kr", "fl", "z"], "vowel": ["i", "ei", "e"]},
}
## Ausruf je Stimmung: [Anzahl Wörter, Vokale, Endungen, Wahrscheinlichkeit]
const EXCLAIM := {
	"neutral": [1, ["a", "e", "i"], ["", "m", "n"], 0.35],
	"genervt": [2, ["oo", "u", "ei"], ["h", "z", "sch"], 1.0],
	"panisch": [2, ["aa", "ii", "oo"], ["h"], 1.0],
	"empört": [2, ["a", "ei", "oo"], ["sh", "h"], 1.0],
	"entspannt": [2, ["oo", "u", "a"], ["", "m", "l"], 0.8],
	"ansage": [1, ["i", "e"], ["p", "ng", ""], 1.0],
}
## Satzzeichen je Stimmung
const PUNCT := {"neutral": ".", "genervt": "!", "panisch": "!", "empört": "!", "entspannt": ".", "ansage": "."}


## Ein Wort aus 1–3 Silben (gleicher Vokal, wechselnde Anfänge/Endungen).
## Nie ein echtes Wort (SimlishAvoid), nie kürzer als MIN_WORD_LEN.
## Nach je GROW_AFTER Fehlversuchen wächst das Wort um eine Silbe (höchstens
## MAX_SYLLABLES): kurze Kombinationen sind fast immer echte Wörter, lange
## fast nie. Begrenzte Schleife mit abschließender Rückgabe — `while true:`
## mit Rücksprung im Rumpf lehnt der Godot-Analyzer als "Not all code paths
## return a value" ab.
static func word(rng: RandomNumberGenerator, flavor: Dictionary, syllables: int) -> Array:
	var onsets: Array = flavor.get("onset", ONSETS)
	var vowels: Array = flavor.get("vowel", VOWELS)
	var vowel: String = vowels[int(rng.randf() * float(vowels.size()))]
	var out: Array = []
	var joined := ""
	for attempt in MAX_TRIES:
		var grow := 0
		if attempt >= GROW_AFTER:
			grow = mini(int(float(attempt) / float(GROW_AFTER)), MAX_SYLLABLES)
		var n := mini(syllables + grow, MAX_SYLLABLES)
		out.clear()
		for i in n:
			var onset: String = onsets[int(rng.randf() * float(onsets.size()))]
			if rng.randf() < 0.3:
				onset = ONSETS[int(rng.randf() * float(ONSETS.size()))]
			var coda := ""
			if i == n - 1:
				coda = CODAS[int(rng.randf() * float(CODAS.size()))]
			out.append(onset + vowel + coda)
		joined = "".join(PackedStringArray(out))
		if joined.length() >= MIN_WORD_LEN and not SimlishAvoid.is_real(joined):
			return out
	# Sicherheitsnetz (praktisch unerreichbar): Wort verlängern, bis es
	# nicht mehr auf der Sperrliste steht.
	return [_safe_word(joined)]


## Einzelnes Ausruf-Wort (eine Silbe) mit Stimmungs-Vokal und -Endung.
## Nie ein echtes Wort (SimlishAvoid), nie kürzer als MIN_WORD_LEN.
static func exclaim(rng: RandomNumberGenerator, vowels: Array, codas: Array) -> String:
	var syl := ""
	for attempt in MAX_TRIES_EXCLAIM:
		var onset: String = ONSETS[int(rng.randf() * float(ONSETS.size()))]
		var vowel: String = vowels[int(rng.randf() * float(vowels.size()))]
		var coda: String = codas[int(rng.randf() * float(codas.size()))]
		syl = onset + vowel + coda
		if syl.length() >= MIN_WORD_LEN and not SimlishAvoid.is_real(syl):
			return syl
	# Sicherheitsnetz (praktisch unerreichbar): Silbe verlängern, bis sie
	# nicht mehr auf der Sperrliste steht.
	return _safe_word(syl)


## Sicherheitsnetz: hängt "ng" an, bis das Wort nicht mehr auf der
## Sperrliste steht. Die Liste enthält kein Wort mit "ngng" — nach dem
## zweiten Anhängen ist das Wort also garantiert erfunden.
static func _safe_word(base: String) -> String:
	var safe := base
	for i in SAFE_APPENDS:
		safe += "ng"
		if not SimlishAvoid.is_real(safe):
			return safe
	return safe


## Ganzer Satz. source_text (falls vorhanden) bestimmt nur die Wortzahl —
## der Inhalt wird nie übernommen, die Ausgabe ist immer erfundenes Simlish.
static func phrase(archetype: String, context: String, mood: String, seed: int,
		source_text: String = "", min_words: int = 0, max_words: int = 0) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("simlish:%d:%s:%s:%s" % [seed, archetype, context, mood])
	var flavor: Dictionary = FLAVOR.get(archetype, {})
	var bounds: Array = LENGTH.get(context, LENGTH["idle"])
	var lo := int(bounds[0])
	var hi := int(bounds[1])
	if min_words > 0:
		lo = min_words
	if max_words > 0:
		hi = max_words
	hi = maxi(lo, hi)
	var count := rng.randi_range(lo, hi)
	var src := source_text.strip_edges()
	if not src.is_empty():
		# Wortzahl des Anlasses übernehmen (z. B. eine lange Durchsage),
		# aber nie mehr als 12 Wörter.
		count = clampi(src.split(" ", false).size(), lo, mini(hi, 12))
	var words: Array = []
	var syllables: Array = []
	# Ausruf
	var ex: Array = EXCLAIM.get(mood, EXCLAIM["neutral"])
	if rng.randf() < float(ex[3]):
		var ev: Array = ex[1]
		var ec: Array = ex[2]
		for i in int(ex[0]):
			var syl := exclaim(rng, ev, ec)
			words.append([syl])
			syllables.append(syl)
	# Wörter
	for i in count:
		var syl_count := 1
		if rng.randf() < 0.55:
			syl_count += 1
		if rng.randf() < 0.2:
			syl_count += 1
		var w := word(rng, flavor, syl_count)
		words.append(w)
		syllables.append_array(w)
	# Text zusammensetzen
	var parts: Array = []
	for w in words:
		parts.append("".join(PackedStringArray(w)))
	var text := " ".join(PackedStringArray(parts))
	if text.length() > 1:
		text = text.substr(0, 1).to_upper() + text.substr(1)
	var punct: String = PUNCT.get(mood, ".")
	if (mood == "neutral" or mood == "entspannt") and rng.randf() < 0.25:
		punct = "?"
	text += punct
	return {
		"text": text,
		"syllables": syllables,
		"tag": "-".join(PackedStringArray(syllables)),
		"word_count": words.size(),
	}
