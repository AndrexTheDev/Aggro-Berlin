class_name RadioLines
extends RefCounted
## ============================================================
## RadioLines — Durchsage-Texte (Polizei, ÖPNV, Autoradio)
## ------------------------------------------------------------
## Aus RadioCommsSystem ausgelagert (2026-12-07, Audit „Monolith“): reine
## Text-Tabellen, aus denen RadioCommsSystem je Durchsage wuerfelt.
## ============================================================

# ------------------------------------------------------------
# Berliner Durchsage-Texte (Klartext, Kiez-Flavour, kein TTS nötig)
# ------------------------------------------------------------
const POLICE_LINES := [
	"Leitstelle: Alle Einheiten — Alex, bitte melden. Dit war mal wieder nix.",
	"Leitstelle: Verfolgung, Richtung Südost — Zivilstreife folgt.",
	"Streife 3-12: Anfrage Koppel — Einheiten vor Ort.",
	"Leitstelle: SEV auf der A100 — alle Einheiten achtsam fahren.",
	"Streife 7-30: Kontrolle — dit Fahrzeug wartet am Alex.",
	"Leitstelle: 090-090-090, Meldung in Mitte — Break.",
]
const TRANSIT_TEMPLATES := [
	"Zurückbleiben bitte! Nächster Halt: %s.",
	"Achtung am Bahnsteig — nächster Halt: %s. Türen schließen selbständig.",
	"Wegen einer Störung im Betriebsablauf: %s mit Verspätung ca. zehn Minuten."
		+ " Wir bitten, um Entschuldigung.",
	"In Richtung %s — nächster Halt: %s.",
	"Umstieg geschlossen — bitte nutzen Sie den Ausgang Süd.",
]
const CAR_RADIO_TRAFFIC := [
	"Jawoll, hier der Stau-Ticker: Die A100 steht komplett, die A115 brennt"
		+ " auch schon wieder — wir berichten morgen früh.",
	"Achtung, alle Autofahrer: AVUS total gesperrt. Nutzt den Kiez oder dit Fahrrad, Bloque.",
	"Verkehrslage Berlin: Von Nord nach Süd Stau, von Ost nach West Stau — typisch, wa.",
	"Der Alex ist dicht wie immer — Umleitung über den Wedding, dit dauert höchstens länger.",
]
const CAR_RADIO_WEATHER := [
	"Das Wetter: 8 Grad, Niesel und grauer Himmel. Hauptsache, ihr seid wach.",
	"Sonnenschein ab morgen früh? In Berlin? Dit kann dauern, sag ick dir ehrlich.",
	"Wetter heute Abend: Regen mit 80 Prozent Chance — dit wird wieder ‘n Festival für Tauben.",
]
const CAR_RADIO_KIEZ := [
	"Kiez-News: Späti Mehmet hat wieder bis um Mitternacht auf — dit reicht dit ruhige Leben.",
	"Kiez-News: S-Bahn-Ersatzverkehr auf der Strecke Alex–Spandau. Busse fahren. Meistens.",
	"Kiez-News: Neue Graffiti-Crew gesichtet am Ostkreuz — dit Wetter hat sie erwischt.",
	"Kiez-News: Dit Licht am Potsdamer Platz — immer noch an. Immer noch hübsch.",
]
