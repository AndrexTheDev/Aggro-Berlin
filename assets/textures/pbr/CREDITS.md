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

## Importierte Materialien (7 Sets, 23 PNGs, ~6.412 KB)
| Set | ambientCG-Original | Maps | Einsatz |
|---|---|---|---|
| `asphalt` | Street/Asphalt | `_c` `_n` `_r` | Straßen, Hof |
| `concrete` | Sidewalk/Concrete | `_c` `_n` `_r` | Gehwege, Boden, Parkwege |
| `brick` | Wall/Brick | `_c` `_n` `_r` | Backstein-Fassaden |
| `plaster` | Wall/Plaster (dirty) | `_c` `_n` `_r` | Altbau-Putz |
| `metal` | Metal/Rusty Paint | `_c` `_n` `_r` `_m` | Werkbank, Fässer, Regale |
| `wood` | WoodSiding001 | `_c` `_n` `_r` `_ao` | Holz, Bootsdeck (Phase 35) |
| `grass` | Grass001 | `_c` `_n` `_r` | Rasen/Vegetation (Phase 43) |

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
  (Phase 35: HL2-Detail; Phase 43: +0.96 MB Grass001; GitHub-Limit ~1-2 GB lässt das locker zu).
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

## Phase 43 — Gras-PBR-Import (2026-12-07, User-Wahl Option (a))
- **Set neu (CC0):** `Grass001` aus dem ambientCG-Mirror
  `zuujis-cc0/ambientcg-materials-grass`
  (https://github.com/zuujis-cc0/ambientcg-materials-grass),
  1K-JPG → Albedo/Normal **512²**, Roughness **256²** herunterskaliert.
  Bezug über die Git-Blob-API (`api.github.com/.../git/blobs/<sha>`,
  base64), nicht das ~364-MB-Gesamt-Repo. Lizenz: **CC0-1.0**
  (LICENSE im Repo = CC0 Legal Code, verifiziert 2026-12-07).
- **Naht-Behandlung:** Albedo/Roughness als **512²/256²-Super-Tile**
  (2×2 gespiegelt, Naht exakt 0.0; Tool `tools/make_seamless.py`).
  Normalmap per gespiegeltem 2×2-Tile + 2× Rückverkleinerung auf 512²
  (R-Kanal spiegelungskorrekt invertiert, Naht 16.9 → **4.8/5.5**,
  485 KB — unter der 600-KB-/Map-Cap).
- **MatLib:** `grass`, `park_lawn`, `leaf`, `bush`, `pine` nutzen jetzt
  `_apply_pbr("grass", …)` (Albedo+Normal+Roughness statt der naht­behafteten
  Phase-32-Karte); UV-Kachelung grass/park_lawn 3×, leaf/bush/pine 2×.
- **Cap-Review (User-OK Option (a)):** PBR-Summe 6.72 MB — phase34
  Gesamtbudget 6 MB → **7 MB** (nur Summe; 600-KB-/Map-Cap und die
  Phase-32-Caps unverändert); Datei-Anzahl 20 → **23**. Stand jetzt:
  23 PNGs, ~6.41 MB (6 722 759 B).
- **Displacement/AO bewusst nicht importiert** (Footprint; AO nur für
  Holz vorhanden — GrassAO additiv verfügbar, bei Bedarf nachrüstbar).
- Geteilt über `_tex_cache` → **0 neue Draw Calls**; iGPU-Gesetz bleibt.

## Abänderung 2026-12-07 (Super-Tile)
Für nahtlose Kachelung wurden folgende Maps als **512²-Super-Tiles**
(2×2 gespiegelt, Naht exakt 0.0) gespeichert; Details bleiben 1:1:
`metal_r`, `metal_m`, `plaster_r`, `concrete_r`, `wood_ao`, und `wood_n`
(R/G-Kanal normalmap-korrekt invertiert; Supertile 1024² anschließend exakt
2× auf 512² gerollt — Naht 35.7 → 7.4, Größe 409 KB, unter der 600-KB-Cap).
Albedo/Normal ≤ 8 wurden bewusst unverändert gelassen.
Tool: `tools/make_seamless.py` (Messung VOR/NACH inklusive).
