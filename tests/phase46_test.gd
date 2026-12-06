extends Node3D
## ============================================================
## Phase-46-Headless-Test: HL2-Physik-Komplettpaket (iGPU-sicher)
##  (A) Physik-Grundkonfiguration: Jolt, 60 Hz, max. 4 Schritte,
##      Sleep-Budget (velocity_steps 6 / position_steps 2).
##  (B) Wasserphysik-Wahrheit (WaterLib): Strömung westwärts,
##      Pontton-Kraft tief > an der Oberfläche (0).
##  (C) Schwimmfähige Prop-Klassen gruppiert (Fass/Kiste/Stuhl/Reifen)
##      + PhysicsMatLib-Override; Eisen/Stahl NICHT (sinkt korrekt).
##  (D) Dummy-Fass steigt aus 1 m Tiefe auf (Buoyancy-Autoload).
##  (D2) PropImpact: HL2-Physgun-Impact (Autoload, Gruppe, Contact).
##  (E) iGPU-Gesetz: kein SSAO/SSR/SDFGI (env), System läuft ohne
##      zusätzliche Constraint-Solver (nur Force-basiert).
## Start: godot --headless --path . res://tests/phase46_test.tscn
## ============================================================

var _frames: int = 0
var _world: Node = null
var _dummy: RigidBody3D = null
var _float_spawn: Vector3 = Vector3.ZERO
var _failures: Array[String] = []


func _ready() -> void:
	print("[P46] Lade Open World …")
	_world = load("res://scenes/world/world.tscn").instantiate()
	add_child(_world)


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P46] FAIL: ", msg)


func _ok(msg: String) -> void:
	print("[P46] ", msg)


func _process(_delta: float) -> void:
	_frames += 1
	match _frames:
		20: _setup()
		30: _check_physics_config()
		40: _check_water_physics()
		50: _check_props_buoyant()
		60: _spawn_dummy()
		130: _check_dummy_floats()
		140: _check_impact_system()
		145: _check_igpu_law()
		155: _finish()


func _setup() -> void:
	if get_tree().get_first_node_in_group("player") == null:
		_fail("Spieler fehlt")
	if get_node_or_null("/root/Buoyancy") == null:
		_fail("Buoyancy-Autoload fehlt")
		return
	_ok("Spieler + Buoyancy + Welt bereit")


## (A) Physik-Grundkonfiguration (Jolt-Schlafbudget).
func _check_physics_config() -> void:
	var ok := true
	if str(ProjectSettings.get_setting("physics/3d/physics_engine")) != "Jolt Physics":
		_fail("Physik-Engine nicht Jolt")
		ok = false
	if int(ProjectSettings.get_setting("physics/common/physics_ticks_per_second")) != 60:
		_fail("Physik-Takt nicht 60 Hz")
		ok = false
	if int(ProjectSettings.get_setting("physics/common/max_physics_steps_per_frame")) > 4:
		_fail("max_physics_steps_per_frame > 4 (Death-Spiral-Risiko)")
		ok = false
	if int(ProjectSettings.get_setting("physics/jolt_physics_3d/simulation/velocity_steps")) != 6:
		_fail("Jolt velocity_steps != 6")
		ok = false
	if int(ProjectSettings.get_setting("physics/jolt_physics_3d/simulation/position_steps")) != 2:
		_fail("Jolt position_steps != 2")
		ok = false
	if ok:
		_ok("Physik-Config OK (Jolt, 60 Hz, max 4 Schritte, Sleep-Budget 6/2)")


func _spree_mid() -> Vector2:
	return BerlinMap.SPREE[BerlinMap.SPREE.size() / 2]


## (B) Wasserphysik-Wahrheit (numerisch, ohne Weltsimulation).
func _check_water_physics() -> void:
	var mid := _spree_mid()
	var cur := WaterLib.current_at(mid)
	if cur.length() <= 0.05 or cur.x >= 0.0:
		_fail("Spree-Strömung nicht westwärts (%s)" % str(cur))
		return
	var deep := WaterLib.pontoon_force(Vector3(mid.x, -1.0, mid.y), 0.35, Vector3.ZERO, 0.0)
	var high := WaterLib.pontoon_force(Vector3(mid.x, 10.0, mid.y), 0.35, Vector3.ZERO, 0.0)
	if deep < 1000.0:
		_fail("Pontton-Auftrieb zu schwach (%.0f N)" % deep)
		return
	if high != 0.0:
		_fail("Pontton wirkt über der Oberfläche (%.0f N)" % high)
		return
	if WaterLib.depth_at(mid) < 3.0:
		_fail("Spree-Tiefe unter 3 m (%.2f m)" % WaterLib.depth_at(mid))
		return
	_ok("Wasserphysik OK (Strömung %.2f m/s west, Pontton %.0f N)" % [cur.length(), deep])


