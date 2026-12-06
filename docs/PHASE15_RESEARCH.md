# Phase 15 — Recherche: Freie Komponenten für Flugzeug, Fallschirm & Immobilien

Auftrag: systematisch und im Detail **frei lizenzierte** Komponenten finden
für die offenen Audit-Punkte „steuerbares Flugzeug", „Fallschirm" und
„Immobilien kaufen". Lizenzen wieder über die **GitHub-API** geprüft;
bei `NONE`/`NOASSERTION` zusätzlich die Lizenzdatei gesucht (Lehre aus P14).

---

## A. Lizenzprüfung Flug-Modelle

| Komponente | API-Lizenz | Sprache / ★ | Verdikt |
|---|---|---|---|
| **fbcosentino/godot-simplified-flightsim** | **MIT** | GDScript, 313★ | **Beste freie Referenz.** Reines GDScript, Godot-4-Zweig, modular. Architektur übernommen, kein Import |
| **andrew-wilkes/gd-flight** | **MIT** | GDScript, 13★ | Godot **3** (`RigidBody`, `translation`), aber die Kernrechnung ist zeitlos und wird als Muster genutzt |
| **nsumia/sky-fling** | **MIT** | GDScript, 0★ | Muster: Flug-Regeln in **reinen, headless testbaren** Skripten getrennt von der Darstellung — genau unsere Test-Doktrin |
| **mlavik1/GodotSimpleAirplaneController** | MIT | **C#**, 1★ | **Ausgeschlossen** (100 %-GDScript-Vorgabe). Zusätzlich CC0-Modelle im Repo → Asset-Regel |
| **Feeflak/Flight-sim** | MIT | **C#**, 1★ | **Ausgeschlossen** (.NET-Version Pflicht, Wolken über **Compute-Shader** → in `gl_compatibility` unmöglich) |
| **mp3928482/flight-sim** | **NONE** | GDScript, 0★ | **Ausgeschlossen** (keine Lizenz). Die README beschreibt aber sauber 6-DOF-Regeln; nur die *Physik-Lehrbuchformeln* daraus sind gemeinfrei |
| **owentech30/Jetsim** | **NONE** | GDScript, 0★ | **Ausgeschlossen.** README sagt „Free to use, modify, and build upon as your own project" — das ist **keine Lizenz**, sondern eine Absichtserklärung ohne Rechtswirkung. Interessant nur als Bestätigung, dass Flug-Physik im **Compatibility**-Renderer läuft |
| **Joesh_Snipper/FlightPhysics (itch.io)** | **kostenpflichtig** ($5) | Godot 4 | **Ausgeschlossen** (nicht frei). außerdem „AI Assisted, Code" |

**Wichtigste Erkenntnis:** Von acht Flug-Kandidaten sind nur **drei**
zugleich frei **und** GDScript **und** Godot 4. Die beiden C#-Projekte und
die beiden lizenzlosen wären die naheliegendsten Copy-Paste-Quellen gewesen.

---

## B. Flug-Physik — was wir übernehmen (Muster, kein Code)

Aus `godot-simplified-flightsim` (MIT) und `gd-flight` (MIT):

1. **Wind in Körperachsen zerlegen und quadrieren.** Nur der Anteil, der
   parallel zur Flügelachse strömt, erzeugt Auftrieb. `w = basis·v`,
   dann `w²` — Auftrieb und Widerstand wachsen quadratisch zur Geschwindigkeit.
2. **Auftrieb an EINEM Punkt.** Statt Flügelverteilung ein `lift_factor`
   und ein Angriffspunkt. Symmetrische Flügel angenommen → keine
   Rollen-Momente aus der Flügelgeometrie nötig.
3. **Widerstand HINTER dem Schwerpunkt angreifen.** Das ist der ganze
   Trick für Richtungsstabilität: wie die Federn hinten am Pfeil richtet
   sich das Flugzeug von selbst in die Strömung aus. Ersetzt die komplette
   Leitwerks-Aerodynamik durch eine einzige Kraft an einem Versatz.
4. **Front-Widerstand muss kleiner als der Auftrieb sein**, sonst hebt
   das Flugzeug nie ab. Das ist eine harte Test-Invariante.
