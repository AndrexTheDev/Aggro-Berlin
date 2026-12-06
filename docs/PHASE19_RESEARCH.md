# Phase 19 — „Feuerwehr, KI-Rennen & Hangar-Garage": Firefighter, Race-AI, Immobilien-Ausbau

Recherche freier Komponenten (Lizenzen über die **GitHub-API** geprüft, nicht
über Wiki-/Asset-Library-Angaben), GTA-Soll und Umsetzungsplan. Wie in allen
Phasen: **nur Architektur-Muster übernehmen, kein Fremdcode, keine Fremdassets,
100 % eigenes GDScript**, `gl_compatibility`, 1280×720, 60 FPS, keine echte
GI/SSR/SDFGI, keine Compute-Shader, **keine GPU-Partikel** (`emit_particle`
fehlt in Compatibility).

---

## A. Lizenzprüfung (GitHub-API `/repos/{owner}/{repo}/license`)

| Repo | API-Lizenz | Sprache / ★ | Verdikt |
|---|---|---|---|
| `dreed47/simworks` | **MIT** (re-verifiziert) | GDScript, Godot 4.7 | freie Referenz: `time_trial/` AI-Fahrer (Racing-Line), Runden-Timer, Bestzeit. Nur die Idee für KI-Gegner |
| `ntirushwajeanmarc/astra-racer` | **MIT** (re-verifiziert) | GDScript, Godot 4.7 | freie Referenz: **ecken-bewusste KI-Gegner** (bremsen vor Kurven), geordnete Checkpoints, Rundenzählung. Code MIT, Assets eigene Terms — nur Idee |
| `gamespice-platform/vehicle` | **MIT** (re-verifiziert) | GDScript | freie Referenz: Vehicle-Spawner für die Hangar-Garage (Heli/Flugzeug einlagern/herausholen) |
| `EAGLEYECORP/the-game-of-life` | **MIT** (re-verifiziert) | GDScript | freie Referenz: Nebenjob-Muster (fahren → Aktion → Belohnung) für den Feuerwehr-Job |
| `makkaX2/DroneFlames-PC-Port` | **NONE** | GDScript, 36★ | **ausgeschlossen** — keine Lizenzdatei |
| `CasualGarageCoder/godot-flame` | **NONE** | GDScript, 7★ | **ausgeschlossen** — keine Lizenzdatei |
| `zikaura/jet-flame-vfx-demo` | **NONE** | GDScript, 10★ | **ausgeschlossen** — keine Lizenzdatei |

**Fazit:** Die Rennen-/Garage-/Nebenjob-Referenzen sind MIT (re-verifiziert).
Die drei GitHub-Feuer-Repos haben **keine Lizenz** → ausgeschlossen. Das Feuer
wird deshalb **100 % eigenes prozedurale Mesh** (emissive Flammen-Kegel mit
Flackern, keine Texturen, keine GPU-Partikel, kein Fremd-Shader). Die *Idee*
„prozedurales Feuer ohne Textur" ist aus den godotshaders.com-Shadern
(arlez80 fire2d, MIT im Shader-Header; CaptainLaptop Torch, CC0/MIT) belegt —
das sind 2D-`canvas_item`-Shader, übernommen wird nur das Konzept, nicht der
Code. **PYROLUX Lite** (Godot Asset Store) ist „free to use, aber Do-not-
redistribute" → als Code-Quelle ausgeschlossen. Kein C#, keine GDExtension.

### GTA-Soll Feuerwehr (GTA San Andreas — IGN/WikiGTA/GTA Wiki/GTABase)
* Im **Feuerwehrwagen** starten → brennende Fahrzeuge werden blau markiert.
* **Wasserkanone per Attack-Button** auf das Feuer richten → löschen.
* **Zeitlimit**, pro gelöschtem Feuer Zeitbonus. 12 Stufen, mehrere Feuer ab
  Stufe ~5. **Belohnung = 50 × (Stufe+1)²** (L1=$200, L2=$450, L3=$800 …).
* Fehlschlag: Zeit abgelaufen, Wagen verlassen, Opfer überfahren. Stufe 12 =
  Feuer-Immunität. (Wir übernehmen: Wasserkanone, Zeitlimit, Zeitbonus,
  quadratische Belohnung, Fehlschlag bei Timeout/Aussteigen.)

---

## B. Feuerwehr — Muster & Soll

