extends Node
## ============================================================
## Phase-71-Headless-Test: Fraktionen & Kiez-Ruf — Stammdaten,
## Rufstufen, Spillover, Bezirks-Präsenz, Kontroll-Vektor, Reaktionen
## der Fraktions-NPCs (Pöbeln/Angriff/Hilfe), Provokation, Look-
## Resonanz, Preis-Faktoren, Fraktions-Aufträge, KiezFon, Pool-Cap,
## Persistenz.
## Start: godot --headless --path . res://tests/phase71_test.tscn
## ============================================================

var _frames: int = 0
var _world: Node = null
var _player: PlayerController = null
var _fs: FactionSystem = null
var _cs: ClothingSystem = null
var _pool: NpcPool = null
var _poi: POIService = null
var _dn: DayNight = null
var _phone: KiezPhone = null
var _failures: Array[String] = []
var _events: Array = []
var _done: Dictionary = {}
## Jeder Check muss sich am Ende markieren — ein Laufzeitfehler bricht die
## Funktion vorher ab und würde sonst unbemerkt als "grün" durchgehen.
const CHECKS: Array[String] = [
	"setup", "tiers", "spillover", "presence", "control", "reactions", "factors",
	"system", "look", "npc", "provocation", "missions", "prices", "phone", "save", "pool",
]

const TRACK := Vector3(220, 1.0, 0)
# Reaktionen (FactionLib.Reaction) als normale Vars: enum-Werte anderer
# Klassen sind zur Laufzeit garantiert aufgelöst.
var R_ANGRIFF := FactionLib.Reaction.ANGRIFF
var R_POEBELN := FactionLib.Reaction.POEBELN
var R_HELFEN := FactionLib.Reaction.HELFEN
var R_IGNOR := FactionLib.Reaction.IGNORIEREN


func _ready() -> void:
	print("[P71] Lade Open World …")
	_world = load("res://scenes/world/world.tscn").instantiate()
	add_child(_world)


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P71] FAIL: ", msg)


func _ok(msg: String) -> void:
	print("[P71] ", msg)


func _mark(id: String) -> void:
	_done[id] = true


func _process(_delta: float) -> void:
	_frames += 1
	match _frames:
		20: _setup()
		30: _check_tiers()
		40: _check_spillover()
		50: _check_presence()
		60: _check_control()
		70: _check_reactions()
		80: _check_factors()
		90: _check_system()
		100: _check_look_resonance()
		110: _check_npc_reaction()
		120: _check_provocation()
		130: _check_missions()
		140: _check_poi_prices()
		150: _check_phone()
		160: _check_save()
		170: _check_pool()
		180: _finish()


func _setup() -> void:
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	_fs = get_tree().get_first_node_in_group("faction_system") as FactionSystem
	_cs = get_tree().get_first_node_in_group("clothing_system") as ClothingSystem
	_pool = get_tree().get_first_node_in_group("npc_pool") as NpcPool
	_poi = get_tree().get_first_node_in_group("poi_service") as POIService
	_dn = get_tree().get_first_node_in_group("day_night") as DayNight
	_phone = get_tree().get_first_node_in_group("kiez_phone") as KiezPhone
	if _player == null or _fs == null or _cs == null or _pool == null or _poi == null or _dn == null or _phone == null:
		_fail("Spieler/FactionSystem/ClothingSystem/NpcPool/POIService/DayNight/KiezFon fehlen")
		return
	_pool.set_process(false)   # Pool-Verwaltung nur gezielt (force_manage)
	# Hintergrund-NPCs des Pools stilllegen: keine Fraktions-Rolle, keine Physik
	# (sonst wandern sie in Reichweite und lösen Reaktionen aus).
	for npc in _pool._active:
		npc.set_faction("", "")
		npc.set_physics_process(false)
	_reset_factions()
	_fs.rep_changed.connect(_on_rep_changed)
	Game.money = 100000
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
	_ok("Spieler + FactionSystem bereit (Pool-Verwaltung angehalten)")
	_mark("setup")


func _on_rep_changed(id: String, rep: float, delta: float, reason: String) -> void:
	_events.append([id, rep, delta, reason])


func _reset_factions() -> void:
	_fs.rep = FactionLib.default_rep()
	_fs.control = FactionLib.default_control()
	_events.clear()


func _near(x: float) -> bool:
	return absf(x) < 0.0001


# ------------------------------------------------------------
# Lib
# ------------------------------------------------------------

