# Phase 24 — Recherche: Luft & Coup

**Scope:** Polizei-Heli-Verfolgung (Police Maverick) ab 3★, panzerfeste Reifen
(Bulletproof Tires) als Tuning-Upgrade, Kurier-Nebenjob (GTA-SA-Courier-Rezept)
und Endgame-Heist „Der Große Kiez-Coup" (GTA-V-Heist-Struktur).
**Gesetz:** 100 % eigenes GDScript, keine Fremdassets/Fremdcode, gl_compatibility
/ iGPU-Budget (60 FPS, keine GI/SSR/Compute, keine GPU-Partikel/Lichter).

## A. GTA-Vorbilder (Rezept, kein Code)

### Polizei-Heli (Police Maverick)
- Erscheint ab **3★**, schwebt/kreist über dem Spieler, liefert Luftunterstützung
  für Bodeneinheiten [1][2].
- **Nachts Suchscheinwerfer** auf dem Spieler; Feuer frei erst, wenn der
  Spotlight den Spieler **einige Sekunden** erfasst hat — ständiges
  Richtungswechseln verhindert den Lock [2].
- **2 Schützen** mit Sturmgewehren feuern aus den offenen Türen [1][4].
- Ab **5★** joined ein zweiter Heli („up to three, usually two") [1].
- Heli ist **abschießbar** (RPG = 1 Treffer, MG = viele), stürzt trudelnd ab,
  explodiert am Boden; Abschießen **erhöht das Wanted Level** [2][5].
- Rückzug, sobald Spieler **geschlossenem Raum** (Interior/Tunnel) betritt oder
  Wanted < 3 [2]. Kein Höhenlimit, passt sich Spielerhöhe an [2].

### Panzerfeste Reifen (Bulletproof Tires)
- Los Santos Customs, **$4.000** (GTA V Story) [6][7].
- Immun gegen **Kugeln, Feuer und Nagelstreifen** — Reifen platzen nicht [6][8].
- Kettenfahrzeuge (Rhino/Dozer) und gepanzerte Fahrzeuge sind es ab Werk [8].
- → Konter zu den P23-Nagelstreifen: wer zahlt, rollt weiter.

### Kurier (GTA San Andreas Courier)
- Start: BMX vor **Roboi's Food Mart**; Pakete in Corona-Ringe werfen [9][10].
- **4 Level**, steigende Ziele/Distanzen [9]:

  | Level | Pakete | Ziele | Zeit |
  |---|---|---|---|
  | 1 | 6 | 3 | 3:00 |
  | 2 | 6 | 4 | 5:00 |
  | 3 | 7 | 5 | 5:00 |
  | 4 | 8 | 6 | 10:00 |

- Absteigen = **20-s-Karenz**, dann Fail [9][11].
- Zahlung = **Zeitbonus (Level × Restzeit) + $100 je übrigem Paket**;
  nach Level 4 wird der Laden zum **Asset** ($2.000/Tag, am $-Marker abholen) [9][10].
- Berlin-Adaption: Kurier-Moped (SandboxBike, gelb + Paket-Rack), Ziele als
  gelbe Ringe an POI-Türen, einfahren = abgegeben (kein Wurf — Vereinfachung),
  Depot = Späti Alex, Asset = €2.000/Tag.

### Heist (GTA V Struktur)
- Aufbau: **Planung → Setup-Missionen → Finale → Payout mit Crew-Cuts** [12][13].
- Crew-Spezialisten (Fahrer/Gunman/Hacker) nehmen **Prozent-Cut** vor der
  Verteilung; Lester nimmt **5 %** [14].
- Setups: Fluchtwagen stehlen, Equipment/Bohrer holen, **Scope Out** (Ziel
  auskundschaften) [12][14].
- Finale: rein, Tresor/Vitrinen, Beute, **Flucht mit Wanted**, Payout.
- Elite-Bonus für schnelle/saubere Durchführung [14].
- Berlin-Adaption: **„Der Große Kiez-Coup"** auf das **KaDeWe** (Juwelier-Etage
  = GTA „Jewel Store Job"-Rezept). Kontakt **„Lasse"** (Planungsbüro), freigeschaltet
  nach allen 6 Story-Aufträgen. 3 Setups (Fluchtwagen/Bohrer+Masken/Ausgucken)
  → Finale (Tresor anbohren 6 s, Beute, 4★, Flucht zum Versteck) →
  Payout €50.000 × 85 % (Lasse/Fahrer/Schütze je 5 %) = €42.500, Elite +€5.000.

## B. Bestands-API (Inventur)

| System | Fund | Nutzung P24 |
|---|---|---|
| `SandboxHeli` (P17) | RigidBody + HeliLib, Spieler-Flug | Vorbild Mesh; Polizei-Heli wird **AnimatableBody3D** (Transform-Anim, kein Flug-Solver) |
| `WeaponSystem` | Ray-Mask `1\|4\|8\|16`, `collider.apply_damage(...)` | Heli layer 16 → abschießbar ohne neue Waffen-API |
| `SandboxVehicle` | `tires_burst`, `burst_tires/repair_tires`, `get/apply_upgrade_data` | `tires_bulletproof` ergänzen, Burst-Guard |
| `PoliceLib` (P23) | `spike_immune(is_tracked)` | → `spike_immune(is_tracked, is_bulletproof)` |
| `vehicle_tuning.gd` | `buy_engine/buy_armor/buy_paint`, Rabatt 0.75 | `buy_tires()` €4.000 + `repair` €150 |
| `SandboxBike` (P16) | VehicleBody3D, `on_interact/is_driven/get_speed` | Kurier-Moped |
| `TowService` (P23) | KiezFon-Service-Muster, HUD, Save | Schablone für CourierService/HeistService |
| `WarStock` (P22) | Board-Menü (CanvasLayer + Buttons) | Schablone für Heist-Planungsbrett |
| `MissionSystem` | `get_completed_count()`, 6 Story-Aufträge | Heist-Unlock ≥ 6 |
| `DayNight` | `get_day()`, `is_night()`, `get_hour()` | Kurier-Asset-Tageseinkommen, Heli-Spotlight nachts |
| `Game` | `add_crime/add_money/show_hint/show_mission_passed`, `wanted_changed`, `transit_riding` | Heli-Deploy, Heat, Belohnungen |
| `Gore.explode(pos,r,f,dmg)` | Pool-Explosion | Heli-Absturz, Tresor |
| `BerlinPOI` | `by_id/door_pos/nearest`, KaDeWe (-660,0,280), Späti Alex (200,0,-140), Werkstatt Kreuzberg (-160,0,560) | Heist-Ziel, Kurier-Depot, Bohrер-Setup |
| HUD-Slots | medic 210 … tow 360, tram 390 | **courier 420, heist 450** |

## C. Architektur-Entscheidungen

1. **Polizei-Heli = AnimatableBody3D, `sync_to_physics=false`** (P23-Lehre:
   Transform wirkt sofort, schiebt RigidBodies über Delta-Geschwindigkeit).
   Layer 16, Mask 0 (fliegt in 40 m Höhe, kollidiert nichts). Waffen-Ray trifft
   → `apply_damage`. **Kein RigidBody-Flug-Solver** — Orbit ist reine
   Transform-Animation (wie TransitBus), 1 LOS-Ray + 1 Feuer-Ray pro Tick.
2. **Max 2 Helis** (GTA „usually two"), je 1 gemergtes Mesh + 2 Rotor-Meshes
   + 1 Spotlight-Kegel (emissiv, **kein Licht**) = ~4 Draw Calls. Spawn ab 3★,
   Respawn-Cooldown 20 s nach Abschuss. Rückzug bei <3★ / Transit / unter Wasser.
3. **Bulletproof Tires** = ein Bool am Fahrzeug + Tuning-Button. `burst_tires()`
   wird no-op. Persistiert im Upgrade-Block (`vehicle_upgrades`). Kein neuer Node.
4. **Kurier** = SandboxBike + N Ring-Meshes (Cylinder, transparent, unshaded).
   Einfahren bei <16 m/s = abgegeben. 20-s-Absteige-Karenz (GTA SA). Asset-
   Einkommen €2.000/Tag, am Depot-Marker abholen. Save `phase24.courier`.
5. **Heist** = Zustandsmaschine (IDLE→SETUP_CAR→SETUP_TOOLS→SETUP_SCOPE→
   FINALE_APPROACH→FINALE_DRILL→FINALE_ESCAPE→DONE). Board-Menü wie WarStock.
   Unlock nach 6 Story-Aufträgen. Finale: E halten 6 s bohren → Beute →
   `add_crime(80)` = 4★ → Versteck erreichen → Payout. Elite <5 min + lebendig.
   Cooldown 1 Tag. Save `phase24.heist`.
6. **iGPU:** keine neuen Lichter/Partikel. Spotlight = emissiver Kegel.
   Ringe/Marker = unshaded transparent. Heli-Feuer = Hitscan + `Gore.burst_spark`
   (bestehender Pool). Alles streamed/nur-bei-Bedarf.

## D. Verträge (Lib-Konstanten)

- `PoliceHeliLib`: HELIS_FOR_LEVEL [0,0,0,1,1,2], ORBIT_RADIUS 26, ALTITUDE 40,
  CHASE_SPEED 24, SPOTLIGHT_LOCK 2.5 s, FIRE_INTERVAL 1.2 s, FIRE_DAMAGE 7,
  FIRE_RANGE 90, HELI_HP 150, RESPAWN_COOLDOWN 20, DESPAWN_DIST 240,
  CRASH_SPIN 4 rad/s. `orbit_pos`, `should_deploy`, `spotlight_active(hour)`.
- `CourierLib`: LEVELS [{6,3,180},{6,4,300},{7,5,300},{8,6,600}],
  reward = 150·L + 2·L·Restsekunden + 100·Restpakete, ASSET_INCOME 2000,
  DELIVER_RADIUS 7, DELIVER_MAX_SPEED 16, OFF_BIKE_GRACE 20.
- `HeistLib`: SETUPS ["car","tools","scope"], CREW_CUT 0.15, BASE_TAKE 50000,
  ELITE_BONUS 5000, ELITE_TIME 300, DRILL_TIME 6, ESCAPE_HEAT 80 (=4★),
  COOLDOWN_DAYS 1. `payout(take, elite)`, `setup_done`, `can_start`.
- `PoliceLib.spike_immune(is_tracked, is_bulletproof=false)`.
- `SandboxVehicle.tires_bulletproof` + `set_bulletproof_tires()`.

## E. Test-Plan

`tests/phase24_test.gd` (~20 Checks, frame-getakt): Heli-Mathe (Deploy-Tabelle,
Orbit, Spotlight-Lock), Heli-Spawn ab 3★ / 2 ab 5★ / Rückzug bei 0★, Abschuss
(HP→Crash→Explosion→Heat), Spotlight-Feuer; Bulletproof-Tires (Kauf, Spike-Immunität,
Persistenz, Reparatur); Kurier-Mathe (Level-Tabelle, Reward), Start/Abgabe/Return/
Asset/Persistenz; Heist-Mathe (Crew-Cut/Payout/Elite), Unlock-Gate, Setup-Kette,
Finale (Bohren→Beute→4★→Flucht→Payout), Persistenz; Welt-Integration + KiezFon.
Dazu Voll-Regression P1–P24 + Welt-Smoke + Perf-Delta.

## F. Umsetzung und Verifikation

**Gebaut (100 % eigenes GDScript, keine Fremdassets):**

| Datei | Inhalt |
|---|---|
| `scripts/world/police_heli_lib.gd` | HELIS_FOR_LEVEL [0,0,0,1,1,2], ORBIT_RADIUS 26 / ALTITUDE 40 / CHASE_SPEED 24, SPOTLIGHT_LOCK 2,5 s / LOCK_DECAY 2, FIRE_INTERVAL 1,2 / FIRE_DAMAGE 7 / FIRE_RANGE 90, HELI_HP 150 / INSTANT_DMG 80, RESPAWN_COOLDOWN 20 / DESPAWN_DIST 240, CRASH_SPIN 4. orbit_pos/should_deploy/spotlight_active/advance_lock/should_fire/fire_damage_at/is_instant_kill |
| `scripts/vehicle/police_heli.gd` | AnimatableBody3D, layer 16 / mask 0, **sync_to_physics=false** (P23-Lehre). 1 gemergtes Mesh (police) + weißer Streifen + 2 Rotor-Meshes + 1 Spotlight-Kegel (emissiv, **kein Licht**, nur nachts). Orbit-Transform-Animation, 1 LOS-Ray + Feuer-Ray, Spotlight-Lock → Schützen (7 Schaden, Streuung, Distanz-Abfall). apply_damage → HP 0 / RPG-Instant → Trudeln (CRASH_SPIN + Gravitation) → Gore.explode am Boden + **add_crime(20)**. retreat() bei <3★ |
| `scripts/world/police_air.gd` | Manager, hört Game.wanted_changed. 0,5-s-Tick: deploy should_deploy(level) Helis (max 2), Rückzug bei <3★ / Transit / unter Wasser (GTA: geschlossener Raum). Abschuss → tree_exiting → Respawn-Cooldown 20 s. HUD-Slot 480. force_deploy/force_clear (Test) |
| `scripts/vehicle/sandbox_vehicle.gd` | `tires_bulletproof` + set_bulletproof_tires/has_bulletproof_tires, burst_tires-Guard (no-op bei bulletproof), get/apply_upgrade_data erweitert |
| `scripts/world/police_lib.gd` | `spike_immune(is_tracked, is_bulletproof=false)` → tracked OR bulletproof (GTA [8]) |
| `scripts/ui/vehicle_tuning.gd` | TIRE_PRICE 4000 (GTA V $4000) / TIRE_REPAIR_PRICE 150, tire_price/tire_repair_price (Werkstatt-Rabatt 0.75), buy_tires/repair_tires, Menü-Buttons |
| `scripts/world/courier_lib.gd` | LEVELS [{6,3,180},{6,4,300},{7,5,300},{8,6,600}] (GTA SA), reward = 150·L + 2·L·Restsek + 100·Restpakete, ASSET_INCOME/CAP 2000, DELIVER_RADIUS 7 / DELIVER_MAX_SPEED 16, OFF_BIKE_GRACE 20, target_pos (Ring um Depot, Straßen-Raster), asset_income (gedeckelt) |
| `scripts/world/courier_service.gd` | KiezFon „Kiez-Kurier": SandboxBike (gelb + Paket-Rack), N Ziel-Ringe (unshaded), einfahren <16 m/s = abgegeben, 20-s-Absteige-Karenz, Return zum Depot (Späti Alex), Level 4 → Asset €2000/Tag am grünen Ring abholen. HUD-Slot 420, Race-Guard, Save runs/earnings/asset |
| `scripts/world/heist_lib.gd` | SETUPS [car,tools,scope], BASE_TAKE 50000 / CREW_CUT 0.15 / PLAYER_SHARE 0.85, ELITE_BONUS 5000 / ELITE_TIME 300, DRILL_TIME 6 / ESCAPE_HEAT 80 (=4★) / COOLDOWN_DAYS 1 / UNLOCK_MISSIONS 6. payout/crew_cut_amount/all_setups_done/can_start_finale/unlocked/is_elite. VAULT=KaDeWe, TOOLS=Werkstatt Kreuzberg, HIDEOUT (120,0,-320) |
| `scripts/world/heist_service.gd` | KiezFon „Lasse": Planungsbrett (WarStock-Muster), Unlock ≥6 Story-Aufträge. 3 Setups (Fluchtwagen ins Versteck / Bohrer+Masken Werkstatt / Ausgucken KaDeWe 3 s). Finale: KaDeWe → Tresor-Bohren 6 s (in Zone stehen, kein E-Konflikt) → Beute → add_crime(80)=4★ → Flucht Versteck → Payout €42500 + Elite €5000, clear_wanted, Setups reset (Replay), Cooldown 1 Tag. HUD-Slot 450, Save setup_done/completed/best_payout/elite |
| `scripts/world/world.gd` | PoliceAir + CourierService + HeistService nach TowService |
| `scripts/core/story_system.gd` | Kontakte `courier` (Kiez-Kurier) + `heist` (Lasse) + service-Handler |
| `scripts/core/game.gd` | Save-Key `phase24` (courier + heist), get/apply_phase24_save_data |

**Gefundene und behobene Fehler beim Verifizieren:**

1. **Sandbox-Reset (3. Mal):** `.cache`/`.godot` waren weg → Toolchain neu
   aufgebaut (codeload Godot 4.7.2 + venv scons/meson/ninja + pkgconf 3.0.11,
   Build 33 min, `disable_path_overrides=no`).
2. **Klassen-Cache wirkungslos:** Godot 4.7.2 verlangt pro Eintrag
   **`is_abstract` und `is_tool`** (`script_language.cpp:295` überspringt
   Einträge ohne diese Felder) → alle globalen Klassen fehlten → Parse-Error-
   Kaskade. Fix: Regen-Skript ergänzt `"is_abstract": false, "is_tool": false`.
3. **Wanted-Decay im Testfenster:** Heat 60/80 liegt exakt auf der Stern-Grenze;
   Game._process-Decay zieht zwischen Aktions- und Prüf-Frame darunter
   (3★→2★ → Heli retreat; 4★→3★). Fix: Heat-Puffer (75 statt 60) für Deploy,
   synchrone Erfassung von Heat-Gewinn/Wanted direkt nach apply_damage/
   force_grab_loot (Decay-proof).
4. **Perf-Messung durch Test-Save verfälscht:** Headless-Tests teilen `user://`;
   der Phase-24-Test speichert den Spieler am Versteck (120,0,-320) → Perf-Probe
   lud diesen Save → 657 Surfaces/283 Chunks statt Default-Spawn. Fix: Save vor
   der Messung löschen → sauberer Delta (587 Surfaces wie P23).

**Verifikation (alle Kommandos headless, Template-Build):**

- `tests/phase24_test.tscn` → **PASS, 20 Checks** (Heli-Mathe/Deploy 3★/Feuer/
  Abschuss/Deploy 5★/Rückzug, Bulletproof-Mathe/Kauf/Immunität/Persistenz,
  Kurier-Mathe/Start/Abgabe/Asset, Heist-Mathe/Gate/Setups/Beute/Payout,
  Persistenz-Roundtrip, Welt-Integration + KiezFon-Kontakte).
- **Voll-Regression 24/24 PASS** (smoke + phase2–24, 0 SCRIPT ERROR;
  P5/P6-Verträge intakt).
- Welt-Smoke `world.tscn --quit-after 150` → **EXIT 0, 0 SCRIPT ERROR**.
- **Perf-Delta P23→P24 (sauberer Save, Default-Spawn):** 587→**587 Surfaces
  (±0)**, 34.924→**34.924 Dreiecke (±0)**, 354→**354 Shapes (±0)**,
  79,1→**80,0 MB (+0,9)**, 1.972→**1.996 Nodes (+24)**, 277→280 Chunks
  (+3 Streaming-Varianz). **P24 idle = 0 Geometrie-Kosten** — Heli/Kurier/Heist
  spawnen nur bei Bedarf, Depot-Marker hidden. Die +24 Nodes/+0,9 MB sind die
  drei Manager (PoliceAir/CourierService/HeistService) + HUD/Marker.

**Abweichungen vom GTA-Vorbild (bewusst):** Heli-Orbit ist Transform-Animation
statt Flug-Physik (iGPU), Spotlight = emissiver Kegel statt Licht, Kurier wirft
nicht sondern fährt in Ringe (Vereinfachung), Heist-Bohren = in Zone stehen statt
E-halten (kein POI-Shop-Konflikt), 2 statt 3 Helis bei 5★ („usually two").

## Quellen

- [1] GTA Wiki — Wanted Level in GTA V (Heli ab 3★, 2 Schützen, 5★ 2 Helis): https://gta.fandom.com/wiki/Wanted_Level_in_GTA_V
- [2] GTA Wiki — Helicopter (police) (Spotlight-Lock, abschießbar, Rückzug): https://gta.fandom.com/wiki/Helicopter_(police)
- [3] GameFAQs — Police behavior (3★ Heli + Sharpshooters): https://gamefaqs.gamespot.com/ps3/634490-grand-theft-auto-v/answers/357941-police-behavior
- [4] GameFAQs — Wanted Levels Strategy Guide (2 Sharpshooters, Spotlight): https://gamefaqs.gamespot.com/boards/634491-grand-theft-auto-v/67523275
- [5] GTA Vice City Wiki — Police Maverick (abschießen erhöht Wanted): https://rockstargamesgtavicecity.fandom.com/wiki/Police_Maverick
- [6] GTA Wiki — Vehicle Customization Wheels (Bulletproof $4000, immun): https://gta.fandom.com/wiki/Vehicle_Customization_in_GTA_V/Wheels
- [7] Griffin's Gaming Guides — LSC Trophy (Bulletproof Tires $4000): https://www.griffinsgamingguides.com/grand-theft-auto-v-los-santos-customs-trophy-guide/
- [8] GTA Wiki — Spike Strips (Bulletproof/Dozer/Rhino immun): https://gta.fandom.com/wiki/Spike_Strips
- [9] GTA Wiki — Courier (4 Level, 20-s-Karenz, Asset $2000): https://gta.fandom.com/wiki/Courier
- [10] IGN — Roboi's Food Mart Missions (Level-Tabelle, Payment): https://www.ign.com/wikis/grand-theft-auto-san-andreas/Roboi's_Food_Mart_Missions
- [11] Grand Theft Wiki — Los Santos Courier (20 s, $100/Paket): https://www.grandtheftwiki.com/Roboi's_Food_Mart_Courier_Mission
- [12] GTA Wiki — Heists in GTA V (Setup→Finale, Crew, Jewel Store): https://gta.fandom.com/wiki/Heists_in_GTA_V
- [13] GTABase — GTA Online Heists (Setup-Missionen, Payout): https://www.gtabase.com/gta-online/jobs/heists/
- [14] HowToPlayHub — Diamond Casino Heist (Crew-Cuts, Lester 5%, Elite): https://howtoplayhub.com/gta-5/diamond-casino-heist-guide
- webgl-games/opencity (MIT, nur Idee — Heli in prozeduraler Stadt): https://github.com/webgl-games/opencity
- mehulkapadia5/open-theft-auto (MIT, nur Idee — Wanted/Polizei-System): https://github.com/mehulkapadia5/open-theft-auto
- ikostan/HeistMeisters (Unlicense, nur Idee — Heist-Struktur): https://github.com/ikostan/HeistMeisters
