extends Node
## ============================================================
## Phase-72-Headless-Test: Beute & Hehlerei — Warenkatalog,
## Traglast, 6 Abgabeorte (Stammdaten + Standorte), Marktpreis
## (Tageskurs/Sättigung), Ruf-Schnitt, Zuverlässigkeits-Würfel,
## Verkauf, Tageslimit, Aufpasser (Heat + verbrannt), Vertreiben,
## Pannen (Kontakt nicht da/Polizei-Tipp), Raub-Beute, Busted-
## Konfiskation, Bergung, Hehler-Menü, Persistenz.
## Start: godot --headless --path . res://tests/phase72_test.tscn
## ============================================================

var _frames: int = 0
var _world: Node = null
var _player: PlayerController = null
var _fs: FactionSystem = null
var _cs: ClothingSystem = null
var _pool: NpcPool = null
var _poi: POIService = null
var _dn: DayNight = null
var _fence: FenceSystem = null
var _arrest: ArrestService = null
var _failures: Array[String] = []
var _done: Dictionary = {}
## Jeder Check muss sich am Ende markieren — ein Laufzeitfehler bricht die
## Funktion vorher ab und würde sonst unbemerkt als "grün" durchgehen.
const CHECKS: Array[String] = [
	"setup", "goods", "carry", "spots", "market", "access", "dice", "sell",
	"saturation", "limits", "watch", "chase", "mishap", "robbery", "busted",
	"salvage", "menu", "save",
]

const TRACK := Vector3(220, 1.0, 0)


func _ready() -> void:
	print("[P72] Lade Open World …")
	_world = load("res://scenes/world/world.tscn").instantiate()
	add_child(_world)


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P72] FAIL: ", msg)


func _ok(msg: String) -> void:
	print("[P72] ", msg)


func _mark(id: String) -> void:
	_done[id] = true


func _process(_delta: float) -> void:
	_frames += 1
	match _frames:
		20: _setup()
		30: _check_goods()
		40: _check_carry()
		50: _check_spots()
		60: _check_market()
		70: _check_access()
		80: _check_dice()
		90: _check_sell()
		100: _check_saturation()
		110: _check_limits()
		120: _check_watch()
		130: _check_chase()
		140: _check_mishap()
		150: _check_robbery()
		160: _check_busted()
		170: _check_salvage()
		180: _check_menu()
		190: _check_save()
		200: _finish()


func _setup() -> void:
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	_fs = get_tree().get_first_node_in_group("faction_system") as FactionSystem
	_cs = get_tree().get_first_node_in_group("clothing_system") as ClothingSystem
	_pool = get_tree().get_first_node_in_group("npc_pool") as NpcPool
	_poi = get_tree().get_first_node_in_group("poi_service") as POIService
	_dn = get_tree().get_first_node_in_group("day_night") as DayNight
	_fence = get_tree().get_first_node_in_group("fence_system") as FenceSystem
	_arrest = get_tree().get_first_node_in_group("arrest_service") as ArrestService
	if _player == null or _fs == null or _cs == null or _pool == null or _poi == null \
			or _dn == null or _fence == null or _arrest == null:
		_fail("Spieler/FactionSystem/ClothingSystem/NpcPool/POIService/DayNight/FenceSystem/ArrestService fehlen")
		return
	_pool.set_process(false)   # Pool-Verwaltung nur gezielt
	_fence.set_process(false)  # Aufpasser-Tick nur gezielt (force_tick)
	for npc in _pool._active:
		npc.set_faction("", "")
		npc.set_physics_process(false)
	_reset_factions()
	_reset_fence()
	Game.money = 100000
	Game.components = {}
	Game.clear_wanted()
	_player.global_position = TRACK
	_player.velocity = Vector3.ZERO
	_player.rotation = Vector3.ZERO
	_player.health = 100.0
	var body := _player.get_body_system()
	if body != null:
		body.heal_all()   # geladener Spielstand (Slice-Lauf) darf keine Blutung mitbringen
	_dn.set_hour(12.0)
	_dn.set_day(0)
	_cs.equip_set("kiez")
	_ok("Spieler + FenceSystem bereit (Pool- und Aufpasser-Tick angehalten)")
	_mark("setup")


func _reset_factions() -> void:
	_fs.rep = FactionLib.default_rep()
	_fs.control = FactionLib.default_control()


func _reset_fence() -> void:
	_fence.close()
	for s in FenceLib.SPOTS:
		_fence._state[str(s["id"])] = _fence._fresh_state(s)
	_fence._sold.clear()
	_fence._salvage_day = -1
	_fence._hide_lookout()
	_fence._visit_rolled = false
	_fence._visit_bonus = false
	_fence._visit_outcome = FenceLib.Outcome.OK
	_fence._notice = ""


func _near(x: float) -> bool:
	return absf(x) < 0.0001


func _poi_button(prefix: String) -> Button:
	for ch in _poi._list.get_children():
		if ch is Button and (ch as Button).text.begins_with(prefix):
			return ch as Button
	return null


func _fence_texts() -> String:
	var texts: Array[String] = []
	for ch in _fence._list.get_children():
		if ch is Label:
			texts.append((ch as Label).text)
	return "\n".join(texts)


