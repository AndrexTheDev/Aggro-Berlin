class_name AuditNavigationAndAi
extends RefCounted
## ============================================================
## Audit: Navigation & KI (Phase 42)
## ------------------------------------------------------------
## Das Projekt hat BEWUSST kein Navmesh (keine NavigationRegion3D /
## NavigationAgent3D / NavigationServer-Nutzung) — NPCs folgen
## Wegpunkt-/FSM-Logik + Chunk-Generator. Dieses Modul prueft:
##
## [statisch]
##  * Navmesh-Census (erwartet: 0 — kein Pfadfinding inventiert)
##  * NpcPool Spawn-Hysterese (SPAWN_MIN < SPAWN_MAX < DESPAWN)
##  * NPC-Spawnignoriert-Startbahn? (textuell: blocks_runway fehlt)
##  * NpcPool nutzt randomize() statt Seed -> WARN (nicht seed-bar)
##  * CrowdSystem fester Seed vorhanden?
## [laufzeit/deterministisch]
##  * Airfield.blocks_runway: Bahn-Mitte/Rand/Helipad True, fern False,
##    Margin-Semantik; 48+48 seeded Zufallsproben
##  * Keine PropertyLib-Position und kein BerlinPOI liegt in der
##    Bahn-/Helipad-Freihaltezone (ausser Flugplatz-POI selbst)
## Feste Seeds: RandomNumberGenerator(seed=20261206) wo Zufall noetig.
## Start eigenständig: godot --headless --path . res://tests/audit_navigation_and_ai.tscn
## ============================================================

const MODULE := "audit_navigation_and_ai"
const SEED := 20261206


static func run(report) -> void:
    report.module_start(MODULE)
    _navmesh_census(report)
    _spawn_hysteresis(report)
    _runway_probes(report)
    _property_and_poi_vs_runway(report)
    _spawn_determinism(report)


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


static func _section_float(txt: String, const_name: String) -> float:
    var m := _re("const\\s+" + const_name + "\\s*:?=\\s*([0-9.]+)").search(txt)
    return float(m.get_string(1)) if m != null else -1.0


## ---------- 1) Navmesh-Census ----------

static func _navmesh_census(report) -> void:
    var needles := ["NavigationRegion3D", "NavigationAgent3D", "NavigationServer", "NavigationMesh"]
    var hits := 0
    for f in _list_files("res://", [".gd", ".tscn"]):
        if f.begins_with("res://tests/"):
            continue  # Audit matcht sonst seine eigenen Needles (False-Positive)
        var txt := FileAccess.get_file_as_string(f)
        for n in needles:
            if txt.contains(n):
                hits += 1
    if hits == 0:
        print("[AUDIT] Hinweis: 0 NavigationRegion3D/NavigationAgent3D/NavigationServer — kein Navmesh im Projekt; Pfadberechnung entfällt ehrlich (Wegpunkt-/FSM-KI).")
        return
    report.warn("[statisch] Navmesh", "res://", "%d Referenzen" % hits, "Navmesh-Artefakte gefunden — Pfadberechnungs-Stichproben wären nötig; Modul prueft sie (noch) nicht")


## ---------- 2) Spawn-Hysterese + Bahn-Check im Pool ----------

static func _spawn_hysteresis(report) -> void:
    var txt := FileAccess.get_file_as_string("res://scripts/npc/npc_pool.gd")
    var smin := _section_float(txt, "SPAWN_MIN")
    var smax := _section_float(txt, "SPAWN_MAX")
    var desp := _section_float(txt, "DESPAWN")
    if smin < 0.0 or smax < 0.0 or desp < 0.0:
        report.warn("[statisch] NPC-Spawn", "res://scripts/npc/npc_pool.gd", "Konstanten", "SPAWN_MIN/SPAWN_MAX/DESPAWN nicht lesbar — Hysterese nicht prüfbar")
        return
    if not (smin < smax and smax < desp):
        report.error("[statisch] NPC-Spawn", "res://scripts/npc/npc_pool.gd", "MIN %.0f / MAX %.0f / DESPAWN %.0f" % [smin, smax, desp], "Spawn-Radius muss < Despawn-Radius sein — sonst Pop-in/-out im Sichtfeld")
    if txt.find("blocks_runway") == -1:
        report.warn("[statisch] NPC-Spawn", "res://scripts/npc/npc_pool.gd", "", "NpcPool prueft Airfield.blocks_runway nicht — NPCs können auf der Startbahn/Helipad spawnen (Flugbetrieb)")


## ---------- 3) blocks_runway Vertrag ----------

