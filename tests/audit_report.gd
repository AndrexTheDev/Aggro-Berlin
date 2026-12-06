extends RefCounted
## ============================================================
## AuditReport — gemeinsamer Befund-Sammler aller Audit-Module (Phase 42)
## ------------------------------------------------------------
## Jeder Befund:
##   sev    : "ERROR" (bricht die Determinismus-/Integritäts-Garantie) oder
##            "WARN"  (verdächtig, aber spielbar)
##   area   : Bereich (Szenen/Signale, Animation, Shader, Navigation, …)
##   path   : betroffene Datei / Ressource / Node
##   value  : Messwert (optional, leer wenn n/a)
##   cause  : konkrete Ursache + Handlungsempfehlung
##   module : Audit-Modul, das den Befund erzeugt hat
## ============================================================

var errors: Array[Dictionary] = []
var warnings: Array[Dictionary] = []
var _module_hits: Dictionary = {}   # module -> {"errors": int, "warnings": int}
var _current_module: String = ""


func module_start(name: String) -> void:
	_current_module = name
	_module_hits[name] = {"errors": 0, "warnings": 0}


func error(area: String, path: String, value: String, cause: String) -> void:
	_add("ERROR", area, path, value, cause)


func warn(area: String, path: String, value: String, cause: String) -> void:
	_add("WARN", area, path, value, cause)


func _add(sev: String, area: String, path: String, value: String, cause: String) -> void:
	var f := {
		"sev": sev,
		"area": area,
		"path": path,
		"value": value,
		"cause": cause,
		"module": _current_module,
	}
	if sev == "ERROR":
		errors.append(f)
		_module_hits[_current_module]["errors"] += 1
	else:
		warnings.append(f)
		_module_hits[_current_module]["warnings"] += 1


static func _fmt(f: Dictionary) -> String:
	return "  [%s] [%s] %s — %s%s — %s" % [
		f["sev"], f["module"], f["area"], f["path"],
		(" (" + str(f["value"]) + ")") if str(f["value"]) != "" else "",
		f["cause"]]


func print_report() -> void:
	print("")
	print("============================================================")
	print("[AUDIT] GESAMTBERICHT")
	print("============================================================")
	for m in _module_hits:
		var h: Dictionary = _module_hits[m]
		print("[AUDIT] %-44s Fehler: %3d  Warnungen: %3d" % [m, h["errors"], h["warnings"]])
	print("------------------------------------------------------------")
	if not errors.is_empty():
		print("[AUDIT] FEHLER (top %d):" % mini(errors.size(), 12))
		for f in errors.slice(0, mini(errors.size(), 12)):
			print(_fmt(f))
	if not warnings.is_empty():
		print("[AUDIT] WARNUNGEN (top %d):" % mini(warnings.size(), 12))
		for f in warnings.slice(0, mini(warnings.size(), 12)):
			print(_fmt(f))
	print("------------------------------------------------------------")
	print("[AUDIT] GESAMT: %d Fehler, %d Warnungen" % [errors.size(), warnings.size()])
	print("============================================================")


func print_all() -> void:
	print("[AUDIT] VOLLSTAENDIGER BEFUND (alle Treffer, kein Cap):")
	for f in errors:
		print(_fmt(f))
	for f in warnings:
		print(_fmt(f))
	print("[AUDIT] ENDE VOLLBEFUND")
