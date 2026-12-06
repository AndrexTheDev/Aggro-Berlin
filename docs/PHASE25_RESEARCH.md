# Phase 25 — Recherche: Eskalation & Chrom

**Scope:** NOOSE/SEK-Eskalation bei 4–5★ (taktische Einheiten), Low-Grip-Reifen
+ Reifenrauch (Drift-Tuning), Anhänger als neue Fahrzeuggattung und
Safehouse-Upgrades (Immobilien-Vertiefung).
**Gesetz:** 100 % eigenes GDScript, keine Fremdassets/Fremdcode, gl_compatibility
/ iGPU-Budget (60 FPS, keine GI/SSR/Compute, keine GPU-Partikel/Lichter).

## A. GTA-Vorbilder (Rezept, kein Code)

### NOOSE / Tactical Response Unit (SEK-Adaption)
- Erscheint ab **4★** [1][2]: TRU-Teams in **FIB Grangers / Sheriff SUVs**
  (Berlin: SEK-Wagen), **3 Officer pro Fahrzeug** (1 Fahrer + 2 seitlich
  schießend) [2].
- **Body Armor** — halten deutlich mehr Schüsse aus als normale Polizei [1][3].
- **Carbine Rifles**, aggressiveres Rammen, Tränengas bei Verschanzung [1][2].
- Ab **5★** deutlich höherer NOOSE-Anteil [2]. Helm/Balaclava/Taktikweste [3].
- Berlin: **SEK** (Spezialeinsatzkommando), dunkelgrüner/schwarzer Wagen,
  gepanzerte Officer (Schadens-Multiplikator), Carbine (mehr Schaden, schneller).

### Low-Grip-Reifen + Reifenrauch (Drift)
- **Low Grip Tires $500** (LS Car Meet) — erlaubt Driften (weniger Traktion) [4][5].
- **Tire Smoke** (Burnout-Rauch) in Farben: Weiß $1000, Schwarz $1250, Blau
  $1500, Gelb $1750, Lila $1900, Orange $2000, Grün $2150, Rot $2250, Pink $2500 [4].
- Drift Tuning deaktiviert andere Performance-Upgrades [6] — hier: Low-Grip
  ist ein Reifen-Upgrade (kompatibel mit Motor/Panzerung, wie Bulletproof).
- Berlin: Low-Grip €500 (Halbe Haftung → quer), Reifenrauch als **Mesh-Quads**
  (kein GPU-Partikel), Farben €1000–2500.

### Anhänger (Trailer / Tow Hitch)
- **Tow Hitch** an den meisten Autos (nicht Sport/Supersport) [7][8]:
  rückwärts in den Hooking-Slot fahren → **automatisch verbunden**,
  Abhängen per Taste (auch während der Fahrt) [7][8].
- Transport-Anhänger für Boote/Wasserfahrzeuge/ Cargo [7].
- Berlin: **Kiez-Spedition** — kaufbarer Cargo-Anhänger, an Wagen hängen
  (rückwärts, langsam), folgt kinematisch, Fracht zu Ziel-POI liefern.

### Safehouse-Upgrades
- GTA-Online-Apartments: **Garage** (2/6/10 Fahrzeuge), Spawn-Punkt,
  High-End mit **Heist Planning Room** [9][10].
- Mansions: **Vehicle Workshop, Armory, Podium** als Kauf-Upgrades [11].
- Berlin: 3 Safehouse-Upgrades — **Garage** (Personal-Wagen am Safehouse),
  **Waffenkammer** (Munition auffüllen), **Sanitätsstation** (voll heilen).

## B. Bestands-API (Inventur)

