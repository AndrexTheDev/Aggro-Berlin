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
var _action_clip_time: float = -1.0
var _action_clip_duration: float = 0.0
var _vehicle_transition_active := false
const VEHICLE_TRANSITION_SPEED := 1.8
const VEHICLE_TRANSITION_DURATION := 0.52
signal action_event(clip_name: String, event_name: String)
const DRINK_ANIM_DURATION := 2.35
const SMOKE_ANIM_DURATION := 1.9
const MELEE_ANIM_DURATION := 0.52
const GESTURE_ANIM_DURATION := 1.6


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
	if _rig is GLBHumanoidRig:
		(_rig as GLBHumanoidRig).pose_event.connect(_on_rig_pose_event)
	_grabber = _player.get_node("Grabber") as PhysicsGrabber


func _on_rig_pose_event(clip_name: String, event_name: String) -> void:
	action_event.emit(clip_name, event_name)


## Ego: alles auf SHADOWS_ONLY (Kopf verschwindet, Schatten bleibt).
func set_first_person(first: bool) -> void:
	var mode := GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if first else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for child in find_children("*", "MeshInstance3D", true, false):
		(child as GeometryInstance3D).cast_shadow = mode


func _process(delta: float) -> void:
	# In Ego bleibt das Rig normalerweise still. Während des kurzen Fahrzeug-
	# Übergangs wird es weiter ausgewertet, damit die Bewegung als Schattenpose
	# sichtbar bleibt, ohne Viewmodel- oder Gameplay-Pfade umzuschalten.
	if _player.is_first_person() and not _vehicle_transition_active:
		return
	var h_speed := Vector2(_player.velocity.x, _player.velocity.z).length()
	_rig.update_locomotion(delta, h_speed)
	if _action_clip_time >= 0.0:
		_action_clip_time += delta
		if _action_clip_time >= _action_clip_duration:
			_rig.stop_pose_clip(0.16)
			_action_clip_time = -1.0
			_action_clip_duration = 0.0
			_vehicle_transition_active = false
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


## Spielt eine passende kurze Spieleranimation nach dem Konsumieren.
## Unbekannte/nicht darstellbare Substanzen bleiben bewusst ohne Animation.
static func substance_clip_for(id: String) -> String:
	match id:
		"alk_bier", "alk_korn":
			return "consume_drink"
		"tabak":
			return "consume_smoke"
	return ""


static func melee_clip_for(id: String, combo_index: int) -> String:
	# Fists alternate lead hands. Held melee props are attached to the right hand,
	# so keep their current strike on that side until weapon-specific clips exist.
	if id == "fists" and posmod(combo_index, 2) == 1:
		return "punch_l"
	return "punch_r"


static func kick_clip_for(combo_index: int) -> String:
	return "kick_l" if posmod(combo_index, 2) == 1 else "kick_r"


func _play_player_action(clip: String, duration: float) -> bool:
	if _player == null or not is_instance_valid(_player) or _player.is_dead():
		return false
	if _player.is_first_person():
		var vm := _player.get_node_or_null("CameraPivot/SpringArm3D/Camera3D/Viewmodel") as Viewmodel
		if vm != null:
			vm.play_action(clip, duration)
		# Viewmodel-Aktionen besitzen derzeit keine animierten Hit-Events;
		# Nahkampf/Durability bleiben daher sofortig wie im bisherigen Ego-Pfad.
		return false
	if not _rig.play_clip(clip, 0.12, true):
		return false
	_action_clip_time = 0.0
	_action_clip_duration = duration
	return true


func play_substance_animation(id: String) -> bool:
	var clip := substance_clip_for(id)
	if clip.is_empty():
		return false
	var duration := SMOKE_ANIM_DURATION if clip == "consume_smoke" else DRINK_ANIM_DURATION
	return _play_player_action(clip, duration)


func play_melee_animation(id: String, combo_index: int) -> bool:
	return _play_player_action(melee_clip_for(id, combo_index), MELEE_ANIM_DURATION)


func play_kick_animation(combo_index: int) -> bool:
	return _play_player_action(kick_clip_for(combo_index), 0.70)


## Eigener kurzer, einhändiger Provokationsgestus; der Rig-Clip ist eine
## armgestützte Point-Geste. Keine fremden Animations-/Audioassets.
func play_gesture_animation() -> bool:
	return _play_player_action("point", GESTURE_ANIM_DURATION)


## Kurzer Fahrzeugübergang. Entry/Exit teilen sich die vorhandenen Tür-/Sitz-
## Posen; abgespielt mit 1.8x, damit die Interaktion unter einer Sekunde bleibt.
func play_vehicle_transition(entering: bool) -> bool:
	if _player == null or not is_instance_valid(_player) or _player.is_dead() or _rig == null:
		return false
	var clip := "enter_car" if entering else "exit_car"
	if not _rig.play_clip_at_speed(clip, VEHICLE_TRANSITION_SPEED, 0.10):
		return false
	_action_clip_time = 0.0
	_action_clip_duration = VEHICLE_TRANSITION_DURATION
	_vehicle_transition_active = true
	return true


func is_vehicle_transition_active() -> bool:
	return _vehicle_transition_active


## Kurze traversal/action-Pose; First-Person geht ans Viewmodel, Third-Person
## nutzt ein vorhandenes Vollkörper-Fall-/Abfangprofil.
func play_traversal_animation(action: String, duration: float) -> bool:
	if _player != null and _player.is_first_person():
		var vm := _player.get_node_or_null("CameraPivot/SpringArm3D/Camera3D/Viewmodel") as Viewmodel
		if vm != null:
			vm.play_action(action, duration)
		return false
	return _play_player_action("fall", duration)


func cancel_action_animation() -> void:
	_action_clip_time = -1.0
	_action_clip_duration = 0.0
	_vehicle_transition_active = false
	# Stop both presentation paths unconditionally: camera switches can happen
	# while an old third-person clip is hidden or while the first-person VM is paused.
	if _rig != null:
		_rig.stop_pose_clip(0.14)
	if _player != null and is_instance_valid(_player):
		var vm := _player.get_node_or_null("CameraPivot/SpringArm3D/Camera3D/Viewmodel") as Viewmodel
		if vm != null:
			vm.cancel_action()


## Für Phase-2-Spieler-Tod (später): Zugriff auf das Rig.
func get_rig() -> HumanoidRig:
	return _rig
