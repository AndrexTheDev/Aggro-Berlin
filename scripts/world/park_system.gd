class_name ParkSystem
extends Node3D
## ============================================================
## ParkSystem — Parks beleben + Kriminalität + Specials (Phase 20/21)
## ------------------------------------------------------------
## Die 12 größten Parks + Görli + Mauerpark/Viktoriapark (ParkLib). Nur
## der EINE Park in Spielernähe wird detailliert und belebt (Jogger/
## Gassi/Familien/Radler). Kriminalität index-skaliert: Dealer + Polizei
## + Überfall-Events; Görli nachts zu. Phase 21: Jahreszeiten (Laub/
## Dichte via SeasonLib), Mauerpark-Flohmarkt (So) + Bearpit-Karaoke
## (Sommer-So) + Hinterlandmauer, Viktoriapark-Kuppel mit Wasserfall
## (April–Okt, 9–21 Uhr) + Nationaldenkmal. Eigene NPC-Verwaltung.
## ------------------------------------------------------------
## PERFORMANCE: 1 aktiver Park, ~12 Detail-Nodes + max 13 NPCs (recycelt).
## Vegetation als MultiMesh (1 Draw Call/Art). Specials nur im aktiven
## Park; Wasserfall-Wasser/Stände nur bei Betrieb sichtbar. Nur in Nähe gebaut.
## ============================================================

const ENTER_MARGIN := 70.0      # m über Parkrand hinaus → Park wird aktiv
const MAX_CIV := 6
const MAX_DEALER := 4
const MAX_POLICE := 3
const LIFE_TICK := 2.0          # s zwischen Lebens-Updates
const CRIME_INTERVAL := 30.0    # s zwischen Überfall-Events (Index >= 3)
const CRIME_REWARD := 80
const CRIME_WINDOW := 20.0      # s um einen Überfall zu vereiteln
const CATCH_RADIUS := 6.0
const SPECIAL_CIV_BONUS := 3    # extra Besucher je Flohmarkt/Karaoke
const MAX_CIV_SPECIAL := 10     # Obergrenze mit Specials

var _active: Dictionary = {}
var _detail: Node3D = null
var _npcs: Array = []           # {npc: NpcAI, role: int}
var _npc_free: Array = []
var _player: PlayerController = null
var _pool: NpcPool = null
var _life_timer: float = 0.0
var _crime_timer: float = 0.0
var _rng := RandomNumberGenerator.new()
var _visited: Dictionary = {}
var _solved: int = 0
var _thief: NpcAI = null
var _crime_left: float = 0.0
var _canvas: CanvasLayer = null
var _label: Label = null
var _last_hint_id: String = ""
## Phase 21: Special-Referenzen (nur der aktive Park).
var _water_nodes: Array = []    # Viktoriapark-Wasser (Saison/Uhrzeit-Toggle)
var _market_node: Node3D = null # Mauerpark-Stände (So 10–18 Toggle)
var _bench_seats: Array[Transform3D] = []
var _seat_reservations: Dictionary = {}  # seat-index -> NPC instance id


func _ready() -> void:
	add_to_group("park_system")
	_rng.seed = 20261204
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	_pool = get_tree().get_first_node_in_group("npc_pool") as NpcPool
	_build_hud()


func _build_hud() -> void:
	_canvas = CanvasLayer.new()
	_canvas.layer = 11
	add_child(_canvas)
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 15)
	_label.position = Vector2(20, 270)
	_label.visible = false
	_canvas.add_child(_label)


