class_name LassoSystem
extends Node3D
## ============================================================
## LassoSystem — Lasso (Figuren) und Abschleppseil (Fahrzeuge) (Phase 84)
## ------------------------------------------------------------
## Taste I: Seil auf das anvisierte Ziel werfen (Figur oder Fahrzeug,
## bis 14 m). Das Ziel hängt am Seil: es kann sich nicht weiter als
## die Seillänge entfernen und wird beim Weggehen nachgezogen.
## Nochmal I: Seil lösen. Automatisch gelöst wird bei toten Figuren,
## verschwundenen Zielen, zu großem Abstand oder im Fahrzeug.
## PERFORMANCE: 1 Raycast beim Wurf, pro Tick 1 Abstandsrechnung,
## 1 Seil-Mesh (skalierte Box).
## ============================================================

const RANGE := 14.0
const LEN_NPC := 6.0
const LEN_VEHICLE := 10.0
const NPC_PULL_GAIN := 8.0     # 1/s — Federhärte des Seils bei Figuren
const NPC_PULL_MAX := 6.0      # m/s
const VEH_PULL_GAIN := 6.0     # 1/s
const VEH_PULL_MAX := 9.0      # m/s
const VEH_ACCEL_MAX := 14.0    # m/s²
const VEH_DAMP := 1.5          # 1/s — das Seil bremst den Wagen auch bei lockerem Seil
const BREAK_FACTOR := 2.5      # Seil reißt bei x-facher Seillänge
const HEAT_NPC := 8.0

var _player: PlayerController = null
var _camera: Camera3D = null
var _target: Node3D = null
var _kind: String = ""          # "npc" oder "vehicle"
var _len: float = 0.0
var _ray: PhysicsRayQueryParameters3D
var _rope: MeshInstance3D = null
var _cooldown: float = 0.0


func setup(player: PlayerController, camera: Camera3D) -> void:
	_player = player
	_camera = camera
	# Läuft auch weiter, wenn der Spieler in einem Fahrzeug sitzt (dann löst
	# sich das Seil), und wird bei Pause nicht fälschlich getrennt.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ray = PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.ZERO, 8 | 16)
	_ray.exclude = [player.get_rid()]
	_rope = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.035, 0.035, 1.0)
	_rope.mesh = bm
	_rope.material_override = MatLib.get_mat("wood")
	_rope.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rope.top_level = true
	_rope.visible = false
	add_child(_rope)


func _unhandled_input(event: InputEvent) -> void:
	if not Gamepad.joypad_action_just_pressed(event, &"lasso"):
		return
	if _player.process_mode == Node.PROCESS_MODE_DISABLED:
		release()   # im Fahrzeug: Seil lösen
		return
	if not Game.input_blocked():
		throw()


## Seil werfen bzw. lösen (Taste I). Liefert true, wenn danach ein Ziel am Seil hängt.
func throw() -> bool:
	if _target != null:
		release()
		return false
	if _cooldown > 0.0 or _player == null or _camera == null or _player.is_dead():
		return false
	var from := _camera.global_position
	var dir := -_camera.global_transform.basis.z
	_ray.from = from
	_ray.to = from + dir * RANGE
	var hit := _player.get_world_3d().direct_space_state.intersect_ray(_ray)
	if hit.is_empty():
		Game.show_hint("Kein Ziel für das Seil in Reichweite", 1.2)
		_cooldown = 0.3
		return false
	var c: Object = hit.get("collider")
	if c is Node3D and (c as Node).is_in_group("npc"):
		return attach(c as Node3D, "npc")
	if c is RigidBody3D and (c as Node).is_in_group("vehicle"):
		return attach(c as Node3D, "vehicle")
	Game.show_hint("Seil hält nur an Figuren und Fahrzeugen", 1.2)
	_cooldown = 0.3
	return false


