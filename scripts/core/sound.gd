extends Node
## ============================================================
## Sound — HL2-Audio-Autoload (Phase 38)
## ------------------------------------------------------------
## Erzeugt beim Start alle Clips lokal (SoundLib) und spielt sie
## 3D (positional) oder 2D (UI) ab. Gepoolte Player: max. 10
## gleichzeitige Clips; danach werden neue Sounds verworfen
## (keine Audio-Überladung). Player auto-free über `finished`.
## PERFORMANCE: keine Dateien, keine Imports, keine Lizenzfragen;
## ~300 KB PCM einmalig; 1 Alloc pro Wiedergabe (Ereignis, kein
## Hot-Path).
## ------------------------------------------------------------
## Phase 87 (Audio): Dauerschall (Motor, Sirene) läuft über attach_loop():
## ein loopender AudioStreamPlayer3D als Kind des Fahrzeugs, mit eigenem
## Budget (MAX_LOOPS) und Vorrang für Sirenen/Spielermotor. Dazu die
## Ereignis-Sounds Hupe, Reifen, Türen, Nachladen, leerer Abzug, U-Bahn-
## Türen und Nahkampf-Hieb.
## ============================================================

const MAX_PLAYERS := 10
const FOOTSTEP_DB := -6.0
const SHOT_DB := -2.0
const EXPLOSION_DB := 2.0
const DEFAULT_DB := -3.0
const SCREAM_DB := -2.0
const UI_DB := -14.0   # Phase 42: Button-Tick (dezent, nicht mit Schüssen verwechselbar)
const COIN_DB := -8.0        # Phase 42 (Audio): Geld eingegangen
const REGISTER_DB := -10.0   # Phase 42 (Audio): Kauf quittiert
const MISSION_PASS_DB := -3.0  # Phase 42 (Audio): Auftrag erledigt (voll hörbar)
const SPLASH_DB := -5.0        # Phase 61 (Komfort-Audio): Wassereintritt
const UW_EXPLOSION_DB := 0.0   # Phase 61 (Komfort-Audio): Unterwasser-Detonation
const THROW_DB := -8.0         # Phase 61 (Komfort-Audio): Granatenwurf-Whoosh
const TINNITUS_DB := -18.0     # Phase 69 (Rausch): Ohrenklingeln (leise, aber hörbar)
const BREATH_DB := -22.0       # Phase 69 (Rausch): Atem (Sedativa/Kater)
## Phase 87 (Audio): Dauerschall-Budget + Ereignis-Pegel.
const MAX_LOOPS := 8
const LOOP_DB := -9.0
const HORN_DB := -3.0
const SKID_DB := -7.0
const DOOR_DB := -8.0
const RELOAD_DB := -9.0
const EMPTY_DB := -10.0
const TRAIN_DOOR_DB := -4.0
const SWING_DB := -7.0
## Phase 40: globaler Mindestabstand zwischen zwei Panik-Schreien.
## Bei einer Massenpanik füllen 200 NPCs sonst den Clip-Pool; der
## HL2/GTA-Stil ist "Einzel-Schrei trägt die Szene".
const SCREAM_COOLDOWN_S := 1.5
## Acoustic-space routing: reserve collision layer 21 for room Areas and
## include it in every spatial player. Listener geometry uses player layer 2.
const ACOUSTIC_AREA_LAYER := 1 << 20
const PLAYER_COLLISION_LAYER := 1 << 1
const EXTERIOR_BUS := "ExteriorSFX"
const INTERIOR_BUS := "InteriorSFX"
const INTERIOR_REVERB_BUS := "InteriorReverb"
const EXTERIOR_MUFFLED_DB := -5.0
const EXTERIOR_MUFFLED_HZ := 2100.0
const ROOM_CROSSFADE_S := 0.4

