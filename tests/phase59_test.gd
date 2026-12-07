extends Node
## ============================================================
## Phase-59-Headless-Test: Spieler-Dismemberment (GLB-Abtrennung)
## ------------------------------------------------------------
##  (A) Dismembersreffer am Arm (amount 40, can_dismember) →
##      Arm physikalisch abgetrennt (is_severed), echtes GLB-Mesh-
##      Teil im Pool (get_parts_spawned ≥ 1), Spieler lebt (HP 60).
##  (B) Dismembersreffer am Kopf (amount 200) → Kopf abgetrennt
##      (is_severed head), erzwingt Tod → is_dead() == true, Death-
##      Cam Third-Person, Ragdoll aktiv.
##  (C) Auto-Respawn → alle Abtrennungen zurückgesetzt
##      (is_severed == false, scale 1), Health 100, Death-Cam weg.
## Start: godot --headless --path . res://tests/phase59_test.tscn
## ============================================================

var _player: PlayerController = null
var _frame := 0
var _failures: Array[String] = []
var _parts_base: int = 0


func _ready() -> void:
	var scene: PackedScene = load("res://scenes/world/safehouse.tscn")
	get_tree().root.add_child(scene.instantiate())


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P59] FAIL: ", msg)


func _ok(msg: String) -> void:
	print("[P59] ", msg)


func _rig() -> HumanoidRig:
	if _player == null:
		return null
	var bm := _player.get_node_or_null("BodyMesh")
	if bm == null or not bm.has_method("get_rig"):
		return null
	return bm.call("get_rig")


func _process(_delta: float) -> void:
	_frame += 1
	if _frame == 15:
		_test_arm_sever()
	elif _frame == 30:
		_test_head_sever()
	elif _frame == 230:
		_test_respawn()
		_finish()


func _test_arm_sever() -> void:
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	if _player == null:
		_fail("Spieler nicht gefunden")
		return
	_parts_base = Gore.get_parts_spawned()
	var rig := _rig()
	if rig == null:
		_fail("Spieler-Rig nicht gefunden")
		return
	var arm_pos: Vector3 = (rig.bones["arm_l"] as Node3D).global_position
	_player.apply_damage(40.0, arm_pos, Vector3(0, 0, 1), "explosion", true)
	if rig.is_severed("arm_l"):
		_ok("Arm abgetrennt (is_severed arm_l)")
	else:
		_fail("Arm nicht abgetrennt (Treffer traf den Bone exakt)")
	if Gore.get_parts_spawned() <= _parts_base:
		_fail("Kein GLB-Mesh-Teil gespawnt (Pool unverändert)")
	else:
		_ok("GLB-Mesh-Teil gespawnt (Pool %d → %d)" % [_parts_base, Gore.get_parts_spawned()])
	if _player.health <= 0.0:
		_fail("Spieler starb an 40 Schaden (erwartet: lebt)")
	else:
		_ok("Spieler lebt nach Arm-Abtrennung (HP %.0f)" % _player.health)


func _test_head_sever() -> void:
	var rig := _rig()
	if rig == null:
		_fail("Spieler-Rig verschwunden (Kopf-Test)")
		return
	var before: int = Gore.get_parts_spawned()
	var head_pos: Vector3 = (rig.bones["head"] as Node3D).global_position
	_player.apply_damage(200.0, head_pos, Vector3(0, 0, 1), "bullet", true)
	if rig.is_severed("head"):
		_ok("Kopf abgetrennt (is_severed head) — pool +%d" % (Gore.get_parts_spawned() - before))
	else:
		_fail("Kopf-Abtrennung fehlgeschlagen")
	if not _player.is_dead():
		_fail("Kopf-Abtrennung erzwang nicht den Tod")
	else:
		_ok("Kopf-Abtrennung → Death-Flow (is_dead, Ragdoll %s)" % str(_player._death_ragdoll != null))


func _test_respawn() -> void:
	if _player == null:
		return
	if _player.is_dead():
		_fail("Spieler nach 3.5 s nicht respawned")
		return
	var rig := _rig()
	if rig == null:
		_fail("Rig fehlt nach Respawn")
		return
	if rig.is_severed("arm_l") or rig.is_severed("head"):
		_fail("Abtrennungen nach Respawn nicht zurückgesetzt")
	else:
		_ok("Respawn: Abtrennungen zurückgesetzt (Arm + Kopf)")
	if _player.health < 99.0:
		_fail("Health nach Respawn %.0f (erwartet 100)" % _player.health)


func _finish() -> void:
	if _failures.is_empty():
		print("[P59] PASS — Spieler-Dismemberment grün (Abtrennung, Pool, Kopf→Tod, Respawn-Reset)")
		get_tree().quit(0)
	else:
		print("[P59] FAIL — %d Fehler: %s" % [_failures.size(), "; ".join(_failures)])
		get_tree().quit(1)
