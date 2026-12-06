class_name ConfiscationService
extends Node3D
## ============================================================
## ConfiscationService — Waffen-Beschlagnahmung (Phase 29)
## ------------------------------------------------------------
## GTA V Story (GTA Zone/WikiGTA [6][7]): Busted konfisziert die
## Waffe in der Hand. Berlin: equippte Waffe → Asservatenkammer der
## nächsten Wache, €150 Lösegebühr. 1 Waffe gleichzeitig, persistiert.
## ------------------------------------------------------------
## PERFORMANCE: 1 Node + 1 Schalter-Spot NUR solange eine Waffe
## beschlagnahmt ist. Kein Prozess-Tick (Interaktion bei E).
## ============================================================

var _weapon_data: Dictionary = {}
var _spot: EvidenceSpot = null


func _ready() -> void:
	add_to_group("confiscation_service")


## Busted: aktive Waffe serialisieren + entwaffnen (von ArrestService).
func confiscate(player: PlayerController) -> void:
	if player == null:
		return
	var ws := player.get_weapon_system()
	if ws == null or ws.weapon == null:
		return
	_weapon_data = Game.serialize_weapon(ws.weapon)
	_weapon_data["ammo"] = 0   # GTA V: Munition bleibt konfisziert
	ws.unequip()
	_ensure_spot(player.global_position)
	Game.show_hint("Waffe beschlagnahmt! Asservatenkammer der Wache — €%d zum Auslösen." % ConfiscationLib.FEE, 4.0)


func _ensure_spot(near_pos: Vector3) -> void:
	if _spot != null and is_instance_valid(_spot):
		return
	_spot = EvidenceSpot.new()
	add_child(_spot)
	# Neben dem Revier-Eingang (nearest_station liefert Tür + 1 m Höhe
	# für den Respawn — der Schalter steht auf dem Boden).
	var door := ArrestLib.nearest_station(near_pos)
	_spot.global_position = Vector3(door.x + 3.0, 0.0, door.z)


## Am Schalter zahlen (€150) → Waffe zurück.
func pay_retrieve() -> void:
	if not has_weapon():
		Game.show_hint("Asservatenkammer: keine Waffe beschlagnahmt", 1.8)
		return
	if not Game.spend_money(ConfiscationLib.release_cost()):
		Game.show_hint("Asservatenkammer: €%d nötig" % ConfiscationLib.FEE, 2.0)
		return
	var p := get_tree().get_first_node_in_group("player") as PlayerController
	if p != null:
		var ws := p.get_weapon_system()
		if ws != null:
			ws.equip(Game.deserialize_weapon(_weapon_data))
	_clear()
	Game.show_hint("Waffe ausgelöst — €%d, wieder bewaffnet" % ConfiscationLib.FEE, 2.5)


func _clear() -> void:
	_weapon_data = {}
	if _spot != null and is_instance_valid(_spot):
		_spot.queue_free()
	_spot = null


func has_weapon() -> bool:
	return not _weapon_data.is_empty()


func get_weapon_data() -> Dictionary:
	return _weapon_data


func get_save_data() -> Dictionary:
	if not has_weapon():
		return {"active": false}
	return {"active": true, "weapon": _weapon_data}


func load_save_data(d: Dictionary) -> void:
	if not bool(d.get("active", false)):
		return
	_weapon_data = d.get("weapon", {})
	var p := get_tree().get_first_node_in_group("player") as PlayerController
	_ensure_spot(p.global_position if p != null else Vector3.ZERO)
