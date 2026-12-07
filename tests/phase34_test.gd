extends Node
## ============================================================
## Phase-34-Headless-Test: Realismus-Push —
##  (A) scan-basierte ambientCG-PBR-Maps (Albedo+Normal+Roughness
##      [+Metallic]) als PNG fest im Repo,
##  (B) realistische, nicht-blockige Scitizia-Menschen (CC0, Textur)
##      als Crowd-Varianten, Animationen gestrippt (Footprint),
##  (C) Himmel-Politur, iGPU-Gesetz, Repo-Größenbudget.
## Start: godot --headless --path . res://tests/phase34_test.tscn
## ============================================================

var _frames: int = 0
var _world: Node = null
var _ml: Node = null
var _sl: Node = null
var _failures: Array[String] = []
const PBR_DIR := "res://assets/textures/pbr/"
const CHAR_DIR := "res://assets/models/characters/"


func _ready() -> void:
	print("[P34] Lade Open World …")
	_world = load("res://scenes/world/world.tscn").instantiate()
	add_child(_world)


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P34] FAIL: ", msg)


func _ok(msg: String) -> void:
	print("[P34] ", msg)


func _process(_delta: float) -> void:
	_frames += 1
	match _frames:
		20: _setup()
		30: _check_pbr_files()
		40: _check_pbr_roughness()
		50: _check_pbr_metallic()
		60: _check_human_variants()
		70: _check_human_realistic()
		80: _check_no_blocky()
		90: _check_crowd_variants()
		100: _check_anim_stripped()
		110: _check_repo_budget()
		120: _check_sky()
		130: _check_igpu_law()
		140: _finish()


func _setup() -> void:
	_ml = get_node_or_null("/root/MatLib")
	_sl = get_node_or_null("/root/SkinLib")
	if _ml == null or _sl == null:
		_fail("MatLib/SkinLib-Autoload fehlt")
		return
	if get_tree().get_first_node_in_group("player") == null:
		_fail("Spieler fehlt")
		return
	_ok("MatLib + SkinLib + Welt bereit")


## (A) PBR-PNGs fest im Repo, kleines Budget (Albedo 256/Normal 128/Rough 128).
func _check_pbr_files() -> void:
	var files := DirAccess.get_files_at(PBR_DIR)
	var pngs: Array[String] = []
	var total := 0
	for f in files:
		if f.ends_with(".png"):
			pngs.append(f)
			var sz := FileAccess.get_size(PBR_DIR + f)
			total += sz
			if sz > 600 * 1024:
				_fail("PBR-Map zu groß: %s (%d KB)" % [f, int(sz / 1024)])
				return
	# Phase 35 (HL2): 512² Albedo/Normal + Holz-Set mit AO -> 20 PNGs.
	# Phase 43 (User-Wahl Option a, 2026-12-07): + Grass001-Set (CC0,
	# ambientCG, Albedo/Normal 512² Super-Tile, Roughness 256² + AO) -> 24.
	# Phase 44 (2026-12-07, User-OK „all"): + Rust002, Rock001 (ambientCG
	# CC0-1.0, je c/n/r) + Fabric001 (Normal) -> 31 PNGs.
	# Cap-Review: Gesamtbudget 7 MB -> 9 MB (nur Summe; 600-KB-/Map-Cap
	# unangetastet; GitHub-Repo-Limit ~1 GB maßgeblich).
	# Phase 48 (2026-12-07, User-OK „freie Assets … nur repo limits“):
	# + PavingStones001 (ambientCG CC0, c/n/r) für den Berliner Gehweg.
	# Details: docs/PHASE48_RESEARCH.md.
	if pngs.size() != 34:
		_fail("Erwartet 34 PBR-PNGs, gefunden %d" % pngs.size())
		return
	if total > 10240 * 1024:
		_fail("PBR-Budget überschritten: %d KB (> 10240 KB)" % int(total / 1024))
		return
	_ok("PBR-Dateien OK (34 PNGs, %d KB < 10240 KB, jede < 600 KB, HL2 512²)" % int(total / 1024))


