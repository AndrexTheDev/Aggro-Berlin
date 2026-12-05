class_name TaxiJob
extends Node3D
## ============================================================
## TaxiJob — Taxi-Schicht / Fahrer-Nebenjob (Phase 21)
## ------------------------------------------------------------
## GTA-V-Taxi-Work: Taxi rufen (KiezFon) → DU fährst → Fahrgast abholen
## → zum Ziel → Fahrpreis + Trinkgeld. Bewertung 1–5 Sterne aus Restzeit
## + Schaden; Trinkgeld wächst mit der Serie (max 10), gute Fahrt hält
## sie, schlechte bricht sie. Aussteigen = Schichtende. Eine Wahrheit
## in TaxiLib. Muster: Jaludex/VibeTaxi-Godot (MIT) + MedicService-Pattern.
## ------------------------------------------------------------
## PERFORMANCE: 1 Taxi (SandboxVehicle) + 1 Fahrgast-NPC (Pool) nur
## während der Schicht. Erkennung = 2 Distanz-Checks pro Physik-Tick.
## ============================================================

enum State { IDLE, TO_FARE, TO_DEST }

var _state: State = State.IDLE
var _taxi: SandboxVehicle = null
var _fare_npc: NpcAI = null
var _pickup_pos: Vector3 = Vector3.ZERO
var _dest_pos: Vector3 = Vector3.ZERO
var _dest_name: String = ""
var _timer: float = 0.0
var _time_limit: float = 0.0
var _damage: int = 0
var _streak: int = 0
var _fares: int = 0
var _best_streak: int = 0
var _total_stars: int = 0
var _earnings: int = 0
var _last_stars: int = 0
var _player: PlayerController = null
var _rng := RandomNumberGenerator.new()
var _canvas: CanvasLayer = null
var _label: Label = null


func _ready() -> void:
	add_to_group("taxi_job")
	_rng.seed = 424242
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	_build_hud()


func _build_hud() -> void:
	_canvas = CanvasLayer.new()
	_canvas.layer = 12
	add_child(_canvas)
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 16)
	_label.position = Vector2(20, 330)
	_label.visible = false
	_canvas.add_child(_label)


## Vom KiezFon-Kontakt „Taxi-Schicht" (service: taxi_job) gerufen.
func start() -> void:
	if _state != State.IDLE:
		Game.show_hint("Taxi-Schicht läuft schon — erst aussteigen", 1.8)
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as PlayerController
	if _player == null:
		return
	_streak = 0
	_spawn_taxi()
	_next_fare()
	_label.visible = true
	Game.show_hint("Taxi-Schicht! Fahrgast abholen (grün) → Ziel. Schnell & sauber = mehr Trinkgeld.", 3.5)


func _spawn_taxi() -> void:
	if _taxi != null and is_instance_valid(_taxi):
		_taxi.queue_free()
	_taxi = SandboxVehicle.new()
	_taxi.vehicle_id = "taxi_job"
	_taxi.name = "SchichtTaxi"
	var host := get_tree().current_scene
	if host == null:
		host = get_parent()
	host.add_child(_taxi)
	_taxi.global_position = _player.global_position + Vector3(4.0, 0.8, 0)
	_taxi.set_paint(Color(0.87, 0.78, 0.55))   # Taxi-Beige
	# Dach-Schild (prozedural).
	var sign := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.7, 0.22, 0.3)
	sign.mesh = bm
	sign.material_override = MatLib.get_mat("poi_dark")
	sign.position = Vector3(0, 1.5, 0.2)
	_taxi.add_child(sign)
	# Schaden zählen: Aufprall über Tempo-Schwelle.
	_taxi.body_entered.connect(_on_taxi_hit)
	_taxi.on_interact(_player)


func _on_taxi_hit(_body: Node) -> void:
	if _taxi != null and _taxi.get_speed() > TaxiLib.CRASH_SPEED:
		_damage += 1


func _next_fare() -> void:
	_cleanup_fare()
	_pickup_pos = TaxiLib.pickup_pos(_player.global_position, _rng)
	_spawn_fare_npc()
	_damage = 0
	_state = State.TO_FARE
	_update_label()


func _spawn_fare_npc() -> void:
	var pool := get_tree().get_first_node_in_group("npc_pool") as NpcPool
	if pool == null:
		return
	_fare_npc = pool.spawn_npc(_pickup_pos)
	_fare_npc.state = NpcAI.State.ALLTAG


func _pickup() -> void:
	# Fahrgast "steigt ein": aus dem Pool lösen + verstecken.
	_cleanup_fare()
	# Ziel: ein POI 150–600 m vom Abholpunkt.
	var dest := _pick_dest()
	_dest_pos = BerlinPOI.door_pos(dest)
	_dest_name = str(dest.get("name", "Ziel"))
	var d := _pickup_pos.distance_to(_dest_pos)
	_time_limit = TaxiLib.time_for_distance(d)
	_timer = _time_limit
	_state = State.TO_DEST
	Game.show_hint("Fahrgast an Bord! → %s (%.0f s)" % [_dest_name, _time_limit], 2.5)
	_update_label()


