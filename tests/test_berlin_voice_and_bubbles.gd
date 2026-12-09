extends Node
## ============================================================
## Berlin-Voice-&-Bubbles-Headless-Test (Simlinerisch-Stimmen)
##  (A) VoiceManager / RadioCommsSystem / SimVoiceEngine /
##      BerlinDialogueBank initialisieren ohne Fehler.
##  (B) Bank-Matrix: 7 Archetypen × 7 Kontexte × 6 Stimmungen →
##      gültiger Simlish-Text, verständliche Einordnung, Silben, finite
##      Dauer; Determinismus; Anlass-Text steuert Wortzahl und Einordnung.
##  (C) Engine: WAV 22050 Hz mono 16-bit, nicht still,
##      deterministisch (gleiches Seed → identische Bytes).
##  (D) Sprechblasen: say_npc() aktiviert Blase + Simlish + Bedeutung;
##      stop_speaking() gibt sauber frei; Pool wächst nicht.
##  (E) Radio: Busse PoliceDispatch / TransitPA / CarRadio mit
##      Effektketten; Priorität 3 > 2 > 1 inkl. Unterbrechen/Resume.
##  (F) announce_transit(station_node, "M10") → Tag M10, Text gesetzt.
##  (G) Hör-/Budget: 8 gleichzeitige Sprecher → ≤ 6 aktive Stimmen.
##  (H) Radio-HUD: zeigt Simlish und separate deutsche Bedeutungszeile.
## Start: godot --headless --path . res://tests/test_berlin_voice_and_bubbles.tscn
## ============================================================

var _frames: int = 0
var _failures: Array[String] = []
var _radio_events: Array[Dictionary] = []
var _radio_preempted: Array[String] = []


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[BVT] FAIL: ", msg)


func _ok(msg: String) -> void:
	print("[BVT] ", msg)


func _process(_delta: float) -> void:
	_frames += 1
	match _frames:
		2: _check_autoloads()
		6: _check_bank_matrix()
		10: _check_engine()
		14: _check_bubble_flow()
		22: _check_radio_priority()
		30: _check_transit_announce()
		36: _check_voice_budget()
		42: _check_radio_hud()
		50: _finish()


## Autoload-Zugriff dynamisch (Autoload-Skripte deklarieren bewusst KEIN
## class_name — sonst „Class hides an autoload singleton“-Parse-Fehler;
## vgl. Sound/Game). Variant => dynamische Dispatch ohne statische Typannahme.
func _vm() -> Variant:
	return get_node_or_null("/root/VoiceManager")


## (A) Autoloads & Kernklassen.
func _check_autoloads() -> void:
	var vm: Variant = _vm()
	if vm == null:
		_fail("VoiceManager-Autoload fehlt (/root/VoiceManager)")
		return
	if vm.get_radio_system() == null:
		_fail("VoiceManager.get_radio_system() == null")
	else:
		_ok("RadioCommsSystem gebunden OK")
	if vm.get_bubble_controller() == null:
		_fail("VoiceManager.get_bubble_controller() == null")
	else:
		_ok("SpeechBubbleController gebunden OK")
	var engine := SimVoiceEngine.new(42, "kiez_passant")
	if engine == null or engine.profile.is_empty():
		_fail("SimVoiceEngine initialisiert nicht")
	else:
		_ok("SimVoiceEngine OK (base_hz=%.1f, tempo=%.2f)" % [
			float(engine.profile.get("base_hz", 0.0)), float(engine.profile.get("tempo", 0.0))])
	var archetypes := BerlinDialogueBank.archetype_ids()
	var contexts := BerlinDialogueBank.context_ids()
	var moods := BerlinDialogueBank.mood_ids()
	if archetypes.size() != 7 or contexts.size() != 7 or moods.size() != 6:
		_fail("IDs unvollständig: %d Archetypen, %d Kontexte, %d Stimmungen" % [
			archetypes.size(), contexts.size(), moods.size()])
	else:
		_ok("BerlinDialogueBank OK (7 Archetypen, 7 Kontexte, 6 Stimmungen)")


