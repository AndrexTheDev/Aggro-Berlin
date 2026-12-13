extends Node
## ============================================================
## Phase-76-Headless-Test: Integration & Politur — KiezConflictLib
## (Bezirke, Auswahl, Ausgang), Hinweise (einmalig), Kartenmarker
## (Entdeckung, Hover, Versteck-/Konflikt-Symbole), Kiez-Konflikt
## im Spiel (2 + 2 NPCs, Faustkampf NPC gegen NPC, Unterstützung,
## Ruf ohne Eingreifen, Auflösung, Recycling), KiezFon, 1-Hz-Takt,
## Save-Block phase76.
## Start: godot --headless --path . res://tests/phase76_test.tscn
## ============================================================

var _world: Node = null
var _player: PlayerController = null
var _kc: KiezConflictSystem = null
var _fs: FactionSystem = null
var _pool: NpcPool = null
var _props: PropertySystem = null
var _phone: KiezPhone = null
var _map: BerlinFullMap = null
var _mini: BerlinMinimap = null
var _failures: Array[String] = []
var _done: Dictionary = {}
var _steps: Array[Callable] = []
var _step: int = 0
var _wait_ms: int = 0
var _wait_frames: int = 0
## Jeder Check muss sich am Ende markieren — ein Laufzeitfehler bricht die
## Funktion vorher ab und würde sonst unbemerkt als "grün" durchgehen.
const CHECKS: Array[String] = [
	"setup", "lib", "tutorial", "discover", "markers", "start", "brawl",
	"support", "resolve", "phone", "perf", "save",
]

const TRACK := Vector3(220, 1.0, 0)
const POI_ID := "spaeti_kotti"


## Frischer Start: world.gd lädt beim Start user://save.bin — im CI liegt
## dort der Stand eines früheren Tests desselben Jobs (z. B. phase70 schläft
## im Bett und speichert). Der Test darf sich nicht auf fremden Besitz verlassen.
func _wipe_save() -> void:
	var d := DirAccess.open("user://")
	if d != null and d.file_exists(Game.SAVE_PATH.get_file()):
		d.remove(Game.SAVE_PATH.get_file())


func _ready() -> void:
	print("[P76] Lade Open World …")
	_wipe_save()
	_world = load("res://scenes/world/world.tscn").instantiate()
	add_child(_world)
	_steps = [
		_setup, _check_lib, _check_tutorial, _check_discover, _check_markers,
		_check_start, _wait_brawl, _check_brawl, _check_support, _kill_side,
		_check_resolve, _check_phone, _wait_perf, _check_perf, _check_save, _finish,
	]
	# Mindestabstand zwischen zwei Schritten (ms) — der Test ist zeit-, nicht
	# frame-basiert, weil headless ohne VSync schneller als Echtzeit läuft.
	_wait_ms = 400


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P76] FAIL: ", msg)


func _ok(msg: String) -> void:
	print("[P76] ", msg)


func _mark(id: String) -> void:
	_done[id] = true


func _process(_delta: float) -> void:
	if _wait_frames > 0:
		_wait_frames -= 1
		return
	if Time.get_ticks_msec() < _wait_ms:
		return
	if _step >= _steps.size():
		return
	var fn := _steps[_step]
	_step += 1
	if _player != null and is_instance_valid(_player):
		_player.health = 100.0   # Prügel-Tests: der Spieler soll nicht sterben
	fn.call()


func _next(ms: int = 150) -> void:
	_wait_ms = Time.get_ticks_msec() + ms


func _frames(n: int) -> void:
	_wait_frames = n


# ------------------------------------------------------------
# Setup + Lib
# ------------------------------------------------------------

func _setup() -> void:
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	_kc = get_tree().get_first_node_in_group("kiez_conflict") as KiezConflictSystem
	_fs = get_tree().get_first_node_in_group("faction_system") as FactionSystem
	_pool = get_tree().get_first_node_in_group("npc_pool") as NpcPool
	_props = get_tree().get_first_node_in_group("property_system") as PropertySystem
	_phone = get_tree().get_first_node_in_group("kiez_phone") as KiezPhone
	if _player == null or _kc == null or _fs == null or _pool == null or _props == null or _phone == null:
		_fail("Spieler/KiezConflictSystem/FactionSystem/NpcPool/PropertySystem/KiezFon fehlen")
		_finish()
		return
	Game.money = 600000
	Game.clear_wanted()
	Game.tutorial_seen = {}
	Game.discovered = {}
	_player.global_position = TRACK
	_ok("Spieler + Kiez-Konflikt/Fraktionen/Pool/Immobilien/KiezFon bereit")
	_mark("setup")
	_next()


