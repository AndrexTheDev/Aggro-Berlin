extends Node
## ============================================================
## Phase-29-Headless-Test: Gewahrsam & Profil — Criminal-Profile
## (5 Stufen, persistent, Irredeemable-Lock, sauberer Decay),
## Waffen-Beschlagnahmung + Asservatenkammer (€150, Roundtrip),
## Ergeben (Y: Fäuste + Stillstand + 1–2★ + Profil-Gates) und
## Polizei-Aggressivität (lethal_star, can_arrest-Gate).
## Start: godot --headless --path . res://tests/phase29_test.tscn
## ============================================================

var _frames: int = 0
var _world: Node = null
var _player: PlayerController = null
var _cf: ConfiscationService = null
var _arrest: ArrestService = null
var _profile_sys: ProfileSystem = null
var _cop: NpcAI = null
var _failures: Array[String] = []
var _money_before: int = 0
var _signal_count: int = 0

const TRACK := Vector3(220, 1.0, 0)
const STATION_MITTE := Vector3(-180, 1.0, 190)   # nächste Wache zur Teststrecke (Tür)


func _ready() -> void:
	print("[P29] Lade Open World …")
	_world = load("res://scenes/world/world.tscn").instantiate()
	add_child(_world)


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P29] FAIL: ", msg)


func _ok(msg: String) -> void:
	print("[P29] ", msg)


func _process(_delta: float) -> void:
	_frames += 1
	match _frames:
		20: _setup()
		30: _check_profile_math()
		40: _check_effect_math()
		50: _check_surrender_math()
		60: _check_profile_escalation()
		70: _check_kill_points()
		80: _check_irredeemable_lock()
		90: _check_clean_decay()
		100: _confiscate_setup()
		110: _check_confiscated()
		120: _check_evidence_spot()
		130: _check_retrieve()
		140: _check_confiscation_roundtrip()
		150: _surrender_setup()
		160: _check_surrender()
		170: _check_surrender_weapon_block()
		180: _check_surrender_level_block()
		190: _check_surrender_cophurt_block()
		200: _check_surrender_profile_block()
		210: _check_arrest_profile_gate()
		220: _check_profile_hud()
		230: _check_profile_roundtrip()
		240: _check_world()
		250: _finish()


func _setup() -> void:
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	_cf = get_tree().get_first_node_in_group("confiscation_service") as ConfiscationService
	_arrest = get_tree().get_first_node_in_group("arrest_service") as ArrestService
	_profile_sys = get_tree().get_first_node_in_group("profile_system") as ProfileSystem
	if _player == null or _cf == null or _arrest == null or _profile_sys == null:
		_fail("Spieler/Phase-29-Systeme fehlen")
		return
	Game.money = 200000
	Game.clear_wanted()
	Game.profile_points = 0.0
	Game.profile_irredeemable = false
	# Decay für exakte Punkte-Checks unterdrücken (Karenz läuft nie ab);
	# der Decay-Check setzt _last_crime_time selbst auf die Vergangenheit.
	Game._last_crime_time = 1e12
	Game.profile_changed.connect(func(_t: int) -> void: _signal_count += 1)
	_player.global_position = TRACK
	_player.health = 100.0
	_ok("Spieler + ConfiscationService/ArrestService/ProfileSystem bereit")


func _reset_profile() -> void:
	Game.profile_points = 0.0
	Game.profile_irredeemable = false


# ------------------------------------------------------------
# Mathe
# ------------------------------------------------------------

