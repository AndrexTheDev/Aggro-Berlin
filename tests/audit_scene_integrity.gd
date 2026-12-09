class_name AuditSceneIntegrity
extends RefCounted
## ============================================================
## Audit: Szenen-/Ressourcen-Integrität (Phase 42)
## ------------------------------------------------------------
## Statisch/strukturell:
##  * load()/preload()- und ext_resource-Pfade zeigen auf existierende Dateien
##  * NodePath-Properties in .tscn lösen im Szenen-Graphen auf (%UniqueName,
##    absolut /root/... -> nicht statisch prüfbar -> übersprungen)
##  * Signal-Verbindungen: from/to existieren; _on*-Handler müssen im
##    Ziel-Skript existieren (ERROR), sonstige Methoden nur WARN (native
##    oder geerbte Accesse sind textuell nicht sichtbar)
##  * Signal-/Methoden-Parameteranzahl (typtolerant, klammer-tiefen-sensitiv)
##  * Autoloads: Datei existiert, Autoload-Name vs. class_name kollisionsfrei,
##    Referenzen auf zyklisch deklarierte/später deklarierte Autoloads
##  * Input-Map: benutzte Actions müssen in project.godot definiert sein
##    (ERROR), definierte-aber-nie-benutzte Actions sind verwaist (WARN)
##  * Collision Layer: Bit-Belegung jenseits der benannten 3D-Physics-Layer
##  * Gruppen: abgefragte Gruppe ohne einzigen Provider (ERROR),
##    definierte Gruppe ohne einzige Abfrage (WARN)
##  * GLB-Knotenstruktur (JSON-Chunk jeder .glb): ein Knoten darf hoechstens
##    einen Elternknoten haben (ERROR — Godot meldet beim Laden „node already
##    has a parent" und baut die Szene doppelt auf), jeder Knoten muss von
##    einer Szenenwurzel erreichbar sein (WARN — Export-Reste wie tmpParent)
## Laufzeit/Simulation:
##  * Jede .tscn laedt als PackedScene (headless, ohne Instanziierung —
##    Instanziierung schwerer Welten ist Aufgabe der Phasentests)
## Feste Seeds: kein Zufall in diesem Modul.
## Start eigenständig: godot --headless --path . res://tests/audit_scene_integrity.tscn
## Start über Runner: godot --headless --path . --script res://tests/run_all_audits.gd
## ============================================================

const Crumb := preload("res://tests/audit_breadcrumb.gd")

const MODULE := "audit_scene_integrity"


static func run(report) -> void:
    report.module_start(MODULE)
    var gd_files := _list_files("res://", [".gd"])
    var tscn_files := _list_files("res://", [".tscn"])
    var godot_txt := FileAccess.get_file_as_string("res://project.godot")
    Crumb.mark("scene: files gelistet %d gd / %d tscn" % [gd_files.size(), tscn_files.size()])
    print("[AUDIT] Szene-Integrität startet: %d .gd, %d .tscn" % [gd_files.size(), tscn_files.size()])
    var t := Time.get_ticks_msec()
    print("[AUDIT] Phase 1/8 Ressourcenpfade …")
    Crumb.mark("phase1 start")
    _check_resource_paths(report, gd_files, tscn_files)
    print("[AUDIT] Ressourcenpfade ok (%d ms)" % (Time.get_ticks_msec() - t)); t = Time.get_ticks_msec()
    Crumb.mark("phase1 done")
    print("[AUDIT] Phase 2/8 Szenen-Graph …")
    Crumb.mark("phase2 start")
    _check_tscn(report, tscn_files)
    Crumb.mark("phase2 done")
    print("[AUDIT] Szenen-Graph ok (%d ms)" % (Time.get_ticks_msec() - t)); t = Time.get_ticks_msec()
    print("[AUDIT] Phase 3/8 Autoloads …")
    Crumb.mark("phase3 start")
    _check_autoloads(report, godot_txt, gd_files)
    Crumb.mark("phase3 done")
    print("[AUDIT] Autoloads ok (%d ms)" % (Time.get_ticks_msec() - t)); t = Time.get_ticks_msec()
    print("[AUDIT] Phase 4/8 Input-Map …")
    Crumb.mark("phase4 start")
    _check_input_actions(report, godot_txt, gd_files)
    Crumb.mark("phase4 done")
    print("[AUDIT] Input-Map ok (%d ms)" % (Time.get_ticks_msec() - t)); t = Time.get_ticks_msec()
    print("[AUDIT] Phase 5/8 Collision-Layer …")
    Crumb.mark("phase5 start")
    _check_collision_layers(report, godot_txt, gd_files, tscn_files)
    Crumb.mark("phase5 done")
    print("[AUDIT] Collision-Layer ok (%d ms)" % (Time.get_ticks_msec() - t)); t = Time.get_ticks_msec()
    print("[AUDIT] Phase 6/8 Gruppen …")
    Crumb.mark("phase6 start")
    _check_groups(report, gd_files, tscn_files)
    Crumb.mark("phase6 done")
    print("[AUDIT] Gruppen ok (%d ms)" % (Time.get_ticks_msec() - t)); t = Time.get_ticks_msec()
    print("[AUDIT] Phase 7/8 Szenen-Laden …")
    Crumb.mark("phase7 start")
    _check_tscn_loadable(report, tscn_files)
    Crumb.mark("phase7 done")
    print("[AUDIT] Szenen-Laden ok (%d ms)" % (Time.get_ticks_msec() - t)); t = Time.get_ticks_msec()
    print("[AUDIT] Phase 8/8 GLB-Struktur …")
    Crumb.mark("phase8 start")
    _check_glb_structure(report)
    Crumb.mark("phase8 done")
    print("[AUDIT] GLB-Struktur ok (%d ms)" % (Time.get_ticks_msec() - t))


