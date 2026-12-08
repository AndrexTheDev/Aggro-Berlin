class_name MeleeSystem
extends Node
## ============================================================
## MeleeSystem — Nahkampf des Spielers (Phase 75)
## ------------------------------------------------------------
## Kind des WeaponSystem. Hält das Nahkampfmittel samt Visual (FP/TP)
## und führt den Hieb aus (Sphere-Query, Schaden, Rückstoß, Ausdauer,
## Lärm, Heat, Haltbarkeit). Das WeaponSystem ruft `equip(id)`,
## `swing()` und `sync_view(first)`.
## PERFORMANCE: 1 Sphere-Query nur im Hieb-Frame, 2 Box-Meshes.
## ============================================================

var _ws: WeaponSystem = null
var _shape: SphereShape3D
var _query: PhysicsShapeQueryParameters3D
var _fp: MeshInstance3D = null
var _tp: MeshInstance3D = null
var _swing_index: int = 0


func setup(ws: WeaponSystem) -> void:
	_ws = ws


## Nahkampfmittel ausrüsten (das WeaponSystem hat die Schusswaffe schon abgelegt).
## Unbekanntes oder zerbrochenes Mittel → Fäuste.
func equip(id: String) -> void:
	if not MeleeLib.is_melee(id) or Game.melee_uses(id) == 0:
		id = MeleeLib.FISTS
	_ws.melee_id = id
	Game.melee_equipped = id
	clear_visual()
	_build_visual(id)
	Game.show_hint("%s — [LMB] zuschlagen, [F] Tritt" % MeleeLib.summary(id, Game.melee_uses(id)), 1.4)


func clear_visual() -> void:
	for mi in [_fp, _tp]:
		if mi != null and is_instance_valid(mi):
			mi.queue_free()
	_fp = null
	_tp = null


## Schlichtes Box-Modell (1 Draw Call) für FP und TP — Fäuste bleiben leer.
func _build_visual(id: String) -> void:
	if id == MeleeLib.FISTS:
		return
	var length := 0.55 if id != "flasche" else 0.26
	var thick := 0.045 if id != "schlaeger" else 0.07
	var mat := "wood" if id == "schlaeger" else ("poi_green" if id == "flasche" else "metal")
	var bm := BoxMesh.new()
	bm.size = Vector3(thick, thick, length)
	var ws := _ws
	if ws._hand_marker == null:
		ws._hand_marker = Marker3D.new()
		ws._hand_marker.position = Vector3(0, -0.28, 0)
		ws._body_mesh.get_rig().bones["forearm_r"].add_child(ws._hand_marker)
	_tp = MeshInstance3D.new()
	_tp.mesh = bm
	_tp.material_override = MatLib.get_mat(mat)
	_tp.rotation_degrees = Vector3(-90, 0, 0)
	_tp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ws._hand_marker.add_child(_tp)
	_fp = MeshInstance3D.new()
	_fp.mesh = bm
	_fp.material_override = MatLib.get_mat(mat)
	_fp.position = ws._fp_base_pos + Vector3(0.0, 0.05, 0.25)
	_fp.rotation_degrees = Vector3(55, 12, 0)
	_fp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ws._camera.add_child(_fp)
	# Schlag-Rückmeldung: Hieb-Animations-Kick über die Feder.
	ws._recoil_spring.vel += 3.0


func sync_view(first: bool) -> void:
	if _fp != null:
		_fp.visible = first
	if _tp != null:
		_tp.visible = not first


## Ein Hieb: Sphere-Query vor dem Spieler (nur im Hieb-Frame), Bogen-Prüfung,
## Schaden × Körper-/Rausch-Faktor, Rückstoß, Ausdauer, Lärm, Heat, Haltbarkeit.
## Liefert die Cooldown-Dauer in Sekunden (0 = kein Hieb).
func swing() -> float:
	var ws := _ws
	var id := ws.melee_id
	var m := MeleeLib.by_id(id)
	if m.is_empty():
		return 0.0
	var player := ws._player
	var reach := float(m["range"])
	# Third-person action clip. FP keeps its existing viewmodel/recoil path;
	# no hidden-rig animation work is spent there.
	_swing_index += 1
	if ws._body_mesh != null:
		ws._body_mesh.play_melee_animation(id, _swing_index - 1)
	var body := player.get_body_system() if player != null else null
	if body != null:
		body.spend(float(m["stamina"]))
	var factor := body.melee_factor() if body != null else 1.0
	var dmg := MeleeLib.damage_for(id, factor)
	var knock := float(m["knock"]) * clampf(factor, 0.5, 1.5)
	ws._recoil_spring.vel += 5.0
	if _shape == null:
		_shape = SphereShape3D.new()
		_query = PhysicsShapeQueryParameters3D.new()
		_query.shape = _shape
		_query.collision_mask = 4 | 8 | 16   # Props, NPCs, Fahrzeuge
		_query.collide_with_bodies = true
		_query.exclude = [player.get_rid()]
	_shape.radius = reach * 0.6
	var fwd := -player.global_transform.basis.z
	var origin := player.global_position
	Sound.play_melee_swing(origin + fwd * 0.9 + Vector3.UP * 1.0)   # Phase 87 (Audio): Hieb-Whoosh
	_query.transform = Transform3D(Basis(), origin + fwd * reach * 0.6 + Vector3.UP * 0.9)
	var hits := player.get_world_3d().direct_space_state.intersect_shape(_query, 8)
	var hit_any := false
	for hit in hits:
		var collider: Object = hit.get("collider")
		if collider is RigidBody3D:
			var rb := collider as RigidBody3D
			var pdir := rb.global_position - origin
			pdir.y = 0.0
			pdir = (pdir.normalized() + Vector3.UP * 0.3).normalized()
			rb.apply_central_impulse(pdir * knock * rb.mass)
			hit_any = true
		elif collider is Node and collider.has_method("apply_damage"):
			var node := collider as Node3D
			var to := node.global_position - origin
			to.y = 0.0
			if not MeleeLib.in_arc(fwd, to, reach + 0.6, float(m["arc"])):
				continue
			var dir := to.normalized() if to.length() > 0.01 else fwd
			var at := node.global_position + Vector3.UP * 1.1
			var is_npc := node.is_in_group("npc")
			# Phase 71: Spielerschaden markieren (Kiez-Ruf), nur für NPCs.
			NpcDummy.attacker_is_player = is_npc
			node.call("apply_damage", dmg, at, dir, "melee", false)
			NpcDummy.attacker_is_player = false
			if not is_npc:
				hit_any = true
				continue
			if node is CharacterBody3D:
				(node as CharacterBody3D).velocity += dir * knock + Vector3.UP * 1.0
			Sound.play_3d("flesh_hit", at)
			Game.add_shake(0.35)
			# Das Opfer ist kein Zeuge seiner eigenen Prügelei (skip).
			Game.add_crime(float(m["heat"]), origin, "assault", node)
			Game.notify_enemy(node)
			Game.tutorial_hint("melee")
			hit_any = true
	if float(m["noise"]) >= MeleeLib.NOISE_ALERT:
		Game.emit_danger(origin, false)
	if hit_any and not Game.melee_use(id):
		Game.show_hint("%s zerbrochen — wieder Fäuste" % str(m["name"]), 1.8)
		ws.equip_melee(MeleeLib.FISTS)
	return float(m["cooldown"])
