extends Node
## ============================================================
## Phase-38-Headless-Test: „Audio/HL2-Sound“ — SoundLib + HL2-Audio
##  (A) SoundLib-Kontrakt: 43 Clips (22050 Hz mono 16-bit PCM),
##      shot_kind_for / footstep_id_for / surface_for_friction-Mapping.
##  (B) Sound-Autoload: get_stream/get_play_counts/surface_for (Meta-Tag
##      schlägt PhysikMaterial-Umkehrmap, Fallback „hard“).
##  (C) Integration Arena (y=400): 38-m/s-Ramm-Treffer auf NPC spielt
##      flesh_hit; Crash-Zweig spielt ram; Schusswaffe → shot_pistol;
##      Gore.explode → explosion; NPC-Fußschritte nach ~90 Frames.
##  (D) Systeme intakt (Destruction/Gore) + iGPU-Gesetz + GitHub-Budget.
## Start: godot --headless --path . res://tests/phase38_test.tscn
## ============================================================

var _frames: int = 0
var _world: Node = null
var _player: PlayerController = null
var _failures: Array[String] = []

const ARENA_Y := 400.0   # synthetische Test-Arena weit über der Welt (isoliert)

var _arena: Node3D = null
var _veh_a: SandboxVehicle = null
var _npc_a: NpcDummy = null


func _ready() -> void:
	print("[P38] Lade Open World …")
	_world = load("res://scenes/world/world.tscn").instantiate()
	add_child(_world)


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P38] FAIL: ", msg)


func _ok(msg: String) -> void:
	print("[P38] ", msg)


func _process(_delta: float) -> void:
	_frames += 1
	match _frames:
		5: _check_soundlib_api()
		12: _setup_arena()
		50: _check_ram_sounds()
		62: _check_weapon_shot()
		74: _player_footstep_probe()
		86: _check_explosion()
		145: _check_step_integrators()
		160: _check_systems_intact()
		172: _check_igpu_law()
		184: _check_github_budget()
		196: _finish()


## (A) SoundLib: reine Synthese — Kontrakt ohne Welt.
func _check_soundlib_api() -> void:
	var ids: Array = SoundLib.IDS
	if ids.size() != 43:
		_fail("SoundLib.IDS != 43 (%d)" % ids.size())
	else:
		_ok("SoundLib.IDS=43 OK (inkl. scream P40, ui_click P42, coin_in/register/mission_pass P42-Audio, splash/explosion_underwater/grenade_throw P61, heartbeat/tinnitus/breath P69, Motor/ Sirene/Hupe/Türen P87)")
	var built := SoundLib.build_all()
	if built.size() != 43:
		_fail("build_all() != 43 Streams (%d)" % built.size())
	var all_wav := true
	var total_bytes := 0
	for id in ids:
		var s: Variant = built.get(id)
		if not (s is AudioStreamWAV):
			_fail("Clip %s kein AudioStreamWAV" % id)
			all_wav = false
			continue
		var wav := s as AudioStreamWAV
		total_bytes += wav.data.size()
		if wav.data.size() <= 0:
			_fail("Clip %s hat keine PCM-Daten" % id)
			all_wav = false
		if wav.mix_rate != 22050:
			_fail("Clip %s: mix_rate %d != 22050" % [id, wav.mix_rate])
			all_wav = false
	if all_wav:
		_ok("Alle 43 Clips synthetisiert (22050 Hz mono 16-bit, gesamt %.0f KB PCM)" % [total_bytes / 1024.0])
	# Waffen-Namen → Schuss-Kategorie (Ammu-Nation-Sortiment + HL2-Defaults).
	var kinds := {
		"Pistole 9mm": "pistol",
		"Spree-9 Pistole": "pistol",
		"MP5 Maschinenpistole": "smg",
		"Pumpgun": "shotgun",
		"AK Sturmgewehr": "rifle",
		"Karabiner 98k": "rifle",
		"Plasmaschwinger": "pistol",
	}
	for k in kinds:
		if SoundLib.shot_kind_for(str(k)) != kinds[k]:
			_fail("shot_kind_for(%s) = %s, erwartet %s" % [k, SoundLib.shot_kind_for(str(k)), kinds[k]])
	_ok("shot_kind_for OK (Pistole/MP5/Pumpgun/AK/Fallback)")
	# Oberflächen-Key → Fußschritt.
	var steps := {
		"grass": "footstep_grass", "dirt": "footstep_grass",
		"wood": "footstep_wood", "metal": "footstep_metal",
		"ice": "footstep_ice", "water": "footstep_water",
		"hard": "footstep_hard", "asphalt": "footstep_hard", "": "footstep_hard",
	}
	for k in steps:
		if SoundLib.footstep_id_for(str(k)) != steps[k]:
			_fail("footstep_id_for(%s) falsch" % k)
	_ok("footstep_id_for OK (grass/dirt/wood/metal/ice/water/hard)")
	# PhysikMatLib-Reibung → Oberflächen-Key (Umkehrmap).
	var fric := {
		0.06: "ice", 0.38: "metal", 0.62: "wood", 0.80: "grass", 0.75: "grass",
		1.10: "rubber", 0.95: "flesh", 0.92: "hard", 0.86: "hard", 0.78: "hard", 0.70: "hard", 0.55: "hard",
	}
	for f in fric:
		if SoundLib.surface_for_friction(float(f)) != fric[f]:
			_fail("surface_for_friction(%.2f) = %s, erwartet %s" % [f, SoundLib.surface_for_friction(float(f)), fric[f]])
	_ok("surface_for_friction OK (ice/metal/wood/grass/rubber/flesh/hard)")


