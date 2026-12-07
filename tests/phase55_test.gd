extends Node
## ============================================================
## Phase-55-Headless-Test: Physik & Ragdoll für ALLE NPCs
## ------------------------------------------------------------
##  (A) GLB-NPC mit Physik-Ragdoll (Tod in Nähe): ECHTES Modell
##      bleibt sichtbar, 10 Bodies treiben das Skeleton3D
##      (Pose-Override) — Knochen folgt dem Body physikalisch.
##  (B) LOD-Übergang nah->fern->nah: einfrieren ohne Pop,
##      Wiedereinstieg aus der eingefrorenen Pose.
##  (C) GLB-Abtrennung mit echtem GLB-Mesh als RigidBody3D
##      (eingefrorener Skin, Nachfahren-Split, Collider > 0).
##  (D) Respawn: Overrides gelöst, Rig sichtbar, Ragdoll zurück
##      im Pool (kein Physik-Leak zwischen Leichen).
## Start: godot --headless --path . res://tests/phase55_test.tscn
## ============================================================

var _arena: Node3D = null
var _failures: Array[String] = []
var _npc_near: NpcDummy = null
var _npc_far: NpcDummy = null
var _npc_sever: NpcDummy = null
var _rag_body_pos: Vector3 = Vector3.ZERO
var _frame := 0


func _ready() -> void:
	print("[P55] Lade Physik/Ragdoll-Arena …")
	_arena = Node3D.new()
	_arena.name = "P55Arena"
	_arena.position = Vector3(0.0, 0.0, 0.0)
	add_child(_arena)
	var floor_body := StaticBody3D.new()
	var cshape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(60.0, 1.0, 60.0)
	cshape.shape = box
	cshape.position = Vector3(0.0, -0.5, 0.0)
	floor_body.add_child(cshape)
	_arena.add_child(floor_body)
	# Falscher Spieler: GLB-Leichen-LOD hängt an "player"-Gruppe (wie im Spiel).
	var fake := Node3D.new()
	fake.name = "FakePlayer"
	fake.add_to_group("player")
	fake.position = Vector3(0.0, 0.0, 0.0)
	add_child(fake)


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P55] FAIL: ", msg)


func _ok(msg: String) -> void:
	print("[P55] ", msg)


func _process(_delta: float) -> void:
	_frame += 1
	if _frame == 5:
		_setup_npcs()
	elif _frame == 30:
		_kill_npcs()
	elif _frame == 90:
		_check_ragdoll_drive()
		_check_sever_part()
		_check_lod_transition()
	elif _frame == 150:
		_check_respawn()
		_finish()


func _setup_npcs() -> void:
	_npc_near = _spawn_npc(Vector3(-6.0, 0.08, 0.0))
	_npc_near.rotation.y = 2.1   # nicht-identisch: Knochenraum-Fehler würden auffallen
	_npc_far = _spawn_npc(Vector3(28.0, 0.08, 0.0))
	_npc_sever = _spawn_npc(Vector3(0.0, 0.08, -6.0))
	if _npc_near == null or _npc_far == null or _npc_sever == null:
		_fail("NPC-Setup fehlgeschlagen")


func _spawn_npc(pos: Vector3) -> NpcDummy:
	var npc := NpcDummy.new()
	npc.position = pos
	_arena.add_child(npc)
	return npc


func _kill_npcs() -> void:
	var hit := Vector3.UP * 1.1
	if _npc_near != null:
		_npc_near.apply_damage(500.0, _npc_near.global_position + hit, Vector3(0, 0, 1), "bullet", false)
		_rag_body_pos = _rig_body_pos(_npc_near)   # nach Aktivierung aufzeichnen
	if _npc_far != null:
		_npc_far.apply_damage(500.0, _npc_far.global_position + hit, Vector3(0, 0, 1), "bullet", false)
	if _npc_sever != null:
		# Abtrennung linker Arm: Treffer GENAU auf das Braco_E-Bone.
		var sever_rig := _npc_sever.get_rig()
		if sever_rig != null and sever_rig.bones.has("arm_l"):
			var arm_guess: Vector3 = sever_rig.bones["arm_l"].global_position
			_npc_sever.apply_damage(60.0, arm_guess, Vector3(-1, 0.4, 0), "bullet", true)
		else:
			_fail("Sever-NPC ohne arm_l-Bone")


func _rig_body_pos(npc: NpcDummy) -> Vector3:
	var r: Ragdoll = npc._ragdoll
	if r == null:
		return Vector3.ZERO
	return r.bones["body"].global_position


## (A) GLB-NPC in Nähe: Ragdoll aktiv, Rig sichtbar, Skelett folgt dem Body.
func _check_ragdoll_drive() -> void:
	if _npc_near == null:
		return
	var rig := _npc_near.get_rig()
	var rag := _npc_near._ragdoll
	if rag == null:
		_fail("GLB-NPC in Nähe: kein Ragdoll erworben")
		return
	if not rag.active:
		_fail("GLB-NPC: Ragdoll nicht aktiv")
	if not rig.visible:
		_fail("GLB-NPC: echtes Modell unsichtbar (sollte sichtbar bleiben)")
	else:
		_ok("GLB-Leiche sichtbar (Skelett-Drive, kein Boxen-Swap)")
	var moved: float = rag.bones["body"].global_position.distance_to(_rag_body_pos) if _rag_body_pos != Vector3.ZERO else 0.0
	if moved < 0.02:
		_fail("Ragdoll-Body bewegte sich nicht (moved=%.3f m)" % moved)
	else:
		_ok("Ragdoll-Physik aktiv (Body bewegt %.2f m)" % moved)
	# Knochen-Follow: Kopf-Knochen in Weltkoordinaten ≈ Kopf-Body-Position.
	var skeleton: Skeleton3D = rig.get_skeleton()
	if skeleton == null:
		_fail("GLB-Skelett nicht gefunden")
		return
	var head_idx := skeleton.find_bone("Cabeca")
	if head_idx < 0:
		_fail("Knochen 'Cabeca' nicht gefunden")
		return
	var pose := skeleton.get_bone_global_pose(head_idx)
	var head_world := skeleton.global_transform * pose
	var d := head_world.origin.distance_to(rag.bones["head"].global_position)
	if d > 0.08:
		_fail("Kopf-Knochen folgt dem Ragdoll-Body nicht (Abstand %.3f m)" % d)
	else:
		_ok("Skelett-Drive OK (Kopf-Knochen auf Body, Abstand %.3f m)" % d)