func _physics_process(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as PlayerController
	if _player == null:
		return
	var ppos := _player.global_position
	var near := _nearest_park(ppos)
	if near.is_empty():
		if not _active.is_empty():
			_leave_park()
		return
	if _active.is_empty() or str(near["id"]) != str(_active["id"]):
		_enter_park(near)
	# Leben aktualisieren.
	_life_timer -= delta
	if _life_timer <= 0.0:
		_life_timer = LIFE_TICK
		_update_life()
	# Kriminalität.
	_tick_crime(delta)
	_update_label()


func _nearest_park(ppos: Vector3) -> Dictionary:
	var best: Dictionary = {}
	var best_d := 1e9
	for p in ParkLib.PARKS:
		var c: Vector3 = p["pos"]
		var d := Vector2(ppos.x - c.x, ppos.z - c.z).length()
		var reach := ParkLib.half_extent(p) + ENTER_MARGIN
		if d <= reach and d < best_d:
			best_d = d
			best = p
	return best


# ------------------------------------------------------------
# Park betreten / verlassen
# ------------------------------------------------------------

func _enter_park(p: Dictionary) -> void:
	if not _active.is_empty():
		_leave_park()
	_active = p
	_visited[str(p["id"])] = true
	_build_detail(p)
	_life_timer = 0.0
	_crime_timer = CRIME_INTERVAL * 0.5
	_last_hint_id = str(p["id"])
	Game.show_hint("%s — Kriminalität: %s" % [str(p["name"]), ParkLib.crime_label(p)], 3.5)
	if bool(p["night_closed"]) and _is_night():
		Game.show_hint("Görlitzer Park ist nachts (22–6 Uhr) geschlossen — Polizei kontrolliert", 3.5)


func _leave_park() -> void:
	if _thief != null and is_instance_valid(_thief):
		_recycle(_thief)
	_thief = null
	_clear_npcs()
	_clear_detail()
	_active = {}
	_water_nodes.clear()
	_market_node = null
	_label.visible = false


func _is_night() -> bool:
	var dn := get_tree().get_first_node_in_group("day_night")
	if dn != null and dn.has_method("get_hour"):
		var h := float(dn.call("get_hour"))
		return h < 6.0 or h > 20.5
	return false


func _hour() -> float:
	var dn := get_tree().get_first_node_in_group("day_night")
	if dn != null and dn.has_method("get_hour"):
		return float(dn.call("get_hour"))
	return 12.0


## Phase 21: Spieltag + Jahreszeit aus DayNight.
func _day() -> int:
	var dn := get_tree().get_first_node_in_group("day_night")
	if dn != null and dn.has_method("get_day"):
		return int(dn.call("get_day"))
	return 0


func _season() -> int:
	return SeasonLib.season_for_day(_day())


# ------------------------------------------------------------
# Detail-Geometrie (nur der aktive Park)
# ------------------------------------------------------------

func _build_detail(p: Dictionary) -> void:
	_clear_detail()
	_detail = Node3D.new()
	_detail.name = "ParkDetail"
	add_child(_detail)
	var c: Vector3 = p["pos"]
	var side := ParkLib.game_side(p)
	var half := side * 0.5
	var id := str(p["id"])
	# Phase 21: Viktoriapark = eigene Kuppel mit Wasserfall/Denkmal.
	if id == "viktoriapark":
		_build_viktoriapark(p, c)
		return
	# Rasenfläche (leicht über dem Boden).
	var lawn := MeshInstance3D.new()
	var lm := PlaneMesh.new()
	lm.size = Vector2(side, side)
	lawn.mesh = lm
	lawn.material_override = MatLib.get_mat("park_lawn")
	lawn.position = c + Vector3(0, 0.06, 0)
	lawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_detail.add_child(lawn)
	# Zwei Wege (Kreuz).
	_add_path(c, Vector2(side, 3.0))
	_add_path(c, Vector2(3.0, side))
	# Teich (Parks mit Wasser-Profil).
	if id in ["treptower", "tiergarten", "britzer", "wuhlheide", "rehberge"]:
		var pond := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(side * 0.22, side * 0.16)
		pond.mesh = pm
		pond.material_override = MatLib.get_mat("park_water")
		pond.position = c + Vector3(half * 0.4, 0.08, -half * 0.35)
		pond.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_detail.add_child(pond)
	# Bänke + Laternen (gemergt, je 1 Mesh).
	_add_benches(c, half)
	_add_lamps(c, half)
	# Vegetation (MultiMesh Laubbäume + Büsche).
	_add_vegetation(p, c, half)
	# Schild (Name + Kriminalität).
	_add_sign(p, c + Vector3(-half + 4.0, 0, -half + 4.0))
	# Phase 21: Mauerpark-Specials (Flohmarkt/Karaoke/Mauer).
	if id == "mauerpark":
		_build_mauerpark(p, c, half)


func _add_path(c: Vector3, size: Vector2) -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = size
	mi.mesh = pm
	mi.material_override = MatLib.get_mat("park_path")
	mi.position = c + Vector3(0, 0.07, 0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_detail.add_child(mi)


func _add_benches(c: Vector3, half: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 6:
		var ang := float(i) / 6.0 * TAU
		var bp := c + Vector3(cos(ang) * half * 0.6, 0, sin(ang) * half * 0.6)
		var face_in := Vector3(-cos(ang), 0.0, -sin(ang))
		var yaw := atan2(face_in.x, face_in.z)
		var bench_basis := Basis(Vector3.UP, yaw)
		_bench_seats.append(Transform3D(bench_basis, bp + Vector3(0, 0.1, 0)))
		var seat_xf := Transform3D(bench_basis, bp + Vector3(0, 0.45, 0))
		var back_xf := Transform3D(bench_basis, bp + Vector3.UP * 0.78 - face_in * 0.20)
		WorldStreamer._append_box(st, seat_xf, Vector3(1.8, 0.1, 0.5))
		WorldStreamer._append_box(st, back_xf, Vector3(1.8, 0.6, 0.1))
		for side in [-1.0, 1.0]:
			var leg_pos: Vector3 = bp + bench_basis.x * side * 0.65 + Vector3.UP * 0.23
			WorldStreamer._append_box(st, Transform3D(bench_basis, leg_pos), Vector3(0.12, 0.46, 0.40))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = MatLib.get_mat("deck")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_detail.add_child(mi)


func _add_lamps(c: Vector3, half: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 4:
		var ang := float(i) / 4.0 * TAU + 0.4
		var lp := c + Vector3(cos(ang) * half * 0.8, 0, sin(ang) * half * 0.8)
		WorldStreamer._append_box(st, Transform3D(Basis(), lp + Vector3(0, 2.0, 0)), Vector3(0.15, 4.0, 0.15))
		WorldStreamer._append_box(st, Transform3D(Basis(), lp + Vector3(0, 4.0, 0)), Vector3(0.5, 0.2, 0.5))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = MatLib.get_mat("gunmetal")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_detail.add_child(mi)


func _add_vegetation(p: Dictionary, c: Vector3, half: float) -> void:
	var trees := MultiMesh.new()
	trees.transform_format = MultiMesh.TRANSFORM_3D
	var n_tree := 24
	trees.instance_count = n_tree
	trees.mesh = VegetationLib.get_mesh(VegetationLib.Species.LEAF_TREE)
	for i in n_tree:
		var ang := _rng.randf() * TAU
		var rad := _rng.randf_range(half * 0.3, half * 0.95)
		var tp := c + Vector3(cos(ang) * rad, 0, sin(ang) * rad)
		var s := 0.8 + _rng.randf() * 0.6
		trees.set_instance_transform(i, Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(s, s, s)), tp))
	var tmi := MultiMeshInstance3D.new()
	tmi.multimesh = trees
	tmi.material_override = VegetationLib.get_material(VegetationLib.Species.LEAF_TREE)
	tmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_detail.add_child(tmi)
	var bushes := MultiMesh.new()
	bushes.transform_format = MultiMesh.TRANSFORM_3D
	var n_bush := 16
	bushes.instance_count = n_bush
	bushes.mesh = VegetationLib.get_mesh(VegetationLib.Species.BUSH)
	for i in n_bush:
		var ang := _rng.randf() * TAU
		var rad := _rng.randf_range(half * 0.2, half * 0.9)
		var bp := c + Vector3(cos(ang) * rad, 0, sin(ang) * rad)
		bushes.set_instance_transform(i, Transform3D(Basis(), bp))
	var bmi := MultiMeshInstance3D.new()
	bmi.multimesh = bushes
	bmi.material_override = VegetationLib.get_material(VegetationLib.Species.BUSH)
	bmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_detail.add_child(bmi)


func _add_sign(p: Dictionary, pos: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = "ParkSign"
	body.collision_layer = 32
	body.collision_mask = 0
	body.position = pos
	_detail.add_child(body)
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(2.0, 2.2, 0.3)
	col.shape = bs
	col.position = Vector3(0, 1.1, 0)
	body.add_child(col)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(0, 1.6, 0)), Vector3(2.0, 1.0, 0.15))
	WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(0, 0.5, 0)), Vector3(0.15, 1.2, 0.15))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = MatLib.get_mat("poi_green")
	body.add_child(mi)
	body.set_meta("park_id", str(p["id"]))
	body.set_script(_park_sign_script())


