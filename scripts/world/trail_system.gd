class_name TrailSystem
extends Node3D
## ============================================================
## TrailSystem — Benzin-/Alkoholspur legen und anzünden (Phase 80)
## ------------------------------------------------------------
##  * [O] halten: Benzin aus dem Kanister gießen (12 m Spur).
##  * [T] halten: Schnaps aus der Flasche gießen (6 m Spur).
##  * [Z]: nächste Spur in Reichweite anzünden. Schüsse und
##    Explosionen zünden ebenfalls.
##  * Brennendes breitet sich entlang der Spur aus (Benzin langsam
##    und lange, Alkohol schnell und kurz), verbrennt NPCs und den
##    Spieler in Reichweite, löst Panik aus und hinterlässt Ruß.
##  * Pinkeln und Löschwasser löschen die Spur.
## PERFORMANCE: 2 MultiMeshes (Flüssigkeit/Ruß, Flammen), 5-Hz-
## Schadens-Takt, keine Lichter, keine Partikel.
## ============================================================

enum Kind { FUEL, ALCOHOL }
enum State { FREE, WET, BURNING, BURNT }

const MAX_POINTS := 160
const SPACING := 0.6            # m zwischen zwei Punkten
const RADIUS := 0.38
const SPOT := 0.95              # Kantenlänge des sichtbaren Flecks (m)
const FUEL_BURN_S := 12.0
const ALCOHOL_BURN_S := 4.5
const FUEL_SPREAD := 2.2        # m/s
const ALCOHOL_SPREAD := 4.5
const FUEL_RANGE_M := 12.0      # Meter pro Kanister
const ALCOHOL_RANGE_M := 6.0    # Meter pro Flasche
const FUEL_ITEM := "fuel_tank"
const ALCOHOL_ITEM := "schnaps"
const DAMAGE_RADIUS := 0.9
const DAMAGE_PER_TICK := 3.0
const DAMAGE_TICK := 0.2
const HEAT := 10.0
const IGNITE_RADIUS := 2.6
const WATER_RADIUS := 1.3
const SCORCH_LIFE := 90.0
const DESPAWN_DIST := 180.0
const LINK_DIST := 1.0          # Nachbar-Abstand für die Ausbreitung
const SPREAD_CD := 0.25

var _pos: PackedVector3Array = PackedVector3Array()
var _kind: PackedInt32Array = PackedInt32Array()
var _state: PackedInt32Array = PackedInt32Array()
var _burn: PackedFloat32Array = PackedFloat32Array()
var _delay: PackedFloat32Array = PackedFloat32Array()
var _spread_cd: PackedFloat32Array = PackedFloat32Array()
var _age: PackedFloat32Array = PackedFloat32Array()
var _next: int = 0
var _pour_kind: int = -1
var _pour_left: float = 0.0
var _last_pour: Vector3 = Vector3.INF
var _dmg_t: float = 0.0
var _cull_t: float = 2.0
var _hint_t: float = 0.0
var _crackle_t: float = 0.0
var _t: float = 0.0
var _by_player: bool = true
var _ray: PhysicsRayQueryParameters3D
var _liquid_mm: MultiMesh
var _flame_mm: MultiMesh
var _ignitions: int = 0


func _ready() -> void:
	add_to_group("trail_system")
	add_to_group("fire")   # PeeSystem löscht darüber auch Spuren
	_pos.resize(MAX_POINTS)
	_kind.resize(MAX_POINTS)
	_state.resize(MAX_POINTS)
	_burn.resize(MAX_POINTS)
	_delay.resize(MAX_POINTS)
	_spread_cd.resize(MAX_POINTS)
	_age.resize(MAX_POINTS)
	_ray = PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.ZERO, 1)
	_ray.collide_with_areas = false
	_liquid_mm = _make_mm(_liquid_mesh(), true)
	_flame_mm = _make_mm(_flame_mesh(), false)


func _make_mm(mesh: Mesh, colors: bool) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = colors
	mm.mesh = mesh
	mm.instance_count = MAX_POINTS
	mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.top_level = true
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mm


