extends Node
## ============================================================
## Phase-79-Headless-Test: Pinkeln per Taste (Idee: Postal 2)
## ------------------------------------------------------------
## Prüft: Tastenbelegung, Strahl (Tropfen, Blase), Pfützen, NPC-
## Reaktion (Wut/Flucht, Cooldown), Feuer löschen, leere Blase,
## Sperre bei blockierter Eingabe, Budgets, Takt (kein Rest im
## Leerlauf).
## Start: godot --headless --path . res://tests/phase79_test.tscn
## ============================================================

var _world: Node = null
var _player: PlayerController = null
var _pee: PeeSystem = null
var _pool: NpcPool = null
var _npc: NpcAI = null
var _fire: SandboxFire = null
var _before: int = 0
var _failures: Array[String] = []
var _done: Dictionary = {}
var _steps: Array[Callable] = []
var _step: int = 0
var _wait_ms: int = 0
var _wait_frames: int = 0
## Jeder Check muss sich am Ende markieren — ein Laufzeitfehler bricht die
## Funktion vorher ab und würde sonst unbemerkt als "grün" durchgehen.
const CHECKS: Array[String] = [
	"setup", "input", "stream", "puddle", "npc", "fire", "bladder", "blocked",
	"bounds", "perf",
]
## Freie Straße (wie im Phase-77-Test) — der Spieler wird dorthin gesetzt.
const SPOT := Vector3(220, 1.0, 0)


func _wipe_save() -> void:
	var d := DirAccess.open("user://")
	if d != null and d.file_exists(Game.SAVE_PATH.get_file()):
		d.remove(Game.SAVE_PATH.get_file())


func _ready() -> void:
	print("[P79] Lade Open World …")
	_wipe_save()
	_world = load("res://scenes/world/world.tscn").instantiate()
	add_child(_world)
	_steps = [
		_setup, _check_input, _start_stream, _check_stream, _stop_stream,
		_check_drained, _start_npc, _check_npc, _check_npc_cooldown, _start_fire, _check_fire,
		_check_bladder_a, _check_bladder_b, _check_bladder_c,
		_check_blocked_a, _check_blocked_b, _check_blocked_c,
		_check_bounds, _wait_perf, _check_perf, _finish,
	]
	# Mindestabstand zwischen zwei Schritten (ms) — der Test ist zeit-, nicht
	# frame-basiert, weil headless ohne VSync schneller als Echtzeit läuft.
	_wait_ms = 400


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P79] FAIL: ", msg)


func _ok(msg: String) -> void:
	print("[P79] ", msg)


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


func _next(ms: int = 150) -> void:
	_wait_ms = Time.get_ticks_msec() + ms


func _frames(n: int) -> void:
	_wait_frames = n


func _fwd() -> Vector3:
	var f := -_player.get_camera().global_transform.basis.z
	f.y = 0.0
	return f.normalized()


# ------------------------------------------------------------
# Setup + Eingabe
# ------------------------------------------------------------

func _setup() -> void:
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	_pee = _player.get_pee_system() if _player != null else null
	_pool = _world.get_node_or_null("NpcPool") as NpcPool
	if _player == null or _pee == null or _pool == null:
		_fail("Spieler/PeeSystem/NpcPool fehlen (player=%s pee=%s pool=%s)" % [
			str(_player != null), str(_pee != null), str(_pool != null)])
		_finish()
		return
	_player.global_position = SPOT
	_player.velocity = Vector3.ZERO
	_player.rotation.y = 0.0
	Game.clear_wanted()
	_ok("Setup OK (Spieler, PeeSystem, NpcPool gefunden)")
	_mark("setup")
	_frames(20)
	_next(300)


func _check_input() -> void:
	if not InputMap.has_action("pee"):
		_fail("Eingabe-Aktion 'pee' fehlt")
		return
	var found := false
	for ev in InputMap.action_get_events("pee"):
		if ev is InputEventKey and (ev as InputEventKey).physical_keycode == KEY_K:
			found = true
	if not found:
		_fail("'pee' liegt nicht auf Taste K")
		return
	if _pee.drop_count() != 0 or _pee.is_peeing():
		_fail("PeeSystem startet nicht leer")
		return
	_ok("Eingabe OK (Aktion 'pee' auf K, System startet leer)")
	_mark("input")
	_next()


