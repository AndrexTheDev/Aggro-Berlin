extends Node
## ============================================================
## Phase-87-Headless-Test: Simlish-Dialoge (keine echte Sprache)
## ------------------------------------------------------------
## Prüft: Sperrliste (SimlishAvoid), Wort-Generator (SimlishPhrase:
## Mindestlänge, keine echten Wörter, Determinismus, Wortzahl-Vorgaben),
## Bank-Matrix (7 Archetypen × 7 Kontexte × 6 Stimmungen), Anlass-Klartext
## bleibt aus der Simlish-Zeile und erscheint separat als Bedeutung, Fraktions-Sprechblasen, Story-Cutscene (Untertitel +
## Stimme), Funk-Durchsagen, nicht-räumliche Stimme, NPC-Sprechblase,
## Aufräumen nach Sprecher-Despawn — und die fehlenden Sounds (Phase 87
## Audio): 43 Clips, 7 nahtlose Schleifen, Loop-Budget/Vorrang, VehicleAudio,
## Ereignis-Sounds.
## Start: godot --headless --path . res://tests/phase87_test.tscn
## ============================================================

var _frames: int = 0
var _failures: Array[String] = []
var _done: Dictionary = {}
## Jeder Check muss sich am Ende markieren — ein Laufzeitfehler bricht die
## Funktion vorher ab und würde sonst unbemerkt als "grün" durchgehen.
const CHECKS: Array[String] = [
	"blocklist", "words", "real", "determinism", "length", "matrix",
	"custom", "faction", "story_data", "story", "radio", "ui", "npc",
	"cleanup", "audio", "audio_loop", "audio_hooks",
]
var _words_seen: Dictionary = {}
var _radio_events: Array[Dictionary] = []
var _story: StorySystem = null
var _npc: NpcAI = null
var _npc_police: NpcAI = null
## Frame, ab dem _finish() läuft (die Audio-Checks warten auf echte Zeit).
var _finish_at: int = 0

## Häufige echte Wörter (Deutsch/Englisch), die nie erzeugt werden dürfen.
const REAL_WORDS := [
	"der", "das", "den", "dem", "wir", "was", "wer", "war", "hat", "bin",
	"los", "mit", "mal", "nur", "hin", "her", "bei", "mir", "dir", "gut", "neu", "rot",
	"tot", "drei", "man", "mein", "dein", "sein", "kein", "nein", "bein", "heil", "geil",
	"weil", "seit", "fein", "rein", "seil", "heim", "faul", "leer", "leim", "keil", "beil",
	"reis", "reit", "keim", "reim", "wein", "pein", "lein", "hein", "hai", "mai", "blei",
	"brei", "boot", "zoo", "cool", "fool", "pool", "tool", "wool", "stool", "room", "boom",
	"zoom", "loom", "moon", "noon", "soon", "boon", "goon", "loon", "toon", "door", "floor",
	"poor", "moor", "boor", "book", "look", "nook", "rook", "took", "hook", "brook",
	"shoot", "hoot", "loot", "moot", "root", "soot", "toot", "foot", "treu", "heul",
	"keul", "beut", "reut", "leut", "heut", "deut", "haus", "maus", "laus", "kraus", "braun",
	"saun", "staun", "kaun", "faun", "neun", "not", "for", "but", "his", "her", "she", "him",
	"get", "has", "let", "put", "see", "got", "men", "run", "set", "far", "lot", "sit", "ten",
	"sun", "bus", "mom", "son", "gum", "hen", "bat", "rat", "bee", "fun", "tan", "pan", "van",
	"fan", "ban", "ran", "plan", "shin", "shot", "star", "stem", "tree", "green", "never",
	"better", "server", "london", "song", "long", "plus", "net", "les", "been", "blau", "grau",
	"schau", "stau", "flau", "glau", "plau", "brau", "krau", "trau", "drau", "skau", "strau",
	"mau", "lau", "rau", "sau", "tau", "wau", "zau", "fau", "gau", "hau", "jau", "vau", "dau",
	"kau", "bau", "nau", "pau", "chau", "shau", "kokos", "kokon", "popo", "pipi",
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
	"flee", "dree", "gree", "skee", "kee", "mee", "nee", "ree", "zee", "vee", "hee",
	"jee", "chee", "shee", "bree", "kree", "moo", "poo", "too", "boo", "woo", "goo", "hoo",
	"loo", "roo", "soo", "noo", "koo", "doo", "foo", "joo", "voo", "choo", "shoo", "pee",
	"wee", "fee", "lee", "gee", "tee",
]


