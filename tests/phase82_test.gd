extends Node
## ============================================================
## Phase-82-Headless-Test: Beidhändigkeit (zweite Schusswaffe links)
## ------------------------------------------------------------
## Prüft: Regel (nur einhändige Waffen), Wahl der zweiten Waffe aus
## dem Locker, Visual (FP/TP + Mündung), Doppelschuss (Munition,
## Schaden, Cooldown), Nachladen, Waffenwechsel, Umschalten,
## Speichern/Laden, Eingabetaste.
## Start: godot --headless --path . res://tests/phase82_test.tscn
## ============================================================


## Zielscheibe: zählt Treffer und Schadenswerte.
class Target extends StaticBody3D:
	var hits: Array[float] = []

	func apply_damage(amount: float, _at: Vector3, _dir: Vector3, _kind: String, _heavy: bool) -> void:
		hits.append(amount)


var _frames: int = 0
var _world: Node = null
var _player: PlayerController = null
var _ws: WeaponSystem = null
var _target: Target = null
var _failures: Array[String] = []
var _done: Dictionary = {}
## Jeder Check muss sich am Ende markieren — ein Laufzeitfehler bricht die
## Funktion vorher ab und würde sonst unbemerkt als "grün" durchgehen.
const CHECKS: Array[String] = [
	"setup", "rule", "pick", "visual", "target", "fire", "reload", "switch", "toggle", "save", "key",
]


func _ready() -> void:
	print("[P82] Lade Safehouse-Szene …")
	_wipe_save()
	_world = load("res://scenes/world/safehouse.tscn").instantiate()
	add_child(_world)


func _process(_delta: float) -> void:
	_frames += 1
	match _frames:
		20: _setup()
		30: _rule()
		40: _pick()
		50: _visual()
		60: _place_target()
		70: _fire()
		80: _reload()
		90: _switch()
		100: _toggle()
		110: _save()
		120: _key()
		130: _finish()


func _wipe_save() -> void:
	var d := DirAccess.open("user://")
	if d != null and d.file_exists(Game.SAVE_PATH.get_file()):
		d.remove(Game.SAVE_PATH.get_file())


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P82] FAIL: ", msg)


func _ok(msg: String) -> void:
	print("[P82] ", msg)


func _mark(id: String) -> void:
	_done[id] = true


## Testwaffe: Standard-Pistole mit anderem Namen und eigenen Werten.
func _make(wname: String) -> WeaponResource:
	var w := ModuleLibrary.build_default_pistol()
	w.display_name = wname
	if wname.contains("MP"):
		w.base_damage = 14.0
		w.base_fire_rate = 12.0
	else:
		w.base_fire_rate = 3.0
	w.reload()
	return w


func _send(action: String) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	_ws._unhandled_input(ev)


# ------------------------------------------------------------
# Setup + Regel
# ------------------------------------------------------------

func _setup() -> void:
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	if _player == null:
		_fail("Kein Spieler")
		return
	_ws = _player.get_weapon_system()
	if _ws == null or _ws.get_weapon() == null:
		_fail("Waffensystem oder Waffe fehlt")
		return
	Game.clear_wanted()
	Game.weapon_locker.clear()
	_ws.set_physics_process(false)   # der Test feuert selbst (kein Tastendruck nötig)
	_ok("Setup OK (Spieler, Waffensystem, rechte Hand: %s)" % _ws.get_weapon().display_name)
	_mark("setup")


func _rule() -> void:
	var pistol := ModuleLibrary.build_default_pistol()
	var smg := _make("MP Maschinenpistole")
	var pump := _make("Pumpgun")
	var ak := _make("AK Sturmgewehr")
	var manip := ModuleLibrary.build_manipulator()
	var broken := _make("Pistole")
	broken.durability = 0.0
	if not _ws.can_dual(pistol) or not _ws.can_dual(smg):
		_fail("Pistole/MP müssen beidhändig führbar sein")
		return
	if _ws.can_dual(pump) or _ws.can_dual(ak) or _ws.can_dual(manip) or _ws.can_dual(broken) or _ws.can_dual(null):
		_fail("Zweihändige Waffe, Manipulator, kaputte oder leere Waffe darf nicht beidhändig sein")
		return
	_ok("Regel OK (nur einhändige, intakte Schusswaffen: Pistole, MP)")
	_mark("rule")


# ------------------------------------------------------------
# Wahl + Visual
# ------------------------------------------------------------

