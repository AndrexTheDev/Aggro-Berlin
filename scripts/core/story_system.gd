class_name StorySystem
extends Node
## ============================================================
## StorySystem — Kiez-Bosse, Auftragsketten, Cutscenes (Phase 11)
## ------------------------------------------------------------
## GTA5-Aufbau: Kontakt ruft an -> Briefing-Cutscene (Letterbox +
## Untertitel + Kamerafahrt) -> Auftrag wird angenommen -> nach
## Abschluss meldet sich der Boss mit dem nächsten Kapitel.
## Drei Bosse mit je 2 Kapiteln = die 6 Aufträge als Story-Kette.
## ------------------------------------------------------------
## Muster (nur Architektur adaptiert, MIT): nathanhoad/godot_
## dialogue_manager (stateless Dialogzeilen + Conditions),
## khoulihan/digression (sequentielle Cutscene-Schritte),
## dgm55/open-theft-auto (phone.gd als Kontaktliste).
## ------------------------------------------------------------
## PERFORMANCE: EINE zusätzliche Kamera nur während der Cutscene,
## danach make_current() zurück. Letterbox = 2 ColorRects, keine
## Shader/Post-Prozess. Kein Tick außerhalb aktiver Cutscenes.
## ============================================================

signal story_advanced(contact_id: String, chapter: int)
signal cutscene_finished(contact_id: String)

const LINE_TIME := 4.0
const CAM_LERP := 2.6
const LETTERBOX := 0.11
## Simlinerisch bleibt prozedurales Audio; jede Story-Zeile enthält zusätzlich
## authored deutschen Untertiteltext. Kameraeinstellung steuert Ton und Länge.
const LINE_MOOD := {"wide": "neutral", "close": "genervt", "low": "empört"}
const LINE_WORDS := {"wide": [6, 9], "close": [6, 9], "low": [3, 5]}
const VOICE := {"murat": "spaeti_besitzer", "ronny": "kiez_passant",
	"jenny": "clubgaenger", "du": "kurier_radler"}