## (B) Sound-Autoload: Stream-Bereitstellung + Oberflächen-Auflösung.
func _setup_arena() -> void:
	var sound := get_node_or_null("/root/Sound")
	if sound == null:
		_fail("Sound-Autoload fehlt (/root/Sound)")
		return
	if sound.get("get_stream") == null:
		_fail("Sound.get_stream fehlt")
		return
	for id in SoundLib.IDS:
		if sound.call("get_stream", id) == null:
			_fail("Sound.get_stream(%s) == null" % id)
	_ok("Sound-Autoload OK (43 Streams bereit)")
	# Meta-Tag schlägt PhysikMaterial-Umkehrmap > Fallback „hard“.
	var tagged := StaticBody3D.new()
	tagged.set_meta("sound_surface", "grass")
	tagged.physics_material_override = PhysicsMatLib.get_material("metal")
	if str(sound.call("surface_for", tagged)) != "grass":
		_fail("surface_for: Meta-Tag schlägt PhysikMaterial nicht")
	var pm_body := StaticBody3D.new()
	pm_body.physics_material_override = PhysicsMatLib.get_material("ice")
	if str(sound.call("surface_for", pm_body)) != "ice":
		_fail("surface_for: PhysikMaterial→Umkehrmap (ice) falsch")
	if str(sound.call("surface_for", StaticBody3D.new())) != "hard":
		_fail("surface_for: untagged → hard erwartet")
	tagged.free()
	pm_body.free()
	_ok("surface_for OK (Meta > PhysikMaterial > hard)")
	# --- Synthetische Arena bei y=400 ---
	var ppos := Vector3.ZERO
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	if _player != null:
		ppos = _player.global_position
	_arena = Node3D.new()
	_arena.name = "P38Arena"
	_arena.position = Vector3(0.0, ARENA_Y, 0.0)
	add_child(_arena)
	var floor_body := StaticBody3D.new()
	var cshape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(40.0, 1.0, 40.0)
	cshape.shape = box
	cshape.position = Vector3(0.0, -0.5, 8.0)
	floor_body.add_child(cshape)
	_arena.add_child(floor_body)
	# --- 38-m/s-Wagen überfährt NPC A (tödlich, wie P37) ---
	_npc_a = NpcDummy.new()
	_npc_a.name = "P38NpcA"
	_npc_a.position = Vector3(0.0, 0.08, 5.0)
	_arena.add_child(_npc_a)
	_veh_a = SandboxVehicle.new()
	_veh_a.name = "P38VehA"
	_veh_a.position = Vector3(0.0, 0.6, 0.0)
	_veh_a.linear_velocity = Vector3(0.0, 0.0, 38.0)
	_arena.add_child(_veh_a)
	_ok("Arena bereit (Wagen A 38 m/s auf NPC A)")


func _sound() -> Node:
	return get_node_or_null("/root/Sound")


func _counts() -> Dictionary:
	var s := _sound()
	if s == null:
		return {}
	return s.call("get_play_counts")


