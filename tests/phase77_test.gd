extends Node
## ============================================================
## Phase-77-Headless-Test: Klamottenläden (AP 9) — POI-Typ KLAMOTTEN
## (Katalog, Lagen, Hülle, Innenraum, Loot-Spots), Laden-Menü
## (Stücke, Sets, Kasse), Preise (Kiez-Ruf, Business-Look, Rausch),
## ClothingSystem-Kauf-API, Kartenmarker, Raub, Menü-Takt.
## Start: godot --headless --path . res://tests/phase77_test.tscn
## ============================================================

var _world: Node = null
var _player: PlayerController = null
var _cs: ClothingSystem = null
var _svc: POIService = null
var _fs: FactionSystem = null
var _failures: Array[String] = []
var _done: Dictionary = {}
var _steps: Array[Callable] = []
var _step: int = 0
var _wait_ms: int = 0
var _wait_frames: int = 0
## Jeder Check muss sich am Ende markieren — ein Laufzeitfehler bricht die
## Funktion vorher ab und würde sonst unbemerkt als "grün" durchgehen.
const CHECKS: Array[String] = [
	"setup", "type", "catalog", "shell", "interior", "menu", "buy",
	"prices", "sets", "wardrobe", "map", "rob", "perf",
]

## Laden im Bezirk mit dominanter Fraktion (Kiez-Ruf schlägt auf den Preis).
const STORE := "klamotten_kreuzberg"
const TRACK := Vector3(220, 1.0, 0)


## Frischer Start: world.gd lädt beim Start user://save.bin — im CI liegt
## dort sonst der Stand eines früheren Tests desselben Jobs.
func _wipe_save() -> void:
	var d := DirAccess.open("user://")
	if d != null and d.file_exists(Game.SAVE_PATH.get_file()):
		d.remove(Game.SAVE_PATH.get_file())


func _ready() -> void:
	print("[P77] Lade Open World …")
	_wipe_save()
	_world = load("res://scenes/world/world.tscn").instantiate()
	add_child(_world)
	_steps = [
		_setup, _check_type, _check_catalog, _check_shell, _check_interior,
		_check_menu, _check_buy, _check_prices, _check_sets, _check_wardrobe,
		_check_map, _check_rob, _wait_perf, _check_perf, _finish,
	]
	# Mindestabstand zwischen zwei Schritten (ms) — der Test ist zeit-, nicht
	# frame-basiert, weil headless ohne VSync schneller als Echtzeit läuft.
	_wait_ms = 400


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P77] FAIL: ", msg)


func _ok(msg: String) -> void:
	print("[P77] ", msg)


func _mark(id: String) -> void:
	_done[id] = true


func _process(_delta: float) -> void:
	if _wait_frames > 0:
		_wait_frames -= 1
		return
	if Time.get_ticks_msec() < _wait_ms:
		return
	if _step >= _steps.size():
		return
	var fn := _steps[_step]
	_step += 1
	fn.call()


func _next(ms: int = 150) -> void:
	_wait_ms = Time.get_ticks_msec() + ms


func _frames(n: int) -> void:
	_wait_frames = n


## Erster Button im Laden-Menü, dessen Text mit prefix beginnt.
func _button(prefix: String) -> Button:
	for ch in _svc._list.get_children():
		var b := ch as Button
		if b != null and b.text.begins_with(prefix):
			return b
	return null


## Erwarteter Ladenpreis aus den öffentlichen System-APIs (nicht aus dem
## POIService) — prüft, dass der Laden denselben Faktor wie alle Läden nimmt.
func _expect_price(base: int) -> int:
	var f := _fs.price_factor_for(str(BerlinPOI.by_id(STORE)["district"])) * _cs.price_factor()
	var ix := get_tree().get_first_node_in_group("intox_system") as IntoxSystem
	if ix != null:
		f *= IntoxLib.price_factor(ix.social())
	return maxi(1, int(round(float(base) * f)))


# ------------------------------------------------------------
# Setup + Typ + Katalog
# ------------------------------------------------------------

func _setup() -> void:
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	_cs = get_tree().get_first_node_in_group("clothing_system") as ClothingSystem
	_svc = get_tree().get_first_node_in_group("poi_service") as POIService
	_fs = get_tree().get_first_node_in_group("faction_system") as FactionSystem
	if _player == null or _cs == null or _svc == null or _fs == null:
		_fail("Spieler/ClothingSystem/POIService/FactionSystem fehlen")
		_finish()
		return
	Game.money = 600000
	Game.clear_wanted()
	Game.tutorial_seen = {}
	Game.discovered = {}
	_player.global_position = TRACK
	_ok("Spieler + Garderobe/POI-Service/Fraktionen bereit")
	_mark("setup")
	_next()


