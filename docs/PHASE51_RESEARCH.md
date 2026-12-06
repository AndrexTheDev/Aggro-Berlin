# Phase 51 — Downtown-Tower LoD (Potsdamer Platz) (2026-12-08)

User-Direktive: „Systematisch weiter“ + explizites OK („LOD-Stufen
einbauen“). Begleitend zu PR #2. **0 neue Dateien, 0 Budget-Änderungen.**

## Ausgangslage (Phase-47-Audit)

3 Quaternius-CC0-Tower (`q-downtown-building-large-2.glb` 20.6×28.0×16.6 m,
`medium-2-001` 15.1×25.0×13.1 m, `small-1` 12.5×17.0×14.5 m; zusammen
~89k Tris) als Gruppe um das Potsdamer-Platz-Landmark (Phase 42). Nur im
LOD0-Chunk geladen; direkt davor Inklusions-Grauzone: der LOD0-Radius
(80 m Chunk-Zentrum) lässt Tower bis ~140 m sichtbar, wo 12–13 Prims
je Tower völlig verschwenderisch sind.

## Lösung: LoD-Swap per Sichtweiten (kein Mesh-Rewrite, kein neues Asset)

Implementiert in `scripts/world/downtown_cluster.gd`:

| Element | Nahe (0–120 m) | Fern (100–250 m) |
|---|---|---|
| GLB-Tower (12–13 Prims) | sichtbar, `FADE_SELF`, Fade 100→120 m | ausgeblendet |
| LoD1-Box (12 Tris, exakte GLB-AABB, `facade_platte`, kein Schatten) | ausgeblendet | eingeblendet ab 100 m |

- `GeometryInstance3D.visibility_range_*` + `VISIBILITY_RANGE_FADE_SELF`
  (Screen-Door-Dither — kein Transparenz-Sortierproblem, iGPU-tauglich,
  kein zusätzlicher Render-Pass).
- LoD1 erbt Rotation/Offset des `StaticBody3D` (sichtbar schon vor
  `add_child` identisch zur GLB-Transform).
- Kollision (`BoxShape3D`), Spawn-Logik, Phase-42-Gruppe, LOD1/2-
  Landmark-Silhouette unverändert.
- **Draw-Call-Delta:** +1 MeshInstance3D je Tower (Box), aber GLB-Prims
  entfallen ab 120 m → Netto negativ ab der Übergangszone; +3 Surfaces
  in statischen Probes (718 → 721), +36 Tris.

## Verträge & Tests

- `phase51_test` (Slice f, blocking): (A) Cluster = 3 GLB-Tower;
  (B) LoD1-Box exakt GLB-AABB, 12 Tris, `facade_platte`, kein Schatten,
  `visibility_range_begin > 0`; (C) alle GLB-Meshes `FADE_SELF` mit
  Sicht-Ende ≤ 150 m; (D) 3/3 `BoxShape3D` intakt; (E) iGPU-Gesetz.
- `perf_probe` unverändert (GLBs unverändert groß; Probe zählt statisch).
- iGPU-Gesetz unberührt (kein GI/SSAO/SSR/SDFGI, FILMIC, MSAA 2x, 720p).

## Gefundener Bestandsfehler (in dieser Phase gefixt)

`CollisionShape3D` der Tower bekam **nie** `col.shape = shape` zugewiesen
(seit Phase 42) — die Potsdamer-Platz-Tower hatten **keinen Collider**,
der Spieler konnte hindurchfahren. `phase51_test` (D) hätte das auch ohne
LoD-Änderung zuverlässig gefunden. Fix: `col.shape = shape` + explizite,
eindeutige Body-Namen (`DowntownBuilding0..2`); Test prüft 3/3 BoxShape3D.
Bestandsverhalten sonst unverändert.

## Nicht getan (bewusst)

- Keine GLB-Simplifizierung (PyMeshLab o. Ä. würde die CC0-Binaries
  umschreiben — Texturen/UVs-Risiko, Budget- und Provenienz-Aufwand
  ohne Spielmehrwert bei 80-m-LOD0-Streaming).
- Kein LOD2 innerhalb LOD0 (Landmark-Silhouette ab LOD1 deckt die
  Fernstrecke bereits ab).