## (B) Bank-Matrix inkl. Determinismus und Custom-Text.
func _check_bank_matrix() -> void:
	var checked := 0
	var nan_hits := 0
	for arch in BerlinDialogueBank.archetype_ids():
		for ctx in BerlinDialogueBank.context_ids():
			for md in BerlinDialogueBank.mood_ids():
				var u := BerlinDialogueBank.build_utterance(arch, ctx, md, 1234)
				var text := str(u.get("text", ""))
				var simlish := str(u.get("simlish", ""))
				var meaning := BerlinDialogueBank.meaning_for(ctx, md)
				var syllables: Array = u.get("syllables", [])
				var dur := float(u.get("duration", 0.0))
				if text.strip_edges().is_empty():
					nan_hits += 1
					continue
				if syllables.is_empty():
					nan_hits += 1
					continue
				if not is_finite(dur) or dur <= 0.0:
					nan_hits += 1
					continue
				if not _looks_simlish(text):
					nan_hits += 1
					continue
				if meaning.strip_edges().is_empty():
					nan_hits += 1
					continue
				checked += 1
	if nan_hits > 0:
		_fail("Bank-Matrix: %d fehlerhafte Äußerungen" % nan_hits)
	else:
		_ok("Bank-Matrix OK (%d/294 Äußerungen valide)" % checked)
	# Determinismus: gleiche Seeds → identischer Text/Tag.
	var a := BerlinDialogueBank.build_utterance("spaeti_besitzer", "spaeti", "entspannt", 777)
	var b := BerlinDialogueBank.build_utterance("spaeti_besitzer", "spaeti", "entspannt", 777)
	var same_text := str(a.get("text")) == str(b.get("text"))
	var same_tag := str(a.get("simlish_tag")) == str(b.get("simlish_tag"))
	if not same_text or not same_tag:
		_fail("Determinismus verletzt (gleiche Seeds, andere Äußerung)")
	else:
		_ok("Determinismus OK (Seed 777 → identische Äußerung)")
	# Anlass-Text-Pfad: steuert nur die Wortzahl, der Inhalt bleibt Simlish.
	var c := BerlinDialogueBank.build_utterance("kiez_passant", "idle", "panisch", 5,
		"Dit is'n Test, wa!")
	var c_text := str(c.get("text", ""))
	var c_words := c_text.split(" ", false).size()
	if c_text.contains("Test") or not _looks_simlish(c_text):
		_fail("Anlass-Text ist als Klartext durchgeschlagen: '%s'" % c_text)
	elif c_words < 4 or c_words > 6:
		_fail("Wortzahl des Anlasses nicht übernommen (4–6 erwartet, %d: '%s')" % [c_words, c_text])
	elif BerlinDialogueBank.meaning_for("idle", "panisch", "Dit is'n Test, wa!") != "Dit is'n Test, wa!":
		_fail("Authored Klartext nicht als verständliche Bedeutung übernommen")
	elif BerlinDialogueBank.meaning_for("bump", "genervt").is_empty():
		_fail("Kontext-Einordnung fehlt")
	else:
		_ok("Anlass-Text-Pfad OK (Simlish bleibt generiert; Klartext separat verständlich)")
	# estimate_duration robust (Tempo = 0 → kein NaN).
	if not is_finite(BerlinDialogueBank.estimate_duration(4, 0.0)):
		_fail("estimate_duration produziert NaN bei Tempo 0")
	else:
		_ok("estimate_duration robust OK (Tempo 0 → finite)")