**Eigene, stabile Umsetzung (iGPU, keine Partikel):**
* `FireLib` (reine Statik) = **eine Wahrheit**: Belohnung 50×(L+1)², Zeitlimit
  pro Stufe, Anzahl Feuer pro Stufe, Wasser-Reichweite, Lösch-Rate.
* `SandboxFire` (Node3D): prozedurale emissive Flammen-Kegel, flackern per
  `_process` (Sinus), schrumpfen mit der „Gesundheit". `take_water()` senkt
  Gesundheit; bei 0 = aus. Keine Licht-Quelle (iGPU), nur Emission.
* `FireService`: KiezFon „Feuerwehr-Leitstelle" → Feuerwehrwagen (rot +
  Leiter-Box) spawnt + Fahrer steigt ein. Feuer an Straßenpositionen.
  **LMB halten** = Wasserkanone → nächstes Feuer in Reichweite wird gelöscht
  (Wasserstrahl = eine dünne blaue Box). Alle aus → Stufe hoch, Belohnung.
* Fehlschlag bei Timeout/Aussteigen. Statistik persistiert.

---

## C. KI-Rennen & Rundenzählung — Soll

**GTA5-Soll (Street Races):** Gegner, Rundenzählung, Platzierung, Belohnung
für den Sieg. **Muster (MIT `simworks`/`astra-racer`):** KI folgt der
Racing-Line, geordnete Checkpoints, Runden.

**Berlin-Umsetzung (Erweiterung von P18):**
* `RaceLib`: **LAPS = 2**, **AI_COUNT = 2**, KI-Tempo, Medaillen-Zeiten für
  2 Runden, Sieg-Bonus. `point_at_distance()` für die KI-Position auf der
  Kurs-Polyline.
* `RaceSystem`: Rundenzählung (nach 8 Toren → Runde hoch, nach 2 → Ziel).
  **KI-Gegner** als Transform-animierte Wagen (wie Bus/Taxi, kein Physik-
  Body) folgen dem Kurs. Platzierung nach Fortschritt, Sieg-Bonus für Platz 1.
* Tore bleiben geordnet; KI ist rein visuell + Fortschritts-Rechnung.

---

## D. Hangar-Garage & Tuning-Rabatt — Soll

**GTA5-Soll:** Garagen für Luftfahrzeuge; Werkstatt-Besitz als Vorteil.

**Berlin-Umsetzung (Erweiterung von P18 + P11/P15):**
* `GarageLib`/`GarageSystem`: Snapshot-Typen **heli/plane** dazu (ID +
  Zustand). `SandboxPlane` ist nur in Gruppe `plane` → Garage durchsucht
  jetzt `vehicle` **und** `plane`. Herausholen spawnt Heli/Flugzeug.
* `VehicleTuning`: **Werkstatt-Besitz** (`PropertySystem`, Kind WERKSTATT)
  gibt **25 % Rabatt** auf Motor/Panzerung/Lack. `discount_factor()` prüft
  Besitz, Preise werden rabattiert angezeigt und abgebucht.

---

## E. Umsetzungsplan

| Datei | Aufgabe |
|---|---|
| `scripts/world/fire_lib.gd` | **Eine** Feuerwehr-Rechnung: 50×(L+1)², Zeitlimit, Feuer-Anzahl, Wasser-Reichweite/Lösch-Rate |
| `scripts/world/sandbox_fire.gd` | Prozedurale Flammen (emissive Kegel, Flackern, schrumpfen), `take_water`/`is_out` |
| `scripts/world/fire_service.gd` | Feuerwehrwagen + Feuer löschen (LMB-Wasserkanone), Stufen, Timer, Fehlschlag, Persistenz |
| `scripts/world/race_lib.gd` (Erweiterung) | + LAPS/AI_COUNT/KI-Tempo/Medaillen für 2 Runden/Sieg-Bonus/`point_at_distance` |
| `scripts/world/race_system.gd` (Erweiterung) | + Rundenzählung, KI-Gegner (Transform-animiert), Platzierung + Sieg-Bonus |
| `scripts/world/garage_lib.gd` / `garage_system.gd` (Erweiterung) | + Heli/Flugzeug-Snapshot, `plane`-Gruppe durchsuchen, spawn |
| `scripts/ui/vehicle_tuning.gd` (Erweiterung) | + Werkstatt-Rabatt (25 %) auf Motor/Panzerung/Lack |
| `scripts/core/story_system.gd`, `world.gd`, `game.gd` | Feuerwehr-Kontakt + Service, FireService in Welt, Save-Block |

