class_name AuditCodeAndPerf
extends RefCounted
## ============================================================
## Audit: Code & Performance (Phase 42)
## ------------------------------------------------------------
## [statisch]
##  * Hot-Loops (_process/_physics_process-Ruempfe): get_node(),
##    find_child(), load()/preload(), instantiate(), print() -> WARN
##    mit Trefferzahl je Datei
##  * Monolith-Skripte (> 500 Zeilen) -> WARN mit Zeilenzahl
##  * Signale deklariert, aber nirgends emittiert/verbunden -> WARN
##  * @export-Variablen ohne Typ-Annotation -> WARN
##  * Dateien mit uebermaessigem print() (> 15) -> WARN
##  * Node-Zaehler je .tscn (> 300 Nodes) -> WARN
## [laufzeit]
##  * Performance-Monitore (FPS, Node-Count, statisches Memory) —
##    nur Messung, keine Schwellwerte (CI-Varianz), Ausgabe ins Log
## Feste Seeds: kein Zufall in diesem Modul.
## Start eigenständig: godot --headless --path . res://tests/audit_code_and_perf.tscn
## ============================================================

const MODULE := "audit_code_and_perf"
const MONOLITH_LIMIT := 500
const SCENE_NODE_LIMIT := 300
const PRINT_LIMIT := 15
const HOT_FUNCS := ["_process", "_physics_process"]
const HOT_PATTERNS := ["get_node", "find_child", "load", "preload", "instantiate", "print", "prints"]


static func run(report: AuditReport) -> void:
    report.module_start(MODULE)
    var gd_files := _list_files("res://scripts", [".gd"])
    var all_files := _list_files("res://", [".gd", ".tscn"])
    _hot_loop_patterns(report, gd_files)
    _monoliths(report, gd_files)
    _unused_signals(report, gd_files, all_files)
    _untyped_exports(report, gd_files)
    _print_spam(report, gd_files)
    _scene_node_counts(report)
    _perf_monitors(report)


static func _list_files(dir: String, exts: Array) -> Array:
    var out: Array = []
    var da := DirAccess.open(dir)
    if da == null:
        return out
    da.list_dir_begin()
    var name := da.get_next()
    while name != "":
        var full := dir.path_join(name)
        if da.current_is_dir():
            if not name.begins_with("."):
                out.append_array(_list_files(full, exts))
        else:
            for e in exts:
                if name.ends_with(e):
                    out.append(full)
                    break
        name = da.get_next()
    da.list_dir_end()
    return out


static func _re(pattern: String) -> RegEx:
    var rx := RegEx.new()
    rx.compile(pattern)
    return rx


static func _func_bodies(txt: String, fname: String) -> Array:
    var out: Array = []
    var rx := _re("(?:^|\\n)(?:static )?func " + fname + "\\s*\\(")
    var i := 0
    while true:
        var m := rx.search(txt, i)
        if m == null:
            break
        var rest := txt.substr(m.get_start())
        var next := _re("\\n(?:static )?func ").search(rest.substr(1))
        out.append(rest if next == null else rest.substr(0, next.get_start() + 1))
        i = m.get_start() + 1
    return out


## Wortgrenzen-Zählung: "can_load(" ist KEIN "load("-Aufruf.
static func _count_word_call(txt: String, word: String) -> int:
    return _re("\\b" + word + "\\s*\(").search_all(txt).size()


## ---------- 1) Hot-Loop-Anti-Patterns ----------

static func _hot_loop_patterns(report: AuditReport, gd_files: Array) -> void:
    for f in gd_files:
        var txt := FileAccess.get_file_as_string(f)
        for fname in HOT_FUNCS:
            for body in _func_bodies(txt, fname):
                for pat in HOT_PATTERNS:
                    var count := _count_word_call(body, pat)
                    if count > 0:
                        report.warn("[statisch] Hot-Loop", f, "%s(): %s × %d" % [fname, pat, count], "Pro-Frame-Aufruf ohne Cache — Allokation/Suchkosten je Frame; Referenz im _ready() cachen oder Aufruf drosseln")


## ---------- 2) Monolithen ----------

