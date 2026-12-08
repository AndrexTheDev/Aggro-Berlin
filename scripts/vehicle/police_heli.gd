class_name PoliceHeli
extends AnimatableBody3D
## ============================================================
## PoliceHeli — Polizei-Heli-Verfolgung (Phase 24)
## ------------------------------------------------------------
## GTA5 Police Maverick: kreist ab 3★ über dem Spieler, nachts
## Suchscheinwerfer, Feuer frei nach ~2,5 s Spotlight-Lock, 2
## Schützen (7 Schaden/Salve). Abschießbar (RPG/Granate = 1 Treffer),
## trudelt ab, explodiert am Boden, Abschießen erhöht Wanted.
## Rückzug bei <3★ (vom PoliceAir-Manager gesteuert).
## ------------------------------------------------------------
## PERFORMANCE: AnimatableBody3D (sync_to_physics=false, P23-Lehre),
## layer 16 / mask 0 — fliegt in 40 m, kollidiert nichts, aber
## Waffen-Ray (mask 1|4|8|16) trifft → apply_damage. 1 gemergtes
## Mesh + 2 Rotor-Meshes + 1 Spotlight-Kegel (emissiv, KEIN Licht).
## Orbit = reine Transform-Animation, 1 LOS-Ray + 1 Feuer-Ray/Tick.
## ============================================================

enum State { ORBIT, RETREAT, CRASH }

var _target: PlayerController = null
var _idx: int = 0
var _state: State = State.ORBIT
var _orbit_t: float = 0.0
var _lock: float = 0.0
var _fire_timer: float = 0.0
var _hp: float = PoliceHeliLib.HELI_HP
var _crash_vel: float = 0.0
var _rotor: MeshInstance3D = null
var _tail_rotor: MeshInstance3D = null
var _spotlight: MeshInstance3D = null
var _los_ray: PhysicsRayQueryParameters3D
var _rng := RandomNumberGenerator.new()
var _night: bool = false
# Phase 87 (Audio): Rotor.
var _audio: VehicleAudio = null


func _init() -> void:
	collision_layer = 16
	collision_mask = 0            # nichts kollidieren — nur getroffen werden
	sync_to_physics = false       # Transform wirkt sofort (P23-Lehre)


func _ready() -> void:
	add_to_group("surfable")   # Phase 81: Mitnahme über SurfSystem
	add_to_group("police_heli")
	_rng.seed = 242424 + _idx
	_build_mesh()
	_build_rotors()
	_build_spotlight()
	_build_collider()
	_audio = VehicleAudio.new(self, "engine_heli")   # Phase 87 (Audio)
	_audio.max_distance = 260.0
	_los_ray = PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.ZERO, 1 | 4)
	_los_ray.exclude = [get_rid()]


func set_target(p: PlayerController, idx: int) -> void:
	_target = p
	_idx = idx
	_orbit_t = float(idx) * 2.0


func _build_mesh() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Rumpf-Kabine
	WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(0, 0, 0)), Vector3(1.8, 1.7, 4.6))
	# Nase / Cockpit (vorn = -Z)
	WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(0, -0.1, -2.5)), Vector3(1.4, 1.2, 1.0))
	# Heckausleger (+Z)
	WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(0, 0.3, 3.9)), Vector3(0.5, 0.5, 3.2))
	# Heckflosse
	WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(0, 0.9, 5.4)), Vector3(0.15, 1.4, 0.8))
	# Kufen
	for x in [-0.85, 0.85]:
		WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(x, -1.0, 0)), Vector3(0.15, 0.15, 4.1))
		WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(x, -0.5, -0.8)), Vector3(0.12, 1.0, 0.12))
		WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(x, -0.5, 0.8)), Vector3(0.12, 1.0, 0.12))
	# Rotor-Mast
	WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(0, 1.1, 0)), Vector3(0.25, 0.5, 0.25))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = MatLib.get_mat("police")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	# Weißer Streifen (Polizei-Lackierung, 1 kleines Mesh).
	var stripe := MeshInstance3D.new()
	var sm := SurfaceTool.new()
	sm.begin(Mesh.PRIMITIVE_TRIANGLES)
	WorldStreamer._append_box(sm, Transform3D(Basis(), Vector3(0, 0.2, 0)), Vector3(1.85, 0.4, 4.0))
	stripe.mesh = sm.commit()
	# Phase 49 (HL2-Finish): Emaille-Lackierung (Polizei-Streifen).
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.9, 0.9, 0.92)
	wm.metallic = 0.35
	wm.roughness = 0.40
	stripe.material_override = wm
	stripe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(stripe)


