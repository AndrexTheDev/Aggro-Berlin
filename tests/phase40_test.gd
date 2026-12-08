extends Node
## ============================================================
## Phase-40-Headless-Test: „Panik-Schrei“ (Panic voice, Sound 15; seit Phase 42: Clips 16–19, seit Phase 61: Clips 20–22, seit Phase 69: Clips 23–28, seit Phase 87: Clips 29–43)
##  (A) SoundLib-Kontrakt: 43 Clips inkl. „scream“ (22050 Hz mono,
##      Länge 0,95 s, nicht still), Gesamtumfang aller PCM-Daten.
##  (B) Sound-Autoload: get_stream("scream"), play_scream-Cooldown —
##      erster Schrei true, sofortiger zweiter false, Zähler +1;
##      Cooldown abgelaufen (Feld zurückgesetzt) → nächster Schrei true.
##  (C) Integration Arena (y=400): danger_event < 45 m → Zivilist PANIK
##      + Schrei-Zähler +1; 47,5-m-NPC bleibt ruhig; Gang ignoriert;
##      Polizei ohne Wanted ignoriert.
##  (D) Cooldown-Gesamtprobe: nach manuellem Ablauf exakt +1 Zähler;
##      unmittelbarer Nachruf wird unterdrückt.
##  (E) Silence-Probe: Danger-Burst an Gang zieht nur den Zivilisten
##      mit (exakt 1 Schrei), nicht Gang/Polizei → +1, nicht +2.
##  (F) Systeme intakt + iGPU-Gesetz + GitHub-Budget.
## Start: godot --headless --path . res://tests/phase40_test.tscn
## ============================================================

var _frames: int = 0
var _world: Node = null
var _player: PlayerController = null
var _failures: Array[String] = []

const ARENA_Y := 400.0   # synthetische Test-Arena weit über der Welt (isoliert)

var _arena: Node3D = null
var _civ_a: NpcAI = null      # 38 m < 45 → direkte Panik + Schrei
var _civ_b: NpcAI = null      # 47,5 m > 45 → ALLTAG
var _gang: NpcAI = null       # 45 m-Zone, Gang → immun, still
var _police: NpcAI = null     # Wanted 0 → ALLTAG, still
var _src := Vector3(0.0, ARENA_Y + 0.1, 0.0)

func _ready() -> void:
	print("[P40] Lade Open World …")
	_world = load("res://scenes/world/world.tscn").instantiate()
	add_child(_world)


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P40] FAIL: ", msg)


func _ok(msg: String) -> void:
	print("[P40] ", msg)


func _process(_delta: float) -> void:
	_frames += 1
	match _frames:
		10: _check_soundlib_contract()
		14: _setup_arena()
		18: _emit_source()
		26: _check_panic_and_scream()
		32: _check_immediate_throttle()
		38: _expire_cooldown_and_play()
		46: _gang_police_silence()
		80: _check_systems_intact()
		88: _check_igpu_law()
		96: _check_github_budget()
		104: _finish()


## (A) SoundLib: reine Synthese — Kontrakt ohne Welt.
func _check_soundlib_contract() -> void:
	var ids: Array = SoundLib.IDS
	if ids.size() != 43:
		_fail("SoundLib.IDS != 43 (%d)" % ids.size())
	else:
		_ok("SoundLib.IDS=43 OK (inkl. scream, ui_click, coin_in, register, mission_pass, splash, explosion_underwater, grenade_throw P61, heartbeat/tinnitus/breath P69, Motor/Sirene/Hupe/Türen P87)")
	if not ids.has("scream"):
		_fail("scream fehlt in IDS")
	var built := SoundLib.build_all()
	if built.size() != 43:
		_fail("build_all() != 43 Streams (%d)" % built.size())
	var scream: Variant = built.get("scream")
	if not (scream is AudioStreamWAV):
		_fail("scream kein AudioStreamWAV")
	else:
		var wav := scream as AudioStreamWAV
		var n := wav.data.size()
		if wav.mix_rate != 22050:
			_fail("scream: mix_rate %d != 22050" % wav.mix_rate)
		if n < 40000:
			_fail("scream PCM zu kurz (%d Bytes) — Synthese fehlgeschlagen?" % n)
		else:
			# Nicht still: mittlerer Betrag muss deutlich > 0 sein.
			var peak := 0
			var sum := 0
			for i in n / 100:
				var v := wav.data.decode_s16(i * 2 * 100)
				var a := absi(v)
				sum += a
				if a > peak:
					peak = a
			var avg := float(sum) / float(n / 100)
			if avg < 500.0:
				_fail("scream praktisch still (avg sample %.1f)" % avg)
			else:
				_ok("scream OK (0,95 s, 22050 Hz, %d B PCM, avg=%.0f peak=%d)" % [n, avg, peak])
	var total := 0
	for id in ids:
		var s: Variant = built.get(id)
		if s is AudioStreamWAV:
			total += (s as AudioStreamWAV).data.size()
	_ok("Gesamtumfang PCM: %.1f KB (43 Clips)" % [total / 1024.0])


