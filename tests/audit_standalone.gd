## Standalone-Wrapper fuer ein Audit-Modul (Phase 42).
## Wird von den audit_*.tscn benutzt: laedt das angegebene Modul-
## Skript, fuehrt run(report) aus, druckt den Bericht und beendet
## mit Exit-Code 1 bei >= 1 ERROR (sonst 0).
extends Node

const AuditReport := preload("res://tests/audit_report.gd")

@export var audit_module: String = ""


func _ready() -> void:
    var report := AuditReport.new()
    if audit_module == "":
        report.module_start("audit_standalone")
        report.error("[laufzeit] Standalone", "audit_standalone.tscn", "audit_module", "Kein Modul-Pfad gesetzt (audit_module leer)")
    else:
        var script: GDScript = load(audit_module)
        if script == null:
            report.module_start(audit_module.get_file().trim_suffix(".gd"))
            report.error("[laufzeit] Standalone", audit_module, "", "Modul-Skript nicht ladbar")
        else:
            script.run(report)
    report.print_report()
    get_tree().quit(1 if not report.errors.is_empty() else 0)
