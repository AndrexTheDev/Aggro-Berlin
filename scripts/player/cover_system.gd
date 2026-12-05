class_name CoverSystem
extends Node
## ============================================================
## CoverSystem — Deckung nach kill.switch/Gears-Schule (Phase 14)
## ------------------------------------------------------------
## Mechanik-Soll (docs/PHASE14_RESEARCH.md):
##  * Knopfdruck zum In-Deckung-Gehen (kill.switch OCS)
##  * an der Wand entlanggleiten, niedrige Deckung = ducken
##  * Zielen = herauslehnen (Peek, genau), ohne Zielen = Blindfeuer
##    mit hoher Streuung
##  * Cover-to-Cover (Splinter Cell: Conviction)
##  * Übersteigen niedriger Deckung (Space)
##  * Deckung aus Kollision + Sichtblockade erkennen, kein Tagging
##  * VANQUISH-Lehre: Deckung ist zerstörbar. Stirbt die Wand aus
##    Phase 12, ist die Deckung weg -> Spieler steht frei.
## ------------------------------------------------------------
## PERFORMANCE: 3 Raycasts pro Abfrage, Abfrage nur alle 0.15 s
## (nicht pro Frame). Keine Nodes außer diesem Controller, keine
## Extra-Meshes. Deckung ist ein Zustand, kein Objekt.
## ============================================================

signal cover_entered(height: float)
signal cover_left(reason: String)
signal cover_destroyed

enum CoverHeight { NONE, LOW, HIGH }

const PROBE_DIST := 1.6          # so nah muss die Wand sein
const SNAP_DIST := 0.42           # Abstand Körper zur Wand
const LOW_COVER_MAX := 1.35       # darunter: ducken, drüberschießen
const CHECK_INTERVAL := 0.15   # nur für die HUD-Verfügbarkeit, nicht für den Tastendruck
const SLIDE_SPEED := 2.4
const PEEK_LEAN := 0.55           # seitliches Herauslehnen in Metern
const BLIND_SPREAD_MULT := 3.2    # Blindfeuer ist ungenau
const PEEK_SPREAD_MULT := 0.55    # angelehntes Zielen ist genauer
const SWITCH_DIST := 9.0          # Cover-to-Cover-Reichweite
const DESTROY_CHECK_INTERVAL := 0.2

var _player: PlayerController = null
var _in_cover: bool = false
var _height: int = CoverHeight.NONE
var _wall_normal: Vector3 = Vector3.ZERO
var _wall_point: Vector3 = Vector3.ZERO
var _cover_body: Node3D = null
var _cover_anchor: Vector3 = Vector3.ZERO
var _cover_h: float = 0.0
var _peeking: bool = false
var _check_timer: float = 0.0
var _destroy_timer: float = 0.0
var _probe: PhysicsRayQueryParameters3D = null
var _last_reason: String = ""


func setup(player: PlayerController) -> void:
	_player = player
	_probe = PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.ZERO, 1)
	_probe.exclude = [player.get_rid()]


func _physics_process(delta: float) -> void:
	if _player == null or Game.input_blocked():
		return
	if _in_cover:
		_destroy_timer -= delta
		if _destroy_timer <= 0.0:
			_destroy_timer = DESTROY_CHECK_INTERVAL
			_check_cover_alive()
		if Input.is_action_just_pressed("cover"):
			_try_switch_or_leave()
		return
	# Tastendruck JEDES Frame prüfen. Ein Takt-Gate davor würde
	# is_action_just_pressed verschlucken (nur im ersten Frame wahr).
	# Die teuren Rays laufen nur im Druck-Moment, nicht pro Frame.
	if Input.is_action_just_pressed("cover"):
		try_enter()


# ------------------------------------------------------------
# Deckung finden (Kollision + Sichtblockade, kein Tagging)
# ------------------------------------------------------------

