class_name POIService
extends Node
## ============================================================
## POIService — GTA5-orientierte Ort-Services (Phase 9)
## ------------------------------------------------------------
##  * Späti/Döner/Supermarkt: Einkaufen (heilt) + Kasse knacken
##    (Geld + Wanted — der klassische GTA-Store-Robbery).
##  * Polizeistation: Bestechung (Wanted weg) + Asservatenkammer.
##  * Charité: Behandlung gegen Geld.
##  * Bahnhof/U-Bahn/BER: Schnellreise zu jedem Ort (Fahrpreis).
## ------------------------------------------------------------
## PERFORMANCE: Menü wird nur bei Öffnung/Kauf neu gebaut (keine
## Per-Frame-Strings). _process synct nur Sichtbarkeit + Maus.
## Blockiert Spieler/Waffe/Fahrzeug über Game.travel_menu_active.
## ============================================================

const ROB_COOLDOWN_MS := 90000   # 90 s pro POI, damit Kassen nicht spambar sind

var _layer: CanvasLayer
var _menu: PanelContainer
var _list: VBoxContainer
var _current: Dictionary = {}
var _robbed_at: Dictionary = {}   # poi_id ->_ticks_msec
## Phase 72: Spieltag, an dem zuletzt Juwelen erbeutet wurden (Tageslimit).
var _jewelry_day: int = -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("poi_service")
	_layer = CanvasLayer.new()
	_layer.layer = 12
	add_child(_layer)
	_menu = PanelContainer.new()
	_menu.position = Vector2(12, 160)
	_menu.size = Vector2(460, 520)
	_menu.visible = false
	_layer.add_child(_menu)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(440, 500)
	_menu.add_child(scroll)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 6)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)


## Vom ServicePoint (E) aufgerufen: Menü für diesen POI öffnen.
func open_for(poi_id: String) -> void:
	var p := BerlinPOI.by_id(poi_id)
	if p.is_empty():
		return
	_current = p
	Game.travel_menu_active = true
	# Phase 77: erster Besuch im Klamottenladen erklärt Preise und Sets.
	if int(p["type"]) == BerlinPOI.Type.KLAMOTTEN:
		Game.tutorial_hint("klamotten")
	_rebuild()
	_sync()


func _process(_delta: float) -> void:
	_sync()


## Sichtbarkeit + Maus an das Flag koppeln (Esc schließt über Game).
func _sync() -> void:
	var should := Game.travel_menu_active and not Game.paused and not _current.is_empty()
	if _menu.visible != should:
		_menu.visible = should
		if should:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		elif not Game.paused:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func close() -> void:
	Game.travel_menu_active = false
	_current = {}
	_sync()


# ------------------------------------------------------------
# Menü-Aufbau pro Typ
# ------------------------------------------------------------

