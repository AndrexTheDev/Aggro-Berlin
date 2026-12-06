class_name ProfileLib
extends RefCounted
## ============================================================
## ProfileLib — Criminal-Profile, reine Mathe (Phase 29)
## ------------------------------------------------------------
## GTA VI (GTA Wiki/GTA Boss [1][3]): 5 Stufen Professional →
## Hardened → Violent → Psycho → Irredeemable (permanent). Misst
## WIE man Verbrechen begeht, separat vom Wanted, überlebt Busted.
## Steuert Polizei-Tödlichkeit + ob Verhaftung/Ergeben möglich ist.
## Eine Wahrheit für Stufen/Effekte — Logik UND Test.
## ============================================================

enum Tier { PROFESSIONAL, HARDENED, VIOLENT, PSYCHO, IRREDEEMABLE }

## Punkte-Grenzen je Stufe (Index = Tier-Untergrenze).
const THRESHOLDS := [0.0, 40.0, 90.0, 150.0, 220.0]
const IRREDEEMABLE_AT := 220.0    # ab hier permanent (GTA: 2 Warnungen)
const COP_KILL := 15.0            # Cop getötet → stark gewalttätig
const CIV_KILL := 10.0            # Zivilist getötet
const COP_HURT := 2.0             # Cop nur verletzt (Hardened-Richtung)
const CLEAN_DECAY := 1.0          # Punkte/s Abstieg bei sauberer Zeit
const CLEAN_GRACE := 10.0         # s Karenz nach letztem Verbrechen


## Stufe aus Punkten (Irredeemable-Lock hat Vorrang).
static func tier_for_points(points: float, irredeemable: bool) -> int:
	if irredeemable:
		return Tier.IRREDEEMABLE
	var t := Tier.PROFESSIONAL
	for i in THRESHOLDS.size():
		if points >= THRESHOLDS[i]:
			t = i
	return t


## Name einer Stufe.
static func tier_name(tier: int) -> String:
	match tier:
		Tier.PROFESSIONAL: return "Professional"
		Tier.HARDENED: return "Hardened"
		Tier.VIOLENT: return "Violent"
		Tier.PSYCHO: return "Psycho"
		Tier.IRREDEEMABLE: return "Irredeemable"
	return "Professional"


## Ergeben möglich? GTA: bis Violent ja, ab Psycho nein.
static func can_surrender(tier: int) -> bool:
	return tier <= Tier.VIOLENT


## Verhaftung möglich? Ab Psycho schießt die Polizei tödlich statt zu verhaften.
static func can_arrest(tier: int) -> bool:
	return tier <= Tier.VIOLENT


## Ab welcher Stern-Stufe schießt die Polizei (statt anzuhalten)?
## Professional/Hardened: ab 2★ (hält bei 1★). Violent+: ab 1★.
static func lethal_star(tier: int) -> int:
	return 2 if tier <= Tier.HARDENED else 1


## Wird mit diesem Punktestand Irredeemable erreicht (permanent)?
static func reaches_irredeemable(points: float) -> bool:
	return points >= IRREDEEMABLE_AT