## Kontakte: Bosse haben Kapitel (Auftragskette), Services eine Aktion.
static var CONTACTS: Array[Dictionary] = [
	{
		"id": "murat", "name": "Murat", "role": "Späti-Imperium · Kreuzberg",
		"chapters": [
			{
				"mission": "delivery_oberbaum",
				"lines": [
					["Murat", "wide", "Ich brauche eine schnelle Lieferung zur Oberbaumbrücke."],
					["Murat", "close", "Nimm einen Wagen und fahr direkt zur Brücke."],
					["Du", "low", "Verstanden. Ich bringe die Lieferung zur Oberbaumbrücke."],
					["Murat", "wide", "Gut. Der Auftrag ist klar: Fahr zur Oberbaumbrücke."],
				],
			},
			{
				"mission": "target_rathaus",
				"lines": [
					["Murat", "wide", "Ein Schuldner drückt sich am Roten Rathaus."],
					["Murat", "close", "Sorg dafür, dass er seine Schulden nicht länger ignoriert."],
					["Du", "low", "Ich kümmere mich um das Ziel am Rathaus."],
					["Murat", "wide", "Dann ist die Sache am Roten Rathaus erledigt."],
				],
			},
		],
	},
	{
		"id": "ronny", "name": "Ronny", "role": "Plattenbau-Kombinat · Marzahn",
		"chapters": [
			{
				"mission": "sabotage_schoeneweide",
				"lines": [
					["Ronny", "wide", "Auf der Brache in Schöneweide stehen drei Gasflaschen."],
					["Ronny", "close", "Spreng sie, bevor die Konkurrenz dort Fuß fasst."],
					["Du", "low", "Drei Gasflaschen. Ich weiß, was zu tun ist."],
				],
			},
			{
				"mission": "delivery_turm",
				"lines": [
					["Ronny", "wide", "Ich brauche eine Lieferung am Fernsehturm."],
					["Ronny", "close", "Nimm einen Wagen und bring sie nach Mitte."],
				],
			},
		],
	},
	{
		"id": "jenny", "name": "Jenny", "role": "Checkpoint-Crew · Mitte",
		"chapters": [
			{
				"mission": "escape_safehouse",
				"lines": [
					["Jenny", "wide", "Du hast zu viel Aufmerksamkeit auf dich gezogen."],
					["Jenny", "close", "Warte, bis die Polizei dich nicht mehr sucht."],
					["Du", "low", "Ich tauche unter und komme zurück, wenn es sicher ist."],
					["Jenny", "wide", "Gut. Dann können wir wieder an die Arbeit."],
				],
			},
			{
				"mission": "target_checkpoint",
				"lines": [
					["Jenny", "wide", "Am Checkpoint Charlie wartet ein wichtiges Ziel."],
					["Jenny", "close", "Schalte es aus und behalte die Umgebung im Blick."],
					["Du", "low", "Verstanden. Ich erledige den Auftrag am Checkpoint."],
				],
			},
		],
	},
	{"id": "kalle", "name": "Kalle", "role": "Werkstatt · Wagenlieferung", "service": "tuning"},
	{"id": "bvg", "name": "BVG-Leitstelle", "role": "Bahn & Schnellreise", "service": "transit"},
	{"id": "taxi", "name": "Taxi-Zentrale", "role": "Taxi rufen · Mitfahrt", "service": "taxi"},
	{"id": "garage", "name": "Kiez-Garage", "role": "Fahrzeuge einlagern · herausholen", "service": "garage"},
	{"id": "medic", "name": "Rettungsleitstelle", "role": "Paramedic · Patienten retten", "service": "medic"},
	{"id": "fire", "name": "Feuerwehr-Leitstelle", "role": "Firefighter · Brände löschen", "service": "fire"},
	{"id": "vigilante", "name": "Polizei-Revier", "role": "Vigilante · Verbrecher jagen", "service": "vigilante"},
	{"id": "taxi_job", "name": "Taxi-Schicht", "role": "Taxi fahren · Fahrgäste bewerten", "service": "taxi_job"},
	{"id": "race", "name": "Renn-Serie", "role": "3 Kurse · Championat", "service": "race"},
	{"id": "warstock", "name": "Kiez-Warstock", "role": "Panzer · bewaffnetes Boot", "service": "warstock"},
	{"id": "tow", "name": "Abschleppdienst", "role": "Pannenwagen abschleppen · Prämie", "service": "tow"},
	{"id": "courier", "name": "Kiez-Kurier", "role": "Pakete liefern · Depot-Asset", "service": "courier"},
	{"id": "heist", "name": "Lasse", "role": "Der Große Kiez-Coup · Planung", "service": "heist"},
	{"id": "spedition", "name": "Kiez-Spedition", "role": "Anhänger hängen · Fracht liefern", "service": "trailer"},
	{"id": "boots_spedition", "name": "Boots-Spedition", "role": "Boot zu Wasser · aufladen · Reederei", "service": "boat_haul"},
]

var _layer: CanvasLayer = null
var _root: Control = null
var _speaker: Label = null
var _text: Label = null
var _simlish_text: Label = null
var _progress_label: Label = null
var _cam: Camera3D = null
var _prev_cam: Camera3D = null
var _lines: Array = []
var _index: int = 0
var _timer: float = 0.0
var _contact_id: String = ""
var _pending_mission: String = ""
var _cam_target: Vector3 = Vector3.ZERO
var _look_target: Vector3 = Vector3.ZERO
var _focus: Vector3 = Vector3.ZERO
var _chapter: int = 0
var _line_time: float = LINE_TIME
var _world_mode: bool = false
var _world_speaker: Node3D = null
var _world_player: Node3D = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("story_system")
	_build_ui()
	# Auftragsabschluss treibt die Kette voran (GTA5-Kapitelfortschritt).
	if has_node("/root/Missions"):
		get_node("/root/Missions").mission_completed.connect(_on_mission_completed)


