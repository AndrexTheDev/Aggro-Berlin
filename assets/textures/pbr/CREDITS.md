# PBR-Textur-Assets (Phase 34) — Provenienz & Lizenz

Alle Maps in diesem Ordner sind **CC0 1.0 Universal (Public Domain)**.
Freie Nutzung (auch kommerziell), Veränderung und Weitergabe erlaubt; keine
Namensnennung erforderlich. Diese Datei dokumentiert die Herkunft.

## Quelle
- **Original:** [ambientCG](https://ambientcg.com) — scan-basierte, physikalisch
  basierte Materialien (PBR), **CC0 1.0** (https://docs.ambientcg.com/license).
- **Mirror:** `itz019/tls-textures` — https://github.com/itz019/tls-textures
  (README: „Source: ambientCG, CC0 1.0"). Bezug einzelner Dateien über die
  GitHub-Git-Blob-API (`api.github.com/.../git/blobs/<sha>`, base64), **nicht**
  das 31-MB-Gesamt-Repo.
- **Lizenz:** CC0-1.0, redistribution erlaubt (ambientCG-Lizenz + Mirror-README).

## Importierte Materialien (6 Sets, 20 PNGs, ~5.136 KB)
| Set | ambientCG-Original | Maps | Einsatz |
|---|---|---|---|
| `asphalt` | Street/Asphalt | `_c` `_n` `_r` | Straßen, Hof |
| `concrete` | Sidewalk/Concrete | `_c` `_n` `_r` | Gehwege, Boden, Parkwege |
| `brick` | Wall/Brick | `_c` `_n` `_r` | Backstein-Fassaden |
| `plaster` | Wall/Plaster (dirty) | `_c` `_n` `_r` | Altbau-Putz |
| `metal` | Metal/Rusty Paint | `_c` `_n` `_r` `_m` | Werkbank, Fässer, Regale |
| `wood` | WoodSiding001 | `_c` `_n` `_r` `_ao` | Holz, Bootsdeck (Phase 35) |

`_c` = Albedo (Color), `_n` = Normal (OpenGL), `_r` = Roughness, `_m` = Metallic,
`_ao` = Ambient Occlusion.

## Phase 35 — HL2-Detail (512²) + AO + Holz
- **Auflösung hochgesetzt:** Albedo **512²**, Normal **512²** (vorher 256/128),
  Roughness/Metallic **256²** — schärfere, Half-Life-2-artige Oberflächen.
- **Holz-Set neu (CC0):** `WoodSiding001` aus dem ambientCG-Mirror
  `zuujis-cc0/ambientcg-materials-wood-siding` (https://github.com/zuujis-cc0/ambientcg-materials-wood-siding),
  inkl. **Ambient-Occlusion-Map** (`_ao`). Bezug über die Git-Blob-API, 1K-JPG
  → 512/256 herunterskaliert. `MatLib._apply_pbr` setzt `ao_texture` +
  `ao_light_affect = 0.5` (weiche Crevice-Tiefe ≈ baked Radiosity, iGPU-sicher).
- **Normal-Relief vertieft** (normal_scale 0.6–1.0) für mehr HL2-Oberflächentiefe.

## Anpassungen („passend gemacht", minimaler Footprint)
- **Herunterskaliert** (Pillow/Lanczos, `.cache/fetch_pbr_hd.py`): Albedo **512²**,
  Normal **512²**, Roughness/Metallic/AO **256²** (Graustufen). Die Originale sind
  1–2 MB pro Map in 1K/2K — die verkleinerten PNGs brauchen zusammen ~5.136 KB
  (Phase 35: HL2-Detail; GitHub-Limit ~1-2 GB lässt das locker zu).
- **Roughness/Metallic neu:** Der drastische Qualitätssprung gegenüber Phase 32
  (nur Albedo+Normal) ist die **Rauheits-Map** (nasser Asphalt-Glanz, matter Beton,
  glänzendes Metall) und die **Metallic-Map** für echtes Metall. `MatLib._apply_pbr`
  setzt `roughness_texture`/`metallic_texture` (Skalare = 1.0, Map steuert voll).
- **Geteilt:** Alle Maps werden einmal geladen (`_tex_cache`, Key `pbr/<datei>`)
  und von vielen Materialien/Instanzen geteilt → **0 neue Draw Calls**.

## Einbindung
`MatLib._upgrade_textures` legt die PBR-Sets auf die 5 Hauptflächen
(`asphalt`, `concrete`, `brick`, `plaster`, `metal`) plus `park_path` (teilt die
Beton-Albedo). Sekundärflächen (Holz/Gras/Fels) bleiben auf den Phase-32-Maps.
Ohne Dateien bleibt das Material prozedural (Fallback). Das iGPU-Gesetz bleibt
unangetastet (keine neuen Lichter, kein GI/SSR/SSAO, keine GPU-Partikel).

> Für einen späteren PCK-Export die PNGs in den Export-Include-Filter aufnehmen
> (`*.png`). Aktuell läuft das Projekt direkt aus dem Quellordner (`--path .`).

## Abänderung 2026-12-07 (Super-Tile)
Für nahtlose Kachelung wurden folgende Maps als **512²-Super-Tiles**
(2×2 gespiegelt, Naht exakt 0.0) gespeichert; Details bleiben 1:1:
`metal_r`, `metal_m`, `plaster_r`, `concrete_r`, `wood_ao`, und `wood_n`
(R/G-Kanal normalmap-korrekt invertiert; Supertile 1024² anschließend exakt
2× auf 512² gerollt — Naht 35.7 → 7.4, Größe 409 KB, unter der 600-KB-Cap).
Albedo/Normal ≤ 8 wurden bewusst unverändert gelassen.
Tool: `tools/make_seamless.py` (Messung VOR/NACH inklusive).
