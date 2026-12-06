class_name SandboxGasCloud
extends Node3D
## ============================================================
## SandboxGasCloud — SEK-Tränengas-Wolke (Phase 26)
## ------------------------------------------------------------
## GTA5 Tear Gas (GTA Wiki): NOOSE wirft auf Spieler in Deckung,
## DoT-Schaden in der Wolke, Deckung wird aufgegeben. Wolke =
## 4 Quads in EINEM Mesh (SandboxFire-Muster, 1 Draw Call),
## unshaded/transparent, KEIN Licht/Partikel (iGPU-Gesetz).
## 0.5 s Zünder, 6 s Leben, 0.5-s-Schaden-Takt (TearGasLib).
## ============================================================

var age: float = 0.0
var _tick: float = 0.0
var _player: PlayerController = null
var _hinted: bool = false
var _mi: MeshInstance3D = null


func _ready() -> void:
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	_mi = MeshInstance3D.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	SandboxFire._append_quad(st, Vector3(0, 0.9, 0), 1.6)
	SandboxFire._append_quad(st, Vector3(0.3, 1.2, 0.5), 1.4)
	SandboxFire._append_quad(st, Vector3(0.6, 1.5, 0.4), 1.2)
	SandboxFire._append_quad(st, Vector3(-0.5, 1.8, -0.3), 1.0)
	_mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.55, 0.62, 0.45, 0.42)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mi.material_override = m
	_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mi.visible = false
	add_child(_mi)


func _process(delta: float) -> void:
	age += delta
	if age > TearGasLib.total_life():
		queue_free()
		return
	if not TearGasLib.cloud_active(age):
		return
	_mi.visible = true
	# Wolke driftet langsam auseinander (optisch, keine Physik).
	_mi.scale = Vector3.ONE * (1.0 + (age - TearGasLib.FUSE) * 0.08)
	_tick += delta
	if _tick < TearGasLib.TICK:
		return
	_tick = 0.0
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as PlayerController
	if _player == null:
		return
	var d := global_position.distance_to(_player.global_position)
	if not TearGasLib.in_cloud(d):
		return
	_player.apply_damage(TearGasLib.TICK_DAMAGE, _player.global_position + Vector3.UP, Vector3.FORWARD, "bullet", false)
	# Deckung erzwingen verlassen (GTA: Gas treibt aus der Deckung).
	var cover := _player.get_cover()
	if cover != null and cover.is_in_cover():
		cover.leave("Tränengas")
	Game.add_shake(0.15)
	if not _hinted:
		_hinted = true
		Game.show_hint("Tränengas! Raus aus der Wolke!", 2.0)


## Test-Helfer: Schaden-Takt sofort auslösen (ohne Frame-Warten).
func force_tick() -> void:
	age = maxf(age, TearGasLib.FUSE)
	_tick = TearGasLib.TICK
	_process(0.0)
