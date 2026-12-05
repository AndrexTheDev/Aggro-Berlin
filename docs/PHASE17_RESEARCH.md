# Phase 17 — „Hubschrauber & Luftmissionen": Heli, Flugschule, neue Events

Recherche freier Komponenten (Lizenzen über die **GitHub-API** geprüft, nicht
über Wiki-/Asset-Library-Angaben), GTA-Soll und Umsetzungsplan. Wie in allen
Phasen: **nur Architektur-Muster übernehmen, kein Fremdcode, keine Fremdassets,
100 % eigenes GDScript**, `gl_compatibility`, 1280×720, 60 FPS, keine echte
GI/SSR/SDFGI, keine Compute-Shader.

---

## A. Lizenzprüfung (GitHub-API `/repos/{owner}/{repo}/license`)

| Repo | API-Lizenz | Sprache / ★ | Verdikt |
|---|---|---|---|
| `ghedwards/rotorlift` | **MIT** | HTML/GDScript, 0★ | freie Referenz: Hubschrauber-Rettungsspiel (Godot 4.7.2), Momentum-Flug, Wind, Missions-Struktur |
| `wmigor/godot-aircraft-plugin` | **MIT** | GDScript, 30★ | freie Referenz: `VehicleRotor3D` (Rotor-Auftrieb, zyklisch/kollektiv, Anti-Torque). **Aber Forward+-Renderer + Plugin/VehicleBody3D-Struktur** → nur Konzept, kein Code |
| `dreed47/simworks` | **MIT** | GDScript, 0★ | freie Referenz: Flug-Ringe (`sky_path.gd`), Flug-Hilfen (`flight_aids.gd`), Checkpoint-Flug |
| `mmiller84/SimpleRotors` | **MIT** | **Unity/C#** | **ausgeschlossen** — nur Lehrbuchmuster (Rotor-Blatt-Auftrieb, Swashplate, Gyro-Präzession) |
| `brihernandez/simplewings` | **MIT** | **Unity/C#** | **ausgeschlossen** — wie SimpleRotors Unity/C#, nur die aerodynamische Idee übernommen |

**Fazit:** Alle geprüften Repos sind MIT, aber zwei sind Unity/C# (ausgeschlossen)
und eines ist ein Forward+-Plugin (nur Konzept). Übernommen wird nur die *Idee*:
Rotor-Auftrieb entlang der Hochachse, zyklische Neigung für Horizontalflug,
Heckrotor für Gieren, Ringe zum Durchfliegen, Präzisionslandung mit Medaillen.
Kein C#, keine GDExtension, keine Fremdassets.

### Physik-Lehre aus dem Godot-Forum (Hubschrauber-Auftrieb)
Ein häufiger Fehler: Auftrieb **am Rotor-Punkt** (versetzt zum Schwerpunkt)
angreifen → der Heli rollt unkontrolliert. **Fix: `apply_central_force`** —
Auftrieb zentral angreifen, Neigung nur über explizite Drehmomente. Genau das
übernimmt diese Phase (wie schon beim Flugzeug: Kräfte zentral, Steuerung über
Momente, explizite Trägheitsmomente gegen Solver-Instabilität).

---

## B. Hubschrauber — Muster & Soll

**Physik-Muster (MIT `godot-aircraft-plugin`/`rotorlift`, Forum):**
* **Kollektiv** (Gas) steuert die Auftriebsstärke des Hauptrotors. Auftrieb
  wirkt entlang der Körper-Hochachse. **Schweben** wenn Auftrieb = Gewicht.
* **Zyklisch** (W/S/A/D) neigt den Heli (Nicken/Rollen) → der Auftriebsvektor
  kippt, liefert Horizontal-Schub. Vorwärts = Nase runter.
* **Heckrotor** (Q/X) giert (Anti-Torque + Richtungssteuerung).
* Auftrieb **zentral** angreifen (`apply_central_force`), Neigung über Momente,
  explizite Trägheitsmomente + Dämpfung → stabil, kein unkontrolliertes Rollen.

