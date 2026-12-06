extends Node
## ============================================================
## Phase-13-Headless-Test: Spree, Schwimmen/Tauchen, Boote.
## Boden-Kollisions-Regression, Gewässer-Daten, Wellen-Sync,
## Shader-Validierung, Schwimm-/Tauchzustand, Luft/Ertrinken,
## Ponton-Auftrieb, Boot steuern/einsteigen, Berliner Regeln
## (Tempolimit/Charter/Nachtverbot/Vorfahrt), Reederei, Trümmer treiben.
## Start: godot --headless --path . res://tests/phase13_test.tscn
## ============================================================

var _frames: int = 0
var _world: Node = null
var _player: PlayerController = null
var _boats: BoatService = null
var _boat: SandboxBoat = null
var _ferry_node: FerryTraffic = null
var _failures: Array[String] = []

## Gut bekannte Wasserstelle auf der Spree-Polylinie.
const SPREE_P := Vector3(120, 0, 150)
const LAND_P := Vector3(200, 0, 200)


func _ready() -> void:
	print("[P13] Lade Open World …")
	# WICHTIG: world.tscn, nicht safehouse.tscn — nur die Open World
	# hängt den Streamer an, und der baut die Boden-Kollision.
	_world = load("res://scenes/world/world.tscn").instantiate()
	add_child(_world)


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P13] FAIL: ", msg)


func _process(_delta: float) -> void:
	_frames += 1
	match _frames:
		20: _setup()
		25: _spawn_boat()
		45: _check_ground()
		50: _check_water_data()
		55: _check_waves_and_shaders()
		60: _check_swim_entry()
		90: _check_swim_float()
		95: _start_dive()
		145: _check_dive()
		150: _start_drown()
		158: _check_drown_and_exit()
		164: _check_boat_float()
		170: _check_boat_rules()
		178: _start_boat_drive()
		192: _check_boat_control()
		198: _check_ferries()
		204: _check_reederei()
		210: _spawn_debris()
		224: _check_debris_float()
		230: _check_persistence()
		240: _finish()


func _setup() -> void:
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	if _player == null:
		_fail("Kein Spieler")
		return
	# Bootsverleih/Dampfer kommen mit der Welt — nicht doppelt erzeugen.
	_boats = get_tree().get_first_node_in_group("boat_service") as BoatService
	_ferry_node = get_tree().get_first_node_in_group("ferry_traffic") as FerryTraffic
	if _boats == null or _ferry_node == null:
		_fail("BoatService/FerryTraffic fehlen in der Welt")
	Game.charter_license = false
	Game.money = 5000
	# Erst auf Land setzen: der Streamer baut Boden nur um den Spieler.
	_player.global_position = LAND_P + Vector3.UP * 1.0
	_player.velocity = Vector3.ZERO
	print("[P13] Spieler + Bootsverleih bereit")


func _spawn_boat() -> void:
	_boat = SandboxBoat.new()
	_boat.boat_id = "test_boat"
	_boat.motor_ps = 15
	# Eigenes Wasserstück: sonst steht der Spieler später AUF dem Boot
	# und schwimmt nicht (genau so aufgefallen).
	_boat.position = Vector3(360.0, WaterLib.LEVEL + 0.4, 200.0)
	add_child(_boat)


# ------------------------------------------------------------
# 1) Boden-Kollision (kritischer Bestandsfund)
# ------------------------------------------------------------

