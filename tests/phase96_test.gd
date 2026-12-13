extends Node
## Phase 96 slice 1: dedicated remappable input, authored dialogue, and
## available rig gesture clip. NPC reaction state integration follows below.

var _failures: Array[String] = []


func _ready() -> void:
	await get_tree().process_frame
	_check("insult_action_registered", InputMap.has_action("insult"), "InputMap action insult missing")
	if InputMap.has_action("insult"):
		var events := InputMap.action_get_events("insult")
		var has_key := false
		var has_pad := false
		for event in events:
			has_key = has_key or (event is InputEventKey and (event as InputEventKey).physical_keycode == KEY_V)
			has_pad = has_pad or (event is InputEventJoypadButton and (event as InputEventJoypadButton).button_index == JOY_BUTTON_RIGHT_STICK)
		_check("keyboard_default", has_key, "default gesture key should be V and remain rebindable through InputMap")
		_check("gamepad_default", has_pad, "right-stick button default should be available")
	_check("gesture_clip", AnimPoseLib.CLIPS.has("point"), "procedural rig gesture clip point missing")
	var line_a := TauntDialogue.player_line(412)
	var line_b := TauntDialogue.player_line(412)
	_check("player_line_seed", line_a == line_b and not line_a.is_empty(), "same seed should return a readable authored line")
	_check("civilian_reply", TauntDialogue.npc_reply("zivilist", 55) in TauntDialogue.CIVILIAN_REPLIES, "civilian response should be selected from authored dialogue")
	_check("gang_reply", TauntDialogue.npc_reply("gangster", 55) in TauntDialogue.GANG_REPLIES, "gang response should differ by context")
	_check("police_reply", TauntDialogue.npc_reply("polizei", 55) in TauntDialogue.POLICE_REPLIES, "police response should be a warning")
	Game.set_insult_keycode(KEY_B)
	var remapped := false
	for event in InputMap.action_get_events("insult"):
		if event is InputEventKey and (event as InputEventKey).physical_keycode == KEY_B:
			remapped = true
	_check("runtime_rebind", remapped, "settings setter should update the live InputMap binding")
	Game.set_insult_keycode(KEY_V)
	await _check_npc_reactions()
	if _failures.is_empty():
		print("[P96] PASS — Remappable insult input, gesture clip and dialogue variants")
	else:
		print("[P96] FAIL — %d errors: %s" % [_failures.size(), str(_failures)])
	get_tree().quit(0 if _failures.is_empty() else 1)


