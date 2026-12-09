extends Node
## Phase 95 — first acoustic-space slice: buses, routing, room mix and cleanup.

var _failures: Array[String] = []


func _ready() -> void:
	await get_tree().process_frame
	_check_buses_and_effects()
	_check_room_profile()
	_check_listener_transitions()
	_check_spatial_and_ui_routing()
	if _failures.is_empty():
		print("[P95] PASS — Busse, Hallraum, Listener-Blend und Routing grün")
	else:
		print("[P95] FAIL — %d Fehler: %s" % [_failures.size(), str(_failures)])
	get_tree().quit(0 if _failures.is_empty() else 1)


func _check(label: String, condition: bool, detail: String) -> void:
	if condition:
		return
	_failures.append("%s: %s" % [label, detail])
	print("[P95] FAIL: ", label, " — ", detail)


func _check_buses_and_effects() -> void:
	var master := AudioServer.get_bus_index("Master")
	var master_effects := AudioServer.get_bus_effect_count(master)
	var bus_count := AudioServer.bus_count
	Sound._ensure_acoustic_buses()
	_check(
		"buses_created",
		(
			AudioServer.get_bus_index("ExteriorSFX") >= 0
			and AudioServer.get_bus_index("InteriorSFX") >= 0
			and AudioServer.get_bus_index("InteriorReverb") >= 0
		),
		"Drei Akustikbusse müssen vorhanden sein"
	)
	_check(
		"idempotent",
		AudioServer.bus_count == bus_count,
		"Wiederholte Initialisierung darf keine Busse duplizieren"
	)
	_check(
		"master_dry",
		AudioServer.get_bus_effect_count(master) == master_effects,
		"Akustik darf keinen Effekt auf Master installieren"
	)
	var exterior := AudioServer.get_bus_index("ExteriorSFX")
	var reverb := AudioServer.get_bus_index("InteriorReverb")
	_check(
		"exterior_filter",
		_has_effect(exterior, "AudioEffectLowPassFilter"),
		"Außenbus benötigt einen Low-pass-Snapshot"
	)
	_check(
		"wet_only_reverb",
		_has_effect(reverb, "AudioEffectReverb"),
		"InteriorReverb muss den Reverb-Effekt tragen"
	)
	var reverb_effect := _effect(reverb, "AudioEffectReverb") as AudioEffectReverb
	_check(
		"reverb_wet_only",
		(
			reverb_effect != null
			and is_zero_approx(reverb_effect.dry)
			and is_equal_approx(reverb_effect.wet, 1.0)
		),
		"Raumhall-Bus ist wet-only, Direktschall bleibt auf InteriorSFX"
	)
	_check(
		"sends_to_master",
		(
			AudioServer.get_bus_send(exterior) == "Master"
			and AudioServer.get_bus_send(AudioServer.get_bus_index("InteriorSFX")) == "Master"
			and AudioServer.get_bus_send(reverb) == "Master"
		),
		"Akustikbusse müssen direkt zu Master senden"
	)


func _check_room_profile() -> void:
	var room := AcousticSpace.new()
	room.configure(Vector3(11.6, 4.0, 8.7), 0.3, 10)
	add_child(room)
	var shape := room.get_node("RoomVolume") as CollisionShape3D
	var box := shape.shape as BoxShape3D
	_check(
		"room_area_layer",
		room.collision_layer == Sound.get_acoustic_area_mask(),
		"Quellen-Area-Maske muss auf dem reservierten Layer liegen"
	)
	_check(
		"player_listener_mask",
		room.collision_mask == (1 << 1),
		"Room-Volume überwacht ausschließlich Player-Layer 2"
	)
	_check(
		"bus_override",
		room.audio_bus_override and room.audio_bus_name == "InteriorSFX",
		"Quellen innerhalb des Raums müssen zu InteriorSFX routen"
	)
	_check(
		"reverb_send",
		(
			room.reverb_bus_enabled
			and room.reverb_bus_name == "InteriorReverb"
			and is_equal_approx(room.reverb_bus_amount, 0.3)
		),
		"Raum sendet den konfigurierten Hallanteil separat"
	)
	_check(
		"room_priority",
		room.priority == 10,
		"Room-Override bekommt die vorgesehene Bereichspriorität"
	)
	_check(
		"geometry",
		box != null and box.size.is_equal_approx(Vector3(11.6, 4.0, 8.7)),
		"Volumen muss das konfigurierte Raumprofil abbilden"
	)
	room.queue_free()


func _check_listener_transitions() -> void:
	var room := AcousticSpace.new()
	room.configure(Vector3(8.0, 4.0, 8.0), 0.3)
	room.position = Vector3(1000.0, 1000.0, 1000.0)
	add_child(room)
	var player := CharacterBody3D.new()
	player.name = "AcousticTestPlayer"
	player.collision_layer = 1 << 1
	player.add_to_group("player")
	add_child(player)
	Sound.register_acoustic_space(room)
	room.body_entered.emit(player)
	_check(
		"listener_enter",
		Sound.is_listener_indoors(),
		"Room enter must activate exterior muffling snapshot"
	)
	await get_tree().create_timer(Sound.ROOM_CROSSFADE_S + 0.1).timeout
	var exterior := AudioServer.get_bus_index("ExteriorSFX")
	var filter := _effect(exterior, "AudioEffectLowPassFilter") as AudioEffectLowPassFilter
	_check(
		"muffled_snapshot",
		(
			is_equal_approx(AudioServer.get_bus_volume_db(exterior), -5.0)
			and filter != null
			and is_equal_approx(filter.cutoff_hz, 2100.0)
		),
		"Listener im Raum filtert und senkt nur den Außenbus"
	)
	room.body_exited.emit(player)
	_check(
		"listener_exit",
		not Sound.is_listener_indoors(),
		"Room exit must clear the listener room stack"
	)
	await get_tree().create_timer(Sound.ROOM_CROSSFADE_S + 0.1).timeout
	_check(
		"exterior_restore",
		(
			is_zero_approx(AudioServer.get_bus_volume_db(exterior))
			and filter != null
			and is_equal_approx(filter.cutoff_hz, 20000.0)
		),
		"Listener exit restores the dry exterior mix"
	)
	player.queue_free()
	room.queue_free()


func _check_spatial_and_ui_routing() -> void:
	Sound.play_3d("shot_pistol", Vector3.ZERO)
	var fx: AudioStreamPlayer3D = null
	for child in Sound.get_children():
		if child is AudioStreamPlayer3D and child.is_in_group("sound_fx"):
			fx = child
	_check(
		"spatial_bus",
		fx != null and fx.bus == "ExteriorSFX",
		"Spatial event sources default to the filtered exterior bus"
	)
	_check(
		"spatial_area_mask",
		fx != null and fx.area_mask == Sound.get_acoustic_area_mask(),
		"3D events must be eligible for room overrides/reverb sends"
	)
	Sound.play_ui()
	var ui: AudioStreamPlayer = null
	for child in Sound.get_children():
		if child is AudioStreamPlayer and child.stream != null:
			ui = child
	_check(
		"ui_unrouted",
		ui != null and ui.bus == "Master",
		"2D UI remains on the dry/unmodified Master route"
	)


func _has_effect(bus_idx: int, effect_class: String) -> bool:
	return _effect(bus_idx, effect_class) != null


func _effect(bus_idx: int, effect_class: String) -> AudioEffect:
	for i in AudioServer.get_bus_effect_count(bus_idx):
		var effect := AudioServer.get_bus_effect(bus_idx, i)
		if effect.get_class() == effect_class:
			return effect
	return null
