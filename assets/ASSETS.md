# ASSETS.md — Asset-Bestand, Budget & Research-Protokoll (verbindlich)

Status: **2026-12-07**. GitHub-Repo `AndrexTheDev/Aggro-Berlin`,
Branch `arena/d40fa17d-aggro-berlin`. Diese Datei ist die zentrale,
achhaltige Budget-/Lizenz-Policy: **kein Asset landet ohne sie hier.**

## 1) GitHub-Speicherbudget (harte Zahlen)

| Größe | Wert | Quelle |
|---|---|---|
| Tracked Working-Tree (heute) | **32 MB**, 412 Dateien | `git ls-files` |
| GitHub-Repo-Größe (API) | **~9 MB** | `gh api repos/…` (`.size`) |
| Größte Datei | **7.8 MB** (Downtown GLB) | `git ls-files -z \| xargs du` |
| GitHub Dateilimit (hard) | **100 MB** → Push-Block | GitHub Docs |
| GitHub Dateilimit (warn) | **50 MB** | GitHub Docs |
| Repo-Größe (Empfehlung) | < **1 GB** (hart ~5 GB) | GitHub Docs |

**Policy (verbindlich):**
1. Zielgröße des Gesamtprojekts **< 1 GB** — das ganze Spiel + alle
   künftig hinzukommenden Assets müssen dort hineinpassen (GitHub-
   Repo-Empfehlung, Stand 2026-12-07 vom Owner angehoben; hart < 2 GB).
2. Einzelne Dateien **≤ 5 MB** (weiche Grenze, Review). > 25 MB nur mit
   ausdrücklicher Freigabe + `git lfs track`. **> 95 MB ist verboten.**
3. Binär-Formate klein halten: GLB self-contained (keine externen
   Texturen), PNG palette/optimiert, PBR ≤ 512², Audio ≤ 22 kHz mono OGG.
4. **Git LFS aktuell NICHT aktiv** (schadet CI-Cache und verteuert jeden
   Push/Pull). Umstellung ab dem ersten, das ohne LFS kippt (> 25 MB):
   `git lfs install && git lfs track "*.glb" "*.png" "*.ogg"` + einmalig
   `git add .gitattributes` — in demselben Commit wie das Asset.
5. `git gc` bleibt sauber: keine grossen Work-in-Progress-Blobs ins Repo
   (gestrippte GLBs: Animationen vorher entfernen — Muster in
   `assets/models/CREDITS.md`).
6. CI importiert `assets/**` (Content-Hash-Cache). Geänderte Assets
   invalidieren den Cache — spart CI, erzwingt kleine Assets.

## 2) Bestand (2026-12-07)

### 3D-Modelle — `assets/models/` (23 GLBs, ~23 MB) — **CC0-1.0**
Fahrzeuge (Sedan/Polizei/Taxi/SUV/Sport), Menschen (8 Scitizia-Texturen,
Phase 34/36), Waffen (Pistole/SMG/Shotgun/Rifle). Provenienz &
Import-Anpassungen: `assets/models/CREDITS.md`. Laufzeit-Ladung via
`SkinLib` (GLTFDocument, merged → 1 Draw Call, Normalisierung auf
Spielmaße). **Kein Editor-Import nötig**; fehlende Dateien fallen auf
prozedurale Meshes zurück.

