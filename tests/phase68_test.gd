extends Node
## ============================================================
## Phase-68-Headless-Test: Körperzustand — Ausdauer (Land), Verletzungen
## (Region/Art/Schwere), Blutung mit Untergrenze, natürliche Heilung,
## Verband/Schmerzmittel, HUD, Persistenz, Welt-Integration.
## Start: godot --headless --path . res://tests/phase68_test.tscn
## ============================================================

var _frames: int = 0
var _world: Node = null
var _player: PlayerController = null
var _body: BodySystem = null
var _props: PropertySystem = null
var _failures: Array[String] = []

const TRACK := Vector3(220, 1.0, 0)
const PROP_ID := "prop_wohnung_prenzlberg"


func _ready() -> void:
	print("[P68] Lade Open World …")
	_world = load("res://scenes/world/world.tscn").instantiate()
	add_child(_world)


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P68] FAIL: ", msg)


func _ok(msg: String) -> void:
	print("[P68] ", msg)


func _process(_delta: float) -> void:
	_frames += 1
	match _frames:
		20: _setup()
		30: _check_severity_math()
		40: _check_region_math()
		50: _check_add_injury()
		60: _check_heal_math()
		70: _check_modifiers()
		80: _check_stamina_math()
		90: _check_defaults()
		100: _check_spend()
		110: _check_exhaustion()
		120: _check_regen()
		130: _check_hit_injury()
		140: _check_bleeding()
		150: _check_bleed_floor()
		160: _check_bandage()
		170: _check_painkiller()
		180: _check_natural_heal()
		190: _check_hp_regen()
		200: _check_hud()
		210: _check_save_roundtrip()
		220: _check_arrest_reset()
		230: _check_bed()
		240: _check_medstation()
		250: _check_world()
		260: _finish()


func _setup() -> void:
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	_body = get_tree().get_first_node_in_group("body_system") as BodySystem
	_props = get_tree().get_first_node_in_group("property_system") as PropertySystem
	if _player == null or _body == null:
		_fail("Spieler/BodySystem fehlen")
		return
	# Deterministisch: nur explizite force_tick()-Aufrufe verändern den Zustand.
	_body.set_physics_process(false)
	# Phase 70: Klamotten-Tick anhalten (Kältestress/Tempo kämen sonst aus der Welt).
	var cs := _player.get_clothing_system()
	if cs != null:
		cs.set_physics_process(false)
	_body.cold_stress = 0.0
	_body.cold_factor = 1.0
	_body.mobility = 1.0
	# Kein Immobilien-Besitz aus einem fremden Spielstand (Test-Isolation).
	if _props != null:
		_props.load_save_data({})
	Game.money = 200000
	Game.clear_wanted()
	Game.armor = 0.0
	Game.components.erase("bandage")
	Game.components.erase("painkiller")
	_player.global_position = TRACK
	_player.velocity = Vector3.ZERO
	_player.health = 100.0
	_body.reset()
	_ok("Spieler + BodySystem bereit (Tick für Test angehalten)")


func _reset() -> void:
	_player.health = 100.0
	_player.velocity = Vector3.ZERO
	_player.rotation = Vector3.ZERO   # Trefferpunkte sind lokal (links = -X)
	Game.armor = 0.0
	Game.components.erase("bandage")
	Game.components.erase("painkiller")
	_body.reset()


# ------------------------------------------------------------
# Mathe
# ------------------------------------------------------------

