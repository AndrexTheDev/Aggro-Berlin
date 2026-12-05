# Phase 32 — Textur-Upgrade: kleine CC0-Maps, systematische Grafik-Aufwertung

## A. Scope
Nutzerwunsch: „kleine freie Textur-Komponenten recherchieren, das Spiel in jeder
Hinsicht aufwerten, minimaler Repo-Speicher, Texturen fest ins Repo übernehmen,
danach alle Grafikdetails systematisch verbessern."

Scope-Entscheidung: Die bisherige Praxis „100 % prozedural, keine Fremdassets"
wird **für Textur-Bilder** ausdrücklich aufgehoben (Nutzerauftrag). GDScript
bleibt 100 % eigen. Aufgenommen werden nur **lizenzsaubere (CC0/Public-Domain),
winzige, kachelbare** Maps. Das iGPU-Gesetz bleibt unangetastet.

## B. Recherche & Quellenwahl
Anforderung: klein, frei, repo-sicher, über die erlaubten Hosts ladbar
(github.com / api.github.com / codeload.github.com).

- **Gewählt: `andrewnakas/skate-base-cc0-pack`** (CC0-1.0). Prozedural per Code
  erzeugte, kachelbare Oberflächen für genau die benötigten Kategorien:
  asphalt, brick, concrete, grass, metal, rock, wood (+ foliage/paint/glass).
  Colour-Maps bereits **256×256**, Normal-Maps 256×256. Repo-LICENSE = CC0 1.0.
  Bezug **dateiweise** über die GitHub-API (`contents/textures/<file>`, base64,
  jede Datei < 160 KB) — **nicht** das 502-MB-Gesamt-Repo (Meshes ausgeschlossen).
- Verworfen: `zuujis-cc0/polyhaven-textures-*` (CC0, aber 873 MB Gesamtarchiv,
  1K/2K-JPG → zu groß für „minimaler Repo-Speicher"; codeload liefert nur
  Ganz-Repo-Archive). Poly Haven / ambientCG / Mixos sind CC0, liegen aber
  außerhalb der erlaubten Download-Hosts.
- Lizenzprüfung: Repo-`LICENSE` über die API gelesen = „Creative Commons Legal
  Code — CC0 1.0 Universal". Public Domain, keine Attribution nötig; Provenienz
  trotzdem in `assets/textures/CREDITS.md` dokumentiert.

## C. Bestands-API (MatLib)
`MatLib` (Autoload) erzeugt alle Texturen zur Laufzeit aus `FastNoiseLite`
(256², mipmapped) via `ImageTexture.create_from_image`; Materialien gecacht +
geteilt. Oberflächen: asphalt/concrete/brick/plaster/wood/metal/rust/grass/roof/
riverbed/park_*/deck/hull/gunmetal/leaf/bush/pine; Fassaden mit Fenster-Albedo +
Normal + Nacht-Emission; POI-/Emissive-/Gore-/Humanoid-Materialien flach.

## D. Architektur-Entscheidungen
1. **Runtime-Load statt Editor-Import:** PNGs per `FileAccess.get_file_as_bytes`
   + `Image.load_png_from_buffer` + `generate_mipmaps` → `ImageTexture`. Gleiches
   Muster wie die prozeduralen Texturen, funktioniert im Template-Build ohne
   Importer, keine `.import`/`.godot`-Abhängigkeit. Fehlende Datei → `null` →
   prozeduraler Fallback bleibt erhalten.
2. **Geteilte Texturen:** ein Cache (`_tex_cache`) pro Dateiname; Materialien mit
   gleicher `tex_id` teilen sich dieselbe `ImageTexture` → **0 neue Draw Calls**,
   minimale State-Wechsel, ~wenige MB VRAM.
3. **Minimaler Repo-Speicher:** Colour 256² als adaptive 128-Farb-Palette **ohne
   Dithering** (kachelbar); wo das Original kleiner war, Original behalten.
   Normal von 256² auf **128²** (Lanczos) verkleinert. Gesamt **~391 KB** für 14
   Maps (hart geprüft < 420 KB, jede Datei < 70 KB).
4. **Systematisch, nicht selektiv:** `_upgrade_textures()` legt echte Albedo +
   Normal auf **alle natürlichen Oberflächen** (Straße, Gehweg, Boden, Gebäude,
   Holz, Metall, Vegetation, Rasen, Boot, Waffen). Fassaden behalten ihr
   Fenster-Albedo + Emission und bekommen nur die echte Normal-Map (Relief).
   POI-/Emissive-/Gore-/Humanoid-Materialien bleiben bewusst flach (Stil).
5. **iGPU-Gesetz unverändert:** keine neuen echten Lichter, kein GI/SSR/SDFGI/
   SSAO, keine GPU-Partikel, kein Render-Target. Textur-Filter linear + Mipmaps,
   2× MSAA / 4× Aniso wie gehabt.

## E. Lib-Vertrag (MatLib-Erweiterung)
- `const TEX_DIR := "res://assets/textures/"`, `var _tex_cache: Dictionary`.
- `_load_tex(file) -> ImageTexture` (gecacht, null bei fehlender Datei).
- `_apply_surface(mat_name, tex_id, tint, nstrength, uv)` (Albedo + Normal,
  tint moduliert Palette, uv = Weltmaß-Kachelung).
- `_upgrade_facade_normal(mat_name, tex_id, nstrength)` (nur Normal).
- `_upgrade_textures()` (systematische Mapping-Tabelle).
- `loaded_texture_count() -> int` (Test/Perf).

## F. Umsetzung und Verifikation
**Gebaut:** 14 CC0-PNGs unter `assets/textures/` (+ `CREDITS.md`), MatLib um
Runtime-Load + systematischen Surface-Upgrade erweitert.

**Verifikation (alle EXIT 0, kein SCRIPT ERROR):**
- `phase32_test`: **PASS, 12 Checks im 1. Lauf** (Dateien/Budget, Runtime-Load,
  13 Oberflächen texturiert, Auflösung 256/128, Vegetation, Fassaden, Sharing,
  Fallback, Stil-Materialien unberührt, iGPU-Gesetz, Welt-Integration).
- **Voll-Regression 32/32** (Smoke + Phase 2–32, Save vor jedem Test gelöscht).
- Welt-Smoke EXIT 0; `perf_probe` PHASE 32.

**Geometrie-Budget (perf_probe, 280 Chunks, sauberer Save):**
705 Surfaces · 43.564 Dreiecke · 366 Shapes · 120 MultiMesh · 83,1 MB RAM ·
2.271 Nodes — **identisch zu P31** (Δ ±0 Geometrie, RAM −0,2 MB). Der Upgrade
ist reiner Material-Qualitätssprung: **0 neue Draw Calls / 0 neue Nodes**,
14 geteilte CC0-Maps (~391 KB Repo, ~wenige MB VRAM).

## Quellen
- [1] andrewnakas/skate-base-cc0-pack (CC0-1.0, prozedurale kachelbare Texturen):
  https://github.com/andrewnakas/skate-base-cc0-pack
- [2] Poly Haven Concrete (CC0, verworfen wegen Größe) — zuujis-cc0 Mirror:
  https://github.com/zuujis-cc0/polyhaven-textures-concrete
- [3] OpenGameArt CC0 Textures (Übersicht freier kachelbarer Maps):
  https://opengameart.org/content/cc0-textures-1
- Lizenz: CC0 1.0 Universal (Repo-LICENSE via API geprüft). Keine Attribution
  nötig; Provenienz in `assets/textures/CREDITS.md`. GDScript 100 % eigen.