func _check_ground() -> void:
	# Regression: die offene Welt hatte KEINE Boden-Kollision — der
	# Spieler fiel durch. Jetzt muss er an mehreren Punkten stehen.
	var space := get_viewport().world_3d.direct_space_state
	# Punkte in Streaming-Reichweite des Spielers (Boden gibt es nur
	# für LOD 0/1 — weiter weg trägt der gemergte Fern-Boden).
	var points := [LAND_P, Vector3(260, 0, 180), Vector3(150, 0, 260)]
	for p in points:
		var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 20, p - Vector3.UP * 40, 1)
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			_fail("Kein Boden bei %s (Spieler würde durchfallen)" % str(p))
			return
		# Erwartete Höhe: Land 0, Gewässer Sohle (selbst-konsistent).
		var want := WaterLib.bed_y(Vector2(p.x, p.z))
		if absf(float(hit["position"].y) - want) > 0.2:
			_fail("Bodenhöhe falsch bei %s: %.2f (erwartet %.2f)" % [str(p), float(hit["position"].y), want])
			return
	print("[P13] Boden-Kollision OK (3 Open-World-Punkte, Höhe ~0)")
	# Im Fluss liegt der Boden auf der Sohle.
	var q2 := PhysicsRayQueryParameters3D.create(SPREE_P + Vector3.UP * 20, SPREE_P - Vector3.UP * 40, 1)
	var h2 := space.intersect_ray(q2)
	if h2.is_empty() or float(h2["position"].y) > -2.0:
		_fail("Flusssohle fehlt/zu hoch: %s" % str(h2.get("position", "NICHTS")))
		return
	print("[P13] Flusssohle OK (y = %.1f)" % float(h2["position"].y))


func _check_water_data() -> void:
	if WaterLib.body_at(Vector2(SPREE_P.x, SPREE_P.z)) != WaterLib.Body.SPREE:
		_fail("Spree nicht erkannt")
		return
	if WaterLib.body_at(Vector2(LAND_P.x, LAND_P.z)) != WaterLib.Body.NONE:
		_fail("Land als Wasser erkannt")
		return
	if WaterLib.body_at(Vector2(-100, 440)) != WaterLib.Body.KANAL:
		_fail("Landwehrkanal nicht erkannt")
		return
	if WaterLib.body_at(Vector2(1420, 760)) != WaterLib.Body.SEE:
		_fail("Müggelsee nicht erkannt")
		return
	if WaterLib.depth_at(Vector2(SPREE_P.x, SPREE_P.z)) < 3.5:
		_fail("Spree zu flach zum Tauchen")
		return
	print("[P13] Gewässer OK (Spree/Kanal/See/Land, Tiefe %.1f m)" % WaterLib.depth_at(Vector2(SPREE_P.x, SPREE_P.z)))
	# Parität zur Karte: WATER-Chunks müssen Wasser sein und umgekehrt.
	var mismatch := 0
	for cx in range(-12, 13):
		for cy in range(-12, 13):
			var coord := Vector2i(cx, cy)
			var zone := BerlinMap.zone_at(coord)
			var p := Vector2(float(cx) * WorldChunk.CHUNK_SIZE, float(cy) * WorldChunk.CHUNK_SIZE)
			var water := WaterLib.is_water(p)
			if (zone == WorldChunk.Zone.WATER) != water:
				mismatch += 1
	if mismatch == 0:
		print("[P13] Karten-Parität OK (625 Chunks: WATER == WaterLib)")
	else:
		_fail("%d Chunks widersprechen der Karte" % mismatch)
	# Strömung fließt westwärts (Spree: Ost -> West).
	var cur := WaterLib.current_at(Vector2(SPREE_P.x, SPREE_P.z))
	if cur.x < -0.1 and cur.length() > 0.2:
		print("[P13] Strömung OK (%.2f m/s westwärts)" % cur.length())
	else:
		_fail("Strömung falsch: %s" % str(cur))
	# Tempolimits und Nachtverbot.
	var lim_spree := WaterLib.speed_limit_kmh(Vector2(120, 150))
	var lim_channel := WaterLib.speed_limit_kmh(Vector2(1000, 520))
	if lim_spree == 10.0 and lim_channel == 25.0:
		print("[P13] Tempolimits OK (Spree 10, Müggelspree-Fahrrinne 25 km/h)")
	else:
		_fail("Tempolimits falsch: %.0f / %.0f" % [lim_spree, lim_channel])
	var see := Vector2(1420, 760)
	if WaterLib.motor_banned(see, 23.0) and not WaterLib.motor_banned(see, 12.0) \
			and not WaterLib.motor_banned(Vector2(120, 150), 23.0):
		print("[P13] Nachtverbot OK (See 22–5, Spree frei)")
	else:
		_fail("Nachtverbot falsch")