func _check_severity_math() -> void:
	if BodyLib.severity_for(11.9) != 0.0 or absf(BodyLib.severity_for(12.0) - 0.1) > 0.001 \
			or absf(BodyLib.severity_for(42.0) - 0.5) > 0.001 or absf(BodyLib.severity_for(72.0) - 1.0) > 0.001 \
			or absf(BodyLib.severity_for(200.0) - 1.0) > 0.001:
		_fail("severity_for falsch (Schwelle 12, 42 → 0.5, Deckel 1.0)")
		return
	if BodyLib.kind_for("bullet") != BodyLib.Kind.BLUTUNG or BodyLib.kind_for("explosion") != BodyLib.Kind.BLUTUNG \
			or BodyLib.kind_for("fall") != BodyLib.Kind.PRELLUNG:
		_fail("kind_for falsch (Kugel/Explosion bluten, Rest prellt)")
		return
	if not BodyLib.injury_for_hit(5.0, "bullet", Vector3(0, 1.2, 0)).is_empty() \
			or not BodyLib.injury_for_hit(50.0, "drown", Vector3(0, 1.2, 0)).is_empty():
		_fail("injury_for_hit: Kleinschaden/Ertrinken darf keine Verletzung erzeugen")
		return
	var head := BodyLib.injury_for_hit(42.0, "kick", Vector3(0, 1.7, 0))
	if str(head.get("region", "")) != "kopf" or absf(float(head.get("sev", 0.0)) - 0.65) > 0.001:
		_fail("Kopfprellung falsch (erwartet kopf / 0.65, bekam %s)" % str(head))
		return
	_ok("Verletzungs-Mathe OK (Schwelle 12, 42 → 0.5, Kopf ×1.3, Deckel 1.0)")


func _check_region_math() -> void:
	var cases := [
		["fall", Vector3(0.2, 0.1, 0), "bein_r"],
		["fall", Vector3(-0.2, 0.1, 0), "bein_l"],
		["crash", Vector3(-0.1, 1.0, 0), "bein_l"],
		["ram", Vector3(0, 1.2, 0), "torso"],
		["ram", Vector3(0.1, 0.3, 0), "bein_r"],
		["kick", Vector3(0, 1.7, 0), "kopf"],
		["kick", Vector3(0, 1.0, 0), "torso"],
		["bullet", Vector3(0, 1.7, 0), "kopf"],
		["bullet", Vector3(0.1, 1.2, 0), "torso"],
		["bullet", Vector3(0.4, 1.2, 0), "arm_r"],
		["bullet", Vector3(-0.4, 1.2, 0), "arm_l"],
		["bullet", Vector3(0.1, 0.3, 0), "bein_r"],
	]
	for c in cases:
		var got := BodyLib.region_for(str(c[0]), c[1] as Vector3)
		if got != str(c[2]):
			_fail("region_for(%s, %s) = %s statt %s" % [str(c[0]), str(c[1]), got, str(c[2])])
			return
	for r in BodyLib.REGIONS:
		if not BodyLib.REGION_NAMES.has(r):
			_fail("REGION_NAMES fehlt für %s" % r)
			return
	_ok("Regionen-Mathe OK (12 Fälle: Sturz/Kollision → Bein, Ram → Bein/Rumpf, Kugel nach Trefferpunkt)")


func _check_add_injury() -> void:
	var list: Array = []
	list = BodyLib.add_injury(list, {"region": "bein_l", "kind": BodyLib.Kind.PRELLUNG, "sev": 0.4})
	if list.size() != 1:
		_fail("add_injury: erster Eintrag fehlt")
		return
	list = BodyLib.add_injury(list, {"region": "bein_l", "kind": BodyLib.Kind.PRELLUNG, "sev": 0.4})
	if list.size() != 1 or absf(BodyLib.region_sev(list, "bein_l") - 0.8) > 0.001:
		_fail("add_injury: gleiche Art verschmilzt nicht (0.4+0.4=0.8)")
		return
	list = BodyLib.add_injury(list, {"region": "bein_l", "kind": BodyLib.Kind.PRELLUNG, "sev": 0.9})
	if absf(BodyLib.region_sev(list, "bein_l") - 1.0) > 0.001:
		_fail("add_injury: Schwere nicht auf 1.0 gedeckelt")
		return
	list = BodyLib.add_injury(list, {"region": "bein_l", "kind": BodyLib.Kind.BLUTUNG, "sev": 0.3})
	if list.size() != 2:
		_fail("add_injury: zweite Art in derselben Region fehlt")
		return
	list = BodyLib.add_injury(list, {"region": "bein_l", "kind": 7, "sev": 0.9})
	if list.size() != 2 or absf(BodyLib.region_sev(list, "bein_l", 7) - 0.9) > 0.001:
		_fail("add_injury: dritte Art verdrängt die schwächste nicht")
		return
	list = BodyLib.add_injury(list, {"region": "arm_r", "kind": BodyLib.Kind.PRELLUNG, "sev": 0.2})
	if list.size() != 3 or absf(BodyLib.arm_sev(list) - 0.2) > 0.001:
		_fail("add_injury: andere Region wird nicht angelegt")
		return
	list = BodyLib.add_injury(list, {})
	if list.size() != 3:
		_fail("add_injury: leeres Dict verändert die Liste")
		return
	_ok("add_injury OK (Verschmelzen, Deckel 1.0, max. 2 je Region, andere Region)")


