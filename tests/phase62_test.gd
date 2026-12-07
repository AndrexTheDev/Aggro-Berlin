extends Node
## ============================================================
## Phase-62-Headless-Test: Schnittkanten-Cap am abgetrennten GLB-Teil
## ------------------------------------------------------------
##  (A) add_cut_cap() am Spieler-Arm: erzeugter Teil-Body bekommt
##      genau einen "CutCap"-Kindknoten (MeshInstance3D, sichtbar,
##      CylinderMesh, Radius>0).
##  (B) Replace-Semantik: zweiter add_cut_cap-Aufruf ersetzt den
##      ersten (genau 1 CutCap am Body).
##  (C) Material beidseitig (CULL_DISABLED).
##  (D) Spieler-Sever (wie P59): spawned Part trägt per Runner
##      sichtbar keinen offenen Innenraum — CutCap sitzt am Body.
## Start: godot --headless --path . res://tests/phase62_test.tscn
## ============================================================

var _frame := 0
var _failures: Array[String] = []


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P62] FAIL: ", msg)


func _ok(msg: String) -> void:
	print("[P62] ", msg)


func _ready() -> void:
	var scene: PackedScene = load("res://scenes/world/safehouse.tscn")
	add_child(scene.instantiate())


func _process(_delta: float) -> void:
	_frame += 1
	if _frame == 15:
		_check_add_cut_cap_unit()
	elif _frame == 30:
		_check_player_sever_cut_cap()
	elif _frame == 40:
		_finish()


func _check_add_cut_cap_unit() -> void:
	var body := RigidBody3D.new()
	add_child(body)
	var cap1 := Gore.add_cut_cap(body, 0.05)
	if cap1 == null:
		_fail("add_cut_cap lieferte null")
		body.queue_free()
		return
	var caps := _count_caps(body)
	if caps == 1:
		_ok("CutCap erzeugt (1 Kind, Radius>0)")
	else:
		_fail("CutCap-Kinder == %d (erwartet 1)" % caps)
	# Replace statt Stapel: zweimal aufrufen → immer noch 1.
	Gore.add_cut_cap(body, 0.07)
	caps = _count_caps(body)
	if caps == 1:
		_ok("CutCap Replace-Semantik OK (kein Cap-Stapel)")
	else:
		_fail("CutCap-Stapel: %d Kinder (erwartet 1)" % caps)
	var mesh := cap1.mesh as CylinderMesh
	if mesh == null or mesh.top_radius <= 0.0:
		_fail("CutCap-Mesh ungültig")
	var mat := cap1.material_override as StandardMaterial3D
	if mat == null or mat.cull_mode != BaseMaterial3D.CULL_DISABLED:
		_fail("CutCap-Material nicht beidseitig (CULL != DISABLED)")
	else:
		_ok("CutCap-Material beidseitig (CULL_DISABLED)")
	body.queue_free()


func _count_caps(body: Node) -> int:
	var n := 0
	for c in body.get_children():
		if c.name == "CutCap":
			n += 1
	return n


func _check_player_sever_cut_cap() -> void:
	var player := get_tree().get_first_node_in_group("player") as PlayerController
	if player == null:
		_fail("Spieler nicht gefunden (Sever-CutCap)")
		return
	var bm := player.get_node_or_null("BodyMesh")
	if bm == null or not bm.has_method("get_rig"):
		_fail("Spieler-Rig fehlt")
		return
	var rig: HumanoidRig = bm.call("get_rig")
	var arm_pos: Vector3 = (rig.bones["arm_l"] as Node3D).global_position
	var before: int = Gore.get_parts_spawned()
	player.apply_damage(40.0, arm_pos, Vector3(0, 0, 1), "explosion", true)
	if Gore.get_parts_spawned() <= before:
		_fail("Sever-Ablauf spawnte kein Teil")
		return
	# Pool-Reihenfolge: zuletzt vergebenes Teil liegt bei (index-1).
	var idx := (before % Gore.MAX_PARTS)
	var part_body: RigidBody3D = Gore.get_part(idx)
	if part_body == null:
		_fail("get_part(%d) == null (Pool-Zugriff)" % idx)
		return
	if _count_caps(part_body) == 1:
		_ok("Abgetrennter Spieler-Arm trägt CutCap (Teil #%d)" % idx)
	else:
		_fail("Abgetrennter Arm ohne CutCap (%d Caps)" % _count_caps(part_body))


func _finish() -> void:
	if _failures.is_empty():
		print("[P62] PASS — CutCap grün (Cap am Teil, Replace-Semantik, beidseitig)")
		get_tree().quit(0)
	else:
		print("[P62] FAIL — %d Fehler: %s" % [_failures.size(), "; ".join(_failures)])
		get_tree().quit(1)
