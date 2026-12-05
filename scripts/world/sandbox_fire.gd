class_name SandboxFire
extends Node3D
## ============================================================
## SandboxFire — prozedurale Flammen (Phase 19, keine Partikel)
## ------------------------------------------------------------
## Emissive Kegel flackern per _process (Sinus) und schrumpfen mit
## der "Gesundheit". take_water() löscht; bei 0 = aus. Keine Licht-
## Quelle, keine GPU-Partikel, kein Fremd-Shader (iGPU-Gesetz).
## Idee "prozedurales Feuer ohne Textur": arlez80 fire2d (MIT) /
## CaptainLaptop Torch (CC0) — nur das Konzept, eigener Mesh-Code.
## ============================================================

var health: float = FireLib.FIRE_HEALTH
var generation: int = 0          # Phase 22: 0 = Herd, 1..2 = Ausbreitung
var burn_out: float = -1.0       # Phase 22: >0 = Fahrzeug-Brand mit Countdown
var _flames: Array[MeshInstance3D] = []
var _mats: Array[StandardMaterial3D] = []
var _smoke: MeshInstance3D = null
var _t: float = 0.0
var _out: bool = false


func _ready() -> void:
	add_to_group("fire")
	# Drei versetzte Flammen-Kegel + Glut-Box (ein Material je Kegel).
	for i in 3:
		var mi := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.02
		cone.bottom_radius = 0.55 - float(i) * 0.12
		cone.height = 1.9 - float(i) * 0.35
		cone.radial_segments = 8
		mi.mesh = cone
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(1.0, 0.45, 0.05)
		m.emission_enabled = true
		m.emission = Color(1.0, 0.4 + float(i) * 0.12, 0.05)
		m.emission_energy_multiplier = 2.2
		mi.material_override = m
		mi.position = Vector3(float(i - 1) * 0.35, 0.9, float(i % 2) * 0.3)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_flames.append(mi)
		_mats.append(m)
	# Glut am Boden.
	var glow := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.4, 0.15, 1.4)
	glow.mesh = bm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.6, 0.15, 0.02)
	gm.emission_enabled = true
	gm.emission = Color(0.9, 0.25, 0.03)
	gm.emission_energy_multiplier = 1.2
	glow.material_override = gm
	glow.position = Vector3(0, 0.08, 0)
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(glow)
	# Phase 22: Rauch-Säule — 3 Quads in EINEM Mesh (1 Draw Call),
	# ein geteiltes transparentes Material, Aufstieg per _process.
	# Keine GPU-Partikel, keine Licht-Quelle (iGPU-Gesetz).
	_smoke = MeshInstance3D.new()
	var sst := SurfaceTool.new()
	sst.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 3:
		var h := 2.3 + float(i) * 1.1
		var half := 0.5 + float(i) * 0.35
		var off := float(i % 2) * 0.4 - 0.2
		_append_quad(sst, Vector3(off, h, 0.0), half)
		_append_quad(sst, Vector3(0.0, h, off), half)
	_smoke.mesh = sst.commit()
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0.22, 0.22, 0.24, 0.4)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.cull_mode = BaseMaterial3D.CULL_DISABLED
	_smoke.material_override = sm
	_smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_smoke)


## Zwei Dreiecke als Quad (CW-Winding wie der Rest des Projekts).
static func _append_quad(st: SurfaceTool, center: Vector3, half: float) -> void:
	var a := center + Vector3(-half, -half, 0)
	var b := center + Vector3(half, -half, 0)
	var c := center + Vector3(half, half, 0)
	var d := center + Vector3(-half, half, 0)
	st.add_vertex(a)
	st.add_vertex(c)
	st.add_vertex(b)
	st.add_vertex(b)
	st.add_vertex(c)
	st.add_vertex(d)


func _process(delta: float) -> void:
	if _out:
		return
	_t += delta
	# Phase 22: Fahrzeug-Brand brennt aus → kleine Explosion (GTA-Rezept).
	if burn_out > 0.0:
		burn_out -= delta
		if burn_out <= 0.0:
			_out = true
			Gore.explode(global_position + Vector3(0, 0.6, 0), 4.0, 40.0, 60.0)
			queue_free()
			return
	var frac := clampf(health / FireLib.FIRE_HEALTH, 0.0, 1.0)
	for i in _flames.size():
		var flick := 0.8 + 0.25 * sin(_t * 11.0 + float(i) * 2.1)
		var s := frac * flick
		_flames[i].scale = Vector3(s, maxf(s, 0.05), s)
		_mats[i].emission_energy_multiplier = 1.6 + 1.2 * flick * frac
	if _smoke != null:
		_smoke.position.y = sin(_t * 0.7) * 0.25
		_smoke.rotation.y = _t * 0.3
		_smoke.scale = Vector3(frac, frac, frac)


## Wasser trifft: Gesundheit senken, liefert true wenn aus.
func take_water(amount: float) -> bool:
	health -= amount
	if health <= 0.0 and not _out:
		_out = true
		visible = false
		set_process(false)
		return true
	return false


func is_out() -> bool:
	return _out
