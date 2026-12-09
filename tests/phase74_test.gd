extends Node
## ============================================================
## Phase-74-Headless-Test: Immobilien als Verstecke + Fahndung &
## Abtauchen — HeatLib (Sicht, Ähnlichkeit, Zeugen, Verdacht),
## PropertyLib-Stufen (Stash 20/40/80, Abtauchen ×2/×3/×4, Schlaf),
## Lagen der 4 Verstecke, Möbel (Modelle, Raum, Tür, Spots), Interior
## + Streaming, Stash (Raster, Menü, Persistenz, Verkauf), Sichtlinie
## → letzte bekannte Position, Decay-Stopp ab 2★, Versteck-Faktor,
## Zeugen-Faktor + Täterbeschreibung, Wiedererkennung, Kleiderschrank,
## Save-Block phase74.
## Start: godot --headless --path . res://tests/phase74_test.tscn
## ============================================================

var _frames: int = 0
var _world: Node = null
var _player: PlayerController = null
var _props: PropertySystem = null
var _heat: HeatService = null
var _loot: LootSystem = null
var _ix: IntoxSystem = null
var _cop: NpcAI = null
var _civ: NpcAI = null
var _civ2: NpcAI = null
var _failures: Array[String] = []
var _done: Dictionary = {}
## Jeder Check muss sich am Ende markieren — ein Laufzeitfehler bricht die
## Funktion vorher ab und würde sonst unbemerkt als "grün" durchgehen.
const CHECKS: Array[String] = [
	"setup", "lib", "catalog", "sites", "furniture", "interior", "streaming",
	"stash", "wardrobe", "hideout", "sell", "sight", "decay", "witness",
	"suspicion", "dose", "pulse", "save",
]

const TRACK := Vector3(220, 1.0, 0)
const BUDE := "prop_bude_neukoelln"
const GARAGE := "prop_garage_kreuzberg"
const WOHNUNG := "prop_wohnung_charlotte"
const VILLA := "prop_villa_grunewald"
const HIDEOUTS: Array[String] = [BUDE, GARAGE, WOHNUNG, VILLA]


## Frischer Start: world.gd lädt beim Start user://save.bin — im CI liegt
## dort der Stand eines früheren Tests desselben Jobs (z. B. phase70 schläft
## im Bett und speichert). Der Test darf sich nicht auf fremden Besitz verlassen.
func _wipe_save() -> void:
	var d := DirAccess.open("user://")
	if d != null and d.file_exists(Game.SAVE_PATH.get_file()):
		d.remove(Game.SAVE_PATH.get_file())


func _ready() -> void:
	print("[P74] Lade Open World …")
	_wipe_save()
	_world = load("res://scenes/world/world.tscn").instantiate()
	add_child(_world)


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P74] FAIL: ", msg)


func _ok(msg: String) -> void:
	print("[P74] ", msg)


func _mark(id: String) -> void:
	_done[id] = true


func _process(_delta: float) -> void:
	_frames += 1
	match _frames:
		20: _setup()
		30: _check_lib()
		40: _check_catalog()
		50: _check_sites()
		60: _check_furniture()
		70: _buy_hideouts()
		80: _check_interior()
		90: _check_streaming()
		100: _check_stash()
		110: _check_wardrobe()
		120: _hideout_setup()
		130: _check_hideout()
		140: _check_sell()
		150: _sight_setup()
		160: _check_sight()
		170: _check_decay()
		180: _witness_setup()
		190: _check_witness()
		200: _suspicion_setup()
		210: _check_suspicion()
		220: _dose_setup()
		230: _check_dose()
		240: _pulse_setup()
		250: _check_pulse()
		260: _check_save()
		270: _finish()