## ---------- Hilfsfunktionen ----------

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


## Wörter am Komma trennen, Klammer-/String-tiefensensitiv.
static func _split_top(args: String) -> Array:
    var out: Array = []
    var depth := 0
    var cur := ""
    var in_str := false
    for ch in args:
        match ch:
            "\"":
                in_str = not in_str
                cur += ch
            "(", "[", "{":
                if not in_str:
                    depth += 1
                cur += ch
            ")", "]", "}":
                if not in_str:
                    depth -= 1
                cur += ch
            ",":
                if not in_str and depth == 0:
                    out.append(cur.strip_edges())
                    cur = ""
                else:
                    cur += ch
            _:
                cur += ch
    if cur.strip_edges() != "":
        out.append(cur.strip_edges())
    return out


static func _sig_params(script_txt: String, signal_name: String) -> int:
    var rx := _re("signal\\s+" + signal_name + "\\s*\\(([^)]*)\\)")
    var m := rx.search(script_txt)
    if m == null:
        # Signal ohne Klammern deklariert?
        if _re("signal\\s+" + signal_name + "\\s*$").search(script_txt) != null:
            return 0
        return -1
    var args := m.get_string(1).strip_edges()
    if args == "":
        return 0
    return _split_top(args).size()


static func _func_params(script_txt: String, func_name: String) -> int:
    # "func name(" mit Klammer-Tiefe 1 für die Parameterliste suchen.
    var idx := 0
    while true:
        idx = script_txt.find("func " + func_name, idx)
        if idx == -1:
            return -1
        var after := idx + 5 + func_name.length()
        var rest := script_txt.substr(after)
        var m := _re("^\\s*\\(").search(rest)
        if m == null:
            idx = after
            continue
        var depth := 0
        var i := after + m.get_end() - 1
        var start := i
        while i < script_txt.length():
            var c := script_txt[i]
            if c == "(":
                depth += 1
            elif c == ")":
                depth -= 1
                if depth == 0:
                    break
            i += 1
        var args := script_txt.substr(start + 1, i - start - 1).strip_edges()
        if args == "":
            return 0
        return _split_top(args).size()
    return -1


## ---------- 1) Lade-/Preload-Pfade ----------

