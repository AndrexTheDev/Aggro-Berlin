# Textur-Assets — Provenienz & Lizenz

Alle Texturen in diesem Ordner sind **CC0 1.0 Universal (Public Domain)**.
Sie dürfen frei (auch kommerziell) genutzt, verändert und weitergegeben werden;
eine Namensnennung ist nicht erforderlich. Diese Datei dokumentiert dennoch
die Herkunft für die Nachvollziehbarkeit.

## Quelle
- **Pack:** `andrewnakas/skate-base-cc0-pack` — „Original CC0 base assets for
  community skate maps", prozedural per Code erzeugt, kachelbare Oberflächen.
- **Repo:** https://github.com/andrewnakas/skate-base-cc0-pack
- **Lizenz:** CC0-1.0 (Repo-LICENSE = „Creative Commons Legal Code — CC0 1.0
  Universal"). SPDX: `CC0-1.0`.
- **Bezug:** ausschließlich die kleinen Textur-Dateien über die GitHub-API
  (`api.github.com/.../contents/textures/<datei>`, base64), **nicht** das
  502-MB-Gesamt-Repo (Meshes ausgeschlossen).

## Importierte Dateien (14 Maps, 7 Oberflächen)
Je Oberfläche eine Colour- (`*_c.png`) und eine Normal-Map (`*_n.png`):
`asphalt`, `brick`, `concrete`, `grass`, `metal`, `rock`, `wood`.

## Transformationen (Repo-Speicher minimiert)
- **Colour:** 256×256, adaptive 128-Farb-Palette **ohne Dithering** (kachelbar),
  PNG optimiert; wo das Original kleiner war, wurde das Original behalten.
- **Normal:** von 256×256 auf **128×128** (Lanczos) verkleinert, PNG optimiert
  (Mikro-Relief bleibt sichtbar, ~60 % kleiner als das Original).
- **Gesamt-Budget:** ~391 KB für alle 14 Maps (hart geprüft < 420 KB).

## Einbindung
`MatLib` lädt die PNGs zur Laufzeit per `FileAccess` + `Image.load_png_from_buffer`
→ `ImageTexture` (gleiches Muster wie die prozeduralen Texturen, **keine**
Editor-Import-Abhängigkeit). Materialien werden weiterhin geteilt → **0 neue
Draw Calls**. Fehlende Dateien fallen automatisch auf die prozedurale
Noise-Textur zurück. Das iGPU-Gesetz bleibt unangetastet (keine neuen Lichter,
kein GI/SSR, keine GPU-Partikel).

> Für einen späteren PCK-Export die PNGs in den Export-Include-Filter aufnehmen
> (`*.png`), damit die Rohdateien ins Paket gelangen. Aktuell läuft das Projekt
> direkt aus dem Quellordner (`--path .`).

## Abänderung 2026-12-07 (Super-Tile)
`grass_c.png` wurde von 256² (Palette) auf **512² Super-Tile** (2×2 gespiegelt,
Naht exakt 0.0) umgewandelt — Details bleiben 1:1, keine Interpolation.
Tool: `tools/make_seamless.py`. CC0 erlaubt das ausdrücklich.
