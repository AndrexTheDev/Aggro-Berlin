# Phase 22 — Panzer, bewaffnetes Boot, Immobilien-Ausbau & Feuer-Ausbreitung

Stand: 2026-12-05 · Recherche vor dem Bau (A–E), Verifikation nach dem Lauf (F).
Projektregeln: 100 % eigenes GDScript, keine Fremdassets/Fremdcode, Lizenzen nur
per GitHub-API (bei NOASSERTION echte LICENSE lesen), `gl_compatibility`/iGPU-Budget
(60 FPS, keine GI/SSR/Compute, keine GPU-Partikel), reine Statik-Libs für headless
Tests, pro Phase eigener Test + Voll-Regression + Perf-Delta, deutsche Doku.

## A. GTA5-Soll (Mechaniken)

| Feature | GTA-Vorbild | Quelle | Übernahme |
|---|---|---|---|
| **Panzer** | Rhino: ~60 t, langsam aber extrem robust (4 Raketen mit voller Panzerung), 120-mm-Kanone mit **Explosivgeschoss** (ein Treffer zerlegt ungeschützte Fahrzeuge), **Ketten zermalmen Autos**, Turm folgt der Kamera, erscheint nach Kauf im Hangar | IGN Rhino Guide [1], GTABase Stats [2], Orcz Rhino [3] | `TankLib` + `SandboxTank` (RigidBody, Turm yaw + Rohr pitch, Explosivgranate mit `Gore.explode`, Crush-Impuls + Brand, Kugelschutz 95 %) |
| **Bewaffnetes Boot** | Weaponized Dinghy / Kurtz 31: **MG-Turm am Bug**, ~90° Schwenkbereich, verheerend gegen Personen/ungerüstete Boote, **gleiche Fahrleistung** wie die Basis-Variante; Predator: MGs mit **Überhitzung nach Dauerfeuer** | GTA Wiki Weaponized Dinghy [4], Grand Theft Wiki Predator [5], GTAside Boots-Ranking [6] | `BoatGunLib` + `SandboxBoat.armed` (Bug-MG, Hitscan, Hitze/Überhitzung, unveränderte Ponton-Physik) |
| **Immobilien-Ausbau** | GTA Online: Hangar-Kauf schaltet persönliche Fluggeräte frei; weitere Bunker/Werkstatt-Standorte | GTA Online Hangar (Mechanik-Rezept) | `PropertySystem`: Hangar-Kauf spawnt **persönlichen Heli + Flieger** direkt am Hangar; 2 neue kaufbare Werkstätten (Spandau/Marzahn, je neben der bestehenden Tuning-Bude) mit dem P19-Rabatt |
| **Feuer-Ausbreitung** | GTA SA Firefighter: Feuer breitet sich aus, wenn man nicht löscht | GTA-Mechanik (Rezept) + `SandboxFire` P19 | `FireLib`-Spread (Intervall/Radius/Generationen/Budget), brennende Fahrzeuge, **Rauch als Mesh-Säule** (keine Partikel) |

## B. Berlin-Bezug

- **Werkstatt Spandau**: neben „Spandauer Schrauberbude" (POI `werkstatt_spandau`,
  −1240/−300) → Kaufobjekt bei (−1204, −300), 36 m Abstand (POI-Regel ≥25 m).
- **Werkstatt Marzahn**: neben „Platten-Tuning Marzahn" (POI `werkstatt_marzahn`,
  1000/−180) → Kaufobjekt bei (1036, −180).
- **Hangar 3 Tempelhof** (−420/620): persönlicher Heli vor dem Tor (−380, 620),
  persönlicher Flieger nördlich der Bahn (−420, 645) — außerhalb der
  `blocks_runway`-Zonen (Bahn z 689–711, Helipad −380/752).
- **Feuerwehr**: Ausbreitung macht den P19-Job dynamischer — Brände springen auf
  parkende Autos über (max. 2 Generationen, hartes Budget 12 Feuer).

## C. Komponenten & Lizenzen (GitHub-API)