func _pick() -> void:
	_ws.equip(ModuleLibrary.build_default_pistol())
	Game.store_weapon(_make("MP Maschinenpistole"))
	Game.store_weapon(_make("Pumpgun"))
	if not _ws.toggle_dual():
		_fail("Beidhändigkeit lässt sich nicht aktivieren")
		return
	var lw := _ws.get_left_weapon()
	if lw == null or lw.display_name != "MP Maschinenpistole":
		_fail("Zweite Waffe falsch gewählt (%s)" % (lw.display_name if lw != null else "null"))
		return
	_ok("Wahl OK (rechts %s, links %s)" % [_ws.get_weapon().display_name, lw.display_name])
	_mark("pick")


func _visual() -> void:
	var fp := _ws._dual._fp
	var tp := _ws._dual._tp
	if not _ws.is_dual() or fp == null or tp == null or _ws._dual.muzzle == null:
		_fail("Zweite Waffe nicht sichtbar (fp=%s tp=%s muzzle=%s)" % [
			str(fp != null), str(tp != null), str(_ws._dual.muzzle != null)])
		return
	if fp.position.x >= 0.0 or fp.get_parent() != _player.get_camera():
		_fail("Linke Waffe sitzt nicht links an der Kamera")
		return
	_ok("Visual OK (FP links an der Kamera, TP an der linken Hand, Mündung vorhanden)")
	_mark("visual")


# ------------------------------------------------------------
# Doppelschuss
# ------------------------------------------------------------

func _place_target() -> void:
	_target = Target.new()
	_target.collision_layer = 1
	_target.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(2.0, 3.0, 1.0)
	cs.shape = bs
	_target.add_child(cs)
	_world.add_child(_target)
	var cam := _player.get_camera()
	_target.global_position = cam.global_position - cam.global_transform.basis.z * 3.0
	_mark("target")


func _fire() -> void:
	var r := _ws.get_weapon()
	var l := _ws.get_left_weapon()
	if r == null or l == null or _target == null:
		_fail("Voraussetzungen für den Doppelschuss fehlen")
		return
	r.current_ammo = 5
	l.current_ammo = 5
	_ws._cooldown = 0.0
	_ws._fire_hitscan()
	if r.current_ammo != 4 or l.current_ammo != 4:
		_fail("Munition falsch (rechts %d, links %d, erwartet je 4)" % [r.current_ammo, l.current_ammo])
		return
	var want: Array = [r.get_stat("damage"), l.get_stat("damage")]
	want.sort()
	var got: Array = _target.hits.duplicate()
	got.sort()
	if got.size() != 2 or absf(float(got[0]) - float(want[0])) > 0.01 or absf(float(got[1]) - float(want[1])) > 0.01:
		_fail("Schaden falsch (Treffer %s, erwartet %s)" % [str(got), str(want)])
		return
	var slow := maxf(r.get_fire_interval(), l.get_fire_interval())
	if _ws._cooldown < slow - 0.001:
		_fail("Cooldown zu kurz (%.3f statt %.3f s)" % [_ws._cooldown, slow])
		return
	_ok("Doppelschuss OK (2 Treffer: %.0f + %.0f Schaden, Cooldown %.3f s)" % [got[0], got[1], _ws._cooldown])
	_mark("fire")


func _reload() -> void:
	var r := _ws.get_weapon()
	var l := _ws.get_left_weapon()
	if r == null or l == null:
		_fail("Waffen fehlen beim Nachladen")
		return
	_send("reload")
	if r.current_ammo != r.get_magazine_size() or l.current_ammo != l.get_magazine_size():
		_fail("Nachladen füllt nicht beide Waffen (rechts %d, links %d)" % [r.current_ammo, l.current_ammo])
		return
	_ok("Nachladen OK (beide Magazine voll: %d + %d)" % [r.current_ammo, l.current_ammo])
	_mark("reload")


# ------------------------------------------------------------
# Wechsel + Umschalten
# ------------------------------------------------------------

func _switch() -> void:
	_ws.equip(_make("Pumpgun"))
	if _ws.is_dual() or _ws._dual._fp != null or _ws.get_left_weapon() != null:
		_fail("Zweihändige Waffe beendet die Beidhändigkeit nicht")
		return
	_ws.equip(ModuleLibrary.build_default_pistol())
	if not _ws.toggle_dual():
		_fail("Beidhändigkeit nach dem Wechsel nicht wieder möglich")
		return
	_ok("Wechsel OK (Pumpgun → einhändig, Pistole → wieder beidhändig)")
	_mark("switch")


