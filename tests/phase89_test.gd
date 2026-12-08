extends Node
## Phase-89-Headless-Test: world-space story contacts and staged cutscenes.

var _failures: Array[String] = []


func _ready() -> void:
	await get_tree().process_frame
	await _run_checks()
	if _failures.is_empty():
		print("[P89] PASS — Weltkontakt, Kamera/Actor-Staging, Mission-Handoff und Telefon-Fallback grün")
	else:
		print("[P89] FAIL — %d Fehler: %s" % [_failures.size(), str(_failures)])
	get_tree().quit(0 if _failures.is_empty() else 1)


func _check(name: String, ok: bool, detail: String) -> void:
	if not ok:
		_failures.append("%s: %s" % [name, detail])
		print("[P89] FAIL: ", name, " — ", detail)


func _run_checks() -> void:
	var story := get_node_or_null("/root/Story") as StorySystem
	if story == null:
		_check("autoload", false, "StorySystem fehlt")
		return
	Game.cutscene_active = false
	var previous_camera := Camera3D.new()
	previous_camera.name = "Phase89PreviousCamera"
	add_child(previous_camera)
	previous_camera.make_current()
	var player := Node3D.new()
	player.name = "Phase89Player"
	player.add_to_group("player")
	add_child(player)
	var world := WorldStorySystem.new()
	add_child(world)
	var murat_pos := world.get_contact_position("murat")
	player.global_position = murat_pos + Vector3(4.0, 0.0, 3.0)
	world.sync_contacts(player.global_position)
	await get_tree().process_frame
	var contact := world.get_contact("murat")
	var active_ids := world.get_active_contact_ids()
	_check("stream_spawn", contact != null and contact.get_actor() != null
		and contact.collision_layer == 32 and active_ids.has("murat"),
		"Murat muss am Späti als raycast-interagierbarer Kontakt erscheinen")
	if contact == null:
		return
	_check("interaction_hint", contact.get_interact_hint().contains("Murat"),
		"Kontakt-Hinweis fehlt oder ist nicht an den Story-Kontakt gebunden")
	contact.on_interact(player)
	var staged := story.is_active() and Game.cutscene_active and story._world_mode
	staged = staged and story._world_speaker == contact and story.get_line_count() == 4
	staged = staged and contact.is_talking() and story.get_camera() != null
	staged = staged and story.get_camera().is_current() and Game.input_blocked()
	var vm := get_node_or_null("/root/VoiceManager")
	var first_dialogue: String = str(StorySystem.contact_by_id("murat")["chapters"][0]["lines"][0][2])
	var subtitle_ok := story._text.text == first_dialogue \
		and story._simlish_text.text.begins_with("SIMLISH · ")
	_check("german_subtitle", subtitle_ok,
		"Story-Cutscene muss deutsche Zeile klar zeigen und Simlinerisch sekundär führen")
	if vm != null:
		var bubble_controller: Variant = vm.call("get_bubble_controller")
		var bubble_meaning: String = bubble_controller.bubble_meaning_for(contact)
		_check("world_bubble_meaning", bubble_meaning == first_dialogue,
			"Weltsprecher-Blase muss den authored Dialogtext als Bedeutung anzeigen")
	var spatial_voice: bool = vm != null and (vm as Node).get("_ui_voice").is_empty()
	if spatial_voice and vm != null:
		spatial_voice = false
		for entry in (vm as Node).get("_active"):
			if entry.get("speaker") == contact:
				spatial_voice = true
				break
	staged = staged and spatial_voice
	_check("world_cutscene", staged,
		"Weltinteraktion muss Sprecherpose, räumliche Stimme und gestagte Kamera starten")

	story.advance()
	var close_shot := story.get_line_index() == 1 and contact.is_talking()
	var expected_look := contact.global_position + Vector3.UP * 1.35
	close_shot = close_shot and story._look_target.distance_to(expected_look) < 0.01
	_check("close_shot", close_shot, "Close-Shot muss auf den sprechenden Kontakt zielen")
	story.advance()
	_check("player_line", not contact.is_talking(), "Kontakt darf bei der Spielerzeile nicht sprechen")
	world.sync_contacts(Vector3(9000.0, 0.0, 9000.0))
	_check("cutscene_pin", world.get_contact("murat") == contact,
		"Aktiver Sprecher darf beim Cutscene-Streaming nicht despawnen")
	story.advance()
	story.advance()
	var world_cleanup := not story.is_active() and not Game.cutscene_active
	world_cleanup = world_cleanup and previous_camera.is_current() and not contact.is_talking()
	var vm_after := get_node_or_null("/root/VoiceManager")
	if vm_after != null:
		for entry in (vm_after as Node).get("_active"):
			if entry.get("speaker") == contact or entry.get("speaker") == player:
				world_cleanup = false
	_check("world_cleanup", world_cleanup,
		"Cutscene-Ende muss Kamera, Sprecherpose, Stimmen und Eingabesemantik zurücksetzen")
	var mission_accepted: bool = has_node("/root/Missions") \
		and get_node("/root/Missions").get_active_id() == "delivery_oberbaum"
	_check("mission_handoff", mission_accepted, "Kontakt-Cutscene muss den passenden Auftrag annehmen")
	if has_node("/root/Missions"):
		get_node("/root/Missions").abort_mission()

	world.sync_contacts(Vector3(9000.0, 0.0, 9000.0))
	_check("stream_despawn", world.get_contact("murat") == null,
		"Kontakt muss nach Verlassen des Hysterese-Radius freigegeben werden")

	story.start_cutscene("murat", 0)
	var phone_unchanged := story.is_active() and not story._world_mode
	_check("phone_fallback", phone_unchanged,
		"Bestehender KiezFon-Cutscene-Einstieg muss unverändert verfügbar bleiben")
	story.end_cutscene()
	if has_node("/root/Missions"):
		get_node("/root/Missions").abort_mission()
	world.queue_free()
	player.queue_free()
	previous_camera.queue_free()