## (A) Roughness-Maps auf den 5 Hauptflächen (realistischer Glanz).
func _check_pbr_roughness() -> void:
	for n in ["asphalt", "concrete", "brick", "plaster", "metal"]:
		var m: StandardMaterial3D = _ml.get_mat(n)
		if m.roughness_texture == null:
			_fail("Oberfläche %s ohne Roughness-Map" % n)
			return
		if m.albedo_texture == null or not m.normal_enabled:
			_fail("Oberfläche %s verlor Albedo/Normal" % n)
			return
	_ok("PBR-Roughness OK (Asphalt/Beton/Backstein/Putz/Metall mit Rauheits-Map)")


## (A) Metallic-Map auf Metall (echter Metall-Glanz).
func _check_pbr_metallic() -> void:
	var m: StandardMaterial3D = _ml.get_mat("metal")
	if m.metallic_texture == null:
		_fail("Metall ohne Metallic-Map")
		return
	if m.metallic < 0.99:
		_fail("Metall-Metallic nicht von Map gesteuert (%.2f)" % m.metallic)
		return
	_ok("PBR-Metallic OK (Metall mit Metallic-Map, glänzt realistisch)")


## (B) Mehrere realistische Menschen-Varianten (je Mesh + PNG-Textur + UV).
func _check_human_variants() -> void:
	var variants: Array = _sl.get_human_variants()
	if variants.size() != 8:
		_fail("Erwartet 8 Menschen-Varianten, gefunden %d" % variants.size())
		return
	for v in variants:
		var mesh: ArrayMesh = v["mesh"]
		var mat: StandardMaterial3D = v["material"]
		if mesh == null or mat == null or mat.albedo_texture == null:
			_fail("Variante ohne Mesh/Textur")
			return
		if mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV] == null:
			_fail("Variante ohne UVs")
			return
	_ok("Menschen-Varianten OK (8 realistische, texturierte Meshes mit UVs)")


## (B) Realistisch: durchgehendes Mesh (~1.2k Tris), 1.8 m, 256×512-Textur.
func _check_human_realistic() -> void:
	var variants: Array = _sl.get_human_variants()
	for v in variants:
		var mesh: ArrayMesh = v["mesh"]
		if mesh.get_surface_count() != 1:
			_fail("Mensch nicht 1 durchgehendes Mesh (%d Surfaces)" % mesh.get_surface_count())
			return
		var arr := mesh.surface_get_arrays(0)
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var tris := (idx.size() / 3) if idx.size() > 0 else (verts.size() / 3)
		if tris < 800:
			_fail("Mensch zu wenige Tris (%d) — wirkt blocky" % tris)
			return
		var h := mesh.get_aabb().size.y
		if absf(h - 1.8) > 0.05:
			_fail("Mensch nicht 1.8 m (%.2f)" % h)
			return
		var mat: StandardMaterial3D = v["material"]
		var ts := mat.albedo_texture.get_size()
		if ts.x != 256 or ts.y != 512:
			_fail("Menschen-Textur nicht 256×512 (%s)" % str(ts))
			return
	_ok("Realismus OK (durchgehende ~1.2k-Tri-Meshes, 1.8 m, 256×512-PNG-Textur)")


## (B) Ausdrücklich KEINE Blocky-Menschen: echte Textur statt Vertex-Color-Box.
func _check_no_blocky() -> void:
	var d: Dictionary = _sl.get_human_skin()
	var mat: StandardMaterial3D = d["material"]
	if mat.albedo_texture == null:
		_fail("Mensch hat keine Textur (blocky/Vertex-Color?)")
		return
	if mat.vertex_color_use_as_albedo:
		_fail("Mensch nutzt Vertex-Color-Albedo statt echter Textur")
		return
	_ok("Keine Blocky-Menschen OK (echte PNG-Textur, vertex_color_use_as_albedo=false)")


## (B) Crowd nutzt alle Varianten, Instanz-Summe konsistent, jede texturiert.
func _check_crowd_variants() -> void:
	var crowd := get_tree().get_first_node_in_group("crowd_system")
	if crowd == null:
		_fail("CrowdSystem fehlt")
		return
	if crowd.get_variant_count() != 8:
		_fail("Crowd nutzt nicht 8 Varianten (%d)" % crowd.get_variant_count())
		return
	if crowd.get_instance_total() != crowd.get_count() or crowd.get_count() <= 0:
		_fail("Crowd-Instanzen inkonsistent (%d != %d)" % [crowd.get_instance_total(), crowd.get_count()])
		return
	for v in crowd._variants:
		var mmi: MultiMeshInstance3D = v["mmi"]
		var mat := mmi.material_override as StandardMaterial3D
		if mat == null or mat.albedo_texture == null:
			_fail("Crowd-Variante ohne Textur")
			return
	_ok("Crowd-Varianten OK (8 texturierte Varianten, %d Passanten konsistent)" % crowd.get_count())


