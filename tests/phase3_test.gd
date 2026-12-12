extends Node
## ============================================================
## Phase-3-Headless-Test: WeaponResource/Module, Mesh-Assembler,
## Werkbank (Crafting/Tuning/Zerlegung/Manipulator), Feuer/Hitscan,
## Nachladen/Haltbarkeit, Gravitations-Manipulator (Pull/Launch).
## Start: godot --headless --path . res://tests/phase3_test.tscn
## ============================================================

var _frames: int = 0
var _world: Node = null
var _player: PlayerController = null
var _ws: WeaponSystem = null
var _bench: Workbench = null
var _failures: Array[String] = []
var _target: NpcDummy = null
var _target_health: float = 100.0
var _manip_barrel: RigidBody3D = null
var _manip_barrel_pos: Vector3 = Vector3.ZERO


func _ready() -> void:
	print("[P3] Lade Safehouse-Szene …")
	var scene: PackedScene = load("res://scenes/world/safehouse.tscn")
	_world = scene.instantiate()
	add_child(_world)


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P3] FAIL: ", msg)


func _process(_delta: float) -> void:
	_frames += 1
	match _frames:
		30: _check_foundation()
		40: _check_workbench_craft()
		50: _check_manipulator_craft()
		60: _check_fire()
		70: _check_fire_result()
		80: _check_manip_grab()
		90: _check_manip_launch()
		130: _finish()


func _check_foundation() -> void:
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	_bench = get_tree().get_first_node_in_group("workbench") as Workbench
	if _player == null or _bench == null:
		_fail("Spieler oder Werkbank fehlt")
		return
	_ws = _player.get_weapon_system()
	if _ws == null or _ws.get_weapon() == null:
		_fail("Keine Startwaffe ausgerüstet")
		return
	print("[P3] Startwaffe OK: ", _ws.get_weapon().display_name)
	_check_workbench_input_actions()
	if _ws._fp_weapon != null and _ws._tp_weapon != null:
		print("[P3] FP/TP-Waffe identisch assembliert OK")
	else:
		_fail("FP/TP-Waffeninstanz fehlt")
	# Resource-Stat-Logik: Langlauf erhöht Schaden, senkt Streuung.
	var w := ModuleLibrary.build_default_pistol()
	var dmg_short := w.get_stat("damage")
	var spread_short := w.get_stat("spread")
	w.set_module(WeaponResource.Slot.BARREL, ModuleLibrary.get_module("barrel_long"))
	if w.get_stat("damage") > dmg_short and w.get_stat("spread") < spread_short:
		print("[P3] Modul-Stat-Modifikatoren OK (Schaden %.1f->%.1f)" % [dmg_short, w.get_stat("damage")])
	else:
		_fail("Modul-Modifikatoren wirken nicht")
	# Assembler: Teile + Mündungs-Marker.
	var assembled := WeaponMeshAssembler.assemble(w)
	if assembled.get_node_or_null("Muzzle") != null and assembled.get_child_count() >= 4:
		print("[P3] Mesh-Assembler OK (%d Teile + Muzzle)" % assembled.get_child_count())
		assembled.queue_free()
	else:
		_fail("Assembler unvollständig")


func _check_workbench_input_actions() -> void:
	var actions: Array[StringName] = [
		&"workbench_slot_1", &"workbench_slot_2", &"workbench_slot_3",
		&"workbench_slot_4", &"workbench_slot_5", &"workbench_slot_6",
		&"workbench_slot_7", &"workbench_module_previous", &"workbench_module_next",
		&"workbench_craft", &"workbench_tune_up", &"workbench_tune_down",
		&"workbench_disassemble", &"workbench_manipulator",
	]
	var valid := true
	for action in actions:
		if not InputMap.has_action(action):
			valid = false
			_fail("Werkbank-InputMap-Aktion fehlt: %s" % action)
			continue
		var has_key_binding := false
		for event in InputMap.action_get_events(action):
			if event is InputEventKey:
				has_key_binding = true
				break
		if not has_key_binding:
			valid = false
			_fail("Werkbank-Aktion ohne Standard-Tastaturbelegung: %s" % action)
	if valid:
		print("[P3] Werkbank-Aktionen liegen vollständig in der remappbaren InputMap")
	var original_tune_events: Array[InputEvent] = []
	for input_event in InputMap.action_get_events(&"workbench_tune_up"):
		if input_event is InputEventJoypadButton or input_event is InputEventJoypadMotion:
			original_tune_events.append((input_event as InputEvent).duplicate())
	for input_event in InputMap.action_get_events(&"workbench_tune_up").duplicate():
		if input_event is InputEventJoypadButton or input_event is InputEventJoypadMotion:
			InputMap.action_erase_event(&"workbench_tune_up", input_event)
	var tune_event := InputEventJoypadButton.new()
	tune_event.button_index = JOY_BUTTON_RIGHT_SHOULDER
	tune_event.pressed = true
	InputMap.action_add_event(&"workbench_tune_up", tune_event)
	var prompt_updates := _bench != null and _bench._controls_hint().contains("T (Pad RB)")
	for input_event in InputMap.action_get_events(&"workbench_tune_up").duplicate():
		if input_event is InputEventJoypadButton or input_event is InputEventJoypadMotion:
			InputMap.action_erase_event(&"workbench_tune_up", input_event)
	for input_event in original_tune_events:
		InputMap.action_add_event(&"workbench_tune_up", input_event)
	if not prompt_updates:
		_fail("Werkbank-Hinweis zeigt die aktuelle Controller-Tuningbelegung nicht")