var _streams: Dictionary = {}
var _live: int = 0
## Phase 87: aktive Dauerschall-Player: {player, priority}.
var _loops: Array = []
## Diagnose/Test: Wiedergaben pro Clip-ID (Debug-Zähler, kein Hot-Path).
var _play_counts: Dictionary = {}
## Phase 40: nächster erlaubter Schrei (usec); 0 = sofort erlaubt.
var _scream_next_usec: int = 0
var _exterior_filter: AudioEffectLowPassFilter = null
var _listener_rooms: Dictionary = {}
var _exterior_snapshot := 0.0
var _snapshot_tween: Tween


func _ready() -> void:
	_streams = SoundLib.build_all()
	_ensure_acoustic_buses()
	print("[Sound] %d prozedurale Clips erzeugt (SoundLib, 22050 Hz mono)" % _streams.size())


func _process(_delta: float) -> void:
	# Prune rooms that were streamed/despawned while the listener was inside.
	var pruned := false
	for room_id in _listener_rooms.keys():
		var room_ref: Variant = _listener_rooms[room_id]
		var room: Variant = room_ref.get_ref() if room_ref is WeakRef else null
		if not is_instance_valid(room):
			_listener_rooms.erase(room_id)
			pruned = true
	if pruned and _listener_rooms.is_empty():
		_set_exterior_snapshot(0.0)


func _ensure_acoustic_buses() -> void:
	_ensure_bus(EXTERIOR_BUS)
	_ensure_bus(INTERIOR_BUS)
	_ensure_bus(INTERIOR_REVERB_BUS)
	var exterior_idx := AudioServer.get_bus_index(EXTERIOR_BUS)
	var interior_idx := AudioServer.get_bus_index(INTERIOR_BUS)
	var reverb_idx := AudioServer.get_bus_index(INTERIOR_REVERB_BUS)
	AudioServer.set_bus_send(exterior_idx, "Master")
	AudioServer.set_bus_send(interior_idx, "Master")
	AudioServer.set_bus_send(reverb_idx, "Master")
	_exterior_filter = (
		_find_or_add_effect(exterior_idx, AudioEffectLowPassFilter.new()) as AudioEffectLowPassFilter
	)
	_exterior_filter.cutoff_hz = 20000.0
	_exterior_filter.resonance = 0.0
	var reverb := _find_or_add_effect(reverb_idx, AudioEffectReverb.new()) as AudioEffectReverb
	reverb.room_size = 0.78
	reverb.damping = 0.48
	reverb.predelay_msec = 32.0
	reverb.dry = 0.0
	reverb.wet = 1.0


func _ensure_bus(bus_name: String) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0:
		idx = AudioServer.bus_count
		AudioServer.add_bus(idx)
		AudioServer.set_bus_name(idx, bus_name)
	AudioServer.set_bus_send(idx, "Master")


func _find_or_add_effect(bus_idx: int, effect: AudioEffect) -> AudioEffect:
	for i in AudioServer.get_bus_effect_count(bus_idx):
		var existing := AudioServer.get_bus_effect(bus_idx, i)
		if existing.get_class() == effect.get_class():
			return existing
	AudioServer.add_bus_effect(bus_idx, effect)
	return effect


## Connect a streamed/authored room volume to the single player listener mix.
func register_acoustic_space(area: Area3D) -> void:
	if area == null or not is_instance_valid(area) or area.has_meta("acoustic_space_registered"):
		return
	area.set_meta("acoustic_space_registered", true)
	area.body_entered.connect(_on_room_body_entered.bind(area))
	area.body_exited.connect(_on_room_body_exited.bind(area))
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player != null and area.overlaps_body(player):
		_on_room_body_entered(player, area)


func _on_room_body_entered(body: Node3D, area: Area3D) -> void:
	if body == null or not body.is_in_group("player") or area == null:
		return
	_listener_rooms[area.get_instance_id()] = weakref(area)
	_set_exterior_snapshot(1.0)


func _on_room_body_exited(body: Node3D, area: Area3D) -> void:
	if body == null or not body.is_in_group("player") or area == null:
		return
	_listener_rooms.erase(area.get_instance_id())
	if _listener_rooms.is_empty():
		_set_exterior_snapshot(0.0)


