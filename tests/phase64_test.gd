## Phase-64-Headless-Test: Berliner Lip-Sync (Visme-Engine) + Persoenlichkeit
## ------------------------------------------------------------
## (A) Visme-Klassifikation der Simlish-Silben (Vokal-Gruppen).
## (B) face_start_lipsync -> Lipsync aktiv, boca schwingt, endet sauber.
## (C) Stop-Handshake: face_stop_lipsync() bricht den Lauf ab.
## (D) BerlinDialogueBank.simlish_syllables deterministisch (gleiches Seed,
##     gleiche Folge) + Ambient-Plapper-Texte vorhanden.
## (E) NpcDummy-Persoenlichkeit (archetype->PERSONALITIES), Tod-Bias.
## (F) Lipsync-Handshake Dummy->Rig (GLB): Start/aktiv/Stopp.
## Start: godot --headless --path . res://tests/phase64_test.tscn
## ============================================================
extends Node

var _frame := 0
var _failures: Array[String] = []
var _rig: GLBHumanoidRig = null
var _dummy: NpcDummy = null


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P64] FAIL: ", msg)


func _ok(msg: String) -> void:
	print("[P64] ", msg)


func _ready() -> void:
	_rig = GLBHumanoidRig.new()
	if not _rig.setup("bento"):
		_fail("Test-Rig (bento) konnte nicht geladen werden")
	else:
		add_child(_rig)


func _process(_delta: float) -> void:
	_frame += 1
	match _frame:
		10: _check_viseme_table()
		20: _check_lipsync_runs()
		40: _check_lipsync_ends()
		50: _check_lipsync_stop()
		60: _check_simlish_determinism()
		70: _check_personality()
		80: _check_dummy_handshake()
		90: _finish()


## (A) Silbenklasse -> Visme (Diphthonge vor Vokalen, Fallback Konsonant).
func _check_viseme_table() -> void:
	var cases := {
		"na": "a", "da": "a", "bi": "i", "ki": "i", "nu": "u", "mu": "u",
		"do": "o", "po": "o", "te": "e", "re": "e",
		"nei": "ei", "kei": "ei", "nau": "au", "mau": "au", "keu": "eu",
		"br": "c",
	}
	for syl in cases:
		var got: String = _rig._viseme_class(str(syl))
		if got != cases[syl]:
			_fail("Visme-Klassifikation %s -> %s (erwartet %s)" % [syl, got, cases[syl]])
			return
	for key in _rig.VISEME_TABLE:
		var entry: Dictionary = _rig.VISEME_TABLE[key]
		for shape in ["boca", "sorriso", "franze", "sobrancelha"]:
			var v := float(entry.get(shape, -1.0))
			if v < -0.001 or v > 1.0:
				_fail("Visme-Tabelle %s[%s] ausserhalb 0..1 (%.2f)" % [key, shape, v])
				return
	_ok("Visme-Klassifikation OK (%d Faelle, Tabelle im Bereich)" % cases.size())


## (B) Lipsync laeuft: aktiv, boca oeffnet/schliesst.
func _check_lipsync_runs() -> void:
	if _rig == null:
		return
	_rig.set_face_expression("neutral")
	var syl := ["na", "bi", "nu", "do", "te", "keu"]
	_rig.face_start_lipsync(syl, 0.6, 7)
	if not _rig.lipsync_active():
		_fail("face_start_lipsync setzt lipsync_active() nicht")
		return
	var lo := 9.0
	var hi := 0.0
	for i in 12:
		_rig.update_face(1.0 / 30.0)
		var v := _rig.get_face_weight("boca")
		lo = minf(lo, v)
		hi = maxf(hi, v)
	if hi - lo < 0.03:
		_fail("Lipsync-Huellkurve oszilliert nicht (spread=%.3f)" % (hi - lo))
		return
	if hi < 0.10:
		_fail("Lipsync oeffnet den Mund nicht (peak boca=%.2f)" % hi)
		return
	_ok("Lip-Sync laeuft OK (boca %.2f..%.2f)" % [lo, hi])