func _check_profile_math() -> void:
	var t := ProfileLib.tier_for_points
	if t.call(0.0, false) != ProfileLib.Tier.PROFESSIONAL or t.call(40.0, false) != ProfileLib.Tier.HARDENED \
			or t.call(90.0, false) != ProfileLib.Tier.VIOLENT or t.call(150.0, false) != ProfileLib.Tier.PSYCHO \
			or t.call(220.0, false) != ProfileLib.Tier.IRREDEEMABLE:
		_fail("Profil-Schwellen falsch (0/40/90/150/220)")
		return
	if t.call(0.0, true) != ProfileLib.Tier.IRREDEEMABLE:
		_fail("Irredeemable-Lock hat keinen Vorrang")
		return
	if ProfileLib.tier_name(ProfileLib.Tier.PSYCHO) != "Psycho" or not ProfileLib.reaches_irredeemable(220.0) \
			or ProfileLib.reaches_irredeemable(219.0):
		_fail("tier_name/reaches_irredeemable falsch")
		return
	_ok("Profil-Mathe OK (5 Stufen, Schwellen 0/40/90/150/220, Lock)")


func _check_effect_math() -> void:
	if not ProfileLib.can_surrender(ProfileLib.Tier.VIOLENT) or ProfileLib.can_surrender(ProfileLib.Tier.PSYCHO):
		_fail("can_surrender falsch (≤Violent ja, ab Psycho nein)")
		return
	if not ProfileLib.can_arrest(ProfileLib.Tier.VIOLENT) or ProfileLib.can_arrest(ProfileLib.Tier.IRREDEEMABLE):
		_fail("can_arrest falsch (≤Violent ja, ab Psycho nein)")
		return
	if ProfileLib.lethal_star(ProfileLib.Tier.PROFESSIONAL) != 2 or ProfileLib.lethal_star(ProfileLib.Tier.HARDENED) != 2 \
			or ProfileLib.lethal_star(ProfileLib.Tier.VIOLENT) != 1 or ProfileLib.lethal_star(ProfileLib.Tier.IRREDEEMABLE) != 1:
		_fail("lethal_star falsch (Prof/Hard ab 2★, Violent+ ab 1★)")
		return
	if ConfiscationLib.release_cost() != 150:
		_fail("Asservatenkammer-Gebühr falsch (€150)")
		return
	_ok("Effekt-Mathe OK (Ergeben/Verhaftung ≤Violent, tödlich Prof 2★/Violent 1★, €150)")


func _check_surrender_math() -> void:
	var s := ArrestLib.can_surrender
	if not s.call(1, ProfileLib.Tier.PROFESSIONAL, 3.0, 0.0, false):
		_fail("Ergeben-Basisfall falsch (1★, 3 m, Stillstand)")
		return
	if s.call(3, ProfileLib.Tier.PROFESSIONAL, 3.0, 0.0, false) or s.call(0, ProfileLib.Tier.PROFESSIONAL, 3.0, 0.0, false):
		_fail("Ergeben bei 3★/0★ fälschlich möglich")
		return
	if s.call(1, ProfileLib.Tier.PSYCHO, 3.0, 0.0, false) or s.call(1, ProfileLib.Tier.PROFESSIONAL, 3.0, 0.0, true):
		_fail("Ergeben trotz Psycho/Cop-Treffer möglich")
		return
	if s.call(1, ProfileLib.Tier.PROFESSIONAL, 5.0, 0.0, false) or s.call(1, ProfileLib.Tier.PROFESSIONAL, 3.0, 2.0, false):
		_fail("Ergeben zu weit/zu schnell fälschlich möglich")
		return
	_ok("Ergeben-Mathe OK (1–2★, ≤4 m, Stillstand, ≤Violent, kein Cop-Treffer)")


# ------------------------------------------------------------
# Game-Profil-Logik
# ------------------------------------------------------------

func _check_profile_escalation() -> void:
	_signal_count = 0
	Game.add_profile(40.0)
	if Game.profile_tier() != ProfileLib.Tier.HARDENED or _signal_count != 1:
		_fail("Profil-Aufstieg/Signal falsch (tier=%d, signals=%d)" % [Game.profile_tier(), _signal_count])
		return
	_ok("Profil-Aufstieg OK (40 Punkte → Hardened, profile_changed einmal)")


func _check_kill_points() -> void:
	Game.report_kill(true)    # +15 (Cop)
	Game.report_kill(false)   # +10 (Zivilist)
	if absf(Game.profile_points - 65.0) > 0.01:
		_fail("Kill-Punkte falsch (erwartet 65, bekam %.1f)" % Game.profile_points)
		return
	_ok("Kill-Punkte OK (Cop +15, Zivilist +10 → 65)")