func _fence_button(prefix: String) -> Button:
	for ch in _fence._list.get_children():
		if ch is Button and (ch as Button).text.contains(prefix):
			return ch as Button
	return null


# ------------------------------------------------------------
# Lib
# ------------------------------------------------------------

func _check_goods() -> void:
	if GoodsLib.GOODS.size() != 7 or GoodsLib.CATEGORIES.size() != 4:
		_fail("Warenkatalog falsch (7 Waren, 4 Kategorien)")
		return
	var ids := ["scrap_metal", "copper", "electronics", "car_parts", "cigarettes", "meds", "jewelry"]
	var bases := [12, 45, 60, 180, 90, 140, 900]
	var hots := [0, 1, 1, 2, 1, 2, 3]
	for i in ids.size():
		var g := GoodsLib.by_id(ids[i])
		if g.is_empty() or int(g["base"]) != bases[i] or int(g["hot"]) != hots[i]:
			_fail("Waren-Stammdaten falsch (%s)" % ids[i])
			return
	if not GoodsLib.is_good("cigarettes") or GoodsLib.is_good("spring") or GoodsLib.is_good("bandage"):
		_fail("is_good unterscheidet Waren und Komponenten nicht")
		return
	var inv := {"scrap_metal": 3, "copper": 2, "spring": 9, "bandage": 4}
	if GoodsLib.count(inv) != 5 or GoodsLib.free_slots(inv, 12) != 7 or GoodsLib.free_slots(inv, 4) != 0:
		_fail("count/free_slots falsch")
		return
	var hot := GoodsLib.confiscatable({"car_parts": 2, "meds": 1, "jewelry": 1, "cigarettes": 5,
		"electronics": 2, "copper": 3, "scrap_metal": 4})
	if hot.size() != 3 or int(hot.get("car_parts", 0)) != 2 or int(hot.get("meds", 0)) != 1 \
			or int(hot.get("jewelry", 0)) != 1:
		_fail("Konfiszierbare Ware (hot ≥ 2) falsch")
		return
	if GoodsLib.summary(hot) != "2× Kfz-Teile, 1× Apothekenware, 1× Juwelen":
		_fail("Zusammenfassung falsch (%s)" % GoodsLib.summary(hot))
		return
	_ok("Waren OK (7 Waren, 4 Kategorien, hot 0–3, konfisziert ab hot 2)")
	_mark("goods")


func _check_carry() -> void:
	_cs.equip_set("kiez")
	Game.components = {"scrap_metal": 5, "spring": 4}
	var limit := Game.carry_limit()
	if _cs.carry_bonus() != 4 or limit != GoodsLib.CARRY_BASE + 4 or Game.goods_count() != 5 \
			or Game.carry_free() != limit - 5:
		_fail("Traglast falsch (limit=%d count=%d free=%d)" % [limit, Game.goods_count(), Game.carry_free()])
		return
	if Game.add_good("cigarettes", 3) != 3 or int(Game.components.get("cigarettes", 0)) != 3:
		_fail("Ware aufnehmen falsch")
		return
	var free := limit - 8
	if Game.add_good("copper", 50) != free or int(Game.components.get("copper", 0)) != free \
			or Game.carry_free() != 0:
		_fail("Aufnahme über die Traglast hinaus falsch")
		return
	if Game.add_good("copper", 1) != 0 or Game.add_good("spring", 2) != 0 \
			or int(Game.components.get("spring", 0)) != 4:
		_fail("Volle Traglast nimmt trotzdem auf")
		return
	# Nach dem Abgeben bleibt der Restbestand (5 Schrott + 3 Zigaretten = 8 Stück).
	if Game.remove_good("copper", 2) != 2 or Game.remove_good("copper", 999) != free - 2 \
			or int(Game.components.get("copper", 0)) != 0 or Game.carry_free() != limit - 8:
		_fail("Ware abgeben falsch")
		return
	_ok("Traglast OK (12 + Rucksack 4, Aufnahme gedeckelt, Komponenten zählen nicht)")
	_mark("carry")


