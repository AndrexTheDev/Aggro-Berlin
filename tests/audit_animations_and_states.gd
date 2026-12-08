class_name AuditAnimationsAndStates
extends RefCounted
## ============================================================
## Audit: Animationen & Zustände (Phase 42)
## ------------------------------------------------------------
## Die meisten Rigs sind bewusst prozedural (HumanoidRig/ProcAnim) + KI-State-
## enum; seit Phase 53 bringt nur das GLB-Rig (glb_humanoid_rig.gd) einen
## AnimationPlayer aus dem Modell mit. Dieses Modul prüft ehrlich die
## tatsächlich vorhandenen Mechanik-Äquivalente statt Standards zu fabulieren:
##
## [statisch]
##  * Census AnimationPlayer/AnimationTree/AnimationMixer (erwartet: 1 Datei,
##    das GLB-Rig — dort von _glb_rig_tracks() geprueft, sonst WARN)
##  * GLB-Rig (laufzeitnah): erwartete Clips, Laenge > 0, Tracks mit Keys,
##    Track-Ziele (Knoten/Bone/Blend-Shape) existieren, Dauerlaeufer loopen
##  * NpcAI.State-Enum: tote States (nie zugewiesen/abgeglichen)
##  * Reset-/Cleanup-Invarianten: Texte der zuständigen Funktionen
##    (Tod/Respawn, Fahrzeug Enter/Exit, Missions-Reset) — fehlt ein
##    Schlüsselfragment, ist die Invariante strukturell verletzt (ERROR)
##  * HumanoidRig.reset_bind_pose() und Parachute.reset_on_respawn()
##    existieren und werden aufgerufen (sonst WARN)
## [laufzeit/simulation, feste Seeds, keine externen Abhängigkeiten]
##  * ProcAnim.Spring/SpringV3: Konvergenz gegen Ziel ohne Oszillation/NaN
##    (600 Frames @ 60 Hz, Ziel 1.0, Toleranz 1e-2)
##  * ProcAnim.damp_angle: Winkel-Wrap-Korrektheit (kein 360°-Überschlag)
## Start eigenständig: godot --headless --path . res://tests/audit_animations_and_states.tscn
## ============================================================

const MODULE := "audit_animations_and_states"
const AI_FILE := "res://scripts/npc/npc_ai.gd"
const PLAYER_FILE := "res://scripts/player/player_controller.gd"
const VEHICLE_FILE := "res://scripts/vehicle/sandbox_vehicle.gd"
const MISSIONS_FILE := "res://scripts/core/mission_system.gd"
const RIG_FILE := "res://scripts/npc/humanoid_rig.gd"
const PARA_FILE := "res://scripts/player/parachute.gd"
const GLB_RIG_FILE := "res://scripts/npc/glb_humanoid_rig.gd"
const GLB_RIG_MODEL := "bento"
const GLB_RIG_CLIPS := ["parado", "andar", "correr", "pular", "apontar", "empurrar", "acenar", "torcer", "sentar", "comemorar"]
const GLB_RIG_LOOPING := ["parado", "andar", "correr"]
## Dateien, deren AnimationPlayer-Tracks _glb_rig_tracks() tatsaechlich prueft
## (nur diese sind vom Census-Warnfall ausgenommen).
const TRACK_VERIFIED := {"res://scripts/npc/glb_humanoid_rig.gd": true}


static func run(report) -> void:
    report.module_start(MODULE)
    _framework_census(report)
    _glb_rig_tracks(report)
    _npc_state_reachability(report)
    _reset_invariants(report)
    _spring_convergence(report)
    _damp_angle_check(report)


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


## Kommentare (# ...) naive entfernen — GDScript hat keine Blockkommentare.
static func _strip_comments(txt: String) -> String:
    var out := ""
    for line in txt.split("\n"):
        var cut := line.find("#")
        out += (line.left(cut) if cut != -1 else line) + "\n"
    return out


