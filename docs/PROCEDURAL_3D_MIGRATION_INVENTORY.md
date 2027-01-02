# Inventar: prozedurale Godot-Geometrie → Blender-GLB

Stand: 2026-12-04. Das ist die Baseline für die schrittweise Migration; in diesem Audit wurde **noch kein Gameplay-Modell ersetzt**. Als separate POI-Innenraum-Verbesserungen verwenden Krankenhaus und Polizeistation KayKit-Einzelbetten, die Werkstatt einen KayKit-Schrank, und Flughafen/Flugplatz sowie Fern- und U-Bahn KayKit-Sofas; das Immobilienbüro nutzt einen KayKit-Besprechungstisch mit vier Stühlen. Spätis, Supermarkt, Tankstelle und Apotheke setzen ihre Regale aus gestapelten KayKit-Regalmodulen zusammen. Wiederholte Möbel werden nach Modell und Maßstab gebündelt; Funktionalität, Positionierung und Kollisionen bleiben in Godot. Phase 9 prüft Instanzzahl, Surface-Zahl und normalisierte Mesh-Grenzen. Die CI-Validierung ist strukturell, nicht als visuelle Abnahme gedacht.

### POI-Möbelmigration — vorhandene CC0-Modelle

| POI | Asset-Nutzung | Bündelung und technische Checks |
|---|---|---|
| Späti | Drei Rückwandregale plus zwei um 90° gedrehte Seitenregale aus gestapelten `fb_shelf_A_big`-Modulen (25 Instanzen; 2,2 m breit) | Ein-Surface-MultiMesh; Phase 9 prüft Anzahl, Surface-Zahl und Bodenpivot. |
| Polizeistation | Zwei `fb_bed_single_A`-Pritschen, 1,12 m breit | Ein-Surface-MultiMesh; Phase 9 prüft Instanzzahl und Bounds; Gitter, Raumhülle, ServicePoint und Gameplay bleiben unverändert in Godot. |
| Werkstatt | Ein `fb_cabinet_small`-Werkzeugschrank, 1,2 m breit | Ein-Surface-MultiMesh; Phase 9 prüft Instanzzahl und Bodenpivot; Hebebühne, Werkbank und Werkstatt-Logik bleiben in Godot. |
| Tankstelle | Vier Regalspalten mit je fünf gestapelten `fb_shelf_A_big`-Modulen (20 Instanzen; 1,8 m breit) | Ein-Surface-MultiMesh; Phase 9 prüft Anzahl, Surface-Zahl und Modulbreite. |
| Apotheke | Drei Regalspalten mit je fünf gestapelten `fb_shelf_A_big`-Modulen (15 Instanzen; 2,2 m breit) | Ein-Surface-MultiMesh; Phase 9 prüft Anzahl, Surface-Zahl und Modulbreite. |

Alle Modelle sind bereits vorhandene, in `assets/models/loot/CREDITS.md` als CC0 dokumentierte KayKit-Assets; es wurden dafür keine neuen Modelle erstellt. Bei fehlender oder nicht ladbarer Datei bleiben die prozeduralen Möbel-Fallbacks erhalten. Das ist ein Asset-/Strukturtest, keine visuelle Abnahme. Die Hüllen-Kollisionen, Interaktionen und Runtime-Platzierung verbleiben bei Godot.

## Audit-Methode und Abgrenzung

Durchsucht wurden `scripts/**/*.gd` und `scenes/**/*.tscn` nach `SurfaceTool`, `ArrayMesh`, `ImmediateMesh`, CSG-Knoten/-Typen, Godot-Primitive-Meshes und zugehörigen Surface-/Draw-APIs. Treffer: **71 GDScript-Dateien**, davon **68** mit `MeshInstance3D.new()` oder `MultiMeshInstance3D.new()`; **0** Szenendateien mit eingebetteter prozeduraler Mesh-Erzeugung. Die Treffer umfassen sowohl dauerhafte Modelle als auch Effekt-Meshes, Fallbacks und Mesh-Konvertierung. Die nachfolgenden Familien gruppieren diese Quellen nach sichtbarem Modellzweck; die Quellenliste am Ende hält den Suchumfang prüfbar.

