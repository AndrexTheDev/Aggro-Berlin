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
const MAX_BLOOD_POOLS := 24
const MAX_CHUNKS := 24
const MAX_PARTS := 12
const MAX_PANELS := 12
const MAX_RAGDOLLS := 25
const MAX_GUTS := 14
const MAX_SHARDS := 24
## Phase 65: Actionfilm-Streak-Sprays (CPU-Ballistik, 1 MultiMesh,
## echte Laengsstaffelung entlang der Geschwindigkeit).
const MAX_STREAKS := 48
const MAX_RINGS := 8
const MAX_BULLET_DECALS := 64
const MAX_BLEEDERS := 8
const MAX_FLASH := 2
const RAGDOLL_LOD_DIST := 25.0
const CORPSE_HIDE_DIST := 70.0
const CORPSE_TTL := 40.0

var _decal_mm: MultiMeshInstance3D
var _decal_index: int = 0
var _decals_written: int = 0
## Phase 57: Zweite Blut-Decal-Ebene — Blutpfützen (Todesstellen) auf eigenem
## Ring-Buffer + eigenem MultiMesh (1 Draw Call, z=0.025 ueber der Decal-Ebene
## z=0.015/0.02). Kein Ring-Konflikt mit den 150 Splats, kein Z-Fighting.
var _pool_mm: MultiMeshInstance3D
var _pool_index: int = 0
var _pools_written: int = 0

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


## Phase 65: Streak-System + Splatter-Ringe (Actionfilm, prozedural).
var _streak_mm: MultiMeshInstance3D
var _streak_index := 0
var _streaks_spawned := 0
var _streaks: Array = []          # {pos, vel, life, max_life, size}
var _streak_box: BoxMesh = null
var _ring_mm: MultiMeshInstance3D
var _ring_index := 0
var _rings_written := 0
var _ring_tex: ImageTexture = null
var _gib_meshes: Dictionary = {}  # kind -> Mesh (rib/pelvis/skull/spine)
var _bone_stub_mesh: CylinderMesh = null

var _blood_emitters: Array[GPUParticles3D] = []
var _spark_emitters: Array[GPUParticles3D] = []
var _smoke_emitters: Array[GPUParticles3D] = []
var _arterial_emitters: Array[GPUParticles3D] = []
var _mist_emitters: Array[GPUParticles3D] = []
var _blood_idx: int = 0
var _spark_idx: int = 0
var _smoke_idx: int = 0
var _arterial_idx: int = 0
var _mist_idx: int = 0

var _chunks: Array[RigidBody3D] = []
var _chunk_index: int = 0
var _chunk_spawned: int = 0
var _parts: Array[RigidBody3D] = []
var _part_index: int = 0
var _parts_spawned: int = 0
var _chunk_shapes: Dictionary = {}
var _panels: Array[RigidBody3D] = []
var _panel_index: int = 0
var _panel_meshes: Dictionary = {}

# Phase 53: Eingeweide/Splitter/Bleeder/Bullet-Decals/Muzzle-Flash
var _guts: Array[RigidBody3D] = []
var _gut_index: int = 0
var _guts_spawned: int = 0
var _org_mats: Array[StandardMaterial3D] = []
var _shards: Array[RigidBody3D] = []
var _shard_index: int = 0
var _shards_spawned: int = 0
var _shard_mat: StandardMaterial3D = null
var _shard_mesh: ArrayMesh = null
var _bleeders: Array = []
var _bullet_mm: MultiMeshInstance3D
var _bullet_index: int = 0
var _bullet_decals_written: int = 0
var _flashes: Array[OmniLight3D] = []
var _flash_index: int = 0
var _spike_mesh: CylinderMesh = null
var _cut_cap_mat: StandardMaterial3D = null
var _gutbed_mesh: CylinderMesh = null
var _gutbed_mat: StandardMaterial3D = null

var _ragdolls: Array[Ragdoll] = []
var _corpses: Array = []
var _lod_timer: float = 0.0
var _player: Node3D = null

var _explode_query: PhysicsShapeQueryParameters3D = null
var _explode_shape: SphereShape3D = null
var _quad_mesh: QuadMesh = null


func _ready() -> void:
	_build_decals()
	_build_pools()
	_build_emitters()
	_build_chunks()
	_build_parts()
	_build_panels()
	_build_bullet_decals()
	_build_guts()
	_build_shards()
	_build_flashes()
	_build_streaks()
	_build_rings()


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


## Phase 57: Dedizierte Blutpfützen-Ebene (Ring-Buffer MAX_BLOOD_POOLS).
## Teilt sich Shader/Texture mit den Splatz-Decals, liegt aber 5 mm höher
## (0.025 statt 0.015/0.02) und konkurriert nicht um deren Ring-Slots.
func _build_pools() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.instance_count = MAX_BLOOD_POOLS
	mm.mesh = _quad_mesh
	for i in MAX_BLOOD_POOLS:
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), Vector3(0, -100, 0)))
		mm.set_instance_color(i, Color(1, 1, 1, 0))
	_pool_mm = MultiMeshInstance3D.new()
	_pool_mm.multimesh = mm
	_pool_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pool_mm.custom_aabb = AABB(Vector3(-200, -20, -200), Vector3(400, 60, 400))
	var mat := ShaderMaterial.new()
	mat.shader = _decal_mm.material_override.shader
	mat.set_shader_parameter("splat", _decal_mm.material_override.get_shader_parameter("splat"))
	_pool_mm.material_override = mat
	add_child(_pool_mm)


