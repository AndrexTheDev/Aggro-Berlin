extends Node
## ============================================================
## Gore — Autoload: Wunden, Dismemberment, Blut, Partikel, Ragdolls
## ------------------------------------------------------------
## PERFORMANCE / BUDGETS (hart):
##  * Blut-Decals: EIN MultiMeshInstance3D, Ring-Buffer max 150
##    -> 1 Draw Call für alle Blutflecken, älteste werden überschrieben.
##  * Dismemberment: Pool aus max 20 RigidBody3D-Chunks, ältester
##    wird wiederverwendet (kein queue_free im Hot-Path -> keine GC-Spikes).
##  * Ragdolls: Pool max 25, LOD 25 m (Nähe=Physik, Ferne=Bone-Anim).
##  * GPU-Partikel: gepoolte GPUParticles3D (Transform-Feedback im
##    Compatibility-Renderer!), one_shot + restart() statt emit_particle
##    (letzteres ist in Compatibility nicht verfügbar). fixed_fps=30.
##  * Wund-Shader: 12x vec4-Uniform, KEINE Render-Targets.
##  * LOD-Tick nur 4 Hz, Distanz-Checks quadratisch (kein sqrt im Loop).
## ============================================================

const MAX_DECALS := 150
const MAX_CHUNKS := 20
const MAX_PANELS := 12
const MAX_RAGDOLLS := 25
const RAGDOLL_LOD_DIST := 25.0
const CORPSE_HIDE_DIST := 70.0
const CORPSE_TTL := 40.0

var _decal_mm: MultiMeshInstance3D
var _decal_index: int = 0
var _decals_written: int = 0

var _soft_tex: ImageTexture = null

## Weiches radiales Sprite (Laufzeit-generiert, kein Datei-Asset):
## macht aus den bisher hartkantigen Quads weiche Blut-/Funken-/
## Rauchwolken (GL Compatibility-tauglich, 1 Textur für alle Emitter).
func _soft_particle_texture() -> ImageTexture:
	if _soft_tex != null:
		return _soft_tex
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	for y in 128:
		for x in 128:
			var dx := (float(x) - 63.5) / 63.5
			var dy := (float(y) - 63.5) / 63.5
			var d := sqrt(dx * dx + dy * dy)
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = a * a * (3.0 - 2.0 * a)   # smoothstep — weicher Abfall statt harter Kante
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	_soft_tex = ImageTexture.create_from_image(img)
	return _soft_tex


var _blood_emitters: Array[GPUParticles3D] = []
var _spark_emitters: Array[GPUParticles3D] = []
var _smoke_emitters: Array[GPUParticles3D] = []
var _blood_idx: int = 0
var _spark_idx: int = 0
var _smoke_idx: int = 0

var _chunks: Array[RigidBody3D] = []
var _chunk_index: int = 0
var _chunk_spawned: int = 0
var _chunk_shapes: Dictionary = {}
var _panels: Array[RigidBody3D] = []
var _panel_index: int = 0
var _panel_meshes: Dictionary = {}

var _ragdolls: Array[Ragdoll] = []
var _corpses: Array = []
var _lod_timer: float = 0.0
var _player: Node3D = null

var _explode_query: PhysicsShapeQueryParameters3D = null
var _explode_shape: SphereShape3D = null
var _quad_mesh: QuadMesh = null


func _ready() -> void:
	_build_decals()
	_build_emitters()
	_build_chunks()
	_build_panels()


# ------------------------------------------------------------
# Blut-Decal-Ring-Buffer (1 MultiMesh, 1 Draw Call)
# ------------------------------------------------------------

func _build_decals() -> void:
	_quad_mesh = QuadMesh.new()
	_quad_mesh.size = Vector2(1, 1)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.instance_count = MAX_DECALS
	mm.mesh = _quad_mesh
	for i in MAX_DECALS:
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), Vector3(0, -100, 0)))
		mm.set_instance_color(i, Color(1, 1, 1, 0))
	_decal_mm = MultiMeshInstance3D.new()
	_decal_mm.multimesh = mm
	_decal_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_decal_mm.custom_aabb = AABB(Vector3(-200, -20, -200), Vector3(400, 60, 400))
	var mat := ShaderMaterial.new()
	mat.shader = load("res://scripts/gore/blood.gdshader")
	mat.set_shader_parameter("splat", MatLib.get_blood_texture())
	_decal_mm.material_override = mat
	add_child(_decal_mm)


