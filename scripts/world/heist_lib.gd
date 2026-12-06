class_name HeistLib
extends RefCounted
## ============================================================
## HeistLib — Endgame-Heist „Der Große Kiez-Coup", Mathe (Phase 24)
## ------------------------------------------------------------
## GTA5 Heist-Struktur (GTA Wiki [12], Casino-Guide [14]):
## Planung → Setup-Missionen → Finale → Payout mit Crew-Cuts.
## Crew (Fahrer/Gunman/Planer) nimmt Prozent vor der Verteilung,
## Lester 5 %. Elite-Bonus für schnell + sauber. Berlin: KaDeWe-
## Juwelier-Etage (= Jewel Store Job), Kontakt „Lasse", 3 Setups
## (Fluchtwagen/Bohrer+Masken/Ausgucken), Finale Tresor → 4★ →
## Flucht zum Versteck. Unlock nach allen 6 Story-Aufträgen.
## Eine Wahrheit für Cuts/Payout/Gates — Logik UND Test.
## ============================================================

const SETUPS: Array[String] = ["car", "tools", "scope"]
const SETUP_NAMES: Array[String] = ["Fluchtwagen", "Bohrer & Masken", "Ausgucken"]
const BASE_TAKE := 50000          # € Beute (KaDeWe-Juwelen)
const CREW_CUT := 0.15            # 3 × 5 % (Lasse/Fahrer/Schütze)
const PLAYER_SHARE := 0.85        # Rest für den Spieler
const ELITE_BONUS := 5000         # € Bonus schnell + lebendig
const ELITE_TIME := 300.0         # s Finale unter 5 min = Elite
const DRILL_TIME := 6.0           # s E halten am Tresor
const ESCAPE_HEAT := 80.0         # Heat beim Beute-Griff = 4★
const COOLDOWN_DAYS := 1          # Tage zwischen Coups
const UNLOCK_MISSIONS := 6        # alle Story-Aufträge (3 Bosse × 2)
const APPROACH_RADIUS := 12.0     # m Zielzone KaDeWe
const DRILL_RADIUS := 6.0         # m Tresor-Bohrzone
const HIDEOUT_RADIUS := 12.0      # m Versteck-Abgabe
const SETUP_RADIUS := 8.0         # m Setup-Interaktionsradius
const SCOPE_TIME := 3.0           # s Ausgucken stehenbleiben
const CAR_SETUP_RADIUS := 10.0    # m Fluchtwagen ins Versteck stellen

## Ziel-Orte (feste Berlin-Positionen, POI-basiert).
const VAULT_POI := "supermarkt_kadewe"          # KaDeWe = Juwelier-Etage
const TOOLS_POI := "werkstatt_kreuzberg"        # Werkstatt = Bohrer/Masken
const HIDEOUT_POS := Vector3(120, 0, -320)      # Hinterhof-Versteck (Mitte)
const CAR_SPAWN := Vector3(400, 0, 300)         # Fluchtwagen-Parkplatz


## Payout: Beute × Spieler-Anteil + Elite-Bonus.
static func payout(elite: bool) -> int:
	var share := int(round(float(BASE_TAKE) * PLAYER_SHARE))
	return share + (ELITE_BONUS if elite else 0)


## Crew-Cut-Betrag (zur Anzeige im Brett).
static func crew_cut_amount() -> int:
	return int(round(float(BASE_TAKE) * CREW_CUT))


## Alle Setups erledigt?
static func all_setups_done(done: Array) -> bool:
	if done.size() < SETUPS.size():
		return false
	for d in done:
		if not bool(d):
			return false
	return true


## Finale startbar? Alle Setups + Unlock + Cooldown vorbei.
static func can_start_finale(done: Array, missions_completed: int, days_since: int) -> bool:
	return all_setups_done(done) \
		and missions_completed >= UNLOCK_MISSIONS \
		and days_since >= COOLDOWN_DAYS


## Heist freigeschaltet (genug Story-Aufträge)?
static func unlocked(missions_completed: int) -> bool:
	return missions_completed >= UNLOCK_MISSIONS


## Elite: Finale unter ELITE_TIME und Spieler lebt.
static func is_elite(elapsed: float, alive: bool) -> bool:
	return alive and elapsed <= ELITE_TIME


## Setup-Index für einen Typ (-1 wenn unbekannt).
static func setup_index(kind: String) -> int:
	return SETUPS.find(kind)
