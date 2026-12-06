class_name SeasonLib
extends RefCounted
## ============================================================
## SeasonLib — EINE Jahreszeiten-Wahrheit (Phase 21)
## ------------------------------------------------------------
## Berlin-Jahreszeiten für die Park-Seasons: 32-Tage-Jahr, 8 Tage
## pro Jahreszeit (spielbare Kompression, dokumentiert). Tag 0 =
## Frühling, ein Montag. Färbt Laub/Busch/Gras/Rasen über MatLib
## (Kiefer bleibt immergrün), steuert Zivil-Dichte und die
## Saison-Regeln der neuen Parks:
##  * Viktoriapark-Wasserfall: real Gründonnerstag–Mitte/Ende Oktober,
##    tägl. 9–21 Uhr (berlin.de) → Spiel: nicht Winter, 9–21 Uhr.
##  * Mauerpark-Karaoke: real Mitte Mai–Mitte Oktober, So ab 15 Uhr
##    (Grün Berlin) → Spiel: Sommer, Sonntag, 15–19 Uhr.
##  * Mauerpark-Flohmarkt: real ganzjährig So 10–18 Uhr (Marktverwaltung/
##    berlin.de) → Spiel: Sonntag 10–18 Uhr, auch im Winter.
## Reine Statik für headless Tests. Muster: krzmig/godot-simple-sky-project
## (MIT, Seasons-Idee) + TCA_Weather_System (MIT) — nur die Idee, eigener Code.
## ------------------------------------------------------------
## PERFORMANCE: nur Material-Albedo bei Jahreszeiten-Wechsel (kein Mesh-
## Tausch, keine Extra-Geometrie). Eine Wahrheit für DayNight/Parks/Test.
## ============================================================

enum Season { FRUEHLING, SOMMER, HERBST, WINTER }

const SEASON_DAYS := 8          # Spieltage pro Jahreszeit
const YEAR_DAYS := 32           # 4 × 8
const NAMES := ["Frühling", "Sommer", "Herbst", "Winter"]
const WEEKDAYS := ["Mo", "Di", "Mi", "Do", "Fr", "Sa", "So"]

## Laub-Farbe je Jahreszeit (Kiefer bleibt immergrün, wird nicht gefärbt).
static var LEAF_COLORS := [
	Color(0.26, 0.44, 0.20),   # Frühling: frisches Grün
	Color(0.18, 0.34, 0.14),   # Sommer: sattes Grün (MatLib-Default)
	Color(0.55, 0.32, 0.10),   # Herbst: Orange/Braun (Laubwechsel)
	Color(0.30, 0.28, 0.24),   # Winter: kahl/grau
]
static var BUSH_COLORS := [
	Color(0.20, 0.36, 0.16),
	Color(0.13, 0.27, 0.12),
	Color(0.40, 0.26, 0.10),
	Color(0.24, 0.24, 0.22),
]
static var GRASS_COLORS := [
	Color(0.20, 0.28, 0.14),
	Color(0.16, 0.20, 0.12),
	Color(0.30, 0.26, 0.12),
	Color(0.30, 0.32, 0.34),   # Winter: bereift
]
static var LAWN_COLORS := [
	Color(0.24, 0.44, 0.18),
	Color(0.20, 0.38, 0.16),
	Color(0.38, 0.32, 0.14),
	Color(0.34, 0.36, 0.38),
]


## Spieltag aus absoluten Spielstunden (Start 09:00 → Tag 0).
static func day_from_hours(total_hours: float) -> int:
	return int(floorf((DayNight.START_HOUR + total_hours) / 24.0))


## Jahreszeit (0..3) für einen Spieltag.
static func season_for_day(day: int) -> int:
	return (day / SEASON_DAYS) % 4


## Wochentag 0=Montag … 6=Sonntag.
static func day_of_week(day: int) -> int:
	return day % 7


static func is_sunday(day: int) -> bool:
	return day_of_week(day) == 6


## Zivil-Dichte-Faktor je Jahreszeit (Winter weniger Leben im Park).
static func civilian_factor(season: int) -> float:
	match season:
		Season.FRUEHLING: return 0.9
		Season.SOMMER: return 1.0
		Season.HERBST: return 0.85
		Season.WINTER: return 0.6
	return 1.0


## Viktoriapark-Wasserfall aktiv? (real April–Oktober, 9–21 Uhr).
static func waterfall_active(season: int, hour: float) -> bool:
	return season != Season.WINTER and hour >= 9.0 and hour <= 21.0


## Mauerpark-Karaoke aktiv? (real Mitte Mai–Mitte Okt, So ab 15 Uhr).
static func karaoke_active(season: int, day: int, hour: float) -> bool:
	return season == Season.SOMMER and is_sunday(day) and hour >= 15.0 and hour <= 19.0


## Mauerpark-Flohmarkt aktiv? (real ganzjährig So 10–18 Uhr).
static func flea_market_active(day: int, hour: float) -> bool:
	return is_sunday(day) and hour >= 10.0 and hour <= 18.0


## Färbt die geteilten Vegetations-Materialien (eine Albedo-Änderung,
## wirkt sofort auf alle MultiMeshes/Chunks). Kiefer bleibt immergrün.
static func apply(season: int) -> void:
	var s := clampi(season, 0, 3)
	MatLib.get_mat("leaf").albedo_color = LEAF_COLORS[s]
	MatLib.get_mat("bush").albedo_color = BUSH_COLORS[s]
	MatLib.get_mat("grass").albedo_color = GRASS_COLORS[s]
	MatLib.get_mat("park_lawn").albedo_color = LAWN_COLORS[s]


## HUD-Text: "Tag 12 · Herbst · Mi".
static func label(day: int) -> String:
	return "Tag %d · %s · %s" % [day, NAMES[season_for_day(day)], WEEKDAYS[day_of_week(day)]]
