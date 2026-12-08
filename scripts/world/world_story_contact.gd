class_name WorldStoryContact
extends StaticBody3D
## WorldStoryContact — world-space story meeting point (Phase 89).
## The visible contact and raycastable collision stay together; E is routed
## through the same interactable contract used by POIs and service signs.

var contact_id: String = ""
var contact_name: String = ""
var actor_model_id: String = "bento"
var _actor: Node3D = null
var _talking: bool = false


func configure(id: String, display_name: String, model_id: String, world_pos: Vector3) -> void:
	contact_id = id
	contact_name = display_name
	actor_model_id = model_id
	global_position = world_pos


func _init() -> void:
	collision_layer = 32
	collision_mask = 0


func _ready() -> void:
	add_to_group("world_story_contact")
	var collision := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.42
	shape.height = 1.9
	collision.shape = shape
	collision.position.y = 0.95
	add_child(collision)
	_build_actor()
	_build_marker()


func _build_actor() -> void:
	var rig := GLBHumanoidRig.new()
	if rig.setup(actor_model_id):
		_actor = rig
	else:
		rig.free()
		_actor = HumanoidRig.new()
	add_child(_actor)
	if _actor.has_method("play_clip"):
		_actor.call("play_clip", "idle_stand", 0.2)


func _build_marker() -> void:
	var ring := MeshInstance3D.new()
	var mesh := TorusMesh.new()
	mesh.inner_radius = 0.62
	mesh.outer_radius = 0.78
	mesh.rings = 16
	mesh.ring_segments = 8
	ring.mesh = mesh
	ring.position.y = 0.06
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(1.0, 0.68, 0.18, 0.9)
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.42, 0.06)
	glow.emission_energy_multiplier = 1.1
	ring.material_override = glow
	add_child(ring)
	var title := Label3D.new()
	title.text = contact_name.to_upper()
	title.position = Vector3(0.0, 2.15, 0.0)
	title.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	title.pixel_size = 0.004
	title.font_size = 42
	title.modulate = Color(1.0, 0.88, 0.54)
	add_child(title)


func set_talking(talking: bool) -> void:
	if _talking == talking:
		return
	_talking = talking
	if _actor != null and _actor.has_method("play_clip"):
		var clip := "talk_calm" if talking else "idle_stand"
		_actor.call("play_clip", clip, 0.18)


func start_lipsync(syllables: Array, duration: float, seed: int = 0) -> void:
	if _actor != null and _actor.has_method("face_start_lipsync"):
		_actor.call("face_start_lipsync", syllables, duration, seed)


func stop_lipsync() -> void:
	if _actor != null and _actor.has_method("face_stop_lipsync"):
		_actor.call("face_stop_lipsync")


func on_interact(player: Node) -> void:
	if Game.cutscene_active:
		return
	if not player is Node3D:
		return
	var story := get_node_or_null("/root/Story") as StorySystem
	if story == null:
		Game.show_hint("Story-System gerade nicht verfügbar", 2.0)
		return
	var next_mission := story.get_next_mission(contact_id)
	if next_mission.is_empty():
		Game.show_hint("%s: Unsere Kapitel sind abgeschlossen." % contact_name, 3.0)
		return
	var chapter := story.get_chapter(contact_id)
	if not story.start_world_cutscene(contact_id, chapter, self, player as Node3D):
		Game.show_hint("%s ist gerade nicht erreichbar." % contact_name, 2.0)


func get_interact_hint() -> String:
	var story := get_node_or_null("/root/Story") as StorySystem
	if story != null and story.get_next_mission(contact_id).is_empty():
		return "[E] Mit %s sprechen — Kapitel abgeschlossen" % contact_name
	return "[E] %s treffen — Story-Kapitel starten" % contact_name


func get_actor() -> Node3D:
	return _actor


func is_talking() -> bool:
	return _talking
