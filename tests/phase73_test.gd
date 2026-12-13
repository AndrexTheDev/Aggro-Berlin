extends Node
## ============================================================
## Phase-73-Headless-Test: Loot-System — Asset-Vollständigkeit,
## Raster-Inventar (Packen, Drehen, Transfer, Suche, Persistenz),
## Loot-Tabellen (Determinismus, Orts-Zusätze, Stufe), Game-Verträge
## (Raster ↔ Stückzahlen, Rucksack, Überladung, Bargeld), Loot-Spots
## aller POI-Innenräume, Container-Spawn, Loot-Menü (Suchen, Alles
## nehmen, Zurückschreiben), zerstörte Kiste → Beutel, Leichen-Beute,
## POI- und Gebäude-Innenräume, Persistenz.
## Start: godot --headless --path . res://tests/phase73_test.tscn
## ============================================================

var _frames: int = 0
var _world: Node = null
var _player: PlayerController = null
var _loot: LootSystem = null
var _poi: POIManager = null
var _pool: NpcPool = null
var _dn: DayNight = null
var _streamer: WorldStreamer = null
var _parent: Node3D = null
var _failures: Array[String] = []
var _done: Dictionary = {}
## Jeder Check muss sich am Ende markieren — ein Laufzeitfehler bricht die
## Funktion vorher ab und würde sonst unbemerkt als "grün" durchgehen.
const CHECKS: Array[String] = [
	"setup", "assets", "grid", "tables", "game", "spots", "spawn", "menu",
	"crate", "corpse", "poi", "streamer", "save",
]

const TRACK := Vector3(220, 1.0, 0)


func _ready() -> void:
	NpcDummy.force_procedural = true
	print("[P73] Lade Open World …")
	_world = load("res://scenes/world/world.tscn").instantiate()
	add_child(_world)


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P73] FAIL: ", msg)


func _ok(msg: String) -> void:
	print("[P73] ", msg)


func _mark(id: String) -> void:
	_done[id] = true


func _process(_delta: float) -> void:
	_frames += 1
	match _frames:
		20: _setup()
		30: _check_assets()
		40: _check_grid()
		50: _check_tables()
		60: _check_game()
		70: _check_spots()
		80: _check_spawn()
		90: _check_menu()
		100: _check_crate()
		110: _check_corpse()
		120: _check_poi()
		130: _check_streamer()
		140: _check_save()
		150: _finish()


func _reset_inv() -> void:
	Game.components = {}
	Game.backpack_id = ""
	Game.loot_sync(true)


## Ein offenes Menü aus einem vorherigen Check würde den nächsten stören
## (open_source öffnet dann nicht neu) — vor jedem Menü-Check schließen.
func _close_menu() -> void:
	if _loot != null and _loot.is_menu_open():
		_loot._menu.close()


# ------------------------------------------------------------
# Setup
# ------------------------------------------------------------

func _setup() -> void:
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	_loot = get_tree().get_first_node_in_group("loot_system") as LootSystem
	_poi = get_tree().get_first_node_in_group("poi_manager") as POIManager
	_pool = get_tree().get_first_node_in_group("npc_pool") as NpcPool
	_dn = get_tree().get_first_node_in_group("day_night") as DayNight
	for ch in _world.get_children():
		if ch is WorldStreamer:
			_streamer = ch
	if _player == null or _loot == null or _poi == null or _pool == null or _dn == null or _streamer == null:
		_fail("Spieler/LootSystem/POIManager/NpcPool/DayNight/WorldStreamer fehlen")
		return
	_pool.set_process(false)     # Pool-Verwaltung nur gezielt
	_poi.set_process(false)      # POI-Streaming nur gezielt (force_update)
	_streamer.set_process(false) # Chunk-Streaming nur gezielt (force_update)
	_loot.set_process(false)
	for npc in _pool._active:
		npc.set_physics_process(false)
	# Geladener Spielstand (Slice-Lauf) darf nichts mitbringen.
	_loot.load_save_data({})
	Game.apply_phase73_save_data({})
	Game.components = {"scrap_metal": 12, "electronics": 5}
	Game.backpack_id = ""
	Game.loot_sync(true)
	Game.money = 1000
	Game.clear_wanted()
	_player.global_position = TRACK
	_player.velocity = Vector3.ZERO
	_player.health = 100.0
	var body := _player.get_body_system()
	if body != null:
		body.heal_all()
	_dn.set_hour(12.0)
	_dn.set_day(0)
	_parent = Node3D.new()
	_parent.name = "LootTestParent"
	add_child(_parent)
	_ok("Spieler + LootSystem bereit (Ticks angehalten, Zustand geleert)")
	_mark("setup")


# ------------------------------------------------------------
# Assets + Katalog
# ------------------------------------------------------------