### Texturen — `assets/textures/` (6 Maps nach Phase-50-Bereinigung) + `textures/pbr/` (34 Maps) — **CC0-1.0**
**2026-12-07 Audit:** alle 34 PNGs quantitativ geprüft (Größe, Modi, Wrap-Naht).
6 PBR-Maps per **Super-Tile** (2×2 gespiegelt, Naht exakt 0.0) nahtlos gemacht:
`metal_r`, `metal_m`, `plaster_r`, `concrete_r`, `wood_ao`, `wood_n`
(Supertile 1024² → exakter 2×-Rollover auf 512² = 409 KB, Naht 35.7→7.4).
`grass_c`-Supertile verworfen (145 KB > Phase-32-Cap 130 KB/Datei) —
Naht 35.8 (Vegetations-Tint); Datei in **Phase 50 (2026-12-08) entfernt**
(wie 9 weitere unbenutzte Root-Maps; `docs/TEXTURE_SEAMS_2026-12.md`).
Tool: `tools/make_seamless.py`. Research-Doku: `docs/ASSET_RESEARCH_2026-12.md`.
Phase-32-Basis-Sets (color/normal, 256/128²) + PBR-Sets (albedo 512²,
normal 512², rough/metal 256², AO nur Holz). Herkunft: `CREDITS.md` je
ordner. Laufzeit-Ladung via `MatLib` (`FileAccess` → `ImageTexture`,
geteilte Materialien, 0 neue Draw Calls).

### Fonts — `assets/fonts/` — **OFL-1.1** (NEU, diese Runde)
`Rubik-Regular.ttf` (128 KB), `Rubik-Bold.ttf` (129 KB), Lizenz:
`Rubik-OFL.txt`. Quelle: `googlefonts/rubik` (GitHub, OFL). Projekt-
Default-Theme `assets/ui/theme_kiez.tres` → gesamte Control-UI rendert
ab jetzt Rubik statt Engine-Font; Buttons betont (Rubik-Bold).
Provenienz: `assets/fonts/CREDITS.md`.

### Modelle — `assets/models/buildings/` — **CC0-1.0** (NEU, Phase 42)
3 Quaternius-Downtown-City-Megakit-GLBs (`q-downtown-building-large-2`,
`q-downtown-building-medium-2-001`, `q-downtown-building-small-1`; **~20 MB**).
Provenienz: `assets/models/CREDITS.md`. Verdrahtet in `DowntownCluster`
(`scripts/world/downtown_cluster.gd`) — Gruppe um das prozedurale
Potsdamer-Platz-Wahrzeichen (LOD0), `world_streamer._add_landmarks`.
Kollision: BoxShape3D pro Gebäude; sichtbar nur im Potsdamer-Platz-Chunk.

### Modelle — `assets/models/nature/` — **CC0-1.0** (NEU, Phase 42)
3 Quaternius-150-Low-Poly-Nature-Models (`q-nature150-pinetree-1`,
`q-nature150-commontree-1`, `q-nature150-bush-1`; ~314 KB). Provenienz:
`assets/models/CREDITS.md` (Phase 42). Verdrahtet in `VegetationLib`
(→ MultiMesh: Wald/Park/Büsche; Farben als Vertex-Colors gebacken,
prozedurale Meshes bleiben Fallback). Keine externen URIs verifiziert.

### Modelle — `assets/models/loot/` — **CC0-1.0** (Phase 73, bereinigt 2026-12-07)
37 KayKit-GLBs (Loot-Container und Versteck-Möbel; **1,93 MB**, größte
Datei 0,26 MB). Provenienz, SHA-256 und Import-Anpassungen:
`assets/models/loot/CREDITS.md`. Verdrahtet in `LootLib`
(`CONTAINERS.model` → `LootContainer`) und `SafehouseLib`/`SafehouseInterior`
— Laufzeit-Ladung via `SkinLib` (`GLTFDocument`), fehlende Datei →
prozedurale Box.
**Bereinigung 2026-12-07 (Audit „toter Speicher“):** 31 GLBs ohne Code-Referenz
gelöscht (68 → 37 Dateien, 3,93 → 1,93 MB). Die Liste steht in
`assets/models/loot/CREDITS.md`; `tests/audit_materials_and_shaders.gd` prüft
die Referenzpflicht für jede Datei unter `assets/`.

