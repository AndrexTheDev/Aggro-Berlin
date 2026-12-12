extends Node
## ============================================================
## Phase-84-Headless-Test: Lasso (Figuren) und Abschleppseil (Fahrzeuge)
## ------------------------------------------------------------
## Prüft: Wurf auf eine Figur (Raycast), Nachziehen bis zur Seillänge,
## Lösen, Abschleppseil am Fahrzeug, Seilriss bei zu großem Abstand,
## automatisches Lösen bei toter Figur, Eingabetaste.
## Der Test läuft auf der Startbahn (freie Fläche) und der Bereich wird vorher
## von Verkehr und Passanten geräumt — sonst könnte ein fahrendes Auto den
## Seilwurf verdecken oder den Testwagen wegschieben.
## Start: godot --headless --path . res://tests/phase84_test.tscn
## ============================================================

var _frames: int = 0
var _world: Node = null
var _player: PlayerController = null
var _lasso: LassoSystem = null
var _pool: NpcPool = null
var _npc: NpcAI = null
var _npc0: Vector3 = Vector3.ZERO
var _car: SandboxVehicle = null
var _car0: Vector3 = Vector3.ZERO
var _failures: Array[String] = []
var _done: Dictionary = {}
## Jeder Check muss sich am Ende markieren — ein Laufzeitfehler bricht die
## Funktion vorher ab und würde sonst unbemerkt als "grün" durchgehen.
const CHECKS: Array[String] = ["setup", "throw", "drag", "release", "vehicle", "break", "dead", "key"]
## Testfläche: Startbahn am Tempelhofer Feld (260 × 22 m, von Gebäuden, Bäumen
## und Props freigehalten; das Flugzeug steht am -X-Ende). Blick entlang +X.
var _spot := Vector3(220, 1.0, 0)
const YAW_EAST := -PI * 0.5


func _ready() -> void:
	print("[P84] Lade Open World …")
	_wipe_save()
	_world = load("res://scenes/world/world.tscn").instantiate()
	add_child(_world)


func _process(_delta: float) -> void:
	_frames += 1
	match _frames:
		20: _setup()
		28: _spawn_npc()
		32: _throw_npc()
		40: _drag_a()
		160: _drag_b()
		170: _release_npc()
		180: _spawn_car()
		186: _throw_car()
		192: _car_a()
		432: _car_b()
		440: _break_a()
		450: _break_b()
		460: _dead_a()
		470: _dead_b()
		480: _key()
		490: _finish()


func _wipe_save() -> void:
	var d := DirAccess.open("user://")
	if d != null and d.file_exists(Game.SAVE_PATH.get_file()):
		d.remove(Game.SAVE_PATH.get_file())


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P84] FAIL: ", msg)


func _ok(msg: String) -> void:
	print("[P84] ", msg)


func _mark(id: String) -> void:
	_done[id] = true


## Punkt auf dem Blickstrahl der Kamera, `height` m unter dem Strahl.
func _aim_point(dist: float, height: float) -> Vector3:
	var cam := _player.get_camera()
	return cam.global_position - cam.global_transform.basis.z * dist - Vector3(0, height, 0)


## Legt Verkehr und Passanten im Umkreis still (kein Prozess, keine Kollision)
## und stoppt die Verwaltungen — so verdeckt nichts den Seilwurf.
func _clear_area(center: Vector3, radius: float) -> void:
	for grp in ["traffic_manager", "npc_pool"]:
		for m in get_tree().get_nodes_in_group(grp):
			m.set_process(false)
	for grp in ["vehicle", "npc"]:
		for n in get_tree().get_nodes_in_group(grp):
			var n3 := n as Node3D
			if n3 == null or n3.global_position.distance_to(center) > radius:
				continue
			n3.set_process(false)
			n3.set_physics_process(false)
			var co := n as CollisionObject3D
			if co != null:
				co.collision_layer = 0
				co.collision_mask = 0


