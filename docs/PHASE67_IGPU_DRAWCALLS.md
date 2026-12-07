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

### 1) Gehweg-Streifen gemergt (Phase 48-Pfad)
Vorher: 2 × `PlaneMesh` (2 Draw Calls, gleiches Material `paving`) pro Straßen-Chunk → nachher: **1 Merge-Mesh** (`SurfaceTool.append_from`, identische Transforms, gleiches Material, kein Schatten). Erwartet: **−1 Surface pro geladenem Straßen-Chunk** (bei ~18–25 geladenen Straßen-Chunks ≈ **−18 bis −25 Surfaces**). Quelle: `scripts/world/world_streamer.gd` (`_add_road`).

Messmethode: CI `perf_probe` (volle Welt) — Annotation `[PERF] Surfaces` vor/nach diesem Commit vergleichen. Kein Gate (kein Build-Bruch), rein Annotation wie bisher.

## Bewusst NICHT angefasst (wartet auf Entscheidung)

### Option A — LOD2-Gebäude-Silhouetten als EIN Welt-MultiMesh-Bake
- LOD2 (250–600 m) ist heute: 1 MeshInstance **pro Chunk** (~150–230 Chunks, ~1 Surface/Chunk).
- Idee: EIN `MultiMeshInstance3D` mit Unit-Box + per-Instanz-Transform (Rotation/Scale) — jeder LOD2-Baukasten ist eine skalierte Box. **−150 bis −230 Surfaces, visuell identisch** (gleiche `facade_platte`-Fläche, gleiche Positionen, kein Schattenwurf).
- Kosten: Bootstrap-Studie aller LOD2-Chunks bei Weltstart (`ChunkGenerator.load_or_generate`, user://-Cache warm ≈ ms; kalt = einmalige Generierung) — Ladezeit-Risiko. Box-Selektion pro Instanz trivial.
- Risiko: hoch am komplexen Pfad (Streaming/Entladen), aber CI-testbar (perf_probe + phase4-Streaming-Tests). Kein Gameplay-Change.

### Option B — Nähe-Grenze LOD2 600 → 450 m + Nebel minimal dichter
- −~120 Surfaces sofort; **sichtbar** (Skyline rückt näher), braucht Nutzer-OK.

### Option C — Wiederholprops als Welt-MultiMesh (Laternenmast/-kopf, Zeichenpfosten)
- Maste/Köpfe sind heute schon 1 Merge-Surface **pro Straßen-Chunk**; ein Welt-MM brächte −20 bis −40 Surfaces, dafür statisch (aktuell ok) — moderate Komplexität. `BerlinProps` (Straßenmöbel) sind zerstörbar → **nicht** MM-geeignet.

### Option D — Status akzeptieren und dokumentieren
- 651 Surfaces ist die Realität; iGPU-Gefühl entscheidet der Spieltest (Nutzer).

## Empfohlene Reihenfolge
A (größter Hebel, gleiches Bild) → C (mittel) → D (Abschluss). B nur mit Nutzer-OK.

## Verifikation
- gdparse sauber (`world_streamer.gd`).
- CI grün (alle 10 Jobs + phase15_probe); `perf_probe`-Annotation dokumentiert Vor-/Nach-Stand.
- Keine Gameplay-Änderung; Phase-12/48-Verträge (BerlinProps 1-Mesh je Stück, paving-Material) unangetastet.
