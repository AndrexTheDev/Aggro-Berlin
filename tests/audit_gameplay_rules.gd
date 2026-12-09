class_name AuditGameplayRules
extends RefCounted
## ============================================================
## Audit: Spiel-Logik & Grenzwerte (Phase 42)
## ------------------------------------------------------------
## [laufzeit/deterministisch, feste Seeds wo noetig]
##  * FlightLib: rotation_speed/top_speed endlich und sinnvoll
##    (Rotation < Top-Speed, beide > 0); landing_is_safe/-damage
##    Monotonie-Grenzfaelle (0 m/s sicher, 100 m/s letal)
##  * BikeLib: turn_radius(0) = Geradeaus, lean_angle(0) = 0,
##    Wheelie-Schwelle/Deckel, speed_kmh
##  * LifeLib: density/civ_target/traffic_target fuer 0..24 h endlich,
##    >= 0, Wrap-Aequivalenz density(-1) == density(23)
##  * PropertyLib: Katalog-IDs eindeutig, price > 0, weekly >= 0,
##    resale <= price, Break-even endlich (nur mit Einkommen; weekly 0 nur
##    bei Verstecken), weeks_elapsed(0) == 0,
##    weeks_elapsed(negativ) == 0 (geclampt), by_id(unbekannt) leer,
##    total_weekly([]) == 0
##  * BerlinPOI: IDs eindeutig, jeder POI blockt seine Flaeche
##    (blocks(pos) == true), nearest() findet irgendetwas
##  * Save/Load: FileAccess store_var/load_var Roundtrip; identische
##    Bodies erzeugen identische Bytes (Serialisierungs-Determinismus)
## [statisch]
##  * Division/Modulo durch Literal-Null in Skripten -> ERROR
##  * randomize()-Aufrufe (nicht reproduzierbare Weltbelegung) -> WARN
## Hinweis: HP/Schaden-Edge-Cases laufen ueber die Phasentests
## (apply_damage ist instanzgebunden, nicht statisch aufrufbar).
## Start eigenständig: godot --headless --path . res://tests/audit_gameplay_rules.tscn
## ============================================================

const MODULE := "audit_gameplay_rules"


static func run(report) -> void:
    report.module_start(MODULE)
    _flight_rules(report)
    _bike_rules(report)
    _life_rules(report)
    _property_rules(report)
    _poi_rules(report)
    _save_determinism(report)
    _static_checks(report)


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


static func _finite(v: float) -> bool:
    return not (is_nan(v) or is_inf(v))


## ---------- FlightLib ----------

static func _flight_rules(report) -> void:
    var rot := FlightLib.rotation_speed()
    var top := FlightLib.top_speed()
    if not _finite(rot) or rot <= 0.0:
        report.error("[laufzeit] FlightLib", "rotation_speed", str(rot), "Rotationsgeschwindigkeit nicht endlich/positiv — Flugzeug kann nie abheben")
    if not _finite(top) or top <= 0.0:
        report.error("[laufzeit] FlightLib", "top_speed", str(top), "Top-Speed nicht endlich/positiv — Schub/Drag unplausibel")
    if _finite(rot) and _finite(top) and rot >= top:
        report.error("[laufzeit] FlightLib", "Rotation >= Top-Speed", "%.1f >= %.1f m/s" % [rot, top], "Flugzeug wuerde nie die Rotationstempo erreichen — Bahnlaenge wertlos")
    if FlightLib.landing_is_safe(0.0, true) != true:
        report.error("[laufzeit] FlightLib", "landing_is_safe(0, true)", "", "Sanfte Landung gilt als unsicher — Widerspruch in der Grenzwert-Logik")
    if FlightLib.landing_is_safe(100.0, true) != false:
        report.error("[laufzeit] FlightLib", "landing_is_safe(100, true)", "", "100 m/s Sinkrate gilt als sicher — Fallschaden-Check defekt")
    if FlightLib.landing_damage(100.0, false) < FlightLib.landing_damage(5.0, true):
        report.error("[laufzeit] FlightLib", "landing_damage Monotonie", "", "Aufschlagschaden faellt mit hoeherer Sinkrate — Formel invertiert")
    if FlightLib.lift_coeff(0.0) <= 0.0:
        report.error("[laufzeit] FlightLib", "lift_coeff(0)", str(FlightLib.lift_coeff(0.0)), "Auftriebsbeiwert bei 0 Anstellwinkel <= 0 — Flugzeug traegt nicht")