Godot behält gemäß Masterprompt Welt-/Straßenlayout, Platzierung, Streaming, Instanziierung, Kollisionen, Beleuchtung/Material-Feinschliff, Physik, Animation und Gameplay. Es werden nur statische/geometrische Asset-Prototypen durch Blender-GLBs ersetzt. Dynamische Rotoren, Räder, Türen, Animationen und Effekt-Pools dürfen GLB-Teile bewegen/instanziieren; ihre Geometrie selbst soll aus exportierten Meshes stammen. Bereits geladene GLBs, reine Transform-/Materialoperationen, Kollisionsformen und HUD-Elemente sind keine neuen Blender-Modelle.

Zielpfad-Konvention für jede Tabellenzeile:

- Quellskript: `tools/blender/scripts/build_<asset-family>.py` (gemeinsame Modulskripte dürfen mehrere Zeilen exportieren).
- Spiel-Asset: `assets/models/generated/<category>/<asset>.glb`.
- LOD: getrennte GLBs `*_lod0.glb`, `*_lod1.glb` nur wenn Größe, Sichtweite oder Instanzzahl es rechtfertigen; Godot verwaltet Sichtbarkeits-/LOD-Wechsel und Kollision.

## Inventarliste — statische Modellfamilien und Ersatzpriorität