## Blutfleck auf Oberfläche (pos, normal). Ring-Buffer überschreibt den ältesten.
func spawn_decal(pos: Vector3, normal: Vector3, size: float = 0.9) -> void:
	var i := _decal_index
	_decal_index = (_decal_index + 1) % MAX_DECALS
	_decals_written += 1
	var z := normal.normalized()
	var t := Vector3.UP if absf(z.dot(Vector3.UP)) < 0.99 else Vector3.RIGHT
	var x := t.cross(z).normalized()
	var y := z.cross(x).normalized()
	# Phase 35: zufällige Rotation um die Normale + Größen-Jitter -> varied,
	# realistischere Blut-Splats (nicht alle gleich ausgerichtet).
	var ang := randf_range(0.0, TAU)
	var xr := x * cos(ang) + y * sin(ang)
	var yr := -x * sin(ang) + y * cos(ang)
	var sz := size * randf_range(0.85, 1.15)
	var basis := Basis(xr, yr, z).scaled(Vector3(sz, sz, sz))
	var xf := Transform3D(basis, pos + z * 0.015)
	var mm := _decal_mm.multimesh
	mm.set_instance_transform(i, xf)
	var shade := randf_range(0.7, 1.0)
	mm.set_instance_color(i, Color(shade, shade, shade, randf_range(0.75, 1.0)))


## Phase 35: größere, dunkle Blutpfütze am Boden (Todesstelle einer Figur).
## Nutzt denselben Ring-Buffer (1 Aufruf = 1 Decal), normal = UP.
func spawn_blood_pool(pos: Vector3, size: float = 1.8) -> void:
	var i := _decal_index
	_decal_index = (_decal_index + 1) % MAX_DECALS
	_decals_written += 1
	var z := Vector3.UP
	var x := Vector3.RIGHT
	var y := z.cross(x).normalized()
	var ang := randf_range(0.0, TAU)
	var xr := x * cos(ang) + y * sin(ang)
	var yr := -x * sin(ang) + y * cos(ang)
	var basis := Basis(xr, yr, z).scaled(Vector3(size, size, size))
	var mm := _decal_mm.multimesh
	mm.set_instance_transform(i, Transform3D(basis, pos + z * 0.02))
	mm.set_instance_color(i, Color(0.42, 0.42, 0.42, 0.95))   # dunkle Pfütze


# ------------------------------------------------------------
# GPU-Partikel-Pools (Compatibility: Transform-Feedback, restart())
# ------------------------------------------------------------

func _build_emitters() -> void:
	for i in 6:
		_blood_emitters.append(_make_emitter("blood"))
	for i in 4:
		_spark_emitters.append(_make_emitter("spark"))
	for i in 3:
		_smoke_emitters.append(_make_emitter("smoke"))


func _make_emitter(kind: String) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 1.0
	p.fixed_fps = 30
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-4, -4, -4), Vector3(8, 8, 8))
	var mat := ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	mat.emission_sphere_radius = 0.08
	mat.direction = Vector3(0, 1, 0)
	mat.gravity = Vector3(0, -9.8, 0)
	var quad := QuadMesh.new()
	var draw_mat := StandardMaterial3D.new()
	draw_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	draw_mat.vertex_color_use_as_albedo = true
	draw_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	draw_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	draw_mat.albedo_color = Color.WHITE
	draw_mat.albedo_texture = _soft_particle_texture()   # weiche statt harte Quads
	match kind:
		"blood":
			p.amount = 32
			p.lifetime = 0.6
			mat.spread = 35.0
			mat.initial_velocity_min = 2.0
			mat.initial_velocity_max = 5.0
			mat.scale_min = 0.5
			mat.scale_max = 1.2
			mat.color_ramp = _ramp([Color(0.5, 0.02, 0.02, 1), Color(0.22, 0.01, 0.01, 1), Color(0.1, 0, 0, 0)])
			quad.size = Vector2(0.07, 0.07)
		"spark":
			p.amount = 24
			p.lifetime = 0.4
			mat.spread = 60.0
			mat.initial_velocity_min = 4.0
			mat.initial_velocity_max = 9.0
			mat.scale_min = 0.4
			mat.scale_max = 1.0
			mat.color_ramp = _ramp([Color(1, 0.9, 0.4, 1), Color(1, 0.4, 0.1, 1), Color(0.3, 0.05, 0, 0)])
			quad.size = Vector2(0.05, 0.05)
		"smoke":
			p.amount = 16
			p.lifetime = 1.2
			mat.spread = 25.0
			mat.initial_velocity_min = 1.0
			mat.initial_velocity_max = 2.5
			mat.gravity = Vector3(0, 1.2, 0)
			mat.scale_min = 1.0
			mat.scale_max = 2.0
			mat.color_ramp = _ramp([Color(0.25, 0.24, 0.23, 0.5), Color(0.15, 0.15, 0.15, 0.3), Color(0.1, 0.1, 0.1, 0)])
			quad.size = Vector2(0.35, 0.35)
	p.process_material = mat
	quad.material = draw_mat
	p.draw_pass_1 = quad
	add_child(p)
	return p


