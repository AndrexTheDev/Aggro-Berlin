# Phase 28 — Recherche: Ordnung & Chrom

**Scope:** Verwahrstelle/Impound (Busted → Personal-Wagen wird eingezogen,
€250 Auslösen oder Klauen → 2★), Lowrider-Hydraulik (Hop + Tilt, 3 Stufen),
Abschlepp-Seilwinde (Pannenwagen aus der Ferne heranziehen) und
Safehouse-Deko (Wandbilder/Pflanzen/Lampe als Upgrade).
**Gesetz:** 100 % eigenes GDScript, keine Fremdassets/Fremdcode, gl_compatibility
/ iGPU-Budget (60 FPS, keine GI/SSR/Compute, keine GPU-Partikel/Lichter).

## A. GTA-Vorbilder (Rezept, kein Code)

### Verwahrstelle / Impound
- GTA V/Online: Wird der Spieler **verhaftet (Busted)** oder von der Polizei
  getötet, während sein **Personal Vehicle** in der Nähe (~1 Block) steht,
  wird es zur **Verwahrstelle (LSPD Auto Impound / Mission Row)** gebracht [1][2][3].
- Rückholung: **€250 Gebühr** (GTA $250) am Tor zahlen → Wagen frei, **kein
  Wanted**. ODER über den Zaun steigen und **selbst klauen** → sofort
  **2★ Wanted** [1][2][3][4].
- Wer zu lange wartet oder ein anderes Personal Vehicle nutzt, dessen
  eingezogener Wagen wird **zerstört** (Versicherung holt ihn zurück) [2][4].
  Berlin: vereinfacht — der Wagen bleibt in der Verwahrstelle, bis er
  ausgelöst oder geklaut wird (kein Crush-Timer, kein Insurance-API).
- Berlin: ImpoundService — bei Busted das gefahrene Auto zur Verwahrstelle
  (Hof neben der Wache Mitte) teleportieren + einfrieren. Am Schalter (E)
  €250 zahlen → frei. Oder ins Auto steigen (E) → klauen → 2★ + frei.

### Lowrider-Hydraulik
- GTA Online **Benny's Original Motor Works** (Lowriders-Update): Hydraulik
  exklusiv für Lowrider-Customs. Stufen von **$125.000 bis $290.000** [5].
- Steuerung (PC): **X halten** + Bewegungsrichtung → Wagen **neigen**
  (Front/Heck/Seite); **X tippen/loslassen** → **Hüpfen (Hop)**; wiederholtes
  Pumpen = höherer Sprung [5][6][7][8]. Hydraulik ändert **nicht** Top-Speed,
  nur Federung/Show [6].
- Berlin: HydraulicLib — 3 Stufen (Standard €3000 / Custom €7000 /
  Competition €15000, Berlin-Skala statt GTA-Online-Inflation). Taste **B**
  (frei) tippen = Hop (vertikaler Impuls), B + WASD = Tilt (Drehimpuls).
  Höhere Stufe = stärkerer Hop/Tilt. Kein Top-Speed-Effekt.

### Abschlepp-Seilwinde
- GTA V Tonya „Pulling Favors" / Abschleppwagen: Kranarm + Winde zieht das
  Pannenauto heran. Berlin (P23): Haken greift automatisch ≤6.5 m bei
  ≤3 m/s, Auto folgt kinematisch. **P28-Erweiterung:** Seilwinde zieht das
  Ziel aus **≤15 m** heran (LMB halten), bis es in Haken-Reichweite ist —
  echtes Heranziehen statt nur Hinterherfahren. Kabel = dünne Box (wie
  Feuerwehr-Strahl), kein Joint-Solver.

### Safehouse-Deko
- GTA Online Apartments/Mansions: **Interior-Style** wählbar (Modern, Moody,
  Vibrant …), Deko-Objekte, Trophäen, Pflanzen, Beleuchtung [9][10][11].
  High-End = „colorful decorations, good lighting" [9].
- Berlin: DecorLib — Deko-Upgrade (€4500) am Makler: Wandbilder (2 Quads),
  Topfpflanzen (2), Stehlampe (emissiv, **kein Licht**), Teppich-Farbe.
  Nur im besessenen + aktiven Safehouse, bestehende Material-Buckets.

