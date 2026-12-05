class_name HeistService
extends Node
## ============================================================
## HeistService — Endgame-Heist „Der Große Kiez-Coup" (Phase 24)
## ------------------------------------------------------------
## GTA5 Heist-Struktur (GTA Wiki [12], Casino-Guide [14]): Planung
## → Setup-Missionen → Finale → Payout mit Crew-Cuts. Berlin:
## KaDeWe-Juwelier-Etage (= Jewel Store Job). Kontakt „Lasse",
## Unlock nach allen 6 Story-Aufträgen. 3 Setups: Fluchtwagen ins
## Versteck, Bohrer+Masken (Werkstatt), Ausgucken (KaDeWe). Finale:
## Tresor anbohren (in Zone stehen) → Beute → 4★ → Flucht zum
## Versteck → Payout €50.000 × 85 % + Elite-Bonus. Cooldown 1 Tag.
## Eine Wahrheit in HeistLib. Menü-Muster wie WarStock.
## ------------------------------------------------------------
## PERFORMANCE: 1 Node + Brett-Menü nur bei Öffnung. Marker =
## unshaded Ringe, nur während Setup/Finale. Auto-Bohren in Zone
## (kein E-Konflikt mit POI-Shop). Kein Timer-Scan außerhalb aktiv.
## ============================================================

enum State { IDLE, SETUP_CAR, SETUP_TOOLS, SETUP_SCOPE, FINALE_APPROACH, FINALE_DRILL, FINALE_ESCAPE }

var _state: State = State.IDLE
var _setup_done: Array[bool] = [false, false, false]
var _completed: int = 0
var _best_payout: int = 0
var _elite_count: int = 0
var _last_heist_day: int = -100
var _elapsed: float = 0.0
var _drill: float = 0.0
var _scope: float = 0.0
var _marker: MeshInstance3D = null
var _car: SandboxVehicle = null
var _player: PlayerController = null
var _layer: CanvasLayer = null
var _menu: PanelContainer = null
var _list: VBoxContainer = null
var _open: bool = false
var _hud: CanvasLayer = null
var _hud_label: Label = null
var _vault_pos: Vector3 = Vector3.ZERO
var _tools_pos: Vector3 = Vector3.ZERO


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("heist_service")
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	var vault := BerlinPOI.by_id(HeistLib.VAULT_POI)
	_vault_pos = BerlinPOI.door_pos(vault) if not vault.is_empty() else Vector3(-660, 0, 280)
	var tools := BerlinPOI.by_id(HeistLib.TOOLS_POI)
	_tools_pos = BerlinPOI.door_pos(tools) if not tools.is_empty() else Vector3(-160, 0, 560)
	_build_menu()
	_build_hud()


func _build_menu() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 12
	add_child(_layer)
	_menu = PanelContainer.new()
	_menu.position = Vector2(12, 140)
	_menu.size = Vector2(460, 380)
	_menu.visible = false
	_layer.add_child(_menu)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(440, 360)
	_menu.add_child(scroll)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 6)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)


func _build_hud() -> void:
	_hud = CanvasLayer.new()
	_hud.layer = 12
	add_child(_hud)
	_hud_label = Label.new()
	_hud_label.add_theme_font_size_override("font_size", 16)
	_hud_label.position = Vector2(20, 450)
	_hud_label.visible = false
	_hud.add_child(_hud_label)


## Vom KiezFon-Kontakt „Lasse" (service: heist) gerufen.
func open_menu() -> void:
	_open = true
	Game.travel_menu_active = true
	_rebuild()
	_sync()


func close() -> void:
	_open = false
	Game.travel_menu_active = false
	_sync()


func _process(_delta: float) -> void:
	_sync()


func _sync() -> void:
	var should := _open and Game.travel_menu_active and not Game.paused
	if _menu.visible != should:
		_menu.visible = should
		if should:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		elif not Game.paused:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if _open and not Game.travel_menu_active:
		_open = false


var _missions_override: int = -1   # Test-Helfer: Story-Aufträge simulieren.


func _missions_completed() -> int:
	if _missions_override >= 0:
		return _missions_override
	if has_node("/root/Missions"):
		return int(get_node("/root/Missions").call("get_completed_count"))
	return 0


func _current_day() -> int:
	var dn := get_tree().get_first_node_in_group("day_night")
	if dn != null and dn.has_method("get_day"):
		return int(dn.call("get_day"))
	return 0


func _days_since() -> int:
	return _current_day() - _last_heist_day


