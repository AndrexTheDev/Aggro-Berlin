class_name MapMarkers
extends RefCounted
## ============================================================
## MapMarkers — Karten-Symbole für Vollkarte und Minimap (Phase 76)
## ------------------------------------------------------------
## Reines Control.draw (keine Textur, kein VRAM): Versteck-Haus,
## aktives Versteck (Ring), Kiez-Konflikt (Kreuz im Ring).
## ============================================================

const COL_OWNED := Color(0.3, 0.95, 0.5, 0.95)
const COL_FOR_SALE := Color(0.62, 0.66, 0.72, 0.8)
const COL_ACTIVE := Color(1.0, 0.95, 0.5, 0.95)
const COL_CONFLICT := Color(1.0, 0.55, 0.2, 0.95)
const COL_UNKNOWN := Color(0.45, 0.48, 0.52, 0.55)


## Haus-Symbol (Dach + Körper), s = halbe Breite.
static func house(ci: CanvasItem, c: Vector2, s: float, col: Color) -> void:
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s), c + Vector2(s, -s * 0.1),
		c + Vector2(-s, -s * 0.1)]), col)
	ci.draw_rect(Rect2(c + Vector2(-s * 0.72, -s * 0.1), Vector2(s * 1.44, s * 0.95)), col, true)


## Ring um das aktive Versteck.
static func active_ring(ci: CanvasItem, c: Vector2, r: float) -> void:
	ci.draw_arc(c, r, 0.0, TAU, 24, COL_ACTIVE, 1.5)


## Kiez-Konflikt: Ring + gekreuzte Schläger.
static func conflict(ci: CanvasItem, c: Vector2, s: float, col: Color) -> void:
	ci.draw_arc(c, s, 0.0, TAU, 20, col, 1.5)
	ci.draw_line(c + Vector2(-s * 0.55, -s * 0.55), c + Vector2(s * 0.55, s * 0.55), col, 2.0)
	ci.draw_line(c + Vector2(s * 0.55, -s * 0.55), c + Vector2(-s * 0.55, s * 0.55), col, 2.0)