func _ramp(colors: Array) -> GradientTexture1D:
	var g := Gradient.new()
	g.colors = PackedColorArray(colors)
	var tex := GradientTexture1D.new()
	tex.gradient = g
	return tex


func burst_blood(pos: Vector3, dir: Vector3) -> void:
	var p := _blood_emitters[_blood_idx]
	_blood_idx = (_blood_idx + 1) % _blood_emitters.size()
	p.global_position = pos
	(p.process_material as ParticleProcessMaterial).direction = dir.normalized()
	p.restart()


func burst_spark(pos: Vector3, dir: Vector3) -> void:
	var p := _spark_emitters[_spark_idx]
	_spark_idx = (_spark_idx + 1) % _spark_emitters.size()
	p.global_position = pos
	(p.process_material as ParticleProcessMaterial).direction = dir.normalized()
	p.restart()


func burst_smoke(pos: Vector3) -> void:
	var p := _smoke_emitters[_smoke_idx]
	_smoke_idx = (_smoke_idx + 1) % _smoke_emitters.size()
	p.global_position = pos
	p.restart()


# ------------------------------------------------------------
# Dismemberment-Chunk-Pool (max 20, Ring-Reuse)
# ------------------------------------------------------------

func _build_chunks() -> void:
	for i in MAX_CHUNKS:
		var body := RigidBody3D.new()
		body.freeze = true
		body.sleeping = true
		body.collision_layer = 0
		body.collision_mask = 0
		body.visible = false
		body.can_sleep = true
		body.linear_damp = 0.1
		body.angular_damp = 0.3
		var mi := MeshInstance3D.new()
		mi.name = "Mesh"
		mi.material_override = MatLib.get_mat("humanoid")
		body.add_child(mi)
		var col := CollisionShape3D.new()
		col.name = "Col"
		body.add_child(col)
		var flesh := MeshInstance3D.new()
		flesh.name = "FleshCap"
		flesh.mesh = HumanoidRig._get_cap_mesh("flesh")
		flesh.material_override = MatLib.get_mat("flesh")
		body.add_child(flesh)
		var bone_cap := MeshInstance3D.new()
		bone_cap.name = "BoneCap"
		bone_cap.mesh = HumanoidRig._get_cap_mesh("bone")
		bone_cap.material_override = MatLib.get_mat("bone")
		body.add_child(bone_cap)
		add_child(body)
		_chunks.append(body)


func _chunk_shape(kind: String) -> BoxShape3D:
	if _chunk_shapes.has(kind):
		return _chunk_shapes[kind]
	var size := Vector3(0.12, 0.3, 0.12)
	match kind:
		"head": size = Vector3(0.22, 0.26, 0.22)
		"arm_l", "arm_r": size = Vector3(0.11, 0.30, 0.11)
		"forearm_l", "forearm_r": size = Vector3(0.10, 0.28, 0.10)
		"thigh_l", "thigh_r": size = Vector3(0.14, 0.44, 0.14)
		"shin_l", "shin_r": size = Vector3(0.13, 0.42, 0.13)
	var bs := BoxShape3D.new()
	bs.size = size
	_chunk_shapes[kind] = bs
	return bs


