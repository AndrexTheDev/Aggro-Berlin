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
var _melee: MeleeSystem = null   # Phase 75: Nahkampf (Kind-Klasse)
var _dual: DualWield = null      # Phase 82: Beidhändigkeit (Kind-Klasse)
var _player: PlayerController
var _camera: Camera3D
var _viewmodel: Node3D
var _body_mesh: PlayerBodyMesh
var _grabber: PhysicsGrabber
var _fp_weapon: Node3D = null
var _tp_weapon: Node3D = null
var _hand_marker: Marker3D = null
var _muzzle: Marker3D = null
var _cooldown: float = 0.0
var _recoil_spring: ProcAnim.Spring
var _fp_base_pos := Vector3(0.24, -0.22, -0.50)
var _manip_held: RigidBody3D = null
var _manip_dist: float = 4.0
var _saved_gravity: float = 1.0
var _ray_query: PhysicsRayQueryParameters3D
var _tire_ray_query: PhysicsRayQueryParameters3D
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
	_tire_ray_query = PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.ZERO, SandboxVehicle.TIRE_HIT_LAYER)
	_tire_ray_query.collide_with_areas = true
	_tire_ray_query.collide_with_bodies = false
	_exclude = [_player.get_rid()]
	_ray_query.exclude = _exclude
	_tire_ray_query.exclude = _exclude
	_melee = MeleeSystem.new()
	_melee.name = "MeleeSystem"
	add_child(_melee)
	_melee.setup(self)
	_dual = DualWield.new()
	_dual.name = "DualWield"
	add_child(_dual)
	_dual.setup(self)
	equip(ModuleLibrary.build_default_pistol())


## Rüstet eine Waffe aus und baut FP-/TP-Instanz (identischer Assembler).
func equip(w: WeaponResource) -> void:
	weapon = w
	melee_id = ""
	_melee.clear_visual()
	_release_manip(false)
	# Phase 82: passt die zweite Waffe nicht zur neuen rechten Hand → ablegen.
	if _dual.is_active() and not DualWield.can_dual(w):
		_dual.clear()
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
# Phase 75: Nahkampf — die Logik liegt in MeleeSystem (Kind), hier nur die API.
# ------------------------------------------------------------

## Nahkampfmittel ausrüsten (legt die Schusswaffe ab).
func equip_melee(id: String) -> void:
	_release_manip(false)
	_dual.clear()   # Phase 82: Nahkampf ist immer einhändig
	if _fp_weapon != null:
		_fp_weapon.queue_free()
		_fp_weapon = null
	if _tp_weapon != null:
		_tp_weapon.queue_free()
		_tp_weapon = null
	_muzzle = null
	weapon = null
	_melee.equip(id)
	set_first_person(_player.is_first_person())
	weapon_changed.emit(null)


func get_melee_id() -> String:
	return melee_id


## Ein Hieb (vom _physics_process oder Tests gerufen).
func _melee_swing() -> void:
	var cd := _melee.swing()
	if cd > 0.0:
		_cooldown = cd


func set_first_person(first: bool) -> void:
	if _fp_weapon != null:
		_fp_weapon.visible = first
	if _tp_weapon != null:
		_tp_weapon.visible = not first
	_melee.sync_view(first)
	_dual.sync_view(first)


func get_weapon() -> WeaponResource:
	return weapon


# ------------------------------------------------------------
# Phase 82: Beidhändigkeit — die Logik liegt in DualWield (Kind), hier nur die API.
# ------------------------------------------------------------

## Nur einhändige, intakte Schusswaffen lassen sich beidhändig führen.
func can_dual(w: WeaponResource) -> bool:
	return DualWield.can_dual(w)


func is_dual() -> bool:
	return _dual.is_active()


func get_left_weapon() -> WeaponResource:
	return _dual.weapon


## Beidhändigkeit umschalten (Taste J). Liefert true, wenn danach zwei Waffen geführt werden.
func toggle_dual() -> bool:
	return _dual.toggle()


## Zweite Waffe direkt setzen (Speicherstand). false = nicht möglich.
func set_left_weapon(w: WeaponResource) -> bool:
	return _dual.set_weapon(w)


## Speicherstand: leere Waffe in der linken Hand (oder die serialisierte Waffe).
func get_dual_save_data() -> Dictionary:
	return _dual.get_save_data()


func apply_dual_save_data(d: Dictionary) -> void:
	_dual.apply_save_data(d)


