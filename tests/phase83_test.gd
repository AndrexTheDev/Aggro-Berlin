extends Node
## ============================================================
## Phase-83-Headless-Test: Kofferraum
## ------------------------------------------------------------
## Prüft: Aufbau (Kofferraum am Heck, Ebene 32), Raster 6 × 4 mit
## Spielstand, Öffnen/Umlagern im Beute-Menü, Waffenfach (einlagern /
## entnehmen), Persistenz über Spielstand und Fahrzeugwechsel, Sperre
## während der Fahrt.
## Start: godot --headless --path . res://tests/phase83_test.tscn
## ============================================================

var _frames: int = 0
var _world: Node = null
var _player: PlayerController = null
var _car: SandboxVehicle = null
var _trunk: VehicleTrunk = null
var _menu: LootMenu = null
var _failures: Array[String] = []
var _done: Dictionary = {}
## Jeder Check muss sich am Ende markieren — ein Laufzeitfehler bricht die
## Funktion vorher ab und würde sonst unbemerkt als "grün" durchgehen.
const CHECKS: Array[String] = ["setup", "grid", "open", "rack", "persist", "drive"]
const CAR_ID := "test_trunk_car"
const PISTOL := "Spree-9 Pistole"


func _ready() -> void:
	print("[P83] Lade Safehouse-Szene …")
	_wipe_save()
	_world = load("res://scenes/world/safehouse.tscn").instantiate()
	add_child(_world)


func _process(_delta: float) -> void:
	_frames += 1
	match _frames:
		20: _setup()
		30: _grid()
		40: _open()
		50: _rack()
		60: _persist()
		70: _drive()
		80: _finish()


func _wipe_save() -> void:
	var d := DirAccess.open("user://")
	if d != null and d.file_exists(Game.SAVE_PATH.get_file()):
		d.remove(Game.SAVE_PATH.get_file())


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P83] FAIL: ", msg)


func _ok(msg: String) -> void:
	print("[P83] ", msg)


func _mark(id: String) -> void:
	_done[id] = true


func _locker_has(wname: String) -> bool:
	for d in Game.weapon_locker:
		if str(d.get("name", "")) == wname:
			return true
	return false


# ------------------------------------------------------------
# Setup + Raster
# ------------------------------------------------------------

func _setup() -> void:
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	if _player == null:
		_fail("Kein Spieler")
		return
	Game.clear_wanted()
	Game.trunk_data.clear()
	Game.weapon_locker.clear()
	# Eigenes Testfahrzeug (damit der Kofferraum leer und eindeutig ist).
	_car = SandboxVehicle.new()
	_car.vehicle_id = CAR_ID
	_world.add_child(_car)
	_car.global_position = _player.global_position + Vector3(8, 1, 0)
	_trunk = _car.get_trunk()
	_menu = get_tree().get_first_node_in_group("loot_menu") as LootMenu
	if _menu == null:
		_menu = LootMenu.new()
		_world.add_child(_menu)
	if _trunk == null or _menu == null:
		_fail("Kofferraum oder Beute-Menü fehlt")
		return
	_ok("Setup OK (Spieler, Testfahrzeug %s, Kofferraum, Beute-Menü)" % CAR_ID)
	_mark("setup")


func _grid() -> void:
	if _trunk == null:
		_fail("Kein Kofferraum")
		return
	if _trunk.inventory.cols != 6 or _trunk.inventory.rows != 4 or not _trunk.inventory.is_empty():
		_fail("Kofferraum-Raster falsch (%d × %d, leer=%s)" % [
			_trunk.inventory.cols, _trunk.inventory.rows, str(_trunk.inventory.is_empty())])
		return
	if _trunk.collision_layer != 32 or not _trunk.is_in_group("vehicle_trunk"):
		_fail("Kofferraum liegt nicht auf der Interaktions-Ebene")
		return
	if _trunk.position.z < 1.5:
		_fail("Kofferraum sitzt nicht am Heck (z=%.2f)" % _trunk.position.z)
		return
	if not _trunk.get_interact_hint().contains("Kofferraum"):
		_fail("Kofferraum-Hinweis falsch")
		return
	_trunk.inventory.add("bandage", 3)
	_trunk.commit()
	if _trunk.inventory.count_of("bandage") != 3 or not Game.trunk_data.has(CAR_ID):
		_fail("Einlegen ins Raster nicht im Spielstand vermerkt")
		return
	_ok("Raster OK (6 × 4 am Heck, 3× Verband eingelegt, im Spielstand vermerkt)")
	_mark("grid")


# ------------------------------------------------------------
# Öffnen + Umlagern
# ------------------------------------------------------------

