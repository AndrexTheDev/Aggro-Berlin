extends Node
## ============================================================
## Sound — HL2-Audio-Autoload (Phase 38)
## ------------------------------------------------------------
## Erzeugt beim Start alle Clips lokal (SoundLib) und spielt sie
## 3D (positional) oder 2D (UI) ab. Gepoolte Player: max. 10
## gleichzeitige Clips; danach werden neue Sounds verworfen
## (keine Audio-Überladung). Player auto-free über `finished`.
## PERFORMANCE: keine Dateien, keine Imports, keine Lizenzfragen;
## ~120 KB PCM einmalig; 1 Alloc pro Wiedergabe (Ereignis, kein
## Hot-Path).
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
## Phase 40: globaler Mindestabstand zwischen zwei Panik-Schreien.
## Bei einer Massenpanik füllen 200 NPCs sonst den Clip-Pool; der
## HL2/GTA-Stil ist "Einzel-Schrei trägt die Szene".
const SCREAM_COOLDOWN_S := 1.5

var _streams: Dictionary = {}
var _live: int = 0
## Diagnose/Test: Wiedergaben pro Clip-ID (Debug-Zähler, kein Hot-Path).
var _play_counts: Dictionary = {}
## Phase 40: nächster erlaubter Schrei (usec); 0 = sofort erlaubt.
var _scream_next_usec: int = 0


func _ready() -> void:
	_streams = SoundLib.build_all()
	print("[Sound] %d prozedurale Clips erzeugt (SoundLib, 22050 Hz mono)" % _streams.size())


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
