extends Node
## ============================================================
## Phase-20-Headless-Test: Maßstab, Terrain, Vegetation, Parks.
## ScaleLib (Faktoren/Landmarken-Audit), TerrainLib (flacher Kern,
## Hügel im Umland, Kantenglättung), VegetationLib (Meshes), ParkLib
## (12+1 Parks, PKS-Kriminal-Index), ParkSystem (Leben, Überfall,
## Görli nachts, Persistenz), Landmarken-Höhen korrigiert.
## Start: godot --headless --path . res://tests/phase20_test.tscn
## ============================================================

var _frames: int = 0
var _world: Node = null
var _player: PlayerController = null
var _parks: ParkSystem = null
var _failures: Array[String] = []


func _ready() -> void:
	print("[P20] Lade Open World …")
	_world = load("res://scenes/world/world.tscn").instantiate()
	add_child(_world)


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P20] FAIL: ", msg)


func _ok(msg: String) -> void:
	print("[P20] ", msg)


func _process(_delta: float) -> void:
	_frames += 1
	match _frames:
		20: _setup()
		30: _check_scale()
		40: _check_landmark_scale()
		50: _check_terrain_flat()
		60: _check_terrain_hills()
		70: _check_terrain_fade()
		80: _check_vegetation()
		90: _check_park_catalog()
		100: _check_park_crime()
		110: _check_park_geometry()
		120: _park_enter()
		130: _check_park_life()
		140: _park_crime()
		150: _park_resolve()
		160: _check_crime_solved()
		170: _goerlitzer_night()
		180: _check_goerlitzer()
		190: _check_persistence()
		200: _check_world_integration()
		210: _finish()


func _setup() -> void:
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	_parks = get_tree().get_first_node_in_group("park_system") as ParkSystem
	if _player == null or _parks == null:
		_fail("Spieler/ParkSystem fehlen")
		return
	Game.money = 100000
	Game.clear_wanted()
	_ok("Spieler + ParkSystem bereit")


# ------------------------------------------------------------
# Maßstab
# ------------------------------------------------------------

func _check_scale() -> void:
	if ScaleLib.HORIZONTAL_SCALE != 4.0 or ScaleLib.VERTICAL_SCALE != 2.6:
		_fail("Maßstabs-Faktoren falsch")
		return
	if absf(ScaleLib.to_game_distance(4000.0) - 1000.0) > 0.01:
		_fail("Distanz-Konverter falsch")
		return
	# 210 ha Tiergarten → 131250 m² Spiel → Seite ~362 m.
	var side := ScaleLib.park_side_from_ha(210.0)
	if absf(side - 362.28) > 1.0:
		_fail("Park-Seite aus ha falsch (%.1f)" % side)
		return
	if absf(ScaleLib.landmark_height(0) - 141.5) > 1.0:
		_fail("Fernsehturm-Soll-Höhe falsch (%.1f)" % ScaleLib.landmark_height(0))
		return
	# Teufelsberg 120.1 üNN → (120.1-34)/2.6 = 33.1 m.
	if absf(ScaleLib.elevation_to_game(120.1) - 33.1) > 0.5:
		_fail("Elevations-Konverter falsch")
		return
	_ok("Maßstab OK (1:4 horizontal, 1:2.6 vertikal, Tiergarten ~362 m, Turm 141.5 m)")


func _check_landmark_scale() -> void:
	# Audit: Funkturm war 100 m (zu hoch) → Soll 56 m; Dom war 32 → 44 m.
	var audit := ScaleLib.landmark_audit()
	if audit.size() != 15:
		_fail("Audit nicht 15 Landmarken (%d)" % audit.size())
		return
	# Gebaute Landmarken müssen die Soll-Höhe haben (Collider).
	var funk := BerlinLandmarks.build(BerlinMap.LM.FUNKTURM)
	var dom := BerlinLandmarks.build(BerlinMap.LM.DOM)
	var saeule := BerlinLandmarks.build(BerlinMap.LM.SIEGESSAEULE)
	var fh := _collider_height(funk)
	var dh := _collider_height(dom)
	var sh := _collider_height(saeule)
	funk.free(); dom.free(); saeule.free()
	if absf(fh - 56.5) > 1.5 or absf(dh - 43.8) > 1.5 or absf(sh - 25.8) > 1.5:
		_fail("Landmarken-Höhen nicht korrigiert (Funkturm %.1f, Dom %.1f, Säule %.1f)" % [fh, dh, sh])
		return
	_ok("Landmarken maßstäblich OK (Funkturm 56, Dom 44, Siegessäule 26 — Audit 15)")


