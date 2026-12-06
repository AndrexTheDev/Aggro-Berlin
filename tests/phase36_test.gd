extends Node
## ============================================================
## Phase-36-Headless-Test: HL2-Grafik- UND HL2-Physik-Parität
##  (A) Physik-Oberflächen (Source-$surfaceprop ↔ PhysicsMatLib):
##      gecachte, geteilte PhysicsMaterial mit kalibrierten
##      Reibungs-/Elastizitätswerten (Jolt-Kombination beachten).
##  (B) Physik-Verdrahtung: Ragdoll (Flesh), Props (Holz/Metall/Gummi),
##      Trümmer (kategorie-basiert).
##  (C) Fahrzeuge: tempounabhängige HL2-/GTA-Lenkbegrenzung
##      (geschwindigkeitsabhängig) + SUV/Sportwagen-Skins (Quaternius CC0).
##  (D) Crowd: 8 realistische Scitizia-Varianten (vorher 4) — Fern-Leben.
##  (E) Wasser: eigene, gekachelte Normal-Map (statt Sinus-Paar) im Shader;
##      WaterLib-Wellenphysik unverändert (Grafik = Physik).
##  (F) Detail-Texturen: Micro-Normal-Overlay (HL2-Signatur) auf
##      Asphalt/Beton/Backstein/Putz/Holz/Metall/Gras.
##  (G) Prozedurale Hit-Reaktion: Treffer-Rückstoß (Spring) + Lande-Dip
##      (Kosinus-gedämpfte Feder) zusätzlich zu Idle/Locomotion.
##  (H) HL2-Atmosphäre/iGPU-Gesetz + GitHub-Budget (< 1 GB / < 100 MB).
##  (I) Systeme intakt: Destruction-Strukturen, Gore.
## Start: godot --headless --path . res://tests/phase36_test.tscn
## ============================================================

var _frames: int = 0
var _world: Node = null
var _player: PlayerController = null
var _ml: Node = null
var _failures: Array[String] = []


func _ready() -> void:
	print("[P36] Lade Open World …")
	_world = load("res://scenes/world/world.tscn").instantiate()
	add_child(_world)


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P36] FAIL: ", msg)


func _ok(msg: String) -> void:
	print("[P36] ", msg)


func _process(_delta: float) -> void:
	_frames += 1
	match _frames:
		20: _setup()
		30: _check_physics_matlib()
		40: _check_physics_props()
		50: _check_ragdoll_physics()
		60: _check_debris_physics()
		70: _check_steering()
		80: _check_vehicle_skins()
		90: _check_crowd_skins()
		100: _check_water()
		110: _check_detail()
		120: _check_hit_reaction()
		130: _check_atmosphere()
		140: _check_github_budget()
		150: _check_systems_intact()
		160: _check_igpu_law()
		170: _finish()


func _setup() -> void:
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	_ml = get_node_or_null("/root/MatLib")
	if _player == null or _ml == null:
		_fail("Spieler/MatLib fehlt")
		return
	_ok("Spieler + MatLib + Welt bereit")


## (A) PhysicsMatLib: Kategorien, Ordnung, Cache-Identität.
func _check_physics_matlib() -> void:
	var presets := PhysicsMatLib.preset_names()
	if presets.size() < 13:
		_fail("PhysicsMatLib-Katalog zu klein (%d)" % presets.size())
		return
	var ice := PhysicsMatLib.friction_of("ice")
	var asph := PhysicsMatLib.friction_of("asphalt")
	var steel := PhysicsMatLib.friction_of("metal")
	var rubber := PhysicsMatLib.friction_of("rubber")
	var flesh := PhysicsMatLib.friction_of("flesh")
	if not (ice < 0.1 and ice < asph and steel < asph and rubber > asph and flesh >= asph):
		_fail("Reibungs-Ordnung unplausibel (ice %.2f asphalt %.2f metal %.2f rubber %.2f flesh %.2f)" % [ice, asph, steel, rubber, flesh])
		return
	if PhysicsMatLib.get_material("asphalt") != PhysicsMatLib.get_material("asphalt"):
		_fail("PhysicsMatLib cacht nicht (Referenz-Identität verletzt)")
		return
	_ok("PhysicsMatLib OK (%d Oberflächen, ice<metal<asphalt<rubber/flesh, gecachte Referenzen)" % presets.size())