## Blutfleck auf Oberfläche (pos, normal). Ring-Buffer überschreibt den ältesten.
func spawn_decal(pos: Vector3, normal: Vector3, size: float = 0.9, dark: bool = false) -> void:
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
	var shade: float
	if dark:
		shade = randf_range(0.30, 0.5)   # Wand-Blutspritzer: dunkler
	else:
		shade = randf_range(0.7, 1.0)
	mm.set_instance_color(i, Color(shade, shade, shade, randf_range(0.75, 1.0)))


## Phase 35/57: größere, dunkle Blutpfütze am Boden (Todesstelle einer Figur).
## Phase 57: eigene Pool-Ebene (Ring MAX_BLOOD_POOLS, z=0.025) — Splat-Decals
## bleiben unangetastet. 1 Aufruf = 1 Pool-Decal. normal = UP.
func spawn_blood_pool(pos: Vector3, size: float = 1.8) -> void:
	var i := _pool_index
	_pool_index = (_pool_index + 1) % MAX_BLOOD_POOLS
	_pools_written += 1
	var z := Vector3.UP
	var x := Vector3.RIGHT
	var y := z.cross(x).normalized()
	var ang := randf_range(0.0, TAU)
	var xr := x * cos(ang) + y * sin(ang)
	var yr := -x * sin(ang) + y * cos(ang)
	var sz := size * randf_range(0.9, 1.15)
	var basis := Basis(xr, yr, z).scaled(Vector3(sz, sz, sz))
	var mm := _pool_mm.multimesh
	mm.set_instance_transform(i, Transform3D(basis, pos + z * 0.025))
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
	for i in 4:
		_arterial_emitters.append(_make_emitter("arterial"))
	for i in 3:
		_mist_emitters.append(_make_emitter("mist"))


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
		"arterial":
			# Arterieller Spritzstrahl: enger Kegel, schnell/hart fallend.
			p.amount = 56
			p.lifetime = 0.85
			mat.spread = 20.0
			mat.initial_velocity_min = 3.5
			mat.initial_velocity_max = 7.5
			mat.gravity = Vector3(0, -12.0, 0)
			mat.scale_min = 0.4
			mat.scale_max = 1.1
			mat.color_ramp = _ramp([Color(0.42, 0.04, 0.04, 1), Color(0.2, 0.01, 0.01, 1), Color(0.08, 0, 0, 0)])
			quad.size = Vector2(0.065, 0.065)
		"mist":
			# Blutnebel: fein, langsam, alpha-arm (Explosion/Nahtreffer).
			p.amount = 40
			p.lifetime = 0.7
			mat.spread = 65.0
			mat.gravity = Vector3(0, -2.0, 0)
			mat.initial_velocity_min = 0.8
			mat.initial_velocity_max = 2.2
			mat.scale_min = 0.35
			mat.scale_max = 0.9
			mat.color_ramp = _ramp([Color(0.35, 0.03, 0.03, 0.75), Color(0.25, 0.02, 0.02, 0.4), Color(0.15, 0.01, 0.01, 0)])
			quad.size = Vector2(0.05, 0.05)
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


func burst_arterial(pos: Vector3, dir: Vector3) -> void:
	var p := _arterial_emitters[_arterial_idx]
	_arterial_idx = (_arterial_idx + 1) % _arterial_emitters.size()
	p.global_position = pos
	(p.process_material as ParticleProcessMaterial).direction = dir.normalized()
	p.restart()


func burst_mist(pos: Vector3, dir: Vector3 = Vector3.UP) -> void:
	var p := _mist_emitters[_mist_idx]
	_mist_idx = (_mist_idx + 1) % _mist_emitters.size()
	p.global_position = pos
	(p.process_material as ParticleProcessMaterial).direction = dir.normalized()
	p.restart()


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
# Phase 65: Blut-Streaks (prozedurale Ballistik, 1 MultiMesh, 1 Draw Call)
# ------------------------------------------------------------

func _streak_assets() -> void:
	if _streak_box != null:
		return
	_streak_box = BoxMesh.new()
	_streak_box.size = Vector3(0.032, 0.032, 1.0)
	for i in MAX_STREAKS:
		_streaks.append({})


func _build_streaks() -> void:
	_streak_assets()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _streak_box
	mm.instance_count = MAX_STREAKS
	for i in MAX_STREAKS:
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), Vector3(0, -100, 0)))
	_streak_mm = MultiMeshInstance3D.new()
	_streak_mm.multimesh = mm
	_streak_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_streak_mm.custom_aabb = AABB(Vector3(-60, -20, -60), Vector3(120, 40, 120))
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.30, 0.012, 0.012)
	m.roughness = 0.14
	m.metallic = 0.0
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED   # wirkt unter Feuer/Muzzle-Licht ohne Beleuchtung
	_streak_mm.material_override = m
	add_child(_streak_mm)