| System | Fund | Nutzung P25 |
|---|---|---|
| `NpcAI`/`NpcDummy` | FSM, `apply_damage` (health 100), `_shoot_player` (8 dmg, 0.8 s), `is_police` | `is_noose` + `damage_scale` (Armor), Carbine 12 dmg/0.6 s, Helm-Mesh |
| `NpcPool` | `spawn_npc(pos, police)`, MAX_POL 5 | NOOSE-Officer als standalone NpcAI (NooseManager besitzt sie) |
| `TrafficManager` | `_manage_police` (Wagen ab lvl-2), `setup_police` | NOOSE-Wagen = SandboxVehicle dunkel + setup_police (rammt) |
| `SandboxVehicle` | `GRIP_SLIP 3.2 / HANDBRAKE_SLIP 0.6`, `_drive_player`, `_rear_wheels`, Upgrade-Block | `tires_low_grip` (×0.5 Haftung), `tire_smoke_color` + Rauch-Mesh |
| `vehicle_tuning` | `buy_tires/buy_armor`, Rabatt 0.75, Upgrade-Persistenz | `buy_low_grip` €500, `buy_tire_smoke(color)` |
| `SandboxFire` (P22) | Rauch = 3 Quads in 1 Mesh, transparent unshaded | Reifenrauch-Muster (1 Mesh, nur bei Burnout) |
| `TowService` (P23) | Haken = freeze + kinematisches Folgen | Anhänger-Folgen (kein Joint-Solver) |
| `PropertySystem` | `owned`, `safehouse_id`, `_tick`, `get_safehouse_position` | Safehouse-Upgrades +Benefits (Heal/Ammo/Garage) |
| `Game` | `add_crime/add_money/spend_money`, `wanted_changed`, Save-Keys | NOOSE-Deploy, Kauf, Save `phase25` |
| `PlayerController` | `apply_damage`, `health`, `weapon_system` | Safehouse-Heal, NOOSE-Schaden |
| HUD-Slots | … tow 360, tram 390, courier 420, heist 450, heli 480 | **trailer 510, noose 540** |

## C. Architektur-Entscheidungen

1. **NOOSE = NooseManager (Node) + NpcAI-Erweiterung.** Manager hört
   `wanted_changed`: ab 4★ 1 SEK-Wagen + 2 Officer, ab 5★ 2 Wagen + 4 Officer.
   Wagen = SandboxVehicle (dunkelgrün, setup_police, rammt). Officer =
   standalone NpcAI mit `is_noose` (damage_scale 0.4 = Body Armor, Carbine
   12 dmg/0.6 s, Tempo 4.2, Helm-Mesh). Rückzug/Despawn bei <4★. Max 2 Wagen
   + 4 Officer (iGPU). Kein neuer NPC-Pool — Manager besitzt seine Officer.
2. **NpcDummy.damage_scale** (default 1.0) multipliziert Schaden in
   apply_damage; respawn setzt zurück. Minimaler Eingriff, alle NPCs normal.
3. **Low-Grip + Reifenrauch** = 2 Felder am Fahrzeug + Tuning-Buttons.
   Low-Grip halbiert GRIP_SLIP (quer). Rauch = 1 Mesh (3 Quads) an den
   Hinterrädern, nur sichtbar bei Handbrake+Tempo (Burnout) / Drift,
   Farbe = tire_smoke_color. Kein GPU-Partikel, kein Licht. Persistiert.
4. **Anhänger = SandboxTrailer (Node3D) + TrailerService.** KiezFon
   „Kiez-Spedition": Trailer spawnt, rückwärts an Wagen (≤4 m, langsam) =
   eingehängt, folgt kinematisch (−basis.z·5.5), Fracht zu Ziel-Ring liefern
   → Belohnung, nächstes Level. Abhängen bei E / hartem Crash. Kein Joint.
5. **Safehouse-Upgrades = SafehouseLib + PropertySystem-Erweiterung.**
   `upgrades` dict (id → [kinds]), `buy_upgrade/has_upgrade`, persistiert.
   Benefits im _tick bei Nähe zum Safehouse: medstation heilt (Cooldown 30 s),
   armory füllt Munition, garage spawnt Personal-Wagen (einmalig).
6. **iGPU:** keine neuen Lichter/Partikel. Rauch = Mesh-Quads. NOOSE-Wagen
   nutzen bestehenden Polizei-Pool-Ansatz, Officer max 4. Alles nur bei Bedarf.