static func _runway_probes(report) -> void:
    var p: Dictionary = BerlinPOI.by_id("flugplatz_tempelhof")
    if p.is_empty():
        report.error("[laufzeit] Startbahn-Freihaltezone", "res://scripts/world/berlin_poi.gd", "", "POI 'flugplatz_tempelhof' fehlt — blocks_runway kann nicht pruefen")
        return
    var base: Vector3 = p["pos"]
    var runway_c := Vector2(base.x + 150.0, base.z)   # RUNWAY_OFFSET=(150,0.02,0)
    var heli_c := Vector2(base.x + 40.0, base.z + 52.0)
    # Basisaussagen
    var probes: Array = [
        [runway_c, 0.0, true, "Bahnmitte"],
        [Vector2(runway_c.x - 130.0, runway_c.y), 0.0, true, "Westende Bahn"],
        [Vector2(runway_c.x + 130.0, runway_c.y), 0.0, true, "Ostende Bahn"],
        [Vector2(runway_c.x, runway_c.y + 11.0), 0.0, true, "Bahnrand (11 m)"],
        [Vector2(runway_c.x, runway_c.y + 11.6), 0.0, false, "knapp ausserhalb Bahnrand"],
        [heli_c, 0.0, true, "Helipad-Zentrum"],
        [Vector2(base.x, base.z), 0.0, false, "Flugplatz-POI (Einfahrt, keine Bahn)"],
        [runway_c + Vector2(4000.0, 4000.0), 0.0, false, "4 km weit weg"],
    ]
    for probe in probes:
        var pos: Vector2 = probe[0]
        var got = Airfield.blocks_runway(pos, probe[1])
        if got != probe[2]:
            report.error("[laufzeit] Startbahn-Freihaltezone", "airfield.blocks_runway", pos, "%s: erwartet %s, erhalten %s" % [probe[3], str(probe[2]), str(got)])
    # Margin-Semantik: 3 m hinter dem Bahnende + 5 m Margin muss True liefern
    var past := Vector2(runway_c.x + 133.0, runway_c.y)
    if Airfield.blocks_runway(past, 0.0) != false:
        report.error("[laufzeit] Startbahn-Freihaltezone", "airfield.blocks_runway", past, "3 m hinter Bahnende ohne Margin muss False sein")
    if Airfield.blocks_runway(past, 5.0) != true:
        report.error("[laufzeit] Startbahn-Freihaltezone", "airfield.blocks_runway", past, "3 m hinter Bahnende mit 5 m Margin muss True sein")
    # Seeded Zufallsproben: 48 in der Bahn (muessen True sein), 48 aussen (False)
    var rng := RandomNumberGenerator.new()
    rng.seed = SEED
    var bad_in := 0
    for i in range(48):
        var pt := Vector2(runway_c.x + rng.randf_range(-130.0, 130.0), runway_c.y + rng.randf_range(-11.0, 11.0))
        if Airfield.blocks_runway(pt, 0.0) != true:
            bad_in += 1
    if bad_in > 0:
        report.error("[laufzeit] Startbahn-Freihaltezone", "airfield.blocks_runway", "%d/48 seeded Proben in der Bahn" % bad_in, "Zufallsproben innerhalb der Bahn liefern False — Formel oder Offsets verletzt")
    var bad_out := 0
    for i in range(48):
        var ang := rng.randf() * TAU
        var rad := rng.randf_range(350.0, 900.0)
        var pt2 := runway_c + Vector2(cos(ang) * rad, sin(ang) * rad)
        if Airfield.blocks_runway(pt2, 0.0) != false:
            bad_out += 1
    if bad_out > 0:
        report.warn("[laufzeit] Startbahn-Freihaltezone", "airfield.blocks_runway", "%d/48 seeded Proben aussen True" % bad_out, "Proben weit ausserhalb melden True — ungewoehlich grosse Schutzzone pruefen")


## ---------- 4) Immobilien/POI vs. Freihaltezone ----------

static func _property_and_poi_vs_runway(report) -> void:
    for prop in PropertyLib.CATALOG:
        var pos: Vector3 = prop["pos"]
        if Airfield.blocks_runway(Vector2(pos.x, pos.z), 0.0):
            report.error("[laufzeit] Immobilien vs. Startbahn", "property_lib.gd", str(prop["id"]), "Kaufobjekt liegt in der Bahn-/Helipad-Freihaltezone — unlogisch platziert, nur per Flugzeug erreichbar")
    for poi in BerlinPOI.CATALOG:
        if str(poi.get("id", "")) == "flugplatz_tempelhof":
            continue
        var pos2: Vector3 = poi["pos"]
        if Airfield.blocks_runway(Vector2(pos2.x, pos2.z), 0.0):
            report.error("[laufzeit] POI vs. Startbahn", "berlin_poi.gd", str(poi.get("id", "?")), "POI liegt in der Bahn-/Helipad-Freihaltezone — Chunk-Generator raeumt drumherum weg, Standort unbrauchbar")


## ---------- 5) Determinismus der Spawn-Logik ----------

static func _spawn_determinism(report) -> void:
    for f in ["res://scripts/npc/npc_pool.gd", "res://scripts/world/crowd_system.gd"]:
        var txt := FileAccess.get_file_as_string(f)
        if txt.contains(".randomize()"):
            report.warn("[laufzeit] Seed-Determinismus", f, "randomize()", "Spawn-/Crowd-Belegung nicht reproduzierbar — Seed ueber Export/Konstante einspeisbar machen (Test-/Audit-Laeufe)")
        elif _re("_rng\\.seed\\s*=").search(txt) == null:
            report.warn("[statisch] Seed-Determinismus", f, "", "Kein fester Seed und kein randomize() — Zufallsquelle nicht auditierbar")
