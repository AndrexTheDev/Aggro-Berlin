class_name Airfield
extends Node3D
## ============================================================
## Airfield — Startbahn + Flugzeug am Tempelhofer Feld (Phase 15)
## ------------------------------------------------------------
## Ein gemergtes Bahn-Mesh (1 Draw Call) + ein Box-Collider.
## Das Flugzeug steht erst bereit, wenn der Spieler nah genug ist —
## gleiche Streaming-Idee wie die Dampfer aus Phase 13.
## ------------------------------------------------------------
## PERFORMANCE: 1 Mesh, 1 Collider, 1 Flugzeug (nur in Nähe).
## Kein Pathfinding, keine Flug-KI, keine Wolken.
## ============================================================

const RUNWAY_LENGTH := 260.0
const RUNWAY_WIDTH := 22.0
## Die Bahn-Platte liegt über den Chunk-Böden (deren Oberkante auf y = 0
## liegt und Default-Reibung 1.0 hat) — sonst rollt das Flugzeug auf dem
## Boden statt auf dem (jetzt reibungsarmen, μ = 0.02) Asphalt.
const SLAB_TOP := 0.25
const ACTIVE_DIST := 320.0
const CHECK_INTERVAL := 0.5
## Bahn liegt auf +X vom Flugplatz-POI, damit der Anflug frei ist.
const RUNWAY_OFFSET := Vector3(150.0, 0.02, 0.0)
## Phase 17: Helipad neben der Bahn (Hubschrauber + Flugschule).
const HELI_OFFSET := Vector3(40.0, 0.02, 52.0)
const HELIPAD_RADIUS := 7.0

var _plane: SandboxPlane = null
var _heli: SandboxHeli = null
var _player: Node3D = null
var _timer: float = 0.0
var _base: Vector3 = Vector3.ZERO
var _runway_mi: MeshInstance3D = null
var _runway_body: StaticBody3D = null


## True, wenn eine Weltposition auf der Startbahn ODER dem Helipad liegt.
## Der prozedurale Chunk-Generator hält Gebäude/Bäume/Props davon frei —
## sonst steht ein Wohnblock im Startlauf und das Flugzeug endet als Wrack.
static func blocks_runway(pos: Vector2, margin: float = 0.0) -> bool:
	var p := BerlinPOI.by_id("flugplatz_tempelhof")
	if p.is_empty():
		return false
	var base: Vector3 = p["pos"]
	var c: Vector3 = base + RUNWAY_OFFSET
	if absf(pos.x - c.x) <= RUNWAY_LENGTH * 0.5 + margin \
			and absf(pos.y - c.z) <= RUNWAY_WIDTH * 0.5 + margin:
		return true
	# Phase 17: Helipad + Flugschul-Schild freihalten (Kreis als Quadrat).
	var h: Vector3 = base + HELI_OFFSET
	return absf(pos.x - h.x) <= HELIPAD_RADIUS + 4.0 + margin \
		and absf(pos.y - h.z) <= HELIPAD_RADIUS + 4.0 + margin


func _ready() -> void:
	add_to_group("airfield")
	var p := BerlinPOI.by_id("flugplatz_tempelhof")
	if not p.is_empty():
		_base = p["pos"]
	global_position = _base
	_build_runway()
	_build_helipad()


## Bahn + Mittellinie in EINEM Mesh, ein Material, ein Draw Call.
func _build_runway() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := RUNWAY_OFFSET
	WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(c.x, SLAB_TOP - 0.25, c.z)),
		Vector3(RUNWAY_LENGTH, 0.5, RUNWAY_WIDTH))
	# Mittellinie als kurze Striche (gehört ins selbe Mesh).
	for i in 13:
		var x := c.x - RUNWAY_LENGTH * 0.45 + float(i) * (RUNWAY_LENGTH * 0.9 / 12.0)
		WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(x, SLAB_TOP + 0.01, c.z)),
			Vector3(8.0, 0.02, 0.6))
	_runway_mi = MeshInstance3D.new()
	_runway_mi.mesh = st.commit()
	_runway_mi.material_override = MatLib.get_mat("asphalt")
	_runway_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_runway_mi)
	_runway_body = StaticBody3D.new()
	_runway_body.collision_layer = 1
	# Niedrige Reibung wie die Räder (Punkt-Kontakte): der Flugzeug-Body
	# selbst hat Reibung 0.02 — mit der Default-Reibung 1.0 der Bahn
	# kombiniert der Solver einen effektiven μ ≈ 0.3-0.45 und der Schub
	# (4200 N) deckelte den Vogel bei ~103 km/h, lange bevor die
	# Rotationsweite erreicht ist (P15-Diagnose 47653773226).
	var pm := PhysicsMaterial.new()
	pm.friction = 0.02
	pm.bounce = 0.0
	_runway_body.physics_material_override = pm
	add_child(_runway_body)
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(RUNWAY_LENGTH, 0.5, RUNWAY_WIDTH)
	col.shape = bs
	col.position = Vector3(c.x, SLAB_TOP - 0.25, c.z)
	_runway_body.add_child(col)   # direkt am Body