func _open() -> void:
	_trunk.on_interact(_player)
	if not _menu.is_open() or not Game.travel_menu_active or _menu._title.text != "Kofferraum":
		_fail("Kofferraum öffnet das Beute-Menü nicht")
		return
	# Umlagern: Behälter -> Taschen (wie ein Klick im Menü).
	var before := Game.loot_pockets().count_of("bandage")
	var moved := _trunk.inventory.transfer_auto(0, Game.loot_pockets())
	_menu._commit()
	var after := Game.loot_pockets().count_of("bandage")
	if moved != 3 or after - before != 3 or _trunk.inventory.count_of("bandage") != 0:
		_fail("Umlagern falsch (bewegt %d, Taschen +%d, Rest %d)" % [
			moved, after - before, _trunk.inventory.count_of("bandage")])
		return
	_menu.close()
	if _menu.is_open() or Game.travel_menu_active:
		_fail("Beute-Menü schließt nicht")
		return
	_ok("Öffnen OK (Menü offen, 3× Verband in die Taschen, Menü wieder zu)")
	_mark("open")


# ------------------------------------------------------------
# Waffenfach
# ------------------------------------------------------------

func _rack() -> void:
	var ws := _player.get_weapon_system()
	if ws == null:
		_fail("Kein Waffensystem")
		return
	ws.equip(ModuleLibrary.build_default_pistol())
	_trunk.on_interact(_player)
	if not _menu._rack_row.visible:
		_fail("Waffenfach-Zeile im Menü fehlt")
		return
	_menu._rack_store()
	if _trunk.rack.size() != 1 or ws.get_weapon() != null or _locker_has(PISTOL):
		_fail("Einlagern falsch (Fach %d, Waffe in Hand=%s, Locker=%s)" % [
			_trunk.rack.size(), str(ws.get_weapon() != null), str(_locker_has(PISTOL))])
		return
	if not _trunk.rack_info().contains(PISTOL):
		_fail("Waffenfach-Text falsch (%s)" % _trunk.rack_info())
		return
	_menu._rack_take()
	if not _trunk.rack.is_empty() or not _locker_has(PISTOL):
		_fail("Entnehmen falsch (Fach %d, Locker=%s)" % [_trunk.rack.size(), str(_locker_has(PISTOL))])
		return
	_menu.close()
	ws.equip(ModuleLibrary.build_default_pistol())
	_ok("Waffenfach OK (Pistole einlagern/entnehmen, Locker und Hand passen)")
	_mark("rack")


# ------------------------------------------------------------
# Persistenz
# ------------------------------------------------------------

func _persist() -> void:
	_trunk.inventory.add("painkiller", 2)
	_trunk.rack_store(ModuleLibrary.build_default_pistol())
	_trunk.commit()
	Game.save_game()
	# Neuer Kofferraum mit gleicher ID (Fahrzeug wurde neu geladen).
	var t2 := VehicleTrunk.new()
	t2.vehicle_id = CAR_ID
	_world.add_child(t2)
	if t2.inventory.count_of("painkiller") != 2 or t2.rack.size() != 1:
		_fail("Kofferraum lädt seinen Inhalt nicht (Schmerzmittel %d, Waffen %d)" % [
			t2.inventory.count_of("painkiller"), t2.rack.size()])
		t2.queue_free()
		return
	t2.queue_free()
	# Spielstand: Daten leeren, laden, der nächste Kofferraum lädt wieder.
	Game.trunk_data = {}
	if not Game.load_game() or not Game.trunk_data.has(CAR_ID):
		_fail("Kofferraum-Daten fehlen im Spielstand")
		return
	var t3 := VehicleTrunk.new()
	t3.vehicle_id = CAR_ID
	_world.add_child(t3)
	if t3.inventory.count_of("painkiller") != 2 or t3.rack.size() != 1:
		_fail("Kofferraum lädt nach dem Spielstand nicht (Schmerzmittel %d, Waffen %d)" % [
			t3.inventory.count_of("painkiller"), t3.rack.size()])
		t3.queue_free()
		return
	t3.queue_free()
	_ok("Persistenz OK (Raster + Waffenfach über Spielstand und Fahrzeugwechsel)")
	_mark("persist")


# ------------------------------------------------------------
# Fahrt
# ------------------------------------------------------------

func _drive() -> void:
	_car.on_interact(_player)
	if not _car.is_driven():
		_fail("Einstieg ins Testfahrzeug nicht möglich")
		return
	_trunk.on_interact(_player)
	if _menu.is_open():
		_fail("Kofferraum öffnet während der Fahrt")
		return
	_car._exit()
	if _car.is_driven():
		_fail("Ausstieg nicht möglich")
		return
	_trunk.on_interact(_player)
	if not _menu.is_open():
		_fail("Kofferraum öffnet nach dem Aussteigen nicht")
		return
	_menu.close()
	_ok("Fahren OK (Kofferraum während der Fahrt gesperrt, danach offen)")
	_mark("drive")


func _finish() -> void:
	var missing: Array[String] = []
	for id in CHECKS:
		if not _done.has(id):
			missing.append(id)
	for id in missing:
		_fail("Check nicht abgeschlossen: %s" % id)
	if FileAccess.file_exists(Game.SAVE_PATH):
		DirAccess.remove_absolute(Game.SAVE_PATH)
	if _failures.is_empty():
		print("[P83] PASS — alle Checks grün (Raster, Öffnen, Waffenfach, Persistenz, Fahrt)")
		get_tree().quit(0)
	else:
		print("[P83] FAIL — %d Fehler" % _failures.size())
		get_tree().quit(1)
