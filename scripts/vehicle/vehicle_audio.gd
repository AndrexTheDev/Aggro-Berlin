class_name VehicleAudio
extends RefCounted
## ============================================================
## VehicleAudio — Dauerschall (Motor, Sirene) + Ereignis-Sounds eines
## Fahrzeugs (Phase 87).
## ------------------------------------------------------------
## Der Motor ist ein loopender 3D-Player am Fahrzeug: Tonhöhe = Drehzahl,
## Lautstärke = Last. Die Sirene ist ein zweiter Loop, Hupe und Reifen-
## quietschen werden nachgelegt, solange die Taste gehalten wird bzw.
## gerutscht wird, Türen sind einmalige Clips.
##
## Budget: Sound.attach_loop() begrenzt gleichzeitige Loops (MAX_LOOPS).
## Ohne Platz läuft das Fahrzeug stumm und versucht es nach RETRY_S erneut;
## Vorrang haben Sirenen und der Spielermotor (priority = true).
##
## Aufrufer: Fahrzeug ruft tick() je Physik-Frame, door() bei Ein-/Ausstieg
## und stop_all() bei Absturz, Aussteigen oder Despawn (Pooling!).
## ============================================================

const ENGINE_IDLE_DB := -17.0
const ENGINE_LOAD_DB := -7.0
const ENGINE_MIN_PITCH := 0.72
const ENGINE_MAX_PITCH := 2.15
const SIREN_DB := -5.0
const RETRY_S := 0.6
const HORN_RETRIGGER_S := 0.40
const SKID_RETRIGGER_S := 0.30

## Loop-Clip des Motors (engine_car, engine_bike, engine_tram, …).
var engine_id: String = "engine_car"
## Grund-Tonhöhe (LKW tiefer, Sportwagen höher).
var base_pitch: float = 1.0
## Vorrang im Loop-Budget (Spielermotor/Sirene true, Fähre z. B. false).
var priority: bool = true
## Hörweite des Motors in Metern.
var max_distance: float = 70.0

var _target: Node3D
var _engine: AudioStreamPlayer3D = null
var _siren: AudioStreamPlayer3D = null
var _retry: float = 0.0
var _horn_cd: float = 0.0
var _skid_cd: float = 0.0
var _engine_on: bool = false
var _siren_on: bool = false
var _skidding: bool = false
var _horn_count: int = 0
var _skid_count: int = 0
var _door_count: int = 0


func _init(target: Node3D, id: String = "engine_car") -> void:
	_target = target
	engine_id = id


## Drehzahl aus Tempo und Gas (4 Gänge): je Gang steigt die Drehzahl von
## 0,25 auf 1,0; im Stand heult der Motor mit dem Gas auf.
static func car_rpm(speed: float, throttle: float) -> float:
	var g := clampf(absf(speed) / 9.0, 0.0, 3.999)
	var frac := g - floorf(g)
	var geared := 0.25 + frac * 0.75
	return clampf(maxf(geared, 0.22 + 0.45 * absf(throttle)), 0.0, 1.0)


## Motor-Lauf: engine_on = Motor läuft (Fahrer drin bzw. KI fährt),
## rpm 0..1 = Drehzahl, load 0..1 = Last (Gas). Stumme Fahrzeuge geben
## ihren Loop-Slot sofort frei.
func tick(delta: float, engine_on: bool, rpm: float, load: float) -> void:
	_horn_cd = maxf(0.0, _horn_cd - delta)
	_skid_cd = maxf(0.0, _skid_cd - delta)
	_retry = maxf(0.0, _retry - delta)
	_engine_on = engine_on
	if not engine_on:
		_release_engine()
		return
	if not _loop_alive(_engine):
		_engine = null
		if _retry > 0.0:
			return
		_retry = RETRY_S
		_engine = Sound.attach_loop(engine_id, _target, ENGINE_IDLE_DB, max_distance, priority)
		if _engine == null:
			return
	_engine.pitch_scale = clampf(base_pitch * lerpf(ENGINE_MIN_PITCH, ENGINE_MAX_PITCH, clampf(rpm, 0.0, 1.0)), 0.3, 3.0)
	_engine.volume_db = lerpf(ENGINE_IDLE_DB, ENGINE_LOAD_DB, clampf(load, 0.0, 1.0))


## Hupe: solange gehalten, wird der Clip nachgelegt (HORN_RETRIGGER_S).
func horn(pressed: bool, _delta: float) -> void:
	if not pressed or _horn_cd > 0.0:
		return
	_horn_cd = HORN_RETRIGGER_S
	_horn_count += 1
	Sound.play_horn(_target.global_position)


## Reifenquietschen: solange gerutscht wird, den Clip nachlegen.
func skid(active: bool, intensity: float, _delta: float) -> void:
	_skidding = active
	if not active or _skid_cd > 0.0:
		return
	_skid_cd = SKID_RETRIGGER_S
	_skid_count += 1
	Sound.play_tire_screech(_target.global_position, intensity)


## Sirene (Polizei): zweiter Loop am Fahrzeug.
func siren(on: bool) -> void:
	_siren_on = on
	if not on:
		if _loop_alive(_siren):
			Sound.detach_loop(_siren)
		_siren = null
		return
	if _loop_alive(_siren):
		return
	_siren = null
	_siren = Sound.attach_loop("siren", _target, SIREN_DB, 160.0, true)


## Tür auf/zu (Ereignis).
func door(opened: bool) -> void:
	_door_count += 1
	Sound.play_door(_target.global_position, opened)


## Alles verstummen lassen (Aussteigen, Absturz, Despawn/Pooling).
func stop_all() -> void:
	_engine_on = false
	_siren_on = false
	_skidding = false
	_release_engine()
	if _loop_alive(_siren):
		Sound.detach_loop(_siren)
	_siren = null


## Status (Tests/Diagnose).
func is_engine_playing() -> bool:
	return _loop_alive(_engine)


func is_siren_playing() -> bool:
	return _loop_alive(_siren)


## Aktuelle Tonhöhe/Lautstärke des Motors (Tests/Diagnose; -1 = aus).
func get_engine_pitch() -> float:
	return _engine.pitch_scale if _loop_alive(_engine) else -1.0


func get_engine_db() -> float:
	return _engine.volume_db if _loop_alive(_engine) else -1.0


func is_engine_on() -> bool:
	return _engine_on


func is_siren_on() -> bool:
	return _siren_on


func is_skidding() -> bool:
	return _skidding


func horn_count() -> int:
	return _horn_count


func skid_count() -> int:
	return _skid_count


func door_count() -> int:
	return _door_count


func _release_engine() -> void:
	if _loop_alive(_engine):
		Sound.detach_loop(_engine)
	_engine = null


## Ein Loop zählt nur, solange sein Player lebt, im Baum hängt und läuft.
## Wird er verdrängt oder mit dem Fahrzeug freigegeben, fordert tick() neu an.
func _loop_alive(p: AudioStreamPlayer3D) -> bool:
	return p != null and is_instance_valid(p) and p.is_inside_tree() and p.playing
