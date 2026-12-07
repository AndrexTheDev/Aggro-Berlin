class_name Destructible
extends StaticBody3D
## ============================================================
## Destructible — zellenbasierte, zerstörbare Struktur (Phase 12)
## ------------------------------------------------------------
## "Kiez-Mod": Red-Faction-Gefühl ohne Mesh-Boolean. Eine Struktur
## besteht aus achsenparallelen Box-Teilen. Erst der ERSTE Treffer
## unterteilt sie in Zellen (Lazy Fracture) — unbeschädigte Gebäude
## kosten also exakt so viel wie vor Phase 12.
## ------------------------------------------------------------
## Muster (alle MIT, nur Architektur adaptiert):
##  * the-dunk/Godot-Destruction: Material entfernen vs. brechen,
##    Mindestvolumen-Schwellwert.
##  * openclawaimac/godot-destruction-core-lite: Zellen + zusammen-
##    hängende Komponenten -> fallende Stücke + Crush-Schaden.
##  * Destructible Maker: "Floors fall when the walls holding them
##    up are gone" (Stützlogik), statisch vs. dynamisch trennen.
##  * ZachAR3/Destructibles-CSharp: Arbeit über Frames verteilen.
## ------------------------------------------------------------
## PERFORMANCE:
##  * 1 Mesh pro Struktur (alle lebenden Zellen gemergt).
##  * Collider = vertikale Läufe lebender Zellen pro Spalte
##    (~20-30 Boxen statt einer pro Zelle).
##  * Rebuild wird über Destruction dirty-queued: max 1 pro Frame.
##  * Zellenzahl hart gedeckelt (MAX_CELLS), Zellgröße wächst sonst.
## ============================================================

const BASE_CELL := 2.5
const MAX_CELLS := 200
const COLLAPSE_RATIO := 0.55
const MIN_HIT_DAMAGE := 4.0

signal structure_collapsed(id: String)

var structure_id: String = ""
var mat_name: String = "concrete"
var debris_mat: String = "concrete"
var is_building: bool = false

var _parts: Array[Dictionary] = []      # {center, size} in LOKALEN Koords
var _cells: Array[Dictionary] = []      # {center, size, col, row, alive}
var _columns: Dictionary = {}           # col_key -> Array[Index] (nach row)
var _fractured: bool = false
var _dirty: bool = false
var _collapsed: bool = false
var _mi: MeshInstance3D = null
## WICHTIG (Godot 4.7.2, headless verifiziert): CollisionShape3D muss
## DIREKTES Kind des CollisionObject3D sein. Unter einem Zwischen-
## Node3D ("Colliders"-Holder) registriert es sich NICHT am Body ->
## keine Kollision, Spieler/Kugeln/Autos gehen durch die Wand.
## Deshalb halten wir die Shapes in einer Liste statt in einem Holder.
var _colliders: Array[CollisionShape3D] = []
var _dead_count: int = 0
var _decorations: Array[Dictionary] = []   # {node, anchor}
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	collision_layer = 1          # world (Wände bleiben Welt-Kollision)
	collision_mask = 0


func _ready() -> void:
	add_to_group("destructible")
	_rng.seed = hash(structure_id) if structure_id != "" else 12345
	if _mi == null:
		_mi = MeshInstance3D.new()
		_mi.name = "Skin"
		add_child(_mi)
	rebuild()


# ------------------------------------------------------------
# Aufbau
# ------------------------------------------------------------

## Solide Box (Mauer, Zaun, Pfeiler, Kiste, Litfaßsäule-Rumpf).
func setup_box(size: Vector3, material: String, id: String = "") -> void:
	mat_name = material
	debris_mat = material
	structure_id = id
	_parts = [{"center": Vector3.ZERO, "size": size}]
	_rebuild_if_ready()


## Gebäude-Hülle: 4 Wände mit Türöffnung (-Z) + Dach. Wie WorldStreamer._shell,
## nur als zerstörbare Teile. Tür bleibt begehbar.
func setup_shell(size: Vector3, material: String, id: String, door_w: float = 1.8, door_h: float = 2.4) -> void:
	mat_name = material
	debris_mat = "concrete"
	structure_id = id
	is_building = true
	var t := 0.3
	var w := size.x
	var h := size.y
	var d := size.z
	_parts = [
		{"center": Vector3(0, h * 0.5, d * 0.5 - t * 0.5), "size": Vector3(w, h, t)},
		{"center": Vector3(-w * 0.5 + t * 0.5, h * 0.5, 0), "size": Vector3(t, h, d)},
		{"center": Vector3(w * 0.5 - t * 0.5, h * 0.5, 0), "size": Vector3(t, h, d)},
	]
	var seg := (w - door_w) * 0.5
	if seg > 0.2:
		_parts.append({"center": Vector3(-(door_w + seg) * 0.5, h * 0.5, -d * 0.5 + t * 0.5), "size": Vector3(seg, h, t)})
		_parts.append({"center": Vector3((door_w + seg) * 0.5, h * 0.5, -d * 0.5 + t * 0.5), "size": Vector3(seg, h, t)})
	if h > door_h:
		_parts.append({"center": Vector3(0, door_h + (h - door_h) * 0.5, -d * 0.5 + t * 0.5), "size": Vector3(door_w, h - door_h, t)})
	_parts.append({"center": Vector3(0, h - t * 0.5, 0), "size": Vector3(w, t, d)})
	_rebuild_if_ready()