func _process(_delta: float) -> void:
	_frames += 1
	match _frames:
		2: _check_blocklist()
		4: _check_words()
		6: _check_real()
		8: _check_determinism()
		10: _check_length()
		12: _check_matrix()
		14: _check_custom()
		16: _check_faction()
		18: _check_story_data()
		20: _setup_story()
		24: _check_story()
		28: _check_radio()
		32: _check_ui()
		36: _setup_npcs()
		42: _check_npc()
		46: _check_cleanup()
		50: _check_audio()
		54: _check_audio_loop()
		58: _check_audio_hooks()
	if _finish_at > 0 and _frames >= _finish_at:
		_finish_at = -1
		_finish()


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P87] FAIL: ", msg)


func _ok(msg: String) -> void:
	print("[P87] ", msg)


func _mark(id: String) -> void:
	_done[id] = true


func _vm() -> Variant:
	return get_node_or_null("/root/VoiceManager")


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


## (1) Sperrliste: groß genug, echte Wörter gesperrt, erfundene frei.
func _check_blocklist() -> void:
	var n := SimlishAvoid.count()
	if n < 10000:
		_fail("Sperrliste zu klein (%d Wörter)" % n)
		return
	for w in ["der", "Kokos", "haus", "mama", "boot", "green"]:
		if not SimlishAvoid.is_real(w):
			_fail("Echtes Wort nicht gesperrt: %s" % w)
			return
	for w in ["brul", "glon", "plim"]:
		if SimlishAvoid.is_real(w):
			_fail("Erfundenes Wort fälschlich gesperrt: %s" % w)
			return
	_ok("Sperrliste OK (%d Wörter, echte gesperrt, erfundene frei)" % n)
	_mark("blocklist")


## (2) 20.000 erzeugte Wörter + 18.000 Ausrufe: Mindestlänge, kein echtes
## Wort, nur Buchstaben.
func _check_words() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 8701
	var flavors: Array = SimlishPhrase.FLAVOR.values()
	var bad_len := 0
	var bad_real := 0
	var bad_chars := 0
	var longest := 0
	for i in 20000:
		var fl: Dictionary = flavors[rng.randi() % flavors.size()]
		var syl := 1 + (rng.randi() % 3)
		var w: Array = SimlishPhrase.word(rng, fl, syl)
		var joined := "".join(PackedStringArray(w))
		_words_seen[joined] = true
		longest = maxi(longest, joined.length())
		if joined.length() < SimlishPhrase.MIN_WORD_LEN:
			bad_len += 1
		if SimlishAvoid.is_real(joined):
			bad_real += 1
		for c in joined:
			if not "abcdefghijklmnopqrstuvwxyz".contains(c):
				bad_chars += 1
	# Ausrufe (eine Silbe, Stimmungs-Vokale/-Endungen) genauso prüfen.
	var exclaim_count := 0
	for mood in SimlishPhrase.EXCLAIM.keys():
		var ex: Array = SimlishPhrase.EXCLAIM[mood]
		var ev: Array = ex[1]
		var ec: Array = ex[2]
		for i in 3000:
			var syl := SimlishPhrase.exclaim(rng, ev, ec)
			exclaim_count += 1
			_words_seen[syl] = true
			longest = maxi(longest, syl.length())
			if syl.length() < SimlishPhrase.MIN_WORD_LEN:
				bad_len += 1
			if SimlishAvoid.is_real(syl):
				bad_real += 1
			for c in syl:
				if not "abcdefghijklmnopqrstuvwxyz".contains(c):
					bad_chars += 1
	if bad_len > 0 or bad_real > 0 or bad_chars > 0:
		_fail("Wörter fehlerhaft (zu kurz %d, echt %d, fremde Zeichen %d)" % [bad_len, bad_real, bad_chars])
		return
	if _words_seen.size() < 2000:
		_fail("Wortschatz zu klein (%d verschiedene Wörter)" % _words_seen.size())
		return
	_ok("Wörter OK (20.000 erzeugt + %d Ausrufe, %d verschiedene, längstes %d Zeichen, keines echt)" % [
		exclaim_count, _words_seen.size(), longest])
	_mark("words")


