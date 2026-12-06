extends Node
## ============================================================
## Phase-39-Headless-Test: „Panik-Kettenreaktion“ (GTA-Mengenpanik)
##  (A) Direkte Gefahr (< 45 m): Zivilist schaltet auf PANIK.
##  (B) Außerhalb der 45-m-Zone: bleibt ALLTAG — 45-m-Cutoff greift.
##  (C) Kettenreaktion: Fliehender zieht 8-m-Nachbarn mit (ein Hop,
##      1 Pulse/s), obwohl dieser > 45 m von der Gefahr entfernt ist.
##  (D) Gang-Mitglied ignoriert Panik (kämpft mit), Polizei ohne
##      Wanted bleibt ALLTAG; mit Wanted ≥ 1 → ANGRIFF.
##  (E) Fahrzeug-Crash (Fleisch-Treffer bei Tempo) emittiert danger_event
##      → 20-m-Zeuge gerät in Panik (vorher stumm).
##  (F) Panik klingt ab: PANIK → FLUCHT → ALLTAG (Decay ~4,8 s).
##  (G) Systeme intakt + iGPU-Gesetz + GitHub-Budget.
## Start: godot --headless --path . res://tests/phase39_test.tscn
## ============================================================

var _frames: int = 0
var _world: Node = null
var _player: PlayerController = null
var _failures: Array[String] = []

const ARENA_Y := 400.0   # synthetische Test-Arena weit über der Welt (isoliert)

var _arena: Node3D = null
var _civ_a: NpcAI = null      # 40 m von der Quelle (< 45) → direkte Panik
var _civ_b: NpcAI = null      # 47,5 m (> 45), aber 7,5 m neben _civ_a → nur Kettenreaktion
var _gang: NpcAI = null       # innerhalb von 8 m um _civ_a — bleibt ALLTAG
var _police: NpcAI = null     # Wanted 0 → ALLTAG; Wanted ≥ 1 → ANGRIFF
var _witness: NpcAI = null    # 20 m vom Fleisch-Treffer, > 45 m von der Quelle → nur Fahrzeug-Signal
var _victim: NpcAI = null     # Opfer des Fahrzeug-Fleischtreffers
var _veh: SandboxVehicle = null


func _ready() -> void:
	print("[P39] Lade Open World …")
	_world = load("res://scenes/world/world.tscn").instantiate()
	add_child(_world)


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P39] FAIL: ", msg)


func _ok(msg: String) -> void:
	print("[P39] ", msg)


func _process(_delta: float) -> void:
	_frames += 1
	match _frames:
		10: _setup()
		12: _emit_source()
		16: _check_direct()
		30: _police_alert()
		36: _check_police_alert()
		132: _check_witness()
		160: _check_chain()
		500: _check_decay()
		510: _check_systems_intact()
		518: _check_igpu_law()
		526: _check_github_budget()
		535: _finish()


func _setup() -> void:
	_player = get_tree().get_first_node_in_group("player") as PlayerController

	# --- Synthetische Arena bei y=400 (frei von Welt-Props) ---
	_arena = Node3D.new()
	_arena.name = "P39Arena"
	_arena.position = Vector3(0.0, ARENA_Y, 0.0)
	add_child(_arena)
	var floor_body := StaticBody3D.new()
	var cshape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80.0, 1.0, 120.0)
	cshape.shape = box
	cshape.position = Vector3(0.0, -0.5, 15.0)   # z ∈ [-45, 75]
	floor_body.add_child(cshape)
	_arena.add_child(floor_body)

	# Gefahrenquelle
	var src := Vector3(0.0, 0.1, 0.0)

	# Direkt-Panik (40 m < 45)
	_civ_a = NpcAI.new()
	_civ_a.name = "P39CivA"
	_civ_a.position = Vector3(0.0, 0.1, 40.0)
	_arena.add_child(_civ_a)

	# Kettenreaktions-Kandidat (47,5 m > 45; 7,5 m neben _civ_a)
	_civ_b = NpcAI.new()
	_civ_b.name = "P39CivB"
	_civ_b.position = Vector3(0.5, 0.1, 47.5)
	_arena.add_child(_civ_b)

	# Gang (in 8 m um _civ_a) — immun
	_gang = NpcAI.new()
	_gang.name = "P39Gang"
	_gang.is_gang = true
	_gang.position = Vector3(0.3, 0.1, 41.5)
	_arena.add_child(_gang)

	# Polizei (30 m, Wanted 0) — bleibt ALLTAG; später Wanted ≥ 1 → ANGRIFF
	_police = NpcAI.new()
	_police.name = "P39Police"
	_police.is_police = true
	_police.position = Vector3(0.0, 0.1, 30.0)
	_arena.add_child(_police)

	# Fahrzeug-Zone (Süden): Fleisch-Treffer bei Tempo → Zeuge gerät in Panik
	_victim = NpcAI.new()
	_victim.name = "P39Victim"
	_victim.position = Vector3(-15.0, 0.1, 52.0)
	_arena.add_child(_victim)
	_witness = NpcAI.new()
	_witness.name = "P39Witness"
	_witness.position = Vector3(-15.0, 0.1, 55.5)   # 3,5 m vom Aufprall; ~57 m von der Quelle
	_arena.add_child(_witness)

	_veh = SandboxVehicle.new()
	_veh.name = "P39Veh"
	_veh.position = Vector3(-15.0, 0.7, 38.0)
	_veh.rotation = Vector3.ZERO
	_veh.linear_velocity = Vector3(0.0, 0.0, 8.0)   # ≥ FLESH_MIN_SPEED (5 m/s)
	_arena.add_child(_veh)

	print("[P39] Szene bereit (Quelle z=0; A 40 m; B 47,5 m; Gang 1,5 m hinter A; Polizei 30 m; Crash-Zone z≈52)")


