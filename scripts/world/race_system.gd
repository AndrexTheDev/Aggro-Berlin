class_name RaceSystem
extends Node3D
## ============================================================
## RaceSystem — Straßenrennen + Serien (Phase 18, KI P19, Serien P21)
## ------------------------------------------------------------
## GTA5-Street-Race: Einfahrt ins Startfeld (im Auto/Bike) startet
## Countdown + Zeitmessung. Checkpoints der Reihe nach (kein Abkürzen),
## Runden, KI-Gegner, Platzierung + Sieg-Bonus, Bestzeit persistiert.
## Phase 21: 3 wählbare Kurse (Kiez/Tempelhof/Tiergarten) + Renn-Serie
## (opt-in über KiezFon): Punkte 10/6/3 je Platz, Champion nach 3 Rennen.
## Eine Wahrheit in RaceLib. Muster: simworks/astra-racer (MIT) — nur Idee.
## ------------------------------------------------------------
## PERFORMANCE: Tore (Torus) + KI-Wagen nur während des Rennens. KI ist
## Transform-animiert (kein Physik-Body, wie Bus/Taxi). Erkennung = 1
## Distanz-Check pro Tick. Serien sind reine Zahlen (keine Extra-Geometrie).
## ============================================================

enum State { IDLE, COUNTDOWN, RUNNING }

var _state: State = State.IDLE
var _countdown: float = 0.0
var _timer: float = 0.0
var _penalty: float = 0.0
var _cp_idx: int = 0
var _lap: int = 1
var _cooldown: float = 0.0
var _start_anchor: Vector3 = Vector3.ZERO
var _best_time: float = 0.0
var _races_finished: int = 0
var _wins: int = 0
var _last_rank: int = 0
var _player: PlayerController = null
var _rings: Array[MeshInstance3D] = []
var _ring_mats: Array[StandardMaterial3D] = []
var _ai: Array[Dictionary] = []
var _ai_go: bool = false
var _canvas: CanvasLayer = null
var _label: Label = null
## Phase 21: Kurs + Serie.
var _course_id: String = "kiez"
var _series_active: bool = false
var _series_idx: int = 0
var _series_points: int = 0
var _series_races: int = 0


func _ready() -> void:
	add_to_group("race_system")
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	_build_signs()
	_build_hud()


func _course() -> Dictionary:
	return RaceLib.course_data(_course_id)


func _build_signs() -> void:
	# Ein Schild je Kurs-Startfeld (damit alle Kurse auffindbar sind).
	for id in RaceLib.course_ids():
		var c := RaceLib.course_data(str(id))
		var sign := RaceSign.new()
		add_child(sign)
		sign.global_position = (c["start"] as Vector3) + Vector3(7.0, 0.0, 7.0)


func _build_hud() -> void:
	_canvas = CanvasLayer.new()
	_canvas.layer = 12
	add_child(_canvas)
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 16)
	_label.position = Vector2(20, 180)
	_label.visible = false
	_canvas.add_child(_label)


## Phase 19: Kein Renn-Start, während Feuerwehr/Rettung im Einsatz sind.
func _service_busy() -> bool:
	for g in ["fire_service", "medic_service"]:
		var s := get_tree().get_first_node_in_group(g)
		if s != null and s.has_method("is_active") and s.call("is_active"):
			return true
	return false


func _driven_vehicle() -> Node3D:
	for v in get_tree().get_nodes_in_group("vehicle"):
		var n := v as Node3D
		if n != null and n.has_method("is_driven") and n.call("is_driven"):
			return n
	return null


func _physics_process(delta: float) -> void:
	if _cooldown > 0.0:
		_cooldown -= delta
	match _state:
		State.IDLE:
			if _cooldown <= 0.0 and not _service_busy():
				var v := _driven_vehicle()
				if v != null and v.global_position.distance_to(_course()["start"] as Vector3) <= RaceLib.START_RADIUS:
					_start_countdown(v)
		State.COUNTDOWN:
			_countdown -= delta
			_update_label()
			if _countdown <= 0.0:
				_begin_running()
		State.RUNNING:
			_tick_race(delta)


func _start_countdown(v: Node3D) -> void:
	_state = State.COUNTDOWN
	_countdown = RaceLib.COUNTDOWN
	_timer = 0.0
	_penalty = 0.0
	_cp_idx = 0
	_lap = 1
	_ai_go = false
	_start_anchor = v.global_position
	_spawn_gates()
	_spawn_ai()
	_highlight_current()
	_label.visible = true
	_update_label()
	var c := _course()
	Game.show_hint("%s: %d Runden gegen %d Gegner! 3…2…1… (nicht vor GO rollen)" % [
		str(c["name"]), int(c["laps"]), int(c["ai_count"])], 3.0)


func _begin_running() -> void:
	var v := _driven_vehicle()
	if v == null:
		_abort("Kein Fahrzeug — Rennen abgebrochen")
		return
	var moved := v.global_position.distance_to(_start_anchor)
	_penalty = RaceLib.jump_start_penalty(moved)
	_state = State.RUNNING
	_timer = 0.0
	_ai_go = true
	if _penalty > 0.0:
		Game.show_hint("Frühstart! +%.0f s Strafe" % _penalty, 2.0)
	_update_label()


