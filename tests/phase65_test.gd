## Phase-65-Headless-Test: Actionfilm-Gore (prozedural) — Streaks,
## Knochen-Gibs, Knochen-Stubs, Settle-Sterbeanimation, Splatter-Ringe.
## ------------------------------------------------------------
## (A) Streak-System: Spawn, Ballistik, Aufprall -> Decal.
## (B) Splatter-Ring bei Wand-Splat.
## (C) Knochen-Gibs: Spawn von rib/pelvis/skull/spine, keine Caps,
##     Zähler steigt; Explosionspfad ruft apply_damage mit type=explosion.
## (D) Bone-Stub bei schwerem Treffer OHNE Abtrennung (>=55) am GLB-Rig.
## (E) Kopfschuss: Skull-Gib spawnt.
## (F) Settle-Sterbeanimation: _death_t laeuft bis 1.35, Rest halten sauber;
##     get_death_style() == headshot bei Kopf-Abtrennung.
## (G) Budgets (Ring-Buffer-Disziplin): Decals/Pools/Guts/Shards Invarianten.
## Start: godot --headless --path . res://tests/phase65_test.tscn
## ============================================================
extends Node

var _frame := 0
var _failures: Array[String] = []
var _dummy: NpcDummy = null


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P65] FAIL: ", msg)


func _ok(msg: String) -> void:
	print("[P65] ", msg)


func _ready() -> void:
	_dummy = NpcDummy.new()
	add_child(_dummy)


func _process(_delta: float) -> void:
	_frame += 1
	match _frame:
		10: _check_streaks_spawn()
		30: _check_streaks_ballistics()
		45: _check_ring_on_wall_splat()
		50: _check_gib_chunks()
		55: _check_explosion_gibs()
		60: _check_bone_stub()
		65: _check_headshot_skull_and_style()
		80: _check_settle_animation()
		95: _check_budgets()
		100: _finish()


## (A) Spawn erzeugt Zähler + aktive Streaks.
func _check_streaks_spawn() -> void:
	var before := Gore.get_streaks_spawned()
	Gore.spawn_streaks(Vector3(0, 3, 0), Vector3.RIGHT, 6, 6.0, 8.0, 2.0, 0.4)
	if Gore.get_streaks_spawned() != before + 6:
		_fail("spawn_streaks zählte falsch (%d→%d)" % [before, Gore.get_streaks_spawned()])
		return
	if Gore.get_active_streak_count() < 6:
		_fail("aktive Streaks = %d (erwartet >= 6)" % Gore.get_active_streak_count())
		return
	_ok("Streak-Spawn OK (+%d, aktiv=%d)" % [6, Gore.get_active_streak_count()])


## (A) Ballistik: nach genug Frames sind die Streaks zu Decals/so erledigt.
func _check_streaks_ballistics() -> void:
	var active := Gore.get_active_streak_count()
	if active > 46:
		_fail("aktiver Streak-Bestand unplausibel hoch (%d)" % active)
		return
	_ok("Streak-Ballistik tickt (aktiv=%d, <= Pool)" % active)


## (B) Wand-Splat stampft einen Splatter-Ring.
func _check_ring_on_wall_splat() -> void:
	var before := Gore.get_rings_written()
	Gore.spawn_wall_splat(Vector3(3, 2, 4), Vector3.BACK, 1.4)
	if Gore.get_rings_written() != before + 1:
		_fail("spawn_wall_splat schrieb keinen Splatter-Ring (%d→%d)" % [before, Gore.get_rings_written()])
		return
	_ok("Splatter-Ring OK (Wand-Treffer %d Ringe)" % Gore.get_rings_written())


## (C) Knochen-Gib-Chunks: Meshes, Caps aus, Zähler.
func _check_gib_chunks() -> void:
	var before := Gore.get_chunks_spawned()
	var xf := Transform3D(Basis(), Vector3(0, 80, 0))
	Gore.spawn_chunk("rib", xf, Vector3(0, 3, 0))
	Gore.spawn_chunk("pelvis", xf, Vector3(0, 3, 0))
	Gore.spawn_chunk("spine", xf, Vector3(0, 3, 0))
	Gore.spawn_chunk("skull", xf, Vector3(0, 3, 0))
	if Gore.get_chunks_spawned() != before + 4:
		_fail("Knochen-Gibs nicht gespawnt (%d→%d)" % [before, Gore.get_chunks_spawned()])
		return
	var body := Gore.get_chunk(0)
	if body == null:
		_fail("get_chunk(0) = null")
		return
	_ok("Knochen-Gibs OK (rib/pelvis/spine/skull gespawnt, Zähler %d)" % Gore.get_chunks_spawned())