# ------------------------------------------------------------
# Strahl + Pfützen
# ------------------------------------------------------------

func _start_stream() -> void:
	_before = _pee.stream_count()
	_pee.forced = true
	_next(900)


func _check_stream() -> void:
	var n := _pee.stream_count() - _before
	if not _pee.is_peeing() or n < 10:
		_fail("Kein Strahl: %d Tropfen in 0,9 s (peeing=%s)" % [n, str(_pee.is_peeing())])
		return
	if _pee.drop_count() < 1 or _pee.drop_count() > PeeSystem.MAX_DROPS:
		_fail("Tropfen-Anzahl außerhalb des Budgets (%d)" % _pee.drop_count())
		return
	if not (_pee.bladder < 1.0 and _pee.bladder >= 0.0):
		_fail("Blase sinkt beim Pinkeln nicht (%.3f)" % _pee.bladder)
		return
	_ok("Strahl OK (%d Tropfen in 0,9 s, %d gleichzeitig, Blase %.2f)" % [
		n, _pee.drop_count(), _pee.bladder])
	_mark("stream")
	_next()


func _stop_stream() -> void:
	_pee.forced = false
	_next(2200)


func _check_drained() -> void:
	if _pee.drop_count() != 0 or _pee.is_peeing():
		_fail("Tropfen bleiben nach dem Loslassen stehen (%d)" % _pee.drop_count())
		return
	if _pee.puddle_count() < 1 or _pee.active_puddles() < 1:
		_fail("Keine Pfütze am Boden (count=%d, sichtbar=%d)" % [
			_pee.puddle_count(), _pee.active_puddles()])
		return
	_ok("Pfützen OK (%d Pfützen angelegt, %d sichtbar)" % [_pee.puddle_count(), _pee.active_puddles()])
	_mark("puddle")
	_next()


# ------------------------------------------------------------
# NPC-Reaktion
# ------------------------------------------------------------

func _start_npc() -> void:
	_npc = _pool.spawn_npc(_player.global_position + _fwd() * 1.6, false, "")
	# Aus der Pool-Verwaltung lösen: sonst zählt der Pool den Test-NPC als
	# 17. Zivilisten und blendet ihn beim nächsten Takt wieder aus.
	_pool.release(_npc)
	_npc.set_physics_process(false)   # steht still im Strahl
	Game.clear_wanted()
	_before = _pee.npc_hit_count()
	_pee.forced = true
	_next(700)


func _check_npc() -> void:
	var hits := _pee.npc_hit_count() - _before
	if hits < 1:
		_fail("NPC im Strahl wird nicht getroffen")
		return
	if _npc.state != NpcAI.State.KAMPF and _npc.state != NpcAI.State.PANIK:
		_fail("NPC reagiert nicht (state=%d)" % int(_npc.state))
		return
	_before = _pee.npc_hit_count()
	_pee.forced = true
	_next(500)


## Der Cooldown verhindert, dass derselbe NPC im selben Strahl erneut
## reagiert (ein Treffer je Strahl).
func _check_npc_cooldown() -> void:
	if _pee.npc_hit_count() != _before:
		_fail("NPC reagiert mehrfach im selben Strahl (%d statt 1)" % (_pee.npc_hit_count() - _before + 1))
		return
	_pee.forced = false
	_pool.recycle(_npc)
	_npc = null
	_ok("NPC-Reaktion OK (Wut oder Flucht, genau ein Treffer je Strahl)")
	_mark("npc")
	_next(1200)


# ------------------------------------------------------------
# Feuer löschen
# ------------------------------------------------------------

func _start_fire() -> void:
	_fire = SandboxFire.new()
	_fire.position = _player.global_position + _fwd() * 2.4
	_world.add_child(_fire)
	_pee.forced = true
	_next(1200)


func _check_fire() -> void:
	_pee.forced = false
	var out := _fire.is_out()
	if not out and _fire.health >= FireLib.FIRE_HEALTH:
		_fail("Feuer im Strahl wird nicht gelöscht (health %.2f)" % _fire.health)
		return
	_fire.queue_free()
	_fire = null
	_ok("Feuer OK (gelöscht: %s)" % str(out))
	_mark("fire")
	_next(1200)