func _check_assets() -> void:
	var missing := LootLib.missing_assets()
	if not missing.is_empty():
		_fail("Assets fehlen: %s" % ", ".join(missing))
		return
	var unknown := LootLib.unknown_table_ids()
	if not unknown.is_empty():
		_fail("Tabellen enthalten unbekannte Items: %s" % ", ".join(unknown))
		return
	var bad_ctype := LootLib.unknown_loc_types()
	if not bad_ctype.is_empty():
		_fail("Orts-Zusätze enthalten unbekannte Containertypen: %s" % ", ".join(bad_ctype))
		return
	var icons := 0
	for f in DirAccess.get_files_at(LootLib.ICON_DIR):
		if str(f).ends_with(".webp"):
			icons += 1
	if icons != 40:
		_fail("Icon-Ordner hat %d statt 40 WebP-Dateien" % icons)
		return
	for id in LootLib.item_ids():
		if LootLib.icon_tex(id) == null:
			_fail("Icon nicht ladbar: %s" % id)
			return
	if LootLib.item_ids().size() < 28 or LootLib.UI_ICONS.size() != 11:
		_fail("Item-Katalog/UI-Icons unvollständig (%d Items, %d UI-Icons)" % [LootLib.item_ids().size(), LootLib.UI_ICONS.size()])
		return
	if LootLib.size_of("weapon_ak") != Vector2i(4, 2) or LootLib.stack_of("scrap_metal") != 10 \
			or LootLib.size_of("barrel_scrap") != Vector2i(2, 2) or LootLib.stack_of("cash") < 1000:
		_fail("Item-Stammdaten falsch")
		return
	if int(LootLib.backpack("bp_trek")["cols"]) != 5 or int(LootLib.backpack("bp_trek")["rows"]) != 4 \
			or LootLib.backpack_carry("bp_kiez") != 2 or LootLib.backpack_carry("") != 0:
		_fail("Rucksack-Stammdaten falsch")
		return
	if LootLib.POCKET_COLS * LootLib.POCKET_ROWS != 24:
		_fail("Taschen-Raster nicht 6 × 4")
		return
	var solid := 0
	for ctype in LootLib.CONTAINERS:
		var c: Dictionary = LootLib.CONTAINERS[ctype]
		if int(c["cols"]) <= 0 or int(c["rows"]) <= 0 or str(c["name"]) == "":
			_fail("Container-Stammdaten falsch: %s" % ctype)
			return
		if bool(c["solid"]):
			solid += 1
	if LootLib.CONTAINERS.size() != 14 or solid != 4:
		_fail("Container-Katalog falsch (%d Typen, %d fest)" % [LootLib.CONTAINERS.size(), solid])
		return
	# Modelle müssen WIRKLICH laden (nicht nur als Datei da sein): Godots
	# GLTFDocument erzeugt für Knoten mit OMI_physics_body keinen Mesh.
	var sl := get_node_or_null("/root/SkinLib")
	if sl == null or not sl.has_method("get_loot_skin"):
		_fail("SkinLib-Autoload fehlt")
		return
	var models := 0
	for ctype in LootLib.CONTAINERS:
		var model := str(LootLib.CONTAINERS[ctype]["model"])
		if model == "":
			continue
		var skin: Dictionary = sl.call("get_loot_skin", model, float(LootLib.CONTAINERS[ctype]["w"]))
		if skin.is_empty() or not (skin.get("mesh") is Mesh):
			_fail("Container-Modell lädt nicht: %s (%s)" % [model, ctype])
			return
		models += 1
	_ok("Assets OK (40 Icons, %d Items, 14 Container, 3 Rucksäcke, %d Modelle geladen)" % [LootLib.item_ids().size(), models])
	_mark("assets")


# ------------------------------------------------------------
# Raster-Inventar
# ------------------------------------------------------------

func _check_grid() -> void:
	var g := GridInventory.new(4, 2)
	if g.add("barrel_scrap", 1) != 1 or g.add("barrel_scrap", 1) != 1 or g.free_cells() != 0:
		_fail("Raster: 2× Fass (2×2) füllt 4×2 nicht")
		return
	if g.add("scrap_metal", 15) != 0 or g.remove("barrel_scrap", 1) != 1 or g.free_cells() != 4:
		_fail("Raster: volles Raster nimmt trotzdem auf / remove falsch")
		return
	if g.add("scrap_metal", 15) != 15 or g.count_of("scrap_metal") != 15 or g.free_cells() != 2:
		_fail("Raster: Stapelbildung falsch (15 Schrott = 10 + 5)")
		return
	if g.add("chain", 1) != 1 or g.add("fuel_tank", 1) != 0 or g.free_cells() != 0:
		_fail("Raster: Kette (1×2, gedreht) / Benzinkanister (2×1) falsch")
		return
	# Volles Raster: nichts Neues passt mehr — nur vorhandene Stapel lassen
	# sich noch füllen (der 5er-Schrottstapel hat noch 5 Plätze).
	if g.add("weapon_ak", 1) != 0 or g.room_for("weapon_ak", 1) != 0 \
			or g.room_for("spring", 1) != 0 or g.room_for("scrap_metal", 6) != 5:
		_fail("Raster: nimmt im vollen Zustand auf")
		return
	if g.stack_at(0, 0) != 0 or g.stack_at(1, 1) != 0 or g.stack_at(2, 1) != 3 or g.stack_at(3, 1) != 3:
		_fail("Raster: stack_at falsch")
		return
	# move: belegt -> false, frei -> true, außerhalb -> false
	var m := GridInventory.new(4, 3)
	m.add("weapon_pump", 1)     # (0,0) 4×1
	m.add("barrel_scrap", 1)    # (0,1) 2×2
	if m.move(1, 0, 0, false) or m.move(1, 3, 1, false) or not m.move(1, 2, 1, false):
		_fail("Raster: move (belegt/außerhalb/frei) falsch")
		return
	# move mit Rotation: 4×1 -> 1×4 braucht 4 Zeilen Höhe (4×3 reicht nicht),
	# zurück auf 4×1 passt die unterste Zeile.
	var r := GridInventory.new(4, 4)
	r.add("weapon_pump", 1)     # (0,0) 4×1
	if not r.move(0, 0, 0, true) or r.move(0, 0, 3, true) or not r.move(0, 0, 3, false):
		_fail("Raster: move mit Rotation falsch")
		return
	# Drehen: Pumpgun 4×1 -> 1×4 im 5×4-Raster
	var h := GridInventory.new(5, 4)
	if h.add("weapon_pump", 1) != 1 or not h.rotate(0) or not h.rotate(0):
		_fail("Raster: rotate falsch")
		return
	if h.add("weapon_ak", 1) != 1 or h.add("weapon_ak", 1) != 0:
		_fail("Raster: AK (4×2) neben Pumpgun falsch")
		return
	# Transfer: ins volle Raster geht nichts, ins leere alles
	if h.transfer(1, g, 0, 0, false) != 0 or h.count_of("weapon_ak") != 1:
		_fail("Raster: Transfer ins volle Raster möglich")
		return
	var big := GridInventory.new(5, 5)
	if h.transfer(1, big, 0, 0, false) != 1 or big.count_of("weapon_ak") != 1 or h.count_of("weapon_ak") != 0:
		_fail("Raster: Transfer falsch")
		return
	# Traglast-Grenze: max_count begrenzt die Stückzahl, der Rest bleibt.
	var cap_src := GridInventory.new(4, 3)
	cap_src.add("copper", 8)
	var cap_dst := GridInventory.new(4, 3)
	if cap_src.transfer_auto(0, cap_dst, 3) != 3 or cap_src.count_of("copper") != 5 or cap_dst.count_of("copper") != 3:
		_fail("Raster: transfer_auto max_count falsch")
		return
	if cap_src.transfer(0, cap_dst, 2, 2, false, 2) != 2 or cap_src.count_of("copper") != 3 or cap_dst.count_of("copper") != 5:
		_fail("Raster: transfer max_count falsch")
		return
	if cap_src.transfer_auto(0, cap_dst, 0) != 0 or cap_src.transfer(0, cap_dst, 0, 0, false, 0) != 0:
		_fail("Raster: max_count 0 verschiebt trotzdem")
		return
	# Controller-Zielzelle: blockierte Zelle darf nicht still auf eine andere
	# Position ausweichen; gültige Position übernimmt exakt die Koordinate.
	var place_src := GridInventory.new(4, 2)
	var place_dst := GridInventory.new(4, 3)
	place_src.add("barrel_scrap", 1)
	place_dst.add("bandage", 1)
	if place_src.transfer_at(0, place_dst, 0, 0, false) != 0 or place_src.count_of("barrel_scrap") != 1:
		_fail("Raster: gezielter Transfer weicht bei blockierter Zelle aus")
		return
	if place_src.transfer_at(0, place_dst, 2, 1, false) != 1 or place_dst.stacks.size() != 2 \
			or int(place_dst.stacks[1]["x"]) != 2 or int(place_dst.stacks[1]["y"]) != 1:
		_fail("Raster: gezielter Transfer landet nicht an der gewählten Zelle")
		return
	# Suche: erst verdeckt, dann aufgedeckt
	var k := GridInventory.new(5, 4)
	if k.from_counts({"cash": 50, "scrap_metal": 3, "jewelry": 1}, false) != 0 or k.hidden_count() != 3:
		_fail("Raster: from_counts/verdeckte Stapel falsch")
		return
	if k.reveal_next() <= 0.0 or k.hidden_count() != 2:
		_fail("Raster: reveal_next falsch")
		return
	k.reveal_all()
	if k.hidden_count() != 0:
		_fail("Raster: reveal_all falsch")
		return
	# Persistenz
	var k2 := GridInventory.new(1, 1)
	if not k2.from_dict(k.to_dict()) or k2.cols != 5 or k2.rows != 4 or k2.counts() != k.counts():
		_fail("Raster: to_dict/from_dict-Roundtrip falsch")
		return
	var cash_i := -1
	for i in k2.stacks.size():
		if str(k2.stacks[i]["id"]) == "cash":
			cash_i = i
	var cash_x := int(k2.stacks[cash_i]["x"])
	var cash_y := int(k2.stacks[cash_i]["y"])
	if k2.apply_layout({"stacks": [["cash", 50, 4, 3, 0, 1], ["cash", 50, 0, 0, 0, 1]]}) != 1 \
			or str(k2.stacks[k2.stack_at(4, 3)]["id"]) != "cash" or k2.stack_at(cash_x, cash_y) != -1 \
			or k2.apply_layout({"stacks": [["cash", 50, 9, 9, 0, 1]]}) != 0:
		_fail("Raster: apply_layout falsch")
		return
	if not k2.auto_pack() or k2.counts() != k.counts():
		_fail("Raster: auto_pack falsch")
		return
	var bad := GridInventory.new(5, 4)
	if bad.from_dict({"cols": 5, "rows": 4, "stacks": [["weapon_ak", 1, 0, 0, 0, 1], ["weapon_ak", 1, 0, 0, 0, 1]]}) \
			or bad.count_of("weapon_ak") != 2:
		_fail("Raster: ungültige Lage wird nicht neu gepackt")
		return
	_ok("Raster OK (Packen, Stapel, Drehen, Transfer, Suche, Layout, Persistenz)")
	_mark("grid")