func _rebuild() -> void:
	# Alte Buttons SOFORT entfernen (queue_free ließe sie einen Frame
	# weiterklickbar — Geister-Buttons beim schnellen POI-Wechsel).
	for ch in _list.get_children():
		_list.remove_child(ch)
		ch.queue_free()
	var title := Label.new()
	title.text = str(_current["name"])
	title.add_theme_font_size_override("font_size", 16)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.custom_minimum_size = Vector2(420, 0)
	_list.add_child(title)
	var sub := Label.new()
	sub.text = "%s · %s   |   Geld: € %d   [Esc] schließen" % [BerlinPOI.type_name(int(_current["type"])), str(_current["district"]), Game.money]
	sub.add_theme_color_override("font_color", Color(0.5, 0.95, 0.6))
	_list.add_child(sub)
	# Phase 71: Kiez-Ruf schlägt auf die Preise durch (dominante Fraktion im
	# Bezirk), Phase 70: Business-Look −5 %.
	var pf := _price_factor()
	if absf(pf - 1.0) > 0.001:
		var why := "Kiez-Ruf"
		var fs := get_tree().get_first_node_in_group("faction_system") as FactionSystem
		if fs != null:
			var dom := fs.dominant(str(_current["district"]))
			if dom != "":
				why = "Kiez-Ruf %s: %s" % [FactionLib.name_of(dom), FactionLib.tier_name(fs.get_rep(dom))]
		# Phase 69: Rausch-Sympathie als Grund ergänzen.
		var ix := get_tree().get_first_node_in_group("intox_system") as IntoxSystem
		if ix != null and IntoxLib.price_factor(ix.social()) < 0.999:
			why = "Rausch" if why == "Kiez-Ruf" else why + " · Rausch"
		var note := Label.new()
		note.text = "Preise ×%.2f (%s)" % [pf, why]
		note.add_theme_color_override("font_color", Color(1.0, 0.75, 0.4) if pf > 1.0 else Color(0.6, 0.9, 1.0))
		_list.add_child(note)
	var type := int(_current["type"])
	match type:
		BerlinPOI.Type.SPAETI:
			# Phase 69: Sternburg = alk_bier (Rausch), Korn und Koffein-Tabletten.
			_shop_item("Sternburg Export (0,5 l)", 2, 10, "alk_bier")
			_substance_button("alk_korn")
			_substance_button("koffein")
			_substance_button("tabak")
			_shop_item("Club-Mate — flüssiges Gold", 3, 15)
			_shop_item("Bockwurst vom Grill", 4, 20)
			_action_button("Polenböller — Granate (€ %d)" % GrenadeLib.START_PRICE, _buy_grenade.bind(1, GrenadeLib.START_PRICE))
			_action_button("Fallschirm — Sportecke, Einweg (€ %d)" % ParachuteLib.PRICE, _buy_chute)
			_supply_item("Verbandszeug", "bandage", 8)
			_supply_item("Schmerzmittel", "painkiller", 12)
			for id in MeleeLib.SHOP_SPAETI:
				_melee_button(id)
			_rob_button()
		BerlinPOI.Type.DOENER:
			_shop_item("Döner mit allem und scharf", 7, 40)
			_shop_item("Ayran", 2, 10)
			_substance_button("alk_bier")   # Phase 69
			_shop_item("Lahmacun", 5, 25)
			_rob_button()
		BerlinPOI.Type.SUPERMARKT:
			_shop_item("Wocheneinkauf (Hafermilch inklusive)", 25, 60)
			_shop_item("Dosenravioli — Studentennahrung", 4, 20)
			_shop_item("Tiefkühlpizza", 3, 15)
			_substance_button("beruhigung")   # Phase 69
			_supply_item("Verbandszeug", "bandage", 8)
			_supply_item("Schmerzmittel", "painkiller", 12)
			_rob_button()
		BerlinPOI.Type.POLIZEI:
			_action_button("Bestechen — Akten verschwinden (€ 300)", _bribe)
			_action_button("Sozialstunden — Criminal-Profile senken (€ %d)" % RehabLib.COST, _rehab)
			_action_button("Asservatenkammer: 4× Schrott (€ 20)", _buy_scrap)
			_action_button("Asservatenkammer: 2× Elektronik (€ 45)", _buy_electronics)
			_action_button("Asservatenkammer: 2× Granate (€ 60)", _buy_grenade.bind(2, 60))
			_action_button("Zeugenaussage verweigern (gratis, +Wanted)", _refuse)
		BerlinPOI.Type.WAFFENLADEN:
			for w in AmmuLib.WEAPONS:
				_action_button("%s (€ %d)" % [str(w["name"]), int(w["price"])], _buy_weapon.bind(str(w["id"])))
			_action_button("Munition — aktuelle Waffe voll (€ %d)" % _price(AmmuLib.AMMO_PRICE), _buy_ammo)
			_action_button("Schutzweste — Rüstung %d (€ %d)" % [int(AmmuLib.ARMOR_MAX), _price(AmmuLib.ARMOR_PRICE)], _buy_armor)
			# Phase 75: Nahkampf — Schlagstock/Baseballschläger ohne Waffenschein.
			for id in MeleeLib.SHOP_AMMU:
				_melee_button(id)
		BerlinPOI.Type.KRANKENHAUS:
			_action_button("Notaufnahme — +50 HP (€ %d)" % _price(40), _heal.bind(50, 40))
			_action_button("Komplettbehandlung — volle HP (€ %d)" % _price(120), _heal.bind(100, 120))
		BerlinPOI.Type.BAHNHOF, BerlinPOI.Type.UBAHNHOF, BerlinPOI.Type.FLUGHAFEN:
			_travel_buttons(type)
		BerlinPOI.Type.REEDEREI:
			_boat_buttons()
		BerlinPOI.Type.IMMOBILIEN:
			_property_buttons(str(_current["id"]))
		BerlinPOI.Type.FLUGPLATZ:
			_airfield_buttons()
		BerlinPOI.Type.APOTHEKE:
			_shop_item("Kopfschmerztabletten (Placebo)", 6, 12)
			_supply_item("Verbandszeug", "bandage", 8)
			_supply_item("Schmerzmittel", "painkiller", 12)
			_rob_button()
		BerlinPOI.Type.KLAMOTTEN:
			_clothes_buttons()
			_rob_button()
		BerlinPOI.Type.TANKSTELLE:
			_shop_item("Kaltgetränk aus der Kühlung", 4, 12)
			_shop_item("Tankstellen-Snack", 6, 25)
			_supply_item("Verbandszeug", "bandage", 10)
			_rob_button()
		BerlinPOI.Type.LAGERHALLE, BerlinPOI.Type.SCHROTTHANDEL:
			var info := Label.new()
			info.text = "Hier gibt es nichts zu kaufen. Was in der Halle herumliegt, gehört dem, der es findet — oder dem, der es zerschlägt."
			info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			info.custom_minimum_size = Vector2(420, 0)
			info.add_theme_color_override("font_color", Color(0.75, 0.8, 0.85))
			_list.add_child(info)
			# Phase 75: Rohr liegt hier herum (kostenlos, einmalig).
			for id in MeleeLib.PICKUP_SCHROTT:
				_melee_button(id)
	var close_btn := Button.new()
	close_btn.text = "Schließen [Esc]"
	close_btn.pressed.connect(close)
	_list.add_child(close_btn)


