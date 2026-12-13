extends Node
## ============================================================
## Phase-75-Headless-Test: Nahkampf & Gewalt-Balance — MeleeLib
## (Tabelle, Bogen, Schaden, Haltbarkeit), Game-Besitz + Auswahl +
## Persistenz, Hieb im Spiel (Schaden, Ausdauer, Heat, Bogen, Opfer
## ist kein Zeuge), Flasche zerbricht, Schusswaffen-Meldung (+12/+2,
## Deckel +20, 2★-Floor, Ende), Waffenrad, Läden (Späti/Ammu/Schrott),
## Save-Block phase75.
## Start: godot --headless --path . res://tests/phase75_test.tscn
## ============================================================

var _world: Node = null
var _steps: Array[Callable] = []
var _step: int = 0
var _wait_ms: int = 0
var _player: PlayerController = null
var _ws: WeaponSystem = null
var _body: BodySystem = null
var _victim: NpcAI = null
var _behind: NpcAI = null
var _civ: NpcAI = null
var _civ2: NpcAI = null
var _swing_health_before: float = 0.0
var _swing_behind_before: float = 0.0
var _swing_heat_before: float = 0.0
var _swing_event_health: float = 0.0
var _swing_event_heat: float = 0.0
var _swing_event_seen: bool = false
var _kick_health_before: float = 0.0
var _kick_event_health: float = 0.0
var _kick_event_seen: bool = false
var _failures: Array[String] = []
var _done: Dictionary = {}
const CHECKS: Array[String] = [
	"setup", "lib", "game", "swing_event", "swing", "kick_event", "kick", "durability", "gun", "wheel", "shop", "save",
]

const TRACK := Vector3(220, 1.0, 0)


## Frischer Start: world.gd lädt beim Start user://save.bin — im CI liegt
## dort der Stand eines früheren Tests desselben Jobs (z. B. phase70 schläft
## im Bett und speichert). Der Test darf sich nicht auf fremden Besitz verlassen.
func _wipe_save() -> void:
	var d := DirAccess.open("user://")
	if d != null and d.file_exists(Game.SAVE_PATH.get_file()):
		d.remove(Game.SAVE_PATH.get_file())


func _ready() -> void:
	print("[P75] Lade Open World …")
	_wipe_save()
	_world = load("res://scenes/world/world.tscn").instantiate()
	add_child(_world)
	_steps = [_setup, _check_lib, _check_game, _swing_setup, _check_swing, _check_swing_hit,
		_kick_setup, _check_kick_start, _check_kick_hit, _check_durability, _gun_setup, _check_gun,
		_check_wheel, _check_shop, _check_save, _finish]
	_wait_ms = Time.get_ticks_msec() + 500


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P75] FAIL: ", msg)


func _ok(msg: String) -> void:
	print("[P75] ", msg)


func _mark(id: String) -> void:
	_done[id] = true


## Zeit- statt frame-basiert: headless läuft ohne VSync schneller als Echtzeit,
## die Physik (Körper im Space, Jolt-Broadphase) braucht aber echte Ticks.
func _process(_delta: float) -> void:
	if Time.get_ticks_msec() < _wait_ms or _step >= _steps.size():
		return
	var fn := _steps[_step]
	_step += 1
	_wait_ms = Time.get_ticks_msec() + 200   # ein paar Physik-Frames je Schritt
	fn.call()


func _setup() -> void:
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	if _player == null:
		_fail("Spieler fehlt")
		return
	_ws = _player.get_weapon_system()
	_body = _player.get_body_system()
	if _ws == null or _body == null:
		_fail("WeaponSystem/BodySystem fehlen")
		return
	var pool := get_tree().get_first_node_in_group("npc_pool")
	if pool != null:
		pool.queue_free()
	Game.money = 5000
	Game.clear_wanted()
	Game.melee_owned = {}
	Game.melee_equipped = MeleeLib.FISTS
	_player.global_position = TRACK
	_player.rotation.y = 0.0
	_ws.unequip()
	_ok("Spieler + Waffen-/Körpersystem bereit")
	_mark("setup")


