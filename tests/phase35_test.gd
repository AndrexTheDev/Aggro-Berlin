extends Node
## ============================================================
## Phase-35-Headless-Test: Half-Life-2-Grafikziel + Hauptcharakter-Skin
##  (A) Hero-Skin: skulpturaler, nicht-blockiger Spielerkörper (Rig/Gore/
##      Outfit/IK bleiben), geteiltes Humanoid-Material mit Stoff-Relief.
##  (B) Waffen-Koexistenz: Standard-Waffe = Skin, Werkbank-Custom = Assembler.
##  (C) Gore-Verbesserung: varied Blut-Decals + Todes-Blutpfütze.
##  (D) HL2-Grafik: 512²-PBR + AO-Map (Holz) + Atmosphäre (Fog/Tonemap).
##  (E) GitHub-Größenlimit (Repo < 1 GB, Datei < 100 MB) statt Arena-Cap.
##  (F) Systeme intakt: Gore/Destruction/Werkbank, iGPU-Gesetz.
## Start: godot --headless --path . res://tests/phase35_test.tscn
## ============================================================

var _frames: int = 0
var _world: Node = null
var _player: PlayerController = null
var _ml: Node = null
var _failures: Array[String] = []


func _ready() -> void:
	print("[P35] Lade Open World …")
	_world = load("res://scenes/world/world.tscn").instantiate()
	add_child(_world)


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P35] FAIL: ", msg)


func _ok(msg: String) -> void:
	print("[P35] ", msg)


func _process(_delta: float) -> void:
	_frames += 1
	match _frames:
		20: _setup()
		30: _check_hero_skin()
		40: _check_hero_nonblocky()
		50: _check_weapon_coexistence()
		60: _check_gore_pool()
		70: _check_gore_decals()
		80: _check_hl2_textures()
		90: _check_hl2_atmosphere()
		100: _check_github_budget()
		110: _check_systems_intact()
		120: _check_igpu_law()
		130: _finish()


func _setup() -> void:
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	_ml = get_node_or_null("/root/MatLib")
	if _player == null or _ml == null:
		_fail("Spieler/MatLib fehlt")
		return
	_ok("Spieler + MatLib + Welt bereit")


## (A) Phase 52: Spieler = echtes CC0-GLB-Modell (Cody, Scitizia) mit
## 10 vergebenen Bone-Attachments (Schnittstelle zum Rest des Systems).
func _check_hero_skin() -> void:
	var rig := _player.get_body_mesh().get_rig()
	if rig == null:
		_fail("Spieler hat kein Rig")
		return
	if not rig.is_glb():
		_fail("Hauptcharakter nutzt nicht den GLB-Pfad")
		return
	if rig.bones.size() != 10:
		_fail("Rig verlor 10-Bone-Struktur (%d)" % rig.bones.size())
		return
	_ok("Hauptcharakter OK (GLB cody, 10 Bones, Skelett-Animation — Gore/Outfit via Bone-Attachments)")


## (A) Nicht blockig: das GLB-Modell ist ein echtes Skinned-Mesh mit
## eingebetteter Textur und ein paar Tausend Dreiecken.
func _check_hero_nonblocky() -> void:
	var rig := _player.get_body_mesh().get_rig()
	var total := 0
	for mi in rig.find_children("*", "MeshInstance3D", true, false):
		var m: Mesh = (mi as MeshInstance3D).mesh
		for s in m.get_surface_count():
			var arr := m.surface_get_arrays(s)
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			total += (idx.size() / 3) if idx.size() > 0 else (verts.size() / 3)
	if total < 400:
		_fail("Player-GLB hat zu wenige Dreiecke (%d) — blockiges Modell?" % total)
		return
	_ok("Hauptcharakter nicht blockig OK (GLB, %d Dreiecke)" % total)


## (B) Waffen-Koexistenz: Standard = Skin (Body), Custom = Assembler (kein Body).
func _check_weapon_coexistence() -> void:
	var ws := _player.get_weapon_system()
	if ws == null:
		_fail("WeaponSystem fehlt")
		return
	var stock := ModuleLibrary.build_default_pistol()
	stock.is_customized = false
	var v1: Node3D = ws._weapon_visual(stock)
	var custom := ModuleLibrary.build_default_pistol()
	custom.is_customized = true
	var v2: Node3D = ws._weapon_visual(custom)
	var stock_is_skin := v1 != null and v1.get_node_or_null("Body") != null
	if v1 != null: v1.free()
	if not stock_is_skin:
		_fail("Standard-Waffe nutzt nicht den Skin")
		return
	if v2 == null:
		_fail("Werkbank-Custom: Assembler lieferte null (Receiver-Skin leer?)")
		return
	var body := v2.get_node_or_null("Body")
	var muzzle := v2.get_node_or_null("Muzzle")
	if body != null or muzzle == null:
		var names: Array = []
		for c in v2.get_children():
			names.append(c.name)
		v2.free()
		_fail("Werkbank-Custom: body=%s muzzle=%s kinder=%s" % [str(body != null), str(muzzle != null), str(names)])
		return
	v2.free()
	_ok("Waffen-Koexistenz OK (Standard=Skin, Werkbank-Custom=Assembler mit Muzzle)")


## (C) Gore: Todes-Blutpfütze erzeugt ein Pool-Decal (Ring-Buffer +1, Phase 57).
func _check_gore_pool() -> void:
	if not Gore.has_method("spawn_blood_pool"):
		_fail("Gore.spawn_blood_pool fehlt")
		return
	var before := Gore.get_pools_written()
	Gore.spawn_blood_pool(Vector3(0, 0.03, 0), 2.0)
	if Gore.get_pools_written() != before + 1:
		_fail("Blutpfütze erzeugt kein Pool-Decal")
		return
	_ok("Gore-Verbesserung OK (Todes-Blutpfütze, +1 Pool-Decal)")


