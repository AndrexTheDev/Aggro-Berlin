class_name GrenadeSystem
extends Node
## ============================================================
## GrenadeSystem — Halten = Bogen-Vorschau, Loslassen = Wurf
## ------------------------------------------------------------
## UX-Regel aus der Recherche: eigene Taste, Halten zeigt die Flugbahn,
## Loslassen wirft, Ziel-Taste bricht ab, in Fahrzeugen/Menüs/Wasser
## ist der Wurf gesperrt. Vorschau und Wurf teilen GrenadeLib.
## ------------------------------------------------------------
## PERFORMANCE: Vorschau = EIN MeshInstance3D mit ImmediateMesh
## (24 Punkte), nur sichtbar während des Haltens. Maximal 4 Granaten
## gleichzeitig, älteste wird verworfen (kein unbegrenzter Pool).
## ============================================================

signal grenade_thrown(remaining: int)
signal throw_cancelled

const MAX_LIVE := 4
const COOLDOWN := 0.8
const THROW_ORIGIN_UP := 1.45
const THROW_ORIGIN_FWD := 0.45

var count: int = 3
var _player: PlayerController = null
var _camera: Camera3D = null
var _holding: bool = false
var _cooldown: float = 0.0
var _live: Array[Grenade] = []
var _preview_mi: MeshInstance3D = null
var _preview_mesh: ImmediateMesh = null
var _last_landing: Vector3 = Vector3.ZERO
var _cancel_reason: String = ""


func setup(player: PlayerController, camera: Camera3D) -> void:
	_player = player
	_camera = camera
	_preview_mesh = ImmediateMesh.new()
	_preview_mi = MeshInstance3D.new()
	_preview_mi.mesh = _preview_mesh
	_preview_mi.material_override = MatLib.get_mat("poi_yellow")
	_preview_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_preview_mi.visible = false
	# In die Welt, nicht an den Spieler: die Bahn soll nicht mitwackeln.
	player.get_parent().add_child.call_deferred(_preview_mi)


func _physics_process(delta: float) -> void:
	_cooldown = maxf(0.0, _cooldown - delta)
	if _player == null:
		return
	if _holding:
		if not can_throw():
			cancel("gesperrt")
			return
		if Input.is_action_just_pressed("aim"):
			cancel("abgebrochen")
			return
		_update_preview()
		if not Input.is_action_pressed("grenade"):
			_release()
		return
	if Input.is_action_just_pressed("grenade"):
		_begin()


## Gesperrt in Fahrzeug/Menü/Wasser und ohne Munition.
func can_throw() -> bool:
	if count <= 0:
		return false
	if Game.input_blocked():
		return false
	if _player.is_in_water():
		return false
	if _player.process_mode == Node.PROCESS_MODE_DISABLED:
		return false
	return true


func _begin() -> void:
	if _cooldown > 0.0:
		return
	if count <= 0:
		Game.show_hint("Keine Granaten — Späti oder Asservatenkammer", 1.8)
		return
	if not can_throw():
		Game.show_hint("Hier kannst du nichts werfen", 1.4)
		return
	_holding = true
	_preview_mi.visible = true
	Game.show_hint("Halten zielt — Loslassen wirft, rechte Maustaste bricht ab", 1.6)


func cancel(reason: String) -> void:
	if not _holding:
		return
	_holding = false
	_cancel_reason = reason
	_preview_mi.visible = false
	_preview_mesh.clear_surfaces()
	throw_cancelled.emit()


func _release() -> void:
	_holding = false
	_preview_mi.visible = false
	_preview_mesh.clear_surfaces()
	if count <= 0 or not can_throw():
		return
	count -= 1
	_cooldown = COOLDOWN
	_throw()
	grenade_thrown.emit(count)


func _throw() -> void:
	while _live.size() >= MAX_LIVE:
		var old: Grenade = _live.pop_front()
		if old != null and is_instance_valid(old):
			old.queue_free()
	var g := Grenade.new()
	_player.get_parent().add_child(g)
	g.launch(get_throw_origin(), get_throw_direction(), _player)
	_live.append(g)
	Sound.play_grenade_throw(get_throw_origin())   # Phase 61: Wurf-Whoosh
	Game.emit_danger(_player.global_position, false)


func get_throw_origin() -> Vector3:
	var fwd := -_camera.global_transform.basis.z
	return _player.global_position + Vector3.UP * THROW_ORIGIN_UP + fwd * THROW_ORIGIN_FWD


func get_throw_direction() -> Vector3:
	return -_camera.global_transform.basis.z


func _update_preview() -> void:
	var space := _player.get_world_3d().direct_space_state
	var res := GrenadeLib.preview(space, get_throw_origin(), get_throw_direction(),
		1.0, [_player.get_rid()])
	_last_landing = res["landing"]
	_preview_mesh.clear_surfaces()
	var pts: PackedVector3Array = res["points"]
	if pts.size() < 2:
		return
	_preview_mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for p in pts:
		_preview_mesh.surface_add_vertex(p)
	_preview_mesh.surface_end()


func add_grenades(n: int) -> void:
	count = clampi(count + n, 0, 12)


func get_live_count() -> int:
	var n := 0
	for g in _live:
		if g != null and is_instance_valid(g):
			n += 1
	return n


func is_holding() -> bool:
	return _holding


func get_last_landing() -> Vector3:
	return _last_landing


func get_cancel_reason() -> String:
	return _cancel_reason


func get_save_data() -> Dictionary:
	return {"grenades": count}


func load_save_data(data: Dictionary) -> void:
	count = clampi(int(data.get("grenades", 3)), 0, 12)