func _rebuild() -> void:
	for ch in _list.get_children():
		_list.remove_child(ch)
		ch.queue_free()
	_add_label("DER GROSSE KIEZ-COUP — KaDeWe", 18, Color(0.95, 0.8, 0.2))
	_add_label("Lasses Planungsbüro  ·  [Esc] schließen", 12, Color(0.6, 0.7, 0.75))
	var mc := _missions_completed()
	if not HeistLib.unlocked(mc):
		_add_label("Noch nicht bereit. Erledige erst alle 6 Story-Aufträge (%d/6)." % mc, 14, Color(0.9, 0.6, 0.4))
		_add_button("Schließen", close)
		return
	_add_label("Beute: € %d  ·  Crew-Cut: € %d  ·  Dein Anteil: € %d" % [
		HeistLib.BASE_TAKE, HeistLib.crew_cut_amount(), HeistLib.payout(false)], 13, Color(0.5, 0.95, 0.6))
	_add_label("Elite (unter 5 min + lebendig): +€ %d" % HeistLib.ELITE_BONUS, 12, Color(0.7, 0.85, 0.9))
	_add_label("Setups:", 15, Color(0.85, 0.9, 0.95))
	for i in range(HeistLib.SETUPS.size()):
		var status := "✓ erledigt" if _setup_done[i] else "offen"
		var col := Color(0.5, 0.8, 0.6) if _setup_done[i] else Color(0.9, 0.85, 0.4)
		_add_label("  %d. %s — %s" % [i + 1, HeistLib.SETUP_NAMES[i], status], 13, col)
		if not _setup_done[i] and _state == State.IDLE:
			var kind := HeistLib.SETUPS[i]
			_add_button("Setup starten: %s" % HeistLib.SETUP_NAMES[i], func() -> void: start_setup(kind))
	if HeistLib.all_setups_done(_setup_done):
		if HeistLib.can_start_finale(_setup_done, mc, _days_since()):
			_add_button("FINALE starten — Der Coup", start_finale)
		else:
			_add_label("Cooldown: Lasse braucht einen Tag Pause zwischen Coups.", 13, Color(0.9, 0.6, 0.4))
	if _completed > 0:
		_add_label("Coups: %d  ·  Bester Payout: € %d  ·  Elite: %d" % [_completed, _best_payout, _elite_count], 12, Color(0.7, 0.85, 0.9))
	_add_button("Schließen", close)