## (3) Kein echtes Wort im Wortschatz; ganze Sätze bestehen nur aus Simlish.
func _check_real() -> void:
	var hits := 0
	for w in REAL_WORDS:
		if _words_seen.has(w):
			hits += 1
			if hits <= 5:
				print("[P87]   echtes Wort erzeugt: ", w)
	if hits > 0:
		_fail("%d echte Wörter im Simlish-Wortschatz" % hits)
		return
	var bad := 0
	for i in 300:
		var arch: String = BerlinDialogueBank.archetype_ids()[i % 7]
		var ctx: String = BerlinDialogueBank.context_ids()[i % 7]
		var mood: String = BerlinDialogueBank.mood_ids()[i % 6]
		var p := SimlishPhrase.phrase(arch, ctx, mood, 5000 + i)
		if not _looks_simlish(str(p["text"])):
			bad += 1
	if bad > 0:
		_fail("%d von 300 Sätzen sind kein sauberes Simlish" % bad)
		return
	_ok("Keine echten Wörter (%d geprüft) · 300 Sätze sauber" % REAL_WORDS.size())
	_mark("real")


## (4) Determinismus: gleiche Eingabe -> gleicher Satz; andere Seeds -> andere Sätze.
func _check_determinism() -> void:
	var a := SimlishPhrase.phrase("kiez_passant", "idle", "neutral", 42)
	var b := SimlishPhrase.phrase("kiez_passant", "idle", "neutral", 42)
	if str(a["text"]) != str(b["text"]) or str(a["tag"]) != str(b["tag"]):
		_fail("Determinismus verletzt (gleicher Seed, anderer Satz)")
		return
	var diff := 0
	for s in [1, 2, 3, 4, 5, 6]:
		if str(SimlishPhrase.phrase("kiez_passant", "idle", "neutral", s)["text"]) != str(a["text"]):
			diff += 1
	if diff < 5:
		_fail("Seeds erzeugen zu ähnliche Sätze (%d/6 verschieden)" % diff)
		return
	_ok("Determinismus OK (Seed 42 → '%s')" % str(a["text"]))
	_mark("determinism")


## (5) Wortzahl-Vorgaben: min/max und Anlass-Text (nur Länge, kein Inhalt).
func _check_length() -> void:
	var bad := 0
	for i in 40:
		var p := SimlishPhrase.phrase("polizei_berlin", "police", "ansage", 100 + i, "", 5, 7)
		var n: int = p["word_count"]
		if n < 5 or n > 8:
			bad += 1
	var q := SimlishPhrase.phrase("spaeti_besitzer", "idle", "ansage", 5,
		"ein zwei drei vier fünf sechs sieben acht", 3, 12)
	if int(q["word_count"]) < 8 or int(q["word_count"]) > 9:
		bad += 1
	var r := SimlishPhrase.phrase("spaeti_besitzer", "idle", "ansage", 5, "kurz", 4, 9)
	if int(r["word_count"]) < 4 or int(r["word_count"]) > 5:
		bad += 1
	var s := SimlishPhrase.phrase("kiez_passant", "bump", "neutral", 9)
	if int(s["word_count"]) < 2 or int(s["word_count"]) > 4:
		bad += 1
	if bad > 0:
		_fail("Wortzahl-Vorgaben verletzt (%d Fälle)" % bad)
		return
	_ok("Wortzahl OK (min/max, Anlass-Text 8 Wörter → %d, kurzer Anlass → %d)" % [
		int(q["word_count"]), int(r["word_count"])])
	_mark("length")