func _process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = CHECK_INTERVAL
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	if _player == null:
		return
	var d := _player.global_position.distance_to(global_position + RUNWAY_OFFSET)
	# Flugzeug nur in Nähe — aber nicht despawnen, wenn jemand drin sitzt
	# oder es gerade fliegt (sonst fällt der Spieler aus der Luft).
	if d <= ACTIVE_DIST:
		if _plane == null or not is_instance_valid(_plane):
			_spawn_plane()
	elif _plane != null and is_instance_valid(_plane):
		if not _plane.is_driven() and _plane.get_altitude() < 2.0:
			_plane.queue_free()
			_plane = null
	# Phase 17: Hubschrauber nur in Nähe (nicht despawnen wenn besetzt/fliegt).
	if d <= ACTIVE_DIST:
		if _heli == null or not is_instance_valid(_heli):
			_spawn_heli()
	elif _heli != null and is_instance_valid(_heli):
		if not _heli.is_driven() and _heli.get_altitude() < 2.0:
			_heli.queue_free()
			_heli = null


## Helipad: flacher Zylinder + „H"-Markierung (ein Mesh, ein Draw Call).
func _build_helipad() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := HELI_OFFSET
	WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(c.x, SLAB_TOP - 0.25, c.z)),
		Vector3(HELIPAD_RADIUS * 2.0, 0.5, HELIPAD_RADIUS * 2.0))
	# „H" aus drei Balken (gehört ins selbe Mesh).
	WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(c.x - 1.6, SLAB_TOP + 0.01, c.z)), Vector3(0.5, 0.02, 4.0))
	WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(c.x + 1.6, SLAB_TOP + 0.01, c.z)), Vector3(0.5, 0.02, 4.0))
	WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(c.x, SLAB_TOP + 0.01, c.z)), Vector3(3.2, 0.02, 0.5))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = MatLib.get_mat("asphalt")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	var pm2 := PhysicsMaterial.new()
	pm2.friction = 0.02
	pm2.bounce = 0.0
	body.physics_material_override = pm2
	add_child(body)
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(HELIPAD_RADIUS * 2.0, 0.5, HELIPAD_RADIUS * 2.0)
	col.shape = bs
	col.position = Vector3(c.x, SLAB_TOP - 0.25, c.z)
	body.add_child(col)


func _spawn_heli() -> void:
	_heli = SandboxHeli.new()
	_heli.heli_id = "tempelhof_heli"
	add_child(_heli)
	_heli.global_position = global_position + HELI_OFFSET + Vector3(0, 1.25, 0)
	_heli.rotation.y = -PI * 0.5


func get_heli() -> SandboxHeli:
	return _heli


func has_heli() -> bool:
	return _heli != null and is_instance_valid(_heli)


func get_helipad() -> Vector3:
	return global_position + HELI_OFFSET


func _spawn_plane() -> void:
	_plane = SandboxPlane.new()
	_plane.plane_id = "tempelhof_cessna"
	add_child(_plane)
	# Start am -X-Ende der Bahn, Nase nach +X (Bahn läuft längs X).
	# Vorwärts ist -Z, für +X also Yaw -90°.
	_plane.global_position = global_position + RUNWAY_OFFSET \
		+ Vector3(-RUNWAY_LENGTH * 0.42, 1.45, 0.0)
	_plane.rotation.y = -PI * 0.5


func get_plane() -> SandboxPlane:
	return _plane


func has_plane() -> bool:
	return _plane != null and is_instance_valid(_plane)


func get_runway_center() -> Vector3:
	return global_position + RUNWAY_OFFSET


func get_save_data() -> Dictionary:
	if not has_plane():
		return {}
	return _plane.get_save_data()


func load_save_data(d: Dictionary) -> void:
	if d.is_empty():
		return
	if not has_plane():
		_spawn_plane()
	_plane.apply_save_data(d)


## Phase 17: Heli-Zustand separat (alte Spielstände ohne "heli" bleiben gültig).
func get_heli_save_data() -> Dictionary:
	if not has_heli():
		return {}
	return _heli.get_save_data()


func load_heli_save_data(d: Dictionary) -> void:
	if d.is_empty():
		return
	if not has_heli():
		_spawn_heli()
	_heli.apply_save_data(d)
