class_name MissionSystem
extends Node
## ============================================================
## MissionSystem — Aufträge & Navigation im festen Berlin (Phase 8)
## ------------------------------------------------------------
## PERFORMANCE:
##  * Objektive werden nur 4 Hz geprüft (kein Per-Frame-Scan), Minimap
##    redraw 4 Hz. Menü/HUD nur bei Zustandswechsel neu gebaut.
##  * Striktes Pooling: EIN Ziel-NPC + DREI Gasflaschen werden wiederverwendet
##    (reset/respawn statt queue_free). Lieferwagen = existierende Welt-Wagen.
##  * Marker = 1 Mesh (1 Draw Call), keine Lichtquelle, kein Partikel-Dauerlauf.
##  * Persistenz über Game.save_game (active/completed), keine Extra-Datei.
## ============================================================

signal mission_completed(id: String)
signal mission_failed(id: String)

enum Type { DELIVERY, TARGET, SABOTAGE, ESCAPE }

const TARGET_RADIUS := 12.0
const SABOTAGE_COUNT := 3
const ESCAPE_HEAT := 60.0
const TICK_INTERVAL := 0.25
const ENTITY_ACTIVE_DIST := 70.0   # Entities erst in LOD0-Nähe physikalisch aktiv

## Feste Aufträge an festen Berlin-Orten (kein Zufalls-Generator).
static var CATALOG: Array[Dictionary] = [
	{
		"id": "delivery_oberbaum", "title": "Kiez-Lieferung", "type": Type.DELIVERY,
		"cash": 350,
		"district": "Friedrichshain", "pos": Vector3(430, 0, 210), "radius": 12.0,
		"reward": {"scrap_metal": 4, "electronics": 1},
		"desc": "Fahr mit einem Wagen zur Oberbaumbrücke.",
	},
	{
		"id": "target_rathaus", "title": "Schulden eintreiben", "type": Type.TARGET,
		"cash": 500,
		"district": "Mitte", "pos": Vector3(90, 0, 60), "radius": 10.0,
		"reward": {"scrap_metal": 3, "gear": 2},
		"desc": "Schalte das Ziel am Roten Rathaus aus.",
	},
	{
		"id": "sabotage_schoeneweide", "title": "Brache sprengen", "type": Type.SABOTAGE,
		"cash": 650,
		"district": "Oberschöneweide", "pos": Vector3(980, 0, 700), "radius": 14.0,
		"reward": {"fuel_tank": 2, "barrel_scrap": 3},
		"desc": "Zerstöre drei Gasflaschen in der Industriebrache.",
	},
	{
		"id": "escape_safehouse", "title": "Aus dem Kiez fliehen", "type": Type.ESCAPE,
		"cash": 400,
		"district": "Kreuzberg", "pos": Vector3(0, 0, 0), "radius": 14.0,
		"reward": {"electronics": 2, "cell": 1},
		"desc": "Wanted abbauen und zurück zum Safehouse.",
	},
	{
		"id": "delivery_turm", "title": "Turm-Bote", "type": Type.DELIVERY,
		"cash": 300,
		"district": "Mitte", "pos": Vector3(40, 0, -20), "radius": 12.0,
		"reward": {"lens": 1, "spring": 2},
		"desc": "Fahr mit einem Wagen zum Fernsehturm.",
	},
	{
		"id": "target_checkpoint", "title": "Checkpoint säubern", "type": Type.TARGET,
		"cash": 550,
		"district": "Kreuzberg", "pos": Vector3(-40, 0, 360), "radius": 10.0,
		"reward": {"chain": 1, "scrap_metal": 4},
		"desc": "Schalte das Ziel am Checkpoint Charlie aus.",
	},
	# Phase 71: Fraktions-Aufträge — erscheinen erst ab min_rep bei der Fraktion.
	{
		"id": "links_flugblaetter", "title": "Flugblätter verteilen", "type": Type.DELIVERY,
		"cash": 300, "faction": "links", "min_rep": 20.0,
		"district": "Kreuzberg", "pos": Vector3(-40, 0, 360), "radius": 12.0,
		"reward": {"scrap_metal": 2, "electronics": 1},
		"desc": "Fahr mit einem Wagen zum Checkpoint Charlie und verteile die Flugblätter.",
	},
	{
		"id": "neo_kiezrunde", "title": "Kiez-Runde gehen", "type": Type.DELIVERY,
		"cash": 350, "faction": "neo", "min_rep": 20.0,
		"district": "Marzahn", "pos": Vector3(1056, 0, -224), "radius": 12.0,
		"reward": {"gear": 2, "scrap_metal": 3},
		"desc": "Fahr die Kiez-Runde in Marzahn ab.",
	},
	{
		"id": "klan_schutzgeld", "title": "Schutzgeld kassieren", "type": Type.TARGET,
		"cash": 600, "faction": "klan", "min_rep": 20.0,
		"district": "Neukölln", "pos": Vector3(288, 0, 800), "radius": 10.0,
		"reward": {"chain": 1, "cell": 1},
		"desc": "Treib die Schutzgeld-Schuld in Neukölln ein.",
	},
	{
		"id": "klan_spree", "title": "Ware über die Spree", "type": Type.DELIVERY,
		"cash": 900, "faction": "klan", "min_rep": 60.0,
		"district": "Oberschöneweide", "pos": Vector3(980, 0, 700), "radius": 14.0,
		"reward": {"electronics": 3, "cell": 2},
		"desc": "Bring die Ware zur Industriebrache an der Spree.",
	},
]

