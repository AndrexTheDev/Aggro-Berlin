# Audit-Suite (Phase 42) — Regeln, Schwellen, Anpassung

Automatisierte, deterministische Prüf-Suite für alle nicht-geometrischen,
systemübergreifenden Fehlerquellen. Kein Ersatz für die Phasentests
(`phase*_test.tscn`) — ergänzt sie um **statische/strukturelle** und
**laufzeitnahe** Invarianten über den gesamten Projektbaum.

## Aufruf

Einheitlicher Runner (exakt):

```bash
godot --headless --path . --script res://tests/run_all_audits.gd
echo $?   # 1 sobald >= 1 ERROR, sonst 0
```

Jedes Modul ist zusätzlich eigenständig startbar:

```bash
godot --headless --path . res://tests/audit_scene_integrity.tscn
godot --headless --path . res://tests/audit_animations_and_states.tscn
godot --headless --path . res://tests/audit_materials_and_shaders.tscn
godot --headless --path . res://tests/audit_navigation_and_ai.tscn
godot --headless --path . res://tests/audit_gameplay_rules.tscn
godot --headless --path . res://tests/audit_code_and_perf.tscn
```

Ergebnisbearbeitung: jeder Befund trägt **Schweregrad** (`ERROR`/`WARN`),
**Bereich** (mit Präfix `[statisch]` oder `[laufzeit]`), **Pfad**,
**Messwert** und eine **konkrete Ursache** inkl. Handlungsvorschlag.
Am Ende: Gesamtübersicht je Modul + Top-Treffer. Exit-Code semantics sind
identisch (Standalone-Wrapper und Runner).

## Module und was sie prüfen

### 1. `tests/audit_scene_integrity.gd` — Szenen/Ressourcen/Code-Verträge
- [statisch] `load()`/`preload()`- und `ext_resource`-Pfade existieren
  (dynamische Pfade mit trailing `/`/`%` werden ausgenommen)
- [statisch] `.tscn`-Graph: Node-Pfade (`NodePath("…")` relativ zum
  Besitzer, `%UniqueName`), `[connection]`-Quelle/-Ziel existieren;
  `_on*`-Handler müssen im Ziel-Skript auftauchen (ERROR),  sonstige
  Methoden WARN (native/geerbt, textuell unsichtbar); Signal- vs.
  Methoden-Parameteranzahl (klammer-sensitiv) WARN
- [statisch] Autoloads: Datei existiert, Name ≠ `class_name`;
  Reihenfolge-/Zyklusrisiko **nur** in `_ready()`/`_enter_tree`
  (kommentarfrei) — kein Lärm durch spätere Laufzeit-Referenzen
- [statisch] Input-Map: Code-Nutzung ⊆ project.godot (ERROR),
  definierte-aber-nie-benutzte Actions WARN; `ui_*`-Editor-Built-ins
  ohne Projekt-Definition WARN (Godot 4 injiziert sie nicht zur Laufzeit)
- [statisch] Collision Layer/Masken: Bits jenseits der benannten
  3D-Physics-Layer (aktuell 1–6) WARN
- [statisch] Gruppen: abgefragte Gruppe ohne Provider (WARN)
- [laufzeit] Jede `.tscn` lädt als `PackedScene` (ohne Instanziierung —
  das leisten die Phasentests)

### 2. `tests/audit_animations_and_states.gd` — Animation & Zustände
Das Projekt nutzt bewusst **kein** AnimationPlayer/AnimationTree/StateMachine —
prozedurale Rigs (HumanoidRig, ProcAnim) + KI-FSM (`NpcAI.State`). Geprüft:
- [statisch] Census Standard-Frameworks (erwartet: 0 — Infonote statt Fehler)
- [statisch] `NpcAI.State`-Enum: tote States (nie zugewiesen/abgeglichen) WARN
  (Befund: `FOLLOW` — deklariert, nie benutzt)