func _setup() -> void:
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	_props = get_tree().get_first_node_in_group("property_system") as PropertySystem
	_heat = get_tree().get_first_node_in_group("heat_service") as HeatService
	_loot = get_tree().get_first_node_in_group("loot_system") as LootSystem
	_ix = get_tree().get_first_node_in_group("intox_system") as IntoxSystem
	if _player == null or _props == null or _heat == null or _loot == null or _ix == null:
		_fail("Spieler/PropertySystem/HeatService/LootSystem fehlen")
		return
	# Polizei-Pool stilllegen — die Sicht-Tests brauchen deterministische Cops.
	var pool := get_tree().get_first_node_in_group("npc_pool")
	if pool != null:
		pool.queue_free()
	Game.money = 600000
	Game.clear_wanted()
	_player.global_position = TRACK
	_ok("Spieler + Immobilien/HeatService/Beute bereit")
	_mark("setup")


## Test-NPC (steht still, damit Sicht-Tests deterministisch bleiben).
func _spawn_npc(police: bool, pos: Vector3, look_at: Vector3 = Vector3.INF) -> NpcAI:
	var n := NpcAI.new()
	n.is_police = police
	_world.add_child(n)
	n.global_position = pos
	if look_at != Vector3.INF:
		var d := look_at - pos
		n.rotation.y = atan2(d.x, d.z)
	n.process_mode = Node.PROCESS_MODE_DISABLED
	return n


## Alle NPCs aus der Gruppe nehmen (Zeugen-Tests zählen sonst Zufallsfunde).
func _clear_npcs() -> void:
	for n in get_tree().get_nodes_in_group("npc"):
		n.remove_from_group("npc")
	for n in [_cop, _civ, _civ2]:
		if n != null and is_instance_valid(n):
			n.queue_free()
	_cop = null
	_civ = null
	_civ2 = null


func _find_spot(it: SafehouseInterior, kind: String) -> SafehouseSpot:
	if it == null:
		return null
	for ch in it.get_children():
		if ch is SafehouseSpot and (ch as SafehouseSpot).kind == kind:
			return ch
	return null


func _poi_pos(id: String) -> Vector3:
	return BerlinPOI.by_id(id)["pos"]


# ------------------------------------------------------------
# HeatLib — reine Regeln
# ------------------------------------------------------------

func _check_lib() -> void:
	var look: Array = ["top_a", "bottom_a", "head_a", "outer_a", "acc_a"]
	if not is_equal_approx(HeatLib.similarity(look, look), 1.0):
		_fail("Identischer Look ergibt keine Ähnlichkeit 1,0")
		return
	var other: Array = ["top_b", "bottom_a", "head_b", "outer_a", "acc_a"]
	if absf(HeatLib.similarity(look, other) - 0.40) > 0.001:
		_fail("Ähnlichkeit falsch gewichtet (%.3f statt 0.40)" % HeatLib.similarity(look, other))
		return
	if HeatLib.vehicle_factor("kiez_suv|ff0000", "kiez_suv|ff0000") != 1.0 \
			or HeatLib.vehicle_factor("kiez_suv|ff0000", "") != HeatLib.VEHICLE_MISMATCH:
		_fail("Fahrzeug-Faktor falsch")
		return
	if not HeatLib.can_see(50.0, 30.0, false) or HeatLib.can_see(50.0, 80.0, false) \
			or not HeatLib.can_see(6.0, 180.0, true) \
			or HeatLib.can_see(70.0, 0.0, false) or HeatLib.can_see(45.0, 0.0, true):
		_fail("Sichtregel falsch (Tag 60 m / Nacht 40 m, Kegel 140°, Nah 8 m)")
		return
	if HeatLib.witness_factor(0, 0) != 0.25 or HeatLib.witness_factor(0, 1) != 0.5 \
			or HeatLib.witness_factor(0, 2) != 1.0 or HeatLib.witness_factor(1, 0) != 1.0:
		_fail("Zeugen-Faktor falsch")
		return
	var fast := HeatLib.suspicion_rate(1.0, 0.0, 0.0, true, 1.0, 10.0, 0)
	var slow := HeatLib.suspicion_rate(0.3, 0.0, 0.0, true, 1.0, 10.0, 0)
	if absf(fast - 1.0 / 1.5) > 0.001 or slow >= fast or slow <= 0.0:
		_fail("Verdachts-Raten falsch (gleich %.3f, fremd %.3f)" % [fast, slow])
		return
	if HeatLib.suspicion_rate(1.0, 0.0, 0.0, true, 1.0, 10.0, 2) != 0.0 \
			or HeatLib.suspicion_rate(1.0, 0.0, 0.0, true, 0.0, 10.0, 0) != 0.0:
		_fail("Verdacht ohne Fahndung/Beschreibung nicht 0")
		return
	if not HeatLib.is_night(22.0) or not HeatLib.is_night(3.0) or HeatLib.is_night(12.0):
		_fail("Nacht-Fenster falsch")
		return
	if HeatLib.vehicle_text("kiez_suv|ff0000") != "SUV (rot)" or HeatLib.describe(look, "") == "":
		_fail("Beschreibungstext falsch")
		return
	_ok("HeatLib OK (Ähnlichkeit, Fahrzeug, Sicht, Zeugen, Verdacht, Texte)")
	_mark("lib")