func _park_sign_script() -> Script:
	return preload("res://scripts/world/park_sign.gd")


# ------------------------------------------------------------
# Phase 21: Viktoriapark — Kuppel + Wasserfall + Nationaldenkmal
# ------------------------------------------------------------

func _build_viktoriapark(p: Dictionary, c: Vector3) -> void:
	var R := ParkLib.VIK_MOUND_R
	# Kuppel-Mesh (Heightmap-Raster über die Dome-Funktion, CW wie Terrain).
	var n := 17
	var step := 2.0 * R / float(n - 1)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for iz in n - 1:
		for ix in n - 1:
			var x0 := -R + ix * step
			var x1 := x0 + step
			var z0 := -R + iz * step
			var z1 := z0 + step
			var a := Vector3(x0, ParkLib.vik_height(c + Vector3(x0, 0, z0)), z0)
			var b := Vector3(x1, ParkLib.vik_height(c + Vector3(x1, 0, z0)), z0)
			var cc := Vector3(x0, ParkLib.vik_height(c + Vector3(x0, 0, z1)), z1)
			var d := Vector3(x1, ParkLib.vik_height(c + Vector3(x1, 0, z1)), z1)
			st.add_vertex(a); st.add_vertex(cc); st.add_vertex(b)
			st.add_vertex(b); st.add_vertex(cc); st.add_vertex(d)
	st.generate_normals()
	var mound := MeshInstance3D.new()
	mound.mesh = st.commit()
	mound.material_override = MatLib.get_mat("grass")
	mound.position = c
	mound.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_detail.add_child(mound)
	# Kuppel-Collider (HeightMapShape3D, begehbar).
	var body := StaticBody3D.new()
	body.name = "VikMound"
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = c
	_detail.add_child(body)
	var col := CollisionShape3D.new()
	var hs := HeightMapShape3D.new()
	hs.map_width = 9
	hs.map_depth = 9
	var data := PackedFloat32Array()
	data.resize(81)
	var cell := 2.0 * R / 8.0
	for iz in 9:
		for ix in 9:
			data[iz * 9 + ix] = ParkLib.vik_height(c + Vector3(-R + ix * cell, 0, -R + iz * cell))
	hs.map_data = data
	col.shape = hs
	col.scale = Vector3(cell, 1.0, cell)
	col.position = Vector3.ZERO
	body.add_child(col)
	# Wasserfall + Teich (Nordhang), Felsen, Denkmal, Bäume, Möbel, Schild.
	_add_vik_waterfall(c, R)
	_add_vik_monument(c)
	_add_vik_trees(c, R)
	var furn_half := (R + 2.0) / 0.6   # Bänke/Laternen am flachen Fuß
	_add_benches(c, furn_half)
	_add_lamps(c, furn_half)
	_add_sign(p, c + Vector3(0, 0, R + 3.0))


