extends Node
## ============================================================
## Phase-41-Headless-Test: „Panik-Intensität ∝ Opferzahl"
##  (A) 0–1 Opfer in 25 m → Intensität 1 (Solo-Panik unverändert).
##  (B) 2–3 Opfer → Intensität 2.
##  (C) ≥ 4 Opfer → Intensität 3.
##  (D) Intensität wirkt: FLUCHT-Geschwindigkeit 4,5 / 5,25 / 6,0 m/s.
##  Hinweis: der FLUCHT-Decay (> 40 m vom Gefahrenpunkt → ALLTAG) greift
##  beim ersten Tick — Test-NPCs MÜSSEN < 40 m von der Gefahr starten,
##  sonst sind sie nach dem PANIK-Dwell bereits „in Sicherheit“ (ALLTAG).
##  (E) Gang/Polizei bleiben ALLTAG (kein PANIK-Pfad) — lautlos.
##  (F) Nach ALLTAG-Rückkehr ist Intensität zurückgesetzt auf 1.
##  (G) Systeme intakt + iGPU-Gesetz + GitHub-Budget.
## Start: godot --headless --path . res://tests/phase41_test.tscn
## ============================================================

var _frames: int = 0
var _world: Node = null
var _player: PlayerController = null
var _failures: Array[String] = []

const ARENA_Y := 400.0   # synthetische Test-Arena weit über der Welt (isoliert)

var _arena: Node3D = null
var _civ_a: NpcAI = null   # ohne Opfer → Intensität 1
var _civ_b: NpcAI = null   # 2 Opfer in 25 m → Intensität 2
var _civ_c: NpcAI = null   # 4 Opfer in 25 m → Intensität 3
var _gang: NpcAI = null    # 4 Opfer in Sicht — Gang ignoriert trotzdem

func _ready() -> void:
	print("[P41] Lade Open World …")
	_world = load("res://scenes/world/world.tscn").instantiate()
	add_child(_world)


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P41] FAIL: ", msg)


func _ok(msg: String) -> void:
	print("[P41] ", msg)


func _process(_delta: float) -> void:
	_frames += 1
	match _frames:
		10: _setup_arena()
		12: _reset_wanted()
		14: _emit_source()
		22: _check_intensities()
		90: _check_flee_speeds()
		460: _check_decay_and_reset()
		470: _check_systems_intact()
		478: _check_igpu_law()
		486: _check_github_budget()
		494: _finish()


func _setup_arena() -> void:
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	_arena = Node3D.new()
	_arena.name = "P41Arena"
	_arena.position = Vector3(0.0, ARENA_Y, 0.0)
	add_child(_arena)
	var floor_body := StaticBody3D.new()
	var cshape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(90.0, 1.0, 140.0)
	cshape.shape = box
	cshape.position = Vector3(0.0, -0.5, 0.0)
	floor_body.add_child(cshape)
	_arena.add_child(floor_body)

	# Opfer B (2 Leichen, ≤ 5 m um civ_b).
	_spawn_victim(Vector3(9.0, 0.1, 24.0))
	_spawn_victim(Vector3(13.0, 0.1, 31.0))
	# Opfer C (4 Leichen, ≤ 9 m um civ_c; ≥ 27 m von civ_b).
	_spawn_victim(Vector3(-28.0, 0.1, 26.5))
	_spawn_victim(Vector3(-16.0, 0.1, 26.5))
	_spawn_victim(Vector3(-28.0, 0.1, 33.5))
	_spawn_victim(Vector3(-16.0, 0.1, 33.5))

	_civ_a = NpcAI.new()
	_civ_a.name = "P41CivA"
	_civ_a.position = Vector3(0.0, 0.1, -30.0)
	_arena.add_child(_civ_a)

	_civ_b = NpcAI.new()
	_civ_b.name = "P41CivB"
	_civ_b.position = Vector3(11.0, 0.1, 27.0)
	_arena.add_child(_civ_b)

	_civ_c = NpcAI.new()
	_civ_c.name = "P41CivC"
	_civ_c.position = Vector3(-20.0, 0.1, 30.0)
	_arena.add_child(_civ_c)

	_gang = NpcAI.new()
	_gang.name = "P41Gang"
	_gang.is_gang = true
	_gang.position = Vector3(13.5, 0.1, 29.5)   # ~3 m hinter civ_b — Opfer in Sicht
	_arena.add_child(_gang)
	print("[P41] Szene bereit (A 30 m; B 29,2 m mit 2 Opfern; C 36,1 m mit 4 Opfern; max. Fluchtdistanz 40 m)")


