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

## Importierte Materialien (5 Sets, 16 PNGs, ~651 KB)
| Set | ambientCG-Original | Maps | Einsatz |
|---|---|---|---|
| `asphalt` | Street/Asphalt | `_c` `_n` `_r` | Straßen, Hof |
| `concrete` | Sidewalk/Concrete | `_c` `_n` `_r` | Gehwege, Boden, Parkwege |
| `brick` | Wall/Brick | `_c` `_n` `_r` | Backstein-Fassaden |
| `plaster` | Wall/Plaster (dirty) | `_c` `_n` `_r` | Altbau-Putz |
| `metal` | Metal/Rusty Paint | `_c` `_n` `_r` `_m` | Werkbank, Fässer, Regale |

`_c` = Albedo (Color), `_n` = Normal (OpenGL), `_r` = Roughness, `_m` = Metallic.

## Anpassungen („passend gemacht", minimaler Footprint)
- **Herunterskaliert** (Pillow/Lanczos, `.cache/fetch_pbr.py`): Albedo **256²**,
  Normal **128²**, Roughness/Metallic **128²** (Graustufen). Die Originale sind
  1–2 MB pro Map in 1K/2K — die verkleinerten PNGs brauchen zusammen nur ~651 KB.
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