# ------------------------------------------------------------
# Loot-Tabellen
# ------------------------------------------------------------

func _check_tables() -> void:
	var r1 := RandomNumberGenerator.new()
	r1.seed = 73
	var a := LootLib.roll_container("crate", "lager", r1, 1)
	var r2 := RandomNumberGenerator.new()
	r2.seed = 73
	var b := LootLib.roll_container("crate", "lager", r2, 1)
	if a.is_empty() or a != b:
		_fail("Loot-Würfel nicht deterministisch oder leer")
		return
	for id in a:
		if not LootLib.is_item(str(id)) or int(a[id]) <= 0:
			_fail("Gewürfelte ID ungültig: %s" % id)
			return
	var r3 := RandomNumberGenerator.new()
	r3.seed = 73
	var t2 := LootLib.roll_container("crate", "lager", r3, 2)
	var n1 := 0
	var n2 := 0
	for id in a:
		n1 += int(a[id])
	for id in t2:
		n2 += int(t2[id])
	if n1 < 2 or n2 < 3:
		_fail("Stufe 2 würfelt nicht mehr Beute (%d vs. %d Stück)" % [n1, n2])
		return
	# Orts-Zusatz: Kfz-Teile gibt es in der Lagerhalle, im Büro nicht.
	var r4 := RandomNumberGenerator.new()
	r4.seed = 5
	var car := 0
	for i in 200:
		var roll := LootLib.roll_container("crate", "lager", r4, 1)
		car += int(roll.get("car_parts", 0))
	var r5 := RandomNumberGenerator.new()
	r5.seed = 5
	var car_office := 0
	for i in 200:
		var roll := LootLib.roll_container("crate", "buero", r5, 1)
		car_office += int(roll.get("car_parts", 0))
	if car <= 0 or car_office != 0:
		_fail("Orts-Zusatz wirkt nicht (lager %d, buero %d Kfz-Teile)" % [car, car_office])
		return
	var r6 := RandomNumberGenerator.new()
	r6.seed = 9
	var cop := LootLib.roll_corpse("cop", r6)
	var civ := LootLib.roll_corpse("gibtsnicht", r6)
	var dest := LootLib.roll_destruction("barrel", r6)
	if cop.is_empty() or civ.is_empty() or dest.is_empty():
		_fail("Leichen-/Zerstörungs-Beute leer")
		return
	for id in cop:
		if not LootLib.is_item(str(id)):
			_fail("Leichen-Beute enthält unbekannte ID: %s" % id)
			return
	for t in BerlinPOI.Type.size():
		if not LootLib.LOC_EXTRA.has(LootLib.loc_for_type(t)):
			_fail("POI-Typ %d hat keinen Orts-Schlüssel" % t)
			return
	if LootLib.tier_for_type(BerlinPOI.Type.WAFFENLADEN) != 2 or LootLib.tier_for_type(BerlinPOI.Type.SPAETI) != 1:
		_fail("Beute-Stufen falsch")
		return
	_ok("Tabellen OK (deterministisch, Stufe 2 = mehr Beute, Orts-Zusätze, Leiche, Zerstörung)")
	_mark("tables")


# ------------------------------------------------------------
# Game-Verträge
# ------------------------------------------------------------

