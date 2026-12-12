class_name Workbench
extends StaticBody3D
## ============================================================
## Workbench — 3D-Waffen-Werkbank (Phase 3)
## ------------------------------------------------------------
## PERFORMANCE:
##  * Eigene Inspektions-Kamera (make_current) statt Szenen-Reload;
##    Spieler-Bewegung ist über Game.workbench_active eingefroren.
##  * Vorschau-Waffe teilt sich Meshes/Materialien mit FP/TP (Assembler).
##  * Zerlegung = Positions-Offset (set_explode), KEIN Mesh-Rebuild pro Frame.
##  * HUD nur 4 Hz aktualisiert; Modul-Definitionen sind geteilte Resources.
##  * Craften verbraucht Komponenten aus Game.components (Daten, kein Node).
## ------------------------------------------------------------
## Bedienung (im Werkbank-Modus):
##  Maus/rechter Stick = Inspektion | Rad = Zoom | 1-7 = Slot
##  D-Pad = Slot/Modul | A = bauen | B = verlassen
##  T/G = Tuning +/- | Tab = Zerlegung | M = Manipulator
## ============================================================

var _player: PlayerController = null
var _active: bool = false
var _preview_pivot: Node3D
var _preview: Node3D = null
var _camera: Camera3D
var _hud: CanvasLayer
var _info: RichTextLabel
var _working: WeaponResource
var _slot: int = 0
var _candidate_idx: Dictionary = {}
var _explode: float = 0.0
var _explode_target: float = 0.0
var _yaw: float = 0.0
var _pitch: float = 0.0
var _cam_dist: float = 1.5
var _hud_timer: float = 0.0
var _auto_rotate: bool = true
var _idle_timer: float = 0.0


func _ready() -> void:
	collision_layer = 32          # interactable
	collision_mask = 0
	add_to_group("workbench")
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(2.4, 0.4, 1.0)
	col.shape = bs
	col.position = Vector3(0, 0.95, 0)
	add_child(col)
	_preview_pivot = Node3D.new()
	_preview_pivot.position = Vector3(0, 1.45, 0)
	add_child(_preview_pivot)
	_camera = Camera3D.new()
	_camera.position = Vector3(0, 1.55, _cam_dist)
	_camera.fov = 50.0
	_camera.near = 0.05
	_camera.far = 30.0
	add_child(_camera)
	_build_hud()
	_working = ModuleLibrary.build_default_pistol()


## Vom Greifer (E) aufgerufen: Werkbank-Modus betreten.
func on_interact(player: Node) -> void:
	activate(player as PlayerController)


func activate(player: PlayerController) -> void:
	if player == null:
		return
	_player = player
	_active = true
	Game.workbench_active = true
	var ws := player.get_weapon_system()
	if ws != null and ws.get_weapon() != null:
		_working = ws.get_weapon().duplicate(true)
	else:
		_working = ModuleLibrary.build_default_pistol()
	_camera.make_current()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_hud.visible = true
	_auto_rotate = true
	_rebuild_preview()
	_update_hud()
	Game.show_hint("Werkbank — " + _controls_hint(), 5.0)


func deactivate() -> void:
	if not _active:
		return
	_active = false
	Game.workbench_active = false
	if _player != null and _player.get_weapon_system() != null:
		_player.get_weapon_system().equip(_working)
		_player.get_camera().make_current()
	_hud.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if _preview != null:
		_preview.queue_free()
		_preview = null


func _unhandled_input(event: InputEvent) -> void:
	if not _active:
		return
	if event.is_action_pressed("ui_cancel"):
		deactivate()
		get_viewport().set_input_as_handled()
		return
	if _handle_action_event(event):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var m := event as InputEventMouseMotion
		_yaw -= m.relative.x * 0.006
		_pitch = clampf(_pitch - m.relative.y * 0.006, -1.2, 1.2)
		_auto_rotate = false
		_idle_timer = 0.0
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_cam_dist = clampf(_cam_dist - 0.15, 0.7, 3.0)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_cam_dist = clampf(_cam_dist + 0.15, 0.7, 3.0)


