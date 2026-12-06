extends Node
## ============================================================
## Phase-7-Headless-Test: Feste Berlin-Karte (Determinismus, Bezirke,
## Landmarken-Positionen), Code-Modelle + Silhouetten, Landmarken-
## Streaming, Spielstand-Persistenz (Save/Load-Roundtrip).
## Start: godot --headless --path . res://tests/phase7_test.tscn
## ============================================================

var _frames: int = 0
var _world: Node = null
var _failures: Array[String] = []


func _ready() -> void:
	print("[P7] Lade Safehouse-Szene …")
	_world = load("res://scenes/world/safehouse.tscn").instantiate()
	add_child(_world)


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P7] FAIL: ", msg)


func _process(_delta: float) -> void:
	_frames += 1
	match _frames:
		20: _check_map()
		30: _check_landmark_models()
		40: _check_streamer_landmarks()
		50: _check_save_load()
		60: _finish()


func _check_map() -> void:
	# Determinismus: gleiche Koordinate -> gleiche Zone, sessionübergreifend.
	var c := Vector2i(5, 3)
	if BerlinMap.zone_at(c) == BerlinMap.zone_at(c) and ChunkGenerator.zone_at(c) == BerlinMap.zone_at(c):
		print("[P7] Karten-Determinismus OK (Berlin bleibt Berlin)")
	else:
		_fail("Karte nicht deterministisch")
	# Feste Bezirke an bekannten Positionen.
	var districts := [
		[Vector3(-60, 0, 40), "Mitte"],
		[Vector3(0, 0, 380), "Kreuzberg"],
		[Vector3(1040, 0, -220), "Marzahn"],
		[Vector3(-760, 0, 120), "Charlottenburg"],
	]
	var ok := true
	for d in districts:
		if BerlinMap.district_name(d[0]) != d[1]:
			ok = false
			_fail("Bezirk falsch bei %s: %s != %s" % [str(d[0]), BerlinMap.district_name(d[0]), d[1]])
	if ok:
		print("[P7] Feste Bezirke OK (Mitte/Kreuzberg/Marzahn/Charlottenburg)")
	# Landmarke fest verortet.
	var lm := BerlinMap.nearest_landmark(Vector3(40, 0, -20))
	if lm.get("name", "") == "Fernsehturm (Alexanderplatz)":
		print("[P7] Landmarken-Position OK (Fernsehturm)")
	else:
		_fail("Fernsehturm nicht an fester Position")
	# Cache-Version invalidiert alte Seeds.
	if ChunkGenerator._cache_seed(ChunkGenerator.WORLD_SEED) != ChunkGenerator.WORLD_SEED:
		print("[P7] Karten-Version OK (Cache-Seed trägt MAP_VERSION)")
	else:
		_fail("Cache-Version fehlt")


func _check_landmark_models() -> void:
	var types := [
		BerlinMap.LM.FERNSEHTURM, BerlinMap.LM.BRANDENBURGER_TOR, BerlinMap.LM.REICHSTAG,
		BerlinMap.LM.DOM, BerlinMap.LM.SIEGESSAEULE, BerlinMap.LM.FUNKTURM,
		BerlinMap.LM.RATHAUS, BerlinMap.LM.OBERBAUMBRUECKE, BerlinMap.LM.CHECKPOINT,
	]
	var ok := true
	for t in types:
		var node := BerlinLandmarks.build(t)
		var has_mesh := false
		var has_col := false
		for ch in node.get_children():
			if ch is MeshInstance3D:
				has_mesh = true
			if ch is CollisionShape3D:
				has_col = true
		if not (has_mesh and has_col):
			ok = false
			_fail("Landmarke %d ohne Mesh/Collider" % t)
		node.free()
		var sil := BerlinLandmarks.build_silhouette(t)
		if sil == null or sil.get_surface_count() < 1:
			ok = false
			_fail("Silhouette %d leer" % t)
	if ok:
		print("[P7] Code-Modelle OK (9 Landmarken: Mesh + Collider + Silhouette)")


func _check_streamer_landmarks() -> void:
	# Fake-Spieler am Fernsehturm-Chunk (1,0), Streamer muss Landmarke bauen.
	var fake := Node3D.new()
	fake.add_to_group("player")
	fake.position = Vector3(40, 0, -20)
	add_child(fake)
	var streamer := WorldStreamer.new()
	add_child(streamer)
	streamer.force_update()
	var coord := Vector2i(1, 0)
	var found := false
	if streamer._chunks.has(coord):
		var node: Node3D = streamer._chunks[coord]["node"]
		for ch in node.get_children():
			if ch.name == "Landmark":
				found = true
	if found:
		print("[P7] Landmarken-Streaming OK (Fernsehturm im Chunk instanziiert)")
	else:
		_fail("Landmarke nicht im Chunk gespawnt")
	# Aufräumen, damit nur der echte Spieler in der Gruppe bleibt.
	streamer.free()
	fake.free()


func _check_save_load() -> void:
	var player := get_tree().get_first_node_in_group("player") as PlayerController
	if player == null:
		_fail("Kein Spieler für Save/Load")
		return
	player.global_position = Vector3(100, 0, 400)
	player.health = 55.0
	Game.components = {"scrap_metal": 7}
	Game.wanted_heat = 40.0
	Game.save_game()
	# Zustand verfälschen …
	player.global_position = Vector3.ZERO
	player.health = 100.0
	Game.components = {}
	Game.wanted_heat = 0.0
	# … und laden -> muss exakt restauriert werden.
	if not Game.load_game():
		_fail("Load_game lieferte false")
		return
	var ok := true
	if player.global_position.distance_to(Vector3(100, 0, 400)) > 0.01:
		ok = false
		_fail("Position nicht restauriert")
	if absf(player.health - 55.0) > 0.01:
		ok = false
		_fail("HP nicht restauriert")
	if int(Game.components.get("scrap_metal", 0)) != 7:
		ok = false
		_fail("Inventar nicht restauriert")
	if absf(Game.wanted_heat - 40.0) > 0.01:
		ok = false
		_fail("Wanted nicht restauriert")
	if ok:
		print("[P7] Persistenz OK (Save/Load: Position/HP/Inventar/Wanted)")


func _finish() -> void:
	# Test-Spielstand entfernen, damit er nicht ins echte Spiel lädt.
	if FileAccess.file_exists(Game.SAVE_PATH):
		DirAccess.remove_absolute(Game.SAVE_PATH)
	if _failures.is_empty():
		print("[P7] PASS — Alle Phase-7-Checks grün (Feste Karte, Landmarken, Streaming, Persistenz)")
		get_tree().quit(0)
	else:
		print("[P7] FAIL — %d Fehler: %s" % [_failures.size(), "; ".join(_failures)])
		get_tree().quit(1)