func _check_game() -> void:
	Game.components = {"scrap_metal": 12, "electronics": 5}
	Game.backpack_id = ""
	if Game.loot_sync(true) != 0 or Game.loot_pockets().cols != 6 or Game.loot_pockets().rows != 4 \
			or Game.loot_free_cells() != 21:
		_fail("Start-Inventar passt nicht ins Taschen-Raster (frei %d)" % Game.loot_free_cells())
		return
	if Game.add_item("spring", 3) != 3 or int(Game.components.get("spring", 0)) != 3:
		_fail("add_item (Teil) falsch")
		return
	var money := int(Game.money)
	if Game.add_item("cash", 100) != 100 or int(Game.money) != money + 100 or Game.loot_pockets().count_of("cash") != 0:
		_fail("Bargeld wird nicht direkt aufs Konto gebucht")
		return
	if Game.add_item("weapon_ak", 1) != 1 or Game.add_item("gibtsnicht", 1) != 0:
		_fail("add_item (Waffe/unbekannt) falsch")
		return
	# Rucksack anlegen: Slot + Zusatzraster + Traglast
	Game.add_component("bp_kiez", 1)
	var base := Game.carry_limit()
	if not Game.equip_backpack("bp_kiez") or Game.backpack_id != "bp_kiez" \
			or Game.loot_backpack().cols != 4 or Game.loot_backpack().rows != 3 \
			or Game.carry_limit() != base + 2 or int(Game.components.get("bp_kiez", 0)) != 0:
		_fail("equip_backpack falsch (limit %d -> %d)" % [base, Game.carry_limit()])
		return
	if Game.loot_backpack().add("jewelry", 2) != 2:
		_fail("Rucksack-Raster nimmt nichts auf")
		return
	Game.loot_commit()
	if int(Game.components.get("jewelry", 0)) != 2 or int(Game.components.get("bp_kiez", 0)) != 1:
		_fail("loot_commit schreibt Raster nicht in die Stückzahlen")
		return
	if not Game.unequip_backpack() or Game.backpack_id != "" or int(Game.components.get("bp_kiez", 0)) != 1 \
			or int(Game.components.get("jewelry", 0)) != 2 or Game.loot_overflow() != 0:
		_fail("unequip_backpack falsch")
		return
	# Überladung: 2 AK + 2 Fässer füllen 24 Zellen; Schrott bleibt "lose" daneben.
	Game.components = {"weapon_ak": 2, "barrel_scrap": 2, "scrap_metal": 5}
	Game.backpack_id = ""
	if Game.loot_sync(true) != 5 or int(Game.loot_left().get("scrap_metal", 0)) != 5 \
			or Game.loot_pockets().count_of("weapon_ak") != 2:
		_fail("Überladung wird nicht erkannt (overflow %d)" % Game.loot_overflow())
		return
	if Game.add_item("spring", 3) != 3 or int(Game.loot_left().get("spring", 0)) != 3 \
			or int(Game.components.get("spring", 0)) != 3 or Game.loot_overflow() != 8:
		_fail("Lose Stücke gehen verloren oder werden falsch gezählt")
		return
	# Ein Fass verbrauchen (wie consume_components): lose Stücke rücken nach.
	Game.components["barrel_scrap"] = 1
	Game.loot_take("barrel_scrap", 1)
	if not Game.loot_left().is_empty() or Game.loot_overflow() != 0 \
			or Game.loot_pockets().count_of("weapon_ak") != 2 or Game.loot_pockets().count_of("barrel_scrap") != 1 \
			or Game.loot_pockets().count_of("scrap_metal") != 5 or Game.loot_pockets().count_of("spring") != 3:
		_fail("Lose Stücke rücken nicht in freie Zellen nach")
		return
	Game.loot_commit()
	if int(Game.components.get("weapon_ak", 0)) != 2 or int(Game.components.get("spring", 0)) != 3 \
			or int(Game.components.get("barrel_scrap", 0)) != 1 or int(Game.components.get("scrap_metal", 0)) != 5:
		_fail("Stückzahlen nach dem Nachrücken falsch")
		return
	var d := Game.get_phase73_save_data()
	if not d.has("backpack") or not (d.get("pockets") is Dictionary) or not (d.get("pack") is Dictionary) \
			or not (d.get("containers") is Dictionary):
		_fail("phase73-Save-Block unvollständig")
		return
	Game.apply_phase73_save_data(d)
	if Game.loot_pockets().count_of("weapon_ak") != 2 or Game.loot_overflow() != 0:
		_fail("phase73-Roundtrip verändert das Raster")
		return
	Game.apply_phase73_save_data({})
	if Game.backpack_id != "" or int(Game.components.get("weapon_ak", 0)) != 2:
		_fail("Leerer phase73-Block verändert die Stückzahlen")
		return
	_ok("Game OK (Raster ↔ Stückzahlen, Rucksack +2 Traglast, Überladung ohne Verlust, Bargeld, Save-Block)")
	_mark("game")


# ------------------------------------------------------------
# Loot-Spots der POI-Innenräume
# ------------------------------------------------------------

func _check_spots() -> void:
	var seen: Dictionary = {}
	var total := 0
	for p in BerlinPOI.CATALOG:
		var t := int(p["type"])
		seen[t] = true
		var interior := POIBuilder.build_interior(p)
		var spots: Array = interior.get_meta("loot_spots", [])
		var keeper: Vector3 = interior.get_meta("keeper_spot", Vector3.ZERO)
		var size: Vector3 = p["size"]
		var id := str(p["id"])
		if spots.is_empty() or spots.size() > 8:
			_fail("%s: Loot-Spots fehlen oder zu viele (%d)" % [id, spots.size()])
			interior.free()
			return
		var boxes: Array = []
		for s in spots:
			var ct := str(s["type"])
			if not LootLib.CONTAINERS.has(ct) or ct == "corpse" or ct == "bag":
				_fail("%s: unbekannter Containertyp %s" % [id, ct])
				interior.free()
				return
			var c := LootLib.container(ct)
			var pos: Vector3 = s["pos"]
			var rot := float(s["rot"])
			var hit: Vector3 = c["hit"]
			var hx := absf(cos(rot)) * hit.x * 0.5 + absf(sin(rot)) * hit.z * 0.5
			var hz := absf(sin(rot)) * hit.x * 0.5 + absf(cos(rot)) * hit.z * 0.5
			if absf(pos.x) + hx > size.x * 0.5 - 0.25 or absf(pos.z) + hz > size.z * 0.5 - 0.25:
				_fail("%s: %s steckt in der Wand (%.1f, %.1f)" % [id, ct, pos.x, pos.z])
				interior.free()
				return
			if absf(pos.x) - hx < 1.4 and pos.z - hz < -size.z * 0.5 + 2.0:
				_fail("%s: %s steht im Türkorridor" % [id, ct])
				interior.free()
				return
			var sp := keeper + Vector3(0, 0, -0.9)
			if absf(pos.x - sp.x) < hx + 0.9 and absf(pos.z - sp.z) < hz + 0.5:
				_fail("%s: %s überdeckt den Tresen" % [id, ct])
				interior.free()
				return
			for b in boxes:
				if absf(pos.x - float(b[0])) < hx + float(b[2]) + 0.02 and absf(pos.z - float(b[1])) < hz + float(b[3]) + 0.02:
					_fail("%s: %s überlappt einen anderen Container" % [id, ct])
					interior.free()
					return
			boxes.append([pos.x, pos.z, hx, hz])
		total += spots.size()
		interior.free()
	if seen.size() != BerlinPOI.Type.size():
		_fail("Katalog deckt %d statt %d POI-Typen ab" % [seen.size(), BerlinPOI.Type.size()])
		return
	_ok("Loot-Spots OK (%d Orte, %d Container, keine Wand-/Tür-/Tresen-Konflikte)" % [BerlinPOI.CATALOG.size(), total])
	_mark("spots")