func _check_npc_reactions() -> void:
	var source := Node3D.new()
	source.name = "InsultTestPlayer"
	source.add_to_group("player")
	add_child(source)
	var civilian := NpcAI.new()
	civilian.name = "InsultTestCivilian"
	add_child(civilian)
	var gang := NpcAI.new()
	gang.name = "InsultTestGang"
	gang.is_gang = true
	gang.position = Vector3(2.0, 0.0, 0.0)
	add_child(gang)
	var police := NpcAI.new()
	police.name = "InsultTestPolice"
	police.is_police = true
	police.position = Vector3(-2.0, 0.0, 0.0)
	add_child(police)
	var low_pride := NpcAI.new()
	low_pride.name = "LowPrideInsultTarget"
	low_pride.archetype = "penner"
	low_pride.position = Vector3(2.0, 0.0, 2.0)
	add_child(low_pride)
	var high_pride := NpcAI.new()
	high_pride.name = "HighPrideInsultTarget"
	high_pride.archetype = "spaeti_besitzer"
	high_pride.position = Vector3(2.0, 0.0, -2.0)
	add_child(high_pride)
	var panicking := NpcAI.new()
	panicking.name = "PanickingInsultTarget"
	panicking.position = Vector3(3.0, 0.0, 3.0)
	add_child(panicking)
	var fighting := NpcAI.new()
	fighting.name = "FightingInsultTarget"
	fighting.position = Vector3(3.0, 0.0, -3.0)
	add_child(fighting)
	var out_of_range := NpcAI.new()
	out_of_range.name = "OutOfRangeInsultTarget"
	out_of_range.position = Vector3(0.0, 0.0, 20.0)
	add_child(out_of_range)
	await get_tree().process_frame
	panicking.state = NpcAI.State.PANIK
	fighting.start_brawl(source)
	var panicking_ignored_insult := not panicking.on_insult(source)
	var fighting_ignored_insult := not fighting.on_insult(source)
	_check("active_states_ignore_insult", panicking_ignored_insult and fighting_ignored_insult \
		and panicking.state == NpcAI.State.PANIK and fighting.state == NpcAI.State.KAMPF \
		and panicking._insult_count == 0 and fighting._insult_count == 0 \
		and panicking._insult_cooldown == 0.0 and fighting._insult_cooldown == 0.0,
		"panic and combat states should not be interrupted or consume insult escalation")
	var civilian_close: Dictionary = civilian._civilian_insult_presentation(4.49)
	var civilian_mid: Dictionary = civilian._civilian_insult_presentation(4.5)
	var civilian_distant: Dictionary = civilian._civilian_insult_presentation(NpcAI.INSULT_DISTANT_RANGE)
	var low_pride_close: Dictionary = low_pride._civilian_insult_presentation(3.0)
	var high_pride_mid: Dictionary = high_pride._civilian_insult_presentation(6.0)
	var high_pride_distant: Dictionary = high_pride._civilian_insult_presentation(10.0)
	_check("distance_pride_matrix", str(civilian_close["meaning"]) == "empört" \
		and str(civilian_mid["meaning"]) == "genervt" and str(civilian_distant["meaning"]) == "knapp" \
		and str(low_pride_close["meaning"]) == "gelassen" \
		and str(high_pride_mid["meaning"]) == "deutlich empört" \
		and str(high_pride_distant["meaning"]) == "knapp",
		"distance tier and personality pride should produce deterministic civilian response tones")
	var out_of_range_ignored := not out_of_range.on_insult(source) \
		and out_of_range._insult_count == 0 and out_of_range._insult_cooldown == 0.0
	_check("insult_range_limit", out_of_range_ignored, "targets beyond the shared 18 m range should not consume a response")
	var civilian_reacted := civilian.on_insult(source)
	var wanted_before_gang_gesture := Game.wanted_level
	var gang_health_before := gang.health
	var gang_first_reacted := gang.on_insult(source)
	var gang_first_is_warning := gang_first_reacted and not gang.provoked and gang.state == NpcAI.State.ALLTAG
	var gang_cooldown_rejects_repeat := not gang.on_insult(source)
	gang._insult_cooldown = 0.0
	var gang_reacted := gang.on_insult(source)
	var gang_repeat_escalates := gang_reacted and gang.provoked and gang.state == NpcAI.State.ANGRIFF
	var police_reacted := police.on_insult(source)
	_check("civilian_tier", civilian_reacted and civilian.state == NpcAI.State.ALLTAG and civilian._bubble.visible, "civilian should give a de-escalating readable response")
	_check("gang_first_warning", gang_first_is_warning and gang_cooldown_rejects_repeat, "first gang insult should warn; immediate spam must be throttled")
	_check("gang_repeat_escalates", gang_repeat_escalates, "second valid insult within the escalation window should provoke pursuit")
	_check("gang_escalation_no_crime", is_equal_approx(gang.health, gang_health_before) and Game.wanted_level == wanted_before_gang_gesture, "insult escalation itself must not deal damage or add wanted level")
	gang.provoked = false
	gang.state = NpcAI.State.ALLTAG
	gang._insult_count = 1
	gang._last_insult_msec = Time.get_ticks_msec() - NpcAI.INSULT_ESCALATION_WINDOW_MSEC - 1
	gang._insult_cooldown = 0.0
	var expired_window_resets := gang.on_insult(source) and gang._insult_count == 1 and not gang.provoked
	_check("insult_window_expiry", expired_window_resets, "old provocation must not escalate after the repeat window expires")
	_check("police_tier", police_reacted and police.state == NpcAI.State.ALLTAG and police._bubble.visible, "police should warn without wanted level")
	var low_pride_reacted := low_pride.on_insult(source)
	var high_pride_reacted := high_pride.on_insult(source)
	_check("low_pride_calm_tone", low_pride_reacted and low_pride._bubble.text.contains("Sinngemäß: gelassen"), "low-pride archetype should stay calm")
	_check("high_pride_assertive_tone", high_pride_reacted and high_pride._bubble.text.contains("Sinngemäß: deutlich empört"), "high-pride archetype should respond more assertively")
	gang.position = Vector3(2.0, 0.0, 3.0)
	police.position = Vector3(-2.0, 0.0, 3.0)
	var occluded_npc := NpcAI.new()
	occluded_npc.name = "OccludedInsultTarget"
	occluded_npc.position = Vector3(4.0, 0.0, 0.0)
	add_child(occluded_npc)
	var wall := StaticBody3D.new()
	wall.name = "InsultLineOfSightWall"
	wall.collision_layer = 1
	wall.collision_mask = 0
	wall.position = Vector3(2.0, 1.4, 0.0)
	var wall_shape := CollisionShape3D.new()
	var wall_box := BoxShape3D.new()
	wall_box.size = Vector3(0.5, 1.4, 1.0)
	wall_shape.shape = wall_box
	wall.add_child(wall_shape)
	add_child(wall)
	await get_tree().process_frame
	await get_tree().physics_frame
	var blocked_reaction := occluded_npc.on_insult(source)
	_check("wall_blocks_insult", not blocked_reaction and not occluded_npc._bubble.visible, "NPC behind a world-layer wall must ignore the gesture")
	wall.queue_free()
	await get_tree().process_frame
	await get_tree().physics_frame
	var visible_reaction := occluded_npc.on_insult(source)
	_check("clear_line_reacts", visible_reaction and occluded_npc._bubble.visible, "visible NPC within range should react")
	source.queue_free()
	civilian.queue_free()
	gang.queue_free()
	police.queue_free()
	low_pride.queue_free()
	high_pride.queue_free()
	panicking.queue_free()
	fighting.queue_free()
	occluded_npc.queue_free()


func _check(label: String, condition: bool, detail: String) -> void:
	if condition:
		return
	_failures.append("%s: %s" % [label, detail])
	print("[P96] FAIL: %s — %s" % [label, detail])