func _spawn_npc(pos: Vector3) -> NpcAI:
	var n := NpcAI.new()
	_world.add_child(n)
	n.global_position = pos
	# KI stilllegen, aber die Physik NICHT deaktivieren (ein deaktivierter
	# CollisionObject3D wird aus dem Physics-Space entfernt — der Hieb träfe nie).
	n.set_physics_process(false)
	return n


func _clear_npcs() -> void:
	for n in get_tree().get_nodes_in_group("npc"):
		n.remove_from_group("npc")
	for n in [_victim, _behind, _civ, _civ2]:
		if n != null and is_instance_valid(n):
			n.queue_free()
	_victim = null
	_behind = null
	_civ = null
	_civ2 = null


func _menu_button(poi: Node, needle: String) -> Button:
	var list: VBoxContainer = poi.get("_list")
	for ch in list.get_children():
		if ch is Button and (ch as Button).text.contains(needle) and not (ch as Button).text.begins_with("✓"):
			return ch
	return null


# ------------------------------------------------------------
# MeleeLib
# ------------------------------------------------------------

func _check_lib() -> void:
	if MeleeLib.MELEE.size() != 5 or MeleeLib.ids() != ["fists", "flasche", "rohr", "stock", "schlaeger"]:
		_fail("Nahkampf-Tabelle falsch (%d Einträge)" % MeleeLib.MELEE.size())
		return
	var m := MeleeLib.by_id("schlaeger")
	if float(m["damage"]) != 34.0 or int(m["durability"]) != 60 or MeleeLib.price_of("schlaeger") != 220:
		_fail("Baseballschläger-Werte falsch")
		return
	if not is_equal_approx(MeleeLib.damage_for("fists", 0.7), 9.8):
		_fail("Erschöpfungs-Faktor falsch (%.2f statt 9,8)" % MeleeLib.damage_for("fists", 0.7))
		return
	if MeleeLib.hit_reaction_clip("fists", 14.0, 1.5) != "hit_head" \
			or MeleeLib.hit_reaction_clip("schlaeger", 34.0, 0.9) != "stagger_back" \
			or MeleeLib.hit_reaction_clip("", 34.0, 0.9) != "" \
			or MeleeLib.hit_reaction_clip("unknown", 34.0, 0.9) != "":
		_fail("Nahkampf-Reaktionswahl falsch (Ort, starker Schlag, Nicht-Nahkampf)")
		return
	if not MeleeLib.in_arc(Vector3.FORWARD, Vector3(0, 0, -1.5), 1.6, 0.6) \
			or MeleeLib.in_arc(Vector3.FORWARD, Vector3(0, 0, -3.0), 1.6, 0.6) \
			or MeleeLib.in_arc(Vector3.FORWARD, Vector3(0, 0, 1.0), 1.6, 0.6):
		_fail("Bogen-/Reichweiten-Regel falsch")
		return
	if MeleeLib.uses_after("flasche", 1) != 0 or MeleeLib.uses_after("fists", 5) != -1 \
			or MeleeLib.uses_after("rohr", 40) != 39:
		_fail("Haltbarkeit falsch")
		return
	if MeleeLib.summary("flasche", 2) != "Flasche (2 Treffer)" or MeleeLib.summary("fists", -1) != "Fäuste":
		_fail("HUD-Text falsch")
		return
	_ok("MeleeLib OK (5 Mittel, Bogen, Erschöpfung ×0,7, Haltbarkeit, Texte)")
	_mark("lib")


# ------------------------------------------------------------
# Game: Besitz, Auswahl, Persistenz
# ------------------------------------------------------------

