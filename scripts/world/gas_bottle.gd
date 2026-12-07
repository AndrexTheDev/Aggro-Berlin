class_name GasBottle
extends RigidBody3D
## ============================================================
## GasBottle — Zerstörbares Prop mit Explosion (Phase 2 Kernsystem).
## ------------------------------------------------------------
## PERFORMANCE:
##  * Physik-Process nur aktiv, während die Flasche "tot" ist (Respawn-
##    Timer). Im Normalfall 0 CPU-Kosten (set_physics_process(false)).
##  * Explosion = EINE gecachte Sphere-Query in Gore.explode (radialer
##    Impuls auf alle Bodies + Schaden an NPCs), keine per-Frame-Checks.
##  * Pool-Reuse: Flasche wird nach 20 s an Ort und Stelle wiederbelebt
##    (kein queue_free -> keine GC-Spikes, kein Mesh-Rebuild).
## ============================================================

const MAX_HEALTH := 20.0
const RESPAWN_TIME := 20.0

var health: float = MAX_HEALTH
var _exploded: bool = false
var _spawn_pos: Vector3 = Vector3.ZERO
var _respawn_timer: float = 0.0


func _ready() -> void:
	_spawn_pos = global_position
	set_physics_process(false)


func on_kicked(from_pos: Vector3, melee_factor: float = 1.0) -> void:
	var dir := (global_position - from_pos).normalized()
	apply_damage(15.0 * melee_factor, global_position + Vector3.UP * 0.3, dir, "kick")


## Phase 8: Pool-Reset für Sabotage-Aufträge (ohne queue_free/Neuaufbau).
func reset(pos: Vector3) -> void:
	_spawn_pos = pos
	global_position = pos
	health = MAX_HEALTH
	_exploded = false
	_respawn_timer = 0.0
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	freeze = false
	visible = true
	collision_layer = 4
	collision_mask = 1 | 2 | 4 | 8 | 16
	set_physics_process(false)


## Damage-Schnittstelle (kompatibel mit Waffen/Explosionen in P3/P5).
func apply_damage(amount: float, hit_pos: Vector3, dir: Vector3, _type: String = "bullet", _can_dismember: bool = false) -> void:
	if _exploded:
		return
	health -= amount
	Gore.burst_spark(hit_pos, dir)
	if health <= 0.0:
		_explode()


func _explode() -> void:
	_exploded = true
	Gore.explode(global_position, 5.0, 16.0, 85.0)
	visible = false
	collision_layer = 0
	collision_mask = 0
	freeze = true
	_respawn_timer = RESPAWN_TIME
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	if not _exploded:
		return
	_respawn_timer -= delta
	if _respawn_timer <= 0.0:
		_exploded = false
		health = MAX_HEALTH
		global_position = _spawn_pos
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO
		freeze = false
		visible = true
		collision_layer = 4
		collision_mask = 1 | 2 | 4 | 8 | 16
		set_physics_process(false)