# ------------------------------------------------------------
# Setup + Wurf auf eine Figur
# ------------------------------------------------------------

func _setup() -> void:
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	if _player == null:
		_fail("Kein Spieler")
		return
	_lasso = _player.get_lasso_system()
	if _lasso == null:
		_fail("LassoSystem fehlt am Spieler")
		return
	var af := get_tree().get_first_node_in_group("airfield")
	if af == null or not af.has_method("get_runway_center"):
		_fail("Startbahn (Airfield) nicht gefunden")
		return
	# 5 cm über der Bahnplatte (Oberkante = Mitte + 0.25 m) — kein Fallweg.
	_spot = (af.call("get_runway_center") as Vector3) + Vector3(20.0, 0.3, 0.0)
	Game.clear_wanted()
	_clear_area(_spot, 45.0)
	_pool = NpcPool.new()
	_world.add_child(_pool)
	_player.global_position = _spot
	_player.rotation.y = YAW_EAST
	_player.velocity = Vector3.ZERO
	_ok("Setup OK (Spieler, LassoSystem, NPC-Pool, Bereich geräumt)")
	_mark("setup")


func _spawn_npc() -> void:
	if _pool == null:
		return
	# 2 m vor dem Spieler (Kamera steht in Ich-Perspektive am Kopf, der
	# Blickstrahl trifft die Figur in jedem Kameramodus).
	_npc = _pool.spawn_npc(_player.global_position - _player.global_transform.basis.z * 2.0, false, "")
	if _npc == null:
		_fail("Figur lässt sich nicht spawnen")
		return
	# Aus der Pool-Verwaltung lösen: sonst blendet der Pool die Figur beim
	# nächsten Takt als überzähligen Zivilisten aus.
	_pool.release(_npc)
	_npc0 = _npc.global_position


func _throw_npc() -> void:
	if _npc == null or _lasso == null:
		_fail("Voraussetzungen für den Wurf fehlen")
		return
	if not _lasso.throw() or not _lasso.is_active() or _lasso.get_target() != _npc \
			or _lasso.get_kind() != "npc" or not _npc.lassoed:
		_fail("Lasso trifft die Figur nicht (aktiv=%s, Ziel=%s)" % [
			str(_lasso.is_active()), str(_lasso.get_target())])
		return
	_ok("Wurf OK (Figur am Seil, Seillänge %.0f m)" % _lasso.get_length())
	_mark("throw")


# ------------------------------------------------------------
# Nachziehen + Lösen
# ------------------------------------------------------------

func _drag_a() -> void:
	# 10 m Abstand zur Figur (2 m vor dem Spieler): Seil (6 m) ist gespannt,
	# die Reißgrenze (15 m) ist weit weg.
	_player.global_position = _spot + Vector3(12, 0, 0)
	_player.velocity = Vector3.ZERO


func _drag_b() -> void:
	if _npc == null:
		_fail("Keine Figur am Seil")
		return
	var d := _player.global_position.distance_to(_npc.global_position)
	var flat := _npc.global_position   # Fallweg nach dem Spawn zählt nicht als Bewegung
	flat.y = _npc0.y
	var moved := flat.distance_to(_npc0)
	if d > LassoSystem.LEN_NPC + 1.0:
		_fail("Figur wird nicht nachgezogen (Abstand %.1f m)" % d)
		return
	if moved < 3.0:
		_fail("Figur hat sich nicht bewegt (%.1f m)" % moved)
		return
	_ok("Nachziehen OK (Abstand %.1f m, Figur %.1f m bewegt)" % [d, moved])
	_mark("drag")


func _release_npc() -> void:
	if _npc == null:
		_fail("Keine Figur zum Lösen")
		return
	if _lasso.throw() or _lasso.is_active() or _npc.lassoed:
		_fail("Lasso löst sich nicht")
		return
	_npc.queue_free()
	_npc = null
	_ok("Lösen OK (Figur wieder frei)")
	_mark("release")