## Phase 13: Reederei — Boot mieten, Charter, Lieferung.
func _boat_buttons() -> void:
	var bs := get_tree().get_first_node_in_group("boat_service")
	if bs == null:
		return
	_action_button("Boot mieten — 15 PS, ohne Schein (€ %d)" % BoatService.RENT_PRICE,
		_rent_boat.bind(false))
	_action_button("Schnellboot mieten — 40 PS, Charter nötig (€ %d)" % (BoatService.RENT_PRICE + 200),
		_rent_boat.bind(true))
	# Phase 22: Bewaffnetes Boot (Bug-MG, Charter nötig, 40 PS).
	_action_button("Bewaffnetes Boot — Bug-MG, Charter nötig (€ %d)" % BoatGunLib.ARMED_RENT_PRICE,
		_rent_armed_boat)
	if not Game.charter_license:
		_action_button("Charterbescheinigung kaufen (€ %d)" % BoatService.CHARTER_PRICE,
			_buy_charter)
	_action_button("Boot zum Standort liefern (€ %d)" % BoatService.DELIVERY_PRICE,
		_deliver_boat)
	var info := Label.new()
	info.text = "Regeln: 10 km/h auf Spree/Kanal, 25 km/h in der Müggelspree-Fahrrinne.\nAusflugsschiffe haben Vorfahrt. Seen: Verbrenner-Verbot 22–5 Uhr."
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.custom_minimum_size = Vector2(420, 0)
	info.add_theme_color_override("font_color", Color(0.6, 0.75, 0.85))
	_list.add_child(info)


func _rent_boat(fast: bool) -> void:
	var bs := get_tree().get_first_node_in_group("boat_service")
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if bs == null or player == null:
		return
	var at := player.global_position
	# Boot liegt am Anleger, nicht mitten in der Stadt.
	var poi_pos: Vector3 = _current.get("pos", at)
	var b: SandboxBoat = bs.call("rent_boat", poi_pos, fast)
	if b != null:
		close()


## Phase 22: Bewaffnetes Boot mieten (MG am Bug, Überhitzung).
func _rent_armed_boat() -> void:
	var bs := get_tree().get_first_node_in_group("boat_service")
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if bs == null or player == null:
		return
	var poi_pos: Vector3 = _current.get("pos", player.global_position)
	var b: SandboxBoat = bs.call("rent_boat", poi_pos, false, true)
	if b != null:
		close()


func _buy_charter() -> void:
	var bs := get_tree().get_first_node_in_group("boat_service")
	if bs != null:
		bs.call("buy_charter")
	_rebuild()


func _deliver_boat() -> void:
	var bs := get_tree().get_first_node_in_group("boat_service")
	if bs != null:
		bs.call("deliver_boat")
	close()


## Phase 71: Preis mit Kiez-Ruf-Faktor (dominante Fraktion im Bezirk des
## POIs) und Business-Look-Rabatt (Phase 70). Neutral = exakt der Grundpreis.
func _price(base: int) -> int:
	return maxi(1, int(round(float(base) * _price_factor())))


func _price_factor() -> float:
	var f := 1.0
	if not is_inside_tree():
		return f   # Standalone-Service (Tests ohne Baum): Grundpreis
	var fs := get_tree().get_first_node_in_group("faction_system") as FactionSystem
	if fs != null:
		f *= fs.price_factor_for(str(_current.get("district", "")))
	var cs := get_tree().get_first_node_in_group("clothing_system") as ClothingSystem
	if cs != null:
		f *= cs.price_factor()
	# Phase 69: soziale Wirkung des Rauschs (Sympathie drückt Preise).
	var ix := get_tree().get_first_node_in_group("intox_system") as IntoxSystem
	if ix != null:
		f *= IntoxLib.price_factor(ix.social())
	return f


func _shop_item(item_name: String, base_price: int, heal: int, substance: String = "") -> void:
	var price := _price(base_price)
	var btn := Button.new()
	btn.text = "%s — € %d  (+%d HP)" % [item_name, price, heal]
	btn.pressed.connect(func() -> void:
		if Game.spend_money(price):
			_heal_player(heal)
			# Phase 69: Substanz kaufen und sofort konsumieren.
			if substance != "":
				var ix := get_tree().get_first_node_in_group("intox_system") as IntoxSystem
				if ix != null:
					ix.buy_and_take(substance)
			Game.show_hint("%s — € %d bezahlt. Prost Berlin!" % [item_name, price], 1.8)
			_rebuild()
		else:
			Game.show_hint("Zu wenig Geld — erst Aufträge machen (M)", 1.8))
	_list.add_child(btn)