# ------------------------------------------------------------
# PropertyLib — Stufen, Stash, Abtauchen
# ------------------------------------------------------------

func _check_catalog() -> void:
	if PropertyLib.CATALOG.size() != 12:
		_fail("Katalog hat %d statt 12 Objekte" % PropertyLib.CATALOG.size())
		return
	var expect := {
		BUDE: [7500, 20, 2.0, 3.0],
		GARAGE: [12000, 20, 2.0, 3.0],
		WOHNUNG: [85000, 40, 3.0, 6.0],
		VILLA: [320000, 80, 4.0, 8.0],
	}
	for id in expect:
		var e: Array = expect[id]
		if int(PropertyLib.by_id(id)["price"]) != int(e[0]) \
				or PropertyLib.stash_cells(id) != int(e[1]) \
				or PropertyLib.hide_factor(id) != float(e[2]) \
				or PropertyLib.bed_hours(id) != float(e[3]):
			_fail("Versteck-Stufe falsch bei %s" % id)
			return
		if not PropertyLib.is_hideout(id) or PropertyLib.tier(id) < 1:
			_fail("%s ist kein Versteck" % id)
			return
	if PropertyLib.garage_slots(GARAGE) != 1 or PropertyLib.garage_slots(BUDE) != 0 \
			or PropertyLib.garage_slots(BUDE, ["garage"]) != 0 \
			or PropertyLib.garage_slots(WOHNUNG) != 0 or PropertyLib.garage_slots(WOHNUNG, ["garage"]) != 1 \
			or PropertyLib.garage_slots(VILLA, ["garage"]) != 2:
		_fail("Stellplätze falsch")
		return
	if not PropertyLib.has_wardrobe(WOHNUNG) or PropertyLib.has_wardrobe(BUDE) \
			or not PropertyLib.has_wardrobe(BUDE, ["spind"]):
		_fail("Kleiderschrank-Regel falsch")
		return
	if PropertyLib.tier("prop_kneipe_kreuzberg") != 0 or PropertyLib.is_hideout("prop_kneipe_kreuzberg") \
			or PropertyLib.stash_cells("prop_kneipe_kreuzberg") != 30 \
			or PropertyLib.hide_factor("prop_kneipe_kreuzberg") != 2.0:
		_fail("Business-Objekte sind keine Verstecke der Stufe 1–3")
		return
	_ok("Katalog OK (12 Objekte, 4 Verstecke 7.500/12.000/85.000/320.000 €, Stash 20/40/80, Abtauchen ×2/×3/×4)")
	_mark("catalog")


# ------------------------------------------------------------
# Lagen + Möbel
# ------------------------------------------------------------

func _check_sites() -> void:
	for id in HIDEOUTS:
		var p := BerlinPOI.by_id(id)
		if p.is_empty():
			_fail("Versteck %s ohne POI" % id)
			return
		var pos: Vector3 = p["pos"]
		var size: Vector3 = p["size"]
		if WaterLib.is_water(Vector2(pos.x, pos.z)):
			_fail("%s steht im Wasser" % id)
			return
		for lm in BerlinMap.LANDMARKS:
			if pos.distance_to(Vector3(lm[0], 0, lm[1])) < 40.0:
				_fail("%s überlappt Landmarke %s" % [id, str(lm[4])])
				return
		for q in BerlinPOI.CATALOG:
			if str(q["id"]) != id and pos.distance_to(q["pos"]) < 25.0:
				_fail("%s zu nah an %s" % [id, str(q["id"])])
				return
		var gp := pos + Vector3(size.x * 0.5 + 3.0, 0.0, 2.0)
		if WaterLib.is_water(Vector2(gp.x, gp.z)):
			_fail("Stellplatz von %s liegt im Wasser" % id)
			return
	_ok("Lagen OK (4 Verstecke: Land, ≥ 25 m zu POIs, ≥ 40 m zu Landmarken, Stellplatz an Land)")
	_mark("sites")