func _add_label(text: String, fsize: int, col: Color) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", fsize)
	l.add_theme_color_override("font_color", col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(420, 0)
	_list.add_child(l)


func _add_button(text: String, cb: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.custom_minimum_size = Vector2(0, 38)
	b.pressed.connect(cb)
	_list.add_child(b)


# ------------------------------------------------------------
# Setups
# ------------------------------------------------------------

func start_setup(kind: String) -> void:
	if _state != State.IDLE:
		Game.show_hint("Erst das laufende Setup/Finale beenden", 2.0)
		return
	var idx := HeistLib.setup_index(kind)
	if idx < 0 or _setup_done[idx]:
		return
	close()
	_ensure_player()
	match kind:
		"car":
			_state = State.SETUP_CAR
			_spawn_car()
			_spawn_marker(HeistLib.HIDEOUT_POS, Color(0.2, 0.9, 0.4, 0.4))
			Game.show_hint("Setup 1: Klau den Fluchtwagen (orange) und stell ihn ins Versteck (grün)", 4.0)
		"tools":
			_state = State.SETUP_TOOLS
			_spawn_marker(_tools_pos, Color(0.9, 0.6, 0.1, 0.4))
			Game.show_hint("Setup 2: Hol Bohrer & Masken an der Werkstatt (oranger Ring)", 4.0)
		"scope":
			_state = State.SETUP_SCOPE
			_scope = 0.0
			_spawn_marker(_vault_pos, Color(0.9, 0.2, 0.2, 0.4))
			Game.show_hint("Setup 3: Guck dir das KaDeWe aus — steh im roten Ring (%.0f s)" % HeistLib.SCOPE_TIME, 4.0)
	_hud_label.visible = true
	_update_hud()


func _spawn_car() -> void:
	if _car != null and is_instance_valid(_car):
		_car.queue_free()
	_car = SandboxVehicle.new()
	_car.vehicle_id = "heist_car"
	_car.name = "Fluchtwagen"
	var host := get_tree().current_scene
	if host == null:
		host = get_parent()
	host.add_child(_car)
	_car.global_position = HeistLib.CAR_SPAWN + Vector3(0, 0.8, 0)
	_car.set_paint(Color(0.9, 0.45, 0.1))
	_car.on_interact(_player)


func _ensure_player() -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as PlayerController


func _spawn_marker(pos: Vector3, col: Color) -> void:
	_clear_marker()
	_marker = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = HeistLib.SETUP_RADIUS
	cm.bottom_radius = HeistLib.SETUP_RADIUS
	cm.height = 0.12
	cm.radial_segments = 24
	_marker.mesh = cm
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_marker.material_override = m
	_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var host := get_tree().current_scene
	if host == null:
		host = get_parent()
	host.add_child(_marker)
	_marker.global_position = pos + Vector3(0, 0.07, 0)


func _clear_marker() -> void:
	if _marker != null and is_instance_valid(_marker):
		_marker.queue_free()
	_marker = null


func _physics_process(delta: float) -> void:
	if _state == State.IDLE:
		return
	_ensure_player()
	if _player == null:
		return
	match _state:
		State.SETUP_CAR:
			_tick_car_setup()
		State.SETUP_TOOLS:
			if _player.global_position.distance_to(_tools_pos) <= HeistLib.SETUP_RADIUS:
				_finish_setup(1)
		State.SETUP_SCOPE:
			if _player.global_position.distance_to(_vault_pos) <= HeistLib.SETUP_RADIUS:
				_scope += delta
				if _scope >= HeistLib.SCOPE_TIME:
					_finish_setup(2)
			else:
				_scope = maxf(0.0, _scope - delta)
		State.FINALE_APPROACH:
			_elapsed += delta
			if _player.global_position.distance_to(_vault_pos) <= HeistLib.APPROACH_RADIUS:
				_state = State.FINALE_DRILL
				_drill = 0.0
				_spawn_marker(_vault_pos, Color(0.95, 0.8, 0.1, 0.5))
				Game.show_hint("Tresor! Bleib im gelben Ring — der Bohrer läuft (%.0f s)" % HeistLib.DRILL_TIME, 3.0)
		State.FINALE_DRILL:
			_elapsed += delta
			if _player.global_position.distance_to(_vault_pos) <= HeistLib.DRILL_RADIUS:
				_drill += delta
				if _drill >= HeistLib.DRILL_TIME:
					_grab_loot()
			else:
				_drill = maxf(0.0, _drill - delta * 0.5)
			if _player.health <= 0.0:
				_fail_finale("Du bist gefallen — der Coup ist geplatzt")
		State.FINALE_ESCAPE:
			_elapsed += delta
			if _player.health <= 0.0:
				_fail_finale("Du bist gefallen — der Coup ist geplatzt")
				return
			if _player.global_position.distance_to(HeistLib.HIDEOUT_POS) <= HeistLib.HIDEOUT_RADIUS:
				_complete_finale()
	_update_hud()


func _tick_car_setup() -> void:
	if _car == null or not is_instance_valid(_car):
		_fail_setup("Fluchtwagen weg — Setup abgebrochen")
		return
	if _car.global_position.distance_to(HeistLib.HIDEOUT_POS) <= HeistLib.CAR_SETUP_RADIUS:
		_finish_setup(0)


func _finish_setup(idx: int) -> void:
	_setup_done[idx] = true
	Game.show_mission_passed("Setup erledigt", HeistLib.SETUP_NAMES[idx])
	_cleanup_active()
	_state = State.IDLE
	Game.save_game()


func _fail_setup(reason: String) -> void:
	Game.show_hint(reason, 3.0)
	_cleanup_active()
	_state = State.IDLE


func _cleanup_active() -> void:
	_clear_marker()
	if _car != null and is_instance_valid(_car):
		if _car.is_driven():
			_car._exit()
		_car.queue_free()
	_car = null
	_hud_label.visible = false


# ------------------------------------------------------------
# Finale
# ------------------------------------------------------------

func start_finale() -> void:
	if _state != State.IDLE:
		return
	if not HeistLib.can_start_finale(_setup_done, _missions_completed(), _days_since()):
		Game.show_hint("Finale noch nicht bereit (Setups/Cooldown)", 2.5)
		return
	close()
	_ensure_player()
	_state = State.FINALE_APPROACH
	_elapsed = 0.0
	_drill = 0.0
	_spawn_marker(_vault_pos, Color(0.9, 0.2, 0.2, 0.45))
	_hud_label.visible = true
	Game.show_hint("DER COUP! Fahr zum KaDeWe (roter Ring), bohr den Tresor, dann ab ins Versteck!", 4.5)
	_update_hud()


func _grab_loot() -> void:
	# Beute gesichert → 4★ (GTA: Alarm).
	Game.add_crime(HeistLib.ESCAPE_HEAT)
	_state = State.FINALE_ESCAPE
	_spawn_marker(HeistLib.HIDEOUT_POS, Color(0.2, 0.9, 0.4, 0.5))
	Gore.burst_spark(_vault_pos + Vector3(0, 1.5, 0), Vector3.UP)
	Game.show_hint("Beute secured! 4 Sterne — ab ins Versteck (grüner Ring)!", 4.0)


func _complete_finale() -> void:
	var elite := HeistLib.is_elite(_elapsed, _player.health > 0.0)
	var pay := HeistLib.payout(elite)
	Game.add_money(pay)
	Game.clear_wanted()   # Crew taucht unter — Fahndung verfällt.
	_completed += 1
	_best_payout = maxi(_best_payout, pay)
	if elite:
		_elite_count += 1
	_last_heist_day = _current_day()
	# Setups zurücksetzen für den nächsten Coup (Replay, GTA-Rezept).
	_setup_done = [false, false, false]
	Game.show_mission_passed("DER GROSSE KIEZ-COUP", "+€ %d  ·  %s" % [pay, "ELITE!" if elite else "Crew-Cut abgezogen"])
	_cleanup_active()
	_state = State.IDLE
	Game.save_game()


func _fail_finale(reason: String) -> void:
	Game.show_hint(reason, 3.5)
	_cleanup_active()
	_state = State.IDLE


func _update_hud() -> void:
	match _state:
		State.SETUP_CAR:
			_hud_label.text = "Setup 1: Fluchtwagen → Versteck (grün)"
		State.SETUP_TOOLS:
			_hud_label.text = "Setup 2: Bohrer & Masken → Werkstatt (orange)"
		State.SETUP_SCOPE:
			_hud_label.text = "Setup 3: KaDeWe ausgucken  ·  %.1f/%.0f s" % [_scope, HeistLib.SCOPE_TIME]
		State.FINALE_APPROACH:
			_hud_label.text = "COUP: → KaDeWe (rot)  ·  %.0f s" % _elapsed
		State.FINALE_DRILL:
			_hud_label.text = "COUP: Tresor bohren  ·  %.1f/%.0f s" % [_drill, HeistLib.DRILL_TIME]
		State.FINALE_ESCAPE:
			_hud_label.text = "COUP: BEUTE! → Versteck (grün)  ·  %.0f s" % _elapsed


# ------------------------------------------------------------
# Persistenz + Test-/Status-Getter
# ------------------------------------------------------------

func get_save_data() -> Dictionary:
	return {
		"setup_done": _setup_done.duplicate(),
		"completed": _completed, "best_payout": _best_payout,
		"elite_count": _elite_count, "last_heist_day": _last_heist_day,
	}


func load_save_data(d: Dictionary) -> void:
	var sd: Array = d.get("setup_done", [false, false, false])
	_setup_done = [bool(sd[0]) if sd.size() > 0 else false,
		bool(sd[1]) if sd.size() > 1 else false,
		bool(sd[2]) if sd.size() > 2 else false]
	_completed = int(d.get("completed", 0))
	_best_payout = int(d.get("best_payout", 0))
	_elite_count = int(d.get("elite_count", 0))
	_last_heist_day = int(d.get("last_heist_day", -100))


func get_state() -> State:
	return _state


func get_setup_done() -> Array[bool]:
	return _setup_done


func get_completed() -> int:
	return _completed


func get_best_payout() -> int:
	return _best_payout


func get_elite_count() -> int:
	return _elite_count


func get_drill() -> float:
	return _drill


func get_elapsed() -> float:
	return _elapsed


func is_active() -> bool:
	return _state != State.IDLE


func is_menu_open() -> bool:
	return _open


func get_car() -> SandboxVehicle:
	return _car


func get_vault_pos() -> Vector3:
	return _vault_pos


func get_hideout_pos() -> Vector3:
	return HeistLib.HIDEOUT_POS


## Test-Helfer: Setup direkt abschließen / Bohren beschleunigen.
func force_finish_setup(idx: int) -> void:
	_finish_setup(idx)


func force_grab_loot() -> void:
	_grab_loot()