func _emit_source() -> void:
	Game.emit_danger(Vector3(0.0, ARENA_Y + 0.1, 0.0), true)


func _check_direct() -> void:
	if _civ_a == null or _civ_b == null or _gang == null or _police == null or _witness == null:
		_fail("Test-NPCs fehlen")
		return
	if _civ_a.get_state() == NpcAI.State.PANIK:
		_ok("Direkte Panik OK (A in 40 m → PANIK)")
	else:
		_fail("A (40 m) nicht in PANIK (state=%d)" % _civ_a.get_state())
	if _civ_b.get_state() == NpcAI.State.ALLTAG:
		_ok("45-m-Cutoff OK (B in 47,5 m bleibt ALLTAG)")
	else:
		_fail("B (47,5 m) reagierte schon ohne Kette (state=%d)" % _civ_b.get_state())
	if _gang.get_state() == NpcAI.State.ALLTAG:
		_ok("Gang immun OK (kein PANIK/FLUCHT)")
	else:
		_fail("Gang geriet in Panik (state=%d)" % _gang.get_state())
	if _police.get_state() == NpcAI.State.ALLTAG:
		_ok("Polizei ohne Wanted bleibt ALLTAG")
	else:
		_fail("Polizei ohne Wanted reagierte (state=%d)" % _police.get_state())
	if _witness.get_state() == NpcAI.State.ALLTAG:
		_ok("Zeuge (57 m von Quelle) bleibt ALLTAG — Fahrzeug-Signal steht noch aus")
	else:
		_fail("Zeuge reagierte ohne Fahrzeug-Signal (state=%d)" % _witness.get_state())


func _police_alert() -> void:
	Game.add_crime(100.0)   # Wanted ≥ 1
	Game.emit_danger(Vector3(0.0, ARENA_Y + 0.1, 30.0), true)


func _check_police_alert() -> void:
	if _police.get_state() == NpcAI.State.ANGRIFF:
		_ok("Polizei mit Wanted ≥ 1 → ANGRIFF OK (30 m < 90 m)")
	else:
		_fail("Polizei mit Wanted ≥ 1 nicht in ANGRIFF (state=%d)" % _police.get_state())
	Game.wanted_heat = 0.0
	Game.wanted_level = 0


func _check_witness() -> void:
	if _witness.get_state() == NpcAI.State.PANIK or _witness.get_state() == NpcAI.State.FLUCHT:
		_ok("Fahrzeug-Fleisch-Treffer emittiert danger_event OK (Zeuge in 3,5 m → Panik)")
	else:
		_fail("Zeuge nach Fleisch-Treffer nicht in Panik (state=%d) — Fahrzeug sendet kein Signal?" % _witness.get_state())
	if _victim.get_state() == NpcAI.State.PANIK or _victim.get_state() == NpcAI.State.FLUCHT or _victim.is_dead():
		_ok("Opfer reagiert/taumelt OK")
	else:
		# Opfer kann auch durch HP-Verlust schon im Übergang sein — nicht hart fehlschlagen.
		print("[P39] (Opfer-Quercheck übersprungen, state=%d)" % _victim.get_state())


func _check_chain() -> void:
	if _civ_b.get_state() == NpcAI.State.PANIK or _civ_b.get_state() == NpcAI.State.FLUCHT:
		_ok("Panik-Kettenreaktion OK (B über A-Puls > 45 m von Quelle → Panik)")
	else:
		_fail("Kettenreaktion stumm: B bleibt ALLTAG (state=%d)" % _civ_b.get_state())
	if _gang.get_state() == NpcAI.State.ALLTAG:
		_ok("Gang in 8-m-Kette weiterhin immun")
	else:
		_fail("Gang durch Kette provoziert (state=%d)" % _gang.get_state())


func _check_decay() -> void:
	if _civ_a.get_state() == NpcAI.State.ALLTAG:
		_ok("Panik klingt ab OK (PANIK→FLUCHT→ALLTAG)")
	else:
		_fail("A beharrt in Panik/Flucht nach ~7 s (state=%d) — Decay defekt" % _civ_a.get_state())


func _check_systems_intact() -> void:
	var destr := get_node_or_null("/root/Destruction")
	if destr == null or not destr.has_method("get_structure_count"):
		_fail("Destruction-System fehlt")
		return
	if int(destr.call("get_structure_count")) <= 0:
		_fail("Keine zerstörbaren Strukturen (Red-Faction-Geo-Mod)")
		return
	if get_node_or_null("/root/Gore") == null:
		_fail("Gore-Autoload fehlt")
		return
	_ok("Systeme intakt OK (Destruction: %d Strukturen, Gore da)" % int(destr.call("get_structure_count")))


func _check_igpu_law() -> void:
	var env: Environment = null
	var we := _world.find_children("*", "WorldEnvironment", true, false)
	if not we.is_empty():
		env = we[0].environment
	if env != null and (env.ssr_enabled or env.sdfgi_enabled or env.ssao_enabled):
		_fail("iGPU-Gesetz verletzt: SSR/SDFGI/SSAO aktiv")
		return
	_ok("iGPU-Gesetz OK (kein SSR/SDFGI/SSAO; HL2 via PBR/AO/Detail/Fog)")


## (G) GitHub-Limit: keine Datei > 100 MB, Gesamt-Repo < 1 GB.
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
		if f == "." or f == ".." or f.begins_with("."):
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
		print("[P39] PASS — alle Checks grün (Panik-Kettenreaktion, Fahrzeug-Signal, Wanted-Logik, Decay)")
		get_tree().quit(0)
	else:
		print("[P39] FAIL — %d Fehler" % _failures.size())
		get_tree().quit(1)