## ---------- BikeLib ----------

static func _bike_rules(report) -> void:
    if absf(BikeLib.turn_radius(0.0) - 10000.0) > 0.01:
        report.error("[laufzeit] BikeLib", "turn_radius(0)", str(BikeLib.turn_radius(0.0)), "Geradeausfahrt muss Fast-Unendlich-Radius liefern — Divisions-Schutz defekt")
    var r90 := BikeLib.turn_radius(PI / 2.0)
    if not _finite(r90) or r90 <= 0.0:
        report.error("[laufzeit] BikeLib", "turn_radius(90°)", str(r90), "Vollausschlag muss endlichen positiven Radius liefern")
    if BikeLib.lean_angle(0.0, 1.0) != 0.0:
        report.error("[laufzeit] BikeLib", "lean_angle(0)", str(BikeLib.lean_angle(0.0, 1.0)), "Bei Tempo 0 darf das Bike nicht lehnen")
    var lean := BikeLib.lean_angle(35.0, 1.0)
    if not _finite(lean) or absf(lean) > MAX_LEAN_GUARD:
        report.error("[laufzeit] BikeLib", "lean_angle Deckel", str(lean), "Neigungswinkel ausserhalb MAX_LEAN — Sturz-/Sitz-Logik unplausibel")
    if BikeLib.wheelie_angle(0.0, 10.0) != 0.0:
        report.error("[laufzeit] BikeLib", "wheelie_angle(0 Gas)", str(BikeLib.wheelie_angle(0.0, 10.0)), "Ohne Gas kein Wheelie")
    if BikeLib.speed_kmh(0.0) != 0.0:
        report.error("[laufzeit] BikeLib", "speed_kmh(0)", str(BikeLib.speed_kmh(0.0)), "Tempo 0 muss 0 km/h anzeigen")


const MAX_LEAN_GUARD := 1.6   # > MAX_LEAN (rad, ~60°) als Fehlersignal


## ---------- LifeLib ----------

static func _life_rules(report) -> void:
    for h in range(24):
        var d := LifeLib.density(float(h))
        if not _finite(d) or d < 0.0 or d > 1.0:
            report.error("[laufzeit] LifeLib", "density(%d)" % h, str(d), "Dichte ausserhalb [0, 1] oder NaN — Pool-Caps entgleisen")
        var civ := LifeLib.civ_target(10, float(h))
        var tra := LifeLib.traffic_target(10, float(h))
        if civ < 1 or civ > 10 or tra < 1 or tra > 10:
            report.error("[laufzeit] LifeLib", "Ziele %d Uhr" % h, "civ %d / traffic %d" % [civ, tra], "Ziel-Caps ausserhalb [1, base] — NPC-Manager spawnt falsch")
    if LifeLib.density(-1.0) != LifeLib.density(23.0):
        report.error("[laufzeit] LifeLib", "density Wrap", "density(-1) != density(23)", "fposmod-Wrap defekt — negative Stunden fehlinterpretiert")
    if LifeLib.density(24.0) != LifeLib.density(0.0):
        report.error("[laufzeit] LifeLib", "density(24)", "", "density(24) != density(0) — Tages-Wrap defekt")
    if LifeLib.density(-100.0) != LifeLib.density(20.0):  # -100 mod 24 = -4 -> 20
        report.error("[laufzeit] LifeLib", "density(-100)", "", "Grosse negative Stunde nicht korrekt umbrochen")


## ---------- PropertyLib ----------

