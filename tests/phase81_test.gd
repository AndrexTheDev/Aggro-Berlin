extends Node
## ============================================================
## Phase-81-Headless-Test: Dach-Surfen auf Tram und S-Bahn
## ------------------------------------------------------------
## Prüft: Plattform-Ebenen, Dachleiter, Aufstieg, Mitnahme (fahren +
## Sprung), Fahrtwind (ungeduckt/geduckt), Absprung mit Schwung,
## S-Bahn-Dach, HUD.
## Die Tram wird im Test von Hand bewegt (kein KI-Bremsmanöver, das
## die Messung verfälscht).
## Start: godot --headless --path . res://tests/phase81_test.tscn
## ============================================================

var _world: Node = null
var _player: PlayerController = null
var _surf: SurfSystem = null
var _tram_line: TramLine = null
var _tram: SandboxTram = null
var _transit: TransitSystem = null
var _manual: float = 0.0        # m/s, mit denen der Test die Tram schiebt
var _rel0: Vector3 = Vector3.ZERO
var _p0: Vector3 = Vector3.ZERO
var _tram0: Vector3 = Vector3.ZERO
var _dir_local: Vector3 = Vector3.ZERO
var _leaves0: int = 0
var _failures: Array[String] = []
var _done: Dictionary = {}
var _steps: Array[Callable] = []
var _step: int = 0
var _wait_ms: int = 0
var _wait_frames: int = 0
## Jeder Check muss sich am Ende markieren — ein Laufzeitfehler bricht die
## Funktion vorher ab und würde sonst unbemerkt als "grün" durchgehen.
const CHECKS: Array[String] = [
	"setup", "platform", "ladder", "climb", "carry", "teleport", "wind",
	"jump", "stairs", "sbahn", "hud",
]
const SPOT := Vector3(220, 1.0, 0)


func _wipe_save() -> void:
	var d := DirAccess.open("user://")
	if d != null and d.file_exists(Game.SAVE_PATH.get_file()):
		d.remove(Game.SAVE_PATH.get_file())


func _ready() -> void:
	print("[P81] Lade Open World …")
	_wipe_save()
	_world = load("res://scenes/world/world.tscn").instantiate()
	add_child(_world)
	_steps = [
		_setup, _check_platform, _check_ladder, _climb_a, _climb_b,
		_carry_a, _carry_b, _teleport_a, _teleport_b,
		_wind_a, _wind_b, _wind_c, _wind_d,
		_jump_a, _jump_b, _check_jump,
		_stairs_a, _stairs_b, _stairs_c, _sbahn_a, _sbahn_b, _sbahn_c, _hud_a, _hud_b,
		_finish,
	]
	_wait_ms = 400


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P81] FAIL: ", msg)


func _ok(msg: String) -> void:
	print("[P81] ", msg)


func _mark(id: String) -> void:
	_done[id] = true


func _process(_delta: float) -> void:
	if _wait_frames > 0:
		_wait_frames -= 1
		return
	if Time.get_ticks_msec() < _wait_ms:
		return
	if _step >= _steps.size():
		return
	var fn := _steps[_step]
	_step += 1
	fn.call()


## Test steuert die Tram selbst: läuft vor Welt, Spielern und SurfSystem.
func _physics_process(delta: float) -> void:
	if _manual > 0.0 and _tram != null and is_instance_valid(_tram):
		_tram.set_s(_tram.get_s() + _manual * delta)


func _next(ms: int = 150) -> void:
	_wait_ms = Time.get_ticks_msec() + ms


func _frames(n: int) -> void:
	_wait_frames = n


func _local_of(body: Node3D) -> Vector3:
	return body.global_transform.affine_inverse() * _player.global_position


func _crouch(on: bool) -> void:
	if _player.is_crouching() != on:
		_player._toggle_crouch()


# ------------------------------------------------------------
# Setup + Plattform + Leiter
# ------------------------------------------------------------