## Gliedmaßen-Chunk spawnen (xf = globale Pose, impulse = Abtrenn-Impuls).
func spawn_chunk(kind: String, xf: Transform3D, impulse: Vector3) -> void:
	var body := _chunks[_chunk_index]
	_chunk_index = (_chunk_index + 1) % MAX_CHUNKS
	_chunk_spawned += 1
	var mi: MeshInstance3D = body.get_node("Mesh")
	mi.mesh = HumanoidRig.get_limb_mesh(kind)
	mi.position = Vector3.ZERO
	var col: CollisionShape3D = body.get_node("Col")
	col.shape = _chunk_shape(kind)
	col.position = Vector3.ZERO
	# Fleisch-/Knochen-Cap am abgetrennten Ende (oben, Kopf: unten).
	var cap_y := 0.15
	if kind == "head":
		cap_y = -0.13
	elif kind.begins_with("thigh"):
		cap_y = 0.22
	elif kind.begins_with("shin"):
		cap_y = 0.21
	var flesh: MeshInstance3D = body.get_node("FleshCap")
	flesh.position = Vector3(0, cap_y, 0)
	var bone_cap: MeshInstance3D = body.get_node("BoneCap")
	bone_cap.position = Vector3(0, cap_y + 0.03, 0)
	body.mass = _chunk_mass(kind)
	body.global_transform = xf
	body.freeze = false
	body.collision_layer = 4
	body.collision_mask = 1
	body.visible = true
	body.sleeping = false
	body.linear_velocity = Vector3.ZERO
	body.angular_velocity = Vector3.ZERO
	body.apply_central_impulse(impulse)


func _chunk_mass(kind: String) -> float:
	match kind:
		"head": return 6.0
		"arm_l", "arm_r": return 4.0
		"forearm_l", "forearm_r": return 3.0
		"thigh_l", "thigh_r": return 10.0
		"shin_l", "shin_r": return 6.0
	return 4.0


# ------------------------------------------------------------
# Fahrzeug-Karosserie-Panel-Pool (max 12, Ring-Reuse)
# ------------------------------------------------------------

func _build_panels() -> void:
	for i in MAX_PANELS:
		var body := RigidBody3D.new()
		body.freeze = true
		body.sleeping = true
		body.collision_layer = 0
		body.collision_mask = 0
		body.visible = false
		body.can_sleep = true
		body.linear_damp = 0.1
		body.angular_damp = 0.3
		var mi := MeshInstance3D.new()
		mi.name = "Mesh"
		mi.material_override = MatLib.get_mat("metal")
		body.add_child(mi)
		var col := CollisionShape3D.new()
		col.name = "Col"
		body.add_child(col)
		add_child(body)
		_panels.append(body)


## Karosserie-Panel abwerfen (Crash). size = Box-Maße, xf = globale Pose.
func spawn_panel(size: Vector3, xf: Transform3D, impulse: Vector3) -> void:
	var body := _panels[_panel_index]
	_panel_index = (_panel_index + 1) % MAX_PANELS
	var key := str(size)
	if not _panel_meshes.has(key):
		var bm := BoxMesh.new()
		bm.size = size
		_panel_meshes[key] = bm
	var mi: MeshInstance3D = body.get_node("Mesh")
	mi.mesh = _panel_meshes[key]
	mi.position = Vector3.ZERO
	var col: CollisionShape3D = body.get_node("Col")
	var bs := BoxShape3D.new()
	bs.size = size
	col.shape = bs
	col.position = Vector3.ZERO
	body.mass = 8.0
	body.global_transform = xf
	body.freeze = false
	body.collision_layer = 4
	body.collision_mask = 1
	body.visible = true
	body.sleeping = false
	body.linear_velocity = Vector3.ZERO
	body.angular_velocity = Vector3.ZERO
	body.apply_central_impulse(impulse)


# ------------------------------------------------------------
# Ragdoll-Pool (max 25) + Corpse-LOD
# ------------------------------------------------------------

