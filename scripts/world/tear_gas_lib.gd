class_name TearGasLib
extends RefCounted
## ============================================================
## TearGasLib — SEK-Tränengas, reine Mathe (Phase 26)
## ------------------------------------------------------------
## GTA5 NOOSE TRU (GTA Wiki [4][5]): wirft bei 4–5★ Tränengas auf
## Spieler in Deckung/Verschanzung, um ihn rauszutreiben. Wolke =
## DoT-Schaden, Bewegung möglich, dissipiert. Berlin: SEK-Wolke
## (Radius 4 m, 6 s Leben, 3 Schaden/0.5 s, Deckung wird verlassen).
## Eine Wahrheit für Wurf/Wolke — Logik UND Test.
## ============================================================

const THROW_RANGE := 20.0         # m Officer → Spieler
const THROW_COOLDOWN := 8.0       # s zwischen Würfen (pro Team)
const FUSE := 0.5                 # s Zünder bis die Wolke wirkt
const CLOUD_RADIUS := 4.0         # m Wirkungsradius
const CLOUD_LIFE := 6.0           # s Wolkenleben nach Zünder
const TICK := 0.5                 # s Schaden-Takt
const TICK_DAMAGE := 3.0          # Schaden pro Takt in der Wolke
const MAX_CLOUDS := 2             # gleichzeitige Wolken (iGPU)


## Wurf-Bedingung: Spieler in Deckung, Officer nah, Cooldown abgelaufen.
static func should_throw(dist: float, in_cover: bool, cooldown: float) -> bool:
	return in_cover and dist <= THROW_RANGE and cooldown <= 0.0


## Wolke wirkt (Zünder abgelaufen, Leben nicht vorbei)?
static func cloud_active(age: float) -> bool:
	return age >= FUSE and age <= FUSE + CLOUD_LIFE


## Spieler im Wirkungsradius?
static func in_cloud(dist: float) -> bool:
	return dist <= CLOUD_RADIUS


## Gesamtleben einer Wolke (Zünder + Leben).
static func total_life() -> float:
	return FUSE + CLOUD_LIFE
