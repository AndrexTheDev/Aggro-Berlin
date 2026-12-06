class_name CrowdSystem
extends Node3D
## ============================================================
## CrowdSystem — belebte Ferne via MultiMesh (Phase 31, Phase 34)
## ------------------------------------------------------------
## GTA V: die Stadt wirkt lebendig durch viele Passanten. Berlin:
## Phase 34: MEHRERE realistische, texturierte Scitizia-Menschen (CC0,
## keine Blocky-Geometrie) — eine MultiMeshInstance pro Variante (1 Draw
## Call pro Variante), Round-Robin verteilt -> lebendige, vielfältige Menge.
## Anzahl folgt LifeLib-Tagesplan, langsames Drift-Wandern (4 Hz).
## Interaktive NPCs bleiben der NpcPool (nah).
## ------------------------------------------------------------
## PERFORMANCE: wenige MultiMeshInstance3D (1 pro Variante), geteilte
## Meshes/Materialien, keine echten Lichter, keine Bodies. Transform-Update
## gedrosselt (4 Hz), Neuplatzierung nur wenn Spieler > RELOCATE_DIST gezogen.
## iGPU-Gesetz: keine GI/SSR/GPU-Partikel/neuen Lichter — nur Mesh + Textur.
## ============================================================

## Eine Variante: geteiltes Mesh + Material + eigene Instanz-Listen.
var _variants: Array = []          # [{ "mm", "mmi", "positions", "dirs", "count", "textured" }]
var _mm: MultiMesh = null          # Alias auf Variante 0 (Test-Kompatibilität)
var _count: int = 0                # Gesamt-Instanzen über alle Varianten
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


## Phase 34: realistische Menschen-Varianten (CC0-GLB + PNG-Textur).
## Fallback: einfacher 3-Box-Humanoid (weiß → Instanz-Farbe färbt Kleidung).
func _build_mesh() -> void:
	var skins: Array = SkinLib.get_human_variants() if has_node("/root/SkinLib") else []
	if skins.is_empty():
		skins = [_fallback_human()]
	for skin in skins:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = skin["mesh"]
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = skin["material"]
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
		var textured: bool = skin["material"] is StandardMaterial3D and (skin["material"] as StandardMaterial3D).albedo_texture != null
		_variants.append({"mm": mm, "mmi": mmi, "positions": [], "dirs": [], "count": 0, "textured": textured})
	_mm = _variants[0]["mm"]


## Fallback-Humanoid (3 Boxen, Vertex-Color-Material), falls keine GLBs da sind.
func _fallback_human() -> Dictionary:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_box(st, Vector3(0.34, 0.8, 0.24), Vector3(0, 0.4, 0))     # Beine
	_append_box(st, Vector3(0.46, 0.7, 0.28), Vector3(0, 1.15, 0))    # Rumpf
	_append_box(st, Vector3(0.24, 0.24, 0.24), Vector3(0, 1.66, 0))   # Kopf
	st.generate_normals()
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color.WHITE
	fm.vertex_color_use_as_albedo = true
	fm.roughness = 0.9
	return {"mesh": st.commit(), "material": fm}


func _append_box(st: SurfaceTool, size: Vector3, pos: Vector3) -> void:
	var bm := BoxMesh.new()
	bm.size = size
	st.append_from(bm, 0, Transform3D(Basis(), pos))


## Crowd um ein Zentrum neu platzieren (Anzahl nach Tagesplan), Round-Robin
## auf die Varianten verteilt -> jede Variante bekommt ~count/n Instanzen.
func _rebuild(center: Vector3) -> void:
	var hour := _current_hour()
	_count = CrowdLib.count_for(LifeLib.density(hour))
	var nv := _variants.size()
	for v in _variants:
		v["positions"].clear()
		v["dirs"].clear()
		v["count"] = 0
	for i in _count:
		var v: Dictionary = _variants[i % nv]
		var p := CrowdLib.ring_pos(center, _rng)
		v["positions"].append(p)
		var ang := _rng.randf_range(0.0, TAU)
		v["dirs"].append(Vector3(cos(ang), 0, sin(ang)))
		v["count"] += 1
	for v in _variants:
		var mm: MultiMesh = v["mm"]
		mm.instance_count = v["count"]
		for j in v["count"]:
			mm.set_instance_transform(j, Transform3D(Basis(), v["positions"][j]))
			# Texturierte Varianten: Weiß (Textur liefert Kleidungsfarbe).
			# Fallback-Boxen: gedämpfte Alltags-Töne als Kleidungsfarbe.
			mm.set_instance_color(j, Color.WHITE if v["textured"] else _random_clothing())
	_last_center = center


## Kleidungsfarbe (gedämpfte Alltags-Töne) — nur für den Box-Fallback.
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
	for v in _variants:
		var mm: MultiMesh = v["mm"]
		var pos: Array = v["positions"]
		var dirs: Array = v["dirs"]
		for j in v["count"]:
			pos[j] += dirs[j] * 0.5 * step
			mm.set_instance_transform(j, Transform3D(Basis(), pos[j]))


## Für Tests: aktuelle Gesamt-Instanz-Anzahl (über alle Varianten).
func get_count() -> int:
	return _count


## Für Tests: Summe der tatsächlich gesetzten MultiMesh-Instanzen.
func get_instance_total() -> int:
	var t := 0
	for v in _variants:
		t += (v["mm"] as MultiMesh).instance_count
	return t


## Anzahl der Crowd-Varianten (für Perf/Test).
func get_variant_count() -> int:
	return _variants.size()
