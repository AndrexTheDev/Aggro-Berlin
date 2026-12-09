class_name PeeSystem
extends Node3D
## ============================================================
## PeeSystem — Pinkeln per Taste (Phase 79, Idee: Postal 2)
## ------------------------------------------------------------
##  * [K] halten: Strahl aus Tropfen (ballistisch, 1 Raycast je
##    Tropfen und Physik-Tick), Ursprung vor dem Spieler.
##  * Treffer auf Boden -> gelbe Pfütze (MultiMesh-Ringpuffer).
##  * Treffer auf NPC -> die angespinkelte Person reagiert (Wut
##    oder Flucht), Zeugen melden "Erregung öffentlichen Ärgernisses".
##  * Treffer auf Feuer -> löscht (take_water), wie in Postal 2.
##  * Blase: füllt sich von selbst (150 s), leert sich beim Pinkeln.
## PERFORMANCE: 1 MultiMesh für Tropfen, 1 für Pfützen, keine
## Partikel, keine Lichter, keine Allokation im Hot-Path.
## ============================================================

const MAX_DROPS := 28
const DROP_LIFE := 1.6
const EMIT_INTERVAL := 0.03
const SPEED := 5.4
const GRAVITY := 9.8
const BLADDER_REFILL_S := 150.0
const DRAIN_PER_S := 0.2
const PUDDLE_MAX := 20
const PUDDLE_LIFE := 50.0
const PUDDLE_GROW := 0.12
const PUDDLE_MAX_R := 1.1
const NPC_HEAT := 6.0
const NPC_COOLDOWN_S := 4.0
const EXTINGUISH := 0.8
const FIRE_RADIUS := 1.3
const SOUND_INTERVAL := 0.28
const MASK := 1 | 4 | 8 | 16

var bladder: float = 1.0
## Test-/Skript-Hebel: pinkeln ohne Tastendruck.
var forced: bool = false
var _player: PlayerController
var _camera: Camera3D
var _pos: PackedVector3Array = PackedVector3Array()
var _vel: PackedVector3Array = PackedVector3Array()
var _life: PackedFloat32Array = PackedFloat32Array()
var _active: int = 0
var _emit: float = 0.0
var _sound_t: float = 0.0
var _peeing: bool = false
var _ray: PhysicsRayQueryParameters3D
var _drop_mm: MultiMesh
var _puddle_mm: MultiMesh
var _puddle_pos: PackedVector3Array = PackedVector3Array()
var _puddle_r: PackedFloat32Array = PackedFloat32Array()
var _puddle_age: PackedFloat32Array = PackedFloat32Array()
var _puddle_next: int = 0
var _npc_cd: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _stream_count: int = 0
var _puddle_count: int = 0
var _npc_hits: int = 0


func setup(player: PlayerController, camera: Camera3D) -> void:
	_player = player
	_camera = camera
	_pos.resize(MAX_DROPS)
	_vel.resize(MAX_DROPS)
	_life.resize(MAX_DROPS)
	_puddle_pos.resize(PUDDLE_MAX)
	_puddle_r.resize(PUDDLE_MAX)
	_puddle_age.resize(PUDDLE_MAX)
	_ray = PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.ZERO, MASK)
	_ray.collide_with_areas = false
	_ray.exclude = [_player.get_rid()]
	_rng.seed = 79
	_drop_mm = _make_mm(_drop_mesh(), MAX_DROPS, false)
	_puddle_mm = _make_mm(_puddle_mesh(), PUDDLE_MAX, true)
	_update_visuals(0.0)


func _make_mm(mesh: Mesh, count: int, colors: bool) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = colors
	mm.mesh = mesh
	mm.instance_count = count
	mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.top_level = true
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mm


func _drop_mesh() -> Mesh:
	var bm := BoxMesh.new()
	bm.size = Vector3(0.03, 0.03, 0.14)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.95, 0.9, 0.35, 0.9)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.material = m
	return bm


func _puddle_mesh() -> Mesh:
	var pm := PlaneMesh.new()
	pm.size = Vector2(2.0, 2.0)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.85, 0.78, 0.2, 0.55)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	pm.material = m
	return pm


func _physics_process(delta: float) -> void:
	if _player == null or _camera == null:
		return
	var want := forced or (Input.is_action_pressed("pee") and not Game.input_blocked()
		and not _player.is_dead() and not _player.is_in_water())
	if not want:
		bladder = minf(1.0, bladder + delta / BLADDER_REFILL_S)
	if want and bladder <= 0.0:
		want = false
		if not _peeing:
			Game.show_hint("Blase leer — trink erst was", 1.2)
	if want and not _peeing:
		Game.show_hint("Pinkeln — [K] halten", 1.0)
	_peeing = want
	if want:
		bladder = maxf(0.0, bladder - DRAIN_PER_S * delta)
		_emit -= delta
		while _emit <= 0.0:
			_emit += EMIT_INTERVAL
			_spawn_drop()
		_sound_t -= delta
		if _sound_t <= 0.0:
			_sound_t = SOUND_INTERVAL
			Sound.play_3d("pee_stream", _player.global_position, -14.0, 18.0)
	else:
		_emit = 0.0
	# Abklingzeiten der NPC-Reaktionen.
	if not _npc_cd.is_empty():
		for id: int in _npc_cd.keys():
			var left := float(_npc_cd[id]) - delta
			if left <= 0.0:
				_npc_cd.erase(id)
			else:
				_npc_cd[id] = left
	_simulate(delta)
	_update_visuals(delta)


