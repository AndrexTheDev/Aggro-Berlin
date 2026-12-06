# Validierung (Asset/Layout/Physik)

Prozedurale Prüfung des Karten-/Asset-Systems **ohne GPU/Viewport**:
falsche Skalierungen, verschobene Pivots, Überlappungen, fehlende
Kollisionen, blockierte Räume. Exit-Code-Konvention: **1 sobald
mindestens EIN ERROR gemeldet wird, sonst 0.**

## Start (lokal/CI)

```bash
godot --headless --path . --script res://tests/validate_world.gd

# optional: JSON-Report zusätzlich (Pfad frei wählbar, z. B. user://…)
godot --headless --path . --script res://tests/validate_world.gd -- --json=user://validation_report.json
```

`--chunks` und `--seed` sind als CLI-User-Args reserviert (v1: Welt streamt
fest via `WorldStreamer` aus `ChunkGenerator.WORLD_SEED` = **20261204** und
`GEN_VERSION=3`). Testkarte = `res://scenes/world/world.tscn` wie bei den
Phasentests (z. B. `phase32_test.gd`). Die Validierungs-Fixtures (1 Fahrzeug
unter `World`, 1 NPC-Dummy) haben feste Positionen und
`meta("validation_fixture") = true`; Laufzeit-Spawns aus `world.gd` (Kiez-
Fahrzeuge/Motorrad) und dem `NpcPool` tragen `validation_category` und werden
ebenfalls geprüft.

CI: non-blocking Job `validate` in `.github/workflows/headless-tests.yml`
(`continue-on-error: true`, Ergebnis als Annotations; kein Merge-Blocker —
Blocking erst nach grüner Baseline, mit expliziter Freigabe).

## Aufbau

| Datei | Rolle |
|---|---|
| `res://scripts/validation/validation_config.gd` | **Alle** Schwellenwerte & Kategorie-Profile (`ValidationConfig`, `const`) — einzige Quelle |
| `res://scripts/validation/validation_report.gd` | Befund-Sammler; Schema `{severity, category, node_path, position, message, metrics}`; Summary + JSON (`ValidationReport`) |
| `res://scripts/validation/asset_validator.gd` | AssetValidator — Basis-Skala/Determinante aller Node3D; kombinierter AABB getaggter Assets vs. Profil; MultiMesh-Instanz-Skalen |
| `res://scripts/validation/layout_validator.gd` | LayoutValidator — Daten-Modus (WorldChunk): Straßen-Streifen ↔ Gebäude (margin), paarweise Gebäude/Spawn/Ramp-Überlappung (räumlicher Hash, 32-m-Zellen), y-Höhenübergänge an Chunk-Grenzen (> 0.15 m) |
| `res://scripts/validation/physics_validator.gd` | PhysicsValidator — fehlende `CollisionShape3D` (shape == null), Collider- vs. Visual-AABB-Volumen (Summe aller Shapes), Spawn-Freiraum via `collide_shape()` (Kontaktpunkte; `intersect_shape()` nur zur Collider-Diagnose), Boden-Raycast von oben |
| `res://tests/validate_world.gd` | Headless-CLI-Runner (SceneTree-Pattern wie `run_all_audits.gd`) |

**Kartendaten ↔ Instanziierung:** Der Layout-Validator arbeitet auf den
`WorldChunk`-Daten (via `WorldStreamer._chunks`), nicht auf dem Node-Baum —
lokale, LOD-unabhängige Prüfung. Asset- und Physik-Validator brauchen den
gebauten Baum (LOD0-Chunks nahe dem Spieler + Fixtures) und laufen deshalb
nach dem Streaming-Aufbau (Frame 60).

**Kategorisierung:** `Node3D.meta("validation_category")` → Fallback
Gruppen-Namen/Präfixe sind bewusst **nicht** implementiert; ohne Meta nur
generische Checks (Skala/Determinante). Meta-Tags werden an wenigen Stellen
gesetzt (`world_streamer.gd` Gebäude→`building_small/large`, Bäume→`prop_tree`,
Straßen→`road_segment`; `prop_factory.gd`→`prop_street`; `world.gd`
Kiez-Fahrzeuge→`vehicle`; `npc_pool.gd`→`pedestrian`).

## Profile & Schwellenwerte (Soll-Maße, Ist/Toleranz)

Härtegrad nach User-Vorgabe: **Ist/Soll-Mitte < 0.25 oder > 4.0 → immer
ERROR**, unabhängig vom Profil. Darüber hinaus gilt ein Intervall mit
±33-%-Slack (darin → WARN, außerhalb → WARN; Faktor-ERROR dominierend).

