# Phase 20 — Recherche: Realistischer Maßstab, Terrain & Vegetation, 12 Parks mit Kriminalität & Leben

Stand: 2026-12-04 · Branch `arena/d40fa17d-aggro-berlin` · Godot 4.7.2 · `gl_compatibility`/iGPU.
Projektregeln: 100 % eigenes GDScript, keine Fremdassets/Fremdcode, Lizenzen nur per GitHub-API
(bei NOASSERTION echte LICENSE lesen), keine GI/SSR/Compute/GPU-Partikel, reine Statik-Libs für
headless Tests, eine Wahrheit pro Rechnung, deutsche Doku.

---

## A. Lizenzprüfung (GitHub-API `/repos/{owner}/{repo}/license`)

| Repo | API-Lizenz | Sprache / ★ | Verdikt |
|---|---|---|---|
| `zylann/godot_heightmap_plugin` (HTerrain) | **NOASSERTION** → echte `LICENSE.md` gelesen = **MIT** | GDScript+Compute | freie Referenz: Heightmap-Terrain-Konzept (Heightmap → Mesh + Collider, Zonen-Höhen). **Nur die Idee** — eigenes SurfaceTool-Mesh, kein Compute (iGPU-Gesetz) |
| `HungryProton/scatter` (ProtonScatter) | **MIT** | GDScript, 3050★ | freie Referenz:_area mit Props/MultiMesh füllen_, Zufalls-Streuung, Dichte-Parameter. Nur die Idee für Vegetations-Streuung |
| `caphindsight/Foliage3D-legacy` | **MIT** (`LICENSE.txt`) | GDScript, 18★ | freie Referenz: Foliage/MultiMesh-Vegetation. Nur die Idee |
| `TokisanGames/Terrain3D` | **MIT** | **C++ (GDExtension)**, 5027★ | **als Code ausgeschlossen** — Projektregel „keine GDExtension". Nur Konzept-Referenz (Terrain-Streaming) |
| `matmas/terrain3d` | **MIT** | GDScript, 8★ | kleine GDScript-Terrain-Referenz, nur Idee |
| `Malidos/Grass-Shader-Example` | **NONE** | GDScript, 20★ | **ausgeschlossen** — keine Lizenzdatei |

**Lehre (aus P18):** Bei `NOASSERTION` immer die echte LICENSE lesen — HTerrain ist trotz
API-`NOASSERTION` echtes MIT (die `.md`-Datei hat nur eine Titelzeile vor dem MIT-Text).
README-/Asset-Library-Angaben sind kein Lizenznachweis. Alle übernommenen Muster sind MIT und
nur als **Idee** genutzt; Meshes/Shader/Code sind komplett eigen.

---

## B. Maßstab & Terrain — Soll

### Maßstabs-Konzept (eine Wahrheit: `ScaleLib`)

Die Karte ist ein **komprimiertes Berlin** (wie GTA5 Los Santos ≈ 1:4 gegenüber LA). Damit der
Maßstab *realistisch und konsistent* ist, wird EIN Faktor dokumentiert und auf alles angewandt:

- **HORIZONTAL_SCALE = 4.0** — 1 Spiel-Meter = 4 reale Meter. Der ~3 km Kern (`CITY_RADIUS`
  1500) entspricht ~12 km realer Innenstadt. Flächen skalieren mit 1/16.
- **VERTICAL_SCALE = 2.6** — Höhen = real / 2,6. Referenz: Fernsehturm real 368 m → 141,5 m
  (Ist 140 m ✓). Spieler/Fahrzeuge bleiben 1:1 (GTA-Konvention: Distanzen komprimiert, Höhen
  maßstäblich, Figuren lebensgroß).

### Landmarken-Audit (real → Spiel, Ist-Abgleich)

Quelle: Wikipedia „Geography of Berlin"/„Liste der höchsten Bauwerke in Berlin", tip-berlin.de.

| Landmarke | Real Höhe | Soll (÷2,6) | Ist | Korrektur |
|---|---|---|---|---|
| Fernsehturm | 368 m | 141,5 m | 140 m | ✓ bleibt |
| Funkturm | 146,8 m | 56,5 m | 100 m | **→ 56 m** (war zu hoch) |
| Berliner Dom | 114 m | 43,8 m | 32 m | **→ 44 m** (war zu niedrig) |
| Siegessäule | 67 m | 25,8 m | 50 m | **→ 26 m** (war zu hoch) |
| Brandenburger Tor | 26 m | 10 m | 24 m | **→ 11 m** (Quadriga-Höhe) |
| Rotes Rathaus (Turm) | 74 m | 28,5 m | 24 m | **→ 28 m** |
| Reichstag (Kuppel) | 47 m | 18 m | 26 m | **→ 18 m** |
| Oberbaumbrücke (Türme) | 43 m | 16,5 m | 32 m | **→ 17 m** |
| Bierpinsel | 46 m | 17,7 m | 46 m | **→ 18 m** |
| Potsdamer Platz (Kollhoff) | 103 m | 39,6 m | 60 m | **→ 40 m** |