func _check_lib() -> void:
	var ds := KiezConflictLib.districts(_fs.control)
	if ds.size() < 3:
		_fail("Zu wenige Bezirke mit zwei Fraktionen: %d" % ds.size())
		return
	for d in ds:
		if FactionLib.factions_in(d, _fs.control, KiezConflictLib.RIVAL_MIN).size() < 2:
			_fail("Bezirk %s hat keine zwei Fraktionen" % d)
			return
	var rng := RandomNumberGenerator.new()
	rng.seed = 76
	var pick := KiezConflictLib.pick(_fs.control, rng, "Neukölln")
	if pick.is_empty() or str(pick["a"]) == str(pick["b"]) \
			or not FactionLib.IDS.has(str(pick["a"])) or not FactionLib.IDS.has(str(pick["b"])):
		_fail("pick liefert kein gültiges Paar: %s" % str(pick))
		return
	var spot := KiezConflictLib.spot_in(str(pick["district"]), rng)
	if BerlinMap.district_name(spot) != str(pick["district"]):
		_fail("spot_in liegt nicht im Bezirk %s (%s)" % [str(pick["district"]), BerlinMap.district_name(spot)])
		return
	var helped := KiezConflictLib.resolve("klan", "klan", "klan", "links")
	var alone := KiezConflictLib.resolve("", "klan", "klan", "links")
	if float(helped["rep"]["klan"]) != 15.0 or float(helped["rep"]["links"]) != -10.0 or not bool(helped["helped"]):
		_fail("Ausgang mit Unterstützung falsch: %s" % str(helped))
		return
	if float(alone["rep"]["klan"]) != 5.0 or float(alone["rep"]["links"]) != -5.0 or bool(alone["helped"]):
		_fail("Ausgang ohne Eingreifen falsch: %s" % str(alone))
		return
	if float(helped["control"]["klan"]) != 0.05 or float(helped["control"]["links"]) != -0.05:
		_fail("Kontroll-Verschiebung falsch: %s" % str(helped["control"]))
		return
	if KiezConflictLib.strength([100.0, 40.0, -5.0]) != 140.0:
		_fail("strength falsch")
		return
	_ok("KiezConflictLib OK (%d Bezirke, pick %s, ±15/∓10 bzw. ±5/∓5, Kontrolle ±0,05)" % [
		ds.size(), str(pick["district"])])
	_mark("lib")
	_next()


# ------------------------------------------------------------
# Hinweise + Kartenmarker
# ------------------------------------------------------------

func _check_tutorial() -> void:
	if Game.tutorial_seen.size() != 0:
		_fail("tutorial_seen ist nicht leer")
		return
	if not Game.tutorial_hint("wanted") or Game.tutorial_seen.size() != 1:
		_fail("Erster Hinweis wird nicht gezeigt")
		return
	if Game.tutorial_hint("wanted") or Game.tutorial_seen.size() != 1:
		_fail("Hinweis erscheint zweimal")
		return
	if Game.tutorial_hint("gibt_es_nicht"):
		_fail("Unbekannter Hinweis wird gezeigt")
		return
	var seen := {}
	for id in Game.TUTORIAL.keys():
		var txt := str(Game.TUTORIAL[id])
		if txt.length() < 20 or txt.length() > 130:
			_fail("Hinweis %s hat %d Zeichen" % [str(id), txt.length()])
			return
		if seen.has(txt):
			_fail("Hinweis-Text doppelt: %s" % txt)
			return
		seen[txt] = true
	if Game.TUTORIAL.size() < 10:
		_fail("Zu wenige Hinweise: %d" % Game.TUTORIAL.size())
		return
	_ok("Hinweise OK (%d Texte, je einmal, unbekannte IDs still)" % Game.TUTORIAL.size())
	_mark("tutorial")
	_next()