var active_id: String = ""
var completed: Dictionary = {}
var _active: Dictionary = {}
var _target: NpcAI = null
var _bottles: Array[GasBottle] = []
var _entities: Node3D
var _marker: MeshInstance3D
var _hud: CanvasLayer
var _objective_label: Label
var _menu: PanelContainer
var _menu_list: VBoxContainer
var _minimap: BerlinMinimap
var _timer: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("mission_system")
	_entities = Node3D.new()
	_entities.name = "MissionEntities"
	add_child(_entities)
	_build_marker()
	_build_hud()
	_rebuild_menu()
	_update_hud()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("mission_menu"):
		# Eigenes Menü ausnehmen, damit M es auch wieder schließen kann.
		if Game.input_blocked(true):
			return
		Game.mission_menu_active = not Game.mission_menu_active
		_sync_menu()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_sync_menu()
	if Game.paused:
		return
	_timer += delta
	if _timer < TICK_INTERVAL:
		return
	_timer = 0.0
	_tick_objectives()
	_update_hud()


# ------------------------------------------------------------
# Öffentliche API (auch für Tests/Save)
# ------------------------------------------------------------

func accept_mission(id: String) -> void:
	var m := _find_mission(id)
	if m.is_empty():
		return
	# Phase 71: Fraktions-Aufträge brauchen den nötigen Kiez-Ruf.
	if not is_available(m):
		Game.show_hint("Gesperrt — dafür brauchst du Ruf bei %s" % FactionLib.name_of(str(m.get("faction", ""))), 2.2)
		return
	_start_mission(m, false)


func abort_mission() -> void:
	if active_id == "":
		return
	# Phase 71: Abbruch eines Fraktions-Auftrags kostet Ruf.
	var fid := str(_active.get("faction", ""))
	if fid != "":
		_call_faction("on_mission_aborted", fid)
	_fail_mission("Auftrag abgebrochen")


## Phase 71: Aufträge, die der Spieler annehmen kann (Fraktions-Aufträge
## erst ab min_rep). Ohne FactionSystem im Baum bleiben sie gesperrt.
func get_available_catalog() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var fs := get_tree().get_first_node_in_group("faction_system") as FactionSystem
	for m in CATALOG:
		var need := float(m.get("min_rep", 0.0))
		var fid := str(m.get("faction", ""))
		if fid == "" or need <= 0.0 or (fs != null and fs.get_rep(fid) >= need):
			out.append(m)
	return out