static func _monoliths(report: AuditReport, gd_files: Array) -> void:
    for f in gd_files:
        var txt := FileAccess.get_file_as_string(f)
        var lines := txt.count("\n") + 1
        if lines > MONOLITH_LIMIT:
            report.warn("[statisch] Monolith", f, "%d Zeilen" % lines, "Skript ueber %d Zeilen — Wartbarkeit/Review-Risiko; System in eigene Klasse/Autoload auslagern" % MONOLITH_LIMIT)


## ---------- 3) Ungenutzte Signale ----------

static func _unused_signals(report: AuditReport, gd_files: Array, all_files: Array) -> void:
    var haystack := ""
    for f in all_files:
        haystack += FileAccess.get_file_as_string(f) + "\n"
    var rx_sig := _re("^\\s*signal\\s+([A-Za-z_][A-Za-z0-9_]*)")
    for f in gd_files:
        var txt := FileAccess.get_file_as_string(f)
        for line in txt.split("\n"):
            var m := rx_sig.search(line)
            if m == null:
                continue
            var name := m.get_string(1)
            var decl := "signal " + name
            var uses := haystack.count(name) - haystack.count(decl)
            # Treffer im deklarierenden File minus 1 fuer die Deklaration selbst
            if uses <= 0:
                report.warn("[statisch] Signale", f, name, "Signal deklariert, aber nirgends emittiert/verbunden — toter Vertrag oder fehlende Verdrahtung")


## ---------- 4) Untypisierte @export ----------

static func _untyped_exports(report: AuditReport, gd_files: Array) -> void:
    var rx := _re("^\\s*@export\\s+var\\s+[A-Za-z_][A-Za-z0-9_]*\\s*(=.*)?$")
    for f in gd_files:
        var txt := FileAccess.get_file_as_string(f)
        var count := 0
        for line in txt.split("\n"):
            if rx.search(line) != null:
                count += 1
        if count > 0:
            report.warn("[statisch] Typ-Annotationen", f, "%d × @export ohne Typ" % count, "Exportierte Variable ohne : Typ — Inspector/TS-Vertraege unklar, Default-Typ-Ableitung fragil")


## ---------- 5) print()-Uebermaessig ----------

static func _print_spam(report: AuditReport, gd_files: Array) -> void:
    var rx := _re("\\bprint[s]?\\(")
    for f in gd_files:
        var txt := FileAccess.get_file_as_string(f)
        var count := rx.search_all(txt).size()
        if count > PRINT_LIMIT:
            report.warn("[statisch] print()-Spam", f, "%d Aufrufe" % count, "Ueber %d print()-Aufrufe — Release-Builds: Logger nutzen oder entfernen (Frame-Rate/Konsolenflut)" % PRINT_LIMIT)


## ---------- 6) Node-Zaehler je Szene ----------

static func _scene_node_counts(report: AuditReport) -> void:
    for f in _list_files("res://scenes", [".tscn"]):
        var txt := FileAccess.get_file_as_string(f)
        var count := 0
        for line in txt.split("\n"):
            if line.begins_with("[node "):
                count += 1
        if count > SCENE_NODE_LIMIT:
            report.warn("[statisch] Node-Zaehler", f, "%d Nodes" % count, "Mehr als %d Nodes in einer Szene — Instanz-Kosten/Loading; MultiMesh/Instanzierung/Chunking pruefen" % SCENE_NODE_LIMIT)


## ---------- 7) Laufzeit-Monitore (Messung) ----------

static func _perf_monitors(report: AuditReport) -> void:
    var fps := Performance.get_monitor(Performance.TIME_FPS)
    var static_mem := Performance.get_monitor(Performance.MEMORY_STATIC)
    var nodes := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
    var orphans := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
    print("[AUDIT] Monitor TIME_FPS            : %s" % str(fps))
    print("[AUDIT] Monitor MEMORY_STATIC       : %.1f MB" % (static_mem / 1048576.0))
    print("[AUDIT] Monitor OBJECT_NODE_COUNT   : %s" % str(nodes))
    print("[AUDIT] Monitor OBJECT_ORPHAN_NODES : %s" % str(orphans))