func _spawn_victim(pos: Vector3) -> void:
	var v := NpcAI.new()
	v.position = pos
	_arena.add_child(v)
	# 500 Schaden → sicher tot; Leiche bleibt in Gruppe "npc" (is_dead()).
	v.apply_damage(500.0, v.global_position + Vector3.UP, Vector3.UP, "bullet", false)


func _reset_wanted() -> void:
	# Leichen-Kills erhöhen das Wanted-Level — für die zivile Panik-Logik irrelevant.
	Game.wanted_heat = 0.0
	Game.wanted_level = 0


func _emit_source() -> void:
	Game.emit_danger(Vector3(0.0, ARENA_Y + 0.1, 0.0), true)


func _check_intensities() -> void:
	if _civ_a == null or _civ_b == null or _civ_c == null:
		_fail("Setup fehlgeschlagen")
		return
	if _civ_a.get_panic_intensity() != 1:
		_fail("A (0 Opfer) Intensität %d, erwartet 1" % _civ_a.get_panic_intensity())
	else:
		_ok("Solo-Panik OK (A → Intensität 1)")
	if _civ_b.get_panic_intensity() != 2:
		_fail("B (2 Opfer) Intensität %d, erwartet 2" % _civ_b.get_panic_intensity())
	else:
		_ok("2 Opfer OK (B → Intensität 2)")
	if _civ_c.get_panic_intensity() != 3:
		_fail("C (4 Opfer) Intensität %d, erwartet 3" % _civ_c.get_panic_intensity())
	else:
		_ok("4 Opfer OK (C → Intensität 3)")
	if _gang.get_state() != NpcAI.State.ALLTAG:
		_fail("Gang geriet in Panik trotz 4 Opfern (state=%d)" % _gang.get_state())
	else:
		_ok("Gang immun OK (ALLTAG trotz Opfer-Sichtung)")


func _check_flee_speeds() -> void:
	# PANIK 0,8 s → FLUCHT ab ~frame 62; nach 90 Frames sind alle in FLUCHT.
	var speeds := {
		"A": [_civ_a, 4.50],
		"B": [_civ_b, 5.25],
		"C": [_civ_c, 6.00],
	}
	for name in speeds:
		var civ: NpcAI = speeds[name][0]
		var want: float = speeds[name][1]
		if civ == null:
			_fail("%s fehlt" % name)
			continue
		if civ.get_state() != NpcAI.State.FLUCHT:
			_fail("%s nicht in FLUCHT (state=%d, Intensität %d)" % [name, civ.get_state(), civ.get_panic_intensity()])
			continue
		var v := civ.velocity
		var h := Vector2(v.x, v.z).length()
		if absf(h - want) > 0.05:
			_fail("%s Fluchtgeschwindigkeit %.2f m/s, erwartet %.2f (Intensität %d)" % [name, h, want, civ.get_panic_intensity()])
		else:
			_ok("Fluchtgeschwindigkeit %s OK (%.2f m/s, Intensität %d)" % [name, h, civ.get_panic_intensity()])


func _check_decay_and_reset() -> void:
	var all_calm := true
	for pair in [["A", _civ_a], ["B", _civ_b], ["C", _civ_c]]:
		var civ: NpcAI = pair[1]
		if civ == null:
			continue
		if civ.get_state() != NpcAI.State.ALLTAG:
			all_calm = false
			_fail("%s beharrt in Panik/Flucht (state=%d)" % [pair[0], civ.get_state()])
		elif civ.get_panic_intensity() != 1:
			_fail("%s Intensität nach ALLTAG nicht zurückgesetzt (%d)" % [pair[0], civ.get_panic_intensity()])
	if all_calm:
		_ok("Decay + Intensitäts-Reset OK (alle ALLTAG, Intensität 1)")


## (G) Systeme intakt: Destruction + Gore.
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
	_ok("iGPU-Gesetz OK (kein SSR/SDFGI/SSAO)")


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
		print("[P41] PASS — alle Checks grün (Intensität 1/2/3 aus Leichen-Sichtung, Flucht-Geschwindigkeiten, Decay, Reset)")
		get_tree().quit(0)
	else:
		print("[P41] FAIL — %d Fehler" % _failures.size())
		get_tree().quit(1)