5. **Strömungsabriss (Stall)** über den Anstellwinkel: bis ~15° steigt der
   Auftrieb linear, danach bricht er ein (Übergang zur flachen Platte).
6. **Kollision als Primitive, nicht Trimesh.** Primitive↔Trimesh ist ok,
   Trimesh↔Trimesh nicht. Unser Flugzeug bekommt Box-/Kugel-Shapes.
7. **Landekraft-Toleranz**: zu harter Aufschlag = Crash, auch wenn das
   Fahrwerk zuerst aufsetzt.
8. **Instabilität bei absurden Geschwindigkeiten**: bei zu hohem Widerstand
   kippt der 60-Hz-Solver. Deshalb Tempo deckeln statt „realistisch" rechnen.

**Was wir bewusst NICHT übernehmen:** Temperatur/Hitzeschäden, Treibstoff-
Netzwerke mit Batterie/Elektrizität, Module-als-Node-Baum (bei uns wäre das
pro Flugzeug 10+ Nodes für ein Fahrzeug, das es einmal gibt), Compute-Wolken.

---

## C. Fallschirm — Soll aus GTA5

Quellen: GTA Wiki „Parachute", StrategyWiki „GTA V/Controls", IGN/GTABOOM.

| GTA5-Regel | Übernahme |
|---|---|
| **Manuell öffnen** — das Spiel öffnet ihn nie automatisch | `F` öffnet; ohne Schirm kein Knopfdruck der Welt hilft |
| **Verzögerung nach dem Absprung**, Öffnen unter Mindesthöhe rettet nicht | Öffnungszeit 0,9 s; unter ~12 m Resthöhe wirkt der Schirm nicht mehr rechtzeitig |
| **Freier Fall ist steuerbar** (Körperlage), nicht nur „Flattern" | Freifall-Zustand mit lenkbarer Horizontalbeschleunigung |
| **Vor = schneller sinken, Zurück = langsamer** | `W`/`S` ändern Sinkrate und Fahrt |
| **Links/Rechts lenken**, scharfe Turns mit Extra-Tasten | `A`/`D` lenken, `Q`/`E`… **Kollision!** `Q` ist seit P14 Deckung → scharfe Turns über `Shift` |
| **Präzisionslandung** (Flare) statt Bauchklatscher | `Shift` = Flare: Sinkrate runter, Landung ohne Schaden; ohne Flare Landungsschaden |
| **Schirm ist Einweg** — nach der Landung weg | Verbrauch nach Landung, Nachkaufen nötig |
| **Nur einmal verwendbar**, Reserve erst später | Ein Schirm pro Kauf, kein Reserve-System (Scope) |
| **Schirm kann zerstört werden** (Beschuss/Feuer) | Beschuss/Explosion kappt den Schirm → Freifall |
| **Wasserlandung ist gnädiger** | Wasseraufschlag mit Schirm = kein Schaden (Wasser-System aus P13) |
| **Kauf bei Ammu-Nation** | Bei uns: Späti (Sportecke) und Flughafen-Shop |

**Bestandsfund, der den Fallschirm überhaupt erst sinnvoll macht:** Der
Spieler hatte **keinen Fallschaden**. `_process_movement` macht nur einen
Land-Dip (Kamera-Feder), `apply_damage` wird beim Aufschlag nie gerufen.
Ohne Fallschaden ist ein Fallschirm Dekoration. Phase 15 baut deshalb
**zuerst den Fallschaden** und dann den Schirm als dessen Antwort.

**Freie Referenzen:** `acegiak/g4climbnglide` (MIT, Asset-Lib) liefert nur
Gleiten, keinen Schirm mit Öffnungszeit. `kevzettler/parachute` hat
**keine Lizenz** (API: NONE) und ist 2D/Mode-7 — ausgeschlossen. Die
Reddit-Diskussion zum Fallschirm zeigt den klassischen Anfängerfehler:
eine `while`-Schleife zum langsamen Öffnen läuft **in einem Frame** komplett
durch. Öffnen muss über `delta` interpoliert werden — genau das testen wir.

---

## D. Immobilien — Soll aus GTA5

Quellen: SegmentNext „GTA 5 Properties", GTA Wiki.

