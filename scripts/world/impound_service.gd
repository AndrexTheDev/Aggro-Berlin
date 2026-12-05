class_name ImpoundService
extends Node3D
## ============================================================
## ImpoundService — Verwahrstelle (Phase 28)
## ------------------------------------------------------------
## GTA V/Online (PC Gamer/GTA Wiki [1][2][3]): Bei Busted wird das
## gefahrene Auto zur Verwahrstelle gebracht. Auslösen = €250 am
## Schalter (kein Wanted), selbst klauen (ins Auto steigen) = 2★.
## Berlin: Hof neben der Wache Mitte, 1 Wagen gleichzeitig.
## ------------------------------------------------------------
## PERFORMANCE: 1 Node + 1 Schalter-Spot + 1 Hof-Marker NUR solange
## ein Wagen eingezogen ist. Kein Prozess-Tick (Interaktion bei E).
## ============================================================

var _car: SandboxVehicle = null
var _spot: ImpoundSpot = null
var _marker: MeshInstance3D = null
var _canvas: CanvasLayer = null
var _label: Label = null


func _ready() -> void:
	add_to_group("impound_service")
	_build_hud()


func _build_hud() -> void:
	_canvas = CanvasLayer.new()
	_canvas.layer = 12
	add_child(_canvas)
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 16)
	_label.position = Vector2(20, 630)
	_label.visible = false
	_canvas.add_child(_label)


## Wagen einziehen (von ArrestService._busted): zum Hof, einfrieren.
func impound(car: SandboxVehicle) -> void:
	if car == null or not is_instance_valid(car):
		return
	# Alten Wagen still freigeben (GTA: neuer ersetzt alten).
	if _car != null and is_instance_valid(_car) and _car != car:
		_car.freeze = false
		_car.is_impounded = false
	_car = car
	_car.global_position = ImpoundLib.lot_slot(0)
	_car.linear_velocity = Vector3.ZERO
	_car.angular_velocity = Vector3.ZERO
	_car.freeze = true
	_car.is_impounded = true
	_ensure_lot()
	_label.visible = true
	_label.text = "🅿️ Wagen in der Verwahrstelle (Wache Mitte) — €%d auslösen oder klauen (2★)" % ImpoundLib.FEE
	Game.show_hint("Dein Wagen wurde eingezogen! Verwahrstelle an der Wache Mitte — €%d oder klauen (2★)" % ImpoundLib.FEE, 4.5)


func _ensure_lot() -> void:
	if _spot == null or not is_instance_valid(_spot):
		_spot = ImpoundSpot.new()
		add_child(_spot)
		_spot.global_position = ImpoundLib.counter_pos()
	if _marker == null or not is_instance_valid(_marker):
		_marker = MeshInstance3D.new()
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		WorldStreamer._append_box(st, Transform3D(Basis(), Vector3(0, 0.05, 0)), Vector3(10.0, 0.04, 8.0))
		_marker.mesh = st.commit()
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.9, 0.75, 0.1, 0.35)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_marker.material_override = m
		_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_marker)
		_marker.global_position = ImpoundLib.LOT_POS + Vector3(0, 0.02, 0)


## Am Schalter zahlen (€250) → Wagen frei, kein Wanted.
func pay_release() -> void:
	if _car == null or not is_instance_valid(_car):
		Game.show_hint("Verwahrstelle: kein Wagen eingezogen", 1.8)
		return
	if not Game.spend_money(ImpoundLib.release_cost()):
		Game.show_hint("Verwahrstelle: €%d nötig — oder klauen (2★)" % ImpoundLib.FEE, 2.2)
		return
	_release()
	Game.show_hint("Wagen ausgelöst — €%d, freie Fahrt" % ImpoundLib.FEE, 2.5)


## Selbst klauen (ins Auto steigen): 2★ + Wagen frei (GTA-Regel).
func steal(car: SandboxVehicle) -> void:
	if car == null or car != _car:
		return
	Game.add_crime(ImpoundLib.steal_heat())
	_release()
	Game.show_hint("Wagen zurückgestohlen — 2★ Fahndung!Fahr schnell", 3.0)


func _release() -> void:
	if _car != null and is_instance_valid(_car):
		_car.freeze = false
		_car.is_impounded = false
		_car.global_position = ImpoundLib.LOT_POS + Vector3(0, 0.8, -7.0)
		_car.linear_velocity = Vector3.ZERO
		_car.angular_velocity = Vector3.ZERO
	_car = null
	if _spot != null and is_instance_valid(_spot):
		_spot.queue_free()
	_spot = null
	if _marker != null and is_instance_valid(_marker):
		_marker.queue_free()
	_marker = null
	_label.visible = false


func has_car() -> bool:
	return _car != null and is_instance_valid(_car)


func get_car() -> SandboxVehicle:
	return _car


func get_save_data() -> Dictionary:
	if not has_car():
		return {"active": false}
	return {"active": true, "id": _car.vehicle_id, "upgrades": _car.get_upgrade_data()}


func load_save_data(d: Dictionary) -> void:
	if not bool(d.get("active", false)):
		return
	var car := SandboxVehicle.new()
	car.vehicle_id = str(d.get("id", "personal"))
	var host := get_tree().current_scene
	if host == null:
		host = get_parent()
	if host == null:
		return
	host.add_child(car)
	car.apply_upgrade_data(d.get("upgrades", {}))
	impound(car)
