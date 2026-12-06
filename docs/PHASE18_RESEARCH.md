# Phase 18 — „Rennen, Garagen & Rettungsdienst": Street-Races, Fahrzeug-Garage, Paramedic

Recherche freier Komponenten (Lizenzen über die **GitHub-API** geprüft, nicht
über Wiki-/Asset-Library-Angaben), GTA-Soll und Umsetzungsplan. Wie in allen
Phasen: **nur Architektur-Muster übernehmen, kein Fremdcode, keine Fremdassets,
100 % eigenes GDScript**, `gl_compatibility`, 1280×720, 60 FPS, keine echte
GI/SSR/SDFGI, keine Compute-Shader.

---

## A. Lizenzprüfung (GitHub-API `/repos/{owner}/{repo}/license`)

| Repo | API-Lizenz | Sprache / ★ | Verdikt |
|---|---|---|---|
| `dreed47/simworks` | **MIT** | GDScript, Godot 4.7 | freie Referenz: `time_trial/` (Runden-Timer, Bestzeit-Datei, Geist-Auto), geordnete Checkpoints gegen Abkürzungen |
| `ntirushwajeanmarc/astra-racer` | **MIT** (Code; Assets eigene Terms) | GDScript, Godot 4.7 | freie Referenz: **geordnete Checkpoint-Ebenen** (nur nächstes Tor zählt), Start-Sprung-Strafe, Streckenlimit. Nur Code-Idee, keine Assets/Geodaten |
| `rakshithkalmadi/lapmates-3d` | **MIT** | GDScript, Godot 4.7.2 | freie Referenz: Tore der Reihe nach zählen eine Runde, Belohnung pro Runde, alles prozedural |
| `akuhir/Games` | **NONE** (keine Lizenzdatei) | GDScript | **ausgeschlossen** — nur Lehrbuchmuster (LapManager akzeptiert Checkpoints nur in Ordnung) |
| `KamCioGIT/bGarage` | **NOASSERTION** → Datei gelesen | Lua (FiveM) | **ausgeschlossen** — die LICENSE ist ein **modifiziertes MIT mit Non-Commercial-Klausel** („may not be sold … commercial profit"). Kein freies MIT. Nur das generische Zustands-Konzept (parked/outside/impound) als Idee gelesen |
| `bd53/fivem-parking` | **NONE** (Unterordner-LICENSE leer) | TypeScript (FiveM) | **ausgeschlossen** — keine klare Lizenz. Nur die Idee „Fahrzeug speichern → Status stored → herausholen" |
| `EAGLEYECORP/the-game-of-life` | **MIT** (re-verifiziert) | GDScript | freie Referenz: Taxi-Nebenjob (Fahrgast abholen → Ziel → Fahrpreis) = das Paramedic-Abhol/Liefer-Muster |
| `gamespice-platform/vehicle` | **MIT** (re-verifiziert) | GDScript | freie Referenz: Vehicle-Spawner, Sitze als Daten, sicherer Ausstieg |

**Fazit:** Die drei Renn-Repos sind MIT (GDScript, Godot 4.7) — übernommen wird
nur die *Idee* (geordnete Checkpoints, Runden-Timer, Bestzeit, Start-Sprung-
Strafe). Zwei Garage-Repos sind **nicht frei** (Non-Commercial bzw. keine
Lizenz) und werden ausgeschlossen; die Garage nutzt stattdessen das MIT-
Vehicle-Spawner-Muster aus `gamespice-platform/vehicle` + eigene Persistenz.
Der Rettungsdienst nutzt das MIT-Taxi-Muster aus `the-game-of-life`. Kein C#,
keine GDExtension, keine Fremdassets.

### Lizenz-Falle (wie schon P15/P16)
Die GitHub-API meldet für `bGarage` nur `NOASSERTION` („Other"). Erst das
Lesen der echten LICENSE-Datei zeigt die **Non-Commercial-Klausel** — ein
README, das „MIT" sagt, ist kein Lizenznachweis. Deshalb: bei `NOASSERTION`
immer die Datei lesen. `fivem-parking` hat die LICENSE im Unterordner, die
leer ist → keine verwertbare Lizenz.

---

## B. Street-Races — Muster & Soll

**GTA5-Soll (Street Races):** Rennen auf öffentlichen Straßen, Checkpoints
der Reihe nach durchfahren, Zeitmessung, Medaillen/Platzierung, Belohnung.
Start durch **Einfahrt in die Startmarkierung** (im Fahrzeug), Countdown,
Losfahren. Abkürzen zählt nicht (geordnete Checkpoints).

**Muster (MIT `simworks`/`astra-racer`/`lapmates-3d`):**
* **Geordnete Checkpoints:** nur das nächste erwartete Tor zählt → kein
  Abkürzen, kein Rückwärtsfahren. (astra-racer: „ordered checkpoint planes".)
* **Runden-/Strecken-Timer** + **Bestzeit** persistiert (simworks: best-lap
  file). Medaille nach Zeit (Gold/Silber/Bronze).
* **Start-Sprung-Strafe:** Bewegung vor „GO" kostet Zeit (astra-racer: +5 s).
* Alles prozedural, keine Fremdassets (lapmates-3d).

**Berlin-Umsetzung (AVUS — die historische Rennstrecke im Grunewald):**
* `RaceLib` (reine Statik) = **eine Wahrheit** fürCheckpoint-Kurs,
  Medaillen-Zeitgrenzen, Belohnung, Start-Sprung-Strafe.
* `RaceSystem`: Start durch Einfahrt ins Startfeld (im Auto/Bike),
  Countdown 3-2-1, Timer, geordnete Tor-Erkennung (Distanz-Check),
  Ziel → Medaille + Belohnung, Bestzeit persistiert.
* `RaceSign`: Schild am Start (Visual + Hinweis). Tore = prozedurale
  Torus-Meshes, nur während des Rennens geladen.
* Verfolgt die **Fahrzeugposition** (Spieler ist beim Fahren deaktiviert).
  Aussteigen während des Rennens = Abbruch.

---

## C. Fahrzeug-Garage — Soll

**GTA5-Soll (Garagen):** persönliche Fahrzeuge in einer Garage speichern
und später herausholen; Zustand (upgrades/Lack) bleibt erhalten.

**Muster (MIT `gamespice-platform/vehicle`):** Vehicle-Spawner + „Sitze als
Daten". Die FiveM-Garagen (bGarage/fivem-parking) sind **nicht frei** — nur
die generische Idee „snapshot → stored → retrieve" wurde unabhängig
implementiert.

**Berlin-Umsetzung (Kiez-Garage):**
* `GarageLib` (reine Statik) = **eine Wahrheit** für Slot-Limit,
  Fahrzeug-Snapshot (Typ + ID + Upgrades + Lack), Spawn-Position.
* `GarageSystem`: `store(vehicle)` (Snapshot + despawn), `retrieve(index)`
  (spawn aus Snapshot, entfernt aus Roster). Max. 6 Slots.
* Zugang über **KiezFon-Kontakt „Kiez-Garage"** (service: garage) → Menü
  (einlagern / herausholen). Kompaktes Panel wie KiezPhone.
* Unterstützt Auto (`SandboxVehicle`) und Motorrad (`SandboxBike`).
  Roster persistiert im Spielstand.

---

## D. Rettungsdienst (Paramedic) — Soll

**GTA-Soll (Paramedic, GTA III/VC/SA — Wiki/StrategyWiki/GamerGuides):**
* Im Krankenwagen starten → Patient wird auf dem Radar markiert (blau).
* Hinfahren, **Patient abholen**, ins **Krankenhaus** liefern, alles innerhalb
  eines **Zeitlimits**. Jede Stufe = mehr Patienten / engeres Limit.
* **Belohnung skaliert quadratisch** mit der Stufe (VC: 50 × Level²,
  III: 100 × Level²). Abholen gibt Zeitbonus.
* **Fehlschlag:** Zeit abgelaufen, Krankenwagen verlassen/zerstört, Patient
  tot. Dann zurück auf Stufe 1.
* „patients rescued"-Statistik, beste Stufe persistiert.

**Berlin-Umsetzung (BVG/Feuerwehr-Rettungsdienst):**
* `MedicLib` (reine Statik) = **eine Wahrheit** für Stufen-Belohnung
  (50 × Level²), Zeitlimit pro Stufe, Zeitbonus beim Abholen.
* `MedicService`: Start über **KiezFon-Kontakt „Rettungsleitstelle"**
  (service: medic) → Krankenwagen spawnt + Fahrer steigt ein, Patient-NPC
  (aus `NpcPool`) an Straßenposition, Timer. Abholen (Nähe) → Krankenhaus
  (Charité/Neukölln) liefern (Nähe) → Belohnung, nächste Stufe.
* Zustände IDLE → TO_PATIENT → TO_HOSPITAL. Fehlschlag bei Timeout/Aussteigen.
* Beste Stufe + gerettete Patienten persistiert.
* Muster: `the-game-of-life` (MIT, Taxi abholen→liefern) + `TaxiService` (P16).

---

## E. Umsetzungsplan

| Datei | Aufgabe |
|---|---|
| `scripts/world/race_lib.gd` | **Eine** Renn-Rechnung: Checkpoint-Kurs, Medaillen-Zeitgrenzen, Belohnung, Start-Sprung-Strafe |
| `scripts/world/race_system.gd` | Street-Race: Einfahrt-Start, Countdown, Timer, geordnete Tore, Ziel/Bestzeit, Abort |
| `scripts/world/race_sign.gd` | Schild am AVUS-Start (Visual + Hinweis) |
| `scripts/world/garage_lib.gd` | **Eine** Garage-Rechnung: Slot-Limit, Fahrzeug-Snapshot, Spawn-Position |
| `scripts/world/garage_system.gd` | Einlagern/Herausholen (Auto/Bike), Menü, Roster-Persistenz |
| `scripts/world/medic_lib.gd` | **Eine** Rettungsdienst-Rechnung: Stufen-Belohnung (50×L²), Zeitlimit, Zeitbonus |
| `scripts/world/medic_service.gd` | Krankenwagen + Patient abholen → Krankenhaus liefern, Stufen, Timer, Fehlschlag, Persistenz |

Verzahnungen: Rennen → `SandboxVehicle`/`SandboxBike` (P8/P16) + `Game.add_money`;
Garage → `SandboxVehicle`/`SandboxBike` + `Game.vehicle_upgrades` (P11) +
KiezFon/`StorySystem` (P11); Rettungsdienst → `NpcPool` (P5) + `BerlinPOI`
(Krankenhäuser, P9) + KiezFon + `Game.add_money`.

---

## F. Umsetzung und Verifikation

### Gebaut (100 % eigenes GDScript, keine Fremdassets)

| Datei | Inhalt |
|---|---|
| `scripts/world/race_lib.gd` | `RaceLib` (reine Statik): AVUS-Kurs (8 Checkpoints auf den Straßenlinien x=0/256, z=0/256, 1024 m), `medal_for_time` (Gold ≤50 s / Silber ≤65 s / Bronze ≤85 s → €1000/600/300), `jump_start_penalty` (>2,5 m vor GO → +5 s), `course_length` |
| `scripts/world/race_system.gd` | `RaceSystem`: Einfahrt-Start (fahrzeug in Startfeld), Countdown 3 s, geordnete Tor-Erkennung (1 Distanz-Check/Tick), Start-Sprung-Strafe, Bestzeit, Abort bei Aussteigen/Zeitlimit. Verfolgt die **Fahrzeugposition**. Tore (Torus) nur im Rennen |
| `scripts/world/race_sign.gd` | `RaceSign`: AVUS-Schild (1 Mesh + 1 Collider), Hinweis per E |
| `scripts/world/garage_lib.gd` | `GarageLib` (reine Statik): MAX_SLOTS 6, `snapshot` (Typ/ID/Upgrades), `spawn_position`, `slot_label` |
| `scripts/world/garage_system.gd` | `GarageSystem`: `store_current` (nächstes parkendes Auto/Bike, kein KI-Verkehr), `retrieve` (spawn mit Upgrades/Lack), Menü (KiezFon), Roster-Persistenz |
| `scripts/world/medic_lib.gd` | `MedicLib` (reine Statik): `reward_for_level` (50×L²), `time_for_level` (80+10·L), `patient_pos` (Straßenzeile), PICKUP_BONUS 20 s |
| `scripts/world/medic_service.gd` | `MedicService`: RTW spawnen + Fahrer einsteigen, Patient (NpcPool) abholen → Charité liefern, Stufen, Timer, Fehlschlag bei Timeout/Aussteigen/Patient-tot, Persistenz |
| `scripts/world/world.gd`, `scripts/core/story_system.gd`, `scripts/core/game.gd` | 3 Subsysteme in die Welt; KiezFon-Kontakte „Kiez-Garage"/„Rettungsleitstelle" + Service-Routing; Save-Block `phase18` (race/garage/medic) |

### Test-Ergebnis (`tests/phase18_test.tscn`)

**PASS — 12 Check-Meilensteine, 0 Fehler / 0 Warnungen**, beim ersten Lauf.
Echte Integrationspfade: Rennwagen per `on_interact` bestiegen, Einfahrt ins
Startfeld löst den Countdown aus (auto `_physics_process`), `force_go`,
dann alle 8 Tore per Teleport + echtem `_physics_process` durchfahren →
Ziel, Bestzeit, Tore freigegeben. Garage: Auto mit Motor 2 + rotem Lack
eingelagert (Snapshot), herausholen stellt Motor/Lack/ID wieder her, Slot
frei, Roster-Roundtrip. Rettungsdienst: `start` spawnt RTW + steigt ein,
Patient per Teleport + Tick abgeholt (→ TO_HOSPITAL), zur Charité geliefert
(+€50 Stufe 1, Stufe 2, 50×L² korrekt), Timeout-Fehlschlag → IDLE + Stufe 1.
Persistenz: Bestzeit/Roster/Rettung im `phase18`-Block, KiezFon-Kontakte da.

### Voll-Regression P1–P18

**18/18 PASS, 0 Fehler / 0 Warnungen** (in zwei Batches 8+10 gefahren, um
das 400-s-Tool-Timeout zu vermeiden). Kein Bestandstest gebrochen.

### Performance (`perf_probe`, 280 aktive Chunks, Spieler fern vom Kurs)

| Kennzahl | Phase 17 | Phase 18 | Delta |
|---|---|---|---|
| Surfaces | 579 | **580** | +1 |
| Dreiecke | 34.078 | **34.102** | +24 |
| CollisionShapes | 349 | **350** | +1 |
| Statischer RAM | 76,0 MB | **76,5 MB** | +0,5 MB |
| Nodes | 1.903 | **1.924** | +21 |

Delta = ausschließlich **AVUS-Schild** (1 Mesh + 1 Collider) an immer
geladener Geometrie; die +21 Nodes sind Logik/UI (3 Subsysteme + HUD-Labels
+ Menü-Panel). Tore/RTW/Patient nur bei Aktivität: `Tore live=0`,
`Rettungsdienst: aktiv=false`, `Garage: 0/6` im Probe-Lauf.

### Design-Stolpersteine (bewusst gelöst) & Lizenz-Funde

1. **Rennen verfolgt die Fahrzeugposition, nicht den Spieler.** Beim Fahren
   ist der Spieler `PROCESS_MODE_DISABLED` und seine Position bleibt am
   Einstiegspunkt — `_driven_vehicle()` sucht das gefahrene Auto/Bike in der
   Gruppe `vehicle`. Deshalb startet das Rennen per **Einfahrt ins Startfeld**
   (nicht per E zu Fuß, das im Fahrzeug unmöglich wäre).
2. **Garage filtert KI-Verkehr und besetzte Wagen.** `store_current` nimmt
   nur `SandboxVehicle` mit `drive_mode == PLAYER` (oder Bikes) und
   `is_driven() == false` — sonst würde man ein Traffic-Auto oder den Wagen,
   in dem man sitzt, einlagern.
3. **`NpcAI.is_dead()` ist von `NpcDummy` geerbt** (NpcAI extends NpcDummy).
   Der Patient-Tot-Check funktioniert ohne eigene Definition.
4. **Lizenz-Falle bGarage:** GitHub-API meldet `NOASSERTION`; die echte
   LICENSE-Datei ist ein **modifiziertes MIT mit Non-Commercial-Klausel**
   („may not be sold … commercial profit") → **ausgeschlossen**. Ein
   README, das „MIT" sagt, ist kein Lizenznachweis (wie schon P15/P16).
5. **Lizenz-Falle fivem-parking:** LICENSE im Unterordner ist leer → keine
   verwertbare Lizenz, ausgeschlossen. Garage nutzt stattdessen das
   MIT-Spawner-Muster aus `gamespice-platform/vehicle`.
6. **Klassen-Cache:** 7 neue `class_name` (RaceLib/RaceSystem/RaceSign/
   GarageLib/GarageSystem/MedicLib/MedicService) → Cache mit allen **6
   Pflichtfeldern** neu erzeugt (84 Einträge).

### Lizenz-Fazit

Rennen: `simworks`/`astra-racer`/`lapmates-3d` (MIT, GDScript) — nur die Idee
(geordnete Checkpoints, Timer, Bestzeit, Start-Sprung-Strafe). Garage:
`gamespice-platform/vehicle` (MIT, Spawner); bGarage/fivem-parking **nicht
frei** (Non-Commercial / keine Lizenz). Rettung: `the-game-of-life` (MIT,
Taxi abholen→liefern). Kein C#, keine GDExtension, keine Fremdassets.
