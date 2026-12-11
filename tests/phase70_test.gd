extends Node
## ============================================================
## Phase-70-Headless-Test: Klamotten — Katalog/Aggregate (Wärme,
## Beweglichkeit, Nahkampfschutz, Auffälligkeit, Tarnung, Traglast,
## Stil-Vektor, Sets, Look-Signatur), Besitz/Wechsel/Kauf, Alt-Look-
## Migration, Visualisierung am Rig (Zonen-Shader/Aufsätze), Kältestress
## im BodySystem, Nahkampfschutz, Kleiderschrank-Menü, KiezFon-Tab,
## Persistenz.
## Start: godot --headless --path . res://tests/phase70_test.tscn
## ============================================================

var _frames: int = 0
var _world: Node = null
var _player: PlayerController = null
var _cs: ClothingSystem = null
var _body: BodySystem = null
var _props: PropertySystem = null
var _dn: DayNight = null
var _failures: Array[String] = []
var _look_changes: int = 0

const TRACK := Vector3(220, 1.0, 0)
const PROP_ID := "prop_wohnung_prenzlberg"
const KIEZ := {"top": "top_hoodie", "bottom": "bottom_jeans", "head": "head_muetze", "outer": "outer_none", "acc": "acc_rucksack"}
const BUSINESS := {"top": "top_hemd", "bottom": "bottom_anzug", "head": "head_none", "outer": "outer_mantel", "acc": "acc_none"}
const TARNUNG := {"top": "top_tshirt", "bottom": "bottom_jeans", "head": "head_kapuze", "outer": "outer_regen", "acc": "acc_none"}


func _ready() -> void:
	print("[P70] Lade Open World …")
	_world = load("res://scenes/world/world.tscn").instantiate()
	add_child(_world)


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P70] FAIL: ", msg)


func _ok(msg: String) -> void:
	print("[P70] ", msg)


func _process(_delta: float) -> void:
	_frames += 1
	match _frames:
		20: _setup()
		30: _check_catalog()
		40: _check_warmth()
		50: _check_modifiers()
		60: _check_styles()
		70: _check_sets()
		80: _check_migration()
		90: _check_defaults()
		100: _check_buy_equip()
		110: _check_sets_owned()
		120: _check_visuals()
		130: _check_attachments()
		140: _check_body_wiring()
		150: _check_cold()
		160: _check_cold_floor()
		170: _check_melee_armor()
		180: _check_wardrobe_menu()
		190: _check_menu_buy()
		200: _check_phone_tab()
		210: _check_save_roundtrip()
		220: _check_legacy_save()
		230: _check_world()
		240: _finish()


func _setup() -> void:
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	_cs = get_tree().get_first_node_in_group("clothing_system") as ClothingSystem
	_body = get_tree().get_first_node_in_group("body_system") as BodySystem
	_props = get_tree().get_first_node_in_group("property_system") as PropertySystem
	_dn = get_tree().get_first_node_in_group("day_night") as DayNight
	if _player == null or _cs == null or _body == null:
		_fail("Spieler/ClothingSystem/BodySystem fehlen")
		return
	# Deterministisch: Umgebungs-Ticks nur per force_tick().
	_cs.set_physics_process(false)
	_body.set_physics_process(false)
	if _props != null:
		_props.load_save_data({})
	_cs.look_changed.connect(_on_look_changed)
	Game.money = 200000
	Game.clear_wanted()
	Game.armor = 0.0
	_player.global_position = TRACK
	_player.velocity = Vector3.ZERO
	_player.rotation = Vector3.ZERO
	_player.health = 100.0
	_body.reset()
	_ok("Spieler + ClothingSystem bereit (Ticks für Test angehalten)")


func _on_look_changed(_signature: Array) -> void:
	_look_changes += 1


func _reset_body() -> void:
	_player.health = 100.0
	_player.velocity = Vector3.ZERO
	Game.armor = 0.0
	_body.reset()


# ------------------------------------------------------------
# Katalog + Mathe
# ------------------------------------------------------------

func _check_catalog() -> void:
	if WardrobeLib.SLOTS.size() != 5:
		_fail("Slot-Anzahl falsch (%d)" % WardrobeLib.SLOTS.size())
		return
	var seen := {}
	var keys := ["id", "slot", "name", "price", "warmth", "mobility", "armor", "conspicuous", "conceal", "style", "color"]
	for p in WardrobeLib.PIECES:
		var id := str(p["id"])
		if seen.has(id):
			_fail("Stück-ID doppelt: %s" % id)
			return
		seen[id] = true
		for k in keys:
			if not p.has(k):
				_fail("Stück %s ohne Feld %s" % [id, k])
				return
		if not WardrobeLib.SLOTS.has(str(p["slot"])) or not WardrobeLib.STYLES.has(str(p["style"])):
			_fail("Stück %s mit unbekanntem Slot/Stil" % id)
			return
	for slot in WardrobeLib.SLOTS:
		if WardrobeLib.pieces_for_slot(slot).size() < 3:
			_fail("Slot %s hat zu wenige Stücke" % slot)
			return
	if not WardrobeLib.piece("gibtsnicht").is_empty() or WardrobeLib.default_owned().size() != 7:
		_fail("Katalog-Lookups falsch (unbekannt nicht leer / Start-Besitz != 7)")
		return
	_ok("Katalog OK (%d Stücke, 5 Slots, Start-Besitz 7)" % WardrobeLib.PIECES.size())


