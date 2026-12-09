extends Node
## ============================================================
## Phase-9-Headless-Test: POI-Katalog (fest, überspitzt), Hüllen +
## Innenräume für alle 8 Typen, Streaming + Leben, Shop/Robbery/
## Bestechung/Schnellreise, Zug-Animation, Geld-Persistenz.
## Start: godot --headless --path . res://tests/phase9_test.tscn
## ============================================================

var _frames: int = 0
var _world: Node = null
var _player: PlayerController = null
var _mgr: POIManager = null
var _failures: Array[String] = []


func _ready() -> void:
	print("[P9] Lade Safehouse-Szene …")
	_world = load("res://scenes/world/safehouse.tscn").instantiate()
	add_child(_world)


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P9] FAIL: ", msg)


func _process(_delta: float) -> void:
	_frames += 1
	match _frames:
		20: _check_catalog()
		30: _check_builders()
		40: _check_streaming()
		50: _check_shop()
		60: _check_robbery_bribe()
		70: _check_travel()
		80: _check_train_persistence()
		90: _finish()


func _check_catalog() -> void:
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	if _player == null:
		_fail("Kein Spieler")
		return
	_mgr = POIManager.new()
	_mgr.name = "POIManager"
	_world.add_child(_mgr)
	var cat := BerlinPOI.CATALOG
	if cat.size() >= 16:
		print("[P9] POI-Katalog OK (%d feste Orte)" % cat.size())
	else:
		_fail("Katalog zu klein (%d)" % cat.size())
	# Alle 8 Typen vertreten + eindeutige IDs.
	var types: Dictionary = {}
	var ids: Dictionary = {}
	for p in cat:
		types[int(p["type"])] = true
		var id := str(p["id"])
		if ids.has(id):
			_fail("Doppelte POI-ID: " + id)
		ids[id] = true
	# Phase 11: Typkatalog wächst (Werkstatt) -> gegen das Enum prüfen, nicht hart pinnen.
	if types.size() == BerlinPOI.Type.size():
		print("[P9] Alle %d Ortstypen OK (Späti…Klamottenladen)" % types.size())
	else:
		_fail("Nur %d von %d Typen" % [types.size(), BerlinPOI.Type.size()])
	# Keine Überlappung mit Wahrzeichen (< 40 m) oder anderen POIs (< 25 m).
	for p in cat:
		var pos: Vector3 = p["pos"]
		for lm in BerlinMap.LANDMARKS:
			if pos.distance_to(Vector3(lm[0], 0, lm[1])) < 40.0:
				_fail("POI %s überlappt Landmarke %s" % [str(p["id"]), str(lm[4])])
		for q in cat:
			if str(q["id"]) != str(p["id"]) and pos.distance_to(q["pos"]) < 25.0:
				_fail("POIs zu nah: %s / %s" % [str(p["id"]), str(q["id"])])
	if BerlinMap.MAP_VERSION >= 8:
		print("[P9] MAP_VERSION %d OK (POI-Cache-Invalidierung)" % BerlinMap.MAP_VERSION)
	else:
		_fail("MAP_VERSION zu alt (< 8)")
	# Chunk-Räumung: keine Gebäude/Bäume auf der Späti-Fläche.
	var chunk := ChunkGenerator.generate(Vector2i(0, 5))
	var spaeti := BerlinPOI.by_id("spaeti_kotti")
	var r := BerlinPOI.clear_radius(spaeti)
	var clear := true
	for i in chunk.building_count():
		var b := i * 8
		if absf(chunk.buildings[b] - 30.0) <= r and absf(chunk.buildings[b + 1] - 330.0) <= r:
			clear = false
	if clear:
		print("[P9] Chunk-Räumung OK (Späti-Fläche frei)")
	else:
		_fail("Gebäude auf POI-Fläche")


