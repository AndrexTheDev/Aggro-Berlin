extends Node
## ============================================================
## Phase-31-Headless-Test: Metropole — Börse (LCN/BAWSAQ),
## Ammu-Nation (Waffen/Munition/Rüstung), Straßen-Detail,
## Leben (Tagesplan/Dichte/Crowd) + Welt-Integration/Persistenz.
## Start: godot --headless --path . res://tests/phase31_test.tscn
## ============================================================

var _frames: int = 0
var _world: Node = null
var _player: PlayerController = null
var _stocks: StockService = null
var _crowd: CrowdSystem = null
var _poi_svc: Node = null
var _pool: NpcPool = null
var _traffic: TrafficManager = null
var _failures: Array[String] = []


func _ready() -> void:
	print("[P31] Lade Open World …")
	_world = load("res://scenes/world/world.tscn").instantiate()
	add_child(_world)


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P31] FAIL: ", msg)


func _ok(msg: String) -> void:
	print("[P31] ", msg)


func _process(_delta: float) -> void:
	_frames += 1
	match _frames:
		20: _setup()
		30: _check_stock_math()
		40: _check_stock_step()
		50: _check_stock_shock()
		60: _check_stock_trade()
		70: _check_stock_blocks()
		80: _check_stock_roundtrip()
		90: _check_ammu_math()
		100: _check_ammu_poi()
		110: _check_buy_weapon()
		120: _check_buy_ammo_armor()
		130: _check_armor_effect()
		140: _check_road_math()
		150: _check_road_prop()
		160: _check_life_math()
		170: _check_pool_density()
		180: _check_traffic_density()
		190: _check_night_reduction()
		200: _check_crowd()
		210: _check_phone_tab()
		220: _check_world()
		230: _finish()


func _setup() -> void:
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	_stocks = get_tree().get_first_node_in_group("stock_service") as StockService
	_crowd = get_tree().get_first_node_in_group("crowd_system") as CrowdSystem
	_poi_svc = get_tree().get_first_node_in_group("poi_service")
	_pool = get_tree().get_first_node_in_group("npc_pool") as NpcPool
	_traffic = get_tree().get_first_node_in_group("traffic_manager") as TrafficManager
	if _player == null or _stocks == null or _crowd == null or _poi_svc == null or _pool == null or _traffic == null:
		_fail("Spieler/Phase-31-Systeme fehlen")
		return
	Game.money = 50000
	Game.armor = 0.0
	Game.clear_wanted()
	_ok("Spieler + StockService/CrowdSystem/POIService/Pools bereit")


# ------------------------------------------------------------
# Börse
# ------------------------------------------------------------

func _check_stock_math() -> void:
	if StockLib.all_ids().size() != 8 or StockLib.EXCHANGES.size() != 2:
		_fail("Börse: falsche Anzahl Ticker/Börsen")
		return
	if StockLib.base_price("STR") != 40.0 or StockLib.exchange_of("TSP") != "BAWSAQ" or StockLib.exchange_of("STR") != "LCN":
		_fail("Börse: Basispreis/Börse-Zuordnung falsch")
		return
	if StockLib.noise_for("TSP") <= StockLib.noise_for("STR"):
		_fail("BAWSAQ nicht volatiler als LCN")
		return
	_ok("Börse-Mathe OK (8 Ticker, 2 Börsen, BAWSAQ volatiler)")


func _check_stock_step() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var p := 100.0
	var moved := false
	for i in 20:
		var np := StockLib.step_price("STR", p, rng)
		if absf(np - p) > 0.001:
			moved = true
		p = np
	if not moved:
		_fail("Kurs-Schritt bewegt Preis nicht")
		return
	# Mean-Reversion: nach vielen Ticks nähert sich der Preis dem Basispreis.
	for i in 300:
		p = StockLib.step_price("STR", p, rng)
	if absf(p - StockLib.base_price("STR")) > 20.0:
		_fail("Mean-Reversion zieht nicht zum Basispreis (%.1f)" % p)
		return
	_ok("Kurs-Schritt OK (Noise + Mean-Reversion zum Basispreis)")


