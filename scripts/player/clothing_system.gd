class_name ClothingSystem
extends Node
## ============================================================
## ClothingSystem — Klamotten des Spielers (Phase 70)
## ------------------------------------------------------------
## Besitz + angelegte Stücke (5 Slots), Aggregat-Werte, Look-
## Signatur, Visualisierung am Rig und Umgebungs-Tick (1 Hz):
## Jahreszeit/Uhrzeit -> Kältestress -> BodySystem (Regen, Zittern,
## Unterkühlung), Beweglichkeit -> BodySystem.mobility.
## PERFORMANCE: 1 Node + 1 Menü (nur bei Öffnung/Klick neu gebaut),
## Materialien/Meshes geteilt, keine Per-Frame-Arbeit.
## ============================================================

signal look_changed(signature: Array)

const TICK := 1.0
const SHADER_PATH := "res://scripts/player/clothing.gdshader"

## Aufsätze: Rig-lokale Position (Modellraum des Spielers, +Z = vorn,
## Füße auf y = 0), Größe und Knochen, an dem sie kleben.
const ATTACH := {
	"hood": {"bone": "body", "size": Vector3(0.26, 0.14, 0.10), "pos": Vector3(0, 1.50, -0.12)},
	"cap": {"bone": "head", "size": Vector3(0.25, 0.10, 0.27), "pos": Vector3(0, 1.85, 0.01)},
	"glasses": {"bone": "head", "size": Vector3(0.20, 0.05, 0.04), "pos": Vector3(0, 1.75, 0.125)},
	"hood_up": {"bone": "head", "size": Vector3(0.28, 0.33, 0.28), "pos": Vector3(0, 1.74, -0.02)},
	"mask": {"bone": "head", "size": Vector3(0.26, 0.31, 0.27), "pos": Vector3(0, 1.73, 0.0)},
	"backpack": {"bone": "body", "size": Vector3(0.30, 0.40, 0.16), "pos": Vector3(0, 1.25, -0.20)},
	"chain": {"bone": "body", "size": Vector3(0.17, 0.03, 0.02), "pos": Vector3(0, 1.42, 0.13)},
	"pouch": {"bone": "body", "size": Vector3(0.22, 0.10, 0.07), "pos": Vector3(0, 1.03, 0.14)},
}
## Aufsätze, die die Farbe des Oberteils tragen (Kapuze).
const TOP_COLORED: Array[String] = ["hood", "hood_up"]

var owned: Dictionary = {}        # piece_id -> true
var equipped: Dictionary = {}     # slot -> piece_id
## Alt-Look-Farbton auf dem Oberteil (transparent = keiner).
var tint: Color = Color(0, 0, 0, 0)
var cold_stress: float = 0.0
var menu: WardrobeMenu = null

var _acc: float = 0.0
var _player: PlayerController = null
var _body: BodySystem = null
var _shader: Shader = null
var _zone_mat: ShaderMaterial = null
var _boxes: Dictionary = {}


func _ready() -> void:
	add_to_group("clothing_system")
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	if _player != null:
		_body = _player.get_body_system()
	owned = {}
	for id in WardrobeLib.default_owned():
		owned[id] = true
	equipped = WardrobeLib.default_equipped()
	menu = WardrobeMenu.new()
	menu.name = "WardrobeMenu"
	add_child(menu)
	force_tick()
	apply_visuals()
	Game.outfit_id = active_set()


func _physics_process(delta: float) -> void:
	_acc += delta
	if _acc < TICK:
		return
	_acc = 0.0
	force_tick()


# ------------------------------------------------------------
# Besitz + Wechsel
# ------------------------------------------------------------

func is_owned(piece_id: String) -> bool:
	return owned.has(piece_id)