| Modellfamilie / Zweck | Fundort (Generator/Verwendung) | Kategorie | Priorität | Geplanter Blender-Skriptpfad → Godot-GLB |
|---|---|---|---|---|
| Berliner Chunk-Häuser: Wand-/Dachschalen, einfache Fassaden, Fernsilhouetten | `scripts/world/world_streamer.gd` (`_build_buildings_lod0`, `_build_buildings_merged`, `_shell`, LOD2 MultiMesh); Daten/Varianten aus `scripts/world/chunk_generator.gd` | Gebäude/Fassade | **Hoch** — Kern der ständig sichtbaren Stadt | `build_berlin_building_modules.py` → `environment/berlin_residential_module_lod0.glb`, `berlin_residential_module_lod1.glb` |
| Fassadenbauteile: Fenster-/Laibungs-, Balkon-, Dach-/Gesims- und Straßenfront-Details | `scripts/world/berlin_facade.gd`, Verbrauch in `world_streamer.gd` | Gebäude/Fassade | **Hoch** — nah/begehbar; derzeit Geometrie-/Boxmodule | `build_berlin_building_modules.py` → `environment/berlin_facade_modules_lod0.glb`, `berlin_facade_modules_lod1.glb` |
| Berliner Landmarken und ihre Low-LOD-Silhouetten | `scripts/world/berlin_landmarks.gd`, Platzierung `world_streamer.gd`; Potsdamer-Platz-Cluster wird bereits als GLB eingebunden (`scripts/world/downtown_cluster.gd`) | Gebäude/Fassade | **Hoch** — erkennbare Stadtsilhouette | `build_berlin_landmarks.py` → `environment/landmark_<name>_lod0.glb`, `landmark_<name>_lod1.glb`; vorhandene CC0-Cluster bleiben wiederverwendet |
| POI-Außenhüllen, Dächer, Türrahmen, Schilder, Innenmöbel, Zug-/Flughafen-Zusätze | `scripts/world/poi_builder.gd` (`build_shell`, `build_interior`, `build_silhouette`, `_shell`, typabhängige Möbelbauer) | Gebäude/Fassade + Props | **Hoch** — Missions-/Dienstorte, wiederholt begehbar | `build_poi_modules.py` → `environment/poi_shell_modules.glb`, `props/poi_fixture_modules.glb`; bestehende KayKit-/Loot-GLBs vorher wiederverwenden |
| Wohnungs-/Safehouse-Grundrisse, Wände, Decken, Einbauten und Box-Fallbacks | `scripts/world/safehouse_builder.gd`, `scripts/world/safehouse_interior.gd` | Gebäude/Fassade + Props | **Hoch** — begehbarer Spielerkern | `build_safehouse_modules.py` → `environment/safehouse_room_modules.glb`, `props/safehouse_fixture_modules.glb`; vorhandene Möbel-Skins bleiben Assets |
| Straßenflächen, Gehwegabschnitte, Bordsteine, Spurlinien, Zebrastreifen, Laternen und kleine Straßenmöbel | `scripts/world/world_streamer.gd` (`_add_road`, `_append_prop`, `_add_street_furniture` und Terrain-/Ground-Builder), `scripts/world/road_detail_lib.gd` | Prop/Straßenmobiliar + Umgebung | **Hoch** — sehr häufig und direkt sichtbar | `build_roadside_modules.py` → `environment/road_surface_modules.glb`, `props/street_furniture_modules.glb`; Layout/Markierungsplatzierung bleibt in Godot |
| Terrain-/Chunk-Höhenmesh und Boden-/Wasserflächen | `scripts/world/world_streamer.gd` (`_build_heightmap_mesh`, `_add_ground_quad`, `_add_water`), Rasterdaten aus `scripts/world/terrain_lib.gd` | Umgebung/Natur | **Hoch** — große sichtbare Fläche; daten-/seedabhängig | `build_terrain_tiles.py` → `environment/terrain_tile_<variant>.glb`; zuvor klären, ob die deterministischen Raster/Seeds als Varianten oder als Offline-Build-Inputs materialisiert werden |
| Standard-PKW-Karosserie-Fallback, Blaulicht, Ersatz-Radvisuals, Innenraum/Cockpit | `scripts/vehicle/sandbox_vehicle.gd` (`_build_chassis`, `_build_wheels`, `_build_passenger_interior`, `_add_cockpit_box`, `_append_box`). Primärpfad nutzt bereits CC0-Fahrzeug- und Rad-GLBs über `SkinLib`; ersetzen nur echte Code-Fallback-/Cockpit-Meshes | Fahrzeug | **Hoch** — Kern-Gameplay, aber vorhandene GLBs vorrangig behalten | `build_road_vehicle_modules.py` → `vehicles/road_vehicle_fallback.glb`, `vehicles/road_vehicle_cockpit_modules.glb`; keine zweite Karosserie parallel zu passenden CC0-Modellen |
| Motorrad: Rahmen/Tank/Sitz/Lenker, Zylinder-Radfallback, Fahrer- und Ego-Cockpitteile | `scripts/vehicle/sandbox_bike.gd` (`_build_chassis`, `_build_wheels`, `_build_rider`, `_build_riding_cockpit`) | Fahrzeug | **Hoch** — fahrbares Nah-/Ego-Modell | `build_motorcycle.py` → `vehicles/motorcycle_lod0.glb`, optional `motorcycle_lod1.glb`; Wheel-/Rider-Pivots separat benennen |
| Boot: Rumpf/Deck, Steuerstand, Geschütz | `scripts/vehicle/sandbox_boat.gd` (`_build_model`, `_build_helm_cockpit`, `_build_gun`) | Fahrzeug | **Hoch** — spielbares Nahmodell | `build_boat.py` → `vehicles/boat_lod0.glb`, bei Bedarf `boat_lod1.glb`; bewegliches Geschütz getrennt |
| Helikopter: Außenkörper, Cockpit, Haupt-/Heckrotor | `scripts/vehicle/sandbox_heli.gd` (`_build_mesh`, `_build_rotors`, `_build_cockpit`) | Fahrzeug | **Hoch** — steuerbares Fahrzeug/Ego-Kamera | `build_aircraft_batch.py` → `vehicles/helicopter_lod0.glb`, Rotoren als benannte Pivot-Meshes; optional LOD1 |
| Polizeihubschrauber: Rumpf, Fenster, Rotoren, Suchscheinwerfer | `scripts/vehicle/police_heli.gd` (`_build_mesh`, `_build_rotors`, `_build_spotlight`) | Fahrzeug | **Hoch** — Einsatz-/Silhouettenfahrzeug | `build_aircraft_batch.py` → `vehicles/police_helicopter_lod0.glb`, getrennte Rotor-/Scheinwerferteile |
| Kleinflugzeug: Rumpf, Nase, Flügel, Leitwerke, Fahrwerk, Steuerstand | `scripts/vehicle/sandbox_plane.gd` (`_build_mesh`, `_build_cockpit`) | Fahrzeug | **Hoch** — spielbares Fahrzeug/Ego-Kamera | `build_aircraft_batch.py` → `vehicles/small_aircraft_lod0.glb`, Steuer-/Fahrwerkspivots separat |
| Panzer: Wanne, Turm, Geschütz und Crewcompartment | `scripts/vehicle/sandbox_tank.gd` (`_build_model`, `_build_crew_compartment`) | Fahrzeug | **Hoch** — fahrbares Hero-Modell | `build_armored_vehicle.py` → `vehicles/tank_lod0.glb`, Turm/Geschütz mit eigenen Pivots |
| Tram: Außenkörper, Innenraum und Führerstand | `scripts/vehicle/sandbox_tram.gd` (`_build_model`, `_build_driver_cab`); beweglicher Verkehr aus `scripts/world/tram_line.gd` | Fahrzeug | **Hoch** — groß, wiederholt sichtbar | `build_transit_vehicles.py` → `vehicles/tram_lod0.glb`, optional LOD1 |
| Bus: Außenhülle, Fenster, Sitze und Haltestangen | `scripts/world/transit_bus.gd` (`_build_bus_mesh`, `_build_bus_interior`) | Fahrzeug | **Hoch** — wiederkehrender Verkehr, teils betreten | `build_transit_vehicles.py` → `vehicles/city_bus_lod0.glb`, optional LOD1 |
| Bahnzüge: Wagenkasten, Türen/Fenster und statische Zugdetails | `scripts/world/transit_system.gd` (`_build_train`, `_build_line_geometry`); Schienen-/Linieninstanzierung bleibt dynamisch | Fahrzeug + Umgebung | **Hoch** — große Verkehrssilhouette | `build_transit_vehicles.py` → `vehicles/train_car_lod0.glb`; Wagons modular instanziieren |
| Anhänger / Bootsanhänger | `scripts/vehicle/sandbox_trailer.gd` (`_build_mesh`), `scripts/vehicle/sandbox_boat_trailer.gd` (`_build_mesh`) | Fahrzeug | **Mittel** — nur mit Trailer-Gameplay aktiv | `build_trailers.py` → `vehicles/trailer_lod0.glb`, `boat_trailer_lod0.glb` |
| Viewmodel-Arme, Hand, Mittelfinger-/Gesten-Finger und Tritt-Stiefel | `scripts/player/viewmodel.gd` (`_make_arm`, `_build_gesture_digits`, `_add_gesture_digit`, Boot in `_ready`) | Sonstiges (Spielerfigur) | **Hoch** — permanent in Ego bei Aktionen; sichtbare Gesten sind Akzeptanzkriterium | `build_first_person_viewmodel.py` → `characters/player_viewmodel_arms.glb`; Finger/Hand sollen rig-/posefähig sein, Aktionsanimationen verbleiben in Godot |
| Nahkampf- und Zweihandvisuals/Fallback-Geometrie | `scripts/player/melee_system.gd`, `scripts/player/dual_wield.gd`, `scripts/player/weapon_system.gd`; bestehende Waffen-GLBs zuerst verwenden | Props/Waffen | **Hoch** — Ego-Aktionen, direkt kamera-nah | `build_weapon_accessories.py` → `weapons/melee_<type>.glb`; nur echte fehlende Modelle bauen |
| Fallschirmkappe und Leinen-/Gurtvisuals | `scripts/player/parachute.gd` (`_build_canopy`) | Prop | **Hoch** — sichtbar in Fall-/Landespiel | `build_parachute.py` → `props/parachute_canopy.glb`; Öffnen/Kappen/Leinenanimation in Godot |
| Prozeduraler Humanoid-Fallback: Körperteile, Gesicht, Haare, Accessoires | `scripts/npc/humanoid_rig.gd` (`_build`, `_get_part_mesh`, `_get_hero_mesh`); Fallbackpfade in `scripts/player/body_mesh.gd` und `scripts/npc/npc_dummy.gd` | Sonstiges (Figuren) | **Hoch** — nur Fallback, aber Figuren sind häufig und Hero/NPC-Nahansicht | `build_humanoid_fallbacks.py` → `characters/humanoid_fallback_lod0.glb`; vorhandene CC0-Charakter-GLBs/Skelette bevorzugen; Rig/Animation separat erhalten |
| Polizei-/Bauhelme und Polizeibänder | `scripts/npc/npc_ai.gd`; vorhandene CC0-Hut-GLBs werden teilweise bereits via `SkinLib` eingebunden | Prop | **Mittel** — sichtbare Accessoires; bestehende GLBs bevorzugen | `build_character_accessories.py` → `props/character_accessories.glb` |
| Ragdoll-/Knochen-Stubs und Debugkörper | `scripts/npc/ragdoll.gd`, `scripts/npc/glb_humanoid_rig.gd` | Sonstiges (Figuren/Debug) | **Niedrig** — nur Debug/Fallback bzw. vereinfachte Kollisionsvisualisierung | `build_ragdoll_debug_parts.py` → `characters/ragdoll_debug_parts.glb`; zuerst prüfen, ob dies kein reines Debug-/Physikobjekt ist |
| Vegetationsformen: generische Bäume, Büsche, Grasbüschel, Blumen/Detailflächen | `scripts/world/vegetation_lib.gd`, `scripts/world/park_system.gd`, Platzierung/Multimesh in `world_streamer.gd` | Umgebung/Natur | **Mittel** — häufig, vorhandene CC0-Bäume/Büsche sind bereits vorhanden | `build_vegetation_modules.py` → `nature/grass_clump.glb`, `flower_clump.glb`, bei Bedarf Baumvarianten; vorhandene CC0-Bäume wiederverwenden |
| Parkspezifische Einbauten, Wege-/Fels-/Kleinstgeometrie | `scripts/world/park_system.gd` (Viktoriapark/Mauerpark-Builder) | Umgebung/Natur | **Mittel** — nur aktive Park-POIs, LOD/Multimesh wichtig | `build_park_modules.py` → `environment/park_feature_modules.glb` |
| Ruinen, Fahrzeugwracks, Baumhaus | `scripts/world/world_feature_factory.gd` (`_build_ruin`, `_build_wreck`, `_build_treehouse`) | Umgebung/Natur | **Mittel** — seltene, markante Füll-/Missionselemente | `build_world_features.py` → `environment/ruin_lod0.glb`, `vehicles/wreck_lod0.glb`, `environment/treehouse_lod0.glb` |
| Airfield: Runway, Markierungen und Helipad | `scripts/world/airfield.gd`; ergänzende Flughafen-Geometrie in `scripts/world/poi_builder.gd` | Umgebung + Prop | **Mittel** — feste Standortgeometrie, Platzierung bleibt statisch | `build_airfield_modules.py` → `environment/runway_modules.glb`, `environment/helipad.glb` |
| Bahnsteige, Treppen, Schienen, Tramhaltestellen | `scripts/world/transit_stairs.gd`, `scripts/world/tram_line.gd`, `scripts/world/transit_system.gd` | Umgebung + Straßenmobiliar | **Mittel** — ortsgebunden, wiederverwendbare Module | `build_transit_environment.py` → `environment/transit_stairs.glb`, `rail_track_modules.glb`, `tram_stop_modules.glb` |
| Straßenseitige Props und wiederverwendbare Fabrikobjekte | `scripts/world/prop_factory.gd`, `scripts/world/berlin_props.gd`, `scripts/world/road_detail_lib.gd`, `scripts/loot/loot_container.gd` (Fallback) | Prop/Straßenmobiliar | **Mittel** — Häufigkeit und Nähe je Asset differieren | `build_street_props.py` → `props/street_prop_set.glb`; vorhandene Loot-/Möbel-/Kisten-GLBs bleiben bevorzugt |
| Missions-/Dienststellenmarker und -Props: Taxi, Verkehrswacht, Konflikt, Heist, Park, Rennen, Schule, Fähre, Abschleppen, Trailer, Courier, Fence | `scripts/world/{taxi_service,vigilante_service,kiez_conflict,heist_service,park_system,race_sign,flight_school_sign,flight_school,boat_haul_service,tow_service,trailer_service,courier_service,fence_spot,world_story_contact}.gd` | Prop/Sonstiges | **Niedrig bis Mittel** — meist seltene Standmarker; einzeln nach Sichtweite prüfen | `build_world_markers.py` → `props/world_marker_set.glb`; reine Billboard-/Text-/Interaktionslogik in Godot |
| Taxi-/Verbrecherfahrzeug-Custom-Meshes und Ersatzkisten | `scripts/world/taxi_service.gd`, `scripts/world/taxi_job.gd`, `scripts/world/vigilante_service.gd`; vorhandene Fahrzeug-/Loot-GLBs zuerst prüfen | Fahrzeug + Prop | **Mittel** — konkrete Missionsinstanzen | `build_mission_vehicle_props.py` → `vehicles/mission_vehicle_modules.glb`, `props/mission_crate.glb` |
| Transport-/Einsatzanhänger, Abschlepp-/Bootsservice und dynamische Bauteile | `scripts/world/tow_service.gd`, `scripts/world/trailer_service.gd`, `scripts/world/boat_haul_service.gd`, `scripts/vehicle/tank_shell.gd` | Fahrzeug + Prop | **Niedrig bis Mittel** — meist seltene Runtime-Objekte | `build_service_vehicle_parts.py` → `vehicles/service_vehicle_parts.glb`, `props/service_parts.glb`; Kräfte/Seile/Physik bleiben Godot |

