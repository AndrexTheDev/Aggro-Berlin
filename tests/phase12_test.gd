extends Node
## ============================================================
## Phase-12-Headless-Test: Berlin-Detail + Kiez-Mod-Zerstörung.
## Ortsteile/benannte Straßen, Fassaden-Details, Straßenmöbel,
## 6 neue Wahrzeichen; Lazy Fracture, Zellen-Schnitt, Stützlogik,
## Einsturz, Trümmer-Physik/Budget, Crush-Schaden, Persistenz.
## Start: godot --headless --path . res://tests/phase12_test.tscn
## ============================================================

var _frames: int = 0
var _world: Node = null
var _player: PlayerController = null
var _sys: DestructionSystem = null
var _failures: Array[String] = []


func _ready() -> void:
	print("[P12] Lade Safehouse-Szene …")
	_world = load("res://scenes/world/safehouse.tscn").instantiate()
	add_child(_world)


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P12] FAIL: ", msg)


func _process(_delta: float) -> void:
	_frames += 1
	match _frames:
		20: _setup()
		30: _check_berlin_data()
		40: _check_landmarks()
		50: _check_facade_and_props()
		60: _check_lazy_fracture()
		70: _check_carve_and_support()
		80: _check_debris_budget()
		90: _check_collapse_and_crush()
		100: _check_persistence()
		103: _spawn_hitscan_target()
		106: _check_integration_paths()
		118: _finish()


func _setup() -> void:
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	_sys = get_node("/root/Destruction")
	if _player == null or _sys == null:
		_fail("Spieler oder Destruction-Autoload fehlt")
		return
	print("[P12] Autoload Destruction OK")


# ------------------------------------------------------------
# 1) Berlin-Detaildaten
# ------------------------------------------------------------

func _check_berlin_data() -> void:
	var total := BerlinMap.all_districts().size()
	if total >= 65 and BerlinDetail.ORTSTEILE.size() >= 45:
		print("[P12] Ortsteile OK (%d Gebiete = 20 Bezirke + %d Ortsteile)" % [total, BerlinDetail.ORTSTEILE.size()])
	else:
		_fail("Zu wenige Gebiete: %d" % total)
	# Kernbezirke behalten Vorrang (erste Übereinstimmung gewinnt).
	var mitte_ok := BerlinMap.district_name(Vector3(0, 0, 380)) == "Kreuzberg"
	var ortsteil := BerlinMap.district_name(Vector3(-700, 0, -800))
	if mitte_ok and ortsteil == "Tegel":
		print("[P12] Bezirks-Vorrang OK (Kreuzberg bleibt, Tegel neu)")
	else:
		_fail("Namensauflösung falsch: %s" % ortsteil)
	if BerlinDetail.STREETS.size() >= 20 and BerlinMap.MAP_VERSION >= 10:
		print("[P12] Hauptstraßen OK (%d benannt, MAP_VERSION %d)" % [BerlinDetail.STREETS.size(), BerlinMap.MAP_VERSION])
	else:
		_fail("Straßen/Version falsch")
	# Ein Punkt auf dem Ku'damm muss ROAD sein und den Namen liefern.
	var kudamm := Vector2(-660, 190)
	var info := BerlinDetail.nearest_street(kudamm)
	# zone_at sampelt den Chunk-URSPRUNG -> gezielt einen Chunk suchen,
	# dessen Ursprung auf einer benannten Straße liegt.
	var arterial_coord := Vector2i.ZERO
	var found := false
	for cx in range(-20, 21):
		for cy in range(-20, 21):
			var o := Vector2(float(cx) * 64.0, float(cy) * 64.0)
			if BerlinDetail.on_arterial(o):
				arterial_coord = Vector2i(cx, cy)
				found = true
				break
		if found:
			break
	if str(info["name"]) == "Kurfürstendamm" and BerlinDetail.on_arterial(kudamm) \
			and found and BerlinMap.zone_at(arterial_coord) == WorldChunk.Zone.ROAD:
		print("[P12] Benannte Fahrbahn OK (Ku'damm erkannt, Chunk %s = ROAD)" % str(arterial_coord))
	else:
		_fail("Benannte Straße nicht als ROAD erkannt: %s" % str(info))
	# Ortsteile dürfen die Namensauflösung der Kernbezirke NICHT ändern.
	# (Kernbezirke überlappen sich historisch — erster Treffer gewinnt.)
	for d in BerlinMap.DISTRICTS:
		var p := Vector3(d[0], 0, d[1])
		var base_name := ""
		for b in BerlinMap.DISTRICTS:
			if absf(p.x - b[0]) <= b[2] and absf(p.z - b[1]) <= b[3]:
				base_name = str(b[5])
				break
		if BerlinMap.district_name(p) != base_name:
			_fail("Ortsteil überschreibt Kernbezirk bei %s" % str(d[5]))
			return