func _check_tiers() -> void:
	var cases := [
		[-100.0, FactionLib.Tier.FEIND], [-60.0, FactionLib.Tier.FEIND],
		[-59.9, FactionLib.Tier.UNERWUENSCHT], [-20.0, FactionLib.Tier.UNERWUENSCHT],
		[-19.9, FactionLib.Tier.NEUTRAL], [0.0, FactionLib.Tier.NEUTRAL], [19.9, FactionLib.Tier.NEUTRAL],
		[20.0, FactionLib.Tier.AKZEPTIERT], [59.9, FactionLib.Tier.AKZEPTIERT],
		[60.0, FactionLib.Tier.VERBUENDET], [100.0, FactionLib.Tier.VERBUENDET],
	]
	for c in cases:
		if FactionLib.tier(float(c[0])) != int(c[1]):
			_fail("Rufstufe bei %.1f falsch (%d statt %d)" % [float(c[0]), FactionLib.tier(float(c[0])), int(c[1])])
			return
	if FactionLib.clamp_rep(-150.0) != -100.0 or FactionLib.clamp_rep(150.0) != 100.0:
		_fail("Ruf-Klemmung falsch")
		return
	if FactionLib.tier_name(-70.0) != "Todfeind" or FactionLib.tier_name(70.0) != "Verbündet" \
			or FactionLib.tier_name(0.0) != "Neutral":
		_fail("Stufen-Namen falsch")
		return
	if FactionLib.IDS.size() != 3 or FactionLib.name_of("links") != "Linksautonome" \
			or FactionLib.short_of("klan") != "KLAN" or FactionLib.style_of("neo") != "neo" \
			or FactionLib.arch_rival("links") != "neo" or FactionLib.arch_rival("neo") != "links" \
			or FactionLib.arch_rival("klan") != "":
		_fail("Stammdaten falsch (Namen/Kürzel/Stil/Erzrivale)")
		return
	_ok("Rufstufen OK (Feind ≤ −60, unerwünscht ≤ −20, akzeptiert ≥ 20, verbündet ≥ 60)")
	_mark("tiers")


func _check_spillover() -> void:
	var d := FactionLib.apply_change(FactionLib.default_rep(), "links", -30.0)
	if not _near(float(d["links"]) + 30.0) or not _near(float(d["neo"]) - 15.0) or not _near(float(d["klan"]) - 3.0):
		_fail("Spillover falsch (links −30 / neo +15 / klan +3): %s" % str(d))
		return
	d = FactionLib.apply_change(FactionLib.default_rep(), "links", 18.0)
	if not _near(float(d["links"]) - 18.0) or not _near(float(d["neo"]) + 9.0) or not _near(float(d["klan"]) + 1.8):
		_fail("Spillover bei +18 falsch: %s" % str(d))
		return
	# Klemmung: bereits am Rand -> kein Überlauf
	d = FactionLib.apply_change({"neo": 100.0, "links": 100.0, "klan": 100.0}, "links", -30.0)
	if not _near(float(d["links"]) + 30.0) or not _near(float(d["neo"])) or not _near(float(d["klan"])):
		_fail("Spillover am Rand falsch: %s" % str(d))
		return
	d = FactionLib.apply_change({"neo": -95.0, "links": 0.0, "klan": 0.0}, "links", -30.0)
	if not _near(float(d["neo"]) - 15.0):
		_fail("Spillover-Klemmung falsch: %s" % str(d))
		return
	# SPILL_CAP: −200 → eigener Ruf −100, Spillover max +60
	d = FactionLib.apply_change(FactionLib.default_rep(), "links", -200.0)
	if not _near(float(d["links"]) + 100.0) or not _near(float(d["neo"]) - 60.0) or not _near(float(d["klan"]) - 20.0):
		_fail("SPILL_CAP greift nicht: %s" % str(d))
		return
	d = FactionLib.apply_change(FactionLib.default_rep(), "gibtsnicht", 10.0)
	if not _near(float(d["links"])) or not _near(float(d["neo"])) or not _near(float(d["klan"])):
		_fail("Unbekannte Fraktion ändert Ruf")
		return
	_ok("Spillover OK (×RIVALRY×0,5, geklemmt, Cap 60, unbekannte Fraktion ohne Wirkung)")
	_mark("spillover")


func _check_presence() -> void:
	if FactionLib.presence("Kreuzberg", "links") != 0.55 or FactionLib.presence("Kreuzberg", "neo") != 0.0 \
			or FactionLib.presence("Stadtrand", "neo") != 0.0 or FactionLib.PRESENCE.size() != 13:
		_fail("Präsenz-Tabelle falsch")
		return
	var kr := FactionLib.factions_in("Kreuzberg")
	var nk := FactionLib.factions_in("Neukölln")
	if kr.size() != 1 or kr[0] != "links" or nk.size() != 2 or nk[0] != "links" or nk[1] != "klan" \
			or not FactionLib.factions_in("Charlottenburg").is_empty():
		_fail("factions_in falsch (Kreuzberg links / Neukölln links+klan / Charlottenburg neutral)")
		return
	if FactionLib.dominant("Kreuzberg") != "links" or FactionLib.dominant("Neukölln") != "klan" \
			or FactionLib.dominant("Marzahn") != "neo" or FactionLib.dominant("Mitte") != "" \
			or FactionLib.dominant("Charlottenburg") != "":
		_fail("dominant falsch (Kreuzberg links / Neukölln klan / Marzahn neo / Mitte neutral)")
		return
	_ok("Präsenz OK (13 Bezirke, ≥ 0,2 = eigener Kiez, dominant ab 0,3)")
	_mark("presence")