## Phase 75: Nahkampfmittel kaufen/aufnehmen (Flasche im Späti, Schlagstock
## und Schläger bei Ammu-Nation, Rohr am Schrottplatz).
func _melee_button(id: String) -> void:
	var m := MeleeLib.by_id(id)
	if m.is_empty():
		return
	var uses := Game.melee_uses(id)
	var price := _price(int(m["price"])) if int(m["price"]) > 0 else 0
	if uses != 0:
		_action_button("✓ %s — vorhanden" % MeleeLib.summary(id, uses), func() -> void: pass)
	elif price > 0:
		_action_button("%s — € %d (Nahkampf, %d Treffer)" % [str(m["name"]), price, int(m["durability"])],
			_buy_melee.bind(id, price))
	else:
		_action_button("%s mitnehmen (kostenlos, %d Treffer)" % [str(m["name"]), int(m["durability"])],
			_buy_melee.bind(id, 0))


func _buy_melee(id: String, price: int) -> void:
	if Game.melee_uses(id) != 0:
		return
	if price > 0 and not Game.spend_money(price):
		Game.show_hint("Zu wenig Geld für %s" % str(MeleeLib.by_id(id)["name"]), 1.8)
		return
	Game.melee_add(id)
	Game.show_hint("%s eingesteckt — im Waffenrad (Tab) wählen" % str(MeleeLib.by_id(id)["name"]), 2.2)
	_rebuild()


# ------------------------------------------------------------
# Phase 77: Klamottenladen (AP 9)
# ------------------------------------------------------------

## Katalog mit Kiez-Ruf-Preis (wie alle Läden), Sets und Kasse.
## Stücke, die man besitzt, zieht man hier kostenlos an — der Kleiderschrank
## im Versteck bleibt der Ort für den Lookwechsel, der Laden der für Neues.
func _clothes_buttons() -> void:
	var cs := get_tree().get_first_node_in_group("clothing_system") as ClothingSystem
	if cs == null:
		var none := Label.new()
		none.text = "Die Ständer sind leer — keine Garderobe im System."
		none.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		none.custom_minimum_size = Vector2(420, 0)
		_list.add_child(none)
		return
	var set_id := cs.active_set()
	var look := Label.new()
	look.text = "Look: %s · Stil: %s" % [WardrobeLib.look_name(set_id) if set_id != "" else "Eigenbau",
		str(WardrobeLib.STYLE_NAMES.get(cs.dominant_style(), "Zivil"))]
	look.add_theme_color_override("font_color", Color(0.9, 0.85, 0.7))
	_list.add_child(look)
	var stats := Label.new()
	stats.text = cs.status_line()
	stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stats.custom_minimum_size = Vector2(420, 0)
	stats.add_theme_font_size_override("font_size", 12)
	stats.add_theme_color_override("font_color", Color(0.6, 0.75, 0.85))
	_list.add_child(stats)
	# Sets: komplett kaufen (nur die fehlenden Stücke) oder anziehen.
	for s in WardrobeLib.SETS:
		var sid := str(s["id"])
		var missing := cs.missing_for_set(sid)
		if missing.is_empty():
			_action_button("Set „%s“ anziehen%s" % [str(s["name"]), "  ✓" if sid == set_id else ""], _wear_set.bind(sid))
		else:
			var total := 0
			for id in missing:
				total += _clothes_price(int(WardrobeLib.piece(id).get("price", 0)))
			var btn := Button.new()
			btn.text = "Set „%s“ komplett — € %d (fehlt: %d)" % [str(s["name"]), total, missing.size()]
			btn.disabled = Game.money < total
			btn.pressed.connect(_buy_set.bind(sid))
			_list.add_child(btn)
	# Stücke je Slot: anziehen (besessen) / kaufen (Katalog + Faktor).
	for slot in WardrobeLib.SLOTS:
		var head := Label.new()
		head.text = "— %s —" % str(WardrobeLib.SLOT_NAMES[slot])
		head.add_theme_color_override("font_color", Color(0.7, 0.8, 0.95))
		_list.add_child(head)
		for p in WardrobeLib.pieces_for_slot(slot):
			_piece_button(cs, p)


## Katalogpreis durch den Laden-Faktor — 0 bleibt 0 (Gratis-Stücke wie
## „Kapuze hoch“; _price() hätte daraus 1 € gemacht).
func _clothes_price(base: int) -> int:
	return _price(base) if base > 0 else 0


func _piece_button(cs: ClothingSystem, p: Dictionary) -> void:
	var pid := str(p["id"])
	var btn := Button.new()
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	if str(cs.equipped.get(str(p["slot"]), "")) == pid:
		btn.text = "%s  ✓" % str(p["name"])
		btn.disabled = true
	elif cs.is_owned(pid):
		btn.text = "%s — anziehen" % str(p["name"])
		btn.pressed.connect(_wear_piece.bind(pid))
	else:
		var price := _clothes_price(int(p["price"]))
		btn.text = "%s — € %d" % [str(p["name"]), price]
		btn.disabled = Game.money < price
		btn.pressed.connect(_buy_piece.bind(pid, price))
	_list.add_child(btn)