func _check_builders() -> void:
	# Für jeden Typ: Hülle (Kollision + Schild), Innenraum (ServicePoint,
	# Life-Spots, Mesh-Budget), Silhouette (1 Mesh).
	var seen: Dictionary = {}
	for p in BerlinPOI.CATALOG:
		var t := int(p["type"])
		if seen.has(t):
			continue
		seen[t] = true
		var shell := POIBuilder.build_shell(p)
		var cols := 0
		var has_sign := false
		for ch in shell.get_children():
			if ch is CollisionShape3D:
				cols += 1
			if ch is Label3D:
				has_sign = true
		if cols < 5 or not has_sign or shell.name != "POI":
			_fail("Hülle Typ %d unvollständig (cols=%d sign=%s)" % [t, cols, has_sign])
		shell.free()
		var interior := POIBuilder.build_interior(p)
		var sp := interior.get_node_or_null("ServicePoint") as POIServicePoint
		if sp == null or sp.poi_id != str(p["id"]) or sp.collision_layer != 32:
			_fail("ServicePoint Typ %d fehlt/falsch" % t)
		var spots: Array = interior.get_meta("life_spots", [])
		if spots.size() < 2:
			_fail("Zu wenig Life-Spots Typ %d" % t)
		var draw_surfaces := 0
		for ch in interior.get_children():
			if ch is MeshInstance3D and (ch as MeshInstance3D).mesh != null:
				draw_surfaces += (ch as MeshInstance3D).mesh.get_surface_count()
			elif ch is MultiMeshInstance3D and (ch as MultiMeshInstance3D).multimesh != null \
					and (ch as MultiMeshInstance3D).multimesh.mesh != null:
				draw_surfaces += (ch as MultiMeshInstance3D).multimesh.mesh.get_surface_count()
		if draw_surfaces > 12:
			_fail("Draw-Surface-Budget Typ %d überschritten (%d)" % [t, draw_surfaces])
		if t == BerlinPOI.Type.SPAETI:
			var spaeti_shelves := interior.get_node_or_null("POIAsset_fb_shelf_A_big") as MultiMeshInstance3D
			if spaeti_shelves == null or spaeti_shelves.multimesh.instance_count != 25 or spaeti_shelves.multimesh.mesh.get_surface_count() != 1:
				_fail("Späti muss 25 KayKit-Regalmodule in einem Surface-Multimesh zeigen")
			else:
				var spaeti_shelf_bounds := spaeti_shelves.multimesh.mesh.get_aabb()
				if absf(spaeti_shelf_bounds.size.x - 2.2) > 0.02 or absf(spaeti_shelf_bounds.position.y) > 0.01:
					_fail("Späti-Regal passt nicht in den 2,2-m-Fit (bounds=%s)" % str(spaeti_shelf_bounds))
		if t == BerlinPOI.Type.SUPERMARKT:
			var supermarket_shelves := interior.get_node_or_null("POIAsset_fb_shelf_A_big") as MultiMeshInstance3D
			if supermarket_shelves == null or supermarket_shelves.multimesh.instance_count != 84 or supermarket_shelves.multimesh.mesh.get_surface_count() != 1:
				_fail("Supermarkt muss 84 modulare KayKit-Regale in einem Surface-Multimesh zeigen")
			else:
				var supermarket_shelf_bounds := supermarket_shelves.multimesh.mesh.get_aabb()
				if (
					absf(supermarket_shelf_bounds.size.x - 2.0) > 0.02
					or absf(supermarket_shelf_bounds.size.y - 0.4) > 0.02
					or absf(supermarket_shelf_bounds.size.z - 0.5) > 0.02
					or absf(supermarket_shelf_bounds.position.y) > 0.01
				):
					_fail("KayKit-Supermarktregal passt nicht in Modul-Box-Fit (bounds=%s)" % str(supermarket_shelf_bounds))
		if t == BerlinPOI.Type.TANKSTELLE:
			var gas_station_shelves := interior.get_node_or_null("POIAsset_fb_shelf_A_big") as MultiMeshInstance3D
			if gas_station_shelves == null or gas_station_shelves.multimesh.instance_count != 20 or gas_station_shelves.multimesh.mesh.get_surface_count() != 1:
				_fail("Tankstelle muss 20 KayKit-Regalmodule in einem Surface-Multimesh zeigen")
			else:
				var gas_shelf_bounds := gas_station_shelves.multimesh.mesh.get_aabb()
				if (
					absf(gas_shelf_bounds.size.x - 1.8) > 0.02
					or absf(gas_shelf_bounds.size.y - 0.36) > 0.02
					or absf(gas_shelf_bounds.size.z - 0.45) > 0.02
					or absf(gas_shelf_bounds.position.y) > 0.01
				):
					_fail("Tankstellen-Regal passt nicht in den 1,8-m-Fit (bounds=%s)" % str(gas_shelf_bounds))
		if t == BerlinPOI.Type.APOTHEKE:
			var pharmacy_shelves := interior.get_node_or_null("POIAsset_fb_shelf_A_big") as MultiMeshInstance3D
			if pharmacy_shelves == null or pharmacy_shelves.multimesh.instance_count != 15 or pharmacy_shelves.multimesh.mesh.get_surface_count() != 1:
				_fail("Apotheke muss 15 KayKit-Regalmodule in einem Surface-Multimesh zeigen")
			else:
				var pharmacy_shelf_bounds := pharmacy_shelves.multimesh.mesh.get_aabb()
				if (
					absf(pharmacy_shelf_bounds.size.x - 2.2) > 0.02
					or absf(pharmacy_shelf_bounds.size.y - 0.44) > 0.02
					or absf(pharmacy_shelf_bounds.size.z - 0.55) > 0.02
					or absf(pharmacy_shelf_bounds.position.y) > 0.01
				):
					_fail("Apotheken-Regal passt nicht in den 2,2-m-Fit (bounds=%s)" % str(pharmacy_shelf_bounds))
		if t == BerlinPOI.Type.POLIZEI:
			var cell_beds := interior.get_node_or_null("POIAsset_fb_bed_single_A") as MultiMeshInstance3D
			if cell_beds == null or cell_beds.multimesh.instance_count != 2 or cell_beds.multimesh.mesh.get_surface_count() != 1:
				_fail("Polizeizellen müssen 2 KayKit-Einzelbetten in einem Surface-Multimesh zeigen")
			else:
				var cell_bed_bounds := cell_beds.multimesh.mesh.get_aabb()
				if (
					absf(cell_bed_bounds.size.x - 1.12) > 0.02
					or absf(cell_bed_bounds.size.y - 0.70) > 0.02
					or absf(cell_bed_bounds.size.z - 2.10) > 0.03
					or absf(cell_bed_bounds.position.y) > 0.01
				):
					_fail("Polizeibett passt nicht in den Box-Fit (bounds=%s)" % str(cell_bed_bounds))
		if t == BerlinPOI.Type.WERKSTATT:
			var cabinet := interior.get_node_or_null("POIAsset_fb_cabinet_small") as MultiMeshInstance3D
			if cabinet == null or cabinet.multimesh.instance_count != 1 or cabinet.multimesh.mesh.get_surface_count() != 1:
				_fail("Werkstatt muss einen KayKit-Werkzeugschrank in einem Surface-Multimesh zeigen")
			else:
				var cabinet_bounds := cabinet.multimesh.mesh.get_aabb()
				if (
					absf(cabinet_bounds.size.x - 1.2) > 0.02
					or absf(cabinet_bounds.size.y - 1.2) > 0.02
					or absf(cabinet_bounds.position.y) > 0.01
				):
					_fail("KayKit-Werkstattschrank passt nicht in den 1,2-m-Fit (bounds=%s)" % str(cabinet_bounds))
		if t == BerlinPOI.Type.DOENER:
			var tables := interior.get_node_or_null("POIAsset_fb_table_small") as MultiMeshInstance3D
			var stools := interior.get_node_or_null("POIAsset_fb_chair_stool") as MultiMeshInstance3D
			if tables == null or stools == null:
				_fail("Döner-Gastraum muss vorhandene CC0-Tisch-/Hocker-Assets instanzieren")
			else:
				if tables.multimesh.instance_count != 3 or tables.multimesh.mesh.get_surface_count() != 1:
					_fail("Döner-Tisch-Multimesh muss 3 Modelle in 1 Surface bündeln")
				if stools.multimesh.instance_count != 6 or stools.multimesh.mesh.get_surface_count() != 1:
					_fail("Döner-Hocker-Multimesh muss 6 Modelle in 1 Surface bündeln")
		if t == BerlinPOI.Type.WAFFENLADEN:
			var display := interior.get_node_or_null("POIAsset_rifle_display") as MultiMeshInstance3D
			if display == null:
				_fail("Waffenladen muss lizenzierte Waffenmodelle in den Verkaufsregalen zeigen")
			elif display.multimesh.instance_count != 8 or display.multimesh.mesh.get_surface_count() != 4:
				_fail("Waffenregal muss 8 echte Gewehre in einem vier-Surface-Multimesh zeigen")
		if t == BerlinPOI.Type.KRANKENHAUS:
			var beds := interior.get_node_or_null("POIAsset_fb_bed_single_A") as MultiMeshInstance3D
			if beds == null or beds.multimesh.instance_count != 4 or beds.multimesh.mesh.get_surface_count() != 1:
				_fail("Krankenhaus muss 4 vorhandene CC0-Einzelbetten in einem Surface-Multimesh zeigen")
			else:
				var bed_bounds := beds.multimesh.mesh.get_aabb()
				if (
					absf(bed_bounds.size.x - 1.12) > 0.02
					or absf(bed_bounds.size.y - 0.70) > 0.02
					or absf(bed_bounds.size.z - 2.10) > 0.03
					or absf(bed_bounds.position.y) > 0.01
				):
					_fail("CC0-Krankenhausbett passt nicht ins Box-Fit (bounds=%s)" % str(bed_bounds))
		if t == BerlinPOI.Type.FLUGHAFEN:
			var couches := interior.get_node_or_null("POIAsset_fb_couch") as MultiMeshInstance3D
			if couches == null or couches.multimesh.instance_count != 3 or couches.multimesh.mesh.get_surface_count() != 1:
				_fail("Flughafen muss 3 KayKit-Wartesofas in einem Surface-Multimesh zeigen")
			else:
				var couch_bounds := couches.multimesh.mesh.get_aabb()
				if (
					absf(couch_bounds.size.x - 2.6) > 0.02
					or absf(couch_bounds.size.y - 1.061) > 0.03
					or absf(couch_bounds.size.z - 1.387) > 0.03
					or absf(couch_bounds.position.y) > 0.01
				):
					_fail("CC0-Flughafensofa passt nicht ins Box-Fit (bounds=%s)" % str(couch_bounds))
		if t == BerlinPOI.Type.BAHNHOF or t == BerlinPOI.Type.UBAHNHOF:
			var station_couches := interior.get_node_or_null("POIAsset_fb_couch") as MultiMeshInstance3D
			if (
				station_couches == null
				or station_couches.multimesh.instance_count != 3
				or station_couches.multimesh.mesh.get_surface_count() != 1
			):
				_fail("Bahnsteig Typ %d muss 3 gebündelte KayKit-Wartesofas zeigen" % t)
			else:
				var station_bounds := station_couches.multimesh.mesh.get_aabb()
				if absf(station_bounds.size.x - 2.0) > 0.02 or absf(station_bounds.position.y) > 0.01:
					_fail("Bahnsteigsofa passt nicht in 2-m-Box-Fit (bounds=%s)" % str(station_bounds))
		if t == BerlinPOI.Type.FLUGPLATZ:
			var field_couches := interior.get_node_or_null("POIAsset_fb_couch") as MultiMeshInstance3D
			if (
				field_couches == null
				or field_couches.multimesh.instance_count != 3
				or field_couches.multimesh.mesh.get_surface_count() != 1
			):
				_fail("Flugplatz-Terminal muss 3 gebündelte KayKit-Wartesofas zeigen")
			elif absf(field_couches.multimesh.mesh.get_aabb().size.x - 2.0) > 0.02:
				_fail("Flugplatzsofa passt nicht in 2-m-Box-Fit")
		if t == BerlinPOI.Type.IMMOBILIEN and not PropertyLib.is_hideout(str(p["id"])):
			var table := interior.get_node_or_null("POIAsset_fb_table_medium_long") as MultiMeshInstance3D
			var chairs := interior.get_node_or_null("POIAsset_fb_chair_A") as MultiMeshInstance3D
			if table == null or table.multimesh.instance_count != 1 or table.multimesh.mesh.get_surface_count() != 1:
				_fail("Immobilienbüro muss einen KayKit-Besprechungstisch bündeln")
			if chairs == null or chairs.multimesh.instance_count != 4 or chairs.multimesh.mesh.get_surface_count() != 1:
				_fail("Immobilienbüro muss vier KayKit-Stühle in einem Surface-Multimesh zeigen")
			if table != null and chairs != null:
				var table_bounds := table.multimesh.mesh.get_aabb()
				var chair_bounds := chairs.multimesh.mesh.get_aabb()
				if (
					absf(table_bounds.size.x - 2.4) > 0.02
					or absf(table_bounds.size.y - 0.8) > 0.02
					or absf(table_bounds.size.z - 1.6) > 0.03
					or absf(chair_bounds.size.x - 0.62) > 0.02
					or absf(table_bounds.position.y) > 0.01
					or absf(chair_bounds.position.y) > 0.01
				):
					_fail("KayKit-Büromöbel passen nicht in die Maßvorgaben (Tisch=%s Stuhl=%s)" % [str(table_bounds), str(chair_bounds)])
		interior.free()
		# Phase 10: Züge baut jetzt das TransitSystem; build_train bleibt valide.
		if BerlinPOI.is_travel(t) and t != BerlinPOI.Type.FLUGHAFEN:
			var tr := POIBuilder.build_train(t == BerlinPOI.Type.UBAHNHOF)
			if tr.name != "Train" or tr.get_child_count() < 2:
				_fail("build_train Typ %d ungültig" % t)
			tr.free()
		var sil := POIBuilder.build_silhouette(p)
		if sil.get_surface_count() != 1:
			_fail("Silhouette Typ %d nicht 1 Surface" % t)
	print("[P9] Builder OK (8 Typen: Hülle/Interior/Silhouette, ServicePoints)")