func _check_irredeemable_lock() -> void:
	Game.add_profile(200.0)   # 265 ≥ 220 → permanent
	if not Game.profile_irredeemable or Game.profile_tier() != ProfileLib.Tier.IRREDEEMABLE:
		_fail("Irredeemable nicht erreicht (points=%.1f)" % Game.profile_points)
		return
	Game.add_profile(-100.0)  # muss ignoriert werden
	var locked := absf(Game.profile_points - 265.0) <= 0.01
	_reset_profile()
	if not locked:
		_fail("Irredeemable nicht permanent (Punkte änderten sich)")
		return
	_ok("Irredeemable-Lock OK (ab 220 permanent, kein Abstieg mehr)")


func _check_clean_decay() -> void:
	Game.profile_points = 50.0
	Game._last_crime_time = -100.0   # Karenz lange vorbei
	Game._tick_profile_decay(1.0)
	if absf(Game.profile_points - 49.0) > 0.01:
		_fail("Sauberer Decay falsch (erwartet 49, bekam %.1f)" % Game.profile_points)
		return
	Game.add_crime(25.0)             # wanted 1 → kein Decay + Karenz
	Game._tick_profile_decay(1.0)
	var blocked := absf(Game.profile_points - 49.0) <= 0.01
	Game.clear_wanted()
	_reset_profile()
	Game._last_crime_time = 1e12     # Decay wieder unterdrücken
	if not blocked:
		_fail("Decay trotz Wanted/Karenz aktiv")
		return
	_ok("Clean-Decay OK (−1/s bei sauberer Zeit, kein Decay bei Wanted/Karenz)")


# ------------------------------------------------------------
# Waffen-Beschlagnahmung + Asservatenkammer
# ------------------------------------------------------------

func _confiscate_setup() -> void:
	_player.global_position = TRACK
	_player.health = 100.0
	var ws := _player.get_weapon_system()
	var w := ModuleLibrary.build_default_pistol()
	w.current_ammo = 12
	ws.equip(w)
	_cf.confiscate(_player)
	_ok("Konfiskation ausgelöst (Pistole mit 12 Schuss in der Hand)")


func _check_confiscated() -> void:
	var ws := _player.get_weapon_system()
	if ws.weapon != null:
		_fail("Waffe nach Konfiskation noch in der Hand")
		return
	if not _cf.has_weapon():
		_fail("ConfiscationService hält keine Waffe")
		return
	var d := _cf.get_weapon_data()
	if int(d.get("ammo", -1)) != 0:
		_fail("Konfiszierte Munition nicht auf 0 (GTA V: Ammo weg)")
		return
	_ok("Konfiskation OK (Fäuste, Waffe in Asservatenkammer, Ammo 0)")


func _check_evidence_spot() -> void:
	var spot: EvidenceSpot = null
	for c in _cf.get_children():
		if c is EvidenceSpot:
			spot = c
	if spot == null:
		_fail("Kein EvidenceSpot gespawnt")
		return
	if spot.collision_layer != 32:
		_fail("EvidenceSpot nicht auf Interact-Layer 32")
		return
	if spot.global_position.distance_to(STATION_MITTE) > 60.0:
		_fail("EvidenceSpot nicht an der nächsten Wache (%s)" % str(spot.global_position))
		return
	if not spot.get_interact_hint().contains("150"):
		_fail("EvidenceSpot-Hint ohne Gebühr")
		return
	_ok("Asservatenkammer OK (Spot Layer 32 an Wache Mitte, Hint €150)")


