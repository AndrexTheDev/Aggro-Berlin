class_name GangSystem
extends Node3D
## ============================================================
## GangSystem — Bis zu 3 Gangmitglieder rekrutieren (Phase 10)
## ------------------------------------------------------------
## GTA-San-Andreas-Feature, Berlin-Style: Zivilisten mit [G]
## rekrutieren → sie folgen dem Spieler in Formation und kämpfen
## gegen Polizei (bei Wanted) und vom Spieler markierte Feinde.
## Muster adaptiert von gamespice npc-ai (MIT, Squad-Taktik:
## gemeinsames Ziel, Angriffs-Ring) — eigener, getesteter Code.
## ------------------------------------------------------------
## PERFORMANCE: max 3 Mitglieder (eigener Besitz, aus NpcPool/
## POI-Pool übernommen). Ziel-Scan 2 Hz über die NPC-Gruppe.
## Ferne Mitglieder (> 80 m, z. B. nach Schnellreise) teleporten
## hinter den Spieler statt quer durch die Stadt zu laufen.
## ============================================================

const MAX_MEMBERS := 3
const RECRUIT_RANGE := 22.0

var _members: Array[NpcAI] = []
var _player: PlayerController = null
var _ray: PhysicsRayQueryParameters3D
var _timer: float = 0.0
# Phase 16: Crew fährt im Fahrzeug des Spielers mit.
var _crew_vehicle: Node3D = null
const CREW_SEATS := [Vector3(0.55, 0.5, 0.3), Vector3(-0.55, 0.5, 0.3), Vector3(0.0, 0.5, 1.1)]


func _ready() -> void:
	add_to_group("gang_system")
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	_ray = PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.ZERO, 8)
	_ray.collide_with_areas = false


func _unhandled_input(event: InputEvent) -> void:
	if not Gamepad.joypad_action_just_pressed(event, &"gang_recruit"):
		return
	if Game.input_blocked():
		return
	var npc := _aimed_npc()
	if npc == null:
		Game.show_hint("Niemand im Fadenkreuz — Zivilisten anvisieren [G]", 1.2)
		return
	if npc.is_gang:
		dismiss(npc)
	else:
		recruit(npc)
	get_viewport().set_input_as_handled()


