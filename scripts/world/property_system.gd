class_name PropertySystem
extends Node
## ============================================================
## PropertySystem — Kauf, Besitz, Wochenrate, Safehouse (Phase 15)
## ------------------------------------------------------------
## Muster aus gamespice/economy (MIT, schon P9/P10): der Verkäufer
## verkauft nur eine ID, das System gewährt die Sache. Der Makler
## am Schild ruft buy(id) — Besitz, Einkommen und Spawn liegen hier.
## ------------------------------------------------------------
## Zeit kommt aus DayNight (P10): eine Spielwoche = 168 Spielstunden.
## Ausgezahlt wird beim Überschreiten einer Wochengrenze, nicht pro
## Frame — ein Timer-Vergleich, kein Prozess-Tick pro Objekt.
## ------------------------------------------------------------
## PERFORMANCE: 1 Node, 1 Prüfung pro Sekunde. Keine Schild-Nodes:
## die POI-Kette (P9) stellt Schild und Interaktion schon bereit.
## ============================================================

signal property_bought(id: String, price: int)
signal property_sold(id: String, refund: int)
signal payout(amount: int, weeks: int)
signal upkeep_warning(id: String)

const CHECK_INTERVAL := 1.0
const HOURS_PER_DAY := 24.0

## id -> {hours_bought, hours_service, weeks_paid}
var owned: Dictionary = {}
var safehouse_id: String = ""
var total_income: int = 0
## Phase 25: Safehouse-Upgrades — id -> Array[String] (garage/armory/medstation).
var upgrades: Dictionary = {}
var _benefit_timer: float = 0.0
var _garage_car: SandboxVehicle = null
## Phase 26: Möblierter Safehouse-Innenraum (Bett + Waffenschrank).
var _interior: SafehouseInterior = null
var _timer: float = 0.0
var _day_night: Node = null
## Phase 22: Hangar-Kauf stellt persönliche Fluggeräte direkt vor das
## Tor (GTA-Online-Hangar-Rezept). Verkauf entfernt sie wieder.
var _personal_heli: SandboxHeli = null
var _personal_plane: SandboxPlane = null


func _ready() -> void:
	add_to_group("property_system")
	_day_night = get_tree().get_first_node_in_group("day_night")


func _process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = CHECK_INTERVAL
	_tick()


func _now_hours() -> float:
	if _day_night == null:
		_day_night = get_tree().get_first_node_in_group("day_night")
	if _day_night != null and _day_night.has_method("get_total_hours"):
		return float(_day_night.call("get_total_hours"))
	return 0.0


## Wochenauszahlung + Verfallswarnung. Läuft einmal pro Sekunde.
func _tick() -> void:
	_tick_benefits()
	if owned.is_empty():
		return
	var now := _now_hours()
	var sum := 0
	var weeks_total := 0
	for id in owned.keys():
		var rec: Dictionary = owned[id]
		var elapsed := now - float(rec["hours_bought"])
		var due := PropertyLib.weeks_elapsed(elapsed)
		var paid := int(rec["weeks_paid"])
		if due > paid:
			var weeks := due - paid
			var days := (now - float(rec["hours_service"])) / HOURS_PER_DAY
			sum += PropertyLib.weekly_payout(str(id), days) * weeks
			weeks_total += weeks
			rec["weeks_paid"] = due
			owned[id] = rec
			if PropertyLib.upkeep_factor(days) < 0.8:
				upkeep_warning.emit(str(id))
	if sum > 0:
		total_income += sum
		Game.add_money(sum)
		payout.emit(sum, weeks_total)
		Game.show_hint("Mieteinnahmen: € %d (%d Woche(n))" % [sum, weeks_total], 3.0)


# ------------------------------------------------------------
# Kauf / Verkauf / Instandhaltung
# ------------------------------------------------------------

func is_owned(id: String) -> bool:
	return owned.has(id)