# ------------------------------------------------------------
# Abschleppseil am Fahrzeug
# ------------------------------------------------------------

func _spawn_car() -> void:
	_player.global_position = _spot
	_player.velocity = Vector3.ZERO
	_car = SandboxVehicle.new()
	_car.rotation.y = YAW_EAST   # steht in Fahrtrichtung auf der Straße
	_world.add_child(_car)
	_car.global_position = _aim_point(7.0, 0.45)
	_car0 = _car.global_position


func _throw_car() -> void:
	if _car == null:
		_fail("Testfahrzeug fehlt")
		return
	if not _lasso.throw() or _lasso.get_target() != _car or _lasso.get_kind() != "vehicle":
		_fail("Abschleppseil trifft das Fahrzeug nicht (aktiv=%s, Ziel=%s)" % [
			str(_lasso.is_active()), str(_lasso.get_target())])
		return
	if not _car.towed:
		_fail("Fahrzeug steht nicht auf 'abgeschleppt'")
		return


func _car_a() -> void:
	# 19 m Abstand zum Wagen (7 m vor dem Spieler): Seil (10 m) ist gespannt,
	# die Reißgrenze (25 m) ist weit weg.
	_player.global_position = _spot + Vector3(26, 0, 0)
	_player.velocity = Vector3.ZERO


func _car_b() -> void:
	if _car == null:
		_fail("Kein Fahrzeug am Seil")
		return
	var d := _player.global_position.distance_to(_car.global_position)
	var moved := _car.global_position.distance_to(_car0)
	if d > LassoSystem.LEN_VEHICLE + 2.5:
		_fail("Fahrzeug wird nicht nachgezogen (Abstand %.1f m)" % d)
		return
	if moved < 3.0:
		_fail("Fahrzeug hat sich nicht bewegt (%.1f m)" % moved)
		return
	_ok("Abschleppseil OK (Abstand %.1f m, Wagen %.1f m bewegt)" % [d, moved])
	_mark("vehicle")


func _break_a() -> void:
	_player.global_position = _spot + Vector3(60, 0, 0)
	_player.velocity = Vector3.ZERO


func _break_b() -> void:
	if _lasso.is_active() or _car.towed:
		_fail("Seil reißt bei zu großem Abstand nicht")
		return
	if _car != null:
		_car.queue_free()
		_car = null
	_ok("Seilriss OK (bei %.0f m Abstand gelöst)" % (LassoSystem.LEN_VEHICLE * LassoSystem.BREAK_FACTOR))
	_mark("break")


# ------------------------------------------------------------
# Tote Figur + Eingabe
# ------------------------------------------------------------

func _dead_a() -> void:
	_player.global_position = _spot
	_player.velocity = Vector3.ZERO
	_npc = _pool.spawn_npc(_spot + Vector3(3, 0, 0), false, "")
	if _npc == null or not _lasso.attach(_npc, "npc") or not _lasso.is_active():
		_fail("Figur lässt sich nicht ans Seil nehmen")
		_npc = null
		return
	_pool.release(_npc)
	_npc.apply_damage(500.0, _npc.global_position, Vector3.DOWN, "bullet", false)


func _dead_b() -> void:
	if _npc == null:
		_fail("Keine Figur für den Todes-Test")
		return
	if _lasso.is_active() or _npc.lassoed:
		_fail("Seil löst sich bei toter Figur nicht")
		return
	_pool.release(_npc)
	_npc.queue_free()
	_npc = null
	_ok("Tote Figur OK (Seil automatisch gelöst)")
	_mark("dead")


