extends Node
## ============================================================
## Phase-53-Headless-Test: GLB-Integration (Phase 52)
## ------------------------------------------------------------
## Prüft die ECHTEN CC0-Modelle (kein prozedurales Fallback-Mesh):
##  (A) GLBHumanoidRig: 10 Bones, echte Animationsclips, Wunden,
##      Sever/Reset, Ladefall.
##  (B) SkinLib: Fahrzeug-/Rad-/Waffen-/Prop-Skins laden mit
##      erhaltenen GLB-Materialien; Charakter-Instanzen bringen
##      Skeleton3D + AnimationPlayer mit.
##  (C) NpcDummy: GLB-Rig als Standard, Schaden/Tod ohne Ragdoll.
##  (D) SandboxVehicle: Skin geladen, Lack via Surface-Override.
##  (E) Waffen-Assembler: GLB-Receiver + GLB-Module, Zerlegung.
## Start: godot --headless --path . res://tests/phase53_test.tscn
## ============================================================

var _arena: Node3D = null
var _failures: Array[String] = []


func _ready() -> void:
	print("[P53] Lade GLB-Integrationstest-Arena …")
	_arena = Node3D.new()
	_arena.name = "P53Arena"
	_arena.position = Vector3(0.0, 30.0, 0.0)
	add_child(_arena)
	var floor_body := StaticBody3D.new()
	var cshape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(40.0, 1.0, 40.0)
	cshape.shape = box
	cshape.position = Vector3(0.0, -0.5, 0.0)
	floor_body.add_child(cshape)
	_arena.add_child(floor_body)


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P53] FAIL: ", msg)


func _ok(msg: String) -> void:
	print("[P53] ", msg)


var _frame := 0
func _process(_delta: float) -> void:
	_frame += 1
	if _frame == 10:
		_check_glb_rig()
		_check_skinlib()
		_check_npc_dummy()
		_check_vehicle()
		_check_weapon_assembler()
		_finish()