func _build_rotors() -> void:
	_rotor = MeshInstance3D.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	WorldStreamer._append_box(st, Transform3D(Basis(), Vector3.ZERO), Vector3(9.5, 0.08, 0.3))
	WorldStreamer._append_box(st, Transform3D(Basis(), Vector3.ZERO), Vector3(0.3, 0.08, 9.5))
	_rotor.mesh = st.commit()
	_rotor.material_override = MatLib.get_mat("poi_dark")
	_rotor.position = Vector3(0, 1.4, 0)
	_rotor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_rotor)
	_tail_rotor = MeshInstance3D.new()
	var tt := SurfaceTool.new()
	tt.begin(Mesh.PRIMITIVE_TRIANGLES)
	WorldStreamer._append_box(tt, Transform3D(Basis(), Vector3.ZERO), Vector3(0.08, 1.6, 0.2))
	WorldStreamer._append_box(tt, Transform3D(Basis(), Vector3.ZERO), Vector3(0.08, 0.2, 1.6))
	_tail_rotor.mesh = tt.commit()
	_tail_rotor.material_override = MatLib.get_mat("poi_dark")
	_tail_rotor.position = Vector3(0.3, 0.9, 5.4)
	_tail_rotor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_tail_rotor)


func _build_spotlight() -> void:
	# Emissiver Kegel (KEIN Licht — iGPU). Nur nachts sichtbar.
	_spotlight = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.3
	cm.bottom_radius = PoliceHeliLib.DOWNWASH_RADIUS
	cm.height = PoliceHeliLib.ALTITUDE
	cm.radial_segments = 12
	_spotlight.mesh = cm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.95, 0.7, 0.10)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.95, 0.7)
	m.emission_energy_multiplier = 0.4
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_spotlight.material_override = m
	_spotlight.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_spotlight.visible = false
	add_child(_spotlight)


func _build_collider() -> void:
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.0, 2.0, 5.0)
	col.shape = box
	add_child(col)


func _physics_process(delta: float) -> void:
	# Phase 87 (Audio): Rotor dröhnt, bis der Heli abstürzt.
	if _audio != null:
		_audio.tick(delta, _state != State.CRASH, 0.8, 0.8)
	# Rotoren drehen immer (auch im Crash).
	if _rotor != null:
		_rotor.rotate_y(delta * 22.0)
	if _tail_rotor != null:
		_tail_rotor.rotate_x(delta * 30.0)
	match _state:
		State.ORBIT:
			_orbit(delta)
		State.RETREAT:
			_retreat(delta)
		State.CRASH:
			_crash(delta)


func _orbit(delta: float) -> void:
	if _target == null or not is_instance_valid(_target):
		return
	_orbit_t += delta
	var want := PoliceHeliLib.orbit_pos(_target.global_position, _orbit_t, _idx)
	# Sanft zur Orbit-Position gleiten (CHASE_SPEED gedeckelt).
	var to := want - global_position
	var step := PoliceHeliLib.CHASE_SPEED * delta
	if to.length() > step:
		global_position += to.normalized() * step
	else:
		global_position = want
	# Zum Spieler ausrichten (Yaw).
	var look := _target.global_position - global_position
	look.y = 0.0
	if look.length() > 0.1:
		var yaw := atan2(look.x, look.z)
		rotation.y = yaw
	# Spotlight nachts auf den Spieler richten.
	var dn := get_tree().get_first_node_in_group("day_night")
	_night = dn != null and dn.has_method("get_hour") and PoliceHeliLib.spotlight_active(float(dn.call("get_hour")))
	_update_spotlight()
	# Sichtlinie + Lock + Feuer.
	var has_los := _check_los()
	var dist := global_position.distance_to(_target.global_position)
	_lock = PoliceHeliLib.advance_lock(_lock, has_los, delta)
	_fire_timer -= delta
	if PoliceHeliLib.should_fire(_lock, has_los, dist) and _fire_timer <= 0.0:
		_fire()
		_fire_timer = PoliceHeliLib.FIRE_INTERVAL


func _check_los() -> bool:
	if _target == null or not is_instance_valid(_target):
		return false
	var to := _target.global_position + Vector3(0, 1.0, 0)
	_los_ray.from = global_position
	_los_ray.to = to
	var hit := get_world_3d().direct_space_state.intersect_ray(_los_ray)
	# Frei, wenn nichts getroffen oder der Spieler selbst (layer 2 nicht in mask).
	return hit.is_empty()