func _setup_arena() -> void:
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	_arena = Node3D.new()
	_arena.name = "P40Arena"
	_arena.position = Vector3(0.0, ARENA_Y, 0.0)
	add_child(_arena)
	var floor_body := StaticBody3D.new()
	var cshape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80.0, 1.0, 120.0)
	cshape.shape = box
	cshape.position = Vector3(0.0, -0.5, 25.0)
	floor_body.add_child(cshape)
	_arena.add_child(floor_body)

	_civ_a = NpcAI.new()
	_civ_a.name = "P40CivA"
	_civ_a.position = Vector3(0.0, 0.1, 38.0)
	_arena.add_child(_civ_a)

	_civ_b = NpcAI.new()
	_civ_b.name = "P40CivB"
	_civ_b.position = Vector3(0.0, 0.1, 47.5)
	_arena.add_child(_civ_b)

	_gang = NpcAI.new()
	_gang.name = "P40Gang"
	_gang.is_gang = true
	_gang.position = Vector3(4.0, 0.1, 38.5)
	_arena.add_child(_gang)

	_police = NpcAI.new()
	_police.name = "P40Police"
	_police.is_police = true
	_police.position = Vector3(0.0, 0.1, 30.0)
	_arena.add_child(_police)
	print("[P40] Szene bereit (A 38 m; B 47,5 m; Gang 4 m versetzt; Polizei 30 m)")


func _emit_source() -> void:
	Game.emit_danger(_src, true)


func _sound() -> Node:
	return get_node_or_null("/root/Sound")


func _counts() -> Dictionary:
	var s := _sound()
	if s == null:
		return {}
	return s.call("get_play_counts")


func _scream_count() -> int:
	return int(_counts().get("scream", 0))


func _check_panic_and_scream() -> void:
	if _civ_a == null:
		_fail("Setup fehlgeschlagen")
		return
	if _civ_a.get_state() == NpcAI.State.PANIK or _civ_a.get_state() == NpcAI.State.FLUCHT:
		_ok("Direkte Panik OK (A in 38 m)")
	else:
		_fail("A nicht in Panik (state=%d)" % _civ_a.get_state())
	if _civ_b.get_state() == NpcAI.State.ALLTAG:
		_ok("45-m-Cutoff OK (B in 47,5 m)")
	else:
		_fail("B in Panik obwohl > 45 m (state=%d)" % _civ_b.get_state())
	if _scream_count() < 1:
		_fail("Kein Schrei gezählt nach PANIK-Eintritt (scream=%d)" % _scream_count())
	else:
		_ok("Panik-Schrei gespielt OK (scream ×%d)" % _scream_count())


func _check_immediate_throttle() -> void:
	var s := _sound()
	if s == null:
		_fail("Sound-Autoload fehlt")
		return
	var before := _scream_count()
	var played: Variant = s.call("play_scream", Vector3(0.0, ARENA_Y, 0.0))
	if bool(played):
		_fail("play_scream innerhalb des Cooldowns spielte trotzdem ab")
	else:
		_ok("Globaler Cooldown OK (sofortiger Nachruf unterdrückt)")
	var after := _scream_count()
	if after != before:
		_fail("Cooldown-Nachruf erhöhte den Zähler (%d -> %d)" % [before, after])


func _expire_cooldown_and_play() -> void:
	var s := _sound()
	if s == null:
		_fail("Sound-Autoload fehlt")
		return
	# Abgelaufenen Cooldown simulieren: internes Feld zurücksetzen.
	s.set("_scream_next_usec", 0)
	var before := _scream_count()
	var played: Variant = s.call("play_scream", Vector3(0.0, ARENA_Y, 0.0))
	if not bool(played):
		_fail("play_scream nach Ablauf des Cooldowns spielte NICHT ab")
	var delta := _scream_count() - before
	if delta != 1:
		_fail("Zählerschritt nach Ablauf != 1 (%d -> %d)" % [before, before + delta])
	else:
		_ok("Re-Arming nach Ablauf OK (scream ×%d)" % _scream_count())
	# Unmittelbarer zweiter Aufruf muss wieder unterdrückt werden.
	var before2 := _scream_count()
	var played2: Variant = s.call("play_scream", Vector3(0.0, ARENA_Y, 0.0))
	if bool(played2):
		_fail("Zweiter Schrei direkt hintereinander spielte ab")
	elif _scream_count() != before2:
		_fail("Zweiter Schrei erhöhte den Zähler ungespielt")
	else:
		_ok("Cooldown re-armiert OK (1 Schrei pro 1,5 s)")