## count Streaks von pos in Richtung dir (Winkel-Kegel spread, Standard 25°).
func spawn_streaks(pos: Vector3, dir: Vector3, count: int, speed_min: float = 5.0,
		speed_max: float = 10.0, life: float = 1.25, spread: float = 0.45) -> void:
	if _streak_mm == null:
		_build_streaks()
	for n in count:
		var i := _streak_index
		_streak_index = (_streak_index + 1) % MAX_STREAKS
		_streaks_spawned += 1
		var d := (dir + Vector3(randf_range(-spread, spread),
			randf_range(-spread * 0.55, spread),
			randf_range(-spread, spread))).normalized()
		var spd := randf_range(speed_min, speed_max)
		var lf := life * randf_range(0.75, 1.15)
		_streaks[i] = {
			"pos": pos,
			"vel": d * spd,
			"life": lf,
			"max_life": lf,
			"size": randf_range(0.65, 1.4),
		}


func _zero_streak(i: int) -> void:
	_streaks[i] = {}
	_streak_mm.multimesh.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), Vector3(0, -100, 0)))


func _tick_streaks(delta: float) -> void:
	if _streak_mm == null:
		return
	for i in MAX_STREAKS:
		var st: Dictionary = _streaks[i]
		if st.is_empty():
			continue
		var vel: Vector3 = st["vel"]
		vel.y -= 9.8 * delta
		var pos: Vector3 = st["pos"] + vel * delta
		var life: float = float(st["life"]) - delta
		st["vel"] = vel
		st["pos"] = pos
		st["life"] = life
		if pos.y <= 0.03:
			# Aufprall -> kleiner Blut-Decal (Actionfilm: bleiben wo sie tropfen).
			spawn_decal(Vector3(pos.x, 0.02, pos.z), Vector3.UP, randf_range(0.22, 0.5) * float(st["size"]), true)
			_zero_streak(i)
			continue
		if life <= 0.0:
			_zero_streak(i)
			continue
		_streaks[i] = st
		var speed := vel.length()
		var stretch := clampf(speed * 0.075, 0.18, 1.1)
		var fade := clampf(life / 0.3, 0.0, 1.0)
		var z := vel.normalized()
		var up := Vector3.UP if absf(z.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
		var x := up.cross(z).normalized()
		var y := z.cross(x).normalized()
		var basis := Basis(x, y, z).scaled(Vector3(float(st["size"]) * fade, float(st["size"]) * fade, stretch))
		_streak_mm.multimesh.set_instance_transform(i, Transform3D(basis, pos))


func get_streaks_spawned() -> int:
	return _streaks_spawned


func get_active_streak_count() -> int:
	var n := 0
	for st in _streaks:
		if not st.is_empty():
			n += 1
	return n


# ------------------------------------------------------------
# Phase 65: Splatter-Ringe (Wand-Treffer, 1 MultiMesh, 1 Draw Call)
# ------------------------------------------------------------

func _ring_texture() -> ImageTexture:
	if _ring_tex != null:
		return _ring_tex
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	for y in 128:
		for x in 128:
			var dx := (float(x) - 63.5) / 63.5
			var dy := (float(y) - 63.5) / 63.5
			var d := sqrt(dx * dx + dy * dy)
			var a := 0.0
			if d > 0.38 and d < 1.0:
				var inner := smoothstep(0.38, 0.52, d)
				var outer := 1.0 - smoothstep(0.62, 1.0, d)
				a = inner * outer
				# Radialer Zacken-Rand (prozedurale "Spritz"-Kante)
				a *= 0.62 + 0.38 * absf(sin(atan2(dy, dx) * 7.0 + sin(d * 22.0)))
				a *= 0.85
			img.set_pixel(x, y, Color(0.42, 0.03, 0.03, a))
	_ring_tex = ImageTexture.create_from_image(img)
	return _ring_tex


func _build_rings() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(1, 1)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = quad
	mm.instance_count = MAX_RINGS
	for i in MAX_RINGS:
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), Vector3(0, -100, 0)))
		mm.set_instance_color(i, Color(1, 1, 1, 1))
	_ring_mm = MultiMeshInstance3D.new()
	_ring_mm.multimesh = mm
	_ring_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring_mm.custom_aabb = AABB(Vector3(-200, -20, -200), Vector3(400, 60, 400))
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = _ring_texture()
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_ring_mm.material_override = m
	add_child(_ring_mm)


## Anuli-Splatter um eine Wand-/Bodentreffer-Stelle (HL2-"Impact ring").
func spawn_ring(pos: Vector3, normal: Vector3, size: float = 0.75) -> void:
	if _ring_mm == null:
		_build_rings()
	var i := _ring_index
	_ring_index = (_ring_index + 1) % MAX_RINGS
	_rings_written += 1
	var z := normal.normalized()
	var t := Vector3.UP if absf(z.dot(Vector3.UP)) < 0.99 else Vector3.RIGHT
	var x := t.cross(z).normalized()
	var y := z.cross(x).normalized()
	var ang := randf_range(0.0, TAU)
	var xr := x * cos(ang) + y * sin(ang)
	var yr := -x * sin(ang) + y * cos(ang)
	var basis := Basis(xr, yr, z).scaled(Vector3(size, size, size))
	_ring_mm.multimesh.set_instance_transform(i, Transform3D(basis, pos + z * 0.022))
	_ring_mm.multimesh.set_instance_color(i, Color(randf_range(0.6, 1.0), randf_range(0.6, 1.0), randf_range(0.6, 1.0), 1.0))