func _build_ui() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 18
	_layer.visible = false
	add_child(_layer)
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_root)
	# Letterbox-Balken (GTA5-Cinematic).
	var top := ColorRect.new()
	top.color = Color(0, 0, 0, 1)
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_bottom = 80.0
	_root.add_child(top)
	var bottom := ColorRect.new()
	bottom.color = Color(0, 0, 0, 1)
	bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_top = -112.0
	_root.add_child(bottom)
	_speaker = Label.new()
	_speaker.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_speaker.offset_top = -198.0
	_speaker.offset_left = 60.0
	_speaker.offset_bottom = -174.0
	_speaker.add_theme_font_size_override("font_size", 20)
	_speaker.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35))
	_root.add_child(_speaker)
	_simlish_text = Label.new()
	_simlish_text.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_simlish_text.offset_top = -171.0
	_simlish_text.offset_left = 60.0
	_simlish_text.offset_right = -60.0
	_simlish_text.offset_bottom = -149.0
	_simlish_text.add_theme_font_size_override("font_size", 13)
	_simlish_text.add_theme_color_override("font_color", Color(0.62, 0.72, 0.82, 0.92))
	_root.add_child(_simlish_text)
	_text = Label.new()
	_text.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_text.offset_top = -145.0
	_text.offset_left = 60.0
	_text.offset_right = -60.0
	_text.offset_bottom = -99.0
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.add_theme_font_size_override("font_size", 20)
	_text.add_theme_color_override("font_color", Color(0.98, 0.98, 0.96))
	_root.add_child(_text)
	_progress_label = Label.new()
	_progress_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_progress_label.position = Vector2(-260, -91)
	_progress_label.add_theme_font_size_override("font_size", 13)
	_progress_label.add_theme_color_override("font_color", Color(0.7, 0.75, 0.8))
	_progress_label.text = "[E] weiter"
	_root.add_child(_progress_label)


# ------------------------------------------------------------
# Öffentliche API
# ------------------------------------------------------------

static func contact_by_id(id: String) -> Dictionary:
	for c in CONTACTS:
		if str(c["id"]) == id:
			return c
	return {}


## Fortschritt (abgeschlossene Kapitel) eines Bosses.
func get_chapter(contact_id: String) -> int:
	return int(Game.story_progress.get(contact_id, 0))


## Nächster offener Auftrag der Kette ("" wenn Kette fertig).
func get_next_mission(contact_id: String) -> String:
	var c := contact_by_id(contact_id)
	if c.is_empty() or not c.has("chapters"):
		return ""
	var chapters: Array = c["chapters"]
	var idx := get_chapter(contact_id)
	if idx >= chapters.size():
		return ""
	return str(chapters[idx]["mission"])


## Vom KiezFon aufgerufen: Kontakt anrufen.
func call_contact(id: String) -> void:
	var c := contact_by_id(id)
	if c.is_empty():
		return
	var service := str(c.get("service", ""))
	if service == "tuning":
		_deliver_to_player()
		return
	if service == "transit":
		var p := _player_pos()
		var near := BerlinPOI.nearest(p)
		if near.is_empty():
			return
		Game.show_hint("BVG: Nächster Halt %s — Fahrkarte am Schalter (E)" % str(near["name"]), 4.0)
		return
	if service == "taxi":
		var ts := get_tree().get_first_node_in_group("taxi_service")
		if ts != null and ts.has_method("call_taxi"):
			ts.call("call_taxi")
		return
	if service == "garage":
		var gs := get_tree().get_first_node_in_group("garage_system")
		if gs != null and gs.has_method("open_menu"):
			gs.call("open_menu")
		return
	if service == "medic":
		var ms := get_tree().get_first_node_in_group("medic_service")
		if ms != null and ms.has_method("start"):
			ms.call("start")
		return
	if service == "fire":
		var fs := get_tree().get_first_node_in_group("fire_service")
		if fs != null and fs.has_method("start"):
			fs.call("start")
		return
	if service == "vigilante":
		var vs := get_tree().get_first_node_in_group("vigilante_service")
		if vs != null and vs.has_method("start"):
			vs.call("start")
		return
	if service == "warstock":
		var ws := get_tree().get_first_node_in_group("warstock")
		if ws != null and ws.has_method("open_menu"):
			ws.call("open_menu")
		return
	if service == "tow":
		var ts := get_tree().get_first_node_in_group("tow_service")
		if ts != null and ts.has_method("start"):
			ts.call("start")
		return
	if service == "courier":
		var cs := get_tree().get_first_node_in_group("courier_service")
		if cs != null and cs.has_method("start"):
			cs.call("start")
		return
	if service == "heist":
		var hs := get_tree().get_first_node_in_group("heist_service")
		if hs != null and hs.has_method("open_menu"):
			hs.call("open_menu")
		return
	if service == "trailer":
		var trs := get_tree().get_first_node_in_group("trailer_service")
		if trs != null and trs.has_method("start"):
			trs.call("start")
		return
	if service == "boat_haul":
		var bhs := get_tree().get_first_node_in_group("boat_haul_service")
		if bhs != null and bhs.has_method("start"):
			bhs.call("start")
		return
	if service == "taxi_job":
		var tj := get_tree().get_first_node_in_group("taxi_job")
		if tj != null and tj.has_method("start"):
			tj.call("start")
		return
	if service == "race":
		var rs := get_tree().get_first_node_in_group("race_system")
		if rs != null and rs.has_method("start_series"):
			rs.call("start_series")
		return
	var idx := get_chapter(id)
	var chapters: Array = c["chapters"]
	if idx >= chapters.size():
		_say_aloud(str(c["id"]), "%s: " % str(c["name"]), "entspannt", 4, 7)
		return
	start_cutscene(id, idx)


