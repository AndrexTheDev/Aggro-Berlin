extends Node
## ============================================================
## Phase-30-Headless-Test: Justiz & Bewährung — Bewährung nach
## Busted (sauber bleiben = Profil-Bonus, Rückfall = Widerruf),
## Widerstand/Resisting Arrest (loslaufen im Countdown → +1★),
## Rehabilitation/Sozialstunden (Profil aktiv senken, Irredeemable
## gesperrt) + HUD/Persistenz/Welt-Integration.
## Start: godot --headless --path . res://tests/phase30_test.tscn
## ============================================================

var _frames: int = 0
var _world: Node = null
var _player: PlayerController = null
var _arrest: ArrestService = null
var _profile_sys: ProfileSystem = null
var _poi_svc: Node = null
var _cop: NpcAI = null
var _failures: Array[String] = []
var _signal_count: int = 0

const TRACK := Vector3(220, 1.0, 0)


func _ready() -> void:
	print("[P30] Lade Open World …")
	_world = load("res://scenes/world/world.tscn").instantiate()
	add_child(_world)


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P30] FAIL: ", msg)


func _ok(msg: String) -> void:
	print("[P30] ", msg)


func _process(_delta: float) -> void:
	_frames += 1
	match _frames:
		20: _setup()
		30: _check_probation_math()
		40: _check_resist_math()
		50: _check_rehab_math()
		60: _check_probation_start()
		70: _check_probation_violation()
		80: _check_probation_countdown()
		90: _check_probation_completion()
		100: _check_probation_irredeemable()
		110: _resist_setup()
		120: _check_resist()
		130: _check_resist_escalate()
		140: _check_resist_cooldown()
		150: _rehab_setup()
		160: _check_rehab()
		170: _check_rehab_irredeemable()
		180: _check_rehab_money_block()
		190: _check_probation_hud()
		200: _check_probation_roundtrip()
		210: _check_world()
		220: _finish()


func _setup() -> void:
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	_arrest = get_tree().get_first_node_in_group("arrest_service") as ArrestService
	_profile_sys = get_tree().get_first_node_in_group("profile_system") as ProfileSystem
	_poi_svc = get_tree().get_first_node_in_group("poi_service")
	if _player == null or _arrest == null or _profile_sys == null or _poi_svc == null:
		_fail("Spieler/Phase-30-Systeme fehlen")
		return
	Game.money = 200000
	Game.clear_wanted()
	Game.profile_points = 0.0
	Game.profile_irredeemable = false
	Game.probation_active = false
	Game.probation_remaining = 0.0
	# Profil-Decay für exakte Checks unterdrücken (Karenz läuft nie ab).
	Game._last_crime_time = 1e12
	Game.probation_changed.connect(func(_a: bool) -> void: _signal_count += 1)
	_player.global_position = TRACK
	_player.health = 100.0
	_ok("Spieler + ArrestService/ProfileSystem/POIService bereit")


func _reset_profile() -> void:
	Game.profile_points = 0.0
	Game.profile_irredeemable = false


func _set_wanted(level: int) -> void:
	Game.wanted_heat = float(level) * 20.0 + 10.0
	Game.wanted_level = level


# ------------------------------------------------------------
# Mathe
# ------------------------------------------------------------

func _check_probation_math() -> void:
	if ProbationLib.DURATION != 90.0 or ProbationLib.CLEAN_BONUS != 10.0:
		_fail("Bewährung-Konstanten falsch (90 s / −10)")
		return
	if ProbationLib.is_violation(0) or not ProbationLib.is_violation(1) or not ProbationLib.is_violation(3):
		_fail("is_violation falsch (0 nein, ≥1 ja)")
		return
	if not ProbationLib.hud_text(45.0).contains("Bewährung"):
		_fail("hud_text ohne Bewährung")
		return
	_ok("Bewährung-Mathe OK (90 s, Bonus −10, Rückfall ab 1★)")


func _check_resist_math() -> void:
	if ArrestLib.RESIST_COOLDOWN != 2.0:
		_fail("RESIST_COOLDOWN falsch (2 s)")
		return
	if absf(ArrestLib.resist_heat(1) - 50.0) > 0.01 or absf(ArrestLib.resist_heat(2) - 70.0) > 0.01:
		_fail("resist_heat falsch (1★→50, 2★→70)")
		return
	if absf(ArrestLib.resist_heat(4) - 100.0) > 0.01 or absf(ArrestLib.resist_heat(5) - 100.0) > 0.01:
		_fail("resist_heat cap falsch (5★/100)")
		return
	_ok("Widerstand-Mathe OK (+1★ Bandmitte, cap 5★, Cooldown 2 s)")