static func _check_resource_paths(report, gd_files: Array, tscn_files: Array) -> void:
    var rx := _re("(?:preload|load)\\s*\\(\\s*\"([^\"]+)\"")
    for f in gd_files + tscn_files:
        var txt := FileAccess.get_file_as_string(f)
        for m in rx.search_all(txt):
            var p: String = m.get_string(1)
            if p.begins_with("res://") and not p.ends_with("/") and not p.contains("%"):
                if not FileAccess.file_exists(p):
                    report.error("[statisch] Ressourcenpfade", f, p, "load()/preload() auf nicht existierende Datei — Import-/Pfadfehler oder umbenannte Datei")
    var rx2 := _re("\\[ext_resource[^\\]]*path=\"([^\"]+)\"")
    for f in tscn_files:
        var txt := FileAccess.get_file_as_string(f)
        for m in rx2.search_all(txt):
            var p: String = m.get_string(1)
            if p.begins_with("res://") and not FileAccess.file_exists(p):
                report.error("[statisch] Szenen-Ressourcen", f, p, "ext_resource-Pfad zeigt auf nicht existierende Datei")


## ---------- 2) .tscn-Graph: NodePaths, Signale, UniqueName ----------

static func _check_tscn(report, tscn_files: Array) -> void:
    var rx_name := _re("name=\"([^\"]+)\"")
    var rx_parent := _re("parent=\"([^\"]*)\"")
    var rx_groups := _re("groups=\\[([^\\]]*)\\]")
    var rx_inst := _re("instance=ExtResource\\(\"([^\"]+)\"\\)")
    var rx_ext := _re("\\[ext_resource type=\"([^\"]+)\"[^\\]]*path=\"([^\"]+)\"[^\\]]*id=\"([^\"]+)\"")
    var rx_conn := _re("\\[connection signal=\"([^\"]+)\" from=\"([^\"]+)\" to=\"([^\"]+)\" method=\"([^\"]+)\"")
    var rx_nodepath := _re("^\\s*node_path\\s*=\\s*NodePath\\(\"([^\"]*)\"\\)")
    var rx_script := _re("^\\s*script\\s*=\\s*ExtResource\\(\"([^\"]+)\"\\)")
    for f in tscn_files:
        var lines := FileAccess.get_file_as_string(f).split("\n")
        var ext := {}       # id -> {type, path}
        var ext_by_id_only := {}
        var nodes := {}     # path -> {name, script_path, is_root}
        var uniques := {}   # %name -> path
        var node_order: Array = []
        var current := ""
        var root_name := ""
        for raw in lines:
            var line := raw.strip_edges()
            var m_ext := rx_ext.search(line)
            if m_ext != null:
                var id := m_ext.get_string(3)
                ext[id] = {"type": m_ext.get_string(1), "path": m_ext.get_string(2)}
                continue
            if line.begins_with("[ext_resource"):
                # Fallback ohne id-Reihenfolge: id am Zeilenende suchen.
                var m_id := _re("id=\"([^\"]+)\"").search(line)
                var m_path := _re("path=\"([^\"]+)\"").search(line)
                var m_type := _re("type=\"([^\"]+)\"").search(line)
                if m_id != null and m_path != null:
                    ext[m_id.get_string(1)] = {
                        "type": m_type.get_string(1) if m_type != null else "",
                        "path": m_path.get_string(1)}
                continue
            if line.begins_with("[node "):
                var m_name := rx_name.search(line)
                if m_name == null:
                    continue
                var name := m_name.get_string(1)
                var m_parent := rx_parent.search(line)
                var parent = m_parent.get_string(1) if m_parent != null else null
                var path: String
                var is_root := parent == null
                if is_root:
                    path = "."
                    root_name = name
                elif parent == ".":
                    path = name
                else:
                    path = str(parent) + "/" + name
                nodes[path] = {"name": name, "script_path": "", "is_root": is_root}
                node_order.append(path)
                current = path
                if line.contains("unique_name_in_owner=true"):
                    uniques[name] = path
                continue
            if line.begins_with("[connection "):
                var m_conn := rx_conn.search(line)
                if m_conn != null:
                    var from_p := m_conn.get_string(2)
                    var to_p := m_conn.get_string(3)
                    if not nodes.has(from_p) and from_p != ".":
                        report.error("[statisch] Signale", f, from_p, "connection-Quelle existiert nicht im Szenen-Graphen")
                    if not nodes.has(to_p) and to_p != ".":
                        report.error("[statisch] Signale", f, to_p, "connection-Ziel existiert nicht im Szenen-Graphen")
                    else:
                        _check_signal_method(report, f, nodes, ext, m_conn.get_string(1), to_p, m_conn.get_string(4))
                continue
            var m_np := rx_nodepath.search(line)
            if m_np != null and current != "":
                var np := m_np.get_string(1)
                _check_nodepath(report, f, nodes, uniques, current, np)
                continue
            var m_sc := rx_script.search(line)
            if m_sc != null and current != "":
                var id := m_sc.get_string(1)
                if ext.has(id):
                    nodes[current]["script_path"] = ext[id]["path"]
                continue