## Telefon-Cutscene (bestehender Ablauf) oder Welt-Cutscene mit Kontakt und Spieler.
func start_cutscene(contact_id: String, chapter: int, world_speaker: Node3D = null,
		world_player: Node3D = null) -> void:
	if Game.cutscene_active:
		return
	var c := contact_by_id(contact_id)
	if c.is_empty() or not c.has("chapters"):
		return
	var chapters: Array = c["chapters"]
	if chapter < 0 or chapter >= chapters.size():
		return
	var ch: Dictionary = chapters[chapter]
	_world_speaker = world_speaker if is_instance_valid(world_speaker) else null
	_world_player = world_player if is_instance_valid(world_player) else null
	_world_mode = _world_speaker != null and _world_player != null
	_contact_id = contact_id
	_lines = ch["lines"]
	_chapter = chapter
	_pending_mission = str(ch["mission"])
	_index = 0
	_timer = 0.0
	_focus = _player_pos()
	Game.cutscene_active = true
	_layer.visible = true
	_prev_cam = get_viewport().get_camera_3d()
	if _cam == null:
		_cam = Camera3D.new()
		_cam.name = "CutsceneCamera"
		_cam.fov = 55.0
		_cam.near = 0.05
		_cam.far = 700.0
		var host := get_tree().current_scene
		if host == null:
			host = get_parent()
		host.add_child(_cam)
	_apply_shot(str(_lines[0][1]), true)
	_cam.make_current()
	_show_line()


func start_world_cutscene(contact_id: String, chapter: int, speaker: Node3D,
		player: Node3D) -> bool:
	if (speaker == null or player == null or not is_instance_valid(speaker)
			or not is_instance_valid(player)):
		return false
	start_cutscene(contact_id, chapter, speaker, player)
	return Game.cutscene_active and _world_mode


## Eine Zeile weiter (E / Klick / Ablauf der Zeit).
func advance() -> void:
	if not Game.cutscene_active:
		return
	_index += 1
	_timer = 0.0
	if _index >= _lines.size():
		end_cutscene()
		return
	_apply_shot(str(_lines[_index][1]), false)
	_show_line()


## Cutscene beenden: Kamera zurück, Auftrag annehmen.
func end_cutscene() -> void:
	if not Game.cutscene_active:
		return
	_set_world_contact_talking(false)
	Game.cutscene_active = false
	_layer.visible = false
	var vm := get_node_or_null("/root/VoiceManager")
	if vm != null and vm.has_method("stop_ui"):
		vm.call("stop_ui")
	if _world_mode and vm != null and vm.has_method("stop_speaking"):
		if _world_speaker != null and is_instance_valid(_world_speaker):
			vm.call("stop_speaking", _world_speaker)
		if _world_player != null and is_instance_valid(_world_player):
			vm.call("stop_speaking", _world_player)
	if _prev_cam != null and is_instance_valid(_prev_cam):
		_prev_cam.make_current()
	_prev_cam = null
	var cid := _contact_id
	var mission := _pending_mission
	_pending_mission = ""
	_contact_id = ""
	_world_mode = false
	_world_speaker = null
	_world_player = null
	emit_signal("cutscene_finished", cid)
	if mission != "" and has_node("/root/Missions"):
		get_node("/root/Missions").accept_mission(mission)


func is_active() -> bool:
	return Game.cutscene_active


func get_line_index() -> int:
	return _index


func get_line_count() -> int:
	return _lines.size()