func _check_rehab_math() -> void:
	if RehabLib.COST != 80 or RehabLib.PROFILE_REDUCE != 20.0 or RehabLib.HOURS != 2.0:
		_fail("Rehab-Konstanten falsch (€80 / −20 / 2 h)")
		return
	if not RehabLib.can_rehab(false) or RehabLib.can_rehab(true) or RehabLib.rehab_cost() != 80:
		_fail("can_rehab/rehab_cost falsch (Irredeemable gesperrt)")
		return
	_ok("Rehab-Mathe OK (€80 → −20 Profil + 2 h, Irredeemable gesperrt)")


# ------------------------------------------------------------
# Bewährung — Game-Logik
# ------------------------------------------------------------

func _check_probation_start() -> void:
	_signal_count = 0
	Game.start_probation()
	if not Game.probation_active or absf(Game.probation_remaining - 90.0) > 0.01 or _signal_count != 1:
		_fail("Bewährung-Start falsch (active/90 s/Signal)")
		return
	_ok("Bewährung-Start OK (aktiv, 90 s, probation_changed einmal)")


func _check_probation_violation() -> void:
	Game.start_probation()
	_set_wanted(1)   # Rückfall
	Game._tick_probation(1.0)
	if Game.probation_active:
		_fail("Bewährung bei Rückfall nicht widerrufen")
		return
	Game.clear_wanted()
	_ok("Bewährung-Widerruf OK (Wanted >0 → sofort widerrufen)")


func _check_probation_countdown() -> void:
	Game.start_probation()
	Game.clear_wanted()
	Game._tick_probation(10.0)
	if not Game.probation_active or absf(Game.probation_remaining - 80.0) > 0.01:
		_fail("Bewährung-Countdown falsch (erwartet 80 s)")
		return
	_ok("Bewährung-Countdown OK (sauber −10 s → 80 s, weiter aktiv)")


func _check_probation_completion() -> void:
	Game.profile_points = 50.0
	Game.profile_irredeemable = false
	Game.start_probation()
	Game.clear_wanted()
	Game._tick_probation(100.0)   # 90 s sauber → Erfolg
	if Game.probation_active:
		_fail("Bewährung nach 90 s sauber nicht beendet")
		return
	if absf(Game.profile_points - 40.0) > 0.01:
		_fail("Bewährung-Bonus falsch (erwartet 50−10=40, bekam %.1f)" % Game.profile_points)
		return
	_reset_profile()
	_ok("Bewährung-Erfolg OK (90 s sauber → Profil −10)")


func _check_probation_irredeemable() -> void:
	Game.profile_points = 250.0
	Game.profile_irredeemable = true
	Game.start_probation()
	Game.clear_wanted()
	Game._tick_probation(100.0)
	if Game.probation_active or absf(Game.profile_points - 250.0) > 0.01:
		_fail("Bewährung-Bonus wirkt fälschlich bei Irredeemable")
		return
	_reset_profile()
	_ok("Bewährung Irredeemable OK (Bonus verpufft, Profil bleibt permanent)")


# ------------------------------------------------------------
# Widerstand / Resisting Arrest
# ------------------------------------------------------------

func _resist_setup() -> void:
	_reset_profile()
	Game.clear_wanted()
	Game.probation_active = false
	_player.global_position = TRACK
	_player.velocity = Vector3.ZERO
	_player.health = 100.0
	_player.get_weapon_system().unequip()
	_cop = NpcAI.new()
	_cop.is_police = true
	_world.add_child(_cop)
	_cop.global_position = TRACK + Vector3(2.0, 0.1, 0)
	_ok("Widerstand-Setup: Officer 2 m, Professional, zu Fuß")


func _resist_reset(level: int) -> void:
	Game.clear_wanted()
	_set_wanted(level)
	_player.global_position = TRACK
	_player.velocity = Vector3.ZERO
	_cop.global_position = TRACK + Vector3(2.0, 0.1, 0)
	_arrest._countdown = 1.5       # laufende Festnahme simulieren
	_arrest._resist_cooldown = 0.0


func _check_resist() -> void:
	_resist_reset(1)
	_player.velocity = Vector3(5.0, 0, 0)   # loslaufen
	_arrest._evaluate(0.5)
	if Game.wanted_level != 2:
		_fail("Widerstand gibt nicht +1★ (1★→2★, bekam %d)" % Game.wanted_level)
		return
	if _arrest._countdown != 0.0 or _arrest._resist_cooldown <= 0.0:
		_fail("Widerstand resettet Countdown/Cooldown nicht")
		return
	_ok("Widerstand OK (loslaufen im Countdown → 2★, Countdown abgebrochen)")


func _check_resist_escalate() -> void:
	_resist_reset(2)
	_player.velocity = Vector3(5.0, 0, 0)
	_arrest._evaluate(0.5)
	if Game.wanted_level != 3:
		_fail("Widerstand 2★→3★ falsch (bekam %d)" % Game.wanted_level)
		return
	_ok("Widerstand-Eskalation OK (2★→3★, danach tödlich)")


