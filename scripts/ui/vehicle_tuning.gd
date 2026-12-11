class_name VehicleTuning
extends Node
## ============================================================
## VehicleTuning — Kiez-Customs (GTA5 "Los Santos Customs", P11)
## ------------------------------------------------------------
##  * Motor-Tuning 3 Stufen (+25 % Schub je Stufe), Panzerung 2
##    Stufen (+250 kg, hält mehr aus), Lackierung 8 Farben.
##  * Wagenlieferung: Personal-Wagen vor die Werkstatt (200 €).
##  * Alles wird pro vehicle_id in Game.vehicle_upgrades gespeichert
##    und beim Laden wieder aufgetragen (Geldsenke wie in GTA5).
## ------------------------------------------------------------
## PERFORMANCE: Menü-Rebuild nur bei Öffnung/Kauf. Kein Per-Frame-
## Layout; _process synct nur Sichtbarkeit. Blockiert über
## Game.tuning_active (Spieler/Waffe/Fahrzeug stehen still).
## ============================================================

const ENGINE_PRICES := [400, 900, 1800]
const ARMOR_PRICES := [600, 1400]
const PAINT_PRICE := 150
const DELIVERY_PRICE := 200
const TIRE_PRICE := 4000        # Phase 24: Bulletproof Tires (GTA V $4000)
const TIRE_REPAIR_PRICE := 150  # Phase 24: geplatzte Reifen reparieren
const SEARCH_RADIUS := 45.0
const WORKSHOP_DISCOUNT := 0.75   # Phase 19: 25 % Rabatt bei Werkstatt-Besitz

static var PAINTS := [
	["Kotti-Rot", Color(0.72, 0.10, 0.10)],
	["BVG-Gelb", Color(0.95, 0.78, 0.10)],
	["Spree-Blau", Color(0.12, 0.32, 0.68)],
	["Platten-Grau", Color(0.52, 0.53, 0.55)],
	["Tannengrün", Color(0.10, 0.35, 0.18)],
	["Nachtschwarz", Color(0.06, 0.06, 0.08)],
	["Weißwal", Color(0.90, 0.90, 0.88)],
	["Kiez-Türkis", Color(0.10, 0.55, 0.62)],
]

var _layer: CanvasLayer = null
var _menu: PanelContainer = null
var _list: VBoxContainer = null
var _controller_hint: Label = null
var _poi_id: String = ""
var _car: SandboxVehicle = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("vehicle_tuning")
	_layer = CanvasLayer.new()
	_layer.layer = 13
	add_child(_layer)
	_menu = PanelContainer.new()
	_menu.position = Vector2(12, 150)
	_menu.size = Vector2(470, 540)
	_menu.visible = false
	_layer.add_child(_menu)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(450, 520)
	_menu.add_child(scroll)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 6)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	if not Gamepad.joypad_binding_changed.is_connected(_on_joypad_binding_changed):
		Gamepad.joypad_binding_changed.connect(_on_joypad_binding_changed)


## Vom Werkstatt-Tresen (E) aufgerufen.
func open_for(poi_id: String) -> void:
	_poi_id = poi_id
	_car = _find_car()
	Game.tuning_active = true
	_rebuild()
	_menu.visible = true
	_focus_first_action()


func close() -> void:
	var focus_owner := get_viewport().gui_get_focus_owner()
	if focus_owner != null and _list.is_ancestor_of(focus_owner):
		focus_owner.release_focus()
	Game.tuning_active = false
	_menu.visible = false
	_car = null


func _focus_first_action() -> void:
	if _list == null:
		return
	for child in _list.get_children():
		var button := child as Button
		if button == null or button.disabled \
				or button.get_focus_mode_with_override() == Control.FOCUS_NONE:
			continue
		button.grab_focus()
		return


func _on_joypad_binding_changed(action: StringName) -> void:
	if action in [&"ui_cancel", &"ui_accept"]:
		_update_controller_hint()


func _update_controller_hint() -> void:
	if _controller_hint == null:
		return
	var accept_label := Gamepad.joypad_action_label(&"ui_accept", "A")
	var cancel_label := Gamepad.joypad_action_label(&"ui_cancel", "B")
	_controller_hint.text = "Enter/Space auswählen · Esc schließen\nPad: %s auswählen · %s schließen" % [
		accept_label, cancel_label,
	]


func is_open() -> bool:
	return Game.tuning_active


