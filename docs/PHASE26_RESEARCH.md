# Phase 26 — Recherche: Wasser & Zuflucht

**Scope:** Bootstrailer (Boote aufladen/transportieren, GTA-6-Hitch-Rezept),
Tränengas bei Verschanzung (SEK/NOOSE), Neon-Unterboden + Felgen-Kategorien
(Tuning-Vertiefung) und Safehouse-Innenräume (begehbar, Bett/Waffenschrank).
**Gesetz:** 100 % eigenes GDScript, keine Fremdassets/Fremdcode, gl_compatibility
/ iGPU-Budget (60 FPS, keine GI/SSR/Compute, keine GPU-Partikel/Lichter).

## A. GTA-Vorbilder (Rezept, kein Code)

### Bootstrailer (GTA 6 Tow Hitch)
- Jet Ski/Boot sitzt auf einem Metall-Trailer; **man kann es nicht vom
  Trailer besteigen** — erst zu Wasser lassen [1][2][3].
- Ablauf: Pickup mit Hitch rückwärts an den Trailer → **auto-connect**,
  gerade ziehen, dann **rückwärts die Rampe ins Wasser**, bis der Trailer
  unter Wasser ist → Boot per Taste lösen, schwimmen, besteigen [1][2].
- GTA 6: Boote können **wieder aufgeladen** werden (Boot zurück auf den
  Trailer fahren) — Zwei-Wege-System (P25-Recherche IGGM/Game8).
- Berlin: **Boots-Spedition** — Trailer mit Boot gespawnt, an Wagen hängen,
  zur Wasserzone (Spree-Ufer), Boot zu Wasser lassen, zurück aufs Trailer
  laden, zur Reederei-Depotzone liefern → Belohnung.

### Tränengas (NOOSE TRU)
- NOOSE wirft bei **4–5★ Tränengas auf Spieler in Deckung/Verschanzung**,
  um ihn rauszutreiben — auch auf offener Straße [4][5].
- Gaswolke: **DoT-Schaden** bei Aufenthalt, Bewegung bleibt möglich,
  Wolke dissipiert nach ~20 s (GTA V), NPC-Deckung wird erzwungen
  aufgegeben [4]. „Sustained exposure can be lethal" [4].
- Berlin: SEK-Officer wirft bei Spieler in Deckung (≤20 m) eine Wolke
  (Radius 4 m, 6 s Leben, 3 Schaden/0.5 s, Deckung wird verlassen).

### Neon-Unterboden + Felgen (Los Santos Customs)
- **Neon Layout** (Front/Back/Sides/Rundum) $1000–3000 (GTA V),
  **Neon-Farbe** $650 (13 Farben: Weiß, Blau, Electric Blue, Mint, Lime,
  Gelb, Golden Shower, Orange, Rot, Pony Pink, Hot Pink, Lila, Blacklight) [6].
- **Felgen-Typen**: High End, Lowrider, Muscle, Offroad, Sport, SUV, Tuner —
  rein kosmetisch, keine Performance-Änderung [7].
- Berlin: Neon-Kit €1500 (Rundum-Quad, **kein Licht** — emissives Quad,
  iGPU-Gesetz) + Farbe €650 (8 Farben). Felgen: 4 Stile (Sport/Chrome/
  Offroad/Lowrider) + Serie, Preis €800–1200, Optik + Radgröße.