func _set_exterior_snapshot(amount: float) -> void:
	var target := clampf(amount, 0.0, 1.0)
	if _snapshot_tween != null and _snapshot_tween.is_running():
		_snapshot_tween.kill()
	_snapshot_tween = create_tween()
	_snapshot_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_snapshot_tween.tween_method(
		_apply_exterior_snapshot, _exterior_snapshot, target, ROOM_CROSSFADE_S
	)


func _apply_exterior_snapshot(amount: float) -> void:
	_exterior_snapshot = clampf(amount, 0.0, 1.0)
	var idx := AudioServer.get_bus_index(EXTERIOR_BUS)
	if idx < 0 or _exterior_filter == null:
		return
	_exterior_filter.cutoff_hz = lerpf(20000.0, EXTERIOR_MUFFLED_HZ, _exterior_snapshot)
	AudioServer.set_bus_volume_db(idx, lerpf(0.0, EXTERIOR_MUFFLED_DB, _exterior_snapshot))


func is_listener_indoors() -> bool:
	return not _listener_rooms.is_empty()


func get_acoustic_area_mask() -> int:
	return ACOUSTIC_AREA_LAYER



func get_stream(id: String) -> AudioStreamWAV:
	return _streams.get(id, null)


## Phase 42: UI-Feedback-Tick (Pause-Menü öffnen/schließen, KiezFon auf/zu).
func play_ui() -> void:
	play_2d("ui_click", UI_DB)


## Phase 42 (Audio): Geld eingegangen (Auftragsbelohnung/Verkauf).
func play_coin() -> void:
	play_2d("coin_in", COIN_DB)


## Phase 42 (Audio): Kauf quittiert (POI/Ammu-Nation/Börse).
func play_purchase() -> void:
	play_2d("register", REGISTER_DB)


## Phase 42 (Audio): Auftrag erledigt — Erfolgs-Dreiklang (GTA-artig).
func play_mission_pass() -> void:
	play_2d("mission_pass", MISSION_PASS_DB)


## Phase 61 (Komfort-Audio): Wassereintritt (Schwimmen P13).
func play_splash(pos: Vector3) -> void:
	play_3d("splash", pos, SPLASH_DB)


## Phase 61 (Komfort-Audio): gedämpfte Unterwasser-Detonation.
func play_explosion_underwater(pos: Vector3) -> void:
	play_3d("explosion_underwater", pos, UW_EXPLOSION_DB)


## Phase 61 (Komfort-Audio): Granatenwurf (P14-Granatensystem).
func play_grenade_throw(pos: Vector3) -> void:
	play_3d("grenade_throw", pos, THROW_DB)


## Phase 69 (Rausch): Herzschlag (2D, Lautstärke nach Stimulanz-Level).
func play_heartbeat(db: float = -10.0) -> void:
	play_2d("heartbeat", db)


## Phase 69 (Rausch): Tinnitus bei Mischrausch/Kater.
func play_tinnitus() -> void:
	play_2d("tinnitus", TINNITUS_DB)


## Phase 69 (Rausch): Atem (2D, leise).
func play_breath(db: float = BREATH_DB) -> void:
	play_2d("breath", db)


## ------------------------------------------------------------
## Phase 87 (Audio): Dauerschall (Motor, Sirene)
## ------------------------------------------------------------

## Hängt einen loopenden 3D-Player an `target` (Fahrzeug). Der Player ist
## ein Kind von target und wird mit ihm freigegeben. Budget: MAX_LOOPS.
## priority = true (Sirene, Spielermotor) verdrängt den entferntesten
## nicht-prioritären Loop; ohne Platz liefert die Funktion null — der
## Aufrufer versucht es später erneut (VehicleAudio).
func attach_loop(id: String, target: Node3D, db: float = LOOP_DB,
		max_distance: float = 70.0, priority: bool = false) -> AudioStreamPlayer3D:
	var s := get_stream(id)
	if s == null or target == null or not is_instance_valid(target) or not target.is_inside_tree():
		return null
	_prune_loops()
	if _loops.size() >= MAX_LOOPS:
		if not priority:
			return null
		var victim: Variant = _farthest_loop(target.global_position)
		if victim == null:
			return null
		detach_loop(victim)
	var p := AudioStreamPlayer3D.new()
	p.stream = s
	p.volume_db = db
	p.max_db = 20.0
	p.unit_size = 6.0
	p.max_distance = max_distance
	p.bus = EXTERIOR_BUS
	p.area_mask = ACOUSTIC_AREA_LAYER
	p.add_to_group("sound_loop")
	target.add_child(p)
	p.position = Vector3.ZERO
	p.play()
	_loops.append({"player": p, "priority": priority})
	return p


