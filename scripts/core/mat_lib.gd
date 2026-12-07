extends Node
## ============================================================
## MatLib — Prozedurale Material-Bibliothek (Autoload)
## ------------------------------------------------------------
## PERFORMANCE:
##  * Erzeugt ALLE Texturen einmalig zur Laufzeit aus Noise (256x256,
##    mipmapped). Kein Asset-Download, kein PNG-Import, ~0.3 MB VRAM
##    pro Textur statt dutzender MB bei Textur-Atlanten.
##  * Materialien werden gecacht und von tausenden Instanzen geteilt
##    (MultiMesh-fähig in Phase 4) -> minimale State-Wechsel.
##  * Vertex-Colors + Triplanar-Noise im Shader ersetzen Detail-Maps.
## ============================================================

const TEX_SIZE := 256
# Phase 44 (Detail): Fassaden in 512² statt 256² — Fenster, Rahmen und
# Putz-Flecken deutlich schärfer (kostenloses Qualitäts-Upgrade beim
# einmaligen Aufbau; kein Draw-Call-/VRAM-Effekt außerhalb der Kachel).
const FACADE_TEX := 512
# Phase 47 (HL2): Warnstreifen in 512² statt 256² — nahezu ein Detail-
# Unterschied an Pollern/Toren in Armreichweite.
const HAZARD_TEX := 512

var _materials: Dictionary = {}
var _noise: FastNoiseLite
var _blood_tex: ImageTexture
## Phase 32: CC0-Textur-Cache (Dateiname -> ImageTexture, einmal geladen,
## von allen Materialien geteilt). Roh-PNGs unter res://assets/textures/.
const TEX_DIR := "res://assets/textures/"
## Phase 34: scan-basierte ambientCG-PBR-Maps (CC0) mit Roughness/Metallic.
const PBR_DIR := "res://assets/textures/pbr/"
var _tex_cache: Dictionary = {}
## Phase 13: Wasser ist ein ShaderMaterial (Wellen + Kräuselung), kein
## StandardMaterial3D — deshalb NICHT in _materials (get_mat ist typisiert).
var _water_shader_mat: ShaderMaterial = null


## Blut-Splat-Textur für den Decal-Ring-Buffer (geteilt, 256², ~0.25 MB VRAM).
func get_blood_texture() -> ImageTexture:
	return _blood_tex


## Phase 13: EINE Zeit für Grafik und Physik. WaterLib.t ist dieselbe
## Zahl, die der Shader als sync_time bekommt (ocean3d-lite-Lehre).
## Eigene Zeit statt TIME: Godot setzt TIME nach 3600 s zurück.
func _process(delta: float) -> void:
	WaterLib.t += delta
	if _water_shader_mat != null:
		_water_shader_mat.set_shader_parameter("sync_time", WaterLib.t)


## Wasserfläche (geteilt von allen Gewässer-Chunks -> 1 State-Wechsel).
func get_water_material() -> ShaderMaterial:
	if _water_shader_mat == null:
		var sh := load("res://scripts/world/water.gdshader") as Shader
		_water_shader_mat = ShaderMaterial.new()
		_water_shader_mat.shader = sh
		_water_shader_mat.set_shader_parameter("sync_time", WaterLib.t)
		# Phase 36 (HL2): eigene, hochauflösende Kräuselung statt Sinus-Paar.
		var wn := _load_tex("water_n.png")
		_water_shader_mat.set_shader_parameter("has_normal_map", 1.0 if wn != null else 0.0)
		if wn != null:
			_water_shader_mat.set_shader_parameter("water_normal_map", wn)
	return _water_shader_mat


func _ready() -> void:
	_noise = FastNoiseLite.new()
	_noise.seed = 1337
	_noise.frequency = 0.045
	_noise.fractal_octaves = 3
	# Phase 42: Domain-Warping — die Noise-Koordinaten werden selbst vom
	# Noise verbogen. Das Korn wirkt organisch (Putz, Asphalt, Beton)
	# statt „generisch glatt“ — ein Detailgewinn bei 0 Texturkosten.
	_noise.domain_warp_enabled = true
	_noise.domain_warp_type = FastNoiseLite.DOMAIN_WARP_SIMPLEX
	_noise.domain_warp_frequency = 0.06
	_noise.domain_warp_amplitude = 12.0
	_noise.domain_warp_fractal_type = FastNoiseLite.DOMAIN_WARP_FRACTAL_PROGRESSIVE
	_noise.domain_warp_fractal_octaves = 2
	_build_all()


## Liefert ein gecachtes Material. Unbekannte Namen -> Beton (Fallback).
func get_mat(mat_name: String) -> StandardMaterial3D:
	if _materials.has(mat_name):
		return _materials[mat_name]
	return _materials["concrete"]