## Stücke, die für ein Set noch fehlen.
func missing_for_set(set_id: String) -> Array[String]:
	var out: Array[String] = []
	var s := WardrobeLib.set_by_id(set_id)
	if s.is_empty():
		return out
	var pieces: Dictionary = s["pieces"]
	for slot in WardrobeLib.SLOTS:
		var id := str(pieces[slot])
		if not owned.has(id) and not WardrobeLib.is_none(id):
			out.append(id)
	return out


func buy(piece_id: String, price: int = -1) -> bool:
	var p := WardrobeLib.piece(piece_id)
	if p.is_empty() or owned.has(piece_id):
		return false
	# price < 0 = Katalogpreis; ein Aufrufer (Klamottenladen, Phase 77) kann
	# den Endpreis mit Kiez-Ruf-/Business-Faktor übergeben.
	var cost := int(p["price"]) if price < 0 else price
	if not Game.spend_money(cost):
		Game.show_hint("Zu wenig Geld für %s (€ %d)" % [str(p["name"]), cost], 1.8)
		return false
	owned[piece_id] = true
	return equip(piece_id)


func equip(piece_id: String) -> bool:
	var p := WardrobeLib.piece(piece_id)
	if p.is_empty() or not owned.has(piece_id):
		return false
	var slot := str(p["slot"])
	if str(equipped.get(slot, "")) != piece_id:
		tint = Color(0, 0, 0, 0)   # Alt-Farbton gilt nur für das migrierte Oberteil
	equipped[slot] = piece_id
	_apply()
	return true


func equip_set(set_id: String) -> bool:
	var s := WardrobeLib.set_by_id(set_id)
	if s.is_empty():
		return false
	var missing := missing_for_set(set_id)
	if not missing.is_empty():
		var names: Array[String] = []
		for id in missing:
			names.append(WardrobeLib.piece_name(id))
		Game.show_hint("Set unvollständig — es fehlt: %s" % ", ".join(names), 2.2)
		return false
	var pieces: Dictionary = s["pieces"]
	for slot in WardrobeLib.SLOTS:
		equipped[slot] = str(pieces[slot])
	tint = Color(0, 0, 0, 0)
	_apply()
	return true


## Alt-Look (Phase 27) oder Set-ID übernehmen; fehlende Stücke gelten als vorhanden.
func apply_legacy(outfit_id: String) -> void:
	var m := WardrobeLib.migrate_legacy(outfit_id)
	var s := WardrobeLib.set_by_id(str(m["set"]))
	var pieces: Dictionary = s["pieces"]
	for slot in WardrobeLib.SLOTS:
		var id := str(pieces[slot])
		owned[id] = true
		equipped[slot] = id
	var t: Variant = m["tint"]
	tint = t if t is Color else Color(0, 0, 0, 0)
	_apply()


func _apply() -> void:
	apply_visuals()
	force_tick()
	Game.outfit_id = active_set()
	look_changed.emit(look_signature())


# ------------------------------------------------------------
# Werte
# ------------------------------------------------------------

func warmth() -> int:
	return WardrobeLib.warmth(equipped)


func mobility() -> float:
	return WardrobeLib.mobility(equipped)


func armor() -> float:
	return WardrobeLib.armor(equipped)


func conspicuous() -> float:
	return WardrobeLib.conspicuous(equipped)


func conceal() -> float:
	return WardrobeLib.conceal(equipped)


func carry_bonus() -> int:
	return WardrobeLib.carry_bonus(equipped)


func dominant_style() -> String:
	return WardrobeLib.dominant_style(equipped)


func active_set() -> String:
	return WardrobeLib.active_set(equipped)


func price_factor() -> float:
	return WardrobeLib.price_factor(equipped)


func look_signature() -> Array[String]:
	return WardrobeLib.look_signature(equipped)


## Effektive Farbe des Oberteils (inkl. Alt-Farbton).
func get_top_color() -> Color:
	return _slot_color("top")