## B. Bestands-API (Inventur)

| System | Fund | Nutzung P28 |
|---|---|---|
| `ArrestService._busted(car)` | steigt aus, teleportiert Spieler, Kaution, Wanted weg | + ImpoundService.impound(car) aufrufen |
| `SandboxVehicle` | `on_interact`, `_exit`, `freeze`, `vehicle_id`, Upgrade-Block, `_drive_player` | + `is_impounded`, Hydraulik (hop/tilt), Impound-Klau-Check in on_interact |
| `BerlinPOI` Polizei | Mitte (−180,0,200), `door_pos` | Verwahrstelle-Hof neben Wache Mitte |
| `TowService` | State {IDLE,TO_TARGET,TOWING}, `_hook` (freeze), `_spray`-Muster, `get_save_data` | + WinchLib: TO_TARGET + LMB → Ziel heranziehen, Kabel-Mesh |
| `TowLib` | HOOK_RANGE 6.5, HOOK_MAX_SPEED 3, FOLLOW_DIST 5.5 | WinchLib ergänzt (WINCH_RANGE 15) |
| `FireService._show_stream` | dünne Box von→nach, look_at + scale | Kabel-Visual für Winde |
| `SafehouseLib.UPGRADES` | garage/armory/medstation (id/name/price/desc), `upgrade_price/name`, `has_upgrade` | + „deko" Upgrade |
| `PropertySystem` | `buy_upgrade(id,kind)`, `_refresh_interior`, `get_interior`, `upgrades` Dict | Deko-Kauf → Interior rebuild + add_decor |
| `SafehouseInterior.setup(p)` | 3 Buckets (wood/poi_white/poi_dark), `_bucket_box` | + `add_decor()` (eigener Bucket oder bestehende) |
| `POIServicePoint` | Layer 32, `on_interact`, Gruppe poi_service_point | ImpoundSpot-Muster (Layer 32, E) |
| `VehicleTuning` | buy-Muster + Rabatt + `_persist`, `_rebuild`-Kategorien | + Hydraulik-Kategorie (3 Stufen) |
| `Game` | `add_crime`, `spend_money`, `vehicle_upgrades`, Save-Keys phase27 zuletzt | + Key `phase28` (impound-State) |
| Input | `throw` (LMB) im Auto frei (FireService nutzt es), B frei | Winde = throw, Hydraulik = neue Action `hydraulic` (B) |
| HUD-Slots | … boat_haul 570, arrest 600 | **impound 630** |

## C. Architektur-Entscheidungen

1. **Impound = ImpoundLib + ImpoundService + SandboxVehicle.is_impounded.**
   ArrestService._busted ruft ImpoundService.impound(car): Wagen zur
   Verwahrstelle (Hof neben Wache Mitte) teleportieren, `freeze=true`,
   `is_impounded=true`. ImpoundSpot (Layer 32) am Hof: E → €250 zahlen →
   `release` (freeze=false, is_impounded=false, Wagen neben Spieler).
   Klauen: SandboxVehicle.on_interact prüft is_impounded → ImpoundService.steal
   → `Game.add_crime(50)` (2★, Mitte des Bands, robust gegen Decay) + release. Nur 1 Wagen gleichzeitig (neuer
   ersetzt alten → alter wird frei/verworfen). Persistenz: Snapshot
   (vehicle_id + upgrades) im phase28-Key, beim Laden respawnen.
2. **Hydraulik = HydraulicLib + SandboxVehicle-Felder + Tuning + Input.**
   `hydraulic_level` 0–3, `set_hydraulic`, `hydraulic_hop()` (zentraler
   Aufwärts-Impuls), `hydraulic_tilt(dir)` (Drehimpuls). In `_drive_player`:
   B tippen → Hop, B halten + WASD → Tilt. Höhere Stufe = stärker. Kein
   Top-Speed-Effekt. Persistiert im Upgrade-Block. Neue Input-Action
   `hydraulic` (B, physical 66). Tuning-Kategorie „Hydraulik (Lowrider)".