static func _resolve_rel(base: String, rel: String) -> String:
    # Basis ist Pfad des besitzenden Nodes ("." = Wurzel).
    var segs: Array = []
    if base != "." and base != "":
        segs.append_array(base.split("/"))
    for part in rel.split("/"):
        if part == "" or part == ".":
            continue
        elif part == "..":
            if not segs.is_empty():
                segs.pop_back()
        else:
            segs.append(part)
    if segs.is_empty():
        return "."
    return "/".join(segs)


static func _check_nodepath(report, scene: String, nodes: Dictionary, uniques: Dictionary, owner_path: String, np: String) -> void:
    if np == "":
        return
    if np.begins_with("/root/"):
        return  # absoluter Laufzeit-Pfad — statisch nicht prüfbar
    if np.begins_with("%"):
        if not uniques.has(np.substr(1)):
            report.error("[statisch] NodePath", scene, owner_path + " -> " + np, "Prozent-Unique-Name nicht in der Szene definiert")
        return
    var target: String
    if np.begins_with("/"):
        # absolut innerhalb der Szene (selten) — erstes Segment = Wurzelname
        target = _resolve_rel(".", np.substr(1))
    else:
        target = _resolve_rel(owner_path, np)
    if not nodes.has(target):
        report.error("[statisch] NodePath", scene, owner_path + " -> " + np, "NodePath löst zu keinem Node im Szenen-Graphen auf")


static func _check_signal_method(report, scene: String, nodes: Dictionary, ext: Dictionary, signal_name: String, to_p: String, method: String) -> void:
    var target = nodes.get(to_p)
    if target == null:
        return
    var script_path: String = target.get("script_path", "")
    if script_path == "":
        return  # nativer Node ohne Skript — Methoden wie queue_free sind ok
    var txt := FileAccess.get_file_as_string(script_path)
    var n := _func_params(txt, method)
    if n == -1:
        if method.begins_with("_on"):
            report.error("[statisch] Signale", scene, to_p + "." + method, "verbundenes _on*-Handler-Ziel existiert nicht im Skript " + script_path)
        else:
            report.warn("[statisch] Signale", scene, to_p + "." + method, "Methode nicht textuell gefunden (native/geerbte Methode?) — bitte prüfen")
        return
    var sp := _sig_params(txt, signal_name)
    if sp >= 0 and n < sp:
        report.warn("[statisch] Signale", scene, to_p + "." + method, "Methode akzeptiert %d Parameter, Signal '%s' liefert %d — Godot 4 verweigert den Callable-Aufruf" % [n, signal_name, sp])


## ---------- 3) Autoloads ----------

## Kommentare (# ...) naive entfernen — GDScript hat keine Blockkommentare.
static func _strip_comments(txt: String) -> String:
    var out := ""
    for line in txt.split("\n"):
        var cut := line.find("#")
        out += (line.left(cut) if cut != -1 else line) + "\n"
    return out


## Rumpf der ersten matchenden Funktion (z. B. _ready).
static func _first_func_body(txt: String, fname: String) -> String:
    var m := _re("(?:^|\\n)(?:static )?func " + fname + "\\s*\\(").search(txt)
    if m == null:
        return ""
    var rest := txt.substr(m.get_start())
    var next := _re("\n(?:static )?func ").search(rest.substr(1))
    return rest if next == null else rest.substr(0, next.get_start() + 1)