## (C) Engine: WAV-Format, Lautstärke, Determinismus.
func _check_engine() -> void:
	var e1 := SimVoiceEngine.new(20261204, "rentner_fenster")
	var syl1: Array = BerlinDialogueBank.simlish_syllables("Dit ham wa nich bestellt, Atze!", 99)
	var wav1 := e1.render_utterance(syl1, "genervt")
	if wav1 == null:
		_fail("Engine lieferte kein WAV")
		return
	if wav1.mix_rate != 22050 or wav1.format != AudioStreamWAV.FORMAT_16_BITS or wav1.stereo:
		_fail("WAV-Format falsch (rate=%d, format=%d, stereo=%s)" % [
			wav1.mix_rate, wav1.format, str(wav1.stereo)])
	else:
		var data := wav1.data
		if data.size() < 4000:
			_fail("PCM zu kurz (%d Bytes)" % data.size())
		else:
			var sum := 0.0
			var peak := 0
			var frames := data.size() / 2
			var step := maxi(frames / 400, 1)
			for i in range(0, frames, step):
				var v := absi(data.decode_s16(i * 2))
				sum += v
				if v > peak:
					peak = v
			var avg := sum / float(frames / step)
			if avg < 250.0:
				_fail("Stimme praktisch still (avg=%.1f)" % avg)
			else:
				_ok("Engine OK (22050 Hz mono 16-bit, avg=%.0f, peak=%d, %.2f s)" % [
					avg, peak, float(data.size()) / (2.0 * 22050.0)])
	# Determinismus auf PCM-Bytes.
	var e2 := SimVoiceEngine.new(20261204, "rentner_fenster")
	var wav2 := e2.render_utterance(syl1, "genervt")
	if wav2 == null or wav1.data != wav2.data:
		_fail("PCM-Determinismus verletzt (gleiches Seed, andere Bytes)")
	else:
		_ok("PCM-Determinismus OK (identische Bytes bei gleichem Seed)")
	var e3 := SimVoiceEngine.new(999, "rentner_fenster")
	var wav3 := e3.render_utterance(syl1, "genervt")
	if wav3 != null and wav1.data == wav3.data:
		_fail("Verschiedene Seeds erzeugten identische PCM (Stimm-Varianz fehlt)")
	else:
		_ok("Stimm-Varianz OK (Seeds → unterschiedliche Stimmen)")


## (D) Sprechblasen: Aktivierung, Text, Freigabe, Pooling.
func _check_bubble_flow() -> void:
	var vm: Variant = _vm()
	if vm == null:
		return
	var speaker := Node3D.new()
	speaker.name = "FakeNpcA"
	add_child(speaker)
	var u := BerlinDialogueBank.build_utterance("spaeti_besitzer", "spaeti", "entspannt", 4242)
	var id: Variant = vm.say_npc(speaker, "spaeti_besitzer", "spaeti", "entspannt", 4242)
	if id < 0:
		_fail("say_npc() lieferte -1 trotz gültigem Sprecher")
	else:
		if vm.get_active_voice_count() != 1:
			_fail("Aktive Stimmen != 1 nach say_npc (%d)" % vm.get_active_voice_count())
		else:
			_ok("say_npc() OK (utterance #%d, 1 aktive Stimme)" % id)
		var controller: Variant = vm.get_bubble_controller()
		var shown: Variant = controller.bubble_text_for(speaker)
		var meaning: String = controller.bubble_meaning_for(speaker)
		if shown != str(u.get("text")) or not _looks_simlish(str(shown)) or meaning.is_empty():
			_fail("Sprechblase braucht Simlish und verständliche Einordnung.\n  Simlish: %s\n  Bedeutung: %s" % [shown, meaning])
		else:
			_ok("Sprechblase zeigt Simlish + Einordnung ('%s' / '%s')" % [str(shown), meaning])
	# Blase sichtbar & über Speaker gebunden.
	var bubble: Variant = vm.get_bubble_controller().bubble_node_for(speaker)
	if bubble == null:
		_fail("Keine Bubble-Node für Sprecher gefunden")
	else:
		_ok("Bubble-Node gebunden OK (sichtbar=%s)" % str(bubble.visible))
	vm.stop_speaking(speaker)
	if vm.get_active_voice_count() != 0:
		_fail("stop_speaking() gab Stimme nicht frei")
	else:
		_ok("stop_speaking() OK (Stimme + Blase freigegeben)")
	# Custom-Text per Blase sichtbar.
	var id2: Variant = vm.say_npc(speaker, "kiez_passant", "bump", "genervt", 1, "Ey, kiek uff de Straße, wa!")
	if id2 < 0:
		_fail("say_npc(custom_text) lieferte -1")
	else:
		var controller2: Variant = vm.get_bubble_controller()
		var shown2: Variant = controller2.bubble_text_for(speaker)
		var meaning2: String = controller2.bubble_meaning_for(speaker)
		if str(shown2).contains("Straße") or not _looks_simlish(str(shown2)):
			_fail("Klartext ist in Simlish-Zeile gelandet: '%s'" % shown2)
		elif meaning2 != "Ey, kiek uff de Straße, wa!":
			_fail("Authored Anlass-Klartext fehlt als Begleittext: '%s'" % meaning2)
		else:
			_ok("Anlass-Blase OK (Simlish + authored Klartext getrennt)")
	vm.stop_speaking(speaker)
	# Pool wächst nicht unbegrenzt über Zyklen.
	for i in 3:
		var id3: Variant = vm.say_npc(speaker, "kiez_passant", "idle", "neutral", 100 + i)
		if id3 >= 0:
			vm.stop_speaking(speaker)
	var layer: Variant = vm.get_bubble_controller().get_child(0)
	if layer != null and layer.get_child_count() > SpeechBubbleController.MAX_BUBBLES:
		_fail("Bubble-Pool wuchs über MAX_BUBBLES (%d)" % layer.get_child_count())
	else:
		_ok("Bubble-Pool OK (≤ %d Nodes nach Zyklen)" % SpeechBubbleController.MAX_BUBBLES)
	speaker.queue_free()


