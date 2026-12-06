class_name BoatService
extends Node
## ============================================================
## BoatService — Reederei: Boot mieten, Charterbescheinigung,
## Lieferung und Personal-Boot (Phase 13)
## ------------------------------------------------------------
## Berliner Vorlage: Stern und Kreisschifffahrt (Hafen Treptow,
## Puschkinallee) und Dampferanlegestelle Friedrichshagen.
## Regeln aus der Recherche: bis 15 PS ohne Schein, darüber nur mit
## Charterbescheinigung des Vermieters (gilt für Boot + Revier).
## ------------------------------------------------------------
## PERFORMANCE: verwaltet EIN Personal-Boot (kein Pool nötig) und
## tickt nur, solange eine Lieferung läuft.
## ============================================================

const RENT_PRICE := 250
const CHARTER_PRICE := 400
const DELIVERY_PRICE := 150
const FAST_PS := 40
## Boot wird so weit vor den Spieler gesetzt — aber immer ins Wasser.
const DELIVERY_SEARCH := 120.0

var personal_boat: SandboxBoat = null
var _deliver_timer: float = 0.0


func _ready() -> void:
	add_to_group("boat_service")


func _process(delta: float) -> void:
	if _deliver_timer > 0.0:
		_deliver_timer = maxf(0.0, _deliver_timer - delta)


## Boot mieten: 15 PS, ohne Schein erlaubt.
func rent_boat(at: Vector3, fast: bool = false, armed: bool = false) -> SandboxBoat:
	# Phase 22: Bewaffnete Variante braucht immer den Charter (40 PS).
	if (fast or armed) and not Game.charter_license:
		Game.show_hint("Schnellboot braucht die Charterbescheinigung (€ %d)" % CHARTER_PRICE, 3.0)
		return null
	var price := BoatGunLib.ARMED_RENT_PRICE if armed else RENT_PRICE + (200 if fast else 0)
	if Game.money < price:
		Game.show_hint("Zu wenig Geld — Boot kostet € %d" % price, 2.5)
		return null
	Game.money -= price
	if personal_boat != null and is_instance_valid(personal_boat):
		personal_boat.queue_free()
	var b := SandboxBoat.new()
	b.boat_id = "personal_boat"
	b.motor_ps = FAST_PS if (fast or armed) else 15
	b.armed = armed
	if armed:
		b.boat_name = "Spree-Wespe (bewaffnet)"
	else:
		b.boat_name = "Spree-Scholle" if not fast else "Müggel-Rakete"
	b.drive_mode = SandboxBoat.DriveMode.MOORED
	var spot := water_spot_near(at)
	b.position = spot
	get_tree().current_scene.add_child(b)
	personal_boat = b
	Game.show_hint("Boot gemietet (€ %d) — %d PS, liegt im Wasser" % [price, b.motor_ps], 3.0)
	return b


## Charterbescheinigung kaufen (darf dann >15 PS fahren).
func buy_charter() -> bool:
	if Game.charter_license:
		Game.show_hint("Charterbescheinigung hast du schon", 2.0)
		return false
	if Game.money < CHARTER_PRICE:
		Game.show_hint("Zu wenig Geld — Charter kostet € %d" % CHARTER_PRICE, 2.5)
		return false
	Game.money -= CHARTER_PRICE
	Game.charter_license = true
	Game.show_hint("Charterbescheinigung erteilt — über 15 PS erlaubt", 3.0)
	return true


## Boot zum Spieler liefern lassen (wie Kalle beim Auto).
func deliver_boat() -> bool:
	if personal_boat == null or not is_instance_valid(personal_boat):
		Game.show_hint("Kein Boot gemietet — erst am Anleger mieten", 2.5)
		return false
	if Game.money < DELIVERY_PRICE:
		Game.show_hint("Lieferung kostet € %d" % DELIVERY_PRICE, 2.5)
		return false
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p == null:
		return false
	Game.money -= DELIVERY_PRICE
	personal_boat.global_position = water_spot_near(p.global_position)
	personal_boat.linear_velocity = Vector3.ZERO
	personal_boat.angular_velocity = Vector3.ZERO
	_deliver_timer = 1.0
	Game.show_hint("Boot liegt bereit (€ %d)" % DELIVERY_PRICE, 2.5)
	return true


## Nächste Wasserstelle: erst den Punkt selbst, dann radial outward.
## Kein Wasser in Reichweite -> Meldung statt Boot auf dem Asphalt.
func water_spot_near(at: Vector3) -> Vector3:
	var xz := Vector2(at.x, at.z)
	if WaterLib.is_water(xz):
		return Vector3(at.x, WaterLib.LEVEL + 0.35, at.z)
	var best := Vector3.ZERO
	var best_d := 1e9
	for ring in range(1, 9):
		var r := DELIVERY_SEARCH * float(ring) / 8.0
		for k in 16:
			var a := float(k) / 16.0 * TAU
			var q := xz + Vector2(cos(a), sin(a)) * r
			if WaterLib.is_water(q):
				var d := xz.distance_to(q)
				if d < best_d:
					best_d = d
					best = Vector3(q.x, WaterLib.LEVEL + 0.35, q.y)
		if best_d < 1e8:
			return best
	# Kein Wasser weit und breit: neben den Spieler (schwimmt nicht,
	# aber besser als gar kein Boot).
	return at + Vector3(3.0, 0.6, 0.0)


func has_boat() -> bool:
	return personal_boat != null and is_instance_valid(personal_boat)


func get_save_data() -> Dictionary:
	if not has_boat():
		return {}
	return personal_boat.get_save_data()


func load_save_data(data: Dictionary) -> void:
	if data.is_empty():
		return
	if personal_boat == null or not is_instance_valid(personal_boat):
		var b := SandboxBoat.new()
		b.boat_id = "personal_boat"
		b.drive_mode = SandboxBoat.DriveMode.MOORED
		get_tree().current_scene.add_child(b)
		personal_boat = b
	personal_boat.apply_save_data(data)