func _toggle() -> void:
	_send("dual_wield")
	if _ws.is_dual() or _ws._dual._fp != null:
		_fail("Taste J legt die zweite Waffe nicht ab")
		return
	_send("dual_wield")
	if not _ws.is_dual():
		_fail("Taste J aktiviert die Beidhändigkeit nicht")
		return
	var original_joypad_events: Array[InputEvent] = []
	for input_event in InputMap.action_get_events(&"dual_wield"):
		if input_event is InputEventJoypadButton or input_event is InputEventJoypadMotion:
			original_joypad_events.append(input_event.duplicate())
	for input_event in InputMap.action_get_events(&"dual_wield").duplicate():
		if input_event is InputEventJoypadButton or input_event is InputEventJoypadMotion:
			InputMap.action_erase_event(&"dual_wield", input_event)
	var dual_axis_binding := InputEventJoypadMotion.new()
	dual_axis_binding.axis = JOY_AXIS_TRIGGER_RIGHT
	dual_axis_binding.axis_value = 1.0
	dual_axis_binding.device = -1
	InputMap.action_add_event(&"dual_wield", dual_axis_binding)
	var dual_axis_input := InputEventJoypadMotion.new()
	dual_axis_input.axis = JOY_AXIS_TRIGGER_RIGHT
	dual_axis_input.axis_value = 1.0
	Gamepad._input(dual_axis_input)
	_ws._unhandled_input(dual_axis_input)
	Gamepad._input(dual_axis_input)
	_ws._unhandled_input(dual_axis_input)
	var axis_repeat_suppressed := not _ws.is_dual()
	var dual_axis_neutral := dual_axis_input.duplicate() as InputEventJoypadMotion
	dual_axis_neutral.axis_value = 0.0
	Gamepad._input(dual_axis_neutral)
	_ws._unhandled_input(dual_axis_neutral)
	Gamepad._input(dual_axis_input)
	_ws._unhandled_input(dual_axis_input)
	var axis_repress_works := _ws.is_dual()
	Gamepad._input(dual_axis_neutral)
	for input_event in InputMap.action_get_events(&"dual_wield").duplicate():
		if input_event is InputEventJoypadButton or input_event is InputEventJoypadMotion:
			InputMap.action_erase_event(&"dual_wield", input_event)
	for input_event in original_joypad_events:
		InputMap.action_add_event(&"dual_wield", input_event)
	Gamepad.joypad_binding_changed.emit(&"dual_wield")
	if not axis_repeat_suppressed or not axis_repress_works:
		_fail("Dual-Wield-Achse toggelt bei Halte-Repeat oder bleibt nach Neutralstellung blockiert")
		return
	_ok("Umschalten OK (J und einmalige Controller-Achse)")
	_mark("toggle")


# ------------------------------------------------------------
# Speichern/Laden + Eingabe
# ------------------------------------------------------------

func _save() -> void:
	var lw := _ws.get_left_weapon()
	var left_name := lw.display_name if lw != null else ""
	Game.save_game()
	_send("dual_wield")   # vor dem Laden ablegen
	if _ws.is_dual():
		_fail("Beidhändigkeit vor dem Laden nicht abgelegt")
		return
	if not Game.load_game():
		_fail("Spielstand lädt nicht")
		return
	lw = _ws.get_left_weapon()
	if not _ws.is_dual() or lw == null or lw.display_name != left_name:
		_fail("Beidhändigkeit nach dem Laden nicht wiederhergestellt")
		return
	_ok("Speichern/Laden OK (linke Waffe %s wiederhergestellt)" % left_name)
	_mark("save")


func _key() -> void:
	if not InputMap.has_action("dual_wield"):
		_fail("Eingabeaktion dual_wield fehlt")
		return
	var found := false
	for ev in InputMap.action_get_events("dual_wield"):
		if ev is InputEventKey and (ev as InputEventKey).physical_keycode == 74:
			found = true
	if not found:
		_fail("dual_wield liegt nicht auf J")
		return
	_ok("Eingabe OK (dual_wield auf J)")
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
		print("[P82] PASS — alle Checks grün (Regel, Wahl, Visual, Doppelschuss, Nachladen, Wechsel, Umschalten, Speichern, Eingabe)")
		get_tree().quit(0)
	else:
		print("[P82] FAIL — %d Fehler" % _failures.size())
		get_tree().quit(1)