func _check_discover() -> void:
	var found := false
	var target := Vector3.ZERO
	for p in BerlinPOI.CATALOG:
		if str(p["id"]) == POI_ID:
			found = true
			target = p["pos"]
	if not found:
		_fail("POI %s nicht im Katalog" % POI_ID)
		return
	if Game.is_discovered(POI_ID):
		_fail("POI ist vor dem Besuch entdeckt")
		return
	_player.global_position = target + Vector3(10, 1.0, 0)
	Game._discover_nearby()
	if not Game.is_discovered(POI_ID):
		_fail("POI in 10 m wird nicht entdeckt")
		return
	_player.global_position = TRACK
	Game._discover_nearby()
	if not Game.is_discovered(POI_ID):
		_fail("Entdeckung geht wieder verloren")
		return
	Game.discover("test_marker")
	if not Game.is_discovered("test_marker") or Game.is_discovered("gibt_es_nicht"):
		_fail("discover/is_discovered inkonsistent")
		return
	Game.discovered.erase("test_marker")
	_ok("Kartenmarker OK (%s in 10 m entdeckt, bleibt entdeckt)" % POI_ID)
	_mark("discover")
	_next()


func _check_markers() -> void:
	_map = BerlinFullMap.new()
	add_child(_map)
	_map.size = Vector2(700, 430)
	_map.refresh()
	_mini = BerlinMinimap.new()
	add_child(_mini)
	_mini.size = Vector2(180, 180)
	_mini.set_data(_player, Vector3.ZERO, false)
	# Hover: entdeckter POI zeigt seinen Namen, unentdeckter nicht.
	var scale := minf(_map.size.x, _map.size.y - 40.0) / (2.0 * BerlinFullMap.EXTENT)
	var center := Vector2(_map.size.x * 0.5, (_map.size.y - 40.0) * 0.5 + 20.0)
	var at := Vector2.ZERO
	for p in BerlinPOI.CATALOG:
		if str(p["id"]) == POI_ID:
			var pp: Vector3 = p["pos"]
			at = center + Vector2(pp.x, pp.z) * scale
	_map._on_mouse_moved(at)
	var named := _map._hover_name
	var want := str(BerlinPOI.by_id(POI_ID).get("name", "?"))
	if named == "" or named.find(want) < 0:
		_fail("Hover auf entdecktem POI zeigt nicht den Namen (%s)" % named)
		return
	# Unentdeckt = grau, der Name bleibt (Vertrag aus Phase 11: die Karte erklärt sich).
	Game.discovered = {}
	_map._on_mouse_moved(at)
	if _map._hover_name.find(want) < 0:
		_fail("Hover auf unentdecktem POI zeigt keinen Namen: %s" % _map._hover_name)
		return
	Game.discover(POI_ID)
	# Draw-Pfad einmal anstoßen (Marker für Verstecke/Konflikt) — Fehler
	# würden im Log als SCRIPT ERROR auftauchen. queue_redraw() zeichnet in
	# den nächsten Frames wirklich (notification(NOTIFICATION_DRAW) von Hand
	# liefe ohne drawing-Flag und würde nur Fehler ins Log schreiben).
	_map.queue_redraw()
	_mini.queue_redraw()
	_ok("Kartenmarker gezeichnet (Vollkarte + Minimap, Hover-Name entdeckt wie unentdeckt)")
	_mark("markers")
	_frames(3)
	_next()


# ------------------------------------------------------------
# Kiez-Konflikt im Spiel
# ------------------------------------------------------------