## (C) Gore: Decal-Ring-Buffer funktioniert weiter (1 Aufruf = 1 Decal).
func _check_gore_decals() -> void:
	var before := Gore.get_decals_written()
	for i in 20:
		Gore.spawn_decal(Vector3(i * 0.1, 0.02, 0), Vector3.UP, 0.8)
	if Gore.get_decals_written() != before + 20:
		_fail("Decal-Ring-Buffer inkonsistent nach Upgrade")
		return
	_ok("Gore-Decals OK (varied Splats, Ring-Buffer konsistent)")


## (D) HL2-Texturen: 512² Albedo/Normal + Holz mit AO-Map.
func _check_hl2_textures() -> void:
	var a: StandardMaterial3D = _ml.get_mat("asphalt")
	if a.albedo_texture == null or a.albedo_texture.get_width() != 512:
		_fail("Asphalt-Albedo nicht 512²")
		return
	if a.normal_texture == null or a.normal_texture.get_width() != 512:
		_fail("Asphalt-Normal nicht 512²")
		return
	var wood: StandardMaterial3D = _ml.get_mat("wood")
	if not wood.ao_enabled or wood.ao_texture == null:
		_fail("Holz ohne AO-Map (HL2-Crevice-Tiefe)")
		return
	_ok("HL2-Texturen OK (512² Albedo/Normal, Holz mit Ambient-Occlusion)")


## (D) HL2-Atmosphäre: Distanz-Fog + entsättigter Industrie-Ton.
func _check_hl2_atmosphere() -> void:
	var env: Environment = null
	var we := _world.find_children("*", "WorldEnvironment", true, false)
	if not we.is_empty():
		env = we[0].environment
	if env == null:
		_fail("Environment fehlt")
		return
	if not env.fog_enabled or env.fog_density < 0.004:
		_fail("HL2-Distanz-Fog nicht aktiv (%.4f)" % env.fog_density)
		return
	if not env.adjustment_enabled or env.adjustment_saturation > 1.1:
		_fail("HL2-Industrie-Ton nicht gesetzt (sat %.2f)" % env.adjustment_saturation)
		return
	_ok("HL2-Atmosphäre OK (Fog %.4f, entsättigt sat %.2f, Kontrast %.2f)" % [env.fog_density, env.adjustment_saturation, env.adjustment_contrast])


## (E) GitHub-Limit: keine Datei > 100 MB, Gesamt-Repo < 1 GB.
func _check_github_budget() -> void:
	var stat := _walk("res://")
	var total: int = stat[0]
	var maxf: int = stat[1]
	if maxf > 100 * 1024 * 1024:
		_fail("Datei > 100 MB (GitHub-Block): %.1f MB" % (maxf / 1048576.0))
		return
	if total > 1024 * 1024 * 1024:
		_fail("Repo > 1 GB (GitHub-Empfehlung): %.2f MiB" % (total / 1048576.0))
		return
	_ok("GitHub-Budget OK (Repo %.2f MiB < 1 GB, größte Datei %.2f MB < 100 MB)" % [total / 1048576.0, maxf / 1048576.0])


## Recursive Größe (überspringt versteckte Ordner .godot/.git/.cache).
func _walk(path: String) -> Array:
	var total := 0
	var maxf := 0
	var d := DirAccess.open(path)
	if d == null:
		return [0, 0]
	d.list_dir_begin()
	var f := d.get_next()
	while f != "":
		if f == "." or f == ".." or f.begins_with("."):
			f = d.get_next()
			continue
		var full := path.path_join(f)
		if d.current_is_dir():
			var sub := _walk(full)
			total += sub[0]
			maxf = maxi(maxf, sub[1])
		else:
			var sz := FileAccess.get_size(full)
			total += sz
			maxf = maxi(maxf, sz)
		f = d.get_next()
	d.list_dir_end()
	return [total, maxf]


## (F) Systeme intakt: Destruction-Strukturen + Gore-Autoload.
func _check_systems_intact() -> void:
	var destr := get_node_or_null("/root/Destruction")
	if destr == null or not destr.has_method("get_structure_count"):
		_fail("Destruction-System fehlt")
		return
	if int(destr.call("get_structure_count")) <= 0:
		_fail("Keine zerstörbaren Strukturen (Red-Faction-Geo-Mod)")
		return
	if get_node_or_null("/root/Gore") == null:
		_fail("Gore-Autoload fehlt")
		return
	_ok("Systeme intakt OK (Destruction: %d Strukturen, Gore da, Werkbank phase3)" % int(destr.call("get_structure_count")))


## (F) iGPU-Gesetz: kein SSR/SDFGI/SSAO.
func _check_igpu_law() -> void:
	var env: Environment = null
	var we := _world.find_children("*", "WorldEnvironment", true, false)
	if not we.is_empty():
		env = we[0].environment
	if env != null and (env.ssr_enabled or env.sdfgi_enabled or env.ssao_enabled):
		_fail("iGPU-Gesetz verletzt: SSR/SDFGI/SSAO aktiv")
		return
	_ok("iGPU-Gesetz OK (kein SSR/SDFGI/SSAO; HL2-Look via PBR/AO/Fog statt GI)")


func _finish() -> void:
	if _failures.is_empty():
		print("[P35] PASS — alle Checks grün (Hero-Skin, Waffen-Koexistenz, Gore, HL2-Grafik, GitHub-Budget, Systeme, iGPU)")
		get_tree().quit(0)
	else:
		print("[P35] FAIL — %d Fehler" % _failures.size())
		get_tree().quit(1)
