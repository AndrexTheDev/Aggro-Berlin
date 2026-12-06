# Font-Assets — Provenienz & Lizenz

Die beiden Fonts in diesem Ordner stehen unter der **SIL Open Font
License 1.1** (OFL) — freie Nutzung (auch kommerziell), Einbettung und
Weitergabe erlaubt; Lizenzdatei: `Rubik-OFL.txt` (Original aus dem Repo).

## Quelle
- **Rubik** — Google Fonts, veröffentlicht von **Roderick A. Carvalho /
  Hubert & Fischer / Florian Karsten**.
- **Repo:** https://github.com/googlefonts/rubik (`OFL-1.1` laut GitHub-
  Lizenz-Erkennung; `OFL.txt` im Repo-Root).
- **Variante:** statische v2-TTFs (`old/version-2/fonts/ttf/Rubik-*.ttf`) —
  klein, FreeType-fest, volle Latin-Ext-Unterstützung (ä ö ü ß …).
- **Bezug:** nur die zwei benötigten Dateien über die GitHub-API
  (`api.github.com/.../contents/<datei>`, base64), nicht das ~100-MB-Repo.

## Dateien
| Datei | Größe | Einsatz |
|---|---|---|
| `Rubik-Regular.ttf` | 128 KB | Standard-UI-Font (gesamte Control-UI via Theme) |
| `Rubik-Bold.ttf` | 129 KB | Überschriften/Emphasis (theme_kiez.tres / künftige Varianten) |

## Einbindung
`assets/ui/theme_kiez.tres` ist der projekt-weite Default-Theme
(`gui/theme/custom` in project.godot) und setzt `default_font =
Rubik-Regular.ttf` — die gesamte 2D-UI (HUD, Kiez-Phone, Wanted-Level,
Werkbank, Menüs) rendert damit; bisher war es der Godot-Standardfont.
`Rubik-Bold` liegt bereit und kann in `theme_kiez.tres` als FontVariation/
eigenes Theme-Element zugeordnet werden (keine Code-Änderung nötig).
Label3D (3D-Schriftzüge) erben das Control-Theme NICHT und behalten
vorerst den Engine-Font.