3. **Seilwinde = WinchLib + TowService-Erweiterung.** In TO_TARGET: LMB
   (throw) halten + Ziel ≤ WINCH_RANGE (15 m) → Ziel bewegt sich mit
   WINCH_SPEED (4 m/s) auf den Wagen zu, Kabel-Mesh (dünne Box) sichtbar.
   Sobald ≤ HOOK_RANGE (6.5 m) → normaler `_hook`. Kein neuer State nötig
   (Winde ist ein Modus in TO_TARGET). Kabel nur solange gezogen wird.
4. **Deko = DecorLib + SafehouseLib-Upgrade + SafehouseInterior.add_decor.**
   „deko" in UPGRADES (€4500). PropertySystem.buy_upgrade → _refresh_interior
   → Interior.add_decor (Wandbilder, Pflanzen, Stehlampe emissiv, Teppich).
   DecorLib liefert die Box-Liste (Position relativ zur Raumgröße). Nur bei
   Besitz + aktivem Safehouse. Kein neuer Prozess-Tick.
5. **iGPU:** keine neuen Lichter/Partikel. Impound = 1 Node + 1 Spot + 1
   Marker (nur bei eingezogenem Wagen). Hydraulik = Impuls auf bestehenden
   Body (0 neue Nodes). Winde = 1 Kabel-Mesh (nur im Job beim Ziehen).
   Deko = bestehende Buckets + 1 emissiver Lampen-Quad (nur bei Kauf).

## D. Verträge (Lib-Konstanten)

- `ImpoundLib`: FEE 250, STEAL_WANTED 2, LOT_POS (Hof neben Wache Mitte),
  `release_cost()`, `steal_heat()` (50 → 2★, decay-robust), `lot_slot(index)`.
- `HydraulicLib`: STUFEN [standard 3000, custom 7000, competition 15000],
  `price(level)`, `hop_impulse(level)`, `tilt_impulse(level)`, `name(level)`.
- `WinchLib`: WINCH_RANGE 15, WINCH_SPEED 4, `can_winch(dist)`,
  `winch_step(dist, delta)` (neue Distanz), `cable_visible(dist, pulling)`.
- `DecorLib`: PRICE 4500, `decor_boxes(size)` → Array[{pos, size, mat}],
  `lamp_color()`, `has_deco(list)`.
- `SafehouseLib`: + UPGRADES-Eintrag „deko".
- `SandboxVehicle`: `is_impounded`, `hydraulic_level`, `set_hydraulic`,
  `hydraulic_hop`, `hydraulic_tilt`, Upgrade-Block + „hydraulic".
- `Game`: Key `phase28` = {"impound": {id, upgrades, active}}.
- `TowService`: Winde in TO_TARGET (throw halten), Kabel-Mesh, Getter.
- `ImpoundService`: impound/release/steal, get_save_data/load_save_data,
  Gruppe impound_service, HUD 630.

## E. Test-Plan

`tests/phase28_test.gd` (~22 Checks, frame-getakt): Impound-Mathe (Gebühr,
Klau-Heat, Lot-Slot), Busted → Wagen eingezogen (freeze, is_impounded, am
Lot), Auslösen (€250 → frei, kein Wanted), Klauen (2★ + frei); Hydraulik-
Mathe (Preise, Hop/Tilt skaliert), Kauf + Roundtrip, Hop (linear_velocity.y
> 0), Tilt (angular_velocity); Winden-Mathe (can_winch, winch_step),
Pannenwagen aus 12 m heranziehen → Haken; Deko-Mathe (Boxen, Preis),
Kauf → Interior hat Deko-Meshes, Roundtrip; Welt-Integration
(ImpoundService-Gruppe, HUD 630, phase28-Key, hydraulic-Action).
Dazu Voll-Regression P1–P28 + Welt-Smoke + Perf-Delta (sauberer Save).

## F. Umsetzung und Verifikation

### Implementierung

