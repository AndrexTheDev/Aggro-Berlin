extends SceneTree
## ============================================================
## script_load_check — lädt jede GDScript-Datei einmal (Phase 87)
## ------------------------------------------------------------
## Meldet alle Skripte, die nicht kompilieren. Die eigentliche
## Compiler-Meldung (Parse Error, nicht deklarierter Bezeichner …) steht
## dabei im Engine-Log; der CI-Schritt liest sie heraus und schreibt sie
## als Annotation. So ist ein Compiler-Fehler sofort sichtbar, statt sich
## erst über leere Texte oder einen Timeout zu äußern.
## Start: godot --headless --path . --script res://tests/script_load_check.gd
## ============================================================

const DIRS := ["res://scripts", "res://tests"]


func _init() -> void:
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
	quit(0 if bad.is_empty() else 1)


func _collect(dir_path: String, out: Array[String]) -> void:
	var d := DirAccess.open(dir_path)
	if d == null:
		return
	for sub in d.get_directories():
		_collect(dir_path.path_join(sub), out)
	for f in d.get_files():
		if f.ends_with(".gd"):
			out.append(dir_path.path_join(f))