| Repo | Lizenz (API) | Nutzung |
|---|---|---|
| `kidscancode/topdown_tanks` (77★) | **MIT** (LICENSE gelesen) | Turm-zielt-auf-Ziel-Idee |
| `Acvarium/goTanks` (14★) | MIT | nur Idee, nicht genutzt |
| `yldm-tech/classic-games` | Apache-2.0 | nicht genutzt (Projekt bleibt MIT-kompatibel, eigener Code) |
| `jasoncndai/Its-Spreading-The-Fire` | **keine Lizenz** | **ausgeschlossen** (Ausbreitungs-Idee unabhängig implementiert) |
| `HARSH282005/Godot-3D-Adventure-Game` | MIT | nicht genutzt |

GTA-Mechaniken (IGN/GTABase/GTA Wiki) sind **Daten/Rezept, kein Code**. Explosionen
laufen über das **eigene** `Gore.explode` (P14), Auftrieb über die eigene Ponton-
Physik (P13). Keine Fremdassets, kein C#, keine GDExtension.

## D. Architektur-Entscheidungen

1. **Eine Wahrheit je Domäne:** `TankLib`, `BoatGunLib`, `FireLib`-Spread,
   `WarStock`-Preise — reine Statik für headless Tests.
2. **Panzer = RigidBody3D** (kein VehicleBody): Kraft-Antrieb mit Tempo-Deckel,
   Gier-Torque (auch Standdrehen, langsamer), Boden-Ray für Grip. ~4 Draw Calls
   (Wanne+Ketten gemergt, Turm, Rohr). Kugelschutz 95 %, Explosionen voll →
   ~2–4 Treffer (GTA-Parität). Crush: Impuls auf leichtere Bodies + Brand.
3. **Granate = Raycast-Flug** (`TankShell`, Area3D-frei): gerade Linie (Direct-
   Line-of-Sight wie Rhino), 70 m/s, bei Treffer `Gore.explode` (Radius 8,
   Schaden 160) — kein Physik-Body pro Schuss.
4. **Boot-MG = Hitscan** aus der Helm-Kamera (wie WeaponSystem), Hitze-Modell
   (4 s Dauerfeuer → 3 s Sperre, Predator-Rezept). Turm schwenkt ±90° zur Kamera.
   Ponton-Physik bleibt **unverändert** (Weaponized-Dinghy-Parität).
