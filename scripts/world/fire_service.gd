class_name FireService
extends Node3D
## ============================================================
## FireService — Feuerwehr-Leitstelle / Firefighter (Phase 19)
## ------------------------------------------------------------
## GTA-SA-Firefighter: Feuerwehrwagen rufen (KiezFon), Feuer mit der
## Wasserkanone (LMB halten) löschen, Zeitlimit + Zeitbonus pro Feuer.
## Belohnung 50×(L+1)², jede Stufe mehr Feuer. Fehlschlag bei Timeout
## oder Aussteigen. Eine Wahrheit in FireLib.
## ------------------------------------------------------------
## PERFORMANCE: 1 Feuerwehrwagen + N Feuer (prozedurale Kegel) nur
## während des Jobs. Wasserstrahl = EINE dünne Box. Erkennung = 1
## Distanz-Check pro Tick. Keine GPU-Partikel, keine Licht-Quellen.
## ============================================================

enum State { IDLE, ACTIVE }

var _state: State = State.IDLE
var _level: int = 1
var _timer: float = 0.0
var _fires: Array[SandboxFire] = []
var _truck: SandboxVehicle = null
var _player: PlayerController = null
var _extinguished: int = 0
var _best_level: int = 0
var _rng := RandomNumberGenerator.new()
var _stream: MeshInstance3D = null
var _canvas: CanvasLayer = null
var _label: Label = null
var _spread_clock: float = 0.0   # Phase 22: Ausbreitungs-Takt
var _spreads: int = 0            # Phase 22: wie oft ausgebreitet (Statistik)
# Phase 27: Drehleiter (LadderLib) — Stufe 0–3, Taste L (landing_gear).
var _ladder_level: int = 0
var _ladder_mi: MeshInstance3D = null


func _ready() -> void:
	add_to_group("fire_service")
	_rng.seed = 797979
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	_build_hud()
	_build_stream()


func _build_hud() -> void:
	_canvas = CanvasLayer.new()
	_canvas.layer = 12
	add_child(_canvas)
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 16)
	_label.position = Vector2(20, 240)
	_label.visible = false
	_canvas.add_child(_label)


func _build_stream() -> void:
	_stream = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.18, 0.18, 1.0)
	_stream.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.3, 0.6, 1.0, 0.8)
	m.emission_enabled = true
	m.emission = Color(0.3, 0.6, 1.0)
	m.emission_energy_multiplier = 0.8
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_stream.material_override = m
	_stream.visible = false
	_stream.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_stream)


## Vom KiezFon-Kontakt „Feuerwehr-Leitstelle" (service: fire) gerufen.
func start() -> void:
	if _state != State.IDLE:
		Game.show_hint("Feuerwehr-Einsatz läuft schon", 1.8)
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as PlayerController
	if _player == null:
		return
	var race := get_tree().get_first_node_in_group("race_system")
	if race != null and race.has_method("is_active") and race.call("is_active"):
		Game.show_hint("Erst das Rennen beenden — dann brennt's wieder", 2.2)
		return
	_level = 1
	_spawn_truck()
	_spawn_fires()
	_timer = FireLib.time_for_level(_level)
	_spread_clock = 0.0
	_state = State.ACTIVE
	_label.visible = true
	_update_label()
	Game.show_hint("Feuerwehr! Fahr zu den Bränden (orange) und halte [LMB] = Wasserkanone", 4.0)


func _spawn_truck() -> void:
	if _truck != null and is_instance_valid(_truck):
		_truck.queue_free()
	_truck = SandboxVehicle.new()
	_truck.vehicle_id = "lfw"
	_truck.name = "LFW"
	var host := get_tree().current_scene
	if host == null:
		host = get_parent()
	host.add_child(_truck)
	_truck.global_position = _player.global_position + Vector3(4.0, 0.8, 0)
	_truck.set_paint(Color(0.8, 0.08, 0.06))
	# Phase 27: Funktionale Drehleiter (LadderLib) statt starrer Deko —
	# EIN Mesh, telescoping pro Stufe, Taste L schaltet durch.
	_ladder_level = 0
	_ladder_mi = MeshInstance3D.new()
	_ladder_mi.name = "Drehleiter"
	_ladder_mi.material_override = MatLib.get_mat("gunmetal")
	_truck.add_child(_ladder_mi)
	_rebuild_ladder()
	_truck.on_interact(_player)


