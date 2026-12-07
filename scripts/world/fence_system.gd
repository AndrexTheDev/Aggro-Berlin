class_name FenceSystem
extends Node3D
## ============================================================
## FenceSystem — Hehler-Netz (Phase 72)
## ------------------------------------------------------------
## Dünner Knoten (Gruppe fence_system): 6 Abgabeorte (FenceSpot,
## Layer 32), Marktzustand (Kurs/Sättigung), Aufpasser (1 NpcAI +
## 1 Parkwagen, nur in der Nähe), Hehler-Menü. Mathe liegt in
## FenceLib/GoodsLib. Verkauf gegen Bargeld — kein Schwarzgeld-Konto,
## keine Geldwäsche (Nutzer-Entscheidung 2026-12-07).
## PERFORMANCE: Tick 1 Hz (Aufpasser, Sättigungs-Pflege), Menü nur
## bei Öffnung/Klick neu gebaut, keine Per-Frame-Strings.
## ============================================================

const TICK := 1.0
const LOOKOUT_RANGE := 110.0   # m — Aufpasser erscheint nur in dieser Nähe
const LOOKOUT_LEASH := 14.0    # m — weiter weg = vertrieben

var _spots: Dictionary = {}        # spot_id -> FenceSpot
var _state: Dictionary = {}        # spot_id -> Zustand (Zuverlässigkeit, Besuche, Sperren)
var _sold: Dictionary = {}         # good_id -> [[day, count], …]
var _salvage_day: int = -1
var _lookout: NpcAI = null
var _lookout_car: SandboxVehicle = null
var _lookout_spot: String = ""
var _player: Node3D = null
var _timer: float = 0.0
var _layer: CanvasLayer = null
var _menu: PanelContainer = null
var _list: VBoxContainer = null
var _current: String = ""
var _visit_rolled: bool = false
var _visit_outcome: int = FenceLib.Outcome.OK
var _visit_bonus: bool = false
var _notice: String = ""


func _ready() -> void:
	add_to_group("fence_system")
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_menu()
	for s in FenceLib.SPOTS:
		var id := str(s["id"])
		_state[id] = _fresh_state(s)
		var spot := FenceSpot.new()
		spot.name = "FenceSpot_" + id
		spot.spot_id = id
		add_child(spot)
		spot.position = FenceLib.resolve_position(s["pos"])
		_spots[id] = spot


func _fresh_state(s: Dictionary) -> Dictionary:
	return {
		"rel": float(s.get("reliability", 0.9)),
		"visit_day": -1, "visit_index": 0,
		"closed_until": 0.0, "burned_until": -1,
		"sold_day": -1, "sold_today": 0, "chased_day": -1,
	}


func _build_menu() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 12
	add_child(_layer)
	_menu = PanelContainer.new()
	_menu.position = Vector2(12, 140)
	_menu.size = Vector2(520, 540)
	_menu.visible = false
	_layer.add_child(_menu)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(500, 520)
	_menu.add_child(scroll)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 4)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)


func _process(delta: float) -> void:
	_sync()
	if Game.paused:
		return
	_timer += delta
	if _timer >= TICK:
		_timer = 0.0
		_tick()


## Sichtbarkeit + Maus an das Flag koppeln (Esc schließt über Game).
func _sync() -> void:
	var should := _current != "" and Game.travel_menu_active and not Game.paused
	if _menu.visible != should:
		_menu.visible = should
		if should:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		elif not Game.paused:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# ------------------------------------------------------------
# Zeit + Ruf
# ------------------------------------------------------------

func _day() -> int:
	if not is_inside_tree():
		return 0
	var dn := get_tree().get_first_node_in_group("day_night")
	if dn != null and dn.has_method("get_day"):
		return int(dn.call("get_day"))
	return 0


func _hour() -> float:
	if not is_inside_tree():
		return 12.0
	var dn := get_tree().get_first_node_in_group("day_night")
	if dn != null and dn.has_method("get_hour"):
		return float(dn.call("get_hour"))
	return 12.0


func _rep(spot: Dictionary) -> float:
	var fid := str(spot.get("faction", ""))
	if fid == "" or not is_inside_tree():
		return 0.0
	var fs := get_tree().get_first_node_in_group("faction_system") as FactionSystem
	return fs.get_rep(fid) if fs != null else 0.0


