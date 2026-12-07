extends Node
## ============================================================
## Phase-57-Headless-Test: Gore/Ragdoll-Politur — 2 Decal-Ebenen
## ------------------------------------------------------------
##  (A) Layer-Isolation: spawn_blood_pool schreibt NUR in die
##      Pool-Ebene (pools_written +1), Splat-Ebene bleibt unverändert.
##  (B) Pool-Ring-Buffer: MAX_BLOOD_POOLS + 5 Spawns umringen korrekt,
##      pool_index == (start + MAX + 5) % MAX.
##  (C) Splat-Ring unabhängig: 10 spawn_decal erhöhen Splat-Ring-Index
##      exakt um 10, ohne die Pool-Ebene anzufassen.
##  (D) Überlagerung: 3 Pools am selben Punkt — alle 3 Slots belegt
##      (Ring-Index wandert um 3), keine Schreibkollision.
##  (E) get_decal_layers() >= 2 und Perf-Zeile enthält "Pools".
## Start: godot --headless --path . res://tests/phase57_test.tscn
## ============================================================

var _frame := 0
var _failures: Array[String] = []


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P57] FAIL: ", msg)


func _ok(msg: String) -> void:
	print("[P57] ", msg)


func _process(_delta: float) -> void:
	_frame += 1
	if _frame != 5:
		return
	_check_layer_isolation()
	_check_pool_ring()
	_check_splat_ring_independent()
	_check_overlap()
	_check_layers_reported()
	_finish()


func _check_layer_isolation() -> void:
	var pool_before := Gore.get_pools_written()
	var splat_before := Gore.get_decals_written()
	Gore.spawn_blood_pool(Vector3(1.0, 0.03, 1.0), 1.6)
	if Gore.get_pools_written() != pool_before + 1:
		_fail("Pool-Zähler erhöht sich nicht (+1 erwartet)")
	elif Gore.get_decals_written() != splat_before:
		_fail("Pool belegt Splat-Ring (Isolation gebrochen)")
	else:
		_ok("Layer-Isolation OK (Pool schreibt nur in Pool-Ebene)")


func _check_pool_ring() -> void:
	var start: int = Gore.get_pool_index()
	var written_before: int = Gore.get_pools_written()
	var spawns: int = Gore.MAX_BLOOD_POOLS + 5
	for i in spawns:
		Gore.spawn_blood_pool(Vector3(2.0 + i * 0.05, 0.03, 2.0), 1.2)
	var idx: int = Gore.get_pool_index()
	var expected: int = (start + spawns) % Gore.MAX_BLOOD_POOLS
	if idx != expected:
		_fail("Pool-Ring-Index falsch (idx=%d, erwartet %d)" % [idx, expected])
	elif Gore.get_pools_written() != written_before + spawns:
		_fail("Pool-Ring-Zähler falsch (erwartet +%d)" % spawns)
	else:
		_ok("Pool-Ring-Buffer OK (idx=%d, MAX=%d)" % [idx, Gore.MAX_BLOOD_POOLS])


func _check_splat_ring_independent() -> void:
	var start: int = Gore.get_decal_index()
	var pool_before: int = Gore.get_pools_written()
	for i in 10:
		Gore.spawn_decal(Vector3(i * 0.1, 0.02, 3.0), Vector3.UP, 0.8)
	var idx: int = Gore.get_decal_index()
	var expected: int = (start + 10) % Gore.MAX_DECALS
	if idx != expected:
		_fail("Splat-Ring gestört (idx=%d, erwartet %d)" % [idx, expected])
	elif Gore.get_pools_written() != pool_before:
		_fail("Splats verunreinigen Pool-Ebene")
	else:
		_ok("Splat-Ring unabhängig von Pool-Ebene (idx=%d/%d)" % [idx, Gore.MAX_DECALS])


func _check_overlap() -> void:
	var idx0: int = Gore.get_pool_index()
	for i in 3:
		Gore.spawn_blood_pool(Vector3(4.0, 0.03, 4.0), 2.0)
	var idx1: int = Gore.get_pool_index()
	var expected: int = (idx0 + 3) % Gore.MAX_BLOOD_POOLS
	if idx1 != expected:
		_fail("Überlagerung am selben Punkt kollidiert (idx=%d, erwartet %d)" % [idx1, expected])
	else:
		_ok("Überlagerung OK (3 Pools, Ring +3, übereinander renderbar)")


func _check_layers_reported() -> void:
	if Gore.get_decal_layers() < 2:
		_fail("get_decal_layers() < 2 — Pool-Ebene fehlt")
	else:
		_ok("Decal-Ebenen: %d (Splat + Pool)" % Gore.get_decal_layers())
	var line: String = Gore.get_perf_line()
	if "Pools" not in line:
		_fail("Perf-Zeile enthält keine Pool-Angabe")
	else:
		_ok("Perf-HUD: Pool-Zähler vorhanden")


func _finish() -> void:
	if _failures.is_empty():
		print("[P57] PASS — Gore-Politur grün (2 Decal-Ebenen, Pool-Ring, keine Konflikte)")
		get_tree().quit(0)
	else:
		print("[P57] FAIL — %d Fehler: %s" % [_failures.size(), "; ".join(_failures)])
		get_tree().quit(1)