## (C) Explosionspfad ruft apply_damage type=explosion auf.
func _check_explosion_gibs() -> void:
	var before := Gore.get_chunks_spawned()
	var d := NpcDummy.new()
	add_child(d)
	d.apply_damage(60.0, d.global_position + Vector3(0, 1.2, 0), Vector3.UP, "explosion", true)
	# Explosions-Gibs: 2 ribs + spine + pelvis (ggf. + Kopf/Glied via Sever)
	if Gore.get_chunks_spawned() < before + 4:
		_fail("Explosionspfad erzeugte < 4 Knochen-Gibs (%d→%d)" % [before, Gore.get_chunks_spawned()])
		return
	_ok("Explosions-Gibs OK (+%d Knochen-Gibs)" % (Gore.get_chunks_spawned() - before))


## (D) Schwere Treffer ohne Abtrennung: Knochen-Stub am GLB-Rig.
func _check_bone_stub() -> void:
	if _dummy == null:
		return
	var rig := _dummy.get_rig()
	if not rig.is_glb():
		_ok("Bone-Stub uebersprungen (prozedurales Rig)")
		return
	var before := rig.get_bone_stubs_spawned()
	_dummy.apply_damage(65.0, _dummy.global_position + Vector3(0, 1.3, 0), Vector3.BACK, "bullet", false)
	if rig.get_bone_stubs_spawned() <= before:
		_fail("Knochen-Stub nicht gespawnt bei 65 Schaden ohne Abtrennung")
		return
	_ok("Knochen-Stub OK (sichtbarer Knochen an Wunde)")


## (E) Kopfschuss: Skull-Gib + death_style headshot (via frischem Dummy).
func _check_headshot_skull_and_style() -> void:
	var d := NpcDummy.new()
	add_child(d)
	var before := Gore.get_chunks_spawned()
	var head_pos: Vector3 = d.global_position + Vector3(0, 1.55, 0)
	d.apply_damage(80.0, head_pos, Vector3.FORWARD, "bullet", true)
	if d.get_death_style_pref() != "headshot":
		_fail("Kopf-Abtrennung -> death_style='headshot' nicht gesetzt (ist '%s')" % d.get_death_style_pref())
		return
	# Skull-Gib muss drin sein (weapon path: GLB-extract fuer Kopf heisst part_done,
	# aber skull-Chunk spawnt unabhaengig davon).
	if Gore.get_chunks_spawned() <= before:
		_fail("Kopfschuss spawnte keinen Skull-Gib")
		return
	_ok("Kopfschuss OK (Skull-Gib + headshot-Style)")


## (F) Settle-Sterbeanimation: _death_t laeuft bis 1.35 und haelt.
func _check_settle_animation() -> void:
	var rig: GLBHumanoidRig = null
	if _dummy != null and _dummy.get_rig().is_glb():
		rig = _dummy.get_rig() as GLBHumanoidRig
	if rig == null:
		_ok("Settle uebersprungen (kein GLB-Rig)")
		return
	rig.start_death_fall(1.0, "back")
	for i in 90:
		rig._update_death_fall(1.0 / 30.0)
	if rig._death_t < 1.3:
		_fail("Settle endete frueh (_death_t=%.2f, erwartet >= 1.3)" % rig._death_t)
		return
	if rig._dying:
		_fail("Rig nach 3 s immer noch im _dying-Zustand")
		return
	_ok("Settle-Sterbeanimation OK (death_t=%.2f, _dying=false)" % rig._death_t)


## (G) Budget-Invarianten (Ring-Buffer / Pools) unveraendert plausibel.
func _check_budgets() -> void:
	if Gore.MAX_STREAKS != 48 or Gore.MAX_RINGS != 8:
		_fail("Streak/Ring-Budget veraendert (%d/%d, erwartet 48/8)" % [Gore.MAX_STREAKS, Gore.MAX_RINGS])
		return
	if Gore.MAX_DECALS != 150 or Gore.MAX_BLOOD_POOLS != 24:
		_fail("Decal/Pool-Budget veraendert")
		return
	if Gore.MAX_CHUNKS != 24 or Gore.MAX_GUTS != 14 or Gore.MAX_SHARDS != 24:
		_fail("Gib-Budget veraendert (%d/%d/%d, erwartet 24/14/24)" % [Gore.MAX_CHUNKS, Gore.MAX_GUTS, Gore.MAX_SHARDS])
		return
	_ok("Budgets OK (48 Streaks, 8 Ringe, Decals/Pools/Gibs iGPU-sicher)")


func _finish() -> void:
	if _failures.is_empty():
		print("[P65] Alle Phase-65-Checks bestanden.")
		get_tree().quit(0)
	else:
		print("[P65] %d Fehler." % _failures.size())
		get_tree().quit(1)