Positionen/Anzahl (15) bleiben **testgesichert** (P7/P9/P12); nur die Höhen werden maßstäblich
korrigiert. Collider/Silhouette ziehen mit.

### Terrain-Höhen (real üNN → Spiel, eine Wahrheit: `TerrainLib`)

Berlin ist **flach** (~34 m üNN), Erhebungen nur an den Rändern. Quelle: berlin.de (Teufelsberg
120,1 m), Wikipedia (Großer Müggelberg 115,4 m, Kreuzberg 66 m, Ahrensfelder Berge 114,5 m).

| Erhebung | Real üNN | Relativ (−34) | Spiel (÷2,6) | Lage im Spiel |
|---|---|---|---|---|
| Stadt-Datum | 34 m | 0 | 0 m | Kern (flach, wie Ist) |
| Kreuzberg (Viktoriapark) | 66 m | 32 m | 12,3 m | Kreuzberg Süd |
| Teufelsberg (Grunewald) | 120 m | 86 m | 33 m | Grunewald |
| Großer Müggelberg | 115 m | 81 m | 31 m | Müggelsee/Köpenick |
| Ahrensfelder Berge | 114 m | 80 m | 31 m | Marzahn/Hellersdorf |
| Mont Klamott (Friedrichshain) | ~60 m | 26 m | 10 m | Volkspark Friedrichshain |

**Regel:** Kern-/Straßen-/Wasser-/Bebauungs-Chunks bleiben **flach (Höhe 0)** — Straßen,
Gebäude, POIs, Startbahn, Rennen unverändert. Nur **FOREST/PARK/Umland** bekommen sanfte
Höhenzüge (Heightmap). Boden-Mesh + Collider werden dort zur Heightmap; Bäume/Props sitzen auf
der Terrain-Höhe. Kein Compute, kein Fremd-Shader.

---

## C. Vegetation — Soll (eine Wahrheit: `VegetationLib`)

- **MultiMesh** pro Art pro Chunk (1 Draw Call für hunderte Instanzen) — wie die bestehenden
  Kiefern. Muster: ProtonScatter/Foliage3D (MIT, nur Idee).
- Arten: **Kiefer** (bestehend, Wald), **Laubbaum** (Krone + Stamm, Parks), **Busch** (niedrige
  Kugel), **Grasbüschel** (gekreuzte Quads, nur LOD0 in Parks). Alle prozedural aus
  Cylinder/Sphere/Box, geteilte MatLib-Materialien, kein neues VRAM pro Instanz.
- Dichte je Zone: Wald dicht (Kiefern), Parks mittel (Laubbäume + Büsche + Gras), Umland locker.
- Budget: nur LOD0 voller Detail, LOD1 halbe Baumzahl, LOD2 keine Vegetation. Gras nur LOD0.
- Streuung deterministisch aus Chunk-Seed (kein Drift), POI-/Startbahn-/Landmarken-Flächen frei.

---

## D. Parks & Kriminalität — Soll (eine Wahrheit: `ParkLib`)

### Die 12 größten Parks (+ Görli als kbO-Hotspot)

Flächen: Wikipedia „Berliner Parks und Grünanlagen"/berlinstadtservice. Kriminalität: **echte
PKS-Zahlen 2024** (Berliner Kurier 18.02.2025, Senatsantwort) + kbO-Verordnung 2026 (berlin.de).