## D. Verträge (Lib-Konstanten)

- `NooseLib`: START_LEVEL 4, ARMOR_SCALE 0.4 (≈2.5× HP), DAMAGE 12,
  FIRE_INTERVAL 0.6, SPEED 4.2, VANS [0,0,0,0,1,2], OFFICERS_PER_VAN 2,
  ENGAGE_DIST 28. `noose_active`, `van_count`, `officer_count`.
- `DriftLib`: LOW_GRIP_PRICE 500, LOW_GRIP_FACTOR 0.5, SMOKE_MIN_SPEED 5,
  SMOKE_PRICES {white 1000, black 1250, blue 1500, yellow 1750, purple 1900,
  orange 2000, green 2150, red 2250, pink 2500}. `smoke_price`, `is_drifting`.
- `TrailerLib`: HITCH_RANGE 4, HITCH_MAX_SPEED 3, FOLLOW_DIST 5.5,
  DROP_RADIUS 9, DROP_MAX_SPEED 2, reward = 40·(L+1)², TARGET 80–180.
  `can_hitch`, `can_drop`, `reward_for_level`, `target_pos`.
- `SafehouseLib`: UPGRADES {garage 8000, armory 12000, medstation 6000},
  BENEFIT_RADIUS 8, HEAL_COOLDOWN 30. `upgrade_price`, `has_upgrade`,
  `upgrade_name`.
- `NpcDummy.damage_scale`, `NpcAI.is_noose` + `mark_noose()`.
- `SandboxVehicle.tires_low_grip`, `tire_smoke_color` + Setter.

## E. Test-Plan

`tests/phase25_test.gd` (~22 Checks, frame-getakt): NooseLib-Mathe (Deploy-
Tabelle, Armor), NOOSE-Deploy 4★/5★ (Wagen+Officer), Officer-Armor (weniger
Schaden), Carbine-Schaden, Rückzug <4★; DriftLib-Mathe (Preise), Low-Grip
(Haftung halbiert), Reifenrauch (Burnout-Sichtbarkeit, Farbe, Persistenz);
TrailerLib-Mathe, Anhänger-Start/Hängen/Folgen/Abgabe/Abhängen; SafehouseLib-
Mathe, Upgrade-Kauf/Persistenz, Benefits (Heal/Ammo/Garage); Welt-Integration
+ KiezFon. Dazu Voll-Regression P1–P25 + Welt-Smoke + Perf-Delta (sauberer Save).

## F. Umsetzung und Verifikation

### Implementierung

