# Textur-Naht-Audit + Legacy-Loader-Check (2026-12-08)

Systematischer Schritt 2 des „Systematisch weiter“-Plans (nach Phase 49).
Methode: numpy/Pillow (Reproduktions-Skript im Session-Log), für JEDE
PNG in `assets/textures/**` der mittlere absolute Pixel-Delta zwischen
gegenüberliegenden Kanten (h = oben↔unten, v = links↔rechts), 255→[0,255].
Hohe Werte = sichtbare Wiederholungsnaht beim Kacheln. Keine Datei wurde
verändert — reines Audit.

## Naht-Ranking (schlecht → gut, alle 51 Dateien)

| Datei | h-Naht | v-Naht |
|---|---|---|
| `textures/brick_c.png` **(unbenutzt)** | 53.02 | 22.75 |
| `textures/grass_c.png` **(unbenutzt)** | 35.79 | 35.53 |
| `pbr/rock_n.png` (dokumentiert Phase 44) | 18.38 | 13.01 |
| `textures/concrete_c.png` **(unbenutzt)** | 17.85 | 15.95 |
| `pbr/paving_n.png` (dokumentiert Phase 48) | 9.41 | 16.08 |
| `textures/asphalt_c.png` **(unbenutzt)** | 12.86 | 11.84 |
| `pbr/asphalt_n.png` | 8.07 | 7.75 |
| `pbr/plaster_c.png` | 7.63 | 7.20 |
| `pbr/wood_n.png` | 7.35 | 1.34 |
| `pbr/metal_c.png` | 4.51 | 6.34 |
| `pbr/brick_c.png` | 5.49 | 5.60 |
| `pbr/grass_n.png` | 5.54 | 4.81 |
| `pbr/brick_r.png` | 5.30 | 5.12 |
| `pbr/asphalt_c.png` | 5.15 | 4.40 |
| `pbr/asphalt_r.png` | 5.03 | 4.36 |
| `pbr/brick_n.png` | 4.13 | 5.01 |
| `pbr/wood_r.png` | 5.00 | 2.34 |
| `pbr/plaster_n.png` | 3.92 | 4.98 |
| `textures/water_n.png` | 4.49 | 4.66 |
| `textures/wood_c.png` **(unbenutzt)** | 3.92 | 1.04 |
| `pbr/concrete_n.png` | 3.86 | 3.55 |
| `pbr/rust_n.png` | 2.02 | 3.60 |
| `pbr/wood_c.png` | 3.59 | 1.40 |
| `pbr/metal_n.png` | 2.84 | 3.17 |
| `pbr/concrete_c.png` | 2.84 | 2.81 |
| `textures/brick_n.png` (aktiv, Fassade) | 2.16 | 2.47 |
| `textures/asphalt_n.png` **(unbenutzt)** | 1.84 | 2.11 |
| `textures/metal_n.png` (aktiv, gunmetal/hull) | 1.72 | 2.08 |
| `textures/rock_n.png` **(unbenutzt)** | 1.80 | 2.02 |
| `textures/grass_n.png` **(unbenutzt)** | 2.01 | 1.95 |
| `textures/concrete_n.png` (aktiv, Fassade) | 1.94 | 1.95 |
| `textures/wood_n.png` **(unbenutzt)** | 1.79 | 1.93 |
| `textures/metal_c.png` (aktiv, gunmetal/hull) | 1.83 | 0.29 |
| `textures/detail_n.png` (aktiv, Detail-Overlay) | 1.72 | 1.69 |
| `pbr/fabric_n.png` | 1.08 | 1.14 |
| `textures/rock_c.png` **(unbenutzt)** | 0.47 | 0.61 |
| alle pbr/-Supertile-Color/Roughness/AO (rock_c, rust_c/r, metal_r/m, concrete_r/c, paving_c/r, plaster_r, grass_c/n/r/ao, wood_ao) | 0.00 | 0.00 |