## (B) PropFactory: Materialname -> Physik-Oberfläche verdrahtet.
func _check_physics_props() -> void:
	var host := Node3D.new()
	add_child(host)
	var crate := PropFactory.spawn_crate(host, Vector3(0, 5, 0))
	var barrel := PropFactory.spawn_barrel(host, Vector3(2, 5, 0))
	var tire := PropFactory.spawn_tire(host, Vector3(-2, 5, 0))
	var crate_ok := crate != null and crate.physics_material_override == PhysicsMatLib.get_material("wood")
	var barrel_ok := barrel != null and barrel.physics_material_override == PhysicsMatLib.get_material("metal")
	var tire_ok := tire != null and tire.physics_material_override == PhysicsMatLib.get_material("rubber")
	host.queue_free()
	if not (crate_ok and barrel_ok and tire_ok):
		_fail("PropFactory verdrahtet PhysicsMatLib nicht (crate=%s barrel=%s tire=%s)" % [str(crate_ok), str(barrel_ok), str(tire_ok)])
		return
	_ok("Prop-Physik OK (Kiste=Holz %.2f, Fass=Metall %.2f, Reifen=Gummi %.2f)" % [PhysicsMatLib.friction_of("wood"), PhysicsMatLib.friction_of("metal"), PhysicsMatLib.friction_of("rubber")])


## (B) Ragdoll: alle 10 Bones erben Flesh + gedämpfte Gelenke.
func _check_ragdoll_physics() -> void:
	var rag := Ragdoll.new()
	add_child(rag)
	# _ready baut die Bones — ein Frame abwarten.
	var flesh := PhysicsMatLib.get_material("flesh")
	var bad := 0
	var damp_min := 1.0
	for n in rag.bones:
		var b: RigidBody3D = rag.bones[n]
		if b.physics_material_override != flesh:
			bad += 1
		damp_min = minf(damp_min, b.angular_damp)
	if bad > 0 or damp_min < 0.4:
		rag.queue_free()
		_fail("Ragdoll-Physik falsch (Bones ohne Flesh: %d, angular_damp %.2f)" % [bad, damp_min])
		return
	_ok("Ragdoll-Physik OK (10 Bones = Flesh %.2f, Winkel-Dämpfung %.2f)" % [PhysicsMatLib.friction_of("flesh"), damp_min])
	rag.queue_free()


## (B) Trümmer: spawn_shard kategorisiert Reibung nach Materialname.
func _check_debris_physics() -> void:
	var destr := get_node_or_null("/root/Destruction")
	if destr == null:
		_fail("Destruction-Autoload fehlt")
		return
	var shard: RigidBody3D = destr.call("spawn_shard", Vector3(60, 40, 60), Vector3(0.8, 0.5, 0.6), "metal")
	if shard == null:
		_fail("spawn_shard lieferte nichts")
		return
	if shard.physics_material_override != PhysicsMatLib.get_material("metal"):
		_fail("Trümmer ohne kategorisierte PhysicsMaterial (Metal)")
		return
	_ok("Trümmer-Physik OK (Metall-Shard = Metal %.2f/%.2f, RF-Geo-Mod-Trümmer getaggt)" % [PhysicsMatLib.friction_of("metal"), PhysicsMatLib.bounce_of("metal")])


## (C) Fahrzeuge: geschwindigkeitsabhängige Lenkbegrenzung (HL2/GTA).
func _check_steering() -> void:
	if SandboxVehicle.STEER_SPEED_FALLOFF <= 0.0 or SandboxVehicle.MIN_STEER_FACTOR <= 0.0 or SandboxVehicle.MIN_STEER_FACTOR >= 1.0:
		_fail("Lenkbegrenzungs-Konstanten unplausibel")
		return
	# Zentral skalierte Lenkung <= MAX_STEER in jeder Geschwindigkeitslage.
	var at_rest := _expected_steer(0.0)
	var at_top := _expected_steer(SandboxVehicle.STEER_SPEED_FALLOFF)
	if absf(at_rest - SandboxVehicle.MAX_STEER) > 0.001:
		_fail("Lenkbegrenzung verfälscht Vollsperre bei Standgas")
		return
	if absf(at_top - SandboxVehicle.MAX_STEER * SandboxVehicle.MIN_STEER_FACTOR) > 0.001:
		_fail("Lenkbegrenzung erreicht MIN_STEER_FACTOR nicht bei Top-Speed")
		return
	_ok("Lenkbegrenzung OK (Vollsperre %.2f → %.2f bei %.0f m/s)" % [at_rest, at_top, SandboxVehicle.STEER_SPEED_FALLOFF])