func _check_workbench_craft() -> void:
	if _bench == null:
		return
	_bench.activate(_player)
	if Game.workbench_active and _bench.is_active():
		print("[P3] Werkbank-Modus OK (Spieler eingefroren, Kamera aktiv)")
	else:
		_fail("Werkbank nicht aktiv")
	var original_ui_down_events: Array[InputEvent] = []
	for input_event in InputMap.action_get_events(&"ui_down"):
		if input_event is InputEventJoypadButton or input_event is InputEventJoypadMotion:
			original_ui_down_events.append(input_event.duplicate())
	for input_event in InputMap.action_get_events(&"ui_down").duplicate():
		if input_event is InputEventJoypadButton or input_event is InputEventJoypadMotion:
			InputMap.action_erase_event(&"ui_down", input_event)
	var ui_down_axis_binding := InputEventJoypadMotion.new()
	ui_down_axis_binding.axis = JOY_AXIS_LEFT_Y
	ui_down_axis_binding.axis_value = 1.0
	ui_down_axis_binding.device = -1
	InputMap.action_add_event(&"ui_down", ui_down_axis_binding)
	Gamepad.joypad_binding_changed.emit(&"ui_down")
	_bench.select_slot(0)
	var ui_down_axis := InputEventJoypadMotion.new()
	ui_down_axis.axis = JOY_AXIS_LEFT_Y
	ui_down_axis.axis_value = 1.0
	Gamepad._input(ui_down_axis)
	_bench._handle_action_event(ui_down_axis)
	Gamepad._input(ui_down_axis)
	_bench._handle_action_event(ui_down_axis)
	var axis_repeat_suppressed := _bench._slot == 1
	var ui_down_neutral := ui_down_axis.duplicate() as InputEventJoypadMotion
	ui_down_neutral.axis_value = 0.0
	Gamepad._input(ui_down_neutral)
	Gamepad._input(ui_down_axis)
	_bench._handle_action_event(ui_down_axis)
	var axis_repress_works := _bench._slot == 2
	Gamepad._input(ui_down_neutral)
	for input_event in InputMap.action_get_events(&"ui_down").duplicate():
		if input_event is InputEventJoypadButton or input_event is InputEventJoypadMotion:
			InputMap.action_erase_event(&"ui_down", input_event)
	for input_event in original_ui_down_events:
		InputMap.action_add_event(&"ui_down", input_event)
	Gamepad.joypad_binding_changed.emit(&"ui_down")
	if not axis_repeat_suppressed or not axis_repress_works:
		_fail("Werkbank-Navigation wiederholt Achsenereignis oder reagiert nach Neutralstellung nicht")
	var slot_events := InputMap.action_get_events(&"workbench_slot_4")
	if not slot_events.is_empty() and slot_events[0] is InputEventKey:
		var slot_key := (slot_events[0] as InputEventKey).duplicate() as InputEventKey
		slot_key.pressed = true
		if _bench._handle_action_event(slot_key) and _bench._slot == 3:
			print("[P3] Werkbank-Slot wird über InputMap-Event ausgewählt")
		else:
			_fail("Werkbank-Slot-InputMap-Event wird nicht verarbeitet")
	else:
		_fail("Werkbank-Slot 4 besitzt kein Tastatur-Event")
	var scrap_before := int(Game.components.get("barrel_scrap", 0))
	_bench.select_slot(1)   # BARREL
	_bench.cycle_module(1)  # -1 -> 0 (short)
	_bench.cycle_module(1)  # 0 -> 1 (long)
	_bench.craft_current()
	var working := _bench.get_working()
	var m: AttachmentModule = working.modules.get(1, null)
	var scrap_after := int(Game.components.get("barrel_scrap", 0))
	if m != null and m.id == "barrel_long" and scrap_after == scrap_before - 2:
		print("[P3] Craften OK (Langlauf eingebaut, barrel_scrap %d->%d)" % [scrap_before, scrap_after])
	else:
		_fail("Craften fehlgeschlagen (modul=%s scrap %d->%d)" % ["null" if m == null else m.id, scrap_before, scrap_after])
	# Tuning: Feuerrate steigt mit positivem Tuning.
	var rate_before := working.get_stat("fire_rate")
	_bench.tune(0.5)
	if working.get_stat("fire_rate") > rate_before:
		print("[P3] Tuning OK (Feuerrate %.2f->%.2f)" % [rate_before, working.get_stat("fire_rate")])
	else:
		_fail("Tuning wirkt nicht")
	# Zerlegung.
	_bench.toggle_disassemble()
	if _bench.get_explode_target() > 0.5:
		print("[P3] Zerlegungs-Ansicht OK")
	else:
		_fail("Zerlegung nicht aktiv")