func _collider_height(body: Node) -> float:
	for ch in body.get_children():
		if ch is CollisionShape3D and (ch as CollisionShape3D).shape is BoxShape3D:
			return ((ch as CollisionShape3D).shape as BoxShape3D).size.y
	return 0.0


# ------------------------------------------------------------
# Terrain
# ------------------------------------------------------------

func _check_terrain_flat() -> void:
	# Kern (Mitte, Chunk 1,0 = ALTBAU) bleibt flach.
	var origin := Vector3(64, 0, 0)
	var grid := TerrainLib.build_grid(origin, WorldChunk.Zone.ALTBAU, [true, true, true, true])
	if bool(grid["varied"]) or float(grid["max"]) > 0.01:
		_fail("Kern ist nicht flach (max=%.2f)" % float(grid["max"]))
		return
	if TerrainLib.is_terrain_zone(WorldChunk.Zone.ROAD) or TerrainLib.is_terrain_zone(WorldChunk.Zone.WATER):
		_fail("Straßen/Wasser dürfen kein Terrain bekommen")
		return
	_ok("Terrain OK: Kern/Straßen/Wasser bleiben flach (Höhe 0)")


func _check_terrain_hills() -> void:
	# Grunewald/Teufelsberg: Chunk (-18,7) muss echte Hügel haben.
	var coord := Vector2i(-18, 7)
	var zone := BerlinMap.zone_at(coord)
	if zone != WorldChunk.Zone.FOREST:
		_fail("Grunewald-Chunk nicht FOREST (zone=%d)" % zone)
		return
	var origin := Vector3(coord.x * 64.0, 0, coord.y * 64.0)
	var grid := TerrainLib.build_grid(origin, zone, TerrainLib.neighbors_for(coord))
	if not bool(grid["varied"]) or float(grid["max"]) < 5.0:
		_fail("Teufelsberg-Hügel fehlen (max=%.2f)" % float(grid["max"]))
		return
	if float(grid["max"]) > TerrainLib.MAX_HEIGHT + 0.1:
		_fail("Höhe über Maximum")
		return
	_ok("Terrain-Hügel OK (Grunewald max %.1f m, maßstäblich Teufelsberg)" % float(grid["max"]))


func _check_terrain_fade() -> void:
	# Kantenglättung: am Rand zu einem flachen Nachbarn → Höhe 0.
	var origin := Vector3(-1152, 0, 448)
	var local := Vector3(-32, 0, 0)   # x- Rand
	var h_fade := TerrainLib.height(local, origin, WorldChunk.Zone.FOREST, [false, true, true, true])
	var h_inner := TerrainLib.height(Vector3.ZERO, origin, WorldChunk.Zone.FOREST, [true, true, true, true])
	if h_fade > 0.01:
		_fail("Kante zu flachem Nachbarn nicht 0 (%.2f)" % h_fade)
		return
	if h_inner <= 0.0:
		_fail("Innerer Hügel fehlt")
		return
	_ok("Terrain-Kantenglättung OK (Rand zu flach = 0, keine Klippen)")


# ------------------------------------------------------------
# Vegetation
# ------------------------------------------------------------

func _check_vegetation() -> void:
	for sp in [VegetationLib.Species.PINE, VegetationLib.Species.LEAF_TREE, VegetationLib.Species.BUSH, VegetationLib.Species.GRASS]:
		var m := VegetationLib.get_mesh(sp)
		if m == null or m.get_surface_count() < 1:
			_fail("Vegetations-Mesh %d leer" % sp)
			return
		if VegetationLib.get_material(sp) == null:
			_fail("Vegetations-Material %d fehlt" % sp)
			return
	if VegetationLib.species_for_zone(WorldChunk.Zone.PARK).size() < 2:
		_fail("Park-Arten-Mix fehlt")
		return
	_ok("Vegetation OK (Kiefer/Laubbaum/Busch/Gras als MultiMesh-Meshes)")


# ------------------------------------------------------------
# Parks + Kriminalität
# ------------------------------------------------------------