func _check_furniture() -> void:
	var total := 0
	for pp in PropertyLib.CATALOG:
		var id := str(pp["id"])
		var poi := BerlinPOI.by_id(id)
		if poi.is_empty():
			_fail("%s ohne POI-Geometrie" % id)
			return
		var size: Vector3 = poi["size"]
		var hx := size.x * 0.5 - 0.3
		var hz := size.z * 0.5 - 0.3
		var L := SafehouseLib.layout(poi)
		var spots: Array = [L["bed"], L["locker"], L["stash"], L["tv"], L["wardrobe"]]
		var n := 0
		for f in SafehouseLib.furniture(poi):
			var model := str(f[0])
			var at: Vector3 = f[2]
			if SkinLib.get_furniture_skin(model, float(f[1])).is_empty():
				_fail("%s: Möbel-Modell %s fehlt" % [id, model])
				return
			# 1 mm Toleranz: Vector3 hält float32, hx/hz rechnen in double.
			if absf(at.x) > hx + 0.001 or absf(at.z) > hz + 0.001:
				_fail("%s: %s steckt in der Wand (%.1f, %.1f)" % [id, model, at.x, at.z])
				return
			if absf(at.x) < 1.4 and at.z < -hz + 1.7:
				_fail("%s: %s steht im Türkorridor" % [id, model])
				return
			if model != "fb_pillow_A":
				for s in spots:
					var sv: Vector3 = s
					if Vector2(at.x - sv.x, at.z - sv.z).length() < 0.9:
						_fail("%s: %s überdeckt einen Spot (%.1f, %.1f)" % [id, model, at.x, at.z])
						return
			n += 1
		total += n
	if total < 70:
		_fail("Nur %d Möbelstücke in allen Immobilien" % total)
		return
	_ok("Möbel OK (%d Stück in 12 Immobilien, alle Modelle laden, kein Wand-/Tür-/Spot-Konflikt)" % total)
	_mark("furniture")


# ------------------------------------------------------------
# Kauf, Interior, Streaming
# ------------------------------------------------------------

func _buy_hideouts() -> void:
	for id in HIDEOUTS:
		if not _props.buy(id):
			_fail("Kauf von %s fehlgeschlagen" % id)
			return


func _check_interior() -> void:
	var it := _props.get_interior()
	if it == null or _props.safehouse_id != BUDE:
		_fail("Bude ist nicht das möblierte Safehouse")
		return
	if it.get_model_count() < 6:
		_fail("Bude hat nur %d Möbel-Modelle" % it.get_model_count())
		return
	for kind in ["bed", "locker", "stash", "tv"]:
		if _find_spot(it, kind) == null:
			_fail("Bude ohne Spot %s" % kind)
			return
	if _find_spot(it, "wardrobe") != null:
		_fail("Bude hat ohne Spind einen Kleiderschrank")
		return
	if not _props.buy_upgrade(BUDE, "spind"):
		_fail("Spind nicht kaufbar")
		return
	it = _props.get_interior()
	if _find_spot(it, "wardrobe") == null:
		_fail("Spind erzeugt keinen Kleiderschrank")
		return
	var g := _props.stash_for(BUDE)
	if g.cols != 5 or g.rows != 4:
		_fail("Bude-Stash hat %d×%d statt 5×4 Zellen" % [g.cols, g.rows])
		return
	# Stadtvilla: Streaming nach Nähe (SafehouseLib.STREAM_IN).
	_player.global_position = _poi_pos(VILLA) + Vector3(0, 1.0, 0)
	_props._tick()
	var villa := _props.get_interior_for(VILLA)
	if villa == null or villa.get_model_count() < 20:
		_fail("Stadtvilla nicht/zu sparsam möbliert (%s)" % str(villa))
		return
	if _find_spot(villa, "stash") == null:
		_fail("Stadtvilla ohne Stash-Spot")
		return
	if _props.stash_for(VILLA).cols != 10 or _props.stash_for(VILLA).rows != 8:
		_fail("Villa-Stash nicht 10×8")
		return
	_ok("Interior OK (Bude 5×4-Stash, Spind → Kleiderschrank, Villa 10×8-Stash + %d Modelle)" % villa.get_model_count())
	_mark("interior")