func _check_game() -> void:
	if Game.melee_uses("fists") != -1 or Game.melee_uses("rohr") != 0:
		_fail("Fäuste müssen unendlich, unbekannte Mittel 0 sein")
		return
	if not Game.melee_add("rohr") or Game.melee_uses("rohr") != 40:
		_fail("Rohr lässt sich nicht aufnehmen")
		return
	if Game.melee_add("fists") or Game.melee_add("gibtsnicht"):
		_fail("Fäuste/unbekannte Mittel dürfen nicht in den Besitz")
		return
	for i in 39:
		if not Game.melee_use("rohr"):
			_fail("Rohr bricht zu früh (Hieb %d)" % (i + 1))
			return
	if Game.melee_uses("rohr") != 1 or Game.melee_use("rohr") or Game.melee_uses("rohr") != 0:
		_fail("Rohr hält nicht genau 40 Treffer")
		return
	Game.melee_add("flasche")
	Game.melee_equipped = "flasche"
	Game.melee_use("flasche")
	Game.melee_use("flasche")
	if Game.melee_use("flasche") or Game.melee_equipped != MeleeLib.FISTS:
		_fail("Flasche zerbricht nicht nach 3 Treffern / Auswahl fällt nicht auf Fäuste")
		return
	Game.melee_add("stock")
	Game.melee_equipped = "stock"
	var d := Game.get_phase75_save_data()
	Game.apply_phase75_save_data({})
	if Game.melee_uses("stock") != 0 or Game.melee_equipped != MeleeLib.FISTS:
		_fail("Leerer phase75-Block setzt den Besitz nicht zurück")
		return
	Game.apply_phase75_save_data(d)
	if Game.melee_uses("stock") != 80 or Game.melee_equipped != "stock":
		_fail("Nahkampf-Besitz übersteht den Roundtrip nicht")
		return
	Game.melee_owned = {}
	Game.melee_equipped = MeleeLib.FISTS
	_ok("Game OK (Besitz, Haltbarkeit, Auswahl, Roundtrip)")
	_mark("game")


# ------------------------------------------------------------
# Hieb im Spiel
# ------------------------------------------------------------

func _swing_setup() -> void:
	_clear_npcs()
	Game.clear_wanted()
	_player.global_position = TRACK
	_player.rotation.y = 0.0
	_ws.unequip()
	_player.cam_mode = PlayerController.CamMode.THIRD_PERSON_STANDARD
	_player._apply_cam_mode()
	_victim = _spawn_npc(TRACK + Vector3(0, 0, -1.2))
	_victim.health = 1000.0
	_behind = _spawn_npc(TRACK + Vector3(0, 0, 1.2))
	_behind.health = 1000.0
	_behind.remove_from_group("npc")   # steht hinter dem Spieler, zählt nicht als Zeuge
	var body_mesh := _player.get_body_mesh()
	body_mesh.action_event.connect(_record_swing_action_event)
	_wait_ms = Time.get_ticks_msec() + 600   # Physik-Ticks abwarten


func _record_swing_action_event(clip_name: String, event_name: String) -> void:
	if clip_name == "punch_r" and event_name == "hit":
		_swing_event_seen = true
		_swing_event_health = _victim.health
		_swing_event_heat = Game.wanted_heat


func _check_swing() -> void:
	if _ws.get_melee_id() != MeleeLib.FISTS or _ws.weapon != null:
		_fail("Fäuste sind nicht aktiv")
		return
	_swing_health_before = _victim.health
	_swing_behind_before = _behind.health
	_swing_heat_before = Game.wanted_heat
	var stam0 := _body.stamina
	_ws._melee_swing()
	var player_rig := _player.get_body_mesh().get_rig() as GLBHumanoidRig
	if player_rig == null or player_rig.get_pose_clip() != "punch_r":
		_fail("Third-Person-Faustschlag startet nicht den rechten Punch-Clip")
		return
	if not is_equal_approx(_victim.health, _swing_health_before) \
			or not is_equal_approx(Game.wanted_heat, _swing_heat_before):
		_fail("Nahkampf-Treffer wird vor dem Punch-Clip-Event aufgelöst")
		return
	if _body.stamina >= stam0 or _ws._cooldown <= 0.0:
		_fail("Hieb kostet keine Ausdauer / setzt keinen Cooldown")
		return
	_ok("Trefferfenster OK (Third-Person-Clip startet, Kosten sofort, Schaden bis zum Hit-Event verzögert)")
	_mark("swing_event")


