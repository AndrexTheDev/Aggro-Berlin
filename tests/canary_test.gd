extends Node
## Diagnose-Karte v2: reproduziert den Rig-Erzeugungs-Pfad und meldet jeden Schritt.
## Ergebnis erscheint in der CI-Annotation (grep "FAIL:").

func _ready() -> void:
	var logs: Array[String] = []
	logs.append("player_id=%s" % SkinLib.PLAYER_MODEL_ID)
	logs.append("npc0=%s" % str(SkinLib.NPC_CIVILIAN_IDS[0]))
	var glb := GLBHumanoidRig.new()
	logs.append("glb_new=%s" % ("null" if glb == null else "ok"))
	if glb != null:
		var ok := glb.setup(SkinLib.PLAYER_MODEL_ID)
		logs.append("glb_setup=%s" % str(ok))
		logs.append("glb_skeleton=%s" % ("null" if glb._skeleton == null else "ok"))
		logs.append("glb_meshes=%d" % glb._meshes.size())
		logs.append("glb_face_ready=%s" % str(glb._face_ready))
		glb.free()
	var hr := HumanoidRig.new()
	logs.append("hr_new=%s" % ("null" if hr == null else "ok"))
	if hr != null:
		hr.free()
	var inst := SkinLib.instantiate_character(SkinLib.PLAYER_MODEL_ID)
	logs.append("inst=%s" % ("null" if inst == null else "ok"))
	if inst != null:
		inst.free()
	print("CANARY FAIL: " + " ".join(logs))
	get_tree().quit(1)