| # | Park | Real ha | Spiel-Seite (÷4) | Lage (Spiel) | Taten 2024 | Kriminal-Index | kbO |
|---|---|---|---|---|---|---|---|
| 1 | Tempelhofer Feld | 300 | ~433 m | (-120, 760) bestehend | 101 | 1 | – |
| 2 | Großer Tiergarten | 210 | ~362 m | (-360, 160) | 48 | 1 | – |
| 3 | Volkspark Wuhlheide | 166 | ~322 m | (1050, 850) | ~30 | 1 | – |
| 4 | Gärten der Welt (Marzahn) | 100 | ~250 m | (1100, -300) | ~20 | 1 | – |
| 5 | Britzer Garten | 90 | ~237 m | (400, 1000) | ~15 | 1 | – |
| 6 | Treptower Park | 88 | ~234 m | (760, 460) | 132 | 2 | – |
| 7 | Volkspark Rehberge | 78 | ~221 m | (-250, -600) | ~40 | 1 | – |
| 8 | Schlosspark Charlottenburg | 55 | ~185 m | (-950, -100) | ~10 | 1 | – |
| 9 | Volkspark Friedrichshain | 52 | ~180 m | (560, 100) | 113 | 3 | – |
| 10 | Volkspark Hasenheide | 50 | ~177 m | (200, 500) | 98 | 3 | – |
| 11 | Botanischer Garten Dahlem | 43 | ~164 m | (-1100, 700) | ~5 | 1 | – |
| 12 | Volkspark Schönholzer Heide | 35 | ~148 m | (-350, -950) | ~15 | 1 | – |
| + | **Görlitzer Park** (kbO-Hotspot) | 14 | ~94 m | (480, 350) | **936** | **100** | **ja** |

**Kriminal-Index** = Taten-pro-Hektar normiert auf Görli (936/14 = 66,9/ha = 100). Die meisten
Großparks sind real **sehr sicher** (Index 1–3) — genau das bildet das Spiel ab. Görli ist der
einzige Hotspot (Index 100, seit 03/2026 nachts 22–6 Uhr geschlossen, umzäunt).

### Belebung (alle Parks, `ParkSystem`)

- **Zivile Lebensformen** (NpcPool, nur in Spielernähe, hartes Budget): Jogger, Gassigeher,
  Familien/Picknick, Radfahrer — je Park-Profil. Tageszeit steuert Dichte (morgens Jogger,
  mittags Familien, abends weniger).
- **Kriminalität** (index-skaliert): In Parks mit Index ≥ 3 spawnen **Dealer** (getönte NPCs)
  und **Diebstahl-/Überfall-Events**; Görli bekommt nachts **Polizeistreife** + Closed-Hinweis.
  Hoher Index → mehr Dealer/Polizei, niedrigere Zivil-Dichte nachts.
- **Polizei-Präsenz** proportional zum Index (kbO = verdachtsunabhängige Kontrollen).
- **Park-Infrastruktur**: Rasenflächen, Wege, Bänke, Laternen, Teiche (prozedural, MultiMesh wo
  möglich), ein Schild pro Park (Name + Kriminal-Index).
- **HUD**: Beim Betreten Parkname + „Kriminalität: niedrig/mittel/hoch" (GTA5-Gebiets-Popup-Stil).
- **Persistenz**: besuchte Parks + gelöste Park-Events im Save-Block `phase20`.

---

## E. Umsetzungsplan

| Datei | Aufgabe |
|---|---|
| `scripts/world/scale_lib.gd` | **Eine** Maßstabs-Wahrheit: HORIZONTAL/VERTICAL_SCALE, Real-Referenzen, Konverter, Landmarken-Audit, Terrain-Elevationen |
| `scripts/world/terrain_lib.gd` | **Eine** Terrain-Wahrheit: Höhenfunktion (flacher Kern, Hügel im Umland/Parks), Zonen-Regel, Sampling für Mesh/Collider/Objekte |
| `scripts/world/vegetation_lib.gd` | Prozedurale Baum-/Busch-/Gras-Meshes (MultiMesh), Arten je Zone, Dichte |
| `scripts/world/park_lib.gd` | **Eine** Park-Wahrheit: 12+1 Parks (Realfläche, Spielpos/-größe, PKS-Kriminal-Index, kbO, Lebensprofil), Index-Rechnung |
| `scripts/world/park_system.gd` | Park-Zonen (Rasen/Wege/Bänke/Teiche/Schilder), NPC-Leben + Dealer/Polizei je Index, Events, Tag/Nacht, HUD, Persistenz |
| `scripts/world/berlin_landmarks.gd` (Erweiterung) | Höhen maßstäblich korrigieren (ScaleLib), Collider/Silhouette mitziehen |
| `scripts/world/chunk_generator.gd` (Erweiterung) | Terrain-Höhe in Baum-/Prop-Platzierung, Park-Vegetation, GEN_VERSION-Bump |
| `scripts/world/world_streamer.gd` (Erweiterung) | Heightmap-Boden + Collider in Terrain-Zonen, Vegetation-MultiMesh, Park-Overlay |
| `scripts/world/world.gd`, `scripts/core/game.gd` | ParkSystem in Welt, Save-Block `phase20` |
| `tests/phase20_test.gd/.tscn` | Maßstab/Terrain/Vegetation/Parks/Kriminalität/Leben/Persistenz |