func _pick_dest() -> Dictionary:
	var best: Dictionary = {}
	var best_d := 0.0
	for p in BerlinPOI.CATALOG:
		var d := _pickup_pos.distance_to(p["pos"] as Vector3)
		if d > 150.0 and d < 600.0 and d > best_d:
			best_d = d
			best = p
	if best.is_empty():
		best = BerlinPOI.nearest(_pickup_pos)
	return best


func _deliver() -> void:
	var ratio := clampf(_timer / maxf(_time_limit, 0.001), 0.0, 1.0)
	var star_rating := TaxiLib.stars(ratio, _damage)
	var fare := TaxiLib.fare_for_distance(_pickup_pos.distance_to(_dest_pos))
	var tip := TaxiLib.tip_final(_streak, ratio, _damage)
	var total := fare + tip
	Game.add_money(total)
	_fares += 1
	_earnings += total
	_total_stars += star_rating
	_last_stars = star_rating
	_streak = TaxiLib.streak_after(_streak, star_rating)
	_best_streak = maxi(_best_streak, _streak)
	Game.show_mission_passed("Taxi-Fahrt", "%d Sterne  ·  € %d + € %d Trinkgeld  ·  Serie %d" % [
		star_rating, fare, tip, _streak])
	_next_fare()


func _physics_process(delta: float) -> void:
	if _state == State.IDLE:
		return
	# Aussteigen = Schichtende (Statistik bleibt).
	if _taxi == null or not is_instance_valid(_taxi) or not _taxi.is_driven():
		_end_shift("Ausgestiegen — Schicht beendet")
		return
	var tpos := _taxi.global_position
	if _state == State.TO_FARE:
		if tpos.distance_to(_pickup_pos) <= TaxiLib.PICKUP_RADIUS:
			_pickup()
	elif _state == State.TO_DEST:
		_timer -= delta
		if _timer <= 0.0:
			Game.show_hint("Fahrgast abgesprungen — zu langsam! Serie zurückgesetzt", 2.5)
			_streak = 0
			_next_fare()
			return
		if tpos.distance_to(_dest_pos) <= TaxiLib.DELIVER_RADIUS:
			_deliver()
	_update_label()


func _end_shift(reason: String) -> void:
	Game.show_hint("%s  ·  %d Fahrten  ·  € %d" % [reason, _fares, _earnings], 3.5)
	_cleanup_fare()
	_state = State.IDLE
	_label.visible = false


func _cleanup_fare() -> void:
	var pool := get_tree().get_first_node_in_group("npc_pool") as NpcPool
	if _fare_npc != null and is_instance_valid(_fare_npc) and pool != null:
		pool.release(_fare_npc)
		_fare_npc.process_mode = Node.PROCESS_MODE_DISABLED
		_fare_npc.visible = false
	_fare_npc = null


func _update_label() -> void:
	if _state == State.TO_FARE:
		_label.text = "Taxi-Schicht: Fahrgast abholen  ·  Serie %d  ·  %d Fahrten" % [_streak, _fares]
	elif _state == State.TO_DEST:
		_label.text = "Taxi-Schicht: → %s  ·  %.0f s  ·  Serie %d" % [_dest_name, _timer, _streak]


# ------------------------------------------------------------
# Persistenz + Test-/Status-Getter
# ------------------------------------------------------------

func get_save_data() -> Dictionary:
	return {"fares": _fares, "best_streak": _best_streak,
		"total_stars": _total_stars, "earnings": _earnings}


func load_save_data(d: Dictionary) -> void:
	_fares = int(d.get("fares", 0))
	_best_streak = int(d.get("best_streak", 0))
	_total_stars = int(d.get("total_stars", 0))
	_earnings = int(d.get("earnings", 0))


func get_state() -> State:
	return _state


func get_taxi() -> SandboxVehicle:
	return _taxi


func get_pickup_pos() -> Vector3:
	return _pickup_pos


func get_dest_pos() -> Vector3:
	return _dest_pos


func get_streak() -> int:
	return _streak


func get_fares() -> int:
	return _fares


func get_best_streak() -> int:
	return _best_streak


func get_last_stars() -> int:
	return _last_stars


func get_avg_stars() -> float:
	if _fares <= 0:
		return 0.0
	return float(_total_stars) / float(_fares)


func get_earnings() -> int:
	return _earnings


func is_active() -> bool:
	return _state != State.IDLE


## Test-Hooks.
func force_pickup() -> void:
	if _state == State.TO_FARE:
		_pickup()


func force_deliver() -> void:
	if _state == State.TO_DEST:
		_deliver()
