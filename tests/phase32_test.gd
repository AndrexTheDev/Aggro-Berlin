extends Node
## ============================================================
## Phase-32-Headless-Test: Textur-Upgrade — echte CC0-Maps
## (Albedo 256 + Normal 128) systematisch auf allen Oberflächen,
## geteilt (0 neue Draw Calls), Fallback prozedural, iGPU-Gesetz,
## Repo-Speicher-Budget. Start:
## godot --headless --path . res://tests/phase32_test.tscn
## ============================================================

var _frames: int = 0
var _world: Node = null
var _ml: Node = null
var _failures: Array[String] = []
const TEX_DIR := "res://assets/textures/"
const CATS := ["asphalt", "brick", "concrete", "grass", "metal", "rock", "wood"]


func _ready() -> void:
	print("[P32] Lade Open World …")
	_world = load("res://scenes/world/world.tscn").instantiate()
	add_child(_world)


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P32] FAIL: ", msg)


func _ok(msg: String) -> void:
	print("[P32] ", msg)


func _process(_delta: float) -> void:
	_frames += 1
	match _frames:
		20: _setup()
		30: _check_files_budget()
		40: _check_loaded()
		50: _check_surfaces()
		60: _check_dims()
		70: _check_vegetation()
		80: _check_facades()
		90: _check_sharing()
		100: _check_fallback()
		110: _check_untouched()
		120: _check_igpu_law()
		130: _check_world()
		140: _finish()


func _setup() -> void:
	_ml = get_node_or_null("/root/MatLib")
	if _ml == null:
		_fail("MatLib-Autoload fehlt")
		return
	if get_tree().get_first_node_in_group("player") == null:
		_fail("Spieler fehlt")
		return
	_ok("MatLib + Welt bereit")


func _check_files_budget() -> void:
	var files := DirAccess.get_files_at(TEX_DIR)
	var pngs: Array[String] = []
	var total := 0
	for f in files:
		if f.ends_with(".png"):
			pngs.append(f)
			var sz := FileAccess.get_size(TEX_DIR + f)
			total += sz
			if sz > 130 * 1024:
				_fail("Textur zu groß: %s (%d B)" % [f, sz])
				return
	# Phase 36: + detail_n.png / water_n.png (eigene, gekachelte 256²-Maps).
	# Phase 50 (User-OK 2026-12-08): 10 unbenutzte Phase-32-Fallbacks entfernt
	# (loader-check: nur metal_c/n, brick_n, concrete_n, detail_n, water_n
	# werden noch geladen) — Naht-Audit docs/TEXTURE_SEAMS_2026-12.md.
	if pngs.size() != 6:
		_fail("Erwartet 6 PNGs, gefunden %d" % pngs.size())
		return
	if total > 400 * 1024:
		_fail("Repo-Budget überschritten: %d B (> 400 KB)" % total)
		return
	_ok("Dateien/Budget OK (6 PNGs, %d KB < 400 KB, jede < 130 KB)" % int(total / 1024))


func _check_loaded() -> void:
	# Phase 34: zusätzliche PBR-Maps (Roughness/Metallic) kommen hinzu ->
	# mindestens die 14 Phase-32-Texturen müssen weiterhin geladen sein.
	if _ml.loaded_texture_count() < 14:
		_fail("MatLib hat weniger als 14 Texturen geladen (%d)" % _ml.loaded_texture_count())
		return
	_ok("Runtime-Load OK (%d CC0-Texturen via FileAccess, kein Editor-Import)" % _ml.loaded_texture_count())


func _check_surfaces() -> void:
	# Kern-Oberflächen: Albedo + Normal aktiv.
	for n in ["asphalt", "concrete", "brick", "plaster", "wood", "metal", "rust", "roof", "riverbed", "deck", "hull", "gunmetal", "park_path"]:
		var m: StandardMaterial3D = _ml.get_mat(n)
		if m.albedo_texture == null or not m.normal_enabled or m.normal_texture == null:
			_fail("Oberfläche %s nicht texturiert (Albedo/Normal fehlt)" % n)
			return
	_ok("Oberflächen OK (13 Materialien mit echter Albedo + Normal)")


func _check_dims() -> void:
	# Phase 35 (HL2-Look): Hauptflächen jetzt 512² Albedo + 512² Normal.
	var a: StandardMaterial3D = _ml.get_mat("asphalt")
	if a.albedo_texture.get_width() != 512 or a.albedo_texture.get_height() != 512:
		_fail("Albedo nicht 512² (%dx%d)" % [a.albedo_texture.get_width(), a.albedo_texture.get_height()])
		return
	if a.normal_texture.get_width() != 512 or a.normal_texture.get_height() != 512:
		_fail("Normal nicht 512² (%dx%d)" % [a.normal_texture.get_width(), a.normal_texture.get_height()])
		return
	_ok("Auflösung OK (Albedo 512², Normal 512² — HL2-Detail, iGPU-freundlich)")