## Beendet einen Dauerschall-Player (darf schon freigegeben sein).
func detach_loop(player: Variant) -> void:
	_prune_loops()
	if not is_instance_valid(player):
		return
	for i in range(_loops.size() - 1, -1, -1):
		if _loops[i].get("player") == player:
			_loops.remove_at(i)
	var p := player as AudioStreamPlayer3D
	if p != null:
		p.stop()
		p.queue_free()


## Beendet alle Dauerschall-Player unterhalb von `target` (Despawn/Pooling).
func stop_loops_for(target: Variant) -> void:
	_prune_loops()
	if not is_instance_valid(target):
		return
	var victims: Array = []
	for entry in _loops:
		var raw: Variant = entry.get("player")
		if is_instance_valid(raw) and (raw as Node).get_parent() == target:
			victims.append(raw)
	for v in victims:
		detach_loop(v)


## Anzahl aktiver Dauerschall-Player (Tests/Diagnose).
func get_loop_count() -> int:
	_prune_loops()
	return _loops.size()


func _prune_loops() -> void:
	for i in range(_loops.size() - 1, -1, -1):
		if not is_instance_valid(_loops[i].get("player")):
			_loops.remove_at(i)


## Entferntester nicht-prioritärer Loop (für die Verdrängung).
func _farthest_loop(from: Vector3) -> Variant:
	var best: Variant = null
	var best_d := -1.0
	for entry in _loops:
		if bool(entry.get("priority", false)):
			continue
		var raw: Variant = entry.get("player")
		if not is_instance_valid(raw):
			continue
		var p := raw as AudioStreamPlayer3D
		if p == null or not p.is_inside_tree():
			continue
		var d := p.global_position.distance_to(from)
		if d > best_d:
			best_d = d
			best = p
	return best


## ------------------------------------------------------------
## Phase 87 (Audio): Ereignis-Sounds
## ------------------------------------------------------------

func play_horn(pos: Vector3) -> void:
	play_3d("horn", pos, HORN_DB, 80.0)


## Reifenquietschen; intensity 0..1 skaliert die Lautstärke.
func play_tire_screech(pos: Vector3, intensity: float = 1.0) -> void:
	play_3d("tire_screech", pos, lerpf(SKID_DB - 8.0, SKID_DB, clampf(intensity, 0.0, 1.0)), 55.0)


## Fahrzeugtür auf/zu.
func play_door(pos: Vector3, opened: bool) -> void:
	play_3d("door_open" if opened else "door_close", pos, DOOR_DB, 40.0)


## Nachladen (eigene Waffe, daher 2D).
func play_reload() -> void:
	play_2d("reload", RELOAD_DB)


## Leerer Abzug (Klick).
func play_empty_click() -> void:
	play_2d("empty_click", EMPTY_DB)


## U-Bahn-/Tram-Türen: Piepen, Druckluft, Einrasten.
func play_train_door(pos: Vector3) -> void:
	play_3d("train_door", pos, TRAIN_DOOR_DB, 90.0)


## Nahkampf-Hieb (Whoosh).
func play_melee_swing(pos: Vector3) -> void:
	play_3d("melee_swing", pos, SWING_DB, 25.0)


## Boden-Collider eines CharacterBody3D via Slide-Kollisionen (Godot 4.7
## hat KEIN CharacterBody3D.get_floor_collider — geprüft gegen die Engine:
## Parse Error "Function \"get_floor_collider()\" not found in base self").
## Liefert den ersten Slide-Collider mit Normal.y ≥ 0.5 (Boden) oder null.
func floor_collider(body: CharacterBody3D) -> Object:
	var n := body.get_slide_collision_count()
	for i in n:
		var c := body.get_slide_collision(i)
		if c != null and c.get_normal().y >= 0.5:
			return c.get_collider()
	return null