## (6) Bank-Matrix: 294 Äußerungen, alle Simlish, Dauer endlich, Symbol bekannt.
func _check_matrix() -> void:
	var checked := 0
	var bad := 0
	var symbols := ["", "!!", "!!!", "!?", "~", "»"]
	for arch in BerlinDialogueBank.archetype_ids():
		for ctx in BerlinDialogueBank.context_ids():
			for md in BerlinDialogueBank.mood_ids():
				var u := BerlinDialogueBank.build_utterance(arch, ctx, md, 1234)
				var text := str(u.get("text", ""))
				var dur := float(u.get("duration", 0.0))
				var syl: Array = u.get("syllables", [])
				if not _looks_simlish(text) or text != str(u.get("simlish", "")) \
						or str(u.get("meaning", "")).strip_edges().is_empty() \
						or not is_finite(dur) or dur <= 0.0 or syl.is_empty() \
						or not symbols.has(str(u.get("bubble_tag", "x"))):
					bad += 1
				checked += 1
	if bad > 0:
		_fail("Bank-Matrix: %d von %d Äußerungen fehlerhaft" % [bad, checked])
		return
	_ok("Bank-Matrix OK (%d/294 Äußerungen: Simlish, Dauer endlich, Symbol bekannt)" % checked)
	_mark("matrix")


## (7) Anlass-Text bleibt aus Simlish heraus, erscheint aber separat als Bedeutung.
func _check_custom() -> void:
	var c := BerlinDialogueBank.build_utterance("kiez_passant", "bump", "genervt", 5,
		"Ey, kiek uff de Straße, wa!")
	var text := str(c.get("text", ""))
	var n: int = (text.split(" ", false) as PackedStringArray).size()
	if text.contains("Straße") or text.contains("kiek") or not _looks_simlish(text):
		_fail("Anlass-Text durchgeschlagen: '%s'" % text)
		return
	if n < 4 or n > 6:
		_fail("Wortzahl des Anlasses nicht übernommen (4–6 erwartet, %d)" % n)
		return
	if str(c.get("meaning", "")) != "Ey, kiek uff de Straße, wa!":
		_fail("Authored Klartext fehlt in der Bedeutungszeile: '%s'" % str(c.get("meaning", "")))
		return
	_ok("Anlass-Text OK (Simlish '%s' + separate deutsche Bedeutung)" % text)
	_mark("custom")


## (8) Fraktions-Sprechblasen: Simlish, deterministisch, Stimme vollständig.
func _check_faction() -> void:
	var bad := 0
	var count := 0
	for kind in ["taunt", "greet", "warn", "join"]:
		for id in FactionLib.IDS:
			var line := FactionLib.line(kind, id, 3)
			var again := FactionLib.line(kind, id, 3)
			var spec := FactionLib.voice_spec(kind, id)
			if line == "" or line != again or not _looks_simlish(line) \
					or spec.size() != 3 or not spec.has("archetype"):
				bad += 1
			count += 1
	if FactionLib.line("gibtsnicht", "neo", 0) != "" or not FactionLib.voice_spec("gibtsnicht", "neo").is_empty():
		bad += 1
	if bad > 0:
		_fail("Fraktions-Sprechblasen: %d fehlerhaft" % bad)
		return
	_ok("Fraktions-Sprechblasen OK (%d Kombinationen, z. B. taunt/neo: '%s')" % [
		count, FactionLib.line("taunt", "neo", 3)])
	_mark("faction")


## (9a) Story-Daten: jede Zeile enthält Sprecher, Einstellung und deutschen Dialog.
func _check_story_data() -> void:
	var lines := 0
	var bad := 0
	for c in StorySystem.CONTACTS:
		if not c.has("chapters"):
			continue
		var chapters: Array = c["chapters"]
		for ch in chapters:
			var arr: Array = ch["lines"]
			for line in arr:
				lines += 1
				if (line as Array).size() != 3 or not StorySystem.LINE_MOOD.has(str(line[1])) \
						or str(line[0]) == "" or str(line[2]).strip_edges().is_empty():
					bad += 1
	if bad > 0 or lines < 20:
		_fail("Story-Daten fehlerhaft (%d Zeilen, %d fehlerhaft)" % [lines, bad])
		return
	_ok("Story-Daten OK (%d Zeilen mit verständlichem Dialog)" % lines)
	_mark("story_data")


func _setup_story() -> void:
	_story = StorySystem.new()
	_story.name = "StorySystem"
	add_child(_story)
	_story.start_cutscene("murat", 0)


