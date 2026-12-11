extends Node
## ============================================================
## Phase-2-Headless-Test: Animation/IK, Gore, Ragdoll-LOD,
## Decal-Ring-Buffer, GPU-Partikel-Pool, Explosion.
## Start: godot --headless --path . res://tests/phase2_test.tscn
## ============================================================

var _frames: int = 0
var _world: Node = null
var _npc: NpcDummy = null
var _player: PlayerController = null
var _rig: HumanoidRig = null
var _failures: Array[String] = []
var _ragdoll_body_pos: Vector3 = Vector3.ZERO
var _barrel: RigidBody3D = null
var _barrel_pos: Vector3 = Vector3.ZERO
var _bottle: RigidBody3D = null


func _ready() -> void:
	# Phase 52: Ragdoll-/IK-Checks sind prozedural — GLB-NPCs nutzen Pose-Tod.
	NpcDummy.force_procedural = true
	print("[P2] Lade Safehouse-Szene …")
	var scene: PackedScene = load("res://scenes/world/safehouse.tscn")
	_world = scene.instantiate()
	add_child(_world)


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P2] FAIL: ", msg)


func _process(_delta: float) -> void:
	_frames += 1
	if _frames == 30:
		_check_setup_and_ik()
	elif _frames == 45:
		_check_dismember()
	elif _frames == 60:
		_check_kill()
	elif _frames == 75:
		_record_ragdoll()
	elif _frames == 105:
		_check_ragdoll_moved()
	elif _frames == 115:
		_check_lod_far()
	elif _frames == 125:
		_check_lod_near()
	elif _frames == 135:
		_check_decal_ring()
	elif _frames == 145:
		_check_explosion()
	elif _frames == 175:
		_check_perf_hud()
	elif _frames == 185:
		_finish()


func _check_perf_hud() -> void:
	# F3-Perf-HUD: RichTextLabel mit BBCode (Phase-1-Bug behoben) + Gore-Zeile.
	Game.perf_visible = true
	Game._update_perf_label()
	var txt := Game._perf_label.text
	if txt.contains("FPS") and txt.contains("Gore:"):
		print("[P2] Perf-HUD OK (BBCode + Gore-Zeile, kein Label-Fehler)")
	else:
		_fail("Perf-HUD-Text unvollständig")
	Game.perf_visible = false


func _check_setup_and_ik() -> void:
	_npc = get_tree().get_first_node_in_group("npc") as NpcDummy
	if _npc == null:
		_fail("Kein NPC in Gruppe 'npc' gefunden")
		return
	_rig = _npc.get_rig()
	if _rig == null or _rig.bones.size() != 10:
		_fail("Rig hat nicht genau 10 Bones (hat %d)" % (0 if _rig == null else _rig.bones.size()))
		return
	print("[P2] NPC + 10-Bone-Rig OK")
	# Two-Bone-IK: Hand muss das Ziel erreichen (innerhalb der Reichweite).
	var shoulder: Vector3 = _rig.bones["arm_r"].global_position
	var target := shoulder + Vector3(0.30, -0.30, 0.0)
	var pole := shoulder + Vector3(0.0, 0.0, -0.6)
	_rig.aim_arm("r", target, pole)
	var forearm: Node3D = _rig.bones["forearm_r"]
	var hand := forearm.global_position + forearm.global_transform.basis * Vector3(0, -0.28, 0)
	var err := hand.distance_to(target)
	if err < 0.08:
		print("[P2] Two-Bone-IK OK (Fehler %.3f m)" % err)
	else:
		_fail("IK verfehlt Ziel um %.3f m" % err)
	# Wund-Shader-Uniform prüfen (Array[Vector4], 12 Sphären).
	_rig.add_wound(Vector3(0, 1.2, 0), 0.1)
	if _rig.get_wound_count() == 1:
		print("[P2] Wund-Uniform OK (count=1)")
	else:
		_fail("Wund-Count falsch")
	_check_player_axis_repeat()