func _check_heal_math() -> void:
	var list: Array = [
		{"region": "torso", "kind": BodyLib.Kind.PRELLUNG, "sev": 0.5},
		{"region": "torso", "kind": BodyLib.Kind.BLUTUNG, "sev": 0.5},
	]
	var after := BodyLib.heal_step(list, 10.0, 1.0, false)
	if after.size() != 2 or absf(BodyLib.region_sev(after, "torso", BodyLib.Kind.PRELLUNG) - 0.42) > 0.001 \
			or absf(BodyLib.region_sev(after, "torso", BodyLib.Kind.BLUTUNG) - 0.5) > 0.001:
		_fail("heal_step: Prellung −0.08/10 s, Blutung bleibt ohne Verband")
		return
	after = BodyLib.heal_step(after, 1000.0, 1.0, false)
	if after.size() != 1 or not BodyLib.has_bleeding(after):
		_fail("heal_step: Blutung heilt fälschlich von selbst")
		return
	after = BodyLib.heal_step(after, 1000.0, 1.0, true)
	if not after.is_empty():
		_fail("heal_step: mit Behandlung heilt auch die Blutung")
		return
	if BodyLib.purge([{"region": "kopf", "kind": 0, "sev": 0.01}]).size() != 0:
		_fail("purge entfernt geheilte Einträge nicht")
		return
	_ok("Heil-Mathe OK (0.008/s, Ruhe ×2.5 möglich, Blutung nur mit Verband)")


