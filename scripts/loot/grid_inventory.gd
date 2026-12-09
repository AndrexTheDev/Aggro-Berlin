class_name GridInventory
extends RefCounted
## ============================================================
## GridInventory — Raster-Inventar (Phase 73)
## ------------------------------------------------------------
## Ein Container = W × H Zellen. Jeder Stapel belegt w × h Zellen
## (90°-Rotation möglich), überlappt nie und fasst bis zu
## LootLib.stack_of(id) Stück. Reine Datenklasse (kein Node):
## Game, LootContainer, LootCrate, LootMenu und der Test teilen sie.
##
## Muster (nur Ideen, eigener Code): GBIS (ContainerData: columns/rows,
## item_grids_map, add/remove), DayZ (feste Größen, Rotation, kein
## Überlappen), Tarkov (Inhalt erst nach Suchen sichtbar).
##
## PERFORMANCE: alle Operationen sind O(#Stapel) — Raster sind klein
## (≤ 8 × 8), es gibt keine Frame-Arbeit.
## ============================================================

## Stapel: {id: String, count: int, x: int, y: int, rot: bool, seen: bool}
var stacks: Array[Dictionary] = []
var cols: int = 6
var rows: int = 2


func _init(c: int = 6, r: int = 2) -> void:
	cols = c
	rows = r


# ------------------------------------------------------------
# Geometrie
# ------------------------------------------------------------

## Zellenbreite/-höhe eines Items (rotiert: getauscht).
static func dims(id: String, rot: bool) -> Vector2i:
	var d := LootLib.size_of(id)
	return Vector2i(d.y, d.x) if rot else d


func total_cells() -> int:
	return cols * rows


func used_cells() -> int:
	var n := 0
	for s in stacks:
		var d := dims(str(s["id"]), bool(s["rot"]))
		n += d.x * d.y
	return n


func free_cells() -> int:
	return total_cells() - used_cells()


## Passt ein Item (w × h, evtl. rotiert) an (x, y)? ignore = eigener Stapel.
func fits(x: int, y: int, id: String, rot: bool, ignore: int = -1) -> bool:
	var d := dims(id, rot)
	if x < 0 or y < 0 or x + d.x > cols or y + d.y > rows:
		return false
	for i in stacks.size():
		if i == ignore:
			continue
		var s: Dictionary = stacks[i]
		var sd := dims(str(s["id"]), bool(s["rot"]))
		var sx := int(s["x"])
		var sy := int(s["y"])
		if x < sx + sd.x and x + d.x > sx and y < sy + sd.y and y + d.y > sy:
			return false
	return true


## Erster freier Platz (zeilenweise). Vector3i(-1, -1, -1), wenn keiner.
func find_space(id: String, ignore: int = -1) -> Vector3i:
	var d := LootLib.size_of(id)
	var rots: Array[bool] = [false]
	if d.x != d.y:
		rots.append(true)
	for rot in rots:
		for y in rows:
			for x in cols:
				if fits(x, y, id, rot, ignore):
					return Vector3i(x, y, 1 if rot else 0)
	return Vector3i(-1, -1, -1)


## Stapel-Index an einer Zelle (-1 = leer).
func stack_at(x: int, y: int) -> int:
	for i in stacks.size():
		var s: Dictionary = stacks[i]
		var d := dims(str(s["id"]), bool(s["rot"]))
		if x >= int(s["x"]) and x < int(s["x"]) + d.x and y >= int(s["y"]) and y < int(s["y"]) + d.y:
			return i
	return -1


# ------------------------------------------------------------
# Mengen
# ------------------------------------------------------------

func count_of(id: String) -> int:
	var n := 0
	for s in stacks:
		if str(s["id"]) == id:
			n += int(s["count"])
	return n


func total_count() -> int:
	var n := 0
	for s in stacks:
		n += int(s["count"])
	return n


func counts() -> Dictionary:
	var out: Dictionary = {}
	for s in stacks:
		var id := str(s["id"])
		out[id] = int(out.get(id, 0)) + int(s["count"])
	return out


func is_empty() -> bool:
	return stacks.is_empty()


# ------------------------------------------------------------
# Hinzufügen / Entnehmen
# ------------------------------------------------------------

## Füllt zuerst vorhandene Stapel, legt dann neue an. Liefert die
## tatsächlich aufgenommene Stückzahl (Rest passt nicht ins Raster).
func add(id: String, count: int, seen: bool = true) -> int:
	if count <= 0 or not LootLib.is_item(id):
		return 0
	var max_stack := LootLib.stack_of(id)
	var left := count
	if max_stack > 1:
		for i in stacks.size():
			if left <= 0:
				break
			var s: Dictionary = stacks[i]
			if str(s["id"]) != id or not bool(s["seen"]):
				continue
			var room := max_stack - int(s["count"])
			if room <= 0:
				continue
			var n := mini(room, left)
			s["count"] = int(s["count"]) + n
			stacks[i] = s
			left -= n
	while left > 0:
		var pos := find_space(id)
		if pos.x < 0:
			break
		var n := mini(max_stack, left)
		stacks.append({"id": id, "count": n, "x": pos.x, "y": pos.y, "rot": pos.z == 1, "seen": seen})
		left -= n
	return count - left