## Mehrere freie Teile (z. B. Mauer segments + Pfeiler).
func setup_parts(parts: Array[Dictionary], material: String, id: String) -> void:
	mat_name = material
	debris_mat = material
	structure_id = id
	_parts = parts
	_rebuild_if_ready()


## Setup darf vor ODER nach add_child passieren (Tests vs. Streamer).
func _rebuild_if_ready() -> void:
	if is_inside_tree() and _mi != null:
		rebuild()


# ------------------------------------------------------------
# Lazy Fracture: erst bei Schaden in Zellen unterteilen
# ------------------------------------------------------------

func _ensure_fractured() -> void:
	if _fractured:
		return
	_fractured = true
	# Zellgröße so wählen, dass MAX_CELLS nicht gesprengt wird.
	var cell_size := BASE_CELL
	for attempt in 6:
		var estimate := 0
		for part in _parts:
			estimate += _count_cells(part["size"], cell_size)
		if estimate <= MAX_CELLS:
			break
		cell_size *= 1.35
	_cells.clear()
	_columns.clear()
	for pi in _parts.size():
		var part: Dictionary = _parts[pi]
		var size: Vector3 = part["size"]
		var center: Vector3 = part["center"]
		var nx := maxi(1, int(ceil(size.x / cell_size)))
		var ny := maxi(1, int(ceil(size.y / cell_size)))
		var nz := maxi(1, int(ceil(size.z / cell_size)))
		var cs := Vector3(size.x / float(nx), size.y / float(ny), size.z / float(nz))
		var half := size * 0.5
		for ix in nx:
			for iz in nz:
				var col_key := "%d_%d_%d" % [pi, ix, iz]
				var stack: Array = []
				for iy in ny:
					var c := center + Vector3(
						-half.x + cs.x * (float(ix) + 0.5),
						-half.y + cs.y * (float(iy) + 0.5),
						-half.z + cs.z * (float(iz) + 0.5))
					var idx := _cells.size()
					_cells.append({"center": c, "size": cs, "col": col_key, "row": iy, "alive": true})
					stack.append(idx)
				_columns[col_key] = stack


func _count_cells(size: Vector3, cell_size: float) -> int:
	return maxi(1, int(ceil(size.x / cell_size))) * maxi(1, int(ceil(size.y / cell_size))) * maxi(1, int(ceil(size.z / cell_size)))


# ------------------------------------------------------------
# Schaden
# ------------------------------------------------------------

## Punkttreffer (Kugel/Tritt). Liefert Anzahl zerstörter Zellen.
func hit(world_point: Vector3, damage: float) -> int:
	if _collapsed or damage < MIN_HIT_DAMAGE or has_meta("indestructible"):
		return 0
	_ensure_fractured()
	var local := to_local(world_point)
	# Nächste lebende Zelle finden (Treffer strahlt minimal aus).
	var reach := 0.9 + damage * 0.012
	var killed := _kill_near(local, reach, 3)
	if killed > 0:
		_after_damage(world_point)
	return killed


## Radius-Schnitt (Explosion, Rammstoß, Manipulator). Das "Loch".
func carve(world_point: Vector3, radius: float, energy: float = 1.0) -> int:
	if _collapsed or has_meta("indestructible"):
		return 0
	_ensure_fractured()
	var local := to_local(world_point)
	var cap := clampi(int(6.0 + energy * 10.0), 4, 40)
	var killed := _kill_near(local, radius, cap)
	if killed > 0:
		_after_damage(world_point)
	return killed


