extends Node
## ============================================================
## Phase-54-Headless-Test: Gesichter + Gore++ + HL2-Grafik
##  (A) Face-API: Blendshapes der Scitizia-GLBs (boca/sorriso/sobrancelha/franze),
##      Presets, Pulse, Talk-Loop, Ruheposen/Death-Styles.
##  (B) Gore++: arterielle Spurter, Blutnebel, Guts, Knochen-Splitter,
##      Stumpf-Veredelung (Bone-Spikes/GutBed), Tropfen-Spur, Kopfschuss-Sequenz.
##  (C) HL2-Finish: Bullet-Hole-Decals (Ring-Buffer), Muzzle-Flash-Pool,
##      Wand-Splats, Glow/Saturation/Contrast/Fog (HL2-Look).
##  (F) Systeme intakt + iGPU-Gesetz (kein SSAO/SDFGI/SSIL).
## Start: godot --headless --path . res://tests/phase54_test.tscn
## ============================================================

var _frames: int = 0
var _world: Node = null
var _rig: GLBHumanoidRig = null
var _rig_death: GLBHumanoidRig = null
var _rig_blood: GLBHumanoidRig = null
var _failures: Array[String] = []


func _ready() -> void:
	print("[P54] Lade Open World + GLB-Rigs …")
	_world = load("res://scenes/world/world.tscn").instantiate()
	add_child(_world)
	var rig: GLBHumanoidRig = GLBHumanoidRig.new()
	if not rig.setup("bento"):
		_fail("Test-Rig (bento) konnte nicht geladen werden")
	add_child(rig)
	_rig = rig
	var rig2: GLBHumanoidRig = GLBHumanoidRig.new()
	if rig2.setup("marta"):
		add_child(rig2)
		_rig_death = rig2
	var rig3: GLBHumanoidRig = GLBHumanoidRig.new()
	if rig3.setup("cody"):
		add_child(rig3)
		_rig_blood = rig3


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P54] FAIL: ", msg)


func _ok(msg: String) -> void:
	print("[P54] ", msg)


func _process(_delta: float) -> void:
	_frames += 1
	match _frames:
		20: _check_face_available()
		30: _check_face_smile()
		40: _check_face_pulse()
		50: _check_face_talk()
		60: _check_death_styles()
		70: _check_guts_shards()
		80: _check_expose_guts()
		90: _check_bullet_decal_and_flash()
		100: _check_bleeder()
		110: _check_hl2_environment()
		120: _check_systems_intact()
		130: _finish()


## (A) Blendshape-Import: 4 Gesichter-Targets pro GLB + API.
func _check_face_available() -> void:
	if _rig == null or not is_instance_valid(_rig):
		_fail("Test-Rig fehlt")
		return
	if not _rig.face_available():
		_fail("face_available() = false — Blendshapes nicht importiert?")
		return
	if _rig.get_face_blend_count() < 1:
		_fail("get_face_blend_count() = 0")
		return
	var found := {}
	for mi in _rig._meshes:
		var m: Mesh = mi.mesh
		if m == null or not (m is ArrayMesh):
			continue
		var am: ArrayMesh = m as ArrayMesh
		for i in am.get_blend_shape_count():
			found[String(am.get_blend_shape_name(i))] = true
	for shape in ["boca", "sorriso", "sobrancelha", "franze"]:
		if not found.has(shape):
			_fail("Blendshape '%s' fehlt am GLB-Mesh" % shape)
			return
	_ok("Gesicht OK (GLB-Blendshapes boca/sorriso/sobrancelha/franze)")


## (A) Preset 'smile' zieht sorriso hoch (Talk/Idle-Emotes).
func _check_face_smile() -> void:
	if _rig == null:
		return
	_rig.set_face_expression("smile")
	for i in 40:
		_rig.update_face(1.0 / 30.0)
	var v := _rig.get_face_weight("sorriso")
	if v < 0.8:
		_fail("Smile-Preset setzt sorriso nicht (v=%.2f)" % v)
		return
	_rig.set_face_expression("neutral")
	for i in 40:
		_rig.update_face(1.0 / 30.0)
	_ok("Gesicht-Presets OK (smile→sorriso=%.2f)" % v)


## (A) Pulse: Schmerzschrei schwillt an und klingt ab.
func _check_face_pulse() -> void:
	if _rig == null:
		return
	_rig.set_face_expression("neutral")
	_rig.face_pulse("pain", 1.0, 1.0)
	for i in 3:
		_rig.update_face(1.0 / 30.0)
	var peak := _rig.get_face_weight("boca")
	if peak < 0.4:
		_fail("Pain-Pulse steigt nicht an (boca=%.2f)" % peak)
		return
	for i in 60:
		_rig.update_face(1.0 / 30.0)
	var after := _rig.get_face_weight("boca")
	if after > 0.2:
		_fail("Pain-Pulse klingt nicht ab (boca=%.2f)" % after)
		return
	_ok("Gesicht-Pulse OK (Schmerz an-/abschwellen)")


