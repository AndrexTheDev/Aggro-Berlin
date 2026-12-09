extends Node
## ============================================================
## Phase-80-Headless-Test: Benzin-/Alkoholspur legen und anzünden
## ------------------------------------------------------------
## Prüft: Tasten, Schnapsflasche (Item + Icon), Spur legen, zünden,
## Ausbreitung, Ausbrennen, NPC-Schaden, Alkohol (schneller, kürzer),
## Gießen per Taste + Inventar, leere Bestände, Löschen (Wasser,
## Pinkeln), Zündung durch Schuss und Explosion, Budget, Takt.
## Start: godot --headless --path . res://tests/phase80_test.tscn
## ============================================================

var _world: Node = null
var _player: PlayerController = null
var _trails: TrailSystem = null
var _pool: NpcPool = null
var _pee: PeeSystem = null
var _npc: NpcAI = null
var _base: Vector3 = Vector3.ZERO
var _first: int = -1
var _before: int = 0
var _fuel_before: int = 0
var _schnaps_before: int = 0
var _flipped: bool = false
var _failures: Array[String] = []
var _done: Dictionary = {}
var _steps: Array[Callable] = []
var _step: int = 0
var _wait_ms: int = 0
var _wait_frames: int = 0
## Jeder Check muss sich am Ende markieren — ein Laufzeitfehler bricht die
## Funktion vorher ab und würde sonst unbemerkt als "grün" durchgehen.
const CHECKS: Array[String] = [
	"setup", "input", "item", "lay", "ignite", "spread", "burnout", "npc",
	"alcohol", "pour", "empty", "water", "pee", "bullet", "explosion",
	"bounds", "perf",
]
## Freie Straße (wie im Phase-77-Test) — der Spieler wird dorthin gesetzt.
const SPOT := Vector3(220, 1.0, 0)


func _wipe_save() -> void:
	var d := DirAccess.open("user://")
	if d != null and d.file_exists(Game.SAVE_PATH.get_file()):
		d.remove(Game.SAVE_PATH.get_file())


func _ready() -> void:
	print("[P80] Lade Open World …")
	_wipe_save()
	_world = load("res://scenes/world/world.tscn").instantiate()
	add_child(_world)
	_steps = [
		_setup, _check_input, _check_item, _check_lay, _check_ignite,
		_check_spread, _check_burnout, _check_npc, _check_alcohol,
		_pour_a, _pour_b, _pour_c, _pour_d, _empty_a, _empty_b, _empty_c,
		_check_water, _pee_a, _pee_b, _pee_c, _pee_d, _pee_e,
		_bullet_a, _bullet_b, _bullet_c, _check_explosion,
		_check_bounds, _wait_perf, _check_perf, _finish,
	]
	# Mindestabstand zwischen zwei Schritten (ms) — der Test ist zeit-, nicht
	# frame-basiert, weil headless ohne VSync schneller als Echtzeit läuft.
	_wait_ms = 400


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P80] FAIL: ", msg)


func _ok(msg: String) -> void:
	print("[P80] ", msg)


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


## Spieler zurück auf den Ausgangspunkt (steht still, blickt nach -Z).
func _home() -> void:
	_player.global_position = _base
	_player.velocity = Vector3.ZERO