## Fußschritt-Oberfläche eines Kolliders (HL2 $surfaceprop-Parität).
## Priorität: Meta-Tag "sound_surface" (WorldStreamer) > PhysikMaterial-
## Reibung (PhysicsMatLib-Umkehrmap) > "hard" (Asphalt/Beton-Fallback).
func surface_for(collider: Object) -> String:
	if collider == null:
		return "hard"
	if collider.has_meta("sound_surface"):
		return str(collider.get_meta("sound_surface"))
	var pm: Variant = collider.get("physics_material_override")
	if pm is PhysicsMaterial:
		return SoundLib.surface_for_friction((pm as PhysicsMaterial).friction)
	return "hard"


## Wiedergaben pro Clip (Diagnose/Tests). Duplikat, damit der Zähler
## intern konsistent bleibt.
func get_play_counts() -> Dictionary:
	return _play_counts.duplicate()


func play_3d(id: String, pos: Vector3, db: float = DEFAULT_DB, max_distance: float = 60.0) -> void:
	var s := get_stream(id)
	if s == null or _live >= MAX_PLAYERS:
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = s
	p.volume_db = db
	p.max_db = 30.0
	p.unit_size = 4.0
	p.max_distance = max_distance
	p.bus = EXTERIOR_BUS
	p.area_mask = ACOUSTIC_AREA_LAYER
	p.add_to_group("sound_fx")
	add_child(p)
	p.global_position = pos
	_live += 1
	_play_counts[id] = int(_play_counts.get(id, 0)) + 1
	p.finished.connect(func() -> void:
		_live -= 1
		p.queue_free())
	p.play()


func play_2d(id: String, db: float = DEFAULT_DB) -> void:
	var s := get_stream(id)
	if s == null or _live >= MAX_PLAYERS:
		return
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.volume_db = db
	p.process_mode = Node.PROCESS_MODE_ALWAYS   # UI-Ticks auch bei pausiertem Baum (Pause-Menü)
	add_child(p)
	_live += 1
	_play_counts[id] = int(_play_counts.get(id, 0)) + 1
	p.finished.connect(func() -> void:
		_live -= 1
		p.queue_free())
	p.play()


## Fußschritt je Oberfläche (Id-Mapping siehe SoundLib.footstep_id_for).
## HL2 trägt Schritte mit kleinem Radius (ambient); 30 m reichen über
## eine Straße, ohne dass die ganze Karte hörbar tropft.
func play_footstep(pos: Vector3, surface: String) -> void:
	play_3d(SoundLib.footstep_id_for(surface), pos, FOOTSTEP_DB, 30.0)


func play_shot(kind: String, pos: Vector3) -> void:
	var id := "shot_" + kind
	if not _streams.has(id):
		id = "shot_pistol"
	play_3d(id, pos, SHOT_DB)


func play_explosion(pos: Vector3) -> void:
	play_3d("explosion", pos, EXPLOSION_DB)


func play_ram(pos: Vector3) -> void:
	play_3d("ram", pos, SHOT_DB)


func play_land(pos: Vector3, strength: float = 1.0) -> void:
	play_3d("land", pos, lerpf(-9.0, -3.0, clampf(strength, 0.0, 1.5) / 1.5))


func play_flesh_hit(pos: Vector3) -> void:
	play_3d("flesh_hit", pos, DEFAULT_DB)


## Phase 40: Panik-Schrei eines Zivilisten. Globaler Cooldown (1,5 s);
## liefert true, wenn tatsächlich abgespielt wurde (sonst false) —
## die Rückgabe macht den Cooldown testbar.
func play_scream(pos: Vector3) -> bool:
	var now := Time.get_ticks_usec()
	if now < _scream_next_usec:
		return false
	_scream_next_usec = now + int(SCREAM_COOLDOWN_S * 1e6)
	play_3d("scream", pos, SCREAM_DB, 55.0)
	return true