func _check_stock_shock() -> void:
	var shock := StockLib.mission_shock("heist_bank")
	if shock.size() != 2:
		_fail("Missions-Schock nicht 2 Ticker")
		return
	var vals := shock.values()
	if not (float(vals[0]) > 0.0 and float(vals[1]) < 0.0) and not (float(vals[1]) > 0.0 and float(vals[0]) < 0.0):
		_fail("Schock nicht Gewinner+/Verlierer-")
		return
	var keys := shock.keys()
	if keys[0] == keys[1]:
		_fail("Schock: Gewinner == Verlierer")
		return
	_ok("Missions-Schock OK (Gewinner +, Verlierer −, verschieden)")


func _check_stock_trade() -> void:
	Game.money = 10000
	var price := _stocks.get_price("STR")
	if not _stocks.buy("STR", 5):
		_fail("Kauf fehlgeschlagen")
		return
	if _stocks.get_shares("STR") != 5:
		_fail("Bestand nicht 5 nach Kauf")
		return
	var expected_cost := int(ceil(5.0 * price))
	if Game.money != 10000 - expected_cost:
		_fail("Kaufpreis falsch abgebucht")
		return
	var money_before := Game.money
	if not _stocks.sell("STR", 5) or _stocks.get_shares("STR") != 0:
		_fail("Verkauf fehlgeschlagen")
		return
	if Game.money <= money_before:
		_fail("Verkauf schreibt nicht gut")
		return
	_ok("Börse-Handel OK (Kauf/Verkauf, Bestand, Geldfluss)")


func _check_stock_blocks() -> void:
	Game.money = 5
	if _stocks.buy("KIM", 10):
		_fail("Kauf trotz zu wenig Geld möglich")
		return
	if _stocks.sell("BER", 1):
		_fail("Verkauf ohne Bestand möglich")
		return
	Game.money = 50000
	_ok("Börse-Blocks OK (zu wenig Geld / kein Bestand abgelehnt)")


func _check_stock_roundtrip() -> void:
	_stocks.buy("STR", 3)
	var d := _stocks.get_save_data()
	if int(d["portfolio"]["STR"]) != 3:
		_fail("Börse-Save: Bestand falsch")
		return
	_stocks.sell("STR", 3)
	_stocks.load_save_data(d)
	if _stocks.get_shares("STR") != 3:
		_fail("Börse-Load: Bestand nicht wiederhergestellt")
		return
	_stocks.sell("STR", 3)
	_ok("Börse-Roundtrip OK (Kurse + Portfolio im Save)")


# ------------------------------------------------------------
# Ammu-Nation
# ------------------------------------------------------------

func _check_ammu_math() -> void:
	if AmmuLib.WEAPONS.size() != 4 or AmmuLib.ARMOR_PRICE != 250 or AmmuLib.AMMO_PRICE != 24:
		_fail("Ammu-Sortiment/Preise falsch")
		return
	if absf(AmmuLib.armor_reduction(0.0)) > 0.001 or absf(AmmuLib.armor_reduction(100.0) - 0.5) > 0.001:
		_fail("Rüstungs-Reduktion falsch (0→0, 100→0.5)")
		return
	var ak := AmmuLib.build_weapon("ak")
	if ak.base_damage != 28.0 or ak.base_magazine != 30 or ak.display_name != "AK Sturmgewehr":
		_fail("build_weapon Stats falsch")
		return
	_ok("Ammu-Mathe OK (4 Waffen, €250 Weste, Rüstung 0–50 %, AK-Stats)")


func _check_ammu_poi() -> void:
	var p := BerlinPOI.by_id("ammu_mitte")
	if p.is_empty() or int(p["type"]) != BerlinPOI.Type.WAFFENLADEN:
		_fail("Ammu-Nation-POI fehlt / falscher Typ")
		return
	if BerlinPOI.type_name(BerlinPOI.Type.WAFFENLADEN) != "Ammu-Nation":
		_fail("type_name falsch")
		return
	if BerlinPOI.by_id("ammu_neukoelln").is_empty():
		_fail("2. Filiale fehlt")
		return
	_ok("Ammu-POI OK (2 Filialen, Typ WAFFENLADEN, Name Ammu-Nation)")


func _check_buy_weapon() -> void:
	_poi_svc._current = BerlinPOI.by_id("ammu_mitte")
	Game.money = 10000
	_poi_svc._buy_weapon("ak")
	var ws := _player.get_weapon_system()
	if ws.weapon == null or ws.weapon.display_name != "AK Sturmgewehr":
		_fail("Waffe nicht gekauft/ausgerüstet")
		return
	if Game.money != 7500:
		_fail("Waffenpreis falsch (erwartet −2500)")
		return
	var in_locker := false
	for w in Game.weapon_locker:
		if str(w.get("name", "")) == "AK Sturmgewehr":
			in_locker = true
	if not in_locker:
		_fail("Gekaufte Waffe nicht im Locker (owned)")
		return
	_ok("Waffenkauf OK (AK equippt, −€2500, im Locker)")