func _check_streaming() -> void:
	_player.global_position = _poi_pos(VILLA) + Vector3(0, 1.0, 0)
	_props._tick()
	if _props.get_interior_for(VILLA) == null:
		_fail("Villa-Innenraum fehlt in der Nähe")
		return
	if _props.get_interior_for(GARAGE) != null or _props.get_interior_for(WOHNUNG) != null:
		_fail("Ferne Innenräume werden unnötig aufgebaut")
		return
	if _props.get_built_count() != 2:
		_fail("%d statt 2 Innenräume aktiv" % _props.get_built_count())
		return
	_player.global_position = TRACK
	_props._tick()
	if _props.get_interior_for(VILLA) != null or _props.get_built_count() != 1:
		_fail("Villa-Innenraum wird in der Ferne nicht abgebaut")
		return
	_ok("Streaming OK (nur Safehouse + Objekt in 60 m, Abbau ab 90 m)")
	_mark("streaming")


# ------------------------------------------------------------
# Stash + Kleiderschrank
# ------------------------------------------------------------

func _check_stash() -> void:
	var g := _props.stash_for(BUDE)
	if g.add("canned_food", 3) != 3:
		_fail("Stash nimmt Ware nicht an")
		return
	if not _props.open_stash(BUDE) or not _loot.is_menu_open():
		_fail("Stash-Menü öffnet nicht")
		return
	_loot._menu.close()
	if Game.travel_menu_active or _loot.is_menu_open():
		_fail("Stash-Menü schließt nicht sauber")
		return
	var data := _props.get_stash_data()
	_props.load_stash_data({})
	if _props.stash_for(BUDE).count_of("canned_food") != 0:
		_fail("Stash lässt sich nicht leeren")
		return
	_props.load_stash_data(data)
	if _props.stash_for(BUDE).count_of("canned_food") != 3:
		_fail("Stash-Roundtrip verliert Ware")
		return
	_ok("Stash OK (5×4-Raster, Menü, Roundtrip)")
	_mark("stash")


func _check_wardrobe() -> void:
	Game.clear_wanted()
	_clear_npcs()
	_civ = _spawn_npc(false, TRACK + Vector3(8, 0.1, 0))
	_heat.crime_heat(15.0, TRACK, "explosion")
	if not _heat.has_description():
		_fail("Zeuge legt keine Täterbeschreibung an")
		return
	var spot := _find_spot(_props.get_interior(), "wardrobe")
	if spot == null:
		_fail("Kein Kleiderschrank-Spot")
		return
	spot.on_interact(_player)
	if _heat.has_description():
		_fail("Kleiderschrank löscht die Täterbeschreibung nicht")
		return
	var cs := _player.get_clothing_system()
	if cs != null:
		cs.close_wardrobe()
	_ok("Kleiderschrank OK (Täterbeschreibung gelöscht)")
	_mark("wardrobe")


# ------------------------------------------------------------
# Abtauchen im Versteck
# ------------------------------------------------------------

func _hideout_setup() -> void:
	Game.wanted_heat = 45.0
	Game.wanted_level = 2
	_player.global_position = _poi_pos(BUDE) + Vector3(0, 1.0, 0)
	_heat.force_tick(6.0)