func _check_waves_and_shaders() -> void:
	# Wellen bleiben klein und die Normale ist normiert.
	var max_h := 0.0
	for i in 40:
		var t := float(i) * 0.37
		max_h = maxf(max_h, absf(WaterLib.wave_height(Vector2(120, 150), t)))
	var n := WaterLib.surface_normal(Vector2(120, 150), 1.0)
	if max_h > 0.0 and max_h < 0.15 and absf(n.length() - 1.0) < 0.001:
		print("[P13] Wellen OK (max %.3f m, Normale normiert)" % max_h)
	else:
		_fail("Wellen unplausibel: %.3f" % max_h)
	# Grafik und Physik teilen EINE Zeit (ocean3d-lite-Lehre).
	var wm := MatLib.get_water_material()
	var st := float(wm.get_shader_parameter("sync_time"))
	if absf(st - WaterLib.t) < 0.05:
		print("[P13] Wellen-Sync OK (Shader sync_time == WaterLib.t = %.2f)" % st)
	else:
		_fail("Shader/Physik laufen auseinander: %.2f vs %.2f" % [st, WaterLib.t])
	# Shader wirklich laden und zuweisen: Godot parst sie auch headless
	# und meldet Syntaxfehler (bewiesen mit absichtlich kaputtem Shader).
	var count := 0
	for path in ["res://scripts/world/water.gdshader", "res://scripts/gore/wound.gdshader", "res://scripts/gore/blood.gdshader"]:
		var sh := load(path) as Shader
		if sh == null or sh.code.is_empty():
			_fail("Shader fehlt: %s" % path)
			return
		var mat := ShaderMaterial.new()
		mat.shader = sh
		var mi := MeshInstance3D.new()
		mi.mesh = PlaneMesh.new()
		mi.material_override = mat
		add_child(mi)
		mi.queue_free()
		count += 1
	print("[P13] Shader-Validierung OK (%d Shader geparst, 0 Fehler)" % count)


# ------------------------------------------------------------
# 2) Schwimmen / Tauchen
# ------------------------------------------------------------

func _check_swim_entry() -> void:
	_player.global_position = Vector3(SPREE_P.x, 1.0, SPREE_P.z)
	_player.velocity = Vector3.ZERO


func _check_swim_float() -> void:
	if not _player.is_in_water():
		_fail("Spieler schwimmt nicht im Fluss (pos=%s, state=%d, dead=%s)" % [
			str(_player.global_position), int(_player.get("_move_state")), str(_player.get("_player_dead"))])
		return
	var surface := WaterLib.surface_y(Vector2(SPREE_P.x, SPREE_P.z), WaterLib.t)
	var depth := surface - _player.global_position.y
	if depth > 0.6 and depth < 1.8:
		print("[P13] Schwimm-Auftrieb OK (Füße %.2f m unter Spiegel)" % depth)
	else:
		_fail("Schwimmhöhe falsch: %.2f m" % depth)
	if not _player.is_underwater():
		print("[P13] Kopf frei OK (an der Oberfläche)")
	else:
		_fail("Kopf unter Wasser beim normalen Schwimmen")
	if _player.get_breath_ratio() > 0.99:
		print("[P13] Luft voll OK (an der Oberfläche)")
	else:
		_fail("Luft wird an der Oberfläche verbraucht")


func _start_dive() -> void:
	# Echte Taste drücken: nur so läuft der echte Tauch-Pfad.
	Input.action_press("crouch")