## (B) Nach Ablauf der Dauer: lipsync_active() = false.
func _check_lipsync_ends() -> void:
	if _rig == null:
		return
	for i in 40:
		_rig.update_face(1.0 / 30.0)
	if _rig.lipsync_active():
		_fail("Lipsync nach Ablauf der Dauer nicht deaktiviert")
		return
	_ok("Lip-Sync endet selbsttaetig (Dauer abgelaufen)")


## (C) Stop-Handshake.
func _check_lipsync_stop() -> void:
	if _rig == null:
		return
	_rig.face_start_lipsync(["na", "na", "na"], 5.0, 3)
	_rig.update_face(1.0 / 30.0)
	_rig.face_stop_lipsync()
	if _rig.lipsync_active():
		_fail("face_stop_lipsync() deaktiviert den Lauf nicht")
		return
	_ok("Lip-Sync Stop-Handshake OK")


## (D) Simlish: deterministisch (gleiches Seed -> gleiche Folge).
func _check_simlish_determinism() -> void:
	var a: Array = BerlinDialogueBank.simlish_syllables("na mensch wie gehts denn so", 42)
	var b: Array = BerlinDialogueBank.simlish_syllables("na mensch wie gehts denn so", 42)
	if a.is_empty():
		_fail("simlish_syllables lieferte leere Folge")
		return
	if str(a) != str(b):
		_fail("simlish_syllables nicht deterministisch: %s vs %s" % [a, b])
		return
	# Phase 87: Es gibt keine Klartext-Tabelle mehr — Anlass-Texte steuern
	# nur noch die Wortzahl, die Silben sind immer erfundenes Simlish.
	var texte := ["na mensch wie gehts denn so", "Ey, kiek uff de Straße, wa!", "kurz"]
	for t in texte:
		var syl: Array = BerlinDialogueBank.simlish_syllables(t, 1)
		if syl.is_empty():
			_fail("Anlass-Text erzeugt keine Silben: '%s'" % t)
			return
		for s in syl:
			if not str(s).is_valid_identifier() or str(s).length() < 2:
				_fail("Ungültige Silbe '%s' (Anlass '%s')" % [str(s), t])
				return
	_ok("Simlish deterministisch + Anlass-Texte verwertbar (%d Texte)" % texte.size())


## (E) Persoenlichkeit: Archetyp->Trait + Tod-Bias.
func _check_personality() -> void:
	if not NpcDummy.PERSONALITIES.has("polizei"):
		_fail("PERSONALITIES ohne 'polizei'")
		return
	var p: Dictionary = NpcDummy.PERSONALITIES["penner"]
	if int(p.get("nerve", 0)) != 8 or str(p.get("death_bias")) != "slump":
		_fail("Penner-Trait unerwartet: %s" % str(p))
		return
	_dummy = NpcDummy.new()
	_dummy.archetype = "penner"
	add_child(_dummy)
	if _dummy.personality_death_bias() != "slump":
		_fail("Dummy-Tod-Bias = %s (erwartet slump)" % _dummy.personality_death_bias())
		return
	if int(_dummy.get_personality().get("nerve", -1)) != 8:
		_fail("Dummy-Persoenlichkeit nicht aus archetype gebaut")
		return
	_ok("Persoenlichkeit OK (penner: nerve=8, death_bias=slump)")


## (F) Handshake Dummy->Rig (GLB): Start/aktiv/Stop.
func _check_dummy_handshake() -> void:
	if _dummy == null:
		_fail("Dummy fehlt")
		return
	if not _dummy.get_rig().is_glb():
		_ok("Handshake uebersprungen (prozedurales Rig)")
		return
	_dummy.start_lipsync(["na", "do", "ke"], 1.0, 11)
	var rig := _dummy.get_rig()
	if not rig.lipsync_active():
		_fail("Dummy->Rig Handshake: lipsync_active() = false")
		return
	_dummy.stop_lipsync()
	if rig.lipsync_active():
		_fail("Dummy->Rig Stop-Handshake wirkungslos")
		return
	_ok("Dummy->Rig Lip-Sync-Handshake OK")


func _finish() -> void:
	if _failures.is_empty():
		print("[P64] Alle Phase-64-Checks bestanden.")
		get_tree().quit(0)
	else:
		print("[P64] %d Fehler." % _failures.size())
		get_tree().quit(1)