func _check_resist_cooldown() -> void:
	_resist_reset(1)
	_arrest._resist_cooldown = 2.0   # Sperre aktiv
	_player.velocity = Vector3(5.0, 0, 0)
	_arrest._evaluate(0.5)
	if Game.wanted_level != 1:
		_fail("Widerstand trotz Cooldown ausgelöst")
		return
	Game.clear_wanted()
	_cop.global_position = TRACK + Vector3(300.0, 0.1, 300.0)   # weg
	_ok("Widerstand-Cooldown OK (2 s Sperre verhindert Spam)")


# ------------------------------------------------------------
# Rehabilitation / Sozialstunden
# ------------------------------------------------------------

func _rehab_setup() -> void:
	_reset_profile()
	Game.clear_wanted()
	Game.probation_active = false
	Game._last_crime_time = 1e12   # Decay wieder unterdrücken
	_poi_svc._current = BerlinPOI.by_id("polizei_mitte")
	_ok("Rehab-Setup: Wache-Menü (Direktion Mitte)")


func _check_rehab() -> void:
	Game.profile_points = 60.0
	Game.money = 1000
	var dn := get_tree().get_first_node_in_group("day_night")
	var h0 := float(dn.call("get_total_hours")) if dn != null else 0.0
	_poi_svc._rehab()
	if absf(Game.profile_points - 40.0) > 0.01:
		_fail("Sozialstunden senken Profil nicht (60−20=40, bekam %.1f)" % Game.profile_points)
		return
	if Game.money != 920:
		_fail("Sozialstunden-Gebühr falsch (erwartet −80)")
		return
	if dn != null and absf(float(dn.call("get_total_hours")) - h0 - 2.0) > 0.01:
		_fail("Sozialstunden kosten keine 2 Spielstunden")
		return
	_ok("Sozialstunden OK (€80 → Profil −20, 2 h vergangen)")


func _check_rehab_irredeemable() -> void:
	Game.profile_points = 250.0
	Game.profile_irredeemable = true
	Game.money = 1000
	_poi_svc._rehab()
	if absf(Game.profile_points - 250.0) > 0.01 or Game.money != 1000:
		_fail("Sozialstunden wirken fälschlich bei Irredeemable")
		return
	_reset_profile()
	_ok("Sozialstunden Irredeemable OK (verweigert, kein Geld verbraucht)")


func _check_rehab_money_block() -> void:
	Game.profile_points = 60.0
	Game.money = 50   # zu wenig für €80
	_poi_svc._rehab()
	if absf(Game.profile_points - 60.0) > 0.01 or Game.money != 50:
		_fail("Sozialstunden bei zu wenig Geld nicht blockiert")
		return
	_reset_profile()
	Game.money = 200000
	_ok("Sozialstunden Geld-Block OK (€50 < €80 → abgelehnt)")


# ------------------------------------------------------------
# HUD + Persistenz + Welt
# ------------------------------------------------------------

func _check_probation_hud() -> void:
	var lbl := _profile_sys.get_probation_label()
	Game.start_probation()
	if not lbl.visible or not lbl.text.contains("Bewährung"):
		_fail("Bewährungs-HUD nicht sichtbar ('%s')" % lbl.text)
		return
	_set_wanted(1)
	Game._tick_probation(1.0)   # Widerruf
	if lbl.visible:
		_fail("Bewährungs-HUD nach Widerruf nicht ausgeblendet")
		return
	Game.clear_wanted()
	_ok("Bewährungs-HUD OK (Slot 690: aktiv sichtbar, Widerruf aus)")


func _check_probation_roundtrip() -> void:
	Game.start_probation()
	Game.probation_remaining = 45.0
	var d := Game.get_phase30_save_data()
	var prob: Dictionary = d.get("probation", {})
	if not bool(prob.get("active", false)) or absf(float(prob.get("remaining", 0.0)) - 45.0) > 0.01:
		_fail("phase30-Save: Bewährung falsch")
		return
	Game.apply_phase30_save_data({"probation": {"active": true, "remaining": 30.0}})
	if not Game.probation_active or absf(Game.probation_remaining - 30.0) > 0.01:
		_fail("phase30-Load: Bewährung nicht übernommen")
		return
	Game.apply_phase30_save_data({"probation": {"active": false, "remaining": 0.0}})
	if Game.probation_active:
		_fail("phase30-Load: inaktive Bewährung nicht übernommen")
		return
	_ok("Bewährung-Roundtrip OK (aktiv + Restzeit im Save)")


func _check_world() -> void:
	if not _poi_svc.has_method("_rehab"):
		_fail("POIService ohne _rehab")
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
	if not save.has("phase30"):
		_fail("phase30 fehlt im Gesamt-Save")
		return
	_ok("Welt-Integration OK (Sozialstunden-Button, Save-Key phase30)")


func _finish() -> void:
	if _failures.is_empty():
		print("[P30] PASS — alle Checks grün (Bewährung, Widerstand, Sozialstunden, HUD/Persistenz)")
		get_tree().quit(0)
	else:
		print("[P30] FAIL — %d Fehler" % _failures.size())
		get_tree().quit(1)