func _check_retrieve() -> void:
	Game.money = 100   # zu wenig für €150
	_cf.pay_retrieve()
	if not _cf.has_weapon():
		_fail("Waffe trotz zu wenig Geld freigegeben")
		return
	Game.money = 1000
	_cf.pay_retrieve()
	var ws := _player.get_weapon_system()
	if _cf.has_weapon() or ws.weapon == null:
		_fail("Auslösen fehlgeschlagen (Kammer leer / Waffe nicht equippt)")
		return
	if Game.money != 850 or ws.weapon.current_ammo != 0:
		_fail("Auslösen falsch (Geld %d, Ammo %d)" % [Game.money, ws.weapon.current_ammo])
		return
	ws.unequip()
	_ok("Auslösen OK (€150 → Waffe equippt mit 0 Ammo, zu wenig Geld blockiert)")


func _check_confiscation_roundtrip() -> void:
	var ws := _player.get_weapon_system()
	ws.equip(ModuleLibrary.build_default_pistol())
	_cf.confiscate(_player)
	var d := Game.get_phase29_save_data()
	var snap: Dictionary = d.get("confiscation", {})
	if not bool(snap.get("active", false)):
		_fail("phase29-Save: Konfiskation nicht aktiv")
		return
	_cf.pay_retrieve()   # leeren (Geld reicht: 850)
	ws.unequip()
	Game.apply_phase29_save_data({"profile": {}, "confiscation": snap})
	if not _cf.has_weapon():
		_fail("phase29-Load stellt konfiszierte Waffe nicht wieder her")
		return
	Game.money = 1000
	_cf.pay_retrieve()
	ws.unequip()
	_ok("Konfiskation-Roundtrip OK (Save-Snapshot → Load → Auslösen)")


# ------------------------------------------------------------
# Ergeben (Surrender)
# ------------------------------------------------------------

func _surrender_setup() -> void:
	_reset_profile()
	Game.clear_wanted()
	_player.global_position = TRACK
	_player.velocity = Vector3.ZERO
	_player.health = 100.0
	_player.get_weapon_system().unequip()   # Fäuste
	_cop = NpcAI.new()
	_cop.is_police = true
	_world.add_child(_cop)
	_cop.global_position = TRACK + Vector3(2.0, 0.1, 0)
	Game.add_crime(25.0)   # 1★
	_ok("Ergeben-Setup: Officer 2 m, 1★, Fäuste, Stillstand")


func _check_surrender() -> void:
	_money_before = Game.money
	var times0 := _arrest.get_times()
	if not _arrest.try_surrender():
		_fail("Ergeben fehlgeschlagen (Basisfall)")
		return
	if _arrest.get_times() != times0 + 1 or Game.wanted_level != 0:
		_fail("Ergeben ≠ sofort Busted (times/wanted)")
		return
	if Game.money != _money_before - 100:
		_fail("Ergeben-Kaution falsch (erwartet −100)")
		return
	if _player.global_position.distance_to(STATION_MITTE) > 60.0:
		_fail("Ergeben-Respawn nicht am Revier")
		return
	_ok("Ergeben OK (sofort Busted ohne Countdown, €100, Revier, Wanted 0)")


func _rearm_wanted(level_heat: float) -> void:
	Game.clear_wanted()
	_player.global_position = TRACK
	_player.velocity = Vector3.ZERO
	_player.health = 100.0
	_cop.global_position = TRACK + Vector3(2.0, 0.1, 0)
	Game.add_crime(level_heat)


func _check_surrender_weapon_block() -> void:
	_rearm_wanted(25.0)
	_player.get_weapon_system().equip(ModuleLibrary.build_default_pistol())
	var times0 := _arrest.get_times()
	if _arrest.try_surrender() or _arrest.get_times() != times0:
		_fail("Ergeben mit Waffe in der Hand möglich")
		return
	_player.get_weapon_system().unequip()
	_ok("Ergeben-Block Waffe OK (erst holstern)")


func _check_surrender_level_block() -> void:
	_rearm_wanted(65.0)   # 3★
	var times0 := _arrest.get_times()
	if _arrest.try_surrender() or _arrest.get_times() != times0:
		_fail("Ergeben bei 3★ möglich")
		return
	_ok("Ergeben-Block 3★ OK (nur 1–2★)")