func _handle_action_event(event: InputEvent) -> bool:
	# Preserve direct number-key slot selection, but route it through InputMap
	# so the keys remain rebindable and controller mappings can be added.
	for slot_index in range(7):
		if Gamepad.joypad_action_just_pressed(event, StringName("workbench_slot_%d" % (slot_index + 1))):
			select_slot(slot_index)
			return true
	# Standard UI actions supply keyboard arrows and D-pad navigation consistently.
	if Gamepad.joypad_action_just_pressed(event, &"ui_up"):
		select_slot(_slot - 1)
		return true
	if Gamepad.joypad_action_just_pressed(event, &"ui_down"):
		select_slot(_slot + 1)
		return true
	if Gamepad.joypad_action_just_pressed(event, &"ui_left"):
		cycle_module(-1)
		return true
	if Gamepad.joypad_action_just_pressed(event, &"ui_right"):
		cycle_module(1)
		return true
	if Gamepad.joypad_action_just_pressed(event, &"ui_accept"):
		craft_current()
		return true
	if Gamepad.joypad_action_just_pressed(event, &"workbench_module_previous"):
		cycle_module(-1)
		return true
	if Gamepad.joypad_action_just_pressed(event, &"workbench_module_next"):
		cycle_module(1)
		return true
	if Gamepad.joypad_action_just_pressed(event, &"workbench_craft"):
		craft_current()
		return true
	if Gamepad.joypad_action_just_pressed(event, &"workbench_tune_up"):
		tune(0.1)
		return true
	if Gamepad.joypad_action_just_pressed(event, &"workbench_tune_down"):
		tune(-0.1)
		return true
	if Gamepad.joypad_action_just_pressed(event, &"workbench_disassemble"):
		toggle_disassemble()
		return true
	if Gamepad.joypad_action_just_pressed(event, &"workbench_manipulator"):
		craft_manipulator()
		return true
	return false


func _process(delta: float) -> void:
	if not _active:
		return
	# Zerlegung weich animieren (kein Rebuild).
	_explode = lerpf(_explode, _explode_target, delta * 6.0)
	if _preview != null:
		WeaponMeshAssembler.set_explode(_preview, _explode)
	# Auto-Rotation nach 2 s ohne Maus-Eingabe (360°-Inspektion).
	_idle_timer += delta
	if _idle_timer > 2.0:
		_auto_rotate = true
	var look := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	if look.length() > 0.12:
		_yaw -= look.x * delta * 2.2
		_pitch = clampf(_pitch - look.y * delta * 2.2, -1.2, 1.2)
		_auto_rotate = false
		_idle_timer = 0.0
	if _auto_rotate:
		_yaw += delta * 0.5
	_preview_pivot.rotation = Vector3(_pitch, _yaw, 0)
	_camera.position = Vector3(0, 1.55, _cam_dist)
	_camera.look_at(_preview_pivot.global_position, Vector3.UP)
	_hud_timer += delta
	if _hud_timer >= 0.25:
		_hud_timer = 0.0
		_update_hud()


# ------------------------------------------------------------
# Crafting / Tuning / Slots (auch headless testbar)
# ------------------------------------------------------------

func select_slot(i: int) -> void:
	_slot = clampi(i, 0, 6)
	_update_hud()


func cycle_module(dir: int) -> void:
	var list := ModuleLibrary.for_slot(_slot as WeaponResource.Slot)
	var count := list.size()
	if count == 0:
		return
	var cur: int = _candidate_idx.get(_slot, -1)
	# Bereich: -1 (kein Modul) .. count-1
	cur += dir
	if cur >= count:
		cur = -1
	elif cur < -1:
		cur = count - 1
	_candidate_idx[_slot] = cur
	_update_hud()


func craft_current() -> void:
	var idx: int = _candidate_idx.get(_slot, -1)
	if idx == -1:
		_working.set_module(_slot as WeaponResource.Slot, null)
		_working.is_customized = true   # Phase 35: Modul-Änderung -> Assembler-Visual
		_rebuild_preview()
		_update_hud()
		Game.show_hint("Modul entfernt", 0.8)
		return
	var list := ModuleLibrary.for_slot(_slot as WeaponResource.Slot)
	var m: AttachmentModule = list[idx]
	if not m.craft_components.is_empty():
		if not Game.consume_components(m.craft_components):
			Game.show_hint("Nicht genug Komponenten für " + m.display_name, 1.2)
			return
	_working.set_module(_slot as WeaponResource.Slot, m)
	_working.is_customized = true   # Phase 35: Modul-Änderung -> Assembler-Visual
	_rebuild_preview()
	_update_hud()
	Game.show_hint("Eingebaut: " + m.display_name, 1.0)


func tune(d: float) -> void:
	_working.tuning = clampf(_working.tuning + d, -1.0, 1.0)
	_working.is_customized = true   # Phase 35: Tuning -> Assembler-Visual
	_update_hud()


func toggle_disassemble() -> void:
	_explode_target = 1.0 if _explode_target < 0.5 else 0.0


func craft_manipulator() -> void:
	var recipe := ModuleLibrary.manipulator_recipe()
	if not Game.consume_components(recipe):
		Game.show_hint("Manipulator-Rezept: zu wenig Komponenten", 1.2)
		return
	_working = ModuleLibrary.build_manipulator()
	_rebuild_preview()
	_update_hud()
	Game.show_hint("Gravitations-Manipulator gebaut! [%s] zum Ausrüsten" % _key_action_prompt(&"ui_cancel", "Esc"), 1.5)