func _check_type() -> void:
	var t := BerlinPOI.Type.KLAMOTTEN
	if BerlinPOI.Type.size() != 18:
		_fail("POI-Enum hat %d Typen (erwartet 18)" % BerlinPOI.Type.size())
		return
	if BerlinPOI.type_name(t) != "Klamottenladen":
		_fail("Typname falsch: %s" % BerlinPOI.type_name(t))
		return
	if BerlinPOI.sign_mat(t) != "poi_violet" or MatLib.get_mat("poi_violet") == MatLib.get_mat("gibt_es_nicht"):
		_fail("Schildmaterial poi_violet fehlt")
		return
	var col := BerlinPOI.color_for(t)
	for other in BerlinPOI.Type.size():
		if other != t and BerlinPOI.color_for(other).is_equal_approx(col):
			_fail("Kartenfarbe doppelt mit Typ %d" % other)
			return
	if BerlinPOI.is_travel(t) or BerlinPOI.travel_price(t) != 0:
		_fail("Klamottenladen ist als Reiseziel markiert")
		return
	if LootLib.loc_for_type(t) != "laden" or LootLib.tier_for_type(t) != 1:
		_fail("Loot-Profil falsch")
		return
	_ok("Typ KLAMOTTEN OK (Name, Schildmaterial, eigene Kartenfarbe, Loot-Profil „laden“)")
	_mark("type")
	_next()


func _check_catalog() -> void:
	var stores: Array[Dictionary] = []
	for p in BerlinPOI.CATALOG:
		if int(p["type"]) == BerlinPOI.Type.KLAMOTTEN:
			stores.append(p)
	if stores.size() < 3:
		_fail("Nur %d Klamottenläden im Katalog" % stores.size())
		return
	var ids := {}
	for p in stores:
		var id := str(p["id"])
		if ids.has(id):
			_fail("Doppelte Laden-ID: " + id)
			return
		ids[id] = true
		var pos: Vector3 = p["pos"]
		var size: Vector3 = p["size"]
		if BerlinMap.district_name(pos) != str(p["district"]):
			_fail("%s: Bezirk %s stimmt nicht (Karte: %s)" % [id, str(p["district"]), BerlinMap.district_name(pos)])
			return
		if not BerlinPOI.blocks(Vector2(pos.x, pos.z), 0.0):
			_fail("%s blockt seinen Standort nicht" % id)
			return
		for dx: float in [-1.0, 0.0, 1.0]:
			for dz: float in [-1.0, 0.0, 1.0]:
				var q := Vector2(pos.x + dx * (size.x * 0.5 + 6.0), pos.z + dz * (size.z * 0.5 + 6.0))
				if WaterLib.is_water(q):
					_fail("%s steht im Wasser" % id)
					return
				if Airfield.blocks_runway(q, 0.0):
					_fail("%s liegt in der Startbahn-Freihaltezone" % id)
					return
		for lm in BerlinMap.LANDMARKS:
			if pos.distance_to(Vector3(lm[0], 0, lm[1])) < 40.0:
				_fail("%s überlappt Landmarke %s" % [id, str(lm[4])])
				return
		for q in BerlinPOI.CATALOG:
			if str(q["id"]) != id and pos.distance_to(q["pos"]) < 25.0:
				_fail("%s zu nah an %s" % [id, str(q["id"])])
				return
	if BerlinPOI.by_id(STORE).is_empty():
		_fail("Test-Laden %s fehlt" % STORE)
		return
	if ChunkGenerator.GEN_VERSION < 7:
		_fail("GEN_VERSION %d räumt die Ladenflächen nicht frei" % ChunkGenerator.GEN_VERSION)
		return
	_ok("Katalog OK (%d Läden, Bezirke stimmen, Land, Abstände, GEN_VERSION %d)" % [
		stores.size(), ChunkGenerator.GEN_VERSION])
	_mark("catalog")
	_next()


# ------------------------------------------------------------
# Hülle + Innenraum
# ------------------------------------------------------------