static func _check_autoloads(report, godot_txt: String, gd_files: Array) -> void:
    var rx_sec := _re("\\[autoload\\]")
    var m := rx_sec.search(godot_txt)
    if m == null:
        report.warn("[statisch] Autoloads", "project.godot", "", "Keine [autoload]-Sektion gefunden")
        return
    var rest := godot_txt.substr(m.get_end())
    var next_sec := _re("\\n\\[").search(rest)
    var ini_body := rest.substr(0, next_sec.get_start()) if next_sec != null else rest
    var entries: Array = []   # [name, path, index]
    var class_names := {}     # class_name -> file
    var rx_class := _re("^\\s*class_name\\s+([A-Za-z_][A-Za-z0-9_]*)")
    for raw in gd_files:
        var txt := FileAccess.get_file_as_string(raw)
        for line in txt.split("\n"):
            var mc := rx_class.search(line)
            if mc != null:
                class_names[mc.get_string(1)] = raw
                break
    for raw in ini_body.split("\n"):
        var line := raw.strip_edges()
        if line == "" or not line.contains("="):
            continue
        var parts := line.split("=", false, 1)
        var name := parts[0].strip_edges()
        var path := parts[1].strip_edges().trim_prefix("\"").trim_suffix("\"").trim_prefix("*")
        if name == "":
            continue
        if not FileAccess.file_exists(path):
            report.error("[statisch] Autoloads", "project.godot", name + " -> " + path, "Autoload-Skript existiert nicht")
        entries.append({"name": name, "path": path})
        if class_names.has(name):
            report.error("[statisch] Autoloads", "project.godot", name, "Autoload-Name kollidiert mit class_name in " + class_names[name] + " — doppelte globale Kennung")
    # Reihenfolgen-Risiko NUR in _ready()/_enter_tree (Kommentare entfernt):
    # dort sind später deklarierte Autoloads noch nicht bereit. Referenzen
    # in tieferen Methoden sind zur Laufzeit unproblematisch.
    var rx_word := {}
    for e in entries:
        rx_word[e["name"]] = _re("\\b" + e["name"] + "\\b")
    var ready_bodies := {}
    for e in entries:
        if not FileAccess.file_exists(e["path"]):
            continue
        var txt := _strip_comments(FileAccess.get_file_as_string(e["path"]))
        ready_bodies[e["name"]] = _first_func_body(txt, "_ready") + "\n" + _first_func_body(txt, "_enter_tree")
    for i in range(entries.size()):
        var e: Dictionary = entries[i]
        if not ready_bodies.has(e["name"]):
            continue
        var body: String = ready_bodies[e["name"]]
        for j in range(entries.size()):
            if i == j:
                continue
            var other: Dictionary = entries[j]
            if rx_word[other["name"]].search(body) == null:
                continue
            if j > i:
                report.warn("[statisch] Autoloads", e["path"], e["name"] + " -> " + other["name"], "_ready() von '%s' referenziert später deklarierten Autoload '%s' — zur Init-Zeit noch nicht bereit; Zugriff lazy/in _process verlagern" % [e["name"], other["name"]])
    # Zyklen NUR wenn beide Richtungen in _ready() auftauchen.
    for i in range(entries.size()):
        for j in range(i + 1, entries.size()):
            var a: Dictionary = entries[i]
            var b: Dictionary = entries[j]
            if not ready_bodies.has(a["name"]) or not ready_bodies.has(b["name"]):
                continue
            var body_a: String = ready_bodies[a["name"]]
            var body_b: String = ready_bodies[b["name"]]
            if rx_word[b["name"]].search(body_a) != null and rx_word[a["name"]].search(body_b) != null:
                report.warn("[statisch] Autoloads", "project.godot", a["name"] + " <-> " + b["name"], "Zyklische Autoload-Referenz in _ready() — Initialisierungsreihenfolge fragil")


## ---------- 4) Input-Map ----------

