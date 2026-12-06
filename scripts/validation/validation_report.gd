class_name ValidationReport
extends RefCounted
## ============================================================
## ValidationReport — Befund-Sammler des Validierungs-Frameworks.
## ------------------------------------------------------------
## Jeder Befund ist ein Dictionary:
##   severity   : "ERROR" | "WARN"
##   category   : asset | layout | physics
##   node_path  : Node-Pfad (oder "coord x,y" für reine Daten-Befunde)
##   position   : [x, y, z] oder null
##   message    : kurze Ursache + Handlung
##   metrics    : Dictionary mit Messwerten
## Exit-Code-Konvention (tests/validate_world.gd):
##   1 sobald mind. EIN ERROR vorliegt, sonst 0.
## ============================================================

var findings: Array[Dictionary] = []
var _errors: int = 0
var _warnings: int = 0
var _by_category: Dictionary = {}


func error(category: String, node_path: Variant, position: Variant, message: String, metrics: Dictionary = {}) -> void:
	_add("ERROR", category, node_path, position, message, metrics)


func warn(category: String, node_path: Variant, position: Variant, message: String, metrics: Dictionary = {}) -> void:
	_add("WARN", category, node_path, position, message, metrics)


func error_count() -> int:
	return _errors


func warning_count() -> int:
	return _warnings


func exit_code() -> int:
	return 1 if _errors > 0 else 0


func _add(sev: String, category: String, node_path: Variant, position: Variant, message: String, metrics: Dictionary) -> void:
	var pos: Variant = null
	if position is Vector3:
		var v := position as Vector3
		pos = [v.x, v.y, v.z]
	elif position is Array:
		pos = position
	findings.append({
		"severity": sev,
		"category": category,
		"node_path": str(node_path),
		"position": pos,
		"message": message,
		"metrics": metrics,
	})
	if sev == "ERROR":
		_errors += 1
	else:
		_warnings += 1
	_by_category[category] = int(_by_category.get(category, 0)) + 1


static func _fmt(f: Dictionary) -> String:
	var pos_txt := ""
	if f["position"] is Array:
		var p: Array = f["position"] as Array
		pos_txt = " @ (%.2f, %.2f, %.2f)" % [float(p[0]), float(p[1]), float(p[2])]
	var metrics_txt := ""
	if not f["metrics"].is_empty():
		metrics_txt = " metrics=" + JSON.stringify(f["metrics"])
	return "  [%s] [%s] %s%s — %s%s" % [f["severity"], f["category"], f["node_path"], pos_txt, f["message"], metrics_txt]


func print_summary() -> void:
	print("")
	print("============================================================")
	print("[VALIDATE] GESAMTBERICHT")
	print("============================================================")
	for cat in _by_category:
		print("[VALIDATE] %-10s Befunde: %d" % [cat, int(_by_category[cat])])
	print("------------------------------------------------------------")
	var shown_e := 0
	var shown_w := 0
	for f in findings:
		if f["severity"] == "ERROR" and shown_e < 12:
			print(_fmt(f))
			shown_e += 1
	for f in findings:
		if f["severity"] == "WARN" and shown_w < 12:
			print(_fmt(f))
			shown_w += 1
	print("------------------------------------------------------------")
	print("[VALIDATE] GESAMT: %d Befunde (%d ERROR, %d WARN)" % [findings.size(), _errors, _warnings])
	print("============================================================")


func to_json() -> String:
	return JSON.stringify({
		"summary": {
			"findings": findings.size(),
			"errors": _errors,
			"warnings": _warnings,
			"by_category": _by_category,
		},
		"findings": findings,
	}, "\t")