**Eigene, stabile Umsetzung (iGPU):**
* `RigidBody3D`, Kräfte in `_integrate_forces` (wie das Flugzeug aus P15).
* `HeliLib` (reine Statik) = **eine Wahrheit** für Auftrieb/Schweben/Widerstand/
  Landung — Physik **und** HUD/Test.
* Selbst-Nivellierung: ohne zyklischen Input richtet sich der Heli waagerecht
  auf (Stabilitätshilfe), damit er schwebbar bleibt.
* Drehende Rotor-Meshes (Haupt- + Heckrotor, prozedural, kein Asset).
* Ein-/Ausstieg, Absprung in der Luft (wie Flugzeug), Landung/Bruchlandung.
* Tempo-Deckel + Boden-Ray für Landung (eine Abfrage, wie beim Flugzeug).

**GTA-Soll:** Hubschrauber hebt senkrecht ab, schwebt, neigt sich für
Horizontalflug, Heckrotor giert, weiche Landung auf Kufen, harter Aufschlag = Crash.

---

## C. Flugschule & Sprungmissionen — Soll

**GTA San Andreas Flight School (WikiGTA/gtaall):**
* **Ringe/Checkpoints** zum Durchfliegen (gold/blau/grün bewertet), Kurs abfliegen.
* **„Parachute onto Target":** aus großer Höhe abspringen, Schirm öffnen,
  auf markiertes Ziel landen. **Medaillen** (Bronze/Silber/Gold) nach Position/Zeit.
* Bewertung: Position Score (Distanz zum Zielzentrum), Overall Score.

**Berlin-Umsetzung (Flugschule am Tempelhofer Feld):**
* `FlightSchoolLib` (reine Statik) = **eine Wahrheit** für Ring-Kurs, Sprung-
  Bewertung (Distanz → Medaille/Belohnung).
* **Rundflug:** N Ringe (Torus-Meshes) in der Luft über dem Flugplatz; der
  Spieler durchfliegt sie der Reihe nach (Flugzeug **oder** Heli). Erkennung:
  Luftfahrzeug innerhalb des Ring-Radius → nächster Ring. Alle = Belohnung.
* **Präzisionssprung:** Spieler wird über dem Ziel in den Freifall versetzt,
  öffnet den Schirm (P15), landet auf der Zielmatte. Distanz zum Zentrum →
  Gold/Silber/Bronze + Belohnung.
* Erledigte Challenges persistiert. Schild am Flugplatz (`E`) startet sie.

---

## D. Neue Zufalls-Events — Soll

**GTA5 Random Events (GTABase):** **Bike Thief** (gestohlenes Motorrad
zurückholen → Belohnung/Stat), **Armored/Security Van** (Geldtransporter
ausrauben → viel Geld + Polizei). Blauer Blip = Hilfe, roter = Feind.

**Berlin-Umsetzung (Erweiterung von `RandomEventLib`/`RandomEventSystem`):**
* **Bike-Diebstahl** (blau): Ein Dieb hat ein Bike geklaut. `E` = stellen &
  zurückgeben → €200, kein Wanted.
* **Geldtransporter** (rot): Gepanzerter Transporter. `E` = ausrauben →
  €1500 + Wanted 2.
* Gleiches Muster wie P16: Annäherungs-Trigger, Einweg pro Typ, Persistenz.

---

## E. Umsetzungsplan

| Datei | Aufgabe |
|---|---|
| `scripts/vehicle/heli_lib.gd` | **Eine** Heli-Rechnung: Auftrieb/Schweben/Widerstand/Landung (Physik + HUD/Test) |
| `scripts/vehicle/sandbox_heli.gd` | Hubschrauber: Kollektiv/Zyklisch/Heckrotor, Selbst-Nivellierung, Rotor-Meshes, Ein-/Ausstieg, Absprung, Landung/Crash |
| `scripts/world/airfield.gd` (Erweiterung) | Helipad + Hubschrauber-Streaming am Tempelhofer Feld |
| `scripts/world/flight_school_lib.gd` | **Eine** Flugschul-Rechnung: Ring-Kurs, Sprung-Bewertung (Distanz → Medaille) |
| `scripts/world/flight_school.gd` | Rundflug (Ringe durchfliegen) + Präzisionssprung, Schild, Persistenz |
| `scripts/world/random_event_lib.gd` (Erweiterung) | + Bike-Diebstahl, Geldtransporter |
| `scripts/world/random_event_system.gd` (Erweiterung) | + Spawn/Trigger/Resolve der beiden neuen Events |