func _check_swing_hit() -> void:
	# Scheduler wartet bereits einen Tick zwischen Checks; der kurze Zusatzpuffer
	# macht die Prüfung unempfindlich gegen Headless-Frame-Jitter.
	await get_tree().create_timer(0.1).timeout
	if not _swing_event_seen:
		_fail("Punch-Hit-Event wurde nicht weitergereicht")
		return
	if absf((_swing_health_before - _swing_event_health) - 14.0) > 0.5:
		_fail("Punch-Hit-Event löst %.1f statt 14 Schaden aus" % (_swing_health_before - _swing_event_health))
		return
	if absf(_behind.health - _swing_behind_before) > 0.01:
		_fail("NPC hinter dem Spieler wird getroffen")
		return
	if absf((_swing_event_heat - _swing_heat_before) - 1.0) > 0.05:
		_fail("Prügelei ohne Zeugen gibt %.2f statt 1,0 Heat beim Hit-Event (4 × 0,25)"
			% (_swing_event_heat - _swing_heat_before))
		return
	_ok("Hieb OK (14 Schaden am Hit-Event, Bogen, Ausdauer, Cooldown, Opfer ist kein Zeuge)")
	_player.cam_mode = PlayerController.CamMode.FIRST_PERSON
	_player._apply_cam_mode()
	_mark("swing")


func _kick_setup() -> void:
	_clear_npcs()
	_player.global_position = TRACK
	_player.rotation.y = 0.0
	_player.cam_mode = PlayerController.CamMode.THIRD_PERSON_STANDARD
	_player._apply_cam_mode()
	_victim = _spawn_npc(TRACK + Vector3(0, 0, -1.2))
	_victim.health = 1000.0
	_kick_health_before = _victim.health
	_kick_event_seen = false
	_player.get_body_mesh().action_event.connect(_record_kick_action_event)
	_wait_ms = Time.get_ticks_msec() + 600


func _record_kick_action_event(clip_name: String, event_name: String) -> void:
	if clip_name.begins_with("kick_") and event_name == "hit":
		_kick_event_seen = true
		_kick_event_health = _victim.health


func _check_kick_start() -> void:
	var stamina_before := _body.stamina
	_player._try_kick()
	var player_rig := _player.get_body_mesh().get_rig() as GLBHumanoidRig
	if player_rig == null or player_rig.get_pose_clip() != "kick_r":
		_fail("Third-Person-Tritt startet nicht den rechten Kick-Clip")
		return
	if not is_equal_approx(_victim.health, _kick_health_before):
		_fail("Tritt trifft vor dem Kick-Clip-Event")
		return
	if _body.stamina >= stamina_before:
		_fail("Tritt kostet vor dem Treffer keine Ausdauer")
		return
	_ok("Trittfenster OK (Clip startet, Ausdauer sofort, Treffer am Event)")
	_mark("kick_event")


func _check_kick_hit() -> void:
	await get_tree().create_timer(0.1).timeout
	if not _kick_event_seen:
		_fail("Kick-Hit-Event wurde nicht weitergereicht")
		return
	if _kick_event_health >= _kick_health_before - 0.1:
		_fail("Tritt-Clip-Event löst keinen Kick-Treffer aus")
		return
	_ok("Tritt OK (NPC-Reaktion am animierten Hit-Event)")
	_player.cam_mode = PlayerController.CamMode.FIRST_PERSON
	_player._apply_cam_mode()
	_mark("kick")


