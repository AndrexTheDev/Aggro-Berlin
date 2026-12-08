class_name WeaponSystem
extends Node3D
## ============================================================
## WeaponSystem — Waffenhandling des Spielers (Phase 3)
## ------------------------------------------------------------
## PERFORMANCE:
##  * FP- und TP-Waffe werden aus DEMSELBEN Assembler gebaut (identisch),
##    Meshes/Materialien geteilt. Nur eine ist sichtbar (Kamera-Modus).
##  * Hitscan = 1 Raycast pro Schuss (kein Projektil-Body, keine Pool-Leichen).
##  * Feuerrate über Cooldown, Auto-Feuer nur solange LMB gehalten.
##  * Rückstoß = Feder-Dämpfer (1 Scalar), kein AnimationPlayer.
##  * Manipulator hält max 1 Body (Feder-Regler wie Grabber, aber ohne
##    Massenlimit) und koppelt beim Launch an Gore.explode (Zerstörung).
##  * Query-Objekte gecacht, keine Allokation im Feuer-Hot-Path.
## ============================================================

signal weapon_changed(weapon: WeaponResource)

var weapon: WeaponResource = null
## Phase 75: aktives Nahkampfmittel, wenn keine Schusswaffe ausgerüstet ist
## ("" = Schusswaffe/Manipulator). Fäuste sind der Standard.
var melee_id: String = ""
var _melee_shape: SphereShape3D
var _melee_query: PhysicsShapeQueryParameters3D
var _melee_fp: MeshInstance3D = null
var _melee_tp: MeshInstance3D = null
var _player: PlayerController
var _camera: Camera3D
var _viewmodel: Node3D
var _body_mesh: PlayerBodyMesh
var _grabber: PhysicsGrabber
var _fp_weapon: Node3D = null
var _tp_weapon: Node3D = null
var _hand_marker: Marker3D = null
var _muzzle: Marker3D = null
## Phase 82: Beidhändigkeit — zweite einhändige Schusswaffe in der linken Hand.
var _left: WeaponResource = null
var _fp_left: Node3D = null
var _tp_left: Node3D = null
var _muzzle_left: Marker3D = null
var _hand_marker_l: Marker3D = null
var _cooldown: float = 0.0
var _recoil_spring: ProcAnim.Spring
var _fp_base_pos := Vector3(0.24, -0.22, -0.50)
var _manip_held: RigidBody3D = null
var _manip_dist: float = 4.0
var _saved_gravity: float = 1.0
var _ray_query: PhysicsRayQueryParameters3D
var _exclude: Array[RID] = []


func setup(player: PlayerController, camera: Camera3D, viewmodel: Node3D, body_mesh: PlayerBodyMesh, grabber: PhysicsGrabber) -> void:
	_player = player
	_camera = camera
	_viewmodel = viewmodel
	_body_mesh = body_mesh
	_grabber = grabber
	_recoil_spring = ProcAnim.Spring.new(120.0, 16.0)
	_ray_query = PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.ZERO, 1 | 4 | 8 | 16)
	_ray_query.collide_with_areas = false
	_exclude = [_player.get_rid()]
	_ray_query.exclude = _exclude
	equip(ModuleLibrary.build_default_pistol())