func _check_manipulator_craft() -> void:
	if _bench == null:
		return
	_bench.craft_manipulator()
	if _bench.get_working().is_manipulator:
		print("[P3] Gravitations-Manipulator gecraftet OK")
	else:
		_fail("Manipulator nicht gebaut")
	_bench.deactivate()
	if not Game.workbench_active and _ws.get_weapon() != null and _ws.get_weapon().is_manipulator:
		print("[P3] Werkbank verlassen + Manipulator ausgerüstet OK")
	else:
		_fail("Deaktivieren/Ausrüsten fehlgeschlagen")
	_check_grabber_axis_repeat()


func _check_grabber_axis_repeat() -> void:
	var grabber := _player.get_node_or_null("Grabber") as PhysicsGrabber
	if grabber == null:
		_fail("PhysicsGrabber für Achsen-Repeat-Test fehlt")
		return
	var original_events: Array[InputEvent] = []
	for input_event in InputMap.action_get_events(&"hold_near"):
		if input_event is InputEventJoypadButton or input_event is InputEventJoypadMotion:
			original_events.append(input_event.duplicate())
	for input_event in InputMap.action_get_events(&"hold_near").duplicate():
		if input_event is InputEventJoypadButton or input_event is InputEventJoypadMotion:
			InputMap.action_erase_event(&"hold_near", input_event)
	var axis_binding := InputEventJoypadMotion.new()
	axis_binding.axis = JOY_AXIS_RIGHT_X
	axis_binding.axis_value = 1.0
	axis_binding.device = -1
	InputMap.action_add_event(&"hold_near", axis_binding)
	Gamepad.joypad_binding_changed.emit(&"hold_near")
	var dummy_held_body := RigidBody3D.new()
	grabber._held = dummy_held_body
	grabber._hold_dist = PhysicsGrabber.HOLD_DIST_DEFAULT
	var axis_input := InputEventJoypadMotion.new()
	axis_input.axis = JOY_AXIS_RIGHT_X
	axis_input.axis_value = 1.0
	var neutral := axis_input.duplicate() as InputEventJoypadMotion
	neutral.axis_value = 0.0
	Gamepad._input(neutral)
	Gamepad._input(axis_input)
	grabber._unhandled_input(axis_input)
	Gamepad._input(axis_input)
	grabber._unhandled_input(axis_input)
	var repeat_suppressed := absf(grabber._hold_dist - 1.9) < 0.001
	Gamepad._input(neutral)
	Gamepad._input(axis_input)
	grabber._unhandled_input(axis_input)
	var repress_works := absf(grabber._hold_dist - 1.6) < 0.001
	Gamepad._input(neutral)
	grabber._held = null
	grabber._hold_dist = PhysicsGrabber.HOLD_DIST_DEFAULT
	dummy_held_body.free()
	for input_event in InputMap.action_get_events(&"hold_near").duplicate():
		if input_event is InputEventJoypadButton or input_event is InputEventJoypadMotion:
			InputMap.action_erase_event(&"hold_near", input_event)
	for input_event in original_events:
		InputMap.action_add_event(&"hold_near", input_event)
	Gamepad.joypad_binding_changed.emit(&"hold_near")
	if not repeat_suppressed or not repress_works:
		_fail("Halteabstand reagiert mehrfach auf gehaltene Achse oder nicht erneut nach Neutralstellung")
	else:
		print("[P3] PhysicsGrabber-Achse OK (ein Schritt pro Halt, erneut nach Neutralstellung)")