## (A) Talk-Loop: boca oszilliert während set_face_talking(true).
func _check_face_talk() -> void:
	if _rig == null:
		return
	_rig.set_face_expression("neutral")
	_rig.set_face_talking(true)
	var lo := 9.0
	var hi := 0.0
	for i in 24:
		_rig.update_face(1.0 / 30.0)
		var v := _rig.get_face_weight("boca")
		lo = minf(lo, v)
		hi = maxf(hi, v)
	_rig.set_face_talking(false)
	if hi - lo < 0.05:
		_fail("Talk-Loop oszilliert nicht (spread=%.3f)" % (hi - lo))
		return
	_ok("Gesicht-Talk-Loop OK (boca %.2f..%.2f)" % [lo, hi])


## (A/B) Sterbeanimationen: 4 Styles + Dead-Face + Reset.
func _check_death_styles() -> void:
	if _rig_death == null:
		_fail("Death-Rig fehlt")
		return
	var shin_idx := _rig_death._skeleton.find_bone("Canela_E")
	var rest := _rig_death._skeleton.get_bone_rest(shin_idx).basis.get_rotation_quaternion()
	_rig_death.start_death_fall(1.0, "slump")
	if _rig_death.get_death_style() != "slump":
		_fail("Death-Style nicht als 'slump' gespeichert")
		return
	for i in 40:
		_rig_death.update_face(1.0 / 30.0)
		_rig_death._update_death_fall(1.0 / 30.0)
	var pose := _rig_death._skeleton.get_bone_pose_rotation(shin_idx)
	if pose.angle_to(rest) < 0.1:
		_fail("Slump-Death biegt die Knie nicht (Shin-Pose unverändert)")
		return
	if _rig_death.position.y >= -0.05:
		_fail("Slump-Death sinkt nicht (position.y=%.2f)" % _rig_death.position.y)
		return
	var dead_face := _rig_death.get_face_weight("boca")
	if dead_face < 0.5:
		_fail("Dead-Face nicht gesetzt (boca=%.2f)" % dead_face)
		return
	_rig_death.reset_bind_pose()
	var pose2 := _rig_death._skeleton.get_bone_pose_rotation(shin_idx)
	if pose2.angle_to(rest) > 0.01:
		_fail("Reset stellt Ruheposen nicht wieder her")
		return
	if _rig_death.get_death_style() != "back":
		_fail("Reset setzt Death-Style nicht auf 'back' zurück")
		return
	_ok("Sterbeanimationen OK (slump mit Knieknick + Sinken + Dead-Face + Reset)")


## (B) Guts/Shards: Pools + Zähler.
func _check_guts_shards() -> void:
	var guts_before := Gore.get_guts_spawned()
	var shards_before := Gore.get_shards_spawned()
	Gore.spawn_guts(Vector3(0, 60, 0), 3, Vector3.UP * 2.0)
	Gore.spawn_bone_shards(Vector3(0, 60, 0), 6, Vector3.UP * 2.0)
	if Gore.get_guts_spawned() != guts_before + 3:
		_fail("spawn_guts zählte falsch (%d→%d)" % [guts_before, Gore.get_guts_spawned()])
		return
	if Gore.get_shards_spawned() != shards_before + 6:
		_fail("spawn_bone_shards zählte falsch (%d→%d)" % [shards_before, Gore.get_shards_spawned()])
		return
	_ok("Eingeweide/Knochen-Splitter OK (Pools + Zähler)")


## (B) Stumpf-Veredelung: Bone-Spikes + GutBed landen in den Rig-Caps.
func _check_expose_guts() -> void:
	if _rig == null:
		return
	var caps_before := _rig._caps.size()
	var guts_before := Gore.get_guts_spawned()
	Gore.expose_guts(_rig, Vector3(0, 0.6, 0.0), Vector3(0, 0.3, 1.0), 2)
	if _rig._caps.size() <= caps_before:
		_fail("expose_guts hängt keine Spikes/GutBed an den Rig")
		return
	if Gore.get_guts_spawned() != guts_before + 2:
		_fail("expose_guts spawnt keine Organchunks")
		return
	_rig.reset_bind_pose()
	if not _rig._caps.is_empty():
		_fail("reset_bind_pose räumt Spikes/GutBed nicht auf")
		return
	_ok("Stumpf-Veredelung OK (Spikes + GutBed + Organchunks, Respawn-sicher)")