func _find_anim(node: Node) -> AnimationPlayer:
	var stack: Array = [node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is AnimationPlayer:
			return n as AnimationPlayer
		for c in n.get_children():
			stack.append(c)
	return null


## (A) GLBHumanoidRig: Setup, Bones, Clips, Wunde, Sever, Reset.
func _check_glb_rig() -> void:
	var rig := GLBHumanoidRig.new()
	_arena.add_child(rig)
	if not rig.setup("bento"):
		_fail("GLBHumanoidRig.setup(bento) fehlgeschlagen")
		rig.free()
		return
	if not rig.is_glb() or rig.get_model_id() != "bento":
		_fail("Rig-Identität falsch (glb=%s, id=%s)" % [rig.is_glb(), rig.get_model_id()])
	if rig.bones.size() != 10:
		_fail("GLB-Rig hat nicht 10 Bones (%d)" % rig.bones.size())
	var ap := _find_anim(rig)
	if ap == null:
		_fail("GLB-Rig ohne AnimationPlayer")
	else:
		for clip in ["parado", "andar", "correr", "pular", "apontar", "empurrar", "acenar", "torcer", "sentar", "comemorar"]:
			if not ap.has_animation(clip):
				_fail("Animation fehlt: %s" % clip)
				return
		# Dauerlaeufer muessen loopen — sonst friert die Figur nach einem
		# Durchlauf in der Endpose ein (Godot loopt nur "loop"/"cycle"-Namen).
		for clip in ["parado", "andar", "correr"]:
			if ap.get_animation(clip).loop_mode == Animation.LOOP_NONE:
				_fail("Dauerlaeufer ohne Loop: %s" % clip)
				return
		_ok("GLBHumanoidRig OK (10 Bones, Animationsclips parado/andar/correr/pular)")
	rig.add_wound(Vector3(0.0, 1.2, 0.0), 0.1)
	if rig.get_wound_count() != 1:
		_fail("Wunde nicht registriert (count=%d)" % rig.get_wound_count())
	var info := rig.sever("arm_r")
	if info.is_empty() or not rig.is_severed("arm_r"):
		_fail("Sever(arm_r) fehlgeschlagen")
	var idx := -1
	if rig._skeleton != null:
		idx = rig._skeleton.find_bone("Braco_D")
	if idx >= 0 and rig._skeleton.get_bone_pose_scale(idx).x > 0.01:
		_fail("Bone-Scale nach Sever nicht ~0 (%s)" % rig._skeleton.get_bone_pose_scale(idx))
	rig.reset_bind_pose()
	if rig.is_severed("arm_r") or rig.get_wound_count() != 0:
		_fail("reset_bind_pose stellt nicht alles zurück")
	if rig._skeleton != null and rig._skeleton.get_bone_pose_scale(idx).x < 0.9:
		_fail("Bone-Pose-Scale nach Reset nicht 1")
	_ok("Wunden/Sever/Reset OK (Disc-Wunden, Bone-Pose-Scale-Sever)")
	rig.free()


## (B) SkinLib: echte Modelle mit erhaltenen Materialien.
func _check_skinlib() -> void:
	var sl := get_node_or_null("/root/SkinLib")
	if sl == null:
		_fail("SkinLib-Autoload fehlt")
		return
	var skin: Dictionary = sl.get_vehicle_skin("sedan")
	if skin.is_empty():
		_fail("Fahrzeug-Skin 'sedan' leer")
	else:
		var mesh: ArrayMesh = skin["mesh"]
		var sz := mesh.get_aabb().size
		if absf(sz.z - 3.5) > 0.05 or absf(sz.x - 1.7) > 0.05:
			_fail("Fahrzeug nicht normalisiert (%s)" % str(sz))
		elif mesh.surface_get_material(0) == null:
			_fail("Fahrzeug-Surface ohne Material")
		else:
			_ok("Fahrzeug-Skin OK (normalisiert, GLB-Materialien erhalten, %d Surface(s))" % mesh.get_surface_count())
	var wheel: Dictionary = sl.get_wheel_skin("default")
	if wheel.is_empty():
		_fail("Rad-Skin leer")
	elif absf(wheel["mesh"].get_aabb().size.y - 0.7) > 0.05:
		_fail("Rad nicht auf 0.7 m normalisiert (%.3f)" % wheel["mesh"].get_aabb().size.y)
	else:
		_ok("Rad-Skin OK (0.7 m, geteiltes Kenney-Rad)")
	var recv: Node3D = sl.build_receiver_skin("pistol")
	if recv == null:
		_fail("Receiver-Skin 'pistol' null")
	else:
		var has_mesh := false
		var n: Node = recv.get_child(0)
		if n is MeshInstance3D:
			has_mesh = true
		if not has_mesh:
			_fail("Receiver-Skin ohne MeshInstance3D")
		else:
			_ok("Receiver-Skin OK (pistol.glb, GLB-Receiver für das Bastelsystem)")
		recv.free()
	var supp: Node3D = sl.build_attachment_skin("muzzle_suppressor")
	if supp == null:
		_fail("Attachment-Skin 'muzzle_suppressor' null")
	else:
		_ok("Attachment-Skin OK (silencer_large.glb)")
		supp.free()
	var hat: Dictionary = sl.get_prop_skin("hat_cap", 0.26)
	if hat.is_empty():
		_fail("Prop 'hat_cap' leer")
	elif absf(hat["mesh"].get_aabb().size.x - 0.26) > 0.03:
		_fail("Kappe nicht auf 0.26 m breit normalisiert (%.3f)" % hat["mesh"].get_aabb().size.x)
	else:
		_ok("Prop-Skin OK (hat_cap 0.26 m)")
	if not sl.has_character("cody"):
		_fail("has_character(cody) = false")
	var proto: Node3D = sl.instantiate_character("cody")
	if proto == null:
		_fail("instantiate_character(cody) = null")
	else:
		var ap2 := _find_anim(proto)
		if ap2 == null or not ap2.has_animation("parado"):
			_fail("Charakter-Kopie ohne Animationsclips")
		else:
			_ok("Charakter-Instanziierung OK (cody, Skeleton + Clips)")
		proto.free()


## (C) NpcDummy: GLB-Rig als Standard, Tod ohne Ragdoll-Umweg.
func _check_npc_dummy() -> void:
	var npc := NpcDummy.new()
	npc.position = Vector3(3.0, 0.08, 0.0)
	_arena.add_child(npc)
	var rig := npc.get_rig()
	if rig == null:
		_fail("NpcDummy hat kein Rig")
		return
	if not rig.is_glb():
		_fail("NpcDummy nutzt nicht den GLB-Pfad (is_glb=false)")
	var hit := npc.global_position + Vector3.UP * 1.2
	npc.apply_damage(30.0, hit, Vector3(0, 0, 1), "bullet", true)
	if npc.health >= NpcDummy.MAX_HEALTH:
		_fail("NPC nahm keinen Schaden")
	elif rig.get_wound_count() < 1:
		_fail("Keine Wunde am GLB-Rig nach Treffer")
	else:
		_ok("NpcDummy-GLB-Pfad OK (Schaden %.0f, Wunden %d)" % [NpcDummy.MAX_HEALTH - npc.health, rig.get_wound_count()])
	npc.apply_damage(500.0, hit, Vector3(0, 0, 1), "bullet", false)
	if not npc.is_dead():
		_fail("NPC überlebte 530 Schaden")
	npc.set_corpse_lod(5.0)
	if not rig.visible:
		_fail("GLB-Leiche trotz 5-m-Nam im LOD unsichtbar (Ragdoll-Pfad aktiv?)")
	else:
		_ok("NpcDummy-Tod OK (GLB-Pfad, keine Box-Ragdoll-Umleitung)")


## (D) SandboxVehicle: Skin geladen, Lack via Surface-Override.
func _check_vehicle() -> void:
	var car := SandboxVehicle.new()
	car.position = Vector3(-3.0, 0.6, 0.0)
	_arena.add_child(car)
	if not car._skinned:
		_fail("Fahrzeug nicht geskinnt (_skinned=false)")
		return
	var surf := car._chassis_mi.mesh.get_surface_count()
	if surf < 1:
		_fail("Fahrzeug-Skin ohne Oberflächen")
		return
	car.set_paint(Color(0.9, 0.1, 0.1))
	var m := car._chassis_mi.get_surface_override_material(0) as StandardMaterial3D
	if m == null or absf(m.albedo_color.r - 0.9) > 0.01:
		_fail("Wunsch-Lack tönt Surface-Override nicht ein")
	else:
		car.set_paint(Color(0, 0, 0))
		if car._chassis_mi.get_surface_override_material(0) != null:
			_fail("Standard-Lack: Surface-Override nicht geleert")
		else:
			_ok("Fahrzeug OK (Skin geladen, %d Oberflächen, Lack via Surface-Override)" % surf)


## (E) Waffen-Assembler: GLB-Receiver/Module + Zerlegungs-Ansicht.
func _check_weapon_assembler() -> void:
	var w := ModuleLibrary.build_default_pistol()
	var node := WeaponMeshAssembler.assemble(w)
	if node == null:
		_fail("Assembler lieferte null")
		return
	if node.get_node_or_null("Muzzle") == null:
		_fail("Assembler ohne Muzzle-Marker")
	elif node.get_child_count() < 4:
		_fail("Assembler hat zu wenige Teile (%d)" % node.get_child_count())
	else:
		_ok("Assembler OK (%d Teile + Muzzle, GLB-Receiver)" % node.get_child_count())
	var barrel: Node3D = node.get_node_or_null("slot_1") as Node3D
	if barrel != null:
		WeaponMeshAssembler.set_explode(node, 1.0)
		var base: Vector3 = barrel.get_meta("base_pos")
		var moved: float = barrel.position.z - base.z
		if absf(moved + 0.35) > 0.01:
			_fail("Zerlegung versetzt Barrel-Teil nicht (Delta=%.3f)" % moved)
		else:
			_ok("Zerlegungs-Ansicht OK (slot_1 fährt -z um 0.35 m aus)")
	node.free()


func _finish() -> void:
	if _failures.is_empty():
		print("[P53] PASS — GLB-Integration grün (Rig, Skins, Fahrzeuge, Waffen)")
		get_tree().quit(0)
	else:
		print("[P53] FAIL — %d Fehler: %s" % [_failures.size(), "; ".join(_failures)])
		get_tree().quit(1)