| Datei | Inhalt |
|---|---|
| `scripts/world/noose_lib.gd` | **neu** — Deploy-Tabelle [0,0,0,0,1,2], Armor 0.4, Carbine 12/0.6 s, Tempo 4.2, Engagement 28 m, 2 Officer/Wagen |
| `scripts/world/drift_lib.gd` | **neu** — Low-Grip €500/Faktor 0.5, 9 Rauchfarben €1000–2500, `is_smoking` (Handbrake ≥5 m/s ODER Low-Grip+Lenkung ≥0.3 ab 10 m/s), `grip_slip` |
| `scripts/world/trailer_lib.gd` | **neu** — Hängen ≤4 m/≤3 m/s, Folgen 5.5 m, Abgabe ≤9 m/≤2 m/s, Ruck 16 m/s, 40×(L+1)², Zeit 120+20 s/Level, Ziel-Ring 80–180 m |
| `scripts/world/safehouse_lib.gd` | **neu** — Garage 8000/Armory 12000/Medstation 6000, Benefit-Radius 8 m, Cooldown 30 s, Garage-Offset (6, 0.8, 4) |
| `scripts/world/noose_manager.gd` | **neu** — PoliceAir-Muster (wanted_changed + 0,5-s-Tick), SEK-Wagen (dunkelgrün, setup_police) + Officer aus NpcPool (release → Manager-Besitz), Leichen-Cleanup nach 20 s vor Gore-TTL, HUD 540 |
| `scripts/vehicle/sandbox_trailer.gd` | **neu** — RigidBody3D, 1 gemergtes Mesh (Ladefläche/Deichsel/Räder) + Fracht-Box = 2 Draw Calls, hitch=freeze/unhitch=frei |
| `scripts/world/trailer_service.gd` | **neu** — TowService-Muster: TO_HITCH→HAULING, beliebiger Spieler-Wagen, kinematisches Folgen, Crash via body_entered, Aussteigen=Abhängen (Job läuft), HUD 510, Save {delivered, earnings, best_level} |
| `scripts/npc/npc_dummy.gd` | `damage_scale` (default 1.0) in apply_damage, Reset in respawn |
| `scripts/npc/npc_ai.gd` | `is_noose` + `mark_noose()` (Helm gunmetal, Armor, ANGRIFF), `_tick_angriff` Tempo/Reichweite/Cooldown + `_shoot_player` Schaden via NooseLib |
| `scripts/vehicle/sandbox_vehicle.gd` | `tires_low_grip`/`tire_smoke_color`, Hinterachs-Slip via DriftLib, `_build_tire_smoke` (6 Quads = 1 Surface, SandboxFire._append_quad reuse), Rauch nur PLAYER-Modus, Upgrade-Block + Roundtrip |
| `scripts/ui/vehicle_tuning.gd` | `buy_low_grip`/`buy_tire_smoke` (+ Werkstatt-Rabatt), Menü: Low-Grip-Button + 3×3-Rauchfarben-Grid + „Rauch aus" |
| `scripts/world/property_system.gd` | `upgrades`-Dict, `buy_upgrade/has_upgrade/get_upgrades`, `_tick_benefits` (Heal/Reload, 8 m/30 s), `_refresh_garage_car` (max 1 Wagen am aktiven Safehouse), Verkauf entfernt Upgrades, Save/Load |
| `scripts/world/poi_service.gd` | Makler-Menü: 3 Upgrade-Buttons (✓ wenn installiert), `_property_upgrade`-Handler |
| `scripts/world/world.gd` | NooseManager + TrailerService instanziiert |
| `scripts/core/story_system.gd` | KiezFon-Kontakt „Kiez-Spedition" (service: trailer) + Handler |
| `scripts/core/game.gd` | Save-Key `phase25` (Speditions-Statistik); Upgrades laufen im Property-Save, Drift im vehicle_upgrades-Block |
| `tests/phase25_test.gd/.tscn` | **neu** — 24 Checks, frame-getakt (390 Frames) |
| `tests/perf_probe.gd` | Header PHASE 25 + P25-Zeile (SEK/Spedition/Upgrades/Low-Grip-Preis) |

### Gefundene Fehler (beim Bau behoben)

1. **`get_slide_collision_count()` an RigidBody3D** existiert nicht (nur
   CharacterBody3D) — Crash-Erkennung des Anhängers auf `body_entered`
   umgestellt (TowService-Muster), inkl. connect/disconnect beim
   Wagenwechsel und im `_fail`.
2. **Gore-Corpse-TTL belebt Leichen nach 40 s** (`npc.respawn()`) — ein
   freigegebener SEK-Officer würde mit zurückgesetztem `damage_scale`
   als Zombie-SEK auferstehen. NooseManager entfernt Leichen nach 20 s
   (unregister_corpse + queue_free), vor dem TTL.
3. **Polizei-Mütze + SEK-Helm doppelt:** `NpcPool.spawn_npc(pos, true)`
   baut die blaue Mütze im `_ready`. Officer werden deshalb als Zivilist
   gespawned und erst danach `mark_noose()` (Helm statt Mütze).
4. **5★-Decay im Testfenster:** Heat 100 fällt sofort unter die 5★-Grenze
   (int(99.9/20)=4). Wie PoliceAir skaliert der Manager **nicht** herunter
   (nur Rückzug <4★) — die 2 Teams bleiben, Test prüft deterministisch.

### Verifikation