func is_available(m: Dictionary) -> bool:
	var need := float(m.get("min_rep", 0.0))
	var fid := str(m.get("faction", ""))
	if fid == "" or need <= 0.0:
		return true
	var fs := get_tree().get_first_node_in_group("faction_system") as FactionSystem
	return fs != null and fs.get_rep(fid) >= need


func _call_faction(method: String, fid: String) -> void:
	var fs := get_tree().get_first_node_in_group("faction_system") as FactionSystem
	if fs != null:
		fs.call(method, fid)


func get_active_id() -> String:
	return active_id


func get_completed_count() -> int:
	return completed.size()


func get_catalog() -> Array[Dictionary]:
	return CATALOG


func force_tick() -> void:
	_tick_objectives()
	_update_hud()


func get_save_data() -> Dictionary:
	return {"active": active_id, "completed": completed.keys()}


func load_save_data(data: Variant) -> void:
	if typeof(data) != TYPE_DICTIONARY:
		return
	completed.clear()
	var done: Array = data.get("completed", [])
	for id in done:
		completed[str(id)] = true
	var act := str(data.get("active", ""))
	var m := _find_mission(act)
	if not m.is_empty():
		_start_mission(m, true)
	else:
		active_id = ""
		_active = {}
		_cleanup_entities()
	_rebuild_menu()
	_update_hud()


# ------------------------------------------------------------
# Auftragsstart / Entities (Pooling)
# ------------------------------------------------------------

func _start_mission(m: Dictionary, from_save: bool) -> void:
	_cleanup_entities()
	active_id = str(m["id"])
	_active = m
	var pos: Vector3 = m["pos"]
	_marker.global_position = pos + Vector3(0, 30, 0)
	_marker.visible = true
	var t: int = m["type"]
	match t:
		Type.TARGET:
			_spawn_target(pos)
		Type.SABOTAGE:
			_spawn_bottles(pos)
		Type.ESCAPE:
			if not from_save:
				Game.add_crime(ESCAPE_HEAT)
	if not from_save:
		Game.show_hint("Auftrag angenommen: %s" % str(m["title"]), 2.0)
	_rebuild_menu()
	_update_hud()


func _spawn_target(pos: Vector3) -> void:
	if _target == null:
		_target = NpcAI.new()
		_target.is_police = false
		_entities.add_child(_target)
	_target.visible = true
	_target.respawn()
	_target.global_position = pos
	_target._spawn_pos = pos
	_target.wander_radius = 0.0
	_target.state = NpcAI.State.ALLTAG
	# Fernhaltung: Physik erst, wenn der Spieler nah ist (Boden ist dann gestreamt).
	_target.process_mode = Node.PROCESS_MODE_DISABLED


func _spawn_bottles(pos: Vector3) -> void:
	if _bottles.is_empty():
		for i in SABOTAGE_COUNT:
			var b := PropFactory.spawn_gas_bottle(_entities, pos) as GasBottle
			_bottles.append(b)
	for i in _bottles.size():
		var ang := TAU * float(i) / float(SABOTAGE_COUNT)
		var offset := Vector3(cos(ang) * 3.0, 0.5, sin(ang) * 3.0)
		_bottles[i].reset(pos + offset)
		_bottles[i].freeze = true   # fern einfrieren, damit nichts ins Leere fällt


func _cleanup_entities() -> void:
	_marker.visible = false
	if _target != null and is_instance_valid(_target):
		_target.respawn()
		_target.process_mode = Node.PROCESS_MODE_DISABLED
		_target.visible = false
		_target.collision_layer = 0
		_target.collision_mask = 0
	for b in _bottles:
		if is_instance_valid(b):
			b.visible = false
			b.collision_layer = 0
			b.collision_mask = 0
			b.freeze = true
			b.set_physics_process(false)


# ------------------------------------------------------------
# Objektive (4 Hz)
# ------------------------------------------------------------