func _setup() -> void:
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	_tram_line = get_tree().get_first_node_in_group("tram_line") as TramLine
	_transit = get_tree().get_first_node_in_group("transit_system") as TransitSystem
	_surf = _player.get_surf_system() if _player != null else null
	if _player == null or _tram_line == null or _transit == null or _surf == null:
		_fail("Spieler/TramLine/TransitSystem/SurfSystem fehlen (player=%s line=%s transit=%s surf=%s)" % [
			str(_player != null), str(_tram_line != null), str(_transit != null), str(_surf != null)])
		_finish()
		return
	_player.global_position = SPOT
	_player.velocity = Vector3.ZERO
	Game.clear_wanted()
	_tram = _tram_line.force_spawn_tram(100.0)
	if _tram == null:
		_fail("Tram lässt sich nicht spawnen")
		_finish()
		return
	_ok("Setup OK (Spieler, TramLine, TransitSystem, SurfSystem, Tram bei s=100)")
	_mark("setup")
	_frames(20)
	_next(300)


func _check_platform() -> void:
	if _player.platform_floor_layers & 16 != 0:
		_fail("Eingebaute Plattform-Mitnahme trägt Ebene 16 zusätzlich")
		return
	if not _tram.is_in_group("surfable"):
		_fail("Tram ist nicht als surfbar markiert")
		return
	if _surf.process_physics_priority <= 0:
		_fail("SurfSystem läuft nicht nach den Fahrzeugen")
		return
	_ok("Plattform OK (Ebene 16 ausgenommen, Tram surfbar, SurfSystem läuft zuletzt)")
	_mark("platform")
	_next()


func _check_ladder() -> void:
	var ladder := _tram.get_ladder(0)
	if ladder == null or ladder.collision_layer != 32:
		_fail("Dachleiter der Tram fehlt oder liegt auf falscher Ebene")
		return
	if not ladder.get_interact_hint().contains("Dach"):
		_fail("Leiter-Hinweis falsch (%s)" % ladder.get_interact_hint())
		return
	_ok("Leiter OK ([E] aufs Dach klettern, Ebene 32)")
	_mark("ladder")
	_next()


# ------------------------------------------------------------
# Aufstieg
# ------------------------------------------------------------

func _climb_a() -> void:
	var ladder := _tram.get_ladder(0)
	var out := ladder.global_position - _tram.global_position
	out.y = 0.0
	out = out.normalized()
	_player.global_position = Vector3(ladder.global_position.x, 0.2, ladder.global_position.z) + out * 0.9
	_player.velocity = Vector3.ZERO
	ladder.on_interact(_player)
	if not _player.is_mantling():
		_fail("Aufstieg startet nicht")
		return
	_next(1700)


func _climb_b() -> void:
	var ladder := _tram.get_ladder(0)
	if _player.is_mantling():
		_fail("Aufstieg hängt")
		return
	var local := _local_of(_tram)
	if local.distance_to(ladder.roof_local) > 0.3:
		_fail("Spieler steht nicht am Leiterziel (lokal %s, Ziel %s)" % [str(local), str(ladder.roof_local)])
		return
	if not _player.is_on_floor():
		_fail("Spieler steht nach dem Aufstieg nicht")
		return
	if not _surf.is_surfing() or _surf.surf_body() != _tram:
		_fail("SurfSystem erkennt das Tram-Dach nicht")
		return
	_ok("Aufstieg OK (steht am Leiterziel auf dem Dach, SurfSystem aktiv)")
	_mark("climb")
	_next()


# ------------------------------------------------------------
# Mitnahme
# ------------------------------------------------------------

func _carry_a() -> void:
	_tram.set_physics_process(false)   # ab hier bewegt nur der Test die Tram
	_crouch(true)   # kein Fahrtwind
	_rel0 = _local_of(_tram)
	_p0 = _player.global_position
	_tram0 = _tram.global_position
	_manual = 8.0
	_next(2000)


func _carry_b() -> void:
	_manual = 0.0
	var moved := _tram.global_position.distance_to(_tram0)
	var drift := _local_of(_tram).distance_to(_rel0)
	var world := (_player.global_position - _p0) - (_tram.global_position - _tram0)
	if moved < 10.0:
		_fail("Tram wurde nicht bewegt (%.1f m)" % moved)
		return
	if drift > 0.15 or world.length() > 0.2:
		_fail("Spieler rutscht auf dem Dach (lokal %.2f m, Welt %.2f m)" % [drift, world.length()])
		return
	if not _surf.is_surfing() or not _surf._label.visible or not _surf._label.text.contains("Dach-Surfen"):
		_fail("Surf-Status/HUD fehlt während der Fahrt")
		return
	_ok("Mitnahme OK (%.1f m Fahrt, %.3f m Abweichung auf dem Dach)" % [moved, drift])
	_mark("carry")
	_next()