func get_target_car() -> SandboxVehicle:
	return _car


## Nächster freier Wagen im Umkreis der Werkstatt (kein Polizeiauto).
func _find_car() -> SandboxVehicle:
	var p := BerlinPOI.by_id(_poi_id)
	if p.is_empty():
		return null
	var center: Vector3 = p["pos"]
	var best: SandboxVehicle = null
	var best_d := SEARCH_RADIUS
	for n in get_tree().get_nodes_in_group("vehicle"):
		var v := n as SandboxVehicle
		if v == null or v.is_police_car:
			continue
		var d := v.global_position.distance_to(center)
		if d < best_d:
			best_d = d
			best = v
	return best


func _process(_delta: float) -> void:
	if Game.tuning_active and (Game.paused or Input.is_action_just_pressed("ui_cancel")):
		close()


# ------------------------------------------------------------
# Käufe (API auch für Headless-Tests)
# ------------------------------------------------------------

## Phase 19: Werkstatt-Besitz (PropertySystem, Kind WERKSTATT) gibt Rabatt.
func owns_workshop() -> bool:
	var ps := get_tree().get_first_node_in_group("property_system")
	if ps == null or not ps.has_method("get_owned_ids"):
		return false
	for id in (ps.call("get_owned_ids") as Array):
		var p := PropertyLib.by_id(str(id))
		if not p.is_empty() and int(p["kind"]) == PropertyLib.Kind.WERKSTATT:
			return true
	return false


func discount_factor() -> float:
	return WORKSHOP_DISCOUNT if owns_workshop() else 1.0


func engine_price() -> int:
	if _car == null or _car.engine_level >= ENGINE_PRICES.size():
		return 0
	return int(round(float(ENGINE_PRICES[_car.engine_level]) * discount_factor()))


func armor_price() -> int:
	if _car == null or _car.armor_level >= ARMOR_PRICES.size():
		return 0
	return int(round(float(ARMOR_PRICES[_car.armor_level]) * discount_factor()))


func paint_price() -> int:
	return int(round(float(PAINT_PRICE) * discount_factor()))


## Phase 24: Panzerfeste Reifen — Preis 0 wenn schon verbaut.
func tire_price() -> int:
	if _car == null or _car.tires_bulletproof:
		return 0
	return int(round(float(TIRE_PRICE) * discount_factor()))


func tire_repair_price() -> int:
	return int(round(float(TIRE_REPAIR_PRICE) * discount_factor()))


func buy_engine() -> bool:
	var price := engine_price()
	if price <= 0 or not Game.spend_money(price):
		Game.show_hint("Motor-Tuning: nicht genug Geld", 1.5)
		return false
	_car.set_engine_level(_car.engine_level + 1)
	_persist()
	Game.show_hint("Motor Stufe %d eingebaut — mehr Schub" % _car.engine_level, 2.0)
	_rebuild()
	return true


func buy_armor() -> bool:
	var price := armor_price()
	if price <= 0 or not Game.spend_money(price):
		Game.show_hint("Panzerung: nicht genug Geld", 1.5)
		return false
	_car.set_armor_level(_car.armor_level + 1)
	_persist()
	Game.show_hint("Panzerung Stufe %d — schwerer, aber zäher" % _car.armor_level, 2.0)
	_rebuild()
	return true


## Phase 24: Panzerfeste Reifen kaufen (immun gegen Nagelstreifen).
func buy_tires() -> bool:
	var price := tire_price()
	if price <= 0 or not Game.spend_money(price):
		Game.show_hint("Panzerfeste Reifen: nicht genug Geld", 1.5)
		return false
	_car.set_bulletproof_tires(true)
	_persist()
	Game.show_hint("Panzerfeste Reifen — Nagelstreifen können dir nichts mehr", 2.5)
	_rebuild()
	return true


## Phase 24: Geplatzte Reifen reparieren (günstig, ohne Bulletproof).
func repair_tires() -> bool:
	if _car == null or not _car.tires_burst:
		return false
	if not Game.spend_money(tire_repair_price()):
		Game.show_hint("Reifen-Reparatur: nicht genug Geld", 1.5)
		return false
	_car.repair_tires()
	Game.show_hint("Reifen repariert — wieder volle Kontrolle", 2.0)
	_rebuild()
	return true