func get_rings_written() -> int:
	return _rings_written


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


func _build_parts() -> void:
	for i in MAX_PARTS:
		var body := RigidBody3D.new()
		body.freeze = true
		body.sleeping = true
		body.collision_layer = 0
		body.collision_mask = 0
		body.visible = false
		body.can_sleep = true
		body.linear_damp = 0.15
		body.angular_damp = 0.45
		body.physics_material_override = PhysicsMatLib.get_material("flesh")
		var mi := MeshInstance3D.new()
		mi.name = "Mesh"
		body.add_child(mi)
		var col := CollisionShape3D.new()
		col.name = "Col"
		var bs := BoxShape3D.new()
		col.shape = bs
		body.add_child(col)
		add_child(body)
		_parts.append(body)


## Phase 55: Abgetrenntes GLB-Teil mit ECHTEM Mesh (Skinned->starr gebacken).
## part = GLBHumanoidRig.extract_part()-Dictionary {mesh, xf, aabb_c, aabb_s, kind}.
## Phase 62: gibt den Body zurück (Caller kann CutCap setzen); leert CutCaps bei Pool-Reuse.
func spawn_part(part: Dictionary, impulse: Vector3, mass: float = 4.0) -> RigidBody3D:
	if part.is_empty():
		return null
	var body := _parts[_part_index]
	_clear_cut_caps(body)
	_part_index = (_part_index + 1) % MAX_PARTS
	_parts_spawned += 1
	var mi: MeshInstance3D = body.get_node("Mesh")
	mi.mesh = part.get("mesh")
	mi.position = Vector3.ZERO   # Vertices bereits relativ zum Knochen gebakt
	mi.material_override = null   # Materialien stecken im Mesh (Oberflaechen)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var col: CollisionShape3D = body.get_node("Col")
	var bs := BoxShape3D.new()
	var sz: Vector3 = part.get("aabb_s", Vector3(0.2, 0.2, 0.2))
	bs.size = sz.max(Vector3(0.08, 0.08, 0.08))
	col.shape = bs
	col.position = part.get("aabb_c", Vector3.ZERO)   # Box-Mitte relativ zum Body
	body.mass = maxf(mass, 0.5)
	body.global_transform = part.get("xf", Transform3D.IDENTITY)
	body.freeze = false
	body.collision_layer = 4
	body.collision_mask = 1
	body.visible = true
	body.sleeping = false
	body.linear_velocity = Vector3.ZERO
	body.angular_velocity = Vector3.ZERO
	body.apply_central_impulse(impulse)
	return body


## Phase 62: Fleisch-Cap im abgetrennten Teil (verdeckt die offene, gezackte
## Schnittkante von innen — Abtrennung sieht "geschlossen" aus). Double-sided,
## Radius konservativ (0.42 × min(aabb.x, aabb.z)), teilt sich den Pool-Body
## mit dem Teil; bei Reuse-Wiederverwendung wird er ersetzt (Replace-Semantik).
func _clear_cut_caps(body: Node3D) -> void:
	for c in body.get_children():
		if c.name == "CutCap":
				c.queue_free()


func _cut_cap_material() -> StandardMaterial3D:
	if _cut_cap_mat != null:
		return _cut_cap_mat
	var base: Material = MatLib.get_mat("flesh")
	var m := StandardMaterial3D.new()
	if base is StandardMaterial3D:
		m = (base as StandardMaterial3D).duplicate() as StandardMaterial3D
	m.albedo_color = Color(m.albedo_color.r * 0.45, m.albedo_color.g * 0.42, m.albedo_color.b * 0.42, 1.0)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED   # von beiden Seiten sichtbar
	m.roughness = 0.62
	_cut_cap_mat = m
	return m


func add_cut_cap(body: RigidBody3D, radius: float) -> MeshInstance3D:
	if body == null:
		return null
	_clear_cut_caps(body)
	var disc := CylinderMesh.new()
	disc.top_radius = radius
	disc.bottom_radius = radius
	disc.height = 0.012
	disc.radial_segments = 12
	var cap := MeshInstance3D.new()
	cap.name = "CutCap"
	cap.mesh = disc
	cap.material_override = _cut_cap_material()
	cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cap.position = Vector3.ZERO   # Schnittebene des Knochens (part_xf-Ursprung)
	body.add_child(cap)
	return cap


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
		"rib": size = Vector3(0.22, 0.18, 0.12)
		"pelvis": size = Vector3(0.24, 0.16, 0.16)
		"skull": size = Vector3(0.17, 0.15, 0.18)
		"spine": size = Vector3(0.09, 0.24, 0.09)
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
	mi.mesh = _chunk_mesh_for(kind)
	if kind in ["rib", "pelvis", "skull", "spine"]:
		mi.material_override = MatLib.get_mat("bone")
	else:
		mi.material_override = null
	mi.position = Vector3.ZERO
	var col: CollisionShape3D = body.get_node("Col")
	col.shape = _chunk_shape(kind)
	col.position = Vector3.ZERO
	# Fleisch-/Knochen-Cap am abgetrennten Ende (oben, Kopf: unten).
	# Phase 65: Knochen-Gibs (rib/pelvis/skull/spine) tragen KEINE Caps.
	var cap_y := 0.15
	if kind == "head":
		cap_y = -0.13
	elif kind.begins_with("thigh"):
		cap_y = 0.22
	elif kind.begins_with("shin"):
		cap_y = 0.21
	var bone_gib := kind in ["rib", "pelvis", "skull", "spine"]
	var flesh: MeshInstance3D = body.get_node("FleshCap")
	var bone_cap: MeshInstance3D = body.get_node("BoneCap")
	if bone_gib:
		flesh.visible = false
		bone_cap.visible = false
	else:
		flesh.visible = true
		bone_cap.visible = true
		flesh.position = Vector3(0, cap_y, 0)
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
		"rib": return 0.8
		"pelvis": return 3.5
		"skull": return 2.4
		"spine": return 1.6
	return 4.0