func _check_player_axis_repeat() -> void:
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	if _player == null:
		_fail("Spieler für Controller-Achsenregression fehlt")
		return
	var original_events: Array[InputEvent] = []
	for input_event in InputMap.action_get_events(&"camera_toggle"):
		if input_event is InputEventJoypadButton or input_event is InputEventJoypadMotion:
			original_events.append(input_event.duplicate())
	for input_event in InputMap.action_get_events(&"camera_toggle").duplicate():
		if input_event is InputEventJoypadButton or input_event is InputEventJoypadMotion:
			InputMap.action_erase_event(&"camera_toggle", input_event)
	var axis_binding := InputEventJoypadMotion.new()
	axis_binding.axis = JOY_AXIS_RIGHT_X
	axis_binding.axis_value = 1.0
	axis_binding.device = -1
	InputMap.action_add_event(&"camera_toggle", axis_binding)
	var original_mode := _player.cam_mode
	var first_mode := PlayerController.next_camera_mode(int(original_mode))
	var second_mode := PlayerController.next_camera_mode(first_mode)
	var axis_input := InputEventJoypadMotion.new()
	axis_input.axis = JOY_AXIS_RIGHT_X
	axis_input.axis_value = 1.0
	Gamepad._input(axis_input)
	_player._unhandled_input(axis_input)
	Gamepad._input(axis_input)
	_player._unhandled_input(axis_input)
	var hold_repeat_suppressed := _player.cam_mode == first_mode
	var neutral := axis_input.duplicate() as InputEventJoypadMotion
	neutral.axis_value = 0.0
	Gamepad._input(neutral)
	_player._unhandled_input(neutral)
	Gamepad._input(axis_input)
	_player._unhandled_input(axis_input)
	var repress_works := _player.cam_mode == second_mode
	Gamepad._input(neutral)
	for input_event in InputMap.action_get_events(&"camera_toggle").duplicate():
		if input_event is InputEventJoypadButton or input_event is InputEventJoypadMotion:
			InputMap.action_erase_event(&"camera_toggle", input_event)
	for input_event in original_events:
		InputMap.action_add_event(&"camera_toggle", input_event)
	_player.cam_mode = original_mode
	_player._apply_cam_mode()
	if hold_repeat_suppressed and repress_works:
		print("[P2] Controller-Achsen: Kameraaktion einmalig bis Neutralstellung")
	else:
		_fail("Kameraaktion wiederholt sich bei gehaltenem Achsen-Input oder bleibt nach Neutralstellung blockiert")


func _check_dismember() -> void:
	if _npc == null:
		return
	var arm_pos: Vector3 = _rig.bones["arm_r"].global_position
	_npc.apply_damage(40.0, arm_pos, Vector3(0, 0, 1), "bullet", true)
	if _rig.is_severed("arm_r"):
		print("[P2] Dismemberment OK (arm_r abgetrennt)")
	else:
		_fail("arm_r nicht abgetrennt")
	var chunk := Gore.get_chunk(0)
	if chunk.visible and not chunk.freeze:
		print("[P2] Chunk-Pool OK (aktiv, nicht frozen)")
	else:
		_fail("Chunk nicht aktiv")
	if _rig.get_wound_count() >= 1:
		print("[P2] Wunde nach Treffer OK")
	else:
		_fail("Keine Wunde nach Treffer")


func _check_kill() -> void:
	if _npc == null:
		return
	var body_pos: Vector3 = _rig.bones["body"].global_position
	_npc.apply_damage(200.0, body_pos, Vector3(0, 0, 1), "bullet", false)
	if _npc.is_dead():
		print("[P2] Tod OK")
	else:
		_fail("NPC nicht tot nach 200 Schaden")
	if Gore.get_active_ragdoll_count() >= 1:
		print("[P2] Ragdoll aktiv (Pool=%d)" % Gore.get_active_ragdoll_count())
	else:
		_fail("Kein aktiver Ragdoll nach Tod")
	if not _rig.visible:
		print("[P2] Rig ausgeblendet zugunsten Ragdoll OK")
	else:
		_fail("Rig sollte in Ragdoll-Nähe unsichtbar sein")


func _record_ragdoll() -> void:
	# Position eines Ragdoll-Bone merken, um Fall-Bewegung zu prüfen.
	var r := _get_npc_ragdoll()
	if r != null:
		_ragdoll_body_pos = r.bones["body"].global_position


func _get_npc_ragdoll() -> Ragdoll:
	# Über den Gore-Pool: aktiver Ragdoll in der Nähe der Todesposition.
	for i in Gore._ragdolls.size():
		var r: Ragdoll = Gore._ragdolls[i]
		if r.active:
			return r
	return null