func _check_warmth() -> void:
	if WardrobeLib.warmth(KIEZ) != 7 or WardrobeLib.warmth(BUSINESS) != 9:
		_fail("Wärme-Summe falsch (Kiez 7 / Business 9)")
		return
	if WardrobeLib.warmth_needed(SeasonLib.Season.FRUEHLING, 12.0) != 5 \
			or WardrobeLib.warmth_needed(SeasonLib.Season.SOMMER, 12.0) != 2 \
			or WardrobeLib.warmth_needed(SeasonLib.Season.HERBST, 12.0) != 6 \
			or WardrobeLib.warmth_needed(SeasonLib.Season.WINTER, 12.0) != 9 \
			or WardrobeLib.warmth_needed(SeasonLib.Season.WINTER, 23.0) != 11 \
			or WardrobeLib.warmth_needed(SeasonLib.Season.FRUEHLING, 6.0) != 7:
		_fail("Wärmebedarf falsch (5/2/6/9, nachts +2)")
		return
	var thin := {"top": "top_hoodie", "bottom": "bottom_jeans", "head": "head_none", "outer": "outer_none", "acc": "acc_none"}
	if absf(WardrobeLib.cold_stress(KIEZ, SeasonLib.Season.FRUEHLING, 12.0)) > 0.001 \
			or absf(WardrobeLib.cold_stress(thin, SeasonLib.Season.HERBST, 12.0) - 0.25) > 0.001 \
			or absf(WardrobeLib.cold_stress(thin, SeasonLib.Season.FRUEHLING, 23.0) - 0.5) > 0.001 \
			or absf(WardrobeLib.cold_stress(thin, SeasonLib.Season.WINTER, 12.0) - 1.0) > 0.001 \
			or absf(WardrobeLib.cold_stress(KIEZ, SeasonLib.Season.WINTER, 23.0) - 1.0) > 0.001:
		_fail("Kältestress falsch (0 / 0,25 / 0,5 / 1,0 / 1,0)")
		return
	_ok("Wärme OK (Kiez 7, Business 9, Bedarf 5/2/6/9 +2 nachts, Stress 0…1)")


func _check_modifiers() -> void:
	# Beweglichkeit: Produkt 1,00 × 0,98 × 1,00 × 1,00 × 0,99 = 0,9702.
	if absf(WardrobeLib.mobility(KIEZ) - 0.9702) > 0.0001:
		_fail("Beweglichkeit Kiez falsch (%.4f)" % WardrobeLib.mobility(KIEZ))
		return
	# Business: 0,99 × 0,97 × 1 × 0,95 × 1 = 0,9123.
	if absf(WardrobeLib.mobility(BUSINESS) - 0.9123) > 0.0001:
		_fail("Beweglichkeit Business falsch (%.4f)" % WardrobeLib.mobility(BUSINESS))
		return
	# Nahkampfschutz: 1 − 0,97 × 0,98 = 0,0494; gedeckelt bei 0,15.
	if absf(WardrobeLib.armor(KIEZ) - 0.0494) > 0.0001:
		_fail("Nahkampfschutz Kiez falsch (%.4f)" % WardrobeLib.armor(KIEZ))
		return
	var heavy := {"top": "top_hoodie", "bottom": "bottom_cargo", "head": "head_sturm", "outer": "outer_leder", "acc": "acc_none"}
	if absf(WardrobeLib.armor(heavy) - WardrobeLib.ARMOR_MAX) > 0.0001:
		_fail("Nahkampfschutz-Deckel 15 %% greift nicht (%.4f)" % WardrobeLib.armor(heavy))
		return
	# Auffälligkeit: 0,65 − 0,10 (Set Kiez) = 0,55; Summe > 1 -> 1,0.
	if absf(WardrobeLib.conspicuous(KIEZ) - 0.55) > 0.0001:
		_fail("Auffälligkeit Kiez falsch (%.4f)" % WardrobeLib.conspicuous(KIEZ))
		return
	var loud := {"top": "top_hoodie", "bottom": "bottom_cargo", "head": "head_sturm", "outer": "outer_leder", "acc": "acc_kette"}
	if absf(WardrobeLib.conspicuous(loud) - 1.0) > 0.0001:
		_fail("Auffälligkeit nicht auf 1,0 geklemmt (%.4f)" % WardrobeLib.conspicuous(loud))
		return
	# Tarnung: 1 − 0,90 × 0,85 = 0,235; Tarn-Set 0,335 + 0,10 = 0,435.
	if absf(WardrobeLib.conceal(KIEZ) - 0.235) > 0.0001:
		_fail("Tarnung Kiez falsch (%.4f)" % WardrobeLib.conceal(KIEZ))
		return
	if absf(WardrobeLib.conceal(TARNUNG) - 0.435) > 0.0001:
		_fail("Tarnung Tarn-Set falsch (%.4f)" % WardrobeLib.conceal(TARNUNG))
		return
	if WardrobeLib.carry_bonus(KIEZ) != 4 or WardrobeLib.price_factor(KIEZ) != 1.0 \
			or WardrobeLib.price_factor(BUSINESS) != WardrobeLib.BUSINESS_PRICE:
		_fail("Traglast/Preis-Faktor falsch")
		return
	_ok("Modifikatoren OK (Tempo 97 %, Schutz 4,9 % / max 15 %, Auffälligkeit 55 %, Tarnung 23,5 % / 43,5 %, Traglast +4)")