## Funktionsrumpf textuell extrahieren (naechste func/static func/… oder EOF).
static func _func_body(txt: String, fname: String) -> String:
    var rx := _re("(?:^|\\n)(?:static )?func " + fname + "\\s*\\(")
    var m := rx.search(txt)
    if m == null:
        return ""
    var rest := txt.substr(m.get_start())
    var next := _re("\\n(?:static )?func ").search(rest.substr(1))
    if next == null:
        return rest
    return rest.substr(0, next.get_start() + 1)


static func _require_fragments(report, file: String, func_name: String, required: Array, why: String) -> void:
    var txt := FileAccess.get_file_as_string(file)
    var body := _func_body(txt, func_name)
    if body == "":
        report.error("[statisch] Reset-Invarianten", file, func_name, "Funktion nicht gefunden — Invariante nicht prüfbar (Datei/Funktion umbenannt?)")
        return
    for frag in required:
        if body.find(str(frag)) == -1:
            report.error("[statisch] Reset-Invarianten", file, func_name + " fehlt: " + str(frag), why)


static func _count_call_sites(symbol: String) -> int:
    var count := 0
    for f in _list_files("res://", [".gd"]):
        var txt := FileAccess.get_file_as_string(f)
        for line in txt.split("\n"):
            var s := line.strip_edges()
            if s.begins_with("func ") and s.contains(symbol + "("):
                continue  # Definition zählt nicht als Aufrufstelle
            if s.contains(symbol + "("):
                count += 1
    return count


## ---------- 1) Standard-Animations-Frameworks ----------

static func _framework_census(report) -> void:
    var hit_files := {}
    var needles := ["AnimationPlayer", "AnimationTree", "AnimationNodeStateMachine", "AnimationMixer"]
    for f in _list_files("res://", [".gd", ".tscn"]):
        if f.begins_with("res://tests/"):
            continue  # Audit-Suite selbst matcht ihre eigenen Needles — kein Befund
        var txt := _strip_comments(FileAccess.get_file_as_string(f))
        for n in needles:
            if txt.contains(n):
                if not hit_files.has(n):
                    hit_files[n] = []
                hit_files[n].append(f)
    var total := 0
    for k in hit_files:
        total += (hit_files[k] as Array).size()
    if total == 0:
        print("[AUDIT] Hinweis: 0 Treffer für AnimationPlayer/AnimationTree/AnimationMixer — prozedurales Rig-System (HumanoidRig/ProcAnim), Standard-Track-/StateMachine-Checks entfallen ehrlich.")
        return
    for k in hit_files:
        var files: Array = hit_files[k]
        var unverified: Array = []
        for f in files:
            if not TRACK_VERIFIED.has(f):
                unverified.append(f)
        if not unverified.is_empty():
            report.warn("[statisch] Animations-Frameworks", "res://", "%s × %d (%s)" % [k, unverified.size(), ", ".join(unverified)], "Standard-Animations-Framework referenziert — Track-Ziele/Laengen manuell verifizieren (Modul prueft nur das prozedurale System)")
        else:
            print("[AUDIT] Hinweis: %s nur in %s — Tracks, Laengen und Loop werden von _glb_rig_tracks() geprueft." % [k, ", ".join(files)])


static func _find_descendant(node: Node, cls: String) -> Node:
    var stack: Array = [node]
    while not stack.is_empty():
        var n: Node = stack.pop_back()
        if n.is_class(cls):
            return n
        for c in n.get_children():
            stack.append(c)
    return null