func _check_ragdoll_moved() -> void:
	var r := _get_npc_ragdoll()
	if r == null:
		_fail("Ragdoll für Bewegungs-Check nicht gefunden")
		return
	var moved: float = r.bones["body"].global_position.distance_to(_ragdoll_body_pos)
	if moved > 0.05:
		print("[P2] Ragdoll-Physik OK (Body bewegt %.2f m)" % moved)
	else:
		_fail("Ragdoll hat sich nicht bewegt (%.3f m)" % moved)


func _check_lod_far() -> void:
	if _npc == null:
		return
	var before := Gore.get_active_ragdoll_count()
	_npc.set_corpse_lod(30.0)   # > 25 m -> Bone-Anim, Ragdoll zurück in Pool
	var after := Gore.get_active_ragdoll_count()
	if after < before and _rig.visible:
		print("[P2] LOD ferne OK (Ragdoll freigegeben, Rig sichtbar)")
	else:
		_fail("LOD ferne fehlgeschlagen (before=%d after=%d vis=%s)" % [before, after, str(_rig.visible)])


func _check_lod_near() -> void:
	if _npc == null:
		return
	_npc.set_corpse_lod(5.0)   # zurück in die Nähe -> Ragdoll reaktivieren
	if Gore.get_active_ragdoll_count() >= 1 and not _rig.visible:
		print("[P2] LOD nähe OK (Ragdoll reaktiviert)")
	else:
		_fail("LOD nähe fehlgeschlagen")


func _check_decal_ring() -> void:
	var start_written := Gore.get_decals_written()
	var start_idx := Gore.get_decal_index()   # vorherige Treffer-Decals mitzählen
	for i in 160:
		Gore.spawn_decal(Vector3(i * 0.1, 0.02, 0), Vector3.UP, 0.8)
	var idx := Gore.get_decal_index()
	var written := Gore.get_decals_written() - start_written
	if idx == (start_idx + 160) % Gore.MAX_DECALS and written == 160:
		print("[P2] Decal-Ring-Buffer OK (idx=%d, geschrieben=%d, max=%d)" % [idx, written, Gore.MAX_DECALS])
	else:
		_fail("Ring-Buffer falsch (idx=%d written=%d)" % [idx, written])


func _check_explosion() -> void:
	# Frisches Fass + Gasflasche für einen deterministischen Explosions-Test.
	_barrel = PropFactory.spawn_barrel(_world, Vector3(0.0, 0.5, 0.0))
	_bottle = PropFactory.spawn_gas_bottle(_world, Vector3(1.0, 0.4, 0.0))
	_barrel_pos = _barrel.global_position
	# Partikel-Pool-Verdrahtung prüfen (Direction gesetzt, kein Fehler).
	# Round-Robin: den Emitter merken, der gleich benutzt wird.
	var used: GPUParticles3D = Gore._blood_emitters[Gore._blood_idx]
	Gore.burst_blood(Vector3(0, 1, 0), Vector3(0, 1, 0))
	var dir: Vector3 = (used.process_material as ParticleProcessMaterial).direction
	if dir.distance_to(Vector3(0, 1, 0)) < 0.01:
		print("[P2] GPU-Partikel-Pool OK (restart + direction)")
	else:
		_fail("Partikel-Direction nicht gesetzt")
	# Flasche zur Explosion bringen (Schaden > Health).
	_bottle.call("apply_damage", 25.0, _bottle.global_position, Vector3.UP, "test", false)
	if not _bottle.visible:
		print("[P2] Gasflaschen-Explosion OK (Flasche deaktiviert)")
	else:
		_fail("Gasflasche nicht explodiert")


func _finish() -> void:
	if _barrel != null and is_instance_valid(_barrel):
		var moved := _barrel.global_position.distance_to(_barrel_pos)
		if moved > 0.3:
			print("[P2] Radialer Explosions-Impuls OK (Fass %.2f m bewegt)" % moved)
		else:
			_fail("Fass hat sich durch Explosion nicht bewegt (%.3f m)" % moved)
	if _failures.is_empty():
		print("[P2] PASS — Alle Phase-2-Checks grün (IK, Gore, Ragdoll-LOD, Decals, Partikel, Explosion)")
		get_tree().quit(0)
	else:
		print("[P2] FAIL — %d Fehler: %s" % [_failures.size(), "; ".join(_failures)])
		get_tree().quit(1)