## Wasserfall als abfallendes Band auf der Nordkuppel + Felsen + Teich.
## Wasser/Teich werden bei Saison/Uhrzeit getoggelt (real April–Okt, 9–21).
func _add_vik_waterfall(c: Vector3, R: float) -> void:
	_water_nodes.clear()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := 5.0
	var segs := 6
	for i in segs:
		var t0 := float(i) / segs
		var t1 := float(i + 1) / segs
		var z0 := -6.0 - t0 * (R - 12.0)
		var z1 := -6.0 - t1 * (R - 12.0)
		var y0 := ParkLib.vik_height(c + Vector3(0, 0, z0)) + 0.18
		var y1 := ParkLib.vik_height(c + Vector3(0, 0, z1)) + 0.18
		var a := Vector3(-w * 0.5, y0, z0)
		var b := Vector3(w * 0.5, y0, z0)
		var cc := Vector3(-w * 0.5, y1, z1)
		var d := Vector3(w * 0.5, y1, z1)
		st.add_vertex(a); st.add_vertex(cc); st.add_vertex(b)
		st.add_vertex(b); st.add_vertex(cc); st.add_vertex(d)
	st.generate_normals()
	var water := MeshInstance3D.new()
	water.name = "VikWasserfall"
	water.mesh = st.commit()
	water.material_override = MatLib.get_mat("park_water")
	water.position = c
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_detail.add_child(water)
	_water_nodes.append(water)
	# Felsen flankierend (gemergt, immer da — auch im Winter).
	var rocks := SurfaceTool.new()
	rocks.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 5:
		var t := float(i) / 4.0
		var z := -6.0 - t * (R - 12.0)
		var y := ParkLib.vik_height(c + Vector3(0, 0, z))
		for side in [-1.0, 1.0]:
			var rp := Vector3(side * (w * 0.5 + 1.2), y + 0.4, z)
			WorldStreamer._append_box(rocks, Transform3D(Basis(), rp), Vector3(1.6, 1.0, 2.2))
	var rmi := MeshInstance3D.new()
	rmi.mesh = rocks.commit()
	rmi.material_override = MatLib.get_mat("gunmetal")
	rmi.position = c
	rmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_detail.add_child(rmi)
	# Teich am Fuß.
	var pond := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(13.0, 9.0)
	pond.mesh = pm
	pond.material_override = MatLib.get_mat("park_water")
	pond.position = c + Vector3(0, 0.1, -(R - 3.0))
	pond.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_detail.add_child(pond)
	_water_nodes.append(pond)


## Schinkel-Nationaldenkmal auf dem Gipfel (gotischer Turm, prozedural).
func _add_vik_monument(c: Vector3) -> void:
	var top := ParkLib.vik_height(c)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(0, top + 1.0, 0)), Vector3(4.0, 2.0, 4.0))
	WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(0, top + 5.0, 0)), Vector3(2.0, 6.0, 2.0))
	WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(0, top + 9.0, 0)), Vector3(1.0, 2.0, 1.0))
	WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(0, top + 10.6, 0)), Vector3(0.4, 1.6, 0.4))
	var mi := MeshInstance3D.new()
	mi.name = "Nationaldenkmal"
	mi.mesh = st.commit()
	mi.material_override = MatLib.get_mat("poi_dark")
	mi.position = c
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_detail.add_child(mi)