## Phase 65: Knochen-Gib-Meshes (Laufzeit gebaut, frei, 1 Material).
func _chunk_mesh_for(kind: String) -> Mesh:
	if kind in ["rib", "pelvis", "skull", "spine"]:
		if not _gib_meshes.has(kind):
			_gib_meshes[kind] = _build_gib_mesh(kind)
		return _gib_meshes[kind] as Mesh
	return HumanoidRig.get_limb_mesh(kind)


func _build_gib_mesh(kind: String) -> Mesh:
	match kind:
		"rib":
			var t := TorusMesh.new()
			t.inner_radius = 0.075
			t.outer_radius = 0.105
			t.ring_segments = 10
			t.rings = 6
			return t
		"pelvis":
			var b := BoxMesh.new()
			b.size = Vector3(0.22, 0.13, 0.15)
			return b
		"skull":
			var sph := SphereMesh.new()
			sph.radius = 0.105
			sph.height = 0.19
			sph.radial_segments = 10
			sph.rings = 7
			return sph
		"spine":
			var c := CylinderMesh.new()
			c.top_radius = 0.035
			c.bottom_radius = 0.042
			c.height = 0.21
			c.radial_segments = 9
			return c
	return HumanoidRig.get_limb_mesh(kind)


# ------------------------------------------------------------
# Phase 53: Bullet-Hole-Decals (eigener Ring-Buffer, 64)
# ------------------------------------------------------------

func _build_bullet_decals() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(1, 1)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.instance_count = MAX_BULLET_DECALS
	mm.mesh = quad
	for i in MAX_BULLET_DECALS:
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), Vector3(0, -100, 0)))
		mm.set_instance_color(i, Color(1, 1, 1, 0))
	_bullet_mm = MultiMeshInstance3D.new()
	_bullet_mm.multimesh = mm
	_bullet_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bullet_mm.custom_aabb = AABB(Vector3(-200, -20, -200), Vector3(400, 60, 400))
	var mat := ShaderMaterial.new()
	mat.shader = load("res://scripts/gore/blood.gdshader")
	mat.set_shader_parameter("splat", _bullet_splat_texture())
	mat.set_shader_parameter("tint", Color(1.0, 1.0, 1.0, 1.0))
	_bullet_mm.material_override = mat
	add_child(_bullet_mm)


## Laufzeit-Textur: dunkles Einschlagloch + Sprenkel + gerösteter Rand (kein Asset).
func _bullet_splat_texture() -> ImageTexture:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	var center := 31.5
	for y in 64:
		for x in 64:
			var dx := (x - center) / 32.0
			var dy := (y - center) / 32.0
			var d := sqrt(dx * dx + dy * dy)
			var a := 0.0
			var v := 0.0
			if d < 0.22:
				a = 0.96
				v = 0.03
			elif d < 0.34:
				a = (1.0 - (d - 0.22) / 0.12) * 0.85
				v = 0.07 + (d - 0.22) * 0.35
			if a > 0.02:
				img.set_pixel(x, y, Color(v, v, v, a))
	# Splitter-Sprenkel (7 kleine Punkte um den Kern)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1337
	for i in 7:
		var ang := rng.randf() * TAU
		var dist := rng.randf_range(0.12, 0.30) * 64.0
		var px := int(center + cos(ang) * dist)
		var py := int(center + sin(ang) * dist)
		var rad := rng.randi_range(1, 2)
		for oy in range(-rad, rad + 1):
			for ox in range(-rad, rad + 1):
				if ox * ox + oy * oy > rad * rad:
					continue
				var xx := px + ox
				var yy := py + oy
				if xx < 0 or yy < 0 or xx >= 64 or yy >= 64:
					continue
				img.set_pixel(xx, yy, Color(0.04, 0.04, 0.04, 0.85))
	return ImageTexture.create_from_image(img)