func _update_spotlight() -> void:
	if _spotlight == null:
		return
	_spotlight.visible = _night and _state == State.ORBIT
	if _spotlight.visible and _target != null and is_instance_valid(_target):
		# Kegel vom Heli zum Spieler (Mitte dazwischen, Höhe halbiert).
		var mid := (global_position + _target.global_position) * 0.5
		_spotlight.global_position = mid
		_spotlight.global_rotation = Vector3.ZERO


func _fire() -> void:
	if _target == null or not is_instance_valid(_target):
		return
	var dir := (_target.global_position + Vector3(0, 1.0, 0) - global_position).normalized()
	dir = (dir + Vector3(
		_rng.randf_range(-PoliceHeliLib.FIRE_SPREAD, PoliceHeliLib.FIRE_SPREAD),
		_rng.randf_range(-PoliceHeliLib.FIRE_SPREAD, PoliceHeliLib.FIRE_SPREAD),
		_rng.randf_range(-PoliceHeliLib.FIRE_SPREAD, PoliceHeliLib.FIRE_SPREAD))).normalized()
	var dist := global_position.distance_to(_target.global_position)
	# Trefferwürfel: nah trifft öfter (Streuuung vs Spielerbreite).
	var hit_chance := clampf(1.0 - dist / PoliceHeliLib.FIRE_RANGE * 0.6, 0.3, 0.9)
	Gore.burst_spark(global_position + dir * 3.0, dir)
	if _rng.randf() < hit_chance:
		_target.apply_damage(PoliceHeliLib.fire_damage_at(dist), _target.global_position + Vector3.UP, dir, "bullet", false)


func retreat() -> void:
	if _state != State.CRASH:
		_state = State.RETREAT
		if _spotlight != null:
			_spotlight.visible = false


func _retreat(delta: float) -> void:
	# Weg vom Spieler, aufwärts, bis Despawn-Distanz.
	var away := Vector3(0.3, 0.5, 0.8).normalized()
	if _target != null and is_instance_valid(_target):
		away = (global_position - _target.global_position)
		away.y = 0.0
		away = away.normalized() + Vector3(0, 0.4, 0)
	global_position += away.normalized() * PoliceHeliLib.RETREAT_SPEED * delta
	if _target == null or not is_instance_valid(_target) \
			or global_position.distance_to(_target.global_position) > PoliceHeliLib.DESPAWN_DIST:
		queue_free()


## Waffen-Treffer (WeaponSystem ruft apply_damage auf dem Collider).
func apply_damage(amount: float, _hit_pos: Vector3, _dir: Vector3, _type: String = "bullet", _can_dismember: bool = false) -> void:
	if _state == State.CRASH:
		return
	_hp -= amount
	if _hp <= 0.0 or PoliceHeliLib.is_instant_kill(amount):
		_start_crash()


func _start_crash() -> void:
	_state = State.CRASH
	_crash_vel = 2.0
	if _spotlight != null:
		_spotlight.visible = false
	Game.show_hint("Polizei-Heli abgeschossen!", 2.0)
	# Abschießen erhöht das Wanted Level (GTA-Rezept).
	Game.add_crime(20.0)


func _crash(delta: float) -> void:
	_crash_vel += PoliceHeliLib.CRASH_GRAVITY * delta
	global_position.y -= _crash_vel * delta
	rotate_y(PoliceHeliLib.CRASH_SPIN * delta)
	rotation.z += delta * 1.5
	if global_position.y <= 1.0:
		_impact()


func _impact() -> void:
	Gore.explode(global_position, 6.0, 16.0, 70.0)
	queue_free()


# ------------------------------------------------------------
# Status-Getter (Test + HUD)
# ------------------------------------------------------------

func _exit_tree() -> void:
	if _audio != null:
		_audio.stop_all()


func get_state() -> State:
	return _state


func get_hp() -> float:
	return _hp


func get_lock() -> float:
	return _lock


func is_crashing() -> bool:
	return _state == State.CRASH


func is_retreating() -> bool:
	return _state == State.RETREAT


func force_fire() -> void:
	_lock = PoliceHeliLib.SPOTLIGHT_LOCK
	_fire()


func set_night(v: bool) -> void:
	_night = v
	_update_spotlight()