func _gang_police_silence() -> void:
	var s := _sound()
	if s == null:
		_fail("Sound-Autoload fehlt")
		return
	# Cooldown aus, Danger exakt auf den Gang setzen: B (9,4 m entfernt)
	# geht in Panik — der Gang selbst darf NICHT schreien und NICHT in
	# Panik geraten. Polizei (Wanted 0) ebenfalls still und ALLTAG.
	s.set("_scream_next_usec", 0)
	var before := _scream_count()
	Game.emit_danger(Vector3(4.0, ARENA_Y + 0.1, 38.5), true)
	var after := _scream_count()
	if _gang.get_state() != NpcAI.State.ALLTAG:
		_fail("Gang geriet in Panik (state=%d)" % _gang.get_state())
	else:
		_ok("Gang immun OK (ALLTAG trotz Danger im 45-m-Radius)")
	if _police.get_state() != NpcAI.State.ALLTAG:
		_fail("Polizei ohne Wanted verließ ALLTAG (state=%d)" % _police.get_state())
	else:
		_ok("Polizei ohne Wanted still OK")
	if after - before != 1:
		_fail("Silence-Probe: exakt 1 Schrei erwartet (Zivilist B), %d -> %d" % [before, after])
	else:
		_ok("Silence-Probe OK (+1 Schrei von B; Gang/Polizei lautlos)")


## (F) Systeme intakt: Destruction + Gore.
func _check_systems_intact() -> void:
	var destr := get_node_or_null("/root/Destruction")
	if destr == null or not destr.has_method("get_structure_count"):
		_fail("Destruction-System fehlt")
		return
	if int(destr.call("get_structure_count")) <= 0:
		_fail("Keine zerstörbaren Strukturen (Kiez-Mod)")
		return
	if get_node_or_null("/root/Gore") == null:
		_fail("Gore-Autoload fehlt")
		return
	_ok("Systeme intakt OK (Destruction: %d Strukturen, Gore da)" % int(destr.call("get_structure_count")))


## (H) iGPU-Gesetz: kein SSR/SDFGI/SSAO.
func _check_igpu_law() -> void:
	var env: Environment = null
	var we := _world.find_children("*", "WorldEnvironment", true, false)
	if not we.is_empty():
		env = we[0].environment
	if env != null and (env.ssr_enabled or env.sdfgi_enabled or env.ssao_enabled):
		_fail("iGPU-Gesetz verletzt: SSR/SDFGI/SSAO aktiv")
		return
	_ok("iGPU-Gesetz OK (kein SSR/SDFGI/SSAO; Audio CPU-only synthesis)")


func _check_github_budget() -> void:
	var stat := _walk("res://")
	var total: int = stat[0]
	var maxf: int = stat[1]
	if maxf > 100 * 1024 * 1024:
		_fail("Datei > 100 MB (GitHub-Block): %.1f MB" % (maxf / 1048576.0))
		return
	if total > 1024 * 1024 * 1024:
		_fail("Repo > 1 GB: %.2f MiB" % (total / 1048576.0))
		return
	_ok("GitHub-Budget OK (Repo %.2f MiB < 1 GB, größte Datei %.2f MB < 100 MB)" % [total / 1048576.0, maxf / 1048576.0])


func _walk(path: String) -> Array:
	var total := 0
	var maxf := 0
	var d := DirAccess.open(path)
	if d == null:
		return [0, 0]
	d.list_dir_begin()
	var f := d.get_next()
	while f != "":
		if f.begins_with("."):
			f = d.get_next()
			continue
		var p := path.path_join(f)
		if d.current_is_dir():
			var sub := _walk(p)
			total += int(sub[0])
			maxf = maxi(maxf, int(sub[1]))
		else:
			var sz := FileAccess.get_size(p)
			total += sz
			maxf = maxi(maxf, sz)
		f = d.get_next()
	d.list_dir_end()
	return [total, maxf]


func _finish() -> void:
	if _failures.is_empty():
		print("[P40] PASS — alle Checks grün (Panik-Schrei: Synthese, Cooldown, Verdrahtung, Gang/Polizei lautlos)")
		get_tree().quit(0)
	else:
		print("[P40] FAIL — %d Fehler" % _failures.size())
		get_tree().quit(1)
