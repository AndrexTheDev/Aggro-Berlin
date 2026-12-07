# Phase 67 — iGPU-Draw-Call-Reduktion (651 Surfaces, Stand Phase 66)

Stand: 2026-12-07 · Branch `arena/d40fa17d-aggro-berlin` · Vorgänger: Phase 66 (HL2-Mindestniveau-Audit, docs/PHASE66_HL2_GRAPHICS_AUDIT.md §5.1/§6.1, Ziel ≤ 550)

**Ausgangslage (CI `perf_probe`, Phase 66, volle Welt):**

| Metrik | Wert |
|---|---|
| Mesh-Instanzen | 560 |
| Surfaces (≈ Draw-Call-Obergrenze) | 651 |
| Dreiecke | 266.932 |
| CollisionShapes | 374 |
| MultiMesh-Instanzen | 120 |
| RAM | 154,4 MB |

## Maßnahmen dieser Phase (sicher, ohne Visual- oder Gameplay-Änderung)

### Option A — LOD2-Gebäudesilhouetten als EIN Welt-MultiMesh (UMGESETZT)
Vorher: 1 MeshInstance3D mit gemergtem ArrayMesh **pro LOD2-Chunk** (~150–230 Chunks, ≈1 Surface/Chunk).
Nachher: **1 `MultiMeshInstance3D` (Unit-Box + Per-Instance-Transform, `facade_platte`) für die gesamte 250–600-m-Silhouetten-Zone**; Rebuild nur bei Chunk-Wechsel (LOD-Transition/Entladen, 4-Hz-Timer → selten). Kein Visual-Unterschied (gleiches Box-Mesh, gleiches Material, Schatten verifiziert jenseits der 120-m-Schattenreichweite). LOD1-Verhalten (Merged-Mesh + Kollision + Tests) unverändert; Phase-4-Streaming-Vertrag unangetastet (LOD-Zuordnung unverändert).

**CI-Messung (`perf_probe`, volle Welt):**
| Metrik | Phase 66 vorher | nach Option A |
|---|---|---|
| Surfaces | 633 | **487** |
| Mesh-Instanzen | 545 | 396 |
| MultiMesh-Instanzen | 120 | 557 |
| Dreiecke | 266.932 | 266.156 |
| RAM | 155,5 MB | 153,0 MB |
| Nodes | 2449 | 2286 |

Ziel ≤ 550 erreicht (auch Baseline P11: 620 → 487). Delta Dreiecke ≈ 0, wie erwartet (reine Instanz-Zusammenfassung).

### 1) Gehweg-Streifen gemergt (Phase 48-Pfad)
Vorher: 2 × `PlaneMesh` (2 Draw Calls, gleiches Material `paving`) pro Straßen-Chunk → nachher: **1 Merge-Mesh** (`SurfaceTool.append_from`, identische Transforms, gleiches Material, kein Schatten). Erwartet: **−1 Surface pro geladenem Straßen-Chunk** (bei ~18–25 geladenen Straßen-Chunks ≈ **−18 bis −25 Surfaces**). Quelle: `scripts/world/world_streamer.gd` (`_add_road`).

Messmethode: CI `perf_probe` (volle Welt) — Annotation `[PERF] Surfaces` vor/nach diesem Commit vergleichen. Kein Gate (kein Build-Bruch), rein Annotation wie bisher.

## Nach Option A verbliebene Optionen

### Option B — Nähe-Grenze LOD2 600 → 450 m + Nebel minimal dichter
- −~120 Surfaces sofort; **sichtbar** (Skyline rückt näher), braucht Nutzer-OK.

### Option C — Wiederholprops als Welt-MultiMesh (Laternenmast/-kopf, Zeichenpfosten)
- Maste/Köpfe sind heute schon 1 Merge-Surface **pro Straßen-Chunk**; ein Welt-MM brächte −20 bis −40 Surfaces, dafür statisch (aktuell ok) — moderate Komplexität. `BerlinProps` (Straßenmöbel) sind zerstörbar → **nicht** MM-geeignet.

### Option D — Status akzeptieren und dokumentieren
- 651 Surfaces ist die Realität; iGPU-Gefühl entscheidet der Spieltest (Nutzer).

## Empfohlene Reihenfolge (nach Umsetzung A + 1)
C (mittel) → D (Abschluss). B nur mit Nutzer-OK. Ziel ≤ 550 bereits erreicht (487).

## Verifikation
- gdparse sauber (`world_streamer.gd`).
- CI grün (Run 47805814095: alle 10 Jobs + phase15_probe) — `phase4_test` (LOD-Verträge + LOD1-Merged-Static) grün.
- `perf_probe`: Surfaces 633 → **487** (−146), Mesh-Instanzen −149, RAM unverändert.
- Keine Gameplay-Änderung; Phase-12/48-Verträge (BerlinProps 1-Mesh je Stück, paving-Material) unangetastet. Sichtprüfung (Silhouetten, Skyline) = Spieltest (Nutzer).