- `phase25_test`: **PASS — 24 Checks** (EXIT 0), Erstlauf grün.
- Voll-Regression **25/25 PASS** (3 Batches, je Save-Reset).
- Welt-Smoke: EXIT 0, **0 Script Errors**.
- perf_probe (sauberer Save): **587 Surfaces · 34.924 Dreiecke ·
  354 CollisionShapes · 80,4 MB · 2.003 Nodes · 280 Chunks**.
  Delta P24→P25: **±0 / ±0 / ±0 / +0,4 MB / +7 Nodes / ±0** —
  idle geometrie-neutral (SEK ab 4★, Anhänger nur im Job, Rauch nur beim
  Burnout, Garage-Wagen nur bei Kauf).

### Abweichungen vom GTA-Vorbild (bewusst)

- **SEK statt NOOSE:** Berlin-Adaption, dunkelgrün statt FIB-Granger;
  Officer laufen als Boden-Team (kein seitliches Hängen am SUV —
  iGPU/Physik-Budget), kein Tränengas (P26-Kandidat).
- **Low-Grip kompatibel mit Motor/Panzerung:** GTA Drift Tuning
  deaktiviert andere Performance-Upgrades — hier ist Low-Grip ein
  Reifen-Upgrade wie Bulletproof (konsistent mit dem Tuning-System).
- **Anhänger kinematisch statt Joint:** TowService-Muster (freeze +
  Transform-Follow) statt Generic6DOFJoint — kein Solver-Jitter,
  deterministisch testbar. Fracht ist eine fixe Kiste (kein Aufladen).
- **Safehouse-Upgrades:** 3 statt GTA-Mansion-Paket (Podium/Workshop/
  Kino); Garage = 1 Personal-Wagen am aktiven Safehouse statt 10-Slot-
  Garage (iGPU-Budget).

## Quellen

- [1] GTA Wiki — Tactical Response Unit (4★, Body Armor, Enforcer, Carbine): https://gta.fandom.com/wiki/Tactical_Response_Unit
- [2] GTA Wiki — Wanted Level in GTA V (NOOSE ab 4★, 3 Officer/SUV, 5★ mehr): https://gta.fandom.com/wiki/Wanted_Level_in_GTA_V
- [3] DeviantArt/TheGreyPatriot — NOOSE (Armor, Helm/Balaclava, aggressiv): https://www.deviantart.com/thegreypatriot/art/National-Office-Of-Security-Enforcement-GTA-915901114
- [4] GTA Wiki — Vehicle Customization Wheels (Low Grip $500, Tire Smoke Farben): https://gta.fandom.com/wiki/Vehicle_Customization_in_GTA_V/Wheels
- [5] GTA Wiki — Wheels (Low Grip Drift, Tire Smoke): https://gta.wiki/w/Vehicle_Customization_in_GTA_V/Wheels
- [6] GTABase — Drift Tampa (Drift Tuning, Low Grip $500): https://www.gtabase.com/grand-theft-auto-v/vehicles/declasse-tampa-drift
- [7] Game8 — GTA 6 Tow Hook (Tow Hitch, rückwärts auto-connect, Abhängen): https://game8.co/games/GTA-6/archives/640129
- [8] The Games Wiki — Tow Hook (Hitch an meisten Autos, Trailer): https://thegameswiki.com/gta6/wiki/how-to-use-the-tow-hook
- [9] GTA Wiki — Safehouses in GTA Online (Garage, Spawn, Upgrades): https://gta.fandom.com/wiki/Safehouses_in_GTA_Online
- [10] GTABase — Apartments (Garage 2/6/10, Heist Planning Room): https://www.gtabase.com/grand-theft-auto-v/guides/property-types/apartments
- [11] GTA Wiki — Mansions (Vehicle Workshop, Armory, Podium Upgrades): https://gta.fandom.com/wiki/Mansions
- faculezcano/godot-drifting-car (MIT, nur Idee — Drift per Raycast): https://github.com/faculezcano/godot-drifting-car
- sanketsbrush/Godot-basic-3D-car-template (MIT, nur Idee — Skid/Drift): https://github.com/sanketsbrush/Godot-basic-3D-car-template
