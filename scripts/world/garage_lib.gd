class_name GarageLib
extends RefCounted
## ============================================================
## GarageLib — EINE Garage-Rechnung (Phase 18)
## ------------------------------------------------------------
## Reine Statik: Slot-Limit, Fahrzeug-Snapshot (Typ + ID + Upgrades),
## Spawn-Position. Muster: gamespice-platform/vehicle (MIT, Spawner /
## „Sitze als Daten"). Die FiveM-Garagen (bGarage/fivem-parking) sind
## NICHT frei (Non-Commercial / keine Lizenz) — nur die generische
## Idee „snapshot → stored → retrieve" wurde unabhängig implementiert.
## ============================================================

const MAX_SLOTS := 6
const STORE_RADIUS := 14.0      # so nah muss ein parkendes Fahrzeug am Spieler sein
const SPAWN_DIST := 6.0         # Herausholen: Spawn vor dem Spieler


## Fahrzeug-Typ für den Snapshot (Auto/Bike/Heli/Flugzeug einlagerbar).
static func type_of(vehicle: Node) -> String:
	if vehicle is SandboxVehicle:
		return "car"
	if vehicle is SandboxBike:
		return "bike"
	if vehicle is SandboxHeli:
		return "heli"
	if vehicle is SandboxPlane:
		return "plane"
	return ""


static func is_storable(vehicle: Node) -> bool:
	return type_of(vehicle) != ""


## Snapshot: Typ + ID + Zustand (Upgrades/Lack bei Autos, Save-Daten bei
## Heli/Flugzeug). Keine Node-Referenz.
static func snapshot(vehicle: Node) -> Dictionary:
	var t := type_of(vehicle)
	if t == "":
		return {}
	var id_field := "vehicle_id"
	if t == "heli":
		id_field = "heli_id"
	elif t == "plane":
		id_field = "plane_id"
	var d := {"type": t, "id": str(vehicle.get(id_field))}
	if t == "car" and vehicle.has_method("get_upgrade_data"):
		d["upgrades"] = vehicle.call("get_upgrade_data")
	if (t == "heli" or t == "plane") and vehicle.has_method("get_save_data"):
		d["state"] = vehicle.call("get_save_data")
	return d


## Spawn-Position vor dem Spieler (auf dem Boden).
static func spawn_position(player_pos: Vector3, player_basis: Basis) -> Vector3:
	var fwd := -player_basis.z
	fwd.y = 0.0
	if fwd.length() < 0.01:
		fwd = Vector3.FORWARD
	return player_pos + fwd.normalized() * SPAWN_DIST + Vector3(0, 0.8, 0)


## Anzeige-Name eines Slots für das Menü.
static func slot_label(snap: Dictionary) -> String:
	var t := str(snap.get("type", ""))
	var id := str(snap.get("id", ""))
	var tn := "Fahrzeug"
	match t:
		"car": tn = "Auto"
		"bike": tn = "Motorrad"
		"heli": tn = "Hubschrauber"
		"plane": tn = "Flugzeug"
	if id == "":
		return tn
	return "%s · %s" % [tn, id]
