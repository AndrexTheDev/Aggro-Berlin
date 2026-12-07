extends Node
## Diagnose-Karte: lädt die kritischen Skripte und meldet Compile-Status.
## Kein Assert — Druckt nur Marker (CI-Annotation liest den tail).

func _ready() -> void:
	var gore := load("res://scripts/gore/gore.gd")
	var hrig := load("res://scripts/npc/humanoid_rig.gd")
	var glb := load("res://scripts/npc/glb_humanoid_rig.gd")
	var dummy := load("res://scripts/npc/npc_dummy.gd")
	var ai := load("res://scripts/npc/npc_ai.gd")
	var go := "null" if gore == null else "OK"
	var hr := "null" if hrig == null else "OK"
	var gl := "null" if glb == null else "OK"
	var du := "null" if dummy == null else "OK"
	var a1 := "null" if ai == null else "OK"
	var line := "CANARY FAIL: gore=%s humanoid=%s glb=%s dummy=%s ai=%s" % [go, hr, gl, du, a1]
	if go == "OK" and hr == "OK" and gl == "OK" and du == "OK" and a1 == "OK":
		print("CANARY PASS: alle Kernskripte kompilieren")
		get_tree().quit(0)
		return
	print(line)
	get_tree().quit(1)
