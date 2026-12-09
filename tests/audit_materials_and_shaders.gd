class_name AuditMaterialsAndShaders
extends RefCounted
## ============================================================
## Audit: Materialien & Shader (Phase 42)
## ------------------------------------------------------------
## [statisch]
##  * .gdshader Struktur: shader_type vorhanden, Klammern balanciert,
##    hint_range-Defaults liegen innerhalb der Range
##  * iGPU-Gesetz (Projekt-Konvention): hint_screen_texture /
##    hint_depth_texture verboten -> ERROR
##  * Shader-Uniform <-> set_shader_parameter-Vertrag: Parameter, die
##    gesetzt werden, muessen im geladenen Shader deklariert sein (ERROR);
##    Sampler-Uniforms, die nie gesetzt werden (ERROR, rendert magentafarben)
##  * Extreme Materialwerte: roughness/metallic ausserhalb [0, 1] -> ERROR
##  * Asset-Inventar (assets/): nach Erst-Ordner gruppiert (Anzahl/Bytes);
##    PNG-Dimensionen > 2048 px -> WARN; Namenskonvention
##    Albedo _c.png <-> Normal _n.png je Ordner (nur Bilddateien — ein GLB
##    wie boat_speed_c.glb ist keine Albedo-Textur); ungenutzte Assets -> WARN
##    (Markdown-Doku ausgenommen — landet nicht im PCK)
## [laufzeit]
##  * Keine — Shader kompilieren erst im Forward-Renderer; Syntax-Checks
##    laufen statisch, Shader-Validierung im Godot-Import (CI).
## Feste Seeds: kein Zufall in diesem Modul.
## Start eigenständig: godot --headless --path . res://tests/audit_materials_and_shaders.tscn
## ============================================================

const MODULE := "audit_materials_and_shaders"
const MAX_TEXTURE_DIM := 2048
const IMAGE_EXTS := [".png", ".jpg", ".jpeg", ".webp"]


static func run(report) -> void:
    report.module_start(MODULE)
    var gd_files := _list_files("res://", [".gd"])
    var tscn_files := _list_files("res://", [".tscn"])
    var shader_files := _list_files("res://", [".gdshader"])
    _check_shaders(report, shader_files, gd_files)
    _check_material_values(report, gd_files + tscn_files)
    _asset_inventory(report, gd_files, tscn_files)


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


## ---------- 1+2) Shader-Struktur, iGPU-Gesetz, Uniform-Vertrag ----------

