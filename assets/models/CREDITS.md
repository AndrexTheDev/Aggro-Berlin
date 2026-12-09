# Low-Poly-Modell-Assets — Provenienz & Lizenz

Die unten aufgeführten importierten Fremdmodelle sind **CC0 1.0 Universal
(Public Domain)**. Sie dürfen frei (auch kommerziell) genutzt, verändert und
weitergegeben werden; Namensnennung ist nicht erforderlich. Projekt-eigene
Blender-Bauten unter `generated/` sind davon getrennt und werden hier nicht
als CC0 oder Drittanbieter-Assets ausgewiesen; ihre Build-Quelle und ihr Status
werden in einem eigenen Abschnitt dokumentiert.

## Quelle
- **Sammlung:** `Touhid-HZ/shooter-asset-library` — 3.300+ CC0-GLBs, repackt
  aus den CC0-Packs von **Kenney** (kenney.nl) und **Quaternius** (quaternius.com).
- **Repo:** https://github.com/Touhid-HZ/shooter-asset-library
- **Lizenz:** CC0-1.0, belegt durch `ATTRIBUTION.md` des Repos („All 3D models
  … released under the Creative Commons CC0 1.0 Universal license").
- **Bezug:** ausschließlich die 8 benötigten GLB-Dateien über die GitHub-API
  (`api.github.com/.../contents/assets/<kategorie>/<datei>.glb`, base64),
  **nicht** das 274-MB-Gesamt-Repo.

## Projekt-eigene Blender-Modelle (`generated/`)

Der erste Build-Batch ist als reproduzierbarer Generator vorbereitet, aber noch
nicht gebaut oder in Godot zugewiesen. `tools/blender/scripts/build_aircraft_batch.py`
erzeugt die `.blend`-Quellen und GLBs für Kleinflugzeug, zivilen Helikopter und
Polizeihubschrauber. Diese Geometrie ist projekt-eigen und verwendet keine
Drittanbieter-Meshes oder Texturen; sie wird daher nicht unter die unten
aufgeführten Fremdmodell-CC0-Nachweise subsumiert. Die Freigabe/Projektlizenz
ist separat zu dokumentieren, bevor die GLBs verteilt oder integriert werden.

## Importierte Modelle (17 GLBs, ~2.466 KB)
| Datei | Original | Autor | Kategorie |
|---|---|---|---|
| `vehicles/sedan.glb` | q-cars-normalcar1 | Quaternius | Zivilfahrzeug |
| `vehicles/police.glb` | q-cars-cop | Quaternius | Polizeifahrzeug |
| `vehicles/taxi.glb` | q-cars-taxi | Quaternius | Taxi |
| `vehicles/suv.glb` | q-cars-suv | Quaternius | SUV |
| `vehicles/sport.glb` | q-cars-sportscar | Quaternius | Sportwagen |
| `characters/human.glb` | scitizia multidao_01 | kayquer (kkyqr) | Fußgänger (realistisch) |
| `characters/crowd_1.glb` | scitizia multidao_02 | kayquer (kkyqr) | Fußgängerin (realistisch) |
| `characters/crowd_2.glb` | scitizia multidao_03 | kayquer (kkyqr) | Älterer Fußgänger (realistisch) |
| `characters/crowd_3.glb` | scitizia multidao_04 | kayquer (kkyqr) | Ältere Fußgängerin (realistisch) |
| `characters/crowd_4.glb` | scitizia multidao_05 | kayquer (kkyqr) | Passant (realistisch) |
| `characters/crowd_5.glb` | scitizia multidao_06 | kayquer (kkyqr) | Passantin (realistisch) |
| `characters/crowd_6.glb` | scitizia multidao_07 | kayquer (kkyqr) | Passant (realistisch) |
| `characters/crowd_7.glb` | scitizia multidao_08 | kayquer (kkyqr) | Passantin (realistisch) |
| `weapons/pistol.glb` | k-weapon-pistol | Kenney | Pistole |
| `weapons/smg.glb` | k-weapon-machinegun | Kenney | MP/SMG |
| `weapons/shotgun.glb` | k-weapon-shotgun | Kenney | Pumpgun |
| `weapons/rifle.glb` | q-guns50-assaultrifle-1 | Quaternius | Sturmgewehr |

## Phase 36 — SUV/Sportwagen (Quaternius „Cars“-Pack)
Phase 33 importierte Fahrzeuge waren drei; Phase 36 ergänzt **zwei weitere
Modelle** desselben Pakets:
- `vehicles/suv.glb` ← `q-cars-suv` (via `Touhid-HZ/shooter-asset-library`,
  `assets/vehicles/q-cars-suv.glb`),
- `vehicles/sport.glb` ← `q-cars-sportscar` (ebenfalls via Touhid-HZ-Repack).

**Lizenz (verifiziert 2026-12-04):** Quaternius-Pack-Seite „Cars Pack"
(https://quaternius.com/packs/cars.html) nennt als License explizit
**CC0** mit Link auf https://creativecommons.org/publicdomain/zero/1.0/ .
Das Touhid-HZ-ATTRIBUTION.md stuft alle Modelle des Repos ebenfalls als
CC0-1.0 ein. Die beiden GLBs referenzieren **keine externen Texturen**
(materialfarben, 6/7 Materialien, per `trimesh` konvertiert) → self-contained.
Kenney `k-cars-*` wurden NICHT übernommen: sie verweisen auf eine im Repack
fehlende externe `Textures/colormap.png` (unbrauchbar, in Phase 33 bereits
verworfen).

## Phase 34 — realistische Menschen (Scitizia, CC0)
Die blockige Kenney-Figur (`human.glb`, Phase 33) wurde durch **realistische,
durchgehende Scitizia-Menschen** ersetzt (ausdrücklich „keine Blocky-Menschen").
- **Quelle:** `kayquer/scitizia-pessoas-64` — https://github.com/kayquer/scitizia-pessoas-64
  (Itch: https://kkyqr.itch.io/scitizia-people). **Lizenz: CC0-1.0**, belegt durch
  die `LICENSE`-Datei des Repos („Creative Commons Legal Code — CC0 1.0 Universal").
- **Auswahl:** 8 Crowd-Varianten (`multidao_01..08`, „Multidão"-Figuranten):
  Mann/Frau/älterer Mann/ältere Frau + vier weitere Figuren, verschiedene Kleidung. Je **ein durchgehendes
  Skinned-Mesh** (~1.166–1.226 Tris, 19-Bone-Rig; größte Datei crowd_6 mit
  198 KB) mit **eingebetteter 256×512-PNG-Textur**
  (Y up, Blick nach +Z, Füße auf y = 0, Höhe 1,57–1,93 m).
- **Bezug:** nur die 8 benötigten GLBs über die GitHub-API (base64), nicht das
  37-MB-Gesamt-Repo. crowd_4..7 wurden in Phase 36 ergänzt (gleiche Provenienz,
  gleiche CC0-Lizenz); größte Datei ist crowd_6 mit ~198 KB (unter dem
  200-KB-Limit, im Test geprüft).
- **Footprint-Optimierung:** die 10 Skelett-Animations-Clips wurden aus den GLBs
  **gestrippt** (die Fern-Crowd driftet prozedural, MultiMesh kann keine
  Per-Instanz-Skelett-Animation) → je Datei ~165–179 KB statt ~250–271 KB
  (`.cache/strip_glb_anim.py`, kompakter BIN-Chunk, Khronos-konform).
- **Lizenzhinweis Quaternius:** Die bereits in Phase 33 importierten Quaternius-
  Kopien (Autos/Gewehr) bleiben CC0 (Provenienz oben). Für **neue** Assets wird
  Quaternius gemieden, da die aktuelle QAL v1.0 (28.08.2026) Roh-Redistribution
  verbietet; Scitizia ist explizit CC0 und unkritisch.

## Anpassungen („passend gemacht")
- **Self-contained:** Quaternius-Autos und alle Waffen nutzen flache
  Material-Farben (keine externen Texturen). Die Scitizia-Menschen bringen ihre
  **PNG-Textur eingebettet** im GLB mit (kein externer Download, keine fehlende
  Referenz) — die benötigte `.png` steckt fest in der Datei.
- **Fahrzeuge/Waffen — Vertex-Color-Baking:** `SkinLib` merged zur Laufzeit alle
  Oberflächen zu **einem** ArrayMesh und backt die Material-Farben als Vertex-Colors
  → **1 Draw Call pro Modell**, mehrfarbig, keine Textur-Abhängigkeit.
- **Menschen — Textur-Pfad (Phase 34):** `SkinLib._get_textured_human` behält UVs
  und die echte PNG-Textur (realistischer Look statt Blocky), backt zusätzlich
  Vertex-Colors aus der Textur (Kompatibilität/Fallback) und normalisiert auf 1.8 m.
  Gerendert wird die Textur (`vertex_color_use_as_albedo = false`), 1 Mesh/Draw Call.
- **Normalisierung:** Autos auf die Spiel-Karosserie (1.7 × 1.15 × 3.5 m,
  Basis y ≈ 0.12), Mensch auf 1.8 m (Füße y = 0), Waffen auf typische Länge
  (0.34–0.72 m, Lauf nach −Z, Muzzle-Marker am vorderen Ende).

## Einbindung
`SkinLib` (Autoload) lädt die GLBs zur Laufzeit via `GLTFDocument.append_from_file`
→ `generate_scene` (kein Editor-Import, Template-Build-tauglich), merged + backt
+ normalisiert einmalig und cached die Meshes (geteilt). Integration:
- **Fahrzeuge:** `SandboxVehicle._chassis_mi` nutzt den Karosserie-Skin; Collider,
  Räder, Physik und `paint_color` bleiben unverändert (Wunsch-Lack tönt das
  Vertex-Material ein, Standard-Lack zeigt die Modell-Lackierung).
- **Menschen:** `CrowdSystem` nutzt **8 realistische Varianten** (`get_human_variants`),
  je eine MultiMeshInstance (1 Draw Call pro Variante), Round-Robin verteilt →
  120 Fern-Passanten, lebendige Vielfalt statt einheitlicher Blocky-Menschen.
  Nahe NPCs/Spieler behalten ihr prozedurales Rig (Animation/Gore/Outfit-Kompatibilität).
- **Waffen:** FP/TP-Visual nutzt den Waffen-Skin (mit Muzzle-Marker); der modulare
  `WeaponMeshAssembler` bleibt für Werkbank/Vorschau und nicht gemappte Waffen.

Fehlende Modelle fallen automatisch auf die prozeduralen Meshes zurück. Das
iGPU-Gesetz bleibt unangetastet (keine neuen Lichter, kein GI/SSR, keine
GPU-Partikel). GDScript bleibt 100 % eigen.

> Für einen späteren PCK-Export die GLBs in den Export-Include-Filter aufnehmen
> (`*.glb`). Aktuell läuft das Projekt direkt aus dem Quellordner (`--path .`).

## Phase 42 — Quaternius Nature (CC0, Baumbestand)
Die prozeduralen Kegel-/Kugel-Vegetation-Meshes (VegetationLib, Phase 20)
wurden durch kleine, echte Quaternius-Modelle ersetzt — gleiche MultiMesh-
Pipeline, 1 Draw Call pro Art, Farben als Vertex-Colors gebacken.

| Datei | Original | Autor | Kategorie |
|---|---|---|---|
| `nature/q-nature150-pinetree-1.glb` | q-nature150-pinetree-1 | Quaternius (150 Low-Poly Nature Models) | Wald-Kiefer (FOREST) |
| `nature/q-nature150-commontree-1.glb` | q-nature150-commontree-1 | Quaternius (150 Low-Poly Nature Models) | Laubbaum (PARK) |
| `nature/q-nature150-bush-1.glb` | q-nature150-bush-1 | Quaternius (150 Low-Poly Nature Models) | Busch/Unterbewuchs |

- **Bezug:** `Touhid-HZ/shooter-asset-library` (`assets/nature/…`, siehe Phase 33
  für Repo-Details). **Lizenz:** CC0-1.0 (ATTRIBUTION.md: „Quaternius
  150-lowpoly-nature-models | 150 | CC0“).
- **Verifiziert self-contained:** GLB-JSON-Chunk geprüft — **keine
  `images[]`/`buffers[]` mit `uri`** (keinerlei externe Textur-/Buffer-URIs);
  Materialien sind Einzel-PBR-Materialien mit `baseColorFactor` (flat), die als
  Vertex-Colors in ein einziges ArrayMesh gebacken werden.
- **Bewusst NICHT kopiert:** `q-stylized-nature-*` (2,4–2,8 MB, ungeeignet
  groß & Parse-Verdacht 0 meshes), `q-trees-*` (T3-Basis, 30 KB, schick wäre
  das gemeinere Laubbaummodell — der Low-Poly-Mix der `q-nature150`-Serie
  passt besser zur Kiez-Berlin-Stilistik), `k-*`-Nature (Kenney-Repack OHNE
  eingebettete `colormap.png` — siehe Phase 33/35).
- Gesamtimport: **~314 KB** (3 GLBs); Vegetations-Pipeline unverändert
  (MultiMesh, Schatten nur Bäume, 0 Lichter/Post).

## Phase 42 — Quaternius Downtown City Megakit (CC0, Potsdamer Platz)
Drei echte Downtown-Tower ersetzen die prozedurale Boxen-Gruppe rund um
das Potsdamer-Platz-Wahrzeichen (`world_streamer._add_landmarks`, LOD0;
`downtown_cluster.gd`). Die Box-Stadt-Berlin bleibt der Rest der Karte.

| Datei | Original | Autor | Größe |
|---|---|---|---|
| `buildings/q-downtown-building-large-2.glb` | q-downtown-building-large-2 | Quaternius (Downtown City Megakit) | 7,76 MB |
| `buildings/q-downtown-building-medium-2-001.glb` | q-downtown-building-medium-2-001 | Quaternius (Downtown City Megakit) | 6,23 MB |
| `buildings/q-downtown-building-small-1.glb` | q-downtown-building-small-1 | Quaternius (Downtown City Megakit) | 6,12 MB |
| **Summe** | | | **~20 MB** |

- **Bezug:** `Touhid-HZ/shooter-asset-library` (`assets/buildings/…`,
  git-blobs-API, base64). **Lizenz:** CC0-1.0 (ATTRIBUTION.md: „Quaternius
  downtowncitymegakit | 153 | CC0“; AST zuletzt 2026-12-07 gegen
  creativecommons.org/publicdomain/zero/1.0/ geprüft).
- **Verifiziert mit den echten Bytes** (die 7,7/6,2/6,1-MB-GLBs wurden
  vollständig geladen und der GLB-JSON-Chunk geparst): **keine externen
  `images[].uri`/`buffers[].uri`** — 15–19 eingebettete Texturen
  (Albedo/Normal/Fake-Interior, 3,6–4,3 MB pro Gebäude). Meshes:
  18k–45k Tris je Gebäude, 12–13 Primitives. Material-Familien:
  `MI_RedBrick(_Pale)`, `MI_Glass`, `MI_FakeInterior_*`, `MI_Trim*`.
- **Bewusst NICHT importiert:** alle übrigen 150 Modelle des Packs
  (Dächer/Wände/Möbel — kein Bedarf, Berlin bleibt Boxen) und die
  1K-AmbientCG-Fassaden (CC0, aber Fenster-Emission passt nicht zur
  Berlin-Nachtfenster-Logik).
- Kollision: 1 BoxShape3D je Gebäude (AABB aus Accessor-min/max,
  0,4 m eingefasst), StaticBody-Ebene 1 wie Landmarken; LOD0 only.
- Budget: Repo von ~9 MB auf **~29 MB** getrackt; Ziel < 250 MB
  unverändert; jede Datei < 25 MB (GitHub-Hardlimit), LFS nicht nötig.
- Anmerkung: eine frühere „Self-contained ✔"-Notiz im Research-Log
  stammte von einem 0-Byte-Download (Contents-API liefert bei >1 MB
  `encoding=none`); die echte Prüfung (git-blobs, vollständige Bytes)
  bestätigt die Aussage, wurde aber komplett neu gemacht und ist die
  maßgebliche Quelle.

## Phase 52 — Vollständige Real-Modell-Bibliothek (Kenney & Scitizia, CC0)

Erweiterung der CC0-Bibliothek: alle neu importierten GLBs wurden
**self-contained** gemacht — die von Kenney referenzierte externe
`Textures/colormap.png` wurde je Kit einmal geladen und als `bufferView` +
`mimeType: image/png` **direkt in die GLB eingebettet** (GLB-JSON-Chunk
neugepackt, Khronos-konform, 4-Byte-Alignment). Verifiziert: 78 GLBs im
Ordner, **keine externen `images[].uri`/`buffers[].uri`** übrig, Gesamt-
Modellbestand ~195k Tris, 33 MB (Ziel < 250 MB, Hardlimit 25 MB/Datei).

### Quelle A — Kenney (kenney.nl), CC0-1.0
- **Bezug:** Mirror `shorepine/kenney` (Beschreibung: „The full Kenney game-asset
  library (CC0), organized so the Tulip asset service can serve any file by a
  stable path … All art is Kenney's, released under Creative Commons Zero“),
  KENNEY IC-Meldung: https://github.com/shorepine/kenney ; Original-Packs
  (Car Kit, Train Kit, Watercraft Kit, Blaster Kit) und Lizenztext:
  https://kenney.nl — Kenney veröffentlicht alle Assets als CC0
  (https://creativecommons.org/publicdomain/zero/1.0/), Attributierung nicht
  erforderlich (kenney.nl/support erwünscht, hier zitiert).
- **Kits:** 3d/car (Car Kit), 3d/train (Train Kit), 3d/watercraft (Watercraft
  Kit), 3d/blaster (Blaster Kit), 3d/prototype (Prototype Kit — nur die beiden
  Kopfbedeckungen `hat-cap`/`hat-hard`, 32/48 Tris).
- Aus dem Car-Kit wurde der reine Würfel `box.glb` (12 Tris, kein Lkw-Körper)
  ebenso verworfen wie `boat-row-small.glb` (Orientierung/Größe unpassend).
- Aus dem Blaster-Kit wurden die vier Alternativ-Receiver `blaster-a…d` nicht
  übernommen (Sci-Fi-Optik passt nicht ins Berlin-Setting, kein Code-Pfad nutzte
  sie — Audit „toter Speicher"); erhalten sind die Modul-Teile (Mündung,
  Visier, Magazin).

| Datei | Original (Kit) | Verwendung |
|---|---|---|
| `vehicles/ambulance.glb` | car/ambulance | Krankentransport/Rettung |
| `vehicles/firetruck.glb` | car/firetruck | Feuerwehr |
| `vehicles/garbage_truck.glb` | car/garbage-truck | Müllabfuhr |
| `vehicles/delivery.glb` | car/delivery | Lieferwagen |
| `vehicles/delivery_flat.glb` | car/delivery-flat | Lieferwagen (Pritsche) |
| `vehicles/hatchback_sports.glb` | car/hatchback-sports | Zivilwagen sportlich |
| `vehicles/suv_luxury.glb` | car/suv-luxury | Luxus-SUV |
| `vehicles/sedan_sports.glb` | car/sedan-sports | Sportlimousine |
| `vehicles/truck.glb` | car/truck | LKW |
| `vehicles/truck_flat.glb` | car/truck-flat | LKW (Pritsche) |
| `vehicles/van.glb` | car/van | Transporter |
| `vehicles/race.glb` | car/race | Rennwagen |
| `vehicles/race_future.glb` | car/race-future | Rennwagen (futuristisch) |
| `vehicles/wheel_default.glb` | car/wheel-default | Rad (zivil) |
| `vehicles/wheel_dark.glb` | car/wheel-dark | Rad (dunkel) |
| `vehicles/wheel_racing.glb` | car/wheel-racing | Rad (Rennsport) |
| `vehicles/wheel_truck.glb` | car/wheel-truck | Rad (LKW) |
| `vehicles/tram.glb` | train/train-electric-city-a | Straßenbahn (Tram) |
| `vehicles/boat_speed_a.glb` | watercraft/boat-speed-a | Motorboot |
| `vehicles/boat_speed_c.glb` | watercraft/boat-speed-c | Motorboot (Variante) |
| `vehicles/boat_fishing_small.glb` | watercraft/boat-fishing-small | Fischerboot |
| `weapons/silencer_small.glb` | blaster/silencer-small | Mündungsmodul |
| `weapons/silencer_large.glb` | blaster/silencer-larger | Mündungsmodul (groß) |
| `weapons/scope_small.glb` | blaster/scope-small | Visier-Modul (rot) |
| `weapons/scope_large.glb` | blaster/scope-large-a | Visier-Modul (Zielfernrohr) |
| `weapons/clip_small.glb` | blaster/clip-small | Magazin-Modul |
| `weapons/clip_large.glb` | blaster/clip-large | Magazin-Modul (groß) |
| `props/hat_cap.glb` | prototype/hat-cap | Polizei-Mütze (Prop am head-Bone) |
| `props/hat_hard.glb` | prototype/hat-hard | NOOSE/SEK-Helm (Prop am head-Bone) |

### Quelle B — Scitizia „Pessoas" (kayquer/kkyqr), CC0-1.0
- **Bezug:** `kayquer/scitizia-pessoas-64` — https://github.com/kayquer/scitizia-pessoas-64
  **Lizenz:** CC0-1.0 (LICENSE des Repos: „Creative Commons Legal Code — CC0 1.0 Universal"),
  Itch: https://kkyqr.itch.io/scitizia-people.
- **Inhalte:** jeder GLB = 1 Skinned-Mesh (~1,6–1,75k Tris, 19-Bone-Rig,
  eingebettete PNG-Textur, **10 echte Skelett-Animationen**:
  `acenar` (Winken), `andar` (Gehen), `apontar` (Zeigen), `comemorar` (Jubeln),
  `correr` (Laufen), `empurrar` (Schieben), `parado` (Idle), `pular` (Springen),
  `sentar` (Sitzen), `torcer` (Anfeuern)).
- **Erweiterte Auswahl** (zusätzlich zu `human.glb`/`crowd_1..7.glb`):
  - Zivilisten: `characters/bento.glb`, `breno.glb`, `caetano.glb`, `cardim.glb`,
    `cody.glb`, `dito.glb`, `fiona.glb`, `ines.glb`, `lu.glb`, `lucia.glb`,
    `marta.glb`, `rosa.glb`, `tiao.glb`, `zelia.glb`
  - Uniform-Träger (Ordner/Piloten): `characters/piloto_h01..h04.glb`,
    `piloto_m01..m04.glb` — geeignet für Polizei/Wachdienst/Gang-Look.
- **Animation-Stripping gilt NICHT für die neuen Dateien** — die Clips bleiben
  drin, weil Spieler/NPCs echte Animationen brauchen. Die MultiMesh-Crowd nutzt
  weiterhin die 8 strippten `crowd_*.glb`.

### Nicht gefunden (bewusst offen)
- **Hubschrauber, Flugzeug, Panzer, Motorrad:** In den geprüften, lizenz-
  sicheren GitHub-Quellen (Kenney/Scitizia/KayKit, CC0) existiert **kein**
  passendes GLB. Quaternius-Packs enthalten teilweise solche Modelle, werden
  aber seit Phase 33/34 gemieden (QAL v1.0 Roh-Redistributions-Verbot). Diese
  vier Klassen behalten vorerst ihre prozeduralen Meshes; sobald ein CC0-GLB
  vorliegt, greift dieselbe Import-Pipeline (Download → Self-contain → GLB →
  SkinLib).
- **Weitere LKW-Karosserien:** Kenney Car Kit (oben) abgedeckt; Kenney
  Retro-Urban (`truck-green/grey(-cargo)`) wurde NICHT übernommen — die
  GLBs referenzieren ein inhaltlich fremdes `truck_alien.png`.

### Einbindung (Code-Pfad, Phase 52)
- **Oberflächen-Treue:** `SkinLib._load_merged` merged ein Modell zur Laufzeit in
  EIN ArrayMesh, erhält aber **eine Oberfläche pro GLB-Primitive** (UVs, Index,
  Normalen, Original-Materialien mit eingebetteter Colormap-Textur bzw. flachen
  Farben). Das frühere Vertex-Color-Baking ist ersatzlos entfallen — sonst
  rendern die texturierten Kenney-GLBs weiß. `_bake_transform` skaliert/
  versetzt das Mesh (Normalen via inverser Skalierung), Materialien bleiben.
- **Fahrzeuge:** `get_vehicle_skin(rolle)` — Tabelle `VEHICLE_SKINS`, Zielmaße +
  Basis-Y pro Fahrzeug (Truck 2.2×2.1×4.6 m etc.). Normalisierung nicht-uniform
  exakt auf die Zielbox, Bug = +Z (Spielkonvention; Boote/Tram verifiziert
  anhand der Vertices: Bug schmaler am +Z-Ende). SandboxVehicle mappt
  `vehicle_id`/Feuerwehr/Rettung/Tow/Müll/Taxi/Race auf diese Rollen;
  ziviler Verkehr bekommt zufällige GLB-Karosserien.
- **Räder:** `get_wheel_skin(kind)` — echte Kenney-Räder (default/dark/racing/
  truck), Radachse = X (VehicleWheel3D-Konvention), Durchmesser 0.7 m,
  Zentrum-auf-Ursprung. 4× Draw Calls pro Fahrzeug (geteiltes Mesh).
- **Boote:** Kenney-Watercraft-Rümpfe (`boat_speed*`, `boat_fishing_small`),
  `base_y=-0.25` (Tiefgang). **Tram:** 3× `tram.glb`-Wagenträger à 5.7 m
  (17.1 m Gelenkwagen), Stromabnehmer bleibt Symbol-Geometrie.
- **Waffen (Werkbank):** `build_receiver_skin` = kompletter GLB-Receiver
  (pistol/smg/shotgun/rifle, zentriert, Länge 0.34/0.46/0.62/0.72 m);
  `build_attachment_skin` = echte Kenney-Blaster-Teile (scope/silencer/clip)
  für Visier/Mündung/Magazin. Module ohne reales Gegenstück (Läufe,
  Kettensäge, Unterlauf) sind reine Stat-Module — der Assembler erzeugt für
  sie KEIN Mesh mehr, nur noch leere Slot-Knoten (`set_explode` bleibt).
  `WeaponMeshAssembler` erzeugt ausschließlich GLB-basierte Teile.
- **Charaktere:** `GLBHumanoidRig extends HumanoidRig` — Scitizia-Skinned-Mesh
  aus `instantiate_character()` (GLTFDocument-Prototyp + `duplicate()`; Meshes/
  Materialien geteilt, Skelett+Animationen erhalten). Gleiche Aufrufer-API wie
  das prozedurale Rig (bones/update_locomotion/flinch/sever/reset_bind_pose/
  apply_outfit/start_death_fall). Lokomotion = echte Clips (parado/andar/correr,
  Blend 0,25 s, Speed-Scale), Hit/Land = Wurzel-Federimpuls, Wunden = Discs am
  nächsten BoneAttachment (max 12), Sever = Bone-Pose-Scale 0 + Stumpf-Caps,
  Tod = gewurzelte Pose-Animation (kein Physik-Ragdoll für GLB-Rigs).
  NpcDummy-Standard = GLB-Zivilist (Fallback prozedural); Player = CODY;
  Polizei/NOOSE = `piloto_*` + Kenney-Kappe/Helm am head-Bone.
- **Crowd:** unverändert — `_get_textured_human` (UVs + Textur, 1.8 m).