# ------------------------------------------------------------
# Container-Spawn
# ------------------------------------------------------------

func _spawn_test(base: String = "t_spawn") -> Array:
	for ch in _parent.get_children():
		_parent.remove_child(ch)
		ch.free()
	var spots: Array = [
		{"type": "crate", "pos": Vector3(0, 0, 0), "rot": 0.0},
		{"type": "locker", "pos": Vector3(3, 0, 0), "rot": 0.0},
	]
	_loot.populate(spots, _parent, base, "lager", 1)
	return spots


## Test-Rucksack anlegen (5 × 4 Zusatzraster, +4 Traglast) — damit die
## gewürfelte Beute sicher komplett ins Inventar passt.
func _equip_test_pack() -> bool:
	Game.add_component("bp_trek", 1)
	return Game.equip_backpack("bp_trek")


func _check_spawn() -> void:
	var spots := _spawn_test()
	if _parent.get_child_count() != 2:
		_fail("populate hat %d statt 2 Container gesetzt" % _parent.get_child_count())
		return
	var crate := _parent.get_child(0) as LootCrate
	var locker := _parent.get_child(1) as LootContainer
	if crate == null or locker == null:
		_fail("Container-Typen falsch (feste Kiste / Spind)")
		return
	if crate.collision_layer != 33 or locker.collision_layer != 32 \
			or not crate.is_in_group("loot_crate") or not locker.is_in_group("loot_container"):
		_fail("Layer/Gruppen der Container falsch")
		return
	if crate.structure_id != "lc_t_spawn:0" or crate.get_collider_count() < 1 or crate.get_decoration_count() != 1:
		_fail("LootCrate: Struktur-ID/Collider/Dekoration falsch")
		return
	if not crate.get_interact_hint().contains("durchsuchen") or locker.grid.cols != 3:
		_fail("Interaktions-Hinweis/Rastergröße falsch")
		return
	var first := crate.grid.counts()
	if first.is_empty():
		_fail("Gewürfelter Kisten-Inhalt leer")
		return
	# Gleiche ID -> gleiche Beute (auch nach Innenraum-Abbau).
	_spawn_test()
	var again := (_parent.get_child(0) as LootCrate).grid.counts()
	if again != first:
		_fail("Beute ist nicht stabil an die Container-ID gebunden")
		return
	var st := _loot.state_for("t_spawn:0", "crate", "lager", 1)
	if st["items"] != first:
		_fail("LootSystem-Zustand weicht vom Container ab")
		return
	_ok("Spawn OK (feste Kiste Layer 1|32, Spind Layer 32, Beute stabil pro ID)")
	_mark("spawn")


# ------------------------------------------------------------
# Loot-Menü
# ------------------------------------------------------------