## Inventarliste — dynamische Effekt-/Gameplay-Meshes

Diese Konstruktionen werden ebenfalls von Godot-Primitiven/`SurfaceTool` erzeugt, sind aber keine statischen Weltmodelle. Sie sollen im späteren Audit nicht vergessen werden: Geometrie auf einen oder wenige exportierte Cache-Meshes pro Effektfamilie umstellen; Ringpuffer, Pooling, MultiMesh-Instanzen, Materialien, Timing und Partikellogik in Godot lassen.

| Modellfamilie / Zweck | Fundort | Kategorie | Priorität | Geplanter Zielpfad |
|---|---|---|---|---|
| Blut-Decals, Streaks, Einschussringe, Splitter, Knochen-/Wundvisuals | `scripts/gore/gore.gd`, `scripts/npc/glb_humanoid_rig.gd` | Sonstiges (Effekt) | **Mittel** — häufig im Kampf, aber sehr einfache Shared-Meshes | `build_combat_effect_meshes.py` → `effects/combat_effect_meshes.glb` |
| Trümmer-/Frakturstücke | `scripts/destruction/fracture_lib.gd`, `scripts/destruction/destructible.gd`, `scripts/destruction/destruction_system.gd` | Sonstiges (Effekt/Gameplay) | **Mittel** — Treffer-/Zerstörungszustand | `build_fracture_library.py` → `effects/fracture_shard_set.glb`; Bruchauswahl/-physik bleibt Godot |
| Rauch-/Staub-/Feuer-/Gas-/Tränengas-/Regen-/Flüssigkeits-/Reifenrauch-/Trailmesh-Basistypen | `scripts/world/{sandbox_fire,sandbox_gas_cloud,weather_system,trail_system,fire_service}.gd`, `scripts/world/tear_gas_lib.gd`, `scripts/vehicle/sandbox_vehicle.gd`, `scripts/player/pee_system.gd` | Umgebung/Sonstiges (Effekt) | **Niedrig bis Mittel** — kurze/instanzierte Effekte | `build_effect_meshes.py` → `effects/environment_effect_meshes.glb`; Simulation/Animation bleibt Godot |
| Granaten, Wurf-/Kletter-/Einsatzmarker, Fähnchen und Zonen-Ringe | `scripts/player/grenade.gd`, `scripts/player/grenade_system.gd`, `scripts/player/lasso_system.gd`, `scripts/player/melee_system.gd`, `scripts/world/boat_haul_service.gd`, `scripts/core/mission_system.gd`, `scripts/world/fence_spot.gd` | Prop/Sonstiges | **Niedrig bis Mittel** — nur aktive Gameplay-Objekte | `build_gameplay_prop_meshes.py` → `props/gameplay_props.glb`, `effects/gameplay_markers.glb`; Physik-/Vorschau-Updates bleiben Godot |
| Fallback-Gasflasche, Dynamit/Granaten, Lootkisten/Container | `scripts/world/gas_bottle.gd`, `scripts/loot/loot_container.gd`, `scripts/player/grenade.gd`; GLB-Primärassets/Fallbacks individuell zu prüfen | Prop | **Mittel** — sichtbare Pickup-Objekte | `build_pickup_props.py` → `props/pickup_props.glb`; vorhandene CC0-Assets vor Eigenbau prüfen |
| Kleidung-/HUD-/Tuning-/Debug-Primitive | `scripts/player/clothing_system.gd`, `scripts/core/mission_system.gd`, `scripts/npc/npc_ai.gd`; UI-/Debug-Hilfsmesh-Konstruktionen | Sonstiges | **Niedrig** — zunächst trennen, ob echtes Weltmodell, UI oder Diagnose | `build_debug_and_ui_meshes.py` → nur falls im Spiel sichtbar `props/ui_world_markers.glb`; andernfalls entfernen statt migrieren |

