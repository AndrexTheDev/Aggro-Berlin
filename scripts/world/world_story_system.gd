class_name WorldStorySystem
extends Node3D
## WorldStorySystem — proximity-streamed, in-world story contacts (Phase 89).
## Three campaign contacts use existing Berlin POIs/landmarks. Contact actors
## are built only near the player and removed after leaving the area.

const SPAWN_DISTANCE := 180.0
const DESPAWN_DISTANCE := 220.0
const UPDATE_INTERVAL := 0.5
const CONTACT_DEFS := [
	{"id": "murat", "poi": "spaeti_kotti", "offset": Vector3(12.0, 0.1, 6.0), "model": "bento"},
	{"id": "ronny", "poi": "werkstatt_marzahn", "offset": Vector3(0.0, 0.1, 15.0), "model": "caetano"},
	{"id": "jenny", "poi": "", "offset": Vector3(8.0, 0.1, 8.0), "model": "fiona"},
]
const CHECKPOINT_CHARLIE := Vector3(-40.0, 0.0, 360.0)

var _contacts: Dictionary = {}
var _player: Node3D = null
var _timer: float = 0.0


func _ready() -> void:
	add_to_group("world_story_system")
	_player = get_tree().get_first_node_in_group("player") as Node3D


func _process(delta: float) -> void:
	if Game.cutscene_active:
		return
	_timer += delta
	if _timer < UPDATE_INTERVAL:
		return
	_timer = 0.0
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	if _player != null:
		_sync_contacts(_player.global_position)


## Public for deterministic headless tests and scripted world transitions.
func sync_contacts(player_position: Vector3) -> void:
	_sync_contacts(player_position)


func _sync_contacts(player_position: Vector3) -> void:
	if Game.cutscene_active:
		return
	for definition in CONTACT_DEFS:
		var id := str(definition["id"])
		var contact := _contacts.get(id) as WorldStoryContact
		var distance := player_position.distance_to(_contact_position(definition))
		if contact != null and not is_instance_valid(contact):
			_contacts.erase(id)
			contact = null
		if contact != null:
			if distance > DESPAWN_DISTANCE:
				_contacts.erase(id)
				contact.queue_free()
			continue
		if distance <= SPAWN_DISTANCE:
			_spawn_contact(definition)


func _spawn_contact(definition: Dictionary) -> void:
	var id := str(definition["id"])
	if _contacts.has(id):
		return
	var data := StorySystem.contact_by_id(id)
	if data.is_empty():
		return
	var contact := WorldStoryContact.new()
	contact.name = "StoryContact_" + id
	contact.configure(id, str(data["name"]), str(definition["model"]),
		_contact_position(definition))
	add_child(contact)
	if _player != null and is_instance_valid(_player):
		var toward := _player.global_position - contact.global_position
		toward.y = 0.0
		if toward.length_squared() > 0.001:
			contact.rotation.y = atan2(toward.x, toward.z)
	_contacts[id] = contact


func _contact_position(definition: Dictionary) -> Vector3:
	var base := CHECKPOINT_CHARLIE
	var poi_id := str(definition.get("poi", ""))
	if not poi_id.is_empty():
		var poi := BerlinPOI.by_id(poi_id)
		if not poi.is_empty():
			base = poi["pos"]
	var offset: Vector3 = definition["offset"]
	return base + offset


func get_contact(contact_id: String) -> WorldStoryContact:
	return _contacts.get(contact_id) as WorldStoryContact


func get_active_contact_ids() -> Array[String]:
	var ids: Array[String] = []
	for definition in CONTACT_DEFS:
		var id := str(definition["id"])
		if get_contact(id) != null:
			ids.append(id)
	return ids


func get_contact_position(contact_id: String) -> Vector3:
	for definition in CONTACT_DEFS:
		if str(definition["id"]) == contact_id:
			return _contact_position(definition)
	return Vector3.ZERO
