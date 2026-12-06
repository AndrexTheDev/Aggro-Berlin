# Phase 14 — Recherche: Freie Komponenten für Deckung, Ziel-Assist & Wurfobjekte

Auftrag: systematisch und im Detail **frei lizenzierte** Komponenten finden
für das fehlende Kampf-Feel. Lizenzen wieder über die **GitHub-API** geprüft,
bei `NOASSERTION` zusätzlich die echte Lizenzdatei gelesen (Lehre aus P12).

---

## A. Lizenzprüfung — und zwei Fallen

| Komponente | API-Ergebnis | Was wirklich gilt | Bewertung |
|---|---|---|---|
| **godotengine/tps-demo** | **NOASSERTION** (nicht MIT!) | `LICENSE.md` gelesen: **Assets CC-BY 3.0**, **Musik CC-BY 3.0**, Code MIT. Die Asset-Library bewirbt es pauschal als „MIT" | Code-Muster brauchbar (Aim-Toggle, Kamera), **Assets ausgeschlossen** (Attribution-Pflicht + No-Asset-Regel). 1408 Sterne |
| **gdquest-demos/godot-4-3d-third-person-controller** | **NOASSERTION** | `LICENSE` gelesen: **Code MIT**, **Art-Assets CC-BY-NC-SA 4.0** — also **nicht kommerziell** und Share-Alike | Granaten-/Aim-/Melee-Architektur als Referenz; **Assets doppelt ausgeschlossen**. 1052 Sterne |
| **OscarVezz/all-projectiles** | **MIT** | reine GDScript-Projektil-Engine | Stärkste freie Referenz für Projektil-Verwaltung/Pooling. Architektur übernommen, kein Import |
| **danilko/third-person-shooter-godot-jvm** | **MIT** | aber **Java/Kotlin**, eigener Utopia-Rise-Editor nötig | **Ausgeschlossen** (100 % GDScript). Die KI-Ideen sind trotzdem übernommen (siehe C) |
| **Nokorpo/LibreAim** | **GPL-3.0** | Copyleft | **Ausgeschlossen** (würde das Projekt auf GPL zwingen), außerdem Aim-Trainer statt Komponente |
| **luisarmada/godot-arc-projectile** | Repo nicht auffindbar | — | nicht verwendet |
| **Kobu-Labs/drycastle** | **KEINE Lizenz** | C# | **Kein Code kopiert.** Nur die öffentlich beschriebene UX-Regel „Hold-to-aim mit Bogen-Vorschau, dieselbe Flugrechnung für Vorschau und Wurf" ist übernommen — ein generisches Muster, unabhängig implementiert |
| **Smart Cover System (Fab)** | **kostenpflichtig**, Unreal-Blueprints | — | **Ausgeschlossen.** Die Feature-Liste dient nur als Soll-Katalog |

**Merksatz:** Zwei der drei bekanntesten Godot-TPS-Demos sind **nicht**
durchgehend MIT. Wer nur der Asset-Library-Beschreibung glaubt, importiert
CC-BY-NC-SA-Assets in ein kommerzielles Projekt.

---

## B. Deckungssystem — Soll aus der Mechanik-Geschichte

Quellen: Wikipedia „Cover system" und Codex Gamicus (Mechanik-Historie).

| Meilenstein | Mechanik | Übernahme |
|---|---|---|
| **kill.switch (2003), „Offensive Cover System"** | Erste Umsetzung mit **Knopfdruck** zum In-Deckung-Gehen; **Blindfeuer**, Übersteigen, seitliches Herauslehnen | Kern unseres Systems: `Q` rein/raus, Blindfeuer mit Streuungs-Strafe, Herauslehnen beim Zielen |
| **Metal Gear Solid 2 (2001)** | Gegner gehen selbst in Deckung, werfen blind Granaten | Gegner-Deckung ist bei uns **physikalisch schon echt** (siehe D) |
| **Splinter Cell: Conviction (2010)** | **Cover-to-Cover**-Bewegung: nächste Deckung ansehen + Knopf | Deckungswechsel in Blickrichtung |
| **Vanquish (2010)** | **Deckung wird leicht zerstört** — ein Schuss kann sie entfernen, das erzwingt Bewegung | **Direkte Verzahnung mit Phase 12**: unsere Deckung ist eine `Destructible`; sterben die Zellen am Deckungs-Anker, ist die Deckung weg |
| **Soldier of Fortune / Gears of War** | Herauslehnen statt ganzem Heraustreten; UI zeigt Deckungsstatus | Peek beim Zielen + HUD-Anzeige |

**Definition, die wir einhalten müssen** (Wikipedia): Erst *physikalische
Interaktion* mit dem Deckungsobjekt macht ein Deckungssystem — bloßes
Hinter-einer-Wand-Stehen zählt nicht. Also: Andocken, Entlanggleiten,
Peek/Blindfeuer, Übersteigen, Deckungswechsel.

