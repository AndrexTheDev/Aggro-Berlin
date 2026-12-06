class_name FlightSchool
extends Node3D
## ============================================================
## FlightSchool — Rundflug + Präzisionssprung (Phase 17)
## ------------------------------------------------------------
## GTA-SA-Flugschule: Ringe durchfliegen (Flugzeug ODER Heli) und
## „Parachute onto Target" (aus Höhe abspringen, auf Matte landen,
## Medaille nach Distanz). Eine Wahrheit in FlightSchoolLib.
## Muster: dreed47/simworks (MIT, Flug-Ringe) — nur die Idee.
## ------------------------------------------------------------
## PERFORMANCE: 5 Torus-Ringe nur während des Rundflugs, 1 Schild,
## Erkennung = 1 Distanz-Check pro Physik-Tick (nur wenn Kurs aktiv).
## ============================================================

enum State { IDLE, RINGS, JUMP }

var _state: State = State.IDLE
var _rings: Array[MeshInstance3D] = []
var _ring_mats: Array[StandardMaterial3D] = []
var _ring_idx: int = 0
var _ring_positions: Array[Vector3] = []
var _jump_target: Vector3 = Vector3.ZERO
var _player: PlayerController = null
var _airfield: Airfield = null
var _completed: Dictionary = {}
var _canvas: CanvasLayer = null
var _label: Label = null


func _ready() -> void:
	add_to_group("flight_school")
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	_airfield = get_tree().get_first_node_in_group("airfield") as Airfield
	_build_sign()
	_build_hud()


func _build_sign() -> void:
	var sign := FlightSchoolSign.new()
	add_child(sign)
	var base := _airfield.get_helipad() if _airfield != null else global_position
	sign.global_position = base + Vector3(-9.0, 0.0, -9.0)


func _build_hud() -> void:
	_canvas = CanvasLayer.new()
	_canvas.layer = 12
	add_child(_canvas)
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 15)
	_label.position = Vector2(20, 150)
	_label.visible = false
	_canvas.add_child(_label)


## Vom Schild (E) gerufen: startet die nächste offene Challenge.
func interact() -> void:
	if _state != State.IDLE:
		Game.show_hint("Flugschule läuft schon — erst abschließen", 1.6)
		return
	if not _completed.has("rings"):
		start_ring_course()
	elif not _completed.has("jump"):
		start_jump()
	else:
		Game.show_hint("Flugschule: alle Prüfungen bestanden. Weiter so, Pilot!", 2.5)


# ------------------------------------------------------------
# Rundflug (Ringe durchfliegen)
# ------------------------------------------------------------

func start_ring_course() -> void:
	_cleanup_rings()
	_state = State.RINGS
	_ring_idx = 0
	var base := _airfield.get_helipad() if _airfield != null else global_position
	_ring_positions = FlightSchoolLib.ring_positions(base)
	for pos in _ring_positions:
		_spawn_ring(pos)
	_highlight_current()
	_label.visible = true
	_update_label()
	Game.show_hint("Rundflug: durchfliege die %d Ringe (Flugzeug oder Heli)" % FlightSchoolLib.RING_COUNT, 3.5)


func _spawn_ring(pos: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = FlightSchoolLib.RING_RADIUS - 1.5
	torus.outer_radius = FlightSchoolLib.RING_RADIUS
	torus.rings = 12
	torus.ring_segments = 20
	mi.mesh = torus
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.85, 0.2)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.85, 0.2)
	m.emission_energy_multiplier = 0.6
	mi.material_override = m
	mi.position = pos
	mi.rotation.z = PI * 0.5   # Loch zeigt entlang X (Flugrichtung)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_rings.append(mi)
	_ring_mats.append(m)


func _highlight_current() -> void:
	for i in _ring_mats.size():
		_ring_mats[i].emission_energy_multiplier = 1.8 if i == _ring_idx else 0.4


func _physics_process(_delta: float) -> void:
	if _state == State.RINGS:
		_check_rings()