## Rüstet eine Waffe aus und baut FP-/TP-Instanz (identischer Assembler).
func equip(w: WeaponResource) -> void:
	weapon = w
	melee_id = ""
	_clear_melee_visual()
	_release_manip(false)
	# Phase 82: passt die zweite Waffe nicht zur neuen rechten Hand → ablegen.
	if _left != null and not can_dual(w):
		_set_dual(null)
	if _fp_weapon != null:
		_fp_weapon.queue_free()
	if _tp_weapon != null:
		_tp_weapon.queue_free()
	# Phase 33: Low-Poly-Waffen-Skin (CC0-GLB) für FP/TP, mit Muzzle-Marker.
	# Nicht gemappte Waffen (Manipulator …) → prozeduraler Assembler.
	_fp_weapon = _weapon_visual(w)
	_camera.add_child(_fp_weapon)
	_fp_weapon.position = _fp_base_pos
	_muzzle = _fp_weapon.get_node("Muzzle") as Marker3D
	# TP-Waffe an die rechte Hand des Rigs hängen.
	var rig := _body_mesh.get_rig()
	if _hand_marker == null:
		_hand_marker = Marker3D.new()
		_hand_marker.position = Vector3(0, -0.28, 0)
		rig.bones["forearm_r"].add_child(_hand_marker)
	_tp_weapon = _weapon_visual(w)
	_tp_weapon.rotation_degrees = Vector3(-90, 0, 0)
	_hand_marker.add_child(_tp_weapon)
	set_first_person(_player.is_first_person())
	weapon_changed.emit(w)
	Game.store_weapon(w)   # Phase 10: jede ausgerüstete Waffe wandert ins Rad.
	Game.show_hint(w.display_name + " ausgerüstet", 1.5)


## Phase 33/35: Waffen-Visual — Low-Poly-GLB-Skin für Standard-Waffen,
## prozeduraler Modul-Assembler für an der Werkbank veränderte Waffen
## (sichtbare Aufsätze) und nicht gemappte Waffen (Manipulator …).
## Beide liefern einen "Muzzle"-Marker. So funktionieren Modul-Waffen
## UND Skins nebeneinander: Customizing bleibt sichtbar, Stock = Skin.
func _weapon_visual(w: WeaponResource) -> Node3D:
	if not w.is_customized and has_node("/root/SkinLib"):
		var wtype: String = SkinUtil.weapon_type_for(w)
		if wtype != "":
			var skin: Node3D = SkinLib.build_weapon_skin(wtype)
			if skin != null:
				return skin
	return WeaponMeshAssembler.assemble(w)


## Phase 10: Fäuste — Waffe ablegen (Waffenrad-Slot 0). Tritt bleibt.
func unequip() -> void:
	equip_melee(MeleeLib.FISTS)


# ------------------------------------------------------------
# Phase 75: Nahkampf (Fäuste, Flasche, Rohr, Schlagstock, Schläger)
# ------------------------------------------------------------

## Nahkampfmittel ausrüsten (legt die Schusswaffe ab). Unbekanntes oder
## zerbrochenes Mittel → Fäuste.
func equip_melee(id: String) -> void:
	if not MeleeLib.is_melee(id) or Game.melee_uses(id) == 0:
		id = MeleeLib.FISTS
	_release_manip(false)
	_set_dual(null)   # Phase 82: Nahkampf ist immer einhändig
	if _fp_weapon != null:
		_fp_weapon.queue_free()
		_fp_weapon = null
	if _tp_weapon != null:
		_tp_weapon.queue_free()
		_tp_weapon = null
	_muzzle = null
	weapon = null
	melee_id = id
	Game.melee_equipped = id
	_build_melee_visual(id)
	set_first_person(_player.is_first_person())
	weapon_changed.emit(null)
	Game.show_hint("%s — [LMB] zuschlagen, [F] Tritt" % MeleeLib.summary(id, Game.melee_uses(id)), 1.4)


func get_melee_id() -> String:
	return melee_id


func _clear_melee_visual() -> void:
	for mi in [_melee_fp, _melee_tp]:
		if mi != null and is_instance_valid(mi):
			mi.queue_free()
	_melee_fp = null
	_melee_tp = null


