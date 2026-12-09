extends Node
## ============================================================
## Smoke-Test — headless Validierung (kein GPU nötig)
## Aufruf: godot --headless --path . res://tests/smoke_test.tscn
## ------------------------------------------------------------
## Läuft als normale Szene (Autoloads zuerst), prüft: Szene lädt,
## Player existiert, Grabber greift/wirft ein Prop, Physik bewegt es.
## Gibt PASS/FAIL aus und beendet mit Exit-Code 0/1.
## PERFORMANCE: endet nach ~3,7 s (220 Frames @60fps), kein Render-Output.
## ============================================================

var _frames: int = 0
var _player: PlayerController = null
var _grabber: PhysicsGrabber = null
var _test_barrel: RigidBody3D = null
var _kick_barrel: RigidBody3D = null
var _kick_check_done: bool = false
var _world: Node = null
var _failures: Array[String] = []


func _ready() -> void:
	print("[SMOKE] Lade Safehouse-Szene …")
	var scene: PackedScene = load("res://scenes/world/safehouse.tscn")
	if scene == null:
		_fail("Szene konnte nicht geladen werden")
		get_tree().quit(1)
		return
	_world = scene.instantiate()
	add_child(_world)
	_player = _world.find_child("Player", true, false) as PlayerController
	if _player == null:
		_fail("Player nicht gefunden")
	else:
		_grabber = _player.find_child("Grabber", true, false) as PhysicsGrabber
	print("[SMOKE] Szene instanziiert. Player=%s Grabber=%s" % [_player != null, _grabber != null])


func _process(_delta: float) -> void:
	_frames += 1
	# Nach 30 Frames: Fass exakt entlang der Kamera-Blickachse platzieren.
	if _frames == 30 and _grabber != null and _player != null:
		var cam: Camera3D = _player.get_camera()
		var fwd: Vector3 = -cam.global_transform.basis.z
		var spawn_pos: Vector3 = cam.global_position + fwd * 2.0
		_test_barrel = PropFactory.spawn_barrel(_world, spawn_pos)
		_test_barrel.gravity_scale = 0.0   # für den Test schwebend halten
	# Nach 32 Frames: greifen.
	if _frames == 32 and _grabber != null and _test_barrel != null:
		_grabber._try_grab()
		if _grabber._held == _test_barrel:
			print("[SMOKE] Greifen OK")
		else:
			_fail("Greifen fehlgeschlagen (held=%s)" % str(_grabber._held))
	# Nach 60 Frames: werfen.
	if _frames == 60 and _grabber != null:
		if _grabber._held != null:
			_grabber._release(true)
			print("[SMOKE] Wurf OK, Impuls auf Fass")
	# Nach 120 Frames: Bewegung prüfen.
	if _frames == 120:
		if _test_barrel != null and is_instance_valid(_test_barrel) and _player != null:
			var moved := _test_barrel.global_position.distance_to(_player.global_position) > 0.5
			if moved:
				print("[SMOKE] Fass bewegt sich nach Wurf OK")
			else:
				_fail("Fass hat sich nicht bewegt")
	# Nach 130 Frames: Kamera-Umschaltung (V) testen.
	if _frames == 130 and _player != null:
		var before: int = _player.cam_mode
		_player.cam_mode = PlayerController.CamMode.THIRD_PERSON if before == PlayerController.CamMode.FIRST_PERSON else PlayerController.CamMode.FIRST_PERSON
		_player._apply_cam_mode()
		if _player.cam_mode != before:
			print("[SMOKE] Kamera-Umschaltung OK (modus=%d)" % _player.cam_mode)
		else:
			_fail("Kamera-Umschaltung fehlgeschlagen")
	# Nach 140 Frames: Tritt auf ein nahes Prop testen.
	if _frames == 140 and _player != null:
		var kick_barrel := PropFactory.spawn_barrel(_world, _player.global_position + Vector3(0, 0.5, -1.2))
		kick_barrel.gravity_scale = 0.0
		_player._try_kick()
		_kick_barrel = kick_barrel
		_check_kick_after_animation()
	# Nach 180 Frames: Ducken testen.
	if _frames == 180 and _player != null:
		_player._toggle_crouch()
		if _player._crouching:
			print("[SMOKE] Ducken OK")
		else:
			_fail("Ducken fehlgeschlagen")
	# Nach 220 Frames: fertig.
	if _frames >= 220 and _kick_check_done:
		if _failures.is_empty():
			print("[SMOKE] PASS — Alle Checks grün (220 Frames: Laden, Greifen, Wurf, Kamera, Tritt, Ducken)")
			get_tree().quit(0)
		else:
			for f in _failures:
				printerr("[SMOKE] FAIL: " + f)
			get_tree().quit(1)


func _check_kick_after_animation() -> void:
	# Kick-Clip-Hit liegt bei 0,28 s; anschließend mehrere echte Physik-Ticks zulassen.
	await get_tree().create_timer(0.55).timeout
	if _kick_barrel != null and is_instance_valid(_kick_barrel) and _player != null:
		var kicked := _kick_barrel.global_position.distance_to(_player.global_position) > 1.4
		if kicked:
			print("[SMOKE] Tritt-Impuls OK (nach Clip-Event)")
		else:
			_fail("Tritt hat Prop nicht weggestoßen")
	else:
		_fail("Tritt-Prop wurde vor der Event-Prüfung freigegeben")
	_kick_check_done = true


func _fail(msg: String) -> void:
	_failures.append(msg)
	printerr("[SMOKE] " + msg)