func _check_modifiers() -> void:
	var empty: Array = []
	var leg: Array = [{"region": "bein_l", "kind": 0, "sev": 1.0}]
	var torso: Array = [{"region": "torso", "kind": 0, "sev": 1.0}]
	var arm: Array = [{"region": "arm_r", "kind": 0, "sev": 1.0}]
	var head: Array = [{"region": "kopf", "kind": 0, "sev": 1.0}]
	var bleed: Array = [{"region": "torso", "kind": BodyLib.Kind.BLUTUNG, "sev": 0.5}]
	if absf(BodyLib.speed_factor(empty, false) - 1.0) > 0.001 \
			or absf(BodyLib.speed_factor(leg, false) - 0.70) > 0.001 \
			or absf(BodyLib.speed_factor(torso, false) - 0.95) > 0.001 \
			or absf(BodyLib.speed_factor(empty, true) - 0.85) > 0.001 \
			or absf(BodyLib.speed_factor(empty, false, 0.95) - 0.95) > 0.001:
		_fail("speed_factor falsch (Bein −30 %, Rumpf −5 %, erschöpft ×0.85, Klamotten-Faktor)")
		return
	if absf(BodyLib.speed_factor(leg, true) - 0.70) > 0.001:
		_fail("speed_factor: Untergrenze 70 % wird nicht gehalten")
		return
	if absf(BodyLib.aim_sway(arm, false) - 0.25) > 0.001 or absf(BodyLib.aim_sway(head, false) - 0.30) > 0.001 \
			or absf(BodyLib.aim_sway(empty, true) - 0.15) > 0.001 \
			or absf(BodyLib.aim_sway(arm, false, 1.0) - 0.075) > 0.001:
		_fail("aim_sway falsch (Arm 0.25, Kopf 0.30, erschöpft +0.15, Schmerzmittel ×0.3)")
		return
	if absf(BodyLib.melee_factor(arm, false) - 0.80) > 0.001 or absf(BodyLib.melee_factor(arm, true) - 0.56) > 0.001:
		_fail("melee_factor falsch (Arm −20 %, erschöpft ×0.7)")
		return
	# Blutung im Rumpf: (1 − 0,3 × 0,5) × 0,6 = 0,51.
	if absf(BodyLib.stamina_regen_factor(empty) - 1.0) > 0.001 \
			or absf(BodyLib.stamina_regen_factor(torso) - 0.70) > 0.001 \
			or absf(BodyLib.stamina_regen_factor(bleed) - 0.51) > 0.001:
		_fail("stamina_regen_factor falsch (Rumpf −30 %, Blutung ×0.6 → 0.51)")
		return
	if absf(BodyLib.bleed_dps(bleed) - 0.6) > 0.001 \
			or absf(BodyLib.bleed_dps([{"region": "a", "kind": BodyLib.Kind.BLUTUNG, "sev": 1.0}, {"region": "b", "kind": BodyLib.Kind.BLUTUNG, "sev": 1.0}]) - 2.0) > 0.001:
		_fail("bleed_dps falsch (1.2/s je Schwere, Deckel 2.0)")
		return
	if absf(BodyLib.sprint_cost_factor(leg) - 1.5) > 0.001 or BodyLib.limp(leg) != 1.0 \
			or BodyLib.limp([{"region": "bein_r", "kind": 0, "sev": 0.2}]) != 0.0:
		_fail("sprint_cost_factor/limp falsch (Bein +50 % Kosten, Humpeln ab 0.3)")
		return
	if BodyLib.label_for(empty) != "" or not BodyLib.label_for(bleed).contains("Blutung") \
			or not BodyLib.label_for(leg).contains("Humpeln"):
		_fail("label_for falsch")
		return
	_ok("Wirkungs-Mathe OK (Tempo ≥ 70 %, Sway, Nahkampf, Regen, Blutung 1.2/s, Deckel 2.0)")


func _check_stamina_math() -> void:
	if BodyLib.regen_rate(false) != 16.0 or BodyLib.regen_rate(true) != 11.0:
		_fail("regen_rate falsch (Stehen 16/s, Gehen 11/s)")
		return
	if not BodyLib.exhausted_at(0.0, false) or not BodyLib.exhausted_at(10.0, true) \
			or BodyLib.exhausted_at(30.0, true) or BodyLib.exhausted_at(50.0, false):
		_fail("exhausted_at: Hysterese falsch (0 → erschöpft, Ende bei 30)")
		return
	if BodyLib.clamp_stamina(-5.0) != 0.0 or BodyLib.clamp_stamina(150.0) != 100.0:
		_fail("clamp_stamina falsch")
		return
	_ok("Ausdauer-Mathe OK (Kosten 9/s Sprint, Regen 16/11, Erschöpfung endet bei 30)")


# ------------------------------------------------------------
# Integration
# ------------------------------------------------------------

func _check_defaults() -> void:
	if not _body.is_in_group("body_system") or _body.get_status_label() == null:
		_fail("BodySystem nicht in Gruppe/HUD fehlt")
		return
	if absf(_body.stamina - 100.0) > 0.001 or _body.exhausted or not _body.injuries.is_empty():
		_fail("Startzustand falsch (Ausdauer 100, keine Verletzung)")
		return
	if _body.hud_text() != "" or _body.get_status_label().visible:
		_fail("HUD zeigt bei gesundem Spieler etwas an")
		return
	_ok("Startzustand OK (Ausdauer 100, unverletzt, HUD leer)")


func _check_spend() -> void:
	_body.spend(9.0)
	if absf(_body.stamina - 91.0) > 0.001 or not _body.can_sprint():
		_fail("spend: Sprint-Kosten falsch (100 − 9)")
		return
	if absf(_body._rest_s - BodyLib.REGEN_DELAY) > 0.001:
		_fail("spend: Regen-Karenz nicht gesetzt")
		return
	_ok("Ausdauer-Kosten OK (9 pro Sprint-Sekunde, 0.8 s Karenz)")


