extends Node
## ============================================================
## Phase-60-Headless-Test: GTA-gerechte Polizei-Zielwahl
## ------------------------------------------------------------
##  (A) Ohne Bewaffnete: Polizei zielt auf den Spieler.
##  (B) Zwei Gang-Mitglieder (ANGRIFF) 8/14 m entfernt →
##      der NÄHERE Bewaffnete wird Ziel (nicht der Spieler).
##  (C) Bewaffnete verlässt ANGRIFF → Polizei fällt zurück auf Spieler.
##  (D) Bewaffnete > 45 m außerhalb Aggro-Reichweite → Spieler.
##  (E) Shoot-Ray enthält NPC-Ebene (1|2|8).
## Start: godot --headless --path . res://tests/phase60_test.tscn
## ============================================================

var _frame := 0
var _failures: Array[String] = []
var _pool: NpcPool = null
var _police: NpcAI = null
var _player: Node3D = null
var _gang1: NpcAI = null
var _gang2: NpcAI = null


func _ready() -> void:
	var scene: PackedScene = load("res://scenes/world/safehouse.tscn")
	add_child(scene.instantiate())


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P60] FAIL: ", msg)


func _ok(msg: String) -> void:
	print("[P60] ", msg)


func _process(_delta: float) -> void:
	_frame += 1
	if _frame == 15:
		_setup()
	elif _frame == 20:
		_check_no_armed()
	elif _frame == 25:
		_check_armed_preferred()
	elif _frame == 30:
		_check_armed_out_of_range()
	elif _frame == 35:
		_check_shoot_mask()
	elif _frame == 225:
		_finish()


func _setup() -> void:
	_player = get_tree().get_first_node_in_group("player") as Node3D
	if _player == null:
		_fail("Spieler nicht gefunden")
		return
	_pool = NpcPool.new()
	add_child(_pool)
	var p := _player.global_position
	_police = _pool.spawn_npc(p + Vector3(6, 0.1, 0), true)
	_police._player = _player
	_gang1 = _pool.spawn_npc(p + Vector3(8, 0.1, 0), false)
	_gang1.is_gang = true
	_gang1.state = NpcAI.State.ANGRIFF
	_gang2 = _pool.spawn_npc(p + Vector3(14, 0.1, 0), false)
	_gang2.is_gang = true
	_gang2.state = NpcAI.State.ANGRIFF


func _check_no_armed() -> void:
	if _police == null:
		return
	var g1 := _gang1.state
	_gang1.state = NpcAI.State.ALLTAG
	_gang2.state = NpcAI.State.ALLTAG
	var t := _police._pick_police_target()
	if t == _player:
		_ok("Zielwahl OK: ohne Bewaffnete -> Spieler")
	else:
		_fail("Ziel nicht Spieler ohne Bewaffnete (got %s)" % str(t != null))
	_gang1.state = g1
	_gang2.state = NpcAI.State.ANGRIFF


func _check_armed_preferred() -> void:
	if _police == null:
		return
	_gang1.state = NpcAI.State.ANGRIFF
	var t := _police._pick_police_target()
	if t == _gang1:
		_ok("Zielwahl OK: näherer Bewaffneter (8 m) vor Spieler")
	elif t == _gang2:
		_fail("Entfernterer Bewaffneter (14 m) gewählt (näherer bevorzugt)")
	else:
		_fail("Ziel nicht der Bewaffnete (got Spieler=%s)" % str(t == _player))


func _check_armed_out_of_range() -> void:
	if _police == null:
		return
	_gang1.global_position = _player.global_position + Vector3(60, 0.1, 0)
	_gang2.global_position = _player.global_position + Vector3(80, 0.1, 0)
	var t := _police._pick_police_target()
	if t == _player:
		_ok("Zielwahl OK: Bewaffnete > 45 m ausser Reichweite -> Spieler")
	else:
		_fail("Ausser Reichweite trotzdem Bewaffneter gewählt")
	_gang1.global_position = _player.global_position + Vector3(8, 0.1, 0)
	_gang2.global_position = _player.global_position + Vector3(14, 0.1, 0)


func _check_shoot_mask() -> void:
	if _police == null:
		return
	if (_police._shoot_ray.collision_mask & 8) != 0:
		_ok("Shoot-Ray enthält NPC-Ebene (1|2|8)")
	else:
		_fail("Shoot-Ray ohne NPC-Ebene — Polizei trifft Bewaffnete nie")


func _finish() -> void:
	if _failures.is_empty():
		print("[P60] PASS — Polizei-Zielwahl grün (Bewaffnete zuerst, Fallback Spieler)")
		get_tree().quit(0)
	else:
		print("[P60] FAIL — %d Fehler: %s" % [_failures.size(), "; ".join(_failures)])
		get_tree().quit(1)
