extends Node
## ============================================================
## Phase-56-Headless-Test: Spielertod = physikalisches Leichen-Event
## ------------------------------------------------------------
##  (A) Lethaler Treffer tötet (is_dead), Third-Person-Kamera
##      springt auf (eigenes Leichenbild, GTA-Wasted),
##      GLB-Rig bleibt sichtbar, Ragdoll erworben + aktiv.
##  (B) Ragdoll-Physik: Body bewegt sich (Impuls+Impulsgröße),
##      Skelett-Drive: Kopf-Knochen folgt dem Kopf-Body (<8 cm).
##  (C) Auto-Respawn (Timer 2.0 s): Health 100, Ragdoll zurück
##      im Pool, Pose-Overrides gelöst (Kopf nahe Ruhepose),
##      Kamera-Modus zurück auf FIRST_PERSON.
## Start: godot --headless --path . res://tests/phase56_test.tscn
## ============================================================

var _player: PlayerController = null
var _frame := 0
var _failures: Array[String] = []
var _rag_body_pos: Vector3 = Vector3.ZERO
var _base_active: int = 0


func _ready() -> void:
	print("[P56] Lade Safehouse-Szene …")
	var scene: PackedScene = load("res://scenes/world/safehouse.tscn")
	var world: Node3D = scene.instantiate()
	add_child(world)


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P56] FAIL: ", msg)


func _ok(msg: String) -> void:
	print("[P56] ", msg)


func _process(_delta: float) -> void:
	_frame += 1
	if _frame == 15:
		_kill_player()
	elif _frame == 22:
		_check_death_state()
	elif _frame == 70:
		_check_physics()
	elif _frame == 190:
		_check_respawn()
		_check_third_person_death_cancels_hidden_viewmodel()
		_finish()


func _kill_player() -> void:
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	if _player == null:
		_fail("Spieler in Safehouse-Szene nicht gefunden")
		return
	_base_active = Gore.get_active_ragdoll_count()
	var hit := _player.global_position + Vector3.UP * 1.1
	_player.apply_damage(500.0, hit, Vector3(0, 0, 1), "bullet", false)
	if _player.is_dead():
		_ok("Lethaler Treffer → Spieler tot")
	else:
		_fail("Spieler überlebte 500 Schaden")


func _check_death_state() -> void:
	if _player == null:
		return
	if not _player.is_dead():
		_fail("is_dead == false nach Treffer")
		return
	if _player.cam_mode != PlayerController.CamMode.THIRD_PERSON_STANDARD:
		_fail("Kamera springt nicht auf Third-Person (cam_mode=%d)" % int(_player.cam_mode))
	else:
		_ok("Death-Cam: Third-Person OK")
	var rag: Ragdoll = _player._death_ragdoll
	if rag == null:
		_fail("Spieler-Ragdoll: nichts erworben")
		return
	if not rag.active:
		_fail("Spieler-Ragdoll nicht aktiv")
	if Gore.get_active_ragdoll_count() <= _base_active:
		_fail("Ragdoll-Pool zählt nicht hoch (vorher %d, jetzt %d)" % [_base_active, Gore.get_active_ragdoll_count()])
	var rig: HumanoidRig = null
	var bm := _player.get_node_or_null("BodyMesh")
	if bm != null and bm.has_method("get_rig"):
		rig = bm.call("get_rig")
	if rig == null:
		_fail("Spieler-Rig nicht gefunden")
		return
	if not rig.visible:
		_fail("Spieler-Rig unsichtbar (GLB-Skelett-Drive soll sichtbar bleiben)")
	else:
		_ok("GLB-Spielerkörper sichtbar (Skelett-Drive)")
	_rag_body_pos = rag.bones["body"].global_position