## Schlichtes Box-Modell (1 Draw Call) für FP und TP — Fäuste bleiben leer.
func _build_melee_visual(id: String) -> void:
	_clear_melee_visual()
	if id == MeleeLib.FISTS:
		return
	var m := MeleeLib.by_id(id)
	var length := 0.55 if id != "flasche" else 0.26
	var thick := 0.045 if id != "schlaeger" else 0.07
	var mat := "wood" if id == "schlaeger" else ("poi_green" if id == "flasche" else "metal")
	var bm := BoxMesh.new()
	bm.size = Vector3(thick, thick, length)
	if _hand_marker == null:
		_hand_marker = Marker3D.new()
		_hand_marker.position = Vector3(0, -0.28, 0)
		_body_mesh.get_rig().bones["forearm_r"].add_child(_hand_marker)
	_melee_tp = MeshInstance3D.new()
	_melee_tp.mesh = bm
	_melee_tp.material_override = MatLib.get_mat(mat)
	_melee_tp.rotation_degrees = Vector3(-90, 0, 0)
	_melee_tp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hand_marker.add_child(_melee_tp)
	_melee_fp = MeshInstance3D.new()
	_melee_fp.mesh = bm
	_melee_fp.material_override = MatLib.get_mat(mat)
	_melee_fp.position = _fp_base_pos + Vector3(0.0, 0.05, 0.25)
	_melee_fp.rotation_degrees = Vector3(55, 12, 0)
	_melee_fp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_camera.add_child(_melee_fp)
	# Schlag-Rückmeldung: Hieb-Animations-Kick über die Feder.
	_recoil_spring.vel += 3.0
	if m.is_empty():
		return


## Ein Hieb: Sphere-Query vor dem Spieler (nur im Hieb-Frame), Bogen-Prüfung,
## Schaden × Körper-/Rausch-Faktor, Rückstoß, Ausdauer, Lärm, Heat, Haltbarkeit.
func _melee_swing() -> void:
	var m := MeleeLib.by_id(melee_id)
	if m.is_empty():
		return
	var reach := float(m["range"])
	_cooldown = float(m["cooldown"])
	var body := _player.get_body_system() if _player != null else null
	if body != null:
		body.spend(float(m["stamina"]))
	var factor := body.melee_factor() if body != null else 1.0
	var dmg := MeleeLib.damage_for(melee_id, factor)
	var knock := float(m["knock"]) * clampf(factor, 0.5, 1.5)
	_recoil_spring.vel += 5.0
	if _melee_shape == null:
		_melee_shape = SphereShape3D.new()
		_melee_query = PhysicsShapeQueryParameters3D.new()
		_melee_query.shape = _melee_shape
		_melee_query.collision_mask = 4 | 8 | 16   # Props, NPCs, Fahrzeuge
		_melee_query.collide_with_bodies = true
		_melee_query.exclude = [_player.get_rid()]
	_melee_shape.radius = reach * 0.6
	var fwd := -_player.global_transform.basis.z
	var origin := _player.global_position
	_melee_query.transform = Transform3D(Basis(), origin + fwd * reach * 0.6 + Vector3.UP * 0.9)
	var hits := get_world_3d().direct_space_state.intersect_shape(_melee_query, 8)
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
	if hit_any and not Game.melee_use(melee_id):
		Game.show_hint("%s zerbrochen — wieder Fäuste" % str(m["name"]), 1.8)
		equip_melee(MeleeLib.FISTS)


func set_first_person(first: bool) -> void:
	if _fp_weapon != null:
		_fp_weapon.visible = first
	if _tp_weapon != null:
		_tp_weapon.visible = not first
	if _melee_fp != null:
		_melee_fp.visible = first
	if _melee_tp != null:
		_melee_tp.visible = not first
	if _fp_left != null:
		_fp_left.visible = first
	if _tp_left != null:
		_tp_left.visible = not first


func get_weapon() -> WeaponResource:
	return weapon


# ------------------------------------------------------------
# Phase 82: Beidhändigkeit (zweite einhändige Schusswaffe links)
# ------------------------------------------------------------

## Nur einhändige, intakte Schusswaffen lassen sich beidhändig führen.
func can_dual(w: WeaponResource) -> bool:
	if w == null or w.is_manipulator or w.is_broken():
		return false
	var t := SkinUtil.weapon_type_for(w)
	return t == "pistol" or t == "smg"