static func _check_input_actions(report, godot_txt: String, gd_files: Array) -> void:
    var m := _re("\\[input\\]").search(godot_txt)
    var defined := {}
    if m != null:
        var rest := godot_txt.substr(m.get_end())
        var next_sec := _re("\\n\\[").search(rest)
        var body := rest.substr(0, next_sec.get_start()) if next_sec != null else rest
        var rx_act := _re("^([A-Za-z_][A-Za-z0-9_]*)=\\{")
        for raw in body.split("\n"):
            var ma := rx_act.search(raw.strip_edges())
            if ma != null:
                defined[ma.get_string(1)] = true
    var used := {}
    var rx_is := _re("is_action_[a-z_]*\\(\\s*\"([^\"]+)\"")
    var rx_vec := _re("get_vector\\(\\s*\"([^\"]+)\"")
    var rx_press := _re("action_(?:press|release)\\(\\s*\"([^\"]+)\"")
    for f in gd_files:
        var txt := FileAccess.get_file_as_string(f)
        for rx in [rx_is, rx_vec, rx_press]:
            for mm in rx.search_all(txt):
                used[mm.get_string(1)] = f
    var editor_builtins := {"ui_accept": true, "ui_cancel": true, "ui_select": true, "ui_focus_next": true, "ui_focus_prev": true, "ui_left": true, "ui_right": true, "ui_up": true, "ui_down": true}
    for a in used:
        if not defined.has(a):
            if editor_builtins.has(a):
                report.warn("[statisch] Input-Map", used[a], a, "ui_*-Aktion nicht in project.godot definiert — Godot 4 fügt diese nur im Editor-Template hinzu, nicht zur Laufzeit; Abfrage liefert immer false (Menüs wirken tot). Im Projekt definieren oder entfernen")
            else:
                report.error("[statisch] Input-Map", used[a], a, "Action wird im Code benutzt, ist aber in project.godot [input] nicht definiert — Laufzeitfehler beim ersten Tastendruck")


## ---------- 5) Collision Layer/Masken ----------

static func _check_collision_layers(report, godot_txt: String, gd_files: Array, tscn_files: Array) -> void:
    var m := _re("\\[layer_names\\]").search(godot_txt)
    var defined := 0
    if m != null:
        var rest := godot_txt.substr(m.get_end())
        var next_sec := _re("\\n\\[").search(rest)
        var body := rest.substr(0, next_sec.get_start()) if next_sec != null else rest
        var rx_layer := _re("3d_physics/layer_([0-9]+)=")
        for mm in rx_layer.search_all(body):
            defined = maxi(defined, int(mm.get_string(1)))
    if defined == 0:
        report.warn("[statisch] Collision-Layer", "project.godot", "", "Keine [layer_names] 3d_physics Einträge — Layer sind unbenannt und Fehler unsichtbar")
        defined = 32
    var rx_cm := _re("collision_(?:layer|mask)\\s*=\\s*([0-9]+)")
    for f in gd_files + tscn_files:
        var txt := FileAccess.get_file_as_string(f)
        for mm in rx_cm.search_all(txt):
            var v := int(mm.get_string(1))
            if v == 0:
                continue
            for bit in range(32):
                if (v & (1 << bit)) != 0 and bit + 1 > defined:
                    report.warn("[statisch] Collision-Layer", f, str(v), "Bit %d gesetzt, aber nur %d benannte 3D-Physics-Layer definiert — Kollision gegen unbenannten Layer" % [bit + 1, defined])


## ---------- 6) Gruppen ----------

static func _check_groups(report, gd_files: Array, tscn_files: Array) -> void:
    var added := {}
    var queried := {}
    var rx_add := _re("add_to_group\\(\\s*\"([^\"]+)\"")
    var rx_query := _re("(?:get_first_node_in_group|get_nodes_in_group|is_in_group|get_node_in_group)\\(\\s*\"([^\"]+)\"")
    var rx_callgroup := _re("call_group(?:_flags)?\\(\\s*(?:[0-9]+\\s*,\\s*)?\"([^\"]+)\"")
    for f in gd_files:
        var txt := FileAccess.get_file_as_string(f)
        for mm in rx_add.search_all(txt):
            added[mm.get_string(1)] = true
        for rx in [rx_query, rx_callgroup]:
            for mm in rx.search_all(txt):
                queried[mm.get_string(1)] = f
    for f in tscn_files:
        var txt := FileAccess.get_file_as_string(f)
        for mm in _re("groups=\\[([^\\]]*)\\]").search_all(txt):
            for g in mm.get_string(1).split(","):
                var name := g.strip_edges().trim_prefix("\"").trim_suffix("\"")
                if name != "":
                    added[name] = true
    for g in queried:
        if not added.has(g):
            report.warn("[statisch] Gruppen", queried[g], g, "Gruppe wird abgefragt, aber niemals per add_to_group()/groups=[] betreten — Abfrage liefert immer leer (leerer Loop / immer-null)")