func _tick_objectives() -> void:
	if active_id == "" or _active.is_empty():
		return
	var player := get_tree().get_first_node_in_group("player") as PlayerController
	if player == null:
		return
	if player.is_dead():
		_fail_mission("Auftrag fehlgeschlagen — ausgeschaltet")
		return
	var pos: Vector3 = _active["pos"]
	var radius: float = float(_active["radius"])
	var t: int = _active["type"]
	match t:
		Type.DELIVERY:
			for v in get_tree().get_nodes_in_group("vehicle"):
				if v is SandboxVehicle:
					var sv := v as SandboxVehicle
					if sv.is_driven() and sv.global_position.distance_to(pos) <= radius:
						_complete_mission()
						return
		Type.TARGET:
			if _target != null and is_instance_valid(_target):
				var near := player.global_position.distance_to(_target.global_position) <= ENTITY_ACTIVE_DIST
				_target.process_mode = Node.PROCESS_MODE_INHERIT if near else Node.PROCESS_MODE_DISABLED
				if _target.is_dead():
					_complete_mission()
		Type.SABOTAGE:
			var near := player.global_position.distance_to(pos) <= ENTITY_ACTIVE_DIST
			var exploded := 0
			for b in _bottles:
				if is_instance_valid(b):
					if not b._exploded:
						b.freeze = not near
					if b._exploded:
						exploded += 1
			if _bottles.size() > 0 and exploded >= _bottles.size():
				_complete_mission()
		Type.ESCAPE:
			if Game.wanted_level == 0 and player.global_position.distance_to(pos) <= radius:
				_complete_mission()


func _complete_mission() -> void:
	var m := _active
	var id := str(m["id"])
	var reward: Dictionary = m["reward"]
	for cid in reward:
		Game.add_component(str(cid), int(reward[cid]))
	# Phase 9: GTA5-orientierte Cash-Auszahlung pro Auftrag.
	var cash := int(m.get("cash", 200))
	Game.add_money(cash)
	completed[id] = true
	# Phase 71: Fraktions-Auftrag erfüllt -> Ruf (+ Spillover auf Rivalen).
	var fid := str(m.get("faction", ""))
	if fid != "":
		_call_faction("on_mission_done", fid)
	Game.show_hint("Auftrag abgeschlossen: %s  (+€ %d)" % [str(m["title"]), cash], 2.5)
	# Phase 10: GTA5-"Mission Passed"-Screen mit Belohnungs-Zusammenfassung.
	Game.show_mission_passed(str(m["title"]), "+€ %d  +  %s" % [cash, _reward_text(reward)])
	_cleanup_entities()
	active_id = ""
	_active = {}
	mission_completed.emit(id)
	Game.save_game()
	_rebuild_menu()
	_update_hud()


func _fail_mission(reason: String) -> void:
	var id := active_id
	Game.show_hint(reason, 2.0)
	_cleanup_entities()
	active_id = ""
	_active = {}
	mission_failed.emit(id)
	_rebuild_menu()
	_update_hud()


# ------------------------------------------------------------
# HUD / Menü / Minimap
# ------------------------------------------------------------

func _update_hud() -> void:
	var player := get_tree().get_first_node_in_group("player") as PlayerController
	if active_id == "" or _active.is_empty():
		_objective_label.text = "Kein Auftrag — [M] Aufträge"
		_minimap.set_data(player, Vector3.ZERO, false)
		return
	var pos: Vector3 = _active["pos"]
	var objective := str(_active["desc"])
	var t: int = _active["type"]
	if t == Type.SABOTAGE:
		var exploded := 0
		for b in _bottles:
			if is_instance_valid(b) and b._exploded:
				exploded += 1
		objective = "Gasflaschen sprengen (%d/%d)" % [exploded, _bottles.size()]
	elif t == Type.ESCAPE:
		objective = "Wanted abbauen (Level %d) + Safehouse erreichen" % Game.wanted_level
	elif t == Type.TARGET and _target != null and is_instance_valid(_target):
		pos = _target.global_position
	var dist := 0.0
	if player != null:
		dist = player.global_position.distance_to(pos)
	_objective_label.text = "%s — %s\n%s  (%.0f m)" % [str(_active["title"]), str(_active["district"]), objective, dist]
	_minimap.set_data(player, pos, true)