func _check_rings() -> void:
	var craft := _get_player_aircraft()
	if craft == null or _ring_idx >= _ring_positions.size():
		return
	var target := _ring_positions[_ring_idx]
	if craft.global_position.distance_to(target) <= FlightSchoolLib.RING_RADIUS:
		_ring_idx += 1
		if _ring_idx >= FlightSchoolLib.RING_COUNT:
			_complete_rings()
		else:
			_highlight_current()
			_update_label()


func _get_player_aircraft() -> Node3D:
	for g in ["plane", "heli"]:
		for c in get_tree().get_nodes_in_group(g):
			var n := c as Node3D
			if n != null and n.has_method("is_driven") and n.call("is_driven"):
				return n
	return null


func _complete_rings() -> void:
	Game.add_money(FlightSchoolLib.RING_REWARD)
	_completed["rings"] = true
	Game.show_mission_passed("Flugschule: Rundflug", "+€ %d" % FlightSchoolLib.RING_REWARD)
	Game.show_hint("Rundflug geschafft! +€ %d" % FlightSchoolLib.RING_REWARD, 3.0)
	_cleanup_rings()
	_state = State.IDLE
	_label.visible = false


func _cleanup_rings() -> void:
	for r in _rings:
		if is_instance_valid(r):
			r.queue_free()
	_rings.clear()
	_ring_mats.clear()


func _update_label() -> void:
	if _state == State.RINGS:
		_label.text = "Rundflug: Ring %d/%d" % [_ring_idx + 1, FlightSchoolLib.RING_COUNT]
	elif _state == State.JUMP:
		_label.text = "Präzisionssprung: lande auf der Matte!"


# ------------------------------------------------------------
# Präzisionssprung (Parachute onto Target)
# ------------------------------------------------------------

func start_jump() -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as PlayerController
	if _player == null:
		return
	_state = State.JUMP
	_jump_target = _airfield.get_helipad() if _airfield != null else global_position
	_player.global_position = _jump_target + Vector3(0, FlightSchoolLib.JUMP_HEIGHT, 0)
	_player.velocity = Vector3.ZERO
	var ch := _player.get_parachute()
	if ch != null:
		ch.has_chute = true
		ch.enter_freefall(Vector3.ZERO)
		if not ch.touchdown.is_connected(_on_jump_touchdown):
			ch.touchdown.connect(_on_jump_touchdown)
	_label.visible = true
	_update_label()
	Game.show_hint("Präzisionssprung: lande auf der Matte! [F] öffnet den Schirm", 4.0)


## Vom parachute.touchdown-Signal gerufen: Distanz werten, Medaille geben.
func _on_jump_touchdown(_damage: float, _sink: float) -> void:
	if _state != State.JUMP or _player == null:
		return
	var dist := FlightSchoolLib.jump_distance(_player.global_position, _jump_target)
	var score := FlightSchoolLib.jump_score(dist)
	if int(score["cash"]) > 0:
		Game.add_money(int(score["cash"]))
		_completed["jump"] = true
		Game.show_mission_passed("Flugschule: Präzisionssprung", "+€ %d  ·  %s" % [int(score["cash"]), str(score["medal"])])
		Game.show_hint("Sprung: %s (+€ %d, %.1f m neben Zentrum)" % [str(score["medal"]), int(score["cash"]), dist], 3.5)
	else:
		Game.show_hint("Daneben (%.1f m) — versuch's nochmal [E]" % dist, 3.0)
	_state = State.IDLE
	_label.visible = false


# ------------------------------------------------------------
# Persistenz + Test-/Status-Getter
# ------------------------------------------------------------

func get_save_data() -> Dictionary:
	return {"completed": _completed}


func load_save_data(d: Dictionary) -> void:
	_completed = d.get("completed", {})


func get_state() -> State:
	return _state


func get_ring_idx() -> int:
	return _ring_idx


## Anzahl live geladener Ring-Meshes (Perf-Probe: nur während des Kurses > 0).
func get_ring_count() -> int:
	return _rings.size()


func is_challenge_active() -> bool:
	return _state != State.IDLE


func get_completed_count() -> int:
	return _completed.size()


func get_jump_target() -> Vector3:
	return _jump_target