func _check_buy_ammo_armor() -> void:
	var ws := _player.get_weapon_system()
	ws.weapon.current_ammo = 1
	Game.money = 1000
	_poi_svc._buy_ammo()
	if ws.weapon.current_ammo != ws.weapon.get_magazine_size():
		_fail("Munition nicht aufgefüllt")
		return
	_poi_svc._buy_armor()
	if absf(Game.armor - 100.0) > 0.01:
		_fail("Schutzweste setzt Rüstung nicht auf 100")
		return
	if Game.money != 1000 - 24 - 250:
		_fail("Munition/Weste-Preis falsch")
		return
	_ok("Munition/Weste OK (Magazin voll, Rüstung 100, €24+€250)")


func _check_armor_effect() -> void:
	Game.armor = 100.0
	_player.health = 100.0
	_player.apply_damage(20.0, _player.global_position, Vector3.FORWARD, "bullet", false)
	# 20 Schaden, Rüstung schluckt 10 → HP 90, Rüstung 90.
	if absf(_player.health - 90.0) > 0.01 or absf(Game.armor - 90.0) > 0.01:
		_fail("Rüstung reduziert Schaden nicht (HP %.1f, Armor %.1f)" % [_player.health, Game.armor])
		return
	_player.arrest_respawn(_player.global_position)
	if absf(Game.armor) > 0.01:
		_fail("Rüstung bei Busted nicht konfisziert")
		return
	_player.health = 100.0
	_ok("Rüstungs-Effekt OK (schluckt 50 %, bei Busted weg)")


# ------------------------------------------------------------
# Straßen-Detail
# ------------------------------------------------------------

func _check_road_math() -> void:
	if not RoadDetailLib.is_intersection(Vector2i(4, 4)) or RoadDetailLib.is_intersection(Vector2i(4, 3)):
		_fail("is_intersection falsch")
		return
	var sym := absf(RoadDetailLib.stripe_offset(0) + RoadDetailLib.stripe_offset(RoadDetailLib.CROSSWALK_N - 1))
	if sym > 0.001:
		_fail("Zebrastreifen nicht symmetrisch")
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 20:
		var k := RoadDetailLib.pick_prop(rng)
		if k < 0 or k >= RoadDetailLib.Prop.size():
			_fail("pick_prop außerhalb Enum")
			return
	_ok("Straßen-Mathe OK (Kreuzung, symmetrische Zebrastreifen, Prop-Wahl)")


func _check_road_prop() -> void:
	# _append_prop baut gültige Geometrie für alle Prop-Arten.
	for kind in RoadDetailLib.Prop.size():
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		WorldStreamer._append_prop(st, kind, Vector3.ZERO)
		var mesh := st.commit()
		if mesh == null or mesh.get_surface_count() == 0:
			_fail("Prop %d ohne Geometrie" % kind)
			return
	_ok("Street-Props OK (Hydrant/Bank/Mülleimer/Fahrradständer/Kübel bauen Mesh)")


# ------------------------------------------------------------
# Leben
# ------------------------------------------------------------

func _check_life_math() -> void:
	if absf(LifeLib.density(23.0) - 0.3) > 0.001 or absf(LifeLib.density(12.0) - 0.8) > 0.001 or absf(LifeLib.density(8.0) - 1.0) > 0.001:
		_fail("Dichtekurve falsch (Nacht 0.3 / Tag 0.8 / Rush 1.0)")
		return
	if not LifeLib.is_rush(8.0) or not LifeLib.is_rush(17.0) or LifeLib.is_rush(12.0):
		_fail("is_rush falsch")
		return
	if LifeLib.civ_target(16, 23.0) >= LifeLib.civ_target(16, 8.0):
		_fail("Nacht nicht weniger Zivilisten als Rush")
		return
	_ok("Leben-Mathe OK (Nacht 0.3 / Tag 0.8 / Rush 1.0, Targets skalieren)")