# ------------------------------------------------------------
# Zustand
# ------------------------------------------------------------

func state(spot_id: String) -> Dictionary:
	if not _state.has(spot_id):
		_state[spot_id] = _fresh_state(FenceLib.by_id(spot_id))
	return _state[spot_id]


func spot_position(spot_id: String) -> Vector3:
	var spot := _spots.get(spot_id) as FenceSpot
	if spot != null and is_instance_valid(spot):
		return spot.global_position
	var s := FenceLib.by_id(spot_id)
	return s.get("pos", Vector3.ZERO)


## Tatsächliche Standorte aller Abgabeorte (für Karten-Marker).
func resolved_positions() -> Dictionary:
	var out := {}
	for id in _spots:
		out[id] = spot_position(str(id))
	return out


func _burned(st: Dictionary) -> bool:
	return int(st["burned_until"]) > _day()


## Stück derselben Ware in den letzten 2 Spieltagen.
func sold_recent(good_id: String, day: int) -> int:
	var n := 0
	var arr: Array = _sold.get(good_id, [])
	for e in arr:
		if int(e[0]) >= day - (FenceLib.SATURATION_DAYS - 1):
			n += int(e[1])
	return n


func _record_sold(good_id: String, day: int, n: int) -> void:
	if not _sold.has(good_id):
		_sold[good_id] = []
	var arr: Array = _sold[good_id]
	if not arr.is_empty() and int(arr[arr.size() - 1][0]) == day:
		arr[arr.size() - 1][1] = int(arr[arr.size() - 1][1]) + n
	else:
		arr.append([day, n])


func _prune_sold(day: int) -> void:
	for id in _sold.keys():
		var arr: Array = _sold[id]
		for i in range(arr.size() - 1, -1, -1):
			if int(arr[i][0]) < day - (FenceLib.SATURATION_DAYS - 1):
				arr.remove_at(i)


# ------------------------------------------------------------
# Aufpasser
# ------------------------------------------------------------

## Steht gerade ein Aufpasser am Spot? (Zeitfenster, nicht verbrannt,
## heute nicht vertrieben, nicht tot.)
func lookout_present(spot_id: String) -> bool:
	var spot := FenceLib.by_id(spot_id)
	if spot.is_empty() or not FenceLib.watched(spot, _hour()):
		return false
	var st := state(spot_id)
	if int(st["chased_day"]) == _day() or _burned(st):
		return false
	if _lookout_spot == spot_id and _lookout != null and is_instance_valid(_lookout) and _lookout.is_dead():
		return false
	return true


func _tick() -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	if _player == null:
		return
	_prune_sold(_day())
	var want := ""
	var best := LOOKOUT_RANGE
	for id in _spots:
		var sid := str(id)
		if not lookout_present(sid):
			continue
		var d := spot_position(sid).distance_to(_player.global_position)
		if d < best:
			best = d
			want = sid
	if want != _lookout_spot:
		_hide_lookout()
		if want != "":
			_show_lookout(want)
	elif want != "" and _lookout != null and is_instance_valid(_lookout) \
			and _lookout.global_position.distance_to(spot_position(want)) > LOOKOUT_LEASH:
		# Aufpasser ist geflohen (Schüsse, Panik) → heute keine Bewachung.
		state(want)["chased_day"] = _day()
		_hide_lookout()


func force_tick() -> void:
	_tick()


func _show_lookout(spot_id: String) -> void:
	var base := spot_position(spot_id)
	if _lookout == null or not is_instance_valid(_lookout):
		_lookout = NpcAI.new()
		_lookout.name = "FenceLookout"
		_lookout.wander_radius = 1.2
		_lookout.set_meta("validation_category", "pedestrian")
		add_child(_lookout)
	_lookout.process_mode = Node.PROCESS_MODE_PAUSABLE
	_lookout.visible = true
	_lookout.respawn()
	var npc_pos := base + Vector3(2.4, 0.1, 1.6)
	_lookout.global_position = npc_pos
	_lookout._spawn_pos = npc_pos
	_lookout._wander_center = npc_pos
	_lookout._pick_target()
	_lookout.state = NpcAI.State.ALLTAG
	if _lookout_car == null or not is_instance_valid(_lookout_car):
		_lookout_car = SandboxVehicle.new()
		_lookout_car.name = "FenceLookoutCar"
		_lookout_car.vehicle_id = "fence_lookout"
		_lookout_car.set_meta("validation_category", "vehicle")
		add_child(_lookout_car)
	_lookout_car.process_mode = Node.PROCESS_MODE_PAUSABLE
	_lookout_car.visible = true
	_lookout_car.freeze = false
	_lookout_car.collision_layer = 16
	_lookout_car.collision_mask = 1 | 2 | 4 | 8 | 16
	_lookout_car.linear_velocity = Vector3.ZERO
	_lookout_car.angular_velocity = Vector3.ZERO
	_lookout_car.global_position = base + Vector3(6.0, 0.7, -1.5)
	_lookout_car.rotation = Vector3(0, 0.5, 0)
	_lookout_spot = spot_id