- [statisch] Reset-/Cleanup-Invarianten als Pflichtfragmente:
  `_respawn`/`arrest_respawn` (Dead-Flag, `health = 100.0`, `velocity = 0`),
  Fahrzeug `on_interact`/`_exit` (PROTESS_MODE_DISABLED/INHERIT, Sichtbarkeit,
  Kamera), `Missions._cleanup_entities`, `load_save_data`, Death-Pfad
  (`_player_dead = true`); fehlende Fragmente = ERROR
- [laufzeit] `ProcAnim.Spring`/`SpringV3`: Konvergenz gegen Ziel ohne NaN/INF
  (600 Frames @ 60 Hz, Toleranz 1e-2/5e-2); `damp_angle`: Wrap-Korrektheit,
  kein >180°-Sprung

### 3. `tests/audit_materials_and_shaders.gd` — Material/Shader/Assets
- [statisch] `.gdshader`: `shader_type` vorhanden, Klammern balanciert,
  `hint_range`-Defaults in Range; **iGPU-Gesetz**: `hint_screen_texture` /
  `hint_depth_texture` = ERROR (Projekt-Konvention)
- [statisch] Uniform ↔ `set_shader_parameter()`-Vertrag: gesetzte Parameter
  müssen deklariert sein (ERROR); Sampler-Uniforms ohne einzige Set-Stelle
  (ERROR — rendert magentafarben)
- [statisch] `roughness`/`metallic` außerhalb [0, 1] (ERROR — Godot clamped still)
- [statisch] Asset-Inventar (`assets/`): Anzahl/Bytes je Ordner; PNG ≤ 2048 px;
  Konvention Albedo `_c` ↔ Normal `_n`; **ungenutzte Assets** über
  Basisnamen UND gequoteten Familien-Stem (siehe unten) WARN

### 4. `tests/audit_navigation_and_ai.gd` — Navigation & KI
Ehrlich ohne Navmesh: Census = 0 (Infonote). Dafür:
- [statisch] Spawn-Hysterese `SPAWN_MIN < SPAWN_MAX < DESPAWN` (ERROR);
  `blocks_runway` im NpcPool? (WARN — fehlt derzeit); `randomize()` ohne Seed
- [laufzeit] `Airfield.blocks_runway`: Bahnmitte/-ende/-rand/Helipad = true,
  POI-Einfahrt/fern = false, Margin-Semantik; 96 seeded Zufallsproben
- [laufzeit] Keine `PropertyLib`-Position, kein `BerlinPOI` in der
  Freihaltezone (ERROR bei Treffer — Standort nur per Flugzeug erreichbar)

### 5. `tests/audit_gameplay_rules.gd` — Spiel-Logik & Determinismus
- [laufzeit] FlightLib (Rotation < Top-Speed, endlich, landing-Grenzen),
  BikeLib (turn_radius(0) = 1e4, lean/wheelie/speed_kmh), LifeLib
  (density/civ/traffic 0–24 h, Wrap-Äquivalenzen), PropertyLib (IDs
  eindeutig, `weeks_elapsed(0) == 0`, `total_weekly([]) == 0`,
  `by_id` unbekannt → `{}`, Verfall monoton), BerlinPOI (IDs eindeutig,
  `nearest` nicht-leer, `blocks(own_pos) == true`)
- [laufzeit] Save/Load: `FileAccess.store_var`/`get_var`-Roundtrip treu,
  identische Bytes bei identischer Struktur (Determinismus)
- [statisch] Literal-Null als Divisor/Modul → ERROR (String-Literale und
  Kommentare entfernt; vorher 7 False-Positives durch „A–Z/0–9“-Texte)
- [statisch] `randomize()`-Aufrufe (nicht reproduzierbare Weltbelegung) WARN

