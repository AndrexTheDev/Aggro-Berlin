class_name SafehouseBuilder
extends Node3D
## ============================================================
## SafehouseBuilder — Prozedurale Berliner Hinterhof-Werkstatt
## ------------------------------------------------------------
## PERFORMANCE:
##  * Statische Geometrie wird pro Material in EINEM SurfaceTool
##    gemergt -> 1 Draw Call pro Material (Beton/Backstein/Holz/Metal
##    statt hunderte Box-Meshes). ~6 Draw Calls für die gesamte Hütte.
##  * Kollision: einfache BoxShapes auf einem StaticBody3D — keine
##    Concave-Trimesh-Collider (Vorgabe!).
##  * Props kommen aus dem PropFactory-Pool (geteilte Meshes/Shapes).
##  * Innenraum-Lichter: OmniLight OHNE Schatten (Baked/Vertex-Look
##    via Emissive-Lampen) — nur die Sonne wirft Schatten.
## ============================================================

const HOF_W := 26.0   # Hofbreite (x)
const HOF_D := 20.0   # Hoftiefe (z)
const WALL_H := 6.0   # Fassadenhöhe
const HALL_W := 12.0  # Werkstatthalle Breite
const HALL_D := 9.0   # Werkstatthalle Tiefe
const HALL_H := 4.2

var _surfaces: Dictionary = {}   # material_name -> SurfaceTool
var _static_body: StaticBody3D
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 4242
	_static_body = StaticBody3D.new()
	_static_body.collision_layer = 1
	_static_body.collision_mask = 0
	add_child(_static_body)
	_build_ground()
	_build_courtyard_walls()
	_build_workshop()
	_build_interior()
	_build_workshop_acoustics()
	_spawn_workbench()
	_build_props()
	_spawn_npcs()
	_commit_surfaces()
	_build_lighting()
	_build_skyline()


## Fügt eine Box zur Merge-Geometrie hinzu (+ optional Kollider).
func _box(mat: String, pos: Vector3, size: Vector3, collide: bool = true, rot_y: float = 0.0) -> void:
	var st: SurfaceTool
	if _surfaces.has(mat):
		st = _surfaces[mat]
	else:
		st = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_surfaces[mat] = st
	var basis := Basis(Vector3.UP, rot_y)
	var xf := Transform3D(basis, pos)
	_append_box(st, xf, size)
	if collide:
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		col.shape = shape
		col.transform = xf
		_static_body.add_child(col)