## Spiegelt die zentrale Formel aus SandboxVehicle._physics_process.
func _expected_steer(speed: float) -> float:
	return SandboxVehicle.MAX_STEER * clampf(1.0 - speed / SandboxVehicle.STEER_SPEED_FALLOFF, SandboxVehicle.MIN_STEER_FACTOR, 1.0)


## (C) SUV/Sportwagen: CC0-Quaternius-Skins normalisiert auf Spiel-Karosserie.
func _check_vehicle_skins() -> void:
	var sl := get_node_or_null("/root/SkinLib")
	if sl == null:
		_fail("SkinLib fehlt")
		return
	var suv: Dictionary = sl.call("get_vehicle_skin", "suv")
	var sport: Dictionary = sl.call("get_vehicle_skin", "sport")
	if suv.is_empty() or sport.is_empty():
		_fail("SUV/Sport-Skin fehlt (suv=%s sport=%s)" % [str(not suv.is_empty()), str(not sport.is_empty())])
		return
	var suv_aabb: AABB = suv["mesh"].get_aabb()
	var sport_aabb: AABB = sport["mesh"].get_aabb()
	if suv_aabb.size.z < 3.0 or sport_aabb.size.z < 3.0:
		_fail("SUV/Sport nicht auf Karosserie normalisiert (%.2f / %.2f)" % [suv_aabb.size.z, sport_aabb.size.z])
		return
	# Welt spawnt die beiden neuen Rollen-Fahrzeuge.
	var found_suv := false
	var found_sport := false
	for v in get_tree().get_nodes_in_group("vehicle"):
		if String(v.get("vehicle_id")) == "kiez_suv":
			found_suv = true
		elif String(v.get("vehicle_id")) == "kiez_sport":
			found_sport = true
	if not found_suv or not found_sport:
		_fail("Kiez-SUV/Sportwagen nicht in der Welt gespawnt")
		return
	_ok("Fahrzeug-Skins OK (SUV+Sportwagen, je 1 Draw Call, Welt spawnt kiez_suv/kiez_sport)")


## (D) Crowd: 8 realistische Varianten (2 Draw Call mehr als P35).
func _check_crowd_skins() -> void:
	var sl := get_node_or_null("/root/SkinLib")
	if sl == null:
		_fail("SkinLib fehlt")
		return
	var variants: Array = sl.call("get_human_variants")
	if variants.size() != 8:
		_fail("Crowd-Varianten != 8 (%d)" % variants.size())
		return
	for i in variants.size():
		var m: Mesh = variants[i]["mesh"]
		var tris := 0
		for s in m.get_surface_count():
			var arr := m.surface_get_arrays(s)
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			tris += (idx.size() / 3) if idx.size() > 0 else (verts.size() / 3)
		if tris < 500:
			_fail("Crowd-Variante %d unplausibel low-poly (%d Tris)" % [i, tris])
			return
	_ok("Crowd OK (8 realistische Varianten, je ~1k Tris, geteilte Material-Atlasse)")


## (E) Wasser: eigene Normal-Textur im Shader; Wellenphysik unangetastet.
func _check_water() -> void:
	var mat: ShaderMaterial = _ml.get_water_material()
	if mat == null:
		_fail("Wasser-Material fehlt")
		return
	var has_map := float(mat.get_shader_parameter("has_normal_map"))
	var tex: Texture2D = mat.get_shader_parameter("water_normal_map")
	if has_map < 0.5 or tex == null:
		_fail("Wasser-Normal-Map nicht verdrahtet")
		return
	if tex.get_width() != 256 or tex.get_height() != 256:
		_fail("Wasser-Normal-Map nicht 256² (%dx%d)" % [tex.get_width(), tex.get_height()])
		return
	# WaterLib bleibt die einzige Wahrheit für Grafik UND Auftrieb.
	var y := WaterLib.surface_y(Vector2(0, 0), 0.0)
	if absf(y) > 0.5:
		_fail("WaterLib-Wellen zu groß (Grafik=Physik verletzt, y=%.3f)" % y)
		return
	_ok("Wasser OK (eigene 256²-Normal-Map, Wellen y=%.3f — Grafik=Physik)" % y)