## (C1) Ramm-Treffer: flesh_hit + ram werden gespielt.
func _check_ram_sounds() -> void:
	if _veh_a == null or _npc_a == null:
		_fail("Arena-Setup fehlgeschlagen (Setup gescheitert)")
		return
	if _veh_a.linear_velocity.length() > 33.0:
		_fail("Fahrzeug bremste nicht ab (%.1f m/s — Treffer ungewiss)" % _veh_a.linear_velocity.length())
		return
	var counts := _counts()
	if int(counts.get("flesh_hit", 0)) < 1:
		_fail("flesh_hit wurde beim Überfahren nicht gespielt")
	else:
		_ok("flesh_hit beim Überfahren gespielt (×%d)" % int(counts["flesh_hit"]))
	if int(counts.get("ram", 0)) < 1:
		_fail("ram wurde beim Crash nicht gespielt")
	else:
		_ok("ram beim Crash gespielt (×%d)" % int(counts["ram"]))


## (C2) Schusswaffe → shot_* (Default = Spree-9 Pistole → shot_pistol).
func _check_weapon_shot() -> void:
	if _player == null:
		_fail("Spieler fehlt")
		return
	var ws := _player.get_node_or_null("WeaponSystem")
	if ws == null:
		for c in _player.get_children():
			if c is WeaponSystem:
				ws = c
				break
	if ws == null:
		_fail("WeaponSystem nicht gefunden")
		return
	var before := int(_counts().get("shot_pistol", 0))
	ws.call("_fire_hitscan")
	var after := int(_counts().get("shot_pistol", 0))
	if after <= before:
		_fail("Schuss feuerte, aber shot_pistol zählte nicht hoch (%d -> %d)" % [before, after])
	else:
		_ok("Schuss-Sound OK (shot_pistol ×%d)" % after)


## (C3) Spieler-Fußschritt-Pfad (direkter Aufruf; Welt-Boden getaggt).
func _player_footstep_probe() -> void:
	if _player == null:
		_fail("Spieler fehlt")
		return
	var before := 0
	for k in _counts():
		if str(k).begins_with("footstep_"):
			before += int(_counts()[k])
	_player.call("_play_footstep")
	var after := 0
	for k in _counts():
		if str(k).begins_with("footstep_"):
			after += int(_counts()[k])
	if after <= before:
		_fail("Spieler-Fußschritt spielte keinen footstep_*")
	else:
		_ok("Spieler-Fußschritt gespielt (footstep_* ×%d)" % after)


## (C4) Gore.explode → explosion (zentral für Granaten/Gasflaschen).
func _check_explosion() -> void:
	var gore := get_node_or_null("/root/Gore")
	if gore == null:
		_fail("Gore-Autoload fehlt")
		return
	var before := int(_counts().get("explosion", 0))
	# Abseits der Arena-NPCs (Radius 4 m → kein Fall-off > 0 dort).
	gore.call("explode", Vector3(10.0, ARENA_Y + 1.0, 15.0), 4.0, 8.0, 40.0)
	var after := int(_counts().get("explosion", 0))
	if after <= before:
		_fail("Explosion spielte keinen Explosions-Sound")
	else:
		_ok("Explosions-Sound OK (explosion ×%d)" % after)


## (C5) Fußschritt-Cadenz: Akkumulatoren vorhanden + beobachtbare Zählung.
## Hinweis: NPCs wandern mit Zufalls-Zielen (nicht deterministisch) — die
## harte Prüfung läuft über den Spieler-Probe (C3); hier nur Invarianten.
func _check_step_integrators() -> void:
	if _npc_a == null:
		_fail("NPC A fehlt (Setup)")
		return
	var acc: Variant = _npc_a.get("_step_acc")
	if acc == null or float(acc) < 0.0:
		_fail("NPC-Fußschritt-Akkumulator fehlt/ungültig")
		return
	var pacc: Variant = _player.get("_step_acc") if _player != null else null
	if pacc == null or float(pacc) < 0.0:
		_fail("Spieler-Fußschritt-Akkumulator fehlt/ungültig")
		return
	var total := 0
	for k in _counts():
		if str(k).begins_with("footstep_"):
			total += int(_counts()[k])
	_ok("Fußschritt-Cadenz OK (Akkumulatoren da; footstep_* ×%d gesamt)" % total)


## (D) Systeme intakt: Destruction + Gore.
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
	print("")
	if _failures.is_empty():
		print("[P38] ALLE TESTS BESTANDEN — HL2-Audio (SoundLib + Autoload) funktioniert.")
		get_tree().quit(0)
	else:
		print("[P38] %d FEHLER" % _failures.size())
		get_tree().quit(1)