Verzahnungen: Heli-Absprung → `parachute` (P15); Flugschule → `Airfield`/`BerlinPOI`
(P9/P15) + `parachute`; Ringe → Flugzeug/Heli; neue Events → `NpcPool` (P5) +
`Game.add_crime` (P6); Belohnungen → `Game.add_money` (P11).

---

## F. Umsetzung und Verifikation

### Gebaut (100 % eigenes GDScript, keine Fremdassets)

| Datei | Inhalt |
|---|---|
| `scripts/vehicle/heli_lib.gd` | `HeliLib` (reine Statik): `lift_force`, `hover_collective` (= 1/1,9 ≈ 0,526), `drag_force`, `pitch_of`/`roll_of`, `landing_is_safe`/`landing_damage`, `speed_kmh`. MASSE 1200 kg, LIFT_FACTOR 1,9 → MAX_LIFT = m·g·1,9 |
| `scripts/vehicle/sandbox_heli.gd` | `SandboxHeli` (RigidBody3D): Kollektiv (Shift/Strg), Zyklisch (WASD), Heckrotor (Q/X), Selbst-Nivellierung, drehende Rotor-Meshes, 4 Kugel-Kufen, Ein-/Ausstieg, Absprung → Fallschirm, Landung/Crash, Save |
| `scripts/world/airfield.gd` (Erweiterung) | Helipad (1 Mesh + 1 Collider), Heli-Streaming (320 m, nicht despawnen wenn besetzt/fliegt), `blocks_runway()` hält jetzt auch das Pad frei, Heli-Save separat |
| `scripts/world/flight_school_lib.gd` | `FlightSchoolLib` (reine Statik): `ring_positions`, `jump_score` (Distanz → Gold ≤3 m / Silber ≤8 m / Bronze ≤20 m), `jump_distance` |
| `scripts/world/flight_school.gd` | `FlightSchool`: Rundflug (5 Torus-Ringe, Erkennung = 1 Distanz-Check/Tick), Präzisionssprung (nutzt P15-Schirm, Medaille beim `touchdown`), Persistenz |
| `scripts/world/flight_school_sign.gd` | `FlightSchoolSign`: E-interagierbares Schild (prozedural, 1 Mesh + 1 Collider) |
| `scripts/world/random_event_lib.gd` / `random_event_system.gd` (Erweiterung) | + `BIKE_THEFT` (blau, €200, kein Wanted) und `MONEY_TRUCK` (rot, €1500 + Wanted 2), Spawn/Trigger/Resolve |
| `scripts/world/world.gd`, `scripts/core/game.gd` | Flugschule in die Welt gehängt; Save-Key `flight_school` + `heli` im Luft-Block; Heli-HUD (Kollektiv statt Gas, Höhe über Grund) |

### Test-Ergebnis (`tests/phase17_test.tscn`)

**PASS — 13 Check-Meilensteine, 0 Fehler / 0 Warnungen.** Echte
Integrationspfade: Heli wird bestiegen (Spieler deaktiviert), Kollektiv
per `Input.action_press("sprint")` hochgefahren → Heli steigt, W neigt
ihn zyklisch (Nickwinkel −0,12 rad), E steigt aus. Rundflug: Heli wird
durch die 5 Ring-Positionen teleportiert und `_physics_process` prüft die
Erkennung → alle 5, +€800. Präzisionssprung: Spieler in 80 m Höhe, echter
`_on_jump_touchdown`-Handler bei 1 m Versatz → Gold +€600. Bike-Diebstahl
und Geldtransporter per echtem `InputEventKey` (E) ausgelöst → €200 ohne
Wanted bzw. €1500 + Wanted 2. Persistenz: Flugschule 2/2, neue Events
Einweg, Heli-Save-Roundtrip über `Game`, Helipad-Freihaltung geprüft.

### Voll-Regression P1–P17