## (9b) Cutscene: Klartext-Untertitel + Simlish-Anzeige, Stimme läuft, Ende räumt auf.
func _check_story() -> void:
	var vm: Variant = _vm()
	if _story == null or vm == null:
		_fail("Story-System oder VoiceManager fehlt")
		return
	if not Game.cutscene_active or _story.get_line_count() != 4:
		_fail("Cutscene nicht gestartet (aktiv=%s, Zeilen=%d)" % [
			str(Game.cutscene_active), _story.get_line_count()])
		return
	var bad := 0
	var first := _story._text.text
	var expected_first := str(StorySystem.contact_by_id("murat")["chapters"][0]["lines"][0][2])
	var simlish_first := _story._simlish_text.text.replace("SIMLISH · ", "")
	if first != expected_first or not _looks_simlish(simlish_first) \
			or _story._speaker.text != "MURAT":
		bad += 1
	if vm._ui_voice.is_empty():
		bad += 1
	var speakers: Array[String] = []
	for i in 4:
		speakers.append(_story._speaker.text)
		_story.advance()
		if i < 3:
			var next_expected: Array = StorySystem.contact_by_id("murat")["chapters"][0]["lines"][i + 1]
			var next_simlish := _story._simlish_text.text.replace("SIMLISH · ", "")
			if _story._text.text != str(next_expected[2]) or not _looks_simlish(next_simlish):
				bad += 1
	if Game.cutscene_active or not vm._ui_voice.is_empty():
		bad += 1
	if speakers != ["MURAT", "MURAT", "DU", "MURAT"]:
		bad += 1
	if bad > 0:
		_fail("Cutscene fehlerhaft (Untertitel/Stimme/Reihenfolge/Ende)")
		return
	_ok("Cutscene OK (4 deutsche Untertitel + Simlish-Anzeige, Stimme lief, Ende räumte auf)")
	_mark("story")


func _on_started(channel: String, tag: String, text: String, meaning: String) -> void:
	_radio_events.append({"channel": channel, "tag": tag, "text": text, "meaning": meaning})


## (10) Funk-Durchsagen: Simlish-Audio/-Zeile plus separate Klartext-Bedeutung.
func _check_radio() -> void:
	var vm: Variant = _vm()
	if vm == null:
		_fail("VoiceManager fehlt")
		return
	var radio: Variant = vm.get_radio_system()
	if not radio.broadcast_started.is_connected(_on_started):
		radio.broadcast_started.connect(_on_started)
	radio.stop_all()
	radio.clear_queue()
	_radio_events.clear()
	var cases := [
		["police", "", "Leitstelle: Alle Einheiten — Alex, bitte melden.", "PoliceDispatch", 5, 8],
		["transit", "", "Zurückbleiben bitte! Nächster Halt: Kottbusser Tor.", "TransitPA", 6, 10],
		["car_radio", "traffic", "Achtung, alle Autofahrer: AVUS total gesperrt.", "CarRadio", 5, 8],
	]
	var bad := 0
	var shown := ""
	for kind in RadioLines.WORDS.keys():
		if RadioLines.meaning_for(str(kind)).strip_edges().is_empty():
			bad += 1
	if not RadioLines.meaning_for("transit", "", "M10").contains("M10"):
		bad += 1
	for c in cases:
		var id: Variant = vm.broadcast_radio(str(c[0]), str(c[1]), str(c[2]), 0)
		if int(id) < 0 or radio.current_channel() != str(c[3]) or _radio_events.is_empty():
			bad += 1
			continue
		var ev: Dictionary = _radio_events[_radio_events.size() - 1]
		var text := str(ev.get("text", ""))
		var n := (text.split(" ", false) as PackedStringArray).size()
		if not _looks_simlish(text) or text.contains("Leitstelle") or text.contains("Halt") \
				or text.contains("AVUS") or n < int(c[4]) or n > int(c[5]) \
				or str(ev.get("meaning", "")) != str(c[2]):
			bad += 1
		shown = text
		radio.stop_all()
		radio.clear_queue()
	if bad > 0:
		_fail("Funk-Durchsagen fehlerhaft (%d von 3)" % bad)
		return
	_ok("Funk-Durchsagen OK (Simlish-Audio + separate deutsche Bedeutung; z. B. '%s')" % shown)
	_mark("radio")


