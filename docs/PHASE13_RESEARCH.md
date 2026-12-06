# Phase 13 — Recherche: Freie Komponenten für Wasser, Schwimmen & Boote

Auftrag: systematisch und im Detail **frei lizenzierte** Komponenten finden,
die (a) Berlins Gewässer believable machen und (b) Physik-Interaktion auf
dem Wasser ermöglichen. Alle Lizenzen wurden über die **GitHub-API** geprüft
(nicht über Wiki-/Asset-Library-Angaben — Lehre aus Phase 12).

---

## A. Auftrieb und Boot-Physik

| Komponente | Lizenz (API) | Sprache | Bewertung |
|---|---|---|---|
| **Adisoreq/godot-waterbox** | **MIT** | GDScript | Area3D-Volumen + `BuoyancyComponent` mit Marker3D-Probes, `water_density`, `water_drag`. Fallback ohne Component = eine Kraft. **Architektur übernommen** (Probes + Dämpfung), Code nicht importiert: Area3D pro Gewässer passt nicht zu unserer prozeduralen, unbeschränkten Spree |
| **Ocean3D-Org/ocean3d-lite** | **MIT** | GDScript | Kostenloser Kern von Ocean3D. **Wichtigste Lehre:** *eine* Wellenfunktion treibt Grafik **und** Physik („what you see is what bodies feel"), `Ocean`-Autoload liefert Höhe + Oberflächengeschwindigkeit an jedem Punkt, deterministisch. `FloatingBody` = Multi-Probe mit Gewichtung. Vollversion kostenpflichtig → nur Lite-Muster übernommen |
| **NikBellini/godot-ocean-packages** | **MIT** | GDScript | Ponton-Auftrieb als **Kugelkalotte**: `volume = PI/3 · depth² · (3·radius − depth)`, Koeffizient ≈ **9810 N/m³** (ρ·g). Drei Phasen in `_integrate_forces`: `buoyancy_step → control_step → propulsion_step`, alle auf demselben `PhysicsDirectBodyState3D`. Ponton-Geschwindigkeit enthält die Rumpfrotation → Bug und Heck werden unterschiedlich gedämpft. **Formel + Phasenordnung übernommen.** Der Ozean-Teil braucht Forward+ → für uns unbrauchbar |
| **godot-extended-libraries/hydro** | **MIT** | **C++** | Sehr vollständig (Auftrieb, Drag, Lift, Fluss-Strömung, Ruder, Ballast). **Ausgeschlossen:** natives Engine-Modul, muss mit Godot neu kompiliert werden; unser Build ist ein reiner Template-Build. Die Warnungen sind trotzdem Gold: geschlossenes Mesh nötig, realistische Masse setzen, Sturz aus großer Höhe erzeugt unrealistisch große Auftriebskraft → Eintrittsgeschwindigkeit dämpfen |
| **stvgale/Gerstner-Waves-Buoyancy-Effects-Godot-4** | **KEINE Lizenz** | GDScript | Zeigt das Muster „Wellenparameter aus dem Shader lesen, in GDScript nachrechnen". **Nicht kopiert** (keine Lizenz). Die Gerstner-/Sinus-Formeln sind Lehrbuchwissen und unabhängig selbst implementiert |
| **ueshita/FloatableBody** | MIT (Asset Library) | GDScript | Repo unter dem Namen nicht auffindbar; nur als Existenznachweis geführt, nicht verwendet |
| **2Retr0/GodotOceanWaves** | **MIT** | **C#** | FFT-Ozean, 3371 Sterne. **Ausgeschlossen:** C# + Compute-Shader, beides verboten (100 % GDScript, gl_compatibility) |

**Übernommene Physik-Regeln (eigenständig implementiert):**
1. Auftrieb pro Ponton aus verdrängtem Volumen, nicht „Kraft wenn unter y=0".
2. Auftrieb **am Ponton-Ort** angreifen lassen (`apply_force(force, offset)`) → Boot rollt und stampft von selbst.
3. Vertikale Dämpfung linear **und** quadratisch, nur beim Auftauchen stark.
4. Horizontaler Widerstand + Winkel-Dämpfung statt globalem `linear_damp`.
5. Beim Wassereintritt Geschwindigkeit kappen (hydro-Warnung).

---

## B. Wasser-Darstellung im Compatibility-Renderer

| Komponente | Lizenz | Bewertung |
|---|---|---|
| **taillight-games/godot-4-pixelated-water-shader** | **MIT** | Vertex-Wellen + `water_manager.gd`, das die Shader-Rechnung **identisch in GDScript dupliziert**. `sync_time`-Uniform statt `TIME`. Schaum braucht SubViewport + Ortho-Kamera → **zu teuer**, verworfen. Muster „CPU spiegelt GPU" übernommen |
| **Flarkk/Godot-Water-Shader-Prototype** | **MIT** | Gerstner + Fluid-Simulation, 169 Sterne. Zu schwer für iGPU (GLSL-Anteil, Simulations-Targets) → nur Wellenidee |
| **indieAYUSH/water-shader-in-godot-4** | MIT | Tiefe/Refraction über Depth-Buffer; README sagt selbst: Compatibility braucht Umbau, Schaum über SubViewport. Verworfen |
| **Stylized Water (TinyLanternDev)** | **kostenpflichtig** ($9.99 / $14.99) | Zusätzlich verbietet die Lizenz ausdrücklich die Weitergabe „inside another … public repo" → **doppelt ausgeschlossen** |
| **Tidewater / Godot Water Shader (Out of Tokens)** | **kostenpflichtig** | „don't ship it *as* your product" — kein freier Baustein |
| **emaceart Cool Water** | gratis, aber **Forward+ only** | Rekonstruiert den Boden aus dem Depth-Buffer → läuft bei uns nicht |
| **CC0 Stylized Water (godotlearning.com)** | CC0 | Braucht **Normal-Map-PNGs** als Assets → verstößt gegen unsere No-Asset-Regel. Die technischen Hinweise sind trotzdem übernommen (siehe unten) |

**Übernommene Compatibility-Lehren (aus den freien Quellen):**
- **Kein Screen-/Depth-Texture-Read.** Transparente Materialien kosten einen Backbuffer-Copy; auf iGPU verboten. Unsere Wasserfläche liest keine Nachbartextur.
- **`TIME` rollover:** Godot setzt `TIME` nach `Time Rollover Secs` (Standard 3600 s) zurück → Wellen springen nach einer Stunde. Wir fahren eine **eigene `sync_time`-Uniform**.
- **Depth-Range unterscheidet sich:** Forward+/Vulkan 0…1, Compatibility/OpenGL −1…1 (`* 2.0 - 1.0`). Betrifft uns nicht, weil wir keine Tiefe lesen — dokumentiert, damit es niemand nachrüstet.
- **Wellenlänge vs. Mesh-Auflösung:** eine Welle braucht mehrere Vertices. Deshalb grobe Vertex-Wellen (16 m / 8 m) **plus** feine Normalen-Kräuselung pro Pixel, und LOD-abhängige Unterteilung.
- **Rotation/Skalierung der Wasserfläche verboten** — Wellen werden in Weltkoordinaten berechnet. Wir skalieren über `PlaneMesh.size`, nie über `scale`.

---

## C. Schwimm-Mechanik (GTA5 als Soll)

Recherche zu GTA V/Online (wikiHow, GTA Wiki, sportskeeda, gameboost):
- **Automatischer Übergang**: sobald das Wasser zu tief zum Stehen ist, wird geschwommen — kein Knopf.
- **Sprint (Shift)** beschleunigt und verbraucht Ausdauer.
- **Tauchen** mit Leertaste (PC) bzw. Schultertaste; **Steuerung invertiert sich unter Wasser**: vorwärts = tiefer, zurück = auftauchen.
- **Blaue Luftleiste** unten links neben der Gesundheit; ist sie leer, fällt die Gesundheit **schnell** ab → Tod.
- **Lungenkapazität** ist ein Stat: +2 % pro Minute unter Wasser, je 20 % gibt es +5 s Bonus.
- **Waffen**: unter Wasser funktioniert nur das Messer — Schusswaffen nicht.
- **Ausstieg**: Springen an Kante/Steg oder einfach im Flachen herauslaufen.
- **Taucher-Ausrüstung** hebt das Luftlimit auf, ersetzt es aber durch ein **Tiefenlimit** (Druckschaden).
- **Wasser bricht Lock-On und Radar** — Flucht unter Brücken senkt die Fahndung.

Für Berlin übernommen: automatischer Übergang, invertierte Tauchsteuerung,
blaue Luftleiste im bestehenden HUD-Stil, Lungenkapazität als persistierter
Stat, Schusswaffen im Wasser gesperrt, Ausstieg am Ufer, und **Fahndungsabbau
beim Untertauchen** (passt zum bestehenden Heat-System).

---

## D. Berlin-Wasser: Fakten für die stilisierte Karte

Quellen: fewostay Reiseführer, berliner-freizeit-tipps, sternundkreis.de,
berlinstadtservice.de, berlinfhagen.de (Müggelsee-Revier).

| Fakt | Umsetzung im Spiel |
|---|---|
| **Stern und Kreisschifffahrt GmbH**, Sitz Alt-Treptow, Puschkinallee 15, Hafen Treptow an der Elsenbrücke; 32 Fahrgastschiffe, 80 Anlegestellen, 149–400 Plätze | Reederei-POI „Hafen Treptow" + Fahrgastschiffe auf der Spree |
| **Dampferanlegestelle Friedrichshagen**, Josef-Nawrocki-Straße, drei Brücken; auch Reederei Kutzker | Zweiter Reederei-POI am Müggelsee |
| Fahrten auf Spree, Landwehrkanal, Müggelsee, Wannsee; Saison **März–Oktober** | Vorhandene Gewässer (Spree-Mäander, Landwehrkanal, Wannsee, Müggelsee) werden befahrbar |
| **Bis 15 PS (11,03 kW) ohne Sportbootführerschein**; darüber SBF Binnen oder **Charterbescheinigung** des Vermieters (gilt nur für Boot + Revier) | Miet-Boot 15 PS frei; Schnellboot 40 PS erst nach Kauf der Charterbescheinigung |
| **10 km/h** auf Spree-Oder-Wasserstraße und Dahme; Müggelspree 10, mittlerer Abschnitt in der Fahrrinne **25 km/h** | Tempolimit pro Gewässerabschnitt, Bußgeld bei Überschreitung |
| Verbrennungsmotor muss die **Fahrrinne** halten (BinSchStrO § 21.27 Nr. 6) | Fahrrinne = Mitte der Polylinie; außerhalb droht Verwarnung |
| **22–5 Uhr** Fahrverbot für Verbrenner auf Kleinem Müggelsee / „Die Bänke" | Nachtverbot auf den Seen, an `DayNight.get_hour()` gekoppelt |
| **Ausflugsschiffe haben Vorfahrt** (größer, weniger wendig) | Kollision mit Dampfer = Bußgeld + Fahndung |
| Naturschutzgebiete: Anlanden/Ankern verboten | Ufer-Zonen der Seen mit Hinweis statt Anlegen |
| Mietpreise/Charter üblich, Saison April–Oktober | Boot mieten €250, Charterbescheinigung €400, Lieferung €150 |

**Keine Geodaten importiert** (wie Phase 12): OSM/ODbL und Geoportal dienen
nur als Namens-/Lagenreferenz. Gewässerverläufe bleiben die handgesetzten
Polylinien aus `BerlinMap`.

---

## E. Kritischer Bestandsfund vor dem Bau

Beim Prüfen der Integrationspunkte zeigte ein Headless-Test: **die offene
Welt hatte überhaupt keine Boden-Kollision.** `_build_global_ground()` und
`_add_ground_quad()` erzeugen nur `MeshInstance3D`s; Kollision gab es
ausschließlich im Safehouse (`SafehouseBuilder._static_body`) und an
Gebäuden. Ein Spieler bei (200, 3, 200) fiel in 150 Frames auf **y = −17**,
`is_on_floor()` blieb `false`, ein Boden-Raycast traf nichts.

Alle bisherigen Phasen-Tests hatten das übersehen, weil sie Zonen-Daten,
Streaming-Zähler und Gebäude-Kollision prüften — nie das freie Gehen.

**Konsequenz für Phase 13:** Boden-Kollision wird pro Chunk gebaut (eine
Box pro Chunk, nur LOD 0/1). Für Gewässer-Chunks liegt die Oberkante auf
der **Sohle** (Spree −4 m, Kanal −3 m, Seen −9 m) — damit ist der Boden
gleichzeitig das Fundament für Schwimmen und Tauchen. Der globale
Fern-Boden wird als ein einziges Mesh mit abgesenkten Wasser-Zellen
gebacken, damit unter der Wasseroberfläche keine grüne Wiese liegt.

Regressionstest: Spieler steht an mehreren Open-World-Punkten auf dem
Boden und fällt nicht; im Fluss steht er auf der Sohle.

---

## F. Umsetzung und Verifikation (abgeschlossen)

### F1. Neue Dateien

| Datei | Aufgabe |
|---|---|
| `scripts/world/water_lib.gd` | Gewässer-Zuordnung, Sohle/Tiefe, Wellen (identisch zum Shader), Strömung, Tempolimits, Fahrrinne, Nachtverbot, Uferpunkt, Kugelkalotten-Auftrieb |
| `scripts/world/water.gdshader` | Vertex-Wellen + Kräusel-Normale im Tangent-Space, kein Screen-/Depth-Read |
| `scripts/vehicle/sandbox_boat.gd` | 4-Ponton-Auftrieb, Ruder/Antrieb, Ein-/Ausstieg, Bußgeld-Regeln |
| `scripts/world/boat_service.gd` | Boot mieten, Charterbescheinigung, Lieferung, Wasserplatz-Suche, Persistenz |
| `scripts/world/ferry_traffic.gd` | 2 Ausflugsschiffe auf der Spree-Polylinie mit Anleger-Halt |
| `tests/phase13_test.gd` | 39 Checks inkl. Boden-Regression und Shader-Validierung |

Verdrahtet in: `player_controller.gd` (Schwimm-/Tauchzustand, Luft, Lunge,
Ertrinken, Ausstieg), `weapon_system.gd` (Waffe unter Wasser gesperrt),
`berlin_minimap.gd` (blaue Luftleiste), `game.gd` (Unterwasser-Tönung,
schnellerer Fahndungsabbau, Save-Feld `water`, `charter_license`),
`world_streamer.gd` (Boden-Kollision, Sohle, Wasser-LOD, Fern-Boden-Raster),
`mat_lib.gd` (Wasser-ShaderMaterial, `riverbed`/`hull`/`deck`, Wellenzeit),
`destruction_system.gd` (treibende Trümmer), `berlin_map.gd`
(`near_spree`/`near_kanal`), `berlin_poi.gd` + `poi_builder.gd` +
`poi_service.gd` + `poi_service_point.gd` (Reederei), `world.gd`
(BoatService + FerryTraffic).

### F2. Was die Verifikation aufdeckte

1. **Keine Boden-Kollision in der offenen Welt** (Abschnitt E) — der
   schwerwiegendste Fund des Projekts. Jetzt eine Box pro Chunk.
2. **Tauchen unerreichbar**: die Bedingung prüfte die aktuelle
   Eintauchtiefe statt der Wassertiefe. An der Oberfläche ist der Kopf
   immer frei → man konnte nie abtauchen. Behoben.
3. **Pontons zu tief im Rumpf**: mit Pontons bei −0,35 · Höhe schwebte
   das Boot über dem Wasser. Rechnung: `Ursprung = Spiegel + r − h`.
   Pontons nahe der Rumpfmitte ergeben ~0,23 m Tiefgang.
4. **Dampfer wären gesunken**: 4 × 0,62-m-Kugeln tragen nur ~39 kN,
   ein 4200-kg-Schiff wiegt ~41 kN. Dampfer bekamen größere Pontons
   (0,85 m) und 2200 kg.
5. **Shader sind headless prüfbar**: ein absichtlich kaputter Shader
   erzeugt `SHADER ERROR … Shader compilation failed` auch ohne GPU.
   Der Test lädt und weist deshalb alle drei Projekt-Shader zu.
6. **Test-Aufbau**: der Spieler landete auf dem Testboot und „schwamm
   nicht" — Boote sind solide. Test bekam ein eigenes Wasserstück.

### F3. Bewusste Abweichungen von den Quellen

- **Kein Area3D-Wasservolumen** (WaterBox): unsere Spree ist prozedural
  und unbeschränkt; eine Flächen-Abfrage über `WaterLib` ist billiger.
- **Kein Depth-Buffer**: Tiefe wird über Kamm/Tal-Färbung angedeutet.
  Ein Screen-Read kostet auf iGPU einen Backbuffer-Copy.
- **Feine Kräuselung nur in der Normale**: Amplitude 0,012 m ist für
  Auftrieb vernachlässigbar; die Physik rechnet nur die zwei groben
  Wellen. Dokumentiert, damit niemand eine Abweichung vermutet.
- **Kein Kentern**: wie Tidewater ausdrücklich sagt, ist Ponton-Auftrieb
  keine Fluidsimulation. Das Boot rollt und stampft, kentert aber nicht.

**Ergebnis:** P1–P13 **13/13 PASS**, 0 Fehler / 0 Warnungen,
Hauptszene 300 Frames exit 0. Mehrpreis gegenüber Phase 12:
+2 Surfaces, +9.062 Dreiecke, +46 Collider, +1,9 MB RAM.
