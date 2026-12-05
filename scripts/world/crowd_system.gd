class_name CrowdSystem
extends Node3D
## ============================================================
## CrowdSystem — belebte Ferne via MultiMesh (Phase 31)
## ------------------------------------------------------------
## GTA V: die Stadt wirkt lebendig durch viele Passanten. Berlin:
## EIN MultiMesh (1 Draw Call) mit einfachen Humanoiden auf einem Ring
## um den Spieler (40–120 m). Anzahl folgt LifeLib-Tagesplan, langsames
## Drift-Wandern (4 Hz). Interaktive NPCs bleiben der NpcPool (nah).
## ------------------------------------------------------------
## PERFORMANCE: 1 MultiMeshInstance3D, 1 Material, keine echten Lichter,
## keine Bodies. Transform-Update gedrosselt (4 Hz), Neuplatzierung nur
## wenn der Spieler > RELOCATE_DIST gezogen ist.
## ============================================================

var _mmi: MultiMeshInstance3D = null
var _mm: MultiMesh = null
var _positions: Array[Vector3] = []
var _dirs: Array[Vector3] = []
var _count: int = 0
var _last_center: Vector3 = Vector3.ZERO
var _tick_acc: float = 0.0
var _rng := RandomNumberGenerator.new()
var _player: Node3D = null


func _ready() -> void:
	add_to_group("crowd_system")
	_rng.seed = 31337
	_player = get_tree().get_first_node_in_group("player") as Node3D
	_build_mesh()
	_last_center = _player.global_position if _player != null else Vector3.ZERO
	_rebuild(_last_center)


## Phase 33: Low-Poly-Mensch (CC0-GLB, 1 Mesh + Atlas) für die Fern-Crowd.
## Fallback: einfacher 3-Box-Humanoid (weiß → Instanz-Farbe färbt).
func _build_mesh() -> void:
	var human: Dictionary = SkinLib.get_human_skin() if has_node("/root/SkinLib") else {}
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	var mat: Material = null
	if not human.is_empty():
		_mm.mesh = human["mesh"]
		mat = human["material"]
	else:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_append_box(st, Vector3(0.34, 0.8, 0.24), Vector3(0, 0.4, 0))     # Beine
		_append_box(st, Vector3(0.46, 0.7, 0.28), Vector3(0, 1.15, 0))    # Rumpf
		_append_box(st, Vector3(0.24, 0.24, 0.24), Vector3(0, 1.66, 0))   # Kopf
		st.generate_normals()
		_mm.mesh = st.commit()
	if mat == null:
		var fm := StandardMaterial3D.new()
		fm.albedo_color = Color.WHITE
		fm.roughness = 0.9
		mat = fm
	_mmi = MultiMeshInstance3D.new()
	_mmi.multimesh = _mm
	_mmi.material_override = mat
	_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mmi)


func _append_box(st: SurfaceTool, size: Vector3, pos: Vector3) -> void:
	var bm := BoxMesh.new()
	bm.size = size
	st.append_from(bm, 0, Transform3D(Basis(), pos))


## Crowd um ein Zentrum neu platzieren (Anzahl nach Tagesplan).
func _rebuild(center: Vector3) -> void:
	var hour := _current_hour()
	var target := CrowdLib.count_for(LifeLib.density(hour))
	_count = target
	_mm.instance_count = _count
	_positions.clear()
	_dirs.clear()
	for i in _count:
		var p := CrowdLib.ring_pos(center, _rng)
		_positions.append(p)
		var ang := _rng.randf_range(0.0, TAU)
		_dirs.append(Vector3(cos(ang), 0, sin(ang)))
		_mm.set_instance_transform(i, Transform3D(Basis(), p))
		_mm.set_instance_color(i, _random_clothing())
	_last_center = center


## Kleidungsfarbe (gedämpfte Alltags-Töne, variiert).
func _random_clothing() -> Color:
	var palette := [
		Color(0.25, 0.3, 0.4), Color(0.4, 0.25, 0.2), Color(0.2, 0.35, 0.25),
		Color(0.5, 0.45, 0.3), Color(0.3, 0.3, 0.32), Color(0.45, 0.2, 0.25),
		Color(0.2, 0.25, 0.35), Color(0.55, 0.5, 0.45),
	]
	return palette[_rng.randi_range(0, palette.size() - 1)]


func _current_hour() -> float:
	var dn := get_tree().get_first_node_in_group("day_night")
	if dn != null and dn.has_method("get_hour"):
		return float(dn.call("get_hour"))
	return 12.0


func _process(delta: float) -> void:
	_tick_acc += delta
	if _tick_acc < 0.25:
		return
	var step := _tick_acc
	_tick_acc = 0.0
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	if _player == null:
		return
	var center := _player.global_position
	# Spieler weit gezogen → Crowd neu um ihn herum platzieren.
	if center.distance_to(_last_center) > CrowdLib.RELOCATE_DIST:
		_rebuild(center)
		return
	# Langsames Drift-Wandern (0.5 m/s), Transform-Update nur 4 Hz.
	for i in _count:
		_positions[i] += _dirs[i] * 0.5 * step
		_mm.set_instance_transform(i, Transform3D(Basis(), _positions[i]))


## Für Tests: aktuelle Instanz-Anzahl.
func get_count() -> int:
	return _count