5. **WarStock** (KiezFon-Kontakt „Kiez-Warstock"): Panzer €250.000, bewaffnetes
   Boot €90.000; Kauf = Besitz (persistiert) + Lieferung; erneuter Anruf =
   kostenlose Ersatzlieferung. Menü-Muster wie POIService (`travel_menu_active`).
6. **Hangar-Kauf** spawnt persönlichen Heli/Flieger (eigene IDs, nicht die
   Airfield-Leihgeräte); Verkauf entfernt sie. Besitz persistiert bereits über
   P15 — beim Laden werden die Fluggeräte wieder aufgestellt.
7. **Feuer-Ausbreitung deterministisch budgetiert:** nur der aktive Feuerwehr-
   Einsatz breitet sich aus; `FireLib.spread_target` (ältestes Feuer zuerst,
   Fahrzeuge im Radius, sonst Bodenpunkt), max. 2 Generationen, 12 Feuer total.
   Brennende Autos bekommen ein Kind-Feuer (wandert mit), Wasser löscht.
8. **Rauch ohne Partikel:** 3 transparente Quads pro Feuer (ein geteiltes
   Material), Sinus-Aufstieg in `_process` — iGPU-Gesetz bleibt gewahrt.

## E. Test-Plan

`tests/phase22_test.gd` (19 Checks, frame-getakt): Tank-Mathe (Masse/Tempo/
Schutz/Crush), Tank-Fahrt + Turm-Zielen, Granaten-Flug + Explosion (NPC tot,
Cooldown), Crush (Impuls + Brand), Boots-MG-Mathe (Hitze/Überhitzung), bewaffnetes
Boot (Miete, Turm, Hitscan-Schaden, Overheat), Immobilien (8 Objekte, POI-Lagen,
Hangar-Spawn/Verkauf, Werkstatt-Rabatt), Feuer-Ausbreitung (Auto entzündet,
Generationen-Deckel, Rauch, Löschen), WarStock-Kauf + Persistenz, Welt-Integration.
Dazu Voll-Regression P1–P22 + Perf-Delta.

## F. Umsetzung und Verifikation

### Gebaut (alles eigenes GDScript, keine Fremdassets)

| Datei | Inhalt |
|---|---|
| `scripts/world/tank_lib.gd` | **TankLib** — Masse 12 t, 12 m/s Deckel, 95 % Kugelschutz (`damage_after_armor`), Explosiv-Parität 2–4 Treffer, Crush-Bedingung/Impuls, Mündungs-/Liefer-Rechnung |
| `scripts/vehicle/sandbox_tank.gd` | **SandboxTank** — RigidBody, Kraft-Antrieb + Gier-Torque, Ketten gleiten (Reibung 0) + Seitenhalt-Kraft, Maus-Look (Turm/Rohr konvergent auf 80 m), `fire()` mit Nachladen, Crush (Fahrzeuge: Impuls + Brand; Fußgänger: **Area-Crush-Zone**), `apply_damage`, Ein-/Ausstieg, Save |
| `scripts/vehicle/tank_shell.gd` | **TankShell** — Raycast-Flug (70 m/s, 4 s Leben), Treffer → `Gore.explode(8 m, 30, 160)` |
| `scripts/world/boat_gun_lib.gd` | **BoatGunLib** — Hitze 0,08/Schuss (13 bis Overheat), Abbau 0,35/s, Sperre 3 s, ±45°-Arc, Distanz-Abfall, Preise |
| `scripts/vehicle/sandbox_boat.gd` | **armed-Variante** — Bug-MG (1 gemergtes Mesh), Hitscan aus der Helm-Kamera, `_gun_tick` (Hitze/Sperre/Takt), `fire_gun_for_test`, Save-Feld `armed` |
| `scripts/world/warstock.gd` | **WarStock** — KiezFon-Menü (Kauf/Lieferung), Besitz persistiert, Ersatzlieferung kostenlos, Panzer vor den Spieler / Boot ans nächste Wasser |
| `scripts/world/fire_lib.gd` | **Spread-Mathe** — `can_spread` (Gen < 2, Total < 12), `spread_pos` (Ring 6–18 m), Intervall 8 s, Fahrzeug-Ausbrennen 30 s |
| `scripts/world/sandbox_fire.gd` | **Rauch-Säule** (3 Quads in 1 Mesh, 1 geteiltes transparentes Material, Sinus-Aufstieg), `generation`, `burn_out` → kleine Explosion |
| `scripts/world/fire_service.gd` | **`_spread_fire`** — ältester Herd zuerst, nahes unbesetztes Fahrzeug bevorzugt (Brand als Kind-Node), sonst Bodenpunkt; ausgebrannte Feuer werden aussortiert; `force_spread_tick` (Test) |
| `scripts/world/property_lib.gd` + `berlin_poi.gd` | **2 neue Werkstätten** (Spandau −1204/−300, Marzahn 1036/−180; je 36 m neben der Tuning-Bude, POI-Abstandsregel ≥25 m eingehalten), Katalog **8** |
| `scripts/world/property_system.gd` | **Hangar-Hook** — Kauf spawnt persönlichen Heli (−380/620) + Flieger (−420/645, außerhalb Bahn/Pad), Verkauf entfernt sie, Laden stellt sie wieder auf |
| Integration | `world.gd` (WarStock-Node), `story_system.gd` (Kontakt + Routing „warstock"), `game.gd` (Save-Block `phase22`), `boat_service.gd` (`rent_boat(..., armed)`), `poi_service.gd` (Reederei-Button), `gore.gd` (Leichen-Robustheit), `perf_probe.gd` (P22-Zeile) |
| `tests/phase22_test.gd/.tscn` | **19 Checks**, frame-getakt (siehe unten) |

### Testlauf: `phase22_test` — **PASS, 19 Checks, 0 Fehler**

Tank-Mathe (2 Explosiv-Treffer, Crush nur leicht+schnell) · WarStock-Kauf/
Lieferung/Einstieg · Fahrt (Deckel 12 m/s) · Kanone (Turm folgt Kamera,
Nachladen sperrt) · Granaten-Flug (NPC tot) · Crush (Auto weggeschleudert +
Brand) · Boots-MG-Mathe (13 Schüsse/Overheat, Arc, Abfall) · bewaffnete Miete
(Charter-Pflicht, Bug-MG, im Wasser) · MG-Hitscan (NPC hp 74) · Überhitzung
(13 → 3 s Sperre) · Katalog (8 Objekte, 3 Werkstätten, Schild-Lagen) · Hangar
(Kauf → Heli+Flieger, Verkauf → weg) · Werkstatt-Rabatt (0,75) · Reederei-Menü ·
Feuer-Mathe (Budget/Ring) · Ausbreitung (Herd → Auto, Gen 1, Rauch, löschbar) ·
Generationen-Deckel · WarStock (Menü, Roundtrip, KiezFon-Routing) · Welt-Integration.

### Voll-Regression: **22/22 PASS** (smoke + phase2–phase22, 0 Errors)

Welt-Smoke (`world.tscn --quit-after 150`): EXIT 0, 0 Errors.

### Perf-Delta (perf_probe, Leerlauf ohne Kauf)

| Kennzahl | P21 | P22 | Delta |
|---|---|---|---|
| Surfaces | 582 | **582** | ±0 |
| Dreiecke | 34.276 | **34.276** | ±0 |
| CollisionShapes | 352 | **352** | ±0 |
| RAM | 78,0 MB | **78,5 MB** | +0,5 MB |
| Nodes | 1.947 | **1.955** | +8 |
| Aktive Chunks | 280 | 277 | Streaming-Streuung |

Panzer/Boot-MG/Feuer-Spread existieren nur nach Kauf bzw. im Einsatz; im
Leerlauf kostet P22 genau den WarStock-Menübaum (+8 Nodes).

### Bestandsfunde & Lehren (in den Bau eingearbeitet)

1. **Gore-Leichen:** `var npc: Node = _corpses[i]` warf SCRIPT ERROR, sobald
   eine Leiche per `queue_free` verschwand (typisierte Zuweisung einer freed
   instance). Fix: Variant + `is_instance_valid` vor dem Zugriff.
2. **Kinematic-Squeeze:** NPC-Kapseln (CharacterBody, unendliche Solver-Masse)
   in der 12-t-Panzerbox erzeugten Depenetrations-Spikes bis **500 m/s**.
   Fix: Panzer-Maske ohne Layer 8, Fußgänger werden über eine **Area-Crush-Zone**
   geplättet (GTA-Verhalten: Ketten plätten, prallen nicht ab).
3. **Reibungs-Falle:** Anpressdruck (mass·6) × Standard-Reibung 1.0 sperrte den
   Panzer komplett (μ·N > Antriebskraft). Fix: PhysicsMaterial friction 0
   (Ketten gleiten längs) + Querhalt als Kraft-Regelung. Godot 4 hat **keine**
   `friction_combine_mode`-Enum (Godot-3/Bullet-Erbe).
4. **Tempo-Deckel nur unter Gas:** sonst bremst der Deckel auch Impulse/
   Ausrollen (Crush-Geschwindigkeit wurde künstlich gekappt).
5. **Test-Determinismus:** Die Panzer-Strecke liegt auf einem freien Block
   (x 200–270, Straße z=0) — im Spawn-Bereich liegen Physik-Props, die den
   Panzer ablenken; Verkehr wird vor dem Test wegteleportiert. MG-Hitze wird
   vor dem Overheat-Check zurückgesetzt (zwischen Test-Frames baut sie ab).
   Der MG-Treffer-NPC steht auf dem Vorschiff (Boots-Kollision statt Wasser).

## Quellen

- [1] IGN — Rhino Tank (GTA5): https://www.ign.com/wikis/gta-5/Rhino_Tank
- [2] GTABase — Rhino Tank Stats/Explosive Resistance: https://www.gtabase.com/grand-theft-auto-v/vehicles/rhino-tank
- [3] Orcz — GTA V Rhino Tank (Crush/Turret): https://orcz.com/GTA_V:_Rhino_Tank
- [4] GTA Wiki — Weaponized Dinghy: https://gta.fandom.com/wiki/Weaponized_Dinghy
- [5] Grand Theft Wiki — Predator (MG-Überhitzung): https://www.grandtheftwiki.com/Predator
- [6] GTAside — Fastest Boat in GTA5 Online: https://gtaside.com/rankings/gta5/vehicles/boats/
- kidscancode/topdown_tanks (MIT): https://github.com/kidscancode/topdown_tanks
- jasoncndai/Its-Spreading-The-Fire (ohne Lizenz, ausgeschlossen): https://github.com/jasoncndai/Its-Spreading-The-Fire