func _check_start() -> void:
	_map.queue_free()
	_mini.queue_free()
	_map = null
	_mini = null
	var before := _pool.get_active_count()
	# 12 m neben dem Spieler: der steht sonst zwischen beiden Seiten.
	if not _kc.start("Neukölln", "klan", "links", TRACK + Vector3(0, 0, 12)):
		_fail("start() schlägt fehl")
		return
	if not _kc.is_active() or _kc.district != "Neukölln" or _kc.supported != "":
		_fail("Konflikt nicht aktiv oder Felder falsch")
		return
	var a := _kc._members_a
	var b := _kc._members_b
	if a.size() != KiezConflictLib.MEMBERS or b.size() != KiezConflictLib.MEMBERS:
		_fail("Nicht 2 + 2 Mitglieder")
		return
	for npc in a + b:
		if npc == null or not is_instance_valid(npc):
			_fail("Mitglied ungültig")
			return
	for npc in a:
		if npc.faction != "klan" or str(npc.get_meta("conflict", "")) != "klan":
			_fail("Seite A falsch ausgerüstet")
			return
	for npc in b:
		if npc.faction != "links" or str(npc.get_meta("conflict", "")) != "links":
			_fail("Seite B falsch ausgerüstet")
			return
	if _pool.get_active_count() != before:
		_fail("Konflikt-NPCs werden vom Pool mitverwaltet (Fern-Despawn!)")
		return
	if _kc.status_text().find("KLAN") < 0 or _kc.status_text().find("LIN") < 0:
		_fail("Statuszeile falsch: %s" % _kc.status_text())
		return
	if not Game.tutorial_seen.has("conflict"):
		_fail("Hinweis zum Kiez-Konflikt fehlt")
		return
	if _kc.start("Neukölln", "klan", "klan", TRACK):
		_fail("start() mit gleicher Fraktion erlaubt")
		return
	_kc.resolved_count = 0
	_ok("Konflikt gestartet (Neukölln: KLAN vs. LIN, 2 + 2 NPCs außerhalb der Pool-Verwaltung)")
	_mark("start")
	_next(4500)   # Faustkampf braucht echte Zeit (1 Schlag/s)


func _sum_health(list: Array[NpcAI]) -> float:
	var sum := 0.0
	for npc in list:
		if npc != null and is_instance_valid(npc):
			sum += maxf(0.0, npc.health)
	return sum


func _wait_brawl() -> void:
	_next(0)


func _check_brawl() -> void:
	var sa := _sum_health(_kc._members_a)
	var sb := _sum_health(_kc._members_b)
	if sa >= 200.0 and sb >= 200.0:
		_fail("Kein Schlag im Konflikt nach 4,5 s (A %.0f, B %.0f)" % [sa, sb])
		return
	# Ohne Eingreifen darf kein Ruf entstehen.
	for id in FactionLib.IDS:
		if absf(_fs.get_rep(id)) > 0.01:
			_fail("Ruf ändert sich ohne Spieler: %s = %.1f" % [id, _fs.get_rep(id)])
			return
	var kc_state: Dictionary = _kc.get_state()
	if not bool(kc_state["active"]):
		_fail("Konflikt ohne Eingreifen schon beendet")
		return
	var attacker := _kc._members_a[0]
	var target_a := _kc._members_b[0]
	var target_b := _kc._members_b[1]
	var health_a := target_a.health
	var health_b := target_b.health
	attacker.start_brawl(target_a)
	attacker._melee_pending_target = target_a
	attacker._melee_pending_clip = "punch_r"
	attacker._melee_hit_timer = 0.1
	attacker.start_brawl(target_a)
	var same_target_keeps_attack := attacker._melee_pending_target == target_a
	attacker.set_meta("conflict", "")  # kein automatisches Umschalten der unterstützten Seite
	NpcDummy.attacker_is_player = true
	attacker.apply_damage(0.1, attacker.global_position + Vector3.UP, Vector3.FORWARD, "melee", false)
	NpcDummy.attacker_is_player = false
	attacker.set_meta("conflict", attacker.faction)
	var provocation_cancels_attack := attacker.provoked and attacker._melee_pending_target == null and attacker._melee_hit_timer == 0.0
	attacker._resolve_melee_attack(1.0)
	var provocation_prevents_damage := is_equal_approx(target_a.health, health_a)
	attacker.provoked = false
	_fs.rep = FactionLib.default_rep()
	attacker.start_brawl(target_a)
	attacker._melee_pending_target = target_a
	attacker._melee_pending_clip = "punch_r"
	attacker._melee_hit_timer = 0.1
	attacker.start_brawl(target_b)
	var retarget_cancels_attack := attacker._melee_pending_target == null and attacker._melee_hit_timer == 0.0
	attacker._melee_pending_target = target_b
	attacker._melee_pending_clip = "punch_r"
	attacker._melee_hit_timer = 0.1
	attacker.stop_brawl()
	attacker._resolve_melee_attack(1.0)
	var stop_cancels_attack := attacker._melee_pending_target == null and is_equal_approx(target_a.health, health_a) and is_equal_approx(target_b.health, health_b)
	attacker._melee_pending_target = target_a
	attacker._melee_pending_clip = "punch_r"
	attacker._melee_hit_timer = 0.1
	attacker.in_vehicle = true
	attacker._physics_process(0.1)
	var vehicle_cancels_attack := attacker._melee_pending_target == null and attacker._melee_hit_timer == 0.0
	attacker.in_vehicle = false
	attacker._melee_pending_target = target_a
	attacker._melee_pending_clip = "punch_r"
	attacker._melee_hit_timer = 0.1
	attacker._dead = true
	attacker._physics_process(0.1)
	var death_cancels_attack := attacker._melee_pending_target == null and attacker._melee_hit_timer == 0.0
	attacker._dead = false
	attacker._melee_pending_target = target_a
	attacker._melee_pending_clip = "punch_r"
	attacker._melee_hit_timer = 0.1
	attacker.set_faction(attacker.faction, attacker.home_district)
	var reuse_cancels_attack := attacker._melee_pending_target == null and attacker._melee_hit_timer == 0.0
	if not same_target_keeps_attack or not provocation_cancels_attack or not provocation_prevents_damage \
			or not retarget_cancels_attack or not stop_cancels_attack or not vehicle_cancels_attack \
			or not death_cancels_attack or not reuse_cancels_attack:
		_fail("Provokation/Tod/Fahrzeug/Pool-Reuse/Abbruch/Zielwechsel lässt Pending-Schlag durch")
		return
	_ok("Faustkampf läuft (A %.0f, B %.0f HP), Pending-Schläge bei Provokation, Tod, Fahrzeug, Pool-Reuse, Abbruch und Zielwechsel bereinigt" % [sa, sb])
	_mark("brawl")
	_next(1500)