func _build_all() -> void:
	# --- Beton (Werkstattboden, Wände) ---
	_make_noise_mat("concrete", Color(0.42, 0.42, 0.44), Color(0.30, 0.30, 0.33), 0.9, 0.0)
	# --- Asphalt (Hof) ---
	_make_noise_mat("asphalt", Color(0.16, 0.16, 0.18), Color(0.10, 0.10, 0.12), 0.95, 0.0)
	# --- Backstein (Hinterhof-Fassade) ---
	_make_brick_mat()
	# --- Putz (abblätternd, Altbau) ---
	_make_noise_mat("plaster", Color(0.55, 0.50, 0.42), Color(0.38, 0.34, 0.28), 0.85, 0.0)
	# --- Metall (Werkbank, Fässer, Regale) ---
	_make_noise_mat("metal", Color(0.35, 0.37, 0.40), Color(0.22, 0.23, 0.26), 0.45, 0.85)
	# --- Rost (Fässer, Rohre) ---
	_make_noise_mat("rust", Color(0.45, 0.22, 0.10), Color(0.28, 0.13, 0.06), 0.8, 0.3)
	# --- Holz (Kisten, Werkbankplatte, Türen) ---
	_make_wood_mat()
	# --- Warnstreifen (Garagentor, Poller) ---
	_make_hazard_mat()
	# --- Emissive Lampen (kein Licht-Objekt nötig, nur Mesh-Glow) ---
	var lamp := StandardMaterial3D.new()
	lamp.albedo_color = Color(1.0, 0.85, 0.55)
	lamp.emission_enabled = true
	lamp.emission = Color(1.0, 0.8, 0.5)
	lamp.emission_energy_multiplier = 3.0
	lamp.disable_receive_shadows = true
	_materials["lamp"] = lamp
	# --- Dunkles Glas (Fenster, später zersplitterbar) ---
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.35, 0.5, 0.55, 0.28)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.1
	glass.metallic = 0.4
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	_materials["glass"] = glass
	# --- Haut / Kleidung für den Spielerkörper ---
	_make_flat_mat("skin", Color(0.72, 0.55, 0.44), 0.7)
	_make_flat_mat("jacket", Color(0.12, 0.13, 0.15), 0.85)
	_make_flat_mat("pants", Color(0.18, 0.18, 0.22), 0.9)
	_make_flat_mat("boots", Color(0.08, 0.08, 0.09), 0.6)
	# --- Phase 4: Welt-Materialien (geteilt, MultiMesh-fähig) ---
	_make_flat_mat("pine", Color(0.10, 0.22, 0.12), 0.9)
	_make_flat_mat("grass", Color(0.16, 0.20, 0.12), 0.95)
	# Phase 20: Vegetation (Laubbaum-Krone, Busch) + Park-Rasen/Wege.
	_make_flat_mat("leaf", Color(0.18, 0.34, 0.14), 0.9)
	_make_flat_mat("bush", Color(0.13, 0.27, 0.12), 0.95)
	_make_flat_mat("park_lawn", Color(0.20, 0.38, 0.16), 0.95)
	_make_flat_mat("park_path", Color(0.55, 0.50, 0.40), 0.9)
	var park_water := StandardMaterial3D.new()
	park_water.albedo_color = Color(0.16, 0.30, 0.38)
	park_water.roughness = 0.12
	park_water.metallic = 0.35
	_materials["park_water"] = park_water
	# Phase 10: Fassaden MIT Fensterraster + Normal-Map + Nacht-Emission.
	_make_facade_mat("facade_alt", Color(0.55, 0.48, 0.38), Color(0.40, 0.34, 0.27), 0)
	_make_facade_mat("facade_platte", Color(0.50, 0.51, 0.53), Color(0.38, 0.39, 0.41), 1)
	_make_noise_mat("roof", Color(0.22, 0.17, 0.15), Color(0.14, 0.11, 0.10), 0.9, 0.0)
	# Normal-Maps für Boden/Asphalt/Backstein/Putz (Tiefe ohne Geometrie).
	_add_normal_to("concrete", 0.6)
	_add_normal_to("asphalt", 0.8)
	_add_normal_to("brick", 0.7)
	_add_normal_to("plaster", 0.4)
	var water := StandardMaterial3D.new()
	water.albedo_color = Color(0.10, 0.18, 0.26, 0.85)
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.roughness = 0.15
	water.metallic = 0.3
	water.cull_mode = BaseMaterial3D.CULL_DISABLED
	_materials["water"] = water
	# Phase 13: Gewässersohle (Schlick/Sand) — sichtbar beim Tauchen.
	_make_flat_mat("riverbed", Color(0.20, 0.19, 0.14), 0.95)
	# Boot-Rumpf und Anleger (Holz/Planken) — ein Material, geteilt.
	_make_flat_mat("hull", Color(0.16, 0.22, 0.30), 0.55)
	_make_flat_mat("deck", Color(0.42, 0.33, 0.22), 0.8)
	# --- Phase 3: Waffen-Materialien (flach, geteilt über alle Waffen-Instanzen) ---
	_make_flat_mat("gunmetal", Color(0.16, 0.17, 0.19), 0.4)
	_make_flat_mat("grip", Color(0.07, 0.07, 0.08), 0.8)
	_make_flat_mat("accent", Color(0.55, 0.28, 0.08), 0.5)
	var police := StandardMaterial3D.new()
	police.albedo_color = Color(0.10, 0.18, 0.45)
	police.roughness = 0.28
	police.metallic = 0.55
	_materials["police"] = police
	# --- Phase 2/35: Humanoid (Vertex-Colors -> 1 Draw Call pro Körperteil).
	# Phase 35: feines Stoff-/Haut-Relief (Normal-Map) + lineare Filter für
	# den skulpturalen Hero-Skin — HL2-Tiefe ohne Geometrie-Kosten.
	var humanoid := StandardMaterial3D.new()
	humanoid.vertex_color_use_as_albedo = true
	humanoid.roughness = 0.8
	humanoid.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var fab := Image.create(TEX_SIZE, TEX_SIZE, false, Image.FORMAT_RGB8)
	for y in TEX_SIZE:
		for x in TEX_SIZE:
			var fn := _noise.get_noise_2d(float(x) * 6.0, float(y) * 6.0) * 0.5 + 0.5
			# Gewebe-Kreuz (Köperbindung): feines Fadenkreuz + diagonal.
			var weave := sin(float(x) * 0.72) * sin(float(y) * 0.72) * 0.5 + 0.5
			var diag := sin(float(x + y) * 0.51) * 0.5 + 0.5
			fn = clampf(fn * 0.62 + weave * 0.23 + diag * 0.15, 0.0, 1.0)
			fab.set_pixel(x, y, Color(fn, fn, fn))
	humanoid.normal_enabled = true
	humanoid.normal_texture = _height_to_normal(fab, 0.6)
	humanoid.normal_scale = 0.25
	humanoid.uv1_scale = Vector3(4, 4, 4)
	_materials["humanoid"] = humanoid
	# --- Phase 2: Gore — Fleisch-Cap (nass, dunkelrot) + Knochen-Stub (elfenbein) ---
	var flesh := StandardMaterial3D.new()
	flesh.albedo_color = Color(0.36, 0.03, 0.03)
	flesh.roughness = 0.3   # nasser Glanz ohne echte Reflexion
	flesh.cull_mode = BaseMaterial3D.CULL_DISABLED
	_materials["flesh"] = flesh
	var bone := StandardMaterial3D.new()
	bone.albedo_color = Color(0.82, 0.78, 0.66)
	bone.roughness = 0.6
	_materials["bone"] = bone
	# --- Phase 9: POI-Materialien (Berlin-Läden, BVG, Polizei, Kacheln) ---
	_make_flat_mat("poi_red", Color(0.72, 0.12, 0.10), 0.7)       # Döner/S-Bahn/Charité-Kreuz
	_make_flat_mat("poi_yellow", Color(0.95, 0.78, 0.10), 0.6)    # BVG-Gelb (U-Bahn, Schilder)
	_make_flat_mat("poi_blue", Color(0.12, 0.25, 0.60), 0.6)      # Polizei-Blau
	_make_flat_mat("poi_green", Color(0.10, 0.45, 0.20), 0.7)     # Späti-Grün
	_make_flat_mat("poi_white", Color(0.88, 0.88, 0.86), 0.5)     # Kacheln/Kühlschränke/Klinik
	_make_flat_mat("poi_dark", Color(0.10, 0.10, 0.12), 0.8)      # Bahnsteigkante/Anzeigetafeln
	_make_flat_mat("poi_cyan", Color(0.10, 0.55, 0.62), 0.45)     # Phase 11: Kiez-Customs (Tuning)
	_make_flat_mat("poi_violet", Color(0.62, 0.22, 0.72), 0.5)    # Phase 77: Klamottenladen (Schildband, Vorhang)
	var neon := StandardMaterial3D.new()
	neon.albedo_color = Color(1.0, 0.35, 0.75)
	neon.emission_enabled = true
	neon.emission = Color(1.0, 0.25, 0.65)
	neon.emission_energy_multiplier = 2.5
	neon.disable_receive_shadows = true
	_materials["neon"] = neon   # Späti-Neonreklame ("Bier hier")
	# Blut-Splat-Textur einmalig erzeugen (Ring-Buffer-Decals teilen sie).
	_blood_tex = _make_blood_texture()
	# Phase 32: Echte CC0-Texturen (Albedo + Normal) systematisch auf die
	# Oberflächen legen — ersetzt Noise durch realistisches Material, ohne
	# neue Draw Calls (Materialien bleiben geteilt). Fallback: prozedural.
	_upgrade_textures()