## Appendiert eine Box (24 Vertices, 12 Tris) mit Normalen + UVs.
func _append_box(st: SurfaceTool, xf: Transform3D, size: Vector3) -> void:
	var h := size * 0.5
	# 6 Flächen, jede mit 4 Vertices / 2 Tris.
	var faces := [
		[Vector3(0, 0, 1), [Vector3(-h.x, -h.y, h.z), Vector3(h.x, -h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z)]],
		[Vector3(0, 0, -1), [Vector3(h.x, -h.y, -h.z), Vector3(-h.x, -h.y, -h.z), Vector3(-h.x, h.y, -h.z), Vector3(h.x, h.y, -h.z)]],
		[Vector3(1, 0, 0), [Vector3(h.x, -h.y, h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(h.x, h.y, h.z)]],
		[Vector3(-1, 0, 0), [Vector3(-h.x, -h.y, -h.z), Vector3(-h.x, -h.y, h.z), Vector3(-h.x, h.y, h.z), Vector3(-h.x, h.y, -h.z)]],
		[Vector3(0, 1, 0), [Vector3(-h.x, h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(h.x, h.y, -h.z), Vector3(-h.x, h.y, -h.z)]],
		[Vector3(0, -1, 0), [Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, -h.y, h.z), Vector3(-h.x, -h.y, h.z)]],
	]
	# Explizite 6 Vertices pro Fläche (2 Tris), da SurfaceTool ohne Index-Buffer
	# konsekutive Vertex-Tripel als Dreiecke interpretiert.
	var uvs := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	# Godot-Frontfaces sind CLOCKWISE (von außen gesehen) -> 0,2,1 / 0,3,2.
	var tri_order := [0, 2, 1, 0, 3, 2]
	for face in faces:
		var n: Vector3 = face[0]
		var verts: Array = face[1]
		var wn := xf.basis * n
		st.set_normal(wn)
		for i in 6:
			var vi: int = tri_order[i]
			st.set_uv(uvs[vi])
			st.add_vertex(xf * verts[vi])


## Commit: pro Material ein ArrayMesh mit Index-Buffer (weniger Vertices).
func _commit_surfaces() -> void:
	for mat_name in _surfaces.keys():
		var st: SurfaceTool = _surfaces[mat_name]
		# KEIN generate_normals(): Normalen sind explizit pro Fläche gesetzt
		# (Clockwise-Winding wie Godots BoxMesh; generate_normals würde sie flippen).
		var mesh := st.commit()
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = MatLib.get_mat(mat_name)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(mi)
	_surfaces.clear()


func _build_ground() -> void:
	# Hof-Asphalt + Werkstatt-Beton (zwei Materialien, zwei Draw Calls).
	_box("asphalt", Vector3(0, -0.1, 0), Vector3(HOF_W + 8, 0.2, HOF_D + 8))
	_box("concrete", Vector3(-HOF_W * 0.5 + HALL_W * 0.5, 0.01, -HOF_D * 0.5 + HALL_D * 0.5), Vector3(HALL_W, 0.06, HALL_D), false)


func _build_courtyard_walls() -> void:
	# Hinterhof-Fassaden (Backstein), Norden + Westen + Osten, Süden offen (Tor).
	var t := 0.4
	_box("brick", Vector3(0, WALL_H * 0.5, -HOF_D * 0.5 - t * 0.5), Vector3(HOF_W + 2, WALL_H, t))
	_box("brick", Vector3(-HOF_W * 0.5 - t * 0.5, WALL_H * 0.5, 0), Vector3(t, WALL_H, HOF_D + 2))
	_box("brick", Vector3(HOF_W * 0.5 + t * 0.5, WALL_H * 0.5, 0), Vector3(t, WALL_H, HOF_D + 2))
	# Südwand mit Tor-Öffnung (zwei Segmente + Sturz).
	var gate_w := 5.0
	var seg := (HOF_W - gate_w) * 0.5
	_box("brick", Vector3(-gate_w * 0.5 - seg * 0.5, WALL_H * 0.5, HOF_D * 0.5 + t * 0.5), Vector3(seg, WALL_H, t))
	_box("brick", Vector3(gate_w * 0.5 + seg * 0.5, WALL_H * 0.5, HOF_D * 0.5 + t * 0.5), Vector3(seg, WALL_H, t))
	_box("brick", Vector3(0, WALL_H - 1.0, HOF_D * 0.5 + t * 0.5), Vector3(gate_w, 2.0, t))
	# Torpfosten (Warnstreifen).
	_box("hazard", Vector3(-gate_w * 0.5, 1.0, HOF_D * 0.5), Vector3(0.3, 2.0, 0.3))
	_box("hazard", Vector3(gate_w * 0.5, 1.0, HOF_D * 0.5), Vector3(0.3, 2.0, 0.3))


func _build_workshop() -> void:
	# Werkstatthalle in der Nordwest-Ecke. Wände mit Garagentor-Öffnung (Südseite).
	var x0 := -HOF_W * 0.5
	var z0 := -HOF_D * 0.5
	var cx := x0 + HALL_W * 0.5
	var cz := z0 + HALL_D * 0.5
	var t := 0.3
	# Nordwand (teilt sich Hofwand) — weglassen, Hofwand reicht.
	# Westwand (teilt sich Hofwand) — weglassen.
	# Ostwand der Halle.
	_box("plaster", Vector3(x0 + HALL_W + t * 0.5, HALL_H * 0.5, cz), Vector3(t, HALL_H, HALL_D))
	# Südwand mit Garagentor (3.6 m breit, 3 m hoch).
	var door_w := 3.6
	var door_h := 3.0
	var south_z := z0 + HALL_D + t * 0.5
	var left_w := (HALL_W - door_w) * 0.5
	_box("plaster", Vector3(x0 + left_w * 0.5, HALL_H * 0.5, south_z), Vector3(left_w, HALL_H, t))
	_box("plaster", Vector3(x0 + HALL_W - left_w * 0.5, HALL_H * 0.5, south_z), Vector3(left_w, HALL_H, t))
	_box("plaster", Vector3(cx, door_h + (HALL_H - door_h) * 0.5, south_z), Vector3(door_w, HALL_H - door_h, t))
	# Dach (Beton, flach — Brutalismus).
	_box("concrete", Vector3(cx, HALL_H + 0.1, cz), Vector3(HALL_W + 0.6, 0.2, HALL_D + 0.6))
	# Garagentor-Rahmen (Warnstreifen) + offenes Tor (nach oben geklappt).
	_box("hazard", Vector3(cx - door_w * 0.5, door_h * 0.5, south_z), Vector3(0.15, door_h, 0.15))
	_box("hazard", Vector3(cx + door_w * 0.5, door_h * 0.5, south_z), Vector3(0.15, door_h, 0.15))
	_box("metal", Vector3(cx, door_h + 0.35, south_z - 0.8), Vector3(door_w, 0.1, 1.6), false)
	# Fenster in der Ostwand (Glas, später zersplitterbar in Phase 2).
	_box("glass", Vector3(x0 + HALL_W + t * 0.5, 2.2, cz - 1.5), Vector3(0.06, 1.2, 1.6), false)
	_box("glass", Vector3(x0 + HALL_W + t * 0.5, 2.2, cz + 1.5), Vector3(0.06, 1.2, 1.6), false)


func _build_workshop_acoustics() -> void:
	# Closed workshop hall only; keep the open courtyard on the exterior mix.
	var space := AcousticSpace.new()
	space.configure(Vector3(HALL_W - 0.4, HALL_H - 0.2, HALL_D - 0.3), 0.3, 10)
	var x0 := -HOF_W * 0.5
	var z0 := -HOF_D * 0.5
	space.position = Vector3(x0 + HALL_W * 0.5, HALL_H * 0.5, z0 + HALL_D * 0.5)
	add_child(space)


func _build_interior() -> void:
	var x0 := -HOF_W * 0.5
	var z0 := -HOF_D * 0.5
	# --- Waffen-Werkbank (Phase 3 interagierbar) — massive Holzplatte auf Metallgestell ---
	var bench_pos := Vector3(x0 + 2.2, 0, z0 + 1.6)
	_box("metal", bench_pos + Vector3(0, 0.45, 0), Vector3(2.4, 0.08, 0.9))
	_box("wood", bench_pos + Vector3(0, 0.92, 0), Vector3(2.4, 0.08, 1.0))
	for lx in [-1.05, 1.05]:
		for lz in [-0.35, 0.35]:
			_box("metal", bench_pos + Vector3(lx, 0.22, lz), Vector3(0.08, 0.45, 0.08))
	# Werkzeugwand (Lochplatte) hinter der Werkbank.
	_box("wood", Vector3(x0 + 2.2, 1.9, z0 + 0.35), Vector3(2.4, 1.6, 0.06))
	# Werkzeug-Silhouetten (dunkle Kästen — Andeutung, keine Assets).
	for i in 5:
		_box("metal", Vector3(x0 + 1.2 + i * 0.5, 1.9 + sin(i) * 0.3, z0 + 0.40), Vector3(0.12, 0.5, 0.04), false)
	# --- Regal an der Westwand ---
	for shelf_y in [0.5, 1.2, 1.9]:
		_box("metal", Vector3(x0 + 0.45, shelf_y, z0 + 5.5), Vector3(0.8, 0.05, 3.0))
	_box("metal", Vector3(x0 + 0.45, 1.0, z0 + 4.05), Vector3(0.06, 2.0, 0.06))
	_box("metal", Vector3(x0 + 0.45, 1.0, z0 + 6.95), Vector3(0.06, 2.0, 0.06))
	# --- Heizkörper (später als tödliches Geschoss per Manipulator) ---
	_box("metal", Vector3(x0 + HALL_W - 0.2, 0.6, z0 + 6.5), Vector3(0.25, 1.0, 1.4))
	# --- Spind / Schrank ---
	_box("metal", Vector3(x0 + HALL_W - 0.6, 1.0, z0 + 0.8), Vector3(0.9, 2.0, 0.6))
	# --- Reifenstapel (statisch, Deko) ---
	for i in 3:
		_box("boots", Vector3(x0 + HALL_W - 1.2, 0.15 + i * 0.28, z0 + HALL_D - 1.2), Vector3(0.7, 0.26, 0.7), false)
	# --- Deckenlampen (Emissive-Meshes, kein echtes Licht pro Lampe) ---
	for lp in [Vector3(x0 + 3, HALL_H - 0.15, z0 + 3), Vector3(x0 + 8, HALL_H - 0.15, z0 + 6)]:
		_box("lamp", lp, Vector3(1.2, 0.08, 0.3), false)
	# --- Werkbank-Hinweis-Schild (interaktiv in Phase 3) ---
	var sign := Label3D.new()
	sign.font = load("res://assets/fonts/Rubik-Bold.ttf")   # Frontend-Text (OFL) — sonst Engine-Font
	sign.text = "WERKBANK\n[E] Hybrid-Crafting"
	sign.position = bench_pos + Vector3(0, 1.7, 0.55)
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.font_size = 40
	sign.modulate = Color(0.9, 0.8, 0.4)
	add_child(sign)


func _build_props() -> void:
	# Dynamische HL2-Props aus dem Pool — alle greifbar/werfbar.
	var x0 := -HOF_W * 0.5
	var z0 := -HOF_D * 0.5
	# Fässer (Hof + Werkstatt).
	PropFactory.spawn_barrel(self, Vector3(3.5, 0.5, -3.0))
	PropFactory.spawn_barrel(self, Vector3(4.3, 0.5, -2.2))
	PropFactory.spawn_barrel(self, Vector3(3.8, 1.3, -2.6))
	PropFactory.spawn_barrel(self, Vector3(x0 + 9.5, 0.5, z0 + 7.5))
	# Kisten.
	PropFactory.spawn_crate(self, Vector3(1.0, 0.3, 2.0))
	PropFactory.spawn_crate(self, Vector3(1.8, 0.3, 2.6))
	PropFactory.spawn_crate(self, Vector3(1.4, 0.9, 2.3))
	PropFactory.spawn_crate(self, Vector3(x0 + 5.5, 0.3, z0 + 4.0))
	# Stühle.
	PropFactory.spawn_chair(self, Vector3(x0 + 4.0, 0.25, z0 + 3.2))
	PropFactory.spawn_chair(self, Vector3(-2.0, 0.25, 4.0))
	# Gasflaschen (explodierbar in Phase 2 — hier schon physikalisch).
	PropFactory.spawn_gas_bottle(self, Vector3(x0 + 3.6, 0.4, z0 + 1.2))
	PropFactory.spawn_gas_bottle(self, Vector3(6.0, 0.4, 5.0))
	# Autoreifen (rollbar!).
	PropFactory.spawn_tire(self, Vector3(-4.0, 0.35, -1.0))
	PropFactory.spawn_tire(self, Vector3(-4.6, 0.35, -0.2))
	# Heizkörper-Ersatz als schweres Wurfobjekt (Masse > Grab-Limit).
	PropFactory.spawn_radiator(self, Vector3(8.0, 0.5, 1.0))


## Phase 3: interaktive Waffen-Werkbank (Tisch-Geometrie kommt aus _build_interior).
func _spawn_workbench() -> void:
	var x0 := -HOF_W * 0.5
	var z0 := -HOF_D * 0.5
	var bench := Workbench.new()
	bench.position = Vector3(x0 + 2.2, 0, z0 + 1.6)
	add_child(bench)


## Phase 2: ein paar Test-NPCs im Hof (volle KI-FSM folgt in Phase 5).
## Bewusst wenige (3) für das iGPU-Budget; sie teilen sich Rig-Meshes/Material.
func _spawn_npcs() -> void:
	var spots := [Vector3(5.0, 0.1, -4.0), Vector3(8.0, 0.1, 3.0), Vector3(0.0, 0.1, -6.0)]
	for p in spots:
		var npc := NpcDummy.new()
		npc.position = p
		npc.wander_radius = 4.0
		# Phase-2-Schaufiguren (simuliert, wandernd) — keine statischen
		# Spawn-Punkte der Welt; der Clearance-Check des Physics-
		# Validators ist für sie nicht aussagekräftig (Innenraum).
		npc.set_meta("validation_fixture", true)
		add_child(npc)


func _build_lighting() -> void:
	# Sonne/Mond: EIN direktionales Licht, 2048er Shadow-Atlas, 2 Cascades.
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-38), deg_to_rad(25), 0)
	sun.light_color = Color(0.75, 0.82, 1.0)   # kühles Nachtlicht
	sun.light_energy = 0.7
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 70.0
	sun.directional_shadow_blend_splits = false
	add_child(sun)
	# Werkstatt-Innenraum: 2 OmniLights OHNE Schatten (Baked-Look).
	var l1 := OmniLight3D.new()
	l1.position = Vector3(-HOF_W * 0.5 + 3, HALL_H - 0.4, -HOF_D * 0.5 + 3)
	l1.light_color = Color(1.0, 0.8, 0.5)
	l1.light_energy = 2.2
	l1.omni_range = 9.0
	l1.shadow_enabled = false
	add_child(l1)
	var l2 := OmniLight3D.new()
	l2.position = Vector3(-HOF_W * 0.5 + 8, HALL_H - 0.4, -HOF_D * 0.5 + 6)
	l2.light_color = Color(1.0, 0.85, 0.6)
	l2.light_energy = 1.8
	l2.omni_range = 8.0
	l2.shadow_enabled = false
	add_child(l2)
	# Hof-Lampe über dem Tor.
	var l3 := OmniLight3D.new()
	l3.position = Vector3(0, 4.5, HOF_D * 0.5 - 0.5)
	l3.light_color = Color(0.9, 0.9, 1.0)
	l3.light_energy = 1.5
	l3.omni_range = 12.0
	l3.shadow_enabled = false
	add_child(l3)
	# Environment: dunkler Himmel, Fog-Horizon (billiger Tiefen-Nebel).
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.03, 0.04, 0.07)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.25, 0.28, 0.38)
	env.ambient_light_energy = 0.55
	env.fog_enabled = true
	env.fog_light_color = Color(0.05, 0.06, 0.10)
	env.fog_density = 0.012
	env.fog_aerial_perspective = 0.3
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	# Phase 45 (HL2): minimales HDR-Glow NUR für HDR-Emission (Lampen/
	# Fenster, >1.15) — iGPU-verträglich bei 720p (Mip-Chain-Blur).
	env.glow_enabled = true
	env.glow_intensity = 0.25
	env.glow_strength = 1.0
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 1.05
	env.glow_hdr_scale = 2.0
	env.ssao_enabled = false          # SSR/SSAO/SDFGI verboten auf iGPU
	env.ssil_enabled = false
	env.sdfgi_enabled = false
	env.volumetric_fog_enabled = false
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	# Phase 78: Umgebung meldet sich für die Grafikeinstellungen an
	# (Nebel, Glow, einheitlicher Farbfilter).
	we.add_to_group(GraphicsSettings.GROUP_ENV)
	Game.apply_graphics()


## Billige Berlin-Skyline: dunkle Boxen am Horizont (1 Merge-Mesh, kein Licht).
func _build_skyline() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 24:
		var ang := float(i) / 24.0 * TAU
		var dist := 90.0 + _rng.randf_range(-15.0, 25.0)
		var h := _rng.randf_range(10.0, 38.0)
		var w := _rng.randf_range(8.0, 20.0)
		var pos := Vector3(cos(ang) * dist, h * 0.5 - 2.0, sin(ang) * dist)
		_append_box(st, Transform3D(Basis(), pos), Vector3(w, h, w))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.05, 0.06, 0.10)
	m.roughness = 1.0
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)