func is_dual() -> bool:
	return _left != null


func get_left_weapon() -> WeaponResource:
	return _left


func _left_base_pos() -> Vector3:
	return Vector3(-_fp_base_pos.x, _fp_base_pos.y, _fp_base_pos.z)


## Beidhändigkeit umschalten (Taste J). Liefert true, wenn danach zwei Waffen geführt werden.
func toggle_dual() -> bool:
	if _left != null:
		_set_dual(null)
		Game.show_hint("Beidhändig abgelegt — wieder einhändig", 1.4)
		return false
	if not can_dual(weapon):
		Game.show_hint("Nur einhändige Schusswaffen (Pistole, MP) lassen sich beidhändig führen", 1.8)
		return false
	var w := _pick_left()
	if w == null:
		Game.show_hint("Keine zweite einhändige Waffe im Locker", 1.6)
		return false
	_set_dual(w)
	Game.show_hint("Beidhändig: %s + %s — [J] wieder ablegen" % [weapon.display_name, w.display_name], 2.2)
	return true


## Zweite Waffe direkt setzen (Speicherstand). false = nicht möglich.
func set_left_weapon(w: WeaponResource) -> bool:
	if w == null:
		_set_dual(null)
		return true
	if not can_dual(weapon) or not can_dual(w):
		return false
	_set_dual(w)
	return true


## Zweite Waffe: die zuletzt gespeicherte andere einhändige Waffe aus dem
## Locker — sonst ein Zwilling der rechten Waffe (zwei gleiche Pistolen).
func _pick_left() -> WeaponResource:
	for i in range(Game.weapon_locker.size() - 1, -1, -1):
		var d: Dictionary = Game.weapon_locker[i]
		if str(d.get("name", "")) == weapon.display_name:
			continue
		var w := Game.deserialize_weapon(d)
		if can_dual(w):
			return w
	var twin := Game.deserialize_weapon(Game.serialize_weapon(weapon))
	twin.current_ammo = twin.get_magazine_size()
	twin.durability = twin.base_durability
	return twin


func _set_dual(w: WeaponResource) -> void:
	_left = w
	_clear_left_visual()
	if w != null:
		_build_left_visual()
	set_first_person(_player.is_first_person())
	weapon_changed.emit(weapon)   # HUD (Munition links/rechts) aktualisieren


func _clear_left_visual() -> void:
	if _fp_left != null:
		_fp_left.queue_free()
	if _tp_left != null:
		_tp_left.queue_free()
	_fp_left = null
	_tp_left = null
	_muzzle_left = null


func _build_left_visual() -> void:
	_fp_left = _weapon_visual(_left)
	_camera.add_child(_fp_left)
	_fp_left.position = _left_base_pos()
	_fp_left.rotation.y = -0.06
	_muzzle_left = _fp_left.get_node_or_null("Muzzle") as Marker3D
	var rig := _body_mesh.get_rig()
	if _hand_marker_l == null and rig.bones.has("forearm_l"):
		_hand_marker_l = Marker3D.new()
		_hand_marker_l.position = Vector3(0, -0.28, 0)
		rig.bones["forearm_l"].add_child(_hand_marker_l)
	if _hand_marker_l != null:
		_tp_left = _weapon_visual(_left)
		_tp_left.rotation_degrees = Vector3(-90, 0, 0)
		_hand_marker_l.add_child(_tp_left)


## Speicherstand: leere Waffe in der linken Hand (oder die serialisierte Waffe).
func get_dual_save_data() -> Dictionary:
	if _left == null:
		return {}
	return {"left": Game.serialize_weapon(_left)}


func apply_dual_save_data(d: Dictionary) -> void:
	if d.is_empty() or not d.has("left"):
		_set_dual(null)
		return
	if not can_dual(weapon):
		return
	var w := Game.deserialize_weapon(d["left"])
	if can_dual(w):
		_set_dual(w)


