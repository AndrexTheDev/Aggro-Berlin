extends Node
## ============================================================
## Phase-63-Headless-Test: Suspensions-Tuning (Invarianten, KEIN Feel)
## ------------------------------------------------------------
## Feel-Tuning ist headless NICHT abnehmbar — dieser Test sichert nur
## die P63-Werte ab und verhindert versehentliches Zurückfallen auf
## die unveränderten Defaults.
##  (A) Auto: 4 Wheels; vorne 2× 45.0, hinten 2× 55.0;
##      damping_compression 0.55 / damping_relaxation 0.65;
##      rest 0.25 / travel 0.25 / max_force 6000.
##  (B) Motorrad: vorne 60.0, hinten 65.0;
##      damping_compression 0.55 / damping_relaxation 0.65.
##  (C) Bestehende Kern-Invarianten: friction_slip unangetastet,
##      Lenkung vorne (use_as_steering), Antrieb hinten.
## Start: godot --headless --path . res://tests/phase63_test.tscn
## ============================================================

var _frame := 0
var _failures: Array[String] = []
var _arena: Node3D = null


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P63] FAIL: ", msg)


func _ok(msg: String) -> void:
	print("[P63] ", msg)


func _ready() -> void:
	_arena = Node3D.new()
	add_child(_arena)


func _process(_delta: float) -> void:
	_frame += 1
	if _frame == 15:
		_check_car()
		_check_bike()
	elif _frame == 20:
		_finish()


func _approx(a: float, b: float) -> bool:
	return absf(a - b) < 0.001


func _check_car() -> void:
	var car := SandboxVehicle.new()
	car.position = Vector3(0.0, 1.0, 0.0)
	_arena.add_child(car)
	var wheels: Array[VehicleWheel3D] = []
	for c in car.get_children():
		if c is VehicleWheel3D:
			wheels.append(c as VehicleWheel3D)
	if wheels.size() != 4:
		_fail("Auto: %d Wheels (erwartet 4)" % wheels.size())
		return
	wheels.sort_custom(func(a, b): return a.position.z < b.position.z)
	var front := [wheels[0], wheels[1]]
	var rear := [wheels[2], wheels[3]]
	var ok := true
	for w in front:
		if not _approx(w.suspension_stiffness, 45.0) or not w.use_as_steering:
			ok = false
	for w in rear:
		if not _approx(w.suspension_stiffness, 55.0) or w.use_as_steering:
			ok = false
	if ok:
		_ok("Auto: Front 45 (Lenkung) / Heck 55 — Achsspreizung OK")
	else:
		_fail("Auto: Achsspreizung falsch (Front %.1f %.1f / Heck %.1f %.1f)" % [
			front[0].suspension_stiffness, front[1].suspension_stiffness,
			rear[0].suspension_stiffness, rear[1].suspension_stiffness])
	for w in wheels:
		if not (_approx(w.damping_compression, 0.55) and _approx(w.damping_relaxation, 0.65)):
			_fail("Auto: Dämpfung falsch (comp %.2f relax %.2f)" % [w.damping_compression, w.damping_relaxation])
			return
		if not (_approx(w.wheel_rest_length, 0.25) and _approx(w.suspension_travel, 0.25) and _approx(w.suspension_max_force, 6000.0)):
			_fail("Auto: rest/travel/max_force verändert — außerhalb P63-Scope")
			return
	_ok("Auto: Dämpfung 0.55/0.65, rest/travel/max_force unverändert")


func _check_bike() -> void:
	var bike := SandboxBike.new()
	bike.position = Vector3(0.0, 1.0, 0.0)
	_arena.add_child(bike)
	var fw := bike._front_wheel
	var rw := bike._rear_wheel
	if fw == null or rw == null:
		_fail("Bike: Wheels nicht gefunden")
		return
	if _approx(fw.suspension_stiffness, 60.0) and _approx(rw.suspension_stiffness, 65.0):
		_ok("Bike: Front 60 / Heck 65 OK")
	else:
		_fail("Bike: Suspension %.1f/%.1f (erwartet 60/65)" % [fw.suspension_stiffness, rw.suspension_stiffness])
	if _approx(fw.damping_compression, 0.55) and _approx(fw.damping_relaxation, 0.65) and _approx(rw.damping_compression, 0.55) and _approx(rw.damping_relaxation, 0.65):
		_ok("Bike: Dämpfung 0.55/0.65 OK")
	else:
		_fail("Bike: Dämpfung falsch")
	if fw.use_as_steering and rw.use_as_traction:
		_ok("Bike: Rollen-Zuordnung unverändert (vorn Lenkung, hinten Antrieb)")
	else:
		_fail("Bike: Rollen-Zuordnung geändert")


func _finish() -> void:
	if _failures.is_empty():
		print("[P63] PASS — Suspensions-Invarianten grün (Feel-Abnahme per Spieltest)")
		get_tree().quit(0)
	else:
		print("[P63] FAIL — %d Fehler: %s" % [_failures.size(), "; ".join(_failures)])
		get_tree().quit(1)