func _check_styles() -> void:
	var vec := WardrobeLib.style_vector(KIEZ)
	if absf(float(vec.get("links", 0.0)) - 0.75) > 0.0001 or absf(float(vec.get("zivil", 0.0)) - 0.25) > 0.0001:
		_fail("Stil-Vektor Kiez falsch: %s" % str(vec))
		return
	if WardrobeLib.dominant_style(KIEZ) != "links" or WardrobeLib.dominant_style(BUSINESS) != "business":
		_fail("Dominanter Stil falsch (Kiez links / Business business)")
		return
	var tie := {"top": "top_polo", "bottom": "bottom_cargo", "head": "head_brille", "outer": "outer_none", "acc": "acc_none"}
	var none := {"top": "top_tshirt", "bottom": "bottom_jeans", "head": "head_none", "outer": "outer_none", "acc": "acc_none"}
	if WardrobeLib.dominant_style(tie) != "zivil" or WardrobeLib.dominant_style(none) != "zivil":
		_fail("Gleichstand/„Ohne“ muss auf zivil fallen")
		return
	var sig := WardrobeLib.look_signature(KIEZ)
	if sig.size() != 5 or sig[0] != "top_hoodie" or sig[4] != "acc_rucksack":
		_fail("Look-Signatur falsch: %s" % str(sig))
		return
	_ok("Stil OK (Kiez 75 %% links, Gleichstand → zivil, Signatur in Slot-Reihenfolge)")


func _check_sets() -> void:
	if WardrobeLib.active_set(KIEZ) != "kiez" or WardrobeLib.active_set(BUSINESS) != "business" \
			or WardrobeLib.active_set(TARNUNG) != "tarnung":
		_fail("Set-Erkennung falsch")
		return
	var mixed := KIEZ.duplicate()
	mixed["bottom"] = "bottom_cargo"
	if WardrobeLib.active_set(mixed) != "":
		_fail("Misch-Look darf kein Set sein")
		return
	var bk := WardrobeLib.set_bonus(KIEZ)
	var bb := WardrobeLib.set_bonus(BUSINESS)
	var bt := WardrobeLib.set_bonus(TARNUNG)
	if absf(float(bk["conspicuous"]) + 0.10) > 0.0001 or float(bb["price"]) != WardrobeLib.BUSINESS_PRICE \
			or absf(float(bt["conceal"]) - 0.10) > 0.0001 or float(bk["conceal"]) != 0.0:
		_fail("Set-Boni falsch (Kiez −10 %% auffällig, Business −5 %% Preis, Tarnung +10 %% Tarnung)")
		return
	var sigs := {}
	for s in WardrobeLib.SETS:
		var pieces: Dictionary = s["pieces"]
		for slot in WardrobeLib.SLOTS:
			var p := WardrobeLib.piece(str(pieces[slot]))
			if p.is_empty() or str(p["slot"]) != slot:
				_fail("Set %s verweist auf falsches Stück (%s)" % [str(s["id"]), slot])
				return
		sigs[str(WardrobeLib.look_signature(pieces))] = true
	if sigs.size() != WardrobeLib.SETS.size():
		_fail("Sets sind nicht paarweise verschieden")
		return
	_ok("Sets OK (%d Sets, Boni greifen nur vollständig, Misch-Look ohne Bonus)" % WardrobeLib.SETS.size())