## Sucht eine Wand in Blickrichtung und seitlich. Bevorzugt die
## Blickrichtung — wie Gears: man drückt gegen die Wand, die man ansieht.
func find_cover() -> Dictionary:
	var origin := _player.global_position + Vector3.UP * 1.1
	var fwd := -_player.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var right := _player.global_transform.basis.x
	var dirs := [fwd, right, -right, -fwd]
	# Zwei Tasthöhen: Brust (1,1 m) und Hüfte (0,55 m). Nur auf Brusthöhe
	# zu tasten würde eine 1-m-Mauer komplett übersehen.
	for h_probe in [1.1, 0.55]:
		var o := Vector3(origin.x, _player.global_position.y + float(h_probe), origin.z)
		for d in dirs:
			var hit := _cast(o, d, PROBE_DIST)
			if hit.is_empty():
				continue
			var n: Vector3 = hit["normal"]
			if absf(n.y) > 0.6:
				continue      # Boden/Dach ist keine Deckung
			var h := _measure_height(hit["position"], n)
			if h < 0.7:
				continue      # zu niedrig, deckt nichts
			return {
				"point": hit["position"],
				"normal": n,
				"height": h,
				"body": hit["collider"],
			}
	return {}


## Höhe der Deckung: von UNTEN nach OBEN tasten und die höchste
## blockierte Stufe merken. (Umgekehrt wäre es falsch: bei einer
## niedrigen Mauer ist die oberste Probe sofort frei und man würde
## sie für 2,6 m hoch halten.) 6 Strahlen, nur beim Andocken.
func _measure_height(at: Vector3, normal: Vector3) -> float:
	var base := Vector3(at.x, 0.0, at.z) + normal * 0.25
	var highest := 0.0
	for step in [0.6, 0.95, 1.3, 1.7, 2.2, 2.8]:
		var from := base + Vector3.UP * float(step)
		if not _cast(from, -normal, 0.6).is_empty():
			highest = float(step)
		elif highest > 0.0:
			break   # Oberkante gefunden, nicht weiter tasten
	return highest + 0.15 if highest > 0.0 else 0.0


func _cast(from: Vector3, dir: Vector3, dist: float) -> Dictionary:
	_probe.from = from
	_probe.to = from + dir * dist
	return _player.get_world_3d().direct_space_state.intersect_ray(_probe)


func try_enter() -> bool:
	var info := find_cover()
	if info.is_empty():
		Game.show_hint("Keine Deckung in Reichweite", 1.2)
		return false
	_wall_point = info["point"]
	_wall_normal = info["normal"]
	_cover_body = info["body"] as Node3D
	var h := float(info["height"])
	_cover_h = h
	_height = CoverHeight.LOW if h <= LOW_COVER_MAX else CoverHeight.HIGH
	_in_cover = true
	_peeking = false
	_snap_to_wall()
	# Anker merken: daran prüfen wir, ob die Wand noch steht (Phase 12).
	_cover_anchor = _wall_point
	_destroy_timer = DESTROY_CHECK_INTERVAL
	cover_entered.emit(h)
	Game.show_hint("In Deckung — Zielen zum Herauslehnen, Q wechseln/lösen, Space drüber", 2.8)
	return true


func _snap_to_wall() -> void:
	var flat := Vector3(_wall_normal.x, 0.0, _wall_normal.z).normalized()
	var target := Vector3(_wall_point.x, _player.global_position.y, _wall_point.z) + flat * SNAP_DIST
	_player.global_position = target
	_player.velocity = Vector3.ZERO
	# Blick von der Wand weg, damit man den Gegner sieht.
	var look := flat
	if look.length_squared() > 0.01:
		_player.look_at(_player.global_position + look, Vector3.UP)