func _check_exhaustion() -> void:
	_body.spend(500.0)
	if _body.stamina != 0.0 or not _body.exhausted or _body.can_sprint():
		_fail("Erschöpfung: bei 0 Ausdauer kein Sprint")
		return
	if absf(_body.speed_factor() - BodyLib.EXHAUST_SPEED) > 0.001:
		_fail("Erschöpfung bremst nicht auf 85 %% (%.3f)" % _body.speed_factor())
		return
	if absf(_body.aim_sway() - BodyLib.EXHAUST_SWAY) > 0.001:
		_fail("Erschöpfung streut nicht (+0.15)")
		return
	_ok("Erschöpfung OK (kein Sprint, Tempo ×0.85, Sway +0.15)")


func _check_regen() -> void:
	# Karenz 0.8 s: von 1.0 s Tick zählen nur 0.2 s Regen (16/s → +3.2).
	_body.force_tick(1.0)
	if absf(_body.stamina - 3.2) > 0.01 or not _body.exhausted:
		_fail("Regen: Karenz wird nicht abgezogen (erwartet 3.2, bekam %.2f)" % _body.stamina)
		return
	_body.force_tick(2.0)
	if absf(_body.stamina - 35.2) > 0.01 or _body.exhausted or not _body.can_sprint():
		_fail("Regen: Erschöpfung endet nicht bei 30 (%.2f)" % _body.stamina)
		return
	_ok("Ausdauer-Regen OK (16/s stehend, Erschöpfung endet bei 30)")


func _check_hit_injury() -> void:
	_reset()
	_player.apply_damage(42.0, _player.global_position + Vector3(0.2, 0.2, 0.0), Vector3.DOWN, "fall", false)
	if absf(_player.health - 58.0) > 0.01:
		_fail("Fallschaden: HP falsch (erwartet 58, bekam %.1f)" % _player.health)
		return
	if _body.injuries.size() != 1:
		_fail("Sturz erzeugt keine Verletzung")
		return
	var inj: Dictionary = _body.injuries[0]
	if str(inj["region"]) != "bein_r" or int(inj["kind"]) != BodyLib.Kind.PRELLUNG \
			or absf(float(inj["sev"]) - 0.5) > 0.001:
		_fail("Sturz-Verletzung falsch: %s" % str(inj))
		return
	if absf(_body.speed_factor() - 0.85) > 0.001 or absf(_body.limp_amount() - 0.5) > 0.001:
		_fail("Beinverletzung bremst nicht (Tempo %.3f, Humpeln %.2f)" % [_body.speed_factor(), _body.limp_amount()])
		return
	_ok("Treffer → Verletzung OK (Sturz 42 → Bein 0.5, Tempo 85 %, Humpeln)")


func _check_bleeding() -> void:
	_reset()
	_player.apply_damage(40.0, _player.global_position + Vector3(0.0, 1.2, 0.0), Vector3(0, 0, -1), "bullet", false)
	if _body.injuries.size() != 1 or int(_body.injuries[0]["kind"]) != BodyLib.Kind.BLUTUNG:
		_fail("Kugeltreffer erzeugt keine Blutung")
		return
	if absf(BodyLib.bleed_dps(_body.injuries) - 0.56) > 0.01:
		_fail("Blutungs-DPS falsch (erwartet 0.56)")
		return
	_body.force_tick(10.0)
	if absf(_player.health - 54.4) > 0.2:
		_fail("Blutung entzieht nicht 0.56 HP/s (HP %.2f, erwartet 54.4)" % _player.health)
		return
	_ok("Blutung OK (Kugel 40 → Rumpf 0.47, −0.56 HP/s über 10 s)")


func _check_bleed_floor() -> void:
	_reset()
	_body.on_hit(40.0, "bullet", _player.global_position + Vector3(0.0, 1.2, 0.0))
	_player.health = 12.0
	_body.force_tick(10.0)
	if absf(_player.health - BodyLib.BLEED_FLOOR) > 0.01 or _player.is_dead():
		_fail("Blutung unterschreitet die Untergrenze (HP %.2f)" % _player.health)
		return
	_ok("Blutungs-Untergrenze OK (nie unter 10 HP, kein Billig-Tod)")