## Bereits assetbasiert (nicht neu modellieren)

- **26 Fahrzeug-GLBs**, darunter PKW, Utility-Fahrzeuge, Boote und Tram; vier getrennte Rad-GLBs. `scripts/vehicle/sandbox_vehicle.gd`, `SkinLib` und `sandbox_boat.gd` nutzen diese Modelle bereits primär; die prozeduralen Fallbacks und cockpit/zusätzlichen Formen bleiben Inventar.
- **30 Charakter-GLBs** plus Animations-/Rig-Pipeline; `GLBHumanoidRig` ist das Primärmodell. `HumanoidRig` bleibt prozeduraler Fallback und ist daher separat priorisiert.
- **37 Loot-/Möbel-GLBs**, 10 Waffen-GLBs, 3 Natur-GLBs, 2 Props-GLBs und 3 Quaternius-Gebäude-Landmarken laut aktuellem Bestand. Diese zuerst wiederverwenden, bevor neue Blender-Assets gebaut werden.
- `SkinLib`/`SkinUtil` vereinigen oder transformieren bereits geladene Asset-Meshes zur Laufzeit. Diese Adapter sind keine Ersatzkandidaten für Modellierung; sie bleiben bis zu einem getrennten Performance-/Importentscheid bestehen.

## Erster Blender-Asset-Batch (Vorschlag)