**Aus dem Smart-Cover-Katalog (nur als Soll, kein Code):** automatische
Höhenanpassung an niedrige/hohe Deckung, Feuer über die Oberkante vs.
um die Seitenkante, Deckung wird aus **Kollision + Sichtblockade** erkannt
(kein spezielles Tagging nötig), Ausnahmen per „NotCover"-Markierung.

---

## C. Ziel-Assist und Gegner-Verhalten

- **Godot-TPS-Demo (Code MIT):** Zielen als eigener Zustand (`aim`),
  Feuer nur beim Zielen — wir behalten Feuer auch ohne Zielen (GTA-Stil),
  nutzen den Ziel-Zustand aber für Genauigkeit und Assist.
- **LibreAim (GPL, ausgeschlossen)** bestätigt nur, dass Ziel-Assist
  üblicherweise als Kegel-/Distanzabfrage umgesetzt wird.
- **danilko TPS-JVM (MIT, Java — ausgeschlossen):** gute, sprachneutrale
  Ideen, die wir übernehmen: **SightRay und AimRay sind getrennt**
  (Sicht ≠ Treffergenauigkeit), Reaktionszeit vor dem ersten Schuss,
  Streuung skaliert mit der Distanz, Sperrfeuer auf die letzte bekannte
  Position nach Sichtverlust.

**Unsere Ziel-Assist-Regeln (GTA-Stil, eigenständig implementiert):**
Kegel um die Blickrichtung, nächstes Ziel gewinnt, nur bei sichtbarer
Linie, Assist-Stärke einstellbar (aus / sanft / stark) und persistiert,
Zielwechsel auf Taste, Lock bricht bei Tod/Reichweite/Sichtabriss.

---

## D. Warum Deckung in diesem Projekt sofort echt wirkt

`NpcAI._shoot_player()` macht einen echten Raycast und verletzt den
Spieler **nur**, wenn `hit["collider"] == _player`. Steht der Spieler
hinter einer Mauer, trifft der Strahl die Mauer — es gibt keinen Schaden.
Ein Deckungssystem muss also keine Trefferchance „vortäuschen"
(kein X-COM-artiger Prozentwurf), sondern den Körper korrekt platzieren.
Das ist billiger **und** ehrlicher.

---

## E. Wurfobjekte — Soll

- **GDQuest TPS (Code MIT)** hat Granaten als zweite Munitionsart.
- **all-projectiles (MIT)**: Projektil-Engine mit Verwaltung/Entsorgung.
- **drycastle-Issue (keine Lizenz, nur UX-Beschreibung)**: eigener
  Wurf-Key, **Halten = Zielen mit Bogen-Vorschau**, Loslassen = Wurf,
  Abbruch über die Ziel-Taste, **Vorschau rechnet identisch zum echten
  Flug** (Parität wird getestet), Wurf in Fahrzeugen/Menüs deaktiviert.

**Unsere Umsetzung:** eigene Flugrechnung in `GrenadeLib`, die sowohl
die Vorschau-Linie als auch der echte Wurf benutzen — die Parität wird
im Test asserting, nicht nur behauptet. Zünder 3 s, Explosion über das
bestehende `Gore.explode` → `Destruction.carve` (Phase 12), Granaten
sind Inventar und werden persistiert.

---

## F. Umsetzung und Verifikation

### Neue Dateien (100 % eigenes GDScript, keine Assets)

| Datei | Aufgabe |
|---|---|
| `scripts/player/cover_system.gd` | Deckung: finden, andocken, gleiten, Peek/Blindfeuer, Übersteigen, Cover-to-Cover, Zerstörungs-Erkennung |
| `scripts/player/aim_assist.gd` | Kegel-Zielsuche, getrennter Sichtstrahl, Zielwechsel, 3 Stärken |
| `scripts/player/grenade_lib.gd` | **eine** Flugformel für Vorschau und echten Wurf |
| `scripts/player/grenade.gd` | Wurfgeschoss: Zünder, Abpraller, Explosion über `Gore.explode` |
| `scripts/player/grenade_system.gd` | Halten/Loslassen/Abbruch, Vorschau-Mesh, Pool-Deckel, Kauf, Persistenz |
| `tests/phase14_test.gd/.tscn` | 33 Checks, alle über echte Input-Aktionen |

Eingriffe in Bestand: `player_controller.gd` (Subsysteme, `_process_cover`,
Getter), `weapon_system.gd` (Assist-Richtung, Deckungs-Streuung,
Peek-Versatz), `game.gd` (Assist-Stärke, Kampf-Saveblock, Fadenkreuz,
Einstellungs-Tab), `poi_service.gd` (Granatenkauf), `project.godot`
(`cover`/`grenade`/`aim`/`target_switch`), `tests/perf_probe.gd`.

### Tastenbelegung — Kollisionsprüfung war Pflicht

`G` war schon an `gang_recruit` gebunden, `throw` ist die **linke**
Maustaste (Feuern/Greifer-Wurf), `rotate_hold` die **rechte**. Deshalb:
`Q` Deckung, `H` Granate, `X` Zielwechsel. Die rechte Maustaste bekam
zusätzlich die Aktion `aim` — sie bleibt `rotate_hold` für den Greifer,
weil Deckung/Zielen nur ohne gehaltenes Objekt wirken.