func _check_migration() -> void:
	var m := WardrobeLib.migrate_legacy("kiez_blau")
	var want: Color = OutfitLib.outfit_by_id("kiez_blau")["color"]
	if str(m["set"]) != "kiez" or m["tint"] != want:
		_fail("Migration kiez_blau falsch: %s" % str(m))
		return
	if str(WardrobeLib.migrate_legacy("kreuzberg_rot")["set"]) != "links_kiez" \
			or str(WardrobeLib.migrate_legacy("mitte_grau")["set"]) != "business" \
			or str(WardrobeLib.migrate_legacy("neon_gruen")["set"]) != "kiez":
		_fail("Alt-Looks landen in den falschen Sets")
		return
	var empty := WardrobeLib.migrate_legacy("")
	var setid := WardrobeLib.migrate_legacy("business")
	var junk := WardrobeLib.migrate_legacy("quatsch")
	var te: Variant = empty["tint"]
	var ts: Variant = setid["tint"]
	var tj: Variant = junk["tint"]
	if str(empty["set"]) != "kiez" or (te as Color).a > 0.01 or str(setid["set"]) != "business" \
			or (ts as Color).a > 0.01 or str(junk["set"]) != "kiez" or (tj as Color).a > 0.01:
		_fail("Migration für \"\"/Set-ID/unbekannt falsch")
		return
	_ok("Alt-Look-Migration OK (blau → kiez, rot → links_kiez, grau → business, grün → kiez)")


# ------------------------------------------------------------
# System
# ------------------------------------------------------------

func _check_defaults() -> void:
	if not _cs.is_in_group("clothing_system"):
		_fail("ClothingSystem nicht in der Gruppe")
		return
	if _cs.equipped != KIEZ or _cs.active_set() != "kiez" or Game.outfit_id != "kiez":
		_fail("Start-Look ist nicht das Kiez-Set (%s / %s)" % [_cs.active_set(), Game.outfit_id])
		return
	for id in WardrobeLib.default_owned():
		if not _cs.is_owned(id):
			_fail("Start-Besitz fehlt: %s" % id)
			return
	if _cs.warmth() != 7 or _cs.is_owned("top_hemd"):
		_fail("Start-Werte falsch (Wärme 7, Hemd nicht im Besitz)")
		return
	_ok("Startzustand OK (Set kiez, 7 Stücke im Besitz, Wärme 7)")


func _check_buy_equip() -> void:
	var before := Game.money
	if _cs.equip("top_hemd"):
		_fail("Nicht gekauftes Stück lässt sich anziehen")
		return
	if not _cs.buy("top_hemd") or not _cs.is_owned("top_hemd") or str(_cs.equipped["top"]) != "top_hemd":
		_fail("Kauf Hemd fehlgeschlagen")
		return
	if Game.money != before - 55:
		_fail("Kaufpreis falsch abgebucht (%d → %d)" % [before, Game.money])
		return
	if _cs.active_set() != "" or _look_changes < 1:
		_fail("Kauf bricht das Set nicht / look_changed kam nicht an")
		return
	var after := Game.money
	if _cs.buy("top_hemd") or Game.money != after:
		_fail("Doppelkauf möglich")
		return
	Game.money = 10
	if _cs.buy("acc_kette") or _cs.is_owned("acc_kette") or Game.money != 10:
		_fail("Kauf ohne Geld möglich")
		return
	Game.money = before
	if not _cs.equip("top_hoodie") or _cs.active_set() != "kiez":
		_fail("Rückwechsel auf das Kiez-Set fehlgeschlagen")
		return
	_ok("Kauf/Wechsel OK (Hemd € 55, kein Doppelkauf, kein Kauf ohne Geld, look_changed)")


func _check_sets_owned() -> void:
	if _cs.equip_set("business") or _cs.active_set() != "kiez":
		_fail("Unvollständiges Set lässt sich anziehen")
		return
	# Hemd ist aus dem vorigen Check schon im Besitz -> es fehlen Anzughose + Mantel.
	var missing := _cs.missing_for_set("business")
	if missing.size() != 2 or not missing.has("bottom_anzug") or not missing.has("outer_mantel"):
		_fail("Fehlende Stücke für Business falsch (%s)" % str(missing))
		return
	for id in missing:
		_cs.buy(id)
	if not _cs.equip_set("business") or _cs.active_set() != "business" or Game.outfit_id != "business":
		_fail("Business-Set nach Kauf nicht anziehbar")
		return
	if _cs.dominant_style() != "business" or _cs.price_factor() != WardrobeLib.BUSINESS_PRICE \
			or absf(_cs.mobility() - 0.9123) > 0.0001:
		_fail("Business-Werte falsch")
		return
	if _cs.equip_set("gibtsnicht"):
		_fail("Unbekanntes Set lässt sich anziehen")
		return
	_ok("Sets im System OK (unvollständig gesperrt, nach Kauf aktiv, Business: −5 %% Preis, 91 %% Tempo)")


func _rig() -> HumanoidRig:
	var bm := _player.get_body_mesh()
	return bm.get_rig() if bm != null else null


func _body_meshes(rig: HumanoidRig) -> Array[MeshInstance3D]:
	return rig.get_body_meshes()


func _mesh_report(rig: HumanoidRig) -> String:
	var lines: Array[String] = []
	for mi in rig.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var mat := m.material_override
		lines.append("%s<%s>" % [m.name, "null" if mat == null else mat.get_class()])
	return ", ".join(lines)


