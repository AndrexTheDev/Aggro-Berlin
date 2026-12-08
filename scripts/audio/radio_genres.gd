class_name RadioGenres
extends RefCounted
## ============================================================
## RadioGenres — Vermittler der drei prozeduralen Radiosender (Phase 86)
## ------------------------------------------------------------
## Liefert je Sender Metadaten (Tempo, Name, Titel) und rendert einen
## Track als Puffer. Die eigentlichen Arrangements liegen in
## RadioGenHipHop, RadioGenTechno und RadioGenReggae.
## ============================================================

const GENRES := ["hiphop", "techno", "reggae"]
const TITLES := {
	"hiphop": ["Kottbusser Tor", "Späti um Mitternacht", "Hinterhof", "U8 Richtung Nirgendwo",
		"Kiez-Runde", "Rückgrat", "Pflasterstein", "Dritter Stock"],
	"techno": ["Keller 03:00", "Stroboskop", "Kotti 130", "Nachtbus",
		"Rost", "Beton", "Schichtbetrieb", "Durchzug"],
	"reggae": ["Yaam Dub", "Spree-Skank", "Sonntag am See", "One Drop",
		"Dancehall Kiez", "Nebel", "Riddim 96", "Biergarten"],
}


## Track als Sample-Puffer (mono, RadioSynth.RATE). bars = Anzahl Takte.
static func render(genre: String, seed: int, bars: int = 16) -> PackedFloat32Array:
	match genre:
		"hiphop":
			return RadioGenHipHop.render(seed, bars)
		"techno":
			return RadioGenTechno.render(seed, bars)
		"reggae":
			return RadioGenReggae.render(seed, bars)
	return PackedFloat32Array()


## Track direkt als WAV (für Tests und den Ordner-Export).
static func render_track(genre: String, seed: int, bars: int = 16, loop: bool = false) -> AudioStreamWAV:
	return RadioSynth.to_wav(render(genre, seed, bars), loop)


## Tempo des Senders (Reggae hängt von der Variante ab).
static func bpm_for(genre: String, seed: int = 0) -> float:
	match genre:
		"hiphop":
			return RadioGenHipHop.BPM
		"techno":
			return RadioGenTechno.BPM
		"reggae":
			return RadioGenReggae.bpm_for(seed)
	return 0.0


## Untertitel je Sender und Seed (z. B. "Dancehall").
static func subtitle(genre: String, seed: int) -> String:
	if genre == "techno" and RadioGenTechno.is_electro(seed):
		return "Elektro"
	if genre == "reggae":
		return RadioGenReggae.variant_name(seed)
	return ""


## Track-Titel aus dem Seed (deterministisch).
static func title(genre: String, seed: int) -> String:
	var list: Array = TITLES.get(genre, ["Titel"])
	return "%s #%d" % [list[posmod(seed, list.size())], seed]