func _check_control() -> void:
	var c := FactionLib.default_control()
	if float(c["Kreuzberg"]["links"]) != 0.55:
		_fail("Kontroll-Startwert ≠ Präsenz")
		return
	FactionLib.shift_control(c, "Kreuzberg", "links", 0.03)
	if not _near(float(c["Kreuzberg"]["links"]) - 0.58):
		_fail("Kontroll-Verschiebung +0,03 falsch (%.4f)" % float(c["Kreuzberg"]["links"]))
		return
	FactionLib.shift_control(c, "Kreuzberg", "links", 1.0)
	FactionLib.shift_control(c, "Kreuzberg", "neo", 0.05)
	FactionLib.shift_control(c, "Charlottenburg", "klan", 0.05)
	if float(c["Kreuzberg"]["links"]) != 1.0 or not _near(float(c["Kreuzberg"]["neo"]) - 0.05) \
			or not _near(float(c["Charlottenburg"]["klan"]) - 0.05):
		_fail("Kontroll-Klemmung / neue Bezirkszeile falsch")
		return
	# System
	_fs.shift_control("Marzahn", "neo", -0.2)
	if not _near(_fs.live_presence("Marzahn", "neo") - 0.30) or _fs.dominant("Marzahn") != "neo":
		_fail("FactionSystem-Kontrolle falsch (%.3f)" % _fs.live_presence("Marzahn", "neo"))
		return
	_fs.shift_control("Marzahn", "neo", -0.15)
	if _fs.dominant("Marzahn") != "" or FactionLib.presence("Marzahn", "neo") != 0.50:
		_fail("Kontrolle unter 0,3 -> nicht mehr dominant / Grundtabelle verändert")
		return
	_fs.control = FactionLib.default_control()
	_ok("Kontrolle OK (Start = Präsenz, ±0,03…0,05, geklemmt 0..1, dominant ab 0,3)")
	_mark("control")


func _check_reactions() -> void:
	var cases := [
		# rep, own_kiez, night, look, provoked, expected
		[-80.0, true, true, "zivil", false, R_ANGRIFF],    # Todfeind nachts im Kiez
		[-80.0, true, false, "zivil", false, R_POEBELN],    # tags nur Pöbelei
		[-80.0, true, false, "neo", false, R_ANGRIFF],      # Erzrivalen-Stil reizt sofort
		[-80.0, true, false, "links", false, R_POEBELN],    # eigener Stil besänftigt nicht (Todfeind)
		[-80.0, false, true, "zivil", false, R_IGNOR],      # fremder Kiez
		[-30.0, true, false, "zivil", false, R_POEBELN],    # unerwünscht pöbelt
		[-30.0, true, false, "links", false, R_IGNOR],      # eigener Stil besänftigt
		[-30.0, false, false, "zivil", false, R_IGNOR],
		[0.0, true, false, "zivil", false, R_IGNOR],
		[30.0, true, false, "zivil", false, R_IGNOR],
		[70.0, true, false, "zivil", false, R_HELFEN],
		[0.0, true, false, "zivil", true, R_ANGRIFF],       # Provokation
		[-30.0, false, false, "zivil", true, R_ANGRIFF],
		[70.0, true, false, "zivil", true, R_IGNOR],        # Verbündete greifen nicht an
	]
	for c in cases:
		var got := FactionLib.reaction(float(c[0]), bool(c[1]), bool(c[2]), str(c[3]),
			"links", "neo", bool(c[4]))
		if got != int(c[5]):
			_fail("Reaktion falsch bei Ruf %.0f / Kiez %s / nachts %s / Look %s / provoziert %s (erwartet %d, bekam %d)"
				% [float(c[0]), str(c[1]), str(c[2]), str(c[3]), str(c[4]), int(c[5]), got])
			return
	_ok("Reaktionen OK (Todfeind nachts/Rivalen-Stil → Angriff, unerwünscht → Pöbelei, verbündet → Hilfe)")
	_mark("reactions")


func _check_factors() -> void:
	if FactionLib.shop_factor(-80.0) != 1.5 or FactionLib.shop_factor(-30.0) != 1.3 \
			or FactionLib.shop_factor(0.0) != 1.0 or FactionLib.shop_factor(30.0) != 0.9 \
			or FactionLib.shop_factor(70.0) != 0.8:
		_fail("Laden-Preisfaktoren falsch (1,5 / 1,3 / 1,0 / 0,9 / 0,8)")
		return
	if FactionLib.service_factor(-80.0) != 0.0 or FactionLib.service_factor(-30.0) != 0.0 \
			or FactionLib.service_factor(0.0) != 1.0 or FactionLib.service_factor(70.0) != 0.8:
		_fail("Leistungs-Faktoren falsch (Feind/unerwünscht gesperrt)")
		return
	if FactionLib.fence_cut(-80.0) != 1.0 or FactionLib.fence_cut(0.0) != 0.30 \
			or FactionLib.fence_cut(30.0) != 0.25 or FactionLib.fence_cut(70.0) != 0.18:
		_fail("Hehler-Schnitt-Tabelle falsch")
		return
	if float(FactionLib.DELTA["injured"]) != -12.0 or float(FactionLib.DELTA["killed"]) != -30.0 \
			or float(FactionLib.DELTA["mission_done"]) != 18.0 or float(FactionLib.DELTA["mission_aborted"]) != -8.0 \
			or float(FactionLib.DELTA["look_own"]) != 1.0 or float(FactionLib.DELTA["look_rival"]) != -2.0 \
			or float(FactionLib.DELTA["make_amends"]) != 25.0 or FactionLib.MAKE_AMENDS_COST != 1500:
		_fail("Ruf-Änderungs-Tabelle falsch")
		return
	for kind in ["taunt", "greet", "warn", "join"]:
		for id in FactionLib.IDS:
			if FactionLib.line(kind, id, 0) == "":
				_fail("Sprechblasen-Text fehlt (%s/%s)" % [kind, id])
				return
	_ok("Faktoren OK (Laden 1,5/1,3/1,0/0,9/0,8 · Leistung gesperrt bei Feind · Hehler 30/25/18 %)")
	_mark("factors")