func spawn_bullet_decal(pos: Vector3, normal: Vector3, size: float = 0.16) -> void:
	var i := _bullet_index
	_bullet_index = (_bullet_index + 1) % MAX_BULLET_DECALS
	_bullet_decals_written += 1
	var z := normal.normalized()
	var t := Vector3.UP if absf(z.dot(Vector3.UP)) < 0.99 else Vector3.RIGHT
	var x := t.cross(z).normalized()
	var y := z.cross(x).normalized()
	var ang := randf_range(0.0, TAU)
	var xr := x * cos(ang) + y * sin(ang)
	var yr := -x * sin(ang) + y * cos(ang)
	var sz := size * randf_range(0.8, 1.3)
	var basis := Basis(xr, yr, z).scaled(Vector3(sz, sz, sz))
	_bullet_mm.multimesh.set_instance_transform(i, Transform3D(basis, pos + z * 0.012))
	var shade := randf_range(0.8, 1.0)
	_bullet_mm.multimesh.set_instance_color(i, Color(shade, shade, shade, randf_range(0.9, 1.0)))


## Wand-Blutspritzer (größer + dunkler als Boden-Decals).
func spawn_wall_splat(pos: Vector3, normal: Vector3, size: float = 1.35) -> void:
	spawn_ring(pos, normal, size * 0.55)
	spawn_streaks(pos + normal * 0.05, normal, 2, 2.5, 5.0, 0.7, 0.85)
	spawn_decal(pos, normal, size, true)


# ------------------------------------------------------------
# Phase 53: Eingeweide-Chunks (Organ-Kugeln, Pool 10)
# ------------------------------------------------------------

func _org_material(kind: int) -> StandardMaterial3D:
	if _org_mats.size() == 3:
		return _org_mats[kind]
	var cols := [Color(0.33, 0.09, 0.09), Color(0.24, 0.23, 0.07), Color(0.29, 0.06, 0.10)]
	for c in cols:
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 0.38
		m.metallic = 0.0
		_org_mats.append(m)
	return _org_mats[kind]


func _build_guts() -> void:
	for i in MAX_GUTS:
		var body := RigidBody3D.new()
		body.freeze = true
		body.sleeping = true
		body.collision_layer = 0
		body.collision_mask = 0
		body.visible = false
		body.linear_damp = 0.25
		body.angular_damp = 0.4
		var mi := MeshInstance3D.new()
		var mesh := SphereMesh.new()
		mesh.radius = 0.075
		mesh.height = 0.13
		mesh.radial_segments = 8
		mesh.rings = 5
		mi.mesh = mesh
		var squash: float = [1.0, 0.8, 1.25][i % 3]
		mi.scale = Vector3(squash, 0.72, 2.0 - squash)
		mi.material_override = _org_material(i % 3)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(mi)
		var col := CollisionShape3D.new()
		var sph := SphereShape3D.new()
		sph.radius = 0.075
		col.shape = sph
		body.add_child(col)
		add_child(body)
		_guts.append(body)


func spawn_guts(pos: Vector3, count: int, impulse: Vector3) -> void:
	for n in count:
		var body := _guts[_gut_index]
		_gut_index = (_gut_index + 1) % MAX_GUTS
		_guts_spawned += 1
		body.global_position = pos + Vector3(randf_range(-0.08, 0.08), randf_range(-0.05, 0.08), randf_range(-0.08, 0.08))
		body.freeze = false
		body.collision_layer = 4
		body.collision_mask = 1
		body.visible = true
		body.sleeping = false
		body.linear_velocity = Vector3.ZERO
		body.angular_velocity = Vector3(randf_range(-6.0, 6.0), randf_range(-6.0, 6.0), randf_range(-6.0, 6.0))
		body.apply_central_impulse(impulse * randf_range(0.7, 1.3))


# ------------------------------------------------------------
# Phase 53: Knochen-Splitter (Tetraeder, Pool 16)
# ------------------------------------------------------------

func _shard_assets() -> void:
	if _shard_mesh != null:
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a := Vector3(0.0, 0.085, 0.0)
	var b := Vector3(-0.055, -0.03, 0.045)
	var c := Vector3(0.055, -0.03, 0.045)
	var d := Vector3(0.0, -0.03, -0.075)
	st.add_vertex(a); st.add_vertex(b); st.add_vertex(c)
	st.add_vertex(a); st.add_vertex(c); st.add_vertex(d)
	st.add_vertex(a); st.add_vertex(d); st.add_vertex(b)
	st.add_vertex(b); st.add_vertex(d); st.add_vertex(c)
	st.generate_normals()
	_shard_mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.87, 0.84, 0.72)
	m.roughness = 0.55
	m.metallic = 0.0
	_shard_mat = m


func _build_shards() -> void:
	_shard_assets()
	for i in MAX_SHARDS:
		var body := RigidBody3D.new()
		body.freeze = true
		body.sleeping = true
		body.collision_layer = 0
		body.collision_mask = 0
		body.visible = false
		body.linear_damp = 0.15
		body.angular_damp = 0.25
		var mi := MeshInstance3D.new()
		mi.mesh = _shard_mesh
		mi.material_override = _shard_mat
		mi.scale = Vector3.ONE * randf_range(0.6, 1.4)
		body.add_child(mi)
		var col := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(0.09, 0.09, 0.09)
		col.shape = bs
		body.add_child(col)
		add_child(body)
		_shards.append(body)


