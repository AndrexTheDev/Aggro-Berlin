## ============================================================
## validate_world.gd — Headless-CLI-Runner des Validierungs-
## Frameworks (Asset/Layout/Physik) für die Testwelt.
##
## Aufruf (exakt):
##   godot --headless --path . --script res://tests/validate_world.gd
## Optional (User-Args nach "--"):
##   -- --json=user://validation_report.json   # JSON-Report zusätzlich
##   -- --chunks=0,0;1,0                       # RESERVIERT (v1: ignoriert,
##                                             # Welt streamt via WorldStreamer)
##
## Determinismus: WORLD_SEED (ChunkGenerator) ist fix; die Welt-
## Instanziierung folgt demselben Pfad wie phase32_test.gd. Die
## Validierungs-Fixtures (1 Fahrzeug + 1 NPC-Dummy unter dem
## World-Knoten) haben feste Positionen.
##
## HINWEIS (--script-Modus): Skripte werden BEVOR die Autoloads
## registriert sind kompiliert. Deshalb wird KEIN globaler Klassenname
## mit Autoload-Abhängigkeiten (ChunkGenerator → Airfield → MatLib …)
## direkt im Code referenziert, sondern alles per load() zur Laufzeit
## aufgelöst — dasselbe Muster wie tests/run_all_audits.gd.
##
## Exit-Code: 1 sobald mind. EIN Validator einen ERROR meldet,
## sonst 0. Summary + Befundliste auf stdout (CI-Annotation-tauglich).
## ============================================================
extends SceneTree

const ValidationConfig := preload("res://scripts/validation/validation_config.gd")
const ValidationReport := preload("res://scripts/validation/validation_report.gd")
const AssetValidator := preload("res://scripts/validation/asset_validator.gd")
const LayoutValidator := preload("res://scripts/validation/layout_validator.gd")
const PhysicsValidator := preload("res://scripts/validation/physics_validator.gd")

const WORLD_PATH := "res://scenes/world/world.tscn"
const SETUP_FRAME := 2      # Welt + Fixtures instanziieren
const VALIDATE_FRAME := 60  # nach Streaming-Build (LOD0 um Spieler)
const FINISH_FRAME := 70

var _world: Node = null
var _frames: int = 0
var _json_path: String = ""
var _done: bool = false


func _init() -> void:
	_parse_args()
	process_frame.connect(_tick)


func _parse_args() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--json="):
			_json_path = arg.trim_prefix("--json=")
		elif arg.begins_with("--chunks="):
			print("[VALIDATE] Hinweis: --chunks ist reserviert und wird in v1 ignoriert (Welt streamt via WorldStreamer).")
		elif arg.begins_with("--seed="):
			print("[VALIDATE] Hinweis: --seed ist reserviert; WORLD_SEED des ChunkGenerator ist fix.")
	print("[VALIDATE] JSON=%s" % (_json_path if _json_path != "" else "aus"))


func _tick() -> void:
	_frames += 1
	match _frames:
		SETUP_FRAME:
			_load_world()
		VALIDATE_FRAME:
			_validate()
		FINISH_FRAME:
			_finish()


func _load_world() -> void:
	# Seed erst zur Laufzeit loggen (ChunkGenerator lädt transitiv Airfield →
	# Autoload MatLib; im --script-Compile gab es deshalb "Identifier not found").
	var cg = load("res://scripts/world/chunk_generator.gd")
	if cg != null:
		print("[VALIDATE] Seed=%d (ChunkGenerator.WORLD_SEED)" % cg.WORLD_SEED)
	print("[VALIDATE] Lade Testkarte: %s" % WORLD_PATH)
	_world = load(WORLD_PATH).instantiate()
	root.add_child(_world)
	# Validierungs-Fixtures: feste Positionen, eindeutige Meta-Tags.
	# (Kiez-Fahrzeuge/NPCs der Welt werden über world.gd/npc_pool getaggt.)
	var vehicle_script = load("res://scripts/vehicle/sandbox_vehicle.gd")
	if vehicle_script != null:
		var vehicle = vehicle_script.new()
		vehicle.name = "ValidationVehicleFixture"
		vehicle.position = Vector3(0.0, 0.35, 0.0)   # Radboden auf y=0 (wheel_radius 0.35)
		vehicle.set_meta("validation_category", "vehicle")
		vehicle.set_meta("validation_fixture", true)
		_world.add_child(vehicle)
		# Messung ist eine Momentaufnahme der Asset-Geometrie: Verkehr und
		# Polizei-Pool stilllegen und das Fixture einfrieren, sonst schiebt
		# ein vorbeifahrendes Auto es von der Straße (AABB ≠ y=0, nicht
		# reproduzierbar).
		vehicle.freeze = true
		for grp in ["traffic_manager", "npc_pool"]:
			# SceneTree-Skript: self IST der Baum (get_tree() gibt es hier nicht).
			var sys := get_first_node_in_group(grp)
			if sys != null:
				sys.process_mode = Node.PROCESS_MODE_DISABLED
	var npc_script = load("res://scripts/npc/npc_dummy.gd")
	if npc_script != null:
		var npc = npc_script.new()
		npc.name = "ValidationNpcFixture"
		npc.position = Vector3(3.0, 0.1, -3.0)
		npc.wander_radius = 0.0                       # ruhig stehen → AABB stabil
		npc.set_meta("validation_category", "pedestrian")
		npc.set_meta("validation_fixture", true)
		_world.add_child(npc)
	print("[VALIDATE] Welt instanziiert (Frame %d), Fixtures gesetzt." % _frames)


func _validate() -> void:
	if _world == null or not is_instance_valid(_world):
		print("[VALIDATE] FEHLER: Welt nicht geladen (load() fehlgeschlagen?)")
		_finish_with(1)
		return
	print("[VALIDATE] Validiere (Frame %d) …" % _frames)
	var cfg := ValidationConfig.new()
	var report := ValidationReport.new()
	print("[VALIDATE] Phase 1/3 AssetValidator …")
	AssetValidator.run(_world, cfg, report)
	print("[VALIDATE] Phase 1/3 fertig (bisher %d Befunde)" % report.findings.size())
	print("[VALIDATE] Phase 2/3 LayoutValidator …")
	LayoutValidator.run(_world, cfg, report)
	print("[VALIDATE] Phase 2/3 fertig (bisher %d Befunde)" % report.findings.size())
	print("[VALIDATE] Phase 3/3 PhysicsValidator …")
	PhysicsValidator.run(_world, cfg, report)
	print("[VALIDATE] Phase 3/3 fertig (bisher %d Befunde)" % report.findings.size())
	report.print_summary()
	if _json_path != "":
		var f := FileAccess.open(_json_path, FileAccess.WRITE)
		if f != null:
			f.store_string(report.to_json())
			f.close()
			print("[VALIDATE] JSON-Report geschrieben: %s" % _json_path)
		else:
			print("[VALIDATE] FEHLER: JSON-Report konnte nicht geschrieben werden: %s" % _json_path)
	_world.set_meta("validation_exit_code", report.exit_code())


func _finish() -> void:
	var code := 0
	if _world != null and is_instance_valid(_world) and _world.has_meta("validation_exit_code"):
		code = int(_world.get_meta("validation_exit_code"))
	_finish_with(code)


func _finish_with(code: int) -> void:
	if _done:
		return
	_done = true
	print("[VALIDATE] Fertig — exit=%d" % code)
	quit(code)