| GTA5-Regel | Übernahme |
|---|---|
| Kauf am **„For Sale"-Schild** vor dem Objekt, Knopfdruck | `E` am Immobilien-Makler-Schild → Kaufmenü |
| Jedes Objekt zahlt **wöchentliches Einkommen** | Wochenintervall im Spielzeit-Takt (DayNight aus P10), Auszahlung automatisch |
| Einkommen **variiert nach Objekttyp** | Späti/Kneipe/Werkstatt/Hangar unterschiedliche Raten |
| Objekt dient als **Safehouse** (Spawn-Punkt) | Gekauftes Objekt wird als Startpunkt wählbar |
| Manche Objekte brauchen **Management-Missionen**, sonst sinkt die Rate | „Instandhaltung": verwahrlost über Zeit, Rate sinkt, Auffrischen am Objekt |
| **Break-even** ist eine echte Rechnung | Kaufpreis / Wochenrate steht explizit im Menü |

**Freie Referenzen:** `gamespice-platform/economy` (MIT, schon in P9/P10
genutzt) liefert Geld/Shop/Kauf-Fenster — das Muster „Shop verkauft nur
IDs, das Spiel gewährt die Sache" übernehmen wir: der Makler verkauft eine
Immobilien-ID, `PropertySystem` gewährt Besitz und Einkommen.
`CodingQuests/godot-save-system` (MIT) und `youssof20/savestate` (MIT Lite)
zeigen das **persist-Gruppen-Muster** (`save_to_state`/`load_from_state`
pro Node statt Zentralliste) — unser Save macht das bereits über
`get_*_save_data`, wir bleiben dabei.
Ausgeschlossen: **selodev Save/Load** und **RPG Toolkit** (kostenpflichtig,
$14,99–29,99), **SaveState Pro** ($4,99), **Gwynbleidd** (**AGPL-3.0**),
**Persist-Godot** (MIT, aber „still in early development, APIs may change").

---

## E. Umsetzungsplan

| Datei | Aufgabe |
|---|---|
| `scripts/vehicle/flight_lib.gd` | **Eine** Flugrechnung (Auftrieb/Widerstand/Stall) für Physik *und* HUD/Vorschau |
| `scripts/vehicle/sandbox_plane.gd` | Steuerbares Flugzeug: Rollen/Nicken/Gieren, Gas, Fahrwerk, Start/Landung, Crash |
| `scripts/player/parachute_lib.gd` | **Eine** Schirm-Rechnung (Öffnungsgrad, Sinkrate, Gleitzahl) |
| `scripts/player/parachute.gd` | Zustand am Spieler: Freifall → Öffnen → Sinkflug → Flare → Landung |
| `scripts/world/property_lib.gd` | Immobilien-Katalog, Preise, Wochenraten, Verwahrlosung — reine Mathematik |
| `scripts/world/property_system.gd` | Kauf, Besitz, Wochenauszahlung, Safehouse, Persistenz |

Verzahnungen: Fallschaden → `apply_damage`; Wasserlandung → `WaterLib`
(P13); Schirm kaputt → `Gore`/Explosion (P12); Immobilien-Schild → POI-Kette
(P9); Wochenzeit → `DayNight` (P10); Flugzeug-Landung → `Destruction` (P12).

---

## F. Umsetzung und Verifikation

### Test-Ergebnisse (headless, Godot 4.7.2, 60 Hz)

* `tests/phase15_test.tscn`: **PASS — 35 Checks, 0 Fehler, 0 Script-Errors.**
* Voll-Regression P1–P15: **15/15 grün**, 0 Script-Errors (~137 s).
* Hauptszene `scenes/world/world.tscn --quit-after 120`: **EXIT=0, 0 Parse-/Script-Errors.**

### Performance (`tests/perf_probe.tscn`, Phase 15, 280 Chunks)

| Kennzahl | Wert |
|---|---|
| Surfaces (Draw-Call-Obergrenze) | **569** |
| Dreiecke | **33 514** |
| CollisionShapes | **344** |
| RAM | **74,9 MB** |
| Nodes | **1 868** |
| Karte | 72 Gebiete · 22 Straßen · **35 POIs** · 15 Landmarken |

Flugzeug/Schirm sind im Probe-Lauf nicht aktiv (Spieler steht nicht am
Flugplatz) — sie streamen nur in Nähe (`ACTIVE_DIST 320 m`), kosten also
im Normalflug nichts. Immobilien: 6 im Katalog, 0 besessen.

### Gemessene Flug- und Schirmwerte

* Rotation **28,8 m/s (103,6 km/h)**, Reiseflug 47,4 m/s, AoA 8,0°,
  Auftrieb 8 565 N trägt Gewicht 8 820 N. Stall-Beiwert 1,09 → 1,18 → 1,02.
  Nickrate 0,60 rad/s (= Moment / Dämpfung). Front-Widerstand 0,42 < Auftrieb 14.
* Startlauf beschleunigt auf ~97 km/h, Rotation bei ~12° Nase-hoch, Abheben
  bei ~3 m Höhe. Tempo-Deckel 75 m/s hält den 60-Hz-Solver stabil.
* Schirm: Freifall aus 73 m, Kappe voll offen mit **5,0 m/s** Sinkrate,
  Flare drückt auf **2,27 m/s**. Landeprognose-Parität **0,000000 m** Fehler
  über 6,2 s (Physik und Vorschau rechnen identisch). Weiche Landung **0 HP**
  bei 5,0 m/s, Sturz ohne Schirm **45 HP**, Wasserlandung 100/36/0 HP.
* Immobilien: Kauf €42 000, Wochenmiete €1 400 (einmalig pro Fenster),
  Verfall 1 400 → 490 nach 20 Tagen, Instandhaltung stellt volle Rate her,
  Safehouse-Respawn, Persistenz (2 Objekte + Geister-IDs ignoriert).

### Gefundene und behobene Bugs (die harten Nüsse)

1. **Fahrwerk-Boxen blockieren die Rotation.** Box-Collider erzeugen Flächen-
   kontakte mit 4+ Stützpunkten; der Godot-Solver projiziert damit JEDES
   Nickmoment weg (`angvel` bleibt 0, kein Abheben). **Fix:** Fahrwerk als
   **Kugeln** (punktförmiger Kontakt, 3 Punkte = stabiles Dreibein, Rotation
   um die Hauptachse frei).
2. **Heckaufschlag → Penetrations-Explosion.** Über ~12° gräbt sich der
   Rumpfschwanz in den Boden, der Solver schleudert den Vogel weg (v > 300 m/s).
   **Fix:** höhenabhängige Nick-Begrenzung (unter 4 m Höhe Nase max. 12°),
   darüber volle Autorität — wie ein echter Abflug mit Hecksporn-Freiheit.
3. **Schwerpunkt hinter dem Hauptfahrwerk.** Godot schätzt den CG aus den
   Shapes; dadurch kippte der Vogel auf den Rumpfschwanz (8,6° Nase-hoch am
   Boden). **Fix:** `CENTER_OF_MASS_MODE_CUSTOM` auf Ursprung + Hauptfahrwerk
   knapp hinter dem CG (z = +0,3), Bugrad vorn.
4. **Startbahn mit Wohnblöcken bebaut.** Der prozedurale Chunk-Generator
   stellte Gebäude auf die Bahn → Startlauf endet als Wrack. **Fix:**
   `Airfield.blocks_runway()` hält die Bahn frei. Damit alte Caches die
   Änderung übernehmen, **ohne das Welt-Layout neu zu würfeln**: neue
   `GEN_VERSION` invalidiert den Platten-Cache, der RNG hängt weiter am
   stabilen Layout-Seed (sonst stehen Häuser auf einst freien Test-Flächen
   und POI-Life-Spots verschwinden — genau das brach P9/P13 kurzzeitig).
5. **Absprung landet auf dem Flügel.** Der Ausstieg versetzte den Spieler
   seitlich unter den 11-m-Flügel; `is_on_floor` → sofortige Landung statt
   Freifall. **Fix:** Absprung **unter** dem Vogel (DOWN × 3), frische Höhen-
   Messung per Raycast (der Cache war nach dem Sprung veraltet), korrekte
   API `parachute.enter_freefall()` statt eines nicht existierenden
   `player.begin_freefall()`.
6. **Kappen-Landung kostet 60 HP trotz voller Kappe.** `_touchdown` bewertete
   die Landung mit dem **Peak** der Freefall-Sinkrate (39 m/s vor dem Öffnen)
   statt der echten Aufschlagrate (5 m/s). **Fix:** `_landing_sink()` — mit
   offener Kappe die Aufschlagrate, ohne Kappe der Sturz-Peak (die Aufschlag-
   Frame-Rate kann schon genullt sein).
7. **Neue POI-Typen ohne Innenraum.** IMMOBILIEN/FLUGPLATZ hatten keinen
   Interior-Zweig → leere Life-Spots (P9-Builder-Check). **Fix:** echte
   Innenräume (Immobilienbüro mit Makler-Tresen/Objekt-Modellen, Flugplatz-
   Terminal mit Check-in/Wartebänken/Gepäck).
8. **Input-Timing.** `Input.action_press()` erzeugt kein `InputEvent` und
   erreicht `_unhandled_input` nicht → F/L müssen als `InputEventKey` über
   `Input.parse_input_event()` kommen. Der Kapp-Test braucht nach dem F-Druck
   ein paar Frames Wartezeit, weil der Event erst im nächsten Input-Flush
   verarbeitet wird (sonst prüft man vor dem Kappen).

### Lizenz-Fazit

Übernommen wurden nur **Architektur-Muster** aus MIT-Quellen
(`godot-simplified-flightsim`, `gd-flight`, `sky-fling`): Wind in Körperachsen
quadrieren, Auftrieb an einem Punkt, Widerstand hinter dem Schwerpunkt als
Selbstaufrichtung, Front-Widerstand < Auftrieb, Stall bei ~15°, Primitive
statt Trimesh, Tempo-Deckel. **Kein Fremdcode, keine Fremdassets, kein C#,
keine GDExtension, keine Compute-Shader** — 100 % eigenes GDScript,
`gl_compatibility`, 1280×720. Ausgeschlossen: C#-Repos (mlavik1, Feeflak),
lizenzlose Repos (mp3928482, owentech30/Jetsim, kevzettler) und ein
kostenpflichtiges itch.io-Paket.

---

## Nachschlag (2026-12-06) — Tempelhof-Viabilität + anämische Startbeschleunigung
**Befund (CI-Telemetrie, Runs 47652363174…47656446730):** der Vogel accelerierte
auf der Bahn mit a ≈ 4,4 → 0,8 m/s² (R(v) ≈ 600 + 4,75·v + 3,0·v² N) — Rotation
erst nach ~246 m, hinter dem Bahnende; auf der realen Bahn physikalisch
unmöglich. Aggravator: die Chunk-„Ground“-Böden (Oberkante y = 0,
Default-Reibung 1,0) trugen den Kontakt, nicht der Bahn-Collider (μ = 0,02).
**Fix:**
1. `FlightLib.THRUST` 4200 → **5000 N** (+19 %; Top-Speed-Theorie 100 → 109 m/s,
   weiterhin < MAX_SPEED×1,6-Deckel 120; Rotations-/Level-Speeds unverändert).
2. **Runway-/Helipad-Platte** (Mesh + Collider) bei y = **+0,25 über** den
   Chunk-Böden (`SLAB_TOP` in `airfield.gd`) — das Flugzeug rollt jetzt auf
   μ = 0,02 statt auf μ = 1,0.
3. Probe-Diagnostik misst jetzt die Bahnlänge: **Rotate 103,7 km/h @ 158 m,
   Abheben @ 206 m — 3/3 Läufe identisch** (Run 47656446730).
**Resträtsel (ehrlich):** der Rest-Widerstand (~600 N + 4,75·v + 3,0·v² N) ist
keine herleitbare Konstante aus dem FlightLib-Modell (Aero-Drag nur 0,42·v²) —
Vermutungen (Kontakt-Impulse der fixen Fahrwerk-Kugeln, Solver-Combine-Regel)
sind nicht solver-verifiziert. Der Fix greift über Schub und Flächen-Disposition,
nicht über einen bewiesenen Kraftausdruck.
**Nicht geändert:** Bahn-Länge 260 m, Welt-Layout, Landmarken, FlightLib-Lift/Drag;
reine Balance-Konstanten + Collider-Disposition. iGPU-neutral.