static func _check_shaders(report, shader_files: Array, gd_files: Array) -> void:
    var rx_uniform := _re("^\\s*uniform\\s+([A-Za-z0-9_]+)\\s+([A-Za-z_][A-Za-z0-9_]*)")
    var rx_sampler := _re("^\\s*uniform\\s+sampler2D\\s+([A-Za-z_][A-Za-z0-9_]*)")
    var rx_range := _re("hint_range\\(\\s*([0-9.eE+-]+)\\s*,\\s*([0-9.eE+-]+)\\s*\\)")
    var rx_default := _re("=\\s*([0-9.eE+-]+)\\s*;")
    for f in shader_files:
        var txt := FileAccess.get_file_as_string(f)
        # Kommentare (Zeilenkommentare) entfernen, damit Deklarationen NICHT
        # in Kommentarzeilen gematcht / gemeldet werden.
        var code_lines: Array = []
        for raw in txt.split("\n"):
            var comment_at := raw.find("//")
            code_lines.append(raw if comment_at == -1 else raw.substr(0, comment_at))
        var code := "\n".join(code_lines)
        # shader_type Pflicht (zeilenweise suchen: RegEx ^ matcht ohne (?m) nur String-Anfang)
        var found_type := false
        var rx_type := _re("^\\s*shader_type\\s+(spatial|canvas_item|particles)")
        for raw in code_lines:
            if rx_type.search(raw) != null:
                found_type = true
                break
        if not found_type:
            report.error("[statisch] Shader-Struktur", f, "shader_type", "Keine shader_type-Deklaration — Godot kompiliert den Shader nicht")
        # Klammern balanciert? (Kommentar-Rumpf mitrechnen — Zeichen in
        # Kommentaren sind fuer die Balanzirung egal)
        var depth := 0
        var ok := true
        for ch in code:
            if ch == "{":
                depth += 1
            elif ch == "}":
                depth -= 1
                if depth < 0:
                    ok = false
                    break
        if not ok or depth != 0:
            report.error("[statisch] Shader-Struktur", f, "Klammern", "Geschweifte Klammern nicht balanciert — Parse-Fehler im Shader")
        # iGPU-Gesetz: keine Screen-/Depth-Reads (NUR Code, nicht Kommentare)
        for forbidden in ["hint_screen_texture", "hint_depth_texture", "hint_depth_normal_texture"]:
            if code.contains(forbidden):
                report.error("[statisch] iGPU-Gesetz", f, forbidden, "Projekt-Konvention: Screen-/Depth-Read-Texturen kosten einen Backbuffer-Copy — auf der Zielhardware verboten")
        # hint_range: Default innerhalb der Range? (Kommentarzeilen auslassen)
        for raw in code_lines:
            if not raw.contains("hint_range"):
                continue
            var mr := rx_range.search(raw)
            var md := rx_default.search(raw)
            if mr != null and md != null:
                var lo := float(mr.get_string(1))
                var hi := float(mr.get_string(2))
                var dv := float(md.get_string(1))
                if dv < lo or dv > hi:
                    report.error("[statisch] Shader-Uniforms", f, raw.strip_edges(), "Default ausserhalb hint_range(%s, %s)" % [mr.get_string(1), mr.get_string(2)])
    # Uniform-Namen pro Shader einsammeln
    var uniforms := {}     # shader path -> {name: true}
    var samplers := {}     # shader path -> {name: true}
    for f in shader_files:
        var txt := FileAccess.get_file_as_string(f)
        var code_lines: Array = []
        for raw0 in txt.split("\n"):
            var comment_at := raw0.find("//")
            code_lines.append(raw0 if comment_at == -1 else raw0.substr(0, comment_at))
        var u := {}
        var s := {}
        for raw in code_lines:
            var mu := rx_uniform.search(raw)
            if mu != null:
                u[mu.get_string(2)] = true
            var ms := rx_sampler.search(raw)
            if ms != null:
                s[ms.get_string(1)] = true
        uniforms[f] = u
        samplers[f] = s
    # set_shader_parameter-Aufrufstellen sammeln und dem ladenden Shader zuordnen.
    var rx_load := _re("load\\(\\s*\"([^\"]+\\.gdshader)\"")
    var rx_set := _re("set_shader_parameter\\(\\s*\"([^\"]+)\"")
    for f in gd_files:
        var txt := FileAccess.get_file_as_string(f)
        var shaders_in_file: Array = []
        for m in rx_load.search_all(txt):
            shaders_in_file.append(m.get_string(1))
        var params: Array = []
        for m in rx_set.search_all(txt):
            params.append(m.get_string(1))
        for p in params:
            for sh_path in shaders_in_file:
                if uniforms.has(sh_path) and not uniforms[sh_path].has(p):
                    report.error("[statisch] Shader-Vertrag", f, p + " -> " + sh_path, "set_shader_parameter() auf nicht deklarierte Uniform — Wert wird still ignoriert, optischer Bug")
    # Sampler-Uniforms: mindestens EINE Set-Stelle projekt-weit?
    var all_set := {}
    for f in gd_files:
        for m in rx_set.search_all(FileAccess.get_file_as_string(f)):
            all_set[m.get_string(1)] = true
    for f in shader_files:
        for s in samplers[f]:
            if not all_set.has(s):
                report.error("[statisch] Shader-Vertrag", f, s, "Sampler-Uniform wird nirgends gesetzt — Material rendert magentafarben/schwarz")


## ---------- 3) Extreme Materialwerte ----------

static func _check_material_values(report, files: Array) -> void:
    var rx := _re("\\b(roughness|metallic)\\s*=\\s*([0-9.eE+-]+)")
    for f in files:
        var txt := FileAccess.get_file_as_string(f)
        for m in rx.search_all(txt):
            var v := float(m.get_string(2))
            if v < 0.0 or v > 1.0:
                report.error("[statisch] Materialwerte", f, "%s = %s" % [m.get_string(1), m.get_string(2)], "Wert ausserhalb [0, 1] — Godot clamped stillschweigend, Angabe ist Bug")


## ---------- 4) Asset-Inventar ----------

static func _png_dimensions(path: String) -> Vector2i:
    var fh := FileAccess.open(path, FileAccess.READ)
    if fh == null:
        return Vector2i(-1, -1)
    var head := fh.get_buffer(24)
    fh.close()
    if head.size() < 24:
        return Vector2i(-1, -1)
    if head.slice(0, 8) != PackedByteArray([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]):
        return Vector2i(-1, -1)
    var w := (int(head[16]) << 24) | (int(head[17]) << 16) | (int(head[18]) << 8) | int(head[19])
    var h := (int(head[20]) << 24) | (int(head[21]) << 16) | (int(head[22]) << 8) | int(head[23])
    return Vector2i(w, h)