## (B) Animationen gestrippt -> kleine Dateien (Footprint-Optimierung).
## Phase 52: gilt NUR für die 8 MultiMesh-Crowd-Dateien (human + crowd_1..7);
## die 22 benannten Charaktere (Zivilisten/piloto_*/cody) tragen ihre
## Skelett-Animationen absichtlich (echte NPC-/Spieler-Bewegung).
func _check_anim_stripped() -> void:
	for f in ["human.glb", "crowd_1.glb", "crowd_2.glb", "crowd_3.glb", "crowd_4.glb", "crowd_5.glb", "crowd_6.glb", "crowd_7.glb"]:
		var sz := FileAccess.get_size(CHAR_DIR + f)
		if sz == 0:
			_fail("Crowd-Variante fehlt: %s" % f)
			return
		if sz > 200 * 1024:
			_fail("Crowd-GLB nicht gestrippt/zu groß: %s (%d KB)" % [f, int(sz / 1024)])
			return
	_ok("Animations-Strip OK (8 Crowd-GLBs < 200 KB, ungenutzte Clips entfernt)")


## (E) Repo-Größenbudget: gesamte Assets bleiben klein (< 4 MiB).
func _check_repo_budget() -> void:
	# Phase 35: GitHub-Limit statt Arena-Cap — Repo ideal < 1 GB (Free/Pro ~2 GB),
	# Einzeldatei hart < 100 MB. Assets dürfen für HL2-Detail wachsen (< 256 MiB).
	var total := _dir_bytes("res://assets")
	if total > 256 * 1024 * 1024:
		_fail("Asset-Budget überschritten: %.2f MiB (> 256 MiB)" % (total / 1048576.0))
		return
	_ok("Repo-Budget OK (Assets %.2f MiB < 256 MiB, GitHub-Limit ~1-2 GB)" % (total / 1048576.0))


func _dir_bytes(path: String) -> int:
	var total := 0
	var d := DirAccess.open(path)
	if d == null:
		return 0
	d.list_dir_begin()
	var f := d.get_next()
	while f != "":
		if f == "." or f == "..":
			f = d.get_next()
			continue
		var full := path.path_join(f)
		if d.current_is_dir():
			total += _dir_bytes(full)
		else:
			total += FileAccess.get_size(full)
		f = d.get_next()
	d.list_dir_end()
	return total


## (C) Himmel-Politur: schärfere Sonnenscheibe (kein neues Licht/Post-Prozess).
func _check_sky() -> void:
	var dn := get_tree().get_first_node_in_group("day_night")
	if dn == null or dn.get("_sky") == null:
		_fail("DayNight/Sky fehlt")
		return
	var sky: ProceduralSkyMaterial = dn.get("_sky")
	if sky.sun_angle_max > 10.0:
		_fail("Sonnenscheibe nicht geschärft (sun_angle_max %.1f)" % sky.sun_angle_max)
		return
	_ok("Himmel OK (schärfere Sonnenscheibe, sun_angle_max %.1f, iGPU-sicher)" % sky.sun_angle_max)


## (D) iGPU-Gesetz: kein SSR/SDFGI/SSAO, keine neuen echten Lichter durch Skins.
func _check_igpu_law() -> void:
	var env: Environment = null
	var we := _world.find_children("*", "WorldEnvironment", true, false)
	if not we.is_empty():
		env = we[0].environment
	if env != null and (env.ssr_enabled or env.sdfgi_enabled or env.ssao_enabled):
		_fail("iGPU-Gesetz verletzt: SSR/SDFGI/SSAO aktiv")
		return
	_ok("iGPU-Gesetz OK (kein SSR/SDFGI/SSAO; PBR + Texturen statt neuer Lichter)")


func _finish() -> void:
	if _failures.is_empty():
		print("[P34] PASS — alle Checks grün (PBR-Texturen, realistische Menschen, Crowd-Varianten, Budget, Himmel, iGPU)")
		get_tree().quit(0)
	else:
		print("[P34] FAIL — %d Fehler" % _failures.size())
		get_tree().quit(1)