func _hide_lookout() -> void:
	if _lookout != null and is_instance_valid(_lookout):
		if _lookout.is_dead():
			_lookout.respawn()
		_lookout.process_mode = Node.PROCESS_MODE_DISABLED
		_lookout.visible = false
		_lookout.collision_layer = 0
		_lookout.collision_mask = 0
	if _lookout_car != null and is_instance_valid(_lookout_car):
		_lookout_car.process_mode = Node.PROCESS_MODE_DISABLED
		_lookout_car.visible = false
		_lookout_car.freeze = true
		_lookout_car.collision_layer = 0
		_lookout_car.collision_mask = 0
	_lookout_spot = ""


## Aufpasser vertreiben: kostet Ruf bei der Fraktion des Spots,
## danach ist der Spot für heute unbewacht.
func chase_lookout(spot_id: String) -> bool:
	if not lookout_present(spot_id):
		return false
	var fid := str(FenceLib.by_id(spot_id).get("faction", ""))
	state(spot_id)["chased_day"] = _day()
	if fid != "":
		var fs := get_tree().get_first_node_in_group("faction_system") as FactionSystem
		if fs != null:
			fs.change(fid, FenceLib.LOOKOUT_CHASE_REP, "Aufpasser vertrieben")
	_hide_lookout()
	Game.show_hint("Aufpasser vertrieben — das kostet Ruf bei %s." % FactionLib.name_of(fid), 2.5)
	return true


# ------------------------------------------------------------
# Verkauf
# ------------------------------------------------------------

## Ware verkaufen. Ergebnis: {"ok", "n", "paid", "outcome", "why", "watched"}.
func sell(spot_id: String, good_id: String, amount: int) -> Dictionary:
	var res := {"ok": false, "n": 0, "paid": 0, "outcome": FenceLib.Outcome.OK, "why": "", "watched": false}
	var spot := FenceLib.by_id(spot_id)
	if spot.is_empty() or not FenceLib.buys(spot, good_id):
		res["why"] = "nimmt diese Ware nicht"
		return res
	var st := state(spot_id)
	var day := _day()
	var hour := _hour()
	if _burned(st):
		res["why"] = "Spot ist verbrannt"
		return res
	if FenceLib.is_closed(float(st["closed_until"]), day, hour):
		res["why"] = "Kontakt nicht da"
		return res
	var rep := _rep(spot)
	var problem := FenceLib.access_problem(spot, rep)
	if problem != "":
		res["why"] = problem
		return res
	if int(st["sold_day"]) != day:
		st["sold_day"] = day
		st["sold_today"] = 0
	var limit := int(spot.get("max_per_day", 0))
	var n := mini(amount, int(Game.components.get(good_id, 0)))
	if limit > 0:
		n = mini(n, limit - int(st["sold_today"]))
	if n <= 0:
		res["why"] = "nichts zu verkaufen"
		return res
	# Besuchs-Würfel: einmal je Besuch, geseedet (Tests reproduzierbar).
	if int(st["visit_day"]) != day:
		st["visit_day"] = day
		st["visit_index"] = 0
	if not _visit_rolled:
		_visit_rolled = true
		_visit_outcome = FenceLib.roll_visit(spot_id, day, int(st["visit_index"]),
			float(st["rel"]), bool(spot.get("underground", false)))
		st["visit_index"] = int(st["visit_index"]) + 1
		if _visit_outcome == FenceLib.Outcome.ABSENT:
			st["closed_until"] = FenceLib.clock(day, hour) + FenceLib.CLOSED_HOURS
			res["outcome"] = _visit_outcome
			res["why"] = "Kontakt nicht da"
			return res
		if _visit_outcome == FenceLib.Outcome.TIP:
			Game.add_crime(FenceLib.TIP_HEAT)
	var factor := FenceLib.BAD_RATE_FACTOR if _visit_outcome == FenceLib.Outcome.BAD_RATE else 1.0
	var paid := FenceLib.quote(good_id, n, day, sold_recent(good_id, day), FenceLib.cut_for(spot, rep), factor)
	Game.remove_good(good_id, n)
	Game.add_money(paid)
	_record_sold(good_id, day, n)
	st["sold_today"] = int(st["sold_today"]) + n
	if not _visit_bonus:
		_visit_bonus = true
		st["rel"] = minf(FenceLib.RELIABILITY_MAX, float(st["rel"]) + FenceLib.RELIABILITY_STEP)
	res["ok"] = true
	res["n"] = n
	res["paid"] = paid
	Game.tutorial_hint("fence")
	res["outcome"] = _visit_outcome
	# Aufpasser: Verkauf trotzdem kostet Heat und brennt den Spot an.
	if lookout_present(spot_id):
		Game.add_crime(FenceLib.WATCH_HEAT)
		st["burned_until"] = day + FenceLib.BURN_DAYS
		res["watched"] = true
		_hide_lookout()
	return res