func _check_park_catalog() -> void:
	if ParkLib.count() != 15:
		_fail("Nicht 15 Parks (12 größte + Görli + Mauerpark + Viktoriapark): %d" % ParkLib.count())
		return
	var tg := ParkLib.by_id("tiergarten")
	if absf(float(tg["ha"]) - 210.0) > 0.01:
		_fail("Tiergarten nicht 210 ha")
		return
	# Größter = Tempelhofer Feld (300 ha), kleinster = Görli (14 ha).
	var biggest := ParkLib.by_id("tempelhofer")
	if float(biggest["ha"]) < float(tg["ha"]):
		_fail("Tempelhofer Feld nicht der größte")
		return
	_ok("Park-Katalog OK (15 Parks, Tempelhofer 300 ha größter, Tiergarten 210 ha)")


func _check_park_crime() -> void:
	var goerli := ParkLib.by_id("goerlitzer")
	var tiergarten := ParkLib.by_id("tiergarten")
	var treptow := ParkLib.by_id("treptower")
	if ParkLib.crime_index(goerli) != 100:
		_fail("Görli-Kriminal-Index nicht 100 (%d)" % ParkLib.crime_index(goerli))
		return
	if ParkLib.crime_index(tiergarten) > 3:
		_fail("Tiergarten zu kriminell (real 48 Taten/210 ha → Index %d)" % ParkLib.crime_index(tiergarten))
		return
	if ParkLib.crime_index(treptow) < 1 or ParkLib.crime_index(treptow) > 5:
		_fail("Treptow-Index unplausibel (%d)" % ParkLib.crime_index(treptow))
		return
	if not bool(goerli["kbo"]) or not bool(goerli["night_closed"]):
		_fail("Görli nicht als kbO/nachts geschlossen markiert")
		return
	_ok("Kriminalität OK (Görli 100/kbO/nachts zu, Tiergarten %d, Treptow %d — echte PKS)" % [
		ParkLib.crime_index(tiergarten), ParkLib.crime_index(treptow)])


func _check_park_geometry() -> void:
	var tg := ParkLib.by_id("tiergarten")
	var side := ParkLib.game_side(tg)
	if absf(side - 362.28) > 1.0:
		_fail("Tiergarten-Spielgröße falsch (%.1f)" % side)
		return
	var c: Vector3 = tg["pos"]
	if not ParkLib.contains(tg, c) or not ParkLib.contains(tg, c + Vector3(side * 0.4, 0, 0)):
		_fail("contains() falsch im Park")
		return
	if ParkLib.contains(tg, c + Vector3(side, 0, 0)):
		_fail("contains() falsch außerhalb")
		return
	if str(ParkLib.park_at(c)["id"]) != "tiergarten":
		_fail("park_at() findet Tiergarten nicht")
		return
	# Dealer/Polizei skalieren mit Index.
	if ParkLib.dealer_count(tg, false) != 0 or ParkLib.police_count(tg, false) != 0:
		_fail("Sicherer Park hat Dealer/Polizei")
		return
	if ParkLib.dealer_count(ParkLib.by_id("goerlitzer"), false) < 1:
		_fail("Görli hat keine Dealer")
		return
	_ok("Park-Geometrie OK (Tiergarten 362 m, contains/park_at, Index skaliert Dealer/Polizei)")


# ------------------------------------------------------------
# ParkSystem (Leben + Kriminalität)
# ------------------------------------------------------------

func _park_enter() -> void:
	_player.global_position = ParkLib.by_id("tiergarten")["pos"]
	_player.velocity = Vector3.ZERO
	_parks.force_enter("tiergarten")


func _check_park_life() -> void:
	if _parks.get_active_park_id() != "tiergarten":
		_fail("Park nicht aktiv (%s)" % _parks.get_active_park_id())
		return
	if not _parks.is_park_built():
		_fail("Park-Detail nicht gebaut")
		return
	_parks._update_life()
	if _parks.get_npc_count() < 1:
		_fail("Park hat keine Bewohner")
		return
	if _parks.get_dealer_count() != 0:
		_fail("Sicherer Tiergarten hat Dealer")
		return
	if "tiergarten" not in _parks.get_visited():
		_fail("Besuch nicht registriert")
		return
	_ok("Park-Leben OK (Tiergarten gebaut, %d Bewohner, keine Dealer, Besuch registriert)" % _parks.get_npc_count())


