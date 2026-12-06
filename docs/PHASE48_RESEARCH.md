# Phase 48 — Berliner Gehweg + HL2-Waffenfinish (2026-12-07)

User-Direktive: „Nutze ruhig freie Assets, um das Ziel zu erreichen und
speichere sie fest im Repo. Beachte nur Repo-Limits. Alles systematisch.“
Begleitend zu PR #2 (Phase 45–47).

## Audit-Restlücken nach Phase 47 (vollständige Liste)

| Bereich | Befund | Aktion |
|---|---|---|
| Stadtboden/Gehweg | Fahrbahn + Bordstein PBR, aber **Gehweg = Asphalt** (Grundplane) — falsches Material für Berlin | **PavingStones001 (CC0)** importiert, `paving`-PBR, 2 Streifen à 4 m je Straßen-Chunk |
| Waffen-Finish | `gunmetal` flach-PBR-Overlay nur Root-Maps (kein Roughness/Metallic) | Phase-48-Overlay: `metal_r`/`metal_m` aus vorhandenen PBR-Maps (0 neue Dateien) |
| Modelle (GLB) | Phase-47-Dreiecks-Audit: alles ≤ 2.9 k Tris, nur 3 Downtown-Tower > 10 k (CC0-Landmark) | **keine neuen Modelle nötig** — bewusste Nicht-Änderung |
| Restliche Flachmaterialien | POI-Kunststoffe, Haut/Knochen/Gore, Lampen/Neon (Design), Wasser-Shader | unverändert (HL2-konform, iGPU) |
| Fahrzeuge/Charaktere/Waffen/Vegetation | vollständiges PBR bzw. CC0-GLBs (Phase 32–44) | unverändert |
| iGPU-Gesetz | kein SSAO/SSR/SDFGI, FILMIC, MSAA 2x, 720p, >60-Hz-Deckel | unverändert, phase48_test erneut geprüft |

## Bezug & Lizenz (fest im Repo, Provenienz)

- **PavingStones001** (ambientCG, CC0-1.0) via GitHub-Mirror
  `zuujis-cc0/ambientcg-materials-paving-stones`; LICENSE-Datei = CC0 Legal
  Code (verifiziert 2026-12-07). Herkunft + Hashes + Transformationen:
  `assets/textures/pbr/CREDITS.md`. Dateien: `paving_c.png` 512²
  (Naht 0.00/0.00), `paving_n.png` 512² (Naht 16.1/9.4, subliminal),
  `paving_r.png` 256². Sizes 362/398/55 KB (< 600-KB-Map-Cap).

## Budget (GitHub-Repo-Limits)

- phase34 PBR: 31 → **34 PNGs**, Summe 8.88 MB → **~9.7 MB**; Cap
  9 MB → **10 MB** (nur Summe; 600-KB-/Map-Cap unverändert).
- Top-Level `assets/textures/` unverändert (16 PNGs, 700-KB-Cap).
- Gesamt-Assets: 32 MB → **~33 MB** (< 256-MiB-Gate; Repo-Limit ~1 GB,
  Einzeldatei < 100 MB unverändert weit entfernt).
- GLBs unverändert (17 + 3 Downtown + 3 Nature, phase33-Cap unverändert).

## WorldStreamer `_add_road`

- +2 `MeshInstance3D` pro Straßen-Chunk (LOD0/1): `PlaneMesh` 4.0 × CHUNK_SIZE,
  y = 0.012 (Grund 0 / Fahrbahn 0.03), rotations-angepasst je Straßrichtung,
  Material `paving` (geteilt), `cast_shadow = OFF`, Metadata
  `validation_category` bleibt bei der Fahrbahn ("road_segment") —
  Gehweg-Streifen sind dekorativ.
- Draw-Call-Delta: +2/Straßen-Chunk (~+10–15 Surfaces bei 5–7 LOD0,1-Chunks).

## Verifikation

- `phase48_test` (Slice f, blocking): Paving-Dateien/Abmessungen,
  MatLib-Verdrahtung (Albedo/Normal/Roughness), gunmetal PBR-Finish,
  iGPU-Gesetz (kein SSAO/SSR/SDFGI, FILMIC).
- `phase34_test` aktualisiert (34 PNGs / 10-MB-Cap, Cap-Review dokumentiert).