func _rebuild_preview() -> void:
	if _preview != null:
		_preview.queue_free()
	_preview = WeaponMeshAssembler.assemble(_working, _explode)
	_preview.scale = Vector3(2.6, 2.6, 2.6)
	_preview_pivot.add_child(_preview)


# ------------------------------------------------------------
# HUD
# ------------------------------------------------------------

func _build_hud() -> void:
	_hud = CanvasLayer.new()
	_hud.layer = 15
	_hud.visible = false
	add_child(_hud)
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	panel.position = Vector2(12, -260)
	panel.custom_minimum_size = Vector2(560, 248)
	_hud.add_child(panel)
	_info = RichTextLabel.new()
	_info.bbcode_enabled = true
	_info.fit_content = true
	_info.scroll_active = false
	_info.custom_minimum_size = Vector2(540, 236)
	_info.add_theme_font_size_override("normal_font_size", 14)
	panel.add_child(_info)


func _joypad_prompt(action: StringName, fallback: String) -> String:
	if Gamepad == null:
		return fallback
	return Gamepad.joypad_action_label(action, fallback)


func _key_action_prompt(action: StringName, key_label: String) -> String:
	if Gamepad == null:
		return key_label
	var pad_label := Gamepad.joypad_binding_summary(action)
	if pad_label == "Nicht belegt":
		return key_label
	return "%s (Pad %s)" % [key_label, pad_label]


func _controls_hint() -> String:
	var slots := "D-Pad/1–7"
	if Gamepad != null:
		var slot_bindings: Array[String] = []
		for slot_index in range(7):
			var action := StringName("workbench_slot_%d" % (slot_index + 1))
			var pad_label := Gamepad.joypad_binding_summary(action)
			if pad_label != "Nicht belegt":
				slot_bindings.append("%d:%s" % [slot_index + 1, pad_label])
		if not slot_bindings.is_empty():
			slots += " / Pad " + ", ".join(slot_bindings)
	var craft := "%s / %s" % [_key_action_prompt(&"workbench_craft", "F"), _joypad_prompt(&"ui_accept", "A")]
	var modules := "%s/%s" % [
		_key_action_prompt(&"workbench_module_previous", "Q"),
		_key_action_prompt(&"workbench_module_next", "E"),
	]
	return "Maus/RS drehen | %s Slot | %s Modul | Bauen %s | Beenden Esc/%s | Tuning %s/%s | Zerlegung %s | Manipulator %s" % [
		slots, modules, craft, _joypad_prompt(&"ui_cancel", "B"),
		_key_action_prompt(&"workbench_tune_up", "T"), _key_action_prompt(&"workbench_tune_down", "G"),
		_key_action_prompt(&"workbench_disassemble", "Tab"), _key_action_prompt(&"workbench_manipulator", "M"),
	]


func _update_hud() -> void:
	if _info == null:
		return
	var slot_name: String = WeaponResource.SLOT_NAMES[_slot]
	var list := ModuleLibrary.for_slot(_slot as WeaponResource.Slot)
	var idx: int = _candidate_idx.get(_slot, -1)
	var cand := "(kein Modul)"
	var recipe_txt := ""
	if idx >= 0 and idx < list.size():
		var m: AttachmentModule = list[idx]
		cand = m.display_name
		if not m.craft_components.is_empty():
			var parts: Array[String] = []
			for id in m.craft_components:
				var have := int(Game.components.get(id, 0))
				var need := int(m.craft_components[id])
				var col := "00ff66" if have >= need else "ff5555"
				parts.append("[color=#%s]%s %d/%d[/color]" % [col, Game.component_name(id), have, need])
			recipe_txt = "Rezept: " + ", ".join(parts)
		if m.description != "":
			recipe_txt += "\n" + m.description
	var comp_line := ""
	for id in ModuleLibrary.COMPONENTS:
		comp_line += "%s:%d  " % [Game.component_name(id), int(Game.components.get(id, 0))]
	_info.text = "[b]WERKBANK — Hybrid-Crafting[/b]\nSlot [color=#ffcc00]%d: %s[/color]  |  Kandidat: [color=#66ccff]%s[/color]\n%s\n\n[b]Waffe:[/b] %s\n\n[b]Komponenten:[/b] %s\n\n[color=#aaaaaa]Rad Zoom | %s[/color]" % [
		_slot + 1, slot_name, cand, recipe_txt, _working.summary(), comp_line, _controls_hint()]


# ------------------------------------------------------------
# Test-/Status-Getter
# ------------------------------------------------------------

func is_active() -> bool:
	return _active


func get_working() -> WeaponResource:
	return _working


func get_slot() -> int:
	return _slot


func get_explode_target() -> float:
	return _explode_target