# ------------------------------------------------------------
# System
# ------------------------------------------------------------

func _check_system() -> void:
	if not _fs.is_in_group("faction_system") or _player.get_faction_system() != _fs:
		_fail("FactionSystem nicht in der Gruppe / nicht am Spieler")
		return
	_reset_factions()
	if _fs.get_rep("links") != 0.0 or _fs.get_tier("links") != FactionLib.Tier.NEUTRAL:
		_fail("Start-Ruf nicht neutral")
		return
	_fs.change("links", -12.0, "Test")
	if not _near(_fs.get_rep("links") + 12.0) or not _near(_fs.get_rep("neo") - 6.0) or not _near(_fs.get_rep("klan") - 1.2):
		_fail("change() falsch (links −12 / neo +6 / klan +1,2): %s" % str(_fs.rep))
		return
	if _events.size() != 3 or str(_events[0][0]) != "neo" or str(_events[1][3]) != "Test" \
			or not str(_events[2][3]).contains("Spillover"):
		_fail("rep_changed-Signal falsch (%d Ereignisse)" % _events.size())
		return
	_fs.change("links", -500.0, "Test")
	if _fs.get_rep("links") != -100.0 or not _near(_fs.get_rep("neo") - 66.0) or not _near(_fs.get_rep("klan") - 51.2):
		_fail("Klemmung im System falsch: %s" % str(_fs.rep))
		return
	var neo_before := _fs.get_rep("neo")
	_fs.change("klan", 5.0, "Test", false)
	if not _near(_fs.get_rep("klan") - 56.2) or not _near(_fs.get_rep("neo") - neo_before):
		_fail("change() ohne Spillover wirkt auf Rivalen")
		return
	_fs.change("gibtsnicht", 10.0, "Test")
	if not _near(_fs.get_rep("klan") - 56.2):
		_fail("Unbekannte Fraktion ändert den Ruf")
		return
	# Wiedergutmachung
	_reset_factions()
	_fs.rep["links"] = -70.0
	var money := Game.money
	if not _fs.can_make_amends("links") or not _fs.make_amends("links"):
		_fail("Wiedergutmachung bei −70 nicht möglich")
		return
	if not _near(_fs.get_rep("links") + 45.0) or Game.money != money - 1500 or not _near(_fs.get_rep("neo")):
		_fail("Wiedergutmachung falsch (%.1f / € %d)" % [_fs.get_rep("links"), Game.money])
		return
	_fs.rep["links"] = -20.0
	if not _fs.make_amends("links") or _fs.get_rep("links") != 0.0:
		_fail("Wiedergutmachung darf nie über Neutral führen (%.1f)" % _fs.get_rep("links"))
		return
	_fs.rep["links"] = 10.0
	if _fs.can_make_amends("links") or _fs.make_amends("links") or _fs.get_rep("links") != 10.0:
		_fail("Wiedergutmachung bei positivem Ruf möglich")
		return
	_fs.rep["neo"] = -80.0
	Game.money = 100
	if _fs.make_amends("neo") or _fs.get_rep("neo") != -80.0 or Game.money != 100:
		_fail("Wiedergutmachung ohne Geld möglich")
		return
	Game.money = money
	_reset_factions()
	_ok("System OK (change + Signal, Klemmung, kein Spillover bei Solo-Änderung, Wiedergutmachung € 1.500 bis Neutral)")
	_mark("system")


func _spawn_faction(fid: String, district: String, offset: Vector3) -> NpcAI:
	var n := _pool.spawn_npc(TRACK + offset, false, fid)
	n.set_faction(fid, district)
	n.global_position = TRACK + offset
	n.set_physics_process(false)   # Test steuert die 1-Hz-Reaktion selbst
	return n


func _zivil_look() -> void:
	_cs.buy("top_tshirt")
	_cs.equip("top_tshirt")
	_cs.equip("head_none")
	_cs.equip("acc_none")


func _business_look() -> void:
	for id in _cs.missing_for_set("business"):
		_cs.buy(id)
	_cs.equip_set("business")


