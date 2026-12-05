# Phase 34 — Realismus-Push (Recherche & Umsetzung)

**Auftrag (2026-12-05):** „Rescherschiere realistischer aussehende assets. ZB keine
Blocky menschen. Nimm außerdem auch unbedingt benötigte .PNG Dateien mit ins repo
auf. Außerdem rescherschiere nach weiteren kleinen freien Komponenten um die
Grafik drastisch zu verbessern. Nimm alles nötige fest ins repo auf. Achte nur
darauf das das repo immer innerhalb seiner Richtlinien für maximale Größe bleibt.
alles systematisch"

**Ergebnis:** scan-basierte **PBR-Texturen** (Albedo + Normal + **Roughness**
[+ Metallic]) für die 5 Hauptflächen + **realistische, nicht-blockige Menschen**
(4 Scitizia-Varianten mit PNG-Textur) für die Crowd + Himmel-Politur. Alles fest
im Repo, **Assets 2,40 MiB** (Plattform-Limit ~128 MB), Voll-Regression **34/34**.

---

## A — Analyse / Ausgangslage
- **Blocky-Menschen abgelehnt:** Die Phase-33-Crowd nutzte eine Kenney-Blocky-Figur
  (`human.glb`, Vertex-Color-Boxen). Der Auftrag verlangt ausdrücklich realistischere,
  **nicht-blockige** Menschen.
- **Phase 32/33 Stand:** Echte CC0-Albedo+Normal-Maps (14 PNGs, 391 KB) und
  Low-Poly-GLBs (8 Modelle, 825 KB). Es fehlten **Roughness/Metallic** (Glanz) und
  realistische Menschen.
- **Repo-Baseline:** 289 Dateien / 3,21 MiB. Viel Spielraum, aber hartes
  Asset-Budget gesetzt und in Tests verankert (Assets < 4 MiB).
- **iGPU-Gesetz (Intel UHD 620):** keine GI/SSR/SDFGI/SSAO/GPU-Partikel/neuen echten
  Lichter. PBR-Maps und Textur-Meshes sind erlaubt (kein Post-Prozess, keine Lichter).

## B — Recherche / Quellen
- **Quaternius-Lizenzfalle:** `quaternius.com/license.html` = **QAL v1.0 (28.08.2026)**,
  §3a verbietet Roh-Redistribution. → **keine neuen Quaternius-Assets**; bereits
  importierte CC0-Kopien (P33) bleiben gültig. Quelle: gridline#6 (GitHub Issue).
- **Menschen-Kandidaten:**
  - `kayquer/scitizia-pessoas-64` — **CC0-1.0** (LICENSE-Datei belegt), 55 GLBs,
    durchgehendes Skinned-Mesh (~1,0–1,8k Tris), 19-Bone-Rig, **256×512-PNG-Textur**,
    10 Clips, 24 Crowd-Varianten. Retro-Pixel-Look, aber **nicht blocky**. ✅ gewählt.
  - `hirodefi/lowpolyrealrigs` — Generator, Lizenz `None` (nur MIT-Adaption genannt),
    keine Texturen. ❌ Lizenz unklar.
  - Gobkit Free Pack Vol.1 (CC0, 8 Charaktere + Atlas) — brauchbar, aber Scitizia
    bietet mehr Crowd-Varianten + eingebettete Textur. Alternative.
  - Grab3D/Meshy-Realistik (12–13 MB, 131k+ Tris) — ❌ zu schwer für iGPU/Budget.
- **Textur-Kandidaten:**
  - `itz019/tls-textures` — ambientCG-**CC0**-Mirror, scan-basierte PBR-Maps
    (Color/NormalGL/Roughness/Metalness). Originale 1–2 MB/Map → **downscalen**. ✅ gewählt.
  - ambientCG / Poly Haven — beide CC0, kostenlose API, Redistribution erlaubt.
  - freePBR.com — ❌ nicht CC0 (kommerziell, keine Redistribution). Mixamo — ❌ Roh-Redistribution verboten.

## C — Auswahl / Entscheidung
- **PBR (5 Sets):** asphalt, concrete, brick, plaster, metal. Je Albedo 256²,
  Normal 128², Roughness 128², metal zusätzlich Metallic 128². **16 PNGs, 651 KB.**
  Roughness/Metallic = der drastische Glanz-Sprung; Normal 128² hält die
  Phase-32-iGPU-Auflösung und spart Speicher.
- **Menschen (4 Varianten):** Scitizia `multidao_01..04` (Mann/Frau/älterer Mann/
  ältere Frau). **Animationen gestrippt** (Crowd driftet prozedural) → je ~165–179 KB,
  **695 KB** gesamt. Eingebettete 256×512-PNG-Textur bleibt (realistisch, self-contained).
- **Himmel:** schärfere Sonnenscheibe (`sun_angle_max` 30→8, `sun_curve` 0.1→0.06),
  besserer Boden-Horizont. Rein visuell, kein neues Licht/Post-Prozess → iGPU-sicher.
- **Bewusst verworfen:** Glow/Bloom/SSAO (iGPU-Gesetz), schwere Realistik-Modelle,
  neue Quaternius-Dateien (QAL), Cloud-Shader (Risiko).

## D — Umsetzung / Integration
- **`MatLib`** (`scripts/core/mat_lib.gd`): `PBR_DIR`, `_load_pbr` (eigener Cache-Key
  `pbr/…`), `_apply_pbr` (Albedo+Normal+Roughness[+Metallic], Skalare=1.0).
  `_upgrade_textures` stellt asphalt/concrete/brick/plaster/metal + park_path auf PBR.