func buy(id: String) -> bool:
	var p := PropertyLib.by_id(id)
	if p.is_empty():
		return false
	if is_owned(id):
		Game.show_hint("Gehört dir schon", 1.6)
		return false
	var price := int(p["price"])
	if not Game.spend_money(price):
		Game.show_hint("Zu wenig Geld — € %d nötig" % price, 2.2)
		return false
	var now := _now_hours()
	owned[id] = {"hours_bought": now, "hours_service": now, "weeks_paid": 0}
	# Erstes gekauftes Objekt wird automatisch zum Spawn-Punkt.
	if safehouse_id == "":
		safehouse_id = id
	property_bought.emit(id, price)
	Game.show_hint("%s gekauft — € %d/Woche, Break-even %.1f Wochen" % [
		str(p["name"]), PropertyLib.weekly_payout(id, 0.0), PropertyLib.break_even_weeks(id)], 4.0)
	# Phase 22: Hangar → persönliche Fluggeräte sofort aufstellen.
	if int(p["kind"]) == PropertyLib.Kind.HANGAR:
		_spawn_personal_aircraft()
	# Phase 26: Erstes Objekt = Safehouse → Innenraum möblieren.
	_refresh_interior()
	return true


func sell(id: String) -> bool:
	if not is_owned(id):
		return false
	var refund := PropertyLib.resale_value(id)
	owned.erase(id)
	upgrades.erase(id)   # Phase 25: Upgrades verfallen mit dem Objekt.
	Game.add_money(refund)
	# Phase 22: Hangar verkauft → persönliche Fluggeräte weg.
	var p := PropertyLib.by_id(id)
	if not p.is_empty() and int(p["kind"]) == PropertyLib.Kind.HANGAR:
		_remove_personal_aircraft()
	if safehouse_id == id:
		safehouse_id = ""
		if not owned.is_empty():
			safehouse_id = str(owned.keys()[0])
	_refresh_garage_car()   # Phase 25: Garage-Wagen folgt dem Safehouse.
	_refresh_interior()     # Phase 26: Möbel folgen dem Safehouse.
	property_sold.emit(id, refund)
	Game.show_hint("Verkauft — € %d zurück (60 %%)" % refund, 2.4)
	return true


func service(id: String) -> bool:
	if not is_owned(id):
		return false
	if not Game.spend_money(PropertyLib.SERVICE_COST):
		Game.show_hint("Instandhaltung kostet € %d" % PropertyLib.SERVICE_COST, 2.0)
		return false
	var rec: Dictionary = owned[id]
	rec["hours_service"] = _now_hours()
	owned[id] = rec
	Game.show_hint("Instandhaltung erledigt — volle Rate", 2.0)
	return true


func set_safehouse(id: String) -> bool:
	if not is_owned(id):
		return false
	safehouse_id = id
	var p := PropertyLib.by_id(id)
	Game.show_hint("Safehouse: %s" % str(p.get("name", id)), 2.2)
	# Phase 25: Garage-Wagen zieht zum neuen Safehouse (wenn Upgrade da).
	_refresh_garage_car()
	# Phase 26: Innenraum-Möbel ziehen mit.
	_refresh_interior()
	return true


# ------------------------------------------------------------
# Phase 25: Safehouse-Upgrades (Garage / Waffenkammer / Sanitätsstation)
# ------------------------------------------------------------

## Upgrade kaufen (GTA-Online-Mansion-Rezept: Garage/Armory als Extra).
func buy_upgrade(id: String, kind: String) -> bool:
	if not is_owned(id):
		return false
	var price := SafehouseLib.upgrade_price(kind)
	if price <= 0:
		return false
	if has_upgrade(id, kind):
		Game.show_hint("%s: schon installiert" % SafehouseLib.upgrade_name(kind), 1.6)
		return false
	if not Game.spend_money(price):
		Game.show_hint("Zu wenig Geld — € %d nötig" % price, 2.2)
		return false
	var list: Array = upgrades.get(id, [])
	list.append(kind)
	upgrades[id] = list
	Game.show_hint("%s installiert — € %d" % [SafehouseLib.upgrade_name(kind), price], 2.5)
	if kind == "garage":
		_refresh_garage_car()
	if kind == DecorLib.ID:
		# Phase 28: Innenraum neu möblieren + Deko hinzufügen.
		if _interior != null and is_instance_valid(_interior):
			_interior.queue_free()
		_interior = null
		_refresh_interior()
	return true


func has_upgrade(id: String, kind: String) -> bool:
	return SafehouseLib.has_upgrade(upgrades.get(id, []), kind)


func get_upgrades(id: String) -> Array:
	return upgrades.get(id, [])


