class_name RadioLines
extends RefCounted
## ============================================================
## RadioLines — Längen-Vorgaben + Bedeutungszeilen für Funk und Radio
## ------------------------------------------------------------
## Die Audioproduktion bleibt prozedurales Simlish. Diese Tabelle liefert
## Wortlängen je Anlass und den klar getrennten deutschen HUD-Begleittext.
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


## Verständliche Radio-Begleitzeile. Custom-Texte sind authored Klartext;
## sonst kennzeichnet der HUD-Label den Kontext ausdrücklich als sinngemäß.
static func meaning_for(kind: String, custom_text: String = "", tag: String = "") -> String:
	var authored := custom_text.strip_edges()
	if not authored.is_empty():
		return authored
	match kind:
		"police":
			return "Polizeifunk: Lage- oder Einsatzinformation."
		"transit":
			var line := tag.strip_edges()
			return "BVG-Durchsage für Linie %s: Linien- und Haltestelleninformation." % line \
				if not line.is_empty() else "BVG-Durchsage: Linien- und Haltestelleninformation."
		"weather":
			return "Wetterhinweis für Berlin."
		"kiez":
			return "Kurze Meldung aus dem Berliner Kiez."
		_:
			return "Verkehrsmeldung zu Stau oder Sperrungen."
