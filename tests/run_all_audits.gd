## ============================================================
## run_all_audits.gd — Einheitlicher Einstieg aller Audits (Phase 42)
## ------------------------------------------------------------
## Aufruf (exakt):
##   godot --headless --path . --script res://tests/run_all_audits.gd
## Exit-Code: 1 sobald mindestens EIN Modul einen ERROR meldet, sonst 0.
## Jedes Modul ist zusaetzlich eigenstaendig startbar, z. B.:
##   godot --headless --path . res://tests/audit_scene_integrity.tscn
## Module laufen sequentiell in fester Reihenfolge; der Bericht trennt
## statisch/strukturelle von laufzeitnahen Befunden (Bereichs-Praefix).
## ============================================================
extends SceneTree

const AuditReport := preload("res://tests/audit_report.gd")
const Crumb := preload("res://tests/audit_breadcrumb.gd")

const MODULES := [
    "res://tests/audit_scene_integrity.gd",
    "res://tests/audit_animations_and_states.gd",
    "res://tests/audit_materials_and_shaders.gd",
    "res://tests/audit_navigation_and_ai.gd",
    "res://tests/audit_gameplay_rules.gd",
    "res://tests/audit_code_and_perf.gd",
]


## Autoloads werden erst nach SceneTree-Initialisierung registriert —
## Module (die Autoload-referenzierende Dateien wie airfield.gd ziehen)
## duerfen ERST im ersten Frame kompilieren, sonst "Identifier not found".
func _init() -> void:
    process_frame.connect(_run_audits)


func _run_audits() -> void:
    var t0 := Time.get_ticks_msec()
    Crumb.reset()
    Crumb.mark("runner start")
    print("[AUDIT] Audit-Suite startet (%d Module)" % MODULES.size())
    var report := AuditReport.new()
    for path in MODULES:
        var script: GDScript = load(path)
        if script == null or not script.can_instantiate():
            report.module_start(path.get_file().trim_suffix(".gd"))
            report.error("[laufzeit] Runner", path, "", "Modul nicht ladbar — uebersprungen")
            print("[AUDIT] Modul nicht ladbar: %s" % path)
            continue
        print("[AUDIT] Modul: %s" % path.get_file())
        Crumb.mark("modul start " + path.get_file())
        script.run(report)
        Crumb.mark("modul done  " + path.get_file())
    report.print_report()
    if OS.get_environment("AUDIT_FULL") != "":
        report.print_all()
    print("[AUDIT] Gesamtzeit: %d ms" % (Time.get_ticks_msec() - t0))
    quit(1 if not report.errors.is_empty() else 0)