## Ziel ans Seil nehmen (Figur "npc" oder Fahrzeug "vehicle").
func attach(target: Node3D, kind: String) -> bool:
	if target == null or not is_instance_valid(target):
		return false
	if kind == "npc":
		var npc := target as NpcAI
		if npc == null or npc.is_dead() or npc.in_vehicle:
			return false
		npc.lassoed = true
		npc._lasso_pull = Vector3.ZERO
		_len = LEN_NPC
		Game.add_crime(HEAT_NPC, _player.global_position, "assault", npc)
		Game.show_hint("Lasso sitzt — [I] lösen", 1.6)
	elif kind == "vehicle":
		if not (target is RigidBody3D) or not ("towed" in target):
			return false
		target.set("towed", true)
		_len = LEN_VEHICLE
		Game.show_hint("Abschleppseil sitzt — [I] lösen", 1.6)
	else:
		return false
	_target = target
	_kind = kind
	return true


func release() -> void:
	if _target != null and is_instance_valid(_target):
		if _kind == "npc":
			var npc := _target as NpcAI
			if npc != null:
				npc.lassoed = false
				npc._lasso_pull = Vector3.ZERO
		elif "towed" in _target:
			_target.set("towed", false)
	_target = null
	_kind = ""
	_len = 0.0
	if _rope != null:
		_rope.visible = false


func is_active() -> bool:
	return _target != null


func get_target() -> Node3D:
	return _target


func get_kind() -> String:
	return _kind


func get_length() -> float:
	return _len


func _physics_process(delta: float) -> void:
	_cooldown = maxf(0.0, _cooldown - delta)
	if _target == null:
		return
	# Spieler tot, in der Bahn oder im Fahrzeug (Knoten abgeschaltet) → Seil lösen.
	if not is_instance_valid(_target) or _player.is_dead() or Game.transit_riding \
			or _player.process_mode == Node.PROCESS_MODE_DISABLED:
		release()
		return
	var npc := _target as NpcAI
	if _kind == "npc" and (npc == null or npc.is_dead()):
		release()
		return
	var hand := _hand_pos()
	var to := _target.global_position - hand
	to.y = 0.0   # das Seil zieht waagerecht
	var dist := to.length()
	if dist > _len * BREAK_FACTOR:
		release()
		Game.show_hint("Seil gerissen", 1.2)
		return
	var excess := dist - _len
	var dir := -to / maxf(dist, 0.001)
	if _kind == "npc":
		if excess > 0.0:
			npc._lasso_pull = dir * minf(excess * NPC_PULL_GAIN, NPC_PULL_MAX)
		else:
			npc._lasso_pull = Vector3.ZERO
		_update_rope(hand, _target.global_position + Vector3.UP * 1.0)
	else:
		var body := _target as RigidBody3D
		if body != null:
			# Das Seil bremst den Wagen immer etwas ab (er soll nicht am Spieler
			# vorbeirollen) und zieht ihn an, sobald es gespannt ist.
			var damp := maxf(0.0, 1.0 - VEH_DAMP * delta)
			var v := body.linear_velocity
			v.x *= damp
			v.z *= damp
			body.linear_velocity = v
			if excess > 0.0:
				var along := v.dot(dir)
				var want := minf(excess * VEH_PULL_GAIN, VEH_PULL_MAX)
				if along < want:
					body.apply_central_force(dir * body.mass * minf((want - along) * 10.0, VEH_ACCEL_MAX))
		_update_rope(hand, _target.global_position + Vector3.UP * 0.6)


func _hand_pos() -> Vector3:
	return _player.global_position + Vector3(0, 1.25, 0) + _player.global_transform.basis.x * 0.3


func _update_rope(a: Vector3, b: Vector3) -> void:
	var d := b - a
	var dist := d.length()
	if dist < 0.05:
		_rope.visible = false
		return
	_rope.visible = true
	var dir := d / dist
	var up := Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT
	var basis := Basis().looking_at(dir, up).scaled_local(Vector3(1.0, 1.0, dist))
	_rope.global_transform = Transform3D(basis, (a + b) * 0.5)