## Leiter-Mesh neu bauen: Basis-Segment + je Stufe ein ausgefahrenes,
## angehobenes Segment (rein prozedural, 1 Surface, kein Tick).
func _rebuild_ladder() -> void:
	if _ladder_mi == null:
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(0, 1.55, -0.3)), Vector3(0.3, 0.15, 3.4))
	for i in _ladder_level:
		var pitch := Basis(Vector3.RIGHT, deg_to_rad(-12.0 * float(i + 1)))
		var at := Vector3(0, 1.62 + 0.5 * float(i), -0.6 - 0.45 * float(i))
		WorldStreamer._append_box(st, Transform3D(pitch, at), Vector3(0.24, 0.12, 3.0))
	_ladder_mi.mesh = st.commit()


## Phase 27: Leiter-Stufe setzen (0–3): höherer Sprüh-Ursprung + Reichweite.
func set_ladder(level: int) -> void:
	_ladder_level = clampi(level, 0, LadderLib.MAX_LEVEL)
	_rebuild_ladder()
	Game.show_hint("Drehleiter Stufe %d — Reichweite %.0f m (G = nächste Stufe)" % [_ladder_level, LadderLib.spray_range(_ladder_level)], 2.0)


func get_ladder_level() -> int:
	return _ladder_level


func _spawn_fires() -> void:
	_clear_fires()
	var n := FireLib.fires_for_level(_level)
	for i in n:
		var f := SandboxFire.new()
		add_child(f)
		f.global_position = FireLib.fire_pos(_player.global_position, _rng)
		_fires.append(f)


func is_active() -> bool:
	return _state != State.IDLE


func _physics_process(delta: float) -> void:
	if _state == State.IDLE:
		return
	if _truck == null or not is_instance_valid(_truck) or not _truck.is_driven():
		_fail("Feuerwehrwagen verlassen — Einsatz abgebrochen")
		return
	_timer -= delta
	if _timer <= 0.0:
		_fail("Zeit abgelaufen — Einsatz abgebrochen")
		return
	# Phase 27: Drehleiter durchschalten (G — sonst nur Flugzeug-Fahrwerk).
	if Input.is_action_just_pressed("landing_gear"):
		set_ladder(LadderLib.next_level(_ladder_level))
	var spraying := Input.is_action_pressed("throw")
	if spraying:
		_spray(delta)
	else:
		_stream.visible = false
	# Phase 22: Ausgebrannte Fahrzeug-Brände aus der Liste werfen.
	var i := _fires.size() - 1
	while i >= 0:
		var f := _fires[i]
		if f == null or not is_instance_valid(f) or f.is_out():
			_fires.remove_at(i)
		i -= 1
	# Phase 22: Feuer breitet sich aus (hart budgetiert in FireLib).
	_spread_clock += delta
	if _spread_clock >= FireLib.SPREAD_INTERVAL:
		_spread_clock = 0.0
		_spread_fire()
	if _fires.is_empty():
		_level_complete()
		return
	_update_label()


## Phase 22: Ältester Herd breitet sich aus — bevorzugt auf ein nahes
## Fahrzeug (Brand wandert mit, brennt nach 30 s aus), sonst Bodenpunkt.
func _spread_fire() -> void:
	if _fires.size() >= FireLib.MAX_TOTAL_FIRES:
		return
	var src: SandboxFire = null
	for f in _fires:
		if f != null and is_instance_valid(f) and FireLib.can_spread(f.generation, _fires.size()):
			src = f
			break
	if src == null:
		return
	var gen := src.generation + 1
	# Nahes, unbesetztes Fahrzeug finden (nicht der eigene Wagen).
	var victim: Node3D = null
	for v in get_tree().get_nodes_in_group("vehicle"):
		var vn := v as Node3D
		if vn == null or vn == _truck or vn is SandboxTank:
			continue
		if vn.has_method("is_driven") and vn.call("is_driven"):
			continue
		if vn.has_method("has_driver") and vn.call("has_driver"):
			continue
		if vn.global_position.distance_to(src.global_position) > FireLib.SPREAD_RADIUS:
			continue
		var busy := false
		for ch in vn.get_children():
			if ch is SandboxFire:
				busy = true
				break
		if not busy:
			victim = vn
			break
	var nf := SandboxFire.new()
	nf.generation = gen
	if victim != null:
		nf.burn_out = FireLib.VEHICLE_BURNOUT
		victim.add_child(nf)
		nf.position = Vector3(0, 0.8, 0)
	else:
		add_child(nf)
		nf.global_position = FireLib.spread_pos(src.global_position, _rng)
	_fires.append(nf)
	_spreads += 1
	Game.show_hint("Feuer breitet sich aus! (%d Brände)" % _fires.size(), 2.0)