func _check_landmarks() -> void:
	if BerlinMap.LANDMARKS.size() != 15:
		_fail("Landmarken nicht 15: %d" % BerlinMap.LANDMARKS.size())
		return
	var new_types := [BerlinMap.LM.OLYMPIASTADION, BerlinMap.LM.EASTSIDE_GALLERY,
		BerlinMap.LM.POTSDAMER_PLATZ, BerlinMap.LM.TEMPELHOFER_FELD,
		BerlinMap.LM.SCHLOSS_CHARLOTTENBURG, BerlinMap.LM.BIERPINSEL]
	for t in new_types:
		var lm := BerlinLandmarks.build(int(t))
		add_child(lm)
		var meshes := lm.find_children("*", "MeshInstance3D", true, false).size()
		var sil := BerlinLandmarks.build_silhouette(int(t))
		if meshes < 1 or meshes > 4 or sil == null:
			_fail("Landmarke %d falsch (Meshes %d)" % [int(t), meshes])
			lm.queue_free()
			return
		lm.queue_free()
	print("[P12] 6 neue Wahrzeichen OK (je 1-4 Meshes + Silhouette)")
	# Keine POI/Landmarken-Überlappung (>= 40 m) und POIs >= 25 m Abstand.
	for p in BerlinPOI.CATALOG:
		var pos: Vector3 = p["pos"]
		for lm in BerlinMap.LANDMARKS:
			if pos.distance_to(Vector3(lm[0], 0, lm[1])) < 40.0:
				_fail("POI %s überlappt Landmarke %s" % [str(p["id"]), str(lm[4])])
				return
		for q in BerlinPOI.CATALOG:
			if str(q["id"]) != str(p["id"]) and pos.distance_to(q["pos"]) < 25.0:
				_fail("POIs zu nah: %s / %s" % [str(p["id"]), str(q["id"])])
				return
	print("[P12] Ortsdichte OK (%d POIs, keine Überlappung)" % BerlinPOI.CATALOG.size())


func _check_facade_and_props() -> void:
	var size := Vector3(12, 15, 10)
	var alts := BerlinFacade.build_details(size, 0, 4242)
	var platte := BerlinFacade.build_details(Vector3(22, 24, 18), 1, 77)
	if alts.size() >= 3 and platte.size() >= 3:
		print("[P12] Fassaden-Details OK (Altbau %d, Platte %d Detail-Meshes)" % [alts.size(), platte.size()])
	else:
		_fail("Zu wenige Fassaden-Details")
	for det in alts:
		if det["mesh"] == null or MatLib.get_mat(str(det["mat"])) == null:
			_fail("Fassaden-Detail ohne Mesh/Material")
			return
	# Dachformen unterscheiden sich (Altbau Sattel/Mansard vs. Platte flach).
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	if BerlinDetail.roof_for(1, rng) == BerlinDetail.Roof.FLAT and BerlinDetail.roof_for(0, rng) != BerlinDetail.Roof.FLAT:
		print("[P12] Dachformen OK (Platte flach, Altbau geneigt)")
	else:
		_fail("Dachform-Taxonomie falsch")
	# Straßenmöbel: alle 12 Typen bauen, Mesh-Budget 1 pro Stück.
	for t in 12:
		var prop := BerlinProps.build(t, "test_prop_%d" % t)
		add_child(prop)
		var d := prop as Destructible
		var meshes := prop.find_children("*", "MeshInstance3D", true, false).size()
		if d == null or meshes != 1:
			_fail("Möbel %s falsch (Meshes %d)" % [BerlinDetail.prop_name(t), meshes])
			prop.queue_free()
			return
		prop.queue_free()
	print("[P12] Straßenmöbel OK (12 Typen, je 1 Mesh)")


# ------------------------------------------------------------
# 2) Kiez-Mod: Lazy Fracture, Schnitt, Stützlogik
# ------------------------------------------------------------

var _wall: Destructible = null
var _house: Destructible = null
var _collapse_seen: bool = false
var _hitscan_target: Destructible = null


