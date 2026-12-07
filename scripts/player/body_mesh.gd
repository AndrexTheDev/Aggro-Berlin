class_name PlayerBodyMesh
extends Node3D
## ============================================================
## PlayerBodyMesh — Third-Person-Spielerkörper (Phase 2: HumanoidRig)
## ------------------------------------------------------------
## PERFORMANCE:
##  * Teilt sich das 10-Bone-HumanoidRig mit NPCs/Ragdolls -> Meshes
##    und Material sind gecacht, 0 zusätzlicher VRAM.
##  * Ego-Modus: alle Meshes auf SHADOWS_ONLY (unsichtbar, wirft Schatten).
##    In Ego wird die Animation komplett übersprungen -> 0 CPU.
##  * Aim-IK: Kopf folgt Kamera (1 Slerp), rechter Arm greift per
##    analytischer Two-Bone-IK zum Haltepunkt (nur wenn etwas gehalten wird).
##  * Schnittstelle set_first_person() bleibt identisch zu Phase 1.
## ============================================================

var _rig: HumanoidRig
var _player: PlayerController
var _grabber: PhysicsGrabber


func _ready() -> void:
	_player = get_parent() as PlayerController
	# Phase 52: echtes CC0-GLB-Modell (Cody) als Hauptcharakter; Fallback prozedural.
	var glb := GLBHumanoidRig.new()
	if glb.setup(SkinLib.PLAYER_MODEL_ID):
		_rig = glb
	else:
		glb.free()
		var hr := HumanoidRig.new()
		hr.hero = true   # Phase 35: Hauptcharakter-Skin (skulptural, nicht blockig)
		_rig = hr
	add_child(_rig)
	_grabber = _player.get_node("Grabber") as PhysicsGrabber


## Ego: alles auf SHADOWS_ONLY (Kopf verschwindet, Schatten bleibt).
func set_first_person(first: bool) -> void:
	var mode := GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if first else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for child in find_children("*", "MeshInstance3D", true, false):
		(child as GeometryInstance3D).cast_shadow = mode


func _process(delta: float) -> void:
	# Nur in Third Person animieren (Ego: Mesh unsichtbar -> 0 Kosten).
	if _player.is_first_person():
		return
	var h_speed := Vector2(_player.velocity.x, _player.velocity.z).length()
	_rig.update_locomotion(delta, h_speed)
	# --- Aim-IK: Kopf + Blick folgen der Kamera ---
	var cam := _player.get_camera()
	if cam != null:
		var aim_point := cam.global_position + (-cam.global_transform.basis.z) * 6.0
		_rig.aim_head(aim_point, delta * 8.0)
	# --- Arm-IK: rechte Hand zum Greifer-Haltepunkt (nur beim Halten) ---
	if _grabber != null and _grabber.is_holding():
		var hold := _grabber.get_hold_point()
		var body_pivot: Node3D = _rig.bones["body"]
		var pole := body_pivot.global_position + (-_rig.global_transform.basis.z) * 0.6 + Vector3.DOWN * 0.4
		_rig.aim_arm("r", hold, pole)


## Für Phase-2-Spieler-Tod (später): Zugriff auf das Rig.
func get_rig() -> HumanoidRig:
	return _rig