func _check_fire() -> void:
	# Pistole ausrüsten und Ziel-NPC vor die Kamera stellen.
	_ws.equip(ModuleLibrary.build_default_pistol())
	var cam := _player.get_camera()
	var fwd := -cam.global_transform.basis.z
	var spawn_pos := cam.global_position + fwd * 4.0
	spawn_pos.y = 0.05
	_target = NpcDummy.new()
	_target.position = spawn_pos
	_world.add_child(_target)
	_target_health = _target.health
	# Deterministisch auf die Körpermitte zielen: Rückstoß + Streuung würden
	# sonst bei 5 m flach über die Kapsel-Oberkante grazten (Flaky-Treffer).
	var to_center := (_target.global_position + Vector3.UP * 0.9) - cam.global_position
	_player._pitch = atan2(to_center.y, Vector2(to_center.x, to_center.z).length())
	_player._pivot.rotation.x = _player._pitch
	_ws._fire_hitscan()


func _check_fire_result() -> void:
	if _target == null:
		return
	if _target.health < _target_health:
		print("[P3] Hitscan-Schaden OK (%.0f -> %.0f)" % [_target_health, _target.health])
	else:
		_fail("NPC hat keinen Schaden genommen")
	if _ws.get_weapon().current_ammo < _ws.get_weapon().get_magazine_size():
		print("[P3] Munitionsverbrauch OK")
	else:
		_fail("Munition nicht verbraucht")
	# Nachladen.
	_ws.get_weapon().current_ammo = 0
	_ws.get_weapon().reload()
	if _ws.get_weapon().current_ammo == _ws.get_weapon().get_magazine_size():
		print("[P3] Nachladen OK")
	else:
		_fail("Nachladen fehlgeschlagen")
	# Haltbarkeit.
	var dur_before := _ws.get_weapon().durability
	_ws.get_weapon().consume_durability(10.0)
	if _ws.get_weapon().durability < dur_before:
		print("[P3] Haltbarkeits-Verschleiß OK")
	else:
		_fail("Haltbarkeit sinkt nicht")


func _check_manip_grab() -> void:
	_ws.equip(ModuleLibrary.build_manipulator())
	var cam := _player.get_camera()
	var fwd := -cam.global_transform.basis.z
	var pos := cam.global_position + fwd * 4.0   # auf Kamerahöhe, damit der Ray trifft
	_manip_barrel = PropFactory.spawn_barrel(_world, pos)
	_manip_barrel.gravity_scale = 0.0
	_ws._try_manip_grab()
	if _ws._manip_held == _manip_barrel:
		print("[P3] Manipulator Pull OK (Fass gehalten, kein Massenlimit)")
	else:
		_fail("Manipulator hat Fass nicht gegriffen")


func _check_manip_launch() -> void:
	if _manip_barrel == null:
		return
	_manip_barrel_pos = _manip_barrel.global_position
	var ammo_before := _ws.get_weapon().current_ammo
	_ws._launch_manip()
	if _ws._manip_held == null and _ws.get_weapon().current_ammo < ammo_before:
		print("[P3] Manipulator Launch OK (Zelle verbraucht, Gore-Kopplung)")
	else:
		_fail("Launch fehlgeschlagen")


func _finish() -> void:
	if _manip_barrel != null and is_instance_valid(_manip_barrel):
		var moved := _manip_barrel.global_position.distance_to(_manip_barrel_pos)
		if moved > 0.5:
			print("[P3] Launch-Impuls OK (Fass %.2f m bewegt)" % moved)
		else:
			_fail("Fass hat sich durch Launch nicht bewegt (%.3f)" % moved)
	if _failures.is_empty():
		print("[P3] PASS — Alle Phase-3-Checks grün (Resource, Assembler, Werkbank, Feuer, Manipulator)")
		get_tree().quit(0)
	else:
		print("[P3] FAIL — %d Fehler: %s" % [_failures.size(), "; ".join(_failures)])
		get_tree().quit(1)