func _check_hideout() -> void:
	if not Game.heat_hidden or Game.heat_hide_factor != 2.0:
		_fail("Bude ist kein Versteck (hidden=%s, Faktor %.1f)" % [str(Game.heat_hidden), Game.heat_hide_factor])
		return
	# Der echte Game-_process läuft zwischen den Frames weiter — Heat frisch setzen.
	Game.wanted_heat = 45.0
	Game.wanted_level = 2
	Game._process(1.0)
	var drop := 45.0 - Game.wanted_heat
	if absf(drop - PoliceLib.decay_rate(2) * 2.0) > 0.01:
		_fail("Versteck baut nicht ×2 ab (%.3f statt %.3f)" % [drop, PoliceLib.decay_rate(2) * 2.0])
		return
	_player.global_position = _poi_pos(VILLA) + Vector3(0, 1.0, 0)
	_heat.force_tick(6.0)
	if Game.heat_hide_factor != 4.0:
		_fail("Stadtvilla taucht nicht mit ×4 ab")
		return
	_player.global_position = TRACK
	_heat.force_tick(6.0)
	if Game.heat_hidden or Game.heat_hide_factor != 1.0:
		_fail("Außerhalb der Verstecke gilt kein Abtauch-Faktor")
		return
	Game.clear_wanted()
	_ok("Abtauchen OK (Bude ×2, Villa ×4, draußen ×1)")
	_mark("hideout")


# ------------------------------------------------------------
# Verkauf
# ------------------------------------------------------------

func _check_sell() -> void:
	var bags := _loot.get_bag_count()
	if not _props.sell(BUDE):
		_fail("Verkauf der Bude fehlgeschlagen")
		return
	if _props.get_interior_for(BUDE) != null:
		_fail("Verkauf räumt den Innenraum nicht ab")
		return
	if _loot.get_bag_count() != bags + 1:
		_fail("Gelagerte Beute fällt beim Verkauf nicht als Beutel ab (%d → %d)" % [bags, _loot.get_bag_count()])
		return
	if _props.get_interior() == null:
		_fail("Nach dem Verkauf ist kein Safehouse mehr möbliert")
		return
	_ok("Verkauf OK (Innenraum weg, Stash-Beute als Beutel vor der Tür, Safehouse wechselt)")
	_mark("sell")


# ------------------------------------------------------------
# Sichtlinie → letzte bekannte Position
# ------------------------------------------------------------

func _sight_setup() -> void:
	Game.clear_wanted()
	_clear_npcs()
	_player.global_position = TRACK
	_cop = _spawn_npc(true, TRACK + Vector3(0, 0.1, 15), TRACK)
	Game.raise_heat_to(45.0)
	_heat.force_tick(0.25)


func _check_sight() -> void:
	if not _heat.seen or not Game.heat_seen:
		_fail("Cop mit Sichtlinie sieht den Spieler nicht")
		return
	if not _heat.lkp_valid or _heat.lkp.distance_to(_player.global_position) > 0.5:
		_fail("Letzte bekannte Position nicht gesetzt")
		return
	_cop.rotation.y += PI
	_heat.force_tick(0.25)
	if _heat.seen or Game.heat_seen:
		_fail("Cop sieht den Spieler auch abgewandt")
		return
	if not _heat.lkp_valid:
		_fail("Letzte bekannte Position geht ohne Sicht verloren")
		return
	if Game.heat_lkp_node == null or not is_instance_valid(Game.heat_lkp_node):
		_fail("Kein Ziel-Knoten für die Cops")
		return
	_ok("Sichtlinie OK (gesehen → lkp, abgewandt → kein Kontakt, lkp bleibt)")
	_mark("sight")


func _check_decay() -> void:
	Game.wanted_heat = 45.0
	Game.wanted_level = 2
	Game.heat_seen = false
	Game._process(1.0)
	var free_drop := 45.0 - Game.wanted_heat
	Game.wanted_heat = 45.0
	Game.wanted_level = 2
	Game.heat_seen = true
	Game._process(1.0)
	var seen_drop := 45.0 - Game.wanted_heat
	if free_drop <= 0.0 or absf(seen_drop) > 0.0001:
		_fail("Decay-Stopp bei Sicht falsch (frei %.3f, gesehen %.3f)" % [free_drop, seen_drop])
		return
	Game.wanted_heat = 25.0
	Game.wanted_level = 1
	Game._process(1.0)
	if 25.0 - Game.wanted_heat <= 0.0:
		_fail("Bei 1★ stoppt die Sicht den Abbau")
		return
	Game.heat_seen = false
	Game.clear_wanted()
	_ok("Decay OK (2★ + Sicht = Stopp, 1★ baut weiter ab)")
	_mark("decay")