func _tick_race(delta: float) -> void:
	var v := _driven_vehicle()
	if v == null:
		_abort("Ausgestiegen — Rennen abgebrochen")
		return
	_timer += delta
	_update_ai(delta)
	var c := _course()
	if _timer > float(c["max_time"]):
		_abort("Zeitlimit — Rennen abgebrochen")
		return
	var cps: Array = c["course"]
	var target: Vector3 = cps[_cp_idx]
	if v.global_position.distance_to(target) <= RaceLib.CHECKPOINT_RADIUS:
		_cp_idx += 1
		if _cp_idx >= cps.size():
			if _lap >= int(c["laps"]):
				_finish()
				return
			_lap += 1
			_cp_idx = 0
			Game.show_hint("Runde %d/%d!" % [_lap, int(c["laps"])], 1.8)
		_highlight_current()
	_update_label()


func _finish() -> void:
	var total := _timer + _penalty
	var score := RaceLib.medal_for_time_for(_course_id, total)
	var cash := int(score["cash"])
	var rank := 1
	for a in _ai:
		if float(a["progress"]) > RaceLib.total_distance_for(_course_id):
			rank += 1
	_last_rank = rank
	if rank == 1:
		cash += RaceLib.WIN_BONUS
		_wins += 1
	_races_finished += 1
	if cash > 0:
		Game.add_money(cash)
	if _best_time <= 0.0 or total < _best_time:
		_best_time = total
		Game.show_hint("Neue Bestzeit: %.1f s!" % total, 3.0)
	Game.show_mission_passed(str(_course()["name"]), "Platz %d  ·  %.1f s  ·  %s  ·  +€ %d" % [
		rank, total, str(score["medal"]), cash])
	# Phase 21: Serienwertung (nur wenn Serie aktiv).
	if _series_active:
		_score_series(rank)
	_cleanup_gates()
	_free_ai()
	_state = State.IDLE
	_cooldown = RaceLib.COOLDOWN
	_label.visible = false


func _score_series(rank: int) -> void:
	_series_points += RaceLib.series_points_for_rank(rank)
	_series_races += 1
	if _series_races >= RaceLib.SERIES_ORDER.size():
		# Serie komplett → Champion oder Trostpflaster, dann Reset.
		if _series_points >= RaceLib.SERIES_WIN_POINTS:
			Game.add_money(RaceLib.SERIES_BONUS)
			Game.show_mission_passed("Renn-Serie: CHAMPION!", "%d Punkte  ·  +€ %d" % [
				_series_points, RaceLib.SERIES_BONUS])
		else:
			Game.add_money(RaceLib.SERIES_PARTICIPATION)
			Game.show_hint("Serie beendet: %d Punkte — +€ %d Teilnahme" % [
				_series_points, RaceLib.SERIES_PARTICIPATION], 3.5)
		_series_points = 0
		_series_races = 0
		_series_idx = 0
		_series_active = false
		_course_id = "kiez"
	else:
		_series_idx = (_series_idx + 1) % RaceLib.SERIES_ORDER.size()
		_course_id = str(RaceLib.SERIES_ORDER[_series_idx])
		Game.show_hint("Serie: %d/%d Rennen  ·  %d Punkte  ·  nächster Kurs: %s" % [
			_series_races, RaceLib.SERIES_ORDER.size(), _series_points,
			str(_course()["name"])], 4.0)


func _abort(reason: String) -> void:
	Game.show_hint(reason, 2.5)
	_cleanup_gates()
	_free_ai()
	_state = State.IDLE
	_cooldown = RaceLib.COOLDOWN
	_label.visible = false


# ------------------------------------------------------------
# Tore (prozedurale Torus-Gates, nur während des Rennens)
# ------------------------------------------------------------

func _spawn_gates() -> void:
	_cleanup_gates()
	var c := _course()
	var prev: Vector3 = c["start"]
	for cp in (c["course"] as Array):
		var cpv := cp as Vector3
		var dir := cpv - prev
		dir.y = 0.0
		if dir.length() < 0.01:
			dir = Vector3.FORWARD
		dir = dir.normalized()
		var mi := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = RaceLib.CHECKPOINT_RADIUS - 2.0
		torus.outer_radius = RaceLib.CHECKPOINT_RADIUS
		torus.rings = 10
		torus.ring_segments = 18
		mi.mesh = torus
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.2, 0.7, 1.0)
		m.emission_enabled = true
		m.emission = Color(0.2, 0.7, 1.0)
		m.emission_energy_multiplier = 0.5
		mi.material_override = m
		mi.position = cpv + Vector3(0, 3.0, 0)
		mi.transform.basis = Basis(Quaternion(Vector3.UP, dir))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_rings.append(mi)
		_ring_mats.append(m)
		prev = cpv


func _highlight_current() -> void:
	for i in _ring_mats.size():
		_ring_mats[i].emission_energy_multiplier = 1.8 if i == _cp_idx else 0.35


