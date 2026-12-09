class_name BerlinDialogueData
extends RefCounted
## ============================================================
## BerlinDialogueData — Stimmregister der Simlish-Stimmen
## ------------------------------------------------------------
## Aus BerlinDialogueBank ausgelagert (2026-12-07, Audit „Monolith“):
## ARCHETYPE_PROFILE (Stimmregister) ist eine reine Konstante ohne
## Abhaengigkeiten. BerlinDialogueBank reicht sie als const weiter.
## Die früheren deutschen Phrasen (LINES) gibt es seit Phase 87 nicht mehr:
## alle Äußerungen entstehen prozedural (SimlishPhrase).
## ============================================================


## Stimmregister je Archetyp (Basiswerte für SimVoiceEngine).
## base_hz = Grundfrequenz-Zentrum, span_hz = Silben-Wanderung,
## tempo = Silben pro Sekunde (mood-skaliert), grain = Rausch-Anteil,
## pause = Pausenwahrscheinlichkeit nach Silbe, emphasis = Betonungsgrad.
const ARCHETYPE_PROFILE := {
	"kiez_passant": {
		"base_hz": 118.0, "span_hz": 15.0, "tempo": 5.6,
		"grain": 0.34, "pause": 0.17, "emphasis": 0.50,
	},
	"spaeti_besitzer": {
		"base_hz": 132.0, "span_hz": 16.0, "tempo": 6.4,
		"grain": 0.30, "pause": 0.13, "emphasis": 0.60,
	},
	"clubgaenger": {
		"base_hz": 96.0, "span_hz": 11.0, "tempo": 4.4,
		"grain": 0.28, "pause": 0.32, "emphasis": 0.40,
	},
	"rentner_fenster": {
		"base_hz": 170.0, "span_hz": 23.0, "tempo": 5.2,
		"grain": 0.42, "pause": 0.27, "emphasis": 0.90,
	},
	"polizei_berlin": {
		"base_hz": 104.0, "span_hz": 9.0, "tempo": 6.9,
		"grain": 0.22, "pause": 0.09, "emphasis": 0.70,
	},
	"ordnungsamt": {
		"base_hz": 152.0, "span_hz": 12.0, "tempo": 6.1,
		"grain": 0.30, "pause": 0.35, "emphasis": 0.78,
	},
	"kurier_radler": {
		"base_hz": 140.0, "span_hz": 19.0, "tempo": 7.4,
		"grain": 0.40, "pause": 0.07, "emphasis": 0.55,
	},
}