func _check_spots() -> void:
	if FenceLib.SPOTS.size() != 6:
		_fail("Abgabeorte: erwartet 6")
		return
	var expect := {
		"hof_kreuzberg": ["Kreuzberg", "links", -19.0, 0.30, 0.85, 3],
		"schrott_obsch": ["Oberschöneweide", "", -100.0, 0.35, 0.95, 2],
		"spaeti_wedding": ["Wedding", "klan", -19.0, 0.45, 0.90, 4],
		"keller_fhain": ["Friedrichshain", "links", 20.0, 0.22, 0.70, 2],
		"klan_treff": ["Neukölln", "klan", 0.0, 0.18, 0.90, 4],
		"neo_treff": ["Marzahn", "neo", 0.0, 0.22, 0.80, 2],
	}
	for id in expect:
		var s := FenceLib.by_id(id)
		var e: Array = expect[id]
		if s.is_empty() or str(s["district"]) != e[0] or str(s["faction"]) != e[1] \
				or not _near(float(s["min_rep"]) - float(e[2])) or not _near(float(s["cut"]) - float(e[3])) \
				or not _near(float(s["reliability"]) - float(e[4])) or (s["cats"] as Array).size() != int(e[5]):
			_fail("Spot-Stammdaten falsch (%s)" % id)
			return
	if int(FenceLib.by_id("spaeti_wedding")["max_per_day"]) != 5 \
			or not bool(FenceLib.by_id("schrott_obsch")["salvage"]) \
			or not bool(FenceLib.by_id("keller_fhain")["underground"]) \
			or bool(FenceLib.by_id("hof_kreuzberg")["underground"]):
		_fail("Spot-Sonderdaten falsch (Tageslimit/Bergung/Untergrund)")
		return
	var hof := FenceLib.by_id("hof_kreuzberg")
	var schrott := FenceLib.by_id("schrott_obsch")
	if not FenceLib.buys(hof, "jewelry") or FenceLib.buys(hof, "cigarettes") \
			or not FenceLib.buys(schrott, "copper") or FenceLib.buys(schrott, "jewelry") \
			or not FenceLib.buys(FenceLib.by_id("neo_treff"), "meds") \
			or FenceLib.buys(FenceLib.by_id("neo_treff"), "scrap_metal") \
			or not FenceLib.buys(FenceLib.by_id("keller_fhain"), "meds"):
		_fail("Kategorie-Filter der Spots falsch")
		return
	for s in FenceLib.SPOTS:
		var id := str(s["id"])
		var p := _fence.spot_position(id)
		var nominal: Vector3 = s["pos"]
		if Vector2(p.x - nominal.x, p.z - nominal.z).length() > FenceLib.SEARCH_RADIUS + 0.01:
			_fail("%s: kein freier Platz im Suchradius" % id)
			return
		if WaterLib.is_water(Vector2(p.x, p.z)) or BerlinMap.district_name(p) != str(s["district"]):
			_fail("%s: Standort im Wasser oder falscher Bezirk (%s)" % [id, BerlinMap.district_name(p)])
			return
		if not FenceLib.site_ok(Vector2(p.x, p.z)):
			_fail("%s: Standort ist nicht frei (Gebäude/Straße/POI)" % id)
			return
		var node := _fence.get_node_or_null("FenceSpot_" + id) as FenceSpot
		if node == null or node.collision_layer != 32 or node.global_position.distance_to(p) > 0.01:
			_fail("%s: FenceSpot fehlt, falscher Layer oder falsche Position" % id)
			return
	_ok("Abgabeorte OK (6 Spots, Stammdaten, Standorte an Land, frei von Gebäuden/Straßen, Bezirk stimmt)")
	_mark("spots")


func _check_market() -> void:
	for g in GoodsLib.GOODS:
		var id := str(g["id"])
		var base := float(g["base"])
		for day in 12:
			var p := FenceLib.market_price(id, day, 0)
			if p < base * 0.82 - 0.001 or p > base * 1.18 + 0.001:
				_fail("Tageskurs außerhalb ±18 %% (%s, Tag %d: %.2f)" % [id, day, p])
				return
	var p0 := FenceLib.market_price("cigarettes", 3, 0)
	var p5 := FenceLib.market_price("cigarettes", 3, 5)
	var p20 := FenceLib.market_price("cigarettes", 3, 20)
	if not _near(p5 - p0 * 0.8) or not _near(p20 - p0 * 0.6):
		_fail("Sättigung falsch (%.2f/%.2f/%.2f)" % [p0, p5, p20])
		return
	if not _near(FenceLib.market_price("copper", 7, 2) - FenceLib.market_price("copper", 7, 2)):
		_fail("Marktpreis nicht deterministisch")
		return
	var differs := false
	for day in 30:
		if not _near(FenceLib.market_price("jewelry", day, 0) - FenceLib.market_price("jewelry", 0, 0)):
			differs = true
	if not differs:
		_fail("Tageskurs schwankt nicht")
		return
	if FenceLib.payout(100.0, 0.30, 1.0) != 70 or FenceLib.payout(100.0, 0.30, 0.7) != 49 \
			or FenceLib.payout(45.0, 0.35, 1.0) != 29:
		_fail("Auszahlungsformel falsch")
		return
	var manual := FenceLib.payout(FenceLib.market_price("electronics", 1, 0), 0.30, 1.0) \
		+ FenceLib.payout(FenceLib.market_price("electronics", 1, 1), 0.30, 1.0) \
		+ FenceLib.payout(FenceLib.market_price("electronics", 1, 2), 0.30, 1.0)
	if FenceLib.quote("electronics", 3, 1, 0, 0.30, 1.0) != manual:
		_fail("Mehrstück-Quote sättigt nicht je Stück")
		return
	_ok("Markt OK (Kurs ±18 %, Sättigung −4 %/Stück, Boden 60 %, Auszahlung ×(1−Schnitt)×Faktor)")
	_mark("market")