## (11) Nicht-räumliche Stimme (Cutscene/Telefon): Text + Dauer, stop_ui räumt auf.
func _check_ui() -> void:
	var vm: Variant = _vm()
	if vm == null:
		_fail("VoiceManager fehlt")
		return
	var said: Dictionary = vm.say_ui("spaeti_besitzer", "idle", "neutral", 7, 4, 6)
	var text := str(said.get("text", ""))
	if said.is_empty() or not _looks_simlish(text) or float(said.get("duration", 0.0)) <= 0.0:
		_fail("say_ui lieferte nichts Brauchbares (%s)" % str(said))
		return
	vm.stop_ui()
	if not vm._ui_voice.is_empty():
		_fail("stop_ui räumte nicht auf")
		return
	_ok("UI-Stimme OK ('%s', %.2f s)" % [text, float(said.get("duration", 0.0))])
	_mark("ui")


func _setup_npcs() -> void:
	_npc = NpcAI.new()
	_npc.name = "P87Npc"
	add_child(_npc)
	_npc.set_physics_process(false)
	_npc_police = NpcAI.new()
	_npc_police.name = "P87Polizei"
	_npc_police.is_police = true
	add_child(_npc_police)
	_npc_police.set_physics_process(false)


## (12) NPC-Sprechblase: _say() erzeugt Simlish + verständliche Einordnung.
func _check_npc() -> void:
	var vm: Variant = _vm()
	if vm == null or _npc == null or _npc_police == null:
		_fail("NPC oder VoiceManager fehlt")
		return
	var ctrl: Variant = vm.get_bubble_controller()
	_npc._say("bump")
	var t1 := str(ctrl.bubble_text_for(_npc))
	_npc_police._say("ordnungsamt")
	var t2 := str(ctrl.bubble_text_for(_npc_police))
	var m1 := str(ctrl.bubble_meaning_for(_npc))
	var m2 := str(ctrl.bubble_meaning_for(_npc_police))
	if not _looks_simlish(t1) or not _looks_simlish(t2) or m1.is_empty() or m2.is_empty():
		_fail("NPC-Sprechblasen brauchen Simlish + Bedeutung ('%s'/'%s' · '%s'/'%s')" % [t1, t2, m1, m2])
		return
	_ok("NPC-Sprechblasen OK (Simlish + verständliche Einordnung)")
	_mark("npc")
	_npc.queue_free()
	_npc_police.queue_free()


## (13) Aufräumen: Sprecher, die despawnen, hinterlassen keine Stimme/Blase.
func _check_cleanup() -> void:
	var vm: Variant = _vm()
	if vm == null:
		_fail("VoiceManager fehlt")
		return
	var ctrl: Variant = vm.get_bubble_controller()
	var voices := int(vm.get_active_voice_count())
	var bubbles := int(ctrl.get_active_count())
	if voices != 0 or bubbles != 0:
		_fail("Nach Sprecher-Despawn hängen geblieben (Stimmen %d, Blasen %d)" % [voices, bubbles])
		return
	_ok("Aufräumen OK (despawnte Sprecher hinterlassen keine Stimme und keine Blase)")
	_mark("cleanup")