func _check_streaming() -> void:
	# Ausgangslage Safehouse: nahe POIs als Hülle, ferne als Silhouette.
	_mgr.force_update()
	if _mgr.get_shell_count() >= 1 and _mgr.get_silhouette_count() >= 1:
		print("[P9] Streaming OK (%d Hüllen, %d Silhouetten)" % [_mgr.get_shell_count(), _mgr.get_silhouette_count()])
	else:
		_fail("Streaming-Lod-Stufen fehlen")
	# Zum Späti Kotti teleportieren -> Innenraum + Leben.
	_player.global_position = BerlinPOI.door_pos(BerlinPOI.by_id("spaeti_kotti")) + Vector3(0, 0.5, 0)
	_player.velocity = Vector3.ZERO
	_mgr.force_update()
	if _mgr.get_interior_id() == "spaeti_kotti" and _mgr.get_life_count() >= 3:
		print("[P9] Innenraum + Leben OK (Späti, %d NPCs)" % _mgr.get_life_count())
	else:
		_fail("Späti-Innenraum/Leben fehlt (id=%s life=%d)" % [_mgr.get_interior_id(), _mgr.get_life_count()])


func _svc() -> POIService:
	return get_tree().get_first_node_in_group("poi_service") as POIService


func _press(prefix: String) -> bool:
	var svc := _svc()
	for ch in svc._list.get_children():
		if ch is Button and (ch as Button).text.begins_with(prefix) and not (ch as Button).disabled:
			(ch as Button).pressed.emit()
			return true
	return false