func _unhandled_input(event: InputEvent) -> void:
	if Game.input_blocked() or weapon == null or _camera == null:
		return
	if Gamepad.joypad_action_just_pressed(event, &"dual_wield"):
		toggle_dual()
	elif Gamepad.joypad_action_just_pressed(event, &"reload") and not weapon.is_manipulator:
		weapon.reload()
		if _dual.is_active():
			_dual.weapon.reload()
		Sound.play_reload()   # Phase 87 (Audio): Magazin + Schlitten
		Game.show_hint("Nachgeladen (%d)" % weapon.current_ammo, 0.8)
	elif weapon.is_manipulator:
		if Gamepad.joypad_action_just_pressed(event, &"throw"):
			_try_manip_grab()
		elif Gamepad.joypad_action_just_pressed(event, &"rotate_hold") and _manip_held != null:
			_launch_manip()
		elif Gamepad.joypad_action_just_pressed(event, &"hold_near"):
			_manip_dist = clampf(_manip_dist - 0.4, 2.0, 8.0)
		elif Gamepad.joypad_action_just_pressed(event, &"hold_far"):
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
	_dual.kick(kick)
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
	var dual := _dual.is_active()
	var r_block := _fire_block(weapon)
	var l_block := _fire_block(_dual.weapon) if dual else "none"
	# Phase 87 (Audio): leerer Abzug klickt (auch wenn die andere Waffe feuert).
	if r_block == "empty" or l_block == "empty":
		Sound.play_empty_click()
	if r_block != "" and l_block != "":
		if r_block == "broken" or l_block == "broken":
			Game.show_hint("Waffe kaputt — Werkbank nötig", 1.0)
			_cooldown = 0.5
		else:
			Game.show_hint("Leer — [R] nachladen", 0.6)
			_cooldown = 0.3
		return
	# Cooldown = langsamere der beiden Waffen.
	var interval := weapon.get_fire_interval() if r_block == "" else _dual.weapon.get_fire_interval()
	if l_block == "":
		interval = maxf(interval, _dual.weapon.get_fire_interval())
	_cooldown = interval
	var recoil := 0.0
	var shots := 0
	if r_block == "":
		recoil += weapon.get_stat("recoil")
		_shoot(weapon, _muzzle, 1.15 if dual else 1.0)
		shots += 1
	if l_block == "":
		recoil += _dual.weapon.get_stat("recoil")
		_shoot(_dual.weapon, _dual.muzzle, 1.15)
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
	var space := get_world_3d().direct_space_state
	var hit := space.intersect_ray(_ray_query)
	# Reifen sind separate Area-Hitzonen auf einem dedizierten Layer. Eine zweite
	# billige Query lässt alle allgemeinen Trigger weiter aus der Waffe heraus.
	_tire_ray_query.from = from
	_tire_ray_query.to = _ray_query.to
	var tire_hit := space.intersect_ray(_tire_ray_query)
	if not tire_hit.is_empty() and (hit.is_empty() or from.distance_to(tire_hit["position"]) < from.distance_to(hit["position"])):
		hit = tire_hit
	# Eine gebrochene Scheibe ist ein echtes Loch: den Fahrzeug-Body am
	# Eintrittspunkt für diesen Schuss ausnehmen und die Sichtlinie fortsetzen.
	if not hit.is_empty():
		var shell := hit.get("collider") as SandboxVehicle
		if shell != null and shell.is_broken_window_opening(hit["position"]):
			_exclude.append(shell.get_rid())
			_ray_query.from = hit["position"] + dir * 0.04
			var through_hit: Dictionary = space.intersect_ray(_ray_query)
			_exclude.pop_back()
			_ray_query.from = from
			hit = through_hit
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
	var vehicle_part_hit := false
	if collider is Area3D and (collider as Area3D).has_meta("vehicle_part_index"):
		var area := collider as Area3D
		var vehicle := area.get_parent() as SandboxVehicle
		if vehicle != null:
			var part_index := int(area.get_meta("vehicle_part_index"))
			var part_normal: Vector3 = hit.get("normal", Vector3.UP)
			match str(area.get_meta("vehicle_part_type", "tire")):
				"window":
					vehicle_part_hit = true
					vehicle.damage_window(part_index, dmg, hit["position"], part_normal)
				"tire":
					vehicle_part_hit = true
					vehicle.damage_tire(part_index, dmg)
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
	if not vehicle_part_hit and has_node("/root/Destruction"):
		get_node("/root/Destruction").bullet_hit(collider, hit["position"], dmg)
	# Phase 53 (HL2): Einschlagloch + Wand-Splat wo keine Figur/Prop getroffen wurde.
	var hits_figure := vehicle_part_hit or (collider is Node and (collider as Node).has_method("apply_damage"))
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
