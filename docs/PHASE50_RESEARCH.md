# Phase 50 — Legacy-Root-Textur-Bereinigung (2026-12-08)

User-Direktive: „Systematisch weiter“ + explizites OK („Ja, jetzt entfernen“).
Begleitend zu PR #2. Schriftgröße 0. Vollzieht den in
`docs/TEXTURE_SEAMS_2026-12.md` empfohlenen Folge-Schritt 1:1.

## Was entfernt wurde (10 PNGs, ~216 KB)

`asphalt_c.png`, `asphalt_n.png`, `brick_c.png`, `concrete_c.png`,
`grass_c.png`, `grass_n.png`, `rock_c.png`, `rock_n.png`, `wood_c.png`,
`wood_n.png` — laut Loader-Check **kein einziger Code-Pfad referenziert
diese Dateien** (grep über `scripts/**`, `tests/**`, `scenes/**`,
`*.godot/*.tres`). Sie trugen die schlechtesten Wrap-Nähte des Repos
(brick_c 53.0/22.8, grass_c 35.8/35.5, concrete_c 17.9/16.0,
asphalt_c 12.9/11.8).

## Was bleibt (6 Root-PNGs, ~261 KB)

| Datei | Rolle | Naht |
|---|---|---|
| `metal_c.png` / `metal_n.png` | `_apply_surface` → `hull`, `gunmetal` | 1.8/0.3 · 1.7/2.1 |
| `brick_n.png` | Fassaden-Normal `facade_alt` (Phase 10) | 2.2/2.5 |
| `concrete_n.png` | Fassaden-Normal `facade_platte` (Phase 10) | 1.9/2.0 |
| `detail_n.png` | Phase-36-Micro-Detail-Normal (alle PBR-Oberflächen) | 1.7/1.7 |
| `water_n.png` | Phase-36-Kräuselung (Wasser-Shader) | 4.5/4.7 |

## Verträge & Tests

- `phase32_test::_check_files_budget`: **16 → 6 PNGs**, Budget
  700 KB → **400 KB** (Ist 261,6 KB; jede Map < 130 KB unverändert).
- PBR-Test (`phase34_test`) unverändert (34 PBR-PNGs, Cap 10 MB).
- Kein Code geändert — reiner Asset-/Doku-/Test-Pass.
- `ASSETS.md`, `assets/textures/CREDITS.md`,
  `docs/TEXTURE_SEAMS_2026-12.md` (Nachtrag) nachgezogen.

## Budget-Effekt

- Root-Texturen: 16 → 6 PNGs (−216 KB).
- Gesamt-Assets: ~33 MB → **~32.8 MB** (< 256-MiB-Gate unverändert).