## (14) SoundLib: 43 Clips, davon 7 nahtlose Schleifen (Motor, Sirene).
func _check_audio() -> void:
	var ids: Array = SoundLib.IDS
	if ids.size() != 43 or SoundLib.LOOP_IDS.size() != 7:
		_fail("SoundLib.IDS != 43 (%d) oder LOOP_IDS != 7 (%d)" % [ids.size(), SoundLib.LOOP_IDS.size()])
		return
	var built := SoundLib.build_all()
	if built.size() != 43:
		_fail("build_all() != 43 Streams (%d)" % built.size())
		return
	var bad := 0
	var loop_bytes := 0
	for id in ids:
		var s: Variant = built.get(id)
		if not (s is AudioStreamWAV):
			bad += 1
			continue
		var wav := s as AudioStreamWAV
		var samples := int(float(wav.data.size()) * 0.5)
		if wav.mix_rate != 22050 or samples <= 0 or wav.format != AudioStreamWAV.FORMAT_16_BITS or wav.stereo:
			bad += 1
			continue
		if SoundLib.LOOP_IDS.has(id):
			loop_bytes += wav.data.size()
			if wav.loop_mode != AudioStreamWAV.LOOP_FORWARD or wav.loop_end != samples:
				bad += 1
		elif wav.loop_mode != AudioStreamWAV.LOOP_DISABLED:
			bad += 1
		# Nicht still: mittlerer Betrag muss deutlich > 0 sein.
		var sum := 0
		var count := 0
		for i in range(0, samples, 97):
			sum += absi(wav.data.decode_s16(i * 2))
			count += 1
		if count == 0 or float(sum) / float(count) < 300.0:
			bad += 1
	# Nahtlos: der Schritt am Loop-Punkt darf nicht größer sein als die
	# größten Schritte innerhalb des Clips.
	var jump_bad := 0
	for id in SoundLib.LOOP_IDS:
		var wav := built[id] as AudioStreamWAV
		var n := int(float(wav.data.size()) * 0.5)
		var max_step := 0
		var prev := wav.data.decode_s16(0)
		for i in range(1, n):
			var v := wav.data.decode_s16(i * 2)
			max_step = maxi(max_step, absi(v - prev))
			prev = v
		var wrap := absi(wav.data.decode_s16(0) - prev)
		if wrap > int(float(max_step) * 1.5) + 200:
			jump_bad += 1
	if bad > 0 or jump_bad > 0:
		_fail("SoundLib Phase 87: %d Clips fehlerhaft, %d Schleifen springen am Loop-Punkt" % [bad, jump_bad])
		return
	_ok("SoundLib OK (43 Clips, 7 nahtlose Schleifen mit %.0f KB PCM)" % [loop_bytes / 1024.0])
	_mark("audio")


## (15) Dauerschall: Loop-Budget, Vorrang-Verdrängung, VehicleAudio.
func _check_audio_loop() -> void:
	var snd := get_node_or_null("/root/Sound")
	if snd == null:
		_fail("Sound-Autoload fehlt")
		return
	var bad := 0
	var holder := Node3D.new()
	holder.name = "P87LoopHolder"
	add_child(holder)
	var far := Node3D.new()
	far.name = "P87LoopFar"
	add_child(far)
	far.global_position = Vector3(500.0, 0.0, 0.0)
	var start := int(snd.get_loop_count())
	# Motor aus → kein Loop.
	var va := VehicleAudio.new(holder, "engine_car")
	va.tick(0.016, false, 0.0, 0.0)
	if va.is_engine_playing() or int(snd.get_loop_count()) != start:
		bad += 1
	# Motor an: Loop hängt am Fahrzeug, Tonhöhe/Lautstärke folgen Drehzahl/Last.
	va.tick(0.016, true, 0.0, 0.0)
	if not va.is_engine_playing() or absf(va.get_engine_pitch() - VehicleAudio.ENGINE_MIN_PITCH) > 0.01 \
			or absf(va.get_engine_db() - VehicleAudio.ENGINE_IDLE_DB) > 0.01:
		bad += 1
	va.tick(0.016, true, 1.0, 1.0)
	if not va.is_engine_playing() or absf(va.get_engine_pitch() - VehicleAudio.ENGINE_MAX_PITCH) > 0.01 \
			or absf(va.get_engine_db() - VehicleAudio.ENGINE_LOAD_DB) > 0.01:
		bad += 1
	# Budget: MAX_LOOPS ist voll, ein weiterer nicht-prioritärer Loop wird
	# abgelehnt, ein prioritärer (Sirene) verdrängt den fernsten.
	var made := 0
	for i in Sound.MAX_LOOPS - 1:
		if snd.attach_loop("engine_car", far, -20.0, 60.0, false) != null:
			made += 1
	if made != Sound.MAX_LOOPS - 1 or int(snd.get_loop_count()) != Sound.MAX_LOOPS:
		bad += 1
	if snd.attach_loop("engine_car", far, -20.0, 60.0, false) != null:
		bad += 1
	var prio: Variant = snd.attach_loop("siren", holder, -5.0, 160.0, true)
	if prio == null or int(snd.get_loop_count()) != Sound.MAX_LOOPS:
		bad += 1
	# Sirene am Fahrzeug.
	va.siren(true)
	if not va.is_siren_playing() or int(snd.get_loop_count()) != Sound.MAX_LOOPS:
		bad += 1
	va.siren(false)
	if va.is_siren_playing():
		bad += 1
	# Hupe/Reifen/Türen: Ereignis-Zähler + Cooldown.
	va.horn(true, 0.016)
	va.horn(true, 0.016)
	if va.horn_count() != 1:
		bad += 1
	va.tick(1.0, true, 0.5, 0.5)   # Cooldowns laufen ab
	va.horn(true, 0.016)
	if va.horn_count() != 2:
		bad += 1
	va.skid(true, 1.0, 0.016)
	va.skid(true, 1.0, 0.016)
	if va.skid_count() != 1 or not va.is_skidding():
		bad += 1
	va.skid(false, 1.0, 0.016)
	if va.is_skidding():
		bad += 1
	va.door(true)
	va.door(false)
	if va.door_count() != 2:
		bad += 1
	# stop_all: Motor und Sirene verstummen.
	va.stop_all()
	if va.is_engine_playing() or va.is_siren_playing():
		bad += 1
	# Die restlichen Loops hängen an den Zielen und werden mit ihnen
	# freigegeben — _check_audio_hooks prüft, dass nichts hängen bleibt.
	holder.queue_free()
	far.queue_free()
	if bad > 0:
		_fail("Dauerschall: %d Prüfungen fehlgeschlagen" % bad)
		return
	_ok("Dauerschall OK (Budget %d, Vorrang verdrängt, Tonhöhe %.2f→%.2f, Hupe/Reifen/Türen)" % [
		Sound.MAX_LOOPS, VehicleAudio.ENGINE_MIN_PITCH, VehicleAudio.ENGINE_MAX_PITCH])
	_mark("audio_loop")