## Bäume/Büsche auf der Kuppel (Höhe gesampelt, Wasserfall-Korridor frei).
func _add_vik_trees(c: Vector3, R: float) -> void:
	var trees := MultiMesh.new()
	trees.transform_format = MultiMesh.TRANSFORM_3D
	trees.instance_count = 18
	trees.mesh = VegetationLib.get_mesh(VegetationLib.Species.LEAF_TREE)
	for i in 18:
		var ang := _rng.randf() * TAU
		var rad := _rng.randf_range(R * 0.3, R * 0.95)
		var lx := cos(ang) * rad
		var lz := sin(ang) * rad
		if absf(lx) < 7.0 and lz < 0.0:
			lz = absf(lz)   # Wasserfall-Korridor (Nord) freihalten
		var wp := c + Vector3(lx, 0, lz)
		var tp := wp + Vector3(0, ParkLib.vik_height(wp), 0)
		var s := 0.8 + _rng.randf() * 0.5
		trees.set_instance_transform(i, Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(s, s, s)), tp))
	var tmi := MultiMeshInstance3D.new()
	tmi.multimesh = trees
	tmi.material_override = VegetationLib.get_material(VegetationLib.Species.LEAF_TREE)
	tmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_detail.add_child(tmi)
	var bushes := MultiMesh.new()
	bushes.transform_format = MultiMesh.TRANSFORM_3D
	bushes.instance_count = 12
	bushes.mesh = VegetationLib.get_mesh(VegetationLib.Species.BUSH)
	for i in 12:
		var ang := _rng.randf() * TAU
		var rad := _rng.randf_range(R * 0.5, R * 0.98)
		var wp := c + Vector3(cos(ang) * rad, 0, sin(ang) * rad)
		var bp := wp + Vector3(0, ParkLib.vik_height(wp), 0)
		bushes.set_instance_transform(i, Transform3D(Basis(), bp))
	var bmi := MultiMeshInstance3D.new()
	bmi.multimesh = bushes
	bmi.material_override = VegetationLib.get_material(VegetationLib.Species.BUSH)
	bmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_detail.add_child(bmi)


# ------------------------------------------------------------
# Phase 21: Mauerpark — Flohmarkt-Stände + Amphitheater + Hinterlandmauer
# ------------------------------------------------------------

