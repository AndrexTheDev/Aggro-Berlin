extends Node
## ============================================================
## script_load_check — lädt jede GDScript-Datei einmal (Phase 87)
## ------------------------------------------------------------
## Meldet alle Skripte, die nicht kompilieren. Die eigentliche
## Compiler-Meldung (Parse Error, nicht deklarierter Bezeichner …) steht
## dabei im Engine-Log; der CI-Schritt liest sie heraus und schreibt sie
## als Annotation. So ist ein Compiler-Fehler sofort sichtbar, statt sich
## erst über leere Texte oder einen Timeout zu äußern.
##
## Läuft als Szene (nicht --script): nur im Szenen-Modus sind die
## Autoloads (Game, Sound, …) als Bezeichner registriert. Im --script-
## Modus meldet der Compiler für jedes Skript, das einen Autoload benutzt,
## "Identifier not found" — das sind reine Fehlalarme.
## Start: godot --headless --path . res://tests/script_load_check.tscn
## ============================================================

const DIRS := ["res://scripts", "res://tests"]


func _ready() -> void:
	var files: Array[String] = []
	for d in DIRS:
		_collect(d, files)
	files.sort()
	var bad: Array[String] = []
	for p in files:
		var s: Variant = ResourceLoader.load(p)
		if s == null or not (s is GDScript) or not (s as GDScript).can_instantiate():
			bad.append(p)
	print("[SCRIPTCHECK] %d Dateien geprüft, %d fehlerhaft" % [files.size(), bad.size()])
	for p in bad:
		print("[SCRIPTCHECK] FEHLER: ", p)
	get_tree().quit(0 if bad.is_empty() else 1)


func _collect(dir_path: String, out: Array[String]) -> void:
	var d := DirAccess.open(dir_path)
	if d == null:
		return
	for sub in d.get_directories():
		_collect(dir_path.path_join(sub), out)
	for f in d.get_files():
		if f.ends_with(".gd"):
			out.append(dir_path.path_join(f))