## Phase 25: Low-Grip-Reifen (GTA Online $500, LS Car Meet) — Drift.
func low_grip_price() -> int:
	if _car == null or _car.tires_low_grip:
		return 0
	return int(round(float(DriftLib.LOW_GRIP_PRICE) * discount_factor()))


func buy_low_grip() -> bool:
	var price := low_grip_price()
	if price <= 0 or not Game.spend_money(price):
		Game.show_hint("Low-Grip-Reifen: nicht genug Geld", 1.5)
		return false
	_car.set_low_grip(true)
	_persist()
	Game.show_hint("Low-Grip-Reifen — halbe Haftung, jetzt geht's quer!", 2.5)
	_rebuild()
	return true


## Phase 25: Reifenrauch-Farbe (GTA Online Tire Smoke €1000–2500).
func smoke_price(id: String) -> int:
	if _car == null or id == "" or _car.tire_smoke_color == id:
		return 0
	return int(round(float(DriftLib.smoke_price(id)) * discount_factor()))


func buy_tire_smoke(id: String) -> bool:
	if _car == null:
		return false
	if id != "":
		var price := smoke_price(id)
		if price <= 0 or not Game.spend_money(price):
			Game.show_hint("Reifenrauch: nicht genug Geld", 1.5)
			return false
	_car.set_tire_smoke(id)
	_persist()
	if id == "":
		Game.show_hint("Reifenrauch aus", 1.5)
	else:
		Game.show_hint("Reifenrauch %s — Handbremse bei Tempo für Burnout!" % id, 2.5)
	_rebuild()
	return true


## Phase 26: Neon-Unterboden (Kit €1500 einmalig + Farbe €650, GTA V).
func neon_price(id: String) -> int:
	if _car == null or id == "" or _car.neon_color_id == id:
		return 0
	var has_kit := _car.neon_color_id != ""
	return int(round(float(NeonLib.neon_price(has_kit, id)) * discount_factor()))


func buy_neon(id: String) -> bool:
	if _car == null:
		return false
	if id != "":
		var price := neon_price(id)
		if price <= 0 or not Game.spend_money(price):
			Game.show_hint("Neon: nicht genug Geld", 1.5)
			return false
	_car.set_neon(id)
	_persist()
	if id == "":
		Game.show_hint("Neon aus", 1.5)
	else:
		Game.show_hint("Neon %s — der Kiez leuchtet (kein echtes Licht, iGPU)" % NeonLib.neon_name(id), 2.5)
	_rebuild()
	return true


## Phase 27: Xenon-Scheinwerfer (XenonLib, GTA V $650 pro Farbe).
func xenon_price(id: String) -> int:
	if _car == null or id == "" or _car.xenon_color_id == id:
		return 0
	return int(round(float(XenonLib.price(id)) * discount_factor()))


func buy_xenon(id: String) -> bool:
	if _car == null:
		return false
	if id != "":
		var price := xenon_price(id)
		if price <= 0 and _car.xenon_color_id != id:
			Game.show_hint("Xenon: unbekannte Farbe", 1.5)
			return false
		if price > 0 and not Game.spend_money(price):
			Game.show_hint("Xenon: nicht genug Geld", 1.5)
			return false
	_car.set_xenon(id)
	_persist()
	if id == "":
		Game.show_hint("Xenon aus", 1.5)
	else:
		Game.show_hint("Xenon %s — Emissive-Quads, kein echtes Licht (iGPU)" % XenonLib.xenon_name(id), 2.5)
	_rebuild()
	return true


## Phase 27: Kennzeichen-Text (PlateLib, GTA Online $600, max 8 Zeichen).
func plate_price() -> int:
	if _car == null:
		return 0
	return int(round(float(PlateLib.PRICE) * discount_factor()))


func buy_plate(text: String) -> bool:
	if _car == null:
		return false
	var clean := PlateLib.sanitize(text)
	if not PlateLib.is_valid(clean):
		Game.show_hint("Kennzeichen: 1–8 Zeichen, nur A–Z/0–9/Leerzeichen", 2.0)
		return false
	var price := plate_price()
	if price > 0 and not Game.spend_money(price):
		Game.show_hint("Kennzeichen: nicht genug Geld", 1.5)
		return false
	_car.set_plate(clean)
	_persist()
	Game.show_hint("Kennzeichen „%s“ montiert — B·erlin bleibt" % clean, 2.5)
	_rebuild()
	return true