func _check_pool_density() -> void:
	var dn := get_tree().get_first_node_in_group("day_night")
	if dn != null:
		dn.call("set_hour", 8.0)   # Rush → volle Dichte
	_pool.force_manage()
	var target := LifeLib.civ_target(NpcPool.MAX_CIV, 8.0)
	if _pool.get_active_count() < target:
		_fail("Pool füllt nicht auf Tagesplan-Ziel (%d < %d)" % [_pool.get_active_count(), target])
		return
	_ok("Pool-Dichte OK (Rush-Hour füllt auf %d Zivilisten)" % target)


func _check_traffic_density() -> void:
	_traffic.force_manage()
	var target := LifeLib.traffic_target(TrafficManager.MAX_TRAFFIC, 8.0)
	if _traffic.get_traffic_count() < target:
		_fail("Verkehr füllt nicht auf Tagesplan-Ziel (%d < %d)" % [_traffic.get_traffic_count(), target])
		return
	_ok("Verkehrs-Dichte OK (Rush-Hour füllt auf %d Autos)" % target)


func _check_night_reduction() -> void:
	var dn := get_tree().get_first_node_in_group("day_night")
	if dn != null:
		dn.call("set_hour", 23.0)   # Nacht → wenig
	_pool.force_manage()
	var night_target := LifeLib.civ_target(NpcPool.MAX_CIV, 23.0)
	if _pool.get_active_count() > night_target + 1:
		_fail("Nacht reduziert Pool nicht (%d > %d)" % [_pool.get_active_count(), night_target])
		return
	if dn != null:
		dn.call("set_hour", 8.0)
	_ok("Nacht-Reduktion OK (Pool schrumpft auf %d Zivilisten)" % night_target)


func _check_crowd() -> void:
	if CrowdLib.count_for(1.0) != CrowdLib.MAX or CrowdLib.count_for(0.3) >= CrowdLib.MAX:
		_fail("CrowdLib.count_for falsch")
		return
	if _crowd.get_count() <= 0 or _crowd.get_count() > CrowdLib.MAX:
		_fail("CrowdSystem ohne/budget-überschreitende Instanzen (%d)" % _crowd.get_count())
		return
	# Phase 34: Crowd auf mehrere Varianten-MultiMeshes verteilt -> Summe prüfen.
	var mm: MultiMesh = _crowd._mm
	if mm == null or _crowd.get_instance_total() != _crowd.get_count():
		_fail("MultiMesh-Instanzanzahl inkonsistent")
		return
	_ok("Crowd OK (%d Fern-Passanten in %d Varianten, Dichte-skaliert)" % [_crowd.get_count(), _crowd.get_variant_count()])


# ------------------------------------------------------------
# Welt-Integration
# ------------------------------------------------------------

func _check_phone_tab() -> void:
	var phone := get_node_or_null("/root/Phone")
	if phone == null:
		_fail("KiezFon fehlt")
		return
	phone._set_tab(2)   # Börse-Tab bauen (darf nicht crashen)
	if phone._tab != 2:
		_fail("Börse-Tab nicht gesetzt")
		return
	phone._set_tab(0)
	_ok("KiezFon-Börse-Tab OK (Tab 2 baut Kurse/Buttons)")


func _check_world() -> void:
	Game.armor = 75.0
	Game.save_game()
	var f := FileAccess.open(Game.SAVE_PATH, FileAccess.READ)
	if f == null:
		_fail("Save-Datei nicht lesbar")
		return
	var spb := StreamPeerBuffer.new()
	spb.data_array = f.get_buffer(f.get_length())
	f.close()
	var save: Dictionary = spb.get_var()
	if not save.has("phase31"):
		_fail("phase31 fehlt im Gesamt-Save")
		return
	var p31: Dictionary = save["phase31"]
	if absf(float(p31.get("armor", 0.0)) - 75.0) > 0.01 or not p31.has("stocks"):
		_fail("phase31-Save: Rüstung/Börse falsch")
		return
	Game.armor = 0.0
	_ok("Welt-Integration OK (Gruppen, Save-Key phase31 mit Rüstung + Börse)")


func _finish() -> void:
	if _failures.is_empty():
		print("[P31] PASS — alle Checks grün (Börse, Ammu-Nation, Straßen-Detail, Leben/Crowd)")
		get_tree().quit(0)
	else:
		print("[P31] FAIL — %d Fehler" % _failures.size())
		get_tree().quit(1)
