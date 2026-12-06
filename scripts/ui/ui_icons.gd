class_name UIIcons
extends RefCounted
## ============================================================
## UIIcons — zentrale Verwaltung der Kiez-UI-Icons (Phase 42).
## ------------------------------------------------------------
## assets/ui/icons/ (CC0, zuujis-cc0 — siehe CREDITS.md). Nur
## geladene Motivnamen, keine Karteileichen. Texturen werden pro
## Name einmal geladen und gecacht. Fehlende/nicht importierte
## Datei -> null statt Crash (UI fällt auf Text zurück).
## PERFORMANCE: 6 Dateien à ~4 KB, 1 Load je Motiv, null Draw Calls
## außer den Icon-Flächen der Controls.
## ============================================================

const ICON_DIR := "res://assets/ui/icons/"
const ICON_PX := 22   # Buttons; Kopfzeilen nutzen 20 px.

static var _cache: Dictionary = {}

static func tex(name: String) -> Texture2D:
	if _cache.has(name):
		return _cache[name] as Texture2D
	var t := load(ICON_DIR + name + ".webp") as Texture2D
	if t == null:
		push_warning("UIIcons: %s.webp nicht gefunden/nicht importiert" % name)
	_cache[name] = t
	return t

## Button-Icon setzen (gecacht, harmlos bei fehlender Datei).
static func apply(btn: Button, name: String) -> void:
	var t := tex(name)
	if t == null:
		return
	btn.icon = t
	btn.expand_icon = false
	btn.add_theme_constant_override("icon_max_width", ICON_PX)

## Freies Icon-TextureRect für eigene Layouts (Kopfzeilen etc.).
static func rect(name: String, px: float) -> TextureRect:
	var t := tex(name)
	var r := TextureRect.new()
	if t != null:
		r.texture = t
	r.custom_minimum_size = Vector2(px, px)
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	return r
