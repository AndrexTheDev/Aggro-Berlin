# Textur-Assets — Provenienz & Lizenz

Die aus Fremdquellen übernommenen Texturen hier sind **CC0 1.0 Universal
(Public Domain)**. Die zwei eigens erzeugten Maps `detail_n.png` und
`water_n.png` sind Projekt-Eigenkreationen und keine Drittanbieter-Assets.
Dateiname, Quelle/URL, Lizenz und konkrete Verwendung jeder vorhandenen PNG
stehen im [Datei-für-Datei-Lizenzregister](CREDITS_AND_LICENSES.md).
Diese Datei hält ergänzend die ausführliche Provenienz der Legacy-Maps fest.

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

### Phase 50 (2026-12-08, User-OK): Bereinigung
10 Maps entfernt — **unbenutzt** im Code (Loader-Check: nur
`metal_c`/`metal_n`, `brick_n`, `concrete_n` werden geladen;
`detail_n.png` + `water_n.png` sind Phase-36-Eigenkreationen und
bleiben). Entfernt: `asphalt_c/n`, `brick_c`, `concrete_c`, `grass_c/n`,
`rock_c/n`, `wood_c/n` (~216 KB, u. a. die schlechtesten Wrap-Nähte des
Repos — `docs/TEXTURE_SEAMS_2026-12.md`). Verbleibend: **6 PNGs**
(`metal_c`, `metal_n`, `brick_n`, `concrete_n`, `detail_n`, `water_n`,
~261 KB). Der prozedurale MatLib-Pfad bleibt Fallback für fehlende
Dateien; die Welt nutzt den `pbr/`-Pfad (PBR-Maps).

## Transformationen (Repo-Speicher minimiert)
- **Colour:** 256×256, adaptive 128-Farb-Palette **ohne Dithering** (kachelbar),
  PNG optimiert; wo das Original kleiner war, wurde das Original behalten.
- **Normal:** von 256×256 auf **128×128** (Lanczos) verkleinert, PNG optimiert
  (Mikro-Relief bleibt sichtbar, ~60 % kleiner als das Original).
- **Gesamt-Budget:** ~391 KB für alle 14 Maps (hart geprüft < 420 KB);
  nach Phase-50-Bereinigung ~261 KB für 6 Maps (Phase-32-Test:
  exakt 6 PNGs ≤ 400 KB).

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