func _teleport_a() -> void:
	_rel0 = _local_of(_tram)
	_tram.set_s(_tram.get_s() + 12.0)   # Sprung des Zuges: wird mitgenommen
	_next(250)


func _teleport_b() -> void:
	var drift := _local_of(_tram).distance_to(_rel0)
	if drift > 0.15 or not _surf.is_surfing():
		_fail("Spieler folgt dem 12-m-Sprung des Zuges nicht (%.2f m)" % drift)
		return
	_ok("Sprung OK (12 m Zugversatz, %.3f m Abweichung)" % drift)
	_mark("teleport")
	_next()


# ------------------------------------------------------------
# Fahrtwind
# ------------------------------------------------------------

func _wind_a() -> void:
	_crouch(false)
	_manual = 12.0
	_next(300)


func _wind_b() -> void:
	_rel0 = _local_of(_tram)
	_dir_local = _tram.global_transform.basis.inverse() * TramLib.dir_at(_tram.get_s())
	_next(1000)


func _wind_c() -> void:
	var drift := _local_of(_tram) - _rel0
	if drift.dot(-_dir_local) < 0.2:
		_fail("Fahrtwind treibt ungeduckt nicht vom Dach (%.2f m)" % drift.dot(-_dir_local))
		return
	_crouch(true)
	_rel0 = _local_of(_tram)
	_next(1000)


func _wind_d() -> void:
	var drift := _local_of(_tram).distance_to(_rel0)
	if drift > 0.1:
		_fail("Geduckt trotzdem abgetrieben (%.2f m)" % drift)
		return
	_ok("Fahrtwind OK (ungeduckt abgetrieben, geduckt gehalten)")
	_mark("wind")
	_next()


# ------------------------------------------------------------
# Absprung mit Schwung
# ------------------------------------------------------------

func _jump_a() -> void:
	_leaves0 = _surf.leave_count()
	_manual = 10.0
	_next(200)


func _jump_b() -> void:
	_player._jump_buffer = 0.2
	_next(300)


func _check_jump() -> void:
	if _surf.is_surfing():
		_fail("Nach dem Sprung noch am Dach")
		return
	if _surf.leave_count() != _leaves0 + 1:
		_fail("Verlassen des Dachs nicht gezählt")
		return
	var hv := Vector3(_player.velocity.x, 0.0, _player.velocity.z)
	var dir := TramLib.dir_at(_tram.get_s())
	if hv.length() < 6.0 or hv.normalized().dot(dir) < 0.8:
		_fail("Schwung des Zuges fehlt beim Absprung (%s)" % str(hv))
		return
	_ok("Absprung OK (%.1f m/s in Fahrtrichtung mitgenommen)" % hv.length())
	_mark("jump")
	_next(300)


# ------------------------------------------------------------
# Abgang / Aufgang + S-Bahn
# ------------------------------------------------------------

func _stairs_a() -> void:
	var down := _transit.get_stairs("S-Bahn", true)
	var up := _transit.get_stairs("S-Bahn", false)
	if down == null or up == null:
		_fail("Abgang/Aufgang der S-Bahn fehlen")
		return
	_transit.force_arrive("S-Bahn")
	down.on_interact(_player)
	_next(500)


func _stairs_b() -> void:
	if _player.global_position.y > TransitSystem.TRACK_Y + 1.0 or not _player.is_on_floor():
		_fail("Abgang führt nicht auf den Bahnsteig (y=%.1f, Boden=%s)" % [
			_player.global_position.y, str(_player.is_on_floor())])
		return
	_transit.get_stairs("S-Bahn", false).on_interact(_player)
	_next(500)