## Wartet, bis alle einmaligen Clips ausgelaufen sind (Pool wieder frei).
func _wait_sound_idle(snd: Node, max_ms: int = 3000) -> void:
	var t0 := Time.get_ticks_msec()
	while int(snd.get("_live")) > 0 and Time.get_ticks_msec() - t0 < max_ms:
		await get_tree().process_frame


## (16) Ereignis-Sounds + Aufräumen: freigegebene Fahrzeuge hinterlassen
## keine Loops; alle Phase-87-Clips laufen über die Sound-API.
func _check_audio_hooks() -> void:
	var snd := get_node_or_null("/root/Sound")
	if snd == null:
		_fail("Sound-Autoload fehlt")
		_finish_soon()
		return
	var bad := 0
	if int(snd.get_loop_count()) != 0:
		bad += 1   # Loops freigegebener Ziele müssen verschwinden
	await _wait_sound_idle(snd)
	var c0: Dictionary = snd.get_play_counts()
	snd.play_reload()
	snd.play_empty_click()
	snd.play_melee_swing(Vector3.ZERO)
	snd.play_horn(Vector3.ZERO)
	snd.play_tire_screech(Vector3.ZERO, 0.5)
	snd.play_door(Vector3.ZERO, true)
	snd.play_door(Vector3.ZERO, false)
	snd.play_train_door(Vector3.ZERO)
	var c1: Dictionary = snd.get_play_counts()
	for id in ["reload", "empty_click", "melee_swing", "horn", "tire_screech",
			"door_open", "door_close", "train_door"]:
		if int(c1.get(id, 0)) != int(c0.get(id, 0)) + 1:
			bad += 1
	if bad > 0:
		_fail("Ereignis-Sounds/Aufräumen: %d Prüfungen fehlgeschlagen (Loops %d)" % [
			bad, int(snd.get_loop_count())])
		_finish_soon()
		return
	_ok("Ereignis-Sounds OK (8 Clips über die Sound-API, keine hängen gebliebenen Loops)")
	_mark("audio_hooks")
	_finish_soon()


func _finish_soon() -> void:
	_finish_at = _frames + 2


func _finish() -> void:
	for id in CHECKS:
		if not _done.has(id):
			_fail("Check nicht abgeschlossen: %s" % id)
	if _failures.is_empty():
		print("[P87] PASS — alle %d Checks grün" % CHECKS.size())
		get_tree().quit(0)
	else:
		print("[P87] FAIL — %d Fehler" % _failures.size())
		get_tree().quit(1)