func _sync_menu() -> void:
	var should := Game.mission_menu_active and not Game.paused
	if _menu.visible != should:
		_menu.visible = should
		if should:
			_rebuild_menu()
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		elif not Game.paused:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _build_marker() -> void:
	_marker = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.6
	cm.bottom_radius = 0.6
	cm.height = 60.0
	cm.radial_segments = 8
	_marker.mesh = cm
	_marker.material_override = MatLib.get_mat("lamp")
	_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marker.visible = false
	_entities.add_child(_marker)


func _build_hud() -> void:
	_hud = CanvasLayer.new()
	_hud.layer = 12
	add_child(_hud)
	_objective_label = Label.new()
	# GTA5: Auftragsziel unten links, direkt über der Minimap.
	_objective_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_objective_label.position = Vector2(12, -268)
	_objective_label.size = Vector2(420, 64)
	_objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_objective_label.add_theme_color_override("font_color", Color(0.9, 0.95, 1.0))
	_objective_label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_objective_label.add_theme_constant_override("outline_size", 4)
	_objective_label.add_theme_font_size_override("font_size", 16)
	_hud.add_child(_objective_label)
	_minimap = BerlinMinimap.new()
	# GTA5: Minimap unten links (mit Health-Balken + Gang-Icons im _draw).
	_minimap.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_minimap.position = Vector2(12, -196)
	_minimap.size = Vector2(180, 180)
	_hud.add_child(_minimap)
	_menu = PanelContainer.new()
	_menu.position = Vector2(12, 160)
	_menu.size = Vector2(440, 520)
	_menu.visible = false
	_hud.add_child(_menu)
	_menu_list = VBoxContainer.new()
	_menu_list.add_theme_constant_override("separation", 6)
	_menu.add_child(_menu_list)


func _rebuild_menu() -> void:
	if _menu_list == null:
		return
	for ch in _menu_list.get_children():
		ch.queue_free()
	var title := Label.new()
	title.text = "BERLIN-AUFTRÄGE  [M] schließen"
	title.add_theme_font_size_override("font_size", 18)
	_menu_list.add_child(title)
	var done := Label.new()
	done.text = "Abgeschlossen: %d / %d" % [completed.size(), get_available_catalog().size()]
	_menu_list.add_child(done)
	for m in get_available_catalog():
		var btn := Button.new()
		var mark := "✓ " if completed.has(str(m["id"])) else ""
		btn.text = "%s%s — %s\n%s · € %d + %s" % [mark, str(m["title"]), str(m["district"]), _type_name(int(m["type"])), int(m.get("cash", 200)), _reward_text(m["reward"])]
		if str(m.get("faction", "")) != "":
			btn.text += " · " + FactionLib.short_of(str(m["faction"]))
		btn.custom_minimum_size = Vector2(0, 48)
		btn.pressed.connect(accept_mission.bind(str(m["id"])))
		_menu_list.add_child(btn)
	if active_id != "":
		var abort := Button.new()
		abort.text = "Aktuellen Auftrag abbrechen"
		abort.pressed.connect(abort_mission)
		_menu_list.add_child(abort)
	var close := Button.new()
	close.text = "Schließen"
	close.pressed.connect(func() -> void: Game.mission_menu_active = false)
	_menu_list.add_child(close)


func _find_mission(id: String) -> Dictionary:
	for m in CATALOG:
		if str(m["id"]) == id:
			return m
	return {}


func _type_name(t: int) -> String:
	match t:
		Type.DELIVERY: return "Lieferung (Fahrzeug)"
		Type.TARGET: return "Ziel ausschalten"
		Type.SABOTAGE: return "Sabotage (Sprengen)"
		Type.ESCAPE: return "Flucht (Wanted)"
	return "Auftrag"


func _reward_text(reward: Dictionary) -> String:
	var parts := PackedStringArray()
	for cid in reward:
		parts.append("%d× %s" % [int(reward[cid]), Game.component_name(str(cid))])
	return ", ".join(parts)