func _check_look_resonance() -> void:
	_reset_factions()
	_cs.equip_set("kiez")
	if _cs.dominant_style() != "links":
		_fail("Kiez-Look ist nicht links dominiert")
		return
	var n := _spawn_faction("links", "Kreuzberg", Vector3(5, 0, 0))
	n._tick_faction()
	if not _near(_fs.get_rep("links") - 1.0):
		_fail("Eigener Stil im Kiez bringt keinen Ruf (+1): %.1f" % _fs.get_rep("links"))
		return
	n._tick_faction()
	if not _near(_fs.get_rep("links") - 1.0):
		_fail("Look-Resonanz zählt mehrfach pro Begegnung")
		return
	# Rivalen-Stil: Cargo + Bomber (neo) dominieren
	for id in ["bottom_cargo", "outer_bomber", "head_brille", "acc_bauch"]:
		_cs.buy(id)
		_cs.equip(id)
	if _cs.dominant_style() != "neo":
		_fail("Test-Look ist nicht neo dominiert (%s)" % _cs.dominant_style())
		return
	var n2 := _spawn_faction("links", "Kreuzberg", Vector3(-5, 0, 0))
	n2._tick_faction()
	if not _near(_fs.get_rep("links") + 1.0):
		_fail("Rivalen-Stil im Kiez kostet keinen Ruf (−2): %.1f" % _fs.get_rep("links"))
		return
	# fremder Kiez (Mitte: links 0,10) -> keine Resonanz
	var n3 := _spawn_faction("links", "Mitte", Vector3(0, 0, 6))
	n3._tick_faction()
	if not _near(_fs.get_rep("links") + 1.0):
		_fail("Look-Resonanz außerhalb des eigenen Kiez")
		return
	_cs.equip_set("kiez")
	_reset_factions()
	_ok("Look-Resonanz OK (eigener Stil +1, Rivalen-Stil −2, nur im eigenen Kiez, einmal je Begegnung)")
	_mark("look")


## Sprechblase sichtbar? Seit Phase 87 zeigt der VoiceManager die Blase
## (3D-Blase am Sprecher); ohne VoiceManager/außer Hörweite die Label3D-Blase
## des NPC selbst.
func _has_bubble(n: NpcAI) -> bool:
	if n._bubble != null and n._bubble.visible:
		return true
	var vm := get_node_or_null("/root/VoiceManager")
	if vm != null and vm.has_method("get_bubble_controller"):
		return str(vm.get_bubble_controller().bubble_text_for(n)) != ""
	return false


func _check_npc_reaction() -> void:
	_reset_factions()
	Game.clear_wanted()
	_dn.set_hour(12.0)
	_zivil_look()
	var n := _spawn_faction("links", "Kreuzberg", Vector3(5, 0, 0))
	n._tick_faction()
	if n.get_state() != NpcAI.State.ALLTAG:
		_fail("Neutraler Fraktions-NPC reagiert auf den Spieler")
		return
	# Unerwünscht: Pöbelei (Sprechblase), kein Angriff
	_fs.rep["links"] = -30.0
	n._tick_faction()
	if n.get_state() != NpcAI.State.ALLTAG or not _has_bubble(n):
		_fail("Unerwünscht: keine Pöbelei (state=%d, Blase=%s)" % [n.get_state(), str(_has_bubble(n))])
		return
	# Todfeind tags: Pöbelei; nachts: Angriff
	_fs.rep["links"] = -80.0
	n._tick_faction()
	if n.get_state() != NpcAI.State.ALLTAG:
		_fail("Todfeind greift tagsüber ohne Provokation an")
		return
	_dn.set_hour(23.0)
	n._tick_faction()
	if n.get_state() != NpcAI.State.ANGRIFF:
		_fail("Todfeind greift nachts im Kiez nicht an")
		return
	# Morgens wieder ruhig (De-Eskalation)
	_dn.set_hour(8.0)
	n._tick_faction()
	if n.get_state() != NpcAI.State.ALLTAG:
		_fail("Fraktions-NPC deeskaliert nicht nach der Nacht")
		return
	# Verbündet: schließt sich an, greift Polizei ab 2★ an
	_reset_factions()
	_fs.rep["links"] = 70.0
	var ally := _spawn_faction("links", "Kreuzberg", Vector3(4, 0, 0))
	ally._tick_faction()
	if not ally.is_ally() or ally.get_state() != NpcAI.State.FOLLOW:
		_fail("Verbündeter schließt sich nicht an")
		return
	Game.wanted_level = 2
	var cop := _pool.spawn_npc(TRACK + Vector3(9, 0, 0), true)
	cop.set_physics_process(false)
	ally._tick_faction()
	if ally.get_state() != NpcAI.State.ANGRIFF or ally.gang_target != cop:
		_fail("Verbündeter greift die Polizei bei 2★ nicht an")
		return
	Game.wanted_level = 0
	ally._tick_faction()
	if ally.get_state() != NpcAI.State.FOLLOW or ally.gang_target != null:
		_fail("Verbündeter kehrt nicht in die Formation zurück")
		return
	_dn.set_hour(12.0)
	_cs.equip_set("kiez")
	_reset_factions()
	_ok("NPC-Reaktion OK (neutral ignoriert, unerwünscht pöbelt, Todfeind nachts Angriff, verbündet hilft)")
	_mark("npc")