### UI-Icons — `assets/ui/icons/` — **CC0-1.0** (NEU, Phase 42)
10 gemalte Icons (`goto`, `progress`, `talk`, `chat`, `journal`, `upgrade`,
`police`, `day`, `night`, `health`; ~44 KB), Provenienz: `assets/ui/icons/CREDITS.md`.
Verdrahtet in Pause-Tabs (goto→Karte, progress→Statistik), „Mission Passed"-
Overlay (progress), Wanted-HUD (police), KiezFon (talk-Header; day/night swappt
an der Uhr je nach Spielzeit) und Berlin-Vollkarte (police→Polizei-POI,
health→Klinik-POI, goto→Auftragsziel-Pin; Legende zieht mit). Geladen via `UIIcons`
(`scripts/ui/ui_icons.gd`, gecacht, fehlende Datei → Text-Fallback).

### Icon — `icon.svg` (Projekt-intern)
SVG, 128², „SPREE SANDBOX"-Nachtskyeline. Kein Fremdbezug, keine
Fremdrechte — frei im Projekt verwendbar.

### Audio — **keine Fremdassets (bewusst)**
`SoundLib` (Phase 38) synthetisiert alle 17 Clips prozedural (HL2-Stil,
22050 Hz mono) und die Musik-Schichtung prozedural — **kein
Musik-/FX-Fremdaudio im Repo**, Null Lizenz-Risiko, Null Speicher.
Research (2026-12-07, GitHub-Such-API `audio cc0` / `opengameart cc0`):
Treffer waren Tool-Repos/Individual-Packs ohne verwertbare
Spielmusik — nichts aufgenommen. Falls später ein Soundtrack gewünscht
ist: nur CC0/OFL-kompatible, selbst-hostbare Quellen mit Lizenzdatei
imporieren (Feld "Musik" in dieser Datei ergänzen).

### Himmel / Atmosphäre — **keine HDRI (bewusst)**
Der Tag/Nacht-Zyklus (Phase 10) steuert Himmel, Sonne, Nebel und Licht
dynamisch; eine statische HDRI-Kulisse würde dem widersprechen.
Ergebnis: kein HDRI-Import (spart 2–10 MB und widerspricht dem Look).

## 3) Research-Protokoll (laufende Log-Einträge)


| Kategorie | Kandidaten (GitHub-API, Lizenz via `gh api`) | Entscheidung |
|---|---|---|
| UI-Font | `googlefonts/rubik` (**OFL-1.1**), `googlefonts/Bungee` (**OFL-1.1**), `google/fonts` | **Rubik genommen** (lesbar bei 14–16 px, Latin-Ext, statische v2-TTFs, 2×128 KB). Bungee als spätere Display-Variante dokumentiert (1-Zeilen-Theme). |
| Audio-SFX/Musik | `iterami/AudioEditor.htm` (Tool), `mshark1/audio-mcp-assets` (CC0, Testsignale), `OmniTender-Systems/game-audio-assets` (keine klare Lizenz) | **Nichts aufgenommen** — SoundLib bleibt (s. o.). |
| 3D-Modelle | `Touhid-HZ/shooter-asset-library` (CC0-Repack, Bestand), `kayquer/scitizia-pessoas-64` (CC0, Bestand), Quaternius (Bestand) | Keine Neuzugänge — Bestand deckt alle gameplay-relevanten Klassen (Autos/Menschen/Waffen); Lücke: keine (prozedural für Rest). |
| HDRI/Sky | ambientCG-Mirrors | **Abgelehnt** — DayNight-Konflikt, Speicher. |
| Lizenz-Fallen | Doku-Hinweise Phases 12–20 (CREDITS/README) | Unverändert gültig: **nie** Quaternius-Neu-Importe ohne Lizenzreview (QAL v1.0 verbietet Raw-Redistribution), keine CC-BY-NC/GPL/SA-Assets. |

### Ergänzung 2026-12-07 — „zusätzliche Assets im Detail" (Phase 42)