| Datei | Rolle |
|---|---|
| `scripts/world/impound_lib.gd` | Verwahrstellen-Mathe: €250 Auslösen, Klauen-Heat 50 (→2★, decay-robust), Hof-Position neben Wache Mitte, Slots, Schalter-Pos |
| `scripts/world/impound_service.gd` | Wagen einziehen (teleport+frozen+is_impounded), Schalter (€250 → frei), Klauen (2★ + frei), 1 Wagen gleichzeitig, HUD 630, Snapshot-Persistenz |
| `scripts/world/impound_spot.gd` | Layer-32-Schalter am Hof (E → pay_release), Hint |
| `scripts/world/hydraulic_lib.gd` | 3 Stufen (€3000/7000/15000), Hop-/Tilt-Impuls skaliert, kein Stufe-0-Effekt |
| `scripts/world/winch_lib.gd` | Seilwinde: ≤15 m, 4 m/s Zug, can_winch/winch_step/cable_visible |
| `scripts/world/decor_lib.gd` | Deko €4500, Box-Layout (Wandbilder/Pflanzen/Teppich), Lampen-Farbe (emissiv) |
| `scripts/vehicle/sandbox_vehicle.gd` | + is_impounded (Klau-Check in on_interact), hydraulic_level/set_hydraulic/hop/tilt, B-Input in _drive_player, Upgrade-Block „hydraulic" |
| `scripts/ui/vehicle_tuning.gd` | + buy_hydraulic + Hydraulik-Kategorie (3 Stufen + Serie) |
| `scripts/world/tow_service.gd` | + Seilwinde in TO_TARGET (LMB halten → Ziel heranziehen, Kabel-Mesh), is_winching-Getter |
| `scripts/world/safehouse_lib.gd` | + UPGRADES-Eintrag „deko" (€4500) |
| `scripts/world/safehouse_interior.gd` | + add_decor (DecorLib-Boxen + emissive Stehlampe), has_decor, _room_pos/_room_size |
| `scripts/world/property_system.gd` | Deko-Kauf → Interior-Rebuild + add_decor; _refresh_interior wendet Deko an |
| `scripts/world/arrest_service.gd` | _busted → ImpoundService.impound(car) |
| `scripts/world/world.gd` | + ImpoundService eingehängt |
| `scripts/core/game.gd` | + Save-Key `phase28` (Impound-Snapshot) |
| `project.godot` | + Input-Action `hydraulic` (B, physical 66) |
| `tests/phase28_test.gd/.tscn` | 16 Checks, frame-getakt |
| `tests/perf_probe.gd` | PHASE-28-Header + P28-Zeile |

### Fehlerfunde beim Bau (behoben)

1. **Klauen gab 1★ statt 2★:** `STEAL_HEAT 40` ist die exakte Grenze des
   2★-Bands (heat/20). Der sofort einsetzende Wanted-Decay drückte die
   Heat in 10 Frames auf 39.9 → int(39.9/20)=1. Fix: **STEAL_HEAT 50**
   (Mitte des Bands 40–60, ~22 s Decay-Puffer bis zum Abstieg auf 1★).
2. **`_drive_player` hat kein delta-Parameter:** Hydraulik-Tick nutzt
   `get_physics_process_delta_time()` statt eines übergebenen delta.
3. **Deko-Rebuild:** `_refresh_interior` early-returnt bei gleichem
   property_id — Deko-Kauf muss den Interior erst freigeben (`queue_free`
   + null), damit add_decor beim Neuaufbau greift.

### Verifikation

- `phase28_test`: **PASS — 16 Checks, 0 Script Errors, EXIT 0**
  (Impound-Mathe, Einziehen/Auslösen/Klauen, Hydraulik-Mathe/Kauf/
  Roundtrip/Hop/Tilt, Winden-Mathe/Heranziehen/Haken, Deko-Mathe/Kauf/
  Interior, Persistenz, Welt-Integration).
- Voll-Regression **28/28 PASS** (smoke + P2–P28, Batches ≤10, Save-Reset).
  phase6_test: vorbestehende Engine-`is_finite`-Warnungen (kein P28-Bezug).