## „Kapuzenpulli · Jeans · Mütze · Ohne Jacke · Rucksack"
func describe() -> String:
	var names: Array[String] = []
	for slot in WardrobeLib.SLOTS:
		names.append(WardrobeLib.piece_name(str(equipped.get(slot, ""))))
	return " · ".join(names)


## Werte-Zeile für Menü und KiezFon.
func status_line() -> String:
	return "Wärme %d (Bedarf %d) · Beweglichkeit %d %% · Nahkampfschutz %d %% · Auffälligkeit %d %% · Tarnung %d %% · Traglast +%d" % [
		warmth(), _env_need(), int(round(mobility() * 100.0)), int(round(armor() * 100.0)),
		int(round(conspicuous() * 100.0)), int(round(conceal() * 100.0)), carry_bonus(),
	]


func _env_need() -> int:
	var env := _env()
	return WardrobeLib.warmth_needed(int(env[0]), float(env[1]))


## [Jahreszeit, Uhrzeit] aus dem DayNight-Zyklus (Frühling 12:00 ohne Welt).
func _env() -> Array:
	var season: int = SeasonLib.Season.FRUEHLING
	var hour := 12.0
	var dn := get_tree().get_first_node_in_group("day_night") as DayNight
	if dn != null:
		season = SeasonLib.season_for_day(dn.get_day())
		hour = dn.get_hour()
	return [season, hour]


## Umgebungs-Tick: Kältestress + Beweglichkeit in das BodySystem schreiben.
func force_tick() -> void:
	var env := _env()
	cold_stress = WardrobeLib.cold_stress(equipped, int(env[0]), float(env[1]))
	if _body != null and is_instance_valid(_body):
		_body.cold_stress = cold_stress
		_body.cold_factor = 1.0 - BodyLib.COLD_REGEN * cold_stress
		_body.mobility = mobility()


# ------------------------------------------------------------
# Visualisierung
# ------------------------------------------------------------

func _slot_color(slot: String) -> Color:
	var id := str(equipped.get(slot, ""))
	return WardrobeLib.color_for(id, tint if slot == "top" else Color(0, 0, 0, 0))


func apply_visuals() -> void:
	if _player == null or not is_instance_valid(_player):
		return
	var bm := _player.get_body_mesh()
	if bm == null:
		return
	var rig := bm.get_rig()
	if rig == null:
		return
	var top := _slot_color("top")
	var outer := _slot_color("outer")
	var bottom := _slot_color("bottom")
	if rig.is_glb():
		rig.apply_clothing({"body": _zone_material(top, outer, bottom)})
	else:
		rig.apply_clothing(_part_materials(top, outer, bottom))
	rig.clear_attachments()
	for slot in ["top", "head", "acc"]:
		var p := WardrobeLib.piece(str(equipped.get(slot, "")))
		if not p.is_empty():
			_attach(rig, str(p.get("mesh", "")), top)
	bm.set_first_person(_player.is_first_person())


## Zonen-Shader für das GLB-Rig (1 Surface, Farben nach Bind-Pose-Höhe).
func _zone_material(top: Color, outer: Color, bottom: Color) -> ShaderMaterial:
	if _shader == null:
		_shader = load(SHADER_PATH) as Shader
	if _zone_mat == null:
		_zone_mat = ShaderMaterial.new()
		_zone_mat.shader = _shader
	var top_p := WardrobeLib.piece(str(equipped.get("top", "")))
	var outer_p := WardrobeLib.piece(str(equipped.get("outer", "")))
	_zone_mat.set_shader_parameter("col_top", top)
	_zone_mat.set_shader_parameter("col_bottom", bottom)
	_zone_mat.set_shader_parameter("col_skin", WardrobeLib.SKIN_COLOR)
	_zone_mat.set_shader_parameter("col_outer", outer if outer.a > 0.5 else top)
	_zone_mat.set_shader_parameter("outer_on", 1.0 if outer.a > 0.5 else 0.0)
	_zone_mat.set_shader_parameter("sleeve", float(top_p.get("sleeve", 0.95)))
	_zone_mat.set_shader_parameter("coat", float(outer_p.get("coat", 0.0)))
	return _zone_mat


