class_name StockLib
extends RefCounted
## ============================================================
## StockLib — Börse (LCN/BAWSAQ), reine Daten/Mathe (Phase 31)
## ------------------------------------------------------------
## GTA V (Eurogamer/IGN [1][3]): zwei Börsen im Phone-Browser. LCN
## offline/story-getrieben, BAWSAQ schneller/volatiler. Missions
## bewegen Aktien (Gewinner steigt, Verlierer fällt + Rebound).
## Berlin: seeded Random-Walk + Mean-Reversion + Missions-Schock.
## Eine Wahrheit für Ticker/Preise/Schocks — Logik UND Test.
## ============================================================

const EXCHANGES := ["LCN", "BAWSAQ"]

## Je Börse 4 Aktien (Berlin-Theme, GTA-artige Namen).
const STOCKS := {
	"LCN": [
		{"id": "STR", "name": "Sternburg Export", "base": 40.0},
		{"id": "BBG", "name": "Berliner Baugesellschaft", "base": 85.0},
		{"id": "SPA", "name": "Späti AG", "base": 22.0},
		{"id": "KIM", "name": "Kiez Immobilien", "base": 120.0},
	],
	"BAWSAQ": [
		{"id": "TSP", "name": "TechSpree", "base": 150.0},
		{"id": "MWK", "name": "Mauerwerk Konzern", "base": 64.0},
		{"id": "BER", "name": "Berolina Air", "base": 31.0},
		{"id": "HAV", "name": "Havel Energie", "base": 98.0},
	],
}

const REVERSION := 0.03       # Anteil Rückkehr zum Basispreis pro Tick
const LCN_NOISE := 0.015      # ±1.5 % pro Tick (offline, ruhig)
const BAWSAQ_NOISE := 0.035   # ±3.5 % pro Tick (volatiler)
const SHOCK_WIN := 0.18       # Gewinner +18 % bei Mission
const SHOCK_LOSE := -0.14     # Verlierer −14 % bei Mission


## Alle Ticker-IDs (flach).
static func all_ids() -> Array[String]:
	var out: Array[String] = []
	for ex in EXCHANGES:
		for s in STOCKS[ex]:
			out.append(str(s["id"]))
	return out


## Basispreis eines Tickers.
static func base_price(id: String) -> float:
	for ex in EXCHANGES:
		for s in STOCKS[ex]:
			if str(s["id"]) == id:
				return float(s["base"])
	return 50.0


## Börse eines Tickers.
static func exchange_of(id: String) -> String:
	for ex in EXCHANGES:
		for s in STOCKS[ex]:
			if str(s["id"]) == id:
				return ex
	return "LCN"


## Name eines Tickers.
static func stock_name(id: String) -> String:
	for ex in EXCHANGES:
		for s in STOCKS[ex]:
			if str(s["id"]) == id:
				return str(s["name"])
	return id


## Volatilität (Noise-Amplitude) einer Börse.
static func noise_for(id: String) -> float:
	return BAWSAQ_NOISE if exchange_of(id) == "BAWSAQ" else LCN_NOISE


## Ein Preis-Schritt: Mean-Reversion zum Basispreis + seeded Noise.
## rng ist eine seeded RandomNumberGenerator (deterministisch im Test).
static func step_price(id: String, price: float, rng: RandomNumberGenerator) -> float:
	var base := base_price(id)
	var reverted := lerpf(price, base, REVERSION)
	var noise := rng.randf_range(-noise_for(id), noise_for(id))
	return maxf(1.0, reverted * (1.0 + noise))


## Missions-Schock (GTA Lester): deterministisch aus der Missions-ID einen
## Gewinner (+) und Verlierer (−) wählen. Rückgabe {id: faktor}.
static func mission_shock(mission_id: String) -> Dictionary:
	var ids := all_ids()
	if ids.is_empty():
		return {}
	var h := absi(mission_id.hash())
	var winner := ids[h % ids.size()]
	var loser := ids[(h / 7 + 3) % ids.size()]
	if loser == winner:
		loser = ids[(h + 1) % ids.size()]
	return {winner: SHOCK_WIN, loser: SHOCK_LOSE}


## Handelswert (shares × Preis).
static func trade_value(shares: int, price: float) -> float:
	return float(shares) * price