### Safehouse-Innenraum (GTA V)
- Bett = **Speichern + Zeit vorspulen**: Michael 6 h, Franklin 8 h,
  Trevor 12 h [8][9]. Bei Fahndung sind Safehouse-Funktionen **deaktiviert**
  („if the player is wanted … safehouse functions are disabled") [8].
- Erste-Hilfe-Kit heilt, Kleiderschrank, Waffenschrank (Online) [9].
- Berlin: Besitz + aktives Safehouse → Innenraum wird möbliert
  (**Bett**: speichern + heilen + 6 h weiter, nur ohne Fahndung;
  **Waffenschrank**: Magazin auffüllen). POI-Innenräume sind bereits
  begehbar (P9) — kein Teleport nötig.

## B. Bestands-API (Inventur)

| System | Fund | Nutzung P26 |
|---|---|---|
| `WaterLib` | `is_water(Vector2)`, `LEVEL 0.06`, `surface_y` | Launch-Zone = echtes Wasser |
| `BoatService` | `water_spot_near(at)` (Ring-Suche ≤120 m), Gruppe boat_service | Launch-Punkt finden |
| `SandboxBoat` | RigidBody, `DriveMode {PLAYER,FERRY,MOORED}`, `on_interact` (kein freeze-Check!), `has_driver`, Gruppe boat | Boot auf Trailer: freeze + Besteig- Guard |
| `CoverSystem` | `is_in_cover()`, `leave(reason)`, Player `is_in_cover()` | Gas erkennt Deckung + erzwingt Verlassen |
| `NooseManager` (P25) | 0,5-s-Tick, Officer-Liste, `_retreat_all` | Gas-Wurf-Logik + Cloud-Verwaltung |
| `SandboxVehicle._build_wheels` | 4 CylinderMesh-Visuals (radius 0.35, height 0.25, MatLib „boots") | Felgen-Restyle (Mesh + Material + wheel_radius) |
| `SandboxFire._append_quad` / `WorldStreamer._append_box` | statische Mesh-Helfer | Gas-Wolke (Quads) + Neon (dünne Box) |
| `VehicleTuning` (P25) | buy-Muster + Rabatt 0.75 + `_persist` | Neon-/Felgen-Kauf |
| `POIServicePoint` | StaticBody layer 32, `on_interact`, `get_interact_hint` — Greifer raycastet Layer 32 | Bett/Waffenschrank-Interaktion |
| `BerlinPOI` | Immobilien sind POIs Typ IMMOBILIEN mit begehbarem Interior (`poi_builder.build_interior`), `door_pos` | Safehouse-Möbel im bestehenden Interior |
| `poi_builder._immobilien` | Tresen bei kz = −size.z/2+1.6 (vorne), Tisch bei z=2 | Bett hinten links, Schrank hinten rechts (kollisionsfrei) |
| `PropertySystem` (P25) | `_refresh_garage_car` bei Safehouse-Wechsel/Verkauf, Save | `_refresh_interior` analog |
| `DayNight` | `set_hour` wrappt modulo 24 (_elapsed wird neu gesetzt!) — **kein** advance | neues `advance_hours(h)` (_elapsed += …) |
| `Game` | `save_game()`, `wanted_level`, Save-Keys phase25 zuletzt | Bett-Speichern, Key `phase26` |
| HUD-Slots | … trailer 510, noose 540 | **boat_haul 570** |

## C. Architektur-Entscheidungen

1. **Tränengas = TearGasLib + SandboxGasCloud + NooseManager.** Manager
   prüft im 0,5-s-Tick: Spieler in Deckung + nächster Officer ≤20 m +
   Cooldown 8 s → Wolke an Spielerposition (max 2). Wolke = 4 Quads in
   1 Mesh (SandboxFire-Muster), 0.5 s Zünder, 6 s Leben, 0.5-s-Tick:
   Spieler ≤4 m → 3 Schaden + `cover.leave("Tränengas")` + Shake.
   Kein Licht/Partikel. Rückzug räumt Wolken ab.
2. **Neon/Felgen = NeonLib + WheelLib + Fahrzeug-Felder.** Neon =
   1 dünne Box (2.5×0.02×4.7) unter dem Chassis, unshaded + Alpha 0.5,
   Schatten aus — **kein Licht**, nur emissiver Look. Felgen = 4 Stile,
   ändern CylinderMesh (Radius/Höhe) + geteiltes Material (statischer
   Cache in WheelLib) + `wheel_radius` (Offroad größer). Beide im
   Upgrade-Block persistiert. Kauf: Kit €1500 einmalig + Farbe €650,
   Felgen €800–1200 (Serie gratis), Werkstatt-Rabatt gilt.
3. **Bootstrailer = BoatTrailerLib + SandboxBoatTrailer + BoatHaulService.**
   Trailer = flaches Bett + Winch-Pfosten (1 Mesh), Boot friert auf dem
   Trailer ein (TowService-Muster). Besteigen auf Trailer blockiert
   (GTA-6-Regel, Guard in SandboxBoat.on_interact). Zustände: TO_HITCH →
   TO_WATER (Launch-Zone = water_spot_near, ≤14 m/≤2 m/s) → LAUNCHED
   (Boot frei im Wasser) → TO_DEPOT (Boot ≤7 m/≤2 m/s am Trailer =
   aufgeladen) → Abgabe Reederei Treptow (≤9 m/≤2 m/s) → 60×(L+1)².
   Aussteigen hängt ab, Job läuft weiter (P25-Muster). Zeit 150+25 s/Level.
4. **Safehouse-Innenraum = SafehouseLib-Erweiterung + SafehouseInterior.**
   Besitz + aktives Safehouse → Möbel im bestehenden POI-Inneren
   (Bett hinten links, Waffenschrank hinten rechts, 3 Material-Buckets).
   Bett (Layer-32-Spot): ohne Fahndung → heilen + `advance_hours(6)` +
   `save_game()`. Schrank: Magazin voll. `DayNight.advance_hours` schaltet
   _elapsed vorwärts (kein set_hour-Wrap → Miete bleibt korrekt).
   Safehouse-Wechsel/Verkauf räumt Möbel ab (analog Garage-Wagen).
5. **iGPU:** keine neuen Lichter/Partikel. Gas = 1 Mesh/Wolke (max 2),
   Neon = 1 Box/Wagen, Felgen = bestehende 4 Meshes (Restyle), Möbel =
   3 Surfaces nur bei Besitz. Boot/Trailer nur während des Jobs.

## D. Verträge (Lib-Konstanten)

- `TearGasLib`: THROW_RANGE 20, THROW_COOLDOWN 8, FUSE 0.5, CLOUD_RADIUS 4,
  CLOUD_LIFE 6, TICK 0.5, TICK_DAMAGE 3, MAX_CLOUDS 2.
  `should_throw(dist, in_cover, cooldown)`, `cloud_active(age)`, `in_cloud(dist)`.
- `NeonLib`: KIT_PRICE 1500, COLOR_PRICE 650, 8 Farben (white/blue/mint/
  lime/yellow/orange/red/purple). `neon_price(has_kit, id)`, `neon_color(id)`.
- `WheelLib`: STYLES stock 0/sport 800/chrome 1200/offroad 1000/lowrider 900
  (Radius 0.32–0.42, Breite 0.22–0.34). `style_by_id`, `style_price`,
  `material_for` (statischer Cache).
- `BoatTrailerLib`: HITCH 4/3, FOLLOW_DIST 6.5, LAUNCH 14/2, LOAD 7/2,
  DROP 9/2, UNHITCH_SPEED 16, BASE_REWARD 60, TIME 150+25/Level,
  BOAT_UP 1.15, DEPOT = Reederei Treptow door −6 z.
  `reward_for_level`, `time_for_level`, `can_hitch/launch/load/drop`, `depot_pos`.
- `SafehouseLib` (P26-Teil): BED_SLEEP_HOURS 6, `bed_pos(p)`, `locker_pos(p)`.
- `SandboxVehicle`: `neon_color_id`, `wheel_style` + Setter, Upgrade-Block.
- `SandboxBoat.on_interact`: freeze-Guard (Trailer-Regel).
- `DayNight.advance_hours(h)`.
- `Game`-Save-Key `phase26` = {"boat_haul": {delivered, earnings, best_level}}.

## E. Test-Plan

`tests/phase26_test.gd` (~26 Checks, frame-getakt): TearGas-Mathe (Wurf-
Bedingungen), Wolke (Zünder, DoT am Spieler, Ablauf, Max 2); Neon-Mathe
(Kit+Farbe-Preise), Kauf/Sichtbarkeit/Roundtrip; Felgen-Mathe, Kauf
(Radius/Material), Roundtrip; BoatTrailer-Mathe, Start (Boot eingefroren
auf Trailer, Besteigen blockiert), Hängen, Launch (Wasser), Aufladen,
Depot-Abgabe (€240, Level 2); Safehouse-Interior (Möbel da, Bett heilt +
6 h + Save, Bett bei Fahndung blockiert, Schrank lädt nach); Persistenz
(phase26-Key, Interior-Roundtrip) + Welt-Integration (KiezFon, HUD 570).
Dazu Voll-Regression P1–P26 + Welt-Smoke + Perf-Delta (sauberer Save).

## F. Umsetzung und Verifikation

### Implementierung

| Datei | Inhalt |
|---|---|
| `scripts/world/tear_gas_lib.gd` | **neu** — Wurf ≤20 m + Deckung + 8 s Cooldown, Zünder 0.5 s, Radius 4 m, Leben 6 s, 3 Schaden/0.5 s, max 2 Wolken |
| `scripts/world/neon_lib.gd` | **neu** — Kit €1500 + Farbe €650, 8 Farben, `neon_price(has_kit, id)` |
| `scripts/world/wheel_lib.gd` | **neu** — 5 Stile (Serie/Sport/Chrome/Offroad/Lowrider), €800–1200, Radius 0.32–0.42, statischer Material-Cache |
| `scripts/world/boat_trailer_lib.gd` | **neu** — Hängen 4/3, Folgen 6.5 m, Launch 14/2, Laden 7/2, Depot 9/2, 60×(L+1)², Zeit 150+25 s, Depot Reederei Treptow |
| `scripts/world/sandbox_gas_cloud.gd` | **neu** — 4 Quads in 1 Mesh (SandboxFire-Muster), Zünder/Leben/DoT-Takt, Deckung erzwingen verlassen, `force_tick` (Test) |
| `scripts/vehicle/sandbox_boat_trailer.gd` | **neu** — flaches Bett + Winch-Pfosten (1 Mesh), hitch=freeze/unhitch=frei |
| `scripts/world/boat_haul_service.gd` | **neu** — TO_HITCH→TO_WATER→LAUNCHED→TO_DEPOT, Boot friert auf Trailer, Launch an Wasserzone (water_spot_near), Aufladen ≤7 m, Depot-Abgabe, HUD 570, Save |
| `scripts/world/safehouse_spot.gd` | **neu** — Layer-32-Spot: Bett (heilen + advance_hours(6) + save_game, bei Fahndung blockiert), Waffenschrank (Magazin voll) |
| `scripts/world/safehouse_interior.gd` | **neu** — Bett/Schrank/Teppich in 3 Material-Buckets, 2 Box-Shapes, 2 Spots; Positionen aus SafehouseLib |
| `scripts/world/safehouse_lib.gd` | P26-Teil: BED_SLEEP_HOURS 6, `bed_pos/locker_pos` (size-Fallback für PropertyLib-Dicts) |
| `scripts/world/noose_manager.gd` | `_maybe_throw_gas` (0,5-s-Tick: Deckung + Officer ≤20 m + Cooldown), `throw_gas` (max 2), Wolken-Cleanup im Rückzug |
| `scripts/vehicle/sandbox_vehicle.gd` | `neon_color_id`/`wheel_style` + Setter (Neon = 1 dünne Box unshaded/Alpha, Felgen = Mesh+Material+wheel_radius), `_wheel_vis`, Upgrade-Block |
| `scripts/vehicle/sandbox_boat.gd` | `on_interact` freeze-Guard (GTA-6-Regel: Boot auf Trailer nicht besteigbar) |
| `scripts/ui/vehicle_tuning.gd` | `buy_neon/buy_wheels` (+ Rabatt), Menü: 8-Farben-Grid + „Neon aus", 5 Felgen-Buttons |
| `scripts/world/property_system.gd` | `_interior` + `_refresh_interior` (BerlinPOI-Geometrie), Aufrufe in buy/set_safehouse/sell/load, `get_interior` |
| `scripts/world/day_night.gd` | `advance_hours(h)` — _elapsed wächst echt (kein set_hour-Wrap über Mitternacht, Miete bleibt korrekt) |
| `scripts/world/world.gd` | BoatHaulService instanziiert |
| `scripts/core/story_system.gd` | KiezFon-Kontakt „Boots-Spedition" (service: boat_haul) + Handler |
| `scripts/core/game.gd` | Save-Key `phase26` (Boots-Statistik); Neon/Felgen im vehicle_upgrades-Block, Innenraum am Besitz |
| `tests/phase26_test.gd/.tscn` | **neu** — 23 Checks, frame-getakt (380 Frames) |
| `tests/perf_probe.gd` | Header PHASE 26 + P26-Zeile (Boots-Spedition/Gas-Wolken/Innenräume/Neon-Kit) |

### Gefundene Fehler (beim Bau behoben)

1. **`Array[T].pop_front()` gibt Variant zurück** — `var old := …` löst
   die Variant-Inferenz-Warnung (als Error) aus. Fix: expliziter Typ
   `var old: SandboxGasCloud = _clouds.pop_front()`.
2. **PropertyLib-Dicts haben kein "size"** — die Gebäude-Geometrie steht
   in BerlinPOI.CATALOG (gleiche ID). `bed_pos/locker_pos` bekamen einen
   size-Fallback (Altbau 14×12), `_refresh_interior` nimmt jetzt
   BerlinPOI.by_id für die Geometrie.
3. **`global_position` vor Tree-Entry** — CollisionShapes wurden vor
   add_child global positioniert → „!is_inside_tree"-Error + Position
   verworfen. Fix: lokale `position` (Interior/Body im Ursprung).
4. **Zwei identische Gas-Quads** (Z-Fighting) — zweite Quad versetzt
   (0.3, 1.2, 0.5), damit die Wolke Tiefe hat.

### Verifikation

- `phase26_test`: **PASS — 23 Checks** (EXIT 0), **0 Script Errors**.
- Voll-Regression **26/26 PASS** (3 Batches, je Save-Reset).
- Welt-Smoke: EXIT 0, **0 Script Errors**.
- perf_probe (sauberer Save): **587 Surfaces · 34.924 Dreiecke ·
  354 CollisionShapes · 80,9 MB · 2.007 Nodes · 280 Chunks**.
  Delta P25→P26: **±0 / ±0 / ±0 / +0,5 MB / +4 Nodes / ±0** —
  idle geometrie-neutral (Gas nur bei Deckung+4★, Neon/Felgen nur bei
  Kauf, Boot/Trailer nur im Job, Möbel nur bei Besitz+Safehouse).

### Abweichungen vom GTA-Vorbild (bewusst)

- **Tränengas:** Wolke 6 s statt GTA ~20 s (iGPU + Testbarkeit), wirkt
  nur auf den Spieler (keine NPC-Panik), kein Wurf-Arc (Wolke erscheint
  nach 0.5 s Zünder an der Spielerposition). SEK wirft nur bei Deckung,
  nicht auf offener Straße (GTA tut beides).
- **Neon:** 1 Rundum-Layout statt 7 GTA-Layouts, 8 statt 13 Farben —
  emissives Quad, **kein echtes Licht** (iGPU-Gesetz). Kein Boden-Glow.
- **Felgen:** 5 Stile statt 7 GTA-Kategorien + hunderten Rim-Designs;
  Offroad ändert den Physics-Radius minimal (GTA: rein kosmetisch).
- **Bootstrailer:** Boot wird per Nähe+Tempo automatisch geladen
  (≤7 m/≤2 m/s) statt physisch auf die Rampe gefahren — kinematisches
  TowService-Muster, kein Joint-Solver. Kein Treibstoff-System (GTA 6).
- **Safehouse-Innenraum:** Möbel im bestehenden POI-Raum statt
  separatem Apartment-Interior (kein Teleport-System nötig); Bett nur
  am aktiven Safehouse, 6 h wie Michael. Kein Kleiderschrank/TV.

## Quellen

- [1] gta.guide — GTA 6 boats and jet skis (Trailer, Rampe, Launch): https://gta.guide/gta-6/guides/boats-and-jet-skis
- [2] ShowGamer — GTA 6 Jet Ski launch (auto-connect, rückwärts Rampe, release): https://showgamer.com/en/guides/8016-kak-sest-na-gidrocikl-v-gta-6-i-spustit-ego-na-vodu-u-doma-dzheysona
- [3] GameRant — GTA 6 Jet Ski (nicht vom Trailer besteigen, zu Wasser): https://gamerant.com/gta-6-jet-ski-jason-house/
- [4] GTA Wiki — Tear Gas (NOOSE 4–5★ gegen Deckung, DoT, Wolke ~20 s): https://gta.fandom.com/wiki/Tear_Gas
- [5] GTA Wiki — Tactical Response Unit (Tränengas bei Verschanzung): https://gta.fandom.com/wiki/Tactical_Response_Unit
- [6] GTA Wiki — Vehicle Customization Lights (Neon Layout $1000–3000, Farbe $650, 13 Farben): https://gta.fandom.com/wiki/Vehicle_Customization_in_GTA_V/Lights
- [7] GTA Wiki — Los Santos Customs (Felgen-Typen: High End/Lowrider/Muscle/Offroad/Sport/SUV/Tuner, kosmetisch): https://gta.fandom.com/wiki/Los_Santos_Customs
- [8] Grand Theft Wiki — Safehouses in GTA V (Bett speichert + 6/8/12 h, Funktionen bei Fahndung deaktiviert): https://www.grandtheftwiki.com/Safehouses_in_GTA_V
- [9] GTA Wiki — Safehouses in GTA V (Erste Hilfe, Kleiderschrank, Garage): https://gta.fandom.com/wiki/Safehouses_in_GTA_V
- OutBlade/neon-harbor (MIT, nur Idee — Neon-City-Open-World): https://github.com/OutBlade/neon-harbor
- zKlau/Godot-Pirate-Game (keine Lizenz, nicht nutzbar — nur zur Kenntnis): https://github.com/zKlau/Godot-Pirate-Game