func _check_shell() -> void:
	var checked := 0
	for p in BerlinPOI.CATALOG:
		if int(p["type"]) != BerlinPOI.Type.KLAMOTTEN:
			continue
		checked += 1
		var shell := POIBuilder.build_shell(p)
		var cols := 0
		var sign_text := ""
		var band := 0
		for ch in shell.get_children():
			if ch is CollisionShape3D:
				cols += 1
			if ch is Label3D:
				sign_text = (ch as Label3D).text
			if ch is MeshInstance3D and (ch as MeshInstance3D).material_override == MatLib.get_mat("poi_violet"):
				band += 1
		if cols < 5 or sign_text != str(p["name"]) or band < 1 or shell.name != "POI":
			_fail("%s: Hülle unvollständig (cols=%d sign=%s band=%d)" % [str(p["id"]), cols, sign_text, band])
			shell.free()
			return
		shell.free()
	if checked == 0:
		_fail("Keine Klamottenläden gebaut")
		return
	_ok("Hüllen OK (%d Läden: 5 Collider, Namensschild, violettes Schildband)" % checked)
	_mark("shell")
	_next()


func _check_interior() -> void:
	var checked := 0
	for p in BerlinPOI.CATALOG:
		if int(p["type"]) != BerlinPOI.Type.KLAMOTTEN:
			continue
		checked += 1
		var id := str(p["id"])
		var size: Vector3 = p["size"]
		var interior := POIBuilder.build_interior(p)
		var sp := interior.get_node_or_null("ServicePoint") as POIServicePoint
		if sp == null or sp.poi_id != id or sp.collision_layer != 32:
			_fail("%s: ServicePoint fehlt/falsch" % id)
			interior.free()
			return
		if sp.get_interact_hint().find("Klamotten") < 0:
			_fail("%s: Interaktions-Hinweis falsch (%s)" % [id, sp.get_interact_hint()])
			interior.free()
			return
		var spots: Array = interior.get_meta("life_spots", [])
		var keeper: Vector3 = interior.get_meta("keeper_spot", Vector3.ZERO)
		if spots.size() < 2 or keeper == Vector3.ZERO:
			_fail("%s: Life-Spots/Kassenplatz fehlen" % id)
			interior.free()
			return
		# Möbel müssen in der Hülle bleiben (kein Ragen durch Wand/Dach).
		var meshes := 0
		for ch in interior.get_children():
			var mi := ch as MeshInstance3D
			if mi == null:
				continue
			meshes += 1
			var bb := mi.get_aabb()
			if bb.position.x < -size.x * 0.5 + 0.15 or bb.end.x > size.x * 0.5 - 0.15 \
					or bb.position.z < -size.z * 0.5 + 0.15 or bb.end.z > size.z * 0.5 - 0.15 \
					or bb.position.y < -0.01 or bb.end.y > size.y - 0.2:
				_fail("%s: Möbel ragen aus der Hülle (%s)" % [id, str(bb)])
				interior.free()
				return
		if meshes > 12:
			_fail("%s: Mesh-Budget überschritten (%d)" % [id, meshes])
			interior.free()
			return
		# Loot-Spots: gleiche Regeln wie phase73 (Wand, Türkorridor, Tresen,
		# Überlappung) — der Laden ist auch ein Beute-Ort.
		var loot: Array = interior.get_meta("loot_spots", [])
		if loot.is_empty() or loot.size() > 8:
			_fail("%s: Loot-Spots fehlen oder zu viele (%d)" % [id, loot.size()])
			interior.free()
			return
		var boxes: Array = []
		for s in loot:
			var ct := str(s["type"])
			if not LootLib.CONTAINERS.has(ct) or ct == "corpse" or ct == "bag":
				_fail("%s: unbekannter Containertyp %s" % [id, ct])
				interior.free()
				return
			var c := LootLib.container(ct)
			var pos: Vector3 = s["pos"]
			var rot := float(s["rot"])
			var hit: Vector3 = c["hit"]
			var hx := absf(cos(rot)) * hit.x * 0.5 + absf(sin(rot)) * hit.z * 0.5
			var hz := absf(sin(rot)) * hit.x * 0.5 + absf(cos(rot)) * hit.z * 0.5
			if absf(pos.x) + hx > size.x * 0.5 - 0.25 or absf(pos.z) + hz > size.z * 0.5 - 0.25:
				_fail("%s: %s steckt in der Wand" % [id, ct])
				interior.free()
				return
			if absf(pos.x) - hx < 1.4 and pos.z - hz < -size.z * 0.5 + 2.0:
				_fail("%s: %s steht im Türkorridor" % [id, ct])
				interior.free()
				return
			var at := keeper + Vector3(0, 0, -0.9)
			if absf(pos.x - at.x) < hx + 0.9 and absf(pos.z - at.z) < hz + 0.5:
				_fail("%s: %s überdeckt den Tresen" % [id, ct])
				interior.free()
				return
			for b in boxes:
				if absf(pos.x - float(b[0])) < hx + float(b[2]) + 0.02 \
						and absf(pos.z - float(b[1])) < hz + float(b[3]) + 0.02:
					_fail("%s: %s überlappt einen anderen Container" % [id, ct])
					interior.free()
					return
			boxes.append([pos.x, pos.z, hx, hz])
		interior.free()
	if checked == 0:
		_fail("Keine Klamottenläden gebaut")
		return
	_ok("Innenräume OK (%d Läden: Tresen, Life-Spots, Möbel in der Hülle, Loot-Spots ohne Konflikt)" % checked)
	_mark("interior")
	_next()