func _check_shop() -> void:
	var svc := _svc()
	Game.money = 100
	_player.health = 50.0
	svc.open_for("spaeti_kotti")
	if not Game.travel_menu_active or not svc._menu.visible:
		_fail("POI-Menü öffnet nicht")
		return
	if not _press("Sternburg"):
		_fail("Sternburg-Button fehlt")
		return
	if _player.health == 60.0 and Game.money == 98:
		print("[P9] Shop OK (Sternburg: +10 HP, -€2)")
	else:
		_fail("Shop-Kauf falsch (hp=%.0f money=%d)" % [_player.health, Game.money])
	# Esc-Semantik: Flag aus -> Menü zu (wie Game._unhandled_input).
	Game.travel_menu_active = false
	svc._sync()
	if not svc._menu.visible:
		print("[P9] Menü-Schließen OK (Esc-Flag)")
	else:
		_fail("Menü schließt nicht")


func _check_robbery_bribe() -> void:
	var svc := _svc()
	Game.money = 1000
	Game.wanted_heat = 0.0
	svc.open_for("doener_moritz")
	if not _press("Kasse knacken"):
		_fail("Kassen-Button fehlt")
		return
	if Game.money == 1120 and Game.wanted_level >= 1 and not Game.travel_menu_active:
		print("[P9] Kassen-Raub OK (+€120, Wanted %d, Menü zu)" % Game.wanted_level)
	else:
		_fail("Raub falsch (money=%d wanted=%d)" % [Game.money, Game.wanted_level])
	# Polizei-Bestechung räumt das Wanted-Level ab.
	svc.open_for("polizei_kotti")
	if not _press("Bestechen"):
		_fail("Bestechungs-Button fehlt")
		return
	if Game.money == 820 and Game.wanted_level == 0 and Game.wanted_heat == 0.0:
		print("[P9] Bestechung OK (-€300, Wanted 0)")
	else:
		_fail("Bestechung falsch (money=%d wanted=%d)" % [Game.money, Game.wanted_level])
	svc.close()