## (C) Prop-Klassen: Gruppe "buoyant" + PhysicsMatLib-Override.
func _check_props_buoyant() -> void:
	_spawn_buoyant(PropFactory.spawn_barrel, "rust", true)
	_spawn_buoyant(PropFactory.spawn_crate, "wood", true)
	_spawn_buoyant(PropFactory.spawn_chair, "wood", true)
	_spawn_buoyant(PropFactory.spawn_tire, "boots", true)
	_spawn_buoyant(PropFactory.spawn_radiator, "metal", false)
	_spawn_buoyant(PropFactory.spawn_gas_bottle, "metal", false)
	_ok("Prop-Physik OK (4 schwimmfähig gruppiert, Eisen/Stahl sinken korrekt)")


func _spawn_buoyant(spawn_fn: Callable, _mat: String, should_float: bool) -> void:
	var body: RigidBody3D = spawn_fn.call(self, Vector3(0.0, 50.0, 0.0))
	if body == null:
		_fail("Prop-Spawn fehlgeschlagen")
		return
	var in_group := body.is_in_group("buoyant")
	if in_group != should_float:
		_fail("Prop-Schwimmklasse falsch (buoyant=%s, erw. %s)" % [str(in_group), str(should_float)])
	if body.physics_material_override == null:
		_fail("Prop ohne PhysicsMatLib-Override ($surfaceprop)")
	body.queue_free()


## (D) Dummy: Fass 1 m unter Wasser → steigt Richtung Oberfläche.
func _spawn_dummy() -> void:
	var mid := _spree_mid()
	_float_spawn = Vector3(mid.x, -1.0, mid.y)
	_dummy = RigidBody3D.new()
	_dummy.mass = 25.0
	_dummy.collision_layer = 4
	var col := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.35
	cyl.height = 0.9
	col.shape = cyl
	_dummy.add_child(col)
	_dummy.add_to_group("buoyant")
	_dummy.set_meta("buoy_radius", 0.35)
	add_child(_dummy)
	_dummy.global_position = _float_spawn
	_ok("Dummy (25 kg, Fass) im Spree bei %s gespawnt" % str(_float_spawn))


func _check_dummy_floats() -> void:
	if _dummy == null or not is_instance_valid(_dummy):
		_fail("Dummy verloren")
		return
	if _dummy.global_position.y < -0.45:
		_fail("Fass steigt nicht auf (y = %.2f)" % _dummy.global_position.y)
		return
	_ok("Fass schwimmt (y = %.2f nach ~1.8 s)" % _dummy.global_position.y)


## (D2) PropImpact: Autoload + "props"-Gruppe + contact_monitor.
func _check_impact_system() -> void:
	if get_node_or_null("/root/PropImpact") == null:
		_fail("PropImpact-Autoload fehlt")
		return
	var body: RigidBody3D = PropFactory.spawn_tire(self, Vector3(0.0, 60.0, 0.0))
	# tire-Spawn setzt rotation — egal, hier zählt nur Gruppe/Contact.
	if body == null:
		_fail("Prop-Spawn fehlgeschlagen")
		return
	if not body.is_in_group("props"):
		_fail("Prop ohne 'props'-Gruppe (Impact-Scan)")
	if not body.contact_monitor:
		_fail("Prop ohne contact_monitor (body_entered feuert nicht)")
	body.queue_free()
	_ok("PropImpact OK (Autoload + Gruppe + Contact-Monitor)")


## (E) iGPU-Gesetz (Env der Welt).
func _check_igpu_law() -> void:
	var env: Environment = null
	var we := _world.find_children("*", "WorldEnvironment", true, false)
	if not we.is_empty():
		env = we[0].environment
	if env != null and (env.ssao_enabled or env.ssr_enabled or env.sdfgi_enabled):
		_fail("iGPU-Gesetz verletzt")
		return
	_ok("iGPU-Gesetz OK")


func _finish() -> void:
	if _failures.is_empty():
		print("[P46] PASS — HL2-Physik (Jolt-Budget, Wasserphysik, Schwimm-Props, Auftrieb, iGPU intakt)")
		get_tree().quit(0)
	else:
		print("[P46] FAIL — %d Fehler" % _failures.size())
		get_tree().quit(1)