static func _property_rules(report) -> void:
    var seen := {}
    for p in PropertyLib.CATALOG:
        var id := str(p.get("id", ""))
        if id == "":
            report.error("[laufzeit] PropertyLib", "CATALOG", "leerer id", "Katalog-Eintrag ohne id — by_id() unbrauchbar")
            continue
        if seen.has(id):
            report.error("[laufzeit] PropertyLib", "CATALOG", id, "Doppelte Katalog-id — Speicher-/Save-Verwirrung")
        seen[id] = true
        var price := float(p.get("price", 0))
        var weekly := float(p.get("weekly", 0))
        if price <= 0.0:
            report.error("[laufzeit] PropertyLib", id, "price %.0f" % price, "Preis <= 0 — Break-even nicht berechenbar, Immobilie verschenkt")
        if weekly < 0.0:
            report.error("[laufzeit] PropertyLib", id, "weekly %.0f" % weekly, "Negative Wochenrate — Spieler zahlt drauf ohne Grund")
        var resale := PropertyLib.resale_value(id)
        if resale < 0 or resale > int(price):
            report.error("[laufzeit] PropertyLib", id, "resale %d vs price %.0f" % [resale, price], "Wiederverkaufswert ausserhalb [0, Preis]")
        var be := PropertyLib.break_even_weeks(id)
        # Phase 74: Verstecke ohne Einkommen (weekly 0) haben bewusst kein
        # Break-even (0.0) — nur Objekte mit Rate muessen ein endliches haben.
        if weekly > 0.0 and (not _finite(be) or be <= 0.0):
            report.error("[laufzeit] PropertyLib", id, "break_even %.2f" % be, "Break-even nicht endlich/positiv — HUD zeigt Unsinn")
        if weekly <= 0.0 and not PropertyLib.is_hideout(id):
            report.error("[laufzeit] PropertyLib", id, "weekly 0", "Objekt ohne Einkommen ist kein Versteck — Break-even nicht berechenbar")
        var payout := PropertyLib.weekly_payout(id, 0.0)
        var payout_late := PropertyLib.weekly_payout(id, 1000.0)
        if payout < 0 or payout_late < 0:
            report.error("[laufzeit] PropertyLib", id, "payout %d/%d" % [payout, payout_late], "Auszahlung negativ")
        if payout_late > payout:
            report.error("[laufzeit] PropertyLib", id, "verfall %d > %d" % [payout_late, payout], "Verfall erhoeht die Rate — MIN_UPKEEP-Logik invertiert")
    if PropertyLib.weeks_elapsed(0.0) != 0:
        report.error("[laufzeit] PropertyLib", "weeks_elapsed(0)", str(PropertyLib.weeks_elapsed(0.0)), "0 Stunden muessen 0 Wochen ergeben")
    if PropertyLib.weeks_elapsed(-1.0) != 0:
        report.error("[laufzeit] PropertyLib", "weeks_elapsed(-1)", str(PropertyLib.weeks_elapsed(-1.0)), "Negativer Eingang muss auf 0 Wochen geclampt werden — sonst zeigt das HUD negative Wochen (Vertrag seit 2026-12-07)")
    if not PropertyLib.by_id("___existiert_nicht___").is_empty():
        report.error("[laufzeit] PropertyLib", "by_id(unbekannt)", "", "Unbekannte id liefert nicht-leeren Eintrag — Katalog-Lookup undicht")
    if PropertyLib.total_weekly([]) != 0:
        report.error("[laufzeit] PropertyLib", "total_weekly([])", str(PropertyLib.total_weekly([])), "Leere Liste muss 0 ergeben — reduce ohne Seed defekt")
    if absf(PropertyLib.upkeep_factor(0.0) - 1.0) > 0.001:
        report.error("[laufzeit] PropertyLib", "upkeep_factor(0)", str(PropertyLib.upkeep_factor(0.0)), "Frisches Objekt muss Faktor 1.0 haben")
    if absf(PropertyLib.upkeep_factor(14.0) - PropertyLib.MIN_UPKEEP) > 0.01:
        report.error("[laufzeit] PropertyLib", "upkeep_factor(14)", str(PropertyLib.upkeep_factor(14.0)), "Verfall muss bei MIN_UPKEEP enden")


## ---------- BerlinPOI ----------

static func _poi_rules(report) -> void:
    var seen := {}
    for p in BerlinPOI.CATALOG:
        var id := str(p.get("id", ""))
        if id == "":
            report.error("[laufzeit] BerlinPOI", "CATALOG", "leerer id", "POI ohne id")
            continue
        if seen.has(id):
            report.error("[laufzeit] BerlinPOI", "CATALOG", id, "Doppelte POI-id")
        seen[id] = true
        var pos: Vector3 = p["pos"]
        if not BerlinPOI.blocks(Vector2(pos.x, pos.z), 0.0):
            report.warn("[laufzeit] BerlinPOI", id, "pos %s" % str(pos), "POI blockt seinen eigenen Standort nicht — Chunk-Generator baut hinein")
    var best := BerlinPOI.nearest(Vector3(0.0, 0.0, 0.0))
    if best.is_empty() or not best.has("pos"):
        report.error("[laufzeit] BerlinPOI", "nearest", "", "nearest() findet keinen POI — Marker/Reise-Logik crasht bei ungueltiger Position")