func _check_provocation() -> void:
	_reset_factions()
	Game.clear_wanted()
	_dn.set_hour(12.0)
	_zivil_look()
	var n := _spawn_faction("klan", "Neukölln", Vector3(5, 0, 0))
	var pos := n.global_position + Vector3(0, 1.2, 0)
	var dir := Vector3(0, 0, 1)
	# Schaden ohne Spieler-Beteiligung (Polizei/Gang) -> kein Ruf, keine Provokation
	NpcDummy.attacker_is_player = false
	n.apply_damage(10.0, pos, dir, "bullet", false)
	if n.provoked or not _near(_fs.get_rep("klan")):
		_fail("NPC-Schaden ohne Spieler ändert den Kiez-Ruf")
		return
	# Spielerschaden -> verletzt (−12), provoziert
	NpcDummy.attacker_is_player = true
	n.apply_damage(10.0, pos, dir, "bullet", false)
	NpcDummy.attacker_is_player = false
	if not n.provoked or not _near(_fs.get_rep("klan") + 12.0) or not _near(_fs.get_rep("neo") - 3.0) \
			or not _near(_fs.get_rep("links") - 1.2):
		_fail("Spielertreffer ändert den Ruf nicht korrekt (klan %.1f / neo %.1f / links %.1f)"
			% [_fs.get_rep("klan"), _fs.get_rep("neo"), _fs.get_rep("links")])
		return
	n._tick_faction()
	if n.get_state() != NpcAI.State.ANGRIFF:
		_fail("Provozierter Fraktions-NPC greift nicht an")
		return
	# Tritt des Spielers
	var n2 := _spawn_faction("klan", "Neukölln", Vector3(-5, 0, 0))
	n2.on_kicked(n2.global_position + Vector3(0, 0, 1))
	if not n2.provoked or not _near(_fs.get_rep("klan") + 24.0):
		_fail("Tritt des Spielers zählt nicht als Provokation (%.1f)" % _fs.get_rep("klan"))
		return
	# Tötung durch den Spieler -> −30
	var before := _fs.get_rep("klan")
	NpcDummy.attacker_is_player = true
	n2.apply_damage(500.0, n2.global_position + Vector3(0, 1.2, 0), dir, "bullet", false)
	NpcDummy.attacker_is_player = false
	if not n2.is_dead() or not _near(_fs.get_rep("klan") - (before - 30.0)):
		_fail("Tötung durch den Spieler kostet nicht −30 (%.1f → %.1f)" % [before, _fs.get_rep("klan")])
		return
	Game.clear_wanted()
	_cs.equip_set("kiez")
	_reset_factions()
	_ok("Provokation OK (nur Spielerschaden zählt: −12 verletzt, −30 getötet, Angriff; NPC-Schaden neutral)")
	_mark("provocation")


# ------------------------------------------------------------
# Integration
# ------------------------------------------------------------

func _check_missions() -> void:
	var ms := get_node_or_null("/root/Missions") as MissionSystem
	if ms == null:
		_fail("Missions-Autoload fehlt")
		return
	if ms.get_active_id() != "":
		ms.abort_mission()   # geladener Spielstand könnte einen Auftrag mitbringen
	_reset_factions()
	if MissionCatalog.CATALOG.size() != 10 or ms.get_available_catalog().size() != 6:
		_fail("Auftrags-Katalog falsch (%d gesamt, %d verfügbar)" % [MissionCatalog.CATALOG.size(), ms.get_available_catalog().size()])
		return
	ms.accept_mission("links_flugblaetter")
	if ms.get_active_id() != "":
		_fail("Gesperrter Fraktions-Auftrag lässt sich annehmen")
		return
	_fs.rep["links"] = 25.0
	if ms.get_available_catalog().size() != 7:
		_fail("Fraktions-Auftrag erscheint nicht ab Ruf 20")
		return
	ms.accept_mission("links_flugblaetter")
	if ms.get_active_id() != "links_flugblaetter":
		_fail("Freigeschalteter Fraktions-Auftrag nicht annehmbar")
		return
	var money := Game.money
	ms._complete_mission()
	if not _near(_fs.get_rep("links") - 43.0) or not _near(_fs.get_rep("neo") + 9.0) or not _near(_fs.get_rep("klan") + 1.8) \
			or Game.money != money + 300:
		_fail("Auftrags-Abschluss ändert den Ruf falsch (links %.1f / neo %.1f)" % [_fs.get_rep("links"), _fs.get_rep("neo")])
		return
	ms.accept_mission("links_flugblaetter")
	ms.abort_mission()
	if ms.get_active_id() != "" or not _near(_fs.get_rep("links") - 35.0) or not _near(_fs.get_rep("neo") + 9.0):
		_fail("Auftrags-Abbruch kostet nicht −8 ohne Spillover (%.1f)" % _fs.get_rep("links"))
		return
	_reset_factions()
	_fs.rep["klan"] = 59.0
	if ms.get_available_catalog().size() != 7:
		_fail("Elite-Auftrag erscheint vor Ruf 60")
		return
	_fs.rep["klan"] = 60.0
	if ms.get_available_catalog().size() != 8:
		_fail("Elite-Auftrag erscheint nicht ab Ruf 60")
		return
	_reset_factions()
	_ok("Fraktions-Aufträge OK (10 gesamt, 6 neutral, ab +20/+60 verfügbar, +18 erfüllt, −8 Abbruch)")
	_mark("missions")