func _check_support() -> void:
	if not _kc.support("klan"):
		_fail("support(klan) schlägt fehl")
		return
	if _kc.support("links") or _kc.support("klan") or _kc.support("neo"):
		_fail("Zweite Unterstützung oder fremde Fraktion erlaubt")
		return
	if _kc.supported != "klan":
		_fail("supported falsch")
		return
	# 1-Hz-Tick: unterstützte Seite schlägt härter zu.
	_steps.insert(_step, _check_support_buff)
	_next(1300)


func _check_support_buff() -> void:
	for npc in _kc._members_a:
		if npc != null and is_instance_valid(npc) and not npc.is_dead():
			if absf(npc.brawl_damage - KiezConflictLib.BRAWL_DAMAGE * KiezConflictLib.SUPPORT_BUFF) > 0.01:
				_fail("Unterstützte Seite ohne Bonus: %.1f" % npc.brawl_damage)
				return
	# Spieler trifft die Gegenseite: kein Ruf-Malus (Konflikt entscheidet).
	var foe: NpcAI = null
	for npc in _kc._members_b:
		if npc != null and is_instance_valid(npc) and not npc.is_dead():
			foe = npc
			break
	if foe == null:
		_fail("Kein Gegner mehr am Leben")
		return
	NpcDummy.attacker_is_player = true
	foe.apply_damage(0.5, foe.global_position + Vector3.UP, Vector3.FORWARD, "melee", false)
	NpcDummy.attacker_is_player = false
	if absf(_fs.get_rep("links")) > 0.01 or not foe.provoked:
		_fail("Treffer auf die Gegenseite kostet Ruf oder provoziert nicht (%.1f)" % _fs.get_rep("links"))
		return
	# Spieler trifft die eigene Seite: normaler Ruf-Malus (−12).
	var own: NpcAI = null
	for npc in _kc._members_a:
		if npc != null and is_instance_valid(npc) and not npc.is_dead():
			own = npc
			break
	if own == null:
		_fail("Eigene Seite schon am Boden")
		return
	NpcDummy.attacker_is_player = true
	own.apply_damage(0.5, own.global_position + Vector3.UP, Vector3.FORWARD, "melee", false)
	NpcDummy.attacker_is_player = false
	if absf(_fs.get_rep("klan") + 12.0) > 0.01:
		_fail("Treffer auf die eigene Seite ohne Ruf-Malus (%.1f)" % _fs.get_rep("klan"))
		return
	_ok("Unterstützung OK (Bonus ×1,5, Gegenseite ohne Ruf-Malus, eigene Seite −12)")
	_mark("support")
	_next()