## ---------- Save/Load Roundtrip ----------

static func _save_determinism(report) -> void:
    var sample := {
        "active": "quellholz_01",
        "completed": ["a", "b", "c"],
        "money": 12345,
        "armor": 42.5,
        "wanted": 3,
        "flags": {"safehouse_owned": true, "intro_seen": true},
        "pos": Vector3(12.5, 0.25, -88.75),
        "ratio": 0.75,
    }
    var p1 := "user://audit_save_roundtrip_a.tmp"
    var p2 := "user://audit_save_roundtrip_b.tmp"
    var f1 := FileAccess.open(p1, FileAccess.WRITE)
    var f2 := FileAccess.open(p2, FileAccess.WRITE)
    if f1 == null or f2 == null:
        report.error("[laufzeit] Save/Load", "user://", "", "Temp-Datei nicht schreibbar — Save-Pfad user://audit_* blockiert?")
        return
    f1.store_var(sample)
    f2.store_var(sample)
    f1.close()
    f2.close()
    # Byte-Determinismus: gleiche Struktur -> identische Bytes
    var b1 := FileAccess.get_file_as_bytes(p1)
    var b2 := FileAccess.get_file_as_bytes(p2)
    if b1 != b2:
        report.error("[laufzeit] Save/Load", "store_var Bytes", "%d vs %d Bytes" % [b1.size(), b2.size()], "Identische Struktur serialisiert zu unterschiedlichen Bytes — Save-Determinismus verletzt")
    # Roundtrip: Daten muessen exakt ueberleben
    var f3 := FileAccess.open(p1, FileAccess.READ)
    var back = f3.get_var() if f3 != null else null
    if f3 != null:
        f3.close()
    if typeof(back) != TYPE_DICTIONARY:
        report.error("[laufzeit] Save/Load", p1, "", "get_var() liefert kein Dictionary — Roundtrip defekt")
    else:
        if str(back.get("active", "")) != "quellholz_01" or int(back.get("money", -1)) != 12345 or not bool(back.get("flags", {}).get("safehouse_owned", false)):
            report.error("[laufzeit] Save/Load", p1, "", "Roundtrip veraendert Werte — Speichern/Laden nicht treu")
        var pos = back.get("pos")
        if pos == null or (pos as Vector3 - Vector3(12.5, 0.25, -88.75)).length() > 0.001:
            report.error("[laufzeit] Save/Load", p1, "pos", "Vector3 ueberlebt den Roundtrip nicht — Save-Format-Bruch")
    DirAccess.remove_absolute(p1)
    DirAccess.remove_absolute(p2)


## ---------- Statik: Div/0 + randomize ----------

## String-Literale entfernen (inkl. \\"-Escapes), danach greift nur noch echter Code.
static func _strip_strings(line: String) -> String:
    var out := ""
    var in_str := false
    var esc := false
    for ch in line:
        if esc:
            esc = false
            continue
        if ch == "\\":
            esc = true
            continue
        if ch == "\"":
            in_str = not in_str
            continue
        if not in_str:
            out += ch
    return out


static func _static_checks(report) -> void:
    var rx_div := _re("[/%]\\s*0+(\\.0+)?(?:$|[^0-9.])")
    for f in _list_files("res://scripts", [".gd"]) + _list_files("res://tests", [".gd"]):
        var txt := FileAccess.get_file_as_string(f)
        for raw in txt.split("\n"):
            var no_comment := raw.left(maxi(raw.find("#"), 0)) if raw.find("#") != -1 else raw
            var line := _strip_strings(no_comment).strip_edges()
            if rx_div.search(line) != null:
                report.error("[statisch] Division durch Null", f, line.left(60), "Literal-Null als Divisor/Modul — Laufzeitfehler zur Laufzeit garantiert")
    var rx_rand := _re("\\.randomize\\(\\)")
    for f in _list_files("res://scripts", [".gd"]):
        var txt := FileAccess.get_file_as_string(f)
        var count := rx_rand.search_all(txt).size()
        for i in range(count):
            report.warn("[statisch] Seed-Determinismus", f, "randomize() × %d" % count, "Zufallsinitialisierung ohne Seed — Verhalten zwischen Laeufen nicht reproduzierbar (Audit/Tests)")