func _wear_piece(piece_id: String) -> void:
	var cs := get_tree().get_first_node_in_group("clothing_system") as ClothingSystem
	if cs != null:
		cs.equip(piece_id)
	_rebuild()


func _buy_piece(piece_id: String, price: int) -> void:
	var cs := get_tree().get_first_node_in_group("clothing_system") as ClothingSystem
	if cs == null:
		return
	if cs.buy(piece_id, price):
		Game.show_hint("%s gekauft und angezogen" % WardrobeLib.piece_name(piece_id), 1.8)
	_rebuild()


func _wear_set(set_id: String) -> void:
	var cs := get_tree().get_first_node_in_group("clothing_system") as ClothingSystem
	if cs != null:
		cs.equip_set(set_id)
	_rebuild()


## Set komplett kaufen: fehlende Stücke in Slot-Reihenfolge, bei Geldmangel
## bleibt der Rest im Laden (kein halbes Set angezogen).
func _buy_set(set_id: String) -> void:
	var cs := get_tree().get_first_node_in_group("clothing_system") as ClothingSystem
	if cs == null:
		return
	var bought := 0
	for id in cs.missing_for_set(set_id):
		if not cs.buy(id, _clothes_price(int(WardrobeLib.piece(id).get("price", 0)))):
			break
		bought += 1
	var sname := str(WardrobeLib.set_by_id(set_id).get("name", set_id))
	if bought > 0 and cs.missing_for_set(set_id).is_empty():
		cs.equip_set(set_id)
		Game.show_hint("Set „%s“ komplett — angezogen" % sname, 2.0)
	elif bought == 0:
		Game.show_hint("Zu wenig Geld für Set „%s“" % sname, 1.6)
	_rebuild()


## Phase 69: Substanz kaufen und sofort konsumieren (Preis aus dem Katalog).
func _substance_button(id: String) -> void:
	var ix := get_tree().get_first_node_in_group("intox_system") as IntoxSystem
	var sub := IntoxLib.by_id(id)
	if ix == null or sub.is_empty() or not IntoxLib.can_buy_at_retail(id):
		return
	var price := _price(int(sub["price"]))
	var btn := Button.new()
	btn.text = "%s — € %d" % [str(sub["name"]), price]
	btn.pressed.connect(func() -> void:
		if Game.spend_money(price):
			ix.buy_and_take(id)
			_rebuild()
		else:
			Game.show_hint("Zu wenig Geld (€ %d)" % price, 1.5))
	_list.add_child(btn)


## Phase 72: Kasse knacken → teils Bargeld, teils Ware (GoodsLib.loot_for).
## Die Beute zählt gegen die Traglast; was nicht passt, bleibt liegen.
func _rob_button() -> void:
	var btn := Button.new()
	var id := str(_current["id"])
	var last := int(_robbed_at.get(id, -ROB_COOLDOWN_MS))
	var ready := Time.get_ticks_msec() - last >= ROB_COOLDOWN_MS
	var loot := GoodsLib.loot_for(id, _jewelry_day == _day())
	var goods: Dictionary = loot["goods"]
	var n := 0
	for gid in goods:
		n += int(goods[gid])
	btn.text = "Kasse knacken — +€ %d%s (+Wanted!)" % [int(loot["cash"]),
		(" + %d Ware" % n) if n > 0 else ""]
	btn.disabled = not ready
	btn.pressed.connect(_rob)
	_list.add_child(btn)


func _day() -> int:
	var dn := get_tree().get_first_node_in_group("day_night")
	if dn != null and dn.has_method("get_day"):
		return int(dn.call("get_day"))
	return 0


func _rob() -> void:
	var id := str(_current["id"])
	_robbed_at[id] = Time.get_ticks_msec()
	var loot := GoodsLib.loot_for(id, _jewelry_day == _day())
	var goods: Dictionary = loot["goods"]
	var got := 0
	var left := 0
	for gid in goods:
		var want := int(goods[gid])
		var n := Game.add_good(str(gid), want)
		got += n
		left += want - n
		if str(gid) == "jewelry" and n > 0:
			_jewelry_day = _day()
	var cash := int(loot["cash"])
	Game.add_money(cash)
	Game.add_crime(30.0)
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player != null:
		Game.emit_danger(player.global_position, true)
	var txt := "Kasse geknackt: +€ %d" % cash
	if got > 0:
		txt += ", +%d Ware" % got
	if left > 0:
		txt += " (%d zurückgelassen — Traglast voll)" % left
	Game.show_hint(txt + " — die Bullen kommen!", 2.8)
	close()


func _action_button(text: String, cb: Callable) -> void:
	var btn := Button.new()
	btn.text = text
	btn.pressed.connect(cb)
	_list.add_child(btn)