## Tägliche Bergung am Schrottplatz (gratis, aber heiße Ware).
func salvage(spot_id: String) -> int:
	var spot := FenceLib.by_id(spot_id)
	if spot.is_empty() or not bool(spot.get("salvage", false)):
		return 0
	if _salvage_day == _day():
		Game.show_hint("Schrottplatz: heute schon alles Verwertbare geborgen.", 2.2)
		return 0
	var got := 0
	for id in GoodsLib.SALVAGE:
		got += Game.add_good(str(id), int(GoodsLib.SALVAGE[id]))
	_salvage_day = _day()
	return got


# ------------------------------------------------------------
# Menü
# ------------------------------------------------------------

func open_for(spot_id: String) -> void:
	if not _spots.has(spot_id):
		return
	_current = spot_id
	_visit_rolled = false
	_visit_outcome = FenceLib.Outcome.OK
	_visit_bonus = false
	_notice = ""
	Game.travel_menu_active = true
	_rebuild()
	_sync()


func close() -> void:
	_current = ""
	Game.travel_menu_active = false
	_sync()


func is_open() -> bool:
	return _current != "" and _menu != null and _menu.visible


func _rebuild() -> void:
	for ch in _list.get_children():
		_list.remove_child(ch)
		ch.queue_free()
	var spot := FenceLib.by_id(_current)
	if spot.is_empty():
		return
	var st := state(_current)
	var day := _day()
	var hour := _hour()
	var rep := _rep(spot)
	_label("%s — %s" % [str(spot["name"]), str(spot["kind"])], Color(0.95, 0.85, 0.5), 16)
	var carry_have := Game.goods_count()
	var carry_limit := Game.carry_limit()
	var carry := "Traglast %d/%d" % [carry_have, carry_limit]
	if carry_have > carry_limit:
		carry += " — übervoll, erst abgeben"
	_label("%s · Geld: € %d · %s" % [str(spot["district"]), Game.money, carry],
		Color(1.0, 0.6, 0.4) if carry_have >= carry_limit else Color(0.5, 0.95, 0.6), 13)
	if _notice != "":
		_label(_notice, Color(1.0, 0.8, 0.45), 13)
	if _burned(st):
		_label("Verbrannt — hier ist bis Tag %d nichts mehr zu holen." % int(st["burned_until"]),
			Color(1.0, 0.45, 0.35), 13)
		_button("Schließen [Esc]", close, false)
		return
	if FenceLib.is_closed(float(st["closed_until"]), day, hour):
		_label("Kontakt nicht da — kommt %s wieder." % FenceLib.clock_text(float(st["closed_until"])),
			Color(1.0, 0.45, 0.35), 13)
		_button("Schließen [Esc]", close, false)
		return
	var problem := FenceLib.access_problem(spot, rep)
	if problem != "":
		_label(problem, Color(1.0, 0.45, 0.35), 13)
		_button("Schließen [Esc]", close, false)
		return
	var cut := FenceLib.cut_for(spot, rep)
	var fid := str(spot.get("faction", ""))
	var who := "Kein Kiez-Ruf nötig" if fid == "" else "%s: %s" % [FactionLib.name_of(fid), FactionLib.tier_name(rep)]
	_label("Schnitt %d %% · Zuverlässigkeit %d %% · %s" % [int(round(cut * 100.0)),
		int(round(float(st["rel"]) * 100.0)), who], Color(0.6, 0.8, 0.95), 13)
	if FenceLib.watched(spot, hour):
		_label("Aufpasser vor der Tür (%s) — Verkauf kostet +25 Heat und brennt den Spot 2 Tage an."
			% FenceLib.watch_text(spot), Color(1.0, 0.6, 0.3), 13)
		if lookout_present(_current):
			_button("Aufpasser vertreiben (%d Ruf bei %s)" % [int(FenceLib.LOOKOUT_CHASE_REP),
				FactionLib.name_of(fid)], _on_chase, false)
	else:
		_label("Aufpasser: %s" % FenceLib.watch_text(spot), Color(0.6, 0.75, 0.85), 12)
	var factor := FenceLib.BAD_RATE_FACTOR if (_visit_rolled and _visit_outcome == FenceLib.Outcome.BAD_RATE) else 1.0
	var limit := int(spot.get("max_per_day", 0))
	var left := -1
	if limit > 0:
		left = limit - (int(st["sold_today"]) if int(st["sold_day"]) == day else 0)
		_label("Tageslimit: noch %d Stück" % left, Color(0.6, 0.75, 0.85), 12)
	for g in GoodsLib.GOODS:
		var id := str(g["id"])
		if not FenceLib.buys(spot, id):
			continue
		var have := int(Game.components.get(id, 0))
		var recent := sold_recent(id, day)
		var unit := FenceLib.payout(FenceLib.market_price(id, day, recent), cut, factor)
		_label("%s ×%d — Kurs heute: %d € · Sättigung −%d %% · %s" % [str(g["name"]), have, unit,
			int(round((1.0 - maxf(FenceLib.SATURATION_FLOOR, 1.0 - FenceLib.SATURATION_STEP * float(recent))) * 100.0)),
			GoodsLib.hot_name(id)], Color(0.9, 0.9, 0.85), 12)
		if have <= 0 or left == 0:
			continue
		var n := have if left < 0 else mini(have, left)
		_button("1× %s verkaufen — € %d" % [str(g["name"]), unit], _on_sell.bind(id, 1), false)
		if n > 1:
			_button("alles (%d×) verkaufen — € %d" % [n, FenceLib.quote(id, n, day, recent, cut, factor)],
				_on_sell.bind(id, n), false)
	# Phase 69: illegale Substanzen vom Untergrund-/Klan-Kontakt (Vorrat, [I] einwerfen).
	if FenceLib.sells_drugs(spot):
		var ix := get_tree().get_first_node_in_group("intox_system") as IntoxSystem
		if ix != null:
			_label("Substanzen vom Kontakt — Vorrat mit [I] einwerfen", Color(0.85, 0.7, 0.95), 12)
			for id in IntoxLib.illegal_ids():
				var have := ix.stock_count(id)
				_button("%s kaufen — € %d (Vorrat %d)" % [IntoxLib.name_of(id), IntoxLib.price_of(id), have],
					_on_buy_drug.bind(id), false)
				if have > 0:
					_button("%s einwerfen (Vorrat %d)" % [IntoxLib.name_of(id), have], _on_take_drug.bind(id), false)
	if bool(spot.get("salvage", false)):
		_button("Teile bergen (1× täglich) — %s" % GoodsLib.summary(GoodsLib.SALVAGE), _on_salvage,
			_salvage_day == day)
	_button("Schließen [Esc]", close, false)


