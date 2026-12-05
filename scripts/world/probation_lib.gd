class_name ProbationLib
extends RefCounted
## ============================================================
## ProbationLib — Bewährung nach Busted, reine Mathematik (Phase 30)
## ------------------------------------------------------------
## GTA VI (GameRant/Steam [1][4]): Busted/Surrender schaden dem Profil
## nicht — sauber bleiben ist der sichere Weg. Berlin-Adaption: nach
## Busted eine Bewährungsfrist; wer sauber bleibt, wird mit Profil-
## Abbau belohnt, wer rückfällig wird (Wanted >0), verliert sie.
## KEIN Heat-/Bail-Multiplikator (hält P27/P29-Regression stabil).
## Eine Wahrheit für Dauer/Bonus — Logik UND Test.
## ============================================================

const DURATION := 90.0        # s Bewährungsfrist (sauber bleiben)
const CLEAN_BONUS := 10.0     # Profil-Abbau bei erfolgreicher Bewährung


## Rückfall? Jedes Wanted-Level >0 widerruft die Bewährung.
static func is_violation(level: int) -> bool:
	return level > 0


## HUD-Text für die laufende Bewährung.
static func hud_text(remaining: float) -> String:
	return "Bewährung: %.0f s sauber bleiben" % maxf(0.0, remaining)