func _check_travel() -> void:
	var svc := _svc()
	Game.money = 500
	svc.open_for("ubahn_kotti")
	if not _press("→ BER"):
		_fail("BER-Reise-Button fehlt")
		return
	var ber := BerlinPOI.by_id("flughafen_ber")
	var d := _player.global_position.distance_to(BerlinPOI.door_pos(ber))
	if d < 6.0 and Game.money == 496:
		print("[P9] Schnellreise OK (U8 → BER, -€4, %.1f m vom Ziel)" % d)
	else:
		_fail("Schnellreise falsch (d=%.1f money=%d)" % [d, Game.money])
	_mgr.force_update()
	if _mgr.get_interior_id() == "flughafen_ber" and _mgr.get_life_count() >= 4:
		print("[P9] BER-Innenraum + Leben OK (%d NPCs)" % _mgr.get_life_count())
	else:
		_fail("BER-Streaming nach Reise falsch")
	# Fahndung Stufe 4 blockiert Schnellreise (GTA5-Regel).
	Game.add_crime(85.0)
	svc.open_for("ubahn_kotti")
	var blocked := true
	for ch in svc._list.get_children():
		if ch is Button and (ch as Button).text.begins_with("→ "):
			blocked = false
	if blocked and Game.wanted_level >= 4:
		print("[P9] Fahndungs-Sperre OK (Stufe %d: keine Fahrkarten)" % Game.wanted_level)
	else:
		_fail("Fahndungs-Sperre fehlt")
	svc.close()
	Game.clear_wanted()


