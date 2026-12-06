# THIRD_PARTY_NOTICES.md — Aggregierte Fremd-Komponenten

Diese Datei sammelt die Rechtsnachweise aller Fremd-Komponenten.
Die maßgeblichen Detail-Dateien (Lizenzgarantien, Bezug, Anpassungen)
liegen in den jeweiligen Ordner-CREDITS.md — diese Datei ist der
**Index** (stand 2026-12-07). Es gilt: **die Original-Lizenzdatei jeder
Komponente ist im Repo erhalten**, wo eine solche Datei existiert.

## Code-Abhängigkeiten (Engine)
| Komponente | Version | Lizenz | Hinweis |
|---|---|---|---|
| Godot Engine | 4.7.2-stable | MIT | Engine, headless in CI heruntergeladen (GODOT_VERSION in `.github/workflows/headless-tests.yml`) |
| Jolt Physics | (in Godot eingebaut) | MIT | Projektkonfiguration: `physics/jolt_3d/...` in `project.godot` |

## Assets — 3D-Modelle (`assets/models/`)
| Quaternius „150 Low-Poly Nature Models“ (3 GLBs, ~314 KB) — `Touhid-HZ/shooter-asset-library` | **CC0-1.0** (ATTRIBUTION.md des Repos; Pack: 150 Low-Poly Nature Models, CC0) | `assets/models/CREDITS.md` (Phase 42) |
| Quaternius „Downtown City Megakit“ (3 GLBs, ~20 MB) — `Touhid-HZ/shooter-asset-library` | **CC0-1.0** (ATTRIBUTION.md des Repos; Pack: Quaternius downtowncitymegakit, 153, CC0) | `assets/models/CREDITS.md` (Phase 42) |
| Paket/Bezug | Lizenz | Detail |
|---|---|---|
| Quaternius „Cars“ (Sedan, Polizei, Taxi, SUV, Sport + Sturmgewehr) via `Touhid-HZ/shooter-asset-library` (CC0-Repack) | **CC0-1.0** | `assets/models/CREDITS.md` |
| Kayquer „Scitizia People" (8 Crowd-Figuren) — `kayquer/scitizia-pessoas-64` | **CC0-1.0** | `assets/models/CREDITS.md` |
| Kenney-Waffen (Pistole, SMG, Shotgun) via Touhid-HZ/Repack | **CC0-1.0** | `assets/models/CREDITS.md` |

## Assets — Texturen (`assets/textures/`)
| Paket | Lizenz | Detail |
|---|---|---|
| `andrewnakas/skate-base-cc0-pack` (7 Oberflächen, color/normal) | **CC0-1.0** | `assets/textures/CREDITS.md` |
| ambientCG PBR-Materialien (Asphalt, Beton, Brick, Plaster, Metall, Holz) via `itz019/tls-textures` + `zuujis-cc0/ambientcg-materials-wood-siding` | **CC0-1.0** | `assets/textures/pbr/CREDITS.md` |

## Assets — UI-Icons (`assets/ui/icons/`)
| Paket | Lizenz | Detail |
|---|---|---|
| Zuujis „free-game-assets-from-the-ground-up" (10 gemalte Icons) — `zuujis-cc0/free-game-assets-from-the-ground-up` | **CC0-1.0** (LICENSE = CC0 Legal Code) | `assets/ui/icons/CREDITS.md` |

## Assets — Fonts (`assets/fonts/`)
| Paket | Lizenz | Detail |
|---|---|---|
| Rubik (Regular/Bold, statische v2-TTFs) — `googlefonts/rubik` | **SIL OFL 1.1** | `assets/fonts/CREDITS.md`; Lizenzdatei: `assets/fonts/Rubik-OFL.txt` (Original, unverändert) |

## Sonstige Assets
| Datei | Lizenz | Detail |
|---|---|---|
| `icon.svg` („SPREE SANDBOX"-Nachtskyeline) | Projekt-intern (frei im Projekt nutzbar) | kein Fremdbezug |

## Ausgeschlossene Kandidaten (Kurz-Protokoll)
Recherchiert und **bewusst nicht** aufgenommen (Details siehe README
„Phase 12–20" und `assets/ASSETS.md`):
- gdquest Third-Person-Controller (**CC-BY-NC-SA 4.0** Art-Assets),
  godotengine/tps-demo (**CC-BY 3.0** Assets) — nur Muster gelesen.
- godot-destruction-core-lite / Destructible Maker / The-dunk — **MIT**,
  als Muster gelesen, **kein Code im Repo**.
- Nokorpo/LibreAim (**GPL-3.0**), danilko (nur Ideen), drycastle (keine
  Lizenz), Persist-Godot (Alpha), SaveState Pro / Gwynbleidd (AGPL) —
  nichts im Repo.
- Keine **Geodaten** importiert (Berlin LoD2/OSM/VBB — dl-de/zero,
  CC BY, ODbL) — nur Namens-/Lagen-/Farbreferenz; alles prozedural.

## Konvention
- CC0 erfordert **keine** Namensnennung — wir dokumentieren dennoch.
- OFL erfordert Erhalt der Lizenzdatei + eingebetteten Hinweises bei
  Weitergabe — `Rubik-OFL.txt` liegt bei.
- Keine CC-BY-SA-/NC-/GPL-Assets im Repo; neue Assets nur nach
  `assets/ASSETS.md` §4-Checkliste.
