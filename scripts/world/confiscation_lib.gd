class_name ConfiscationLib
extends RefCounted
## ============================================================
## ConfiscationLib — Waffen-Beschlagnahmung, reine Mathe (Phase 29)
## ------------------------------------------------------------
## GTA V Story (GTA Zone/WikiGTA [6][7]): Busted konfisziert die
## Waffe in der Hand (+ Ammo/Armor), Bail, Respawn vor der Wache.
## Berlin: equippte Waffe → Asservatenkammer der nächsten Wache,
## Lösegebühr €150. Eine Wahrheit für die Gebühr — Logik UND Test.
## ============================================================

const FEE := 150                  # € Lösegebühr Asservatenkammer


## Lösegebühr für die konfiszierte Waffe.
static func release_cost() -> int:
	return FEE
