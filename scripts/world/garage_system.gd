class_name GarageSystem
extends Node
## ============================================================
## GarageSystem — Kiez-Garage (Phase 18)
## ------------------------------------------------------------
## Persönliche Fahrzeuge (Auto/Bike) einlagern und herausholen,
## Zustand (Upgrades/Lack) bleibt erhalten. Zugang über KiezFon-
## Kontakt „Kiez-Garage". Eine Wahrheit in GarageLib.
## Muster: gamespice-platform/vehicle (MIT, Spawner). Die FiveM-
## Garagen sind nicht frei — nur die Idee, eigener Code.
## ------------------------------------------------------------
## PERFORMANCE: 1 Node + ein Menü-Panel (nur bei Öffnung gebaut).
## Keine Schild-Nodes, keine Per-Frame-Arbeit außer Maus-Sync.
## ============================================================

var _roster: Array[Dictionary] = []
var _player: PlayerController = null
var _open: bool = false
var _layer: CanvasLayer = null
var _menu: PanelContainer = null
var _list: VBoxContainer = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("garage_system")
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	_build_menu()


func _build_menu() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 16
	add_child(_layer)
	_menu = PanelContainer.new()
	_menu.position = Vector2(12, 160)
	_menu.size = Vector2(440, 480)
	_menu.visible = false
	_layer.add_child(_menu)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(420, 460)
	_menu.add_child(scroll)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 6)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)


## Vom KiezFon-Kontakt „Kiez-Garage" (service: garage) gerufen.
func open_menu() -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as PlayerController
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
	# Esc schließt über Game (travel_menu_active wird dort gelöscht).
	if _open and not Game.travel_menu_active:
		_open = false
	var should := _open and not Game.paused
	if _menu.visible != should:
		_menu.visible = should
		if should:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		elif not Game.paused:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _rebuild() -> void:
	for ch in _list.get_children():
		_list.remove_child(ch)
		ch.queue_free()
	var title := Label.new()
	title.text = "Kiez-Garage  ·  %d/%d belegt" % [_roster.size(), GarageLib.MAX_SLOTS]
	title.add_theme_font_size_override("font_size", 18)
	_list.add_child(title)
	var store_btn := Button.new()
	store_btn.text = "Nächstes Fahrzeug einlagern (im Umkreis von %d m)" % int(GarageLib.STORE_RADIUS)
	store_btn.custom_minimum_size = Vector2(0, 40)
	store_btn.pressed.connect(_on_store)
	_list.add_child(store_btn)
	for i in _roster.size():
		var b := Button.new()
		b.text = "Herausholen: %s" % GarageLib.slot_label(_roster[i])
		b.custom_minimum_size = Vector2(0, 36)
		b.pressed.connect(_on_retrieve.bind(i))
		_list.add_child(b)
	var close_btn := Button.new()
	close_btn.text = "Schließen [Esc]"
	close_btn.pressed.connect(close)
	_list.add_child(close_btn)


func _on_store() -> void:
	store_current()
	_rebuild()


func _on_retrieve(i: int) -> void:
	retrieve(i)
	_rebuild()


# ------------------------------------------------------------
# Einlagern / Herausholen
# ------------------------------------------------------------

## Das nächste einlagerbare, parkende Fahrzeug am Spieler finden.
func _nearest_storable() -> Node3D:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as PlayerController
	if _player == null:
		return null
	var best: Node3D = null
	var best_d := GarageLib.STORE_RADIUS
	# Phase 19: Heli ist in "vehicle", Flugzeug nur in "plane" → beide Gruppen.
	var candidates: Array = []
	candidates.append_array(get_tree().get_nodes_in_group("vehicle"))
	candidates.append_array(get_tree().get_nodes_in_group("plane"))
	for v in candidates:
		var n := v as Node3D
		if n == null or not GarageLib.is_storable(n):
			continue
		if n.has_method("is_driven") and n.call("is_driven"):
			continue      # besetzte Fahrzeuge nicht einlagern
		if n is SandboxVehicle and (n as SandboxVehicle).drive_mode != SandboxVehicle.DriveMode.PLAYER:
			continue      # KI-Verkehr/Polizei nicht einlagern
		var d := n.global_position.distance_to(_player.global_position)
		if d <= best_d:
			best_d = d
			best = n
	return best


## Nächstes parkendes Fahrzeug einlagern (Snapshot + despawn).
func store_current() -> bool:
	if _roster.size() >= GarageLib.MAX_SLOTS:
		Game.show_hint("Garage voll (%d Slots)" % GarageLib.MAX_SLOTS, 2.0)
		return false
	var v := _nearest_storable()
	if v == null:
		Game.show_hint("Kein Fahrzeug in der Nähe zum Einlagern", 2.0)
		return false
	var snap := GarageLib.snapshot(v)
	if snap.is_empty():
		return false
	_roster.append(snap)
	v.queue_free()
	Game.show_hint("Eingelagert: %s (%d/%d)" % [GarageLib.slot_label(snap), _roster.size(), GarageLib.MAX_SLOTS], 2.5)
	return true


## Fahrzeug aus Slot i herausholen (spawn vor dem Spieler, Slot frei).
func retrieve(i: int) -> Node3D:
	if i < 0 or i >= _roster.size():
		return null
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as PlayerController
	if _player == null:
		return null
	var snap: Dictionary = _roster[i]
	var t := str(snap.get("type", ""))
	var v: Node3D = null
	if t == "car":
		var car := SandboxVehicle.new()
		car.vehicle_id = str(snap.get("id", ""))
		v = car
	elif t == "bike":
		var bike := SandboxBike.new()
		bike.vehicle_id = str(snap.get("id", ""))
		v = bike
	elif t == "heli":
		var heli := SandboxHeli.new()
		heli.heli_id = str(snap.get("id", ""))
		v = heli
	elif t == "plane":
		var plane := SandboxPlane.new()
		plane.plane_id = str(snap.get("id", ""))
		v = plane
	if v == null:
		return null
	var host := get_tree().current_scene
	if host == null:
		host = get_parent()
	host.add_child(v)
	v.global_position = GarageLib.spawn_position(_player.global_position, _player.global_transform.basis)
	if v is SandboxVehicle and snap.has("upgrades"):
		(v as SandboxVehicle).apply_upgrade_data(snap["upgrades"])
	if (t == "heli" or t == "plane") and snap.has("state") and v.has_method("apply_save_data"):
		v.call("apply_save_data", snap["state"])
	_roster.remove_at(i)
	Game.show_hint("Herausgeholt: %s" % GarageLib.slot_label(snap), 2.5)
	return v


# ------------------------------------------------------------
# Persistenz + Test-/Status-Getter
# ------------------------------------------------------------

func get_count() -> int:
	return _roster.size()


func get_roster() -> Array:
	return _roster


func get_save_data() -> Dictionary:
	return {"roster": _roster.duplicate(true)}


func load_save_data(d: Dictionary) -> void:
	_roster = []
	var raw: Array = d.get("roster", [])
	for s in raw:
		if typeof(s) != TYPE_DICTIONARY:
			continue
		var t := str(s.get("type", ""))
		if t == "car" or t == "bike" or t == "heli" or t == "plane":
			_roster.append(s)