func _make_flat_mat(mat_name: String, color: Color, rough: float) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	_materials[mat_name] = m


## Phase 10: Fassaden-Textur (Altbau=0 / Platte=1) mit Fensterraster,
## Normal-Map (Fenster-Nischen + Putz) und Emissions-Map (Nachts Licht
## in ~40 % der Fenster). Kachel = 4 m Weltmaß (UVs im Streamer).
func _make_facade_mat(mat_name: String, wall_a: Color, wall_b: Color, style: int) -> void:
	var alb := Image.create(FACADE_TEX, FACADE_TEX, false, Image.FORMAT_RGB8)
	var hgt := Image.create(FACADE_TEX, FACADE_TEX, false, Image.FORMAT_RGB8)
	var emi := Image.create(FACADE_TEX, FACADE_TEX, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242 if style == 0 else 7777
	# 2×2 Fenster pro 4-m-Kachel. Fenster vorab entscheiden (ob beleuchtet).
	var lit: Array[bool] = []
	for i in 4:
		lit.append(rng.randf() < 0.42)
	var frame := Color(0.16, 0.15, 0.14)
	var glass := Color(0.10, 0.13, 0.17)
	var glass_lit := Color(1.0, 0.82, 0.5)
	var glass_lit_cold := Color(0.78, 0.88, 0.98)
	# Geteilte Nuance pro Fenster: 75 % warmweiß, 25 % TV-blau-kalt.
	var warm: Array[bool] = []
	for i in 4:
		warm.append(rng.randf() < 0.75)
	var lit_cols: Array[Color] = []
	for i in 4:
		lit_cols.append(glass_lit if warm[i] else glass_lit_cold)
	# Phase 44 Detail: Glas leicht unterschiedlich getönt (nicht alle
	# dunklen Scheiben gleich) + Fensterbank-Nuance pro Fenster.
	var glass_shade: Array[float] = []
	for i in 4:
		glass_shade.append(0.75 + rng.randf() * 0.5)
	# Welt-Skalen-Faktor für die Noise (an TEX_SIZE=256 gewöhnt; bei 512
	# halbiert sich die Feature-Größe nicht).
	var ns := 256.0 / float(FACADE_TEX)
	for y in FACADE_TEX:
		for x in FACADE_TEX:
			var u := float(x) / FACADE_TEX
			var v := float(y) / FACADE_TEX
			# Zwei Oktaven: grob (Form) + fein (Korn) — organischere Wand.
			var n := _noise.get_noise_2d(float(x) * ns, float(y) * ns) * 0.5 + 0.5
			var nf := _noise.get_noise_2d(float(x) * ns * 3.1 + 47.0, float(y) * ns * 3.1 + 47.0) * 0.5 + 0.5
			n = clampf(n * 0.72 + nf * 0.28, 0.0, 1.0)
			var wall := wall_a.lerp(wall_b, clampf(n, 0.0, 1.0))
			# Phase 42 Detail: Altbau — Stellen, an denen der Putz fehlt
			# (abgesetzte, hellere Kalkflecken), sonst nur Platte.
			if style == 0:
				var np := _noise.get_noise_2d(float(x) * ns * 0.9 + 200.0,
					float(y) * ns * 0.9 + 200.0) * 0.5 + 0.5
				var patch := smoothstep(0.62, 0.80, np)
				wall = wall.lerp(Color(0.63, 0.58, 0.50), patch * 0.45)
			# Regen-/Ruß-Streifen (vertikal gedehntes Noise, unterschwellig).
			var streak := _noise.get_noise_2d(float(x) * ns * 0.55, 0.0) * 0.5 + 0.5
			wall *= 1.0 - smoothstep(0.58, 0.88, streak) * 0.22
			# Duschkanten: Moos/Schmutz unten + Soot unter dem Gesims oben.
			var grime := maxf(smoothstep(0.70, 1.0, v), smoothstep(0.30, 0.0, v) * 0.75)
			wall *= 1.0 - grime * 0.26
			var h := 0.6 + n * 0.15
			var e := Color(0, 0, 0)
			# Geschoss-Band (Altbau: Stucklinie; Platte: Plattenfuge).
			var band := int(v * 2.0) % 2 == 0 and fmod(v * 2.0, 1.0) < 0.06
			if style == 0 and band:
				wall = wall.lerp(Color(0.7, 0.64, 0.54), 0.6)
				h = 0.8
			if style == 1 and (fmod(u * 2.0, 1.0) < 0.03 or fmod(v * 2.0, 1.0) < 0.03):
				wall = wall.lerp(Color(0.3, 0.3, 0.32), 0.7)   # Plattenfuge
				h = 0.35
			# Fensterzellen (2×2), jeweils mit Rahmen + Scheibe.
			var cx := int(u * 2.0)
			var cy := int(v * 2.0)
			var fu := fmod(u * 2.0, 1.0)
			var fv := fmod(v * 2.0, 1.0)
			var in_win := fu > 0.22 and fu < 0.78 and fv > 0.20 and fv < 0.82
			var in_frame := fu > 0.18 and fu < 0.82 and fv > 0.16 and fv < 0.86
			if in_win:
				var idx := cy * 2 + cx
				var is_lit: bool = lit[idx]
				var lit_col: Color = lit_cols[idx]
				# Glas: eigener Farbton pro Fenster (subliminal).
				var gs: float = glass_shade[idx]
				wall = lit_col if is_lit else glass * gs
				# Nischen-Tiefe: Oberkante schattet stärker (echte Laibung).
				var edge := minf((fu - 0.22) / 0.56, (0.78 - fu) / 0.56)
				var edge_v := minf((fv - 0.20) / 0.62, (0.82 - fv) / 0.62)
				var niche := clampf(minf(edge, edge_v) / 0.14, 0.0, 1.0)
				if not is_lit:
					wall *= 0.72 + niche * 0.38
				h = 0.25 if not is_lit else 0.22   # Fenster-Nische (tiefer)
				if is_lit:
					e = lit_col * (0.85 + niche * 0.3)
				# Fenstersprosse (Kreuz).
				if absf(fu - 0.5) < 0.02 or absf(fv - 0.5) < 0.02:
					wall = frame
					e = Color(0, 0, 0)
					h = 0.3
			elif in_frame:
				wall = frame
				# Fensterbank (unten, leicht vorstehend/heller).
				if fv > 0.76:
					wall = wall.lerp(Color(0.42, 0.41, 0.39), 0.65)
					h = 0.48
				else:
					h = 0.4
			alb.set_pixel(x, y, wall)
			hgt.set_pixel(x, y, Color(h, h, h))
			emi.set_pixel(x, y, e)
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(alb)
	m.normal_enabled = true
	m.normal_texture = _height_to_normal(hgt, 2.0)
	m.normal_scale = 0.8
	m.emission_enabled = true
	m.emission_texture = ImageTexture.create_from_image(emi)
	m.emission = Color(1, 1, 1)
	m.emission_energy_multiplier = 0.0   # Tag: aus; DayNight schaltet hoch.
	m.roughness = 0.85
	m.uv1_scale = Vector3(1, 1, 1)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_materials[mat_name] = m


## Normal-Map aus Höhenbild (Sobel-Gradient), kachelbar.
func _height_to_normal(hgt: Image, strength: float) -> ImageTexture:
	var ts := hgt.get_width()
	var out := Image.create(ts, ts, false, Image.FORMAT_RGB8)
	for y in ts:
		for x in ts:
			var xl := hgt.get_pixel((x - 1 + ts) % ts, y).r
			var xr := hgt.get_pixel((x + 1) % ts, y).r
			var yl := hgt.get_pixel(x, (y - 1 + ts) % ts).r
			var yr := hgt.get_pixel(x, (y + 1) % ts).r
			var dx := (xl - xr) * strength
			var dy := (yl - yr) * strength
			var nrm := Vector3(dx, dy, 1.0).normalized()
			out.set_pixel(x, y, Color(nrm.x * 0.5 + 0.5, nrm.y * 0.5 + 0.5, nrm.z * 0.5 + 0.5))
	return ImageTexture.create_from_image(out)


## Weist einem bestehenden Noise-Material eine dezente Normal-Map zu.
func _add_normal_to(mat_name: String, strength: float) -> void:
	if not _materials.has(mat_name):
		return
	var hgt := Image.create(TEX_SIZE, TEX_SIZE, false, Image.FORMAT_RGB8)
	for y in TEX_SIZE:
		for x in TEX_SIZE:
			var n := _noise.get_noise_2d(float(x) * 2.0, float(y) * 2.0) * 0.5 + 0.5
			hgt.set_pixel(x, y, Color(n, n, n))
	var m: StandardMaterial3D = _materials[mat_name]
	m.normal_enabled = true
	m.normal_texture = _height_to_normal(hgt, strength)
	m.normal_scale = 0.5
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


## Phase 10: Nacht-Modus — Fenster leuchten (DayNight ruft das 2 Hz auf).
func set_night_mode(on: bool) -> void:
	for name in ["facade_alt", "facade_platte"]:
		var m: StandardMaterial3D = _materials[name]
		m.emission_energy_multiplier = 1.6 if on else 0.0


## Erzeugt eine kachelbare Noise-Textur und legt sie auf ein StandardMaterial.
func _make_noise_mat(mat_name: String, a: Color, b: Color, rough: float, metal: float) -> void:
	var img := Image.create(TEX_SIZE, TEX_SIZE, false, Image.FORMAT_RGB8)
	for y in TEX_SIZE:
		for x in TEX_SIZE:
			var n := _noise.get_noise_2d(float(x), float(y)) * 0.5 + 0.5
			# Fein-Oktave (Phase 44): Mikro-Korn, vermeidet "leere" Noise-Flächen.
			var fine := _noise.get_noise_2d(float(x) * 3.7 + 500.0, float(y) * 3.7 + 500.0) * 0.5 + 0.5
			n = clampf(n * 0.78 + fine * 0.22, 0.0, 1.0)
			# Feinkorn-Overlay für "scharfe" PS2-Textur.
			var grain := float((x * 7 + y * 13) % 5) / 5.0 * 0.08
			var c := a.lerp(b, clampf(n + grain, 0.0, 1.0))
			img.set_pixel(x, y, c)
	var tex := ImageTexture.create_from_image(img)
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.roughness = rough
	m.metallic = metal
	m.uv1_scale = Vector3(2.0, 2.0, 2.0)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_materials[mat_name] = m


func _make_brick_mat() -> void:
	var img := Image.create(TEX_SIZE, TEX_SIZE, false, Image.FORMAT_RGB8)
	var brick := Color(0.42, 0.20, 0.14)
	var mortar := Color(0.30, 0.28, 0.26)
	var bh := 32
	var bw := 64
	for y in TEX_SIZE:
		for x in TEX_SIZE:
			var row := y / bh
			var offset := (row % 2) * (bw / 2)
			var lx := (x + offset) % bw
			var ly := y % bh
			var c := brick
			if lx < 3 or ly < 3:
				c = mortar
			else:
				# Pro Stein eigener Ton (deterministischer Hash) — gebranntes
				# Backsteinmauerwerk ist nie uniform.
				var col_idx := (x + offset) / bw
				var bhsh := fposmod(sin(float(row * 131 + col_idx * 57) * 12.9898) * 43758.5453, 1.0)
				var shade := 0.80 + bhsh * 0.40
				var n := _noise.get_noise_2d(float(x) * 2.0, float(y) * 2.0) * 0.12
				c = Color(
					clampf(c.r * shade + n, 0, 1),
					clampf(c.g * shade + n * 0.6, 0, 1),
					clampf(c.b * shade + n * 0.4, 0, 1))
			img.set_pixel(x, y, c)
	var tex := ImageTexture.create_from_image(img)
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.roughness = 0.9
	m.uv1_scale = Vector3(2.0, 2.0, 2.0)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_materials["brick"] = m


func _make_wood_mat() -> void:
	var img := Image.create(TEX_SIZE, TEX_SIZE, false, Image.FORMAT_RGB8)
	var a := Color(0.40, 0.27, 0.14)
	var b := Color(0.26, 0.17, 0.09)
	for y in TEX_SIZE:
		# Pro Brett eigener Farbton (deterministischer Hash je Plankenreihe).
		var plank_id := y / 64
		var psh := fposmod(sin(float(plank_id * 73 + 11) * 12.9898) * 43758.5453, 1.0)
		var plank_shade := 0.86 + psh * 0.30
		for x in TEX_SIZE:
			var ring := sin(float(x) * 0.22 + _noise.get_noise_2d(float(x), float(y) * 0.3) * 6.0) * 0.5 + 0.5
			var plank := (1.0 if (y % 64) > 2 else 0.4) * plank_shade
			var c := a.lerp(b, ring) * plank
			img.set_pixel(x, y, c)
	var tex := ImageTexture.create_from_image(img)
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.roughness = 0.8
	m.uv1_scale = Vector3(1.5, 1.5, 1.5)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_materials["wood"] = m


## Prozeduraler Blut-Splat: radialer Abfall + Noise-Ränder + Spritzer-Tropfen.
## RGB = dunkles Rot mit Variation, Alpha = Splat-Form. Keine Asset-Datei nötig.
func _make_blood_texture() -> ImageTexture:
	var img := Image.create(TEX_SIZE, TEX_SIZE, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 666
	# Spritzer-Zentren außerhalb der Hauptpfütze + feiner Sprühnebel.
	var drops: Array[Vector3] = []
	for i in 11:
		var ang := rng.randf() * TAU
		var rad := rng.randf_range(0.26, 0.48)
		drops.append(Vector3(0.5 + cos(ang) * rad, 0.5 + sin(ang) * rad, rng.randf_range(0.025, 0.085)))
	var mist: Array[Vector3] = []
	for i in 16:
		var ang := rng.randf() * TAU
		var rad := rng.randf_range(0.38, 0.52)
		mist.append(Vector3(0.5 + cos(ang) * rad, 0.5 + sin(ang) * rad, rng.randf_range(0.006, 0.018)))
	for y in TEX_SIZE:
		for x in TEX_SIZE:
			var u := float(x) / TEX_SIZE
			var v := float(y) / TEX_SIZE
			var dx := u - 0.5
			var dy := v - 0.5
			var d := sqrt(dx * dx + dy * dy) * 2.0
			var n := _noise.get_noise_2d(float(x) * 1.7, float(y) * 1.7) * 0.22
			# Fein-Fransen am Rand (sublimes Flattern statt glattem Kreis).
			var fray := _noise.get_noise_2d(float(x) * 6.3 + 91.0, float(y) * 6.3 + 91.0) * 0.075
			var a := clampf(1.0 - smoothstep(0.42, 0.72, d + n + fray), 0.0, 1.0)
			# Spritzer-Tropfen addieren.
			for drop in drops:
				var dd := Vector2(u - drop.x, v - drop.y).length() * 2.0
				a = maxf(a, clampf(1.0 - smoothstep(drop.z * 0.5, drop.z, dd), 0.0, 1.0) * 0.9)
			# Feiner Sprühnebel (kleine Satelliten-Punkte).
			for mdot in mist:
				var md := Vector2(u - mdot.x, v - mdot.y).length() * 2.0
				a = maxf(a, clampf(1.0 - smoothstep(mdot.z * 0.4, mdot.z, md), 0.0, 1.0) * 0.75)
			var shade := 0.75 + _noise.get_noise_2d(float(x) * 3.1, float(y) * 3.1) * 0.25
			img.set_pixel(x, y, Color(0.30 * shade, 0.02 * shade, 0.02 * shade, a))
	return ImageTexture.create_from_image(img)


func _make_hazard_mat() -> void:
	var img := Image.create(HAZARD_TEX, HAZARD_TEX, false, Image.FORMAT_RGB8)
	var yellow := Color(0.85, 0.65, 0.05)
	var black := Color(0.08, 0.08, 0.08)
	for y in HAZARD_TEX:
		for x in HAZARD_TEX:
			var s := (x + y) % 128
			# Verwitterung: Streifenkante erodiert unregelmäßig (Noise-Warp),
			# Gelb vergraut stellenweise — Berliner Straßenmobiliar sieht so aus.
			var w := _noise.get_noise_2d(float(x) * 2.3 + 300.0, float(y) * 2.3 + 300.0) * 9.0
			var fade := smoothstep(-0.55, 0.75,
				_noise.get_noise_2d(float(x) * 1.1 + 700.0, float(y) * 1.1 + 700.0))
			var yellow_w := yellow.lerp(Color(0.45, 0.38, 0.13), fade * 0.55)
			var on_yellow := (float(s) + w) < 32.0
			var edge := absf(fmod(float(s) + w, 64.0) - 32.0)
			var wear := smoothstep(6.5, 0.0, edge) * 0.30
			var c := yellow_w if on_yellow else black
			# Abgeplatzte Stellen an den Kanten (gemeinsamer Tragton).
			c = c.lerp(black if on_yellow else yellow_w, wear * fade * 0.8)
			img.set_pixel(x, y, c)
	var tex := ImageTexture.create_from_image(img)
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.roughness = 0.7
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_materials["hazard"] = m


# ------------------------------------------------------------
# Phase 32: Echte CC0-Texturen (assets/textures/, siehe CREDITS.md)
# ------------------------------------------------------------

## Lädt eine Roh-PNG zur Laufzeit (kein Editor-Import nötig) und erzeugt
## eine mipmapped ImageTexture. Gecacht + geteilt. Null bei fehlender Datei
## -> Aufrufer behält die prozedurale Textur (graceful fallback).
func _load_tex(file: String) -> ImageTexture:
	if _tex_cache.has(file):
		return _tex_cache[file]
	var path := TEX_DIR + file
	if not FileAccess.file_exists(path):
		return null
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.is_empty():
		return null
	var img := Image.new()
	if img.load_png_from_buffer(bytes) != OK:
		return null
	img.generate_mipmaps()
	var t := ImageTexture.create_from_image(img)
	_tex_cache[file] = t
	return t


## Phase 34: PBR-Map aus dem pbr/-Unterordner laden (eigener Cache-Key,
## damit gleichnamige Phase-32-Texturen nicht kollidieren).
func _load_pbr(file: String) -> ImageTexture:
	var key := "pbr/" + file
	if _tex_cache.has(key):
		return _tex_cache[key]
	var path := PBR_DIR + file
	if not FileAccess.file_exists(path):
		return null
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.is_empty():
		return null
	var img := Image.new()
	if img.load_png_from_buffer(bytes) != OK:
		return null
	img.generate_mipmaps()
	var t := ImageTexture.create_from_image(img)
	_tex_cache[key] = t
	return t


## Phase 34: volles PBR (Albedo + Normal + Roughness [+ Metallic]) einer
## scan-basierten ambientCG-Oberfläche. Roughness/Metallic-Maps steuern den
## Glanz realistisch (nasser Asphalt, matter Beton, glänzendes Metall) —
## der drastische Qualitätssprung gegenüber reinen Noise-Materialien.
## Ohne Dateien bleibt das Material prozedural (Fallback).
func _apply_pbr(mat_name: String, tex_id: String, tint: Color, nstrength: float, uv: Vector3) -> void:
	if not _materials.has(mat_name):
		return
	var alb := _load_pbr(tex_id + "_c.png")
	if alb == null:
		return
	var m: StandardMaterial3D = _materials[mat_name]
	m.albedo_texture = alb
	m.albedo_color = tint
	m.uv1_scale = uv
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var nrm := _load_pbr(tex_id + "_n.png")
	if nrm != null:
		m.normal_enabled = true
		m.normal_texture = nrm
		m.normal_scale = nstrength
	var rgh := _load_pbr(tex_id + "_r.png")
	if rgh != null:
		m.roughness_texture = rgh
		m.roughness = 1.0   # Map bestimmt die Rauheit vollständig
	var met := _load_pbr(tex_id + "_m.png")
	if met != null:
		m.metallic_texture = met
		m.metallic = 1.0    # Map bestimmt den Metall-Anteil
	# Phase 35 (HL2): Ambient-Occlusion-Map für weiche Crevice-Tiefe
	# (approximation der baked Radiosity-Lightmaps, iGPU-sicher).
	var ao := _load_pbr(tex_id + "_ao.png")
	if ao != null:
		m.ao_enabled = true
		m.ao_texture = ao
		m.ao_light_affect = 0.5
	_apply_detail(m)


## Legt Albedo + Normal einer CC0-Oberfläche auf ein bestehendes Material.
## tint moduliert die Texturfarbe (hält die Berlin-Palette), uv = Weltmaß-
## Kachelung, nstrength = Normal-Intensität. Ohne Dateien bleibt das Material
## prozedural (Fallback). Roughness/Metallic bleiben wie gesetzt.
func _apply_surface(mat_name: String, tex_id: String, tint: Color, nstrength: float, uv: Vector3) -> void:
	if not _materials.has(mat_name):
		return
	var alb := _load_tex(tex_id + "_c.png")
	if alb == null:
		return
	var m: StandardMaterial3D = _materials[mat_name]
	m.albedo_texture = alb
	m.albedo_color = tint
	m.uv1_scale = uv
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var nrm := _load_tex(tex_id + "_n.png")
	if nrm != null:
		m.normal_enabled = true
		m.normal_texture = nrm
		m.normal_scale = nstrength
	_apply_detail(m)


## Phase 36 (HL2-Detail-Texturen): Micro-Normal-Overlay (eigener Code,
## assets/textures/detail_n.png, nahtlos kachelbar, Alpha ~0.43 =
## Mischgewicht). DETAIL_UV_1, weil unsere prozedural gebauten Meshes
## keine UV2 tragen — das Detail teilt sich so die Weltmetrik des
## Basis-Tiles (dokumentiert in docs/PHASE36_RESEARCH.md). Ohne Datei
## bleibt das Material unverändert (Fallback).
func _apply_detail(m: StandardMaterial3D) -> void:
	var d := _load_tex("detail_n.png")
	if d == null:
		return
	m.detail_enabled = true
	m.detail_normal = d
	m.detail_uv_layer = 0   # DETAIL_UV_1 (ENUM "UV1,UV2")
	m.detail_blend_mode = 0  # Mix


## Fassaden behalten ihr prozedurales Fenster-Albedo + Nacht-Emission,
## bekommen aber die echte Normal-Map (Backstein/Beton) für tieferes Relief.
func _upgrade_facade_normal(mat_name: String, tex_id: String, nstrength: float) -> void:
	if not _materials.has(mat_name):
		return
	var nrm := _load_tex(tex_id + "_n.png")
	if nrm == null:
		return
	var m: StandardMaterial3D = _materials[mat_name]
	m.normal_enabled = true
	m.normal_texture = nrm
	m.normal_scale = nstrength


## Fassaden: PBR-Roughness (Trocken/Altbau vs. glatter Plattenbau) +
## HL2-Mikro-Detail-Normal, analog zu _apply_pbr. Ohne Dateien
## bleibt das Material unverändert (Fallback).
func _upgrade_facade_roughness(mat_name: String, tex_id: String) -> void:
	if not _materials.has(mat_name):
		return
	var m: StandardMaterial3D = _materials[mat_name]
	var rgh := _load_pbr(tex_id + "_r.png")
	if rgh != null:
		m.roughness_texture = rgh
		m.roughness = 1.0
	_apply_detail(m)


## Systematischer Textur-Upgrade über ALLE natürlichen Oberflächen.
## Reihenfolge: erst die Noise-/Flach-Materialien aus _build_all, dann
## echte Maps. POI-/Emissive-/Gore-/Humanoid-Materialien bleiben flach.
func _upgrade_textures() -> void:
	# Straßen / Gehwege / Boden. Phase 34: Hauptflächen mit vollem PBR
	# (Albedo + Normal + Roughness) — realistischer Glanz statt Noise.
	_apply_pbr("asphalt", "asphalt", Color(0.92, 0.92, 0.95), 1.0, Vector3(2, 2, 2))
	_apply_pbr("concrete", "concrete", Color(1, 1, 1), 0.85, Vector3(2, 2, 2))
	_apply_pbr("park_path", "concrete", Color(0.80, 0.74, 0.62), 0.7, Vector3(3, 3, 3))
	_apply_pbr("riverbed", "rock", Color(0.62, 0.57, 0.44), 0.8, Vector3(3, 3, 3))
	_apply_pbr("roof", "rock", Color(0.48, 0.41, 0.37), 0.7, Vector3(2, 2, 2))
	# Gebäude / Holz / Metall. Phase 34: Backstein/Putz/Metall mit PBR
	# (Metall zusätzlich mit Metallic-Map für echten Metall-Glanz).
	_apply_pbr("brick", "brick", Color(1, 1, 1), 1.0, Vector3(2, 2, 2))
	_apply_pbr("plaster", "plaster", Color(0.85, 0.78, 0.66), 0.7, Vector3(2, 2, 2))
	_apply_pbr("wood", "wood", Color(1, 1, 1), 0.8, Vector3(1.5, 1.5, 1.5))
	_apply_pbr("deck", "wood", Color(0.86, 0.73, 0.56), 0.7, Vector3(2, 2, 2))
	_apply_pbr("metal", "metal", Color(1, 1, 1), 0.6, Vector3(2, 2, 2))
	_apply_pbr("rust", "rust", Color(1.0, 0.92, 0.82), 0.8, Vector3(2, 2, 2))
	_apply_surface("hull", "metal", Color(0.32, 0.42, 0.54), 0.4, Vector3(2, 2, 2))
	_apply_surface("gunmetal", "metal", Color(0.42, 0.44, 0.47), 0.4, Vector3(1, 1, 1))
	# Phase 48 (HL2-Waffenfinish): echter Waffenstahl aus den vorhandenen
	# PBR-Maps — Rauheit/Metallgrad der Map statt konstantem 0.4.
	# 0 neue Dateien, geteilt, 0 Draw Calls.
	var gun_r := _load_pbr("metal_r.png")
	var gun_m := _load_pbr("metal_m.png")
	if _materials.has("gunmetal"):
		var gun: StandardMaterial3D = _materials["gunmetal"]
		if gun_r != null:
			gun.roughness_texture = gun_r
			gun.roughness = 1.0
		if gun_m != null:
			gun.metallic_texture = gun_m
			gun.metallic = 1.0
	# Phase 48: Berliner Gehweg — Betonsteinpflaster (ambientCG PavingStones001,
	# CC0) als eigener PBR-Pfad. UV 8x8 (ca. 15-cm-Steine bei 4-m-Kante).
	# uv: u = 4-m-Streifen (2 m/Tile), v = 64-m-Länge (2.37 m/Tile,
	# Quelle ist ein ~2.4-m-Supertile). Nur für Gehweg-Strips gedacht.
	_apply_pbr("paving", "paving", Color(0.94, 0.94, 0.95), 0.9, Vector3(2, 27, 1))
	# Vegetation / Rasen — Phase 43: CC0-PBR-Set Grass001 (ambientCG, s.
	# ASSET_RESEARCH_2026-12.md): Albedo+Normal 512² Super-Tile (Naht exakt
	# 0.00), Roughness 256². Ersetzt die nahtbehaftete Phase-32-Gras-Karte.
	_apply_pbr("grass", "grass", Color(0.92, 1.0, 0.86), 0.7, Vector3(3, 3, 3))
	_apply_pbr("park_lawn", "grass", Color(0.92, 1.0, 0.86), 0.7, Vector3(3, 3, 3))
	_apply_pbr("leaf", "grass", Color(0.58, 0.88, 0.48), 0.5, Vector3(2, 2, 2))
	_apply_pbr("bush", "grass", Color(0.48, 0.78, 0.42), 0.5, Vector3(2, 2, 2))
	_apply_pbr("pine", "grass", Color(0.38, 0.64, 0.38), 0.5, Vector3(2, 2, 2))
	# Phase 44 (CC0): echtes Gewebe-Normal (Fabric001, Köperbindung) für
	# den Humanoid — Vertex-Color-Albedo bleibt (Phase-32-Vertrag), nur das
	# Relief wird real. Fallback: prozedurales Gewebe-Normal aus _build_all.
	var fabric_n := _load_pbr("fabric_n.png")
	if fabric_n != null:
		var hum: StandardMaterial3D = _materials["humanoid"]
		hum.normal_texture = fabric_n
		hum.normal_scale = 0.45
	# Fassaden: echtes Relief unter den prozeduralen Fenstern.
	_upgrade_facade_normal("facade_alt", "brick", 0.9)
	_upgrade_facade_normal("facade_platte", "concrete", 0.8)
	_upgrade_facade_roughness("facade_alt", "brick")
	_upgrade_facade_roughness("facade_platte", "concrete")


## Anzahl erfolgreich geladener CC0-Texturen (für Test/Perf).
func loaded_texture_count() -> int:
	return _tex_cache.size()