func _label(text: String, color: Color, size: int) -> void:
	var lbl := Label.new()
	lbl.text = text
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.custom_minimum_size = Vector2(480, 0)
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)
	_list.add_child(lbl)


func _button(text: String, cb: Callable, disabled: bool) -> void:
	var btn := Button.new()
	btn.text = text
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.disabled = disabled
	btn.pressed.connect(cb)
	_list.add_child(btn)


## Phase 69: Substanz auf Vorrat kaufen (nur illegale, nur am Kontakt).
func _on_buy_drug(id: String) -> void:
	var ix := get_tree().get_first_node_in_group("intox_system") as IntoxSystem
	if ix == null or not IntoxLib.is_illegal(id):
		return
	var price := IntoxLib.price_of(id)
	if not Game.spend_money(price):
		_notice = "%s kostet € %d — zu wenig Geld." % [IntoxLib.name_of(id), price]
		_rebuild()
		return
	ix.add_stock(id, 1)
	_notice = "%s gekauft — liegt auf Vorrat ([I] einwerfen)." % IntoxLib.name_of(id)
	_rebuild()


func _on_take_drug(id: String) -> void:
	var ix := get_tree().get_first_node_in_group("intox_system") as IntoxSystem
	if ix != null:
		ix.take(id)
	_rebuild()


