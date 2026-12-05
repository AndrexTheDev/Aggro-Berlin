# Phase 23 — Schiene & Ordnung: BVG-Tram, Polizei-Straßensperren & Abschleppdienst

Stand: 2026-12-05 · Recherche vor dem Bau (A–E), Verifikation nach dem Lauf (F).
Projektregeln: 100 % eigenes GDScript, keine Fremdassets/Fremdcode, Lizenzen nur
per GitHub-API (bei NOASSERTION echte LICENSE lesen), `gl_compatibility`/iGPU-Budget
(60 FPS, keine GI/SSR/Compute, keine GPU-Partikel), reine Statik-Libs für headless
Tests, pro Phase eigener Test + Voll-Regression + Perf-Delta, deutsche Doku.

## A. GTA5-Soll (Mechaniken)

| Feature | GTA-Vorbild | Quelle | Übernahme |
|---|---|---|---|
| **Tram/Schiene** | Los Santos Transit Metro: fährt eine feste Schleife, **hält an 10 Stationen**, stoppt bei Hindernissen, unzerstörbar; Spieler fährt mit (in V nicht selbst steuerbar) | Grand Theft Wiki Tram [1], GTABase Metro Train [2], GTA Wiki Davis Station [3] | `TramLib` + `SandboxTram` + `TramLine`: feste Rechteck-Schleife auf dem Straßenraster, **8 Stationen** (echte M10-Namen), KI fährt + hält, **Spieler darf kapern und selbst fahren** (Sandbox-Freiheit, dokumentierte Abweichung), stoppt bei Hindernis, unzerstörbar |
| **Straßensperren** | Ab **3 Sternen**: Polizeiautos quer zur Straße, **Spike Strips** (Nagelstreifen) platzen Reifen; 3★ = 2 Fahrzeuge, 4/5★ = 4; Spawn-Chance 12/18/30 %; Polizisten steigen nach und verfolgen; Kettenfahrzeuge (Rhino) immun gegen Spikes | GTA Wiki Wanted Level [4], Grand Theft Wiki Wanted [5], GTA Wiki Roadblocks [6], Spike Strips [7] | `PoliceLib` + TrafficManager-Upgrade: Sperre ab **3★** (vorher 4), **2/4 Polizeiautos + 3 Barrieren + Nagelstreifen**, Chance pro Takt, Reifenplatzer → Tempo ×0,45 + Lenk-Zug, Panzer immun |
| **Wanted-Eskalation** | Pro Stern langsamerer Abbau: 30/45/60/75/90 s je Stern | Grand Theft Wiki Wanted [5] | `PoliceLib.decay_rate` — Game-Heat klingt stufenabhängig ab (vorher pauschal 3/s) |
| **Abschleppdienst** | Tonya „Pulling Favors": Abschleppwagen, Haken ans liegengebliebene Auto, zur Verwahrstelle/Werkstatt bringen, Gold bei Zeit + ohne Abreißen | GTA Wiki Pulling Favors [8], VGFAQ Towing Guide [9] | `TowLib` + `TowService`: KiezFon-Job, Abschleppwagen mit Kran, Auto hakt automatisch, folgt dem Wagen, Abgabe in der Zone → **50×(L+1)²**, Aussteigen = Abbruch |

## B. Berlin-Bezug

- **Tram-Linie M10** (BVG MetroTram): reale Linie **U Turmstr. ↔ S+U Warschauer Str.**,
  **28 Haltestellen**, ~46 min, fährt durch Moabit/Hauptbahnhof/Nordbahnhof/
  Prenzlauer Berg/Friedrichshain [10][11]. Seit 09.2023 Verlängerung zur Turmstraße
  (2,2 km, 5 neue barrierefreie Haltestellen, ~33 Mio. €) [12].
  → Spiel: komprimierte **Rechteck-Schleife** auf dem Straßenraster (x ±512, z ±256),
  **8 Stationen** mit echten M10-Namen (Hauptbahnhof, Eberswalder Str., Frankfurter
  Tor, Warschauer Str., Bersarinplatz, Nordbahnhof, Gedenkstätte Berliner Mauer,
  Naturkundemuseum). BVG-Gelb, Flexity-Optik (3 Segmente).
- **Abschleppdienst**: Abgabezone neben der **Kiez-Customs Werkstatt Kreuzberg**
  (POI `werkstatt_kreuzberg`) — Berliner „Abschlepphof"-Rezept.