func _kill_near(local: Vector3, radius: float, cap: int) -> int:
	var killed := 0
	var r2 := radius * radius
	# Nächste Zellen zuerst (deterministisch nach Distanz sortiert wäre
	# teuer; wir sammeln Kandidaten und begrenzen die Anzahl).
	var candidates: Array = []
	for i in _cells.size():
		var cell: Dictionary = _cells[i]
		if not cell["alive"]:
			continue
		var c: Vector3 = cell["center"]
		var s: Vector3 = cell["size"]
		# Abstand zur Box (nicht zum Mittelpunkt) — sonst treffen
		# Explosionen dünne Wände schlechter als dicke.
		var dx := maxf(0.0, absf(local.x - c.x) - s.x * 0.5)
		var dy := maxf(0.0, absf(local.y - c.y) - s.y * 0.5)
		var dz := maxf(0.0, absf(local.z - c.z) - s.z * 0.5)
		var d2 := dx * dx + dy * dy + dz * dz
		if d2 <= r2:
			candidates.append({"i": i, "d": d2})
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["d"]) < float(b["d"]))
	for cand in candidates:
		if killed >= cap:
			break
		_kill_cell(int(cand["i"]))
		killed += 1
	return killed


func _kill_cell(index: int) -> void:
	var cell: Dictionary = _cells[index]
	if not cell["alive"]:
		return
	cell["alive"] = false
	_dead_count += 1


func _after_damage(world_point: Vector3) -> void:
	_apply_support()
	_dirty = true
	var sys := _system()
	if sys != null:
		sys.request_rebuild(self)
		sys.spawn_debris_at(world_point, debris_mat, clampi(2 + _dead_count / 6, 2, 6))
	if _dead_count >= int(float(_cells.size()) * COLLAPSE_RATIO):
		collapse()


## Stützprüfung (Geo-Mod: abgetrennte Inseln werden zu Physik).
## Eine Zelle trägt, wenn sie auf dem Boden steht oder die Zelle
## darunter lebt. Dachzellen brauchen mindestens 40 % lebende Wandzellen.
func _apply_support() -> void:
	var wall_alive := 0
	var wall_total := 0
	for cell in _cells:
		var s: Vector3 = cell["size"]
		if s.y > s.x or s.y > s.z:
			wall_total += 1
			if cell["alive"]:
				wall_alive += 1
	var roof_ok := wall_total == 0 or float(wall_alive) / float(wall_total) >= 0.4
	var sys := _system()
	var budget := 24   # fallende Stücke pro Schadensereignis deckeln
	for col_key in _columns:
		var stack: Array = _columns[col_key]
		var supported := true
		for idx in stack:
			var cell: Dictionary = _cells[idx]
			if not cell["alive"]:
				supported = false
				continue
			var s: Vector3 = cell["size"]
			var is_roof := s.y <= s.x and s.y <= s.z
			if is_roof:
				if roof_ok:
					continue
			elif supported:
				continue
			# Ungetragen -> fällt als Trümmer.
			if budget > 0:
				budget -= 1
				_kill_cell(idx)
				if sys != null:
					sys.spawn_shard(global_transform * (cell["center"] as Vector3), s, debris_mat)
			supported = false


## Totaleinsturz: alle restlichen Zellen werden zu Trümmern.
func collapse() -> void:
	if _collapsed:
		return
	_collapsed = true
	_ensure_fractured()
	var sys := _system()
	var spawned := 0
	for i in _cells.size():
		var cell: Dictionary = _cells[i]
		if not cell["alive"]:
			continue
		_kill_cell(i)
		if sys != null and spawned < 18:
			spawned += 1
			sys.spawn_shard(global_transform * (cell["center"] as Vector3), cell["size"], debris_mat)
	_dirty = true
	if sys != null:
		sys.request_rebuild(self)
	emit_signal("structure_collapsed", structure_id)
	if not has_meta("loot_kind"):
		# Phase 72: Einsturz legt Leitungen und Schrott frei (bis zur Traglast).
		Game.add_good("copper", 2)
		Game.add_good("scrap_metal", 2)
		Game.show_hint("Einsturz! Die Bude kommt runter", 2.0)
	# Phase 73: LootCrate (meta loot_kind) gibt stattdessen seinen Inhalt frei.
	Game.add_shake(0.7)


func _system() -> Node:
	if has_node("/root/Destruction"):
		return get_node("/root/Destruction")
	return null


## Detail-Mesh (Dach, Balkon, Gesims) an einem Fassaden-Anker hängen.
## Stirbt die Zelle am Anker, wird das Detail ausgeblendet — sonst
## schweben Balkone vor Löchern (Geo-Mod-Problem "Decals auf Faces").
func add_decoration(mesh: Mesh, material: String, anchor: Vector3, keep_material: bool = false) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	if not keep_material:
		mi.material_override = MatLib.get_mat(material)
	add_child(mi)
	_decorations.append({"node": mi, "anchor": anchor})