func _stairs_c() -> void:
	if absf(_player.global_position.y) > 1.0 or not _player.is_on_floor():
		_fail("Aufgang führt nicht in die Halle (y=%.1f)" % _player.global_position.y)
		return
	_ok("Abgang/Aufgang OK (Bahnsteig auf y=%.1f, Halle auf y=%.1f)" % [
		TransitSystem.TRACK_Y, _player.global_position.y])
	_mark("stairs")
	_next()


func _sbahn_a() -> void:
	_transit.force_stop_at("S-Bahn", 0)   # sicher im Bahnhof Zoo, in Fahrtrichtung
	var roof := _transit.get_roof("S-Bahn")
	var ladder := _transit.get_ladder("S-Bahn")
	var node := _transit.get_train("S-Bahn")
	if roof == null or ladder == null or node == null or not roof.is_in_group("surfable"):
		_fail("S-Bahn-Dach/Leiter fehlt")
		return
	if node.global_position.y > -10.0:
		_fail("S-Bahn fährt nicht im Tunnel (y=%.1f)" % node.global_position.y)
		return
	var out := ladder.global_position - node.global_position
	out.y = 0.0
	out = out.normalized()
	_player.global_position = Vector3(ladder.global_position.x, ladder.global_position.y - 1.4, ladder.global_position.z) + out * 0.9
	_player.velocity = Vector3.ZERO
	ladder.on_interact(_player)
	if not _player.is_mantling():
		_fail("Aufstieg auf die S-Bahn startet nicht")
		return
	_next(1700)


func _sbahn_b() -> void:
	var roof := _transit.get_roof("S-Bahn")
	var node := _transit.get_train("S-Bahn")
	var local := _local_of(node)
	if absf(local.y - 3.26) > 0.3 or not _surf.is_surfing() or _surf.surf_body() != roof:
		_fail("Spieler steht nicht auf dem S-Bahn-Dach (lokal %s)" % str(local))
		return
	_crouch(true)
	_rel0 = local
	_tram0 = node.global_position
	_transit.depart("S-Bahn")
	_next(3500)   # der ganze Zug verlässt die Halle durch die Wandöffnung


func _sbahn_c() -> void:
	var node := _transit.get_train("S-Bahn")
	var moved := node.global_position.distance_to(_tram0)
	var drift := _local_of(node).distance_to(_rel0)
	if moved < 25.0:
		_fail("S-Bahn fährt nicht los (%.1f m)" % moved)
		return
	if drift > 0.2 or _surf.surf_body() != _transit.get_roof("S-Bahn"):
		_fail("Spieler rutscht auf dem S-Bahn-Dach (%.2f m)" % drift)
		return
	_ok("S-Bahn OK (%.1f m Fahrt, %.3f m Abweichung auf dem Dach)" % [moved, drift])
	_mark("sbahn")
	_next()


# ------------------------------------------------------------
# HUD
# ------------------------------------------------------------

func _hud_a() -> void:
	_player.global_position = SPOT
	_player.velocity = Vector3.ZERO
	_next(400)


func _hud_b() -> void:
	if _surf.is_surfing() or _surf._label.visible:
		_fail("Nach dem Verlassen läuft das Surf-HUD weiter")
		return
	_ok("HUD OK (nur während des Surfens sichtbar)")
	_mark("hud")
	_next()


func _finish() -> void:
	var missing: Array[String] = []
	for id in CHECKS:
		if not _done.has(id):
			missing.append(id)
	if not missing.is_empty():
		_fail("Checks nicht abgeschlossen (Laufzeitfehler?): %s" % ", ".join(missing))
	_manual = 0.0
	if _tram != null and is_instance_valid(_tram):
		_tram.set_physics_process(true)
	if _player != null and is_instance_valid(_player):
		_player.global_position = SPOT
		_player.velocity = Vector3.ZERO
		_crouch(false)
	Game.clear_wanted()
	_wipe_save()
	if _failures.is_empty():
		print("[P81] PASS — alle Checks grün (Plattform, Leiter, Aufstieg, Mitnahme, Sprung, Fahrtwind, Absprung, S-Bahn, HUD)")
		get_tree().quit(0)
	else:
		print("[P81] FAIL — %d Fehler" % _failures.size())
		get_tree().quit(1)