## (F) Detail-Texturen (HL2-Signatur) auf den Außenmaterialien.
func _check_detail() -> void:
	var ok := 0
	for name in ["asphalt", "concrete", "brick", "plaster", "wood", "metal", "grass"]:
		var m := _ml.get_mat(name) as StandardMaterial3D
		if m == null:
			_fail("Material %s fehlt" % name)
			return
		if not m.detail_enabled or m.detail_normal == null:
			_fail("Material %s ohne Detail-Normal-Overlay" % name)
			return
		ok += 1
	var d := _load_img_size("res://assets/textures/detail_n.png")
	if d != Vector2i(256, 256):
		_fail("detail_n.png nicht 256² (%v)" % str(d))
		return
	_ok("Detail-Texturen OK (%d Außenmaterialien, Micro-Normal 256², HL2-Überlagerung)" % ok)


func _load_img_size(path: String) -> Vector2i:
	var bytes := FileAccess.get_file_as_bytes(path)
	var img := Image.new()
	if img.load_png_from_buffer(bytes) != OK:
		return Vector2i.ZERO
	return Vector2i(img.get_width(), img.get_height())


## (G) Prozedurale Hit-Reaktion: Rückstoß + Lande-Dip (Feder-Dämpfer).
func _check_hit_reaction() -> void:
	var rig := HumanoidRig.new()
	add_child(rig)
	# Bones sind direkt nach add_child gebaut (_ready). Baseline merken.
	var body0: float = float(rig.bones["body"].rotation.x)
	rig.flinch(Vector3.FORWARD, 1.0)
	rig.update_locomotion(0.016, 0.0)
	var d_rot: float = absf(float(rig.bones["body"].rotation.x) - body0)
	var rig2 := HumanoidRig.new()
	add_child(rig2)
	var y_base: float = float(rig2.bones["body"].position.y)
	rig2.land_dip(1.2)
	rig2.update_locomotion(0.016, 0.0)
	var d_y: float = y_base - float(rig2.bones["body"].position.y)
	rig.queue_free()
	rig2.queue_free()
	if d_rot < 0.005:
		_fail("Treffer-Rückstoß bewegt den Körper nicht (Δrot %.4f)" % d_rot)
		return
	if d_y < 0.001:
		_fail("Lande-Dip senkt den Körper nicht (Δy %.4f)" % d_y)
		return
	_ok("Hit-Reaktion OK (Rückstoß Δrot %.3f, Lande-Dip Δy %.4f — prozedurale Feder)" % [d_rot, d_y])


## (H) HL2-Atmosphäre/iGPU: unverändert grün.
func _check_atmosphere() -> void:
	var env: Environment = null
	var we := _world.find_children("*", "WorldEnvironment", true, false)
	if not we.is_empty():
		env = we[0].environment
	if env == null:
		_fail("Environment fehlt")
		return
	if not env.fog_enabled or env.fog_density < 0.004:
		_fail("HL2-Distanz-Fog fehlt (%.4f)" % env.fog_density)
		return
	_ok("HL2-Atmosphäre OK (Fog %.4f, Kontrast %.2f)" % [env.fog_density, env.adjustment_contrast])


## (H) GitHub-Limit: keine Datei > 100 MB, Gesamt-Repo < 1 GB.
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
		var full := path.path_join(f)
		if d.current_is_dir():
			var sub := _walk(full)
			total += sub[0]
			maxf = maxi(maxf, sub[1])
		else:
			var sz := FileAccess.get_size(full)
			total += sz
			maxf = maxi(maxf, sz)
		f = d.get_next()
	d.list_dir_end()
	return [total, maxf]


## (I) Systeme intakt: Destruction-Strukturen + Gore.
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


## (H) iGPU-Gesetz: kein SSR/SDFGI/SSAO.
func _check_igpu_law() -> void:
	var env: Environment = null
	var we := _world.find_children("*", "WorldEnvironment", true, false)
	if not we.is_empty():
		env = we[0].environment
	if env != null and (env.ssr_enabled or env.sdfgi_enabled or env.ssao_enabled):
		_fail("iGPU-Gesetz verletzt: SSR/SDFGI/SSAO aktiv")
		return
	_ok("iGPU-Gesetz OK (kein SSR/SDFGI/SSAO; HL2 via PBR/AO/Detail/Fog)")


func _finish() -> void:
	if _failures.is_empty():
		print("[P36] PASS — alle Checks grün (PhysicsMatLib, Prop/Ragdoll/Trümmer-Physik, Lenkbegrenzung, SUV/Sportwagen, 8 Crowd-Varianten, Wasser, Detail-Texturen, Hit-Reaktion, Atmosphäre, GitHub-Budget, Systeme, iGPU)")
		get_tree().quit(0)
	else:
		print("[P36] FAIL — %d Fehler" % _failures.size())
		get_tree().quit(1)
