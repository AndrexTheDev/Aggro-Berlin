extends Node
## Diagnose-Karte v3: reine load()-Checks ohne Instanziierung (kein Hänger).
## Ergebnis erscheint in der CI-Annotation (tail).

func _ready() -> void:
	var glb := load("res://scripts/npc/glb_humanoid_rig.gd")
	var hrig := load("res://scripts/npc/humanoid_rig.gd")
	var dummy := load("res://scripts/npc/npc_dummy.gd")
	var ai := load("res://scripts/npc/npc_ai.gd")
	var gore := load("res://scripts/gore/gore.gd")
	print("CANARYFAIL glb=%s humanoid=%s dummy=%s ai=%s gore=%s" % [
		"OK" if glb != null else "NULL",
		"OK" if hrig != null else "NULL",
		"OK" if dummy != null else "NULL",
		"OK" if ai != null else "NULL",
		"OK" if gore != null else "NULL"])
	get_tree().quit(1)