func _poi_button(prefix: String) -> Button:
	for ch in _poi._list.get_children():
		if ch is Button and (ch as Button).text.begins_with(prefix):
			return ch as Button
	return null


func _check_poi_prices() -> void:
	_reset_factions()
	_cs.equip_set("kiez")
	_poi.open_for("spaeti_kotti")   # Kreuzberg, links dominiert (0,55)
	if _poi_button("Verbandszeug — € 8") == null or _poi_button("Schmerzmittel — € 12") == null \
			or _poi_button("Sternburg Export (0,5 l) — € 2  (+10 HP)") == null:
		_fail("Grundpreise im Späti falsch (neutraler Ruf)")
		return
	var money := Game.money
	var before := int(Game.components.get("bandage", 0))
	_poi_button("Verbandszeug — € 8").pressed.emit()
	if Game.money != money - 8 or int(Game.components.get("bandage", 0)) != before + 1:
		_fail("Kauf zum Grundpreis fehlgeschlagen")
		return
	# Todfeind: ×1,5
	_fs.rep["links"] = -80.0
	_poi._rebuild()
	if _poi_button("Verbandszeug — € 12") == null or _poi_button("Schmerzmittel — € 18") == null:
		_fail("Todfeind-Preise (×1,5) falsch")
		return
	# Verbündet: ×0,8
	_fs.rep["links"] = 70.0
	_poi._rebuild()
	if _poi_button("Verbandszeug — € 6") == null or _poi_button("Schmerzmittel — € 10") == null:
		_fail("Verbündeten-Preise (×0,8) falsch")
		return
	# Business-Look: ×0,95 (12 → 11)
	_reset_factions()
	_business_look()
	_poi._rebuild()
	if _poi_button("Schmerzmittel — € 11") == null or _poi_button("Verbandszeug — € 8") == null:
		_fail("Business-Rabatt (×0,95) falsch")
		return
	# Neutraler Bezirk (Mitte: klan 0,20 < 0,3) -> Grundpreise trotz Feindschaft
	_cs.equip_set("kiez")
	_fs.rep["klan"] = -80.0
	_poi.open_for("spaeti_alex")
	if _poi_button("Verbandszeug — € 8") == null:
		_fail("Neutraler Bezirk übernimmt den Fraktions-Faktor")
		return
	_poi.close()
	_reset_factions()
	_ok("Preise OK (neutral Grundpreis, Todfeind ×1,5, Verbündet ×0,8, Business ×0,95, neutraler Bezirk ×1)")
	_mark("prices")


func _phone_texts() -> String:
	var texts: Array[String] = []
	for ch in _phone._list.get_children():
		if ch is Label:
			texts.append((ch as Label).text)
	return "\n".join(texts)


func _phone_button(prefix: String) -> Button:
	for ch in _phone._list.get_children():
		if ch is Button and (ch as Button).text.begins_with(prefix):
			return ch as Button
	return null


func _phone_button_count() -> int:
	var n := 0
	for ch in _phone._list.get_children():
		if ch is Button:
			n += 1
	return n


func _check_phone() -> void:
	_reset_factions()
	_phone.call("_set_tab", 3)
	var joined := _phone_texts()
	if not joined.contains("Kiez-Ruf") or not joined.contains("Linksautonome: +0 (Neutral)") \
			or not joined.contains("Neo-Nazis: +0 (Neutral)") \
			or not joined.contains("Arabischer Familienklan: +0 (Neutral)"):
		_fail("KiezFon zeigt den Kiez-Ruf nicht (%s)" % joined.left(160).replace("\n", " / ").replace("<", "["))
		return
	if _phone_button("Wiedergutmachung") != null:
		_fail("Wiedergutmachung bei neutralem Ruf angeboten")
		return
	_fs.rep["neo"] = -40.0
	_phone.call("_set_tab", 3)
	var b := _phone_button("Wiedergutmachung")
	var money := Game.money
	if b == null:
		_fail("Wiedergutmachung-Button fehlt bei −40")
		return
	b.pressed.emit()
	if not _near(_fs.get_rep("neo") + 15.0) or Game.money != money - 1500 or _phone_button("Wiedergutmachung") != null:
		_fail("Wiedergutmachung über das KiezFon falsch (%.1f)" % _fs.get_rep("neo"))
		return
	_phone.call("_set_tab", 1)
	if _phone_button_count() != 6:
		_fail("Auftrags-Tab zeigt bei neutralem Ruf %d statt 6 Aufträge" % _phone_button_count())
		return
	_fs.rep["links"] = 30.0
	_phone.call("_set_tab", 1)
	if _phone_button_count() != 7 or _phone_button("Flugblätter") == null \
			or not _phone_button("Flugblätter").text.contains("LIN"):
		_fail("Auftrags-Tab zeigt Fraktions-Aufträge nicht")
		return
	_phone.call("_set_tab", 0)
	_reset_factions()
	_ok("KiezFon OK (Ruf + Stufe je Fraktion, Wiedergutmachung, Aufträge erst ab Ruf)")
	_mark("phone")