func _unhandled_input(event: InputEvent) -> void:
	if Game.input_blocked() or weapon == null or _camera == null:
		return
	if event.is_action_pressed("dual_wield"):
		toggle_dual()
	elif event.is_action_pressed("reload") and not weapon.is_manipulator:
		weapon.reload()
		if _left != null:
			_left.reload()
		Game.show_hint("Nachgeladen (%d)" % weapon.current_ammo, 0.8)
	elif weapon.is_manipulator:
		if event.is_action_pressed("throw"):
			_try_manip_grab()
		elif event.is_action_pressed("rotate_hold") and _manip_held != null:
			_launch_manip()
		elif event.is_action_pressed("hold_near"):
			_manip_dist = clampf(_manip_dist - 0.4, 2.0, 8.0)
		elif event.is_action_pressed("hold_far"):
			_manip_dist = clampf(_manip_dist + 0.4, 2.0, 8.0)


func _physics_process(delta: float) -> void:
	if Game.workbench_active or Game.mission_menu_active or Game.travel_menu_active or Game.weapon_wheel_active or Game.transit_riding or _camera == null:
		return
	_cooldown = maxf(0.0, _cooldown - delta)
	# Rückstoß-Feder erholt sich; FP-Waffe kickt zurück.
	var kick := _recoil_spring.update(0.0, delta)
	if _fp_weapon != null and _player.is_first_person():
		_fp_weapon.position = _fp_base_pos + Vector3(0, kick * 0.02, kick * 0.06)
		_fp_weapon.rotation.x = kick * 0.05
	if _fp_left != null and _player.is_first_person():
		_fp_left.position = _left_base_pos() + Vector3(0, kick * 0.02, kick * 0.06)
		_fp_left.rotation.x = kick * 0.05
	if weapon == null:
		# Phase 75: Nahkampf — LMB schlägt zu (Fäuste, Flasche, Rohr …).
		if melee_id != "" and Input.is_action_pressed("throw") and not _grabber.is_holding() and _cooldown <= 0.0:
			_melee_swing()
		return
	if weapon.is_manipulator:
		_process_manip(delta)
		return
	# Auto-Feuer nur wenn LMB gehalten und kein Objekt gegriffen wird.
	if Input.is_action_pressed("throw") and not _grabber.is_holding() and _cooldown <= 0.0:
		_fire_hitscan()


## Phase 82: Schuss mit einer oder beiden Waffen (beidhändig: beide feuern).
func _fire_hitscan() -> void:
	# Phase 13: unter Wasser funktioniert keine Schusswaffe (GTA5-Regel).
	if _player != null and _player.is_underwater():
		Game.show_hint("Unter Wasser keine Schusswaffe — auftauchen", 0.9)
		_cooldown = 0.4
		return
	var dual := _left != null
	var r_block := _fire_block(weapon)
	var l_block := _fire_block(_left) if dual else "none"
	if r_block != "" and l_block != "":
		if r_block == "broken" or l_block == "broken":
			Game.show_hint("Waffe kaputt — Werkbank nötig", 1.0)
			_cooldown = 0.5
		else:
			Game.show_hint("Leer — [R] nachladen", 0.6)
			_cooldown = 0.3
		return
	# Cooldown = langsamere der beiden Waffen.
	var interval := weapon.get_fire_interval() if r_block == "" else _left.get_fire_interval()
	if l_block == "":
		interval = maxf(interval, _left.get_fire_interval())
	_cooldown = interval
	var recoil := 0.0
	var shots := 0
	if r_block == "":
		recoil += weapon.get_stat("recoil")
		_shoot(weapon, _muzzle, 1.15 if dual else 1.0)
		shots += 1
	if l_block == "":
		recoil += _left.get_stat("recoil")
		_shoot(_left, _muzzle_left, 1.15)
		shots += 1
	if shots == 2:
		recoil *= 0.7   # zwei Waffen gleichzeitig: Rückstoß nicht doppelt
	_player._pitch = clampf(_player._pitch + recoil, -1.45, 1.45)
	_player._pivot.rotation.x = _player._pitch
	_recoil_spring.vel += 4.0 * float(shots)
	Game.add_shake(recoil * 1.5)


