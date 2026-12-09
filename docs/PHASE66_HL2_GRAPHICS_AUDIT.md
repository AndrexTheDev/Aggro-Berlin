# Phase 66 — HL2-Grafik-Mindestniveau-Audit (iGPU-Budget)

Stand: 2026-12-04 · Branch `arena/d40fa17d-aggro-berlin` · Vorgänger: Phase 53 (HL2-Look-Maßnahmen, gemerged-Phase-Serie #4), Phase 64 (Lipsync), Phase 65 (Gore-Overhaul).

**Frage des Audits:** Erreicht das Spiel das grafische Mindestniveau von Half-Life 2 (2004, Source-Engine) — *unter dem iGPU-Gesetz* (Intel UHD / AMD Vega, 8 GB DDR4, 60 FPS, 720p, GL Compatibility)?

**Technischer Feature-Abgleich: Die meisten gelisteten HL2-Bausteine sind vorhanden; daraus folgt noch kein visuell nachgewiesenes HL2-Mindestniveau.** Dieser Audit dokumentiert Renderer-/Material-/Effektfunktionen, aber keine repräsentative In-Game-Bildprüfung der Asset-Detailqualität, Proportionen, Beleuchtung, Clipping oder Lesbarkeit. Die Draw-Call-Orientierung wird außerdem überschritten (§6.1). Bis eine repräsentative Screenshot-/In-Game-Abnahme bestanden ist, bleibt „HL2-Mindestniveau erreicht“ eine offene Qualitätsannahme, keine bestätigte Bildqualitätsaussage.

## 1) Harte Grenzen (iGPU-Gesetz, unangetastet)

Aus `project.godot` — verbindlich für jeden Eintrag in dieser Datei:

| Grenze | Wert | Datei |
|---|---|---|
| Renderer | `gl_compatibility` (Desktop-GL 3.3 / ANGLE) | `project.godot` |
| Interne Auflösung | 1280×720 (Stretch „viewport") | `project.godot` |
| MSAA | 2× (`msaa_3d=1`), kein TAA, kein SSAA | `project.godot` |
| Anisotropisches Filter | 4× | `project.godot` |
| Schatten | 1 Direktes Licht, 2048²-Atlas, 2 Cascades, 16-bit | `project.godot`, `safehouse_builder.gd` |
| Schattenwerfer (Positions-Atlas) | 4, OmniLights ohne Schatten | `project.godot` |
| VRAM-Kompression | S3TC/BPTC an, ETC2/ASTC aus | `project.godot` |
| Render-Elemente | max. 8192 Elements, 16 Lichter | `project.godot` |
| Verboten (ERROR im Audit) | `hint_screen_texture` / `hint_depth_texture` (Backbuffer-Copy) | Shader-Prüfung |
| Verboten (Projekt-Konvention) | SSAO / SSIL / SDFGI / Volumetrisches Nebel / SSR / Clearcoat / TAA | Environment-Checks |

**Nicht verhandelbar:** jede Maßnahme, die diese Grenzen bricht, wird als *nicht umgesetzt* dokumentiert, nicht als Workaround.

## 2) Referenz: Was HL2 (2004) grafisch ausgeliefert hat

Quelle: Valve, "Shading in Valve's Source Engine" (2006), [Source Engine Features](https://developer.valvesoftware.com/wiki/Source_Engine_Features), [Phong materials](https://developer.valvesoftware.com/wiki/Phong_materials), [HL2 20th Anniversary](https://store.steampowered.com/news/app/220/view/6633333780228604001). HL2-Mindestniveau in Kernpunkten:

1. Per-Pixel-Beleuchtung mit Normal-Maps ("Bump Mapping"), Phong-artige spec mit Fresnel-Rim
2. Vorgebackene Lightmaps / Radiosity (artistische Beleuchtung, kein Echtzeit-GI)
3. HDR-Rendering + Bloom (Glow), Filmic-Tonemapping
4. Color-Correction-Grading (City-17-Kühle, entsättigt + kontrastreich)
5. Dichter Nebel/Luftperspektive am Horizont
6. Decals überall (Bullet Holes, Blut, Schmutz)
7. Detail-Texturen / Aniso-Filterung für Bodenflächen
8. MSAA-Kantenglättung
9. Wasser mit Wellen + Pseudo-Reflexion (Env-Map)
10. Emissive Flächen (Lampen, Neon, Fenster), die den Bloom auslösen

## 3) Audit-Matrix — HL2-Minimum vs. Ist-Zustand (Phase 66)

| # | HL2-Element | Ist-Zustand | Status | Nachweis |
|---|---|---|---|---|
| 1 | Per-Pixel-Licht + Normal-Maps | PBR (Albedo + Normal + Roughness, Metallic-Maps wo metallisch) auf Asphalt/Beton/Pflaster/Backstein/Putz/Holz/Gras/Metall — geteilt, mipmapped, aniso 4× | ✅ erfüllt (über HL2: volle PBR statt reinem Phong) | `scripts/core/mat_lib.gd` (`_upgrade_textures`, `_apply_pbr`, 512²), `tests/phase54_test.gd` |
| 2 | Lightmaps / Radiosity | **Nicht vorhanden** (kein Baker, prozedurale Welt, headless-CI nicht renderverifiziert). Annäherung: AO-/Roughness-Maps aus PBR-Sets, Vertex-AO-nahe Schattierung via `ambient_light`-Color (DayNight-Keys), emissive AO-Andeutung in Fassaden-Normal-Map (Nischen) | ⚠️ bewusst akzeptierte Restschuld — siehe §6.2 | `mat_lib.gd`, `day_night.gd` |
| 3 | HDR + Bloom | Filmic-Tonemapping; Glow an, Schwelle 1.05, Intensität 0.25, Bloom-Radius 0.06 (nur HDR-Emission > 1.05: Lampen/Neon/Fenster/Explosion) | ✅ erfüllt | `safehouse_builder.gd`, `day_night.gd`, phase54_test (`glow_enabled`, Schwelle ≤ 1.1) |
| 4 | Color Grading (City-17) | `adjustment_enabled`, **Saturation 1.08 / Contrast 1.12** (Phase 66 angewendet) — zuvor 1.06/1.08; der Phase-53-Plan versprach sat 1.10, was die Phase-35/45-Test-Decke (sat ≤ 1.1, kontrast ≤ 1.2) nur float-knapp streifte — daher 1.08/1.12 | ✅ erfüllt (mit Fix) | `day_night.gd`, phase54_test (≥ 1.05) |
| 5 | Nebel / Luftperspektive | Open World: Density 0.0042, Aerial 0.6; Safehouse: 0.012 / 0.3 (Innenraum bewusst dichter); Filmic + dunkler Boden-Hintergrund | ✅ erfüllt | `world.gd`, `safehouse_builder.gd`, phase54_test (Aerial ≥ 0.5) |
| 6 | Decals | Gore-Ring-Buffer (150, 1 Draw Call), Wand-Blutspritzer, Bleeder-Tropfen, **Bullet-Hole-Decals** (64er-MM, Splitter-Sprenkel), Blutpfützen | ✅ erfüllt (über HL2) | `gore.gd`, phase54_test |
| 7 | Detail / Aniso | 4× Aniso, lineare Mipmaps, PBR-Super-Tiles (Grass001/PavingStones001, Naht 0.00), Mikro-Korn-Overlay (Phase 44) | ✅ erfüllt | `project.godot`, `mat_lib.gd` |
| 8 | MSAA | 2× (Projektstand, iGPU-konform) | ✅ erfüllt (HL2-Äquivalent) | `project.godot` |
| 9 | Wasser | Eigener `water.gdshader`: 2 Vertex-Wellen (sync mit WaterLib-Auftrieb), Fresnel-Kante über Wellenhöhe, Normal-Kräuselung (gekachelt, 0.012 m), Crest-Glanz, Alpha-Tiefe ohne Depth-Buffer | ⚠️ **ohne Env-Map-Reflexion** — bewusst (Compatibility + iGPU; siehe §6.3) | `scripts/world/water.gdshader` |
| 10 | Emissive HDR | Späti-Neon (2.5), Straßenlaternen (3.0), Nachtfenster (1.6, DayNight 2-Hz) — alle > Glow-Schwelle → Bloom | ✅ erfüllt | `mat_lib.gd`, `day_night.gd` |
| + | Sonnen-Bloom (Halbmond) | `sun_angle_max 8.0`, `sun_curve 0.06` (Phase 34) | ✅ erfüllt | `day_night.gd` |
| + | Mündungsfeuer-Licht | OmniLight-Pool (2), warm, 0.07 s, Reichweite 3.5 m, keine Schatten | ✅ erfüllt | `gore.gd` (`flash_muzzle`), `weapon_system.gd` |
| + | Gesichter (HL2-Äquivalent Alyx-Mimik) | 4 Morph-Targets (boca/sorriso/sobrancelha/franze), Visme-Lipsync (P64), Expression-Sets, Death-Faces | ✅ über HL2 (HL2 Alyx: starr) | `glb_humanoid_rig.gd` |
| + | Gore-Dynamik | Streaks/Sprays/Gibs/Bone-Stubs/BLEEDER-Spur (Phase 65) | ✅ über HL2 | `gore.gd`, `phase65_test.gd` |
| + | Schattenqualität | 2 Cascades, 2048², `blend_splits=false`, weicher Filter „Very Low" | ✅ erfüllt (iGPU-Grenze) | `project.godot` |
| − | Radiosity-Normal-Mapping auf Charakteren | GLB-Gesichter ohne AO/Lightmap-Baking; Lese-Hilfe über PBR-Normal + Face-Blendshapes | ⚠️ Restschuld (mit §6.2) | — |

**Technische Feature-Abdeckung? Überwiegend ja; visuelle Mindestqualität nicht abgenommen.** Kein HL2-2004-Kernfeature fehlt undokumentiert; Lightmaps, Wasserreflexion, Draw-Call-Orientierung und Asset-Detail-/Bildqualität bleiben offen bzw. begründet eingeschränkt. Die qualitative Freigabe erfordert repräsentative In-Game-Aufnahmen.

## 4) In diesem Audit geschlossene Lücke

**Gap:** Der Phase-53-Maßnahmenplan (docs/PHASE53_FACE_GORE_HL2_RESEARCH.md, §3) versprach *Saturation 1.10 / Contrast 1.12* (City-17-Kühle). Der Code trug jedoch bis Phase 66 nur **1.06 / 1.08** (Kommentar „Phase 35"), weil `day_night.gd` beim Setup die Werte hart setzt und nie auf die P53-Werte angehoben wurde. Die Phase-54-Testschwelle (Saturation ≥ 1.05) blieb grün — der Drift fiel durch das Raster.

**Fix (Phase 66):** `scripts/world/day_night.gd` — `adjustment_saturation = 1.08`, `adjustment_contrast = 1.12`. Hinweis: Der erste Fix-Versuch nutzte sat 1.10 (P53-Buchwert) — die Phase-35/45-Guardrails (`sat > 1.1` bzw. `contrast > 1.2`) schlugen wegen float32-Repräsentation (1.10f32 > 1.1) fehl; CI rot, zurückgenommen auf 1.08. phase54_test-Schwelle (Sat ≥ 1.05) bleibt erfüllt. Kein neuer Pass, keine neuen Kosten (Color-Adjustment ist ein Fragment-Op, iGPU-neutral).

## 5) iGPU-Budget-Bilanz (Draw Calls & MB)

### 5.1 Gemessene Werte (CI `perf_probe`, Annotation, Phase 65-Stand)

Volle Welt, Phase-36-Szenario, headless:

| Metrik | Phase 28 (vor Skins) | Phase 36 (jetzt) |
|---|---|---|
| Mesh-Instanzen | 534 | 560 |
| Surfaces (≈ Draw-Call-Obergrenze) | 620 | **651** |
| Dreiecke | 262.580 | 266.932 |
| CollisionShapes | 275 | 374 |
| MultiMesh-Instanzen | 120 | 120 |
| RAM | 152,6 MB | 154,4 MB |
| Nodes | 2301 | 2449 |

Baseline (Phase-12-Deko aus, `p11`-Lauf): 620 Surfaces.

**Einordnung:** Die Projekt-Notiz in `project.godot` (MSAA-Kommentar) nennt *„<500 Draw Calls"* als iGPU-Orientierung. **Das ist aktuell überschritten (651).** Honest statement: iGPU (UHD 620) fühlt sich hier nicht mehr verlässlich nach 60 FPS an — *nicht lokal gemessen; gefühlte Performance ist Sache des Spieltests (Nutzer), CI kann nur Struktur/Budget zählen.*

### 5.2 Kosten der HL2-typischen Maßnahmen (pro Feature)

| Maßnahme | GPU-Kosten | Draw Calls | iGPU-Verdikt |
|---|---|---|---|
| Glow (HDR-Bloom) | 1 Fullscreen-Pass (Mip-Chain, Blur der HDR-Emission) | 0 | ✅ bei 720p tragbar (nur >1.05-Emission) |
| Color-Adjustment | ~0 (Fragment-Op) | 0 | ✅ |
| 2 Cascades / 2048² Directional | Shadow-Map-Pass auf Caster | 0 | ✅ (Projekt-Minimum) |
| PBR-Materialien (geteilt) | Standard-Shader, kein Custom | 0 | ✅ (geteilte Materialien = keine VAO-Wechsel) |
| Anisotropisches Filter 4× | Textur-Fetch-Kosten | 0 | ✅ |
| Filmic-Tonemap | Fragment-Op | 0 | ✅ |
| Gore-Decals/Streaks/Gibs | MultiMesh (1 MM + Partikel) | +1–2 je System | ✅ gedeckelt (48/8/24/14/24) |
| Bullet-Decals | 1 MM, 64er Ring | +1 | ✅ |
| OmniLight-Pool (Mündungsfeuer) | 2 Lichter, kein Schatten | +2 Lichter | ✅ (unter 16-Light-Limit) |
| Muskel-2048-Schatten + 2 Cascades | wie oben | 0 | ✅ |
| Wasser-Vertexwellen | 2× Wave-Sample im Vertex | 0 | ✅ |
| ProceduralSky | Fullscreen-Gradient+Noise | 1 | ✅ |

### 5.3 Was wir dazu **nicht** tun dürfen (und nicht tun)

Screen-Space-Effekte (SSAO/SSIL/SSR), Volumetrisches Nebel, SDFGI, Clearcoat, TAA, Upscaling-Temporale Methoden, `hint_screen_texture`/`hint_depth_texture`, Custom Rim-/Fresnel-Shader — **alle verboten/aus** und per Audit `audit_materials_and_shaders.gd` als ERROR gemeldet, falls sie auftauchen.

## 6) Bewusst akzeptierte Lücken (mit Grund)

### 6.1 Draw Calls über iGPU-Orientierung (651 vs. <500)

**Ist-Zustand:** Welt-Surfaces 651 (perf_probe). Zero-Cost-Forderungen an die Hardware erfüllt (keine Post-Prozesse), aber die sheer Instancing-Zahl ist hoch.

**Warum kein Schnellfix in dieser Phase:** Surface-Reduktion erfordert Strukturentscheidungen (Static-Batching für Straßenlaternen/Ampeln/Schilder, MultiMesh für Wiederholprops, stärkere LOD1-Merge-Pflicht) — alles Verhalten der Welt-Streaming-Pipeline, die nur im Spieltest verifizierbar ist. **Kein Ratefix unter Zeitdruck.**

**Empfehlung (nächste Phase):** (a) MultiMesh für Straßen-Wiederholprops (Laternen/Ampeln/Mülltonnen/Schilder, Messpunkt perf_probe), Ziel ≤ 550, (b) LOD1-Pflicht ab 120 m für Nicht-Kollisions-Props, (c) opt-in "Render-Budget"-Warnung in `validate` (Surfaces > 600 → WARN mit Top-10-Kinds).

### 6.2 Keine gebackenen Lightmaps / Radiosity

Source-„Lightmass“ gibt es nicht; Godot-Lightmap-Baker ist headless/CI-inkompatibel (GPU-Render erforderlich). Annäherung: PBR-AO-/Roughness-Maps (512², geteilt), Ambient-Color je Tageszeit (DayNight), Emissive-AO-Andeutung in Fassaden-Normal-Maps (Fenster-Nischen). **Wirkung:** Schattenkanten und Kontakt-Schattierung wirken weicher als HL2, aber ohne die "gemalte" Radiosity-Tiefe. Akzeptiert — iGPU-Gesetz schlägt Ästhetik.

### 6.3 Wasser ohne Echtzeit-Reflexion

`water.gdshader` reflektiert den Himmel nicht per Env-Map/ReflectionProbe (Backbuffer-Copy verboten, ReflectionProbe teuer in Compatibility bei 720p). Stattdessen: Wellenhöhen-Fresnel-Kante, Crest-Aufhellung, Sonnenfunkeln (`pow(r1*r2, 8)`), NORMAL_MAP-Kräuselung. **Wirkung:** kein Spiegelbild von Gebäuden/Booten auf der Spree — kennzeichnendes HL2-Feature fehlt. Akzeptiert, kostet 0 Draw Calls. Falls später gewünscht: ReflectionProbe mit 128px-Resolution, nur am Fluss, LOD-gebunden, gemessen per perf_probe.

### 6.4 Charakter-AO / Rim

GLB-Humanoids tragen kein baked AO; der HL2-„Alyx-Rim“ (Fresnel-Akzent) ist nicht als Custom-Shader portiert. Ersatz: PBR-Normal (Fabric001, P44) + 4× Aniso + Face-Blendshapes. **Akzeptiert** (iGPU + Kopfgeld-Scope).

### 6.5 Soft Particles

Nicht möglich (bräuchte Depth-Textur — Projekt-Verbot). Blut/Rauch-Sprites schneiden bei Bodenkontakt scharf — wie HL2-PC-Version ohne HDR, akzeptiert.

## 7) iGPU-Mindest-Checkliste für zukünftige PRs

- [ ] Kein neues Post-Process ohne Budget-Zeile in diesem Doc (Kosten, Draw Calls, Verdict)
- [ ] Kein Shader mit `hint_screen_texture`/`hint_depth_texture`
- [ ] Kein neues OmniLight mit Schatten (Positions-Atlas: max 4)
- [ ] perf_probe-Vergleich dokumentiert (Surfaces ≤ aktueller Basis -10 ODER Begründung)
- [ ] phase54_test (Glow/Fog/Aerial ≥ 0.5 / Adjustment ≥ 1.05 / iGPU-Gesetz) grün
- [ ] audit_materials_and_shaders grün (iGPU-Gesetz = ERROR)
- [ ] Feel-Verdict vom Nutzer (kein Selbst-Verdikt)

## 8) Verifikation

| Test | Was er abdeckt | Status |
|---|---|---|
| `tests/phase54_test.gd` (CI-Slice f) | Glow an, Schwelle ≤ 1.1, Fog Aerial ≥ 0.5, Adjustment Saturation ≥ 1.05, SSAO/SSIL/SDFGI/Volumetric `false` | grün (CI 47800911929, nach Phase 66) |
| `tests/phase65_test.gd` (CI-Slice f) | Gore-Systeme & Budgets (Draw-Call-neutral: 1 MM/System) | grün (CI 47800911929) |
| `tests/audit_materials_and_shaders.gd` | iGPU-Gesetz als ERROR-Regel; Unused Assets; Uniform/Set-Vertrag | grün (CI `audit`-Job, 47800911929) |
| CI `perf_probe` | Surfaces/Meshes/Dreiecke/RAM als Annotation | grün (651 Surfaces — §6.1) |
| `tests/perf_probe.tscn` | Draw-Call-Obergrenze | dokumentiert, kein Gate |

Lokal galt: *kein* godot/gdlint im Repo-Sandbox — Verifikation läuft ausschließlich über CI (Headless, `ubuntu-latest`, Godot 4.7.2).

## 9) Zusammenfassung für den Nutzer

**HL2-Mindestniveau: visuell noch nicht bestätigt.** Technische Bausteine wie Glow/Nebel/Grading/Decals/PBR/Aniso/MSAA/Shadow-Maps/Emission sind dokumentiert; animierte Gesichter und Gore sind zusätzliche Systeme. Lightmaps, Wasserreflexion, die überschrittene Draw-Call-Orientierung und die sichtbare Asset-Detailqualität bleiben offen. Die Entscheidung erfordert In-Game-Aufnahmen und Spieltest; Code-/Headless-Audits allein können sie nicht treffen.