func _check_access() -> void:
	var hof := FenceLib.by_id("hof_kreuzberg")
	var schrott := FenceLib.by_id("schrott_obsch")
	var keller := FenceLib.by_id("keller_fhain")
	if not _near(FenceLib.cut_for(hof, 0.0) - 0.30) or not _near(FenceLib.cut_for(hof, 30.0) - 0.25) \
			or not _near(FenceLib.cut_for(hof, 70.0) - 0.18):
		_fail("Schnitt nach Rufstufe falsch (neutral 30 / akzeptiert 25 / verbündet 18)")
		return
	if not _near(FenceLib.cut_for(hof, -20.0) - 1.0) or not _near(FenceLib.cut_for(hof, -70.0) - 1.0):
		_fail("Unerwünscht/Todfeind ist nicht gesperrt")
		return
	if not _near(FenceLib.cut_for(schrott, -90.0) - 0.35) or not _near(FenceLib.cut_for(schrott, 90.0) - 0.35):
		_fail("Neutraler Spot hat keinen Fest-Schnitt")
		return
	if FenceLib.access_problem(schrott, -100.0) != "" or FenceLib.access_problem(hof, 0.0) != "" \
			or FenceLib.access_problem(hof, -19.0) != "":
		_fail("Zugang falsch offen")
		return
	if FenceLib.access_problem(hof, -20.0) == "" or FenceLib.access_problem(keller, 19.0) == "" \
			or FenceLib.access_problem(FenceLib.by_id("klan_treff"), -1.0) == "" \
			or FenceLib.access_problem(FenceLib.by_id("neo_treff"), -1.0) == "":
		_fail("Zugang falsch gesperrt")
		return
	if not FenceLib.watched(hof, 18.0) or not FenceLib.watched(hof, 23.5) or FenceLib.watched(hof, 17.9) \
			or FenceLib.watched(hof, 0.5) or FenceLib.watched(schrott, 20.0):
		_fail("Aufpasser-Zeitfenster 18–24 Uhr falsch")
		return
	if not FenceLib.watched(keller, 22.0) or not FenceLib.watched(keller, 1.5) \
			or FenceLib.watched(keller, 2.0) or FenceLib.watched(keller, 19.9):
		_fail("Aufpasser-Zeitfenster 20–2 Uhr falsch")
		return
	_ok("Zugang OK (Schnitt 30/25/18 % je Rufstufe, gesperrt ab unerwünscht, Fest-Schnitt ohne Fraktion, Zeitfenster)")
	_mark("access")


func _check_dice() -> void:
	var a := FenceLib.roll_visit("hof_kreuzberg", 3, 0, 0.85, false)
	if a != FenceLib.roll_visit("hof_kreuzberg", 3, 0, 0.85, false):
		_fail("Würfel nicht deterministisch")
		return
	var ok := 0
	var bad := 0
	for i in 400:
		var o := FenceLib.roll_visit("hof_kreuzberg", 5, i, 0.85, false)
		if o == FenceLib.Outcome.OK:
			ok += 1
		elif o == FenceLib.Outcome.BAD_RATE:
			bad += 1
		else:
			_fail("Nicht-Untergrund-Spot liefert Ausgang %d" % o)
			return
	if ok < 280 or ok > 400 or bad == 0:
		_fail("Zuverlässigkeit 85 %% nicht getroffen (ok=%d/400)" % ok)
		return
	var seen := {}
	for i in 400:
		seen[FenceLib.roll_visit("keller_fhain", 5, i, 0.70, true)] = true
	if not seen.has(FenceLib.Outcome.OK) or not seen.has(FenceLib.Outcome.BAD_RATE) \
			or not seen.has(FenceLib.Outcome.ABSENT) or not seen.has(FenceLib.Outcome.TIP):
		_fail("Untergrund-Spot deckt nicht alle Ausgänge ab (%s)" % str(seen.keys()))
		return
	for i in 50:
		if FenceLib.roll_visit("schrott_obsch", 1, i, 1.0, false) != FenceLib.Outcome.OK:
			_fail("Zuverlässigkeit 100 %% liefert eine Panne")
			return
	_ok("Würfel OK (geseedet, 85 %% ≈ 340/400, Untergrund mit allen Pannen, 100 %% immer sauber)")
	_mark("dice")


# ------------------------------------------------------------
# System
# ------------------------------------------------------------