func acquire_ragdoll() -> Ragdoll:
	for r in _ragdolls:
		if not r.active:
			return r
	if _ragdolls.size() < MAX_RAGDOLLS:
		var r := Ragdoll.new()
		add_child(r)
		_ragdolls.append(r)
		return r
	# Pool voll: ältesten aktiven stehlen (Budget bleibt hart bei 25).
	var oldest := _ragdolls[0]
	oldest.deactivate()
	return oldest


func release_ragdoll(r: Ragdoll) -> void:
	r.deactivate()


func register_corpse(npc: Node) -> void:
	if not _corpses.has(npc):
		_corpses.append(npc)


func unregister_corpse(npc: Node) -> void:
	_corpses.erase(npc)


func _process(delta: float) -> void:
	_lod_timer += delta
	if _lod_timer < 0.25:
		return
	_lod_timer = 0.0
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	if _player == null:
		return
	var ppos := _player.global_position
	for i in range(_corpses.size() - 1, -1, -1):
		# Variant statt Node: befreite Instanzen erst prüfen, dann casten
		# (typisierte Zuweisung einer freed instance wirft sonst ERROR).
		var npc = _corpses[i]
		if not is_instance_valid(npc):
			_corpses.remove_at(i)
			continue
		var d := ppos.distance_to(npc.global_position)
		npc.set_corpse_lod(d)
		npc.corpse_age += 0.25
		if npc.corpse_age >= CORPSE_TTL:
			npc.respawn()


# ------------------------------------------------------------
# Explosion: radialer Impuls + Schaden + Partikel + Shake
# ------------------------------------------------------------

func explode(pos: Vector3, radius: float = 5.0, force: float = 14.0, damage: float = 80.0) -> void:
	var world := get_viewport().find_world_3d()
	if world == null:
		return
	if _explode_query == null:
		_explode_shape = SphereShape3D.new()
		_explode_query = PhysicsShapeQueryParameters3D.new()
		_explode_query.shape = _explode_shape
		_explode_query.collision_mask = 4 | 8 | 16
		_explode_query.collide_with_bodies = true
	_explode_shape.radius = radius
	_explode_query.transform = Transform3D(Basis(), pos)
	var hits := world.direct_space_state.intersect_shape(_explode_query, 32)
	for hit in hits:
		var collider: Object = hit.get("collider")
		var falloff := 1.0 - clampf(pos.distance_to((collider as Node3D).global_position) / radius, 0.0, 1.0)
		if collider is RigidBody3D:
			var body := collider as RigidBody3D
			var dir := (body.global_position - pos).normalized() + Vector3.UP * 0.4
			body.apply_central_impulse(dir.normalized() * force * body.mass * falloff)
		elif collider is Node and collider.has_method("apply_damage"):
			var dir2 := ((collider as Node3D).global_position - pos).normalized()
			collider.call("apply_damage", damage * falloff, pos, dir2, "explosion", true)
	# Phase 12: Explosion schneidet ein Loch in die Welt (Kiez-Mod).
	if has_node("/root/Destruction"):
		get_node("/root/Destruction").carve(pos, radius * 0.85, force / 14.0)
	burst_spark(pos, Vector3.UP)
	burst_smoke(pos)
	Game.add_shake(0.6)
	Game.add_crime(15.0)   # Phase 5: Explosion ist ein Verbrechen.
	Game.emit_danger(pos, true)
	Sound.play_explosion(pos)   # Phase 38: Explosions-Sound (zentral).
	Game.show_hint("Explosion!", 1.0)


# ------------------------------------------------------------
# Perf-HUD-Zeile + Test-Getter
# ------------------------------------------------------------

func get_perf_line() -> String:
	var active_r := 0
	for r in _ragdolls:
		if r.active:
			active_r += 1
	return "\nGore: Ragdolls %d/%d | Chunks %d/%d | Decals %d/%d | Leichen %d" % [active_r, MAX_RAGDOLLS, mini(_chunk_spawned, MAX_CHUNKS), MAX_CHUNKS, mini(_decals_written, MAX_DECALS), MAX_DECALS, _corpses.size()]


func get_decal_index() -> int:
	return _decal_index


func get_decals_written() -> int:
	return _decals_written


func get_active_ragdoll_count() -> int:
	var n := 0
	for r in _ragdolls:
		if r.active:
			n += 1
	return n


func get_chunk(index: int) -> RigidBody3D:
	return _chunks[index]