### 6. `tests/audit_code_and_perf.gd` — Code & Performance
- [statisch] Hot-Loops (`_process`/`_physics_process`): Wortgrenzen-Zählung
  von `get_node`/`find_child`/`load`/`preload`/`instantiate`/`print(s)` —
  „can_load(…“ ist KEIN Treffer
- [statisch] Monolith-Skripte > `MONOLITH_LIMIT` (500 Zeilen) WARN;
  `.tscn` mit > `SCENE_NODE_LIMIT` (300) Nodes WARN
- [statisch] Ungenutzte Signale WARN; `@export` ohne Typ WARN;
  > `PRINT_LIMIT` (15) print()-Aufrufe WARN
- [laufzeit] Monitore `TIME_FPS`, `MEMORY_STATIC`, `OBJECT_NODE_COUNT`,
  `OBJECT_ORPHAN_NODE_COUNT` — nur Messung, keine Schwellen (CI-Varianz)

## Schwellen anpassen

Alle Grenzen sind `const` am Anfang der Module:

| Konstante | Default | Wo |
| --- | --- | --- |
| `MONOLITH_LIMIT` | 500 | `audit_code_and_perf.gd` |
| `SCENE_NODE_LIMIT` | 300 | `audit_code_and_perf.gd` |
| `PRINT_LIMIT` | 15 | `audit_code_and_perf.gd` |
| `HOT_FUNCS` / `HOT_PATTERNS` | s.o. | `audit_code_and_perf.gd` |
| `MAX_TEXTURE_DIM` | 2048 | `audit_materials_and_shaders.gd` |
| `SEED` (RandomNumberGenerator) | 20261206 | `audit_navigation_and_ai.gd` |

Monolith-Grenze: das Projekt hat `game.gd` mit 1388 Zeilen — die Suite
meldet das bewusst als WARN (11 Dateien über 500). Wer nur echte Ausreißer
will, setzt `MONOLITH_LIMIT = 800` (dann treffen nur game/park_system/
player_controller/world_streamer/sandbox_vehicle zu).

## Asset-„ungenutzt“-Erkennung (wichtig)

Ladepfade werden hier **dynamisch** gebaut (`_load_pbr(tex_id + "_c.png")`,
`MODEL_DIR + id + ".glb"`). Basisnamen-Vergleich allein meldet sonst ALLE
34 Texturen als tot. Die Regel ist deshalb zweistufig:
1. Basename wörtlich im Code/Szene vorhanden, **oder**
2. (gequotete) Familien-Id vorhanden (Basisname ohne `_c/_n/_r/_m/_ao`).

`detail_n.png`/`water_n.png` haben kein `_c`-Gegenstück (Micro-Overlay bzw.
Shader-Normale) — die `_n`-ohne-`_c`-Warnung ist erwünscht, nicht falsch.

## Stand / Grenzen (ehrlich)

- **CI-Status (2026-12-06, Commit `d177e7f`): Audit-Suite läuft grün —
  `exit=0`, 0 Fehler, 14 Warnungen, Gesamtzeit ≈ 1,6 s.** Alle 6 Module
  laden und laufen im Headless-Runner (Breadcrump-Datei-Log bestätigt
  Modul-Grenzen, Phase 7 lud die 3 Produktions-Szenen).
  Das **VOLLBEFUND**-Diagramm (`AUDIT_FULL=1`) hängt den kompletten
  Befund (ohne Top-N-Cap) an das Job-Log an.
- In dieser Umgebung existierte **kein** Godot-Binary (Download blockiert);
  Syntax-/Parse-Verifikation lief über tree-sitter + `gdtoolkit` (gdparse).
  Godots eigener Parser ist strenger (Variant-Inferenz gilt als Fehler,
  `^` in RegEx matcht ohne `(?m)` nur den String-Anfang) — daher sind NUR
  die CI-Annotationen belastbar, nicht lokale Syntax-Checks.
- Der Runner lädt die Module erst im **ersten Frame** (`process_frame`),
  weil Autoloads bis dahin global registriert sind; ein früherer Aufruf in
  `_init()` führte zu `Identifier not found: MatLib` beim Kompilieren der
  abhängigen Produktions-Skripte (z. B. `airfield.gd`) — Modulladung
  schlug fehl, `quit()` wurde nie erreicht, Job lief ins 300-s-Timeout.
- **Godot-Import extrahiert eingebettete GLB-Texturen neben die Quellen**
  (`characters/crowd_1_multidao_02.png` usw., untracked) und schreibt
  `.import`/`.gd.uid`-Sidecars — bei Import-Cache-Miss (Job-Protokoll
  belegt das: 26 Modell-Dateien statt 18). Der Audit-Job entfernt
  daher vor dem Lauf die untrackten `assets/`-Artefakte
  (`git clean -fd -- assets`, Beleg per `import_artifacts=…`-Annotation);
  geprüfter Stand = exakt der getrackte Baum.
- Shader-Checks matchen auf Kommentar-entferntem Code; sonst wäre z. B.
  der `hint_screen_texture`-Kommentar in `water.gdshader` als Verstoß
  gemeldet worden. `shader_type` wird zeilenweise gesucht.
- Audit-Lauf läuft in CI als **non-blocking `audit`-Job** in
  `.github/workflows/headless-tests.yml` (User-Freigabe 2026-12-06):
  Annotations sind Wahrheit (`audit exit=…` + [AUDIT]-/[ERROR]-/[WARN]-Zeilen),
  der Job-Status blockiert nichts. Bestehende Slices unverändert.
- Laufzeit-Checks dieser Suite rendern nicht; Shader-Kompilierung prüfen
  die Phasentests beim Szenen-Laden.
- `grenade_live`/`world_environment`/`world_streamer`: **behoben** —
  Produktion gruppiert nicht; Tests suchten seit jeher mit (korrektem)
  Fallback bzw. übersprangen den Streaming-Check still. Jetzt direkte
  Knotensuche, Prüfschritte greifen wirklich.
- Benutzer-freigegebene Fixes (2026-12-06, `ddb736c`/`0c9d554`):
  **FOLLOW** ist jetzt echter FSM-Zweig (Formation hinter dem Spieler;
  GangSystem rekrutiert mit state=FOLLOW, FOLLOW↔ANGRIFF folgt
  gang_target-Validität; unrekrutierte is_gang-NPCs bleiben ALLTAG —
  Panik-Immunität wie zuvor, P39/P40/P41 verifizieren das);
  **ui_accept/ui_cancel** in project.godot definiert (Menüs reagieren zur
  Laufzeit auf Tastatur); **NpcPool** spawnt nicht mehr auf Startbahn/
  Helipad (Airfield.blocks_runway, 5 m Margin, sonst kein Spawn);
  **Seeds**: NpcPool (world_seed=20261206), NpcDummy (wandern,
  wander_seed+Zähler), TrafficManager (world_seed=20261208) — keine
  randomize()-Aufrufe mehr.
- Test-Fix (2026-12-06, `d177e7f`): die drei „Gruppen ohne Provider"-
  Warnungen waren **still tote Testpfade** — grenade_live/world_environment/
  world_streamer existierten nie in Produktion; phase32 prüfte das
  Chunks-Streaming damit bisher nie. Tests nutzen jetzt echte Knoten-
  Lookups (`_find_grenade`, `find_children(WorldEnvironment)`,
  `get_node_or_null("WorldStreamer")`); phase32 ist dadurch wieder ein
  echter Prüfschritt (slice e grün).
- Verbleibende 14 Warnungen (kein CI-Versagen):
  2× detail_n/water_n (erwünscht, s.o.), 1× weeks_elapsed(-1) (unclampter
  Eingang, kein Crash), 11× Monolith-Skripte (bekannt, akzeptiert).
  (Navmesh-Irrläufer: der Census zählte die 4 Needles im Audit-Modul
  selbst — `res://tests/` jetzt ausgenommen, Hinweis „0 Treffer" korrekt.)
- Fehlalarm-Fixes dieser Runde: Animations-Census schloss `res://tests/`
  aus (Audit matchte seine eigenen Needles); SkinLib lädt Modelle über
  `MODEL_DIR + "characters/…"` — Familien-Stem als Suffix eines gequoteten
  Pfads zählt jetzt als Referenz (8 GLB-Warnungen waren dynamisch geladen,
  nicht tot).
- **Warnungsabbau 2026-12-07:** 63 → 22 eindeutige Warnungen. (Der CI-Zähler
  las vorher `[WARN]`-Zeilen und zählte den Top-12-Recap im Bericht mit:
  „75" waren real 63. Seitdem liest er die `GESAMT`-Zeile, und jede Warnung
  wird als eigene Annotation ausgegeben — 10 pro Step, wegen des GitHub-Limits.)
  - 31 ungenutzte Loot-GLBs gelöscht (`assets/models/loot/`: 68 → 37 Dateien,
    3,93 → 1,93 MB) und `ASSETS.md` als Doku ausgenommen → 32× „Asset-Nutzung“ weg.
  - `boat_speed_c.glb` war als „Albedo ohne Normal-Map“ ein Fehlalarm: die
    Konventionsprüfung betrachtet jetzt nur noch Bilddateien.
  - `PropertyLib.weeks_elapsed(negativ)` wird auf 0 geclampt; die Prüfung ist
    jetzt ein Vertrag (ERROR statt WARN).
  - `npc_dummy.gd`: Leichen-Beute würfelt mit dem pro Instanz geseedeten `_rng`
    statt mit einem eigenen `randomize()` — letzte unseedete Zufallsquelle weg.
  - AnimationPlayer im GLB-Rig (Phase 53): Der Audit prüft jetzt die Tracks des
    Rigs (`GLB_RIG_FILE`: 8 erwartete Clips, Länge > 0, Keys, Zielknoten/Bone/
    Blend-Shape, Loop der Dauerläufer; 130 Tracks). Dabei fiel auf, dass der
    GLTF-Lader Clips nur bei Namen mit „loop“/„cycle“ schleift — `parado`,
    `andar`, `correr` liefen einmal und blieben in der Endpose stehen.
    `GLBHumanoidRig.setup()` setzt sie jetzt explizit auf `LOOP_LINEAR`
    (`LOOPING_CLIPS`), `phase53_test.gd` prüft das blockierend.
  - Monolithen 22 → 17: reine Datentabellen und zustandslose Helfer ausgelagert,
    Blöcke zeichengleich, Aufrufer umgestellt:
    `berlin_dialogue_bank.gd` 585 → 243 (`berlin_dialogue_data.gd`),
    `loot_lib.gd` 508 → 316 (`loot_tables.gd`),
    `mission_system.gd` 535 → 464 (`mission_catalog.gd`),
    `radio_comms_system.gd` 558 → 398 (`radio_lines.gd`, `radio_audio.gd`),
    `skin_lib.gd` 585 → 499 (`skin_util.gd`; toter Code `_human_part_color` entfernt).
  - Verbleibend: 17× Monolith (> 500 Zeilen) und 5× Normal-Map ohne Albedo
    (`brick_n`, `concrete_n`, `water_n`, `detail_n`, `pbr/fabric_n` — bewusst
    ohne Albedo, als Erinnerung erwünscht, s. o.).
    Die 17 Monolithen sind Spiellogik mit gemeinsamem Zustand (keine Tabellen
    mehr): game 2228, gore 1441, player_controller 1050, glb_humanoid_rig 972,
    world_streamer 961, park_system 878, poi_service 853, sandbox_vehicle 822,
    poi_builder 769, npc_ai 769, mat_lib 758, humanoid_rig 670, fence_system 636,
    property_system 601, vehicle_tuning 598, npc_dummy 545, destructible 507.
    Ein Aufteilen müsste Zustand über Dateigrenzen tragen — eigener Refactor-
    Schritt, kein Daten-Export.
- **GLB-Struktur 2026-12-07:** `weapons/pistol.glb` und `weapons/smg.glb` trugen
  Knoten 1 doppelt als Kind ein (Export-Rest `tmpParent`, UniGLTF). Godot meldete
  beim Laden „node already has a parent" (gltf_document.cpp:639) und baute die
  Waffe doppelt in die Szene ein; `shotgun.glb` hatte denselben verwaisten
  Hilfsknoten. In allen drei Dateien ist `tmpParent` entfernt (Knoten neu
  indiziert, Geometrie/BIN-Chunk unverändert). Der Audit prüft jetzt jede `.glb`
  auf doppelte Kind-Einträge (ERROR) und verwaiste Knoten (WARN).