func _spawn_drop() -> void:
	if _active >= MAX_DROPS:
		return
	var fwd := -_camera.global_transform.basis.z
	var origin := _player.global_position + Vector3(0, 0.5 if _player.is_crouching() else 0.82, 0) + fwd * 0.28
	var dir := (fwd + Vector3(0, 0.12, 0)).normalized()
	var jitter := Vector3(_rng.randf_range(-0.035, 0.035), _rng.randf_range(-0.02, 0.05),
		_rng.randf_range(-0.035, 0.035))
	_pos[_active] = origin
	_vel[_active] = (dir + jitter) * SPEED + _player.velocity * 0.5
	_life[_active] = DROP_LIFE
	_active += 1
	_stream_count += 1


func _simulate(delta: float) -> void:
	if _active == 0:
		return
	var space := get_world_3d().direct_space_state
	var i := 0
	while i < _active:
		_life[i] -= delta
		var v := _vel[i]
		v.y -= GRAVITY * delta
		var from := _pos[i]
		var to := from + v * delta
		_ray.from = from
		_ray.to = to
		var hit := space.intersect_ray(_ray)
		var dead := _life[i] <= 0.0
		if not hit.is_empty():
			_on_hit(hit)
			dead = true
		if dead:
			_active -= 1
			_pos[i] = _pos[_active]
			_vel[i] = _vel[_active]
			_life[i] = _life[_active]
			continue
		_pos[i] = to
		_vel[i] = v
		i += 1


func _on_hit(hit: Dictionary) -> void:
	var collider: Object = hit.get("collider")
	var p: Vector3 = hit["position"]
	if collider is Node:
		var n := collider as Node
		if n.is_in_group("npc") and n.has_method("on_peed"):
			var id := n.get_instance_id()
			if not _npc_cd.has(id):
				_npc_cd[id] = NPC_COOLDOWN_S
				_npc_hits += 1
				n.call("on_peed", _player)
				Game.add_crime(NPC_HEAT, _player.global_position, "indecency", n)
		elif n.has_method("take_water"):
			n.call("take_water", EXTINGUISH)
	# Flammen haben keinen Collider -> Feuer in der Nähe des Einschlags löschen.
	for f in get_tree().get_nodes_in_group("fire"):
		var fn := f as Node3D
		if fn == null or not fn.has_method("take_water"):
			continue
		if fn.has_method("take_water_at"):
			fn.call("take_water_at", p, EXTINGUISH)   # Phase 80: Spuren
		elif fn.global_position.distance_to(p) <= FIRE_RADIUS:
			fn.call("take_water", EXTINGUISH)
	var normal: Vector3 = hit.get("normal", Vector3.UP)
	if normal.y > 0.6:
		_add_puddle(p)


func _add_puddle(p: Vector3) -> void:
	for i in PUDDLE_MAX:
		if _puddle_r[i] > 0.0 and _puddle_pos[i].distance_to(p) < _puddle_r[i] + 0.35:
			_puddle_r[i] = minf(PUDDLE_MAX_R, _puddle_r[i] + PUDDLE_GROW)
			_puddle_age[i] = 0.0
			return
	var idx := _puddle_next
	_puddle_next = (_puddle_next + 1) % PUDDLE_MAX
	_puddle_pos[idx] = p + Vector3(0, 0.02, 0)
	_puddle_r[idx] = 0.22
	_puddle_age[idx] = 0.0
	_puddle_count += 1


func _update_visuals(delta: float) -> void:
	_drop_mm.visible_instance_count = _active
	for i in _active:
		var v := _vel[i]
		var dir := v.normalized() if v.length_squared() > 0.0001 else Vector3.FORWARD
		var up := Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT
		_drop_mm.set_instance_transform(i, Transform3D(Basis.looking_at(dir, up), _pos[i]))
	var shown := 0
	for i in PUDDLE_MAX:
		if _puddle_r[i] <= 0.0:
			continue
		_puddle_age[i] += delta
		var fade := clampf(1.0 - _puddle_age[i] / PUDDLE_LIFE, 0.0, 1.0)
		if fade <= 0.0:
			_puddle_r[i] = 0.0
			continue
		var r := _puddle_r[i]
		_puddle_mm.set_instance_transform(shown, Transform3D(Basis().scaled(Vector3(r, 1.0, r)), _puddle_pos[i]))
		_puddle_mm.set_instance_color(shown, Color(1, 1, 1, fade))
		shown += 1
	_puddle_mm.visible_instance_count = shown


# ------------------------------------------------------------
# Test-API
# ------------------------------------------------------------

func is_peeing() -> bool:
	return _peeing


func drop_count() -> int:
	return _active


func stream_count() -> int:
	return _stream_count


func puddle_count() -> int:
	return _puddle_count


func npc_hit_count() -> int:
	return _npc_hits


func active_puddles() -> int:
	return _puddle_mm.visible_instance_count