func _key() -> void:
	if not InputMap.has_action("lasso"):
		_fail("Eingabeaktion lasso fehlt")
		return
	var found := false
	for ev in InputMap.action_get_events("lasso"):
		if ev is InputEventKey and (ev as InputEventKey).physical_keycode == 73:
			found = true
	if not found:
		_fail("lasso liegt nicht auf I")
		return
	var original_joypad_events: Array[InputEvent] = []
	for input_event in InputMap.action_get_events(&"lasso"):
		if input_event is InputEventJoypadButton or input_event is InputEventJoypadMotion:
			original_joypad_events.append(input_event.duplicate())
	for input_event in InputMap.action_get_events(&"lasso").duplicate():
		if input_event is InputEventJoypadButton or input_event is InputEventJoypadMotion:
			InputMap.action_erase_event(&"lasso", input_event)
	var axis_binding := InputEventJoypadMotion.new()
	axis_binding.axis = JOY_AXIS_RIGHT_X
	axis_binding.axis_value = 1.0
	axis_binding.device = -1
	InputMap.action_add_event(&"lasso", axis_binding)
	Gamepad.joypad_binding_changed.emit(&"lasso")
	_player.global_position = _spot
	_player.rotation.y = YAW_EAST
	var axis_target := _pool.spawn_npc(_spot + Vector3(-4.0, 0.0, 0.0), false, "")
	if axis_target == null:
		_fail("Achsen-Repeat-Test konnte keine Zielperson spawnen")
	else:
		_pool.release(axis_target)
		if _lasso.attach(axis_target, "npc"):
			var axis_input := InputEventJoypadMotion.new()
			axis_input.axis = JOY_AXIS_RIGHT_X
			axis_input.axis_value = 1.0
			var neutral := axis_input.duplicate() as InputEventJoypadMotion
			neutral.axis_value = 0.0
			_lasso._cooldown = 0.0
			Gamepad._input(neutral)
			Gamepad._input(axis_input)
			_lasso._unhandled_input(axis_input)
			var first_press_released := not _lasso.is_active()
			Gamepad._input(axis_input)
			_lasso._unhandled_input(axis_input)
			var repeat_suppressed := not _lasso.is_active() and _lasso._cooldown == 0.0
			Gamepad._input(neutral)
			Gamepad._input(axis_input)
			_lasso._unhandled_input(axis_input)
			var repress_works := _lasso.is_active() or _lasso._cooldown > 0.0
			if not first_press_released or not repeat_suppressed or not repress_works:
				_fail("Lasso-Achse wiederholt vor Neutralstellung oder löst nach Neutralstellung nicht erneut aus")
			else:
				_ok("Lasso-Achse einmal pro Halt, erneutes Auslösen nach Neutralstellung")
			Gamepad._input(neutral)
		else:
			_fail("Lasso-Testziel lässt sich nicht für Toggle-Prüfung anhängen")
		if _lasso.is_active():
			_lasso.release()
		axis_target.queue_free()
	for input_event in InputMap.action_get_events(&"lasso").duplicate():
		if input_event is InputEventJoypadButton or input_event is InputEventJoypadMotion:
			InputMap.action_erase_event(&"lasso", input_event)
	for input_event in original_joypad_events:
		InputMap.action_add_event(&"lasso", input_event)
	Gamepad.joypad_binding_changed.emit(&"lasso")
	_ok("Eingabe OK (lasso auf I; Achsen-Halte-Repeat gesperrt)")
	_mark("key")


func _finish() -> void:
	var missing: Array[String] = []
	for id in CHECKS:
		if not _done.has(id):
			missing.append(id)
	for id in missing:
		_fail("Check nicht abgeschlossen: %s" % id)
	if FileAccess.file_exists(Game.SAVE_PATH):
		DirAccess.remove_absolute(Game.SAVE_PATH)
	if _failures.is_empty():
		print("[P84] PASS — alle Checks grün (Wurf, Nachziehen, Lösen, Abschleppseil, Seilriss, tote Figur, Eingabe)")
		get_tree().quit(0)
	else:
		print("[P84] FAIL — %d Fehler" % _failures.size())
		get_tree().quit(1)