## (E) Radio: Busse + Effektketten + Priorität/Unterbrechen/Resume.
func _check_radio_priority() -> void:
	var vm: Variant = _vm()
	if vm == null:
		return
	var radio: Variant = vm.get_radio_system()
	# Busse vorhanden mit Effektketten.
	var layout: Variant = radio.get_bus_layout()
	for channel in ["PoliceDispatch", "TransitPA", "CarRadio"]:
		if not layout.has(channel):
			_fail("Bus fehlt: %s" % channel)
			continue
		var info: Dictionary = layout[channel]
		var effects: Array = info.get("effects", [])
		if effects.size() < 2:
			_fail("Bus %s ohne Effektkette (%d Effekte)" % [channel, effects.size()])
		else:
			_ok("Bus %s OK (%.1f dB, %d Effekte: %s)" % [channel,
				float(info.get("volume_db", 0.0)), effects.size(), ", ".join(effects)])
	# Event-Hooks (Test- Zähler).
	if not radio.broadcast_started.is_connected(_on_test_broadcast_started):
		radio.broadcast_started.connect(_on_test_broadcast_started)
	if not radio.broadcast_preempted.is_connected(_on_test_broadcast_preempted):
		radio.broadcast_preempted.connect(_on_test_broadcast_preempted)
	# Prioritäts-Kette: Auto startet, BVG unterbricht, Polizei unterbricht.
	radio.stop_all()
	radio.clear_queue()
	_radio_events.clear()
	_radio_preempted.clear()
	var car_id: Variant = vm.broadcast_radio("car_radio", "traffic", "KiezFunk Probelauf — Verkehrsmeldung", 0)
	if car_id < 0 or radio.current_channel() != "CarRadio":
		_fail("CarRadio startete nicht (id=%d, current=%s)" % [car_id, radio.current_channel()])
	else:
		_ok("CarRadio aktiv OK (prio 1 zuerst bei freiem Kanal)")
	var transit_id: Variant = vm.broadcast_radio("transit", "", "Testdurchsage zweiundvierzig", 0)
	if transit_id < 0 or radio.current_channel() != "TransitPA":
		_fail("BVG unterbrach nicht (id=%d, current=%s)" % [transit_id, radio.current_channel()])
	else:
		_ok("BVG unterbrach Auto OK (prio 2 > 1)")
	var police_id: Variant = vm.broadcast_radio("police", "", "Koppel Testdurchsage", 0)
	if police_id < 0 or radio.current_channel() != "PoliceDispatch":
		_fail("Polizei unterbrach nicht (id=%d, current=%s)" % [police_id, radio.current_channel()])
	else:
		_ok("Polizei unterbrach BVG OK (prio 3 > 2)")
	if _radio_preempted.size() != 2:
		_fail("broadcast_preempted erwartet 2, erhielt %d" % _radio_preempted.size())
	else:
		_ok("Unterbrechungs-Signale OK (2× broadcast_preempted)")
	# Nach Polizei läuft LIFO zurück: BVG → Auto.
	radio.debug_skip_current()
	if radio.current_channel() != "TransitPA":
		_fail("Nach Polizei lief nicht BVG weiter (current=%s)" % radio.current_channel())
	else:
		_ok("Resume-Reihenfolge OK (Polizei → BVG)")
	radio.debug_skip_current()
	if radio.current_channel() != "CarRadio":
		_fail("Nach BVG lief nicht Auto weiter (current=%s)" % radio.current_channel())
	else:
		_ok("Resume-Reihenfolge OK (BVG → Auto)")
	radio.debug_skip_current()
	if radio.current_channel() != "":
		_fail("Queue nicht leer nach Durchläufen (current=%s)" % radio.current_channel())
	else:
		_ok("Queue komplett abgearbeitet OK (nichts verschluckt)")
	radio.stop_all()
	radio.clear_queue()