func _check_bandage() -> void:
	_reset()
	_body.on_hit(40.0, "bullet", _player.global_position + Vector3(0.0, 1.2, 0.0))
	if _body.use_bandage():
		_fail("Verband ohne Verbandszeug möglich")
		return
	Game.add_component("bandage", 2)
	if not _body.use_bandage():
		_fail("Verband mit Verbandszeug schlägt fehl")
		return
	if int(Game.components.get("bandage", 0)) != 1:
		_fail("Verband verbraucht kein Verbandszeug")
		return
	if not BodyLib.has_bleeding(_body.injuries) or _body.injuries.size() != 1:
		_fail("Verband: Blutung 0.47 − 0.35 muss als Rest bleiben")
		return
	if not _body.use_bandage() or BodyLib.has_bleeding(_body.injuries) or not _body.injuries.is_empty():
		_fail("Zweiter Verband stillt die Blutung nicht")
		return
	if _body.use_bandage():
		_fail("Verband ohne Blutung verbraucht Material")
		return
	_reset()
	_body.on_hit(40.0, "bullet", _player.global_position + Vector3(0.0, 1.2, 0.0))
	Game.add_component("bandage", 2)
	var original_bandage_events: Array[InputEvent] = []
	for input_event in InputMap.action_get_events(&"use_bandage"):
		if input_event is InputEventJoypadButton or input_event is InputEventJoypadMotion:
			original_bandage_events.append(input_event.duplicate())
	for input_event in InputMap.action_get_events(&"use_bandage").duplicate():
		if input_event is InputEventJoypadButton or input_event is InputEventJoypadMotion:
			InputMap.action_erase_event(&"use_bandage", input_event)
	var bandage_axis_binding := InputEventJoypadMotion.new()
	bandage_axis_binding.axis = JOY_AXIS_LEFT_X
	bandage_axis_binding.axis_value = 1.0
	bandage_axis_binding.device = -1
	InputMap.action_add_event(&"use_bandage", bandage_axis_binding)
	var bandage_axis_input := InputEventJoypadMotion.new()
	bandage_axis_input.axis = JOY_AXIS_LEFT_X
	bandage_axis_input.axis_value = 1.0
	Gamepad._input(bandage_axis_input)
	_body._unhandled_input(bandage_axis_input)
	Gamepad._input(bandage_axis_input)
	_body._unhandled_input(bandage_axis_input)
	var axis_repeat_suppressed := int(Game.components.get("bandage", 0)) == 1 \
		and BodyLib.has_bleeding(_body.injuries)
	var bandage_axis_neutral := bandage_axis_input.duplicate() as InputEventJoypadMotion
	bandage_axis_neutral.axis_value = 0.0
	Gamepad._input(bandage_axis_neutral)
	Gamepad._input(bandage_axis_input)
	_body._unhandled_input(bandage_axis_input)
	var axis_repress_works := int(Game.components.get("bandage", 0)) == 0 \
		and not BodyLib.has_bleeding(_body.injuries)
	Gamepad._input(bandage_axis_neutral)
	for input_event in InputMap.action_get_events(&"use_bandage").duplicate():
		if input_event is InputEventJoypadButton or input_event is InputEventJoypadMotion:
			InputMap.action_erase_event(&"use_bandage", input_event)
	for input_event in original_bandage_events:
		InputMap.action_add_event(&"use_bandage", input_event)
	Gamepad.joypad_binding_changed.emit(&"use_bandage")
	if not axis_repeat_suppressed or not axis_repress_works:
		_fail("Verband-Achse verbraucht bei Halte-Repeat mehrere Items oder reagiert nach Neutralstellung nicht")
		return
	_ok("Verband OK (Material, Restblutung, Halte-Repeat-Schutz und Neutral-Press)")