func spawn_bone_shards(pos: Vector3, count: int, impulse: Vector3) -> void:
	for n in count:
		var body := _shards[_shard_index]
		_shard_index = (_shard_index + 1) % MAX_SHARDS
		_shards_spawned += 1
		body.global_position = pos + Vector3(randf_range(-0.06, 0.06), randf_range(-0.06, 0.06), randf_range(-0.06, 0.06))
		body.freeze = false
		body.collision_layer = 4
		body.collision_mask = 1
		body.visible = true
		body.sleeping = false
		body.linear_velocity = Vector3.ZERO
		body.angular_velocity = Vector3(randf_range(-9.0, 9.0), randf_range(-9.0, 9.0), randf_range(-9.0, 9.0))
		body.apply_central_impulse(impulse * randf_range(0.6, 1.4))


# ------------------------------------------------------------
# Phase 53: Muzzle-Flash-Lichter (2er-Pool, HL2: Welt leuchtet auf)
# ------------------------------------------------------------

func _build_flashes() -> void:
	for i in MAX_FLASH:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.84, 0.6)
		l.light_energy = 0.0
		l.omni_range = 3.5
		l.shadow_enabled = false
		l.visible = false
		add_child(l)
		_flashes.append(l)


func flash_muzzle(pos: Vector3, big: bool = false) -> void:
	var l := _flashes[_flash_index]
	_flash_index = (_flash_index + 1) % MAX_FLASH
	l.global_position = pos
	l.light_energy = 5.0 if big else 2.6
	l.visible = true


func get_active_flash_count() -> int:
	var n := 0
	for l in _flashes:
		if l.light_energy > 0.05:
			n += 1
	return n


# ------------------------------------------------------------
# Phase 53: Sichtbare Knochen/Gefäße am Stumpf (Open Wound)
# ------------------------------------------------------------

func _gut_fx_assets() -> void:
	if _spike_mesh == null:
		var spike := CylinderMesh.new()
		spike.top_radius = 0.012
		spike.bottom_radius = 0.021
		spike.height = 0.13
		spike.radial_segments = 7
		_spike_mesh = spike
	if _gutbed_mesh == null:
		var bed := CylinderMesh.new()
		bed.top_radius = 0.085
		bed.bottom_radius = 0.085
		bed.height = 0.008
		bed.radial_segments = 20
		_gutbed_mesh = bed
	if _gutbed_mat != null:
		return
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var dx := (x - 31.5) / 32.0
			var dy := (y - 31.5) / 32.0
			var d := sqrt(dx * dx + dy * dy)
			var a := clampf(1.15 - d * 1.15, 0.0, 1.0)
			var shade := 0.16 + 0.10 * absf(sin(x * 0.35 + sin(y * 0.3))) + 0.06 * sin(y * 0.5)
			img.set_pixel(x, y, Color(shade, shade * 0.28, shade * 0.3, a))
	_gutbed_mat = StandardMaterial3D.new()
	_gutbed_mat.albedo_texture = ImageTexture.create_from_image(img)
	_gutbed_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_gutbed_mat.cull_mode = BaseMaterial3D.CULL_DISABLED


## Stumpfund veredeln: 2 Knochen-Spikes + dunkle Gefäßscheibe + Organchunks.
## parent = Rig (meshes landen in _caps → Respawn/Pool-Reuse räumt auf).
func expose_guts(parent: Node3D, local_pos: Vector3, world_dir: Vector3, count: int = 3) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	_gut_fx_assets()
	var dir := world_dir.normalized()
	var caps: Variant = parent.get("_caps")
	if not (caps is Array):
		caps = []
	for i in 2:
		var spike := MeshInstance3D.new()
		spike.name = "BoneSpike"
		spike.mesh = _spike_mesh
		spike.material_override = MatLib.get_mat("bone")
		spike.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		spike.position = local_pos + dir * (0.03 + i * 0.035)
		spike.position += Vector3(randf_range(-0.02, 0.02), randf_range(-0.02, 0.02), randf_range(-0.02, 0.02))
		var d := (dir + Vector3(randf_range(-0.4, 0.4), randf_range(0.1, 0.6), randf_range(-0.4, 0.4))).normalized()
		spike.quaternion = Quaternion(Vector3.UP, d)
		parent.add_child(spike)
		caps.append(spike)
	var bed := MeshInstance3D.new()
	bed.name = "GutBed"
	bed.mesh = _gutbed_mesh
	bed.material_override = _gutbed_mat
	bed.position = local_pos + dir * 0.01
	bed.quaternion = Quaternion(Vector3.UP, dir)
	parent.add_child(bed)
	caps.append(bed)
	spawn_guts(parent.to_global(local_pos) + dir * 0.05, count, dir * 2.2 + Vector3.UP * 1.5)


# ------------------------------------------------------------
# Phase 53: Bleeder-System (Verwundet → Tropfen-Spur)
# ------------------------------------------------------------

func register_bleeder(npc: Node, duration: float = 3.0) -> void:
	if _bleeders.size() >= MAX_BLEEDERS:
		return
	for b in _bleeders:
		if b["npc"] == npc:
			b["t"] = maxf(b["t"], duration)
			b["tick"] = minf(b["tick"], 0.2)
			return
	_bleeders.append({"npc": npc, "t": duration, "tick": 0.3})


func unregister_bleeder(npc: Node) -> void:
	for i in range(_bleeders.size() - 1, -1, -1):
		if _bleeders[i]["npc"] == npc:
			_bleeders.remove_at(i)


func get_bleeder_count() -> int:
	return _bleeders.size()