Verzahnungen: Feuerwehr → `SandboxVehicle` (P8) + `NpcPool`-freie Feuer +
`Game.add_money`; KI-Rennen → bestehende `RaceSystem` (P18); Hangar-Garage →
`SandboxHeli`/`SandboxPlane` (P15/P17); Tuning-Rabatt → `PropertySystem` (P15).

---

## F. Umsetzung und Verifikation

### Implementierung (fertig)

| Datei | Inhalt |
|---|---|
| `scripts/world/fire_lib.gd` | **Eine** Feuerwehr-Rechnung: `reward_for_level` = 50×(L+1)², `fires_for_level` = min(2+L, 7), `time_for_level` = 60+18·L, `WATER_RANGE` 20 m, `EXTINGUISH_RATE` 1,4/s, `FIRE_HEALTH` 2,0, `TIME_BONUS` 12 s, `fire_pos` auf Straßenzeile (coord % 4 == 0) |
| `scripts/world/sandbox_fire.gd` | Prozedurale Flammen: 3 emissive Kegel + Glut-Box, Sinus-Flackern in `_process`, schrumpfen mit Gesundheit, `take_water`/`is_out`. **Keine GPU-Partikel, keine Licht-Quellen, kein Fremd-Shader** |
| `scripts/world/fire_service.gd` | KiezFon „Feuerwehr-Leitstelle" → roter `SandboxVehicle` (Leiter-Box) + Einstieg, LMB halten = Wasserkanone (nächstes Feuer in 20 m, dünne blaue Strahl-Box), Stufen/Timer/Zeitbonus, Fehlschlag bei Timeout/Aussteigen, Persistenz (`extinguished`/`best_level`) |
| `scripts/world/race_lib.gd` | + `LAPS` 2, `AI_COUNT` 2, `AI_SPEED` 19 m/s, `WIN_BONUS` €500, Medaillen für 2 Runden (95/120/150 s), `MAX_TIME` 300 s, `total_distance`, `point_at_distance`/`dir_at_distance` (KI-Polyline) |
| `scripts/world/race_system.gd` | + Rundenzählung, 2 Transform-animierte KI-Wagen (kein Physik-Body), Platzierung über Fortschritt, Sieg-Bonus, `wins` persistiert. **Kein Renn-Start während Feuerwehr/Rettung** (`_service_busy`) |
| `scripts/world/garage_lib.gd` / `garage_system.gd` | + Snapshot-Typen `heli`/`plane` (ID-Feld `heli_id`/`plane_id`, Zustand via `get_save_data`), durchsucht zusätzlich Gruppe `plane`, spawnt `SandboxHeli`/`SandboxPlane` beim Herausholen |
| `scripts/ui/vehicle_tuning.gd` | + `owns_workshop`/`discount_factor` (0,75 bei WERKSTATT-Besitz), `engine_price`/`armor_price`/`paint_price` rabattiert, Menü zeigt „−25 %"-Hinweis |
| `scripts/core/story_system.gd`, `world.gd`, `game.gd` | KiezFon-Kontakt `fire` + Dispatch, `FireService` in der Welt, Save-Block `phase19` (`fire`-Statistik); Renn-Siege laufen über den bestehenden `phase18`-Race-Block |
| `tests/phase19_test.gd/.tscn` | 16 frame-getaktete Checks (Feuerwehr-Mathe/Unit/Start/Kanone/Stufen/Fail, Renn-Mathe/KI/Ziel, Hangar Heli/Flugzeug/Persistenz, Rabatt, Save-Roundtrip) |

### Tests

- **`phase19_test`: PASS beim ersten Lauf** (nach einem `%`-Formatierungsfix im
  Rabatt-Log), **16 Checks**, 0 Fehler / 0 Warnungen.
- **Voll-Regression P1–P19: 19/19 PASS**, 0 Fehler / 0 Warnungen (in 3 Batches).
  Der P18-Test wurde an die neuen Renn-Regeln angepasst (Medaillen 95/120/150 s,
  2 Runden statt 1) — Regeln ändern sich, der Test zieht mit (wie der
  P15-Timing-Fix in P17).
- **Welt-Smoke** (`world.tscn --quit-after 150`): EXIT=0, 0 Fehler.
- Klassen-Cache: **87 Einträge** (3 neue: `FireLib`, `SandboxFire`, `FireService`).

### Performance (Probe, geladene Geometrie)

