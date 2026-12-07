extends Node
## Diagnose/Regression: load() aller Kern-Skripte (Batch-Hinweis: load()
## allein erkennt nicht alle Compile-Fehler — der eigentliche Guard ist,
## dass die CI-Tests gore/Rig sonst still fehlten).
## Exit 0 = alle ladbar, sonst 1.

const CORE := {
	"glb_humanoid_rig.gd": "res://scripts/npc/glb_humanoid_rig.gd",
	"humanoid_rig.gd": "res://scripts/npc/humanoid_rig.gd",
	"npc_dummy.gd": "res://scripts/npc/npc_dummy.gd",
	"npc_ai.gd": "res://scripts/npc/npc_ai.gd",
	"gore.gd": "res://scripts/gore/gore.gd",
}

func _ready() -> void:
	var bad: Array[String] = []
	for name in CORE:
		if load(CORE[name]) == null:
			bad.append(name)
	if bad.is_empty():
		print("[CANARY] PASS — Kern-Skripte ladbar")
		get_tree().quit(0)
	else:
		print("[CANARY] FAIL — nicht ladbar: ", ", ".join(bad))
		get_tree().quit(1)
