# Phase 16 — „Straße & Zufall": Motorräder, Bus/Taxi, Zufalls-Events, Crew

Recherche freier Komponenten (Lizenzen über die **GitHub-API** geprüft, nicht
über Wiki-/Asset-Library-Angaben), GTA5-Soll und Umsetzungsplan. Wie in allen
Phasen: **nur Architektur-Muster übernehmen, kein Fremdcode, keine Fremdassets,
100 % eigenes GDScript**, `gl_compatibility`, 1280×720, 60 FPS, keine echte
GI/SSR/SDFGI, keine Compute-Shader.

---

## A. Lizenzprüfung (GitHub-API `/repos/{owner}/{repo}/license`)

| Repo | API-Lizenz | Sprache / ★ | Verdikt |
|---|---|---|---|
| `nano13/GodotFirstPersonController` | **CC0-1.0** | GDScript, 0★ | freie Referenz: Motorrad-Lean (`suzuki_street_bike.gd`), Neigungswinkel `atan(v²/(g·r))`, Aufrichten über Schwerpunkt/Quaternion |
| `EAGLEYECORP/the-game-of-life` | **MIT** | GDScript, 0★ | freie Referenz: Taxi-Nebenjob (Fahrgast an Marker → Ziel → Fahrpreis), Ein-/Ausstieg (Spieler verstecken, Kamera übernimmt, Ausstieg prüft freie Tür), Vehicle-Spawner |
| `gamespice-platform/vehicle` | **MIT** | GDScript, 1★ | freie Referenz: **Sitze als Daten** (`seat_offset`, `attach_path`), sicherer Ausstieg (Kapsel-Sweep an Kandidaten-Positionen, verweigern wenn keine frei), Autopilot entlang Route |
| `AnidemDex/Godot-EventSystem` | **MIT** | GDScript, 175★ | Muster: sequenzielle Event-Timeline (archiviert, nur Idee) |
| `Amethyst-szs/godot-event-sequencer` | **MIT** | GDScript, 9★ | Muster: Event-Items + Bedingungen (nur Idee, kein visueller Editor nötig) |
| `TeacherEvan/kiepie-quad` | **NONE** (keine Lizenzdatei) | GDScript | **ausgeschlossen** — nur Lehrbuchmuster (VehicleBody3D, CG tief + angular damping = kippsicher) |
| `piotrroz/GdanskBusSim` | **NONE** (keine Lizenzdatei) | GDScript | **ausgeschlossen** — Daten sind CC BY (ZTM Danzig); nur generisches Bus-Muster (Haltestellen, Tür-Interlock) |
| `curtisblack80/drivershooter-game` | **NONE** (keine Lizenzdatei) | GDScript | **ausgeschlossen** — nur Konzept „Crew fest am Fahrzeug" (generisch) |

**Fazit:** CC0/MIT-Quellen liefern nur die *Idee* (Lean-Formel, Sitze-als-Daten,
sicherer Ausstieg, Taxi-Fahrpreis, Event-Trigger). Drei Repos ohne Lizenzdatei
werden nicht angefasst. Kein C#, keine GDExtension, keine Fremdassets.

---

## B. Motorrad — Muster & Soll

**Physik-Muster (CC0 `nano13`, Lehrbuch):** Ein Motorrad neigt sich in der Kurve
um den Winkel `θ = atan(v² / (g · r))`, mit Kurvenradius `r = Radstand / sin(Lenkung)`.
Bei Tempo 0 ist `θ = 0` (aufrecht). Die Neigung wächst **quadratisch** mit der
Geschwindigkeit und folgt dem Vorzeichen der Lenkung.

**Eigene, stabile Umsetzung (iGPU, kein Umkippen):**
* `VehicleBody3D` mit **2 Rädern** (vorne Lenkung, hinten Antrieb), Schwerpunkt
  tief, `angular_damping` hoch — wie beim kippsicheren Quad-Muster.
* **Selbstaufrichtung** (Federn-am-Pfeil-Prinzip aus P15): ein Roll-Moment zieht
  das Motorrad aufrecht, ein Ziel-Neigungswinkel aus `BikeLib.lean_angle()` wird
  in Kurven angesteuert. Roll bleibt begrenzt (kein Flip).
