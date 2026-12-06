class_name StockService
extends Node
## ============================================================
## StockService — Börse (LCN/BAWSAQ) Laufzeit (Phase 31)
## ------------------------------------------------------------
## GTA V (Eurogamer/IGN [1][3]): Kurse bewegen sich über die Zeit;
## Missionen lösen Schocks aus (Gewinner +, Verlierer −, dann Rebound
## durch Mean-Reversion). Kauf/Verkauf mit Game.money, Portfolio
## persistiert. PERFORMANCE: 1 Node, Preis-Tick alle 5 s (8 Aktien),
## kein Welt-Body/Mesh. UI lebt im KiezFon.
## ============================================================

const TICK_INTERVAL := 5.0    # s zwischen Kurs-Ticks

var _prices: Dictionary = {}      # id -> float
var _portfolio: Dictionary = {}   # id -> int (shares)
var _rng := RandomNumberGenerator.new()
var _tick_acc: float = 0.0


func _ready() -> void:
	add_to_group("stock_service")
	_rng.seed = 20261204
	for id in StockLib.all_ids():
		_prices[id] = StockLib.base_price(id)
		_portfolio[id] = 0
	# GTA Lester: Missionen bewegen Aktien.
	if has_node("/root/Missions"):
		get_node("/root/Missions").mission_completed.connect(_on_mission_completed)


func _process(delta: float) -> void:
	_tick_acc += delta
	if _tick_acc < TICK_INTERVAL:
		return
	_tick_acc = 0.0
	tick_prices()


## Ein Kurs-Tick für alle Aktien (Mean-Reversion + Noise).
func tick_prices() -> void:
	for id in _prices:
		_prices[id] = StockLib.step_price(str(id), float(_prices[id]), _rng)


## Missions-Schock anwenden (Gewinner steigt, Verlierer fällt).
func _on_mission_completed(id: String) -> void:
	apply_shock(StockLib.mission_shock(id))


func apply_shock(shock: Dictionary) -> void:
	for id in shock:
		if _prices.has(id):
			_prices[id] = maxf(1.0, float(_prices[id]) * (1.0 + float(shock[id])))


## Aktien kaufen (shares × Kurs). False bei zu wenig Geld / unbekannt.
func buy(id: String, shares: int) -> bool:
	if shares <= 0 or not _prices.has(id):
		return false
	var cost := int(ceil(StockLib.trade_value(shares, float(_prices[id]))))
	if not Game.spend_money(cost):
		return false
	_portfolio[id] = int(_portfolio.get(id, 0)) + shares
	return true


## Aktien verkaufen (shares × Kurs). False bei zu wenig Bestand.
func sell(id: String, shares: int) -> bool:
	if shares <= 0 or not _prices.has(id):
		return false
	var have := int(_portfolio.get(id, 0))
	if have < shares:
		return false
	_portfolio[id] = have - shares
	Game.add_money(int(floor(StockLib.trade_value(shares, float(_prices[id])))))
	return true


func get_price(id: String) -> float:
	return float(_prices.get(id, StockLib.base_price(id)))


func get_shares(id: String) -> int:
	return int(_portfolio.get(id, 0))


## Gesamtwert des Portfolios (shares × Kurs).
func portfolio_value() -> float:
	var v := 0.0
	for id in _portfolio:
		v += StockLib.trade_value(int(_portfolio[id]), get_price(str(id)))
	return v


func get_save_data() -> Dictionary:
	return {"prices": _prices.duplicate(), "portfolio": _portfolio.duplicate()}


func load_save_data(d: Dictionary) -> void:
	var p: Dictionary = d.get("prices", {})
	for id in p:
		if _prices.has(id):
			_prices[id] = float(p[id])
	var pf: Dictionary = d.get("portfolio", {})
	for id in pf:
		if _portfolio.has(id):
			_portfolio[id] = int(pf[id])