**Batch 1 — drei verwandte Hochprioritäts-Luftfahrzeugmodelle:**

1. `scripts/vehicle/sandbox_plane.gd` → `vehicles/small_aircraft_lod0.glb` (Rumpf, Nase, Trag-/Leitwerk, Fahrwerk; Cockpit als eigenständige Baugruppe).
2. `scripts/vehicle/sandbox_heli.gd` → `vehicles/helicopter_lod0.glb` (Rumpf/Kabine; Haupt- und Heckrotor als separat benannte Objekte mit korrekten Drehpunkten).
3. `scripts/vehicle/police_heli.gd` → `vehicles/police_helicopter_lod0.glb` (Polizeirumpf, Rotoren, Suchscheinwerfer getrennt).

**Warum zuerst:** Diese drei fahrbaren, nahen Modelle werden derzeit tatsächlich aus wenigen Quadern/Primitiven gebaut und für Flugzeug/Helikopter ist im vorhandenen Fahrzeugordner kein passendes GLB nachgewiesen. Die vorhandene Spielphysik, Kamera, Kollisionen, Rotoranimation und Fahrzeugplatzierung bleiben in Godot. Vor dem Blender-Build zuerst freie CC0-Alternativen mit Primärlizenznachweis prüfen. Für die Geometrie gelten die Maße/Pivots aus den drei Generatoren; Blender-Skripte erzeugen LOD0 und getrennte rotierende Teile. Einen LOD1 nur nach Dreiecks-/Sichtweitenmessung ergänzen. Abnahme: GLB-Bounds/Pivots, sichtbares Cockpit in Ego-Kamera, Import-/Instanziierungstest in Godot, Rotorpivots, Kollision unverändert und In-Game-Screenshot. Maximal drei Modellierungsdurchläufe: Proportionen, Kanten/Komponenten, UV/Export.

