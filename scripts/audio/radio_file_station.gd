class_name RadioFileStation
extends RefCounted
## ============================================================
## RadioFileStation — Sender für eigene Audiodateien (Phase 86)
## ------------------------------------------------------------
## Scannt einen Ordner nach MP3/OGG/WAV und lädt die Dateien zur Laufzeit
## (kein Godot-Import nötig). Standardordner: user://radio
## (z. B. %APPDATA%/Godot/app_userdata/<Projekt>/radio unter Windows).
## Zusätzlich werden importierte Dateien aus res://music gelesen.
## ============================================================

const EXT := ["mp3", "ogg", "wav"]
const DEFAULT_DIR := "user://radio"
const PROJECT_DIR := "res://music"


## Alle Audiodateien eines Ordners, sortiert nach Namen.
static func scan(dir_path: String = DEFAULT_DIR) -> Array[String]:
	var out: Array[String] = []
	var d := DirAccess.open(dir_path)
	if d == null:
		return out
	for f in d.get_files():
		if f.begins_with("."):
			continue
		if f.get_extension().to_lower() in EXT:
			out.append(dir_path.path_join(f))
	out.sort()
	return out


## Alle Audiodateien aus beiden Standardordnern.
static func scan_all() -> Array[String]:
	var out := scan(DEFAULT_DIR)
	out.append_array(scan(PROJECT_DIR))
	return out


## Lädt eine Datei als Stream (oder null, wenn das Format nicht lesbar ist).
static func load_stream(path: String) -> AudioStream:
	if path.begins_with("res://"):
		if ResourceLoader.exists(path):
			return load(path) as AudioStream
		return null
	match path.get_extension().to_lower():
		"mp3":
			return _load_runtime(AudioStreamMP3, path)
		"ogg":
			return _load_runtime(AudioStreamOggVorbis, path)
		"wav":
			return _load_runtime(AudioStreamWAV, path)
	return null


## Ruft die statische Ladefunktion einer Stream-Klasse über eine Instanz auf
## (so bleibt der Code auch lauffähig, wenn eine Engine-Version sie nicht hat).
static func _load_runtime(stream_class: Variant, path: String) -> AudioStream:
	var probe: Object = stream_class.new()
	if probe.has_method("load_from_file"):
		return probe.call("load_from_file", path) as AudioStream
	return null