## (B) LOD-Kette nah->fern->nah: einfrieren ohne Fehler, Wiedereinstieg OK.
func _check_lod_transition() -> void:
	if _npc_near == null:
		return
	# Ferntod (>25 m): kein Ragdoll — Bone-Anim-Pfad bleibt erhalten.
	if _npc_far != null and _npc_far._ragdoll != null:
		_fail("LOD fern: GLB-Leiche bekam Ragdoll (sollte > 25 m nicht)")
	elif _npc_far != null:
		_ok("LOD fern OK (>25 m = Bone-Anim, kein Ragdoll)")
	_npc_near.set_corpse_lod(30.0)   # > 25 m: Ragdoll einfrieren + in Pool
	if _npc_near._ragdoll != null:
		_fail("LOD fern: Ragdoll nicht in den Pool zurückgegeben")
	if not _npc_near.get_rig().visible:
		_fail("LOD fern: GLB-Rig sollte sichtbar bleiben (eingefrorene Pose)")
	_npc_near.set_corpse_lod(5.0)    # zurück: neuer Ragdoll aus der frohen Pose
	if _npc_near._ragdoll == null:
		_fail("LOD nähe: Ragdoll nicht reaktiviert")
	elif not _npc_near._ragdoll.active:
		_fail("LOD nähe: Ragdoll nicht aktiv")
	else:
		_ok("LOD nah->fern->nah OK (einfrieren + Wiedereinstieg)")


## (C) GLB-Abtrennung: echtes Mesh als physikalisches RigidBody3D.
func _check_sever_part() -> void:
	if _npc_sever == null:
		return
	var rig := _npc_sever.get_rig()
	if not rig.is_severed("arm_l"):
		_fail("GLB-Arm nicht abgetrennt (Sever fehlgeschlagen?)")
		return
	if Gore.get_parts_spawned() < 1:
		_fail("Kein abgetrenntes Teil gespawnt (extract_part?)")
		return
	var body: RigidBody3D = null
	for p in Gore._parts:
		if p.visible and p.get_node_or_null("Mesh") != null and (p.get_node("Mesh") as MeshInstance3D).mesh != null:
			body = p
	if body == null:
		_fail("Kein Teil-Body mit echtem Mesh gefunden")
		return
	var mi := body.get_node("Mesh") as MeshInstance3D
	var mesh: Mesh = mi.mesh
	var surf := mesh.get_surface_count()
	if surf < 1:
		_fail("Teil-Mesh ohne Oberflächen")
		return
	var verts: int = 0
	for s in surf:
		verts += mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX].size()
	var col := body.get_node("Col") as CollisionShape3D
	var sz: Vector3 = (col.shape as BoxShape3D).size
	if verts <= 10:
		_fail("Teil-Mesh zu wenige Vertices (%d)" % verts)
	elif sz.length() < 0.05:
		_fail("Teil-Collider zu klein (%s)" % sz)
	else:
		_ok("GLB-Teil echt & physikalisch (%d Vertices, %d Flächen, Box %.2f×%.2f×%.2f)" % [verts, surf, sz.x, sz.y, sz.z])


## (D) Respawn: Pose-Overrides gelöst, Rig belebt, Physik sauber.
func _check_respawn() -> void:
	if _npc_near == null:
		return
	_npc_near.respawn()
	var rig := _npc_near.get_rig()
	var skeleton: Skeleton3D = rig.get_skeleton()
	if skeleton == null:
		_fail("Skelett nach Respawn weg")
		return
	# Overrides müssen gelöst sein — Anim-Clip steuert wieder.
	var idx := skeleton.find_bone("Cabeca")
	var pose := skeleton.get_bone_global_pose(idx)
	var rest := skeleton.get_bone_global_rest(idx)
	if pose.origin.distance_to(rest.origin) > 0.6:
		_fail("Pose-Override nicht gelöst (Kopf %.2f m von Ruhepose)" % pose.origin.distance_to(rest.origin))
	else:
		_ok("Respawn: Pose-Override gelöst (Casper wieder im Dienst)")
	if _npc_near._ragdoll != null:
		_fail("Respawn: Ragdoll nicht freigegeben")
	elif not rig.visible:
		_fail("Respawn: Rig nicht sichtbar")


func _finish() -> void:
	if _failures.is_empty():
		print("[P55] PASS — Physik & Ragdoll für alle NPCs grün (GLB-Drive, LOD, Teil-Mesh, Respawn)")
		get_tree().quit(0)
	else:
		print("[P55] FAIL — %d Fehler: %s" % [_failures.size(), "; ".join(_failures)])
		get_tree().quit(1)