| Profil | Soll-AABB (m) X/Y/Z (min…max) | Pivot-Erwartung |
|---|---|---|
| `vehicle` | 1.4/0.9/2.8 … 2.3/1.9/5.0 | Welt-AABB-Unterkante ≈ y=0 (±0.55; Radboden) |
| `pedestrian` | 0.35/1.2/0.35 … 0.9/2.2/0.8 | lokale AABB-Unterkante ≈ 0 (±0.35) |
| `building_small` | 8/5/5.5 … 17/19/12 | Welt-AABB-Unterkante ≈ y=0 (±0.1) |
| `building_large` | 13/6/9 … 30/28/21 | Welt-AABB-Unterkante ≈ y=0 (±0.1) |
| `prop_tree` | 0.5/2/0.5 … 7/12/7 | lokale AABB-Unterkante ≈ 0 (±0.2); MultiMesh: Grundmessung der gebackenen Mesh-AABB + Instanz-Skala/-Determinante |
| `prop_street` | 0.1/0.1/0.1 … 1.6/1.7/1.6 | lokale AABB-Unterkante ≈ Ursprung (±0.65; Körper-Ursprung liegt in halber Höhe) |
| `road_segment` | 6/0.01/16 … 70/0.6/70 | lokale AABB-Unterkante ≈ 0 (±0.2); kein Faktor-Check (Streckenprofil) |

Weitere Defaults in `validation_config.gd`:

- `HEIGHT_TRANSITION_MAX = 0.15` — y-Höhenübergang (Straße/Gehweg/Chunk)
- `OVERLAP_MARGIN = 0.5` — AABB-Überlappungs-Margin (Gebäude/Spawn/Ramp)
- `SPATIAL_CELL = 32.0` — Hash-Zellgröße der paarweisen Überlappungsprüfung
- `COLLIDER_TINY_RATIO = 0.05` / `COLLIDER_HUGE_RATIO = 4.0` / `COLLIDER_HUGE_ERROR_RATIO = 8.0`
  — Summe Shape-Volumen vs. Visual-AABB-Volumen (Winzig→WARN, …, >8×→ERROR)
- `ABS_SCALE_MIN/MAX = 0.001 / 100.0` — Basis-Skala (ERROR)
- `GROUND_HIT_MAX_DELTA = 1.5` — |Treffer-y − Spawn-y| (WARN)
- `GROUND_RAY_UP = 60`, `GROUND_RAY_DOWN = 120` — Raycast von oben
- `CLEARANCE_RADIUS/HEIGHT` — Capsule je Kategorie (Fahrzeug 0.9/2.0,
  Pedestrian 0.45/1.8) für `collide_shape()`

## Schwellenwerte anpassen

Alle Werte sind `const` in `validation_config.gd` (bewusst keine
Editor-Exports — headless deterministisch). Vorgehen:

1. Wert in `validation_config.gd` ändern (z. B. `OVERLAP_MARGIN` 0.5 → 0.25).
2. `godot --headless --path . --script res://tests/validate_world.gd` → Summary prüfen.
3. Bei neuer CI-Annotations-Baseline: Lauf auswerten, ERRORs klassifizieren
   (echte Defekte vs. Toleranz-Findings), dann Wert committen.

Profile ergänzen/ändern: Eintrag in `PROFILES` (min/max, `check_factor`,
`pivot_mode`, `max_pivot_offset`) + `validation_category` am Asset setzen.
Unbekannte Kategorien werden als WARN gemeldet und übersprungen (keine
Falsch-Positiven).

## Befund-Schema & Severity

```json
{ "severity": "ERROR|WARN", "category": "asset|layout|physics",
  "node_path": "…", "position": [x, y, z] | null,
  "message": "…", "metrics": { "…": "…" } }
```

Severity-Regeln:
- **ERROR**: Größenfaktor-Verletzung (0.25/4.0), `basis.determinant() <= 0`,
  Basis-Skala ≤ 0.001/≥ 100, fehlendes `CollisionShape3D`, Spawn blockiert,
  kein Boden unter Spawn, Gebäude ↔ Gebäude, Gebäude ↔ Spawn-Marker,
  Collider > 8× Mesh-Volumen, getaggtes Asset ohne Visuals.
- **WARN**: Profil-Intervall-Verletzung (mit Slack), Pivot-Abweichung
  (bis 4× Toleranz), Gebäude ↔ Fahrbahn-Korridor (Margin), Gebäude ↔
  Baum/Prop, y-Höhenübergang > 0.15 m, Collider winzig/4–8×, Spawn weit
  über/unter Trefferhöhe, MultiMesh außerhalb Profil-Spanne.

## Bekannte Grenzen