Befund: die gesamte PBR-Oberfläche der Welt ist praktisch nahtlos
(16 von 34 PBR-Dateien exakt 0.00, Rest ≤ 8). Die einzigen wirklich
schlechten Nähte sitzen in den **Legacy-Root-textures/** (brick_c 53,
grass_c 36, concrete_c 18, asphalt_c 13).

## Loader-Check: welche Root-Texturen der Code noch lädt

Grep über `scripts/**` + `tests/**` (Dateipfad-Referenzen):

| Root-Textur | Referenziert von | Status |
|---|---|---|
| `metal_c.png` | `mat_lib.gd` `_apply_surface` (hull, gunmetal) | **aktiv** |
| `metal_n.png` | `mat_lib.gd` `_apply_surface` (hull, gunmetal) | **aktiv** |
| `brick_n.png` | `mat_lib.gd` `_upgrade_facade_normal("facade_alt", "brick", 0.9)` | **aktiv** |
| `concrete_n.png` | `mat_lib.gd` `_upgrade_facade_normal("facade_platte", "concrete", 0.8)` | **aktiv** |
| `detail_n.png` | `mat_lib.gd` `_apply_detail` (alle PBR-Oberflächen), `phase36_test` | **aktiv** |
| `water_n.png` | `mat_lib.gd` Wasser-Shader, `phase32_test`-Budget | **aktiv** |
| `asphalt_c.png` / `asphalt_n.png` | niemand (PBR-Pfad `pbr/asphalt_*`) | **unbenutzt** |
| `brick_c.png` | niemand (PBR `pbr/brick_*`) | **unbenutzt** |
| `concrete_c.png` | niemand (PBR `pbr/concrete_*`) | **unbenutzt** |
| `grass_c.png` / `grass_n.png` | niemand (PBR `pbr/grass_*`; ASSETS.md nennt sie Fallback) | **unbenutzt** |
| `rock_c.png` / `rock_n.png` | niemand (PBR `pbr/rock_*`) | **unbenutzt** |
| `wood_c.png` / `wood_n.png` | niemand (PBR `pbr/wood_*`) | **unbenutzt** |

Fazit: **10 der 16 Root-PNGs (> 70 % des Root-Budgets) sind tot** —
dabei sind 6 davon die schlechtesten Nähte im Repo (brick_c 53,
grass_c 36, concrete_c 18, asphalt_c 13/12, wood_c 3.9).

## Warum nichts gelöscht wurde

`tests/phase32_test.gd::_check_files_budget` erwartet exakt **16 PNGs**
im Root-Verzeichnis (≤ 700 KB) und `assets/ASSETS.md` („Alte
textures/grass_c.png bleibt als Fallback“) + `assets/textures/CREDITS.md`
dokumentieren sie als Bestand. Eine Löschung berührt also Test-Invarianten,
Doku und Budget-Verträge — kein Schnellschuss im Grafik-Pass.

## Empfohlener Folge-Schritt (eigene Phase, User-OK ausstehend)

1. 10 unbenutzte Root-PNGs entfernen; `phase32_test` 16 → 6 PNGs
   (Budget 700 KB → ~450 KB halten weiterhin), `ASSETS.md` +
   `CREDITS.md` nachziehen (Fallback-Hinweis auf PBR-Pfad umstellen).
2. Erwartete Ersparnis: ~400 KB Repo, ~9 Dateien; alle schlechten
   Legacy-Nähte verschwinden damit spurlos.
3. `pbr/rock_n.png` (18.4/13.0) und `pbr/paving_n.png` (16.1/9.4)
   bleiben (normale Scan-Normalmap-Charakteristik, bereits dokumentiert,
   sichtbar erst bei Fehlnutzung).

Ohne explizites User-OK bleibt alles wie gehabt — Phase 49 + CI-Run
47712449047 (10/10 grün) ist die aktuelle, verifizierte Baseline.


## Nachtrag — Phase 50 (2026-12-08)

User-OK („Ja, jetzt entfernen“): die 10 unbenutzten Root-PNGs
(`asphalt_c/n`, `brick_c`, `concrete_c`, `grass_c/n`, `rock_c/n`,
`wood_c/n`) wurden entfernt; `phase32_test` prüft jetzt exakt **6 PNGs**
(≤ 400 KB); `ASSETS.md` + `CREDITS.md` nachgezogen. Verbleibend:
`metal_c/n`, `brick_n`, `concrete_n` (aktiv) + `detail_n.png`,
`water_n.png` (Eigenkreationen). Der Audit bleibt als Messprotokoll
wie geschehen.