func _check_vegetation() -> void:
	for n in ["grass", "park_lawn", "leaf", "bush", "pine"]:
		var m: StandardMaterial3D = _ml.get_mat(n)
		if m.albedo_texture == null:
			_fail("Vegetation %s ohne Textur" % n)
			return
	_ok("Vegetation OK (Gras/Rasen/Laub/Busch/Kiefer mit Gras-Map getönt)")


func _check_facades() -> void:
	# Fassaden behalten Fenster-Albedo + Nacht-Emission, bekommen echte Normal.
	for n in ["facade_alt", "facade_platte"]:
		var m: StandardMaterial3D = _ml.get_mat(n)
		if m.albedo_texture == null or not m.emission_enabled:
			_fail("Fassade %s verlor Fenster-Albedo/Emission" % n)
			return
		if not m.normal_enabled or m.normal_texture == null:
			_fail("Fassade %s ohne echte Normal-Map" % n)
			return
	_ok("Fassaden OK (Fenster/Emission bleiben, echtes Backstein/Beton-Relief)")


func _check_sharing() -> void:
	# Gleiche tex_id -> selbe geteilte ImageTexture (0 neue Draw Calls/VRAM).
	var conc: StandardMaterial3D = _ml.get_mat("concrete")
	var path: StandardMaterial3D = _ml.get_mat("park_path")
	if conc.albedo_texture != path.albedo_texture:
		_fail("concrete/park_path teilen die Albedo-Textur nicht")
		return
	var grass: StandardMaterial3D = _ml.get_mat("grass")
	var leaf: StandardMaterial3D = _ml.get_mat("leaf")
	if grass.albedo_texture != leaf.albedo_texture:
		_fail("grass/leaf teilen die Albedo-Textur nicht")
		return
	_ok("Sharing OK (gleiche Maps = selbe Textur-Instanz, minimale State-Wechsel)")


func _check_fallback() -> void:
	if _ml._load_tex("gibts_nicht.png") != null:
		_fail("Fallback: fehlende Datei liefert nicht null")
		return
	# Unbekannter Materialname -> Beton-Fallback (existing behaviour).
	if _ml.get_mat("unbekannt_xyz") != _ml.get_mat("concrete"):
		_fail("Unbekanntes Material fällt nicht auf Beton zurück")
		return
	_ok("Fallback OK (fehlende Datei → null/prozedural, unbekannt → Beton)")


func _check_untouched() -> void:
	# POI-/Emissive-/Gore-/Humanoid-Materialien bleiben flach (stilisiert).
	var poi: StandardMaterial3D = _ml.get_mat("poi_red")
	if poi.albedo_texture != null:
		_fail("POI-Material wurde ungewollt texturiert")
		return
	var lamp: StandardMaterial3D = _ml.get_mat("lamp")
	if not lamp.emission_enabled:
		_fail("Lampen-Emission verloren")
		return
	var hum: StandardMaterial3D = _ml.get_mat("humanoid")
	if not hum.vertex_color_use_as_albedo:
		_fail("Humanoid-Vertex-Colors verloren")
		return
	_ok("Stil-Materialien OK (POI/Lampe/Humanoid/Gore unverändert flach)")


func _check_igpu_law() -> void:
	var env: Environment = null
	var we := _world.find_children("*", "WorldEnvironment", true, false)
	if not we.is_empty():
		env = we[0].environment
	if env != null:
		if env.ssr_enabled or env.sdfgi_enabled or env.ssao_enabled:
			_fail("iGPU-Gesetz verletzt: SSR/SDFGI/SSAO aktiv")
			return
	_ok("iGPU-Gesetz OK (kein SSR/SDFGI/SSAO; Texturen statt neuer Lichter)")


func _check_world() -> void:
	# Welt rendert mit den neuen Texturen, Spieler da, keine Fehler.
	if get_tree().get_first_node_in_group("player") == null:
		_fail("Welt verlor Spieler nach Textur-Upgrade")
		return
	# world.tscn verdrahtet den Streamer als Kind (Name in der Szene).
	var streamer := _world.get_node_or_null("WorldStreamer")
	if streamer == null or not streamer.has_method("get_active_count"):
		_fail("WorldStreamer nicht in World-Szene gefunden (Knoten umbenannt?)")
		return
	if int(streamer.call("get_active_count")) <= 0:
		_fail("Welt streamt keine Chunks")
		return
	_ok("Welt-Integration OK (Chunks streamen, Spieler da, Texturen aktiv)")


func _finish() -> void:
	if _failures.is_empty():
		print("[P32] PASS — alle Checks grün (CC0-Texturen, Material-Upgrades, Sharing, Fallback, iGPU, Budget)")
		get_tree().quit(0)
	else:
		print("[P32] FAIL — %d Fehler" % _failures.size())
		get_tree().quit(1)