func _check_train_persistence() -> void:
	# Phase 10: Züge sind jetzt benutzbar (TransitSystem). Kurzer Smoke-Check:
	# U8-Zug existiert, hält am Startbahnhof und ist einsteigbar.
	var transit := TransitSystem.new()
	_world.add_child(transit)
	var train := transit.get_train("U8")
	if train == null or not transit.is_stopped("U8"):
		_fail("Transit-System/U8-Zug fehlt oder hält nicht")
	else:
		print("[P9] Transit-Zug OK (U8 hält, benutzbar — Details in Phase 10)")
	transit.queue_free()
	# Geld-Persistenz über Save/Load.
	Game.money = 777
	Game.save_game()
	Game.money = 1
	if Game.load_game() and Game.money == 777:
		print("[P9] Geld-Persistenz OK (€777 über Save/Load)")
	else:
		_fail("Geld-Persistenz falsch")


func _finish() -> void:
	# Tests dürfen keinen echten Spielstand hinterlassen.
	if FileAccess.file_exists(Game.SAVE_PATH):
		DirAccess.remove_absolute(Game.SAVE_PATH)
	if _failures.is_empty():
		print("[P9] PASS — alle Checks bestanden (0 Fehler)")
		get_tree().quit(0)
	else:
		print("[P9] FAIL — %d Fehler" % _failures.size())
		get_tree().quit(1)