- `VehicleWheel3D`-Nodes werden bewusst NICHT auf Determinante/Skala geprüft:
  Der Engine-Simulationscode überschreibt die lokale Basis jedes Wheels pro
  Physik-Schritt absichtlich mit einem gespiegelten Frame
  ([right, up, fwd] mit fwd = up × right ⇒ det ≈ −1) — Engine-Design, kein
  Autorenfehler (siehe `vehicle_body_3d.cpp`, `m_worldTransform`).
- MultiMesh-Instanzen werden einzeln auf Skala/Determinante geprüft, das
  AABB-Profil gilt für das gebackene Quell-Mesh (nicht pro Instanz).
- y-Höhenübergänge: Wasser-/Ufer-Paare werden übersprungen (bewusster
  Sohlenwert); beidseitig nicht-Terrain-Chunks sind per Definition flach.
- `road_segment` enthält keinen Faktor-Check (Streckenprofil, Aspekt variiert).
- Collider-vs-Mesh-Vergleich ist volumetrisch über die Shape-Summe (keine
  Oberflächen-/Formtreue-Prüfung).
- Gebäude ↔ Fahrbahn-Befunde sind beim aktuellen Generator erwartet
  (Platzierung kennt den 8-m-Korridor nicht) — WARNs, keine Blocker.

## Validierungs-Status (CI-Lauf 2026-12-06, Seed 20261204)

Seit den Compile-Fixes läuft die Validierung echt (Phase-Prints + GESAMTBERICHT,
`exit=1` bei ≥ 1 ERROR; Job weiterhin **non-blocking** bis User-Freigabe).

### Bekannte Befunde (stand 2026-12-06, `exit=1`)

- **6× ERROR `prop_street` Größenfaktor** (Achse 1/2 außerhalb [0.25, 4.0] des
  Würfel-`soll_mid`): liegender Reifen (0.68 × 0.14 × 0.72), Heizkörper
  (1.2 × 0.9 × 0.2) — flache/gestreckte Props vs. Würfel-Mitten-Heuristik.
  Triage offen: Faktor-Regel für `prop_street` aufweichen (wie `road_segment`),
  Props ändern, oder Finding akzeptieren.
- **4× ERROR Spawn-/Wegpunkt-Freiraum belegt**:
  - 2× `TrafficManager` VehicleBody3D bei (−58.2/−59.9, 0.6, 2.0) — zwei Wagen
    ~1.7 m auseinander auf derselben Spur. Der Spawner prüft nur die Spieler-
    Distanz, keinen Abstand zu anderem Verkehr. Ein 8-m-Spawn-Fix wurde
    VERSUCHT und REVERTIERT: Der spawnbare Korridor (±90 m um den Spieler,
    nur ROAD-Chunks) fasst 10 Rush-Hour-Wagen über die zweizeilige Spur
    nicht zuverlässig mit 8-m-Abstand — phase6 (`count == MAX_TRAFFIC`)
    schlug fehl (count 6–7 statt 10). Fix-Ansatz müsste den Korridor
    verbreitern (SPAWN_MAX erhöhen, Zone-Check akzeptieren) oder die
    phase6-Erwartung lockern — Design-Entscheid, User-Entscheidung nötig.
  - 1× `NpcPool` CharacterBody3D bei (37.19, −1.13, −20.19) — Spawn ohne
    Bodenkontrolle (Körper sinkt unter y = 0 / landet im Collider; NPC-Spawn
    kennt nur die Startbahn-Freihaltung, keine Gebäude-/Bodenprüfung).
  - 1× `Safehouse` CharacterBody3D bei (−1.36, 0.5, −5.06) — Innenraum-
    Mobiliar belegt den Spawn-Kapselbereich (Innenraum, vermutlich gewollt).
- **Layout-Gebäude↔Gebäude-Überlappungen: GELÖST** (ChunkGenerator re-rollt
  jetzt, GEN_VERSION 3 → 4). Re-roll nur bei Überlappung — unberührte Gebäude behalten ihre Position.
- **phase24_test flaky** (Polizei-Heli-Rückzug, frame-sensitive); phase14-Arena
  lag ursprünglich im Einflussbereich der Welt-Layouts (jetzt Tempelhof-Rollfeld).

### Nicht-determinismus

NpcPool/Traffic-Spawns sind seed-basiert, aber frame-getaktet (1-Hz-Manage) —
Spawn-Zahlen in Befunden variieren je nach Frame-Budget (z. B. "Spawns: 9" vs
"Spawns: 35" bei gleichem Seed). Für Finding-Vergleiche immer den
GESAMTBERICHT-Block lesen, nicht einzelne Laufzahlen.
