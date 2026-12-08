class_name RadioLines
extends RefCounted
## ============================================================
## RadioLines — Längen-Vorgaben für Funk-, ÖPNV- und Autoradio-Durchsagen
## ------------------------------------------------------------
## Seit Phase 87 sind alle Durchsagen prozedurales Simlish. Diese Tabelle
## liefert nur noch, wie viele Wörter eine Durchsage je Anlass hat
## ([min, max]) — kein Text, keine echte Sprache.
## ============================================================

const WORDS := {
	"police": [4, 7],
	"transit": [5, 9],
	"traffic": [4, 7],
	"weather": [3, 6],
	"kiez": [3, 6],
}


## [min, max] für einen Anlass (unbekannt -> "traffic").
static func range_for(kind: String) -> Array:
	return WORDS.get(kind, WORDS["traffic"])