func get_camera() -> Camera3D:
	return _cam


# ------------------------------------------------------------
# Intern
# ------------------------------------------------------------

func _show_line() -> void:
	var line: Array = _lines[_index]
	var who := str(line[0])
	var shot := str(line[1])
	_speaker.text = who.to_upper()
	if _world_mode:
		var contact := contact_by_id(_contact_id)
		_set_world_contact_talking(who.to_lower() == str(contact.get("name", "")).to_lower())
	var arch := _voice_for(who)
	var mood := str(LINE_MOOD.get(shot, "neutral"))
	var bounds: Array = LINE_WORDS.get(shot, [4, 7])
	var seed := hash("story:%s:%d:%d" % [_contact_id, _chapter, _index])
	var text := str(SimlishPhrase.phrase(arch, "idle", mood, seed, "",
		int(bounds[0]), int(bounds[1]))["text"])
	var dialogue := str(line[2]).strip_edges() if line.size() > 2 else ""
	if dialogue.is_empty():
		dialogue = "Für diese Zeile liegt noch kein deutscher Untertitel vor."
	_text.text = dialogue
	_simlish_text.text = "SIMLISH · %s" % text
	_line_time = LINE_TIME
	var vm := get_node_or_null("/root/VoiceManager")
	var spatial_voice_started := false
	if _world_mode and vm != null and vm.has_method("say_npc"):
		var contact_name := str(contact_by_id(_contact_id).get("name", "")).to_lower()
		var voice_speaker: Node3D = _world_player
		if who.to_lower() == contact_name:
			voice_speaker = _world_speaker
		if vm.has_method("stop_speaking"):
			if _world_speaker != null and is_instance_valid(_world_speaker):
				vm.call("stop_speaking", _world_speaker)
			if _world_player != null and is_instance_valid(_world_player):
				vm.call("stop_speaking", _world_player)
		if voice_speaker != null and is_instance_valid(voice_speaker):
			spatial_voice_started = int(vm.call("say_npc", voice_speaker, arch, "idle", mood,
				seed, dialogue)) >= 0
	if not spatial_voice_started and vm != null and vm.has_method("say_ui"):
		var said: Dictionary = vm.call("say_ui", arch, "idle", mood, seed,
			int(bounds[0]), int(bounds[1]))
		_line_time = maxf(LINE_TIME, float(said.get("duration", 0.0)) + 0.8)
	_progress_label.text = "[E] weiter   %d/%d" % [_index + 1, _lines.size()]


func _set_world_contact_talking(talking: bool) -> void:
	if _world_speaker == null or not is_instance_valid(_world_speaker):
		return
	if _world_speaker.has_method("set_talking"):
		_world_speaker.call("set_talking", talking)
	elif _world_speaker.has_method("play_clip"):
		_world_speaker.call("play_clip", "talk_calm" if talking else "idle_stand", 0.18)


## Stimm-Archetyp zum Sprechernamen.
func _voice_for(who: String) -> String:
	return str(VOICE.get(who.to_lower(), "kiez_passant"))


## Spricht eine einzelne Simlish-Zeile (nicht-räumlich) und zeigt sie im HUD.
func _say_aloud(contact_id: String, prefix: String, mood: String, min_words: int, max_words: int) -> void:
	var arch := _voice_for(contact_id)
	var seed := hash("story-aloud:%s:%d" % [contact_id, get_chapter(contact_id)])
	var text := str(SimlishPhrase.phrase(arch, "idle", mood, seed, "", min_words, max_words)["text"])
	var vm := get_node_or_null("/root/VoiceManager")
	if vm != null and vm.has_method("say_ui"):
		vm.call("say_ui", arch, "idle", mood, seed, min_words, max_words)
	Game.show_hint("%s%s" % [prefix, text], 3.5)