func _check_lazy_fracture() -> void:
	_wall = Destructible.new()
	add_child(_wall)
	_wall.setup_box(Vector3(10, 6, 0.6), "concrete", "test_mauer")
	_wall.position = Vector3(40, 0, 40)
	var before_cols := _wall.get_collider_count()
	if _wall.is_fractured() or before_cols != 1:
		_fail("Lazy Fracture verletzt: vor Schaden schon %d Collider" % before_cols)
		return
	print("[P12] Lazy Fracture OK (unbeschädigt 1 Mesh / 1 Collider)")
	# Regression: CollisionShape3D MUSS direktes Kind des Body sein.
	# Unter einem Zwischen-Node3D registriert Godot 4.7.2 die Shape
	# nicht am Body -> keine Kollision (still, ohne Fehlermeldung).
	for c in _wall.find_children("*", "CollisionShape3D", true, false):
		if (c as Node).get_parent() != _wall:
			_fail("Collider hängt unter Zwischenknoten -> keine Kollision")
			return
	print("[P12] Collider-Hierarchie OK (direkte Kinder des Body)")
	# Erst der Treffer unterteilt in Zellen.
	var hit_point := _wall.global_position + Vector3(0, 3.0, 0)
	var killed := _wall.hit(hit_point, 40.0)
	_wall.rebuild()
	if killed > 0 and _wall.is_fractured() and _wall.get_cell_count() > 1:
		print("[P12] Zellen-Schnitt OK (%d Zellen, %d weg, %d Collider-Läufe)" % [
			_wall.get_cell_count(), _wall.get_dead_count(), _wall.get_collider_count()])
	else:
		_fail("Treffer hat keine Zellen entfernt")
	# Collider müssen Läufe sein, nicht eine Shape pro Zelle.
	if _wall.get_collider_count() < _wall.get_cell_count():
		print("[P12] Collider-Läufe OK (weniger Boxen als Zellen)")
	else:
		_fail("Collider nicht zusammengefasst")
	# Ein Haus mit Türöffnung bleibt begehbar.
	_house = Destructible.new()
	add_child(_house)
	_house.setup_shell(Vector3(12, 15, 10), "facade_alt", "test_haus")
	_house.position = Vector3(70, 0, 70)
	for det in BerlinFacade.build_details(Vector3(12, 15, 10), 0, 99):
		_house.add_decoration(det["mesh"], det["mat"], det["anchor"])
	if _house.get_collider_count() >= 5 and _house.get_decoration_count() >= 3:
		print("[P12] Zerstörbares Haus OK (%d Collider, %d Details)" % [
			_house.get_collider_count(), _house.get_decoration_count()])
	else:
		_fail("Haus-Setup falsch")


func _check_carve_and_support() -> void:
	# Explosion mittig in die Mauer: Loch + Trümmer.
	var before_debris := _sys.get_active_debris()
	var center := _wall.global_position + Vector3(0, 3.0, 0)
	var killed := _sys.carve(center, 3.0, 1.5)
	_wall.rebuild()
	if killed > 0 and _sys.get_active_debris() > before_debris:
		print("[P12] Explosions-Schnitt OK (%d Zellen, Trümmer erzeugt)" % killed)
	else:
		_fail("Explosion schneidet nicht")
	# Stützlogik: unterste Reihe wegschießen -> obere Zellen fallen.
	var wall2 := Destructible.new()
	add_child(wall2)
	wall2.setup_box(Vector3(4, 9, 0.6), "concrete", "test_stuetze")
	wall2.position = Vector3(100, 0, 40)
	var dead_before := wall2.get_dead_count()
	# Basis auf voller Breite entfernen.
	wall2.carve(wall2.global_position + Vector3(0, 0.6, 0), 2.6, 2.0)
	wall2.rebuild()
	var fallen := wall2.get_dead_count() - dead_before
	if fallen >= 3:
		print("[P12] Stützlogik OK (%d Zellen gefallen/zerstört)" % fallen)
	else:
		_fail("Stützlogik greift nicht (%d)" % fallen)
	wall2.queue_free()
	# Details verschwinden mit der tragenden Zelle (Geo-Mod-Lehre).
	var vis_before := _house.get_visible_decorations()
	_house.carve(_house.global_position + Vector3(0, 1.5, -5.0), 3.2, 2.0)
	_house.rebuild()
	var vis_after := _house.get_visible_decorations()
	if vis_after < vis_before:
		print("[P12] Detail-Anker OK (%d -> %d sichtbare Details)" % [vis_before, vis_after])
	else:
		_fail("Details schweben weiter (%d/%d)" % [vis_after, vis_before])