func _on_test_broadcast_started(channel: String, tag: String, text: String, meaning: String) -> void:
	_radio_events.append({"channel": channel, "tag": tag, "text": text, "meaning": meaning})


func _on_test_broadcast_preempted(channel: String, _text: String) -> void:
	_radio_preempted.append(channel)


## (F) announce_transit mit Stations-Knoten und Liniennamen.
func _check_transit_announce() -> void:
	var vm: Variant = _vm()
	if vm == null:
		return
	var radio: Variant = vm.get_radio_system()
	var station := Node.new()
	station.name = "Kotti"
	add_child(station)
	radio.stop_all()
	radio.clear_queue()
	_radio_events.clear()
	var id: Variant = vm.announce_transit(station, "M10")
	if id < 0:
		_fail("announce_transit() lieferte -1")
	else:
		var started := {}
		for ev in _radio_events:
			if str(ev.get("channel", "")) == "TransitPA":
				started = ev
		if str(started.get("tag", "")) != "M10":
			_fail("Transit-Tag != M10 (tag=%s)" % str(started.get("tag", "")))
		elif str(started.get("text", "")).strip_edges().is_empty():
			_fail("Transit-Text leer")
		elif not _looks_simlish(str(started.get("text", ""))):
			_fail("Transit-Text ist kein Simlish: '%s'" % str(started.get("text", "")))
		elif str(started.get("meaning", "")).strip_edges().is_empty():
			_fail("Transit-Begleittext fehlt für die Linie M10")
		else:
			_ok("announce_transit OK (Simlish + Bedeutungszeile, Linie M10, Kanal TransitPA)")
	radio.stop_all()
	radio.clear_queue()
	station.queue_free()


## (G) Budget: 8 Sprecher → ≤ 6 aktive Stimmen; danach sauber leer.
func _check_voice_budget() -> void:
	var vm: Variant = _vm()
	if vm == null:
		return
	var speakers: Array = []
	for i in 8:
		var s := Node3D.new()
		s.name = "BudgetNpc%d" % i
		add_child(s)
		speakers.append(s)
	for i in speakers.size():
		vm.say_npc(speakers[i], "kiez_passant", "idle", "neutral", 9000 + i)
	var active: Variant = vm.get_active_voice_count()
	if active > VoiceManager.MAX_ACTIVE_VOICES:
		_fail("Budget verletzt: %d aktive Stimmen > %d" % [active, VoiceManager.MAX_ACTIVE_VOICES])
	else:
		_ok("Stimm-Budget OK (%d/%d nach 8 say_npc-Calls)" % [active, VoiceManager.MAX_ACTIVE_VOICES])
	for s in speakers:
		vm.stop_speaking(s)
		s.queue_free()
	if vm.get_active_voice_count() != 0:
		_fail("Nach stop_speaking nicht alles freigegeben")
	else:
		_ok("Budget-Freigabe OK (0 aktive Stimmen)")