func _tick_bleeders(dt: float) -> void:
	if _bleeders.is_empty():
		return
	var keep: Array = []
	for b in _bleeders:
		var npc = b["npc"]
		if npc == null or not is_instance_valid(npc):
			continue
		if npc.get("_dead") != null and bool(npc.get("_dead")):
			continue   # Leichnam blutet nicht mehr (Pool lädt/respawnt)
		b["t"] = float(b["t"]) - dt
		b["tick"] = float(b["tick"]) - dt
		if b["tick"] <= 0.0:
			b["tick"] = 0.5
			var p: Vector3 = npc.global_position
			spawn_decal(p + Vector3(randf_range(-0.6, 0.6), 0.03, randf_range(-0.6, 0.6)), Vector3.UP, randf_range(0.3, 0.55), true)
		if b["t"] > 0.0:
			keep.append(b)
	_bleeders = keep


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
	_tick_streaks(delta)
	# Muzzle-Flash-Decay (pro Frame, 2 Lichter — HL2: Mündungsfeuer).
	for f in _flashes:
		if f.light_energy > 0.0:
			f.light_energy = maxf(0.0, f.light_energy - delta * 32.0)
			if f.light_energy <= 0.0:
				f.visible = false
	_lod_timer += delta
	if _lod_timer < 0.25:
		return
	_lod_timer = 0.0
	_tick_bleeders(0.25)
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

## by_player: Explosion des Spielers (Granate, Werfer, Panzer) — Phase 71:
## nur diese zählt für den Kiez-Ruf, Kettenreaktionen/Unfälle nicht.
func explode(pos: Vector3, radius: float = 5.0, force: float = 14.0, damage: float = 80.0, by_player: bool = false) -> void:
	var world := get_viewport().find_world_3d()
	if world == null:
		return
	if _explode_query == null:
		_explode_shape = SphereShape3D.new()
		_explode_query = PhysicsShapeQueryParameters3D.new()
		_explode_query.shape = _explode_shape
		_explode_query.collision_mask = 4 | 8 | 16
		_explode_query.collide_with_bodies = true
	# Phase 80: Explosion zündet Benzin-/Alkoholspuren in der Nähe.
	for t in get_tree().get_nodes_in_group("trail_system"):
		t.call("ignite_at", pos, radius * 0.6, by_player)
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
			NpcDummy.attacker_is_player = by_player and (collider as Node).is_in_group("npc")
			collider.call("apply_damage", damage * falloff, pos, dir2, "explosion", true)
			NpcDummy.attacker_is_player = false
	# Phase 12: Explosion schneidet ein Loch in die Welt (Kiez-Mod).
	if has_node("/root/Destruction"):
		get_node("/root/Destruction").carve(pos, radius * 0.85, force / 14.0)
	burst_mist(pos, Vector3.UP)
	flash_muzzle(pos, true)
	burst_spark(pos, Vector3.UP)
	burst_smoke(pos)
	# Phase 65: radialer Schrapnell-/Blutfontänen-Sprühstoß.
	spawn_streaks(pos, Vector3.UP, 14, 6.0, 13.0, 1.5, 0.95)
	Game.add_shake(0.6)
	Game.add_crime(15.0, pos, "explosion")   # Phase 5/74: Explosion ist ein Verbrechen (Zeugen zählen).
	Game.emit_danger(pos, true)
	if WaterLib.is_water(Vector2(pos.x, pos.z)) and pos.y < WaterLib.surface_y(Vector2(pos.x, pos.z), WaterLib.t):
		Sound.play_explosion_underwater(pos)   # Phase 61: gedämpfte Unterwasser-Detonation
	else:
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
	return "\nGore: Ragdolls %d/%d | Chunks %d/%d | Decals %d/%d | Pools %d/%d | Leichen %d" % [active_r, MAX_RAGDOLLS, mini(_chunk_spawned, MAX_CHUNKS), MAX_CHUNKS, mini(_decals_written, MAX_DECALS), MAX_DECALS, mini(_pools_written, MAX_BLOOD_POOLS), MAX_BLOOD_POOLS, _corpses.size()]


func get_decal_index() -> int:
	return _decal_index


func get_decals_written() -> int:
	return _decals_written


func get_pools_written() -> int:
	return _pools_written


func get_pool_index() -> int:
	return _pool_index


## Phase 57: Gesamtzahl der Decal-Ebenen (Splatz + Pools; Bullet-Löcher separat gezählt).
func get_decal_layers() -> int:
	return 2 if _pool_mm != null else 1


func get_active_ragdoll_count() -> int:
	var n := 0
	for r in _ragdolls:
		if r.active:
			n += 1
	return n


func get_chunk(index: int) -> RigidBody3D:
	return _chunks[index]


func get_chunks_spawned() -> int:
	return _chunk_spawned


func get_guts_spawned() -> int:
	return _guts_spawned


func get_parts_spawned() -> int:
	return _parts_spawned


## Phase 62: Pool-Zugriff für Tests (Index der gepoolten Bodys).
func get_part(index: int) -> RigidBody3D:
	if _parts.is_empty():
		return null
	return _parts[index]


func get_shards_spawned() -> int:
	return _shards_spawned


func get_bullet_decals_written() -> int:
	return _bullet_decals_written