Verzahnungen: Terrain → `WorldChunk`/`WorldStreamer` (P4); Vegetation → bestehende MultiMesh-
Kiefern; Parks → `NpcPool`/`NpcAI` (P5/P10), `RandomEventLib` (P11/P16), `DayNight` (P10),
`Game.add_crime` (P5); Maßstab → `BerlinLandmarks` (P7/P12).

---

## F. Umsetzung und Verifikation

### Implementierung (fertig)

| Datei | Inhalt |
|---|---|
| `scripts/world/scale_lib.gd` | **Eine** Maßstabs-Wahrheit: `HORIZONTAL_SCALE` 4.0, `VERTICAL_SCALE` 2.6, `BERLIN_DATUM` 34, Konverter (`to_game_distance`, `real_ha_to_game_m2`, `park_side_from_ha`, `to_game_height`, `elevation_to_game`), `REAL_HEIGHTS`/`landmark_height`/`landmark_scale_ratio`/`landmark_audit`, `ELEVATIONS` |
| `scripts/world/terrain_lib.gd` | **Eine** Terrain-Wahrheit: `is_terrain_zone` (nur FOREST/PARK), `neighbors_for`, `elevation_field` (Kosinus-Glocken Teufelsberg/Müggelberg/Ahrensfelder/Kreuzberg/Mont Klamott + Noise), `height` mit Kantenglättung (`FADE_WIDTH` 26 m), `build_grid` (9×9 für Mesh+Collider) |
| `scripts/world/vegetation_lib.gd` | Prozedurale Meshes: Kiefer/Laubbaum/Busch/Gras (SurfaceTool, gecacht), `get_material` (MatLib leaf/bush/grass/pine), `species_for_zone`/`density_for_zone` |
| `scripts/world/park_lib.gd` | **Eine** Park-Wahrheit: 13 Parks (12 größte + Görli) mit Realfläche/Pos/PKS-Taten 2024/kbO/night_closed/Profil; `crime_index` (Taten/ha normiert auf Görli 66,86/ha=100), `game_side`/`contains`/`park_at`, `dealer_count`/`police_count`/`civilian_factor`/`pick_life` |
| `scripts/world/park_system.gd` | 1 aktiver Park in Nähe: Rasen/Wege/Bänke/Laternen/Teich/Schild + MultiMesh-Vegetation; eigenes NPC-Recycling (Jogger/Gassi/Familien/Radler, Dealer/Polizei je Index); Überfall-Events (vereiteln +€80); Görli nachts zu; HUD; Persistenz (`visited`/`solved`) |
| `scripts/world/park_sign.gd` | Interagierbares Park-Schild (Name + ha + Kriminalstufe + kbO/night_closed) |
| `scripts/world/berlin_landmarks.gd` | `_apply_real_scale`: Y-Skalierung Ist→Soll (kleine <8 m bleiben 1:1), Collider mitgezogen |
| `scripts/world/world_streamer.gd` | Heightmap-Boden (`_build_heightmap_mesh`) + `HeightMapShape3D`-Collider in Terrain-Zonen; `_add_trees` gemischt (Kiefer/Laubbaum) + `_add_scatter` (Busch/Gras); Silhouetten maßstabskonsistent |
| `scripts/world/chunk_generator.gd` | `GEN_VERSION` 3, Bäume auf Terrain-Höhe (`_trees` nutzt `TerrainLib.height`) |
| `scripts/core/mat_lib.gd`, `world.gd`, `game.gd` | Materialien leaf/bush/park_lawn/path/water; ParkSystem in Welt; Save-Block `phase20` |
| `tests/phase20_test.gd/.tscn` | 20 frame-getaktete Checks (Maßstab/Landmarken, Terrain flach/Hügel/Fade, Vegetation, Park-Katalog/Kriminalität/Geometrie, Leben/Überfall/Görli-nachts/Persistenz/Welt) |

### Design-Stolpersteine

1. **Maßstab-Konsistenz:** EIN Faktor (1:4 horizontal, 1:2,6 vertikal) statt wilder
   Einzelwerte. Kleine Strukturen (<8 m) bleiben lebensgroß 1:1, nur hohe werden
   komprimiert — so wirkt der Checkpoint nicht winzig und der Fernsehturm korrekt.