- **`SkinLib`** (`scripts/core/skin_lib.gd`): `_get_textured_human` (UV+Textur bleiben,
  Vertex-Colors aus Textur gebacken, Normalisierung 1.8 m), `get_human_variants`
  (4 Varianten), `get_human_skin` → Variante 0. Fahrzeuge/Waffen unverändert.
- **`CrowdSystem`** (`scripts/world/crowd_system.gd`): eine MultiMeshInstance pro
  Variante (1 Draw Call/Variante), Round-Robin-Verteilung, `_mm` = Variante 0
  (Test-Kompat), `get_count`/`get_instance_total`/`get_variant_count`. Fallback: Box-Humanoid.
- **`DayNight`** (`scripts/world/day_night.gd`): Himmel-Politur in `_setup_sky`.
- **Assets:** `assets/textures/pbr/` (16 PNGs + CREDITS), `assets/models/characters/`
  (human.glb ersetzt + crowd_1/2/3.glb, CREDITS aktualisiert).
- **Toolchain:** `.cache/fetch_pbr.py` (Blob-API + Pillow-Downscale),
  `.cache/strip_glb_anim.py` (GLB-Animations-Strip, kompakter BIN-Chunk).

## E — Verifikation / Tests
- **`tests/phase34_test.gd/.tscn` — 12 Checks, PASS:** PBR-Dateien/Budget,
  Roughness (5 Flächen), Metallic (Metall), 4 Menschen-Varianten (Textur+UV),
  Realismus (~1,2k Tris, 1.8 m, 256×512), keine Blocky-Menschen, Crowd-Varianten
  (4, Instanz-Summe konsistent), Animations-Strip (<200 KB), Repo-Budget (<4 MiB),
  Himmel (sun_angle_max ≤ 10), iGPU-Gesetz.
- **Legitime Test-Updates (Feature-Evolution, dokumentiert):**
  - `phase33`: Budget 8→**11 GLBs**, Summe 900→**1.600 KB**; `loaded_model_count` 8→**11**.
  - `phase32`: Lade-Zähler `==14`→`>=14` (PBR kommt hinzu); Normal bleibt 128²,
    concrete/park_path teilen jetzt die PBR-Beton-Albedo (Sharing-Invariante bleibt).
  - `phase31`: Crowd-Konsistenz `mm.instance_count==get_count`→`get_instance_total()==get_count`.
- **Voll-Regression 34/34 PASS** (Smoke + phase2–34), Welt-Smoke EXIT 0, keine
  SCRIPT ERRORs. (phase14 einmal flaky im Batch, besteht isoliert — unrelated.)
- **perf_probe (PHASE 34) EXIT 0:** Surfaces **700** · Tris **218.288** · Shapes **366** ·
  MultiMesh **120** · RAM **86,9 MB** · Nodes **2.259** · 280 Chunks.
  P34-Print: 5 PBR-Flächen, PBR 650,8 KB + Menschen 695,2 KB, 4 realist. Varianten.

## F — Ergebnis / Budget
- **Δ P33→P34:** Surfaces **+3** (697→700, 3 zusätzliche Crowd-Varianten-MMIs),
  Tris **+134.880** (83.408→218.288, realistische ~1,2k-Tri-Menschen × 120 statt
  Blocky-Boxen — bewusst, iGPU-tauglich bei nur 4 Crowd-Draw-Calls), Shapes **±0**,
  RAM **+3,0 MB** (83,9→86,9), Nodes **+3** (2.256→2.259), Chunks **±0**.
- **Repo-Footprint:** Assets **2,40 MiB** (PBR 651 KB + Menschen 695 KB + Phase-32/33
  Rest). Gesamt-Repo ~5,3 MiB / ~300 Dateien — weit unter dem Plattform-Limit
  (~128 MB / 10.000 Dateien). Hartes Budget in Tests verankert (Assets < 4 MiB,
  PBR < 800 KB, Crowd-GLB < 200 KB, Modell-Summe < 1.600 KB).
- **Akzeptanz erfüllt:** (a) realistische, nicht-blockige Menschen ✅, (b) benötigte
  PNGs fest im Repo (PBR-Maps + eingebettete Menschen-Texturen) ✅, (c) weitere
  kleine freie Komponenten (ambientCG-PBR + Scitizia + Himmel) ✅, (d) alles fest
  committet ✅, (e) innerhalb Größenrichtlinien ✅, (f) systematisch (A–F, Tests, Doku) ✅.

## Quellen
- ambientCG (CC0 1.0): https://ambientcg.com · https://docs.ambientcg.com/license
- PBR-Mirror: https://github.com/itz019/tls-textures (README „Source: ambientCG, CC0 1.0")
- Scitizia-Menschen (CC0 1.0): https://github.com/kayquer/scitizia-pessoas-64 ·
  https://kkyqr.itch.io/scitizia-people (LICENSE-Datei = CC0 1.0 Universal)
- Quaternius QAL v1.0 (Redistribution-Verbot, Grund für Verzicht auf neue Assets):
  https://quaternius.com/license.html · https://github.com/artsaraiva/gridline/issues/6
- Verworfen: freePBR.com (nicht CC0), Mixamo (keine Roh-Redistribution),
  Grab3D/Meshy (zu schwer), hirodefi/lowpolyrealrigs (Lizenz unklar).