func _check_painkiller() -> void:
	_reset()
	_body.on_hit(48.0, "bullet", _player.global_position + Vector3(0.4, 1.2, 0.0))
	if _body.injuries.size() != 1 or str(_body.injuries[0]["region"]) != "arm_r" \
			or absf(_body.aim_sway() - 0.15) > 0.001:
		_fail("Armverletzung: Sway falsch (erwartet 0.15, bekam %.3f)" % _body.aim_sway())
		return
	if _body.use_painkiller():
		_fail("Schmerzmittel ohne Vorrat möglich")
		return
	Game.add_component("painkiller", 1)
	if not _body.use_painkiller() or absf(_body.painkiller_s - 90.0) > 0.001:
		_fail("Schmerzmittel: Timer nicht auf 90 s")
		return
	if absf(_body.aim_sway() - 0.045) > 0.001:
		_fail("Schmerzmittel dämpft nicht auf ×0.3 (%.3f)" % _body.aim_sway())
		return
	_body.force_tick(1.0)
	if absf(_body.painkiller_s - 89.0) > 0.01:
		_fail("Schmerzmittel-Timer läuft nicht herunter")
		return
	_ok("Schmerzmittel OK (90 s, Verletzungs-Mali ×0.3)")


func _check_natural_heal() -> void:
	_reset()
	_body.on_hit(42.0, "fall", _player.global_position + Vector3(0.2, 0.2, 0.0))
	# Stehend + Ausdauer 100 → Ruhe-Faktor 2.5: 0.5 − 0.008×2.5×10 = 0.3.
	_body.force_tick(10.0)
	if absf(BodyLib.leg_sev(_body.injuries) - 0.3) > 0.001:
		_fail("Ruhe-Heilung falsch (erwartet 0.30, bekam %.3f)" % BodyLib.leg_sev(_body.injuries))
		return
	_player.velocity = Vector3(3.0, 0.0, 0.0)
	_body.force_tick(10.0)
	_player.velocity = Vector3.ZERO
	if absf(BodyLib.leg_sev(_body.injuries) - 0.22) > 0.001:
		_fail("Heilung in Bewegung falsch (erwartet 0.22, bekam %.3f)" % BodyLib.leg_sev(_body.injuries))
		return
	_body.force_tick(200.0)
	if not _body.injuries.is_empty():
		_fail("Verletzung heilt nicht vollständig aus")
		return
	_ok("Natürliche Heilung OK (0.008/s, in Ruhe ×2.5, klingt vollständig ab)")


func _check_hp_regen() -> void:
	_reset()
	_player.health = 40.0
	_body.force_tick(10.0)
	if absf(_player.health - 45.0) > 0.01:
		_fail("HP-Regen falsch (erwartet 45, bekam %.2f)" % _player.health)
		return
	_body.on_hit(42.0, "fall", _player.global_position + Vector3(0.2, 0.2, 0.0))
	_player.health = 59.0
	_body.force_tick(10.0)
	if absf(_player.health - 60.0) > 0.01:
		_fail("HP-Regen-Deckel mit Verletzung falsch (erwartet 60, bekam %.2f)" % _player.health)
		return
	_ok("HP-Regen OK (0.5/s, mit Verletzung gedeckelt bei 60)")


func _check_hud() -> void:
	_reset()
	_body.spend(30.0)
	_body.on_hit(42.0, "fall", _player.global_position + Vector3(-0.2, 0.2, 0.0))
	var lbl := _body.get_status_label()
	var shown := lbl.text
	if not lbl.visible or not shown.contains("Ausdauer") or not shown.contains("Humpeln"):
		_fail("HUD-Text falsch: '%s'" % shown)
		return
	_reset()
	if lbl.visible:
		_fail("HUD bleibt nach Heilung sichtbar")
		return
	_ok("HUD OK ('%s' → leer nach Heilung)" % shown)