func _check_debris_budget() -> void:
	# Weit über das Budget hinaus sprengen: Pool muss hart deckeln.
	for i in 30:
		_sys.spawn_shard(Vector3(200 + i, 4, 200), Vector3(0.8, 0.8, 0.8), "concrete")
	var active := _sys.get_active_debris()
	if active <= DestructionSystem.MAX_DEBRIS:
		print("[P12] Trümmer-Budget OK (%d/%d, Ring-Reuse)" % [active, DestructionSystem.MAX_DEBRIS])
	else:
		_fail("Trümmer-Budget gesprengt: %d" % active)
	# Trümmer sind greifbar (Layer 4 = props) und physikalisch aktiv.
	var grabbable := 0
	for child in _sys.get_tree().current_scene.get_children():
		var rb := child as RigidBody3D
		if rb != null and rb.visible and (rb.collision_layer & 4) != 0:
			grabbable += 1
	if grabbable > 0:
		print("[P12] Trümmer-Physik OK (%d greifbare Körper, Layer 4)" % grabbable)
	else:
		_fail("Trümmer nicht greifbar")
	# Rebuild-Budget: pro Frame höchstens eine Struktur.
	var queued := 0
	for i in 4:
		var d := Destructible.new()
		add_child(d)
		d.setup_box(Vector3(3, 3, 3), "concrete", "test_budget_%d" % i)
		d.hit(d.global_position + Vector3.UP, 30.0)
		queued += 1
	if DestructionSystem.REBUILD_PER_FRAME == 1:
		print("[P12] Frame-Budget OK (max %d Rebuild/Frame, %d angestellt)" % [DestructionSystem.REBUILD_PER_FRAME, queued])
	else:
		_fail("Frame-Budget falsch")


func _check_collapse_and_crush() -> void:
	var tower := Destructible.new()
	add_child(tower)
	tower.setup_box(Vector3(6, 12, 6), "facade_platte", "test_turm")
	tower.position = Vector3(140, 0, 140)
	_collapse_seen = false
	tower.structure_collapsed.connect(_on_collapsed)
	# Mehr als 55 % zerstören -> Totaleinsturz.
	for k in 6:
		tower.carve(tower.global_position + Vector3(0, 1.5 + float(k) * 2.0, 0), 3.4, 3.0)
	tower.rebuild()
	if tower.is_collapsed() and _collapse_seen and tower.get_collider_count() == 0 and tower.get_visible_decorations() == 0:
		print("[P12] Totaleinsturz OK (Signal, keine Collider, keine Details)")
	else:
		_fail("Einsturz falsch (collapsed=%s)" % str(tower.is_collapsed()))
	# Crush-Schaden: fallender Brocken trifft NPC.
	var pool := NpcPool.new()
	_world.add_child(pool)
	var npc := pool.spawn_npc(Vector3(300, 1.0, 300), false)
	if npc == null:
		_fail("Kein NPC für Crush-Test")
		return
	var hp_before := float(npc.get("health"))
	var rock := _sys.spawn_shard(npc.global_position + Vector3(0, 3, 0), Vector3(1.2, 1.2, 1.2), "concrete")
	rock.linear_velocity = Vector3(0, -12, 0)
	_sys._on_debris_hit(npc, rock)
	var hp_after := float(npc.get("health"))
	if hp_after < hp_before:
		print("[P12] Crush-Schaden OK (%.0f -> %.0f HP)" % [hp_before, hp_after])
	else:
		_fail("Trümmer machen keinen Schaden")
	tower.queue_free()


## Die zwei echten Eingangswege: Waffen-Hitscan und Fahrzeug-Rammstoß.
## Prüft den Vertrag "Collider IST die Destructible" (nicht ein Kind),
## sonst läuft die Zerstörung im Spiel still ins Leere.
## Einen Frame vor dem Ray anlegen: Godot flushed Body-Transforms erst
## im nächsten Physik-Frame, sonst trifft der Ray ins Leere.
func _spawn_hitscan_target() -> void:
	_hitscan_target = Destructible.new()
	add_child(_hitscan_target)
	_hitscan_target.setup_box(Vector3(8, 6, 0.8), "brick", "test_hitscan")
	_hitscan_target.position = Vector3(500, 60, 500)