func _kill_side() -> void:
	_npc_refs = []
	_fs.rep = FactionLib.default_rep()   # nur der Ausgang des Konflikts zählt
	Game.clear_wanted()
	for npc in _kc._members_b:
		if npc != null and is_instance_valid(npc):
			_npc_refs.append(npc)
			NpcDummy.attacker_is_player = true
			npc.apply_damage(999.0, npc.global_position + Vector3.UP, Vector3.FORWARD, "melee", false)
			NpcDummy.attacker_is_player = false
	_next(1600)   # 1-Hz-Tick löst auf


func _check_resolve() -> void:
	if _kc.is_active():
		_fail("Konflikt nach dem Ausfall einer Seite nicht aufgelöst")
		return
	if _kc.last_winner != "klan" or _kc.resolved_count != 1:
		_fail("Sieger/Zähler falsch (%s, %d)" % [_kc.last_winner, _kc.resolved_count])
		return
	# Sieger +15 mit Spillover (RIVALRY klan→links −0,2, klan→neo −0,5, je ×0,5:
	# links −1,5, neo −3,75), Verlierer −10 ohne Spillover.
	if absf(_fs.get_rep("klan") - 15.0) > 0.01 or absf(_fs.get_rep("links") + 11.5) > 0.01 \
			or absf(_fs.get_rep("neo") + 3.75) > 0.01:
		_fail("Ruf nach dem Konflikt falsch (klan %.1f, links %.1f, neo %.1f)" % [
			_fs.get_rep("klan"), _fs.get_rep("links"), _fs.get_rep("neo")])
		return
	var pk := _fs.live_presence("Neukölln", "klan")
	var pl := _fs.live_presence("Neukölln", "links")
	if absf(pk - 0.50) > 0.001 or absf(pl - 0.20) > 0.001:
		_fail("Kontrolle in Neukölln falsch (klan %.2f, links %.2f)" % [pk, pl])
		return
	for npc in _npc_refs:
		if npc == null or not is_instance_valid(npc):
			_fail("NPC nach dem Konflikt verschwunden")
			return
		if npc.process_mode != Node.PROCESS_MODE_DISABLED or npc.visible or npc.has_meta("conflict"):
			_fail("NPC nicht sauber in den Pool zurückgegeben")
			return
	if _kc.status_text() != "":
		_fail("Status nach dem Ende nicht leer")
		return
	_ok("Auflösung OK (KLAN siegt mit Unterstützung: +15/−10, Kontrolle 0,45→0,50 / 0,25→0,20, NPCs recycelt)")
	_mark("resolve")
	_next()


# ------------------------------------------------------------
# KiezFon + Takt + Persistenz
# ------------------------------------------------------------

func _check_phone() -> void:
	if not _kc.start("Kreuzberg", "links", "neo", TRACK + Vector3(25, 0, 0)):
		_fail("Zweiter Konflikt startet nicht")
		return
	_phone.open()
	_phone._set_tab(3)
	var buttons := 0
	for ch in _phone._list.get_children():
		var b := ch as Button
		if b != null and b.text.find("unterstützen") >= 0:
			buttons += 1
	if not _phone.is_open() or buttons != 2:
		_fail("KiezFon zeigt %d Unterstützungs-Buttons (erwartet 2)" % buttons)
		return
	_phone._on_support("links")
	if _kc.supported != "links":
		_fail("KiezFon-Unterstützung kommt nicht an")
		return
	_phone._set_tab(3)
	for ch in _phone._list.get_children():
		var b := ch as Button
		if b != null and b.text.find("unterstützen") >= 0:
			_fail("Nach der Wahl noch Unterstützungs-Buttons")
			return
	_phone.close()
	if _phone.is_open():
		_fail("KiezFon schließt nicht")
		return
	for npc in _kc._members_b:
		if npc != null and is_instance_valid(npc):
			NpcDummy.attacker_is_player = true
			npc.apply_damage(999.0, npc.global_position + Vector3.UP, Vector3.FORWARD, "melee", false)
			NpcDummy.attacker_is_player = false
	_ok("KiezFon OK (Kiez-Tab mit 2 Buttons, Wahl wirkt, danach keine Buttons mehr)")
	_mark("phone")
	_next(1600)