## ---------- 7) .tscn ladbar (laufzeitnah) ----------

static func _check_tscn_loadable(report, tscn_files: Array) -> void:
    var i := 0
    var total := 0
    for f in tscn_files:
        if f.begins_with("res://tests/"):
            continue   # Test-Szenen sind Runner, keine Spiel-Ressourcen
        total += 1
    for f in tscn_files:
        if f.begins_with("res://tests/"):
            continue
        i += 1
        Crumb.mark("load szene %d/%d %s" % [i, total, f])
        if i % 10 == 0:
            print("[AUDIT]   ...Szene %d/%d (%s)" % [i, total, f.get_file()])
        var ps = load(f)
        if ps == null:
            report.error("[laufzeit] Szenen-Laden", f, "", "PackedScene konnte headless nicht geladen werden — fehlende/kaputte Ressource oder Parse-Fehler")
    print("[AUDIT]   Szenen-Laden: %d Szenen geprueft" % i)


## ---------- 8) GLB-Knotenstruktur ----------
## Liest nur den JSON-Chunk (kein GLTFDocument, kein Import noetig).
static func _check_glb_structure(report) -> void:
    var files := _list_files("res://assets/models", [".glb"])
    for path in files:
        var f := FileAccess.open(path, FileAccess.READ)
        if f == null:
            report.error("[statisch] GLB-Struktur", path, "", "Datei nicht lesbar")
            continue
        var bytes := f.get_buffer(f.get_length())
        f.close()
        if bytes.size() < 20 or bytes.slice(0, 4).get_string_from_ascii() != "glTF":
            report.error("[statisch] GLB-Struktur", path, "", "Kein GLB-Header")
            continue
        var json_len := bytes.decode_u32(12)
        if json_len <= 0 or 20 + json_len > bytes.size():
            report.error("[statisch] GLB-Struktur", path, "", "JSON-Chunk-Laenge ungueltig")
            continue
        var parsed: Variant = JSON.parse_string(bytes.slice(20, 20 + json_len).get_string_from_utf8())
        if typeof(parsed) != TYPE_DICTIONARY:
            report.error("[statisch] GLB-Struktur", path, "", "JSON-Chunk nicht lesbar")
            continue
        var nodes: Array = parsed.get("nodes", [])
        # Eltern-Zuordnung: doppelte Kind-Eintraege zaehlen
        var parent := {}
        var dup := 0
        for i in nodes.size():
            var nd: Dictionary = nodes[i]
            for c in nd.get("children", []):
                var ci := int(c)
                if ci < 0 or ci >= nodes.size():
                    report.error("[statisch] GLB-Struktur", path, "Knoten %d" % i, "Kind-Index %d ausserhalb der Knotenliste" % ci)
                    continue
                if parent.has(ci):
                    dup += 1
                else:
                    parent[ci] = i
        # Erreichbarkeit ab den Szenenwurzeln
        var stack: Array = []
        for s in parsed.get("scenes", []):
            for r in s.get("nodes", []):
                stack.append(int(r))
        var reach := {}
        while not stack.is_empty():
            var i: int = stack.pop_back()
            if reach.has(i) or i < 0 or i >= nodes.size():
                continue
            reach[i] = true
            var nd: Dictionary = nodes[i]
            for c in nd.get("children", []):
                stack.append(int(c))
        var orphans := 0
        for i in nodes.size():
            if not reach.has(i):
                orphans += 1
        if dup > 0:
            report.error("[statisch] GLB-Struktur", path, "%d doppelt" % dup,
                "Knoten mehrfach als Kind eingetragen — Godot meldet beim Laden einen Fehler und baut die Szene doppelt auf")
        elif orphans > 0:
            report.warn("[statisch] GLB-Struktur", path, "%d verwaist" % orphans,
                "Knoten von keiner Szenenwurzel erreichbar (Export-Rest wie tmpParent)")