| Kennzahl | Phase 18 | Phase 19 | Delta |
|---|---|---|---|
| Surfaces | 580 | **580** | +0 |
| Dreiecke | 34.102 | **34.102** | +0 |
| CollisionShapes | 350 | **350** | +0 |
| Statischer RAM | 76,5 MB | **76,8 MB** | +0,3 MB |
| Nodes | 1.924 | **1.926** | +2 |

Probe-Status: `Feuerwehr: aktiv=false, Feuer live=0`, `Renn-KI: Gegner live=0`,
`Rennen: aktiv=false, Tore live=0`, `Garage: 0/6`. **Phase 19 fügt keine
einzige immer geladene Surface hinzu** — Feuerwehrwagen, Flammen, Wasserstrahl
und KI-Gegner existieren nur bei Aktivität. Die +2 Nodes sind das
`FireService`-Logik/UI (HUD-Label + versteckter Wasserstrahl).

### Design-Stolpersteine (gelöst)

1. **Dienst-Konflikt am Rennstart:** Feuerwehrwagen/RTW spawnen in Spielernähe —
   steht der Spieler am AVUS-Startfeld, löste das parkende Dienstfahrzeug sonst
   ein Rennen aus. Fix: `RaceSystem._service_busy()` blockiert den Renn-Start,
   solange Feuerwehr/Rettung aktiv sind; `FireService.start()` verweigert den
   Einsatz während eines laufenden Rennens.
2. **LMB-Kollision mit der Waffe:** `throw` = LMB feuert auch die Schusswaffe.
   Beim Fahren ist der Spieler aber `PROCESS_MODE_DISABLED` (Waffen-System ist
   sein Kind) → LMB ist frei für die Wasserkanone. Kein Konflikt.
3. **Flugzeug-Gruppe:** `SandboxPlane` hängt nur in `plane`, nicht in `vehicle`.
   Die Garage durchsucht jetzt **beide** Gruppen, sonst wäre das Flugzeug nicht
   einlagerbar.
4. **Snapshot-ID-Felder:** Heli/Flugzeug nutzen `heli_id`/`plane_id` statt
   `vehicle_id`; der Snapshot wählt das Feld nach Typ. `apply_save_data` stellt
   nur Zustand (crashed/gear) wieder her, **nicht** die Position → das
   Herausholen behält die Spawn-Position vor dem Spieler.
5. **Stufen-Test darf nicht weiterlöschen:** Nach Stufe 1 spawnt `_level_complete`
   sofort die Feuer der nächsten Stufe — der Test bricht beim Erreichen von
   Stufe 2 ab, sonst klettert die Stufe ungewollt weiter.
6. **`%`-Formatierung:** Ein literales „−25 %" im Log-String braucht `%%`,
   sonst interpretiert GDScript `%:` als Formatzeichen (String formatting error).
7. **Test-Isolation gegen den Spielstand:** Die Welt lädt beim Start
   `Game.load_game()`; Tuning-Käufe (`_persist` → `save_game`) und Renn-Siege
   persistieren in `user://`. Ein zweiter Testlauf lud daher den Werkstatt-Besitz
   und `wins=1` des Vorlaufs → die Rabatt-/Sieg-Asserts schlugen fehl. Fix:
   `_setup` setzt die assertierten Zustände zurück (`race.load_save_data` mit
   wins=0, `fire.load_save_data` mit 0, `props.owned.erase(werkstatt)`). Der Test
   ist jetzt **deterministisch über mehrere Läufe** (zweimal hintereinander PASS).

### Lizenz-Fazit

Alle übernommenen Muster sind **MIT** (simworks, astra-racer, gamespice-vehicle,
the-game-of-life) — nur die Idee, kein Fremdcode/Assets. Die Feuer-Repos der
GitHub-Suche (`godot flame`) sind **ohne Lizenz** → ausgeschlossen; das
„prozedurales Feuer ohne Textur"-Konzept (arlez80 fire2d MIT / CaptainLaptop
Torch CC0, beide 2D) wurde nur als Anregung genutzt, die Flammen sind eigener
emissiver Mesh-Code. **PYROLUX Lite** / **GameIdea Fire VFX** sind
Do-not-redistribute → als Code-Quelle ausgeschlossen. Die Feuerwehr-Regeln
stammen aus GTA-Wiki/StrategyWiki/IGN (kein Code). Kein C#, keine GDExtension,
keine Fremdassets.
