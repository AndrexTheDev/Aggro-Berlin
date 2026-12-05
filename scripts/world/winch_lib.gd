class_name WinchLib
extends RefCounted
## ============================================================
## WinchLib — Abschlepp-Seilwinde, reine Mathe (Phase 28)
## ------------------------------------------------------------
## GTA V Abschleppwagen (Tonya „Pulling Favors"): Winde zieht das
## Pannenauto heran. Berlin (P23): Haken ≤6.5 m. P28: Seilwinde
## zieht aus ≤15 m mit 4 m/s heran, bis Haken-Reichweite. Kabel =
## dünne Box (kein Joint-Solver). Eine Wahrheit für Reichweite/
## Zugschritt — Logik UND Test.
## ============================================================

const WINCH_RANGE := 15.0         # m max. Seil-Länge
const WINCH_SPEED := 4.0          # m/s Zug-Geschwindigkeit


## Winde greift: Ziel in Seil-Reichweite (aber noch nicht am Haken).
static func can_winch(dist: float) -> bool:
	return dist <= WINCH_RANGE and dist > TowLib.HOOK_RANGE


## Neuer Abstand nach einem Zug-Schritt (nicht unter Haken-Reichweite).
static func winch_step(dist: float, delta: float) -> float:
	return maxf(TowLib.HOOK_RANGE, dist - WINCH_SPEED * delta)


## Kabel sichtbar: gezogen wird + Ziel in Reichweite.
static func cable_visible(dist: float, pulling: bool) -> bool:
	return pulling and dist <= WINCH_RANGE
