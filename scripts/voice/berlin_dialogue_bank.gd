class_name BerlinDialogueBank
extends RefCounted
## ============================================================
## BerlinDialogueBank — Simlish-Äußerungen + deutsche Bedeutungszeilen
## ------------------------------------------------------------
## Gesprochene Äußerungen und die Simlish-Zeile bleiben prozedural.
## meaning_for() liefert separat eine sinngemäße Kontext-/Stimmungseinordnung;
## custom_text wird nicht gesprochen, sondern als authored Bedeutung angezeigt.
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
const CONTEXT_IDS := ["traffic", "theft", "spaeti", "weather", "police", "bump", "taunt", "idle"]
const MOOD_IDS := ["neutral", "genervt", "panisch", "empört", "entspannt", "ansage"]

const CONTEXT_LABEL := {
	"traffic": "VERKEHR", "theft": "DIEBSTAHL", "spaeti": "SPÄTI",
	"weather": "WETTER", "police": "POLIZEI", "bump": "REMPLER", "taunt": "GESTE", "idle": "KIEZ",
}

## Stimmprofile liegen in BerlinDialogueData (reine Tabelle).
const ARCHETYPE_PROFILE := BerlinDialogueData.ARCHETYPE_PROFILE

## Stimmungs-Modulation: Tonhöhe, Tempo, Dynamik.
const MOOD_TUNING := {
	"neutral":   {"pitch_shift": 1.00, "tempo_mul": 1.00, "dyn": 1.00},
	"genervt":   {"pitch_shift": 0.96, "tempo_mul": 1.10, "dyn": 1.30},
	"panisch":   {"pitch_shift": 1.22, "tempo_mul": 1.30, "dyn": 1.65},
	"empört":    {"pitch_shift": 1.08, "tempo_mul": 0.97, "dyn": 1.55},
	"entspannt": {"pitch_shift": 0.92, "tempo_mul": 0.84, "dyn": 0.70},
	"ansage":    {"pitch_shift": 0.88, "tempo_mul": 0.74, "dyn": 0.55},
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

## Symbol über der Sprechblase je Stimmung (keine Sprache, nur Zeichen).
const MOOD_SYMBOL := {
	"neutral": "", "genervt": "!!", "panisch": "!!!",
	"empört": "!?", "entspannt": "~", "ansage": "»",
}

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


## Verständliche Einordnung für prozedurale Umgebungs-Barks.
## Das Simlinerisch enthält keine wörtliche Aussage; ohne authored Klartext
## beschreibt diese Zeile deshalb transparent nur Anlass und Tonfall.
static func meaning_for(context: String, mood: String, custom_text: String = "") -> String:
	var authored := custom_text.strip_edges()
	if not authored.is_empty():
		return authored
	var context_meaning := {
		"traffic": "Achtung im Straßenverkehr.",
		"theft": "Jemand bemerkt einen Diebstahl.",
		"spaeti": "Ein Kommentar zum Späti oder Einkauf.",
		"weather": "Ein Kommentar zu Wetter oder Nachtleben.",
		"police": "Hinweis auf Polizei oder einen Einsatz.",
		"bump": "Die Person reagiert auf einen Zusammenstoß.",
		"taunt": "Eine Reaktion auf eine Geste.",
		"idle": "Ein beiläufiger Kommentar aus dem Kiez.",
	}
	var meaning := str(context_meaning.get(context, context_meaning["idle"]))
	var tone := {
		"neutral": "",
		"genervt": " Klingt genervt.",
		"panisch": " Klingt panisch.",
		"empört": " Klingt empört.",
		"entspannt": " Klingt entspannt.",
		"ansage": " Sachliche Ansage.",
	}
	return meaning + str(tone.get(mood, ""))


## Haupt-Einstieg: baut eine vollständige Äußerung in Simlish.
## custom_text / min_words / max_words steuern nur die Wortzahl — der
## Inhalt entsteht immer prozedural (SimlishPhrase), nie aus echtem Text.
static func build_utterance(archetype: String, context: String, mood: String,
		voice_seed: int, custom_text: String = "", min_words: int = 0,
		max_words: int = 0) -> Dictionary:
	var arch := archetype if ARCHETYPE_PROFILE.has(archetype) else "kiez_passant"
	var ctx := context if CONTEXT_IDS.has(context) else "idle"
	var md := mood if MOOD_TUNING.has(mood) else "neutral"
	var built := SimlishPhrase.phrase(arch, ctx, md, voice_seed, custom_text, min_words, max_words)
	var syllables: Array = built["syllables"]
	var text: String = built["text"]
	var tempo := float(archetype_profile(arch).get("tempo", 5.6)) \
		* float(mood_tuning(md).get("tempo_mul", 1.0))
	var duration := estimate_duration(syllables.size(), tempo)
	return {
		"archetype": arch,
		"context": ctx,
		"mood": md,
		"text": text,
		"simlish": text,
		"meaning": meaning_for(ctx, md, custom_text),
		"simlish_tag": str(built["tag"]),
		"syllables": syllables,
		"syllable_count": syllables.size(),
		"duration": duration,
		"pitch_scale": float(mood_tuning(md).get("pitch_shift", 1.0)),
		"tempo": tempo,
		"accent": mood_color(md),
		"bubble_tag": str(MOOD_SYMBOL.get(md, "")),
	}


## Kompatibilität: Silbenfolge zu einem Anlass-Text (nur Wortzahl zählt).
static func simlish_syllables(text: String, seed: int = 0) -> Array:
	return SimlishPhrase.phrase("kiez_passant", "idle", "neutral", seed, text)["syllables"]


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