func _liquid_mesh() -> Mesh:
	var pm := PlaneMesh.new()
	pm.size = Vector2(1.0, 1.0)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1, 1, 1, 1)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.2
	pm.material = m
	return pm


func _flame_mesh() -> Mesh:
	var cone := CylinderMesh.new()
	cone.top_radius = 0.02
	cone.bottom_radius = 0.2
	cone.height = 0.75
	cone.radial_segments = 6
	cone.rings = 1
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.55, 0.12)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cone.material = m
	return cone


## Farbe eines Flecks: nass (Benzin dunkel, Alkohol hell), brennend, Ruß.
static func liquid_color(kind: int, state: int, age: float) -> Color:
	if state == State.BURNING:
		return Color(0.35, 0.12, 0.02, 0.9)
	if state == State.BURNT:
		return Color(0.02, 0.02, 0.02, 0.75 * clampf(1.0 - age / SCORCH_LIFE, 0.0, 1.0))
	if kind == Kind.FUEL:
		return Color(0.07, 0.06, 0.04, 0.88)
	return Color(0.72, 0.82, 0.92, 0.5)


func _physics_process(delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as PlayerController
	if player != null and not Game.input_blocked() and not player.is_dead():
		if Input.is_action_pressed("pour_fuel"):
			_pour(player, Kind.FUEL)
		elif Input.is_action_pressed("pour_alcohol"):
			_pour(player, Kind.ALCOHOL)
		if Input.is_action_just_pressed("ignite"):
			if ignite_at(player.global_position, IGNITE_RADIUS, true) == 0:
				Game.show_hint("Keine Spur in Reichweite", 1.0)
	_hint_t = maxf(0.0, _hint_t - delta)
	_tick(delta, player)
	_update_visuals(delta)


# ------------------------------------------------------------
# Gießen
# ------------------------------------------------------------

func _pour(player: PlayerController, kind: int) -> void:
	if _pour_kind != kind or _pour_left <= 0.0:
		if not _take_container(kind):
			if _hint_t <= 0.0:
				_hint_t = 1.5
				Game.show_hint("Kein %s im Inventar" % ("Benzin" if kind == Kind.FUEL else "Schnaps"), 1.2)
			return
		_pour_kind = kind
		_pour_left = FUEL_RANGE_M if kind == Kind.FUEL else ALCOHOL_RANGE_M
		_last_pour = Vector3.INF
		Game.show_hint("%s ausgeschüttet — zum Legen laufen" % (
			"Benzin" if kind == Kind.FUEL else "Schnaps"), 1.4)
	var ground := _ground_at(player.global_position)
	if ground == Vector3.INF:
		return
	if _last_pour == Vector3.INF:
		_add_point(ground, kind)
		_last_pour = ground
		return
	var d := ground.distance_to(_last_pour)
	if d < SPACING:
		return
	var steps := int(d / SPACING)
	for s in range(1, steps + 1):
		if _pour_left <= 0.0:
			break
		_add_point(_last_pour.lerp(ground, float(s) / float(steps)), kind)
		_pour_left -= SPACING
	_last_pour = ground


func _take_container(kind: int) -> bool:
	var id := FUEL_ITEM if kind == Kind.FUEL else ALCOHOL_ITEM
	return Game.remove_good(id, 1) >= 1


func _ground_at(p: Vector3) -> Vector3:
	_ray.from = p + Vector3(0, 0.6, 0)
	_ray.to = p - Vector3(0, 1.6, 0)
	var hit := get_world_3d().direct_space_state.intersect_ray(_ray)
	if hit.is_empty():
		return Vector3.INF
	return hit["position"]


func _add_point(p: Vector3, kind: int) -> int:
	var i := _next
	_next = (_next + 1) % MAX_POINTS
	_pos[i] = p + Vector3(0, 0.025, 0)
	_kind[i] = kind
	_state[i] = State.WET
	_delay[i] = 0.0
	_burn[i] = 0.0
	_spread_cd[i] = 0.0
	_age[i] = 0.0
	return i


# ------------------------------------------------------------
# Zünden + Brennen
# ------------------------------------------------------------

## Alle nassen Punkte im Umkreis zünden. Liefert die Anzahl.
func ignite_at(pos: Vector3, radius: float, by_player: bool = true) -> int:
	var n := 0
	for i in MAX_POINTS:
		if _state[i] == State.WET and _pos[i].distance_to(pos) <= radius:
			_ignite_point(i)
			n += 1
	if n > 0:
		_ignitions += 1
		_by_player = by_player
		Sound.play_3d("ignite", pos, -4.0, 45.0)
		Game.emit_danger(pos, false)
		if by_player:
			Game.add_crime(HEAT, pos, "arson")
	return n


func _ignite_point(i: int) -> void:
	_state[i] = State.BURNING
	_burn[i] = FUEL_BURN_S if _kind[i] == Kind.FUEL else ALCOHOL_BURN_S
	_delay[i] = 0.0
	_spread_cd[i] = SPREAD_CD
	_schedule_neighbors(i)   # Kette: jeder Punkt steckt seine Nachbarn sofort an


## Nasse Nachbarn mit Zündverzögerung versehen (SPACING / Ausbreitungs-Tempo).
func _schedule_neighbors(i: int) -> void:
	var speed := FUEL_SPREAD if _kind[i] == Kind.FUEL else ALCOHOL_SPREAD
	var p := _pos[i]
	for j in MAX_POINTS:
		if _state[j] == State.WET and _delay[j] <= 0.0 and _pos[j].distance_to(p) <= LINK_DIST:
			_delay[j] = SPACING / speed


## Regelmäßiger Nach-Scan (fängt später daneben gegossene Punkte ab).
func _spread(i: int) -> void:
	_spread_cd[i] -= _dt
	if _spread_cd[i] > 0.0:
		return
	_spread_cd[i] = SPREAD_CD
	_schedule_neighbors(i)


func _burn_damage(i: int, player: PlayerController) -> void:
	var p := _pos[i]
	var reach := DAMAGE_RADIUS + 0.35   # + Kapselradius der Figuren
	for n in get_tree().get_nodes_in_group("npc"):
		var npc := n as Node3D
		if npc == null or not npc.has_method("apply_damage"):
			continue
		if npc.global_position.distance_to(p) <= reach:
			NpcDummy.attacker_is_player = _by_player
			npc.call("apply_damage", DAMAGE_PER_TICK, p + Vector3.UP * 0.5, Vector3.UP, "fire", false)
			NpcDummy.attacker_is_player = false
	if player != null and player.global_position.distance_to(p) <= reach:
		player.apply_damage(DAMAGE_PER_TICK, p + Vector3.UP * 0.5, Vector3.UP, "fire", false)


var _dt: float = 0.0

func _tick(delta: float, player: PlayerController) -> void:
	_dt = delta
	_dmg_t -= delta
	var do_dmg := _dmg_t <= 0.0
	if do_dmg:
		_dmg_t += DAMAGE_TICK
	var burning := 0
	var nearest := INF
	for i in MAX_POINTS:
		match _state[i]:
			State.WET:
				if _delay[i] > 0.0:
					_delay[i] -= delta
					if _delay[i] <= 0.0:
						_ignite_point(i)
			State.BURNING:
				burning += 1
				_burn[i] -= delta
				_spread(i)
				if do_dmg:
					_burn_damage(i, player)
				if _burn[i] <= 0.0:
					_state[i] = State.BURNT
					_age[i] = 0.0
				elif player != null:
					nearest = minf(nearest, _pos[i].distance_to(player.global_position))
			State.BURNT:
				_age[i] += delta
				if _age[i] >= SCORCH_LIFE:
					_state[i] = State.FREE
	# Knistern, solange es in der Nähe brennt.
	if burning > 0 and nearest < 25.0:
		_crackle_t -= delta
		if _crackle_t <= 0.0:
			_crackle_t = 1.0
			Sound.play_3d("fire_crackle", player.global_position, -10.0, 30.0)
	else:
		_crackle_t = 0.0
	# Weit entfernte Punkte freigeben (alle 2 s).
	_cull_t -= delta
	if _cull_t <= 0.0 and player != null:
		_cull_t = 2.0
		for i in MAX_POINTS:
			if _state[i] != State.FREE and _state[i] != State.BURNING \
					and _pos[i].distance_to(player.global_position) > DESPAWN_DIST:
				_state[i] = State.FREE


# ------------------------------------------------------------
# Löschen
# ------------------------------------------------------------

## Punkte im Umkreis löschen (PeeSystem, Löschwasser). Liefert die Anzahl.
func take_water_at(pos: Vector3, _amount: float = 1.0) -> int:
	var n := 0
	for i in MAX_POINTS:
		if (_state[i] == State.BURNING or _state[i] == State.WET) \
				and _pos[i].distance_to(pos) <= WATER_RADIUS:
			_state[i] = State.WET
			_delay[i] = 0.0
			_burn[i] = 0.0
			n += 1
	return n


## Ohne Ortsangabe: um den Spieler löschen.
func take_water(amount: float = 1.0) -> int:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return 0
	return take_water_at(player.global_position, amount)


func _update_visuals(delta: float) -> void:
	_t += delta
	var liq := 0
	var flames := 0
	for i in MAX_POINTS:
		var st := _state[i]
		if st == State.FREE:
			continue
		_liquid_mm.set_instance_transform(liq,
			Transform3D(Basis().scaled(Vector3(SPOT, 1.0, SPOT)), _pos[i]))
		_liquid_mm.set_instance_color(liq, liquid_color(_kind[i], st, _age[i]))
		liq += 1
		if st == State.BURNING:
			var s := 1.0 if _kind[i] == Kind.FUEL else 0.7
			var f := (0.75 + 0.3 * sin(_t * 13.0 + float(i) * 1.7)) * s
			_flame_mm.set_instance_transform(flames,
				Transform3D(Basis().scaled(Vector3(s, f, s)), _pos[i] + Vector3(0, 0.375 * f, 0)))
			flames += 1
	_liquid_mm.visible_instance_count = liq
	_flame_mm.visible_instance_count = flames


# ------------------------------------------------------------
# Test-/Skript-API
# ------------------------------------------------------------

## Spur aus Punkten legen (Tests, Skripte). Liefert die Anzahl.
func lay_trail(points: PackedVector3Array, kind: int) -> int:
	for p in points:
		_add_point(p, kind)
	return points.size()


func point_count() -> int:
	var n := 0
	for i in MAX_POINTS:
		if _state[i] != State.FREE:
			n += 1
	return n


func count_state(state: int) -> int:
	var n := 0
	for i in MAX_POINTS:
		if _state[i] == state:
			n += 1
	return n


func burning_count() -> int:
	return count_state(State.BURNING)


## Index des belegten Punkts, der `pos` am nächsten liegt (-1 = keiner).
func nearest(pos: Vector3) -> int:
	var best := -1
	var best_d := INF
	for i in MAX_POINTS:
		if _state[i] == State.FREE:
			continue
		var d := _pos[i].distance_squared_to(pos)
		if d < best_d:
			best_d = d
			best = i
	return best


func state_at(i: int) -> int:
	return _state[i]


func kind_at(i: int) -> int:
	return _kind[i]


func pos_at(i: int) -> Vector3:
	return _pos[i]


func ignition_count() -> int:
	return _ignitions


func clear() -> void:
	for i in MAX_POINTS:
		_state[i] = State.FREE
	_next = 0
	_pour_left = 0.0
	_pour_kind = -1
	_last_pour = Vector3.INF
	_update_visuals(0.0)


## Simulation ohne Rendern vorspulen (Tests).
func advance(seconds: float, step: float = 0.05) -> void:
	var player := get_tree().get_first_node_in_group("player") as PlayerController
	var t := 0.0
	while t < seconds:
		_tick(step, player)
		t += step
