# UI-Icons — Provenienz & Lizenz

Alle Icons in diesem Ordner stehen unter **CC0 1.0 Universal**. Frei
(auch kommerziell) nutzbar, Veränderung und Weitergabe erlaubt; keine
Namensnennung erforderlich.

## Quelle
- **Paket:** „free-game-assets-from-the-ground-up" — gemalte (painted)
  Spiel-Icons im warmen Braun/Gold-Stil, 60 Motivvarianten.
- **Repo:** https://github.com/zuujis-cc0/free-game-assets-from-the-ground-up
  (SPDX: `CC0-1.0`; `LICENSE` = Creative Commons Zero 1.0 Universal;
  CREDITS.md des Repos dokumentiert zusätzlich den Peer-Kontext).
- **Autor:** Zuujis (zuujis-cc0) — derselbe Autor der bereits genutzten
  ambientCG-WoodSiding-Mirror (`zuujis-cc0/ambientcg-materials-wood-siding`,
  s. `assets/textures/pbr/CREDITS.md`).
- **Bezug:** nur die 6 benötigten Dateien über die GitHub-API
  (`api.github.com/.../contents/sprites/icons/<datei>.webp`, base64),
  nicht das Gesamt-Repo.

## Importierte Icons (10 Dateien, ~44 KB)
| Datei | Motiv | Einsatz im Spiel |
|---|---|---|
| `goto.webp` | Karten-Pin auf Straßenkarte | Pause-Tab „Karte" (TabContainer-Icon) |
| `progress.webp` | Goldener Stern-Burst | Pause-Tab „Statistik" + **„Mission Passed"-Overlay** |
| `talk.webp` | Grüne Sprechblasen | KiezFon-Kopfzeile (Anrufe/Kontakt-Signal) |
| `chat.webp` | Rote Sprechblasen mit Herzen | KiezFon-Tab „Kontakte" |
| `journal.webp` | Offenes Buch | KiezFon-Tab „Aufträge" (Aufträge/Storyketten) |
| `upgrade.webp` | Wachsende Pflanze/Pfeil | KiezFon-Tab „Börse" (Wachstum/Positionen) |
| `police.webp` | Goldener Stern-Schild | Wanted-HUD (Abzeichen links neben den Sternen) |
| `health.webp` | Grünes Kreuz-Schild | Berlin-Vollkarte: Klinik-POI + Legende |
| `day.webp` / `night.webp` | Sonne / Sichel | KiezFon-Kopfzeile: Tag/Nacht neben der Uhrzeit (07:00–17:30 = Tag, saisonal ≈ Berlin) |

## Format & Einbindung
`.webp` (lossless), je ~3.5–5.0 KB. Godot importiert WebP nativ
(Editor/CI `--import`); im Spiel lädt `UIIcons` (`scripts/ui/ui_icons.gd`)
die Texturen gecacht und hängt sie an Buttons/Headers (`icon_max_width`
22 px bzw. 20 px Kopfzeilen-Icon). Kein Icon wird außerhalb des Codes
verteilt; die Auswahl ist bewusst klein (10 Dateien) — Motivkatalog ist
bei Bedarf erweiterbar (Regel: nur, was auch verdrahtet ist — keine Karteileichen).