func _aimed_npc() -> NpcAI:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as PlayerController
	if _player == null:
		return null
	var cam := _player.get_camera()
	if cam == null:
		return null
	var from := cam.global_position
	var to := from + (-cam.global_transform.basis.z) * RECRUIT_RANGE
	_ray.from = from
	_ray.to = to
	_ray.exclude = [_player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(_ray)
	if hit.is_empty():
		return null
	var col: Object = hit.get("collider")
	if col is NpcAI:
		return col as NpcAI
	return null


## Rekrutieren: Besitz übernehmen, aus dem alten Pool lösen, Formation.
func recruit(npc: NpcAI) -> void:
	if npc.is_police:
		Game.show_hint("Bullen rekrutieren? Nein. — nur Zivilisten [G]", 1.5)
		return
	if npc.is_dead():
		return
	if _members.size() >= MAX_MEMBERS:
		Game.show_hint("Gang ist voll (3/3) — erst jemanden entlassen [G]", 1.5)
		return
	var parent := npc.get_parent()
	var gpos := npc.global_position
	if parent is NpcPool:
		(parent as NpcPool).release(npc)
	elif parent is POIManager:
		(parent as POIManager).release_life(npc)
	if parent != null:
		parent.remove_child(npc)
	add_child(npc)
	npc.global_position = gpos
	npc.process_mode = Node.PROCESS_MODE_INHERIT
	npc.visible = true
	npc.is_gang = true
	npc.state = NpcAI.State.FOLLOW
	npc.gang_target = null
	_members.append(npc)
	_reindex()
	Game.show_hint("Rekrutiert! Gang %d/%d — er folgt dir und kämpft mit." % [_members.size(), MAX_MEMBERS], 2.0)


## Entlassen: Mitglied entfernt die Node (max 3, selten → queue_free ok).
func dismiss(npc: NpcAI) -> void:
	npc.is_gang = false
	npc.gang_target = null
	_members.erase(npc)
	if is_instance_valid(npc):
		npc.queue_free()
	_reindex()
	Game.show_hint("Entlassen. Gang %d/%d" % [_members.size(), MAX_MEMBERS], 1.5)


func _reindex() -> void:
	for i in _members.size():
		_members[i].gang_offset_x = (float(i) - 1.0) * 1.6


func _process(delta: float) -> void:
	_update_crew_vehicle()
	_timer += delta
	if _timer >= 0.5:
		_timer = 0.0
		_update_targets()
		_check_deaths()
		_teleport_far()
		_hover_hint()


# ------------------------------------------------------------
# Phase 16: Crew im Fahrzeug — Mitglieder fahren mit, steigen mit aus.
# ------------------------------------------------------------

## Findet das Fahrzeug, in dem der Spieler gerade sitzt (falls vorhanden).
func _find_player_vehicle() -> Node3D:
	for v in get_tree().get_nodes_in_group("vehicle"):
		var n := v as Node3D
		if n != null and n.has_method("is_driven") and n.call("is_driven"):
			return n
	return null


## Ein-/Ausstieg der Crew synchron zum Spieler. Position wird jeden Frame
## gekoppelt (billig, max 3), damit die Mitglieder sichtbar mitfahren.
func _update_crew_vehicle() -> void:
	var veh := _find_player_vehicle()
	if veh != null and _crew_vehicle == null:
		_board_crew(veh)
	elif veh == null and _crew_vehicle != null:
		_alight_crew()
	elif veh != null and _crew_vehicle != null:
		# Position der sitzenden Mitglieder an die Sitze koppeln.
		for i in _members.size():
			var m := _members[i]
			if is_instance_valid(m) and m.in_vehicle:
				var seat: Vector3 = CREW_SEATS[i % CREW_SEATS.size()]
				m.global_position = _crew_vehicle.global_transform * seat
				m.rotation.y = _crew_vehicle.rotation.y


func _board_crew(veh: Node3D) -> void:
	_crew_vehicle = veh
	for i in _members.size():
		var m := _members[i]
		if is_instance_valid(m) and not m.is_dead():
			m.in_vehicle = true
			m.process_mode = Node.PROCESS_MODE_DISABLED
			var seat: Vector3 = CREW_SEATS[i % CREW_SEATS.size()]
			m.global_position = veh.global_transform * seat
	if _members.size() > 0:
		Game.show_hint("Crew steigt mit ein (%d im Wagen)." % _members.size(), 2.0)


func _alight_crew() -> void:
	var veh := _crew_vehicle
	_crew_vehicle = null
	for i in _members.size():
		var m := _members[i]
		if is_instance_valid(m):
			m.in_vehicle = false
			m.process_mode = Node.PROCESS_MODE_INHERIT
			m.visible = true
			# Seitlich aussteigen (nicht in eine Wand), dann folgen.
			var side := 1.0 if i % 2 == 0 else -1.0
			var off := veh.global_transform.basis.x * (2.4 * side) + Vector3.UP * 0.5
			m.global_position = veh.global_position + off
			m.velocity = Vector3.ZERO
			m.state = NpcAI.State.FOLLOW
	if _members.size() > 0:
		Game.show_hint("Crew steigt aus und folgt dir.", 1.5)


## Test-/Status-Getter: sitzen Mitglieder im Fahrzeug?
func get_crew_in_vehicle() -> int:
	var n := 0
	for m in _members:
		if is_instance_valid(m) and m.in_vehicle:
			n += 1
	return n


## Gemeinsames Gang-Ziel: Polizei bei Wanted, sonst letzter Spieler-Feind.
func _update_targets() -> void:
	var enemy: Node3D = null
	if Game.wanted_level >= 1 and _player != null:
		var best_d := 50.0
		for n in get_tree().get_nodes_in_group("npc"):
			var npc := n as NpcAI
			if npc != null and npc.is_police and not npc.is_gang and not npc.is_dead():
				var d := npc.global_position.distance_to(_player.global_position)
				if d < best_d:
					best_d = d
					enemy = npc
	if enemy == null:
		enemy = Game.get_recent_enemy()
	for m in _members:
		if is_instance_valid(m):
			m.gang_target = enemy


func _check_deaths() -> void:
	for i in range(_members.size() - 1, -1, -1):
		var m := _members[i]
		if not is_instance_valid(m) or m.is_dead():
			_members.remove_at(i)
			Game.show_hint("Gangmitglied down! Gang %d/%d" % [_members.size(), MAX_MEMBERS], 2.0)
	_reindex()


## Nach Schnellreise/Bahnfahrt: ferne Mitglieder hinter den Spieler holen.
func _teleport_far() -> void:
	if _player == null:
		return
	for m in _members:
		if is_instance_valid(m) and not m.in_vehicle and m.global_position.distance_to(_player.global_position) > 80.0:
			var off := Basis(Vector3.UP, _player.rotation.y) * Vector3(m.gang_offset_x, 0.1, 2.6)
			m.global_position = _player.global_position + off
			m.velocity = Vector3.ZERO


func _hover_hint() -> void:
	if Game.input_blocked():
		return
	var npc := _aimed_npc()
	if npc == null:
		return
	if npc.is_gang:
		Game.show_hint("[G] Entlassen", 0.15)
	elif not npc.is_police and _members.size() < MAX_MEMBERS:
		Game.show_hint("[G] Rekrutieren (Gang %d/%d)" % [_members.size(), MAX_MEMBERS], 0.15)


func get_member_count() -> int:
	return _members.size()


func get_members() -> Array[NpcAI]:
	return _members