# ------------------------------------------------------------
# Laden-Menü: Stücke, Kauf, Preise, Sets
# ------------------------------------------------------------

func _check_menu() -> void:
	_svc.open_for(STORE)
	if not Game.travel_menu_active or not _svc._menu.visible:
		_fail("Laden-Menü öffnet nicht")
		return
	if not Game.tutorial_seen.has("klamotten") or Game.tutorial_hint("klamotten"):
		_fail("Hinweis „klamotten“ erscheint nicht genau einmal")
		return
	var hint := str(Game.TUTORIAL["klamotten"])
	if hint.length() < 20 or hint.length() > 130:
		_fail("Hinweistext hat %d Zeichen" % hint.length())
		return
	var piece_buttons := 0
	for p in WardrobeLib.PIECES:
		if _button(str(p["name"])) == null:
			_fail("Kein Button für %s" % str(p["name"]))
			return
		piece_buttons += 1
	if piece_buttons != WardrobeLib.PIECES.size():
		_fail("Nur %d Stück-Buttons" % piece_buttons)
		return
	var set_buttons := 0
	for s in WardrobeLib.SETS:
		if _button("Set „%s“" % str(s["name"])) != null:
			set_buttons += 1
	if set_buttons != WardrobeLib.SETS.size():
		_fail("Nur %d Set-Buttons" % set_buttons)
		return
	if _button("Kasse knacken") == null or _button("Schließen [Esc]") == null:
		_fail("Kasse-/Schließen-Button fehlt")
		return
	_svc.close()
	if Game.travel_menu_active or _svc._menu.visible:
		_fail("Laden-Menü schließt nicht")
		return
	_ok("Menü OK (%d Stücke, %d Sets, Kasse, Hinweis einmalig)" % [piece_buttons, set_buttons])
	_mark("menu")
	_next()


func _check_buy() -> void:
	_svc.open_for(STORE)
	var price := _svc._price(160)
	var b := _button("Lederjacke")
	if b == null or b.text != "Lederjacke — € %d" % price or b.disabled:
		_fail("Kauf-Button falsch: %s" % (b.text if b != null else "fehlt"))
		return
	var before := Game.money
	b.pressed.emit()
	if not _cs.is_owned("outer_leder") or str(_cs.equipped.get("outer", "")) != "outer_leder":
		_fail("Lederjacke nicht gekauft/angezogen")
		return
	if Game.money != before - price:
		_fail("Preis falsch abgebucht (%d statt %d)" % [before - Game.money, price])
		return
	var worn := _button("Lederjacke")
	if worn == null or not worn.disabled or worn.text != "Lederjacke  ✓":
		_fail("Gekauftes Stück wird nicht als angezogen markiert")
		return
	# Besessenes Stück anziehen kostet nichts.
	var tee := _button("T-Shirt")
	if tee == null:
		_fail("T-Shirt-Button fehlt")
		return
	tee.pressed.emit()
	var hoodie := _button("Kapuzenpulli — anziehen")
	if hoodie == null:
		_fail("Besessenes Stück hat keinen Anzieh-Button")
		return
	var m2 := Game.money
	hoodie.pressed.emit()
	if str(_cs.equipped.get("top", "")) != "top_hoodie" or Game.money != m2:
		_fail("Anziehen kostet Geld oder wirkt nicht")
		return
	# Zu wenig Geld: Button gesperrt, Kauf trotz Signal ohne Wirkung.
	Game.money = 0
	_svc._rebuild()
	var kette := _button("Goldkette")
	if kette == null or not kette.disabled:
		_fail("Goldkette ist ohne Geld nicht gesperrt")
		return
	kette.pressed.emit()
	if _cs.is_owned("acc_kette") or Game.money != 0:
		_fail("Kauf ohne Geld möglich")
		return
	Game.money = 600000
	_svc._rebuild()
	_ok("Kauf OK (Lederjacke € %d, anziehen gratis, ohne Geld gesperrt)" % price)
	_mark("buy")
	_next()