## (C) Bullet-Decal-Ring-Buffer + Muzzle-Flash-Pool (HL2).
func _check_bullet_decal_and_flash() -> void:
	var before := Gore.get_bullet_decals_written()
	Gore.spawn_bullet_decal(Vector3(0, 2, 0), Vector3.UP, 0.16)
	if Gore.get_bullet_decals_written() != before + 1:
		_fail("Bullet-Decal-Zähler inkrementiert nicht")
		return
	Gore.flash_muzzle(Vector3(0, 2, 0))
	if Gore.get_active_flash_count() < 1:
		_fail("flash_muzzle aktiviert kein Licht")
		return
	for i in 12:
		Gore._process(0.05)
	if Gore.get_active_flash_count() != 0:
		_fail("Flash-Licht klingt nicht ab")
		return
	_ok("HL2-Einschläge OK (Bullet-Decals + Muzzle-Flash-Pool)")


## (B) Tropfen-Spur: verwundete NPCs setzen Boden-Decals.
func _check_bleeder() -> void:
	var fake := Node3D.new()
	fake.name = "FakeBleeder"
	fake.position = Vector3(0, 55, 0)
	add_child(fake)
	var decals_before := Gore.get_decals_written()
	Gore.register_bleeder(fake, 2.0)
	if Gore.get_bleeder_count() < 1:
		_fail("register_bleeder registriert keinen Bleeder")
		fake.queue_free()
		return
	for i in 6:
		Gore._process(0.3)
	if Gore.get_decals_written() <= decals_before:
		_fail("Bleeder setzt keine Tropfen-Decals")
		fake.queue_free()
		return
	Gore.unregister_bleeder(fake)
	if Gore.get_bleeder_count() != 0:
		_fail("unregister_bleeder entfernt den Bleeder nicht")
		fake.queue_free()
		return
	fake.queue_free()
	_ok("Tropfen-Spur OK (Bleeder → Decals, Unregister sauber)")


## (C/F) HL2-Umgebung der Open World (Glow/Fog/Adjustment) + iGPU-Gesetz.
func _check_hl2_environment() -> void:
	if _world == null:
		_fail("Welt instanziiert nicht")
		return
	var env: Environment = null
	for we in _world.find_children("*", "WorldEnvironment", true, false):
		env = (we as WorldEnvironment).environment
		break
	if env == null:
		_fail("WorldEnvironment fehlt")
		return
	if not env.glow_enabled:
		_fail("Glow aus — HL2-Bloom fehlt")
		return
	if env.glow_hdr_threshold > 1.1:
		_fail("Glow-Schwelle zu hoch (%.2f)" % env.glow_hdr_threshold)
		return
	if env.fog_aerial_perspective < 0.5:
		_fail("Fog-Aerial-Perspektive zu niedrig")
		return
	if not env.adjustment_enabled or env.adjustment_saturation < 1.05:
		_fail("Color-Adjustment (Saturation ≥ 1.05) fehlt — HL2-Ton fehlt")
		return
	if env.ssao_enabled or env.ssil_enabled or env.sdfgi_enabled or env.volumetric_fog_enabled:
		_fail("iGPU-Gesetz verletzt (SSAO/SSIL/SDFGI/Volumetric an)")
		return
	_ok("HL2-Atmosphäre OK (Glow, Fog, Color-Grade, iGPU-Gesetz)")


## (F) Systeme intakt: neue + alte Gore-API, Destruction, Werkbank.
func _check_systems_intact() -> void:
	var methods := ["spawn_blood_pool", "burst_blood", "burst_arterial", "burst_mist",
		"spawn_guts", "spawn_bone_shards", "expose_guts", "flash_muzzle",
		"spawn_bullet_decal", "spawn_wall_splat", "register_bleeder", "get_decals_written"]
	for m in methods:
		if not Gore.has_method(m):
			_fail("Gore.%s fehlt" % m)
			return
	if get_node_or_null("/root/Destruction") == null:
		_fail("Destruction-Autoload fehlt")
		return
	var destr := get_node_or_null("/root/Destruction")
	if destr == null or int(destr.call("get_structure_count")) <= 0:
		_fail("Destruction-System/Strukturen fehlen")
		return
	_ok("Systeme intakt OK (Gore-API inkl. Phase 53, Destruction: %d Strukturen)" % int(destr.call("get_structure_count")))


func _finish() -> void:
	if _failures.is_empty():
		print("[P54] PASS — Gesichter, Gore++, HL2-Grafik grün")
		get_tree().quit(0)
	else:
		print("[P54] FAIL — %d Fehler: %s" % [_failures.size(), "; ".join(_failures)])
		get_tree().quit(1)
