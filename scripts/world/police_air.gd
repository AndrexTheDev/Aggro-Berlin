class_name PoliceAir
extends Node
## ============================================================
## PoliceAir — Polizei-Luftraum-Manager (Phase 24)
## ------------------------------------------------------------
## Hört auf Game.wanted_changed: ab 3★ kreist 1 PoliceHeli über dem
## Spieler, ab 5★ zwei (GTA „usually two"). Rückzug bei <3★ oder
## Spieler in Transit / unter Wasser (GTA: geschlossener Raum).
## Abschuss → Respawn-Cooldown 20 s, dann Ersatz. Verwaltet max 2.
## ------------------------------------------------------------
## PERFORMANCE: 1 Node, 0,5-s-Tick (kein Per-Frame-Scan). Helis
## spawnen nur bei Bedarf, je ~4 Draw Calls. Keine Lichter/Partikel.
## ============================================================

var _helis: Array[PoliceHeli] = []
var _player: PlayerController = null
var _cooldown: float = 0.0
var _tick: float = 0.0
var _canvas: CanvasLayer = null
var _label: Label = null


func _ready() -> void:
	add_to_group("police_air")
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	Game.wanted_changed.connect(_on_wanted_changed)
	_build_hud()


func _build_hud() -> void:
	_canvas = CanvasLayer.new()
	_canvas.layer = 12
	add_child(_canvas)
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 15)
	_label.position = Vector2(20, 480)
	_label.modulate = Color(0.7, 0.8, 1.0)
	_label.visible = false
	_canvas.add_child(_label)


func _on_wanted_changed(level: int) -> void:
	if level < 3:
		for h in _helis:
			if is_instance_valid(h):
				h.retreat()
		_label.visible = false


func _process(delta: float) -> void:
	_tick += delta
	if _tick < 0.5:
		return
	_tick = 0.0
	_cooldown = maxf(0.0, _cooldown - 0.5)
	# Aufgeräumte Liste (abgestürzte/zurückgezogene Helis entfernen).
	for i in range(_helis.size() - 1, -1, -1):
		if not is_instance_valid(_helis[i]):
			_helis.remove_at(i)
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as PlayerController
	if _player == null:
		return
	var level := Game.wanted_level
	var want := PoliceHeliLib.should_deploy(level)
	# Rückzug bei geschlossenem Raum (Transit / unter Wasser — GTA-Rezept).
	var enclosed := Game.transit_riding or _player.is_underwater()
	if enclosed:
		want = 0
		for h in _helis:
			if is_instance_valid(h) and not h.is_retreating():
				h.retreat()
	if want == 0:
		_label.visible = false
		return
	# Auffüllen bis Soll-Anzahl (nur wenn Cooldown abgelaufen).
	var active := 0
	for h in _helis:
		if is_instance_valid(h) and not h.is_retreating() and not h.is_crashing():
			active += 1
	if active < want and _cooldown <= 0.0:
		_spawn_heli(active)
	_label.visible = true
	_label.text = "Polizei-Heli über dir (%d) — bewegen bricht den Ziel-Lock!" % active


func _spawn_heli(idx: int) -> void:
	var h := PoliceHeli.new()
	var host := get_tree().current_scene
	if host == null:
		host = get_parent()
	host.add_child(h)
	h.global_position = PoliceHeliLib.orbit_pos(_player.global_position, 0.0, idx) + Vector3(0, 20, 0)
	h.set_target(_player, idx)
	_helis.append(h)
	# Abschuss merken → Cooldown für Ersatz.
	h.tree_exiting.connect(_on_heli_lost)


func _on_heli_lost() -> void:
	_cooldown = PoliceHeliLib.RESPAWN_COOLDOWN


func get_heli_count() -> int:
	var n := 0
	for h in _helis:
		if is_instance_valid(h) and not h.is_retreating() and not h.is_crashing():
			n += 1
	return n


func get_helis() -> Array[PoliceHeli]:
	return _helis


## Test-Helfer: sofort deployen (ohne 0,5-s-Tick).
func force_deploy() -> void:
	_tick = 0.5
	_process(0.5)


## Test-Helfer: alle Helis entfernen + Cooldown zurücksetzen.
func force_clear() -> void:
	for h in _helis:
		if is_instance_valid(h):
			h.queue_free()
	_helis.clear()
	_cooldown = 0.0