### Gefundene und behobene Bugs (alle durch den Test erzwungen)

1. **Takt-Gate verschluckt Tastendruck.** `is_action_just_pressed` ist nur
   im ersten Frame wahr. Lag die Abfrage hinter einem 0,15-s-Gate, wurde
   der Druck fast immer übersehen. Deckung und Zielwechsel fragen jetzt
   **jedes Frame**; nur die teuren Rays bleiben budgetiert.
2. **Deckungshöhe falsch herum getastet.** Von oben nach unten zu prüfen
   liefert bei einer 1-m-Mauer sofort „frei" und meldet 2,6 m Höhe. Jetzt
   von unten nach oben, höchste blockierte Stufe + 0,15 m.
3. **Nur auf Brusthöhe getastet übersieht niedrige Deckung.** Eine
   1,1-m-Mauer liegt unter dem 1,1-m-Tastpunkt. Es wird jetzt auf **zwei**
   Höhen getastet (1,1 m und 0,55 m).
4. **Erhaltungs-Check tastete über die Deckung hinweg.** Der „steht die
   Wand noch?"-Ray lief auf Brusthöhe und meldete bei niedriger Deckung
   sofort „zerstört". Tasthöhe ist jetzt `min(1,1; Höhe·0,6)`.
5. **Assist rastete sofort wieder auf den Toten ein.** Eine Leiche hat
   `collision_layer = 0`, der Sichtstrahl geht durch sie durch und liefert
   „frei". `_acquire` und `_cycle_target` prüfen jetzt `_alive()`.
6. **`_rebuild()` ohne offenes POI** crashte (`_current["name"]` auf leerem
   Dictionary). Der Kauf aktualisiert das Menü nur, wenn eines offen ist.

### Testgeometrie-Fehler (nicht Produktbugs, aber lehrreich)

* Anlehnen dreht den Blick **von der Wand weg**. Cover-to-Cover sucht in
  Blickrichtung — die zweite Wand muss also auf der **anderen** Seite
  liegen. Erste Testversion hatte sie hinter dem Rücken platziert.
* Teleport auf `y = 1,0` und sofort tasten legt den Tastpunkt auf 2,1 m —
  über jede niedrige Mauer. Test setzt jetzt `y = 0,05`.
* Der Zerstörungs-Check nach 14 Frames war zu früh: das Intervall
  betrug 0,3 s (18 Frames). Intervall auf 0,2 s gesenkt — das reagiert auch im Spiel schneller.

### Verifikation

```
godot --headless --path . res://tests/phase14_test.tscn   # 33 Checks, exit 0
```

**Voll-Regression P1–P14: 14/14 PASS**, je exit 0, **0 Errors / 0 Warnungen**.
Hauptszene `--quit-after 300`: exit 0, 0 Fehler.

Die drei wichtigsten Beweise:

* **Deckung wirkt physikalisch.** Ein Ray von hinter der Mauer trifft die
  Mauer, nicht den Spieler. Ein **Kontrollschuss** von der offenen Seite
  trifft den Spieler — sonst wäre der Test nichtig.
* **Zerstörte Deckung ist weg.** `carve` tötet 6 Zellen, der Erhaltungs-Ray
  findet keine Wand mehr, der Spieler steht frei (`Grund: zerstört`).
* **Bogen-Parität.** Alle 24 Vorschau-Punkte liegen auf
  `GrenadeLib.point_at` mit `launch_velocity` — Abweichung **0,000000 m**.

### Performance-Delta P13 → P14 (perf_probe, 280 Chunks)

| Kennzahl | P13 | P14 | Delta |
|---|---|---|---|
| Surfaces | 565 | 565 | **±0** |
| Dreiecke | 33.346 | 33.346 | **±0** |
| CollisionShapes | 347 | 347 | **±0** |
| RAM | 71,9 MB | 73,6 MB | +1,7 MB |
| Nodes | 1.842 | 1.861 | +19 |

Deckung und Ziel-Assist sind **Zustände, keine Objekte** — deshalb kosten
sie keine einzige Surface. Die Granate ist die einzige neue Geometrie und
existiert nur im Flug (max. 4, Schatten aus). Die Vorschau ist ein einziges
`ImmediateMesh`, das nur beim Halten sichtbar ist.

### Abweichungen vom Soll

* **Kein automatisches Deckungs-Snapping beim Laufen** (Gears klebt beim
  Anrempeln). Bewusst: `Q` ist explizit, sonst klebt der Spieler an jeder
  Hauswand beim normalen Gehen.
* **Keine Schulterkamera-Taste.** Der Peek-Versatz verschiebt den
  Schuss-Ursprung, die Kamera bleibt im bestehenden Ego-/Third-Person-Rig —
  ein zweites Kamera-Rig wäre Budget ohne Nutzen.
* **Abpraller-Normale ist vereinfacht** (`Vector3.UP` statt echter
  Kontaktfläche). Für ein Wurfgeschoss mit 2 Abprallern reicht das und
  spart die Kontakt-Auswertung pro Treffer.
