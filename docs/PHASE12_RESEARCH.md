# Phase 12 — Systematische Recherche: „Ganz Berlin, so detailreich wie möglich" + Red-Faction-Zerstörung

Stand: 2026-12-04. Zwei getrennte Recherche-Spuren, weil sie unterschiedliche
Probleme lösen: **(A) Detailtreue der Stadt** und **(B) zerstörbare, physikalisch
interagierende Welt**.

Projekt-Vorgaben, gegen die jede Quelle geprüft wurde:
1. **100 % prozeduraler GDScript**, keine Asset-Imports (keine Meshes/Texturen/Fonts von außen).
2. **60 FPS auf iGPU + 8 GB RAM**, `gl_compatibility` (kein Compute, kein Forward+).
3. MIT-kompatibel, kommerziell nutzbar, keine Royalties, kein Copyleft-Zwang.
4. Deterministisch + persistierbar („Berlin bleibt Berlin").

---

## A) Berlin so detailreich wie möglich

### A1. Amtliche Geodaten — die stärkste Quelle (und die Lizenz-Falle)

| Quelle | Inhalt | Lizenz (geprüft) | Bewertung |
|---|---|---|---|
| **Geoportal Berlin / 3D-Gebäudemodelle LoD2** (`gdi.berlin.de/data/a_lod2/atom`) | **~550.000 Gebäude**, ganz Berlin (890 km²), Grundrisse **katastergenau**, echte Dachformen (Sattel/Walm/Mansard/Kuppel), CityGML 1.0, 1×1-km-Kacheln, EPSG:25833 | **dl-de/zero-2.0** (Public-Domain-Äquivalent, keine Namensnennungspflicht, kommerziell ok, kein Share-Alike) | **Beste Detailquelle überhaupt.** Aber: 26 Kacheln ≈ 770 MB, ganz Berlin mehrere GB → als Runtime-Asset außerhalb unseres RAM-/No-Asset-Budgets |
| Berlin 3D Downloadportal (`businesslocationcenter.de`) | LoD2 **texturiert** (>560.000 Einzelgebäude) + photogrammetrisches 3D-Mesh (Bildflug 2020), OBJ-Kacheln | dl-de/zero-2.0 bzw. Nutzungsbedingungen des Portals | Mesh-Modell hat **keine Objektinformationen** → nicht zerstörbar pro Gebäude, nur als Ganzes. Für uns unbrauchbar |
| **Detailnetz — Straßenabschnitte** (ODIS / Geoportal) | Berliner Straßennetz abschnittsweise, GeoJSON 31 MB, GML 74 MB | **dl-de/by-2.0-artige Sonderbedingungen** (`nutzIII.pdf`, Quellenvermerk „Geoportal Berlin / …") | Nicht Zero → Namensnennungspflicht + Sonderbedingungen. Nur als **Namens-/Lagenreferenz** genutzt |
| **VBB GTFS + Haltestellen** (`unternehmen.vbb.de/digitale-services/datensaetze`) | Fahrpläne, Haltestellen, **Linienfarben als RAL/RGB/Hex** (S-/U-Bahn) | **CC BY 4.0** | Sehr gut für Linienfarben/ Haltestellennamen. Farbliste ist reine Fakteninformation → wir nutzen **eigene** BVG-Gelb/S-Rot-Werte |
| BVG-Netz „ungestört" (WFS `oepnv_ungestoert`) | Bus-/Tram-Haltestellen + Linien, EPSG:25833 | **dl-de/zero-2.0** | Beste ÖPNV-Quelle, aber WFS-Download zur Laufzeit = Netzwerkabhängigkeit → nicht integriert |
| OpenStreetMap / Geofabrik `berlin-latest.osm.pbf` | Gebäude, `building:levels`, `roof:shape`, Straßennamen, Möblierung | **ODbL 1.0** (Share-Alike auf die Datenbank) | Nur **Namens-/Positionsreferenz**, keine Datenübernahme → kein ODbL-Virus im Repo |

**Entscheidung:** Die amtlichen LoD2-Daten sind lizenzrechtlich ideal, aber
**architektonisch falsch** für dieses Projekt: sie würden hunderte MB bis GB an
fremden Meshes/Texturen ins Repo ziehen, die GPU-Last unkalkulierbar machen und
sich nicht pro Gebäude zerstören lassen. Wir übernehmen stattdessen die
**Detail-Taxonomie** (welche Dachformen, welche Höhen, welche Möblierung real
vorkommt) und bauen sie **prozedural in Code** nach. Das ist genau der Ansatz,
den OSM2World selbst verfolgt — nur ohne den Java-/Asset-Unterbau.

### A2. OSM→3D-Pipelines (Lizenz aktiv verifiziert)

| Repo | Lizenz via GitHub-API | Was es kann | Warum (nicht) genutzt |
|---|---|---|---|
| **`tordanik/OSM2World`** | **MIT** (`LICENSE.txt`) — ⚠️ das OSM-Wiki und mehrere Blogs sagen noch „LGPL", **das ist veraltet** | >250 OSM-Tags: Dachformen, `building:material`, Straßen mit Bordstein/Gehweg/Markierung, **Straßenmöblierung** (Bank, Poller, Mülleimer, Laterne, Bus-Halt), Bäume, Zäune, Hecken; LOD-Stufen; glTF/OBJ/3D-Tiles | Java + Maven, braucht JDK 17 und 4–8 GB Heap, exportiert Meshes+Texturen. **Als Pipeline ausgeschlossen**, aber die **Tag→Geometrie-Tabelle ist die beste Detail-Checkliste**, die es gibt → wir bauen diese Möblierung/Dachformen in GDScript nach |
| `BlenderCN-Org/blender-osm` / Blosm | **GPL** (Code), Texturen CC0; Premium-Version kostenpflichtig | OSM+Gelände, viele Dachformen | GPL + Blender-Pipeline + Bezahl-Features → ausgeschlossen |
| `OSMBuildings` | BSD (Frontend), Backend proprietär | 2.5D/3D im Browser | Backend nicht frei, WebGL statt Godot → ausgeschlossen |
| Simple-3D-Buildings-Schema (OSM-Wiki) | Wiki-Text CC BY-SA | **Standard-Taxonomie**: `roof:shape` = flat/skillion/gabled/half-hipped/hipped/pyramidal/gambrel/mansard/dome/onion/round/saltbox | Reine Fakten/Taxonomie → übernehmen wir als Enum für prozedurale Dächer |

### A3. Was wir daraus bauen (eigener Code)

- **`berlin_detail.gd`** — Ortsteil-Katalog (alle 12 Bezirke, ~65 Ortsteile statt
  20 Bezirke), **benannte Hauptstraßen** als Polylinien (Ku'damm, Karl-Marx-Allee,
  Frankfurter Allee, Schönhauser Allee, Müllerstraße, Tempelhofer Damm,
  Sonnenallee, Warschauer Straße, Unter den Linden, Heerstraße, A100-Ring …),
  Straßenmöbel-Katalog nach OSM2World-Taxonomie.
- **`berlin_props.gd`** — prozedurale Straßenmöblierung: Litfaßsäule, BVG-Halt,
  Ampel, Bank, Mülleimer, Poller, Fahrradständer, Bauzaun, Parkscheinautomat,
  Zeitungskiosk, Hundekotbeutel-Spender. Pro Material in **ein Mesh gemergt**.
- **Dachformen + Fassadendetails** im Streamer: Sattel-/Walmdach für Altbau,
  Flachdach + Attika für Platte, **Balkone, Traufgesims, Erdgeschoss-Schaufenster,
  Schornsteine, Dachgauben** — alles im bestehenden Merge (keine Extra-Draw-Calls).
- **6 neue Wahrzeichen**: Olympiastadion, East Side Gallery, Potsdamer Platz,
  Tempelhofer Feld, Schloss Charlottenburg, Bierpinsel.
- **Straßennamen-Schilder** (Label3D, Engine rendert Text — kein Font-Asset).

---

## B) Red-Faction-artige Zerstörung („alles mögliche zerstören")

### B1. Wie Geo-Mod wirklich funktioniert (Primärquelle: Engine-Autor)

John Slagel, der Geo-Mod-Entwickler von Red Faction, beschreibt das Verfahren
selbst; Alan Lawrance (Volition) ergänzt das Gameplay-Design. Die für uns
relevanten Punkte:

1. **Echtzeit-Boolean-Subtraktion** aus der Weltgeometrie. Das „Loch" ist ein
   geladenes Low-Poly-Mesh, das **zufällig rotiert** wird, damit jeder Treffer
   anders aussieht. Input: Polygonmesh → Output: Polygonmesh.
2. Arbeit auf **n-seitigen konvexen Faces**, Tesselierung/Splitting nach Bedarf,
   **Face-Adjazenz wird gepflegt und T-Joints werden repariert** (sonst fallen
   Objekte durch scheinbar solide Wände).
3. Die Boolean-Mathematik wird **über mehrere Frames verteilt**, damit die
   Framerate nicht einbricht.
4. Nach dem Schnitt sucht der Code über **adjazente Faces nach abgetrennten
   Geometrie-Inseln** (z. B. eine Brücke, die an beiden Enden weggeschossen
   wurde) und macht daraus eigene Geometrie — mit Physik oder gelöscht.
5. **Kollision muss mitwachsen**: dynamisch aktualisierte AABB-Bäume; auch
   Decals auf entfernten Faces müssen verschwinden.
6. **Speicherdeckel**: In RF1 wurde die Zerstörung durch begrenzte Munition
   gedeckelt; RF2 hat **alte, längst zerstörte Brushes zurückgesetzt**, statt
   die Zahl der Geomods hart zu limitieren.
7. **Geo-Mod 2.0 (Guerrilla)**: vorgebrochene Chunks + **Echtzeit-Stress-System**,
   das bewertet, ob ein Bauwerk noch stehen kann — ganze Gebäude stürzen ein.

**Konsequenz für uns:** Ein echter Mesh-Boolean ist auf iGPU/GL-Compatibility
zur Laufzeit zu teuer und erzeugt genau die T-Joint-/Adjazenz-Probleme, vor
denen Slagel warnt. Wir erreichen dasselbe Spielgefühl mit einer
**zellenbasierten Subtraktion**: Weil unsere Zellen achsenparallele Boxen sind,
entstehen **keine T-Joints und keine dünnen Splitter-Dreiecke** — das gesamte
Risiko-Kapitel von Geo-Mod entfällt by construction. Punkte 3–7 übernehmen wir
1:1 als Architektur (Frame-Budget, Insel-/Stress-Erkennung, mitwachsende
Collider, Pool-Deckel mit Recycling, Einsturz).

### B2. Freie Zerstörungs-Komponenten (Lizenzen via GitHub-API verifiziert)

| Repo / Asset | Lizenz (API) | Technik | Entscheidung |
|---|---|---|---|
| **`the-dunk/Godot-Destruction`** | **MIT** | Ebenen-Schnitte (Slices/Holes) + Voronoi-Fracture, „destruction strength" (Material wird entfernt) vs. „fracture strength" (Dichte der Bruchpunkte), globaler **Mindestvolumen-Schwellwert**, Cut-Material + Cut-Effekt | **Bestes Muster.** Nur konvexe Meshes; wir übernehmen die Trennung *Material entfernen* vs. *in Stücke brechen* und den Volumen-Schwellwert als Budget-Regel |
| **`Zylann/godot_voxel` (Voxel Tools)** | **MIT** | editable Voxel-Terrain, Transvoxel-LOD, `VoxelTool.do_sphere/do_box` für Bulk-Edits, Region-File-Persistenz, Thread-Pool mit `main_time_budget_ms` | **Architektur-Vorbild**, aber C++-Modul/GDExtension → Binärabhängigkeit pro Plattform/Godot-Version, verletzt No-Import-Vorgabe. Übernommen: **Bulk-Edits statt Einzelvoxel**, **Zeitbudget pro Frame**, Chunk-Persistenz. Deren Doku sagt selbst: „I need destructible models → voxels are blobby/blocky, use CSG or precomputed destruction" |
| **`robertvaradan/voronoishatter`** | **MIT** | Delaunay-Tetraeder → Voronoi-Zellen → **CSG-Intersection** zum Clipping, innere/äußere Materialien getrennt | CSG-Clipping zur Laufzeit ist teuer; README warnt selbst vor Crashes und rät zu **Pre-Shatter**. Muster übernommen: **Innenfläche eigenes Material**, Seed-Determinismus |
| **`seadaemon/Destronoi`** | **MIT** | binärer Fracture-Baum, `tree_height` → 2^n Fragmente, nur konvex | Muster: **Fragmentzahl exponentiell budgetieren**; >6 wird langsam, >10 instabil → unsere harte Obergrenze |
| **`Jummit/godot-destruction-plugin`** | **MIT** (Code), Blender Cell Fracture | intaktes Mesh → vorzerlegte Szene tauschen | Muster: **Swap statt Runtime-Cut**. Deren Workflow braucht Blender-Import → nur Idee |
| **`ZachAR3/Destructibles-CSharp`** | **MIT** | Runtime-Cutter mit LibTessDotNet, **Shards Per Frame = 4**, **Frame Budget = 2 ms**, V-HACD-Zerlegung für konkave Collider, „bake concave assets ahead of gameplay" | **Wichtigste Performance-Muster**: Shard-Aktivierung über Frames verteilen, Haupt-Thread-Queue, Convex-Decomposition nur offline. C#/.NET → Code ausgeschlossen |
| **`openclawaimac/godot-destruction-core-lite`** | **MIT** | **zellenbasierte** Zerstörung (8-px-Zellen),Damage-Shapes, **4-connected components → fallende Stücke**, Crush-Damage, deterministisch, 82 Headless-Tests | Zwar 2D, aber **genau unser Algorithmus**: Zellen + Zusammenhangskomponenten + Einsturz + Crush-Schaden. Stärkste konzeptionelle Bestätigung |
| **`kmammou/v-hacd`** | **BSD-3-Clause** | Approximate Convex Decomposition (Standard in Godot/Unity/Unreal) | Godot hat V-HACD **eingebaut**; für unsere Box-Zellen brauchen wir es nicht (Box = konvex). Bewusst nicht genutzt |
| **`SarahWeiii/CoACD`** | **MIT** | Collision-Aware Concavity + Monte-Carlo-Tree-Search, schneidet direkt mit Ebenen statt zu voxelisieren | Bestätigt unser Vorgehen (Ebenen statt Voxelisierung), aber Python/CUDA-Toolchain → offline-Werkzeug, nicht integriert |
| **`blytherutherford/Destructible Maker`** (itch.io) | **MIT** | Bake im Editor, im Spiel nur Pieces verstecken + Kollision aus; „Static mode for buildings, Rigid mode for props", **„Floors fall when the walls holding them up are gone"**, 1,5 ms schlimmster Blast auf Intel-Arc-iGPU | Muster: **statisch vs. dynamisch trennen**, Stütz-Logik. Addon-Import ausgeschlossen (enthält Demo-Modelle) |

### B3. Ausgeschlossen (mit Begründung)

| Quelle | Grund |
|---|---|
| **ShatterKit** (itch.io, Inide Dev William) | **Nicht frei**: ab $19,99, eigene kommerzielle Lizenz („cannot resell the kit"), MIT nur als Discontinued-Klausel. Technisch beeindruckend (48 Physik-Chunks + 2048-Shard-MultiMesh, Stress-Graph) → **nur als Budget-Idee**, kein Code |
| **`forgotenmywin/berlin-architecture-geometry`** | **Keine Lizenzdatei** (GitHub-API: kein Lizenzobjekt) → „all rights reserved" per Default. Inhaltlich exzellent (LoD2→SVG/OBJ, dokumentiert, dass Brandenburger Tor/Siegessäule im Kataster-Modell **fehlen**) → nur als **Faktenquelle** gelesen, kein Code |
| `Candy-Arts/Candy-Dialogue-Engine` (aus P11) | weiterhin nicht frei |
| Alle Addons als Import | würden Fremdcode, Demo-Meshes, Texturen, Themes ins Repo ziehen → verletzt No-Asset-Vorgabe |
| Voxel-Modul als Binärdependency | GDExtension-Binary ist plattform-/versionsgebunden; unser Build ist ein reiner Template-Build ohne Editor |

### B4. Unser Verfahren („Kiez-Mod") im Vergleich zu Geo-Mod

| Geo-Mod (RF) | SPREE-SANDBOX (Kiez-Mod) |
|---|---|
| Boolean-Subtraktion mit rotiertem Loch-Mesh | **Zellen-Subtraktion**: Gebäude/Zäune/Mauern bestehen aus achsenparallelen Zellen; Treffer entfernt Zellen im Radius. Keine T-Joints möglich |
| Faces splitten, Adjazenz pflegen, T-Joints fixen | entfällt by construction (Box-Zellen) |
| Boolean über mehrere Frames verteilt | **1 Mesh-Rebuild pro Frame** (Dirty-Queue), Rebuild nur beschädigter Strukturen |
| Abgetrennte Inseln finden → Physik | **Stütz-/Zusammenhangsprüfung**: Zelle ohne tragende Nachbarn → Trümmer-RigidBody; >55 % Zellen tot → **Totaleinsturz** |
| AABB-Kollision dynamisch nachführen | Collider = **vertikale Läufe lebender Zellen pro Spalte** (statt 1 Shape pro Zelle) → ~20–30 Boxen statt ~110 |
| Speicherdeckel: alte Geomods zurücksetzen | **Trümmer-Pool max 48** mit Ring-Reuse + TTL; Zellenzustand bleibt persistiert, nur Physik wird recycelt |
| Guerrilla: Pre-Fracture + Stress-System | **Lazy Fracture**: unbeschädigte Gebäude kosten exakt so viel wie heute (6 Boxen); erst der erste Treffer unterteilt in Zellen |
| Decals auf entfernten Faces löschen | Blut-Decals sind ein globaler Ring-Buffer (P2) und hängen nicht an Faces → Problem existiert nicht |
| Zerstörung begrenzt durch Munition | Munition/Haltbarkeit existiert bereits (P3); zusätzlich hartes Struktur-Budget |

**Neue Dateien (eigener Code):** `fracture_lib.gd` (deterministische
Box→konvexe-Scherben), `destructible.gd` (Zellenstruktur, Lazy-Fracture,
Stützprüfung, Einsturz), `destruction_system.gd` (Autoload: Trümmer-Pool,
Frame-Budget, Persistenz, Anbindung an Schuss/Explosion/Rammstoß/Greifer).

---

## C. Umsetzung und Verifikation (abgeschlossen)

### C1. Was gebaut wurde

| Datei | Aufgabe |
|---|---|
| `scripts/destruction/fracture_lib.gd` | Box → konvexe Scherben, Mesh-Cache, Schnitt-Budget |
| `scripts/destruction/destructible.gd` | Zellenstruktur, Lazy Fracture, Stützprüfung, Einsturz, Lauf-Collider, Zustands-Persistenz, Detail-Anker |
| `scripts/destruction/destruction_system.gd` | Autoload `Destruction`: Trümmer-Ringpool (48/TTL 22 s), Rebuild-Queue (1/Frame), `bullet_hit`/`carve`, Crush-Schaden, Save/Load |
| `scripts/world/berlin_detail.gd` | 52 Ortsteile, 22 benannte Straßen (inkl. A-100-Ring), Dach-/Möbel-Taxonomie |
| `scripts/world/berlin_facade.gd` | Attika/Shed/Mansard/Sattel, Traufgesims, Balkone/Loggien, Schaufenster, Schornstein |
| `scripts/world/berlin_props.gd` | 12 Straßenmöbel-Typen, je 1 Mesh, zerstörbar außer Bank/Poller/Hydrant |
| `tests/phase12_test.gd` | 28 Checks inkl. echter Raycast- und Rammstoß-Integration |
| `tests/perf_probe.gd` | Budget-Messung mit P11-Baseline-Vergleich (`-- p11`) |

Verdrahtet in: `project.godot` (Autoload), `world_streamer.gd` (LOD0 →
`Destructible` + Fassaden-Details + Möbel + Straßenschild), `gore.gd`
(Explosion → `carve`), `weapon_system.gd` (Hitscan → `bullet_hit`),
`sandbox_vehicle.gd` (Rammstoß → `carve`), `game.gd` (Save-Feld `destruction`),
`berlin_map.gd` (MAP_VERSION 10, 15 Landmarken, `all_districts()`),
`berlin_landmarks.gd` (6 neue Modelle + Silhouetten), `berlin_poi.gd` (26 POIs).

### C2. Berlin-Detailgrad nach Phase 12

- **72 Gebiete** = 20 Kernbezirke + 52 Ortsteile (Kernbezirke gewinnen immer).
- **22 benannte Hauptstraßen**; ein Chunk auf einer Arterialstraße wird
  `ROAD`, auch wenn die Bezirkszone etwas anderes sagt.
- **15 Wahrzeichen** (neu: Olympiastadion, East Side Gallery, Potsdamer Platz,
  Tempelhofer Feld, Schloss Charlottenburg, Bierpinsel).
- **26 POIs** (neu: Späti Alex, Konnopke's, KaDeWe, Abschnitt Lichtenberg,
  Bahnhof Alex, U5 Alex, Klinikum Neukölln, Spandauer Schrauberbude).
- **Dachformen** nach Ortstyp: Altbau Mansard/Sattel, Platte Flachdach mit
  Attika, Industrie Pultdach.

### C3. Zwei stille Godot-Fallen (Ursache + Beweis)

1. **`CollisionShape3D` unter Zwischen-`Node3D` = keine Kollision.**
   Beweis: identische Box an identischer Position, einmal direktes Kind
   (Ray trifft), einmal unter einem Holder-`Node3D` (Ray trifft nicht) —
   ohne Fehlermeldung, `disabled=false`, korrekte `global_position`.
   Fix: Shapes direkt an den Body, Verwaltung über eine Liste.
   Regressionstest prüft jetzt Hierarchie **und** echten Raycast.
2. **`SurfaceTool` mit gemischten UV-Vertices** → 144 Engine-Fehler, obwohl
   der Test grün war. Fix: Weltmaß-UVs in `_quad`/`_tri`/`shard_mesh`.

### C4. Test-Disziplin

Hart gepinnte Bestandszahlen wurden versionsunabhängig gemacht
(`LANDMARKS >= 9`, `MAP_VERSION >= 9`, `Werkstätten >= 2`,
`CATALOG >= 18`), damit jede weitere Berlin-Erweiterung nicht die
alten Phasen bricht. Neue Inhalte werden in `phase12_test` geprüft.

**Ergebnis:** P1–P12 **12/12 PASS**, 0 Fehler / 0 Warnungen,
Hauptszene 300 Frames exit 0.