* **Wheelie** bei hartem Gas + Tempo: Nick-Moment hebt das Vorderrad (Sichtbar
  + leichte Physik), begrenzt damit es nicht überschlägt.
* Fahrer-Mesh sichtbar (prozedural, kein Asset), Ein-/Ausstieg wie beim Auto
  (`on_interact`/`_exit`, Spieler deaktiviert, eigene Kamera).
* Eine Wahrheit: `BikeLib` (reine Statik) für Physik **und** HUD/Test.

**GTA5-Soll:** Motorräder neigen sich bei Tempo in die Kurve (Countersteering-
Gefühl), Wheelie bei Beschleunigung, Fahrer sichtbar, harter Crash = Abwurf.

---

## C. Bus & Taxi — Soll

**GTA5-Taxi (IGN/GTA Wiki/GTABase):**
* Heranwinken auf der Straße **oder** Anruf (Downtown Cab Co. / Telefon).
* Taxi fährt vor, Spieler steigt als **Fahrgast** ein.
* Ziel wählen → **„Skip Trip"** (Teleport) oder „Drive Normally" (mitfahren).
* **Fahrpreis proportional zur Distanz**, wird bei Ankunft abgebucht; verweigert
  bei Pleite. Taxi-Nebenjob: Fahrgast aufnehmen → Ziel → Fahrpreis + Trinkgeld.

**Berlin-Umsetzung (BVG statt Downtown Cab):**
* **Bus:** eine befahrbare BVG-Linie auf einer festen Straßen-Zeile (road row,
  `coord.y % 4 == 0` wie der Verkehr), mit Haltestellen. Muster aus dem
  bestehenden `TransitSystem` (Bahn): `board`/`alight`, Halt → Tür → Weiterfahrt.
  Bus fährt autonom die Route (Autopilot entlang der Spur), hält an Haltestellen,
  Spieler steigt per `E` zu und fährt mit (Fahrkarte €2,10 wie echte BVG Kurzstrecke).
* **Taxi:** neuer KiezFon-Kontakt „Taxi-Zentrale" (`service: taxi`). Anruf →
  Taxi fährt zum Spieler, Spieler steigt zu, wählt nächstes POI als Ziel,
  **„Skip Trip"** teleportiert gegen Fahrpreis (Distanz × Tarif). Pleite = abgelehnt.
* Eine Wahrheit: `BusLib` (Route/Halt/Fahrpreis) für Physik und Anzeige.

---

## D. Zufalls-Events — Soll

**GTA5 Random Events (GTABase/GameFAQs):**
* **Blauer Blip** (jemand braucht Hilfe) / **roter Blip** (Feind stoppen) auf der
  Minimap, sobald man in Reichweite ist. Auslösung durch **Annäherung** (langsamer
  werden), straßennah (nicht beim Fliegen).
* **Einweg:** die meisten Events passieren einmal pro Spielstand; erledigt/ignoriert
  = weg. Kein Farmen eines einzelnen Events.
* Typen: **Mugging** (Dieb verfolgen, Brieftasche zurückgeben → kleine Belohnung +
  Sonderleiste, oder behalten → viel Geld), **Hitch Lift** (Tramper zum Ziel fahren
  → Belohnung), **Bike Thief** (gestohlenes Bike zurückholen), liegengebliebener Fahrer.
* Belohnung: Geld, Stat-Punkte.

**Berlin-Umsetzung:**
* `RandomEventSystem` spawnt **ein** Event zur Zeit in Spielernähe auf einer
  Straßen-Zeile, mit Marker (blau/rot) + Minimap-Blip. Annäherung < Trigger-Radius
  löst es aus; Entfernung > Abbruch-Radius bricht ab.
* Drei Typen (Berlin-Style): **Überfall** (Dieb klaut Brieftasche, verfolgen/
  stellen → Geld zurückgeben = €-Belohnung + Wanted-frei, behalten = mehr Geld +
  Wanted), **Tramper** (zum Ziel-POI fahren → Trinkgeld), **Panne** (liegengebliebenes
  Auto, E zum Abschleppen/Reparieren → Belohnung).