## Warum eine Waffe nicht feuern kann: "" = bereit, "broken", "empty", "none".
func _fire_block(w: WeaponResource) -> String:
	if w == null:
		return "none"
	if w.is_broken():
		return "broken"
	if w.current_ammo <= 0:
		return "empty"
	return ""


## Ein Schuss aus einer Waffe: Hitscan + Effekte. `spread_mul` = Streuungs-Aufschlag.
func _shoot(w: WeaponResource, muzzle: Marker3D, spread_mul: float) -> void:
	w.current_ammo -= 1
	w.consume_durability(0.5)
	var from := _camera.global_position
	Game.emit_danger(from, true)   # Schuss: NPCs in der Nähe reagieren (Phase 5).
	Game.report_gunshot(from)      # Phase 75: Schusswaffen-Meldung (Zeugen, 2★-Floor).
	# Streuungs-Kegel (billig: 3 Zufalls-Offsets, keine Projektil-Physik).
	var spread := w.get_stat("spread") * spread_mul
	# Phase 68: Verletzungen/Erschöpfung streuen den Schuss.
	var body := _player.get_body_system() if _player != null else null
	if body != null:
		spread *= 1.0 + body.aim_sway()
		spread *= body.spread_factor()   # Phase 69: Rausch
	var dir := -_camera.global_transform.basis.z
	# Phase 14: Ziel-Assist zieht die Richtung weich zum anvisierten Ziel.
	var assist := _player.get_aim_assist() if _player != null else null
	if assist != null and _player.is_aiming():
		dir = assist.get_aim_direction(dir)
	# Deckung entscheidet über Genauigkeit: Peek präzise, Blindfeuer wild.
	var cover := _player.get_cover() if _player != null else null
	if cover != null and cover.is_in_cover():
		spread *= cover.get_spread_multiplier()
		from += cover.get_lean_offset()
	dir = (dir + Vector3(randf_range(-spread, spread), randf_range(-spread, spread), randf_range(-spread, spread))).normalized()
	_ray_query.from = from
	_ray_query.to = from + dir * w.get_stat("range")
	var hit := get_world_3d().direct_space_state.intersect_ray(_ray_query)
	# Phase 38: Schuss-Sound je Waffentyp (HL2: Weapon-Firing-Event).
	Sound.play_shot(SoundLib.shot_kind_for(str(w.display_name)), from)
	if muzzle != null:
		Gore.burst_spark(muzzle.global_position, dir)
		# Phase 53 (HL2): kurzer Warmlicht-Blitz am Rohr + Mündungsfeuer-Glow.
		Gore.flash_muzzle(muzzle.global_position, w.get_stat("damage") >= 40.0)
	if hit.is_empty():
		return
	# Phase 80: Schuss in eine Benzin-/Alkoholspur zündet sie.
	for t in get_tree().get_nodes_in_group("trail_system"):
		t.call("ignite_at", hit["position"], 0.9, true)
	var collider: Object = hit.get("collider")
	var dmg := w.get_stat("damage")
	if collider is Node and collider.has_method("apply_damage"):
		# Phase 71: Spielerschaden markieren (Kiez-Ruf), nur für NPCs.
		var is_npc := (collider as Node).is_in_group("npc")
		NpcDummy.attacker_is_player = is_npc
		collider.call("apply_damage", dmg, hit["position"], dir, "bullet", dmg >= 35.0)
		NpcDummy.attacker_is_player = false
		# Phase 10: Getroffenen NPC als Gang-Ziel markieren.
		if is_npc and collider is Node3D:
			Game.notify_enemy(collider as Node3D)
	if collider is RigidBody3D:
		(collider as RigidBody3D).apply_central_impulse(dir * w.get_stat("impulse") * (collider as RigidBody3D).mass)
	# Phase 12: Treffer in Wände/Mauern/Zäune schneiden Zellen heraus.
	if has_node("/root/Destruction"):
		get_node("/root/Destruction").bullet_hit(collider, hit["position"], dmg)
	# Phase 53 (HL2): Einschlagloch + Wand-Splat wo keine Figur/Prop getroffen wurde.
	var hits_figure := collider is Node and (collider as Node).has_method("apply_damage")
	if not hits_figure and not collider is RigidBody3D:
		var hit_normal: Vector3 = hit.get("normal", Vector3.UP)
		Gore.spawn_bullet_decal(hit["position"], hit_normal, 0.16 if dmg < 35.0 else 0.24)