func _travel_buttons(from_type: int) -> void:
	var price := BerlinPOI.travel_price(from_type)
	var info := Label.new()
	info.text = "Schnellreise — Fahrpreis € %d pro Fahrt" % price
	_list.add_child(info)
	if Game.wanted_level >= 4:
		var warn := Label.new()
		warn.text = "Fahndung Stufe 4+: keine Fahrkarten für Gesuchte!"
		warn.add_theme_color_override("font_color", Color(1.0, 0.4, 0.3))
		_list.add_child(warn)
		return
	var player := get_tree().get_first_node_in_group("player") as Node3D
	for p in BerlinPOI.CATALOG:
		if str(p["id"]) == str(_current["id"]):
			continue
		var btn := Button.new()
		btn.text = "→ %s (%s)" % [str(p["name"]), BerlinPOI.type_name(int(p["type"]))]
		btn.pressed.connect(_travel.bind(p, price, player))
		_list.add_child(btn)


# ------------------------------------------------------------
# Aktionen
# ------------------------------------------------------------

func _travel(dest: Dictionary, price: int, player: Node3D) -> void:
	if player == null or not is_instance_valid(player):
		return
	if Game.wanted_level >= 4:
		Game.show_hint("Bei Fahndung Stufe 4+ keine Schnellreise!", 2.0)
		return
	if not Game.spend_money(price):
		Game.show_hint("Zu wenig Geld für die Fahrkarte (€ %d)" % price, 1.8)
		return
	var pc := player as PlayerController
	if pc != null:
		pc.velocity = Vector3.ZERO
	player.global_position = BerlinPOI.door_pos(dest) + Vector3(0, 0.5, 0)
	Game.show_hint("Angekommen: %s — € %d" % [str(dest["name"]), price], 2.5)
	close()


func _bribe() -> void:
	if Game.spend_money(300):
		Game.clear_wanted()
		Game.show_hint("Bestochen — die Akten sind weg. Wanted 0.", 2.2)
		_rebuild()
	else:
		Game.show_hint("Bestechung kostet € 300 — zu wenig Geld", 1.8)


## Phase 30: Sozialstunden — aktiver Criminal-Profile-Abbau (Geld + Zeit).
## Irredeemable ist permanent (P29) → dort nicht möglich.
func _rehab() -> void:
	if not RehabLib.can_rehab(Game.profile_irredeemable):
		Game.show_hint("Irredeemable — Sozialstunden wirken nicht mehr. Permanent.", 2.5)
		return
	if not Game.spend_money(RehabLib.rehab_cost()):
		Game.show_hint("Sozialstunden kosten € %d — zu wenig Geld" % RehabLib.COST, 1.8)
		return
	Game.add_profile(-RehabLib.PROFILE_REDUCE)
	var dn := get_tree().get_first_node_in_group("day_night")
	if dn != null and dn.has_method("advance_hours"):
		dn.call("advance_hours", RehabLib.HOURS)
	Game.show_hint("Sozialstunden abgeleistet — Profil gesunken, %.0f h vergangen." % RehabLib.HOURS, 2.5)
	_rebuild()


## Phase 31: Ammu-Nation — Waffe kaufen (owned → Locker + ausrüsten).
func _buy_weapon(id: String) -> void:
	var d := AmmuLib.weapon_by_id(id)
	if d.is_empty():
		return
	if not Game.spend_money(int(d["price"])):
		Game.show_hint("%s kostet € %d — zu wenig Geld" % [str(d["name"]), int(d["price"])], 1.8)
		return
	var w := AmmuLib.build_weapon(id)
	var player := get_tree().get_first_node_in_group("player") as PlayerController
	if player != null:
		var ws := player.get_weapon_system()
		if ws != null:
			ws.equip(w)   # equip speichert bereits in den Waffen-Locker (owned)
	Game.show_hint("%s gekauft — ausgerüstet (€ %d)" % [str(d["name"]), int(d["price"])], 2.2)
	_rebuild()


## Phase 31: Munitions-Pack — füllt die aktuelle Waffe auf (GTA Ammo).
func _buy_ammo() -> void:
	var player := get_tree().get_first_node_in_group("player") as PlayerController
	if player == null:
		return
	var ws := player.get_weapon_system()
	if ws == null or ws.weapon == null:
		Game.show_hint("Keine Waffe ausgerüstet — erst eine kaufen", 1.8)
		return
	var price := _price(AmmuLib.AMMO_PRICE)
	if not Game.spend_money(price):
		Game.show_hint("Munition kostet € %d — zu wenig Geld" % price, 1.8)
		return
	ws.weapon.current_ammo = ws.weapon.get_magazine_size()
	Game.show_hint("Munition aufgefüllt — Magazin voll (€ %d)" % price, 2.0)
	_rebuild()