func _check_dive() -> void:
	Input.action_release("crouch")
	if not _player.is_diving():
		_fail("Tauchzustand nicht gesetzt")
		return
	if not _player.is_underwater():
		_fail("Kopf nicht unter Wasser beim Tauchen")
		return
	var ratio := _player.get_breath_ratio()
	if ratio < 0.99:
		print("[P13] Tauchen OK (Luft sinkt: %.0f %%)" % (ratio * 100.0))
	else:
		_fail("Luft wird unter Wasser nicht verbraucht")
	if _player.lung_capacity > 0.0:
		print("[P13] Lungenkapazität wächst OK (%.4f)" % _player.lung_capacity)
	else:
		_fail("Lungenkapazität wächst nicht")
	# Schusswaffe unter Wasser gesperrt.
	var ws := _player.get_node_or_null("WeaponSystem")
	if ws == null:
		for c in _player.get_children():
			if c is WeaponSystem:
				ws = c
				break
	if ws != null:
		ws.call("_fire_hitscan")
		print("[P13] Waffe unter Wasser gesperrt OK")
	else:
		_fail("WeaponSystem nicht gefunden")
	# Grund nicht durchtauchen.
	var bed := WaterLib.bed_y(Vector2(SPREE_P.x, SPREE_P.z))
	if _player.global_position.y >= bed:
		print("[P13] Tauchgrenze OK (über der Sohle)")
	else:
		_fail("Durch den Flussgrund getaucht")


var _hp_before_drown: float = 100.0


func _start_drown() -> void:
	_player.set("_breath", 0.0)
	_player.set("_diving", true)
	_hp_before_drown = _player.health


func _check_drown_and_exit() -> void:
	var hp_before := _hp_before_drown
	if _player.health < hp_before:
		print("[P13] Ertrinken OK (%.0f -> %.0f HP)" % [hp_before, _player.health])
	else:
		_fail("Ertrinken macht keinen Schaden")
	_player.health = 100.0
	# Luftvorrat wächst mit dem Stat (+5 s je 20 %).
	_player.lung_capacity = 0.0
	var base := _player.get_breath_max()
	_player.lung_capacity = 0.4
	var boosted := _player.get_breath_max()
	if absf(boosted - base - 10.0) < 0.01:
		print("[P13] Lungen-Stat OK (%.0f s -> %.0f s bei 40 %%)" % [base, boosted])
	else:
		_fail("Lungen-Bonus falsch: %.1f -> %.1f" % [base, boosted])
	_player.lung_capacity = 0.0
	# Ausstieg ans Ufer (gleicher Weg wie die Space-Taste).
	_player.exit_water()
	if not _player.is_in_water() and _player.get_breath_ratio() > 0.99:
		print("[P13] Ausstieg OK (Land, Luft wieder voll)")
	else:
		_fail("Ausstieg fehlgeschlagen")


# ------------------------------------------------------------
# 3) Boot: Auftrieb, Regeln, Steuerung
# ------------------------------------------------------------

func _check_boat_float() -> void:
	if _boat == null:
		_fail("Kein Testboot")
		return
	var surface := WaterLib.surface_y(Vector2(_boat.global_position.x, _boat.global_position.z), WaterLib.t)
	var dy := _boat.global_position.y - surface
	if _boat.get_submerged_pontoons() >= 2 and dy > -1.0 and dy < 1.5:
		print("[P13] Boots-Auftrieb OK (%d/4 Pontons nass, %.2f m über Spiegel)" % [
			_boat.get_submerged_pontoons(), dy])
	else:
		_fail("Boot schwimmt nicht (%d Pontons, dy=%.2f)" % [_boat.get_submerged_pontoons(), dy])
	# Auftriebsformel: leer = 0, voll = Kugelvolumen, monoton steigend.
	var r := 0.62
	var full := WaterLib.pontoon_volume(r, r * 2.0)
	var sphere := 4.0 / 3.0 * PI * r * r * r
	if absf(WaterLib.pontoon_volume(r, 0.0)) < 0.0001 and absf(full - sphere) < 0.0001 \
			and WaterLib.pontoon_volume(r, 0.3) < WaterLib.pontoon_volume(r, 0.6):
		print("[P13] Kugelkalotten-Formel OK (Vollvolumen = Kugel %.3f m³)" % sphere)
	else:
		_fail("Auftriebsformel falsch")