## Wasserkanone: nächstes Feuer in Reichweite löschen.
func _spray(delta: float) -> void:
	var apos := _truck.global_position
	var best: SandboxFire = null
	var best_d := LadderLib.spray_range(_ladder_level)
	for f in _fires:
		if f == null or not is_instance_valid(f) or f.is_out():
			continue
		var d := f.global_position.distance_to(apos)
		if d <= best_d:
			best_d = d
			best = f
	if best == null:
		_stream.visible = false
		return
	# Wasserstrahl zeigen (dünne Box vom Leiter-Kopf zum Feuer).
	_show_stream(apos + Vector3(0, LadderLib.spray_height(_ladder_level), 0), best.global_position + Vector3(0, 0.8, 0))
	if best.take_water(FireLib.EXTINGUISH_RATE * delta):
		_fires.erase(best)
		best.queue_free()
		_extinguished += 1
		_timer += FireLib.TIME_BONUS
		Game.show_hint("Feuer gelöscht! +%.0f s  (noch %d)" % [FireLib.TIME_BONUS, _fires.size()], 1.8)


func _show_stream(from: Vector3, to: Vector3) -> void:
	var mid := (from + to) * 0.5
	var dist := from.distance_to(to)
	_stream.visible = true
	_stream.global_position = mid
	_stream.look_at(to, Vector3.UP)
	_stream.scale = Vector3(1.0, 1.0, maxf(dist, 0.1))


func _level_complete() -> void:
	var reward := FireLib.reward_for_level(_level)
	Game.add_money(reward)
	_best_level = maxi(_best_level, _level)
	Game.show_mission_passed("Feuerwehr Stufe %d" % _level, "+€ %d  ·  alle Feuer aus" % reward)
	_level += 1
	_spawn_fires()
	_timer = FireLib.time_for_level(_level)
	_update_label()


func _fail(reason: String) -> void:
	Game.show_hint(reason, 3.0)
	_clear_fires()
	_stream.visible = false
	_state = State.IDLE
	_level = 1
	_spread_clock = 0.0
	_label.visible = false


func _clear_fires() -> void:
	for f in _fires:
		if f != null and is_instance_valid(f):
			f.queue_free()
	_fires.clear()


func _update_label() -> void:
	_label.text = "Feuerwehr L%d: %d Feuer  ·  %.0f s" % [_level, _fires.size(), _timer]


# ------------------------------------------------------------
# Persistenz + Test-/Status-Getter
# ------------------------------------------------------------

func get_save_data() -> Dictionary:
	return {"extinguished": _extinguished, "best_level": _best_level}


func load_save_data(d: Dictionary) -> void:
	_extinguished = int(d.get("extinguished", 0))
	_best_level = int(d.get("best_level", 0))


func get_state() -> State:
	return _state


func get_level() -> int:
	return _level


func get_fire_count() -> int:
	return _fires.size()


func get_extinguished() -> int:
	return _extinguished


func get_best_level() -> int:
	return _best_level


func get_truck() -> SandboxVehicle:
	return _truck


func is_active() -> bool:
	return _state != State.IDLE


## Phase 22: Test-/Status-Getter für die Ausbreitung.
func get_spread_count() -> int:
	return _spreads


func get_fires() -> Array[SandboxFire]:
	return _fires


## Phase 22: Test-Hook — Ausbreitungs-Takt sofort auslösen.
func force_spread_tick() -> void:
	if _state == State.ACTIVE:
		_spread_fire()