## Phase 31: Schutzweste — Rüstungspunkte (schlucken Schaden, GTA Armor).
func _buy_armor() -> void:
	var price := _price(AmmuLib.ARMOR_PRICE)
	if not Game.spend_money(price):
		Game.show_hint("Schutzweste kostet € %d — zu wenig Geld" % price, 1.8)
		return
	Game.armor = AmmuLib.ARMOR_MAX
	Game.show_hint("Schutzweste angelegt — Rüstung %d (€ %d)" % [int(AmmuLib.ARMOR_MAX), price], 2.2)
	_rebuild()


## Phase 14: Wurfobjekte nachkaufen.
## Phase 15: Fallschirm kaufen (GTA5: Ammu-Nation, bei uns der Späti).
func _buy_chute() -> void:
	var p := get_tree().get_first_node_in_group("player") as PlayerController
	var ch := p.get_parachute() if p != null else null
	if ch == null:
		return
	if ch.has_chute:
		Game.show_hint("Du hast schon einen Schirm", 1.6)
		return
	if Game.spend_money(ParachuteLib.PRICE):
		ch.has_chute = true
		Game.show_hint("Fallschirm dabei — [F] in der Luft öffnet ihn", 2.6)
		if not _current.is_empty():
			_rebuild()
	else:
		Game.show_hint("Zu wenig Geld (€ %d)" % ParachuteLib.PRICE, 1.5)


## Phase 15: Immobilien kaufen/verkaufen/instandhalten am Schild.
func _property_buttons(id: String) -> void:
	var ps := get_tree().get_first_node_in_group("property_system")
	if ps == null:
		return
	var prop := PropertyLib.by_id(id)
	if prop.is_empty():
		return
	var owned: bool = ps.call("is_owned", id)
	var info := Label.new()
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.custom_minimum_size = Vector2(420, 0)
	var hideout := PropertyLib.is_hideout(id)
	if hideout:
		# Phase 74: Versteck — Stash, Abtauch-Faktor, Schlafdauer.
		info.text = "%s · %s\nKaufpreis: € %d%s\nLager: %d Zellen · Abtauchen ×%d · Schlaf %.0f h" % [
			PropertyLib.kind_name(int(prop["kind"])), str(prop["district"]),
			int(prop["price"]), "" if int(prop["weekly"]) <= 0 else "\nRate: € %d/Woche" % int(prop["weekly"]),
			PropertyLib.stash_cells(id), int(PropertyLib.hide_factor(id)), PropertyLib.bed_hours(id)]
	elif owned:
		var days: float = ps.call("days_since_service", id)
		info.text = "%s · %s\nRate aktuell: € %d/Woche (Zustand %.0f %%)\nBreak-even: %.1f Wochen" % [
			PropertyLib.kind_name(int(prop["kind"])), str(prop["district"]),
			PropertyLib.weekly_payout(id, days), PropertyLib.upkeep_factor(days) * 100.0,
			PropertyLib.break_even_weeks(id)]
	else:
		info.text = "%s · %s\nKaufpreis: € %d\nRate: € %d/Woche\nBreak-even: %.1f Wochen" % [
			PropertyLib.kind_name(int(prop["kind"])), str(prop["district"]),
			int(prop["price"]), int(prop["weekly"]), PropertyLib.break_even_weeks(id)]
	info.add_theme_color_override("font_color", Color(0.95, 0.8, 0.4))
	_list.add_child(info)
	if owned:
		if int(prop["weekly"]) > 0:
			_action_button("Instandhalten (€ %d) — volle Rate" % PropertyLib.SERVICE_COST,
				_property_action.bind("service", id))
		_action_button("Als Safehouse setzen (Startpunkt)", _property_action.bind("safehouse", id))
		# Phase 25: Safehouse-Upgrades (GTA-Online-Mansion-Rezept).
		for up in SafehouseLib.UPGRADES:
			var kind := str(up["id"])
			# Phase 74: Garage ist bei der Garage inklusive, bei Bude/Garage
			# gibt es keine Stellplätze → Button gar nicht erst anbieten.
			if kind == "garage" and PropertyLib.garage_upgrade_slots(id) <= 0:
				continue
			if kind == "garage" and PropertyLib.garage_included(id) > 0:
				_action_button("✓ %s — inklusive" % str(up["name"]), func() -> void: pass)
				continue
			if ps.has_method("has_upgrade") and ps.call("has_upgrade", id, kind):
				_action_button("✓ %s — installiert" % str(up["name"]), func() -> void: pass)
			else:
				_action_button("%s (€ %d) — %s" % [str(up["name"]), int(up["price"]), str(up["desc"])],
					_property_upgrade.bind(id, kind))
		_action_button("Verkaufen — € %d zurück (Upgrades verfallen)" % PropertyLib.resale_value(id),
			_property_action.bind("sell", id))
	else:
		_action_button("Kaufen für € %d" % int(prop["price"]), _property_action.bind("buy", id))
	var total := Label.new()
	total.text = "Dein Besitz: %d Objekt(e), € %d/Woche gesamt" % [
		(ps.call("get_owned_ids") as Array).size(), int(ps.call("get_weekly_total"))]
	total.add_theme_color_override("font_color", Color(0.6, 0.9, 0.7))
	_list.add_child(total)