2. **Terrain-Klippen:** Höhe läuft gegen 0 an Rändern zu flachen Nachbarn
   (`smoothstep` über 26 m), damit Wald-Hügel keine Stufe zur Stadtstraße bilden.
   Kern/Straßen/Wasser/Bebauung bleiben **immer** flach (Tests/Physik stabil).
3. **Heightmap-Winding:** Dreiecke (a,c,b)/(b,c,d) ergeben via
   `Plane(v0,v1,v2).normal = (v1-v0)×(v2-v0)` eine +Y-Normale (wie PlaneMesh) —
   Boden ist von oben sichtbar, `generate_normals` korrekt.
4. **NPC-Kollision mit NpcPool:** ParkSystem nutzt **eigenes** Recycling statt
   `NpcPool.spawn_npc`, damit der Pool die Park-NPCs nicht als Ambient zählt/despawnt.
5. **Determinismus:** Vegetation/Tree-Höhen aus Chunk-Seed + `TerrainLib.neighbors_for`
   (Generator UND Streamer identisch) → Mesh, Collider und Bäume sitzen konsistent.
6. **Görli-Realismus:** kbO + nachts geschlossen (seit 03/2026), nachts weniger Dealer
   dafür mehr Polizei; die meisten Großparks sind real sehr sicher (Index 0–3).

### Lizenz-Fazit

Alle Muster sind **MIT** und nur als Idee genutzt: HTerrain (Heightmap-Konzept;
API-`NOASSERTION` → echte LICENSE.md = MIT), ProtonScatter (Streuung), Foliage3D
(Foliage). **Terrain3D** ist MIT, aber **C++-GDExtension** → als Code ausgeschlossen
(Projektregel). `Malidos/Grass-Shader-Example` ohne Lizenz → ausgeschlossen. Meshes,
Shader und Code sind komplett eigen; Parkflächen/Kriminalität aus Wikipedia/berlin.de/
Berliner Kurier (PKS 2024)/kbO-Verordnung 2026 (Daten, kein Code). Kein C#, keine
GDExtension, keine Fremdassets.

### Tests & Performance

- **Phase-20-Test:** 15 Checks, **PASS beim ersten Lauf**, 0 Errors / 0 Warnings.
  Geprüft: Maßstabs-Faktoren/Konverter, Landmarken-Collider-Höhen (Funkturm 56,
  Dom 44, Siegessäule 26) + Audit, Terrain flacher Kern/Hügel/Kantenglättung,
  Vegetation-Meshes, Park-Katalog (13, Tempelhofer größter), Kriminal-Index
  (Görli 100/kbO/nachts, Tiergarten 0, Treptow 2), Park-Geometrie/`contains`,
  Park-Leben (Tiergarten gebaut + Bewohner + Besuch), Überfall vereiteln (+€80),
  Görli nachts (Polizei 3, Dealer reduziert), Persistenz-Roundtrip, Welt-Integration
  (ParkSystem live, Grunewald-Bäume auf Terrain-Höhe).
- **Voll-Regression P1–P20:** **20/20 PASS**, 0 Errors / 0 Warnings — die Terrain-
  und Landmarken-Höhenänderungen brechen die Landmarken-Tests (P7/P9/P12) nicht
  (Position/Typ/Collider-Präsenz bleiben, nur die Höhe skaliert).
- **Welt-Smoke** (`world.tscn --quit-after 150`): exit 0, 0 Fehler/Warnungen.
- **Perf-Delta P19→P20** (Probe am Alexanderplatz, Kern):

  | Kennzahl | P19 | P20 | Δ |
  |---|---|---|---|
  | Surfaces | 580 | 580 | **+0** |
  | Dreiecke | 34.102 | 34.228 | +126 (gestreamte Wald-Höhenzüge) |
  | CollisionShapes | 350 | 350 | **+0** |
  | RAM | 76,8 MB | 77,3 MB | +0,5 MB |
  | Nodes | 1.926 | 1.929 | +3 (`ParkSystem`-Logik/HUD) |

  Terrain ersetzt Quad/Box (kein Extra-Body/Shape), Vegetation ist MultiMesh
  (kein Extra-Surface), Parks sind nur in Nähe aktiv — deshalb bleibt die
  Draw-Call-Obergrenze unverändert. Im Probe-Radius (Kern) ist kein Park aktiv.
- **Toolchain-Hinweis:** Godot 4.7.2 wurde aus der Quelle gebaut
  (`target=template_debug disable_path_overrides=no`, da die Default-Template
  `--path` verweigert). Der Klassen-Cache wird aus den `class_name`-Skripten
  regeneriert (template_debug hat keinen `--editor/--check-only`).