## Phase 28: Lowrider-Hydraulik (HydraulicLib, GTA Benny's — Hop/Tilt).
func hydraulic_price(level: int) -> int:
	if _car == null or level <= 0 or _car.hydraulic_level == level:
		return 0
	return int(round(float(HydraulicLib.price(level)) * discount_factor()))


func buy_hydraulic(level: int) -> bool:
	if _car == null:
		return false
	if level > 0:
		var price := hydraulic_price(level)
		if price > 0 and not Game.spend_money(price):
			Game.show_hint("Hydraulik: nicht genug Geld", 1.5)
			return false
	_car.set_hydraulic(level)
	_persist()
	if level == 0:
		Game.show_hint("Hydraulik aus — Serie", 1.5)
	else:
		Game.show_hint("%s — B tippen = Hop, B + WASD = Tilt (kein Tempoeffekt)" % HydraulicLib.name(level), 3.0)
	_rebuild()
	return true


## Phase 26: Felgen-Stil (WheelLib, GTA-Felgen-Typen — kosmetisch).
func wheel_price(id: String) -> int:
	if _car == null or id == "" or _car.wheel_style == id:
		return 0
	return int(round(float(WheelLib.style_price(id)) * discount_factor()))


func buy_wheels(id: String) -> bool:
	if _car == null:
		return false
	var price := wheel_price(id)
	if price > 0 and not Game.spend_money(price):
		Game.show_hint("Felgen: nicht genug Geld", 1.5)
		return false
	_car.set_wheel_style(id)
	_persist()
	Game.show_hint("Felgen: %s" % str(WheelLib.style_by_id(id)["name"]), 2.0)
	_rebuild()
	return true


func buy_paint(color: Color) -> bool:
	if _car == null:
		return false
	if color != Color(0, 0, 0) and not Game.spend_money(paint_price()):
		Game.show_hint("Lackierung: nicht genug Geld", 1.5)
		return false
	_car.set_paint(color)
	_persist()
	Game.show_hint("Neu lackiert", 1.5)
	_rebuild()
	return true


## Personal-Wagen vor die Werkstatt liefern lassen (GTA5-Mechaniker).
func deliver_car() -> SandboxVehicle:
	var p := BerlinPOI.by_id(_poi_id)
	if p.is_empty():
		return null
	if not Game.spend_money(DELIVERY_PRICE):
		Game.show_hint("Wagenlieferung: nicht genug Geld", 1.5)
		return null
	var car := SandboxVehicle.new()
	car.vehicle_id = "personal"
	car.name = "PersonalCar"
	var host := get_tree().current_scene
	if host == null:
		host = get_parent()
	host.add_child(car)
	car.global_position = BerlinPOI.door_pos(p) + Vector3(6.0, 1.0, -4.0)
	if Game.vehicle_upgrades.has("personal"):
		car.apply_upgrade_data(Game.vehicle_upgrades["personal"])
	_car = car
	Game.show_hint("Dein Wagen steht vor der Tür", 2.0)
	_rebuild()
	return car


func _persist() -> void:
	if _car != null and _car.vehicle_id != "":
		Game.vehicle_upgrades[_car.vehicle_id] = _car.get_upgrade_data()
		Game.save_game()


# ------------------------------------------------------------
# Menü
# ------------------------------------------------------------