**Status:** Der deterministische Builder `tools/blender/scripts/build_aircraft_batch.py` erzeugt die drei LOD0-Blockouts samt `.blend`-Quellen. Blender headless und der direkte Godot-`GLTFDocument`-Test bestanden in CI-Lauf `48296972040`; die vollständige Godot-Testmatrix bestand in `48296972159`. Der separate Straßenmöbel-Prototyp-Batch (`street_bench`, `street_bin`, `street_bollard`) basiert auf den in-project `BerlinProps`-Blockouts. Im Modellbestand wurde kein passendes lizenziertes Straßenmöbel-GLB gefunden. Die beiden bisherigen Asset-Familien bestanden in CI-Lauf `48298455556`; die vollständige Godot-Testmatrix bestand in `48298455430`. Danach folgte ein modularer Fassaden-Detail-Batch (`berlin_altbau_window_bay`, `berlin_altbau_balcony`, `berlin_plattenbau_loggia`) nach den projektinternen `BerlinFacade`-Proportionen. Blender/Godot bestand in `48301119289`, die vollständige Godot-Testmatrix in `48301119224`. Die Checks bestätigen Geometrie-/UV-Audits, Bounds, Straßenmöbel-Bodenpivots, Material-/Triangle-Budgets und Rotor-Pivots; die Fassaden-Wandanker sind per Builder-Konvention am Root-Ursprung angelegt. Das ersetzt keine visuelle Abnahme. Die neun generierten Modell-GLBs bleiben Review-Artefakte und sind weder visuell abgenommen noch in Gameplay verdrahtet. Run `53299179978` bestätigte erneut den Blender-/Godot-Import und erzeugte für `street_bench` Front-, Seiten- und Dreiviertel-Aufnahmen als kurzlebiges CI-Artefakt `street-bench-visual-review`; die vollständige Godot-Testmatrix `53299179972` bestand ebenfalls. Diese Aufnahmen sind noch nicht visuell freigegeben.