func _check_visuals() -> void:
	var rig := _rig()
	if rig == null:
		_fail("Player-Rig fehlt")
		return
	# Business: Hemd weiß, Anzughose dunkel, Mantel drüber.
	var want_top := WardrobeLib.color_for("top_hemd")
	var want_bottom := WardrobeLib.color_for("bottom_anzug")
	var want_outer := WardrobeLib.color_for("outer_mantel")
	var meshes := _body_meshes(rig)
	if meshes.is_empty():
		_fail("Keine Körper-Meshes am Rig")
		return
	var first := meshes[0] as MeshInstance3D
	if rig.is_glb():
		var raw: Variant = first.material_override
		if not (raw is ShaderMaterial) or (raw as ShaderMaterial).shader == null:
			_fail("Zonen-Shader fehlt am GLB-Rig (%s)" % _mesh_report(rig))
			return
		var mat := raw as ShaderMaterial
		for m in meshes:
			if (m as MeshInstance3D).material_override != mat:
				_fail("Körper-Meshes haben verschiedene Materialien (%s)" % _mesh_report(rig))
				return
		if mat.get_shader_parameter("col_top") != want_top or mat.get_shader_parameter("col_bottom") != want_bottom \
				or mat.get_shader_parameter("col_outer") != want_outer \
				or float(mat.get_shader_parameter("outer_on")) != 1.0 \
				or absf(float(mat.get_shader_parameter("coat")) - 0.38) > 0.001 \
				or absf(float(mat.get_shader_parameter("sleeve")) - 0.95) > 0.001:
			_fail("Zonen-Shader-Parameter falsch (Hemd/Anzughose/Mantel)")
			return
	else:
		var body: MeshInstance3D = rig.parts["body"]
		var leg: MeshInstance3D = rig.parts["thigh_l"]
		var head: MeshInstance3D = rig.parts["head"]
		if body.material_override == null or (body.material_override as StandardMaterial3D).albedo_color != want_outer \
				or (leg.material_override as StandardMaterial3D).albedo_color != want_bottom \
				or (head.material_override as StandardMaterial3D).albedo_color != WardrobeLib.SKIN_COLOR:
			_fail("Teil-Materialien am prozeduralen Rig falsch")
			return
	# Zurück auf Kiez: Kapuzenpulli sichtbar, keine Jacke.
	_cs.equip_set("kiez")
	var kiez_top := WardrobeLib.color_for("top_hoodie")
	var after := (_body_meshes(rig)[0] as MeshInstance3D).material_override
	if rig.is_glb():
		var km := after as ShaderMaterial
		if km == null or km.get_shader_parameter("col_top") != kiez_top \
				or float(km.get_shader_parameter("outer_on")) != 0.0:
			_fail("Zonen-Shader nach Rückwechsel falsch")
			return
	else:
		if (after as StandardMaterial3D).albedo_color != kiez_top:
			_fail("Teil-Material nach Rückwechsel falsch")
			return
	_ok("Visualisierung OK (%s: Zonen-Farben + Jacke/Mantel korrekt)" % ("GLB-Rig" if rig.is_glb() else "prozedurales Rig"))


func _check_attachments() -> void:
	var rig := _rig()
	if rig == null:
		_fail("Player-Rig fehlt")
		return
	# Kiez: Kapuze (Oberteil) + Mütze + Rucksack = 3 Aufsätze.
	_cs.equip_set("kiez")
	var found := 0
	for mi in rig.find_children("*", "MeshInstance3D", true, false):
		if (mi as MeshInstance3D).name.begins_with("Cloth_"):
			found += 1
	if rig.get_attachment_count() != 3 or _cs.get_attachment_count() != 3 or found != 3:
		_fail("Aufsätze falsch (erwartet 3, gefunden %d — %s)" % [found, _mesh_report(rig)])
		return
	# Ohne Kopfbedeckung/Accessoire und mit T-Shirt: keine Aufsätze.
	_cs.buy("top_tshirt")
	_cs.equip("head_none")
	_cs.equip("acc_none")
	if rig.get_attachment_count() != 0 or _cs.get_attachment_count() != 0:
		_fail("Aufsätze werden nicht abgeräumt")
		return
	# Maximal 3 gleichzeitig (1 Surface je Aufsatz -> iGPU-Budget).
	_cs.buy("head_sturm")
	_cs.buy("acc_kette")
	_cs.equip("top_hoodie")
	if rig.get_attachment_count() != 3 or _cs.equipped["head"] != "head_sturm" \
			or _cs.equipped["acc"] != "acc_kette":
		_fail("Aufsatz-Deckel falsch")
		return
	_cs.equip_set("kiez")
	_ok("Aufsätze OK (3 bei Kiez, 0 ohne, max. 3 gleichzeitig = +3 Surfaces am Spieler)")