# ------------------------------------------------------------
# Zeugen + Wiedererkennung
# ------------------------------------------------------------

func _witness_setup() -> void:
	Game.clear_wanted()
	_clear_npcs()
	_player.global_position = TRACK


func _check_witness() -> void:
	var h := _heat.crime_heat(15.0, TRACK, "explosion")
	if absf(h - 3.75) > 0.01 or _heat.has_description():
		_fail("Explosion ohne Zeugen falsch (%.2f, Beschreibung %s)" % [h, str(_heat.has_description())])
		return
	_civ = _spawn_npc(false, TRACK + Vector3(8, 0.1, 0))
	h = _heat.crime_heat(15.0, TRACK, "explosion")
	if absf(h - 7.5) > 0.01 or not _heat.has_description():
		_fail("Explosion mit 1 Zeugen falsch (%.2f)" % h)
		return
	_civ2 = _spawn_npc(false, TRACK + Vector3(-8, 0.1, 0))
	h = _heat.crime_heat(15.0, TRACK, "explosion")
	if absf(h - 15.0) > 0.01:
		_fail("Explosion mit 2 Zeugen falsch (%.2f)" % h)
		return
	h = _heat.crime_heat(25.0, TRACK, "kill")
	if absf(h - 25.0) > 0.01:
		_fail("Leichenfund darf nicht am Zeugen-Faktor hängen (%.2f)" % h)
		return
	if float(_heat.description.get("confidence", 0.0)) <= 0.0:
		_fail("Täterbeschreibung ohne Konfidenz")
		return
	_ok("Zeugen OK (×0,25 / ×0,5 / ×1,0, Kill bleibt 25, Beschreibung mit Konfidenz)")
	_mark("witness")


func _suspicion_setup() -> void:
	# Beschreibung liegt aus _check_witness an; Cop mit Sichtlinie, keine Fahndung.
	Game.clear_wanted()
	_heat.description = {"look": _player.get_clothing_system().look_signature(),
		"vehicle": "", "confidence": 1.0, "district": BerlinMap.district_name(TRACK),
		"heat": 30.0, "day": _heat._day()}
	_heat.suspicion = 0.0
	_cop = _spawn_npc(true, TRACK + Vector3(0, 0.1, 15), TRACK)


func _check_suspicion() -> void:
	for i in 4:
		_heat.force_tick(0.25)
	if Game.wanted_level != 0 or _heat.suspicion < 0.5:
		_fail("Verdacht baut nicht auf (%.2f, Wanted %d)" % [_heat.suspicion, Game.wanted_level])
		return
	for i in 4:
		_heat.force_tick(0.25)
	if Game.wanted_level < 1:
		_fail("Wiedererkennung löst keine Fahndung aus")
		return
	if Game.wanted_heat > HeatLib.RECOGNIZE_HEAT_CAP + 0.01:
		_fail("Wiedererkennung übersteigt das 3★-Limit (%.1f)" % Game.wanted_heat)
		return
	Game.clear_wanted()
	if _heat.has_description() or _heat.suspicion != 0.0:
		_fail("clear_wanted löscht Beschreibung/Verdacht nicht")
		return
	_ok("Wiedererkennung OK (gleicher Look → nach 1,5 s Fahndung, max 3★, clear_wanted räumt ab)")
	_mark("suspicion")


# ------------------------------------------------------------
# Persistenz
# ------------------------------------------------------------