## (H) Radio-HUD: Textzeile zeigt die laufende Durchsage.
func _check_radio_hud() -> void:
	var vm: Variant = _vm()
	if vm == null:
		return
	var radio: Variant = vm.get_radio_system()
	radio.stop_all()
	radio.clear_queue()
	var id: Variant = vm.broadcast_radio("car_radio", "kiez", "KiezFunk Probelauf Neunneunzig", 0)
	if id < 0:
		_fail("broadcast_radio lieferte -1")
		return
	var hud_text: Variant = vm.get_radio_hud_text()
	var hud_meaning: String = vm.get_radio_hud_meaning()
	if not vm.is_radio_hud_visible():
		_fail("Radio-HUD nicht sichtbar während Durchsage")
	elif hud_text.contains("Probelauf") or not _looks_simlish(_hud_body(hud_text)):
		_fail("Radio-HUD-Simlish-Zeile enthält Klartext: '%s'" % hud_text)
	elif not hud_meaning.contains("Probelauf") or not hud_meaning.begins_with("SINNGEMÄSS · "):
		_fail("Radio-HUD zeigt Klartext nicht separat: '%s'" % hud_meaning)
	else:
		_ok("Radio-HUD OK (Simlish + separate Bedeutung: '%s')" % hud_meaning)
	radio.stop_all()
	radio.clear_queue()