static func _asset_inventory(report, gd_files: Array, tscn_files: Array) -> void:
    var files := _list_files("res://assets", [".png", ".jpg", ".jpeg", ".webp", ".glb", ".md"])
    var by_group := {}
    var by_group_bytes := {}
    for f in files:
        var inner: String = f.trim_prefix("res://assets/")
        var top: String = str(inner.split("/")[0])
        by_group[top] = int(by_group.get(top, 0)) + 1
        by_group_bytes[top] = int(by_group_bytes.get(top, 0)) + _file_size(f)
    print("[AUDIT] Asset-Inventar (assets/, gruppiert nach Ordner):")
    for g in by_group:
        print("[AUDIT]   %-12s %3d Dateien, %.1f KB" % [g, by_group[g], float(by_group_bytes[g]) / 1024.0])
    # PNG-Dimensionen
    for f in files:
        if not f.ends_with(".png"):
            continue
        var dim := _png_dimensions(f)
        if dim.x > MAX_TEXTURE_DIM or dim.y > MAX_TEXTURE_DIM:
            report.warn("[statisch] Asset-Dimensionen", f, "%dx%d" % [dim.x, dim.y], "Textur groesser als %d px — iGPU-Budget prüfen (Kompression/Resize)" % MAX_TEXTURE_DIM)
    # Namenskonvention Albedo (_c) <-> Normal (_n) je Ordner — nur Bilddateien
    # (ein GLB wie boat_speed_c.glb ist keine Albedo-Textur, .md keine Map).
    var by_dir := {}
    for f in files:
        var is_img := false
        for e in IMAGE_EXTS:
            if f.ends_with(e):
                is_img = true
                break
        if not is_img:
            continue
        var dir: String = f.get_base_dir()
        if not by_dir.has(dir):
            by_dir[dir] = []
        by_dir[dir].append(f.get_file())
    for dir in by_dir:
        var names: Array = by_dir[dir]
        var bases: Array = []
        for n in names:
            bases.append(str(n).get_basename())
        for n in names:
            var bs: String = str(n).get_basename()
            if bs.ends_with("_c"):
                var stem: String = bs.substr(0, bs.length() - 2)
                if not bases.has(stem + "_n"):
                    report.warn("[statisch] Asset-Konvention", dir, bs, "Albedo-Textur ohne passendes Normal-Map (%s_n) — Material wirkt flach/falsch beleuchtet" % stem)
            elif bs.ends_with("_n"):
                var stem2: String = bs.substr(0, bs.length() - 2)
                if not bases.has(stem2 + "_c"):
                    # Bewusst ohne Albedo (Detail-Overlay, Wasser-Shader, Fassaden-
                    # Relief, Humanoid-Gewebe) — laut docs/AUDITS.md eine erwuenschte
                    # Erinnerung, kein Fehlalarm; deshalb nicht unterdrueckt.
                    report.warn("[statisch] Asset-Konvention", dir, bs, "Normal-Map ohne passendes Albedo (%s_c)" % stem2)
    # Ungenutzte Assets: Basename ODER (gequoter) Familien-Stem nirgends
    # referenziert. Familien-Stem = Basename ohne _c/_n/_r/_m/_ao-Suffix;
    # dynamische Ladepfade (_load_pbr(tex_id + "_c.png")) nutzen genau diese
    # Ids, deshalb ist der Familien-Vergleich die tragende Regel.
    var haystack := ""
    for f in gd_files + tscn_files:
        haystack += FileAccess.get_file_as_string(f)
    for f in files:
        var base: String = f.get_file()
        # Markdown = Doku/Lizenz, kein Laufzeit-Asset: landet nicht im PCK
        # (Export-Filter), kann also kein "toter Speicher" sein. CREDITS.md
        # war schon vorher namentlich ausgenommen, ASSETS.md fiel als
        # false positive durch.
        if base.ends_with(".md"):
            continue
        var dot: int = base.rfind(".")
        var stem: String = base.substr(0, dot) if dot != -1 else base
        var family: String = stem
        for suffix in ["_c", "_n", "_r", "_m", "_ao"]:
            if stem.ends_with(suffix):
                family = stem.substr(0, stem.length() - suffix.length())
                break
        if haystack.find(base) == -1 and haystack.find("\"" + family + "\"") == -1 and haystack.find("/" + family + "\"") == -1:
            report.warn("[statisch] Asset-Nutzung", f, "", "Datei weder per Pfad noch per (gequoter) Familien-Id referenziert — toter Speicher (Einheitenverbrauch bei Export)")


static func _file_size(path: String) -> int:
    var fh := FileAccess.open(path, FileAccess.READ)
    if fh == null:
        return 0
    var n := fh.get_length()
    fh.close()
    return n