- Welt-Smoke: EXIT 0, 0 Script Errors.
- Perf (sauberer Save): **587 Surfaces · 34.924 Tris · 354 Shapes · 81,5 MB ·
  2.013 Nodes · 280 Chunks**. Delta P27→P28: **±0 Geometrie** (Surfaces/
  Tris/Shapes/Chunks), **+3 Nodes** (ImpoundService + CanvasLayer + Label),
  **+0,2 MB**. Hof-Marker/Schalter nur bei eingezogenem Wagen, Hydraulik =
  Impuls auf bestehenden Body (0 Nodes), Winde-Kabel nur im Job, Deko nur
  im besessenen Safehouse → idle-neutral.

### Bewusste Abweichungen vom GTA-Vorbild

- **Kein Crush-Timer/Insurance:** GTA zerstört den eingezogenen Wagen nach
  zu langer Wartezeit (Mors Mutual holt ihn zurück). Berlin: der Wagen
  bleibt in der Verwahrstelle, bis er ausgelöst oder geklaut wird (kein
  Insurance-API vorhanden).
- **1 Wagen gleichzeitig:** GTA-Verwahrstelle hält 2 Fahrzeuge; Berlin
  ersetzt den alten beim neuen Einziehen (alter wird still freigegeben).
- **Hydraulik Berlin-Skala:** GTA Online $125k–$290k (Inflation); Berlin
  €3000/€7000/€15000. Hop/Tilt als Impuls auf den bestehenden Body statt
  echtem Federungs-Solver (iGPU, kein Custom-Physik-Step).
- **Deko = 1 Paket:** GTA Online hat 8+ Interior-Styles pro Apartment;
  Berlin ein Deko-Paket (€4500) mit Bildern/Pflanzen/Lampe/Teppich.
- **Seilwinde = kinematischer Zug:** kein Joint-Solver; das Ziel wird
  direkt heranbewegt (wie der kinematische Tow-Follow aus P23).

## Quellen

- [1] PC Gamer — GTA Online impound lot guide ($250 fee, steal back = 2-star): https://www.pcgamer.com/games/grand-theft-auto/gta-online-impound-lot-location-guide/
- [2] GTA Wiki — LSPD Auto Impound (vehicle stored, $250 retrieve, steal = 2★, crush if waited): https://gta.fandom.com/wiki/LSPD_Auto_Impound
- [3] ScreenRant — GTA 5 Impound location & use (busted → car impounded, pay or steal): https://screenrant.com/gta-5-impound-location-uses-guide/
- [4] GTA Wiki — LSPD Auto Impound (gta.wiki mirror, $250 / 2-star / crush): https://gta.wiki/w/LSPD_Auto_Impound
- [5] GTA Wiki — Vehicle Features/Hydraulics (Benny's, $125k–$290k, hop/tilt/pump): https://gta.fandom.com/wiki/Vehicle_Features/Hydraulics
- [6] worldstruth — How to Get Hydraulics GTA 5 (Benny's, tiers, no top-speed effect): https://worldstruth.co.uk/reads/2026/04/02/guide-how-to-get-hydraulics-in-gta-5-quick-easy-steps.html
- [7] The Nerd Stash — How To Use Hydraulics GTA Online (hold X + direction, hop): https://thenerdstash.com/how-to-use-hydraulics-in-gta-online-explained/
- [8] Sportskeeda — How to use hydraulics GTA Online PC/PS4/Xbox (X/A + stick, bounce): https://www.sportskeeda.com/gta/how-use-hydraulics-cars-gta-online-pc-ps4-xbox-one
- [9] GTA Wiki — Apartments (interior styles, colorful decorations, lighting): https://gta.fandom.com/wiki/Apartments
- [10] GameSpot — GTA Online Mansions customization (tint/pattern/decor, trophies): https://www.gamespot.com/articles/how-to-buy-a-mansion-in-gta-online-and-all-customization-options/1100-6536859/
- [11] GTA BOOM — Mansions & customization (interior styles, add-on rooms): https://www.gtaboom.com/gta-online-a-safehouse-in-the-hills-dlc-guide-be82
- GitHub-Lizenzcheck: `Dechode/Godot-Simple-Vehicle` **MIT**, `Seerban/godot-vehicle` **MIT** (Ideen only, kein Code übernommen); `adamscott/truck-town-demo`/`steller102/godot-truck-town` **ohne Lizenz** (nicht genutzt). Kein Fremdasset, 100 % eigenes GDScript.