func _build_mauerpark(p: Dictionary, c: Vector3, half: float) -> void:
	# Flohmarkt-Stände (Westhälfte): Tische + bunte Dächer, nur So 10–18 sichtbar.
	_market_node = Node3D.new()
	_market_node.name = "Flohmarkt"
	_detail.add_child(_market_node)
	var tables := SurfaceTool.new()
	tables.begin(Mesh.PRIMITIVE_TRIANGLES)
	var canopies := SurfaceTool.new()
	canopies.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 12:
		var row := i / 4
		var colm := i % 4
		var sx := -half * 0.55 + float(colm) * 8.0
		var sz := -half * 0.35 + float(row) * 9.0
		var base := Vector3(sx, 0, sz)
		WorldStreamer._append_box(tables, Transform3D(Basis(), base + Vector3(0, 0.8, 0)), Vector3(3.0, 0.15, 1.6))
		for leg in [Vector3(-1.3, 0, -0.6), Vector3(1.3, 0, -0.6), Vector3(-1.3, 0, 0.6), Vector3(1.3, 0, 0.6)]:
			WorldStreamer._append_box(tables, Transform3D(Basis(), base + leg + Vector3(0, 0.4, 0)), Vector3(0.12, 0.8, 0.12))
		# Dach auf 4 Pfosten.
		for post in [Vector3(-1.4, 0, -0.7), Vector3(1.4, 0, -0.7), Vector3(-1.4, 0, 0.7), Vector3(1.4, 0, 0.7)]:
			WorldStreamer._append_box(canopies, Transform3D(Basis(), base + post + Vector3(0, 1.6, 0)), Vector3(0.1, 1.6, 0.1))
		WorldStreamer._append_box(canopies, Transform3D(Basis(), base + Vector3(0, 2.45, 0)), Vector3(3.4, 0.12, 2.0))
	var tmi := MeshInstance3D.new()
	tmi.mesh = tables.commit()
	tmi.material_override = MatLib.get_mat("deck")
	tmi.position = c
	tmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_market_node.add_child(tmi)
	var cmi := MeshInstance3D.new()
	cmi.mesh = canopies.commit()
	cmi.material_override = MatLib.get_mat("poi_yellow")
	cmi.position = c
	cmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_market_node.add_child(cmi)
	# Amphitheater (Nordrand): steinerne Stufen-Ring (permanent).
	var amph := SurfaceTool.new()
	amph.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ac := Vector3(0, 0, -half * 0.7)
	for ring in 3:
		var rr := 6.0 + float(ring) * 2.5
		var yy := 0.4 + float(ring) * 0.5
		for s in 12:
			var ang := float(s) / 12.0 * TAU
			var bp := ac + Vector3(cos(ang) * rr, yy, sin(ang) * rr)
			WorldStreamer._append_box(amph, Transform3D(Basis(Vector3.UP, ang), bp), Vector3(2.6, 0.5, 1.2))
	var ami := MeshInstance3D.new()
	ami.name = "Amphitheater"
	ami.mesh = amph.commit()
	ami.material_override = MatLib.get_mat("gunmetal")
	ami.position = c
	ami.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_detail.add_child(ami)
	# Hinterlandmauer (Ostkante): Betonstreifen + Graffiti-Farbflächen.
	var wall := SurfaceTool.new()
	wall.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wx := half * 0.85
	WorldStreamer._append_box(wall, Transform3D(Basis(), Vector3(wx, 1.8, 0)), Vector3(0.5, 3.6, half * 1.4))
	var wmi := MeshInstance3D.new()
	wmi.name = "Hinterlandmauer"
	wmi.mesh = wall.commit()
	wmi.material_override = MatLib.get_mat("concrete")
	wmi.position = c
	wmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_detail.add_child(wmi)
	var graffiti := SurfaceTool.new()
	graffiti.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 8:
		var gz := -half * 0.6 + float(i) * (half * 0.16)
		WorldStreamer._append_box(graffiti, Transform3D(Basis(), Vector3(wx - 0.28, 1.6, gz)), Vector3(0.05, 1.6, 3.0))
	var gmi := MeshInstance3D.new()
	gmi.mesh = graffiti.commit()
	gmi.material_override = MatLib.get_mat("poi_blue")
	gmi.position = c
	gmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_detail.add_child(gmi)


## Special-Sichtbarkeit + Besucher-Boost je Saison/Tag/Uhrzeit.
func _update_specials() -> void:
	if _active.is_empty():
		return
	var id := str(_active["id"])
	var day := _day()
	var season := _season()
	var hour := _hour()
	if id == "viktoriapark":
		var on := SeasonLib.waterfall_active(season, hour)
		for w in _water_nodes:
			if is_instance_valid(w):
				(w as Node3D).visible = on
	if id == "mauerpark" and _market_node != null and is_instance_valid(_market_node):
		_market_node.visible = SeasonLib.flea_market_active(day, hour)


## Extra Zivilisten für Flohmarkt/Karaoke (Budget-Deckel).
func _special_civ_bonus() -> int:
	if _active.is_empty():
		return 0
	var id := str(_active["id"])
	if id != "mauerpark":
		return 0
	var day := _day()
	var hour := _hour()
	var bonus := 0
	if SeasonLib.flea_market_active(day, hour):
		bonus += SPECIAL_CIV_BONUS
	if SeasonLib.karaoke_active(_season(), day, hour):
		bonus += SPECIAL_CIV_BONUS
	return bonus


# ------------------------------------------------------------
# NPC-Leben (eigenes Recycling, kein NpcPool-Eingriff)
# ------------------------------------------------------------

func _update_life() -> void:
	if _active.is_empty():
		return
	var night := _is_night()
	var hour := _hour()
	var season := _season()
	var target_civ := int(roundf(MAX_CIV * ParkLib.civilian_factor(_active, hour, season)))
	target_civ = mini(target_civ + _special_civ_bonus(), MAX_CIV_SPECIAL)
	var target_dealer := mini(ParkLib.dealer_count(_active, night), MAX_DEALER)
	var target_police := mini(ParkLib.police_count(_active, night), MAX_POLICE)
	_adjust_role(ParkLib.Life.JOGGER, target_civ, false)
	_adjust_role(ParkLib.Life.DEALER, target_dealer, false)
	_adjust_role(ParkLib.Life.POLICE, target_police, true)
	_update_specials()
	_seat_park_visitors()


