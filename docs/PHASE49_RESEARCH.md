# Phase 49 — HL2-Finish für Fahrzeuge/Waffen/Felgen (2026-12-08)

User-Direktive: „Systematisch weiter“. Begleitend zu PR #2 (Phase 45–48).
Reines Material-Finish (metallic/roughness) — **0 neue Dateien, 0 neue
Draw Calls, 0 Budget-Änderungen**, iGPU-Gesetz unverändert.

## Audit-Restlücken nach Phase 48 (vollständige Liste)

| Bereich | Befund | Aktion |
|---|---|---|
| Fahrzeug-GLBs (skin_lib `_load_merged`) | Kfz-Lack als Vertex-Color-Material flach (roughness 0.8, metallic 0) — kein Lackglanz | **Finish `vehicle`**: metallic 0.45 / roughness 0.35 (HL2-Enamel) |
| Waffen-GLBs (skin_lib `_load_merged`) | Waffenstahl flach 0.8 wie Stoff — kein Stahlglanz | **Finish `weapon`**: metallic 0.70 / roughness 0.30 |
| Charakter-GLBs | gleiche Code-Pfad-Familie | **unverändert** (0.8 / metallic 0) — Stoff/Haut bleibt matt |
| Felgen (WheelLib) | Einheits-roughness (0.35/0.7) für alle Stile; Chrome-Felgen wirkten nicht poliert | per-Stil-Finish: stock 0.85, sport 0.30, **chrome 0.22**, offroad 0.90, lowrider 0.60 |
| Polizei-Helikopter-Streifen (`police_heli.gd`) | weißer Enamel-Streifen roughness 0.6, metallic 0 | metallic 0.35 / roughness 0.40 (Emaille-Lackierung) |
| Trailer-Frachtkiste (`sandbox_trailer.gd`) | lackiertes Blech roughness 0.9, metallic 0 | metallic 0.30 / roughness 0.55 |
| MatLib-FLAT (POI, Haut/Knochen/Gore, Lampen, Humanoid) | HL2-konform flach (Phase-32-Vertrag) | **keine Änderung** — getestet als Vertrag (poi_white metallic == 0) |
| Crowd/Outfit/Vegetation (0.8–0.95) | matte Stoffe/Foliage, korrekt für HL2 | **keine Änderung** |
| Anonymous Unshaded/Emissive (Dienstfahrzeug-Beacons, Neon, Rauch, Gore-Draw) | bewusst unshaded (Design) | **keine Änderung** |
| iGPU-Gesetz | kein SSAO/SSR/SDFGI, FILMIC, MSAA 2x, 720p | unverändert, phase49_test erneut geprüft |

## Entscheidungen

- **SkinLib**: `_get_normalized(..., finish, human)` — `finish` ∈
  `vehicle` | `weapon` | `""`; Finish wirkt NUR im Vertex-Color-Pfad
  (`_load_merged`). `_get_textured_human` (Phase 34, Scitizia-Atlas)
  bleibt roughness 0.85 / metallic 0 und bekommt keinen `finish`-Pfad.
- **WheelLib**: `STYLES` um `roughness` erweitert (additive, alle
  Konsumenten nutzen `s.get("roughness", 0.7)`); Phase-26-Vertrag
  (`material_for`, StilbygID) unverändert.
- **MatLib**: Phase-32-Vertrag „POI-/Emissive-/Gore-/Humanoid-Materialien
  bleiben flach“ gilt weiterhin; Phase-48-Vertrag gunmetal = PBR-Finish
  bleibt (phase49_test prüft beide).
- Kein SSAO/SSR/SDFGI, keine neuen Shader, keine neuen Textures,
  kein MSAA/720p-Eingriff.

## Budget

- **Unverändert**: 34 PBR-PNGs / ~9.7 MB (Cap 10 MB), 16 Root-PNGs,
  17 GLBs + 3 Downtown + 3 Nature, Gesamt-Assets ~33 MB. 0 Bytes Delta.

## Verifikation

- `phase49_test` (Slice f, blocking): (A) WheelLib-Finish (chrome poliert,
  sport glänzend, Serie/Offroad matt); (B) SkinLib-Finish (Fahrzeug 0.45/0.35,
  Waffe 0.70/0.30, Menschen-Skin unverändert); (C) Verträge (poi_white flach,
  gunmetal PBR); (D) iGPU-Gesetz.
- `gdlint` auf geänderten Dateien: keine neuen Probleme (12 vorbestehende
  Max-line-length-Hits in police_heli/sandbox_trailer/wheel_lib,
  1 class-variable-name STYLES — unverändert).