func _check_save() -> void:
	_fs.rep = {"neo": 12.5, "links": -33.0, "klan": 70.0}
	_fs.shift_control("Kreuzberg", "links", 0.03)
	var d := Game.get_phase71_save_data()
	var block: Dictionary = d.get("factions", {})
	if block.is_empty() or not (block.get("rep", {}) is Dictionary):
		_fail("phase71-Save-Block fehlt")
		return
	_reset_factions()
	Game.apply_phase71_save_data(d)
	if not _near(_fs.get_rep("neo") - 12.5) or not _near(_fs.get_rep("links") + 33.0) \
			or not _near(_fs.get_rep("klan") - 70.0) or not _near(_fs.live_presence("Kreuzberg", "links") - 0.58):
		_fail("phase71-Load-Roundtrip fehlgeschlagen (%s)" % str(_fs.rep))
		return
	Game.apply_phase71_save_data({})
	if not _near(_fs.get_rep("klan") - 70.0):
		_fail("Leerer phase71-Block überschreibt den Zustand")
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
	if not save.has("phase71") or int(save.get("version", 0)) != Game.SAVE_VERSION:
		_fail("phase71 fehlt im Gesamt-Save oder SAVE_VERSION geändert")
		return
	_reset_factions()
	_ok("Persistenz OK (phase71-Roundtrip, alter Spielstand bleibt unberührt, SAVE_VERSION %d)" % Game.SAVE_VERSION)
	_mark("save")


func _check_pool() -> void:
	_reset_factions()
	Game.clear_wanted()
	if _pool._roll_faction(TRACK, NpcPool.MAX_FACTION) != "":
		_fail("Fraktions-Cap (4) wird nicht eingehalten")
		return
	# Mitte: nur klan hat Präsenz ≥ 0,2 (0,20)
	for i in 40:
		var f := _pool._roll_faction(TRACK, 0)
		if f != "" and f != "klan":
			_fail("Fraktions-Spawn im falschen Bezirk (%s in Mitte)" % f)
			return
	# Kreuzberg: links 0,55 (klan 0,15 < 0,2)
	var hits := 0
	for i in 40:
		var f2 := _pool._roll_faction(Vector3(-40, 1, 360), 0)
		if f2 == "links":
			hits += 1
		elif f2 != "":
			_fail("Fraktions-Spawn in Kreuzberg: %s" % f2)
			return
	if hits == 0:
		_fail("Fraktions-Spawn in Kreuzberg trifft nie (Präsenz 0,55)")
		return
	var n := _pool.spawn_npc(TRACK + Vector3(9, 0, 0), false, "klan")
	if not n.is_faction() or n.faction != "klan" or n.home_district != "Mitte" \
			or n._band == null or not n._band.visible:
		_fail("Fraktions-NPC ohne Rolle/Armband")
		return
	n.set_faction("", "")
	if n.is_faction() or n._band.visible:
		_fail("Zivilist behält die Fraktions-Rolle")
		return
	var c := _pool.spawn_npc(TRACK + Vector3(11, 0, 0), false)
	if c.is_faction():
		_fail("Zivil-Spawn ist plötzlich Fraktions-NPC")
		return
	# Cap im laufenden Betrieb: alle Test-NPCs sind jetzt Zivilisten, die
	# Verwaltung darf höchstens MAX_FACTION Fraktions-NPCs nachspawnen.
	for npc in _pool._active:
		npc.set_faction("", "")
	for i in 3:
		_pool.force_manage()
	if _pool.get_faction_count() > NpcPool.MAX_FACTION:
		_fail("Pool überschreitet das Fraktions-Cap (%d)" % _pool.get_faction_count())
		return
	_ok("Pool OK (Fraktions-Spawn nach Präsenz, Cap 4, Zivilisten bleiben Zivilisten, %d aktiv)"
		% _pool.get_faction_count())
	_mark("pool")


func _finish() -> void:
	var missing: Array[String] = []
	for id in CHECKS:
		if not _done.has(id):
			missing.append(id)
	if not missing.is_empty():
		_fail("Checks nicht abgeschlossen (Laufzeitfehler?): %s" % ", ".join(missing))
	if _failures.is_empty():
		print("[P71] PASS — alle Checks grün (Ruf, Spillover, Präsenz, Reaktionen, Preise, Aufträge, KiezFon, Save)")
		get_tree().quit(0)
	else:
		print("[P71] FAIL — %d Fehler" % _failures.size())
		get_tree().quit(1)