func _seat_park_visitors() -> void:
	# Releasing a seat is automatic after a hit, death, despawn or stand_up().
	for seat_key in _seat_reservations.keys():
		var obj: Object = instance_from_id(int(_seat_reservations[seat_key]))
		var sitter := obj as NpcAI
		if sitter == null or not is_instance_valid(sitter) or not sitter.is_sitting():
			_seat_reservations.erase(seat_key)
	if _bench_seats.is_empty():
		return
	var occupied: Dictionary = {}
	for seat_key in _seat_reservations:
		occupied[int(seat_key)] = true
	for entry in _npcs:
		var npc: NpcAI = entry["npc"]
		if not is_instance_valid(npc) or npc.is_dead() or npc.is_police or npc.is_noose:
			continue
		if int(entry["role"]) >= ParkLib.Life.DEALER or npc.provoked or npc.lassoed:
			continue
		if npc.state != NpcAI.State.ALLTAG or npc.is_sitting() or _rng.randf() > 0.16:
			continue
		var best_idx := -1
		var best_dist := 20.0
		for i in _bench_seats.size():
			if occupied.has(i):
				continue
			var d := npc.global_position.distance_to(_bench_seats[i].origin)
			if d < best_dist:
				best_dist = d
				best_idx = i
		if best_idx < 0:
			continue
		var poses := ["sit_relaxed", "sit_phone", "sit_talk"]
		var pose_clip: String = poses[_rng.randi() % poses.size()]
		var sit_duration := _rng.randf_range(10.0, 28.0)
		if npc.sit_at(_bench_seats[best_idx], pose_clip, sit_duration):
			_seat_reservations[best_idx] = npc.get_instance_id()
			occupied[best_idx] = true


func _count_role(role: int) -> int:
	var n := 0
	for e in _npcs:
		if int(e["role"]) == role or (role == ParkLib.Life.JOGGER and int(e["role"]) < ParkLib.Life.DEALER):
			n += 1
	return n


func _adjust_role(role: int, target: int, police: bool) -> void:
	var have := _count_role(role)
	while have > target:
		for i in range(_npcs.size() - 1, -1, -1):
			var e: Dictionary = _npcs[i]
			var r := int(e["role"])
			var match_role := (r == role) or (role == ParkLib.Life.JOGGER and r < ParkLib.Life.DEALER)
			if match_role:
				_recycle(e["npc"])
				_npcs.remove_at(i)
				have -= 1
				break
	while have < target:
		var pos := _spawn_pos_in_park()
		var npc := _get_npc(police)
		npc.global_position = pos
		npc._spawn_pos = pos
		npc._wander_center = pos
		var life_role := role
		if role == ParkLib.Life.JOGGER:
			life_role = ParkLib.pick_life(_active, _hour(), _rng)
		_npcs.append({"npc": npc, "role": life_role})
		have += 1


func _spawn_pos_in_park() -> Vector3:
	var c: Vector3 = _active["pos"]
	var half := ParkLib.half_extent(_active)
	var ppos := _player.global_position
	var ang := _rng.randf() * TAU
	var rad := _rng.randf_range(8.0, 30.0)
	var pos := ppos + Vector3(cos(ang) * rad, 0.1, sin(ang) * rad)
	pos.x = clampf(pos.x, c.x - half, c.x + half)
	pos.z = clampf(pos.z, c.z - half, c.z + half)
	# Phase 21: Viktoriapark-NPCs auf die Kuppel setzen (nicht hinein).
	if str(_active["id"]) == "viktoriapark":
		pos.y = ParkLib.vik_height(pos) + 0.1
	return pos


func _get_npc(police: bool) -> NpcAI:
	for i in range(_npc_free.size() - 1, -1, -1):
		var n: NpcAI = _npc_free[i]
		if is_instance_valid(n) and n.is_police == police:
			_npc_free.remove_at(i)
			n.process_mode = Node.PROCESS_MODE_INHERIT
			n.visible = true
			n.respawn()
			return n
	var npc := NpcAI.new()
	npc.is_police = police
	add_child(npc)
	npc.respawn()
	return npc


func _recycle(npc: NpcAI) -> void:
	if npc == null or not is_instance_valid(npc):
		return
	var npc_id := npc.get_instance_id()
	for seat_key in _seat_reservations.keys():
		if int(_seat_reservations[seat_key]) == npc_id:
			_seat_reservations.erase(seat_key)
	npc.stand_up()
	if npc == _thief:
		_thief = null
	npc.process_mode = Node.PROCESS_MODE_DISABLED
	npc.visible = false
	_npc_free.append(npc)


func _clear_npcs() -> void:
	for e in _npcs:
		_recycle(e["npc"])
	_npcs.clear()


func _clear_detail() -> void:
	if _detail != null and is_instance_valid(_detail):
		_detail.queue_free()
	_detail = null
	_bench_seats.clear()
	_seat_reservations.clear()