func _check_save() -> void:
	_props.stash_for(GARAGE).add("bandage", 2)
	Game.save_game()
	var f := FileAccess.open(Game.SAVE_PATH, FileAccess.READ)
	if f == null:
		_fail("Save-Datei nicht lesbar")
		return
	var spb := StreamPeerBuffer.new()
	spb.data_array = f.get_buffer(f.get_length())
	f.close()
	var save: Dictionary = spb.get_var()
	if not save.has("phase74") or int(save.get("version", 0)) != Game.SAVE_VERSION:
		_fail("phase74 fehlt im Gesamt-Save oder SAVE_VERSION geändert")
		return
	var block: Dictionary = save["phase74"]
	if not (block.get("stash") is Dictionary) or not (block.get("heat") is Dictionary):
		_fail("phase74-Block unvollständig")
		return
	_props.load_stash_data({})
	Game.apply_phase74_save_data(block)
	if _props.stash_for(GARAGE).count_of("bandage") != 2:
		_fail("Stash übersteht den Save-Roundtrip nicht")
		return
	_ok("Persistenz OK (phase74-Block mit Stash + Fahndung, Roundtrip)")
	_mark("save")


# ------------------------------------------------------------
# Rausch: Verdachts-Modell (dose_taken) + HP-kritischer Herzschlag
# ------------------------------------------------------------

func _dose_setup() -> void:
	Game.clear_wanted()
	_clear_npcs()
	_player.global_position = TRACK
	_player.health = 100.0
	_ix.reset()
	_civ = _spawn_npc(false, TRACK + Vector3(8, 0.1, 0))


func _check_dose() -> void:
	_ix.buy_and_take("alk_bier")
	if _heat.has_description() or _heat.suspicion != 0.0:
		_fail("Legale Dosis macht auffällig")
		return
	_ix.reset()
	_ix.add_stock("speed", 1)
	if _ix.take_next() != "speed" or not _heat.has_description() or _heat.suspicion < 0.2:
		_fail("Illegale Dosis vor Zeugen erzeugt keine Beschreibung/Verdacht")
		return
	_cop = _spawn_npc(true, TRACK + Vector3(-8, 0.1, 0))
	var before := Game.wanted_heat
	_ix.add_stock("speed", 1)
	_ix.take_next()
	if Game.wanted_heat < before + 5.0:
		_fail("Illegale Dosis vor einem Cop ist keine Straftat (%.1f → %.1f)" % [before, Game.wanted_heat])
		return
	_ix.reset()
	Game.clear_wanted()
	_ok("Rausch-Verdacht OK (retail dose still, Zeugen → Beschreibung + Verdacht, Cop → Straftat)")
	_mark("dose")


func _pulse_setup() -> void:
	_ix.reset()
	_player.health = 15.0


func _check_pulse() -> void:
	var snd := get_node_or_null("/root/Sound")
	if snd == null:
		_fail("Sound-Autoload fehlt")
		return
	var hb := int((snd.call("get_play_counts") as Dictionary).get("heartbeat", 0))
	_ix.force_tick(1.0)
	if int((snd.call("get_play_counts") as Dictionary).get("heartbeat", 0)) != hb + 1:
		_fail("Kein Herzschlag bei HP 15")
		return
	_player.health = 100.0
	_ix.force_tick(1.0)
	if int((snd.call("get_play_counts") as Dictionary).get("heartbeat", 0)) != hb + 1:
		_fail("Herzschlag bei voller HP")
		return
	_ok("HP-kritischer Herzschlag OK (HP 15 pulsiert, HP 100 still)")
	_mark("pulse")


func _finish() -> void:
	var missing: Array[String] = []
	for id in CHECKS:
		if not _done.has(id):
			missing.append(id)
	if not missing.is_empty():
		_fail("Checks nicht abgeschlossen (Laufzeitfehler?): %s" % ", ".join(missing))
	_clear_npcs()
	if _failures.is_empty():
		print("[P74] PASS — alle Checks grün (Regeln, Katalog, Lagen, Möbel, Interior, Streaming, Stash, Kleiderschrank, Abtauchen, Verkauf, Sicht, Decay, Zeugen, Wiedererkennung, Rausch-Verdacht, Herzschlag, Save)")
		get_tree().quit(0)
	else:
		print("[P74] FAIL — %d Fehler" % _failures.size())
		get_tree().quit(1)