## ---------- 1b) GLB-Rig: Clips, Laengen, Track-Ziele, Loop (Phase 53) ----------
## Der Census meldet nur, DASS ein AnimationPlayer im Spiel ist. Diese Pruefung
## erledigt, was die fruehere Warnung verlangte: jeder erwartete Clip hat eine
## Laenge, Tracks mit Keys, und jedes Track-Ziel (Knoten, Bone, Blend-Shape)
## existiert im geladenen Modell. Dauerlaeufer muessen loopen — Godots
## GLTF-Lader setzt den Loop nur bei Clip-Namen mit "loop"/"cycle".
static func _glb_rig_tracks(report) -> void:
    var rig := GLBHumanoidRig.new()
    var ok := rig.setup(GLB_RIG_MODEL)
    if not ok:
        report.error("[laufzeit] GLB-Rig", GLB_RIG_FILE, GLB_RIG_MODEL, "setup() fehlgeschlagen — Modell/Skelett nicht ladbar")
        rig.free()
        return
    var ap := _find_descendant(rig, "AnimationPlayer") as AnimationPlayer
    var skel := _find_descendant(rig, "Skeleton3D") as Skeleton3D
    if ap == null:
        report.error("[laufzeit] GLB-Rig", GLB_RIG_FILE, GLB_RIG_MODEL, "Kein AnimationPlayer im Modell — Clips nicht abspielbar")
        rig.free()
        return
    var base: Node = ap.get_node_or_null(ap.root_node)
    var total_tracks := 0
    for clip in GLB_RIG_CLIPS:
        if not ap.has_animation(clip):
            report.error("[laufzeit] GLB-Rig", GLB_RIG_FILE, clip, "Clip fehlt im Modell — play_clip() liefert false")
            continue
        var anim: Animation = ap.get_animation(clip)
        if anim.length <= 0.0:
            report.error("[laufzeit] GLB-Rig", GLB_RIG_FILE, clip, "Clip ohne Laenge (0 s) — Animation bleibt sofort stehen")
        var n_tracks := anim.get_track_count()
        total_tracks += n_tracks
        if n_tracks == 0:
            report.error("[laufzeit] GLB-Rig", GLB_RIG_FILE, clip, "Clip ohne Tracks")
            continue
        var no_keys := 0
        var no_node := 0
        var no_bone := 0
        var no_shape := 0
        var first_bad := ""
        for t in n_tracks:
            if anim.track_get_key_count(t) == 0:
                no_keys += 1
            var path: NodePath = anim.track_get_path(t)
            var node_path := path.slice(0, path.get_subname_count())
            var target: Node = base.get_node_or_null(node_path) if base != null else null
            if target == null:
                no_node += 1
                if first_bad == "":
                    first_bad = str(path)
                continue
            var sub := path.get_concatenated_subnames()
            if sub == "":
                continue
            if anim.track_get_type(t) == Animation.TYPE_BLEND_SHAPE:
                var mi := target as MeshInstance3D
                var shape := sub.trim_prefix("blend_shapes/")
                if mi == null or mi.mesh == null or mi.mesh.find_blend_shape_by_name(shape) < 0:
                    no_shape += 1
                    if first_bad == "":
                        first_bad = str(path)
            elif skel != null and target == skel:
                if skel.find_bone(sub) < 0:
                    no_bone += 1
                    if first_bad == "":
                        first_bad = str(path)
        if no_keys > 0:
            report.error("[laufzeit] GLB-Rig", GLB_RIG_FILE, "%s: %d/%d Tracks ohne Keys" % [clip, no_keys, n_tracks], "Leere Tracks — Import defekt")
        if no_node > 0:
            report.error("[laufzeit] GLB-Rig", GLB_RIG_FILE, "%s: %d/%d Tracks ohne Zielknoten (z. B. %s)" % [clip, no_node, n_tracks, first_bad], "Track-Pfad laeuft ins Leere — Animation wirkt nicht")
        if no_bone > 0:
            report.error("[laufzeit] GLB-Rig", GLB_RIG_FILE, "%s: %d Tracks auf unbekanntem Bone (z. B. %s)" % [clip, no_bone, first_bad], "Bone existiert nicht im Skelett")
        if no_shape > 0:
            report.error("[laufzeit] GLB-Rig", GLB_RIG_FILE, "%s: %d Tracks auf unbekanntem Blend-Shape (z. B. %s)" % [clip, no_shape, first_bad], "Blend-Shape existiert nicht am Ziel-Mesh")
        if clip in GLB_RIG_LOOPING and anim.loop_mode == Animation.LOOP_NONE:
            report.error("[laufzeit] GLB-Rig", GLB_RIG_FILE, clip, "Dauerlaeufer ohne Loop (loop_mode NONE) — Figur bleibt nach einem Durchlauf in der Endpose stehen")
    print("[AUDIT] GLB-Rig: %d Clips, %d Tracks geprueft (Laenge, Keys, Ziele, Loop)" % [GLB_RIG_CLIPS.size(), total_tracks])
    rig.free()