func _check_body_wiring() -> void:
	_reset_body()
	_cs.force_tick()
	if absf(_body.mobility - 0.9702) > 0.0001 or absf(_body.speed_factor() - 0.9702) > 0.0001:
		_fail("Beweglichkeit kommt nicht im BodySystem an (%.4f)" % _body.mobility)
		return
	if _body.cold_factor != 1.0 or _body.aim_sway() != 0.0 or _body.cold_stress != 0.0:
		_fail("Frühling 09:00 darf keinen Kältestress erzeugen")
		return
	_ok("BodySystem-Verdrahtung OK (Tempo ×0,97, kein Stress im Frühling)")


func _winter_night() -> void:
	# 09:00 -> 23:00, dann auf Tag 24 (Winter) legen.
	_dn.set_hour(9.0)
	_dn.advance_hours(590.0)
	_dn.set_day(24)
	_cs.force_tick()


func _check_cold() -> void:
	if _dn == null:
		_fail("DayNight fehlt")
		return
	_winter_night()
	if _cs.cold_stress != 1.0 or _body.cold_stress != 1.0 or absf(_body.cold_factor - 0.5) > 0.0001 \
			or absf(_body.aim_sway() - BodyLib.COLD_SWAY) > 0.0001:
		_fail("Winternacht: Kältestress 1,0 / Regen ×0,5 / Sway +0,12 falsch (%.2f)" % _cs.cold_stress)
		return
	_player.health = 70.0
	_body.force_tick(10.0)
	if absf(_player.health - 67.0) > 0.01:
		_fail("Unterkühlung kostet falsch HP (erwartet 67, bekam %.2f)" % _player.health)
		return
	# Winter 12:00: Bedarf 9, Wärme 7 -> Stress 0,5 (Zittern, aber kein HP-Verlust).
	_dn.advance_hours(13.0)
	_cs.force_tick()
	if absf(_cs.cold_stress - 0.5) > 0.0001 or absf(_body.aim_sway() - 0.06) > 0.0001:
		_fail("Winter mittags: Stress 0,5 / Sway +0,06 falsch (%.2f)" % _cs.cold_stress)
		return
	_player.health = 59.0
	_body.force_tick(10.0)
	if absf(_player.health - 64.0) > 0.01:
		_fail("Bei Stress 0,5 muss die HP-Regen weiterlaufen (erwartet 64, bekam %.2f)" % _player.health)
		return
	# Sommer: kein Stress.
	_dn.set_day(13)
	_cs.force_tick()
	if _cs.cold_stress != 0.0 or _body.cold_factor != 1.0:
		_fail("Sommer darf keinen Kältestress erzeugen")
		return
	# Daunenjacke (Wärme 13) macht die Winternacht erträglich.
	_dn.set_day(24)
	_dn.set_hour(23.0)
	_dn.set_day(24)
	_cs.buy("outer_daunen")
	_cs.force_tick()
	if _cs.cold_stress != 0.0:
		_fail("Daunenjacke schützt nicht vor der Winternacht (%.2f)" % _cs.cold_stress)
		return
	_cs.equip_set("kiez")
	_ok("Kältestress OK (Winternacht 1,0 → −0,3 HP/s, mittags 0,5, Sommer 0, Daunenjacke schützt)")


func _check_cold_floor() -> void:
	_winter_night()
	_player.health = 61.0
	_body.force_tick(10.0)
	if absf(_player.health - BodyLib.COLD_HP_FLOOR) > 0.01:
		_fail("Unterkühlung darf nie unter 60 HP gehen (%.2f)" % _player.health)
		return
	_body.force_tick(10.0)
	if absf(_player.health - BodyLib.COLD_HP_FLOOR) > 0.01:
		_fail("Unterkühlung bleibt nicht bei 60 HP stehen (%.2f)" % _player.health)
		return
	# Umgebung zurücksetzen (Frühling 09:00).
	_dn.set_hour(9.0)
	_dn.set_day(0)
	_cs.force_tick()
	_reset_body()
	_ok("Unterkühlungs-Untergrenze OK (60 HP, nie tödlich)")


func _check_melee_armor() -> void:
	_reset_body()
	var armor := _cs.armor()   # Kiez: 4,94 %
	var pos := _player.global_position + Vector3(0, 1.2, 0)
	_player.apply_damage(20.0, pos, Vector3(0, 0, -1), "kick", false)
	var want := 100.0 - 20.0 * (1.0 - armor)
	if absf(_player.health - want) > 0.01:
		_fail("Nahkampfschutz falsch (erwartet %.2f, bekam %.2f)" % [want, _player.health])
		return
	var before := _player.health
	_player.apply_damage(20.0, pos, Vector3(0, 0, -1), "bullet", false)
	if absf(_player.health - (before - 20.0)) > 0.01:
		_fail("Klamotten dürfen Kugeln nicht dämpfen (%.2f → %.2f)" % [before, _player.health])
		return
	_reset_body()
	_ok("Nahkampfschutz OK (Tritt −%.1f %%, Kugel ungedämpft)" % (armor * 100.0))