- **Polizei**: Berliner Polizei-Sperren = Nagelstreifen + quer gestellte Streifenwagen.

## C. Komponenten & Lizenzen (GitHub-API)

| Repo | Lizenz (API) | Nutzung |
|---|---|---|
| `lemonworld09-pixel/tram-atlas` | **MIT** (LICENSE gelesen) | nur Idee (GTFS→Tram-Szenen), nicht genutzt — eigene Schleifen-Mathe |
| `mdabees/godot-demo-projects-3d-truck-town` | **MIT** (Godot-Demo-Mirror) | nur Idee (VehicleBody), nicht genutzt — eigenes Fahrzeug |
| `steller102/godot-truck-town`, `prjktescalion/multiplayer-truck-town` | keine Lizenz | ausgeschlossen |
| `MaximilienNaveau/trampoline` | GPL-3.0 | ausgeschlossen (Projekt bleibt MIT-kompatibel) |

GTA-Mechaniken (GTA Wiki/GTABase/Grand Theft Wiki) sind **Daten/Rezept, kein Code**.
Schienen-Führung, Sperren und Abschleppen sind **eigenes GDScript**. Godot-eigene
Nodes (`AnimatableBody3D`, `Area3D`) — keine GDExtension, kein C#.

## D. Architektur-Entscheidungen

1. **Eine Wahrheit je Domäne:** `TramLib` (Schleifen-Mathe/Stationen),
   `PoliceLib` (Decay/Chance/Autos/Spike), `TowLib` (Belohnung/Zeit/Haken) — reine Statik.
2. **Tram = AnimatableBody3D** auf reiner Parametrik `s` (Bogenlänge): `pos_at/dir_at`
   aus `TramLib`, kein PathFollow3D nötig (headless testbar). KI: Fahrt → Bremsen vor
   Station/Hindernis → 4 s Halt → weiter. Spieler: W/S Gas/Bremse entlang der Schiene.
   Schiebt Autos weg (AnimatableBody + sync_to_physics), **unzerstörbar** (GTA).
   ~4 Draw Calls, 1 Box-Collider + Crush-Area für Fußgänger (wie Panzer, kein Klemmen).
3. **TramLine** streamt die Tram nur in Nähe (350/450 m), baut **Schienen + 8 Unterstände
   als 2 gemergte Meshes** (immer da, ~300 Tris). Stationsname im Tram-HUD (Slot 390).
4. **Sperren-Upgrade im TrafficManager** (bestehende Barriere bleibt für P6-Test):
   ab 3★, 2/4 Polizeiautos (parked → verfolgen bei Annäherung) + 3 Barrieren +
   Nagelstreifen (Area3D). `force_manage()` baut deterministisch (Test), Live-Takt
   würfelt `PoliceLib.roadblock_chance`. Max 1 Sperre, Autos in eigener Liste.
5. **Reifenplatzer** in SandboxVehicle: `tires_burst` → Tempo ×0,45 + Lenk-Zug 0,06.
   Spike-Area trifft nur `SandboxVehicle` → **Panzer (SandboxTank) automatisch immun**.
6. **Wanted-Decay** stufenabhängig (`PoliceLib.decay_rate`), Unterwasser-Override 9/s bleibt.
7. **Abschleppdienst** wie TaxiJob/Feuerwehr: Wagen + Ziel nur im Job, Haken automatisch
   (Nähe + langsam), Ziel folgt kinematisch, Abgabe in Zone bei Stillstand → Belohnung.
   HUD Slot 360. Aussteigen = Abbruch. Save `phase23` (Tow-Statistik).

## E. Test-Plan

`tests/phase23_test.gd` (~18 Checks, frame-getakt): Tram-Mathe (pos/dir-Wrap, Stationen),
Tram-Spawn/Fahrt/Halt, Spieler-Fahren, Unzerstörbarkeit; Polizei-Mathe (Decay-Tabelle,
Chance/Autos), Sperre ab 3★ (2 Autos + Barrieren + Spike) / 5★ (4 Autos), Abbau,
Reifenplatzer + Panzer-Immunität; Tow-Mathe, Start/Haken/Abgabe/Fail, Persistenz,
Welt-Integration. Dazu Voll-Regression P1–P23 + Perf-Delta.

## F. Umsetzung und Verifikation

**Gebaut (100 % eigenes GDScript, keine Fremdassets):**

