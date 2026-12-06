# Phase 47 — Systematisches HL2-Grafik- & Modell-Audit (2026-12-07)

Ziel: Absolut sicherstellen, dass alle 3D-Grafiken mindestens Half-Life-2-
Niveau entsprechen — ohne Renderer-Wechsel, unter dem iGPU-Gesetz
(gl_compatibility, 720p, MSAA 2x, kein SSAO/SSR/SDFGI/GI).

## A. Dreiecksbudget pro Modell (GLB-Parser, 2026-12-07)

| Modell | Tris | Verdict |
|---|---|---|
| buildings/q-downtown-large-2 | 45.122 | 1 Instanz, statisch, 89 k Tris gesamt (Cluster) — ok |
| buildings/q-downtown-medium-2-001 | 25.612 | s.o. |
| buildings/q-downtown-small-1 | 18.344 | s.o. |
| vehicles/*.glb (5×) | 2.954–3.294 | HL2-typisch (HL2 hatte bis ~3 k Tris pro Fahrzeug) |
| nature/q-nature150-commontree-1 | 2.888 | ok (1 Instanz je Typ, MultiMesh-fähig) |
| nature/q-nature150-pinetree-1 | 1.920 | ok |
| characters/crowd_*.glb (7) | 1.166–1.306 | ok (Crowd = instanziert) |
| characters/human.glb | 1.166 | ok (Hero-Skin) |
| weapons/rifle.glb | 1.256 | ok |
| weapons/shotgun.glb | 663 | ok |
| weapons/smg.glb | 486 | ok |
| weapons/pistol.glb | 350 | ok |
| nature/q-nature150-bush-1 | 364 | ok |

**Summe: 122.441 Tris / 23 GLBs.** Nur die 3 Downtown-Tower überschreiten
HL2-Budgets (45 k) — bewusst akzeptiert als CC0-Landmark-Cluster (3 Instanzen,
statisch, 1 Draw Call pro Tower mit geteiltem Atlas, kein Atlas-Rebuild).

## B. Oberflächen-Pipeline (Stand Phase 47)

- [x] Natürliche Oberflächen: volles CC0-PBR (Albedo 512² + Normal 512² +
  Roughness 256² + AO wo vorhanden) — Asphalt/Beton/Backstein/Putz/Holz/
  Metall/Rost/Gras/Fels (Phase 34/43/44, `_apply_pbr`).
- [x] Fassaden: prozedurales Albedo 512² + Normal-Map (Brick/Concrete,
  Phase 44) + **Roughness-Map + HL2-Mikro-Detail-Normal (Phase 47)**.
- [x] Warnstreifen: 512² (Phase 47, vorher TEX_SIZE 256²).
- [x] Parkteich: Roughness 0.12 / Metallic 0.35 (vorher 0.40 flach).
- [x] Polizeiwagen-Lack: Roughness 0.28 / Metallic 0.55 (Klarlack).
- [x] Detail-Normal (assets/textures/detail_n.png, ~0.43 Alpha) auf alle
  PBR-Materialien + Fassaden (Phase 47).
- [x] Wasser: eigenes Shader (gegen WaterLib synchronisiert, Normal-Map,
  kein Screen-Texture-Read) — HL2-Wasserlook ohne Depth-Prepass.
- [x] HL2-Atmosphären-Ton: FILMIC + Sättigung 1.06 + Kontrast 1.08 (Phase 35).
- [x] Nacht: Fenster-Emission + Lampen-HDR (Phase 45, kein Extra-Licht).

## C. Bewusst NICHT geändert (iGPU-Gesetz)

Kein SSAO/SSR/SDFGI/GI, kein Volumetrie, kein Forward+, keine neuen Lichter.
AO nur als geteilte Map (gras/wood), Distanz-Haze via Fog (0.0042, aerial
perspective 0.6) statt volumetrischem Nebel.

## D. Verifikation

- `phase46_test` (CI Slice f): Jolt-Budget, Wasser-Wahrheit, Schwimm-Props,
  PropImpact, iGPU-Env — grün nach Fix 0fa24aa→HEAD.
- Material-Invarianten laufen als `phase47_test` (CI Slice f): Fassaden-
  Roughness/Detail, Hazard 512², Teich/106 Polizei-Lack, pbr-Texturcount.