* Einweg pro Spawn +Cooldown, Persistenz der erledigten Events im Spielstand.
* Eine Wahrheit: `RandomEventLib` (Katalog, Belohnung, Trigger-Radius) headless-testbar.

---

## E. Crew im Fahrzeug — Soll + Umsetzungsplan

**GTA-San-Andreas-Soll:** Rekrutierte Homies folgen dem Spieler und **steigen mit
ins Fahrzeug** — sie sitzen sichtbar dabei, fahren mit, steigen beim Ausstieg wieder
aus. Bei GTA5 sitzen Begleiter similarly mit.

**Berlin-Umsetzung:** Das bestehende `GangSystem` (max 3) bekommt Fahrzeug-Sitze.
Steigt der Spieler in ein Fahrzeug, nehmen die Mitglieder die freien Sitze ein
(sichtbar, `process_mode` aus, sitzen relativ zum Fahrzeug). Beim Ausstieg steigen
sie wieder aus und folgen. Sitze als Daten (`seat_offset`-Muster aus MIT
`gamespice`), Ausstieg nur wenn frei (kein Teleport in eine Wand).

### Umsetzungsplan

| Datei | Aufgabe |
|---|---|
| `scripts/vehicle/bike_lib.gd` | **Eine** Motorrad-Rechnung: Neigungswinkel, Wheelie-Bedingung, Aufricht-Ziel (Physik + HUD/Test) |
| `scripts/vehicle/sandbox_bike.gd` | Motorrad: 2 Räder, Lean + Selbstaufrichtung, Wheelie, Fahrer-Mesh, Ein-/Ausstieg |
| `scripts/world/bus_lib.gd` | **Eine** Bus-Rechnung: Route/Haltestellen, Fahrpreis, Tür-Interlock |
| `scripts/world/transit_bus.gd` | Befahrbare BVG-Linie: Autopilot entlang Straßen-Zeile, Halte, board/alight |
| `scripts/world/taxi_service.gd` | Taxi rufen (KiezFon), fährt zum Spieler, Fahrgast, Skip-Trip-Fahrpreis |
| `scripts/world/random_event_lib.gd` | **Eine** Event-Rechnung: Katalog, Belohnung, Trigger-/Abbruch-Radius |
| `scripts/world/random_event_system.gd` | Event spawnen/auslösen/auflösen, Marker + Minimap-Blip, Einweg + Persistenz |
| `scripts/world/gang_system.gd` (Erweiterung) | Crew-Sitze: Mitglieder fahren im Spieler-Fahrzeug mit, steigen mit aus |

Verzahnungen: Motorrad-Crash → `Gore`/`Destruction` (P2/P12); Taxi/Bus → `BerlinPOI`
(P9) + `DayNight` (P10); Zufalls-Event-Marker → `BerlinMinimap` (P8); Crew → `NpcAI`
(P10) + Fahrzeug (P5); Fahrpreise/Belohnungen → `Game.spend_money`/`add_money` (P11).

---

## F. Umsetzung und Verifikation

### Testergebnisse

* `tests/phase16_test.tscn`: **PASS, 22 Checks, 0 Fehler, 0 SCRIPT ERROR, EXIT=0.**
* **Voll-Regression P1–P16: 16/16 grün**, 0 SCRIPT ERROR (~150 s).
* `scenes/world/world.tscn --quit-after 120`: EXIT=0, 0 Parse-/Script-Errors.

Echte Integrationspfade statt Felder-Setzen: Motorrad wird mit
`Input.action_press("move_forward")` gefahren (echter Schub, echtes Tempo),
Lenkung mit `move_left` (echte Kurvenneigung), Ausstieg mit `interact`;
Zufalls-Events werden mit **echten Tastendrücken** (`InputEventKey` E/F)
ausgelöst und gelöst; Bus/Taxi über die dokumentierten `board`/`alight`/
`call_taxi`-Einstiegspunkte (dieselben Methoden, die die Tür bzw. das
KiezFon aufrufen). Der Event-Trigger wird über `_process(1.0)` deterministisch
erzwungen (1-Hz-Takt), statt 60 Frames zu warten.

### Performance (perf_probe, 280 aktive Chunks)