func _check_sell() -> void:
	_reset_factions()
	_reset_fence()
	Game.components = {"scrap_metal": 6, "cigarettes": 2, "spring": 3}
	var day := _dn.get_day()
	var st := _fence.state("hof_kreuzberg")
	var outcome := FenceLib.roll_visit("hof_kreuzberg", day, 0, 0.85, false)
	var factor := FenceLib.BAD_RATE_FACTOR if outcome == FenceLib.Outcome.BAD_RATE else 1.0
	var expect := FenceLib.quote("scrap_metal", 2, day, 0, 0.30, factor)
	var money := Game.money
	var res := _fence.sell("hof_kreuzberg", "scrap_metal", 2)
	if not bool(res["ok"]) or int(res["n"]) != 2 or int(res["paid"]) != expect \
			or int(res["outcome"]) != outcome:
		_fail("Verkauf falsch (%s, erwartet € %d)" % [str(res), expect])
		return
	if Game.money != money + expect or int(Game.components.get("scrap_metal", 0)) != 4 \
			or _fence.sold_recent("scrap_metal", day) != 2 or int(Game.components.get("spring", 0)) != 3:
		_fail("Geld/Inventar/Sättigung nach Verkauf falsch")
		return
	if not _near(float(st["rel"]) - 0.87):
		_fail("Zuverlässigkeit steigt nicht um 2 Pp. (%.2f)" % float(st["rel"]))
		return
	if bool(_fence.sell("hof_kreuzberg", "cigarettes", 1)["ok"]) \
			or bool(_fence.sell("schrott_obsch", "cigarettes", 1)["ok"]) \
			or bool(_fence.sell("keller_fhain", "scrap_metal", 1)["ok"]):
		_fail("Spot kauft Ware, die er nicht führen darf")
		return
	_fs.rep["links"] = -70.0
	var locked := _fence.sell("hof_kreuzberg", "scrap_metal", 1)
	if bool(locked["ok"]) or str(locked["why"]) == "":
		_fail("Todfeind kann trotzdem verkaufen")
		return
	_reset_factions()
	var r2 := _fence.sell("hof_kreuzberg", "scrap_metal", 99)
	if not bool(r2["ok"]) or int(r2["n"]) != 4 or int(Game.components.get("scrap_metal", 0)) != 0:
		_fail("Verkauf über den Bestand hinaus falsch")
		return
	_ok("Verkauf OK (Kurs × (1−Schnitt), Geld/Inventar/Sättigung, +2 Pp. Zuverlässigkeit, Kategorie- und Ruf-Sperre)")
	_mark("sell")


func _check_saturation() -> void:
	_reset_factions()
	_reset_fence()
	Game.components = {"cigarettes": 12}
	var day := _dn.get_day()
	var before := Game.money
	for i in 3:
		_fence.open_for("klan_treff")   # neuer Besuch: eigener Würfel
		_fence.sell("klan_treff", "cigarettes", 4)
	if _fence.sold_recent("cigarettes", day) != 12 or Game.money <= before \
			or int(Game.components.get("cigarettes", 0)) != 0:
		_fail("Sättigung zählt die verkauften Stücke nicht")
		return
	if _fence.sold_recent("cigarettes", day + 1) != 12 or _fence.sold_recent("cigarettes", day + 2) != 0 \
			or _fence.sold_recent("cigarettes", day + 3) != 0:
		_fail("Sättigung erholt sich nicht nach 2 Spieltagen")
		return
	_dn.set_day(day + 3)
	_fence.force_tick()
	if not (_fence._sold["cigarettes"] as Array).is_empty():
		_fail("Sättigungs-Historie wird nicht bereinigt")
		return
	_dn.set_day(day)
	_fence.close()
	_ok("Sättigung OK (12 Stück = 3 Besuche, erholt nach 2 Spieltagen, Historie wird bereinigt)")
	_mark("saturation")


func _check_limits() -> void:
	_reset_factions()
	_reset_fence()
	Game.components = {"electronics": 8}
	_fence.open_for("spaeti_wedding")
	var r1 := _fence.sell("spaeti_wedding", "electronics", 8)
	if not bool(r1["ok"]) or int(r1["n"]) != 5:
		_fail("Tageslimit 5 Stück greift nicht (%s)" % str(r1))
		return
	var r2 := _fence.sell("spaeti_wedding", "electronics", 3)
	if bool(r2["ok"]) or int(Game.components.get("electronics", 0)) != 3:
		_fail("Nach dem Tageslimit wird weiter verkauft")
		return
	_dn.set_day(_dn.get_day() + 1)
	_fence.open_for("spaeti_wedding")
	var r3 := _fence.sell("spaeti_wedding", "electronics", 3)
	if not bool(r3["ok"]) or int(r3["n"]) != 3:
		_fail("Am Folgetag ist das Tageslimit nicht zurückgesetzt")
		return
	_dn.set_day(_dn.get_day() - 1)
	_fence.close()
	_ok("Tageslimit OK (Späti-Bar Wedding: 5 Stück/Tag, am Folgetag wieder offen)")
	_mark("limits")


func _check_watch() -> void:
	_reset_factions()
	_reset_fence()
	Game.clear_wanted()
	Game.components = {"jewelry": 2}
	var hof := _fence.spot_position("hof_kreuzberg")
	_player.global_position = hof + Vector3(4, 1.0, 4)
	_player.velocity = Vector3.ZERO
	_dn.set_hour(12.0)
	if _fence.lookout_present("hof_kreuzberg"):
		_fail("Aufpasser außerhalb des Zeitfensters")
		return
	_dn.set_hour(19.0)
	if not _fence.lookout_present("hof_kreuzberg"):
		_fail("Aufpasser fehlt im Zeitfenster")
		return
	_fence.force_tick()
	if _fence._lookout == null or not _fence._lookout.visible or _fence._lookout_spot != "hof_kreuzberg" \
			or _fence._lookout_car == null or not _fence._lookout_car.visible:
		_fail("Aufpasser/Parkwagen fehlen am Spot")
		return
	if _fence._lookout.global_position.distance_to(hof) > 6.0:
		_fail("Aufpasser steht nicht am Spot")
		return
	var heat := Game.wanted_heat
	_fence.open_for("hof_kreuzberg")
	var res := _fence.sell("hof_kreuzberg", "jewelry", 1)
	if not bool(res["ok"]) or not bool(res["watched"]) or Game.wanted_heat < heat + 20.0 \
			or Game.wanted_level < 1:
		_fail("Verkauf trotz Aufpasser kostet kein Heat (%s)" % str(res))
		return
	if _fence.lookout_present("hof_kreuzberg") or _fence._lookout.visible:
		_fail("Spot ist nach dem Verrat nicht verbrannt")
		return
	var blocked := _fence.sell("hof_kreuzberg", "jewelry", 1)
	if bool(blocked["ok"]) or str(blocked["why"]) != "Spot ist verbrannt":
		_fail("Verbrannter Spot verkauft weiter (%s)" % str(blocked))
		return
	_dn.set_day(_dn.get_day() + 2)
	if not _fence.lookout_present("hof_kreuzberg"):
		_fail("Spot ist nach 2 Spieltagen nicht wieder offen")
		return
	_dn.set_day(_dn.get_day() - 2)
	_dn.set_hour(12.0)
	Game.clear_wanted()
	_player.global_position = TRACK
	_fence.close()
	_ok("Aufpasser OK (18–24 Uhr sichtbar, Verkauf kostet +25 Heat und brennt den Spot 2 Tage an)")
	_mark("watch")


