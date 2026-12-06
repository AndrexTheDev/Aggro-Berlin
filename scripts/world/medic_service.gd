class_name MedicService
extends Node3D
## ============================================================
## MedicService — Rettungsleitstelle / Paramedic (Phase 18)
## ------------------------------------------------------------
## GTA-Paramedic: Krankenwagen rufen (KiezFon), Patient abholen,
## ins Krankenhaus liefern — alles im Zeitlimit. Belohnung 50×Level²,
## jede Stufe ein Patient weiter weg. Fehlschlag bei Timeout oder
## Aussteigen. Eine Wahrheit in MedicLib.
## Muster: the-game-of-life (MIT, Taxi abholen→liefern) + TaxiService.
## ------------------------------------------------------------
## PERFORMANCE: 1 Krankenwagen + 1 Patienten-NPC (aus dem Pool) nur
## während des Jobs. Erkennung = 2 Distanz-Checks pro Physik-Tick.
## ============================================================

enum State { IDLE, TO_PATIENT, TO_HOSPITAL }

var _state: State = State.IDLE
var _level: int = 1
var _timer: float = 0.0
var _patient: NpcAI = null
var _ambulance: SandboxVehicle = null
var _hospital: Dictionary = {}
var _hospital_pos: Vector3 = Vector3.ZERO
var _patient_pos: Vector3 = Vector3.ZERO
var _rescued: int = 0
var _best_level: int = 0
var _player: PlayerController = null
var _rng := RandomNumberGenerator.new()
var _canvas: CanvasLayer = null
var _label: Label = null


func _ready() -> void:
	add_to_group("medic_service")
	_rng.seed = 585858
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	_build_hud()


func _build_hud() -> void:
	_canvas = CanvasLayer.new()
	_canvas.layer = 12
	add_child(_canvas)
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 16)
	_label.position = Vector2(20, 210)
	_label.visible = false
	_canvas.add_child(_label)


## Vom KiezFon-Kontakt „Rettungsleitstelle" (service: medic) gerufen.
func start() -> void:
	if _state != State.IDLE:
		Game.show_hint("Rettungsdienst läuft schon — erst abschließen", 1.8)
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as PlayerController
	if _player == null:
		return
	_hospital = _nearest_hospital()
	if _hospital.is_empty():
		Game.show_hint("Kein Krankenhaus gefunden", 2.0)
		return
	_hospital_pos = BerlinPOI.door_pos(_hospital)
	_level = 1
	_spawn_ambulance()
	_spawn_patient()
	_timer = MedicLib.time_for_level(_level)
	_state = State.TO_PATIENT
	_label.visible = true
	_update_label()
	Game.show_hint("Rettungsdienst! Patient abholen (blau) → Charité. Zeit läuft!", 3.5)


func _nearest_hospital() -> Dictionary:
	var best: Dictionary = {}
	var best_d := 1e9
	for p in BerlinPOI.CATALOG:
		if int(p["type"]) != BerlinPOI.Type.KRANKENHAUS:
			continue
		var d := (p["pos"] as Vector3).distance_to(_player.global_position)
		if d < best_d:
			best_d = d
			best = p
	return best


func _spawn_ambulance() -> void:
	if _ambulance != null and is_instance_valid(_ambulance):
		_ambulance.queue_free()
	_ambulance = SandboxVehicle.new()
	_ambulance.vehicle_id = "rtw"
	_ambulance.name = "RTW"
	var host := get_tree().current_scene
	if host == null:
		host = get_parent()
	host.add_child(_ambulance)
	_ambulance.global_position = _player.global_position + Vector3(4.0, 0.8, 0)
	_ambulance.set_paint(Color(0.95, 0.95, 0.95))
	# Rotes Kreuz auf dem Dach (prozedural, kein Asset).
	var cross := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.9, 0.12, 0.3)
	cross.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.85, 0.1, 0.1)
	m.emission_enabled = true
	m.emission = Color(0.85, 0.1, 0.1)
	m.emission_energy_multiplier = 0.5
	cross.material_override = m
	cross.position = Vector3(0, 1.5, 0)
	_ambulance.add_child(cross)
	# Fahrer steigt sofort ein (wie beim Taxi: du bist der Fahrer).
	_ambulance.on_interact(_player)