func _check_save_roundtrip() -> void:
	_reset()
	_body.spend(30.0)
	_body.on_hit(42.0, "fall", _player.global_position + Vector3(0.2, 0.2, 0.0))
	var d := Game.get_phase68_save_data()
	if not d.has("body"):
		_fail("phase68-Save ohne body-Block")
		return
	_reset()
	Game.apply_phase68_save_data(d)
	if absf(_body.stamina - 70.0) > 0.001 or _body.injuries.size() != 1 \
			or str(_body.injuries[0]["region"]) != "bein_r":
		_fail("phase68-Roundtrip stellt Ausdauer/Verletzung nicht wieder her")
		return
	Game.apply_phase68_save_data({})
	if absf(_body.stamina - 100.0) > 0.001 or not _body.injuries.is_empty():
		_fail("phase68: leerer Block lädt nicht auf Defaults")
		return
	_ok("Persistenz OK (phase68-Roundtrip: Ausdauer 70, Beinverletzung; Defaults bei altem Spielstand)")


func _check_arrest_reset() -> void:
	_reset()
	_body.spend(60.0)
	_body.on_hit(40.0, "bullet", _player.global_position + Vector3(0.0, 1.2, 0.0))
	_player.arrest_respawn(TRACK)
	if absf(_body.stamina - 100.0) > 0.001 or not _body.injuries.is_empty() or absf(_player.health - 100.0) > 0.01:
		_fail("Verhaftung setzt Körperzustand nicht zurück")
		return
	_ok("Verhaftung OK (volle HP, Ausdauer 100, keine Verletzung)")


func _check_bed() -> void:
	_reset()
	_player.health = 30.0
	_body.spend(80.0)
	_body.on_hit(40.0, "bullet", _player.global_position + Vector3(0.0, 1.2, 0.0))
	var spot := SafehouseSpot.new()
	spot.kind = "bed"
	_world.add_child(spot)
	spot.global_position = TRACK
	spot.on_interact(_player)
	spot.queue_free()
	if absf(_player.health - 100.0) > 0.01 or not _body.injuries.is_empty() or absf(_body.stamina - 100.0) > 0.001:
		_fail("Bett heilt Verletzungen/Ausdauer nicht")
		return
	_ok("Bett OK (Schlaf heilt HP, Verletzungen, Ausdauer)")


func _check_medstation() -> void:
	if _props == null:
		_fail("PropertySystem fehlt")
		return
	_reset()
	Game.money = 200000
	if not _props.buy(PROP_ID) or not _props.buy_upgrade(PROP_ID, "medstation"):
		_fail("Safehouse-Kauf/Medstation fehlgeschlagen")
		return
	_player.global_position = _props.get_safehouse_position()
	_player.health = 40.0
	_body.spend(50.0)
	_body.on_hit(42.0, "fall", _player.global_position + Vector3(0.2, 0.2, 0.0))
	_props._benefit_timer = 0.0
	_props._tick()
	if absf(_player.health - 100.0) > 0.01 or not _body.injuries.is_empty():
		_fail("Sanitätsstation versorgt Verletzungen nicht")
		return
	# Aufräumen: Objekt wieder verkaufen (kein Zustand im Spielstand).
	_props.sell(PROP_ID)
	_reset()
	_player.global_position = TRACK
	_ok("Sanitätsstation OK (40 → 100 HP, Verletzung versorgt)")


func _check_world() -> void:
	Game.save_game()
	var f := FileAccess.open(Game.SAVE_PATH, FileAccess.READ)
	if f == null:
		_fail("Save-Datei nicht lesbar")
		return
	var spb := StreamPeerBuffer.new()
	spb.data_array = f.get_buffer(f.get_length())
	f.close()
	var save: Dictionary = spb.get_var()
	if not save.has("phase68"):
		_fail("phase68 fehlt im Gesamt-Save")
		return
	_ok("Welt-Integration OK (Gruppe body_system, Save-Key phase68 im Spielstand)")


func _finish() -> void:
	if _failures.is_empty():
		print("[P68] PASS — alle Checks grün (Ausdauer, Verletzungen, Blutung, Heilung, Mittel, HUD, Save)")
		get_tree().quit(0)
	else:
		print("[P68] FAIL — %d Fehler" % _failures.size())
		get_tree().quit(1)