## Suchabdeckung: alle Trefferquellen (71 GDScripts)

```text
scripts/core/mission_system.gd
scripts/core/skin_lib.gd
scripts/core/skin_util.gd
scripts/destruction/destructible.gd
scripts/destruction/fracture_lib.gd
scripts/gore/gore.gd
scripts/loot/loot_container.gd
scripts/npc/glb_humanoid_rig.gd
scripts/npc/humanoid_rig.gd
scripts/npc/npc_ai.gd
scripts/player/clothing_system.gd
scripts/player/grenade.gd
scripts/player/grenade_system.gd
scripts/player/lasso_system.gd
scripts/player/melee_system.gd
scripts/player/parachute.gd
scripts/player/pee_system.gd
scripts/player/viewmodel.gd
scripts/vehicle/police_heli.gd
scripts/vehicle/sandbox_bike.gd
scripts/vehicle/sandbox_boat.gd
scripts/vehicle/sandbox_boat_trailer.gd
scripts/vehicle/sandbox_heli.gd
scripts/vehicle/sandbox_plane.gd
scripts/vehicle/sandbox_tank.gd
scripts/vehicle/sandbox_trailer.gd
scripts/vehicle/sandbox_tram.gd
scripts/vehicle/sandbox_vehicle.gd
scripts/vehicle/tank_shell.gd
scripts/world/airfield.gd
scripts/world/berlin_facade.gd
scripts/world/berlin_landmarks.gd
scripts/world/boat_haul_service.gd
scripts/world/courier_service.gd
scripts/world/crowd_system.gd
scripts/world/downtown_cluster.gd
scripts/world/fence_spot.gd
scripts/world/fire_service.gd
scripts/world/flight_school.gd
scripts/world/flight_school_sign.gd
scripts/world/heist_service.gd
scripts/world/impound_service.gd
scripts/world/kiez_conflict.gd
scripts/world/medic_service.gd
scripts/world/park_system.gd
scripts/world/poi_builder.gd
scripts/world/prop_factory.gd
scripts/world/race_sign.gd
scripts/world/race_system.gd
scripts/world/random_event_system.gd
scripts/world/safehouse_builder.gd
scripts/world/safehouse_interior.gd
scripts/world/sandbox_fire.gd
scripts/world/sandbox_gas_cloud.gd
scripts/world/surf_ladder.gd
scripts/world/taxi_job.gd
scripts/world/taxi_service.gd
scripts/world/tow_service.gd
scripts/world/traffic_manager.gd
scripts/world/trail_system.gd
scripts/world/trailer_service.gd
scripts/world/tram_line.gd
scripts/world/transit_bus.gd
scripts/world/transit_stairs.gd
scripts/world/transit_system.gd
scripts/world/vegetation_lib.gd
scripts/world/vigilante_service.gd
scripts/world/weather_system.gd
scripts/world/world_feature_factory.gd
scripts/world/world_story_contact.gd
scripts/world/world_streamer.gd
```

## Offene Audit-Risiken

- Der Suchlauf findet API-Konstruktoren, aber nicht zuverlässig zur Laufzeit zusammengesetzte Modellteile, Animationen mit Meshdeformation oder importierte Meshes, die per Vertexdaten verändert werden. Nach jedem Batch erneut statisch suchen und die betroffenen Szenen visuell kontrollieren.
- Daten-/Seed-abhängige Terrain-, Fassaden- und POI-Varianten brauchen eine Offline-Variantengenerierung oder modulare GLB-Bibliothek. Godot-Layout/Streaming bleibt unangetastet; nicht jede Zufallsvariation darf zu einer eigenen großen GLB-Datei werden.
- Detailstufen müssen nach realem Triangle-/Draw-Call-/Speicherbudget gewählt werden. Nicht für jedes kleine Prop LODs erzeugen.
- Visuelle Abnahme erfordert In-Game-Aufnahmen; ein erfolgreicher Blender-Export und Godot-Headless-Import allein bestätigt keine Qualität.