func _spawn_patient() -> void:
	var pool := get_tree().get_first_node_in_group("npc_pool") as NpcPool
	if pool == null:
		return
	_patient_pos = MedicLib.patient_pos(_player.global_position, _rng)
	_patient = pool.spawn_npc(_patient_pos)
	_patient.state = NpcAI.State.ALLTAG


func _physics_process(delta: float) -> void:
	if _state == State.IDLE:
		return
	# Aussteigen = Fehlschlag (GTA-Regel).
	if _ambulance == null or not is_instance_valid(_ambulance) or not _ambulance.is_driven():
		_fail("Krankenwagen verlassen — Einsatz abgebrochen")
		return
	_timer -= delta
	if _timer <= 0.0:
		_fail("Zeit abgelaufen — Einsatz abgebrochen")
		return
	var apos := _ambulance.global_position
	if _state == State.TO_PATIENT:
		if _patient != null and is_instance_valid(_patient) and _patient.is_dead():
			_fail("Patient tot — Einsatz abgebrochen")
			return
		if apos.distance_to(_patient_pos) <= MedicLib.PICKUP_RADIUS:
			_pickup()
	elif _state == State.TO_HOSPITAL:
		if apos.distance_to(_hospital_pos) <= MedicLib.DELIVER_RADIUS:
			_deliver()
	_update_label()


func _pickup() -> void:
	# Patient "steigt ein": aus dem Pool lösen + verstecken.
	var pool := get_tree().get_first_node_in_group("npc_pool") as NpcPool
	if _patient != null and is_instance_valid(_patient) and pool != null:
		pool.release(_patient)
		_patient.process_mode = Node.PROCESS_MODE_DISABLED
		_patient.visible = false
	_patient = null
	_state = State.TO_HOSPITAL
	_timer += MedicLib.PICKUP_BONUS
	Game.show_hint("Patient an Bord! Zur Charité (+%.0f s)" % MedicLib.PICKUP_BONUS, 2.5)


func _deliver() -> void:
	var reward := MedicLib.reward_for_level(_level)
	Game.add_money(reward)
	_rescued += 1
	_best_level = maxi(_best_level, _level)
	Game.show_mission_passed("Rettungsdienst Stufe %d" % _level, "+€ %d  ·  Patient gerettet" % reward)
	_level += 1
	_spawn_patient()
	_timer = MedicLib.time_for_level(_level)
	_state = State.TO_PATIENT
	_update_label()


func _fail(reason: String) -> void:
	Game.show_hint(reason, 3.0)
	_cleanup_patient()
	_state = State.IDLE
	_level = 1
	_label.visible = false


func _cleanup_patient() -> void:
	var pool := get_tree().get_first_node_in_group("npc_pool") as NpcPool
	if _patient != null and is_instance_valid(_patient) and pool != null:
		pool.release(_patient)
		_patient.process_mode = Node.PROCESS_MODE_DISABLED
		_patient.visible = false
	_patient = null


func _update_label() -> void:
	if _state == State.TO_PATIENT:
		_label.text = "Rettungsdienst L%d: Patient abholen  ·  %.0f s" % [_level, _timer]
	elif _state == State.TO_HOSPITAL:
		_label.text = "Rettungsdienst L%d: → Charité  ·  %.0f s" % [_level, _timer]


# ------------------------------------------------------------
# Persistenz + Test-/Status-Getter
# ------------------------------------------------------------

func get_save_data() -> Dictionary:
	return {"rescued": _rescued, "best_level": _best_level}


func load_save_data(d: Dictionary) -> void:
	_rescued = int(d.get("rescued", 0))
	_best_level = int(d.get("best_level", 0))


func get_state() -> State:
	return _state


func get_level() -> int:
	return _level


func get_timer() -> float:
	return _timer


func get_rescued() -> int:
	return _rescued


func get_best_level() -> int:
	return _best_level


func get_ambulance() -> SandboxVehicle:
	return _ambulance


func get_patient_pos() -> Vector3:
	return _patient_pos


func get_hospital_pos() -> Vector3:
	return _hospital_pos


func is_active() -> bool:
	return _state != State.IDLE