## Kamerafahrt relativ zum Spieler (GTA5: wide / close / low).
func _apply_shot(shot: String, snap: bool) -> void:
	if _cam == null:
		return
	if _world_mode and _world_speaker != null and _world_player != null \
			and is_instance_valid(_world_speaker) and is_instance_valid(_world_player):
		var speaker_pos := _world_speaker.global_position
		var player_pos := _world_player.global_position
		var axis := speaker_pos - player_pos
		axis.y = 0.0
		axis = axis.normalized() if axis.length_squared() > 0.001 else Vector3.FORWARD
		var side := Vector3.UP.cross(axis).normalized()
		var midpoint := (speaker_pos + player_pos) * 0.5
		match shot:
			"close":
				_cam_target = speaker_pos - axis * 2.3 + side * 0.25 + Vector3.UP * 1.45
				_look_target = speaker_pos + Vector3.UP * 1.35
			"low":
				_cam_target = player_pos - axis * 1.8 + side * 0.5 + Vector3.UP * 0.72
				_look_target = speaker_pos + Vector3.UP * 1.2
			_:
				_cam_target = midpoint - axis * 6.0 + side * 3.0 + Vector3.UP * 3.2
				_look_target = midpoint + Vector3.UP * 1.1
		if snap:
			_cam.global_position = _cam_target
		_update_camera(1.0)
		return
	match shot:
		"close":
			_cam_target = _focus + Vector3(1.7, 1.75, -2.6)
			_look_target = _focus + Vector3(0, 1.5, 0)
		"low":
			_cam_target = _focus + Vector3(-3.4, 0.75, -3.8)
			_look_target = _focus + Vector3(0, 1.1, 0)
		_:
			_cam_target = _focus + Vector3(6.0, 4.4, -8.0)
			_look_target = _focus + Vector3(0, 1.2, 0)
	if snap:
		_cam.global_position = _cam_target
	_update_camera(1.0)


func _update_camera(t: float) -> void:
	if _cam == null or not _cam.is_inside_tree():
		return
	_cam.global_position = _cam.global_position.lerp(_cam_target, clampf(t, 0.0, 1.0))
	if _cam.global_position.distance_to(_look_target) > 0.05:
		_cam.look_at(_look_target, Vector3.UP)


func _player_pos() -> Vector3:
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p != null:
		return p.global_position
	return Vector3.ZERO


func _process(delta: float) -> void:
	if not Game.cutscene_active:
		return
	_update_camera(delta * CAM_LERP)
	if Game.paused:
		return
	_timer += delta
	if Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("ui_accept"):
		advance()
		return
	if _timer >= _line_time:
		advance()


## Kapitelfortschritt, wenn ein Auftrag der Kette abgeschlossen wird.
func _on_mission_completed(id: String) -> void:
	for c in CONTACTS:
		if not c.has("chapters"):
			continue
		var chapters: Array = c["chapters"]
		var idx := get_chapter(str(c["id"]))
		if idx < chapters.size() and str(chapters[idx]["mission"]) == id:
			Game.story_progress[str(c["id"])] = idx + 1
			emit_signal("story_advanced", str(c["id"]), idx + 1)
			var next := get_next_mission(str(c["id"]))
			if next != "":
				var phone_label := Gamepad.joypad_action_label(&"phone", "D-Pad ↑")
				Game.show_hint("%s hat ein neues Kapitel — KiezFon (P / %s) → Anrufen" % [str(c["name"]), phone_label], 4.0)
			else:
				Game.show_hint("%s: Kiez gesichert. Alle Kapitel abgeschlossen." % str(c["name"]), 4.0)
			Game.save_game()
			return


## Kalle liefert den Personal-Wagen direkt zum Spieler (GTA5-Mechaniker).
func _deliver_to_player() -> void:
	if not Game.spend_money(VehicleTuning.DELIVERY_PRICE):
		Game.show_hint("Kalle: Lieferung kostet %d € — du bist pleite." % VehicleTuning.DELIVERY_PRICE, 3.0)
		return
	var car := SandboxVehicle.new()
	car.vehicle_id = "personal"
	car.name = "PersonalCar"
	var host := get_tree().current_scene
	if host == null:
		host = get_parent()
	host.add_child(car)
	car.global_position = _player_pos() + Vector3(5.0, 1.0, 3.0)
	if Game.vehicle_upgrades.has("personal"):
		car.apply_upgrade_data(Game.vehicle_upgrades["personal"])
	Game.show_hint("Kalle: Wagen steht neben dir. Lack hält, Motor zieht.", 3.0)


## Save/Load (in Game.save_game eingebettet).
func get_save_data() -> Dictionary:
	return {"progress": Game.story_progress}


func load_save_data(d: Dictionary) -> void:
	Game.story_progress = d.get("progress", {})
