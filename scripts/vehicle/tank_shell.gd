class_name TankShell
extends Node3D
## ============================================================
## TankShell — Explosivgeschoss des Rhino (Phase 22)
## ------------------------------------------------------------
## Gerade Linie (Direct-Line-of-Sight wie GTA-Rhino), 70 m/s.
## Raycast-Flug statt Physik-Body: pro Schritt ein intersect_ray,
## bei Treffer Gore.explode (Radius 8, Schaden 160). Kein Compute,
## keine GPU-Partikel — die Explosion nutzt den bestehenden Gore-Pool.
## ============================================================

var velocity: Vector3 = Vector3.ZERO
var exclude: Array[RID] = []
var _life: float = TankLib.SHELL_LIFE
var _done: bool = false


func _ready() -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.14
	sm.height = 0.28
	sm.radial_segments = 8
	sm.rings = 6
	mi.mesh = sm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.6, 0.1)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.5, 0.05)
	m.emission_energy_multiplier = 2.0
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _physics_process(delta: float) -> void:
	if _done:
		return
	_life -= delta
	var from := global_position
	var to := from + velocity * delta
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from, to, 1 | 4 | 8 | 16)
	q.exclude = exclude
	var hit := space.intersect_ray(q)
	if not hit.is_empty():
		_explode(hit["position"])
		return
	global_position = to
	if _life <= 0.0:
		_explode(to)


func _explode(pos: Vector3) -> void:
	if _done:
		return
	_done = true
	Gore.explode(pos, TankLib.SHELL_RADIUS, TankLib.SHELL_FORCE, TankLib.SHELL_DAMAGE, true)   # Phase 71: Spieler-Panzer
	queue_free()
