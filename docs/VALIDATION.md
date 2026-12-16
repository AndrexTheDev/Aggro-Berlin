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
| `res://scripts/validation/asset_validator.gd` | AssetValidator — Basis-Skala/Determinante aller Node3D; kombinierter AABB getaggter Assets vs. Profil (Skelett-Meshes in der **aktuellen Pose** gemessen, nicht in der Ruhepose); MultiMesh-Instanz-Skalen |
| `res://scripts/validation/layout_validator.gd` | LayoutValidator — Daten-Modus (WorldChunk): Straßen-Streifen ↔ Gebäude (margin), paarweise Gebäude/Spawn/Ramp-Überlappung (räumlicher Hash, 32-m-Zellen), y-Höhenübergänge an Chunk-Grenzen (> 0.15 m) |
| `res://scripts/validation/physics_validator.gd` | PhysicsValidator — fehlende `CollisionShape3D` (shape == null), Collider- vs. **sichtbare** Visual-AABB (Union-AABB der Shapes für „winzig“, Shape-Summe für „riesig“), Spawn-Freiraum via `collide_shape()` (Kontaktpunkte; `intersect_shape()` nur zur Collider-Diagnose), Boden-Raycast von oben |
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
| `pedestrian` | 0.35/1.2/**0.25** … 0.9/2.2/0.8 | lokale AABB-Unterkante ≈ 0 (±0.35); Tiefe min 0.25 m seit 2026-12-07 (GLB-Menschen sind in der Stand-Animation 0,24–0,40 m tief, 22 Modelle vermessen — die 0,35 m stammten von den Kastenfiguren) |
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
  — „winzig“: **Union-AABB** der Collider < 5 % des sichtbaren Hüllen-Volumens
  (WARN) — Wand-Konstruktionen aus dünnen Wänden decken die Hülle ab und
  sind damit nicht „winzig“. „riesig“: **Summe** der Shape-Volumen > 4×
  (WARN) bzw. > 8× (ERROR).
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
- Collider-vs-Mesh-Vergleich ist volumetrisch (keine Oberflächen-/Formtreue-
  Prüfung): „winzig“ über die Union-AABB der Collider, „riesig“ über die
  Summe der Shape-Volumen.
- **Skelett-Meshes** (`MeshInstance3D` mit Knochen-Gewichten): `get_aabb()`
  liefert die Ruhepose (Arme abgespreizt, 1,1–1,35 m breit). Der Validator
  rechnet die Vertices in der aktuellen Pose durch — `p' = Σ wᵢ·(poseᵢ·restᵢ⁻¹)·p`,
  dasselbe Verfahren wie `GLBHumanoidRig.extract_part()`. Steht kein Skelett
  zur Verfügung, gilt weiterhin die Ruhepose.
- Der **Physik-Check** zählt nur aktuell sichtbare Knoten
  (`is_visible_in_tree()`): ein ausgeblendeter Fallschirm ist keine sichtbare
  Hülle. Der **Asset-Check** misst die Geometrie unabhängig von der
  Sichtbarkeit, damit auch gepoolte/versteckte Objekte geprüft werden.
- Gebäude ↔ Fahrbahn-Befunde sind beim aktuellen Generator erwartet
  (Platzierung kennt den 8-m-Korridor nicht) — WARNs, keine Blocker.

## Jolt-Platzierungsprüfung für gestreamte Props

Der Platzierungsvalidator ist jetzt in `PhysicsValidator.validate_prop_placement()`
ergänzt. Er verlangt eine als `placement_ground` markierte Bodenfläche, prüft
Mittelpunkt und vier gedrehte Fußabdruck-Ecken, lehnt zu große Höhenunterschiede und
unzulässige Oberflächenneigungen ab und verwendet eine leicht angehobene,
sicherheitsvergrößerte `BoxShape3D`-Query mit `intersect_shape` für Bodies und Areas.
Die Ray-Starts der Eckproben liegen 2 m über dem Mittelpunkt-Treffer und damit deutlich
weiter als 0,05 m von der vorherigen Fläche entfernt.

`WorldStreamer` stellt die deterministischen Chunk-Daten nicht um: Nach dem Einfügen
eines LOD0-Chunks wartet eine serielle Queue zwei Physik-Frames, snappt Phase-90-
Features auf den Jolt-Boden, richtet Natur-Features an der Treffer-Normale und urbane
Features an `Vector3.UP` plus Straßentangente aus. LOD0-MultiMesh-Vegetation wird
stückweise geprüft, auf den tatsächlichen Jolt-Boden korrigiert oder aus dem
MultiMesh-Buffer entfernt. Die ursprünglichen `ChunkGenerator`-Daten und der Cache
bleiben unverändert; `GEN_VERSION` wird deshalb für diesen reinen Laufzeit-Snap nicht
erhöht. Markierte LOD1-Baum-MultiMeshes werden ebenfalls nach dem Physics-Sync
stückweise auditiert; LOD2 hat weder Placement-Ziele noch Ground-Collider und bleibt
ausgeschlossen.

`tests/phase110_test.gd` deckt Ebene, Bordsteinüberhang, zu steile und sanfte
8-Grad-Rampe (einschließlich Natur-Prop-Ausrichtung an der Jolt-Normale), Wand-
und Area-Überlappung sowie Snap/Ausrichtung für Ruine, Wrack, Baumhaus und
Vegetationsinstanz ab. Slice `an` in `.github/workflows/headless-tests.yml` führt ihn
nach dem bestehenden Import-Schritt aus. Godot-4.7.2-Runner-Lauf `49730252757` auf
Commit `b29404c` beendete alle 40 Test-Matrix-Jobs erfolgreich; darin bestand auch
`phase110_test` mit den drei Phase-90-Featuretypen sowie LOD0/1-Audit-Eligibility und
Tree-Zielerkennung. Damit sind die abgedeckten Support-, Neigungs-, Clearance-, Snap-
und Ausrichtungs-Fixtures zur Laufzeit bestätigt. Die Integration umfasst Phase-90-
Features und markierte LOD0/1-Vegetation, aber keinen pauschalen Audit aller Props.
Visuelle und Zielhardware-Prüfungen bleiben offen.

## Validierungs-Status (CI-Lauf 2026-12-07, Seed 20261204)

Stand: CI-Lauf `47932443016` (Commit `5520e4a`) — **Validate `exit=0`,
0 ERRORs, 0 WARNs**, keine Skript- oder Engine-Fehler. Job weiterhin
**non-blocking**, Freigabe fürs blocking-Schalten ist beim User.
Alle Test-Suites grün.

### Behobene Befunde (chronologisch, 2026-12-07)

- **prop_street Größenfaktor** (`c4d2de9`): `check_factor=false` für
  `prop_street` (flache Props vs. Würfel-Mitten-Heuristik); Intervall-
  und Pivot-Checks bleiben.
- **NpcPool Boden-/Landmark-/Kollisions-Problem** (`ff8ee83`): Gelände-
  Relief (~ −1.2 an der Stelle) ignoriert → NPCs fielen in Kollisionen
  (Landmark-Footprint). Jetzt: Downward-Ray → echter Boden, Landmark-
  Treffer wird verworfen, Kapsel-Überlappungscheck am Ziel (r=0.35,
  h=1.8, Mask 1|2|4|16), MAX_SPAWN_TRIES 8 → 24.
- **Safehouse Test-NPC** (`400c3ea`): wandernde Phase-2-Schaufiguren als
  `validation_fixture` getaggt (bestehendes Mechanismus) — Clearance-/
  Boden-Check gilt für sie nicht; Simulation unverändert. Behebt zugleich
  die WARN „Spawn 3.9 m unter der Trefferhöhe“ (NPC unter der Halle).
- **TrafficManager 8-m-Abstandsregel** (`3235095`): Abstand gilt nur
  spureinern (|dz| < 1 m); Gegenspur (4 m) ist legal. Guard 60 → 150.
  Ersetzt die verworfenen Versuche (`cde3dd6`, `c4d2de9` — beide brachen
  phase6, ge-Reverted in `34d8a1f`/`ca08544`).
- **phase24_test Heli-Rückzug flaky** (`20fa27b`): „Helis ziehen bei 0★
  nicht zurück (0)“ — auf langsamen Runners decayte Heat < 60 (Level < 3)
  vor dem Rückzugs-Frame; Helis despawnten vor der Zählung. Test setzt
  den Zustand jetzt frisch (5★, force_clear, force_deploy ×2) und prüft
  denselben Vertrag deterministisch.

### Behobene WARNs (2026-12-07, zweite Welle)

- **vehicle 2-wheeler** (`c2ea9ad`): SandboxBike war als `vehicle` getaggt
  und lag außerhalb des Pkw-Profils (0.50×2.02 m vs. min 1.4×2.8 m) →
  WARN „Profil-Toleranz“. Neues Profil `vehicle_2wheeler` (0.35–0.8 ×
  1.0–2.3 × 1.3–2.8 m), Tag im world.gd angepasst.
- **building↔prop** (`79d1f83`): ChunkGenerator überspringt Props
  (Fass/Kiste/Reifen) innerhalb einer Gebäude-Rotations-AABB (+0.6 m) —
  ohne Re-Roll, rng-Sequenz unverändert.
- **building↔Fahrbahn** (`79d1f83`): ROAD-Zone-Gebäude müssen 4.0 m +
  eigene Halbmaße + 0.5 m Validator-Margin vom Straßenrand frei bleiben
  (Korridor-Variante wie LayoutValidator). `GEN_VERSION` 4 → 5: nur
  Platten-Cache invalidiert, Layout-Seed unverändert — die Welt bleibt
  stabil.

### Verbleibende Befunde (Stand 2026-12-07, `exit=0`)

**Keine** — Lauf `47932443016` (Commit `5520e4a`): 0 ERRORs, 0 WARNs.

Die drei bis dahin offenen WARNs waren Fehlalarme des Validators (behoben
2026-12-07 in `0905e4a`/`5520e4a`):

- `ValidationNpcFixture` „Asset außerhalb Profil-Toleranz: x=1.28" — gemessen
  wurde die Ruhepose des GLB-Modells (Arme abgespreizt). Jetzt wird die
  aktuelle Pose gemessen (0,46–0,58 m breit, 22 Modelle nachgerechnet); die
  Untergrenze der Tiefe wurde an echte Menschen angepasst (0,35 → 0,25 m).
- `Safehouse/Player` „Collider winzig (0,9 %)" — der ausgeblendete Fallschirm
  (5,2 × 4,7 m) wurde als sichtbare Hülle mitgezählt.
- `POIManager/@StaticBody3D@…` „Collider winzig (3,9 %)" — dünne Wände rund
  um ein Gebäude; „winzig" misst jetzt die Union-AABB der Collider.

### Nicht-determinismus

NpcPool/Traffic-Spawns sind seed-basiert, aber frame-getaktet (1-Hz-Manage) —
Spawn-Zahlen und Auftreten einzelner Befunde variieren je nach Frame-Budget.
Für Finding-Vergleiche immer den GESAMTBERICHT-Block lesen, nicht einzelne
Laufzahlen. (Dokumentierte Erst-Vorkommen: Traffic-8-m-ERROR in Lauf
`47676842936`, nicht mehr reproduzierbar nach spureinern Fix — die Regel
erfolgsnachweislich beide Befunde verhindert.)