# ------------------------------------------------------------
# Kriminalität (Überfall-Events, index-skaliert)
# ------------------------------------------------------------

func _tick_crime(delta: float) -> void:
	if _active.is_empty():
		return
	if _thief != null and is_instance_valid(_thief):
		_crime_left -= delta
		if _player.global_position.distance_to(_thief.global_position) <= CATCH_RADIUS:
			_resolve_crime(true)
		elif _crime_left <= 0.0:
			_resolve_crime(false)
		return
	var idx := ParkLib.crime_index(_active)
	if idx < ParkLib.INDEX_HIGH:
		return
	_crime_timer -= delta
	if _crime_timer <= 0.0:
		var night := _is_night()
		var scale := 1.0
		if night and bool(_active["kbo"]):
			scale = 0.5
		_crime_timer = CRIME_INTERVAL / maxf(float(idx) / 10.0, 0.5) * scale
		_start_crime()


func _start_crime() -> void:
	var pos := _spawn_pos_in_park()
	_thief = _get_npc(false)
	_thief.global_position = pos
	_thief._spawn_pos = pos
	_thief._wander_center = pos
	_crime_left = CRIME_WINDOW
	Game.show_hint("Überfall in %s! Komm näher (<%d m) um ihn zu vereiteln" % [str(_active["name"]), int(CATCH_RADIUS)], 3.0)
	Game.emit_danger(pos, false)


func _resolve_crime(stopped: bool) -> void:
	if _thief != null and is_instance_valid(_thief):
		_recycle(_thief)
	_thief = null
	if stopped:
		_solved += 1
		Game.add_money(CRIME_REWARD)
		Game.show_hint("Überfall vereitelt! +€ %d" % CRIME_REWARD, 2.5)
	else:
		Game.show_hint("Der Täter ist entkommen …", 2.0)


# ------------------------------------------------------------
# HUD + Persistenz + Test-Getter
# ------------------------------------------------------------

func _update_label() -> void:
	if _active.is_empty():
		_label.visible = false
		return
	_label.visible = true
	var night := _is_night()
	var closed := bool(_active["night_closed"]) and night
	var extra := ""
	var id := str(_active["id"])
	var day := _day()
	var hour := _hour()
	if id == "mauerpark":
		if SeasonLib.flea_market_active(day, hour):
			extra += "  ·  FLOHMARKT"
		if SeasonLib.karaoke_active(_season(), day, hour):
			extra += "  ·  KARAOKE"
	elif id == "viktoriapark" and SeasonLib.waterfall_active(_season(), hour):
		extra += "  ·  WASSERFALL"
	_label.text = "%s  ·  Kriminalität: %s%s%s" % [
		str(_active["name"]), ParkLib.crime_label(_active),
		"  ·  NACHTS GESCHLOSSEN" if closed else "", extra]


func get_save_data() -> Dictionary:
	return {"visited": _visited.keys(), "solved": _solved}


func load_save_data(d: Dictionary) -> void:
	_visited = {}
	for id in (d.get("visited", []) as Array):
		_visited[str(id)] = true
	_solved = int(d.get("solved", 0))


func get_active_park_id() -> String:
	return str(_active.get("id", ""))


func is_park_built() -> bool:
	return _detail != null and is_instance_valid(_detail)


func get_npc_count() -> int:
	return _npcs.size()


func get_dealer_count() -> int:
	var n := 0
	for e in _npcs:
		if int(e["role"]) == ParkLib.Life.DEALER:
			n += 1
	return n


func get_police_count() -> int:
	var n := 0
	for e in _npcs:
		if int(e["role"]) == ParkLib.Life.POLICE:
			n += 1
	return n


func get_solved() -> int:
	return _solved


func get_visited() -> Array:
	return _visited.keys()


func has_thief() -> bool:
	return _thief != null and is_instance_valid(_thief)


## Phase 21: Special-Status-Getter (Tests).
func is_waterfall_on() -> bool:
	for w in _water_nodes:
		if is_instance_valid(w) and (w as Node3D).visible:
			return true
	return false


func is_market_open() -> bool:
	return _market_node != null and is_instance_valid(_market_node) and _market_node.visible


func get_special_node(node_name: String) -> Node3D:
	if _detail == null or not is_instance_valid(_detail):
		return null
	return _detail.find_child(node_name, true, false) as Node3D


## Test-/Debug-Hooks.
func force_enter(park_id: String) -> void:
	var p := ParkLib.by_id(park_id)
	if not p.is_empty():
		_enter_park(p)


func force_crime() -> void:
	if not _active.is_empty():
		_start_crime()


## Special-Sichtbarkeit sofort aktualisieren (Test, nach set_hour/set_day).
func refresh_specials() -> void:
	_update_specials()