## Bodenpunkte ab `from` in Spielrichtung (-Z), Abstand = TrailSystem.SPACING.
func _line(from: Vector3, n: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in n:
		out.append(_trails._ground_at(from + Vector3(0, 0, -TrailSystem.SPACING * float(i))))
	return out


## Wo landen die Tropfen? Mittelwert der aktiven Pfützen (nach dem Pinkeln).
func _landing_center() -> Vector3:
	var sum := Vector3.ZERO
	var n := 0
	for i in PeeSystem.PUDDLE_MAX:
		if _pee._puddle_r[i] > 0.0:
			sum += _pee._puddle_pos[i]
			n += 1
	return sum / float(n) if n > 0 else Vector3.INF


func _key_of(action: String) -> int:
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey:
			return int((ev as InputEventKey).physical_keycode)
	return -1


# ------------------------------------------------------------
# Setup + Eingabe + Item
# ------------------------------------------------------------

func _setup() -> void:
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	_trails = _world.get_node_or_null("TrailSystem") as TrailSystem
	_pool = _world.get_node_or_null("NpcPool") as NpcPool
	_pee = _player.get_pee_system() if _player != null else null
	if _player == null or _trails == null or _pool == null or _pee == null:
		_fail("Spieler/TrailSystem/NpcPool/PeeSystem fehlen (player=%s trails=%s pool=%s pee=%s)" % [
			str(_player != null), str(_trails != null), str(_pool != null), str(_pee != null)])
		_finish()
		return
	_player.global_position = SPOT
	_player.velocity = Vector3.ZERO
	_player.rotation.y = 0.0
	Game.clear_wanted()
	_trails.clear()
	_ok("Setup OK (Spieler, TrailSystem, NpcPool, PeeSystem gefunden)")
	_mark("setup")
	_frames(20)
	_next(300)


func _check_input() -> void:
	if _key_of("pour_fuel") != KEY_O or _key_of("pour_alcohol") != KEY_T or _key_of("ignite") != KEY_Z:
		_fail("Tasten falsch (O=%d, T=%d, Z=%d)" % [_key_of("pour_fuel"), _key_of("pour_alcohol"), _key_of("ignite")])
		return
	_ok("Eingabe OK (O = Benzin, T = Schnaps, Z = anzünden)")
	_mark("input")
	_next()


func _check_item() -> void:
	if not LootLib.is_item("schnaps") or LootLib.name_of("schnaps") != "Schnapsflasche":
		_fail("Item 'schnaps' fehlt im Katalog")
		return
	if not FileAccess.file_exists(LootLib.ICON_DIR + "schnaps.webp"):
		_fail("Icon der Schnapsflasche fehlt")
		return
	if int(Game.components.get("fuel_tank", 0)) < 1 or int(Game.components.get("schnaps", 0)) < 1:
		_fail("Startinventar ohne Kanister/Schnaps (%s)" % str(Game.components))
		return
	_ok("Item OK (Schnapsflasche im Katalog, Icon vorhanden, Startinventar hat Kanister + Schnaps)")
	_mark("item")
	_next()


# ------------------------------------------------------------
# Legen + Zünden + Ausbreitung + Ausbrennen
# ------------------------------------------------------------

func _check_lay() -> void:
	_base = _player.global_position
	_trails.clear()
	var from := _base + Vector3(0, 0, -3.0)
	if _trails.lay_trail(_line(from, 6), TrailSystem.Kind.FUEL) != 6 or _trails.point_count() != 6 \
			or _trails.count_state(TrailSystem.State.WET) != 6 or _trails.burning_count() != 0:
		_fail("Spur legen fehlgeschlagen (%d Punkte, %d nass)" % [
			_trails.point_count(), _trails.count_state(TrailSystem.State.WET)])
		return
	_first = _trails.nearest(from)
	if _first < 0:
		_fail("Spurpunkt nicht auffindbar")
		return
	_before = _trails.ignition_count()
	_ok("Legen OK (6 nasse Benzinpunkte, 3 m lang)")
	_mark("lay")
	_next(100)


func _check_ignite() -> void:
	if _trails.ignite_at(_trails.pos_at(_first), 0.5, true) != 1:
		_fail("Zünden am Anfangspunkt zündet nicht genau einen Punkt")
		return
	if _trails.burning_count() != 1 or _trails.ignition_count() != _before + 1:
		_fail("Nach dem Zünden brennt nicht genau ein Punkt (%d)" % _trails.burning_count())
		return
	# Benzin: 2,2 m/s -> der nächste Punkt (0,6 m) brennt nach 0,27 s.
	_trails.advance(0.3)
	if _trails.burning_count() != 2:
		_fail("Ausbreitung zu langsam (%d statt 2 nach 0,3 s)" % _trails.burning_count())
		return
	_ok("Zünden OK (1 Punkt, Ausbreitung 2,2 m/s)")
	_mark("ignite")
	_next(100)


func _check_spread() -> void:
	if _trails._flame_mm.visible_instance_count != _trails.burning_count():
		_fail("Flammen-MultiMesh zeigt %d statt %d" % [
			_trails._flame_mm.visible_instance_count, _trails.burning_count()])
		return
	_trails.advance(2.0)
	if _trails.burning_count() != 6:
		_fail("Feuer erreicht das Spurende nicht (%d von 6)" % _trails.burning_count())
		return
	_ok("Ausbreitung OK (alle 6 Punkte brennen nach 2 s, Flammen sichtbar)")
	_mark("spread")
	_next()


func _check_burnout() -> void:
	_trails.advance(20.0)
	if _trails.burning_count() != 0 or _trails.count_state(TrailSystem.State.BURNT) != 6:
		_fail("Spur brennt nicht aus (brennend %d, Ruß %d)" % [
			_trails.burning_count(), _trails.count_state(TrailSystem.State.BURNT)])
		return
	_ok("Ausbrennen OK (6 Rußflecken, nichts brennt mehr)")
	_mark("burnout")
	_next()


# ------------------------------------------------------------
# Schaden + Alkohol
# ------------------------------------------------------------

func _check_npc() -> void:
	_trails.clear()
	var at := _base + Vector3(0, 0, -3.0)
	_npc = _pool.spawn_npc(at, false, "")
	_pool.release(_npc)   # nicht vom Pool verwalten (sonst wieder ausgeblendet)
	_npc.set_physics_process(false)
	_trails.lay_trail(_line(at, 3), TrailSystem.Kind.FUEL)
	_first = _trails.nearest(at)
	_trails.ignite_at(_trails.pos_at(_first), 0.5, true)
	_trails.advance(1.5)
	if not (_npc.health < NpcDummy.MAX_HEALTH or _npc.is_dead()):
		_fail("NPC in der Flamme nimmt keinen Schaden (health %.1f)" % _npc.health)
		return
	_pool.recycle(_npc)
	_npc = null
	Game.clear_wanted()
	_ok("NPC-Schaden OK (Verbrennung in der Spur)")
	_mark("npc")
	_next()


func _check_alcohol() -> void:
	_trails.clear()
	var from := _base + Vector3(0, 0, -3.0)
	_trails.lay_trail(_line(from, 4), TrailSystem.Kind.ALCOHOL)
	_first = _trails.nearest(from)
	_trails.ignite_at(_trails.pos_at(_first), 0.5, true)
	_trails.advance(0.6)
	if _trails.burning_count() != 4:
		_fail("Alkohol breitet sich nicht schneller aus (%d von 4 nach 0,6 s)" % _trails.burning_count())
		return
	var cf := TrailSystem.liquid_color(TrailSystem.Kind.FUEL, TrailSystem.State.WET, 0.0)
	var ca := TrailSystem.liquid_color(TrailSystem.Kind.ALCOHOL, TrailSystem.State.WET, 0.0)
	if not (ca.r > cf.r and ca.a < cf.a):
		_fail("Alkohol sieht nicht anders aus als Benzin")
		return
	_trails.advance(5.0)
	if _trails.burning_count() != 0:
		_fail("Alkohol brennt zu lange (%d)" % _trails.burning_count())
		return
	_ok("Alkohol OK (4,5 m/s Ausbreitung, 4,5 s Brenndauer, hellere Flüssigkeit)")
	_mark("alcohol")
	_next()


# ------------------------------------------------------------
# Gießen per Taste + Inventar
# ------------------------------------------------------------

func _pour_a() -> void:
	_trails.clear()
	_fuel_before = int(Game.components.get("fuel_tank", 0))
	_schnaps_before = int(Game.components.get("schnaps", 0))
	_player.global_position = _base
	_player.velocity = Vector3.ZERO
	Input.action_press("pour_fuel")
	_next(250)


func _pour_b() -> void:
	_player.global_position = _base + Vector3(0, 0, -3.0)
	_next(250)


func _pour_c() -> void:
	Input.action_release("pour_fuel")
	if _trails.count_state(TrailSystem.State.WET) < 5:
		_fail("Gießen beim Laufen legt keine Spur (%d Punkte)" % _trails.count_state(TrailSystem.State.WET))
		return
	if int(Game.components.get("fuel_tank", 0)) != _fuel_before - 1:
		_fail("Kanister wird nicht verbraucht (%d -> %d)" % [
			_fuel_before, int(Game.components.get("fuel_tank", 0))])
		return
	Input.action_press("pour_alcohol")
	_next(250)


func _pour_d() -> void:
	Input.action_release("pour_alcohol")
	if _trails.count_state(TrailSystem.State.WET) < 6:
		_fail("Schnaps-Taste legt keine Punkte")
		return
	if int(Game.components.get("schnaps", 0)) != _schnaps_before - 1:
		_fail("Schnapsflasche wird nicht verbraucht")
		return
	_ok("Gießen OK (Benzin + Schnaps per Taste, je ein Behälter verbraucht)")
	_mark("pour")
	_next()


func _empty_a() -> void:
	_trails.clear()   # setzt auch den laufenden Behälter zurück
	Game.components["schnaps"] = 0
	_before = _trails.point_count()
	Input.action_press("pour_alcohol")
	_next(250)


func _empty_b() -> void:
	_player.global_position = _base + Vector3(0, 0, -5.0)
	_next(250)


func _empty_c() -> void:
	Input.action_release("pour_alcohol")
	if _trails.point_count() != _before:
		_fail("Ohne Flasche wird trotzdem gegossen (%d Punkte)" % _trails.point_count())
		return
	Game.components["schnaps"] = _schnaps_before
	_ok("Leere Bestände OK (kein Gießen ohne Behälter)")
	_mark("empty")
	_next()


# ------------------------------------------------------------
# Löschen
# ------------------------------------------------------------

func _check_water() -> void:
	_home()
	_trails.clear()
	var from := _base + Vector3(0, 0, -3.0)
	_trails.lay_trail(_line(from, 3), TrailSystem.Kind.FUEL)
	var mid := _trails.nearest(from + Vector3(0, 0, -TrailSystem.SPACING))
	if _trails.ignite_at(_trails.pos_at(mid), 1.5, true) != 3:
		_fail("Zünden in der Spurmitte erfasst nicht alle 3 Punkte")
		return
	if _trails.take_water_at(_trails.pos_at(mid), 1.0) != 3 or _trails.burning_count() != 0 \
			or _trails.count_state(TrailSystem.State.WET) != 3:
		_fail("Wasser löscht die Spur nicht")
		return
	_ok("Wasser OK (3 brennende Punkte gelöscht, wieder nass)")
	_mark("water")
	_next()


## Phase 1: ausgangs lospinkeln, damit die Landung der Tropfen bekannt ist.
func _pee_a() -> void:
	_home()
	_trails.clear()
	_pee.forced = true
	_next(900)


func _pee_b() -> void:
	_pee.forced = false
	_next(600)   # Tropfen in der Luft landen noch


## Phase 2: Spur genau dort anzünden, wo die Tropfen landen.
func _pee_c() -> void:
	var c := _landing_center()
	if not c.is_finite() or c.distance_to(_base) > 6.0:
		_fail("Kein Tropfen vor dem Spieler gelandet (%s)" % str(c))
		return
	var pts := PackedVector3Array()
	for k in [-1, 0, 1]:
		var p := _trails._ground_at(c + Vector3(0, 0, TrailSystem.SPACING * float(k)))
		if not p.is_finite():
			_fail("Kein Boden an der Landungsstelle der Tropfen")
			return
		pts.append(p)
	_trails.lay_trail(pts, TrailSystem.Kind.FUEL)
	var mid := _trails.nearest(c)
	if _trails.ignite_at(_trails.pos_at(mid), 1.5, true) != 3:
		_fail("Spur vor dem Spieler lässt sich nicht anzünden")
		return
	_pee.forced = true
	_next(1200)


func _pee_d() -> void:
	_pee.forced = false
	_next(500)


func _pee_e() -> void:
	if _trails.burning_count() != 0 or _trails.count_state(TrailSystem.State.WET) != 3:
		_fail("Pinkeln löscht die brennende Spur nicht (%d brennen, %d nass)" % [
			_trails.burning_count(), _trails.count_state(TrailSystem.State.WET)])
		return
	_ok("Pinkeln OK (brennende Spur gelöscht)")
	_mark("pee")
	_next()


# ------------------------------------------------------------
# Zündung durch Schuss + Explosion
# ------------------------------------------------------------

## Kamera auf den Spurpunkt neigen (Vorzeichen wird im nächsten
## Schritt an der tatsächlichen Kameralage geprüft).
func _aim(sign: float) -> void:
	var cam := _player.get_camera()
	var to := _trails.pos_at(_first) + Vector3(0, 0.05, 0) - cam.global_position
	_player._pitch = sign * atan2(to.y, Vector2(to.x, to.z).length())
	_player._pivot.rotation.x = _player._pitch


func _aligned() -> bool:
	var cam := _player.get_camera()
	var to := (_trails.pos_at(_first) + Vector3(0, 0.05, 0) - cam.global_position).normalized()
	return (-cam.global_transform.basis.z).angle_to(to) < 0.03


func _bullet_a() -> void:
	_home()
	_trails.clear()
	var from := _base + Vector3(0, 0, -3.0)
	_trails.lay_trail(_line(from, 1), TrailSystem.Kind.FUEL)
	_first = _trails.nearest(from)
	_flipped = false
	_aim(1.0)
	_frames(3)
	_next(60)


func _bullet_b() -> void:
	if not _aligned() and not _flipped:
		_flipped = true
		_aim(-1.0)
		_frames(3)
		_next(60)


func _bullet_c() -> void:
	if not _aligned():
		_fail("Kamera lässt sich nicht auf die Spur neigen")
		return
	var ws := _player.get_weapon_system()
	var w := ws.get_weapon() if ws != null else null
	if w == null:
		_fail("Keine Waffe zum Schießen")
		return
	if w.current_ammo <= 0:
		w.current_ammo = w.get_magazine_size()
	if w.is_broken():
		w.durability = 100.0
	ws._fire_hitscan()
	if _trails.burning_count() < 1:
		_fail("Schuss in die Spur zündet sie nicht")
		return
	Game.clear_wanted()
	_ok("Schuss OK (zündet die Spur)")
	_mark("bullet")
	_next(300)


func _check_explosion() -> void:
	_home()
	_trails.clear()
	# 6 m vor dem Spieler: der Kiez-Mod gräbt bei der Explosion einen
	# kleinen Krater — weit weg von der Schussprobe bei 3 m.
	var from := _base + Vector3(0, 0, -6.0)
	_trails.lay_trail(_line(from, 2), TrailSystem.Kind.FUEL)
	var i0 := _trails.nearest(from)
	Gore.explode(_trails.pos_at(i0) + Vector3(0, 0.5, 0), 1.5, 5.0, 10.0, true)
	if _trails.burning_count() < 1:
		_fail("Explosion zündet die Spur nicht")
		return
	Game.clear_wanted()
	_ok("Explosion OK (zündet die Spur)")
	_mark("explosion")
	_next(300)


# ------------------------------------------------------------
# Budget + Takt
# ------------------------------------------------------------

func _check_bounds() -> void:
	_trails.clear()
	var many := PackedVector3Array()
	for i in 300:
		many.append(_base + Vector3(0, 0.05, -float(i % 20) * TrailSystem.SPACING))
	_trails.lay_trail(many, TrailSystem.Kind.FUEL)
	if _trails.point_count() != TrailSystem.MAX_POINTS or _trails.burning_count() != 0:
		_fail("Budget falsch (%d Punkte, %d brennen)" % [_trails.point_count(), _trails.burning_count()])
		return
	_ok("Budget OK (höchstens %d Punkte)" % TrailSystem.MAX_POINTS)
	_mark("bounds")
	_next()


func _wait_perf() -> void:
	_trails.clear()
	_frames(30)
	_next(100)


func _check_perf() -> void:
	if _trails._flame_mm.visible_instance_count != 0 or _trails._liquid_mm.visible_instance_count != 0:
		_fail("Reste im Leerlauf (Flammen %d, Flecken %d)" % [
			_trails._flame_mm.visible_instance_count, _trails._liquid_mm.visible_instance_count])
		return
	_ok("Takt OK (beide MultiMeshes im Leerlauf leer)")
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
	Input.action_release("pour_fuel")
	Input.action_release("pour_alcohol")
	if _trails != null:
		_trails.clear()
	if _pee != null:
		_pee.forced = false
	if _npc != null and _pool != null:
		_pool.recycle(_npc)
	Game.clear_wanted()
	_wipe_save()
	if _failures.is_empty():
		print("[P80] PASS — alle Checks grün (Eingabe, Item, Legen, Zünden, Ausbreitung, Ausbrennen, Schaden, Alkohol, Gießen, Bestände, Wasser, Pinkeln, Schuss, Explosion, Budget, Takt)")
		get_tree().quit(0)
	else:
		print("[P80] FAIL — %d Fehler" % _failures.size())
		get_tree().quit(1)