**17/17 PASS, 0 Fehler / 0 Warnungen** (in zwei Batches gefahren, um das
400-s-Tool-Timeout zu vermeiden). Ein transienter P15-Fehler im ersten
Batch-Lauf wurde untersucht und gehärtet (siehe unten).

### Performance (`perf_probe`, 280 aktive Chunks, Spieler fern vom Flugplatz)

| Kennzahl | Phase 16 | Phase 17 | Delta |
|---|---|---|---|
| Surfaces | 577 | **579** | +2 |
| Dreiecke | 34.006 | **34.078** | +72 |
| CollisionShapes | 347 | **349** | +2 |
| Statischer RAM | 75,6 MB | **76,0 MB** | +0,4 MB |
| Nodes | 1.894 | **1.903** | +9 |

Der Delta ist ausschließlich **Helipad (1 Mesh + 1 Collider) +
Flugschul-Schild (1 Mesh + 1 Collider)** — die einzigen immer geladenen
P17-Objekte. Heli und Ringe sind gestreamt: `Heli aktiv: false`,
`Ringe live=0` im Probe-Lauf. Die Heli-Physik ist eine Kraft-/Moment-
Rechnung in `_integrate_forces` ohne Extra-Nodes.

### Gefundene & behobene Bugs / Stolpersteine

1. **Heli-Auftrieb am Rotor-Punkt = unkontrolliertes Rollen** (die
   klassische Falle aus dem Godot-Forum). Fix: Auftrieb/Drag **zentral**
   (`apply_central_force`), Neigung/Gieren nur über explizite Drehmomente
   + Trägheitsmomente + Dämpfung. Selbst-Nivellierung ohne zyklischen
   Input hält den Schwebeflug stabil.
2. **P15-Regression transient rot im Batch:** Unter Last laufen mehr
   Physik-Schritte pro `_process`-Frame → das Flugzeug flog im Frame-
   Abstand zwischen Abheben-Check (901) und Absprung-Test (902) in Häuser
   hinter dem Bahnende und crashte (`_crash()` setzt `_driver=null`),
   wodurch der Absprung nicht mehr in den Freifall ging. **Kein P17-Bug**
   (Heli/Pad liegen bei z=52/43, nicht in der Flugbahn bei z≈0). Fix:
   P15-Test stoppt nach dem Abheben-Check die Vorwärtsfahrt
   (`linear_velocity = Vector3.ZERO`), damit der Vogel nicht in Häuser
   fliegt; der Absprung-Test teleportiert ihn danach frisch auf 80 m.
   Danach 17/17 grün, auch im Batch.
3. **`MatLib.get_mat` ist nicht statisch** — MatLib ist ein Autoload
   (`*res://scripts/core/mat_lib.gd`), der Aufruf `MatLib.get_mat(...)`
   löst über die Singleton-Instanz auf. Korrekt so verwendet.
4. **Klassen-Cache:** 5 neue `class_name` (HeliLib, SandboxHeli,
   FlightSchoolLib, FlightSchool, FlightSchoolSign) → Cache mit allen
   **6 Pflichtfeldern** neu erzeugt (77 Einträge). Ohne `is_abstract`/
   `is_tool` überspringt `ScriptServer::init_languages()` die Einträge still.
5. **Helipad-Freihaltung:** `blocks_runway()` deckte nur die Startbahn ab.
   Erweitert um das Pad (Quadrat um HELI_OFFSET, Radius + 4 m). `GEN_VERSION`
   1→2 invalidiert nur den Platten-Cache, das Layout (`MAP_VERSION`) bleibt.

### Lizenz-Fazit

Alle fünf geprüften Repos sind **MIT** (GitHub-API), aber zwei sind
Unity/C# (ausgeschlossen) und eines ist ein Forward+-Plugin (nur Konzept).
Übernommen wurde nur die *Idee*: Rotor-Auftrieb entlang der Hochachse,
zyklische Neigung, Heckrotor-Gieren, Ringe zum Durchfliegen,
Präzisionslandung mit Medaillen. Kein C#, keine GDExtension, keine
Fremdassets, keine Font-/Theme-Assets.