func _check_menu() -> void:
	_close_menu()
	_reset_inv()
	if not _equip_test_pack():
		_fail("Test-Rucksack lässt sich nicht anlegen")
		return
	_spawn_test()
	var crate := _parent.get_child(0) as LootCrate
	var money := int(Game.money)
	var before := crate.grid.counts()
	var want := 0
	for id in before:
		want += int(before[id])
	var cash_n := int(before.get("cash", 0))
	_loot.open_container(crate)
	if not _loot.is_menu_open() or not Game.travel_menu_active:
		_fail("Loot-Menü öffnet nicht")
		return
	if crate.grid.hidden_count() <= 0 or _loot._menu._take_btn.disabled == false:
		_fail("Inhalt ist vor dem Suchen sichtbar")
		return
	_loot._menu._process(60.0)   # Suchzeit vorspulen
	if crate.grid.hidden_count() != 0 or _loot._menu._take_btn.disabled:
		_fail("Suche deckt den Inhalt nicht auf")
		return
	_loot._menu._take_all()
	var have := Game.loot_pockets().total_count() + Game.loot_backpack().total_count()
	if not crate.grid.is_empty() or have + cash_n != want:
		_fail("Alles nehmen hat den Inhalt nicht vollständig verschoben (%d von %d)" % [have + cash_n, want])
		return
	if int(Game.money) != money + cash_n:
		_fail("Bargeld aus der Kiste fehlt")
		return
	if crate.get_interact_hint().contains("durchsuchen"):
		_fail("Geplünderte Kiste meldet noch Beute")
		return
	var st := _loot.state_for("t_spawn:0", "crate", "lager", 1)
	if not (st["items"] as Dictionary).is_empty() or not bool(st["seen"]):
		_fail("Geplünderter Zustand wird nicht ins LootSystem geschrieben")
		return
	if int(Game.components.get("cash", 0)) != 0:
		_fail("Bargeld bleibt als Item im Inventar")
		return
	# Traglast (Phase-72-Regel): volle Last -> Waren bleiben in der Kiste.
	var limit := Game.carry_limit()
	Game.components = {"scrap_metal": limit}
	Game.loot_sync(true)
	crate.grid.clear()
	crate.grid.add("copper", 5, false)
	_loot._menu._process(60.0)
	_loot._menu._take_all()
	if Game.carry_free() != 0 or crate.grid.count_of("copper") != 5:
		_fail("Volle Traglast nimmt trotzdem Ware aus dem Behälter")
		return
	Game.remove_good("scrap_metal", 3)
	_loot._menu._take_all()
	var copper := Game.loot_pockets().count_of("copper") + Game.loot_backpack().count_of("copper")
	if crate.grid.count_of("copper") != 2 or copper != 3:
		_fail("Traglast wird beim Nehmen nicht teilweise ausgeschöpft (%d Kupfer)" % copper)
		return
	# Controllerbedienung nutzt dieselben Transfer-/Rotationspfade wie Maus.
	crate.grid.clear()
	if crate.grid.add("weapon_ak", 1, true) != 1:
		_fail("Testwaffe passt nicht in das Loot-Raster")
		return
	_loot._menu._refresh()
	_loot._menu._focused_view_index = 0
	if not _loot._menu._handle_navigation_action(&"reload") \
			or not bool(crate.grid.stacks[0]["rot"]):
		_fail("X/R rotiert den ausgewählten Loot-Stapel nicht")
		return
	_loot._menu._left.select_first_available()
	_loot._menu._on_hover(0, _loot._menu._left)
	var original_accept_events: Array[InputEvent] = []
	for input_event in InputMap.action_get_events(&"ui_accept"):
		if input_event is InputEventJoypadButton or input_event is InputEventJoypadMotion:
			original_accept_events.append((input_event as InputEvent).duplicate())
	for input_event in InputMap.action_get_events(&"ui_accept").duplicate():
		if input_event is InputEventJoypadButton or input_event is InputEventJoypadMotion:
			InputMap.action_erase_event(&"ui_accept", input_event)
	var prompt_event := InputEventJoypadButton.new()
	prompt_event.button_index = JOY_BUTTON_RIGHT_STICK
	prompt_event.pressed = true
	InputMap.action_add_event(&"ui_accept", prompt_event)
	Gamepad.joypad_binding_changed.emit(&"ui_accept")
	var prompt_refreshed := _loot._menu._info.text.contains("RS drücken: automatisch nehmen")
	for input_event in InputMap.action_get_events(&"ui_accept").duplicate():
		if input_event is InputEventJoypadButton or input_event is InputEventJoypadMotion:
			InputMap.action_erase_event(&"ui_accept", input_event)
	for input_event in original_accept_events:
		InputMap.action_add_event(&"ui_accept", input_event)
	Gamepad.joypad_binding_changed.emit(&"ui_accept")
	if not prompt_refreshed:
		_fail("Loot-Menü-Tastenhinweis folgt dem Controller-Rebinding nicht")
		return
	crate.grid.clear()
	crate.grid.add("bandage", 1, true)
	crate.grid.add("copper", 1, true)
	crate.grid.add("ammo_pack", 1, true)
	_loot._menu._refresh()
	_loot._menu._focused_view_index = 0
	_loot._menu._left.select_stack(0)
	var original_ui_down_events: Array[InputEvent] = []
	for input_event in InputMap.action_get_events(&"ui_down"):
		if input_event is InputEventJoypadButton or input_event is InputEventJoypadMotion:
			original_ui_down_events.append(input_event.duplicate())
	for input_event in InputMap.action_get_events(&"ui_down").duplicate():
		if input_event is InputEventJoypadButton or input_event is InputEventJoypadMotion:
			InputMap.action_erase_event(&"ui_down", input_event)
	var ui_down_axis_binding := InputEventJoypadMotion.new()
	ui_down_axis_binding.axis = JOY_AXIS_LEFT_Y
	ui_down_axis_binding.axis_value = 1.0
	ui_down_axis_binding.device = -1
	InputMap.action_add_event(&"ui_down", ui_down_axis_binding)
	var ui_down_axis_input := InputEventJoypadMotion.new()
	ui_down_axis_input.axis = JOY_AXIS_LEFT_Y
	ui_down_axis_input.axis_value = 1.0
	var ui_down_axis_neutral := ui_down_axis_input.duplicate() as InputEventJoypadMotion
	ui_down_axis_neutral.axis_value = 0.0
	Gamepad._input(ui_down_axis_neutral)
	Gamepad._input(ui_down_axis_input)
	_loot._menu._input(ui_down_axis_input)
	Gamepad._input(ui_down_axis_input)
	_loot._menu._input(ui_down_axis_input)
	var axis_repeat_suppressed := _loot._menu._left.selected_index() == 1
	Gamepad._input(ui_down_axis_neutral)
	_loot._menu._input(ui_down_axis_neutral)
	Gamepad._input(ui_down_axis_input)
	_loot._menu._input(ui_down_axis_input)
	var axis_repress_works := _loot._menu._left.selected_index() == 2
	Gamepad._input(ui_down_axis_neutral)
	for input_event in InputMap.action_get_events(&"ui_down").duplicate():
		if input_event is InputEventJoypadButton or input_event is InputEventJoypadMotion:
			InputMap.action_erase_event(&"ui_down", input_event)
	for input_event in original_ui_down_events:
		InputMap.action_add_event(&"ui_down", input_event)
	Gamepad.joypad_binding_changed.emit(&"ui_down")
	if not axis_repeat_suppressed or not axis_repress_works:
		_fail("Loot-Menü-Achse fehlerhaft (repeat=" + str(axis_repeat_suppressed) \
			+ " repress=" + str(axis_repress_works) \
			+ " selected=" + str(_loot._menu._left.selected_index()) \
			+ " stacks=" + str(crate.grid.stacks.size()) + ")")
		return
	crate.grid.clear()
	crate.grid.add("bandage", 1, true)
	_loot._menu._refresh()
	_loot._menu._focused_view_index = 0
	var bandages_before := Game.loot_pockets().count_of("bandage") + Game.loot_backpack().count_of("bandage")
	if not _loot._menu._handle_navigation_action(&"ui_accept") \
			or crate.grid.count_of("bandage") != 0 \
			or Game.loot_pockets().count_of("bandage") + Game.loot_backpack().count_of("bandage") != bandages_before + 1:
		_fail("A/UI-Accept verschiebt den ausgewählten Loot-Stapel nicht")
		return
	# Y startet gezieltes Platzieren; D-Pad bewegt die Vorschau zellweise,
	# A legt exakt an der gewählten Koordinate ab und B bricht nur den Modus ab.
	Game.components = {}
	Game.loot_sync(true)
	crate.grid.clear()
	crate.grid.add("weapon_ak", 1, true)
	_loot._menu._refresh()
	_loot._menu._left.select_first_available()
	_loot._menu._focused_view_index = 0
	if not _loot._menu._handle_navigation_action(&"interact") \
			or _loot._menu._placement_from != _loot._menu._left \
			or _loot._menu._focused_view() != _loot._menu._pockets:
		_fail("Y startet den mausfreien Platziermodus nicht")
		return
	for _step in 2:
		_loot._menu._handle_navigation_action(&"ui_right")
		_loot._menu._handle_navigation_action(&"ui_down")
	if _loot._menu._placement_cursor != Vector2i(2, 2) \
			or not _loot._menu._placement_can_place(_loot._menu._pockets):
		_fail("D-Pad bewegt die Platzierung nicht auf die gültige Zielzelle")
		return
	if not _loot._menu._handle_navigation_action(&"ui_accept") \
			or crate.grid.count_of("weapon_ak") != 0 \
			or Game.loot_pockets().stacks.size() != 1 \
			or int(Game.loot_pockets().stacks[0]["x"]) != 2 \
			or int(Game.loot_pockets().stacks[0]["y"]) != 2:
		_fail("A platziert den Loot-Stapel nicht exakt an der ausgewählten Zelle")
		return
	crate.grid.add("bandage", 1, true)
	_loot._menu._refresh()
	_loot._menu._left.select_first_available()
	_loot._menu._focused_view_index = 0
	if not _loot._menu._handle_navigation_action(&"interact") \
			or not _loot._menu._handle_navigation_action(&"ui_cancel") \
			or _loot._menu._placement_from != null or not _loot.is_menu_open() \
			or crate.grid.count_of("bandage") != 1:
		_fail("B bricht den Platziermodus ab, ohne Stapel oder Menü zu verändern")
		return
	if not _loot._menu._handle_navigation_action(&"ui_right") \
			or _loot._menu._focused_view() != _loot._menu._pockets:
		_fail("D-Pad rechts wechselt nicht zum Taschenraster")
		return
	if not _loot._menu._handle_navigation_action(&"ui_cancel"):
		_fail("B/ui_cancel wurde vom Loot-Menü nicht angenommen")
		return
	if _loot.is_menu_open() or Game.travel_menu_active:
		_fail("Loot-Menü schließt nicht")
		return
	_ok("Menü OK (verdeckt → gesucht → Alles nehmen → Zustand geleert, Bargeld gebucht, Traglast gedeckelt)")
	_mark("menu")