func _check_durability() -> void:
	Game.melee_add("flasche")
	_ws.equip_melee("flasche")
	if _ws.get_melee_id() != "flasche":
		_fail("Flasche lässt sich nicht ausrüsten")
		return
	_ws._melee_swing()
	_ws._melee_swing()
	if Game.melee_uses("flasche") != 1 or _ws.get_melee_id() != "flasche":
		_fail("Flasche hält nicht 3 Treffer")
		return
	_ws._melee_swing()
	if Game.melee_uses("flasche") != 0 or _ws.get_melee_id() != MeleeLib.FISTS:
		_fail("Flasche zerbricht nicht / Auswahl fällt nicht auf Fäuste")
		return
	_ok("Haltbarkeit OK (Flasche zerbricht nach dem 3. Treffer)")
	_mark("durability")


# ------------------------------------------------------------
# Schusswaffen-Meldung
# ------------------------------------------------------------

func _gun_setup() -> void:
	Game.clear_wanted()
	_clear_npcs()
	_civ = _spawn_npc(TRACK + Vector3(10, 0.1, 0))
	_civ2 = _spawn_npc(TRACK + Vector3(-10, 0.1, 0))


func _check_gun() -> void:
	_civ.remove_from_group("npc")
	_civ2.remove_from_group("npc")
	Game.report_gunshot(TRACK)
	if Game.wanted_heat != 0.0 or Game.gun_alert_s <= 0.0:
		_fail("Schuss ohne Zeugen meldet Heat (%.1f)" % Game.wanted_heat)
		return
	Game.clear_wanted()
	_civ.add_to_group("npc")
	_civ2.add_to_group("npc")
	Game.report_gunshot(TRACK)
	if absf(Game.wanted_heat - 12.0) > 0.01:
		_fail("Erster Schuss mit Zeugen gibt %.1f statt 12 Heat" % Game.wanted_heat)
		return
	Game.report_gunshot(TRACK)
	if absf(Game.wanted_heat - 14.0) > 0.01:
		_fail("Zweiter Schuss gibt %.1f statt +2 Heat" % Game.wanted_heat)
		return
	for i in 8:
		Game.report_gunshot(TRACK)
	if absf(Game.wanted_heat - 20.0) > 0.01:
		_fail("Meldung ist nicht bei +20 gedeckelt (%.1f)" % Game.wanted_heat)
		return
	Game.wanted_heat = 10.0
	Game._process(1.0)
	if absf(Game.wanted_heat - 40.0) > 0.01 or Game.wanted_level != 2:
		_fail("2★-Floor greift nicht (%.1f, Level %d)" % [Game.wanted_heat, Game.wanted_level])
		return
	Game.gun_alert_s = 0.5
	Game._process(1.0)
	if Game.wanted_heat >= 40.0 or Game.gun_alert_s > 0.0:
		_fail("Nach Ablauf der Meldung baut die Fahndung nicht ab (%.1f)" % Game.wanted_heat)
		return
	Game.report_gunshot(TRACK)
	Game.clear_wanted()
	if Game.gun_alert_s != 0.0 or Game.wanted_heat != 0.0:
		_fail("clear_wanted beendet die Schusswaffen-Meldung nicht")
		return
	_ok("Schusswaffen-Meldung OK (ohne Zeugen still, +12/+2 bis +20, 2★-Floor, Ende)")
	_mark("gun")


# ------------------------------------------------------------
# Waffenrad + Läden
# ------------------------------------------------------------

func _check_wheel() -> void:
	var wheel := get_tree().get_first_node_in_group("weapon_wheel")
	if wheel == null:
		_fail("Waffenrad fehlt")
		return
	Game.melee_add("rohr")
	wheel.call("_open")
	var total := int(wheel.call("get_item_count"))
	if total != 1 + Game.weapon_locker.size() + 1:
		_fail("Waffenrad zeigt %d statt %d Sektoren" % [total, 1 + Game.weapon_locker.size() + 1])
		return
	wheel.call("force_select", total - 1)
	wheel.call("_close", true)
	if _ws.get_melee_id() != "rohr" or _ws.weapon != null or bool(wheel.call("is_active")) or Game.weapon_wheel_active:
		_fail("Waffenrad rüstet das Rohr nicht aus / schließt nicht sauber")
		return
	wheel.call("_open")
	wheel.call("force_select", 0)
	wheel.call("_close", true)
	if _ws.get_melee_id() != MeleeLib.FISTS:
		_fail("Slot 0 wählt nicht die Fäuste")
		return
	_ok("Waffenrad OK (Nahkampfmittel hinter den Schusswaffen, Slot 0 = Fäuste)")
	_mark("wheel")