## Garage: Personal-Wagen am Safehouse (nur 1 Wagen — am aktiven Safehouse).
func _refresh_garage_car() -> void:
	var want := safehouse_id != "" and has_upgrade(safehouse_id, "garage")
	if not want:
		if _garage_car != null and is_instance_valid(_garage_car):
			_garage_car.queue_free()
		_garage_car = null
		return
	var p := PropertyLib.by_id(safehouse_id)
	if p.is_empty():
		return
	var pos: Vector3 = p["pos"] + SafehouseLib.GARAGE_OFFSET
	if _garage_car != null and is_instance_valid(_garage_car):
		_garage_car.global_position = pos
		_garage_car.linear_velocity = Vector3.ZERO
		return
	_garage_car = SandboxVehicle.new()
	_garage_car.vehicle_id = "personal"
	_garage_car.name = "SafehouseGarage"
	var host := get_tree().current_scene
	if host == null:
		host = get_parent()
	if host == null:
		return
	host.add_child(_garage_car)
	_garage_car.global_position = pos
	if Game.vehicle_upgrades.has("personal"):
		_garage_car.apply_upgrade_data(Game.vehicle_upgrades["personal"])


func get_garage_car() -> SandboxVehicle:
	return _garage_car


## Phase 26: Safehouse-Innenraum — Besitz + aktives Safehouse möbliert
## den bestehenden POI-Raum (Bett + Waffenschrank, GTA-Rezept).
func _refresh_interior() -> void:
	var want := safehouse_id != "" and is_owned(safehouse_id)
	if not want:
		if _interior != null and is_instance_valid(_interior):
			_interior.queue_free()
		_interior = null
		return
	if _interior != null and is_instance_valid(_interior) and _interior.property_id == safehouse_id:
		return
	if _interior != null and is_instance_valid(_interior):
		_interior.queue_free()
	# Geometrie kommt aus BerlinPOI (hat "size"), PropertyLib hat nur Kaufdaten.
	var p := BerlinPOI.by_id(safehouse_id)
	if p.is_empty():
		p = PropertyLib.by_id(safehouse_id)
	if p.is_empty():
		return
	var host := get_tree().current_scene
	if host == null:
		host = get_parent()
	if host == null:
		return
	_interior = SafehouseInterior.new()
	host.add_child(_interior)
	_interior.setup(p)
	# Phase 28: Deko-Paket anwenden (wenn gekauft).
	if has_upgrade(safehouse_id, DecorLib.ID):
		_interior.add_decor()


func get_interior() -> SafehouseInterior:
	return _interior


## Benefits am Safehouse: Sanitätsstation heilt, Waffenkammer lädt nach
## (Cooldown 30 s, Nähe 8 m). Läuft im 1-s-Tick — kein Per-Frame-Scan.
func _tick_benefits() -> void:
	_benefit_timer = maxf(0.0, _benefit_timer - CHECK_INTERVAL)
	if safehouse_id == "" or _benefit_timer > 0.0:
		return
	if not has_upgrade(safehouse_id, "medstation") and not has_upgrade(safehouse_id, "armory"):
		return
	var player := get_tree().get_first_node_in_group("player") as PlayerController
	if player == null:
		return
	var sp := get_safehouse_position()
	if not SafehouseLib.in_range(player.global_position.distance_to(sp)):
		return
	var did := false
	if has_upgrade(safehouse_id, "medstation") and player.health < 100.0:
		player.health = 100.0
		# Phase 68: Sanitätsstation versorgt auch Verletzungen.
		var body := player.get_body_system()
		if body != null and not body.injuries.is_empty():
			body.heal_all()
		did = true
	if has_upgrade(safehouse_id, "armory"):
		var ws := player.get_weapon_system()
		if ws != null and ws.weapon != null and not ws.weapon.is_manipulator:
			if ws.weapon.current_ammo < ws.weapon.get_magazine_size():
				ws.weapon.reload()
				did = true
	if did:
		_benefit_timer = SafehouseLib.HEAL_COOLDOWN
		Game.show_hint("Safehouse: versorgt (Sanitätsstation/Waffenkammer)", 2.0)


func get_safehouse_position() -> Vector3:
	var p := PropertyLib.by_id(safehouse_id)
	if p.is_empty():
		return Vector3.ZERO
	return p["pos"] + Vector3(0, 1.0, 6.0)