| Kategorie | Ergebnis (GitHub-API, Lizenz direkt geprüft) | Entscheidung |
|---|---|---|
| Motorrad-GLB (Kiez-Bike Phase 16/24) | `Touhid-HZ/shooter-asset-library` hat KEINE Bikes; `britzl/sample-kenney-watercraft` MIT aber nur 1 Schiff; keine anderen lizenzklaren Treffer | **Abgelehnt** — Phase-16-Bike bleibt prozedural + Rubik-UI |
| Boot/Schiff-GLBs (Phase 35 Spree) | Kenney „Watercraft" im CC0-Repack referenziert externe `Textures/colormap.png` — **fehlt im Repack** (gleicher Defekt wie k-cars, Phase 33 verworfen); `iwenzhou/kenney` (CC0, 2016) ohne Watercraft/Colormap | **Abgelehnt** — Spree-Boote bleiben prozedural (SandboxBoat), Dokumentiert in den Modell-CREDITS |
| Heli-/Plane-GLB (Phase 17/24) | Keine lizenzklaren Treffer (CC0/MIT, self-contained) via GitHub-Suche | **Abgelehnt** — PoliceHeli bleibt prozedural |
| VFX-Particle-Sprites (Smoke/Sparks) | Keine verwertbaren CC0-Sprite-Packs auf den freigegebenen Hosts (Suche „particle/smoke/explosion sprites" leer) | **Engine-Lösung**: `gore.gd` erzeugt ein weiches radiales Sprite zur Laufzeit (smoothstep-Gradient) — weiche Blut/Funken/Rauch-Partikel ohne Datei, 0 KB; dokumentiert hier |

### Round-2 2026-12-07 — Grafische Aufstufung (Phase 42, Real Assets)

| Quaternius `q-downtown-building-large-2` / `building-medium-2-001` / `building-small-1` | self-contained ✔ (mit echten Bytes verifiziert: keine externen URIs; 15–19 eingebettete Texturen à 3,6–4,3 MB; 18k/26k/45k Tris) | **ÜBERNOMMEN** (User JA, 2026-12-07): 3 Tower um POTSDAMER_PLATZ, `DowntownCluster` LOD0, +20 MB. Hinweis: die frühere „self-contained ✔“-Notiz stammte aus einem 0-Byte-Contents-API-Download (>1 MB ⇒ `encoding=none`) — komplett neu verifiziert (CREDITS.md) |
| ambientCG „Facade“ (`zuujis-cc0/ambientcg-materials-facade`, 1K-JPG, CC0 Legal Code geprüft, ~0,8–1,0 MB pro Set) | ✔ | **Abgelehnt** — Emission-Fenstergrid der originalen ambientCG-Mats passt nicht zur Berlin-Altbau-Nachtfensterlogik (MatLib: Albedo+Fenster-Emission moduliert); 1K-Texturen ohne Berliner Motiv; 512-PBR-Bestand (plaster/brick/concrete) deckt den Bedarf bereits ab |
| `zuujis-cc0/ambientcg-materials-gravel` u. a. | ✔ (CC0-Spiegel) | **Parkplatz frei, aber ohne Bedarf identifiziert** — Parkwege nutzen `park_path` (MatLib), kein Mangel in dieser Runde |

| Kandidat (GitHub-API) | Self-contained? | Entscheidung |
|---|---|---|
| Kenney `k-car-ambulance/firetruck/garbage-truck` (Touhid-Repack) | ✗ externe `Textures/colormap.png` | **Abgelehnt** — wie Phase 33/35/40: Repack ohne mitgelieferte Farb-Atlas-Datei; Touhid-Kenney-Fundus grundsätzlich NICHT nutzbar (Autos/Züge/Wasser/Gebäude) |
| Kenney `k-train-train-tram-*` | ✗ externe `colormap.png` | **Abgelehnt** (gleiche Ursache) — `transit_bus.gd`/`tram_line.gd` (prozedural) bleiben |
| Quaternius `q-cars-normalcar2/sportscar2` | ✔ (keine Images) | **Nur notiert** — Mehrwert über die 5 vorhandenen Fahrzeuge zu gering |
| Quaternius `q-nature150-*` (pinetree-1, commontree-1, bush-1) | ✔ keine Images/Buffer-URIs | **ÜBERNOMMEN** (~314 KB) → `VegetationLib` (MultiMesh Wald/Park/Busch, Vertex-Color-Bake, Fallback → Prozedural) |
| Quaternius `q-stylized-nature-*` (2,4–2,8 MB) | JSON ohne meshes/materials | **Abgelehnt** — Dateigröße + konsistenzzweifelhafter Parse |
| Quaternius `q-trees-*` (textured-lowpoly-trees) | ✔ | **Abgelehnt** — 30-KB-Variante deutlich primitiver; Stil-Match schlechter |
| Emergency-Vehicles (Ambulanz/Feuerwehr) | — keine self-contained CC0-Treffer | **Offene Lücke** — Services bleiben prozedural |
| UI-Icons (Pause/KiezFon/HUD/Mission-Passed) | `zuujis-cc0/free-game-assets-from-the-ground-up` (**CC0-1.0**, `LICENSE` vorhanden) — gemaltes 60-Icon-Set | **10 übernommen** (goto/progress/talk/chat/journal/upgrade/police/day/night/health), verdrahtet s.o.; Rest des Sets NICHT importiert (keine Karteileichen) |
| Musik-Assets | weiterhin keine verwertbare CC0/OFL-Quelle auf GitHub (Suche leer) | SoundLib bleibt alleiniger Audio-Pfad; Phase 42 ergänzt GENAUSO prozedural Clips 16–19 (`ui_click` Menü-Tick, `coin_in` Geld, `register` Kasse, `mission_pass` Erfolgs-Dreiklang) — weiterhin 0 Fremdassets |
| Berliner Stimmen/Funk (VoiceManager, Simlinerisch) | KEINE Fremdassets — synthetisiert (Selbe Technik wie SoundLib): Stimmen/Texte/Queue komplett prozedural | **Eingebaut** — 0 Assets, 0 Lizenzfragen (docs/VOICE_SYSTEM.md) |

### Round-3 2026-12-07 — Audit, Nähte & Synthese (Phase 42, kein Import)

| Kategorie | Ergebnis | Entscheidung |
|---|---|---|
| Textur-Audit (34 PNGs vermessen) | Wrap-Nähte 6.0–37.6 (albedo) / bis 37.6 (rough/ao) | **6 PBR-Maps per Super-Tile 2×2 exakt nahtlos** (metal_r/m, plaster_r, concrete_r, wood_ao); `wood_n` Supertile → exakter 2×-Rollover auf 512² (409 KB, Cap 600 KB); **`grass_c`-Supertile verworfen** (145 KB > 130 KB Phase-32-Cap) — Gras-Tint kaschiert; Gras-uv 3–4→2 (weniger Naht-Repetition, größere Halme) |
| PBR-Albedo/Normal ≤ 8 (concrete/brick/plaster/asphalt) | subliminal | **Unverändert** (HL2-Noise-Vermutzung) |
| Audio-Synthese | Start-/Auslauf-Clicks gefunden | **4-ms-Attack (bandpass) + 2-ms-Fade-out (_tone)** in SoundLib — messbar klickfrei, 0 Fremdassets |
| Neue Fremdassets | keine | **0 Importe** — nur Detail-Arbeit + `docs/ASSET_RESEARCH_2026-12.md` (ambientCG/Poly Haven/Kenney weiterhin CC0 — heute verifiziert; **Quaternius ab Aug-2026 QAL v1.0** → keine Neuzugänge ohne Review; Bestands-Downloads bleiben CC0) |

### Round-4 2026-12-07 — CC0-Gras-PBR-Import (Phase 43, User-Wahl Option (a))

| Kategorie | Ergebnis | Entscheidung |
|---|---|---|
| Gras-Quelle (ambientCG) | `ambientcg-materials-grass` Mirror (`zuujis-cc0/ambientcg-materials-grass`), LICENSE = **CC0-1.0** (Legal Code, verifiziert 2026-12-07); Grass001..008; 1K/2K-JPG | **Grass001 importiert** (heller Natur-Rasen, konsistent mit Berlin-Palette); 2K nicht (Phase-34-Cap) |
| Import-Pipeline | 1K-JPG via Git-Blob-API (base64) → 512² (Albedo/Normal) + 256² (Roughness), Pillow/Lanczos | **23 PBR-PNGs, Summe 6 722 759 B (~6.4 MB)**; grass_c 425 KB, grass_n 485 KB, grass_r 34 KB — **jede < 600 KB/Map-Cap** |
| Naht-Beseitigung | Super-Tile 2×2 (Albedo, Naht **0.00**; Roughness, Naht **0.00**; Normal via gespiegeltes Tile + 2×-Rückverkleinerung → **4.8/5.5**) | Nahtfreiheit ohne Fremdtool (eigenes `tools/make_seamless.py` + manuelles Spiegel-Roll) |
| MatLib | `grass`/`park_lawn` jetzt `_apply_pbr("grass", …)` statt `_apply_surface` (Albedo+Normal+Roughness, Tint 0.92/1.0/0.86, UV 3×) | Farbe/Palette unverändert, PBR-Glanz neu; `leaf`/`bush`/`pine` mit Roughness |
| Cap-Review (User-OK Option a) | phase34 PBR-Summe **6 MB → 7 MB** (nur Summe; 600 KB/Map-Cap, Phase-32-Caps **unverändert**); Datei-Anzahl 20 → **23** | dokumentiert in `tests/phase34_test.gd` + `docs/ASSET_RESEARCH_2026-12.md` + `assets/textures/pbr/CREDITS.md` |
| Nicht importiert | Grass001 Displacement/AO (Footprint) | AO nachrüstbar bei Bedarf (Set liegt CC0 bereit) |
| Alte `textures/grass_c.png` | **entfernt (Phase 50, 2026-12-08)** (unbenutzt, Naht 35.8); 10 Maps à ~216 KB weg | Vegetation nutzt PBR-Pfad |

### Round-5 2026-12-07 — Vollständiger CC0-Austausch der Rest-Oberflächen (Phase 44, User-OK „all“)

| Kategorie | Ergebnis | Entscheidung |
|---|---|---|
| Rost (Fässer/Rohre/Tanks) | ambientCG `Rust002` (Mirror `zuujis-cc0/ambientcg-materials-rust`, LICENSE = **CC0-1.0**, 2026-12-07) | **Importiert** (c/n/r: 321/354/37 KB, Nähte 0.00/0.00 / Normal 3.6/2.0); vorher getönte Metall-Maps |
| Fels (Ufer/Dach) | ambientCG `Rock001` (Mirror `-rock`, CC0-1.0) | **Importiert** (c/n/r: 519/528/46 KB, Nähte 0.00/0.00 / Normal 13.0/18.4 — Roh-Rest R/G-Spiegelung, subliminal); ersetzt 256²-Phase-32-Maps |
| Humanoid-Gewebe | ambientCG `Fabric001` (`Fabric001_1K-JPG_NormalGL.jpg`, Mirror `-fabric`, CC0-1.0) | **Importiert** als `fabric_n` (512², Naht 1.1/1.1) — Normal-Map ersetzt prozedurales Köperbindungs-Normal; Vertex-Color-Albedo unverändert (Phase-32-Vertrag) |
| Gras-AO | ambientCG `Grass001_AmbientOcclusion.jpg` (gleiche Quelle wie Phase 43, CC0) | **Importiert** `grass_ao` 256² (Naht 0.00); `_apply_pbr` aktiviert AO automatisch (Vegetation, `ao_light_affect=0.5`) |
| Poly Haven Rusty Metal 02/03 | CC0 (polyhaven.com, geprüft 2026-12-07) | **Nicht importiert** — Host außerhalb der Sandbox-Allowlist; ambientCG Rust002 deckt den Bedarf ab (dokumentiert) |
| ambientCG Tiles (Dachpfannen) | alle gesichteten Sets = keramische Wand-/Bodenfliesen, **kein Dachziegel-Set** im Repo | **Verworfen** — Dach bleibt Rock001-PBR (dunkel getönt) |
| Prozedural-Detail (0 Fremdbytes) | Fassaden 256²→**512²** (`FACADE_TEX`), 2-Oktaven-Wandnoise, Nischen-Schatten, Fensterbank, Glas-Nuancen, Blut-Splat (11 Satelliten + Sprühnebel + Randfransen), Warnstreifen verwittert (Noise-Erosion), Humanoid-Stoffgewebe, Noise-Fallback-Feinoktave | **Eingebaut** (Commit `ca5b651`, CI-grün Run 47700305875) |
| Fassaden bleiben prozedural | Berliner Fensterlogik (2×2-Raster, warm/kalt, DayNight-Emission) bricht mit echten Fassaden-Texturen | **Behalten** — mit Phase-44-512²-Detail |
| Cap-Review (User-OK „all“) | phase34 PBR-Summe **7 MB → 9 MB** (nur Summe; 600 KB/Map-Cap, Phase-32-Caps **unverändert**); Datei-Anzahl 23 → **31**; Ist: **8,88 MB** | dokumentiert in `tests/phase34_test.gd` + `docs/ASSET_RESEARCH_2026-12.md` + `assets/textures/pbr/CREDITS.md` |
| GitHub-Repo-Limit | **~1 GB** (User 2026-12-07: „Insgesamtes cap liegt beim github repo bei ca 1 GB") — gesamtes Spiel muss ins Repo passen | interne Caps bleiben scharf; Repo-Größe aktuell ≈ 40 MB (Tracked Working-Tree) — riesiger Headroom |


## 4) Regeln für neue Assets

1. **Lizenz zuerst** (CC0/OFL/MIT/Apache-2.0 bevorzugt; CC-BY nur mit
   NOTICE-Eintrag; **niemals** NC/SA/GPL/Lizenzlücken). Quelle ist die
   GitHub-Lizenz-Erkennung + echte LICENSE-Datei im Archiv — nicht die
   README-Behauptung.
2. **Provenienz** in eine `CREDITS.md` des Asset-Ordners (Herkunft,
   Bezug, Transformationen, "passend gemacht"-Anpassungen).
3. **Optimieren**: GLB self-contained & klein (Animationen strippen wenn
   ungenutzt), Texturen auf Spielgröße herunterskalieren, PNG indizieren.
4. **Budget-Check**: `git ls-files | xargs du -ch | tail -1` — Summe muss
   < 1 GB bleiben; einzelne Datei > 5 MB → Abschnitt 1 prüfen.
5. **Import-Check in CI**: Cache-Key enthält `assets/**`; CI importiert am
   Ende grün (`--import` läuft nach Asset-Änderung durch).
6. **Runtime-Ladung bevorzugt** (FileAccess/GLTFDocument wie SkinLib/
   MatLib) — Template-Builds ohne Editor-Import bleiben möglich.

> Verweis: aggregierte Rechtsnachweise in `THIRD_PARTY_NOTICES.md`;
> Detail-Herkunft in den jeweiligen `CREDITS.md`. Engine: Jolt (MIT),
> Godot 4 (MIT) — Projekt-Lizenz des Spiels selbst ist Sache des Owners.