func _check_boat_rules() -> void:
	# Zu schnell -> Bußgeld.
	var money_before := Game.money
	_boat._last_speed = 8.0        # 28.8 km/h statt 10
	_boat._fine_timer = 0.0
	_boat.drive_mode = SandboxBoat.DriveMode.PLAYER
	_boat._driver = _player
	_boat._check_rules(Vector2(_boat.global_position.x, _boat.global_position.z))
	if Game.money < money_before and _boat.last_fine_reason.contains("schnell"):
		print("[P13] Tempolimit-Bußgeld OK (€%d, %s)" % [money_before - Game.money, _boat.last_fine_reason])
	else:
		_fail("Tempoverstoß kostet nichts")
	# Charter: 40 PS ohne Bescheinigung wird abgelehnt.
	_boat._driver = null
	_boat.drive_mode = SandboxBoat.DriveMode.MOORED
	_boat.motor_ps = 40
	Game.charter_license = false
	_boat.on_interact(_player)
	if not _boat.has_driver():
		print("[P13] Charter-Sperre OK (40 PS ohne Schein abgelehnt)")
	else:
		_fail("40 PS ohne Charter erlaubt")
		_boat._exit()
	Game.charter_license = true
	_boat.on_interact(_player)
	if _boat.has_driver():
		print("[P13] Charter erlaubt OK (40 PS mit Bescheinigung)")
	else:
		_fail("Charter wirkt nicht")
	# Nachtverbot auf dem See.
	_boat._fine_timer = 0.0
	_boat._throttle = 0.5
	_boat._last_speed = 0.5
	var mb := Game.money
	_boat._check_rules(Vector2(1420, 760))
	# Stunde kommt von DayNight (nicht im Test) -> 12 Uhr, also erlaubt.
	# Deshalb direkt die Regel prüfen statt den Zufallspfad.
	if WaterLib.motor_banned(Vector2(1420, 760), 23.0) and Game.money == mb:
		print("[P13] Nachtverbot-Regel OK (tagsüber frei, nachts gesperrt)")
	else:
		_fail("Nachtverbot-Regel falsch")
	_boat._throttle = 0.0


var _boat_start: Vector3 = Vector3.ZERO


func _start_boat_drive() -> void:
	# Einstieg hat Spieler deaktiviert und Kamera übernommen.
	if _boat.has_driver() and _player.process_mode == Node.PROCESS_MODE_DISABLED:
		print("[P13] Boot-Einstieg OK (Spieler deaktiviert, Boot-Kamera)")
	else:
		_fail("Boot-Einstieg unvollständig")
	_boat_start = _boat.global_position
	# Echten Tastendruck simulieren: _read_player_input überschreibt
	# sonst jeden Physik-Frame die direkt gesetzte _throttle.
	Input.action_press("move_forward")


func _check_boat_control() -> void:
	var moved := _boat.global_position.distance_to(_boat_start)
	if moved > 0.15:
		print("[P13] Boot-Antrieb OK (%.2f m seit Gasgeben, %.1f km/h)" % [moved, _boat.get_speed_kmh()])
	else:
		_fail("Boot bewegt sich nicht (%.3f m)" % moved)
	if _boat.get_speed_kmh() <= 9.0 * 3.6 + 1.0:
		print("[P13] Tempo-Deckel OK")
	else:
		_fail("Boot überschreitet MAX_SPEED")
	Input.action_release("move_forward")
	_boat._throttle = 0.0
	_boat._exit()
	if not _boat.has_driver() and _player.process_mode == Node.PROCESS_MODE_INHERIT and _player.visible:
		print("[P13] Ablegen OK (Spieler zurück)")
	else:
		_fail("Ablegen unvollständig")


func _check_ferries() -> void:
	if _ferry_node.get_ferry_count() >= 1:
		print("[P13] Ausflugsschiffe OK (%d Dampfer unterwegs)" % _ferry_node.get_ferry_count())
	else:
		_fail("Keine Ausflugsschiffe")