## Wie viele Stück passen noch ins Raster? (verändert nichts)
func room_for(id: String, count: int) -> int:
	var probe := duplicate_grid()
	return probe.add(id, count)


func remove(id: String, count: int) -> int:
	if count <= 0:
		return 0
	var left := count
	for i in range(stacks.size() - 1, -1, -1):
		if left <= 0:
			break
		var s: Dictionary = stacks[i]
		if str(s["id"]) != id:
			continue
		var n := mini(int(s["count"]), left)
		left -= n
		if n >= int(s["count"]):
			stacks.remove_at(i)
		else:
			s["count"] = int(s["count"]) - n
			stacks[i] = s
	return count - left


## Stück aus einem bestimmten Stapel nehmen (liefert die Anzahl).
func remove_at(index: int, count: int) -> int:
	if index < 0 or index >= stacks.size() or count <= 0:
		return 0
	var s: Dictionary = stacks[index]
	var n := mini(int(s["count"]), count)
	if n >= int(s["count"]):
		stacks.remove_at(index)
	else:
		s["count"] = int(s["count"]) - n
		stacks[index] = s
	return n


func clear() -> void:
	stacks.clear()


func duplicate_grid() -> GridInventory:
	var g := GridInventory.new(cols, rows)
	for s in stacks:
		g.stacks.append(s.duplicate())
	return g


# ------------------------------------------------------------
# Bewegen (Drag & Drop)
# ------------------------------------------------------------

## Stapel innerhalb des Rasters verschieben/rotieren.
func move(index: int, x: int, y: int, rot: bool) -> bool:
	if index < 0 or index >= stacks.size():
		return false
	var s: Dictionary = stacks[index]
	if not fits(x, y, str(s["id"]), rot, index):
		return false
	s["x"] = x
	s["y"] = y
	s["rot"] = rot
	stacks[index] = s
	return true


func rotate(index: int) -> bool:
	if index < 0 or index >= stacks.size():
		return false
	var s: Dictionary = stacks[index]
	var d := LootLib.size_of(str(s["id"]))
	if d.x == d.y:
		return false
	return move(index, int(s["x"]), int(s["y"]), not bool(s["rot"]))


## Stapel an (x, y, rot) in ein anderes Raster legen. Passt nicht die
## ganze Fläche, wird zuerst in gleiche Stapel verteilt. max_count
## begrenzt die Stückzahl (Traglast), -1 = alles. Liefert Stückzahl.
func transfer(index: int, to: GridInventory, x: int, y: int, rot: bool, max_count: int = -1) -> int:
	if index < 0 or index >= stacks.size() or to == null or to == self:
		return 0
	var s: Dictionary = stacks[index]
	var id := str(s["id"])
	var n := int(s["count"])
	if max_count >= 0:
		n = mini(n, max_count)
	if n <= 0:
		return 0
	if to.fits(x, y, id, rot):
		to.stacks.append({"id": id, "count": n, "x": x, "y": y, "rot": rot, "seen": bool(s["seen"])})
		remove_at(index, n)
		return n
	var moved := to.add(id, n, bool(s["seen"]))
	if moved > 0:
		remove_at(index, moved)
	return moved


## Stapel automatisch in ein anderes Raster verschieben (Klick/Doppelklick).
## max_count begrenzt die Stückzahl (Traglast), -1 = alles.
func transfer_auto(index: int, to: GridInventory, max_count: int = -1) -> int:
	if index < 0 or index >= stacks.size() or to == null or to == self:
		return 0
	var s: Dictionary = stacks[index]
	var id := str(s["id"])
	var n := int(s["count"])
	if max_count >= 0:
		n = mini(n, max_count)
	if n <= 0:
		return 0
	var moved := to.add(id, n, bool(s["seen"]))
	if moved > 0:
		remove_at(index, moved)
	return moved