# ------------------------------------------------------------
# Zerstörte Kiste -> Beutel
# ------------------------------------------------------------

func _check_crate() -> void:
	_close_menu()
	_spawn_test("t_crate")
	var crate := _parent.get_child(0) as LootCrate
	var items := crate.grid.counts()
	if items.is_empty():
		_fail("Test-Kiste ist leer")
		return
	var bags := _loot.get_bag_count()
	var killed := crate.hit(crate.global_position + Vector3(0, 0.4, 0), 40.0)
	if killed < 1 or not crate.is_collapsed():
		_fail("Kiste bricht nicht beim Beschuss")
		return
	if _loot.get_bag_count() < bags + 1 or not crate.is_queued_for_deletion():
		_fail("Zerstörte Kiste hinterlässt keinen Beutel")
		return
	# Beute liegt vollständig in den neuen Beuteln (ein zweiter Beutel
	# entsteht nur, wenn der erste (6 × 6) nicht alles fasst).
	var got: Dictionary = {}
	for i in range(bags, _loot._bags.size()):
		var part := _loot._bags[i].grid.counts()
		for id in part:
			got[id] = int(got.get(id, 0)) + int(part[id])
	for id in items:
		if int(got.get(id, 0)) < int(items[id]):
			_fail("Beutel enthält die Kisten-Beute nicht (%s)" % id)
			return
	if not bool(_loot.state_for("t_crate:0", "crate", "lager", 1)["gone"]):
		_fail("Zerstörte Kiste ist im Zustand nicht als weg markiert")
		return
	# Abgebauter Innenraum: zerstörte Kiste kommt nicht wieder.
	_spawn_test("t_crate")
	if _parent.get_child_count() != 1 or not (_parent.get_child(0) is LootContainer):
		_fail("Zerstörte Kiste wird beim nächsten Spawn wieder gesetzt")
		return
	# Erneuerung: Kiste kommt zurück (neue Beute). populate() setzt nur dazu —
	# der Innenraum wird vorher abgebaut (_spawn_test leert den Parent).
	_loot.respawn_all()
	_spawn_test("t_crate")
	if _parent.get_child_count() != 2 or not (_parent.get_child(0) is LootCrate):
		_fail("Kiste kehrt nach der Erneuerung nicht zurück")
		return
	_ok("Zerstörung OK (Kiste → Beutel mit Inhalt + Bonus, weg-markiert, Erneuerung bringt sie zurück)")
	_mark("crate")


# ------------------------------------------------------------
# Leichen-Beute
# ------------------------------------------------------------

func _check_corpse() -> void:
	_close_menu()
	_reset_inv()
	if not _equip_test_pack():
		_fail("Test-Rucksack lässt sich nicht anlegen")
		return
	var npc := NpcDummy.new()
	add_child(npc)
	npc.global_position = TRACK + Vector3(6, 0, 0)
	npc.apply_damage(500.0, npc.global_position + Vector3(0, 1.0, 0), Vector3(0, 0, 1), "bullet", false)
	if not npc.is_dead() or npc.loot.is_empty():
		_fail("Leiche hat keine Beute")
		return
	var lp := npc._loot_point
	if lp == null or not lp.is_in_group("corpse_loot") or lp.collision_layer != 32 \
			or not lp.get_interact_hint().contains("Leiche"):
		_fail("E-Punkt an der Leiche fehlt/falsch")
		return
	var want := 0
	for id in npc.loot:
		want += int(npc.loot[id])
	var money := int(Game.money)
	lp.on_interact(_player)
	if not _loot.is_menu_open():
		_fail("Leichen-Menü öffnet nicht")
		return
	_loot._menu._process(60.0)
	_loot._menu._take_all()
	if not npc.loot.is_empty():
		_fail("Geplünderte Leiche behält ihre Beute")
		return
	var have := Game.loot_pockets().total_count() + Game.loot_backpack().total_count()
	if have + (int(Game.money) - money) != want:
		_fail("Leichen-Beute kommt nicht vollständig an (%d von %d)" % [have + int(Game.money) - money, want])
		return
	_loot._menu.close()
	if lp.get_interact_hint().contains("durchsuchen"):
		_fail("Leere Leiche meldet noch Beute")
		return
	npc.respawn()
	if not npc.loot.is_empty() or npc._loot_point != null or npc.is_dead():
		_fail("respawn() setzt Beute/E-Punkt nicht zurück")
		return
	npc.queue_free()
	_ok("Leiche OK (Beute bei Tod gewürfelt, E-Punkt Layer 32, geplündert, respawn leert)")
	_mark("corpse")