func _check_chase() -> void:
	_reset_factions()
	_reset_fence()
	Game.clear_wanted()
	Game.components = {"jewelry": 1}
	_player.global_position = _fence.spot_position("hof_kreuzberg") + Vector3(4, 1.0, 4)
	_player.velocity = Vector3.ZERO
	_dn.set_hour(20.0)
	_fence.force_tick()
	if not _fence.chase_lookout("hof_kreuzberg") or not _near(_fs.get_rep("links") + 10.0) \
			or _fence._lookout_spot != "":
		_fail("Aufpasser vertreiben kostet nicht 10 Ruf")
		return
	if _fence.lookout_present("hof_kreuzberg") or _fence.chase_lookout("hof_kreuzberg"):
		_fail("Vertriebener Aufpasser ist noch da")
		return
	var heat := Game.wanted_heat
	_fence.open_for("hof_kreuzberg")
	var res := _fence.sell("hof_kreuzberg", "jewelry", 1)
	if not bool(res["ok"]) or bool(res["watched"]) or Game.wanted_heat != heat:
		_fail("Verkauf nach dem Vertreiben kostet Heat (%s)" % str(res))
		return
	_dn.set_hour(12.0)
	_player.global_position = TRACK
	_fence.close()
	_reset_factions()
	_ok("Vertreiben OK (−10 Ruf bei der Fraktion, Spot heute unbewacht, Verkauf ohne Heat)")
	_mark("chase")


func _check_mishap() -> void:
	_reset_factions()
	_reset_fence()
	_fs.rep["links"] = 40.0   # Untergrund Friedrichshain braucht +20
	Game.components = {"meds": 400}
	var day := _dn.get_day()
	var st := _fence.state("keller_fhain")
	st["rel"] = 0.0   # jede Panne
	var absent := false
	for i in 200:
		Game.clear_wanted()
		_fence.open_for("keller_fhain")
		var res := _fence.sell("keller_fhain", "meds", 1)
		if int(res["outcome"]) == FenceLib.Outcome.ABSENT:
			absent = true
			if bool(res["ok"]) or not FenceLib.is_closed(float(st["closed_until"]), day, _dn.get_hour()):
				_fail("Kontakt nicht da: Spot wird nicht für 6 h gesperrt")
				return
			if bool(_fence.sell("keller_fhain", "meds", 1)["ok"]):
				_fail("Trotz gesperrtem Spot wird verkauft")
				return
			if FenceLib.is_closed(float(st["closed_until"]), day, _dn.get_hour() + FenceLib.CLOSED_HOURS + 1.0):
				_fail("Spot ist nach 6 Stunden noch gesperrt")
				return
			break
	if not absent:
		_fail("Kontakt nicht da kam nie (Zuverlässigkeit 0)")
		return
	# Gleiche Würfel-Serie ab Besuch 0: jetzt den ersten Polizei-Tipp suchen.
	_reset_fence()
	st = _fence.state("keller_fhain")
	st["rel"] = 0.0
	var tip := false
	for i in 200:
		Game.clear_wanted()
		_fence.open_for("keller_fhain")
		var heat := Game.wanted_heat
		var res := _fence.sell("keller_fhain", "meds", 1)
		var outcome := int(res["outcome"])
		if outcome == FenceLib.Outcome.ABSENT:
			st["closed_until"] = 0.0   # für die Tipp-Suche wieder öffnen
			continue
		if outcome == FenceLib.Outcome.TIP:
			tip = true
			if not bool(res["ok"]) or Game.wanted_heat < heat + FenceLib.TIP_HEAT:
				_fail("Polizei-Tipp: Verkauf/Heat falsch (%s)" % str(res))
				return
			break
	if not tip:
		_fail("Polizei-Tipp kam nie (Zuverlässigkeit 0)")
		return
	Game.clear_wanted()
	_fence.close()
	_reset_factions()
	_ok("Pannen OK (Kontakt nicht da sperrt 6 h, Polizei-Tipp +20 Heat, Verkauf läuft weiter)")
	_mark("mishap")