var _perf_ticks: int = 0
var _perf_ms: int = 0
var _npc_refs: Array[NpcAI] = []


func _wait_perf() -> void:
	_perf_ticks = _kc.get_tick_count()
	_perf_ms = Time.get_ticks_msec()
	_next(2000)


func _check_perf() -> void:
	var dt := float(Time.get_ticks_msec() - _perf_ms) / 1000.0
	var ticks := _kc.get_tick_count() - _perf_ticks
	if ticks < 1 or float(ticks) > dt * 1.5 + 1.0:
		_fail("Kiez-Konflikt taktet nicht mit 1 Hz (%d Ticks in %.1f s)" % [ticks, dt])
		return
	if _kc.is_active():
		_fail("Zweiter Konflikt wurde nicht aufgelöst")
		return
	_ok("Takt OK (%d Ticks in %.1f s — 1 Hz)" % [ticks, dt])
	_mark("perf")
	_next()


func _check_save() -> void:
	Game.clear_wanted()   # die Toten des zweiten Konflikts sollen keine Cops anlocken
	Game.tutorial_seen["wanted"] = true
	Game.tutorial_seen["fence"] = true
	Game.discovered[POI_ID] = true
	Game.save_game()
	var f := FileAccess.open(Game.SAVE_PATH, FileAccess.READ)
	if f == null:
		_fail("Save-Datei nicht lesbar")
		return
	var spb := StreamPeerBuffer.new()
	spb.data_array = f.get_buffer(f.get_length())
	f.close()
	var save: Dictionary = spb.get_var()
	if not save.has("phase76") or int(save.get("version", 0)) != Game.SAVE_VERSION:
		_fail("phase76 fehlt im Gesamt-Save oder SAVE_VERSION geändert")
		return
	var block: Dictionary = save["phase76"]
	if not (block.get("tutorial") is Dictionary) or not (block.get("discovered") is Dictionary) \
			or not (block.get("conflict") is Dictionary):
		_fail("phase76-Block unvollständig: %s" % str(block.keys()))
		return
	var resolved := _kc.resolved_count
	Game.tutorial_seen = {}
	Game.discovered = {"gibt_es_nicht": true}
	Game.apply_phase76_save_data(block)
	if not Game.tutorial_seen.has("wanted") or not Game.tutorial_seen.has("fence") \
			or Game.tutorial_seen.has("gibt_es_nicht"):
		_fail("Hinweis-Flags überstehen den Roundtrip nicht")
		return
	if not Game.is_discovered(POI_ID) or Game.is_discovered("gibt_es_nicht"):
		_fail("Kartenmarker überstehen den Roundtrip nicht")
		return
	if _kc.resolved_count != resolved or int((block["conflict"] as Dictionary).get("next_day", 0)) < 1:
		_fail("Konflikt-Zustand übersteht den Roundtrip nicht")
		return
	# Ungültige Typen im Spielstand dürfen nichts crashen (nur der echte
	# Roundtrip oben zählt — danach wird der Zustand bewusst verworfen).
	Game.apply_phase76_save_data({"tutorial": "kein_dict", "discovered": 7, "conflict": "x"})
	_ok("Persistenz OK (phase76-Block mit Hinweisen, Kartenmarkern, Konflikt; Roundtrip)")
	_mark("save")
	_next(50)


func _finish() -> void:
	var missing: Array[String] = []
	for id in CHECKS:
		if not _done.has(id):
			missing.append(id)
	if not missing.is_empty():
		_fail("Checks nicht abgeschlossen (Laufzeitfehler?): %s" % ", ".join(missing))
	if _failures.is_empty():
		print("[P76] PASS — alle Checks grün (Regeln, Hinweise, Kartenmarker, Konflikt-Start, Faustkampf, Unterstützung, Auflösung, KiezFon, Takt, Save)")
		get_tree().quit(0)
	else:
		print("[P76] FAIL — %d Fehler" % _failures.size())
		get_tree().quit(1)