# ------------------------------------------------------------
# Blase
# ------------------------------------------------------------

func _check_bladder_a() -> void:
	_pee.bladder = 0.0
	_before = _pee.stream_count()
	_pee.forced = true
	_next(300)


func _check_bladder_b() -> void:
	if _pee.stream_count() != _before or _pee.is_peeing():
		_fail("Leere Blase pinkelt trotzdem")
		return
	_pee.forced = false
	_next(1500)


func _check_bladder_c() -> void:
	if not (_pee.bladder > 0.004 and _pee.bladder <= 1.0):
		_fail("Blase füllt sich nicht von selbst (%.4f)" % _pee.bladder)
		return
	_pee.bladder = 1.0
	_ok("Blase OK (leer = kein Strahl, füllt sich von selbst)")
	_mark("bladder")
	_next()


# ------------------------------------------------------------
# Blockierte Eingabe (Pause) + echter Tastenpfad
# ------------------------------------------------------------

func _check_blocked_a() -> void:
	_before = _pee.stream_count()
	Input.action_press("pee")
	Game.paused = true
	_next(300)


func _check_blocked_b() -> void:
	if _pee.stream_count() != _before or _pee.is_peeing():
		_fail("Pinkeln trotz blockierter Eingabe (Pause)")
		return
	Game.paused = false
	_next(300)


func _check_blocked_c() -> void:
	if _pee.stream_count() <= _before or not _pee.is_peeing():
		_fail("Echter Tastenpfad (Input.action_press) wirkt nicht")
		return
	Input.action_release("pee")
	Game.paused = false
	_ok("Sperre OK (Pause blockiert, Taste wirkt)")
	_mark("blocked")
	_next(2000)


# ------------------------------------------------------------
# Budgets + Takt
# ------------------------------------------------------------

func _check_bounds() -> void:
	if _pee.drop_count() > PeeSystem.MAX_DROPS or _pee.active_puddles() > PeeSystem.PUDDLE_MAX:
		_fail("Budget überschritten (Tropfen %d, Pfützen %d)" % [
			_pee.drop_count(), _pee.active_puddles()])
		return
	if _pee.bladder < 0.0 or _pee.bladder > 1.0:
		_fail("Blase außerhalb 0..1 (%.3f)" % _pee.bladder)
		return
	_ok("Budgets OK (höchstens %d Tropfen, %d Pfützen)" % [PeeSystem.MAX_DROPS, PeeSystem.PUDDLE_MAX])
	_mark("bounds")
	_next()


func _wait_perf() -> void:
	_frames(60)
	_next(100)


func _check_perf() -> void:
	if _pee.drop_count() != 0 or _pee._drop_mm.visible_instance_count != 0 or _pee.is_peeing():
		_fail("Reste im Leerlauf (Tropfen %d, sichtbar %d)" % [
			_pee.drop_count(), _pee._drop_mm.visible_instance_count])
		return
	_ok("Takt OK (keine Tropfen im Leerlauf, MultiMesh leer)")
	_mark("perf")
	_next()


func _finish() -> void:
	var missing: Array[String] = []
	for id in CHECKS:
		if not _done.has(id):
			missing.append(id)
	if not missing.is_empty():
		_fail("Checks nicht abgeschlossen (Laufzeitfehler?): %s" % ", ".join(missing))
	# Aufräumen, damit spätere Tests im selben Job sauber starten.
	Input.action_release("pee")
	Game.paused = false
	if _pee != null:
		_pee.forced = false
	if _npc != null and _pool != null:
		_pool.recycle(_npc)
	if _fire != null:
		_fire.queue_free()
	Game.clear_wanted()
	_wipe_save()
	if _failures.is_empty():
		print("[P79] PASS — alle Checks grün (Eingabe, Strahl, Pfützen, NPC-Reaktion, Feuer, Blase, Sperre, Budgets, Takt)")
		get_tree().quit(0)
	else:
		print("[P79] FAIL — %d Fehler" % _failures.size())
		get_tree().quit(1)