func get_decoration_count() -> int:
	return _decorations.size()


func get_visible_decorations() -> int:
	var n := 0
	for d in _decorations:
		var node: MeshInstance3D = d["node"]
		if node != null and is_instance_valid(node) and node.visible:
			n += 1
	return n


func _update_decorations() -> void:
	for deco in _decorations:
		var node: MeshInstance3D = deco["node"]
		if node == null or not is_instance_valid(node):
			continue
		if _collapsed:
			node.visible = false
			continue
		if not _fractured:
			node.visible = true
			continue
		node.visible = _anchor_alive(deco["anchor"])


## Lebende Zelle in der Nähe des Ankers? (großzügig, damit ein einzelnes
## Loch nicht gleich das ganze Dach entfernt)
func _anchor_alive(anchor: Vector3) -> bool:
	var best_d := 1e9
	var alive := false
	for cell in _cells:
		var c: Vector3 = cell["center"]
		var d := c.distance_squared_to(anchor)
		if d < best_d:
			best_d = d
			alive = bool(cell["alive"])
	return alive


# ------------------------------------------------------------
# Mesh + Collider (nur wenn dirty, max 1 Struktur pro Frame)
# ------------------------------------------------------------

func needs_rebuild() -> bool:
	return _dirty


func rebuild() -> void:
	_dirty = false
	if _mi == null:
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if not _fractured:
		for part in _parts:
			_append_box(st, Transform3D(Basis(), part["center"]), part["size"])
	else:
		for cell in _cells:
			if cell["alive"]:
				_append_box(st, Transform3D(Basis(), cell["center"]), cell["size"])
	_mi.mesh = st.commit()
	_mi.material_override = MatLib.get_mat(mat_name)
	_rebuild_colliders()
	_update_decorations()


func _rebuild_colliders() -> void:
	for ch in _colliders:
		if ch != null and is_instance_valid(ch):
			remove_child(ch)
			ch.queue_free()
	_colliders.clear()
	if _collapsed:
		return
	if not _fractured:
		for part in _parts:
			_add_box_col(part["center"], part["size"])
		return
	# Vertikale Läufe lebender Zellen pro Spalte -> wenige Boxen.
	for col_key in _columns:
		var stack: Array = _columns[col_key]
		var run_start := -1
		var run_end := -1
		for k in stack.size() + 1:
			var alive := false
			if k < stack.size():
				alive = bool(_cells[int(stack[k])]["alive"])
			if alive:
				if run_start < 0:
					run_start = k
				run_end = k
			elif run_start >= 0:
				var a: Dictionary = _cells[int(stack[run_start])]
				var b: Dictionary = _cells[int(stack[run_end])]
				var ca: Vector3 = a["center"]
				var cb: Vector3 = b["center"]
				var sa: Vector3 = a["size"]
				var center := (ca + cb) * 0.5
				var size := Vector3(sa.x, (cb.y + sa.y * 0.5) - (ca.y - sa.y * 0.5), sa.z)
				_add_box_col(center, size)
				run_start = -1
				run_end = -1


func _add_box_col(center: Vector3, size: Vector3) -> void:
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(maxf(0.05, size.x), maxf(0.05, size.y), maxf(0.05, size.z))
	col.shape = bs
	col.position = center
	# Direkt an den Body — kein Zwischenknoten (siehe Kommentar oben).
	add_child(col)
	_colliders.append(col)


static func _append_box(st: SurfaceTool, xf: Transform3D, size: Vector3) -> void:
	WorldStreamer._append_box(st, xf, size)


# ------------------------------------------------------------
# Zustand / Persistenz ("Berlin bleibt kaputt")
# ------------------------------------------------------------

func is_collapsed() -> bool:
	return _collapsed


func is_fractured() -> bool:
	return _fractured


func get_cell_count() -> int:
	return _cells.size()


func get_dead_count() -> int:
	return _dead_count


func get_collider_count() -> int:
	return _colliders.size()


## Kompakter Zustand: nur Indizes toter Zellen (+ Einsturz-Flag).
func get_state() -> Dictionary:
	if not _fractured and not _collapsed:
		return {}
	var dead: Array[int] = []
	for i in _cells.size():
		if not _cells[i]["alive"]:
			dead.append(i)
	return {"dead": dead, "collapsed": _collapsed}


func apply_state(d: Dictionary) -> void:
	if d.is_empty():
		return
	_ensure_fractured()
	var dead: Array = d.get("dead", [])
	for i in dead:
		var idx := int(i)
		if idx >= 0 and idx < _cells.size():
			_kill_cell(idx)
	_collapsed = bool(d.get("collapsed", false))
	_dirty = true
	rebuild()