func _on_sell(good_id: String, n: int) -> void:
	var res := sell(_current, good_id, n)
	_notice = _result_text(res, good_id)
	_rebuild()


func _on_chase() -> void:
	chase_lookout(_current)
	_notice = "Aufpasser vertrieben — heute ist der Spot unbewacht."
	_rebuild()


func _on_salvage() -> void:
	var got := salvage(_current)
	if got > 0:
		_notice = "Geborgen: %d Stück." % got
	else:
		_notice = "Nichts geborgen — Traglast voll oder heute schon erledigt."
	_rebuild()


func _result_text(res: Dictionary, good_id: String) -> String:
	if not bool(res["ok"]):
		if int(res["outcome"]) == FenceLib.Outcome.ABSENT:
			return "Kontakt nicht da — Spot für 6 Stunden zu."
		return "Nichts verkauft: %s." % str(res["why"])
	var txt := "Verkauft: %d× %s für € %d." % [int(res["n"]), GoodsLib.name_of(good_id), int(res["paid"])]
	if int(res["outcome"]) == FenceLib.Outcome.BAD_RATE:
		txt += " Schlechter Kurs (70 %)."
	elif int(res["outcome"]) == FenceLib.Outcome.TIP:
		txt += " Polizei-Tipp — +20 Heat!"
	if bool(res["watched"]):
		txt += " Aufpasser hat dich gesehen — +25 Heat, Spot 2 Tage verbrannt."
	return txt


# ------------------------------------------------------------
# Persistenz (Game-Block „phase72")
# ------------------------------------------------------------

func get_save_data() -> Dictionary:
	var spots := {}
	for id in _state:
		spots[id] = (_state[id] as Dictionary).duplicate()
	return {"sold": _sold.duplicate(true), "spots": spots, "salvage_day": _salvage_day}


## Leerer Block (alter Spielstand) → nichts überschreiben.
func load_save_data(d: Dictionary) -> void:
	if d.is_empty():
		return
	var sold: Variant = d.get("sold", {})
	if sold is Dictionary:
		_sold.clear()
		var src_sold: Dictionary = sold
		for id in src_sold.keys():
			var arr: Variant = src_sold[id]
			if not (arr is Array):
				continue
			var out: Array = []
			for e in (arr as Array):
				if e is Array and (e as Array).size() >= 2:
					out.append([int(e[0]), int(e[1])])
			_sold[str(id)] = out
	var spots: Variant = d.get("spots", {})
	if spots is Dictionary:
		var src_spots: Dictionary = spots
		for id in src_spots.keys():
			if not _state.has(str(id)):
				continue
			var src: Variant = src_spots[id]
			if not (src is Dictionary):
				continue
			var s: Dictionary = src
			var st: Dictionary = _state[str(id)]
			st["rel"] = clampf(float(s.get("rel", st["rel"])), 0.0, FenceLib.RELIABILITY_MAX)
			st["visit_day"] = int(s.get("visit_day", -1))
			st["visit_index"] = int(s.get("visit_index", 0))
			st["closed_until"] = float(s.get("closed_until", 0.0))
			st["burned_until"] = int(s.get("burned_until", -1))
			st["sold_day"] = int(s.get("sold_day", -1))
			st["sold_today"] = int(s.get("sold_today", 0))
			st["chased_day"] = int(s.get("chased_day", -1))
	_salvage_day = int(d.get("salvage_day", -1))