func _cleanup_gates() -> void:
	for r in _rings:
		if is_instance_valid(r):
			r.queue_free()
	_rings.clear()
	_ring_mats.clear()


# ------------------------------------------------------------
# KI-Gegner (Transform-animiert, kein Physik-Body)
# ------------------------------------------------------------

func _spawn_ai() -> void:
	_free_ai()
	var c := _course()
	var colors := [Color(0.9, 0.5, 0.1), Color(0.6, 0.2, 0.8)]
	var n := int(c["ai_count"])
	var start: Vector3 = c["start"]
	for i in n:
		var node := _build_ai_car(colors[i % colors.size()])
		add_child(node)
		node.global_position = start + Vector3(float(i + 1) * 2.5 - 3.0, 0.5, -3.0)
		_ai.append({"node": node, "progress": 0.0,
			"speed": float(c["ai_speed"]) + float(i) * RaceLib.AI_SPEED_VAR * 0.5})


func _build_ai_car(col: Color) -> Node3D:
	var t := Node3D.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(0, 0.5, 0)), Vector3(1.8, 0.6, 4.0))
	WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(0, 1.0, 0.2)), Vector3(1.5, 0.5, 2.0))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	t.add_child(mi)
	return t


func _update_ai(delta: float) -> void:
	if not _ai_go:
		return
	for a in _ai:
		a["progress"] = float(a["progress"]) + float(a["speed"]) * delta
		var node := a["node"] as Node3D
		if node == null or not is_instance_valid(node):
			continue
		var d := float(a["progress"])
		node.global_position = RaceLib.point_at_distance_for(_course_id, d) + Vector3(0, 0.5, 0)
		var dir := RaceLib.dir_at_distance_for(_course_id, d)
		node.rotation.y = atan2(-dir.z, dir.x) + PI * 0.5


func _free_ai() -> void:
	for a in _ai:
		var node := a["node"] as Node3D
		if node != null and is_instance_valid(node):
			node.queue_free()
	_ai.clear()
	_ai_go = false


func _update_label() -> void:
	var c := _course()
	var race_name := str(c["name"])
	if _state == State.COUNTDOWN:
		_label.text = "%s: %d…" % [race_name, int(ceil(_countdown))]
	elif _state == State.RUNNING:
		_label.text = "%s: Runde %d/%d  ·  Tor %d/%d  ·  %.1f s%s" % [
			race_name, _lap, int(c["laps"]), _cp_idx + 1, (c["course"] as Array).size(), _timer,
			"  (+%.0f s)" % _penalty if _penalty > 0.0 else ""]


# ------------------------------------------------------------
# Phase 21: Serien-Start (KiezFon) + Kurswahl
# ------------------------------------------------------------

## Renn-Serie starten/fortsetzen: aktiviert die Wertung, nächster Kurs.
func start_series() -> void:
	if is_active():
		Game.show_hint("Rennen läuft schon — erst abschließen", 1.8)
		return
	_series_active = true
	_course_id = str(RaceLib.SERIES_ORDER[_series_idx])
	Game.show_hint("Renn-Serie! %d Kurse, Punkte je Platz. Nächster Start: %s" % [
		RaceLib.SERIES_ORDER.size(), str(_course()["name"])], 4.0)


## Kurs direkt setzen (Test/Debug).
func set_course(id: String) -> void:
	if RaceLib.COURSES.has(id):
		_course_id = id


# ------------------------------------------------------------
# Persistenz + Test-/Status-Getter
# ------------------------------------------------------------

func get_save_data() -> Dictionary:
	return {"best_time": _best_time, "finished": _races_finished, "wins": _wins,
		"course": _course_id, "series_active": _series_active,
		"series_idx": _series_idx, "series_points": _series_points, "series_races": _series_races}


func load_save_data(d: Dictionary) -> void:
	_best_time = float(d.get("best_time", 0.0))
	_races_finished = int(d.get("finished", 0))
	_wins = int(d.get("wins", 0))
	_course_id = str(d.get("course", "kiez"))
	_series_active = bool(d.get("series_active", false))
	_series_idx = int(d.get("series_idx", 0))
	_series_points = int(d.get("series_points", 0))
	_series_races = int(d.get("series_races", 0))


func get_state() -> State:
	return _state


func get_cp_idx() -> int:
	return _cp_idx


func get_lap() -> int:
	return _lap


func get_timer() -> float:
	return _timer


func get_best_time() -> float:
	return _best_time


func get_gate_count() -> int:
	return _rings.size()


func get_ai_count() -> int:
	return _ai.size()


func get_last_rank() -> int:
	return _last_rank


func get_wins() -> int:
	return _wins


func is_active() -> bool:
	return _state != State.IDLE


func get_course_id() -> String:
	return _course_id


func is_series_active() -> bool:
	return _series_active


func get_series_points() -> int:
	return _series_points


func get_series_races() -> int:
	return _series_races


func force_start(v: Node3D) -> void:
	_start_countdown(v)


func force_go() -> void:
	if _state == State.COUNTDOWN:
		_begin_running()
