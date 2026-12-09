class_name DualWield
extends Node
## ============================================================
## DualWield — zweite einhändige Schusswaffe in der linken Hand (Phase 82)
## ------------------------------------------------------------
## Kind des WeaponSystem. Hält die linke Waffe (Daten, FP-/TP-Visual,
## Mündung) und die Regeln, welche Waffen beidhändig geführt werden
## können. Das WeaponSystem feuert über `weapon`/`muzzle` und fragt
## `is_active()` ab.
## PERFORMANCE: 2 Waffen-Visuals (wie die rechte Hand), kein Update.
## ============================================================

const FP_YAW := -0.06

var weapon: WeaponResource = null
var muzzle: Marker3D = null
var _ws: WeaponSystem = null
var _fp: Node3D = null
var _tp: Node3D = null
var _hand_marker: Marker3D = null


func setup(ws: WeaponSystem) -> void:
	_ws = ws


## Nur einhändige, intakte Schusswaffen lassen sich beidhändig führen.
static func can_dual(w: WeaponResource) -> bool:
	if w == null or w.is_manipulator or w.is_broken():
		return false
	var t := SkinUtil.weapon_type_for(w)
	return t == "pistol" or t == "smg"


func is_active() -> bool:
	return weapon != null


## Beidhändigkeit umschalten. Liefert true, wenn danach zwei Waffen geführt werden.
func toggle() -> bool:
	if weapon != null:
		clear()
		Game.show_hint("Beidhändig abgelegt — wieder einhändig", 1.4)
		return false
	if not can_dual(_ws.weapon):
		Game.show_hint("Nur einhändige Schusswaffen (Pistole, MP) lassen sich beidhändig führen", 1.8)
		return false
	var w := _pick_left()
	if w == null:
		Game.show_hint("Keine zweite einhändige Waffe im Locker", 1.6)
		return false
	_apply(w)
	Game.show_hint("Beidhändig: %s + %s — [J] wieder ablegen" % [_ws.weapon.display_name, w.display_name], 2.2)
	return true


## Zweite Waffe direkt setzen (Speicherstand). false = nicht möglich.
func set_weapon(w: WeaponResource) -> bool:
	if w == null:
		clear()
		return true
	if not can_dual(_ws.weapon) or not can_dual(w):
		return false
	_apply(w)
	return true


func clear() -> void:
	_apply(null)


## Zweite Waffe: die zuletzt gespeicherte andere einhändige Waffe aus dem
## Locker — sonst ein Zwilling der rechten Waffe (zwei gleiche Pistolen).
func _pick_left() -> WeaponResource:
	for i in range(Game.weapon_locker.size() - 1, -1, -1):
		var d: Dictionary = Game.weapon_locker[i]
		if str(d.get("name", "")) == _ws.weapon.display_name:
			continue
		var w := Game.deserialize_weapon(d)
		if can_dual(w):
			return w
	var twin := Game.deserialize_weapon(Game.serialize_weapon(_ws.weapon))
	twin.current_ammo = twin.get_magazine_size()
	twin.durability = twin.base_durability
	return twin


func _apply(w: WeaponResource) -> void:
	weapon = w
	_clear_visual()
	if w != null:
		_build_visual()
	sync_view(_ws._player.is_first_person())
	_ws.weapon_changed.emit(_ws.weapon)   # HUD (Munition links/rechts) aktualisieren


func _clear_visual() -> void:
	if _fp != null:
		_fp.queue_free()
	if _tp != null:
		_tp.queue_free()
	_fp = null
	_tp = null
	muzzle = null


func _build_visual() -> void:
	_fp = _ws._weapon_visual(weapon)
	_ws._camera.add_child(_fp)
	_fp.position = base_pos()
	_fp.rotation.y = FP_YAW
	muzzle = _fp.get_node_or_null("Muzzle") as Marker3D
	var rig := _ws._body_mesh.get_rig()
	if _hand_marker == null and rig.bones.has("forearm_l"):
		_hand_marker = Marker3D.new()
		_hand_marker.position = Vector3(0, -0.28, 0)
		rig.bones["forearm_l"].add_child(_hand_marker)
	if _hand_marker != null:
		_tp = _ws._weapon_visual(weapon)
		_tp.rotation_degrees = Vector3(-90, 0, 0)
		_hand_marker.add_child(_tp)


func base_pos() -> Vector3:
	var p := _ws._fp_base_pos
	return Vector3(-p.x, p.y, p.z)


## Sichtbarkeit an den Kamera-Modus anpassen (vom WeaponSystem gerufen).
func sync_view(first: bool) -> void:
	if _fp != null:
		_fp.visible = first
	if _tp != null:
		_tp.visible = not first


## Rückstoß-Feder der FP-Waffe (vom WeaponSystem pro Tick gerufen).
func kick(k: float) -> void:
	if _fp != null and _ws._player.is_first_person():
		_fp.position = base_pos() + Vector3(0, k * 0.02, k * 0.06)
		_fp.rotation.x = k * 0.05


## Speicherstand: leere Waffe in der linken Hand (oder die serialisierte Waffe).
func get_save_data() -> Dictionary:
	if weapon == null:
		return {}
	return {"left": Game.serialize_weapon(weapon)}


func apply_save_data(d: Dictionary) -> void:
	if d.is_empty() or not d.has("left"):
		clear()
		return
	if not can_dual(_ws.weapon):
		return
	var w := Game.deserialize_weapon(d["left"])
	if can_dual(w):
		_apply(w)
