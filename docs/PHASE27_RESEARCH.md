# Phase 27 — Recherche: Gesetz & Scheinwerfer

**Scope:** Verhaftung/Busted (GTA-Regel: Stillstand nach ~1 min Verfolgung,
Kaution statt Tod, Revier-Respawn), Xenon-Scheinwerfer + Kennzeichen-Text
(Tuning, Emissive/Label3D statt Licht), Kleiderschrank/TV im Safehouse
und Feuerwehr-Drehleiter (höherer Sprüh-Ursprung + Reichweite).
**Gesetz:** 100 % eigenes GDScript, keine Fremdassets/Fremdcode, gl_compatibility
/ iGPU-Budget (60 FPS, keine GI/SSR/Compute, keine GPU-Partikel/Lichter).

## A. GTA-Vorbilder (Rezept, kein Code)

### Verhaftung / Busted
- **1★:** Polizei verfolgt und **hält den Spieler unter Beschuss/Anhalten**
  („hold at gunpoint") — Widerstand (Kämpfen/Fliehen) eskaliert auf 2–3★ [1][3].
- **Fahrzeug-Verhaftung:** erst nach **~1 Minute Verfolgung ohne einen
  Cop zu verletzen** UND wenn der Spieler **anhält** [1][2].
- **Busted-Folgen:** Respawn an der **nächsten Polizeistation**, **Kaution/
  Geldstrafe**, **Munition + Körperpanzerung konfisziert** [3][4].
- Höhere Stufen (≥3★): Polizei schießt eher tödlich, Verhaftung selten [3].
- Berlin: ArrestService — zu Fuß ab 1–2★ (Officer ≤3 m + Stillstand),
  im Wagen nach 60 s Verfolgung (ohne Cop-Treffer) + Stillstand + Streifen-
  wagen ≤10 m → 3 s Countdown → Busted: Kaution €100×Level, Munition weg,
  nächstes Revier, Wanted weg.

### Xenon-Scheinwerfer + Kennzeichen
- **Xenon-Farben** = Neon-Farben (13), GTA V **$650** pro Farbe [P26-Quelle 6].
- **Custom-Kennzeichen:** GTA Online **$600** zum Anwenden, Text **A–Z/0–9
  + Leerzeichen, max 8 Zeichen** (keine Sonderzeichen) [5][6][7].
- Berlin: Xenon €650 (8 Farben, 2 Emissive-Quads vorn, **kein Licht**),
  Kennzeichen €600 (Label3D + weiße Platte hinten, 8 Zeichen alphanumerisch).

### Kleiderschrank / TV im Safehouse
- GTA-Safehouses: **Kleiderschrank** (Kleidung wechseln), **TV schauen**,
  Bett, Erste Hilfe, Garage [8][9][10].
- Berlin: Kleiderschrank (E) = Outfit-Farbe wechseln (4 Kiez-Looks,
  persistiert), TV (E) = **1 h Zeitvertreib** (advance_hours, Miete korrekt).

### Feuerwehr-Drehleiter
- GTA V Feuerwehrwagen: Wasserkanone; Drehleiter erhöht den Sprüh-Ursprung
  und die Reichweite (real: Leiterrettung aus Höhe). Berlin: 3 Stufen
  (0–3), jede +2.5 m Höhe / +4 m Reichweite, Taste L (landing_gear,
  sonst nur Flugzeug) schaltet durch, telescoping Mesh.

## B. Bestands-API (Inventur)

| System | Fund | Nutzung P27 |
|---|---|---|
| `Game` | `wanted_level/heat`, `clear_wanted`, `spend_money`, Save-Keys phase26 zuletzt | `police_hurt`-Signal, `outfit_id`, Key `phase27` |
| `NpcAI` | erbt `apply_damage` (kein Override), `_tick_angriff` schießt ab ANGRIFF | Override → `police_hurt` bei Cop-Treffer; 1★ = Anhalten statt Schießen |
| `NpcPool`/Gruppe npc | Polizei-NPCs (is_police, nicht is_noose) | Arrest-Nähe (zu Fuß) |
| `TrafficManager` | Polizeiwagen (is_police_car, DriveMode.POLICE), Gruppe vehicle | Arrest-Nähe (Fahrzeug) |
| `BerlinPOI` | 3 Polizeistationen (90,480 / −180,200 / 840,−60), `door_pos` | Busted-Respawn nächstes Revier |
| `PlayerController` | `_body_mesh` (PlayerBodyMesh), `get_weapon_system`, `health`, `_respawn` | Outfit anwenden, Munition konfiszieren, get_body_mesh-Getter |
| `HumanoidRig` | `parts`-Dict (MeshInstance3D), `clear_wounds`/`reset_bind_pose` setzen MatLib „humanoid" | `outfit_mat` + `apply_outfit` (NPCs unverändert) |
| `SandboxVehicle` | Forward +Z, Chassis, Upgrade-Block (neon/wheels zuletzt) | Xenon (2 Quads vorn +Z), Kennzeichen (Label3D hinten −Z) |
| `VehicleTuning` | buy-Muster + Rabatt + `_persist`, Menü-Grid | Xenon-Grid + Kennzeichen-LineEdit |
| `SafehouseInterior` (P26) | 3 Buckets, Bett/Schrank-Spots, `setup(p)` | Kleiderschrank + TV (4. Bucket poi_blue), 2 neue Spots |
| `SafehouseSpot` (P26) | Layer 32, kind bed/locker, on_interact | kind wardrobe/tv |
| `DayNight` | `advance_hours(h)` (P26, echt) | TV = 1 h |
| `FireService` | `_spray` (throw-Action), WATER_RANGE 20, statische Leiter-Deko auf Dach | funktionale Drehleiter (landing_gear), Sprüh-Höhe/Reichweite |
| `FireLib` | WATER_RANGE 20, EXTINGUISH_RATE 1.4 | LadderLib-Bonus auf Reichweite |
| Input | `landing_gear` (L) nur von SandboxPlane genutzt | Leiter-Taste im Feuerwehrwagen |
| HUD-Slots | … noose 540, boat_haul 570 | **arrest 600** |

## C. Architektur-Entscheidungen

1. **Verhaftung = ArrestLib + ArrestService + Game.police_hurt.**
   Service tickt 0,5 s: Verfolgungszeit läuft ab 1★; jeder Cop-Treffer
   (NpcAI.apply_damage-Override → Signal) setzt sie zurück (GTA „without
   hurting any cop"). Zu Fuß: 1–2★ + Officer ≤3 m + Stillstand → Countdown.
   Im Wagen: 60 s Verfolgung + Streifenwagen ≤10 m + Stillstand → Countdown.
   3 s → Busted: Kaution min(Geld, 100×Level), Munition 0, Aussteigen,
   Teleport nächstes Revier (door_pos), HP 100, Wanted weg, Statistik.
   1★-Cops schießen nicht mehr (halten an — GTA), NOOSE/≥2★ unverändert.
2. **Xenon/Kennzeichen = XenonLib + PlateLib + Fahrzeug-Felder.** Xenon =
   2 dünne Emissive-Boxen vorn (1 Mesh, unshaded, **kein Licht**), €650.
   Kennzeichen = weiße Platte + **Label3D** hinten (1 Draw Call Text),
   €600, sanitize A–Z/0–9/Space max 8. Beide im Upgrade-Block persistiert.
   Idle ohne Kauf: 0 neue Geometrie (Standard-Wagen ohne Platte wie bisher).
3. **Kleiderschrank/TV = OutfitLib + SafehouseLib-Erweiterung + Spots.**
   Outfit = geteiltes Material pro Look (statischer Cache) auf den
   Player-Rig-Parts (HumanoidRig.outfit_mat, NPCs unberührt). TV =
   advance_hours(1). Möbel im bestehenden Safehouse-Interior (4 Buckets).
   Outfit persistiert im phase27-Save, wird beim Laden angewandt.
4. **Drehleiter = LadderLib + FireService.** Stufe 0–3 (G schaltet durch),
   Sprüh-Ursprung +2.5 m/Stufe, Reichweite +4 m/Stufe. Telescoping-Mesh
   (3 Segmente, Pitch nach Stufe) ersetzt die statische Deko. Reichweiten-
   Bonus erlaubt Löschen weiter/hoog gelegener Herde. Kein neuer Body.
5. **iGPU:** keine neuen Lichter/Partikel. Xenon = 1 Mesh/Wagen (nur Kauf),
   Kennzeichen = 1 Platte + 1 Label3D (nur Kauf), Leiter = 1 Mesh am
   LFW (nur Einsatz), Outfit = Material-Tausch (0 neue Nodes), Arrest =
   1 Node + 0,5-s-Tick (nur bei Wanted aktiv).

## D. Verträge (Lib-Konstanten)

- `ArrestLib`: FOOT_RANGE 3, FOOT_MAX_LEVEL 2, CAR_RANGE 10,
  CAR_PURSUIT_TIME 60, STOP_SPEED 1, COUNTDOWN 3, FINE_BASE 100.
  `can_arrest_foot/car`, `fine_for(level, money)`, `nearest_station(pos)`.
- `XenonLib`: PRICE 650, `color(id)` (= NeonLib), `price(id)`.
- `PlateLib`: PRICE 600, MAX_LEN 8, `sanitize(text)`, `is_valid(text)`.
- `LadderLib`: MAX_LEVEL 3, BASE_HEIGHT 1.5, HEIGHT_PER_LEVEL 2.5,
  RANGE_BONUS 4. `spray_height/spray_range/next_level`.
- `OutfitLib`: 4 Looks (kiez_blau/kreuzberg_rot/mitte_grau/neon_gruen),
  `next_outfit_id`, `material_for` (null = Standard), `outfit_name`.
- `SafehouseLib` (P27-Teil): TV_HOURS 1, `wardrobe_pos(p)`, `tv_pos(p)`.
- `Game`: `signal police_hurt`, `outfit_id`, `set_outfit`, Key `phase27`
  = {"arrest": {times, fines}, "outfit": id}.
- `SandboxVehicle`: `xenon_color_id`, `plate_text` + Setter, Upgrade-Block.
- `HumanoidRig.outfit_mat` + `apply_outfit`; `PlayerController.get_body_mesh`.
- `FireService`: `set_ladder/get_ladder_level`, Sprüh-Höhe/Reichweite via LadderLib.

## E. Test-Plan

`tests/phase27_test.gd` (~26 Checks, frame-getakt): Arrest-Mathe (Fuß/Auto-
Bedingungen, Kaution, nächstes Revier), Verfolgungs-Reset bei Cop-Treffer,
Fuß-Verhaftung (Countdown → Busted: Geld/Munition/Revier/Wanted), Auto-
Verhaftung (60 s + Stillstand); Xenon-Mathe/Kauf/Sichtbarkeit/Roundtrip;
Kennzeichen-Sanitize (8 Zeichen, Sonderzeichen raus) + Kauf + Label3D;
Outfit-Mathe/Wechsel (Material am Rig) + Persistenz; TV (1 h); Kleiderschrank-
Spot; Leiter-Mathe (Höhe/Reichweite/Stufen), Sprüh-Reichweite 24 m mit
Stufe 1 / 20 m ohne; Welt-Integration (ArrestService-Gruppe, HUD 600,
phase27-Key). Dazu Voll-Regression P1–P27 + Welt-Smoke + Perf-Delta (sauberer Save).

## F. Umsetzung und Verifikation

### Implementierung

| Datei | Rolle |
|---|---|
| `scripts/world/arrest_lib.gd` | Verhaftungs-Mathe: Fuß (1–2★/3 m/Stillstand), Auto (60 s/10 m/Stillstand), Kaution 100×L (gedeckelt), nächstes Revier |
| `scripts/world/arrest_service.gd` | 0,5-s-Tick nur bei Wanted ≥1; Cop-Treffer-Reset (`Game.police_hurt`); 3-s-Countdown → Busted (Kaution, Munition weg, Aussteigen, Revier-Teleport, HP 100, Wanted 0); HUD Slot 600 |
| `scripts/world/xenon_lib.gd` | Xenon-Preis 650, Farbe = NeonLib (8 Farben) |
| `scripts/world/plate_lib.gd` | Kennzeichen 600, Sanitize A–Z/0–9/Space max 8, Valid |
| `scripts/world/ladder_lib.gd` | Drehleiter 3 Stufen: Höhe 1.5+2.5/Stufe, Reichweite 20+4/Stufe, Zyklus |
| `scripts/world/outfit_lib.gd` | 4 Kiez-Looks, geteiltes Material (Cache), Zyklus, Name |
| `scripts/world/safehouse_lib.gd` | + TV_HOURS 1, wardrobe_pos/tv_pos |
| `scripts/world/safehouse_spot.gd` | + kind wardrobe (Outfit wechseln + speichern) / tv (advance_hours 1) |
| `scripts/world/safehouse_interior.gd` | + Kleiderschrank (Holz) + TV (Wand links), 2 neue Spots, Kollision; bleibt bei 3 Material-Buckets |
| `scripts/vehicle/sandbox_vehicle.gd` | + xenon_color_id/plate_text, set_xenon (2 Emissive-Quads vorn, 1 Mesh, unshaded, kein Licht), set_plate (weiße Platte + Label3D hinten), Upgrade-Block |
| `scripts/ui/vehicle_tuning.gd` | + buy_xenon/buy_plate + Xenon-Grid (8 Farben) + Kennzeichen-LineEdit (max 8) |
| `scripts/world/fire_service.gd` | + Drehleiter (LadderLib): set_ladder/get_ladder_level, telescoping Mesh, Taste L, Sprüh-Höhe/Reichweite pro Stufe |
| `scripts/npc/npc_ai.gd` | + apply_damage-Override → `Game.police_hurt` bei Cop-Treffer; 1★-Cops schießen nicht (hold at gunpoint) |
| `scripts/npc/humanoid_rig.gd` | + outfit_mat/apply_outfit; clear_wounds respektiert Outfit |
| `scripts/player/player_controller.gd` | + get_body_mesh, arrest_respawn (HP 100, Munition 0, Position hart) |
| `scripts/core/game.gd` | + signal police_hurt, outfit_id/set_outfit, Save-Key `phase27` (Arrest-Statistik + Outfit) |
| `scripts/world/world.gd` | + ArrestService eingehängt |
| `tests/phase27_test.gd/.tscn` | 17 Checks, frame-getakt |
| `tests/perf_probe.gd` | PHASE-27-Header + P27-Zeile |

### Fehlerfunde beim Bau (behoben)

1. **ArrestService-Tick vermischte zwei Uhren:** `_pursuit` (Verfolgungszeit)
   wurde als Tick-Akkumulator missbraucht → Rest-Subtraktion verfälschte die
   60-s-Bedingung. Fix: eigener `_tick_acc` für den 0,5-s-Check, `_pursuit`
   läuft kontinuierlich.
2. **`get_speed()` ist 3D** (`linear_velocity.length()`) — Federungs-Bounce
   nach dem Spawn zählte als „Bewegung" und blockierte die Auto-Verhaftung
   ~2 s. Fix: ArrestService nutzt **horizontale** Geschwindigkeit für
   „Stillstand" (GTA: Wagen steht, nicht Federung).
3. **Test: Herd nicht in Service-Liste** — `_spray` besprüht nur `_fires`;
   ein frei in die Welt gesetztes Feuer wurde nie getroffen. Fix: Test
   hängt den Herd an `_fire.get_fires()`.
4. **Test: Polizisten-Wagen rollte in den Spieler** (pd 8→2 m, Speed-Spike
   → Countdown-Reset). Fix: parkierter Streifenwagen im Test `freeze = true`.
5. **`Game.get_save_data()` existiert nicht** — `save_game()` schreibt direkt.
   Test liest die Datei via StreamPeerBuffer zurück (echter Roundtrip).

### Verifikation

- `phase27_test`: **PASS — 17 Checks, 0 Script Errors, EXIT 0**
  (Arrest-Mathe, Cop-Treffer-Reset, Fuß-Busted, Auto-Busted, Xenon/Plate-
  Sanitize+Kauf+Roundtrip, Kleiderschrank-Outfit+Zyklus, TV +1 h, Persistenz,
  Drehleiter 20→24 m, Welt-Integration).
- Voll-Regression **27/27 PASS** (smoke + P2–P27, Batches ≤9, Save-Reset).
  Hinweis: `phase6_test` erzeugt 432 vorbestehende Engine-`is_finite`-
  Render-Warnungen (Polizei-Physik) — **ohne P27-Code reproduziert**, kein
  P27-Regression; Test besteht alle Checks (EXIT 0, 0 Script Errors).
- Welt-Smoke: EXIT 0, 0 Script Errors.
- Perf (sauberer Save): **587 Surfaces · 34.924 Tris · 354 Shapes · 81,3 MB ·
  2.010 Nodes · 280 Chunks**. Delta P26→P27: **±0 Geometrie** (Surfaces/Tris/
  Shapes/Chunks), **+3 Nodes** (ArrestService + CanvasLayer + Label),
  **+0,4 MB**. Xenon/Kennzeichen nur bei Kauf, Leiter nur im Einsatz,
  Outfit = Material-Tausch (0 Nodes), Kleiderschrank/TV nur im besessenen
  Safehouse → idle-neutral.

### Bewusste Abweichungen vom GTA-Vorbild

- **Munition statt Waffen+Panzerung:** GTA konfisziert alle Waffen + Armor;
  Berlin hat nur ein Magazin-Modell (`current_ammo`) → setzt das aktive
  Magazin auf 0 (kein Reserve-/Armor-System vorhanden).
- **Kein Missions-Fehlschlag bei Busted:** GTA bricht Missionen ab; Berlin
  lässt laufende Jobs weiterlaufen (kein globales Mission-Fail-API), nur
  Wanted wird gelöscht.
- **Verhaftung ab 1★ auch im Wagen:** GTA-Fahrzeug-Verhaftung ist an die
  60-s-Regel gebunden (hier übernommen); zu Fuß zusätzlich 1–2★ (GTA:
  ab 3★ tödlich). NOOSE (≥4★) verhaftet nie (schießt).
- **Kennzeichen ohne „B“-Präfix-Zwang:** GTA Online erlaubt freien Text
  (8 Zeichen); Berlin saniert auf A–Z/0–9/Space, kein automatisches
  Landespräfix (Spieler wählt frei, z. B. „B AG 260").
- **TV = reine Zeit:** GTA-TV hat Minispiele/Kameras; Berlin spult 1 h vor
  (Miete/Wochen laufen mit), kein Bildschirm-Inhalt (iGPU: kein Render-Target).

## Quellen

- [1] GTA Wiki — Wanted Level in GTA V (1★ hold at gunpoint, Fahrzeug-Verhaftung ~1 min ohne Cop-Treffer + Stopp): https://gta.fandom.com/wiki/Wanted_Level_in_GTA_V
- [2] Grand Theft Wiki — Police/Cops (Busted: Revier-Respawn, Geld + Waffen weg): https://www.grandtheftwiki.com/Cops
- [3] Grand Theft Wiki — Wanted Level in GTA V (Busted: nächste Station, Kaution, Munition + Panzerung konfisziert): https://www.grandtheftwiki.com/Wanted_Level_in_GTA_V
- [4] Rockstar Games GTA Vice City Wiki — Busted (Waffen/Armor weg, Revier-Respawn, Bestechung): https://rockstargamesgtavicecity.fandom.com/wiki/Busted
- [5] Rockstar Support — License Plate Creator FAQ (A–Z/0–9, keine Sonderzeichen): https://support.rockstargames.com/articles/249hFb5jI2MALgwGWd4iJ1/grand-theft-auto-online-license-plate-creator-faq
- [6] Sportskeeda — License Plate Creator (max 8 Zeichen, Spaces zählen): https://www.sportskeeda.com/gta/gta-online-license-plate-creator-guide-how-get-custom-plate-known-issues-and-more
- [7] Sportskeeda — Custom plates 2026 (Anwenden $600 in Los Santos Customs): https://www.sportskeeda.com/gta/how-make-custom-license-plates-gta-online-2026
- [8] GTA Wiki — Safehouses in GTA V (Kleiderschrank, TV, Bett, Erste Hilfe): https://gta.fandom.com/wiki/Safehouses_in_GTA_V
- [9] Grand Theft Wiki — Safehouses in GTA V (Kleidung wechseln, TV schauen): https://www.grandtheftwiki.com/Safehouses_in_GTA_V
- [10] GTA Wiki — Safehouses in GTA Online (TV, Kleiderschrank, Aktivitäten): https://www.grandtheftwiki.com/Safehouses_in_GTA_Online
- P26-Quelle [6]: GTA Wiki — Vehicle Customization Lights (Xenon = Neon-Farben, $650): https://gta.fandom.com/wiki/Vehicle_Customization_in_GTA_V/Lights
