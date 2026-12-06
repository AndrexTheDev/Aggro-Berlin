class_name PlateLib
extends RefCounted
## ============================================================
## PlateLib — Kennzeichen-Text, reine Mathe (Phase 27)
## ------------------------------------------------------------
## GTA Online (Rockstar Support/Sportskeeda [5][6][7]): Custom-
## Kennzeichen A–Z/0–9 + Leerzeichen, max 8 Zeichen, Anwenden $600.
## Berlin: €600, Label3D + weiße Platte hinten (1 Draw Call Text).
## Eine Wahrheit für Preis/Sanitize — Logik UND Test.
## ============================================================

const PRICE := 600                # € Anwenden (GTA Online $600)
const MAX_LEN := 8                # Zeichen inkl. Leerzeichen (GTA)
const DEFAULT := ""               # leer = Standard (keine Platte, idle-neutral)


## Text säubern: Großbuchstaben, nur A–Z/0–9/Space, max 8, getrimmt.
static func sanitize(text: String) -> String:
	var out := ""
	for ch in text.to_upper():
		var c := ch.unicode_at(0)
		var is_alnum := (c >= 65 and c <= 90) or (c >= 48 and c <= 57)
		if is_alnum or ch == " ":
			out += ch
		if out.length() >= MAX_LEN:
			break
	return out.strip_edges()


## Gültig (nicht leer nach Sanitize)?
static func is_valid(text: String) -> bool:
	return sanitize(text) != ""
