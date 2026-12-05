class_name RehabLib
extends RefCounted
## ============================================================
## RehabLib — Rehabilitation/Sozialstunden, reine Mathematik (Phase 30)
## ------------------------------------------------------------
## GTA VI (Steam/GameRant [1][4]): saubere Aktionen senken das
## Criminal-Profile. Berlin: auf der Wache Sozialstunden ableisten
## (Geld + Spielzeit) → aktiver Profil-Abbau. Irredeemable ist
## permanent (P29) → dort wirken Sozialstunden nicht.
## Eine Wahrheit für Kosten/Wirkung — Logik UND Test.
## ============================================================

const COST := 80              # € Sozialstunden-Gebühr
const PROFILE_REDUCE := 20.0  # Profil-Punkte Abbau pro Sitzung
const HOURS := 2.0            # Spielstunden pro Sitzung


## Sozialstunden möglich? Irredeemable ist permanent — nein.
static func can_rehab(irredeemable: bool) -> bool:
	return not irredeemable


## Gebühr für eine Sozialstunden-Sitzung.
static func rehab_cost() -> int:
	return COST