# ------------------------------------------------------------
# Gravitations-Manipulator (craftbar, ohne Massenlimit)
# ------------------------------------------------------------

func _try_manip_grab() -> void:
	if _manip_held != null:
		_release_manip(false)
		return
	if weapon.current_ammo <= 0:
		Game.show_hint("Zellen leer — [R] laden", 0.8)
		return
	var from := _camera.global_position
	var dir := -_camera.global_transform.basis.z
	_ray_query.from = from
	_ray_query.to = from + dir * weapon.get_stat("range")
	var hit := get_world_3d().direct_space_state.intersect_ray(_ray_query)
	if hit.is_empty():
		return
	var collider: Object = hit.get("collider")
	if collider is RigidBody3D:
		var body := collider as RigidBody3D
		_manip_held = body
		_saved_gravity = body.gravity_scale
		body.gravity_scale = 0.0
		body.linear_damp = 2.0
		body.angular_damp = 4.0
		body.can_sleep = false
		body.sleeping = false
		body.add_collision_exception_with(_player)
		_player.add_collision_exception_with(body)
		Game.show_hint("Manipulator: [LMB] loslassen  [RMB] starten  [Rad] Distanz", 2.0)


func _process_manip(delta: float) -> void:
	if _manip_held == null:
		return
	if not is_instance_valid(_manip_held):
		_manip_held = null
		return
	var cam_pos := _camera.global_position
	var target := cam_pos + (-_camera.global_transform.basis.z) * _manip_dist
	var to_target := target - _manip_held.global_position
	var vel := to_target * 10.0
	if vel.length() > 16.0:
		vel = vel.normalized() * 16.0
	_manip_held.linear_velocity = vel
	_manip_held.angular_velocity = _manip_held.angular_velocity.lerp(Vector3.ZERO, delta * 6.0)
	if to_target.length() > 12.0:
		_release_manip(false)


func _launch_manip() -> void:
	if _manip_held == null:
		return
	var body := _manip_held
	var dir := -_camera.global_transform.basis.z
	var pos := body.global_position
	_release_manip(false)
	body.apply_central_impulse(dir * 45.0 * body.mass + Vector3.UP * 5.0 * body.mass)
	# Kopplung an Gore/Zerstörung: radialer Impuls + Schaden am Launch-Punkt.
	Gore.explode(pos, 3.0, 18.0, 35.0, true)   # Phase 71: Spieler-Explosion
	weapon.current_ammo = maxi(0, weapon.current_ammo - 1)
	weapon.consume_durability(1.0)
	Game.add_shake(0.4)
	Game.show_hint("Manipulator: Geschoss gestartet!", 0.8)


func _release_manip(_launch: bool) -> void:
	if _manip_held == null:
		return
	var body := _manip_held
	_manip_held = null
	if is_instance_valid(body):
		body.gravity_scale = _saved_gravity
		body.linear_damp = 0.05
		body.angular_damp = 0.1
		body.can_sleep = true
		body.remove_collision_exception_with(_player)
		_player.remove_collision_exception_with(body)
