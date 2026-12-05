extends Node
## ============================================================
## Phase-4-Headless-Test: Chunk-Daten/Binär-Cache, Zonen-Vielfalt,
## 4-Stufen-LOD-Streaming, On-Demand-Innenräume, Unloading.
## Start: godot --headless --path . res://tests/phase4_test.tscn
## ============================================================

var _frames: int = 0
var _failures: Array[String] = []
var _streamer: WorldStreamer = null
var _player: Node3D = null


func _ready() -> void:
	print("[P4] Phase-4-Tests …")


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P4] FAIL: ", msg)


func _process(_delta: float) -> void:
	_frames += 1
	match _frames:
		20: _check_data()
		30: _check_streaming_lod()
		40: _check_interior_spawn()
		50: _check_interior_free_and_unload()
		60: _finish()


func _check_data() -> void:
	# Determinismus: gleicher Chunk = identische Binärdaten.
	var a := ChunkGenerator.generate(Vector2i(3, 2))
	var b := ChunkGenerator.generate(Vector2i(3, 2))
	if a.to_binary() == b.to_binary():
		print("[P4] Chunk-Determinismus OK")
	else:
		_fail("Chunks nicht deterministisch")
	# Binär-Roundtrip.
	var c := WorldChunk.from_binary(a.to_binary())
	if c.coord == a.coord and c.zone == a.zone and c.building_count() == a.building_count() and c.tree_count() == a.tree_count() and c.prop_count() == a.prop_count():
		print("[P4] Binär-Roundtrip OK (%d Gebäude, %d Bäume)" % [c.building_count(), c.tree_count()])
	else:
		_fail("Binär-Roundtrip verliert Daten")
	# Zonen-Vielfalt über ein Raster (deckt die feste Berlin-Karte ab).
	var zones: Dictionary = {}
	for x in range(-20, 21):
		for y in range(-20, 21):
			zones[int(ChunkGenerator.zone_at(Vector2i(x, y)))] = true
	if zones.size() >= 4:
		print("[P4] Zonen-Vielfalt OK (%d verschiedene Zonen)" % zones.size())
	else:
		_fail("Zu wenige Zonen (%d)" % zones.size())
	# Platten-Cache.
	var cached := ChunkGenerator.load_or_generate(Vector2i(7, 7))
	if FileAccess.file_exists("user://chunks/7_7.bin") and cached.coord == Vector2i(7, 7):
		print("[P4] Binär-Platten-Cache OK")
	else:
		_fail("Chunk-Cache nicht geschrieben")


func _check_streaming_lod() -> void:
	# Leichter Test-Aufbau: Fake-Spieler + Streamer (ohne volle Safehouse-Szene).
	_player = Node3D.new()
	_player.add_to_group("player")
	_player.position = Vector3.ZERO
	add_child(_player)
	_streamer = WorldStreamer.new()
	add_child(_streamer)
	_streamer.force_update()
	# LOD-Schwellen prüfen (Chunk-Zentren: 0, 64, 128, 256, 576, 640 m).
	var checks := [
		[Vector2i(0, 0), 0], [Vector2i(1, 0), 0], [Vector2i(2, 0), 1],
		[Vector2i(4, 0), 2], [Vector2i(9, 0), 2], [Vector2i(10, 0), 3],
	]
	var ok := true
	for chk in checks:
		var got := _streamer.get_chunk_lod(chk[0])
		if got != chk[1]:
			ok = false
			_fail("LOD falsch bei %s: erwartet %d, got %d" % [str(chk[0]), chk[1], got])
	if ok:
		print("[P4] 4-Stufen-LOD OK (0/1/2/entladen bei 0/128/256/640 m), aktiv=%d" % _streamer.get_active_count())
	# LOD1 muss ein gemergtes Gebäude-Mesh haben (1 Draw Call/Chunk).
	# Dynamisch: irgendein LOD1-Chunk mit Gebäuden aus der festen Berlin-Karte.
	var found_merged := false
	for coord in _streamer._chunks:
		var entry: Dictionary = _streamer._chunks[coord]
		if entry["lod"] != 1 or entry["data"].building_count() == 0:
			continue
		var node: Node3D = entry["node"]
		for child in node.get_children():
			if child is MeshInstance3D and (child as MeshInstance3D).mesh is ArrayMesh:
				found_merged = true
	if found_merged:
		print("[P4] LOD1 Merged-Static OK")
	else:
		_fail("LOD1 hat kein gemergtes Mesh")


func _check_interior_spawn() -> void:
	if _streamer == null:
		return
	# Spieler nach Mitte (Altbau) teleportieren, passende Tür dynamisch suchen.
	_player.position = Vector3(-60, 0, 40)
	_streamer.force_update()
	var door_pos := Vector3.ZERO
	var found := false
	for coord in _streamer._chunks:
		var entry: Dictionary = _streamer._chunks[coord]
		if entry["lod"] != 0:
			continue
		var doors: Array = entry["doors"]
		if not doors.is_empty():
			door_pos = doors[0]["pos"]
			found = true
			break
	if not found:
		_fail("Kein LOD0-Chunk mit Türen gefunden")
		return
	# Spieler direkt vor die Tür stellen -> Innenraum muss spawnen.
	_player.position = door_pos
	_streamer.force_update()
	if _streamer.get_interior_count() >= 1:
		print("[P4] On-Demand-Innenraum OK (bei Tür-Nähe instanziiert)")
	else:
		_fail("Innenraum nicht bei Tür-Nähe gespawnt")


func _check_interior_free_and_unload() -> void:
	if _streamer == null:
		return
	var before := _streamer.get_active_count()
	# Spieler weit weg (>600 m) teleportieren -> Innenräume frei + Chunks entladen.
	_player.position = Vector3(64 + 700, 0, 128 + 700)
	_streamer.force_update()
	if _streamer.get_interior_count() == 0:
		print("[P4] Innenraum beim Verlassen freigegeben OK")
	else:
		_fail("Innenraum nicht freigegeben")
	# Der alte Stadt-Chunk (1,2) muss jetzt entladen sein (LOD3, ~990 m).
	if _streamer.get_chunk_lod(Vector2i(1, 2)) == 3:
		print("[P4] Chunk-Unloading OK (aktiv %d -> %d)" % [before, _streamer.get_active_count()])
	else:
		_fail("Alter Chunk nicht entladen")


func _finish() -> void:
	if _failures.is_empty():
		print("[P4] PASS — Alle Phase-4-Checks grün (Daten, Binär-Cache, Zonen, 4-LOD-Streaming, Innenräume)")
		get_tree().quit(0)
	else:
		print("[P4] FAIL — %d Fehler: %s" % [_failures.size(), "; ".join(_failures)])
		get_tree().quit(1)