func _check_robbery() -> void:
	_reset_factions()
	Game.components = {}
	Game.clear_wanted()
	_poi._robbed_at.clear()
	_poi._jewelry_day = -1
	var money := Game.money
	_poi.open_for("spaeti_kotti")
	var btn := _poi_button("Kasse knacken")
	if btn == null or btn.text != "Kasse knacken — +€ 40 + 2 Ware (+Wanted!)":
		_fail("Raub-Button im Späti falsch (%s)" % (btn.text if btn != null else "fehlt"))
		return
	btn.pressed.emit()
	if Game.money != money + 40 or int(Game.components.get("cigarettes", 0)) != 2 \
			or Game.wanted_heat < 30.0:
		_fail("Späti-Raub falsch (money=%d cig=%d heat=%.0f)" % [Game.money,
			int(Game.components.get("cigarettes", 0)), Game.wanted_heat])
		return
	_poi.open_for("supermarkt_kadewe")
	_poi_button("Kasse knacken").pressed.emit()
	if Game.money != money + 40 + 125 or int(Game.components.get("jewelry", 0)) != 1 \
			or int(Game.components.get("meds", 0)) != 0:
		_fail("KaDeWe-Raub falsch (Juwelen fehlen oder Apothekenware dabei)")
		return
	_poi._robbed_at.clear()
	_poi.open_for("supermarkt_kadewe")
	_poi_button("Kasse knacken").pressed.emit()
	# Späti 2 + KaDeWe 2 + KaDeWe 2 = 6 Zigaretten, Elektronik 2×, Juwelen bleiben 1.
	if int(Game.components.get("jewelry", 0)) != 1 or int(Game.components.get("cigarettes", 0)) != 6 \
			or int(Game.components.get("electronics", 0)) != 2:
		_fail("Juwelen-Tageslimit greift nicht (jewelry=%d cig=%d elec=%d)" % [
			int(Game.components.get("jewelry", 0)), int(Game.components.get("cigarettes", 0)),
			int(Game.components.get("electronics", 0))])
		return
	_poi.open_for("doener_moritz")
	var b := _poi_button("Kasse knacken")
	if b == null or b.text != "Kasse knacken — +€ 120 (+Wanted!)":
		_fail("Döner-Raub: Vertrag aus phase9_test geändert (%s)" % (b.text if b != null else "fehlt"))
		return
	Game.components = {"scrap_metal": 20}
	_poi._robbed_at.clear()
	_poi.open_for("spaeti_kotti")
	var m2 := Game.money
	_poi_button("Kasse knacken").pressed.emit()
	if Game.money != m2 + 40 or int(Game.components.get("cigarettes", 0)) != 0:
		_fail("Volle Traglast: Beute wird trotzdem aufgenommen")
		return
	Game.clear_wanted()
	_ok("Raub OK (Späti €40 + 2 Zigaretten, KaDeWe €125 + Juwelen 1×/Tag, Döner €120, volle Traglast lässt Ware liegen)")
	_mark("robbery")


func _check_busted() -> void:
	_reset_factions()
	Game.components = {"cigarettes": 3, "electronics": 2, "copper": 1, "car_parts": 2, "meds": 1,
		"jewelry": 1, "scrap_metal": 4, "bandage": 2}
	Game.clear_wanted()
	Game.add_crime(25.0)   # 1★
	var money := Game.money
	var taken := GoodsLib.confiscatable(Game.components)
	if taken.size() != 3:
		_fail("Konfiszierbare Ware falsch erkannt (%s)" % str(taken))
		return
	_arrest._busted(null)
	if int(Game.components.get("car_parts", 0)) != 0 or int(Game.components.get("meds", 0)) != 0 \
			or int(Game.components.get("jewelry", 0)) != 0:
		_fail("Heiße Ware wird bei Busted nicht konfisziert")
		return
	if int(Game.components.get("cigarettes", 0)) != 3 or int(Game.components.get("electronics", 0)) != 2 \
			or int(Game.components.get("copper", 0)) != 1 or int(Game.components.get("scrap_metal", 0)) != 4 \
			or int(Game.components.get("bandage", 0)) != 2:
		_fail("Harmlose Ware/Komponenten wurden konfisziert")
		return
	if Game.money != money - ArrestLib.fine_for(1, money) or Game.wanted_level != 0:
		_fail("Kaution/Wanted nach Busted falsch")
		return
	Game.clear_wanted()
	Game.probation_active = false
	Game.probation_remaining = 0.0
	_ok("Busted OK (heiße Ware ab hot 2 konfisziert, harmlose bleibt, Kaution wie bisher)")
	_mark("busted")


func _check_salvage() -> void:
	_reset_factions()
	_reset_fence()
	Game.components = {}
	var got := _fence.salvage("schrott_obsch")
	if got != 5 or int(Game.components.get("car_parts", 0)) != 1 \
			or int(Game.components.get("copper", 0)) != 2 or int(Game.components.get("scrap_metal", 0)) != 2:
		_fail("Bergung am Schrottplatz falsch (%d Stück)" % got)
		return
	if _fence.salvage("schrott_obsch") != 0 or _fence.salvage("hof_kreuzberg") != 0:
		_fail("Bergung ist nicht auf 1× pro Tag/Schrottplatz begrenzt")
		return
	Game.components = {"scrap_metal": 20}
	_dn.set_day(_dn.get_day() + 1)
	if _fence.salvage("schrott_obsch") != 0 or int(Game.components.get("car_parts", 0)) != 0:
		_fail("Bergung ignoriert die Traglast")
		return
	_dn.set_day(_dn.get_day() - 1)
	_ok("Bergung OK (Schrottplatz 1× Kfz-Teile, 2× Kupfer, 2× Schrott pro Tag, sonst gesperrt)")
	_mark("salvage")