func _check_surrender_cophurt_block() -> void:
	_rearm_wanted(25.0)
	Game.police_hurt.emit()   # wie ein Cop-Treffer
	var times0 := _arrest.get_times()
	if _arrest.try_surrender() or _arrest.get_times() != times0:
		_fail("Ergeben nach Cop-Treffer möglich")
		return
	Game.clear_wanted()   # Reset _cop_hurt im nächsten Tick
	_ok("Ergeben-Block Cop-Treffer OK (police_hurt sperrt Ergeben)")


func _check_surrender_profile_block() -> void:
	_rearm_wanted(25.0)
	Game.profile_points = 150.0   # Psycho
	var times0 := _arrest.get_times()
	if _arrest.try_surrender() or _arrest.get_times() != times0:
		_fail("Ergeben als Psycho möglich")
		return
	_ok("Ergeben-Block Profil OK (ab Psycho kein Ergeben)")


func _check_arrest_profile_gate() -> void:
	# Psycho: auch die normale Festnahme ist aus (Polizei schießt tödlich).
	_player.global_position = TRACK
	_player.velocity = Vector3.ZERO
	_cop.global_position = TRACK + Vector3(2.0, 0.1, 0)
	var times0 := _arrest.get_times()
	_arrest._countdown = 0.0
	_arrest._evaluate(5.0)   # würde als Professional sofort busted
	if _arrest.get_times() != times0 or _arrest.get_countdown() > 0.0:
		_fail("can_arrest-Gate: Psycho wurde trotzdem verhaftet")
		return
	_reset_profile()
	Game.clear_wanted()
	_cop.global_position = TRACK + Vector3(200.0, 0.1, 200.0)   # weg für den Rest
	_ok("Profil-Gate OK (Psycho: keine Verhaftung, countdown bleibt 0)")


# ------------------------------------------------------------
# HUD + Persistenz + Welt
# ------------------------------------------------------------

func _check_profile_hud() -> void:
	var lbl := _profile_sys.get_label()
	Game.add_profile(40.0)   # Hardened
	if not lbl.visible or not lbl.text.contains("Hardened"):
		_fail("Profil-HUD zeigt Hardened nicht ('%s', visible=%s)" % [lbl.text, str(lbl.visible)])
		return
	_reset_profile()
	_profile_sys._refresh()
	if lbl.visible:
		_fail("Profil-HUD bei Professional nicht ausgeblendet")
		return
	_ok("Profil-HUD OK (Slot 660: ab Hardened sichtbar, Professional aus)")


func _check_profile_roundtrip() -> void:
	Game.profile_points = 120.0
	Game.profile_irredeemable = false
	var d := Game.get_phase29_save_data()
	var prof: Dictionary = d.get("profile", {})
	if absf(float(prof.get("points", 0.0)) - 120.0) > 0.01:
		_fail("phase29-Save: Profil-Punkte falsch")
		return
	Game.apply_phase29_save_data({"profile": {"points": 10.0, "irredeemable": true}, "confiscation": {}})
	if Game.profile_tier() != ProfileLib.Tier.IRREDEEMABLE:
		_fail("phase29-Load: Irredeemable-Flag nicht übernommen")
		return
	_reset_profile()
	_ok("Profil-Roundtrip OK (Punkte + Irredeemable-Flag im Save)")


func _check_world() -> void:
	if not InputMap.has_action("surrender"):
		_fail("Input-Action surrender fehlt (Y)")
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
	if not save.has("phase29"):
		_fail("phase29 fehlt im Gesamt-Save")
		return
	_ok("Welt-Integration OK (Gruppen, surrender-Action, Save-Key phase29)")


func _finish() -> void:
	if _failures.is_empty():
		print("[P29] PASS — alle Checks grün (Criminal-Profile, Asservatenkammer, Ergeben, Polizei-Aggressivität)")
		get_tree().quit(0)
	else:
		print("[P29] FAIL — %d Fehler" % _failures.size())
		get_tree().quit(1)