## Teil-Materialien für das prozedurale Rig (Fallback ohne GLB-Modell).
func _part_materials(top: Color, outer: Color, bottom: Color) -> Dictionary:
	var torso := outer if outer.a > 0.5 else top
	var sleeve := float(WardrobeLib.piece(str(equipped.get("top", ""))).get("sleeve", 0.95))
	var arm := WardrobeLib.material_for_color(torso, "part_arm#%s" % torso.to_html())
	var skin := WardrobeLib.material_for_color(WardrobeLib.SKIN_COLOR, "part_skin")
	var legs := WardrobeLib.material_for_color(bottom, "part_legs#%s" % bottom.to_html())
	return {
		"body": arm, "arm_l": arm, "arm_r": arm, "head": skin,
		"forearm_l": arm if sleeve > 0.6 else skin,
		"forearm_r": arm if sleeve > 0.6 else skin,
		"thigh_l": legs, "thigh_r": legs, "shin_l": legs, "shin_r": legs,
	}


func _attach(rig: HumanoidRig, tag: String, top: Color) -> void:
	if tag == "" or not ATTACH.has(tag):
		return
	var spec: Dictionary = ATTACH[tag]
	var size: Vector3 = spec["size"]
	var key := "%.2f_%.2f_%.2f" % [size.x, size.y, size.z]
	var mesh: BoxMesh = _boxes.get(key, null)
	if mesh == null:
		mesh = BoxMesh.new()
		mesh.size = size
		_boxes[key] = mesh
	var color := top if TOP_COLORED.has(tag) else _slot_color_for_tag(tag)
	var mat := WardrobeLib.material_for_color(color, "attach_%s#%s" % [tag, color.to_html()])
	var pos: Vector3 = spec["pos"]
	rig.add_attachment(tag, str(spec["bone"]), mesh, mat, Transform3D(Basis.IDENTITY, pos))


func _slot_color_for_tag(tag: String) -> Color:
	for slot in ["head", "acc"]:
		var p := WardrobeLib.piece(str(equipped.get(slot, "")))
		if not p.is_empty() and str(p.get("mesh", "")) == tag:
			return _slot_color(slot)
	return WardrobeLib.SKIN_COLOR


func get_attachment_count() -> int:
	if _player == null or not is_instance_valid(_player):
		return 0
	var bm := _player.get_body_mesh()
	if bm == null or bm.get_rig() == null:
		return 0
	return bm.get_rig().get_attachment_count()


# ------------------------------------------------------------
# Menü + Persistenz
# ------------------------------------------------------------

func open_wardrobe() -> void:
	if menu != null:
		menu.open()


func close_wardrobe() -> void:
	if menu != null:
		menu.close()


func is_menu_open() -> bool:
	return menu != null and menu.is_open()


func get_save_data() -> Dictionary:
	var ids: Array[String] = []
	for id in owned.keys():
		ids.append(str(id))
	return {"owned": ids, "equipped": equipped.duplicate(), "tint": tint}


## Leerer Block (alter Spielstand) -> nichts überschreiben.
func load_data(d: Dictionary) -> void:
	if d.is_empty():
		return
	var raw: Variant = d.get("owned", [])
	if raw is Array:
		for e in raw:
			var id := str(e)
			if not WardrobeLib.piece(id).is_empty():
				owned[id] = true
	var eq: Variant = d.get("equipped", {})
	if eq is Dictionary:
		equipped = WardrobeLib.normalize(eq)
	for slot in WardrobeLib.SLOTS:
		owned[str(equipped[slot])] = true
	var t: Variant = d.get("tint", Color(0, 0, 0, 0))
	tint = t if t is Color else Color(0, 0, 0, 0)
	_apply()