func days_since_service(id: String) -> float:
	if not is_owned(id):
		return 0.0
	var rec: Dictionary = owned[id]
	return (_now_hours() - float(rec["hours_service"])) / HOURS_PER_DAY


func get_weekly_total() -> int:
	var sum := 0
	for id in owned.keys():
		sum += PropertyLib.weekly_payout(str(id), days_since_service(str(id)))
	return sum


func get_owned_ids() -> Array:
	return owned.keys()


func get_save_data() -> Dictionary:
	return {
		"owned": owned.duplicate(true),
		"safehouse": safehouse_id,
		"income": total_income,
		"upgrades": upgrades.duplicate(true),
	}


func load_save_data(d: Dictionary) -> void:
	owned = {}
	var raw: Dictionary = d.get("owned", {})
	for id in raw.keys():
		if PropertyLib.by_id(str(id)).is_empty():
			continue      # unbekannte ID aus altem Spielstand ignorieren
		var rec: Dictionary = raw[id]
		owned[str(id)] = {
			"hours_bought": float(rec.get("hours_bought", 0.0)),
			"hours_service": float(rec.get("hours_service", 0.0)),
			"weeks_paid": int(rec.get("weeks_paid", 0)),
		}
	safehouse_id = str(d.get("safehouse", ""))
	if safehouse_id != "" and not is_owned(safehouse_id):
		safehouse_id = ""
	total_income = int(d.get("income", 0))
	# Phase 25: Upgrades laden (nur für besessene Objekte, bekannte Arten).
	upgrades = {}
	var raw_up: Dictionary = d.get("upgrades", {})
	for id in raw_up.keys():
		if not is_owned(str(id)):
			continue
		var list: Array = []
		for kind in raw_up[id]:
			if SafehouseLib.upgrade_price(str(kind)) > 0 and not list.has(str(kind)):
				list.append(str(kind))
		if not list.is_empty():
			upgrades[str(id)] = list
	call_deferred("_refresh_garage_car")
	call_deferred("_refresh_interior")   # Phase 26: Möbel aus dem Spielstand.
	# Phase 22: Hangar-Besitz aus dem Spielstand → Fluggeräte wieder da.
	for id in owned.keys():
		var p := PropertyLib.by_id(str(id))
		if not p.is_empty() and int(p["kind"]) == PropertyLib.Kind.HANGAR:
			call_deferred("_spawn_personal_aircraft")
			break


# ------------------------------------------------------------
# Phase 22: Persönliche Fluggeräte am Hangar (Kauf = Spawn)
# ------------------------------------------------------------

## Heli vor dem Tor, Flieger nördlich — beide außerhalb der Startbahn-
## und Helipad-Zonen des Airfields (Bahn z 689–711, Pad bei −380/752).
func _spawn_personal_aircraft() -> void:
	var host := get_tree().current_scene
	if host == null:
		host = get_parent()
	if host == null:
		return
	if _personal_heli == null or not is_instance_valid(_personal_heli):
		_personal_heli = SandboxHeli.new()
		_personal_heli.heli_id = "personal_heli"
		host.add_child(_personal_heli)
		_personal_heli.global_position = Vector3(-380, 1.25, 620)
		_personal_heli.rotation.y = -PI * 0.5
	if _personal_plane == null or not is_instance_valid(_personal_plane):
		_personal_plane = SandboxPlane.new()
		_personal_plane.plane_id = "personal_plane"
		host.add_child(_personal_plane)
		_personal_plane.global_position = Vector3(-420, 1.45, 645)
		_personal_plane.rotation.y = -PI * 0.5
	Game.show_hint("Hangar 3: dein Heli + Flieger stehen bereit!", 3.5)


func _remove_personal_aircraft() -> void:
	if _personal_heli != null and is_instance_valid(_personal_heli):
		_personal_heli.queue_free()
	_personal_heli = null
	if _personal_plane != null and is_instance_valid(_personal_plane):
		_personal_plane.queue_free()
	_personal_plane = null


func get_personal_heli() -> SandboxHeli:
	return _personal_heli


func get_personal_plane() -> SandboxPlane:
	return _personal_plane


func has_personal_aircraft() -> bool:
	return (_personal_heli != null and is_instance_valid(_personal_heli)) \
		and (_personal_plane != null and is_instance_valid(_personal_plane))