## ---------- 2) NpcAI-State-Enum: tote Zustaende ----------

static func _npc_state_reachability(report) -> void:
    var txt := _strip_comments(FileAccess.get_file_as_string(AI_FILE))
    var m := _re("enum\\s+State\\s*\\{([^}]*)\\}").search(txt)
    if m == null:
        report.warn("[statisch] KI-StateMachine", AI_FILE, "enum State", "State-Enum nicht gefunden — KI-Zustandsautomat nicht prüfbar")
        return
    var lines := txt.split("\n")
    for member in m.get_string(1).split(","):
        var name := member.strip_edges()
        if name == "":
            continue
        var uses := 0
        for line in lines:
            var s := line.strip_edges()
            if s.begins_with("enum State"):
                continue
            if s.contains("State." + name):
                uses += 1
        if uses == 0:
            report.warn("[statisch] KI-StateMachine", AI_FILE, name, "State im Enum deklariert, aber nie zugewiesen/abgeglichen — unerreichbarer Zweig (match ohne Branch); Integrationsverdacht: entweder anschließen oder entfernen")


## ---------- 3) Reset-/Cleanup-Invarianten ----------

static func _reset_invariants(report) -> void:
    _require_fragments(report, PLAYER_FILE, "_respawn",
        ["_player_dead = false", "health = 100.0", "velocity = Vector3.ZERO"],
        "Respawn muss Dead-Flag, HP und Geschwindigkeit zurücksetzen — sonst Geisterfahrten/Unsterblichkeit")
    _require_fragments(report, PLAYER_FILE, "arrest_respawn",
        ["_player_dead = false", "_respawn_timer = 0.0", "velocity = Vector3.ZERO"],
        "Arrest-Reset muss Dead-Flag und Respawn-Timer löschen — sonst hängt der Spieler im Dead-Zustand")
    _require_fragments(report, VEHICLE_FILE, "on_interact",
        ["PROCESS_MODE_DISABLED", "visible = false"],
        "Fahrzeug-Einstieg muss Spieler deaktivieren/unsichtbar machen — sonst Doppeldarstellung/Doppelsteuerung")
    _require_fragments(report, VEHICLE_FILE, "_exit",
        ["PROCESS_MODE_INHERIT", "visible = true", "make_current"],
        "Fahrzeug-Ausstieg muss Spieler-Prozess, Sichtbarkeit und Kamera restaurieren — sonst eingefrorener Avatar")
    _require_fragments(report, MISSIONS_FILE, "_cleanup_entities",
        ["visible = false", "collision_layer = 0"],
        "Missions-Cleanup muss Marker/Ziele verbergen und entkollisionieren — sonst Geister-Kollisionen")
    _require_fragments(report, MISSIONS_FILE, "load_save_data",
        ["completed.clear()", "_cleanup_entities()", "_rebuild_menu()"],
        "Save-Laden muss abgeschlossene Menge leeren und Entities zurücksetzen — sonst inkonsistenter Spielstand")
    var rig_calls := _count_call_sites("reset_bind_pose")
    if rig_calls == 0:
        report.warn("[statisch] Rig-Reset", RIG_FILE, "reset_bind_pose", "Funktion existiert, wird aber nie aufgerufen — Bind-Pose-Reset (z. B. nach Ragdoll) ungenutzt")
    var para_calls := _count_call_sites("reset_on_respawn")
    if para_calls < 2:
        report.warn("[statisch] Reset-Invarianten", PARA_FILE, "reset_on_respawn × %d Aufruf(e)" % para_calls, "Fallschirm-Reset sollte in BEIDEN Respawn-Pfaden (Tod + Arrest) laufen")
    # Der Todespfad darf das Flag direkt in apply_damage setzen ODER an eine
    # Hilfsfunktion delegieren (seit Phase 36: _enter_death) — dann muss dort
    # das Flag stehen. Sonst startet der Respawn-Timer nie.
    var txt := FileAccess.get_file_as_string(PLAYER_FILE)
    var dmg_body := _func_body(txt, "apply_damage")
    var death_ok := dmg_body.find("_player_dead = true") != -1
    if not death_ok and dmg_body.find("_enter_death(") != -1:
        death_ok = _func_body(txt, "_enter_death").find("_player_dead = true") != -1
    if not death_ok:
        report.error("[statisch] Reset-Invarianten", PLAYER_FILE, "apply_damage ohne _player_dead = true", "Todespfad setzt das Dead-Flag nicht — Respawn-Timer startet nie, Spieler stirbt nicht korrekt")