func _check_prices() -> void:
	var district := str(BerlinPOI.by_id(STORE)["district"])
	var dom := _fs.dominant(district)
	if dom == "":
		_fail("Test-Bezirk %s hat keine dominante Fraktion" % district)
		return
	var old := _fs.get_rep(dom)
	var seen: Array[int] = []
	for rep: float in [-70.0, 0.0, 70.0]:
		_fs.rep[dom] = rep
		_svc._rebuild()
		var b := _button("Mantel")
		var want := _expect_price(220)
		if b == null or b.text != "Mantel — € %d" % want:
			_fail("Preis bei Ruf %d falsch: %s (erwartet € %d)" % [
				int(rep), b.text if b != null else "fehlt", want])
			_fs.rep[dom] = old
			return
		seen.append(want)
	_fs.rep[dom] = old
	_svc._rebuild()
	if seen.size() != 3 or not (seen[0] > seen[1] and seen[1] > seen[2]) or seen[1] != 220:
		_fail("Kiez-Ruf schlägt nicht auf Klamottenpreise durch: %s" % str(seen))
		return
	if not is_equal_approx(_fs.get_rep(dom), old):
		_fail("Test hat den Ruf verändert")
		return
	_ok("Preise OK (Kiez-Ruf %s: Mantel € %d / %d / %d)" % [dom, seen[0], seen[1], seen[2]])
	_mark("prices")
	_next()


func _check_sets() -> void:
	_svc._rebuild()
	var missing := _cs.missing_for_set("business")
	if missing.size() != 3:
		_fail("Business-Set: %d fehlende Stücke (erwartet 3)" % missing.size())
		return
	var total := 0
	for id in missing:
		total += _svc._price(int(WardrobeLib.piece(id)["price"]))
	var b := _button("Set „Business“ komplett")
	if b == null or b.text != "Set „Business“ komplett — € %d (fehlt: 3)" % total:
		_fail("Set-Button falsch: %s" % (b.text if b != null else "fehlt"))
		return
	var before := Game.money
	b.pressed.emit()
	if not _cs.missing_for_set("business").is_empty() or _cs.active_set() != "business":
		_fail("Set-Kauf zieht das Set nicht an")
		return
	if Game.money != before - total:
		_fail("Set-Preis falsch (%d statt %d)" % [before - Game.money, total])
		return
	var worn := _button("Set „Business“ anziehen")
	if worn == null or worn.text != "Set „Business“ anziehen  ✓" \
			or not is_equal_approx(_cs.price_factor(), WardrobeLib.BUSINESS_PRICE):
		_fail("Business-Set: Markierung/Rabatt fehlt")
		return
	# Ohne Geld ist der Set-Kauf gesperrt und wirkt auch per Signal nicht.
	Game.money = 0
	_svc._rebuild()
	var klan := _button("Set „Klan-Kiez“ komplett")
	if klan == null or not klan.disabled:
		_fail("Set-Kauf ohne Geld nicht gesperrt")
		return
	klan.pressed.emit()
	if _cs.missing_for_set("klan_kiez").is_empty() or Game.money != 0:
		_fail("Set-Kauf ohne Geld möglich")
		return
	Game.money = 600000
	_svc._rebuild()
	_ok("Sets OK (Business komplett € %d, angezogen, 5 %% Rabatt, ohne Geld gesperrt)" % total)
	_mark("sets")
	_next()