func _rebuild() -> void:
	for ch in _list.get_children():
		_list.remove_child(ch)
		ch.queue_free()
	_add_label("KIEZ-CUSTOMS", 20, Color(0.15, 0.85, 0.9))
	var p := BerlinPOI.by_id(_poi_id)
	if not p.is_empty():
		_add_label(str(p["name"]), 12, Color(0.6, 0.7, 0.75))
	_controller_hint = Label.new()
	_controller_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_controller_hint.custom_minimum_size = Vector2(430, 0)
	_controller_hint.add_theme_font_size_override("font_size", 12)
	_controller_hint.add_theme_color_override("font_color", Color(0.75, 0.82, 0.95))
	_list.add_child(_controller_hint)
	_update_controller_hint()
	_add_label("Kontostand: %d €" % Game.money, 14, Color(0.9, 0.85, 0.4))
	if owns_workshop():
		_add_label("Eigene Werkstatt: −25 % auf alle Umbauten", 13, Color(0.4, 0.95, 0.5))

	if _car == null:
		_add_label("Kein Wagen in Reichweite (%.0f m).\nFahr einen Wagen vor die Werkstatt — oder lass ihn liefern." % SEARCH_RADIUS, 13, Color(0.9, 0.6, 0.4))
		_add_button("Personal-Wagen liefern (%d €)" % DELIVERY_PRICE, func() -> void: deliver_car())
		_add_button("Schließen", func() -> void: close())
		if _menu.visible:
			_focus_first_action()
		return

	_add_label("Wagen: %s" % (_car.vehicle_id if _car.vehicle_id != "" else "Leihwagen (nicht gespeichert)"), 13, Color(0.8, 0.85, 0.9))
	_add_label("Motor %d/3   Panzerung %d/2" % [_car.engine_level, _car.armor_level], 13, Color(0.75, 0.9, 0.8))

	if engine_price() > 0:
		_add_button("Motor Stufe %d  (%d €)" % [_car.engine_level + 1, engine_price()], func() -> void: buy_engine())
	else:
		_add_label("Motor: Maximum erreicht", 13, Color(0.5, 0.8, 0.6))
	if armor_price() > 0:
		_add_button("Panzerung Stufe %d  (%d €)" % [_car.armor_level + 1, armor_price()], func() -> void: buy_armor())
	else:
		_add_label("Panzerung: Maximum erreicht", 13, Color(0.5, 0.8, 0.6))

	# Phase 24: Reifen — panzerfest (Bulletproof) + Reparatur bei Platzer.
	if tire_price() > 0:
		_add_button("Panzerfeste Reifen  (%d €)" % tire_price(), func() -> void: buy_tires())
	else:
		_add_label("Reifen: panzerfest (Nagelstreifen-immun)", 13, Color(0.5, 0.8, 0.6))
	if _car.tires_burst:
		_add_button("Reifen reparieren  (%d €)" % tire_repair_price(), func() -> void: repair_tires())

	# Phase 25: Drift-Tuning — Low-Grip-Reifen + Reifenrauch-Farben.
	if low_grip_price() > 0:
		_add_button("Low-Grip-Reifen · Drift  (%d €)" % low_grip_price(), func() -> void: buy_low_grip())
	else:
		_add_label("Low-Grip: installiert (halbe Haftung — drift!)", 13, Color(0.5, 0.8, 0.6))
	_add_label("Reifenrauch (Burnout bei Handbremse)", 15, Color(0.85, 0.9, 0.95))
	var smoke_grid := GridContainer.new()
	smoke_grid.columns = 3
	smoke_grid.add_theme_constant_override("h_separation", 6)
	smoke_grid.add_theme_constant_override("v_separation", 4)
	_list.add_child(smoke_grid)
	for entry in DriftLib.SMOKE_COLORS:
		var sid := str(entry["id"])
		var sb := Button.new()
		if _car.tire_smoke_color == sid:
			sb.text = "%s ✓" % str(entry["name"])
		else:
			sb.text = "%s (%d €)" % [str(entry["name"]), smoke_price(sid)]
		sb.custom_minimum_size = Vector2(140, 28)
		sb.add_theme_color_override("font_color", (entry["color"] as Color).lightened(0.3))
		sb.pressed.connect(buy_tire_smoke.bind(sid))
		smoke_grid.add_child(sb)
	_add_button("Reifenrauch aus (gratis)", func() -> void: buy_tire_smoke(""))

	# Phase 26: Neon-Unterboden (Kit + Farbe) + Felgen-Kategorien.
	_add_label("Neon-Unterboden (Kit €1500 + Farbe €650)", 15, Color(0.85, 0.9, 0.95))
	var neon_grid := GridContainer.new()
	neon_grid.columns = 3
	neon_grid.add_theme_constant_override("h_separation", 6)
	neon_grid.add_theme_constant_override("v_separation", 4)
	_list.add_child(neon_grid)
	for entry in NeonLib.COLORS:
		var nid := str(entry["id"])
		var nb := Button.new()
		if _car.neon_color_id == nid:
			nb.text = "%s ✓" % str(entry["name"])
		else:
			nb.text = "%s (%d €)" % [str(entry["name"]), neon_price(nid)]
		nb.custom_minimum_size = Vector2(140, 28)
		nb.add_theme_color_override("font_color", (entry["color"] as Color).lightened(0.2))
		nb.pressed.connect(buy_neon.bind(nid))
		neon_grid.add_child(nb)
	_add_button("Neon aus (gratis)", func() -> void: buy_neon(""))
	_add_label("Felgen", 15, Color(0.85, 0.9, 0.95))
	for style in WheelLib.STYLES:
		var wid := str(style["id"])
		if _car.wheel_style == wid:
			_add_label("✓ %s — montiert" % str(style["name"]), 13, Color(0.5, 0.8, 0.6))
		elif int(style["price"]) == 0:
			_add_button("Serie (gratis)", func() -> void: buy_wheels("stock"))
		else:
			_add_button("%s  (%d €)" % [str(style["name"]), wheel_price(wid)], buy_wheels.bind(wid))

	# Phase 27: Xenon-Scheinwerfer (8 Farben) + Kennzeichen-Text.
	_add_label("Xenon-Scheinwerfer (%d € pro Farbe)" % XenonLib.PRICE, 15, Color(0.85, 0.9, 0.95))
	var xenon_grid := GridContainer.new()
	xenon_grid.columns = 3
	xenon_grid.add_theme_constant_override("h_separation", 6)
	xenon_grid.add_theme_constant_override("v_separation", 4)
	_list.add_child(xenon_grid)
	for entry in NeonLib.COLORS:
		var xid := str(entry["id"])
		var xb := Button.new()
		if _car.xenon_color_id == xid:
			xb.text = "%s ✓" % str(entry["name"])
		else:
			xb.text = "%s (%d €)" % [str(entry["name"]), xenon_price(xid)]
		xb.custom_minimum_size = Vector2(140, 28)
		xb.add_theme_color_override("font_color", (entry["color"] as Color).lightened(0.2))
		xb.pressed.connect(buy_xenon.bind(xid))
		xenon_grid.add_child(xb)
	_add_button("Xenon aus (gratis)", func() -> void: buy_xenon(""))
	_add_label("Kennzeichen (%d €, max 8 Zeichen A–Z/0–9)" % plate_price(), 15, Color(0.85, 0.9, 0.95))
	var plate_row := HBoxContainer.new()
	plate_row.add_theme_constant_override("separation", 6)
	_list.add_child(plate_row)
	var plate_edit := LineEdit.new()
	plate_edit.placeholder_text = "B AG 2600"
	plate_edit.max_length = PlateLib.MAX_LEN
	plate_edit.custom_minimum_size = Vector2(220, 32)
	plate_edit.text = _car.plate_text
	plate_row.add_child(plate_edit)
	var plate_btn := Button.new()
	plate_btn.text = "Montieren"
	plate_btn.custom_minimum_size = Vector2(120, 32)
	plate_btn.pressed.connect(func() -> void: buy_plate(plate_edit.text))
	plate_row.add_child(plate_btn)

	# Phase 28: Lowrider-Hydraulik (3 Stufen, Hop + Tilt).
	_add_label("Hydraulik / Lowrider (B = Hop, B + WASD = Tilt)", 15, Color(0.85, 0.9, 0.95))
	for s in HydraulicLib.STUFEN:
		var hl := int(s["level"])
		if _car.hydraulic_level == hl:
			_add_label("✓ %s — montiert" % str(s["name"]), 13, Color(0.5, 0.8, 0.6))
		else:
			_add_button("%s  (%d €)" % [str(s["name"]), hydraulic_price(hl)], buy_hydraulic.bind(hl))
	_add_button("Hydraulik aus / Serie (gratis)", func() -> void: buy_hydraulic(0))

	_add_label("Lackierung (%d €)" % paint_price(), 15, Color(0.85, 0.9, 0.95))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 4)
	_list.add_child(grid)
	for entry in PAINTS:
		var col: Color = entry[1]
		var b := Button.new()
		b.text = str(entry[0])
		b.custom_minimum_size = Vector2(210, 30)
		b.add_theme_color_override("font_color", col.lightened(0.35))
		b.pressed.connect(_on_paint.bind(col))
		grid.add_child(b)
	_add_button("Original-Lack (gratis)", func() -> void: buy_paint(Color(0, 0, 0)))
	_add_button("Schließen", func() -> void: close())
	if _menu.visible:
		_focus_first_action()


func _on_paint(col: Color) -> void:
	buy_paint(col)


func _add_label(text: String, fsize: int, col: Color) -> void:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(430, 0)
	l.add_theme_font_size_override("font_size", fsize)
	l.add_theme_color_override("font_color", col)
	_list.add_child(l)


func _add_button(text: String, cb: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(430, 34)
	b.pressed.connect(cb)
	_list.add_child(b)
