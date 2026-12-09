# PBR-Textur-Assets (Phase 34) — Provenienz & Lizenz

Alle Maps in diesem PBR-Unterordner sind **CC0 1.0 Universal (Public Domain)**.
Freie Nutzung (auch kommerziell), Veränderung und Weitergabe erlaubt; keine
Namensnennung erforderlich. Das [Datei-für-Datei-Lizenzregister](../CREDITS_AND_LICENSES.md)
führt für jede Map zusätzlich Dateiname, Quellen-URL, Lizenz und tatsächlichen
Verwendungszweck auf. Diese Datei hält die ausführliche Set-Provenienz fest.

## Quelle
- **Original:** [ambientCG](https://ambientcg.com) — scan-basierte, physikalisch
  basierte Materialien (PBR), **CC0 1.0** (https://docs.ambientcg.com/license).
- **Mirror:** `itz019/tls-textures` — https://github.com/itz019/tls-textures
  (README: „Source: ambientCG, CC0 1.0"). Bezug einzelner Dateien über die
  GitHub-Git-Blob-API (`api.github.com/.../git/blobs/<sha>`, base64), **nicht**
  das 31-MB-Gesamt-Repo.
- **Lizenz:** CC0-1.0, redistribution erlaubt (ambientCG-Lizenz + Mirror-README).

## Importierte Materialien (9 Sets + 2 Einzel-Maps, 31 PNGs, ~8.672 KB)
| Set | ambientCG-Original | Maps | Einsatz |
|---|---|---|---|
| `asphalt` | Street/Asphalt | `_c` `_n` `_r` | Straßen, Hof |
| `concrete` | Sidewalk/Concrete | `_c` `_n` `_r` | Gehwege, Boden, Parkwege |
| `brick` | Wall/Brick | `_c` `_n` `_r` | Backstein-Fassaden |
| `plaster` | Wall/Plaster (dirty) | `_c` `_n` `_r` | Altbau-Putz |
| `metal` | Metal/Rusty Paint | `_c` `_n` `_r` `_m` | Werkbank, Fässer, Regale |
| `wood` | WoodSiding001 | `_c` `_n` `_r` `_ao` | Holz, Bootsdeck (Phase 35) |
| `grass` | Grass001 | `_c` `_n` `_r` `_ao` | Rasen/Vegetation (Phase 43/44) |
| `rust` | Rust002 | `_c` `_n` `_r` | Rost: Fässer, Rohre, Tanks (Phase 44) |
| `rock` | Rock001 | `_c` `_n` `_r` | Ufer(Riverbed), Dächer (Phase 44) |
| — (Einzel-Map) | Fabric001 | `_n` | Humanoid: Gewebe-Relief statt prozedural (Phase 44) |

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

## Phase 44 — Vollständiger CC0-Austausch (2026-12-07, User-OK „all“)
- **Importierte Sets (neu):** `Rust002` (Fässer/Rohre/Tanks —
  zuvor getönte Metall-Maps), `Rock001` (Ufer/Dach — zuvor getönte
  Phase-32-Rock-Maps), beide ambientCG (Mirror
  `zuujis-cc0/ambientcg-materials-rust` / `-rock`, LICENSE = CC0 Legal
  Code, verifiziert 2026-12-07); `Fabric001` nur `NormalGL` (Humanoid-
  Gewebe-Relief, Vertex-Color-Albedo unverändert); `Grass001` zusätzlich
  `AmbientOcclusion` (`grass_ao.png`, 256²).
- **Bezug:** Git-Blob-API (`api.github.com/.../git/blobs/<sha>`, base64),
  1K-JPG → Albedo/Normal **512²**, Roughness/AO **256²**,
  Pillow/Lanczos bzw. Bilinear.
- **Naht-Behandlung:** Albedo/Roughness/AO als Super-Tile (2×2 gespiegelt,
  Naht **0.00**; Tool `tools/make_seamless.py`); Normals als gespiegeltes
  2×2-Tile mit normalmap-korrekter Kanal-Spiegelung (U→R / V→G invertiert),
  512²-Rückverkleinerung — `rust_n` Naht **3.6/2.0**, `rock_n` **13.0/18.4**
  (Roh-Rest = R/G-Spiegelung, Klasse wie `wood_n` 7.4 / `grass_n` 5.5;
  dekodiert normalmap-kontinuierlich, `normal_scale` ≤ 0.8).
- **MatLib:** `rust` via `_apply_pbr("rust", …)` (Tint 1.0/0.92/0.82 warm),
  `riverbed`/`roof` via `_apply_pbr("rock", …)`, Humanoid nutzt `fabric_n`
  (Vertex-Color-Albedo bleibt — Phase-32-Vertrag), `grass_ao.png` wird
  von `_apply_pbr("grass", …)` automatisch aktiviert (AO, 0.5).
- **Cap-Review (User-OK „all“):** PBR-Summe **7 MB → 9 MB** (nur Summe;
  600-KB-/Map-Cap unverändert, Phase-32-Caps unverändert, Dateien
  23 → **31**). Maßgeblich bleibt das GitHub-Repo-Limit (~1 GB).
- **Poly Haven Rusty Metal 02/03 (CC0, polyhaven.com/a/rusty_metal_02|03):**
  geprüfte Alternative zu `Rust002` — in dieser Sandbox **nicht abrufbar**
  (Host-Allowlist: nur GitHub/npm/PyPI), daher ambientCG-Mirror importiert.
- **ambientCG Tiles (Dachpfannen-Suche):** alle gesichteten Sets (001,
  002, 008, 026, 027, 028, 036, 037, 039, 040) = keramische Wand-/
  Bodenfliesen, **kein Dachpfannen-Set** → verworfen; Dach bleibt
  Rock001-getönte PBR-Variante.
- **Fassaden bleiben prozedural** (Berliner Fensterlogik: 2×2-Raster,
  DayNight-Emission, warm/kalt) — mit Phase-44-Detail-Upgrade auf 512².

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
## Phase 48 — PavingStones001 (Berliner Gehweg, 2026-12-07)

- **Quelle:** `zuujis-cc0/ambientcg-materials-paving-stones` (GitHub-Mirror der
  ambientCG-Materialdatenbank), Set `PavingStones001/1K-JPG`:
  `PavingStones001_1K-JPG_Color.jpg` (967.332 B), `_NormalGL.jpg` (1.867.077 B),
  `_Roughness.jpg` (546.096 B). Bezug via Git-Blob-API (base64), nicht das
  Gesamt-Repo.
- **Lizenz:** CC0-1.0 (LICENSE-Datei des Repos = CC0 Legal Code, verifiziert
  2026-12-07; ambientCG-Original-Lizenz CC0, https://ambientcg.com).
- **Import:** 1K-JPG → `paving_c.png` 512² + `paving_n.png` 512² (gespiegelt
  2×2 mit R/G-Flips + 2×-Rückverkleinerung — Naht 16.1/9.4, subliminal, wie
  beim Fabric/Grass-Normal-Pfad) + `paving_r.png` 256². Color/Roughness als
  Super-Tile → Naht exakt 0.00/0.00 (nach 2×-Rückverkleinerung 512²/256²).
- **Verwendung:** `MatLib`-Material `paving` (Gehweg-Streifen im
  WorldStreamer, 4 m breit, +2 Draw Calls/Straßen-Chunk).