# ------------------------------------------------------------
# POI-Innenräume
# ------------------------------------------------------------

func _count_loot(node: Node) -> int:
	var n := 0
	for ch in node.get_children():
		if ch is LootContainer or ch is LootCrate:
			n += 1
	return n


func _check_poi() -> void:
	_player.global_position = BerlinPOI.door_pos(BerlinPOI.by_id("spaeti_kotti")) + Vector3(0, 0.5, 0)
	_player.velocity = Vector3.ZERO
	_poi.force_update()
	if _poi.get_interior_id() != "spaeti_kotti" or _poi._interior == null:
		_fail("Späti-Innenraum fehlt (id=%s)" % _poi.get_interior_id())
		return
	if _count_loot(_poi._interior) != 2:
		_fail("Späti hat %d statt 2 Loot-Container" % _count_loot(_poi._interior))
		return
	_player.global_position = BerlinPOI.door_pos(BerlinPOI.by_id("lager_obsch")) + Vector3(0, 0.5, 0)
	_player.velocity = Vector3.ZERO
	_poi.force_update()
	if _poi.get_interior_id() != "lager_obsch" or _count_loot(_poi._interior) != 8:
		_fail("Lagerhalle fehlt/falsch bestückt (id=%s, %d Container)" % [_poi.get_interior_id(), _count_loot(_poi._interior)])
		return
	_player.global_position = TRACK
	_poi.force_update()
	if _poi.get_interior_id() != "":
		_fail("Innenraum wird in der Ferne nicht abgebaut")
		return
	_ok("POI-Innenräume OK (Späti 2, Lagerhalle 8 Container, Abbau in der Ferne)")
	_mark("poi")


# ------------------------------------------------------------
# Gebäude-Innenräume (WorldStreamer)
# ------------------------------------------------------------

func _check_streamer() -> void:
	_player.global_position = Vector3(-60, 0, 40)
	_player.velocity = Vector3.ZERO
	_streamer.force_update()
	var door_pos := Vector3.ZERO
	var found := false
	for coord in _streamer._chunks:
		var entry: Dictionary = _streamer._chunks[coord]
		if entry["lod"] != 0:
			continue
		var doors: Array = entry["doors"]
		if not doors.is_empty():
			door_pos = doors[0]["pos"]
			found = true
			break
	if not found:
		_fail("Kein LOD0-Chunk mit Türen gefunden")
		return
	_player.global_position = door_pos
	_streamer.force_update()
	if _streamer.get_interior_count() < 1:
		_fail("Gebäude-Innenraum spawnt nicht bei Tür-Nähe")
		return
	var room: Node3D = _streamer._interiors.values()[0]
	var n := _count_loot(room)
	if n < 1 or n > 2:
		_fail("Gebäude-Innenraum hat %d Loot-Container (erwartet 1–2)" % n)
		return
	_player.global_position = TRACK
	_streamer.force_update()
	_ok("Gebäude-Innenräume OK (%d Loot-Container an der Rückwand)" % n)
	_mark("streamer")


# ------------------------------------------------------------
# Persistenz
# ------------------------------------------------------------

func _check_save() -> void:
	Game.components = {"scrap_metal": 7, "copper": 2, "bp_trek": 1}
	Game.backpack_id = ""
	Game.loot_sync(true)
	Game.equip_backpack("bp_trek")
	var expected := 0
	for id in _loot._states:
		if str(_loot._states[id].get("ctype", "")) != "bag":
			expected += 1
	Game.save_game()
	var f := FileAccess.open(Game.SAVE_PATH, FileAccess.READ)
	if f == null:
		_fail("Save-Datei nicht lesbar")
		return
	var spb := StreamPeerBuffer.new()
	spb.data_array = f.get_buffer(f.get_length())
	f.close()
	var save: Dictionary = spb.get_var()
	if not save.has("phase73") or int(save.get("version", 0)) != Game.SAVE_VERSION:
		_fail("phase73 fehlt im Gesamt-Save oder SAVE_VERSION geändert")
		return
	var block: Dictionary = save["phase73"]
	if not (block.get("containers") is Dictionary) or not (block.get("pockets") is Dictionary):
		_fail("phase73-Block im Gesamt-Save unvollständig")
		return
	# Zustand zerstören, dann laden.
	_loot.load_save_data({})
	Game.components = {}
	Game.backpack_id = ""
	Game.loot_sync(true)
	if not Game.load_game():
		_fail("load_game() schlägt fehl")
		return
	var have := 0
	for id in _loot._states:
		if str(_loot._states[id].get("ctype", "")) != "bag":
			have += 1
	if have != expected or expected == 0:
		_fail("Container-Zustände überstehen den Gesamt-Save nicht (%d statt %d)" % [have, expected])
		return
	if Game.backpack_id != "bp_trek" or Game.loot_backpack().cols != 5 \
			or int(Game.components.get("scrap_metal", 0)) != 7 or int(Game.components.get("copper", 0)) != 2 \
			or int(Game.components.get("bp_trek", 0)) != 1 or Game.loot_overflow() != 0:
		_fail("Inventar/Rucksack überstehen den Gesamt-Save nicht")
		return
	Game.unequip_backpack()
	_ok("Persistenz OK (phase73-Roundtrip: Container, Rucksack, Raster, SAVE_VERSION %d)" % Game.SAVE_VERSION)
	_mark("save")


func _finish() -> void:
	var missing: Array[String] = []
	for id in CHECKS:
		if not _done.has(id):
			missing.append(id)
	if not missing.is_empty():
		_fail("Checks nicht abgeschlossen (Laufzeitfehler?): %s" % ", ".join(missing))
	if _failures.is_empty():
		print("[P73] PASS — alle Checks grün (Assets, Raster, Tabellen, Game, Spots, Spawn, Menü, Zerstörung, Leiche, POI, Gebäude, Save)")
		get_tree().quit(0)
	else:
		print("[P73] FAIL — %d Fehler" % _failures.size())
		get_tree().quit(1)
