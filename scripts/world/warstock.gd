class_name WarStock
extends Node
## ============================================================
## WarStock — Kiez-Warstock: Militär-Surplus (Phase 22)
## ------------------------------------------------------------
## GTA-Online-Warstock-Rezept: Panzer + bewaffnetes Boot kaufen,
## Besitz persistiert, Lieferung auf Zuruf (KiezFon-Kontakt).
## Kauf = Besitz + sofortige Lieferung; erneuter Anruf = kostenlose
## Ersatzlieferung (zerstörte/verlorene Geräte kommen zurück).
## Menü-Muster wie POIService (travel_menu_active blockiert Input).
## ------------------------------------------------------------
## PERFORMANCE: 1 Node + Menü nur bei Öffnung gebaut. Gelieferte
## Geräte sind normale Fahrzeuge (Panzer ~4 Draw Calls, Boot ~3).
## ============================================================

var _layer: CanvasLayer = null
var _menu: PanelContainer = null
var _list: VBoxContainer = null
var _open: bool = false
var tank_owned: bool = false
var armed_boat_owned: bool = false
var _tank: SandboxTank = null
var _boat: SandboxBoat = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("warstock")
	_layer = CanvasLayer.new()
	_layer.layer = 12
	add_child(_layer)
	_menu = PanelContainer.new()
	_menu.position = Vector2(12, 160)
	_menu.size = Vector2(440, 320)
	_menu.visible = false
	_layer.add_child(_menu)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(420, 300)
	_menu.add_child(scroll)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 6)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)


## Vom KiezFon-Kontakt „Kiez-Warstock" (service: warstock) gerufen.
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


func _rebuild() -> void:
	for ch in _list.get_children():
		_list.remove_child(ch)
		ch.queue_free()
	var title := Label.new()
	title.text = "Kiez-Warstock — Militär-Surplus"
	title.add_theme_font_size_override("font_size", 16)
	_list.add_child(title)
	var sub := Label.new()
	sub.text = "Geld: € %d   |   [Esc] schließen" % Game.money
	sub.add_theme_color_override("font_color", Color(0.5, 0.95, 0.6))
	_list.add_child(sub)
	if tank_owned:
		_button("Panzer liefern lassen (kostenlos, Besitz)", _deliver_tank)
	else:
		_button("Rhino-Panzer kaufen — € %d" % TankLib.TANK_PRICE, buy_tank)
	if armed_boat_owned:
		_button("Bewaffnetes Boot liefern lassen (kostenlos, Besitz)", _deliver_boat)
	else:
		_button("Bewaffnetes Boot kaufen — € %d" % BoatGunLib.ARMED_PRICE, buy_boat)
	var info := Label.new()
	info.text = "Panzer: Kanone [LMB], Ketten zermalmen Autos.\nBoot: Bug-MG [LMB], überhitzt bei Dauerfeuer. Charter nötig."
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.custom_minimum_size = Vector2(400, 0)
	info.add_theme_color_override("font_color", Color(0.6, 0.75, 0.85))
	_list.add_child(info)
	var close_btn := Button.new()
	close_btn.text = "Schließen [Esc]"
	close_btn.pressed.connect(close)
	_list.add_child(close_btn)


func _button(text: String, cb: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.custom_minimum_size = Vector2(0, 40)
	b.pressed.connect(cb)
	_list.add_child(b)


# ------------------------------------------------------------
# Kauf + Lieferung
# ------------------------------------------------------------

func buy_tank() -> bool:
	if tank_owned:
		_deliver_tank()
		return true
	if not Game.spend_money(TankLib.TANK_PRICE):
		Game.show_hint("Zu wenig Geld — € %d nötig" % TankLib.TANK_PRICE, 2.2)
		return false
	tank_owned = true
	_deliver_tank()
	Game.show_hint("Rhino gekauft — Kanone [LMB]. Ketten zermalmen Autos!", 4.0)
	_rebuild()
	return true


func buy_boat() -> bool:
	if armed_boat_owned:
		_deliver_boat()
		return true
	if not Game.spend_money(BoatGunLib.ARMED_PRICE):
		Game.show_hint("Zu wenig Geld — € %d nötig" % BoatGunLib.ARMED_PRICE, 2.2)
		return false
	armed_boat_owned = true
	_deliver_boat()
	Game.show_hint("Bewaffnetes Boot gekauft — Bug-MG [LMB] (Charter nötig)!", 4.0)
	_rebuild()
	return true


func _deliver_tank() -> void:
	var player := get_tree().get_first_node_in_group("player") as PlayerController
	if player == null:
		return
	if _tank != null and is_instance_valid(_tank):
		_tank.queue_free()
	_tank = SandboxTank.new()
	_tank.tank_id = "warstock_rhino"
	var host := get_tree().current_scene
	if host == null:
		host = get_parent()
	host.add_child(_tank)
	_tank.global_position = TankLib.delivery_position(player.global_position, player.global_transform.basis)
	Game.show_hint("Panzer geliefert — [E] einsteigen", 3.0)
	close()


func _deliver_boat() -> void:
	var player := get_tree().get_first_node_in_group("player") as PlayerController
	if player == null:
		return
	var bs := get_tree().get_first_node_in_group("boat_service")
	var at := player.global_position
	if bs != null and bs.has_method("water_spot_near"):
		at = bs.call("water_spot_near", player.global_position)
	if _boat != null and is_instance_valid(_boat):
		_boat.queue_free()
	_boat = SandboxBoat.new()
	_boat.armed = true
	_boat.motor_ps = 40
	_boat.boat_id = "warstock_dinghy"
	_boat.boat_name = "Kiez-Dinghy (bewaffnet)"
	var host := get_tree().current_scene
	if host == null:
		host = get_parent()
	host.add_child(_boat)
	_boat.global_position = at + Vector3(0, 0.6, 0)
	_boat.drive_mode = SandboxBoat.DriveMode.MOORED
	Game.show_hint("Bewaffnetes Boot geliefert — [E] besteigen (Charter nötig)", 3.0)
	close()


# ------------------------------------------------------------
# Persistenz + Test-Getter
# ------------------------------------------------------------

func get_save_data() -> Dictionary:
	return {"tank": tank_owned, "armed_boat": armed_boat_owned}


func load_save_data(d: Dictionary) -> void:
	tank_owned = bool(d.get("tank", false))
	armed_boat_owned = bool(d.get("armed_boat", false))


func get_tank() -> SandboxTank:
	return _tank


func get_boat() -> SandboxBoat:
	return _boat


func is_menu_open() -> bool:
	return _open and Game.travel_menu_active