func _check_menu() -> void:
	_reset_factions()
	_reset_fence()
	_cs.equip_set("kiez")
	Game.components = {"scrap_metal": 3, "cigarettes": 2}
	_fence.open_for("hof_kreuzberg")
	_fence._sync()
	if not _fence.is_open() or not Game.travel_menu_active:
		_fail("Hehler-Menü öffnet nicht")
		return
	var texts := _fence_texts()
	if not texts.contains("Hinterhof am Kotti") or not texts.contains("Schnitt 30 %") \
			or not texts.contains("Traglast 5/16"):
		_fail("Menü-Texte falsch:\n%s" % texts)
		return
	var sell_btn := _fence_button("1× Schrott verkaufen")
	if sell_btn == null:
		_fail("Verkaufs-Button fehlt")
		return
	var money := Game.money
	sell_btn.pressed.emit()
	if Game.money <= money or int(Game.components.get("scrap_metal", 0)) != 2:
		_fail("Verkauf über das Menü falsch")
		return
	if _fence_button("Zigaretten") != null:
		_fail("Hinterhof führt Schmuggelware im Menü")
		return
	_fs.rep["links"] = -70.0
	_fence._rebuild()
	if _fence_button("verkaufen") != null or not _fence_texts().contains("Gesperrt"):
		_fail("Gesperrter Spot zeigt Verkaufs-Buttons")
		return
	_fence.close()
	_fence._sync()
	if _fence.is_open() or Game.travel_menu_active:
		_fail("Menü schließt nicht")
		return
	_reset_factions()
	_ok("Menü OK (Titel, Schnitt, Traglast, Verkaufen-Buttons, Sperre, Schließen)")
	_mark("menu")


func _check_save() -> void:
	_reset_factions()
	_reset_fence()
	Game.components = {"cigarettes": 4}
	_dn.set_hour(13.0)
	var day := _dn.get_day()
	_fence.open_for("klan_treff")
	_fence.sell("klan_treff", "cigarettes", 2)
	var st := _fence.state("klan_treff")
	st["burned_until"] = day + 2
	st["closed_until"] = FenceLib.clock(day, 13.0) + 6.0
	var d := Game.get_phase72_save_data()
	var block: Dictionary = d.get("fence", {})
	if block.is_empty() or not (block.get("sold", {}) is Dictionary) \
			or not (block.get("spots", {}) is Dictionary):
		_fail("phase72-Save-Block fehlt")
		return
	_reset_fence()
	Game.apply_phase72_save_data(d)
	if _fence.sold_recent("cigarettes", day) != 2 \
			or int(_fence.state("klan_treff")["burned_until"]) != day + 2 \
			or not _near(float(_fence.state("klan_treff")["rel"]) - 0.92):
		_fail("phase72-Load-Roundtrip fehlgeschlagen")
		return
	Game.apply_phase72_save_data({})
	if int(_fence.state("klan_treff")["burned_until"]) != day + 2:
		_fail("Leerer phase72-Block überschreibt den Zustand")
		return
	Game.save_game()
	var f := FileAccess.open(Game.SAVE_PATH, FileAccess.READ)
	if f == null:
		_fail("Save-Datei nicht lesbar")
		return
	var spb := StreamPeerBuffer.new()
	spb.data_array = f.get_buffer(f.get_length())
	f.close()
	var save: Dictionary = spb.get_var()
	if not save.has("phase72") or int(save.get("version", 0)) != Game.SAVE_VERSION:
		_fail("phase72 fehlt im Gesamt-Save oder SAVE_VERSION geändert")
		return
	_reset_fence()
	if not Game.load_game() or _fence.sold_recent("cigarettes", day) != 2 \
			or int(_fence.state("klan_treff")["burned_until"]) != day + 2:
		_fail("phase72 übersteht den Gesamt-Save nicht")
		return
	_reset_fence()
	_dn.set_hour(12.0)
	_ok("Persistenz OK (phase72-Roundtrip, alter Spielstand bleibt unberührt, SAVE_VERSION %d)" % Game.SAVE_VERSION)
	_mark("save")


func _finish() -> void:
	var missing: Array[String] = []
	for id in CHECKS:
		if not _done.has(id):
			missing.append(id)
	if not missing.is_empty():
		_fail("Checks nicht abgeschlossen (Laufzeitfehler?): %s" % ", ".join(missing))
	if _failures.is_empty():
		print("[P72] PASS — alle Checks grün (Waren, Traglast, Abgabeorte, Markt, Aufpasser, Raub, Busted, Save)")
		get_tree().quit(0)
	else:
		print("[P72] FAIL — %d Fehler" % _failures.size())
		get_tree().quit(1)