## Stapel gezielt an einer Zelle ablegen. Anders als transfer() wird bei
## blockierter Zielzelle nicht automatisch an anderer Stelle gepackt. Auf
## einem passenden Stapel wird nur dessen freie Stack-Kapazität aufgefüllt.
func transfer_at(index: int, to: GridInventory, x: int, y: int, rot: bool, max_count: int = -1) -> int:
	if index < 0 or index >= stacks.size() or to == null or to == self:
		return 0
	var source: Dictionary = stacks[index]
	var id := str(source["id"])
	var available := int(source["count"])
	if max_count >= 0:
		available = mini(available, max_count)
	if available <= 0:
		return 0
	if to.fits(x, y, id, rot):
		to.stacks.append({
			"id": id,
			"count": available,
			"x": x,
			"y": y,
			"rot": rot,
			"seen": bool(source["seen"]),
		})
		remove_at(index, available)
		return available
	var target_index := to.stack_at(x, y)
	if target_index < 0:
		return 0
	var target: Dictionary = to.stacks[target_index]
	if str(target["id"]) != id or not bool(target["seen"]) or not bool(source["seen"]):
		return 0
	var room := LootLib.stack_of(id) - int(target["count"])
	var moved := mini(available, room)
	if moved <= 0:
		return 0
	target["count"] = int(target["count"]) + moved
	to.stacks[target_index] = target
	remove_at(index, moved)
	return moved


# ------------------------------------------------------------
# Packen / Sync
# ------------------------------------------------------------

## Alles neu und dicht packen (große Teile zuerst). False, wenn nicht
## alles passt — dann bleibt die alte Anordnung erhalten.
func auto_pack() -> bool:
	var backup: Array[Dictionary] = []
	for s in stacks:
		backup.append(s.duplicate())
	var counts := counts()
	var order := LootLib.sorted_ids(counts)
	stacks.clear()
	for id in order:
		if add(id, int(counts[id])) < int(counts[id]):
			stacks = backup
			return false
	return true


## Aus Stückzahlen neu aufbauen. Liefert die Stückzahl, die NICHT passt.
func from_counts(counts: Dictionary, seen: bool = true) -> int:
	stacks.clear()
	var left := 0
	for id in LootLib.sorted_ids(counts):
		var want := int(counts[id])
		left += want - add(str(id), want, seen)
	return left


# ------------------------------------------------------------
# Suchen (Tarkov): Inhalt erst nach und nach sichtbar
# ------------------------------------------------------------

func hidden_count() -> int:
	var n := 0
	for s in stacks:
		if not bool(s["seen"]):
			n += 1
	return n


## Deckt den nächsten verdeckten Stapel auf. Liefert die Suchzeit (s),
## 0.0, wenn nichts mehr verdeckt ist.
func reveal_next() -> float:
	for i in stacks.size():
		var s: Dictionary = stacks[i]
		if not bool(s["seen"]):
			s["seen"] = true
			stacks[i] = s
			return LootLib.search_time(str(s["id"]))
	return 0.0


func reveal_all() -> void:
	for i in stacks.size():
		var s: Dictionary = stacks[i]
		s["seen"] = true
		stacks[i] = s


# ------------------------------------------------------------
# Persistenz
# ------------------------------------------------------------

func to_dict() -> Dictionary:
	var out: Array = []
	for s in stacks:
		out.append([str(s["id"]), int(s["count"]), int(s["x"]), int(s["y"]), 1 if bool(s["rot"]) else 0, 1 if bool(s["seen"]) else 0])
	return {"cols": cols, "rows": rows, "stacks": out}


## Stellt ein Raster wieder her. Ungültige Lagen werden neu gepackt.
func from_dict(d: Dictionary) -> bool:
	cols = int(d.get("cols", cols))
	rows = int(d.get("rows", rows))
	stacks.clear()
	var ok := true
	var raw: Array = d.get("stacks", [])
	for e in raw:
		if typeof(e) != TYPE_ARRAY or (e as Array).size() < 5:
			ok = false
			continue
		var id := str(e[0])
		if not LootLib.is_item(id):
			ok = false
			continue
		var s := {"id": id, "count": int(e[1]), "x": int(e[2]), "y": int(e[3]), "rot": int(e[4]) == 1, "seen": (e as Array).size() < 6 or int(e[5]) == 1}
		if int(s["count"]) <= 0:
			continue
		if fits(int(s["x"]), int(s["y"]), id, bool(s["rot"])):
			stacks.append(s)
		else:
			ok = false
			add(id, int(s["count"]), bool(s["seen"]))
	if not ok:
		auto_pack()
	return ok


## Übernimmt eine gespeicherte Anordnung für gleiche Stapel (id + count).
func apply_layout(d: Dictionary) -> int:
	var raw: Array = d.get("stacks", [])
	var used: Dictionary = {}
	var n := 0
	for e in raw:
		if typeof(e) != TYPE_ARRAY or (e as Array).size() < 5:
			continue
		var id := str(e[0])
		var count := int(e[1])
		var key := "%s|%d" % [id, count]
		if used.has(key):
			continue
		for i in stacks.size():
			var s: Dictionary = stacks[i]
			if str(s["id"]) != id or int(s["count"]) != count:
				continue
			if move(i, int(e[2]), int(e[3]), int(e[4]) == 1):
				used[key] = true
				n += 1
			break
	return n
