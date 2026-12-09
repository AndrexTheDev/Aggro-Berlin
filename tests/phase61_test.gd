extends Node
## ============================================================
## Phase-61-Headless-Test: Komfort-Audio (P38-Nachschlag)
## ------------------------------------------------------------
##  (A) SoundLib: IDS=43 inkl. splash / explosion_underwater /
##      grenade_throw; alle neuen Clips sind AudioStreamWAV 22050 Hz.
##  (B) Sound-Autoload: play_splash / play_explosion_underwater /
##      play_grenade_throw existieren und zählen Wiedergabezähler hoch.
##  (C) Explosions-Verdrahtung: Gore.explode() löst exakt einen
##      Explosions-Clip aus (Wasser-/Luft-Variante — Summe +1).
##  (D) Granatenwurf-Verdrahtung: _throw() spielt grenade_throw.
## Start: godot --headless --path . res://tests/phase61_test.tscn
## ============================================================

var _frame := 0
var _failures: Array[String] = []


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P61] FAIL: ", msg)


func _ok(msg: String) -> void:
	print("[P61] ", msg)


func _ready() -> void:
	var scene: PackedScene = load("res://scenes/world/safehouse.tscn")
	add_child(scene.instantiate())


func _process(_delta: float) -> void:
	_frame += 1
	if _frame == 15:
		_check_soundlib()
	elif _frame == 20:
		_check_autoload_methods()
	elif _frame == 25:
		_check_explode_wiring()
	elif _frame == 30:
		_check_grenade_wiring()
	elif _frame == 40:
		_finish()


func _check_soundlib() -> void:
	if SoundLib.IDS.size() != 43:
		_fail("SoundLib.IDS == %d (erwartet 43)" % SoundLib.IDS.size())
		return
	for id in ["splash", "explosion_underwater", "grenade_throw"]:
		if not SoundLib.IDS.has(id):
			_fail("SoundLib.IDS ohne Clip %s" % id)
			continue
		var s: Variant = SoundLib.build_all().get(id)
		if not (s is AudioStreamWAV):
			_fail("Clip %s kein WAV" % id)
			continue
		var wav := s as AudioStreamWAV
		if wav.mix_rate != 22050 or wav.data.size() <= 0:
			_fail("Clip %s ungültig (rate=%d, bytes=%d)" % [id, wav.mix_rate, wav.data.size()])
			continue
		_ok("Clip %s OK (%.1f KB)" % [id, wav.data.size() / 1024.0])


func _sound() -> Node:
	return get_node_or_null("/root/Sound")


func _count(id: String) -> int:
	var s := _sound()
	if s == null:
		return -1
	var counts: Dictionary = s.call("get_play_counts")
	return int(counts.get(id, 0))


func _check_autoload_methods() -> void:
	var s := _sound()
	if s == null:
		_fail("Sound-Autoload fehlt")
		return
	for m in ["play_splash", "play_explosion_underwater", "play_grenade_throw"]:
		if not s.has_method(m):
			_fail("Sound.%s fehlt" % m)
	# Zähler hochzählen durch Aufruf (headless sicher).
	var before_splash := _count("splash")
	var before_uw := _count("explosion_underwater")
	var before_throw := _count("grenade_throw")
	s.call("play_splash", Vector3.ZERO)
	s.call("play_explosion_underwater", Vector3.ZERO)
	s.call("play_grenade_throw", Vector3.ZERO)
	if _count("splash") > before_splash:
		_ok("play_splash zählt")
	else:
		_fail("play_splash zählt nicht")
	if _count("explosion_underwater") > before_uw:
		_ok("play_explosion_underwater zählt")
	else:
		_fail("play_explosion_underwater zählt nicht")
	if _count("grenade_throw") > before_throw:
		_ok("play_grenade_throw zählt")
	else:
		_fail("play_grenade_throw zählt nicht")


func _check_explode_wiring() -> void:
	var sum_before := _count("explosion") + _count("explosion_underwater")
	# Tief unter dem Boden, 1-m-Radius, 1.0 Schaden → keine NPCs/Props im Radius.
	Gore.explode(Vector3(0.0, -50.0, 0.0), 1.0, 0.0, 1.0)
	var sum_after := _count("explosion") + _count("explosion_underwater")
	if sum_after == sum_before + 1:
		_ok("Explosion-Verdrahtung OK (Unterwasser- oder Luft-Variante, Summe +1)")
	else:
		_fail("explode() löste keinen Explosions-Clip aus (vorher %d, nachher %d)" % [sum_before, sum_after])


func _check_grenade_wiring() -> void:
	var player := get_tree().get_first_node_in_group("player") as PlayerController
	if player == null:
		_fail("Spieler nicht gefunden (Granaten-Verdrahtung)")
		return
	var gs := player.get_grenades()
	if gs == null:
		_fail("Granatensystem fehlt")
		return
	gs.add_grenades(1)
	var before := _count("grenade_throw")
	gs.call("_throw")
	if _count("grenade_throw") > before:
		_ok("Granatenwurf-Verdrahtung OK (Whoosh gespielt)")
	else:
		_fail("Granatenwurf spielt keinen grenade_throw-Clip")


func _finish() -> void:
	if _failures.is_empty():
		print("[P61] PASS — Komfort-Audio grün (Splash, UW-Explosion, Granatenwurf)")
		get_tree().quit(0)
	else:
		print("[P61] FAIL — %d Fehler: %s" % [_failures.size(), "; ".join(_failures)])
		get_tree().quit(1)