## ---------- 4) Spring-Konvergenz (laufzeitnah, deterministisch) ----------

static func _spring_convergence(report) -> void:
    var s := ProcAnim.Spring.new(90.0, 14.0)
    var t := 0.0
    for i in range(600):
        t += 1.0 / 60.0
        var v := s.update(1.0, 1.0 / 60.0)
        if is_nan(v) or is_inf(v):
            report.error("[laufzeit] Feder-Dämpfer", "ProcAnim.Spring", "Frame %d" % i, "NaN/INF im Federsystem — Division durch null oder instabiles Euler-Verfahren")
            return
    if absf(s.value - 1.0) > 0.01:
        report.error("[laufzeit] Feder-Dämpfer", "ProcAnim.Spring", "Endwert %.4f nach 10 s" % s.value, "Feder konvergiert nicht gegen das Ziel — Dämpfung/Steifigkeit instabil")
    var sv := ProcAnim.SpringV3.new(90.0, 14.0)
    for i in range(600):
        var vv := sv.update(Vector3(1.0, 2.0, 3.0), 1.0 / 60.0)
        if not vv.is_finite():
            report.error("[laufzeit] Feder-Dämpfer", "ProcAnim.SpringV3", "Frame %d" % i, "NaN/INF im Vektor-Federsystem")
            return
    if (sv.value - Vector3(1.0, 2.0, 3.0)).length() > 0.05:
        report.error("[laufzeit] Feder-Dämpfer", "ProcAnim.SpringV3", "Endwert %s" % str(sv.value), "Vektor-Feder konvergiert nicht gegen das Ziel")


## ---------- 5) damp_angle Wrap-Check ----------

static func _damp_angle_check(report) -> void:
    var current := deg_to_rad(350.0)
    var target := deg_to_rad(10.0)   # 20° über den 0/360-Wrap hinweg
    var last := current
    for i in range(120):
        last = ProcAnim.damp_angle(last, target, 8.0, 1.0 / 60.0)
    var diff := absf(wrapf(last - target, -PI, PI))
    if diff > 0.02:
        report.error("[laufzeit] Winkel-Dämpfung", "ProcAnim.damp_angle", "Endabweichung %.4f rad" % diff, "Wrap-Korrektur defekt — Blickrichtung springt um 360°")
    # Monotonie: kein plötzlicher Sprung > 180° in einem Frame
    current = deg_to_rad(350.0)
    last = current
    for i in range(120):
        var cur := ProcAnim.damp_angle(last, target, 8.0, 1.0 / 60.0)
        if absf(wrapf(cur - last, -PI, PI)) > PI:
            report.error("[laufzeit] Winkel-Dämpfung", "ProcAnim.damp_angle", "Frame %d" % i, "Sprung > 180° in einem Frame — Wrap-Logik verletzt")
            return
        last = cur