## Echte Sprachbrocken, die in Simlish nie vorkommen dürfen (unabhängig von
## der Sperrliste des Generators — häufige deutsche und englische Wörter).
const REAL_WORDS := [
	"der", "das", "den", "dem", "du", "wir", "was", "wer", "wo", "war", "hat", "bin",
	"los", "mit", "mal", "nur", "hin", "her", "bei", "mir", "dir", "gut", "neu", "rot",
	"tot", "drei", "man", "mein", "dein", "sein", "kein", "nein", "bein", "heil", "geil",
	"weil", "seit", "fein", "rein", "seil", "heim", "faul", "leer", "leim", "keil", "beil",
	"reis", "reit", "keim", "reim", "wein", "pein", "lein", "hein", "hai", "mai", "blei",
	"brei", "boot", "zoo", "cool", "fool", "pool", "tool", "wool", "stool", "room", "boom",
	"zoom", "loom", "moon", "noon", "soon", "boon", "goon", "loon", "toon", "door", "floor",
	"poor", "moor", "boor", "book", "cook", "look", "nook", "rook", "took", "hook", "brook",
	"crook", "shoot", "hoot", "loot", "moot", "root", "soot", "toot", "foot", "treu", "heul",
	"keul", "beut", "reut", "leut", "heut", "deut", "haus", "maus", "laus", "kraus", "braun",
	"saun", "staun", "kaun", "faun", "neun", "not", "for", "but", "his", "her", "she", "him",
	"get", "has", "let", "put", "see", "got", "men", "run", "set", "far", "lot", "sit", "ten",
	"sun", "bus", "mom", "son", "gum", "hen", "bat", "rat", "bee", "fun", "tan", "pan", "van",
	"fan", "ban", "ran", "plan", "shin", "shot", "star", "stem", "tree", "green", "never",
	"better", "server", "london", "song", "long", "plus", "net", "les", "been", "blau", "grau",
	"schau", "stau", "flau", "glau", "plau", "brau", "krau", "trau", "drau", "skau", "strau",
	"mau", "lau", "rau", "sau", "tau", "wau", "zau", "fau", "gau", "hau", "jau", "vau", "dau",
	"kau", "bau", "nau", "pau", "chau", "shau", "maumau", "kokos", "kokon", "popo", "pipi",
	"mama", "papa", "kaka", "dodo", "bubu", "didi", "bibi", "titi", "fifi", "kiki", "lili",
	"mimi", "nini", "riri", "sisi", "wiwi", "zizi", "jiji", "vivi", "hihi", "haha", "hehe",
	"hoho", "bebe", "pepe", "tete", "dada", "baba", "nana", "lala", "tata", "sasa", "wawa",
	"zaza", "jaja", "fafa", "gaga", "vava", "rara", "kuku", "gugu", "lulu", "mumu", "nunu",
	"pupu", "ruru", "susu", "tutu", "wuwu", "zuzu", "fufu", "juju", "vuvu", "huhu", "bobo",
	"gogo", "koko", "lolo", "momo", "nono", "roro", "soso", "toto", "wowo", "zozo", "fofo",
	"jojo", "vovo", "dudu", "dede", "gege", "keke", "lele", "meme", "nene", "rere", "sese",
	"wewe", "zeze", "fefe", "jeje", "veve", "husch", "tusch", "wusch", "dusch", "kusch",
	"drusch", "lasch", "fesch", "resch", "rasch", "wasch", "tisch", "fisch", "wisch", "misch",
	"busch", "nisch", "disch", "gisch", "lisch", "risch", "krisch", "drisch", "trisch",
	"grisch", "glisch", "blisch", "plisch", "skisch", "stisch", "flisch", "brisch", "tasch",
	"basch", "gasch", "kasch", "masch", "nasch", "pasch", "sasch", "sesch", "desch", "tesch",
	"mesch", "nesch", "vesch", "wesch", "zesch", "hesch", "jesch", "gesch", "kesch", "lesch",
	"besch", "zasch", "fasch", "brusch", "krusch", "grusch", "trusch", "glusch", "blusch",
	"plusch", "flusch", "skusch", "stusch", "chusch", "shusch", "baus", "baur", "baut", "baum",
	"beil", "beim", "beben", "bebel", "becher", "besen", "beten", "betet", "besser", "beste",
	"bestes", "bester", "bestem", "bengel", "kaut", "kaum", "staat", "kaas", "baas", "maan",
	"baan", "haan", "gaan", "staan", "maak", "haak", "zaak", "taak", "raam", "naam", "kraam",
	"haar", "saal", "maal", "paar", "maar", "waar", "daar", "jaar", "vaak", "maat", "haat",
	"saat", "laat", "baat", "graat", "plaat", "blaat", "skaat", "maas", "haas", "paas", "raas",
	"saas", "waas", "gaas", "vaas", "daas", "laas", "naas", "braas", "kraas", "draas", "graas",
	"glaas", "plaas", "blaas", "staas", "skaas", "sheet", "meet", "feel", "heel", "keel", "reel",
	"peel", "seem", "deem", "team", "beam", "seam", "ream", "lean", "mean", "bean", "keen",
	"seen", "teen", "ween", "beer", "deer", "jeer", "meer", "peer", "seer", "teer", "veer",
	"weer", "zeer", "cheer", "sheer", "steer", "geek", "leek", "meek", "peek", "reek", "seek",
	"week", "feet", "beet", "keet", "leet", "peet", "reet", "weet", "skeet", "fleet", "glee",
	"flee", "dree", "gree", "skee", "dee", "kee", "mee", "nee", "ree", "zee", "vee", "hee",
	"jee", "chee", "shee", "bree", "kree", "moo", "poo", "too", "boo", "woo", "goo", "hoo",
	"loo", "roo", "soo", "noo", "koo", "doo", "foo", "joo", "voo", "choo", "shoo", "pee",
	"wee", "fee", "lee", "gee", "tee",
]


## Text sieht nach Simlish aus: nur Buchstaben, Leerzeichen und Satzzeichen,
## kein einziges echtes Wort.
func _looks_simlish(text: String) -> bool:
	var t := text.strip_edges()
	if t.is_empty():
		return false
	var allowed := "abcdefghijklmnopqrstuvwxyz .!?"
	for i in t.length():
		if not allowed.contains(t[i].to_lower()):
			return false
	for w in t.to_lower().split(" ", false):
		var bare := w.trim_suffix("!").trim_suffix(".").trim_suffix("?")
		if REAL_WORDS.has(bare):
			return false
	return true


## Text hinter dem Kanal-Präfix "[…] ".
func _hud_body(hud_text: String) -> String:
	var i := hud_text.find("] ")
	return hud_text.substr(i + 2) if i >= 0 else hud_text


func _finish() -> void:
	var vm: Variant = _vm()
	if vm != null:
		vm.stop_speaking(null)   # no-op Sicherung
	if _failures.is_empty():
		print("[BVT] PASS — alle Checks grün (Bank, Engine, Blasen, Funk-Priorität, Budget, HUD)")
		get_tree().quit(0)
	else:
		print("[BVT] FAIL — %d Fehler" % _failures.size())
		get_tree().quit(1)