func _find_spot(it: SafehouseInterior, kind: String) -> SafehouseSpot:
	for ch in it.get_children():
		if ch is SafehouseSpot and (ch as SafehouseSpot).kind == kind:
			return ch
	return null


func _menu_button(prefix: String) -> Button:
	for ch in _cs.menu._list.get_children():
		if ch is Button and (ch as Button).text.begins_with(prefix):
			return ch as Button
	return null


func _check_wardrobe_menu() -> void:
	if _props == null:
		_fail("PropertySystem fehlt")
		return
	_cs.equip_set("kiez")
	if not _props.buy(PROP_ID):
		_fail("Safehouse-Kauf fehlgeschlagen")
		return
	var it := _props.get_interior()
	var spot := _find_spot(it, "wardrobe") if it != null else null
	if spot == null:
		_fail("Kleiderschrank-Spot fehlt")
		return
	spot.on_interact(_player)
	if not _cs.is_menu_open() or not Game.travel_menu_active:
		_fail("Kleiderschrank-Menü öffnet nicht")
		return
	if _cs.menu._list.get_child_count() < 20:
		_fail("Kleiderschrank-Menü unvollständig (%d Einträge)" % _cs.menu._list.get_child_count())
		return
	if not _check_wardrobe_controller_help():
		_fail("Kleiderschrank setzt keinen Startfokus oder sein Prompt folgt Controller-Rebinding nicht")
		return
	var b := _menu_button("Business")
	if b == null or b.disabled:
		_fail("Set-Button Business fehlt oder ist gesperrt")
		return
	b.pressed.emit()
	if _cs.active_set() != "business" or _menu_button("Business") == null:
		_fail("Set-Button im Menü zieht das Set nicht an")
		return
	if _menu_button("Hemd") == null or not _menu_button("Hemd").text.contains("✓"):
		_fail("Menü markiert das getragene Stück nicht")
		return
	_cs.close_wardrobe()
	if _cs.is_menu_open() or Game.travel_menu_active:
		_fail("Kleiderschrank-Menü schließt nicht")
		return
	_ok("Kleiderschrank-Menü OK (öffnet, Set-Button, Häkchen, schließt)")


func _check_wardrobe_controller_help() -> bool:
	var hint := _cs.menu.get("_hint") as Label
	if hint == null:
		return false
	var focus_owner := get_viewport().gui_get_focus_owner()
	var focus_ok := focus_owner is Button and _cs.menu._list.is_ancestor_of(focus_owner)
	var baseline_text := hint.text
	var baseline_pad_label := Gamepad.joypad_binding_summary(&"ui_cancel")
	var keyboard_ok := baseline_text.contains("Esc: schließen") \
		and baseline_text.contains("Enter/Space auswählen")
	var original_events: Array[InputEvent] = []
	for event in InputMap.action_get_events(&"ui_cancel"):
		original_events.append((event as InputEvent).duplicate())
	InputMap.action_erase_events(&"ui_cancel")
	for event in original_events:
		if not (event is InputEventJoypadButton or event is InputEventJoypadMotion):
			InputMap.action_add_event(&"ui_cancel", event)
	var rebound := InputEventJoypadButton.new()
	rebound.button_index = JOY_BUTTON_X
	InputMap.action_add_event(&"ui_cancel", rebound)
	Gamepad.joypad_binding_changed.emit(&"ui_cancel")
	var follows_rebind := hint.text.contains("X schließen") \
		and hint.text.contains("A auswählen")
	InputMap.action_erase_events(&"ui_cancel")
	for event in original_events:
		InputMap.action_add_event(&"ui_cancel", event)
	Gamepad.joypad_binding_changed.emit(&"ui_cancel")
	var binding_restored := Gamepad.joypad_binding_summary(&"ui_cancel") == baseline_pad_label
	return focus_ok and keyboard_ok and follows_rebind and hint.text == baseline_text \
		and binding_restored


func _check_menu_buy() -> void:
	var it := _props.get_interior()
	var spot := _find_spot(it, "wardrobe") if it != null else null
	if spot == null:
		_fail("Kleiderschrank-Spot fehlt")
		return
	spot.on_interact(_player)
	var before := Game.money
	var b := _menu_button("Polo-Shirt")
	if b == null or not b.text.contains("€ 35"):
		_fail("Kauf-Button Polo-Shirt fehlt")
		return
	b.pressed.emit()
	if str(_cs.equipped["top"]) != "top_polo" or Game.money != before - 35 or not _cs.is_owned("top_polo"):
		_fail("Kauf über das Menü fehlgeschlagen")
		return
	_cs.close_wardrobe()
	_cs.equip_set("kiez")
	_ok("Kauf im Menü OK (Polo-Shirt € 35, sofort angezogen)")