func _property_action(what: String, id: String) -> void:
	var ps := get_tree().get_first_node_in_group("property_system")
	if ps == null:
		return
	match what:
		"buy": ps.call("buy", id)
		"sell": ps.call("sell", id)
		"service": ps.call("service", id)
		"safehouse": ps.call("set_safehouse", id)
	if not _current.is_empty():
		_rebuild()


## Phase 25: Safehouse-Upgrade kaufen (Garage/Waffenkammer/Sanitätsstation).
func _property_upgrade(id: String, kind: String) -> void:
	var ps := get_tree().get_first_node_in_group("property_system")
	if ps != null and ps.has_method("buy_upgrade"):
		ps.call("buy_upgrade", id, kind)
	if not _current.is_empty():
		_rebuild()


## Phase 15: Flugplatz — Schirm und Sprung-Briefing.
func _airfield_buttons() -> void:
	var info := Label.new()
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.custom_minimum_size = Vector2(420, 0)
	info.text = "Startbahn 09, Tempelhofer Feld. Flugzeug steht am Bahnanfang.\nShift/Strg Gas, W/S Nicken, A/D Rollen, Q/X Gieren, L Fahrwerk.\n[E] in der Luft = abspringen, dann [F] für den Schirm."
	info.add_theme_color_override("font_color", Color(0.75, 0.85, 0.95))
	_list.add_child(info)
	_action_button("Fallschirm kaufen (€ %d)" % ParachuteLib.PRICE, _buy_chute)
	var af := get_tree().get_first_node_in_group("airfield")
	if af != null and af.has_method("has_plane"):
		var st := Label.new()
		st.text = "Flugzeug: %s" % ("bereit" if bool(af.call("has_plane")) else "zu weit weg — näher kommen")
		_list.add_child(st)


func _buy_grenade(amount: int, price: int) -> void:
	var p := get_tree().get_first_node_in_group("player") as PlayerController
	var gs := p.get_grenades() if p != null else null
	if gs == null:
		return
	if Game.spend_money(price):
		gs.add_grenades(amount)
		Game.show_hint("%d× Granate — [H] halten zum Werfen (%d dabei)" % [amount, gs.count], 2.2)
		if not _current.is_empty():
			_rebuild()
	else:
		Game.show_hint("Zu wenig Geld (€ %d)" % price, 1.5)


func _buy_scrap() -> void:
	if Game.carry_free() < 4:
		Game.show_hint("Traglast voll — erst Beute abgeben", 1.8)
		return
	if Game.spend_money(20):
		Game.add_component("scrap_metal", 4)
		Game.show_hint("4× Schrott aus der Asservatenkammer", 1.8)
		_rebuild()
	else:
		Game.show_hint("Zu wenig Geld (€ 20)", 1.5)


func _buy_electronics() -> void:
	if Game.carry_free() < 2:
		Game.show_hint("Traglast voll — erst Beute abgeben", 1.8)
		return
	if Game.spend_money(45):
		Game.add_component("electronics", 2)
		Game.show_hint("2× Elektronik aus der Asservatenkammer", 1.8)
		_rebuild()
	else:
		Game.show_hint("Zu wenig Geld (€ 45)", 1.5)


func _refuse() -> void:
	Game.add_crime(10.0)
	Game.show_hint("Aussage verweigert — die Beamten notieren alles. +Wanted", 2.2)
	_rebuild()


func _heal(amount: int, base_price: int) -> void:
	var price := _price(base_price)
	if Game.spend_money(price):
		_heal_player(amount)
		Game.show_hint("Behandelt: +%d HP (€ %d). Die Charité wartet nicht gern." % [amount, price], 2.2)
		_rebuild()
	else:
		Game.show_hint("Zu wenig Geld (€ %d) — Wartezimmer bleibt voll" % price, 1.8)


func _heal_player(amount: int) -> void:
	var player := get_tree().get_first_node_in_group("player") as PlayerController
	if player != null:
		player.health = minf(100.0, player.health + float(amount))
		# Phase 68: Komplettbehandlung versorgt auch Verletzungen.
		var body := player.get_body_system()
		if body != null and amount >= 100:
			body.heal_all()


## Phase 68: Verbandszeug/Schmerzmittel kaufen (landen im Komponenten-Inventar).
func _supply_item(item_name: String, comp_id: String, base_price: int) -> void:
	var price := _price(base_price)
	var btn := Button.new()
	btn.text = "%s — € %d" % [item_name, price]
	btn.pressed.connect(func() -> void:
		if Game.spend_money(price):
			Game.add_component(comp_id, 1)
			Game.show_hint("%s gekauft — [N] Verband / [B] Schmerzmittel" % item_name, 1.8)
			_rebuild()
		else:
			Game.show_hint("Zu wenig Geld (€ %d)" % price, 1.5))
	_list.add_child(btn)