func _check_integration_paths() -> void:
	# Mauer frei schwebend, damit kein anderes Mesh den Ray verdeckt.
	var target := _hitscan_target
	var space := get_viewport().world_3d.direct_space_state
	var q := PhysicsRayQueryParameters3D.create(
		Vector3(500, 90, 500), Vector3(500, 40, 500), 1 | 4 | 8 | 16)
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		_fail("Hitscan-Ray trifft die Mauer nicht")
		target.queue_free()
		return
	if hit["collider"] != target:
		_fail("Hitscan-Collider ist nicht die Destructible (Zerstörung wirkungslos)")
		target.queue_free()
		return
	var killed := _sys.bullet_hit(hit["collider"], hit["position"], 45.0)
	target.rebuild()
	if killed > 0 and target.is_fractured():
		print("[P12] Waffen-Pfad OK (Ray -> Destructible -> %d Zellen)" % killed)
	else:
		_fail("Waffentreffer zerstört keine Zellen")
	target.queue_free()
	# Fahrzeug: gleicher Code-Pfad wie _on_body_entered bei Tempo.
	var wall := Destructible.new()
	add_child(wall)
	wall.setup_box(Vector3(10, 6, 0.8), "concrete", "test_ramme")
	wall.position = Vector3(540, 0, 500)
	var car := SandboxVehicle.new()
	add_child(car)
	# Kontakt = Wagenmitte + 2 m vorwärts muss die Wandoberfläche
	# (z = 499.6) treffen, sonst schneidet der Radius ins Leere.
	car.position = Vector3(540, 1.0, 497.6)
	car._last_speed = 24.0
	var before := wall.get_dead_count()
	car._on_body_entered(wall)
	wall.rebuild()
	if wall.get_dead_count() > before:
		print("[P12] Rammstoß-Pfad OK (%d Zellen bei 24 m/s)" % (wall.get_dead_count() - before))
	else:
		_fail("Rammstoß zerstört nichts")
	# Langsames Rollen darf nichts zerstören (kein Loch beim Parken).
	var slow := Destructible.new()
	add_child(slow)
	slow.setup_box(Vector3(10, 6, 0.8), "concrete", "test_parken")
	slow.position = Vector3(580, 0, 500)
	car.position = Vector3(580, 1.0, 497.6)
	car._panel_cooldown = 0.0   # sonst greift nur das Cooldown-Gate
	car._last_speed = 0.4
	car._on_body_entered(slow)
	slow.rebuild()
	if slow.get_dead_count() == 0:
		print("[P12] Parken OK (unter CRASH_SPEED %.0f m/s kein Loch)" % SandboxVehicle.CRASH_SPEED)
	else:
		_fail("Langsames Rollen zerstört bereits")
	car.queue_free()
	wall.queue_free()
	slow.queue_free()


func _on_collapsed(_id: String) -> void:
	_collapse_seen = true


func _check_persistence() -> void:
	# Beschädigte Mauer merken, Zustand löschen, wiederherstellen.
	_sys.note_state(_wall)
	var dead := _wall.get_dead_count()
	var saved := _sys.get_save_data()
	var fresh := Destructible.new()
	add_child(fresh)
	fresh.setup_box(Vector3(10, 6, 0.6), "concrete", "test_mauer")
	fresh.position = Vector3(40, 0, 40)
	_sys.restore_state(fresh)
	if fresh.get_dead_count() == dead and dead > 0:
		print("[P12] Zerstörungs-Persistenz OK (%d tote Zellen wiederhergestellt)" % dead)
	else:
		_fail("Zustand nicht wiederhergestellt (%d != %d)" % [fresh.get_dead_count(), dead])
	# Über den echten Spielstand-Roundtrip.
	Game.save_game()
	_sys._states.clear()
	if not Game.load_game():
		_fail("Laden fehlgeschlagen")
		return
	if _sys._states.has("test_mauer") and saved.has("states"):
		print("[P12] Save/Load OK (Berlin bleibt kaputt)")
	else:
		_fail("Zerstörung nicht im Spielstand")
	var stats := _sys.get_stats()
	print("[P12] Statistik: %s" % _sys.get_perf_line())
	if int(stats["cells"]) <= 0:
		_fail("Statistik zählt keine Zellen")


func _finish() -> void:
	if FileAccess.file_exists(Game.SAVE_PATH):
		DirAccess.remove_absolute(Game.SAVE_PATH)
	if _failures.is_empty():
		print("[P12] PASS — alle Checks bestanden (0 Fehler)")
		get_tree().quit(0)
	else:
		print("[P12] FAIL — %d Fehler" % _failures.size())
		get_tree().quit(1)
