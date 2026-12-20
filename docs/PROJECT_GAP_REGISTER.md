# Projektweiter Lückenregister

Stand: nach PR #46 (Vollkarten-Achsen-Rebind, gerätebezogene Hotplug-Abbrüche sowie Achsen-Repeat-Schutz für Ausrüstung, Heilmittel, Gameplay und Menüs). Dieses Register ist der
Einstieg für systematische Restarbeit; es behauptet weder vollständige Spielreife noch GTA-Parität.
Umsetzung in kleinen, überprüfbaren Änderungen. Ein Punkt gilt erst als geschlossen, wenn
Implementierung, fokussierter Regressionstest und die jeweils nötige Laufzeit-/Hardware-QA
belegt sind.

## Verifizierte Basis

- Controller-Inkremente PR #12–#15, #17–#21 sowie #23–#34, #36, #38, #40, #42 und #44 sind in `main` gemerged; der offene PR #46 ergänzt Achsen-Rebind für die Vollkarten-Zentrierung und behandelt Controller-Trennungen am Waffen- sowie Utility-Rad gezielt nach dem auslösenden Gerät.
  PR #44 ignoriert Joypad-Achsen-Input, der sonst eine geöffnete Auftragsliste umschalten würde;
  Merge-Commit: `831f8f753fc5674d4c2e52f7fcfc64db5cc22c09`.