func _check_physics() -> void:
	if _player == null:
		return
	var rag: Ragdoll = _player._death_ragdoll
	if rag == null:
		_fail("Spieler-Ragdoll verschwunden (sollte bis Respawn leben)")
		return
	var moved: float = rag.bones["body"].global_position.distance_to(_rag_body_pos)
	if moved < 0.02:
		_fail("Spieler-Ragdoll bewegte sich nicht (moved=%.3f m)" % moved)
	else:
		_ok("Ragdoll-Physik OK (Body bewegt %.2f m)" % moved)
	# Skelett-Follow: Kopf-Knochen ≈ Kopf-Body (Weltkoordinaten).
	var bm := _player.get_node_or_null("BodyMesh")
	var rig: HumanoidRig = bm.call("get_rig") if bm != null else null
	if rig == null:
		_fail("Spieler-Rig nicht gefunden (Follow-Check)")
		return
	var skeleton: Skeleton3D = rig.get_skeleton()
	if skeleton == null:
		_fail("Spieler-Skelett nicht gefunden")
		return
	var head_idx := skeleton.find_bone("Cabeca")
	if head_idx < 0:
		_fail("Cabeca-Bone nicht gefunden")
		return
	var head_world := skeleton.global_transform * skeleton.get_bone_global_pose(head_idx)
	var d := head_world.origin.distance_to(rag.bones["head"].global_position)
	if d > 0.08:
		_fail("Kopf-Knochen folgt dem Body nicht (Abstand %.3f m)" % d)
	else:
		_ok("Skelett-Drive OK (Kopf auf Body, Abstand %.3f m)" % d)


func _check_respawn() -> void:
	if _player == null:
		return
	if _player.is_dead():
		_fail("Spieler nach 3 s nicht respawned")
		return
	if _player.health < 99.0:
		_fail("Health nach Respawn %.0f (erwartet 100)" % _player.health)
	if _player.cam_mode != PlayerController.CamMode.FIRST_PERSON:
		_fail("Kamera nach Respawn nicht FIRST_PERSON (cam_mode=%d)" % int(_player.cam_mode))
	else:
		_ok("Respawn: Health 100 + Kamera-Modus wiederhergestellt")
	if _player._death_ragdoll != null:
		_fail("Respawn: Spieler-Ragdoll nicht freigegeben")
	elif Gore.get_active_ragdoll_count() > _base_active:
		_fail("Respawn: Ragdoll-Pool zählt hoch (vorher %d, jetzt %d)" % [_base_active, Gore.get_active_ragdoll_count()])
	else:
		_ok("Respawn: Ragdoll zurück im Pool")
	var bm := _player.get_node_or_null("BodyMesh")
	var rig: HumanoidRig = bm.call("get_rig") if bm != null else null
	if rig != null:
		var skeleton: Skeleton3D = rig.get_skeleton()
		if skeleton != null:
			var idx := skeleton.find_bone("Cabeca")
			var pose := skeleton.get_bone_global_pose(idx)
			var rest := skeleton.get_bone_global_rest(idx)
			if pose.origin.distance_to(rest.origin) > 0.6:
				_fail("Pose-Overrides nicht gelöst (Kopf %.2f m von Ruhepose)" % pose.origin.distance_to(rest.origin))
			else:
				_ok("Respawn: Pose-Overrides gelöst (IDLE steuert wieder)")


func _check_third_person_death_cancels_hidden_viewmodel() -> void:
	if _player == null or _player.is_dead():
		_fail("Second death-cancel check needs the respawned player")
		return
	_player.cam_mode = PlayerController.CamMode.THIRD_PERSON_STANDARD
	_player._apply_cam_mode()
	var viewmodel := _player.get_node("CameraPivot/SpringArm3D/Camera3D/Viewmodel") as Viewmodel
	if not viewmodel.play_gesture():
		_fail("Could not seed a hidden first-person gesture before third-person death")
		return
	var hit := _player.global_position + Vector3.UP * 1.1
	_player.apply_damage(500.0, hit, Vector3(0, 0, 1), "bullet", false)
	if not _player.is_dead():
		_fail("Second lethal hit did not enter third-person death path")
		return
	var digits_hidden := true
	for digit in viewmodel._gesture_digits:
		digits_hidden = digits_hidden and not digit.visible
	if not viewmodel._action_kind.is_empty() or not digits_hidden:
		_fail("Third-person death left an invisible/frozen viewmodel action active")
	else:
		_ok("Third-person death cancels hidden viewmodel action")


func _finish() -> void:
	if _failures.is_empty():
		print("[P56] PASS — Spielertod-Physik grün (Death-Cam, Ragdoll, Skelett-Drive, Respawn)")
		get_tree().quit(0)
	else:
		print("[P56] FAIL — %d Fehler: %s" % [_failures.size(), "; ".join(_failures)])
		get_tree().quit(1)