| Kennzahl | Phase 15 | Phase 16 | Delta |
|---|---|---|---|
| Surfaces (Draw-Call-Obergrenze) | 569 | **577** | +8 |
| Dreiecke | 33.514 | **34.006** | +492 |
| CollisionShapes | 344 | **347** | +3 |
| Statischer RAM | 74,9 MB | **75,6 MB** | +0,7 MB |
| Nodes | 1.868 | **1.894** | +26 |

Die +8 Surfaces sind das Kiez-Motorrad (Rahmen + 2 Räder + Fahrer) und die
zwei BVG-Busse (Karosserie + Fensterband). Taxi, Event-Marker und Crew-Sitze
sind nur bei Bedarf aktiv und kosten im Probe-Lauf nichts. Karte weiterhin
72 Gebiete / 22 Straßen / 35 POIs / 15 Landmarken.

### Messwerte aus dem Test

* Motorrad: Schub 1246 N, Tempo 3,7 m/s nach ~1 s Gas, Kurvenneigung
  **0,70 rad** (= MAX_LEAN) bei Lenkung, Wheelie **0,45 rad**. Lean bei
  Tempo 0 = 0, wächst quadratisch (5→10 m/s), Vorzeichen folgt Lenkung,
  Cap bei MAX_LEAN. Wheelie-Gate: kein Wheelie bei Stillstand/ohne Gas.
* Bus: Fahrpreis €2, Tür-Interlock (nur am Halt), Richtungswechsel an den
  Enden, Pleite-Sperre (€0 → kein Einstieg).
* Taxi: Distanz-Fahrpreis €6 (Grundpreis €3 + km-Tarif), Skip-Trip teleportiert
  ans Ziel-POI und bucht ab, Pleite wird abgelehnt.
* Zufalls-Events: Überfall zurückgeben +€120/kein Wanted, behalten
  +€600/Wanted 1; Tramper +€90; Panne +€150. Einweg: 3 Typen markiert,
  4 Abschlüsse, Save/Load-Round-Trip stellt den Stand wieder her.
* Crew: 2 Mitglieder steigen mit ein (`get_crew_in_vehicle()==2`), steigen
  beim Ausstieg aus und folgen wieder (`state==FOLLOW`).

### Gefundene & behobene Bugs

1. **Klassen-Cache fehlte `is_abstract`/`is_tool` (kritisch).** Der manuell
   gepflegte `.godot/global_script_class_cache.cfg` wurde von
   `get_global_class_list()` zwar geladen (72 Klassen sichtbar), aber
   `ScriptServer::init_languages()` überspringt Einträge ohne diese beiden
   Felder **still** — jede Klasse fehlte im Parser („Identifier WaterLib not
   declared"), alle Autoloads scheiterten. Fix: alle 6 Pflichtfelder
   (`base`, `class`, `icon`, `is_abstract`, `is_tool`, `language`, `path`)
   pro Eintrag. Im README dokumentiert.
2. **Überfall-behalten gab kein Wanted.** `add_crime(20)` legt die Heat
   exakt an die Level-1-Schwelle (20); der Heat-Decay (3/s) drückt sie schon
   nach 1 Frame darunter → wanted_level fällt auf 0. Fix: +15 Heat-Puffer
   (`wanted*20 + 15`), damit der Stern stabil bleibt.
3. **`Game.can_afford` existiert nicht.** Taxi-Service prüft jetzt direkt
   `Game.money < _fare` (wie alle anderen Phasen).
4. **TransitDoor brauchte Bus-/Taxi-Variante.** Kürzere Tür-Collider und
   eigene Gruppe (`transit_bus`/`taxi_service`) statt nur `transit_system`,
   damit der PhysicsGrabber den richtigen Einstieg findet.

### Lizenz-Fazit

Nur **Architektur-Muster** aus CC0/MIT-Quellen übernommen (Lean-Formel,
Sitze-als-Daten, sicherer Ausstieg, Taxi-Fahrpreis, Event-Trigger). Drei
Repos ohne Lizenzdatei (`kiepie-quad`, `GdanskBusSim`, `drivershooter-game`)
wurden nicht angefasst. Kein Fremdcode, keine Fremdassets, 100 % eigenes
GDScript, `gl_compatibility`, keine Compute-Shader, keine echte GI/SSR.