## Entlang der Wand gleiten (A/D), ohne die Deckung zu verlassen.
func slide(delta: float) -> void:
	if not _in_cover:
		return
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if absf(input.x) < 0.1:
		return
	var flat := Vector3(_wall_normal.x, 0.0, _wall_normal.z).normalized()
	var along := flat.cross(Vector3.UP).normalized()
	var move := along * (input.x * SLIDE_SPEED * delta)
	# Nur gleiten, solange die Wand weitergeht.
	var probe_from := _player.global_position + Vector3.UP * 1.1 + move
	var hit := _cast(probe_from, -flat, SNAP_DIST + 0.35)
	if hit.is_empty():
		return
	_player.global_position += move
	_wall_point = hit["position"]
	_cover_anchor = _wall_point


## Herauslehnen beim Zielen: der Körper schiebt sich seitlich aus der
## Deckung, statt ganz herauszutreten (Soldier-of-Fortune-Prinzip).
func set_peeking(on: bool) -> void:
	_peeking = on and _in_cover


func get_lean_offset() -> Vector3:
	if not _in_cover or not _peeking:
		return Vector3.ZERO
	var flat := Vector3(_wall_normal.x, 0.0, _wall_normal.z).normalized()
	var along := flat.cross(Vector3.UP).normalized()
	return along * PEEK_LEAN


## Streuungs-Faktor für das Waffensystem.
func get_spread_multiplier() -> float:
	if not _in_cover:
		return 1.0
	return PEEK_SPREAD_MULT if _peeking else BLIND_SPREAD_MULT


## Cover-to-Cover: nächste Deckung in Blickrichtung anspringen.
func _try_switch_or_leave() -> void:
	var fwd := -_player.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var from := _player.global_position + Vector3.UP * 1.1
	# Erst weit suchen: gibt es eine Wand in Blickrichtung?
	var far := _cast(from, fwd, SWITCH_DIST)
	if not far.is_empty() and absf(Vector3(far["normal"]).y) < 0.6:
		var target: Vector3 = far["position"]
		if target.distance_to(_wall_point) > 1.5:
			_wall_point = target
			_wall_normal = far["normal"]
			_cover_body = far["collider"] as Node3D
			_snap_to_wall()
			_cover_anchor = _wall_point
			var h := _measure_height(_wall_point, _wall_normal)
			_cover_h = h
			_height = CoverHeight.LOW if h <= LOW_COVER_MAX else CoverHeight.HIGH
			Game.show_hint("Deckungswechsel", 1.0)
			return
	leave("manuell")


func leave(reason: String) -> void:
	if not _in_cover:
		return
	_in_cover = false
	_height = CoverHeight.NONE
	_peeking = false
	_cover_body = null
	_last_reason = reason
	cover_left.emit(reason)


## VANQUISH-Lehre: Deckung kann verschwinden. Wir prüfen die Wand an
## ihrem Anker neu — ist sie weg (zerschossen/eingestürzt), steht der
## Spieler frei und bekommt eine klare Meldung.
func _check_cover_alive() -> void:
	var probe_h := minf(1.1, maxf(0.3, _cover_h * 0.6))
	var from := Vector3(_cover_anchor.x, _player.global_position.y + probe_h, _cover_anchor.z) \
		+ _wall_normal * (SNAP_DIST + 0.3)
	var hit := _cast(from, -_wall_normal, SNAP_DIST + 0.6)
	if hit.is_empty():
		leave("zerstört")
		cover_destroyed.emit()
		Game.show_hint("Deckung zerstört — bewegen!", 2.2)
		Game.add_shake(0.2)
		return
	# Eingestürzte Strukturen haben keine Kollision mehr.
	if _cover_body != null and is_instance_valid(_cover_body):
		if _cover_body.has_method("is_collapsed") and bool(_cover_body.call("is_collapsed")):
			leave("zerstört")
			cover_destroyed.emit()
			Game.show_hint("Deckung eingestürzt — bewegen!", 2.2)


func is_in_cover() -> bool:
	return _in_cover


func is_low_cover() -> bool:
	return _in_cover and _height == CoverHeight.LOW


func is_peeking() -> bool:
	return _peeking


func get_cover_height() -> int:
	return _height


func get_last_leave_reason() -> String:
	return _last_reason


func get_wall_normal() -> Vector3:
	return _wall_normal