func _check_phone_tab() -> void:
	var phone := get_tree().get_first_node_in_group("kiez_phone") as KiezPhone
	if phone == null:
		_fail("KiezFon fehlt")
		return
	phone.call("_set_tab", 3)
	var texts: Array[String] = []
	for ch in phone._list.get_children():
		if ch is Label:
			texts.append((ch as Label).text)
	var joined := "\n".join(texts)
	if not joined.contains("Look: Kiez") or not joined.contains("Kapuzenpulli") \
			or not joined.contains("Wärme 7") or not joined.contains("Kältestress"):
		_fail("KiezFon-Tab zeigt den Look nicht (%s)" % joined.left(160).replace("\n", " / ").replace("<", "["))
		return
	phone.call("_set_tab", 0)
	_ok("KiezFon-Tab OK (Look, Stücke, Werte, Kältestress)")


func _check_save_roundtrip() -> void:
	_cs.equip_set("kiez")
	_cs.buy("head_sturm")        # ggf. schon aus dem Aufsatz-Test im Besitz
	_cs.equip("head_sturm")      # Kiez-Set brechen -> gemischter Look
	var d := Game.get_phase70_save_data()
	var block: Dictionary = d.get("clothing", {})
	if block.is_empty() or not (block.get("equipped", {}) is Dictionary):
		_fail("phase70-Save-Block fehlt")
		return
	_cs.equip_set("business")
	Game.apply_phase70_save_data(d)
	if str(_cs.equipped["head"]) != "head_sturm" or str(_cs.equipped["top"]) != "top_hoodie" \
			or _cs.active_set() != "":
		_fail("phase70-Load-Roundtrip fehlgeschlagen (%s)" % str(_cs.equipped))
		return
	# Alter Spielstand ohne phase70-Block: nichts überschreiben.
	Game.apply_phase70_save_data({})
	if str(_cs.equipped["head"]) != "head_sturm":
		_fail("Leerer phase70-Block überschreibt den Zustand")
		return
	_cs.equip_set("kiez")
	_ok("Persistenz OK (phase70-Roundtrip, alter Spielstand bleibt unberührt)")


func _check_legacy_save() -> void:
	Game.set_outfit("kreuzberg_rot")
	var red: Color = OutfitLib.outfit_by_id("kreuzberg_rot")["color"]
	if Game.outfit_id != "links_kiez" or _cs.get_top_color() != red \
			or str(_cs.equipped["bottom"]) != "bottom_jogging" or not _cs.is_owned("bottom_jogging"):
		_fail("Alt-Look kreuzberg_rot wird nicht zu links_kiez + rot (%s)" % Game.outfit_id)
		return
	var p27 := Game.get_phase27_save_data()
	if str(p27.get("outfit", "")) != "links_kiez":
		_fail("phase27-Key hält nicht die aktive Set-ID")
		return
	Game.apply_phase27_save_data({"outfit": "mitte_grau"})
	var grey: Color = OutfitLib.outfit_by_id("mitte_grau")["color"]
	if Game.outfit_id != "business" or _cs.get_top_color() != grey:
		_fail("phase27-Load (mitte_grau) wird nicht zu business + grau")
		return
	Game.set_outfit("")
	if Game.outfit_id != "kiez" or _cs.get_top_color() != WardrobeLib.color_for("top_hoodie"):
		_fail("\"\" stellt den Start-Look nicht wieder her")
		return
	_ok("Alt-Spielstand OK (kreuzberg_rot → links_kiez, mitte_grau → business, \"\" → kiez)")


func _check_world() -> void:
	Game.save_game()
	var f := FileAccess.open(Game.SAVE_PATH, FileAccess.READ)
	if f == null:
		_fail("Save-Datei nicht lesbar")
		return
	var spb := StreamPeerBuffer.new()
	spb.data_array = f.get_buffer(f.get_length())
	f.close()
	var save: Dictionary = spb.get_var()
	if not save.has("phase70") or int(save.get("version", 0)) != Game.SAVE_VERSION:
		_fail("phase70 fehlt im Gesamt-Save oder SAVE_VERSION geändert")
		return
	var block: Dictionary = save["phase70"]
	var clothing: Dictionary = block.get("clothing", {})
	var eq: Dictionary = clothing.get("equipped", {})
	if eq.size() != 5:
		_fail("Gesamt-Save enthält keine 5 Slots")
		return
	_ok("Welt-Integration OK (Gruppe clothing_system, Save-Key phase70, SAVE_VERSION %d)" % Game.SAVE_VERSION)


func _finish() -> void:
	if _failures.is_empty():
		print("[P70] PASS — alle Checks grün (Katalog, Werte, Sets, Look, Visualisierung, Kälte, Menü, KiezFon, Save)")
		get_tree().quit(0)
	else:
		print("[P70] FAIL — %d Fehler" % _failures.size())
		get_tree().quit(1)