func _check_wardrobe() -> void:
	# Katalogpreis (ohne Laden-Faktor) ist der Default der API.
	var before := Game.money
	if not _cs.buy("acc_kette") or Game.money != before - 300 or not _cs.is_owned("acc_kette"):
		_fail("buy() zum Katalogpreis falsch")
		return
	if _cs.buy("acc_kette") or Game.money != before - 300:
		_fail("Doppelkauf möglich")
		return
	if _cs.buy("gibt_es_nicht") or _cs.buy("head_sturm", 999999) or _cs.is_owned("head_sturm"):
		_fail("Ungültiger Kauf / Kauf ohne Geld möglich")
		return
	if not _cs.buy("head_kapuze", 0) or not _cs.is_owned("head_kapuze"):
		_fail("Gratis-Stück lässt sich nicht nehmen")
		return
	if _cs.equip_set("klan_kiez") or _cs.active_set() == "klan_kiez":
		_fail("Unvollständiges Set lässt sich anziehen")
		return
	var data := _cs.get_save_data()
	var owned: Array = data.get("owned", [])
	var eq: Dictionary = data.get("equipped", {})
	if not owned.has("acc_kette") or not eq.has("acc"):
		_fail("Save-Daten unvollständig")
		return
	_cs.owned = {}
	_cs.equipped = {}
	_cs.load_data(data)
	if not _cs.is_owned("acc_kette") or str(_cs.equipped.get("acc", "")) != "acc_kette":
		_fail("Spielstand stellt die Garderobe nicht wieder her")
		return
	_ok("ClothingSystem-Kauf-API OK (Katalogpreis, Doppelkauf, Gratis-Stück, Sets, Save)")
	_mark("wardrobe")
	_next()


# ------------------------------------------------------------
# Karte, Raub, Takt
# ------------------------------------------------------------

func _check_map() -> void:
	var p := BerlinPOI.by_id(STORE)
	var pos: Vector3 = p["pos"]
	Game.discovered = {}
	_player.global_position = pos + Vector3(10, 1.0, 0)
	Game._discover_nearby()
	if not Game.is_discovered(STORE):
		_fail("Laden in 10 m wird nicht entdeckt")
		return
	_player.global_position = TRACK
	var map := BerlinFullMap.new()
	add_child(map)
	map.size = Vector2(700, 430)
	map.refresh()
	var scale := minf(map.size.x, map.size.y - 40.0) / (2.0 * BerlinFullMap.EXTENT)
	var center := Vector2(map.size.x * 0.5, (map.size.y - 40.0) * 0.5 + 20.0)
	map._on_mouse_moved(center + Vector2(pos.x, pos.z) * scale)
	var want := str(p["name"])
	if map._hover_name.find(want) < 0:
		_fail("Vollkarte zeigt den Laden nicht (%s)" % map._hover_name)
		map.queue_free()
		return
	map.queue_redraw()
	map.queue_free()
	_ok("Karte OK (Laden entdeckt, Hover-Name „%s“)" % want)
	_mark("map")
	_next()


func _check_rob() -> void:
	var loot := GoodsLib.loot_for(STORE)
	var goods: Dictionary = loot["goods"]
	if int(loot["cash"]) != 110 or not goods.is_empty():
		_fail("Raub-Beute falsch: %s" % str(loot))
		return
	_svc._rebuild()
	var b := _button("Kasse knacken")
	if b == null or b.text != "Kasse knacken — +€ 110 (+Wanted!)":
		_fail("Kassen-Button falsch: %s" % (b.text if b != null else "fehlt"))
		return
	Game.clear_wanted()
	var before := Game.money
	b.pressed.emit()
	if Game.money != before + 110 or Game.wanted_heat <= 0.0:
		_fail("Kassenraub wirkt nicht (Geld %d, Heat %.1f)" % [Game.money - before, Game.wanted_heat])
		return
	if Game.travel_menu_active:
		_fail("Menü bleibt nach dem Raub offen")
		return
	Game.clear_wanted()
	_ok("Raub OK (+€ 110, Wanted, Menü zu)")
	_mark("rob")
	_next()


var _perf_n: int = 0


func _wait_perf() -> void:
	_svc.open_for(STORE)
	_svc.close()
	_perf_n = _svc._list.get_child_count()
	_frames(20)


func _check_perf() -> void:
	if _svc._list.get_child_count() != _perf_n or _svc._menu.visible or Game.travel_menu_active:
		_fail("Menü baut im Leerlauf neu (%d → %d Einträge)" % [_perf_n, _svc._list.get_child_count()])
		return
	_ok("Takt OK (Menü im Leerlauf unverändert, kein Rebuild pro Frame)")
	_mark("perf")
	_next()


func _finish() -> void:
	var missing: Array[String] = []
	for id in CHECKS:
		if not _done.has(id):
			missing.append(id)
	if not missing.is_empty():
		_fail("Checks nicht abgeschlossen (Laufzeitfehler?): %s" % ", ".join(missing))
	if _failures.is_empty():
		print("[P77] PASS — alle Checks grün (Typ, Katalog, Hülle, Innenraum, Menü, Kauf, Preise, Sets, Kauf-API, Karte, Raub, Takt)")
		get_tree().quit(0)
	else:
		print("[P77] FAIL — %d Fehler" % _failures.size())
		get_tree().quit(1)