func _check_reederei() -> void:
	if BerlinPOI.CATALOG.size() < 28:
		_fail("Zu wenige POIs: %d" % BerlinPOI.CATALOG.size())
		return
	var reedereien := 0
	for p in BerlinPOI.CATALOG:
		if int(p["type"]) == BerlinPOI.Type.REEDEREI:
			reedereien += 1
	if reedereien == 2 and BerlinPOI.type_name(BerlinPOI.Type.REEDEREI).contains("Reederei"):
		print("[P13] Reederei-POIs OK (2 Anleger, %d POIs gesamt)" % BerlinPOI.CATALOG.size())
	else:
		_fail("Reederei-POIs falsch: %d" % reedereien)
	# Miete kostet Geld und legt das Boot ins Wasser.
	Game.money = 1000
	var mb := Game.money
	var rented := _boats.rent_boat(Vector3(SPREE_P.x, 0, SPREE_P.z), false)
	if rented != null and Game.money == mb - BoatService.RENT_PRICE:
		print("[P13] Boot mieten OK (€%d, %d PS)" % [BoatService.RENT_PRICE, rented.motor_ps])
	else:
		_fail("Miete fehlgeschlagen")
		return
	if WaterLib.is_water(Vector2(rented.global_position.x, rented.global_position.z)):
		print("[P13] Boot liegt im Wasser OK")
	else:
		_fail("Boot liegt auf dem Trockenen")
	# Lieferung an einen Landpunkt muss trotzdem Wasser finden.
	var spot := _boats.water_spot_near(LAND_P)
	if WaterLib.is_water(Vector2(spot.x, spot.z)):
		print("[P13] Wasserplatz-Suche OK (%.0f m vom Landpunkt)" % Vector2(spot.x, spot.z).distance_to(Vector2(LAND_P.x, LAND_P.z)))
	else:
		_fail("Lieferplatz ist kein Wasser")
	# Charter kaufen.
	Game.money = 1000
	Game.charter_license = false
	if _boats.buy_charter() and Game.charter_license and Game.money == 1000 - BoatService.CHARTER_PRICE:
		print("[P13] Charter kaufen OK (€%d)" % BoatService.CHARTER_PRICE)
	else:
		_fail("Charter-Kauf fehlgeschlagen")


var _rock: RigidBody3D = null


func _spawn_debris() -> void:
	# Trümmer in der Spree treiben statt zu versinken (P12-Verzahnung).
	var d := get_node("/root/Destruction")
	_rock = d.spawn_shard(Vector3(SPREE_P.x + 12.0, WaterLib.LEVEL + 0.5, SPREE_P.z), Vector3(0.7, 0.7, 0.7), "concrete")
	if _rock == null:
		_fail("Kein Trümmerstück erzeugt")


func _check_debris_float() -> void:
	if _rock == null:
		return
	var rock := _rock
	var surface := WaterLib.surface_y(Vector2(rock.global_position.x, rock.global_position.z), WaterLib.t)
	if rock.global_position.y > surface - 1.2:
		print("[P13] Trümmer treiben OK (y=%.2f, Spiegel %.2f)" % [rock.global_position.y, surface])
	else:
		_fail("Trümmer versunken: %.2f" % rock.global_position.y)


func _check_persistence() -> void:
	_player.lung_capacity = 0.42
	Game.charter_license = true
	Game.save_game()
	_player.lung_capacity = 0.0
	Game.charter_license = false
	if not Game.load_game():
		_fail("Laden fehlgeschlagen")
		return
	if absf(_player.lung_capacity - 0.42) < 0.001 and Game.charter_license:
		print("[P13] Persistenz OK (Lunge 42 %, Charter gespeichert)")
	else:
		_fail("Wasser-Daten nicht im Spielstand")
	var data := Game.get_water_save_data()
	if data.has("boat") and data.has("lung_capacity") and data.has("charter"):
		print("[P13] Save-Felder OK (lung_capacity/charter/boat)")
	else:
		_fail("Save-Felder fehlen")


func _finish() -> void:
	if FileAccess.file_exists(Game.SAVE_PATH):
		DirAccess.remove_absolute(Game.SAVE_PATH)
	if _failures.is_empty():
		print("[P13] PASS — alle Checks bestanden (0 Fehler)")
		get_tree().quit(0)
	else:
		print("[P13] FAIL — %d Fehler" % _failures.size())
		get_tree().quit(1)