- Vollständiger Headless-Workflow auf PR-#44-Branch-Commit `8c140e8d`:
  [Run 48763834453](https://github.com/AndrexTheDev/Aggro-Berlin/actions/runs/48763834453)
  erfolgreich. Phase 11 (Auftragsmenü-Achsen-Rebind), `audit`, `validate`, `perf_probe` und
  `phase15_probe` bestanden.
- Vollständiger Headless-Workflow auf PR-#46-Commit `72c152d`:
  [Run 48770846862](https://github.com/AndrexTheDev/Aggro-Berlin/actions/runs/48770846862)
  erfolgreich; einschließlich Phase 11 (Vollkarten-Zentrierung per LT-Rebind), `audit`,
  `validate`, `perf_probe` und `phase15_probe`.
- Vollständiger Headless-Workflow auf PR-#46-Commit `573c862`:
  [Run 48774789907](https://github.com/AndrexTheDev/Aggro-Berlin/actions/runs/48774789907)
  erfolgreich; Phase 10 (Waffenrad-Hotplug-Regressionsfall), `audit`, `validate`, `perf_probe`
  und `phase15_probe` bestanden.
- Vollständiger Headless-Workflow auf PR-#46-Commit `cf62819`:
  [Run 48776122385](https://github.com/AndrexTheDev/Aggro-Berlin/actions/runs/48776122385)
  erfolgreich (30/30 Jobs); Phase 11 (Utility-Rad: Tastatur-/Fremdgeräte-Trennung bleibt offen,
  auslösendes Pad schließt), plus `audit`, `validate`, `perf_probe` und `phase15_probe`.
- Vollständiger Headless-Workflow auf PR-#46-Commit `7798120`:
  [Run 48777490212](https://github.com/AndrexTheDev/Aggro-Berlin/actions/runs/48777490212)
  erfolgreich (30/30 Jobs); Phase 11 umfasst jetzt auch den einmaligen Tabwechsel pro gehaltenem
  Achsen-Press im Pause-Menü und KiezFon (Repeat wird ignoriert, Neutralstellung setzt zurück).
- Vollständiger Headless-Workflow auf PR-#46-Commit `b29b7dd`:
  [Run 48778766112](https://github.com/AndrexTheDev/Aggro-Berlin/actions/runs/48778766112)
  erfolgreich (30/30 Jobs); Phase 3 prüft zusätzlich Werkbank-Achsen-Navigation mit unterdrücktem
  Repeat und erneutem Wechsel nach Neutralstellung.
- Vollständiger Headless-Workflow auf PR-#46-Commit `169683d`:
  [Run 48787500758](https://github.com/AndrexTheDev/Aggro-Berlin/actions/runs/48787500758)
  erfolgreich (30/30 Jobs); Phase 10 prüft, dass wiederholte Bewegungsereignisse einer gehaltenen
  Waffenrad-Achse die Auswahl nicht zurücksetzen.
- Vollständiger Headless-Workflow auf PR-#46-Commit `c8272b8`:
  [Run 48789785351](https://github.com/AndrexTheDev/Aggro-Berlin/actions/runs/48789785351)
  erfolgreich (30/30 Jobs); Phase 73 prüft Loot-Menü-Achsenwechsel mit ignoriertem Halte-Repeat
  und erneutem Navigieren nach Neutralstellung.
- Vollständiger Headless-Workflow auf PR-#46-Commit `704edea`:
  [Run 48791750775](https://github.com/AndrexTheDev/Aggro-Berlin/actions/runs/48791750775)
  erfolgreich (30/30 Jobs); Phase 2 erweitert den Achsen-Repeat-Vertrag auf eine diskrete
  Spieleraktion (Kamerawechsel: einmal pro Halt, erneut nach Neutralstellung).
- Vollständiger Headless-Workflow auf PR-#46-Commit `deddf88`:
  [Run 48795936092](https://github.com/AndrexTheDev/Aggro-Berlin/actions/runs/48795936092)
  erfolgreich (30/30 Jobs); Phase 68 prüft, dass ein gehaltenes Verband-Achsenereignis nicht
  mehrere Heilmittel verbraucht, Phase 82 prüft analog das Dual-Wield-Toggle. Beide erlauben
  ein erneutes Auslösen nach Neutralstellung. Eine separate Main-CI nach Merge ist nicht für
  jedes Branch-Push-Ergebnis impliziert.
- Vollständiger Headless-Workflow auf PR-#46-Commit `3aadcd7`:
  [Run 48905485303](https://github.com/AndrexTheDev/Aggro-Berlin/actions/runs/48905485303)
  erfolgreich (30/30 Jobs); Phase 3 prüft den Press-Latch des Physik-Greifers, Phase 69 den
  Vorratsverbrauch: jeweils einmal pro Achsenhalt und erneut nach Neutralstellung.
- Vollständiger Headless-Workflow auf PR-#46-Commit `9f2333c`:
  [Run 48908275785](https://github.com/AndrexTheDev/Aggro-Berlin/actions/runs/48908275785)
  erfolgreich (30/30 Jobs); Phase 84 prüft Lasso-Toggle einmal pro Achsenhalt und erneute
  Reaktion nach Neutralstellung.
- Vollständiger Headless-Workflow auf PR-#46-Commit `3602a52`:
  [Run 48908906685](https://github.com/AndrexTheDev/Aggro-Berlin/actions/runs/48908906685)
  erfolgreich (30/30 Jobs); Phase 86 prüft Senderwechsel über Achse: einmal pro Halt, erneut
  nach Neutralstellung.
- Vollständiger Headless-Workflow auf PR-#46-Commit `a1d4de6`:
  [Run 48910214176](https://github.com/AndrexTheDev/Aggro-Berlin/actions/runs/48910214176)
  erfolgreich (30/30 Jobs); Phase 16 prüft den Bus-Kamerawechsel einmal pro Achsenhalt und
  erneut nach Neutralstellung.
- Vollständiger Headless-Workflow auf PR-#46-Commit `dd95552`:
  [Run 49001721131](https://github.com/AndrexTheDev/Aggro-Berlin/actions/runs/49001721131)
  erfolgreich (30/30 Jobs); Phase 10 prüft, dass gehaltene Rekrutierungsachsen keinen zweiten
  Toggle auslösen und nach Neutralstellung erneut funktionieren. Eine separate Main-CI nach
  Merge ist nicht impliziert.
- Vollständiger Headless-Workflow auf Commit `7bdccbe`:
  [Run 49037017869](https://github.com/AndrexTheDev/Aggro-Berlin/actions/runs/49037017869)
  erfolgreich (30/30 Jobs); Phase 93 ergänzt deterministische Grip-Multiplikator-Regressionen
  für Klarwetter, Regen, Sturm und Intensitätsbegrenzung. Das belegt weder manuelles
  Fahrgefühl noch Sicht- oder Zielhardware-QA.
- Vollständiger Headless-Workflow auf Commit `2732fec`:
  [Run 49043804991](https://github.com/AndrexTheDev/Aggro-Berlin/actions/runs/49043804991)
  erfolgreich; alle 43 ausführbaren Jobs bestanden, der optionale Renderer-Capture-Job wurde
  übersprungen. Phase 8 prüft die geordnete Drei-Halt-Kurierroute samt gespeichertem
  Zwischenfortschritt; Phase 71 prüft aktualisierte Katalog- und KiezFon-Zahlen.
- Vollständiger Headless-Workflow auf Commit `3ffdc90`:
  [Run 49045698690](https://github.com/AndrexTheDev/Aggro-Berlin/actions/runs/49045698690)
  erfolgreich; alle 43 ausführbaren Jobs bestanden, der optionale Renderer-Capture-Job wurde
  übersprungen. Phase 93 prüft nun auch tatsächlich berechneten Nassgrip an einem KI-Fahrzeug
  inklusive beschädigtem Reifen; Sicht- und Zielhardware-QA bleiben offen.
- Vollständiger Headless-Workflow auf Commit `bae1f2e`:
  [Run 49046334076](https://github.com/AndrexTheDev/Aggro-Berlin/actions/runs/49046334076)
  erfolgreich; alle 43 ausführbaren Jobs bestanden, ein optionaler Renderer-Capture-Job wurde
  übersprungen. Phase 8 prüft, dass ein angenommener Folgeauftrag die aktive Kurierroute nicht
  ersetzt und die Missionsauswahl im Menü währenddessen gesperrt bleibt.
- Vollständiger Headless-Workflow auf Commit `3bfb92a`:
  [Run 49046855188](https://github.com/AndrexTheDev/Aggro-Berlin/actions/runs/49046855188)
  erfolgreich; alle 43 ausführbaren Jobs bestanden, der optionale Renderer-Capture-Job wurde
  übersprungen. Phase 75 prüft nun außerdem die Zuordnung zwischen leichtem Ortstreffer,
  kräftigem Nahkampf-Stagger und Nicht-Nahkampfschaden.
- Vollständiger Headless-Workflow auf Commit `1a62925`:
  [Run 49048766553](https://github.com/AndrexTheDev/Aggro-Berlin/actions/runs/49048766553)
  erfolgreich; alle 43 ausführbaren Jobs bestanden, der optionale Renderer-Capture-Job wurde
  übersprungen. Phase 76 prüft den verzögerten Schlag als Treffer-Pending: derselbe Gegner
  behält ihn, Zielwechsel und Brawl-Abbruch verwerfen ihn, ohne Gesundheit abzuziehen.
- Vollständiger Headless-Workflow auf Commit `ad1c53a`:
  [Run 49054216465](https://github.com/AndrexTheDev/Aggro-Berlin/actions/runs/49054216465)
  erfolgreich; alle 43 ausführbaren Jobs bestanden, der optionale Renderer-Capture-Job wurde
  übersprungen. Phase 76 prüft nun auch Pending-Treffer-Bereinigung bei Spielerprovokation,
  Tod, Fahrzeugeinstieg und Pool-Reuse; der Provokationsfall darf dem Ziel keinen Schaden zufügen.
- Vollständiger Headless-Workflow auf Commit `c92c4ea`:
  [Run 49055605251](https://github.com/AndrexTheDev/Aggro-Berlin/actions/runs/49055605251)
  erfolgreich; 43 Test-/Audit-/Validierungsjobs bestanden, einer optionaler Renderer-Capture
  wurde übersprungen. Phase 96 prüft blockierte und freie Sichtlinien bei NPC-Gesten.
- Vollständiger Headless-Workflow auf Commit `4dcc7fc`:
  [Run 49093131701](https://github.com/AndrexTheDev/Aggro-Berlin/actions/runs/49093131701)
  erfolgreich; alle 43 ausführbaren Jobs bestanden, der optionale Renderer-Capture-Job wurde
  übersprungen. Phase 96 prüft Erstwarnung, Cooldown, Eskalation beim zweiten Insult binnen
  zwölf Sekunden, Ablauf des Fensters und ausbleibenden direkten Schaden/Wanted-Zuwachs.
- Vollständiger Headless-Workflow auf Commit `6516a9d`:
  [Run 49125560830](https://github.com/AndrexTheDev/Aggro-Berlin/actions/runs/49125560830)
  erfolgreich; alle 43 ausführbaren Jobs bestanden, der optionale Renderer-Capture-Job wurde
  übersprungen. Phase 96 prüft jetzt auch den ruhigen Ton bei niedrigem Persönlichkeitsstolz
  und die deutlich empörte Antwort beim hochmütigen Späti-Besitzer.
- Vollständiger Headless-Workflow auf Commit `62815f1`:
  [Run 49130749424](https://github.com/AndrexTheDev/Aggro-Berlin/actions/runs/49130749424)
  erfolgreich; alle 43 ausführbaren Jobs bestanden, der optionale Renderer-Capture-Job wurde
  übersprungen. Phase 96 prüft, dass Panik- und Kampfzustände Gesten ohne Zustandswechsel,
  Eskalationszähler oder Cooldown-Verbrauch ignorieren.
- Tests belegen deterministische Verträge und Script-Load, nicht automatisch Bildqualität,
  echtes Controllerverhalten, Audioeindruck oder Zielhardware-Performance; manuelle Prüfungen
  bleiben in den jeweiligen Lücken explizit offen.

## Offene Punkte (priorisiert)

| ID | Bereich | Befund / Abnahmekriterium | Status |
|---|---|---|---|
| G1 | Welt-/Spielumfang | Online-Koop ist nicht implementiert. Vor Features fehlen Autorität, Sessions, Replikation, Join/Reconnect, Hostverlust, Konfliktauflösung, Security- und Netzwerkbudgets. Erst einen separaten Zwei-Client-Vertical-Slice samt Latenz-/Verlusttests liefern. | Offen, großer Architekturblock; `ROADMAP_WORLD_SYSTEMS.md` Phase 94 |
| G2 | Zielhardware / Performance | 60-FPS-/8-GB-iGPU-Ziel ist ein Projektgesetz, aber headless-Metriken ersetzen kein reproduzierbares Profil auf Zielgerät. Profile NPC-Animation, Chunk-Streaming, Wetter, Audio, Fahrzeuge und Renderer in klaren Szenarien; Grenzwerte und Messmethode festhalten. | Offen; Teilmessungen/`perf_probe` vorhanden |
| G3 | Sichtprüfung | Kamera, Ego-Viewmodel, Hauben-Rutschen, Cockpits, Schäden an Reifen/Glas, NPC-Übergänge und kleine HUD-/Kartenlayouts brauchen Sicht-/Clipping-QA in GL Compatibility. Für Phase 91 existiert ein Renderer-Capture-Artefakt; Resultat ist nicht gleich visuell abgenommen. | Teilweise offen; `PHASE97_CAMERA_ANIMATION_VEHICLE_SYSTEMS_PLAN.md`, `SCREENSHOT_RENDERING.md` |
| G4 | Controller-Parität | Kernbelegung, Sticks, Utility-Wheel und viele Fokuspfade sind implementiert und synthetisch geprüft. Generischer Joypad-Button-/Axis-Capture, versionierte Persistenz/Reset und eine fokussierbare Pause-Menü-Rebind-Oberfläche sind ergänzt. Die Remap-Auswahl umfasst alle 60 Gameplay-InputMap-Aktionen und warnt bei exakten Joypad-Konflikten. Fest codierte Werkbank-Tasten sowie Verband-/Schmerzmittel-/Vorrat-Eingaben sind rebindbare InputMap-Aktionen; die Werkbank unterstützt D-Pad/`ui_*`-Navigation, Bestätigen/Abbruch und Inspektion per rechtem Stick; diskrete, achsengebundene Werkbank-Aktionen wiederholen nicht bis zur Neutralstellung (Phase 3); diskrete Spieleraktionen (Kamera, Geste, Tritt, Sprung, Ducken) nutzen denselben Achsen-Press-Latch; Kamera-Repeat ist in Phase 2 geprüft; Heilmittel-, Vorrats- und Beidhändigkeits-Aktionen werden bei Achsen-Halte-Repeat ebenfalls einmalig ausgelöst (Phasen 68/69/82); Control-Hinweise lesen aktuelle Joypad-Belegungen; Gameplay-HUD erhält eine ergänzende, dynamische Controllerzeile neben Tastaturkürzeln; die Auftragsliste zeigt ebenfalls aktuelle Pad-Aktionen für Öffnen, Abbrechen und Auswählen neben Tastaturhinweisen; der Kleiderschrank setzt Startfokus und zeigt dynamische Pad-Hinweise für Abbrechen/Auswählen, mit Phase-70-Rebind-Regression; Kiez-Customs setzt Startfokus und aktualisiert dynamische Accept-/Cancel-Prompts, mit Phase-11-Rebind-Regression; der Story-Kapitelhinweis für neue Aufträge zeigt neben `P` die aktuelle KiezFon-Joypad-Belegung und ist in Phase 11 mit temporärem Rebind geprüft; Grafikregler sind per Controller fokussierbar, der Scrollbereich folgt dem Fokus; Phase 78 prüft Fokusmodi und Scrollvertrag; der KiezFon- und Pause-Menü-Hinweis nutzt die aktuellen Belegungen für Tabwechsel/Schließen; die Pause-Tabnavigation akzeptiert Joypad-Achsen mit einmaligem Tabwechsel pro Achsen-Press, unterdrückt Halte-Repeat bis zur Neutralstellung und ist in Phase 11 regressionsgeprüft; die KiezFon-Tabnavigation nutzt denselben Achsen-Press-Latch, ebenfalls in Phase 11 geprüft; das Auftragsmenü ignoriert bei geöffnetem Zustand erneute Joypad-Achsen-Toggles und bleibt für Navigation offen, geprüft in Phase 11; das Waffenrad startet bei einer Achsenbelegung im Controller-Modus, behält beim Halten die Auswahl trotz wiederholter Achsenereignisse und schließt bei Abzug genau dieses Controllers ohne ungewolltes Ausrüsten (Phase 10); das Utility-Radial zeigt Öffnen, Auswahlachsen, Bestätigung und Abbruch dynamisch an und schließt bei Hotplug nur auf Trennung seines öffnenden oder übernehmenden Controllers; Tastatur- und Fremdgerätefälle sind in Phase 11 regressionsgeprüft. Die Vollkarte pannt über `ui_*`, zoomt über `aim`/`throw`, zentriert über `interact` (Joypad-Taste oder Achsen-Rebind; in Phase 11 per LT geprüft) und schließt über `ui_cancel`; ihre Anzeige folgt den aktuellen Joypad-Bindings. Das Loot-Menü unterstützt D-Pad-Stack-/Rasterwechsel, A-Autotransfer, Y-Zielzellenmodus, D-Pad-Platzierung mit A, X/R-Drehung sowie B-Abbruch; Koordinatentreue, blockierte Ziele und rebinding-aktualisierte Textprompts sind in Phase 73 headless geprüft; gehaltene Joypad-Achsen wiederholen diskrete Raster-/Auswahlbewegungen nicht bis zur Neutralstellung. Der Physik-Greifer nutzt denselben Press-Latch für Greifen, Werfen und Distanzschritte; Phase 3 prüft Achsenhalt und erneute Auslösung nach Neutralstellung. Das Lasso-Toggle ist ebenfalls gegen Achsen-Halte-Repeat geschützt (Phase 84 prüft einmal pro Halt sowie Neutral/Repress); Radio-Senderwechsel und Bus-Kamerawechsel verhalten sich genauso (Phasen 86/16); die Gang-Rekrutierung toggelt bei Achsenhalt nicht mehrfach und erlaubt Neutral/Repress (Phase 10). Globale visuelle Glyphen, weitere mausbasierte Menüs, vollständige Konflikt-/Chord-Matrix, Hotplug-Randfälle sowie reale Xbox-360-/One-Eingabe- und Usability-QA bleiben offen. | In Arbeit; `PHASE98_CONTROLLER_SUPPORT_PLAN.md` und `ROADMAP_WORLD_SYSTEMS.md` |
| G5 | NPC-Animation | Hysterese, Pose-/Clip-Bibliothek und Capture-Pipeline sind abgesichert; Phase 91 ergänzt außerdem den getesteten Pool-Reset des Locomotion-Modus (Run → Reset → Idle, Godot 4.7.2 Run `50671882108`, Commit `597e3d4`). Start/Stop-Qualität, Kurven/Strafe/Steigung, Fußkontakt, Look-at, Interaktionsübergänge und CPU bei repräsentativer NPC-Zahl brauchen weitere visuelle und Budget-Abnahme. | Teilweise offen; `ROADMAP_WORLD_SYSTEMS.md` Phase 91 |
| G6 | Wetter / Akustik | Der geglättete Regenblend beeinflusst jetzt den Reifengrip von Spieler-, Verkehrs- und Polizeifahrzeugen (maximal 25 % Grip-Verlust); Phase 93 prüft Multiplikator, Radreibungswert und Mindestgrenze. Nasse Materialien, Wind, Blitz/Audio und weitere wetterabhängige Akteure sind offen. Werkstatt-Akustik braucht Hörvergleich, Low-Spec-Profiling und weitere ausschließlich geometrisch begründete Innenraumzonen. | Teilweise offen; Phasen 93/95 |
| G7 | Spielinhalte aus Ausbauauftrag | Ein neuer dreiteiliger Kurierauftrag in Mitte nutzt jetzt geordnete Haltepunkte und persistiert den Routenfortschritt; aktive Aufträge werden nicht mehr stillschweigend durch andere ersetzt. Kräftige Nahkampftreffer spielen jetzt eine Full-Body-Stagger-Reaktion; NPC-Brawls verwerfen verzögerte Treffer bei Abbruch, Zielwechsel, Spielerprovokation, Tod/Fahrzeugeinstieg und NPC-Pool-Reuse. Kombinierte Trefferfolgen, Block/Ausweichen, eingebettete Nebenmissionen/Geiselnahme, Substanzkatalog/Policies und Tierwelt/Brandenburg-Ökologie bleiben offen. Recht/Lizenz, vorhandene Missions-/NPC-Architektur, deterministisches Streaming und Budget sind Akzeptanzbedingungen. | Offen/teilweise; Phase 75/76-Reaktionsregressionen, Phase 8-Route-Regression, `REQUESTED_WORLD_EXPANSION_ROADMAP.md` |
| G8 | Blender-Assets | Die ersten deterministischen Flugzeug-, Straßenmöbel- und Fassaden-Batches bestehen strukturelle Blender-/Godot-Importtests, sind laut Inventar aber Review-Artefakte und nicht in Gameplay integriert. Lizenz-/Credit-, Bounds-, Pivot-, Import-, Laufzeit- und menschliche Sichtprüfung je Modellfamilie abschließen, bevor sie als fertige Spielassets gelten. | Prototypen vorhanden; `PROCEDURAL_3D_MIGRATION_INVENTORY.md` |
| G9 | Doku-Konsistenz | Ältere README-Statusblöcke und Phasenpläne enthalten datierte Momentaufnahmen, die jüngerem Code/CI widersprechen können. Status nur mit Commit/Run belegen; historische Einträge nicht als aktuelle offene Arbeit lesen. | Laufend; bei jedem abgeschlossenen Inkrement mitpflegen |
| G10 | Jolt-Prop-Platzierung | `PhysicsValidator.validate_prop_placement()` und eine serielle Zwei-Physics-Frame-Post-Sync-Queue für Phase-90-Features sowie markierte LOD0/1-MultiMesh-Vegetation sind implementiert. `phase110_test` deckt Ebene, Bordstein, Steigung einschließlich Natur-Ausrichtung, Body-/Area-Overlap, Vegetations-Snap sowie Ruine, Wrack und Baumhaus mit Straßen-/Oberflächen-Ausrichtung ab; CI-Slice `an` samt LOD0/1-Audit-Eligibility bestand in Godot 4.7.2 Run `49730252757` auf `b29404c`. Andere Props und Sichtprüfung bleiben offen. | Implementiert, Laufzeit-CI bestätigt; Sichtprüfung offen; `VALIDATION.md`, `tests/phase110_test.gd` |

## Arbeitsreihenfolge

1. Dieses Register und die jeweilige Roadmap synchron halten; zuerst den aktuellen, konkreten
   Befund samt reproduzierbarem Test bestätigen.
2. Kleine, lokal schließbare Funktionslücken mit Tests systemübergreifend angehen; Arbeit
   zwischen Gameplay, Welt, Content, UI/Controller und Qualität balancieren, statt viele
   aufeinanderfolgende Inkremente auf nur ein Teilsystem zu konzentrieren.
3. Parallel Renderer-Captures/Screenshots und reproduzierbare Performance-Probes verwenden;
   offene manuelle Prüfungen bleiben als solche gekennzeichnet.
4. Content-Expansion in den vorhandenen Missions-, Intox-, Faction- und Streaming-Systemen
   inkrementell ausführen; keine parallelen Autoritäten oder ungeprüften Assets.
5. Koop als eigenes Design-/Architekturprojekt behandeln. Nicht als „fertig“ zählen, solange
   kein echter Zwei-Client-Lauf und keine Disconnect-/Security-/Budget-Abnahme existieren.

## Definition „geschlossen“

- Ein klarer Scope und Ablehnungs-/Abbruchpfade sind dokumentiert.
- Fokus-Headless-Test und vollständiger CI-Workflow bestehen.
- Falls Darstellung, Eingabegefühl, Audio oder Budget betroffen sind: Renderer-/Geräte-/Ziel-
  hardware-Nachweis ist zusätzlich vorhanden; ansonsten steht der Rest ausdrücklich offen.
- Credits/Lizenzen, Saves, Streaming-Cleanup und Kompatibilität sind passend geprüft.
- Roadmap und README nennen den tatsächlichen Status samt Prüfbeleg.