func _check_shop() -> void:
	var poi := get_tree().get_first_node_in_group("poi_service")
	if poi == null:
		_fail("POIService fehlt")
		return
	Game.money = 5000
	Game.melee_owned.erase("rohr")   # aus dem Waffenrad-Test — der Schrottplatz soll ihn geben
	_ws.equip_melee(MeleeLib.FISTS)
	poi.call("open_for", "spaeti_kotti")
	var b := _menu_button(poi, "Flasche")
	if b == null:
		_fail("Späti verkauft keine Flasche")
		return
	b.pressed.emit()
	if Game.melee_uses("flasche") != 3:
		_fail("Flasche kommt nicht im Besitz an")
		return
	poi.call("close")
	poi.call("open_for", "ammu_mitte")
	b = _menu_button(poi, "Schlagstock")
	if b == null:
		_fail("Ammu-Nation verkauft keinen Schlagstock")
		return
	var money := Game.money
	b.pressed.emit()
	if Game.melee_uses("stock") != 80 or Game.money >= money:
		_fail("Schlagstock nicht gekauft/abgerechnet")
		return
	poi.call("close")
	poi.call("open_for", "schrott_lichtenberg")
	b = _menu_button(poi, "Rohr mitnehmen")
	if b == null:
		_fail("Schrotthandel gibt kein Rohr her")
		return
	b.pressed.emit()
	if Game.melee_uses("rohr") != 40:
		_fail("Rohr liegt nicht im Besitz")
		return
	poi.call("close")
	if Game.travel_menu_active:
		_fail("Menü schließt nicht sauber")
		return
	_ok("Läden OK (Flasche im Späti, Schlagstock bei Ammu-Nation, Rohr am Schrottplatz)")
	_mark("shop")


# ------------------------------------------------------------
# Persistenz
# ------------------------------------------------------------

func _check_save() -> void:
	Game.melee_add("schlaeger")
	Game.save_game()
	var f := FileAccess.open(Game.SAVE_PATH, FileAccess.READ)
	if f == null:
		_fail("Save-Datei nicht lesbar")
		return
	var spb := StreamPeerBuffer.new()
	spb.data_array = f.get_buffer(f.get_length())
	f.close()
	var save: Dictionary = spb.get_var()
	if not save.has("phase75") or int(save.get("version", 0)) != Game.SAVE_VERSION:
		_fail("phase75 fehlt im Gesamt-Save oder SAVE_VERSION geändert")
		return
	var block: Dictionary = save["phase75"]
	if not (block.get("melee_owned") is Dictionary) or str(block.get("melee_equipped", "")) == "":
		_fail("phase75-Block unvollständig")
		return
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://save.bin"))
	_ok("Persistenz OK (phase75-Block mit Besitz + Auswahl)")
	_mark("save")


func _finish() -> void:
	var missing: Array[String] = []
	for id in CHECKS:
		if not _done.has(id):
			missing.append(id)
	if not missing.is_empty():
		_fail("Checks nicht abgeschlossen (Laufzeitfehler?): %s" % ", ".join(missing))
	_clear_npcs()
	Game.clear_wanted()
	if _failures.is_empty():
		print("[P75] PASS — alle Checks grün (Regeln, Besitz, Hieb, Haltbarkeit, Schusswaffen-Meldung, Waffenrad, Läden, Save)")
		get_tree().quit(0)
	else:
		print("[P75] FAIL — %d Fehler" % _failures.size())
		get_tree().quit(1)