| Datei | Inhalt |
|---|---|
| `scripts/world/tram_lib.gd` | Rechteck-Schleife (−512,−256)→(512,256), TOTAL_LEN 3072, 8 Stationen (s=0/512/1024/1280/1536/2048/2560/2816), pos/dir/yaw_at (+Z), next_station_s (Toleranz 0,01), station_near, braking_distance v²/2a, should_stop_for_station, distance_to_route. MAX_SPEED 14 / ACCEL 2 / BRAKE 4,5 / DWELL 4 s / GAUGE 0,7 / TRAM_Y 0,35 / ACTIVE 350 / DESPAWN 450 |
| `scripts/vehicle/sandbox_tram.gd` | AnimatableBody3D, layer 16 / mask 1\|4\|16 (ohne NPC-Bit 8), **sync_to_physics = false** (siehe unten), 3 Meshes (poi_yellow/poi_dark/gunmetal), Box 2,4×3×18, Kamera (0,5,−16) fov 72, KI bremst vor Station/Hindernis (1 Ray) + Dwell 4 s, `E` kapern (W/S), apply_damage = no-op (unzerstörbar), Crush-Area mask 8 ab 3 m/s → 200 „ram"-Schaden |
| `scripts/world/tram_line.gd` | Schienen + 8 Unterstände als **2 gemergte Meshes** (gunmetal/poi_yellow), Streaming 0,5-s-Takt, force_spawn_tram(at_s), HUD-Slot 390 |
| `scripts/world/police_lib.gd` | DECAY_SECONDS [30,45,60,75,90] → decay_rate(stars) (0★=3,0), roadblock_chance 0,12/0,18/0,30, roadblock_cars 2/4, has_spike_strip ab 3★, spike_immune (Tank/Tram), BURST_SPEED_FACTOR 0,45 / BURST_STEER_PULL 0,06, KEEP 130 / COOLDOWN 6 |
| `scripts/world/traffic_manager.gd` | Sperren-Upgrade: Chance-Wurf alle 6 s ab 3★, 2/4 quer gestellte Polizeiautos (rotation.y=π/2, setup_police ab <28 m) + 3 hazard-Barrieren (P6-Vertrag erhalten) + SpikeStrip-Area3D mask 16 → burst_tires() nur SandboxVehicle; _clear_roadblock räumt alles, force_manage setzt Force-Flag; Getter get_roadblock_car_count/has_spike_strip |
| `scripts/vehicle/sandbox_vehicle.gd` | `tires_burst` + Burst-Logik in _drive_player (Tempo ×0,45 + Lenk-Zug 0,06), burst_tires/repair_tires/has_burst_tires |
| `scripts/core/game.gd` | Wanted-Decay via PoliceLib.decay_rate(wanted_level) (Unterwasser 9/s bleibt), Save-Key `phase23` (get/apply_phase23_save_data) |
| `scripts/world/tow_lib.gd` | reward_for_level = 50·(L+1)² (L1=200, L3=800), HOOK_RANGE 6,5 / HOOK_MAX_SPEED 3, DROP_RADIUS 9 / DROP_MAX_SPEED 1,5, TARGET 60–140 m, FOLLOW_DIST 5,5, TIME_BASE 90/+15, can_hook/can_drop/target_pos (row%4==0) |
| `scripts/world/tow_service.gd` | KiezFon-Job: oranger Truck (tow_job), Pannenwagen (cruise 0), Haken = freeze + kinematisches Folgen (−basis.z·5,5), Unhook bei >12 m/s, Abgabezone **Werkstatt Kreuzberg (−160,0,576)** bei Stillstand, HUD-Slot 360, Race-Guard, Save towed/earnings/best_level |
| `scripts/world/world.gd` | TramLine + TowService nach WarStock instanziiert |
| `scripts/core/story_system.gd` | KiezFon-Kontakt `tow` („Abschleppdienst Kreuzberg") + service-Handler |

**Gefundene und behobene Fehler beim Verifizieren:**

1. **Parse Error im Test:** `var tank := SandboxTank.new()` + `if tank is
   SandboxVehicle` — Godot lehnt `is` gegen statisch unverwandte Typen ab,
   das ganze Skript kompiliert nicht → Szene läuft ohne Logik → Timeout.
   Fix: `tank.has_method("has_burst_tires")` als Immun-Check.
2. **Variant-Inferenz:** `for side in [-1.0, 1.0]` + `perp * side` —
   „Cannot infer the type of center". Fix: `var sf := float(side)`.
3. **Tram blieb bei (0,0,0):** `AnimatableBody3D.sync_to_physics = true`
   verwirft Transform-Setzung außerhalb des Physik-Ticks (Tests setzen
   Positionen im _process). Fix: `sync_to_physics = false` — Transform
   wirkt sofort, RigidBodies werden weiter über die Bewegungs-Delta-
   Geschwindigkeit geschoben.
4. **next_station_s übersprang die Station:** Toleranz 0,5 m verschluckte
   den Halt, wenn die Tram exakt auf s=512 stand. Fix: 0,01 m.
5. **Spawn-Check zu spät:** s wurde 10 Frames nach dem Spawn geprüft — die
   KI war schon ~4 cm gerollt. Fix: s direkt im Spawn-Frame prüfen,
   Position gegen das aktuelle s.

**Verifikation (alle Kommandos headless, Template-Build):**

- `tests/phase23_test.tscn` → **PASS, 19 Checks** (Tram-Mathe/Spawn/KI/
  Fahren/Unzerstörbarkeit, Polizei-Mathe, Sperre 3★/5★, Nagelstreifen +
  Panzer-Immunität, Abbau, Tow-Mathe/Start/Haken/Abgabe/Abbruch,
  Persistenz-Roundtrip, Wanted-Decay, Welt-Integration + KiezFon-Kontakt).
- **Voll-Regression 23/23 PASS** (smoke + phase2–23, 0 SCRIPT ERROR;
  P5-Vertrag Heat 45→2★ und P6-Vertrag ≥3 Barrieren/Abbau bei 0★ intakt).
- Welt-Smoke `world.tscn --quit-after 150` → **EXIT 0, 0 SCRIPT ERROR**.
- **Perf-Delta P22→P23:** 582→**587 Surfaces (+5)**, 34.276→**34.924
  Dreiecke (+648)**, 352→**354 Shapes (+2)**, 78,5→**79,1 MB (+0,6)**,
  1.955→**1.972 Nodes (+17)**, 277 Chunks (±0). Im iGPU-Budget: Schiene =
  2 gemergte Meshes, Tram/Truck spawnen nur bei Bedarf, Sperren nutzen den
  bestehenden Polizei-Pool.

**Abweichungen vom GTA-Vorbild (bewusst):** 8 statt 10/28 Stationen
(Kartenmaßstab 1:4), Tram in V nicht selbst fahrbar — hier kapern erlaubt
(Sandbox-Spaß), Stern-Decay identisch zur V-Tabelle, Spike-Strip-Chance
und Auto-Anzahlen 1:1 übernommen.

## Quellen

- [1] Grand Theft Wiki — Tram: https://www.grandtheftwiki.com/Tram
- [2] GTABase — Metro Train: https://www.gtabase.com/grand-theft-auto-v/vehicles/metro-train
- [3] GTA Wiki — Davis Station: https://gta.fandom.com/wiki/Davis_Station
- [4] GTA Wiki — Wanted Level in GTA V: https://gta.fandom.com/wiki/Wanted_Level_in_GTA_V
- [5] Grand Theft Wiki — Wanted Level in GTA V (Decay-Tabelle): https://www.grandtheftwiki.com/Wanted_Level_in_GTA_V
- [6] GTA Wiki — Roadblocks (Chance 12/18/30 %, 2/4 Fahrzeuge): https://gta.fandom.com/wiki/Roadblocks
- [7] GTA Wiki — Spike Strips (Rhino immun): https://gta.fandom.com/wiki/Spike_Strips
- [8] GTA Wiki — Pulling Favors (Tonya, Abschleppen): https://gta.fandom.com/wiki/Pulling_Favors
- [9] VGFAQ — GTA V Towing Guide: https://www.vgfaq.com/grand-theft-auto-v-towing-guide/
- [10] BVG — Linie M10 (Haltestellen/Fahrplan): https://www.bvg.de/en/connections/route-overview/m10
- [11] bahnstoerung.de — Tram M10 (28 Stationen, ~43 min): https://bahnstoerung.de/linie/m10
- [12] rbb24 — M10-Verlängerung Turmstraße (09.2023): https://www.rbb24.de/panorama/beitrag/2023/09/berlin-strassenbahn-tram-bvg-m10-turmstrasse.htm
- lemonworld09-pixel/tram-atlas (MIT): https://github.com/lemonworld09-pixel/tram-atlas
- mdabees/godot-demo-projects-3d-truck-town (MIT): https://github.com/mdabees/godot-demo-projects-3d-truck-town