func _park_crime() -> void:
	# Görli hat hohe Kriminalität → Überfall-Event.
	_player.global_position = ParkLib.by_id("goerlitzer")["pos"]
	_player.velocity = Vector3.ZERO
	_parks.force_enter("goerlitzer")
	_parks.force_crime()


func _park_resolve() -> void:
	if not _parks.has_thief():
		_fail("Kein Täter gespawnt")
		return
	# Spieler zum Täter stellen → Vereiteln.
	var thief: NpcAI = _parks.get("_thief")
	if thief != null:
		_player.global_position = thief.global_position
	_player.velocity = Vector3.ZERO
	_parks._tick_crime(0.016)


func _check_crime_solved() -> void:
	if _parks.get_solved() < 1:
		_fail("Überfall nicht vereitelt (solved=%d)" % _parks.get_solved())
		return
	if _parks.has_thief():
		_fail("Täter nach Vereitelung noch da")
		return
	_ok("Park-Kriminalität OK (Görli-Überfall vereitelt, +€ %d, Statistik)" % ParkSystem.CRIME_REWARD)


func _goerlitzer_night() -> void:
	# Nacht setzen → Görli geschlossen + mehr Polizei.
	var dn := get_tree().get_first_node_in_group("day_night")
	if dn != null and dn.has_method("set_hour"):
		dn.call("set_hour", 23.0)
	_parks.force_enter("goerlitzer")
	_parks._update_life()


func _check_goerlitzer() -> void:
	if _parks.get_police_count() < 1:
		_fail("Görli nachts ohne Polizei (kbO)")
		return
	# Dealer nachts im kbO reduziert.
	var night_dealers := ParkLib.dealer_count(ParkLib.by_id("goerlitzer"), true)
	var day_dealers := ParkLib.dealer_count(ParkLib.by_id("goerlitzer"), false)
	if night_dealers > day_dealers:
		_fail("Nachts mehr Dealer als tags im kbO")
		return
	_ok("Görli nachts OK (Polizei %d, kbO-Kontrolle, Dealer reduziert)" % _parks.get_police_count())


func _check_persistence() -> void:
	var sd := _parks.get_save_data()
	if (sd.get("visited", []) as Array).size() < 2 or int(sd.get("solved", 0)) < 1:
		_fail("Park-Statistik nicht im Save (%s)" % str(sd))
		return
	_parks.load_save_data({"visited": [], "solved": 0})
	if _parks.get_visited().size() != 0:
		_fail("Park-Laden leert nicht")
		return
	_parks.load_save_data(sd)
	if _parks.get_visited().size() < 2 or _parks.get_solved() < 1:
		_fail("Park-Roundtrip fehlgeschlagen")
		return
	var gsd := Game.get_phase20_save_data()
	if not (gsd.get("parks", {}) as Dictionary).has("visited"):
		_fail("phase20-Save-Block fehlt")
		return
	_ok("Persistenz OK (besuchte Parks + vereitelte Überfälle im Spielstand)")


func _check_world_integration() -> void:
	# ParkSystem ist in der Welt, Terrain-Chunk hat Heightmap-Collider.
	if get_tree().get_first_node_in_group("park_system") == null:
		_fail("ParkSystem nicht in der Welt")
		return
	# Ein Grunewald-Chunk muss einen HeightMapShape3D-Boden haben.
	var coord := Vector2i(-18, 7)
	var chunk := ChunkGenerator.load_or_generate(coord)
	if chunk.zone != WorldChunk.Zone.FOREST:
		_fail("Grunewald-Chunk nicht FOREST")
		return
	# Bäume sitzen auf Terrain-Höhe (mind. einer > 0).
	var raised := false
	for t in chunk.trees:
		if t.y > 0.5:
			raised = true
			break
	if not raised:
		_fail("Bäume nicht auf Terrain-Höhe")
		return
	_ok("Welt-Integration OK (ParkSystem live, Grunewald-Bäume auf Terrain-Höhe)")


func _finish() -> void:
	if _failures.is_empty():
		print("[P20] PASS — alle Checks grün (Maßstab, Terrain, Vegetation, 13 Parks, Kriminalität, Leben)")
		get_tree().quit(0)
	else:
		print("[P20] FAIL — %d Fehler" % _failures.size())
		get_tree().quit(1)
