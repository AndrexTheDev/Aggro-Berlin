# Phase 98 — vollständige Xbox-Gamepad-Unterstützung (Plan)

## Ziel

Das gesamte Spiel einschließlich Fahrzeugen, Karte, Waffenrad, KiezFon, Einstellungen,
Loot-/Inventar- und Interaktionsmenüs bequem mit einem Xbox-360- oder Xbox-One-Controller
spielbar machen. Das Layout soll die Zustandswechsel und die klare Belegung eines modernen
Open-World-Spiels wie GTA V als Bedienungsreferenz nutzen, aber eigene, konfliktfreie
Belegungen erhalten. Maus/Tastatur bleiben vollständig unterstützt.

Diese Phase plant **volle** Xbox-Controller-Unterstützung. Ein erster, begrenzter Core-Mapping-
Inkrement ist inzwischen implementiert; die vollständige Unterstützung ist ausdrücklich nicht
abgeschlossen.

## Systematische Bestandsaufnahme

- Baseline-Audit: 40 InputMap-Aktionen und keine expliziten Joypad-Events; bestehende Buttons
  waren Maus-Buttons (etwa Aim/Throw/Greifen), keine Gamepad-Tasten. **Erster Code-Inkrement:**
  `move_forward/back/left/right` nutzen die vier linken Stickrichtungen; LT/RT sind `aim`/
  `throw`; die Core-Buttons (A/B/X/Y, View/Menu, L3/R3, LB/RB, D-Pad hoch/links/rechts) sind
  für Spielaktion und `ui_accept`/`ui_cancel` eingebunden. Alle Events verwenden Gerät `-1`
  (bekanntes standardisiertes Layout), Tastatur-/Mausbelegungen bleiben erhalten. Zusätzlich
  steuert der rechte Stick nun On-Foot-Kamera und gehaltenes Waffenrad (LB halten, Stick
  wählt, Loslassen rüstet aus); die Kamera nutzt eigene Drehgeschwindigkeit und gemeinsame
  Y-Invert-Option. Die Controller-Kameraempfindlichkeit ist in Pause > Einstellungen separat
  zwischen 0,25 und 3,0 einstellbar und wird im Spielstand persistiert. `phase10_test`/`phase11_test` decken Waffenrad-/Kamerapfade, Axis-/Button-
  Events und Keyboard-/Mouse-Regression ab. `ui_cancel` schließt jetzt auch Pause/Werkbank/Schnellreise/
  Cutscene über den zuständigen Besitzer; Telefon/Karte/Tuning/Missionsmenü verarbeiten Cancel
  selbst. KiezFon, Pause und Missionsmenü erhalten jetzt Startfokus; LB/RB wechseln KiezFon-
  und Pausetabs; KiezFon- und Pause-Menü-Hinweise aktualisieren ihre Tab-/Schließenlabels nach
  Rebinding. Phase 11 prüft nun auch das dynamische Pause-Tablabel mit temporärer Neubelegung.
  Fahrzeugkameras sind jetzt source-seitig mit Right-Stick-Look ergänzt; der vollständige
  Headless-Workflow inkl. Vehicle-Phasen ist auf dem aktuellen Branch-Head erfolgreich. Der
  Utility-Radial hat erste Foot-/Fahrzeugkontexte, aber
  seltene Trail-/Status-/Inventaraktionen, unbekannte Geräte-Rebinding und Fokuspfade übriger
  Menüs bleiben offen.
- Beim Baseline-Audit waren `ui_accept` (Enter/Keypad-Enter/Space) und `ui_cancel` (Esc)
  projektseitig ohne Joypad; A/B sind ergänzt und die Tastatur-Events bleiben erhalten.
  Godot-4.7.2-Quelle `core/input/input_map.cpp` bestätigt: unveränderte
  `ui_left/right/up/down` besitzen Pfeiltasten, D-Pad und linken Stick; `ui_select` besitzt
  Y/Space; `ui_focus_next/prev` nur Tab/Shift-Tab. Startfokus und Remap-Durchlauf sind für
  Pause/KiezFon/Missionsmenü getestet; Loot besitzt zusätzlich eine Stack-/Bereichsauswahl.
  Vollständige Fokus- und Bedienpfade für alle verschachtelten Menüs/Slider bleiben offen.
- **Aktueller InputMap-Stand:** `project.godot` deklariert 63 Aktionen. Die Remap-Auswahl
  umfasst alle 60 spielrelevanten Gameplay-Aktionen; native `ui_*`-Navigation und Debug-
  Aktion `perf_hud` bleiben ausgeschlossen. Die 14 Werkbank-Aktionen plus drei Verbrauchs-
  Aktionen ergänzen die zuvor erfassten Bewegungs-, Kampf-, Kamera- und Fahrzeugaktionen.
  Phase 11 prüft Umfang und UI-Auswahl; die vollständige Konfliktmatrix über Kontexte bleibt offen.
- Call-site-Stichprobe bestätigt bereits relevante Mehrfachverwendungen: `throw` wird für
  Wurfobjekt, Feuerwehr-Sprühstrahl, Abschleppwinde und weitere Fahrzeugaktionen gelesen;
  `interact` deckt Greifen, Ein-/Aussteigen, Transit und zufällige Events ab; `sprint`,
  `crouch`, `cover` und `target_switch` werden auch als Flugzeug-/Helikoptersteuerung
  interpretiert. `aim` und `rotate_hold` sind momentan beide rechte Maustaste. Eine einzelne
  globale Bindetabelle reicht daher nicht: Zustandspriorität und Doppel-Auslösung müssen in
  allen Event-Listenern geprüft werden, bevor dieselbe Gamepad-Taste mehreren Aktionen
  zugewiesen wird.
- Erste konkrete Kontextprüfung fand zwei Fehlerquellen: `PlayerController._physics_process`
  fror nur Werkbank/Missions-/Reisemenü/Waffenrad/Transit ein, obwohl `Game.input_blocked()`
  zusätzlich Telefon, Karte, Tuning und Cutscene umfasst; kontinuierliche Bewegungsaktionen
  konnten dadurch hinter UI weiterlaufen. Das wurde auf den zentralen Blocker vereinheitlicht
  und ein Phase-11-Regressionscheck hinzugefügt. `KiezPhone` pollte `phone` global in `_process`,
  wodurch eine spätere D-Pad-Richtungsbelegung während des offenen Telefons dessen Schließen
  auslösen könnte; Open/Keyboard-Toggle läuft nun über `_unhandled_input`, Richtungs-Gamepad-
  Events schließen das Telefon nicht, `ui_cancel` schließt es. Das Missionsmenü akzeptiert
  ebenfalls `ui_cancel` und lässt Joypad-Richtungsereignisse im geöffneten Menü navigieren.
  Diese Pfade sind im aktuellen vollständigen Godot-Headless-Workflow enthalten und bestanden.
- Die Eingabe-Audit-Runde fand zuerst Funktionen außerhalb der damaligen InputMap. Werkbank-
  Aktionen sind inzwischen als 14 rebindbare Aktionen erfasst; D-Pad/A/B und rechter Stick
  decken Slot-/Modulnavigation, Bestätigung, Abbruch und Inspektion ab. Aktivierungs-Hinweis und
  Werkbank-HUD lesen jetzt zusätzlich aktuelle Joypad-Belegungen für Crafting, Exit, Tuning,
  Zerlegung, Manipulator, Module und optional remappte Slots. Die Gameplay-HUD-Legende behält
  ihre Tastaturkürzel und ergänzt aktuelle Joypad-Belegungen für Bewegung, Sprint, Springen,
  Interaktion, Zielen/Werfen, Waffenrad und Pause; Phase 11 prüft ein geändertes Jump-Binding.
  Verband, Schmerzmittel
  und Vorrat sind nun ebenfalls rebindbare InputMap-Aktionen (`N`, `B`, `M`), statt mit
  Alkohol/Zündung/Lasso auf T/Z/I zu kollidieren. `M` ist bewusst kontextabhängig: in der
  Werkbank baut es den Manipulator, außerhalb davon nimmt es eine Substanz aus dem Vorrat; die
  Werkbank blockiert die normale Spielereingabe. Loot-Stack-Drehen ist nun über X/R und den
  vorhandenen `reload`-Actionpfad erreichbar; Maus-Drag-and-drop bleibt unverändert, zielgenaues
  Controller-Platzieren ist ergänzt und headless-regressionstestet.
  F5/F9 in `game.gd` sind Save-/Load-
  Debugfunktionen und bleiben separat als Debug-only bewertet.
- Direkte Mauspfade bleiben bei Spieler-/Fahrzeug-/Werkbank-Look, Karten-Ziehen/Scrollen und
  Loot-Grid-Drag-and-drop. Die Karte besitzt Stick-/Trigger-Navigation; das Loot-Menü nutzt
  jetzt `ui_*`, `interact` und `reload` für Stack-Auswahl, Inventarwechsel, Transfer,
  Benutzen, Drehen und Abbruch. Der `interact`-Pfad startet nun auch freies Zell-Platzieren:
  D-Pad bewegt die Zielvorschau, A legt exakt ab, X/R dreht, B bricht ab. Loot-Hinweise lesen
  die aktuellen Joypad-Belegungen für diese Aktionen und aktualisieren sich bei Rebinding;
  visuelle Button-Glyphen für die übrigen HUDs/Menüs fehlen weiter. `transfer_at` und Phase 73
  decken Koordinatentreue/Blockaden synthetisch ab; Hardware-/Usability-QA und weitere
  mausbasierte Menüs bleiben offen.
- Der Fokus-Audit hat seither konkrete Pfade ergänzt: Pause-Tabs/Rebind-Steuerung, Startfokus
  im KiezFon und Missionsmenü, Kartenfokus sowie das eigene Loot-Grid-Stackhighlight. Das
  Auftragsmenü zeigt Tastaturhinweise weiter an und aktualisiert Öffnen/Schließen/Auswählen
  anhand der aktuellen Joypad-Belegungen; Phase 11 prüft eine temporäre Rebind-Änderung. Der
  Kleiderschrank setzt beim Öffnen einen Button-Fokus und zeigt dynamische Abbrechen-/Auswählen-
  Hinweise neben Tastaturkürzeln; Phase 70 prüft Fokus, Rebinding und Wiederherstellung. Das
  Kiez-Customs-Tuningmenü fokussiert ebenfalls eine Kaufaktion und aktualisiert die aktuellen
  Accept-/Cancel-Hinweise; Phase 11 prüft Rebinding und Eingabe-Wiederherstellung. Phase 11 und
  Phase 73 decken die übrigen genannten Ausschnitte headless ab. Buttons bleiben über Godots `FOCUS_ALL`
  grundsätzlich navigierbar; Panels/Labels nicht. Vollständige Rundläufe durch verschachtelte
  Listen, alle Tabs/Slider, Fensterwechsel und jedes dynamische Menü brauchen weiterhin
  End-to-End- und manuelle Controller-Prüfung.
- Spielerbewegung und On-Foot-Kamera verwenden nun zusätzlich linken/rechten Stick; gehaltenes
  Waffenrad wählt mit dem rechten Stick. Vollkarte kann bei Fokus mit linkem Stick/D-Pad verschoben,
  LT/RT gezoomt und mit Y zentriert werden; Öffnen der Schnellkarte setzt Kartenfokus. Synthetische
  Phase-11-Prüfungen decken Panning/Zoom und den gemeinsamen VehicleCameraLook-Helfer synthetisch
  ab. Der rechte Stick ist nun auch in Auto/SUV/Truck, Motorrad, Tram, Boot, Flugzeug und Heli an
  deren eigenen Kamera-Rigs angeschlossen; der Panzer nutzt denselben Look-Speed separat für seine
  vorhandene Maus-/Turmkamera und hat in Phase 22 einen synthetischen Axis-Aktions-Test. Der
  vollständige Branch-Workflow auf `b5b8259` bestand ([Run 48485498437](https://github.com/AndrexTheDev/Aggro-Berlin/actions/runs/48485498437)); physische Eingabe und
  Komfort müssen auf echten Geräten separat geprüft werden. `GamepadService` erkennt zuletzt
  verwendete Eingabequelle, verbundene Geräte, Joypad-Name/GUID
  und Godots Known-Layout-Status; tatsächliches Hotplug bleibt hardwareseitig ungetestet.
  Controller-Glyphen, unbekannte Geräte-Rebinding und Xbox-360-/One-Hardwareprüfung stehen aus.
- Ergänzender Fahrzeug-Kamera-Audit (Quellpfade `scripts/vehicle/sandbox_*.gd`):
  | Klasse | Aktueller Kamerapfad | Fehlende Controllerfähigkeit / Randbedingung |
  |---|---|---|
  | Auto/SUV/Truck (`sandbox_vehicle.gd`) | Yaw-Rig am bisherigen Look-Ziel; rechter Stick dreht die Verfolgerkamera | synthetisch über gemeinsamen Helfer abgedeckt; Godot-Laufzeit/Hardware offen |
  | Motorrad (`sandbox_bike.gd`) | Yaw-Rig am bisherigen Look-Ziel; rechter Stick dreht die Verfolgerkamera | synthetisch über gemeinsamen Helfer abgedeckt; Godot-Laufzeit/Hardware offen |
  | Tram (`sandbox_tram.gd`) | erhöhtes Yaw-Rig am bisherigen Look-Ziel; rechter Stick dreht die Verfolgerkamera | synthetisch über gemeinsamen Helfer abgedeckt; Godot-Laufzeit/Hardware offen |
  | Boot (`sandbox_boat.gd`) | Rig am Helm/Steuerstand; rechter Stick schwenkt Blick, ohne Sitzposition zu versetzen | synthetisch über gemeinsamen Helfer abgedeckt; Godot-Laufzeit/Hardware offen |
  | Panzer (`sandbox_tank.gd`) | Maus plus rechter Stick drehen `_cam_mount`-Yaw und Kamera-Pitch; Geschützturm folgt Kamera | Phase-22-Synthetik-Test; Godot-Laufzeit/Hardware offen |
  | Flugzeug/Helikopter (`sandbox_plane.gd`, `sandbox_heli.gd`) | Yaw-Rig am Fahrzeug; rechter Stick ändert Blick, getrennt von linker Flugsteuerung | synthetisch über gemeinsamen Helfer abgedeckt; Godot-Laufzeit/Hardware offen |
  Alle Fahrzeuge besitzen getrennte Eintritts-/Ausstiegs- und Kamerawiederherstellungspfade; die
  generische `sandbox_vehicle`-Abdeckung schließt Spezialklassen nicht automatisch ein. Ein
  gemeinsamer `VehicleCameraLook` kapselt nun die auf Actions basierende Sticklogik und Yaw/Pitch-
  Grenzen, ohne Fahrzeugsteuerung oder Einstiegspfade zusammenzulegen. Die Workspace-Änderungen
  bestehen den aktuellen Godot-Headless-Workflow; nächste Schritte sind physischer Komforttest,
  Utility-Radial-Aktionen und weitere mausfreie Menüs statt eines riskanten Rig-Großumbaus.
- Die Bestandsbelegung ist dicht (u. a. `F` tritt/Fallschirmkontext, `G` Crew,
  `P` Telefon, `N` Karte, `Tab` Waffenrad). Controllerbelegungen sollten deshalb als
  eigene, remappbare Aktionen mit expliziten On-Foot-, Fahrzeug- und Menü-Kontexten
  eingeführt werden, statt Tasten ungeprüft doppelt zu belegen.

## Recherche und Lizenzentscheidung

Die Recherche wurde gegen die offizielle Godot-4.7.2-Stable-Dokumentation und den zugehörigen
Quellbaum durchgeführt:

- [`InputEventJoypadButton`](https://github.com/godotengine/godot/blob/4.7.2-stable/doc/classes/InputEventJoypadButton.xml)
  modelliert Gamepad-Tastendrücke/-freigaben über einen `JoyButton`-Index.
- [`InputEventJoypadMotion`](https://github.com/godotengine/godot/blob/4.7.2-stable/doc/classes/InputEventJoypadMotion.xml)
  modelliert Achsenwerte im Bereich −1 bis +1. Godots Quell-Enum
  [`JoyAxis`/`JoyButton`](https://github.com/godotengine/godot/blob/4.7.2-stable/core/input/input_enums.h)
  definiert standardisierte Achsen (LS X/Y, RS X/Y, LT/RT) und Tasten (A/B/X/Y, Back/Start,
  Sticks, Bumper, D-Pad); konkrete GUID-/Treiberzuordnung bleibt plattformabhängig.
- [`Input`](https://github.com/godotengine/godot/blob/4.7.2-stable/doc/classes/Input.xml)
  liefert verbundene Geräte, Namen/GUIDs, `is_joy_known()` sowie das Signal
  `joy_connection_changed`. Unbekannte Geräte sind laut API nicht verpflichtet, die
  standardisierten Button-/Axis-Indizes einzuhalten; der Plan verlangt daher Remapping statt
  blindem Vertrauen in XInput-/SDL-IDs.
- [`InputMap`](https://github.com/godotengine/godot/blob/4.7.2-stable/doc/classes/InputMap.xml)
  erlaubt Aktionen und Laufzeitbelegungen über `action_add_event()` bzw. das Lesen der
  Aktions-Events. Die effektiven unveränderten UI-Defaults wurden zusätzlich in Godots
  [`input_map.cpp`](https://github.com/godotengine/godot/blob/4.7.2-stable/core/input/input_map.cpp)
  verifiziert; Projekt-Overrides in `project.godot` ersetzen diese Events für `ui_accept`
  und `ui_cancel`.
- [`Control`](https://github.com/godotengine/godot/blob/4.7.2-stable/doc/classes/Control.xml)
  dokumentiert Fokus, `grab_focus()` und Focus-Nachbarn für Tastatur- und Gamepadnavigation.
  Godots [`BaseButton`-Konstruktor](https://github.com/godotengine/godot/blob/4.7.2-stable/scene/gui/base_button.cpp)
  setzt Button-Fokus auf `FOCUS_ALL`; das sagt nichts über Startfokus oder erreichbare
  Fokusreihenfolge in den konkreten Projektmenüs aus.
- Godots eingebauter [`godotcontrollerdb.txt`](https://github.com/godotengine/godot/blob/4.7.2-stable/core/input/godotcontrollerdb.txt)
  enthält u. a. eine generische Windows-XInput-Belegung sowie benannte Xbox-One- und
  Xbox-360-Einträge für weitere Plattformen. Das ersetzt keine Prüfung der tatsächlich
  unterstützten Plattform-/Treiberkombinationen am Gerät.
- GitHub-Metadaten für [`godotengine/godot`](https://github.com/godotengine/godot) weisen
  **MIT** aus; die Lizenzdatei liegt unter
  [`LICENSE.txt`](https://github.com/godotengine/godot/blob/4.7.2-stable/LICENSE.txt).

**Komponentenentscheidung:** Für den ersten Implementierungspfad reichen Godots native
InputMap-, Joypad-Event- und Control-Fokus-APIs. Es wird kein Drittanbieter-Plugin und keine
zusätzliche Eingabe-Bibliothek benötigt oder in dieses Repository kopiert. Falls spätere
plattformübergreifende Glyphen-/Remapping-Hilfe doch eine externe Komponente erfordert,
muss deren konkrete Quelle, exakte Lizenz, Verkaufs-/Nutzungsbedingungen und technische
Herkunft vor Integration einzeln verifiziert werden. Nicht freie, unklare oder nur
nicht-kommerziell lizenzierte Komponenten sind ausgeschlossen.

## Architekturentscheidung nach Audit

- **Native InputMap bleibt die Aktionsquelle:** bestehende logische Aktionen werden um
  standardisierte Joypad-Button-/Axis-Events ergänzt; Tastatur/Maus bleiben parallel. Keine
  rohen XInput-Buttonnummern im Gameplay-Code und kein Drittanbieter-Input-Plugin.
- **Schmaler Controller-Service statt globaler Gameplay-Umschreibung:** ein neuer, kleiner
  Service verwaltet zuletzt genutzte Eingabequelle, Geräteanschluss/-trennung, Known/Unknown-
  Status, Profileinstellungen und Glyphen-Signale. Die vorhandenen Gameplay-Systeme bleiben
  zunächst bei ihren Actions; weil sie über Player, Fahrzeug-, Welt- und UI-Nodes verteilt
  sind, würde ein zentraler Dispatcher alle Eingabepfade auf einmal riskant umbauen.
- **Konflikte in expliziten Kontexten lösen:** Menü offen, zu Fuß, Fahrzeugtyp, Waffenrad,
  gehaltenes Objekt und Rettungs-/Servicejob erhalten klar definierte Priorität. Ein neuer
  Utility-Radialpfad bedient seltene Funktionen; er dispatcht nur eine bestätigte Auswahl,
  schließt vor dem Gameplay-Bind und besitzt einen eigenen Abbruchpfad. Kein Action-Chord darf
  dieselbe Eingabe unbeabsichtigt an mehrere bestehende `_unhandled_input`-Listener liefern.
- **Einstellungen getrennt speichern:** Xbox-Preset, Benutzer-Remaps, Deadzones,
  Empfindlichkeit/Inversion und optionale Vibration in einer eigenen versionierten
  `user://`-Einstellungsdatei; kein Zwang zur Änderung bestehender Spielstände.
- **UI/Input-Testbarkeit vor Glyphenpolitur:** erst Belegung/Focus/Devicewechsel automatisiert
  testen; erst danach die Glyphen je Plattform ergänzen. Unbekannte Geräte bleiben remappbar,
  statt falsch als Xbox erkannt zu werden.

Dies ist die empfohlene Architektur für den geplanten Umsetzungsstart; die Controller-Feature-
Implementierung selbst ist noch offen.

## Geplante Inkremente und Abnahmekriterien

### 98.1 — Kontrollmatrix und verbindliches Standardlayout

Vor Codeänderungen alle bestehenden Aktionen inventarisieren und eine Matrix nach Zustand
erstellen: zu Fuß, zielen/kämpfen, Waffenrad, Fahrzeug, Karte, Telefon, Pause, Einstellungs-
und Service-/Inventarmenüs. Jede Funktion braucht einen erreichbaren Controllerpfad, eine
kontextsensitive Beschriftung und einen Abbruch-/Zurück-Pfad.

**Vorläufige Xbox-Layout-Richtung (wird nach der Matrix und Spielbarkeitstests finalisiert):**

| Eingabe | Zu Fuß / Kampf | Fahrzeug | Menüs/Karte |
|---|---|---|---|
| Linker Stick | bewegen | lenken | Fokus bewegen / Karte verschieben |
| Rechter Stick | Kamera / Zielauswahl | Kamera | Fokus/Listenwahl, falls passend |
| LT / RT | zielen / feuern | bremsen-rückwärts / Gas | Karte heraus-/hineinzoomen, Slider nur mit klarem Fokus |
| A | kontextabhängig springen/interagieren/bestätigen | Handbremse oder Interaktion im Fahrzeug | auswählen/bestätigen |
| B | ducken oder kontextabhängig abbrechen | aussteigen/abbrechen, nur wenn eindeutig | zurück/schließen |
| X / Y | nachladen / Waffe oder Kontextaktion | Hupe bzw. Fahrzeugaktion (Matrix entscheidet) | kontextabhängige Aktion/Tab-Funktion |
| LB / RB | gehaltenes Waffenrad / Deckung oder freie Kontextaktion | Radio-/Fahrzeugfunktion | Tabs wechseln bzw. Kategorie wechseln |
| L3 / R3 | Sprint / Aim-Assist- oder Kameraaktion nach Kollisionstest | Hupe/Kameraaktion nach Matrix | Karte zentrieren oder keine Aktion |
| D-Pad | Waffen-/Radio-/Schnellaktionen | Radiosender und Fahrzeug-Schnellaktionen | Listen, Tabs und Kartenmarker ohne Maus bedienen |
| View / Menu | Karte / Pause | Karte / Pause | gleicher, verlässlicher Schließen-/Pause-Vertrag |

Das ist ein **Entwurf**, keine festgeschriebene GTA-Tasten-Kopie. Vorläufige Abdeckung der
vollständigen InputMap-Aktionsliste und der zusätzlich gefundenen Direkt-Tasten:

| Aktionen/Funktionen | Vorgesehener Gamepad-Pfad | Kontext/Schutz gegen Doppeltrigger |
|---|---|---|
| `move_*` | linker Stick | On-foot bewegen; Fahrzeug lenken; Fluggerät steuern |
| `jump`, `sprint`, `crouch` | A, L3, B | Fahrzeug-Handbremse nutzt Jump nur im Fahrmodus; Menü-Fokus sperrt Spielaktion |
| `interact`, `ui_accept`, `ui_cancel` | Y, A, B | Kontextaktion vs. Fokus-Bestätigung streng nach Menü-/Weltzustand |
| `aim`, `throw`, `grenade`, `reload`, `cover`, `target_switch`, `weapon_wheel` | LT, RT, X, RB, R3, LB halten; Granatenwurf bleibt eigenständig, weil Halten zielt und Loslassen wirft | Schuss/Greifen/Wurf/Feuerwehr/Tow-Action erhalten eindeutige Modus-Priorität; Utility-Radial bestätigt mit RT, dispatcht aber keine gehaltene Granatenaktion |
| `rotate_hold`, `hold_near`, `hold_far` | RS bewegen/gedrückt halten, D-Pad links/rechts | Nur bei gehaltenem Physikobjekt; Rotation nutzt Stick-Delta statt Mausbewegung |
| `kick`, `camera_toggle`, `dual_wield`, `special_ability`, `surrender`, `gang_recruit`, `lasso`, `pee` | Aktionsradial (D-Pad-unten halten, RS wählen, RT bestätigen) | Sichtbare Auswahl, kontextgefilterte Einträge, B bricht ab; Halte-/Bestätigungslogik verhindert versehentliche Aktion |
| `phone`, `full_map`, `pause`, `mission_menu` | D-Pad hoch, View, Menu, D-Pad rechts | View/Menu schließen zuerst den aktiven Layer oder öffnen ihn; Job-Menü als eigener Phone-/Missionszustand |
| `radio_next`, `horn` | D-Pad links/rechts, LB im Fahrzeug | Nur im passenden Fahrzeug-/Radiozustand; kein Konflikt mit On-foot LB-Waffenrad |
| `landing_gear`, `hydraulic` | Aktionsradial im passenden Luft-/Fahrzeugmodus | Belegungen nur im passenden Vehikel; Prompts zeigen Fluggerät-/Hydraulik-Kontext |
| `pour_fuel`, `pour_alcohol`, `ignite` | Aktionsradial bzw. RT halten/loslassen bei aktivem Trail-Setup | Reihenfolge und Halte-/Zündzustand als sichtbare Interaktionsschritte |
| `perf_hud` | nur optionales Debug-Menü / Debug-Shortcut | kein Pflichtspielpfad |
| Workbench: Slots 1–7, Q/E, F, T/G, Tab, M | Eigene rebindbare InputMap-Aktionen; D-Pad/A/B und rechter Stick bedienen die Grundpfade | weitere Funktionen via Pause-Menü-Remap; vollständige mausfreie Abnahme offen |
| Beute: R/Mausrad drehen, Maus-Drag-and-drop | D-Pad: Stapel/Inventar und Zielzelle, A Auto-Transfer/Platzieren, Y Platziermodus/Benutzen, X/R drehen, B abbrechen/schließen | zielgenaues Platzieren headless abgedeckt; echte Eingabe/Usability, weitere Menüs und Gesamt-Mauslosigkeit abnehmen |
| Body: N/B; Intox: M | Rebindbare Aktionen statt direkter Tastaturabfrage | Joypad-Belegung frei remappbar; nur bei gültigem Bestand/Zustand ausführen |

Damit ist jede derzeit deklarierte Aktion vorläufig einem Pfad zugeordnet; es ist **noch keine
verbindliche Konfliktprüfung**. Die finale Matrix muss zusätzlich jede Vehicle-Unterklasse
(Autos/Bikes/Boote/Tram/Panzer/Flugzeug/Helikopter), Werkstatt-, Loot- und Dialogsteuerung
sowie die geplante Fluchgeste abdecken. Insbesondere D-Pad-Doppelrollen und `LT+RT`-Chords
sind gegen Godots Event-Reihenfolge, Trigger-Achsen und reale Geräte zu testen. Kontextbelegungen
nur verwenden, wenn HUD/Prompt die aktuelle Aktion eindeutig benennt.

**Abnahme:** schriftliche vollständige Aktionsmatrix, keine unerreichbaren Funktionen,
keine versehentlichen Mehrfachauslösungen bei Zustandswechseln.

### 98.2 — InputMap, Deadzones, Empfindlichkeit und Gerätelifecycle

**Implementierter Teilinkrement:** `scripts/core/gamepad_service.gd` ist als `Gamepad`-Autoload
registriert und beobachtet Eingabequellen, Joypad-Anschluss/-Trennung sowie Name, GUID und
`Input.is_joy_known()`-Status. Stick-Bewegungen unter 0,35 gelten nicht als Gerätewechsel
(Driftfilter); der Service dispatcht keine Gameplay-Aktionen und lässt InputMap als alleinige
Bindungsquelle. Phase 11 enthält synthetische Quellenwechsel-/Drift-Prüfungen. Die rechte-Stick-
Kameraempfindlichkeit ist separat in den Spieleinstellungen regelbar und wird persistiert; die
Kamera-Y-Invertierung gilt gemeinsam für Maus und Controller. Ein erster generischer Capture-/Persistenzpfad ist jetzt in `GamepadService` vorhanden:
Joypad-Button oder ausreichend ausgelenkte Achse kann für eine bestehende InputMap-Aktion
aufgenommen werden, nur deren bisherige Joypad-Events werden ersetzt und Tastatur/Maus
bleiben erhalten. Der Override wird versioniert in `user://controller_bindings.cfg` gespeichert;
Reset stellt die beim Start erfasste Projektbelegung wieder her. Synthetische Checks decken
Button, Axis, Drift-Schwelle, Persistenz und Reset in Phase 11 ab. Im Pause-Menü gibt es nun
eine fokussierbare Auswahl für alle 60 projektseitigen Gameplay-InputMap-Aktionen; native
`ui_*`-Navigation und `perf_hud` bleiben geschützt/ausgeblendet. Aufnahme, Status und Reset
sind über die UI erreichbar; Phase 11 prüft die Abdeckung und den UI-Durchlauf. Die Statuszeile
warnt vor exakt gleichen Joypad-Tasten oder gleichgerichteten Achsen anderer Gameplay-Aktionen;
`ui_*`-Aktionen werden als kontextabhängige Alias-Belegungen nicht als Konflikt gewertet.
Die zuvor fest codierten Werkbank-Tasten sind jetzt InputMap-Aktionen und über die Remap-UI
änderbar; D-Pad navigiert Slot/Modul, A bestätigt, B schließt und der rechte Stick inspiziert.
Offen bleiben manuelle Eingabe-/Usability-Abnahme des Loot-Zielzellenmodus, weitere mausbasierte
Menüs, die vollständige Konflikt-/Chord-Matrix über Kontexte, physische Hotplug-/Xbox-Tests und
Geräte-Glyphen.

- Xbox-360-/Xbox-One-Layouts als Presets mit Godot-InputMap-Aktionen; vorhandene
  Tastatur-/Mausbindungen unverändert erhalten. Standardisierte Button-/Axis-Enums nur für
  `Input.is_joy_known(device)` nutzen; unbekannte Geräte mit Einrichtungs-/Rebind-Flow
  unterstützen. Auf Windows fasst Godot XInput-Geräte unter einer gemeinsamen GUID zusammen,
  deshalb Modellnamen nicht als zuverlässige Geräteidentität behandeln.
- Controllerprofile für linke/rechte Stick-Deadzones, Kameraempfindlichkeit und Y-Invertierung;
  optional Vibration aus/ein, falls Zielplattform sie zuverlässig meldet.
- Erkennung des zuletzt genutzten Geräts, Anschluss/Trennung und sichere Rückkehr auf
  Tastatur/Maus; keine verlorene Eingabe, wenn ein Gerät mitten im Menü getrennt wird.
- Controllerwechsel aktualisiert Button-Glyphen/Prompts ohne Menüzustand oder aktive Mission
  zurückzusetzen.

**Abnahme:** Joypad-Button-/Axis-Testmatrix, Deadzone/Drift-Grenzwerte, Hotplug-/Disconnect-
Tests und Rebind-Persistenz.

### 98.3 — Controller-taugliche UI-Navigation und Bedienoberflächen

- Gemeinsame `ui_accept`, `ui_cancel`, `ui_up/down/left/right`-Konvention und sichtbare
  Fokuszustände; geordnete Focus-Nachbarn bzw. getestete automatische Fokussuche.
- TabContainer per Bumper, Listen/Optionen per D-Pad oder linkem Stick, Slider/Skalen per
  D-Pad/Trigger, Dialoge/Telefon/Inventar ohne Maus vollständig erreichbar.
- Waffenrad ohne Maus: Taste halten, rechter Stick wählt Sektor, Loslassen rüstet aus;
  B bricht ab. Die Vollkarte liest Pan über `ui_*`, Zoom über `aim`/`throw`, Zentrieren über
  `interact` und Schließen über `ui_cancel`; die Controller-Fußzeile zeigt aktuelle Joypad-
  Belegungen und wird bei Rebinding aktualisiert. Phase 11 prüft Pan/Zoom sowie geänderte
  Zentrierbelegung. Hover darf keine zwingende Funktion sein.
- **Implementierter Teilinkrement:** Utility-Radial wird über seine InputMap-Aktion gehalten
  geöffnet; dynamische Textprompts lesen die aktuelle Öffnen-/Bestätigen-/Abbrechen-Belegung und
  die Stickachsen zur Auswahl. Beim Ausführen schließt zuerst das Modal und dispatcht danach
  eine einzelne bestehende InputMap-Aktion. Fußaktionen (Tritt/Kamera/Zwei-Waffen/Zeitlupe/
  Ergeben/Crew/Lasso/Pinkeln) und Fahrzeugkontexte (Aussteigen/Fahrwerk/Drehleiter/Hydraulik)
  sind angebunden; Phase 11 prüft Modalblock, Auswahl, Bestätigung, B-Abbruch, Kameraaktion,
  Rebind-Prompt und Reset bei Joypad-Trennung. Granaten und gehaltene Trail-/Statusaktionen
  bleiben wegen ihrer Hold-Semantik noch außerhalb des Radials.
- On-Foot-/Fahrzeug-/Menü-Prompts zeigen immer den aktuellen Xbox-Glyph und die Aktion;
  Wechsel der Eingabequelle aktualisiert sie zuverlässig.

**Abnahme:** Fokus-Rundlauf, jedes interaktive Control mit Controller erreichbar, kein Fokus-
Verlust nach Tab-/Fensterwechsel, Karten-/Waffenrad-Hit-Test und Abbruchpfade.

### 98.4 — Plattform-, Komfort- und Qualitätsprüfung

- Physische Tests mindestens mit Xbox 360 und Xbox One: Windows-XInput und die tatsächlich
  unterstützten weiteren Zielplattformen/Transportwege getrennt dokumentieren.
- Fehlende, doppelte oder abweichende Button-/Trigger-Zuordnung je Plattform erkennen,
  statt bloß vom Standard-Mapping auszugehen.
- Manuelle Komfortprüfung in 1st/3rd person, zu Fuß, im Kampf, auf Fahrzeugen, in Karte,
  Telefon, Pause, Grafik-, Loot-, Wardrobe-, Tuning- und Workshop-Menüs.
- Barrierefreiheit: remappbare Belegungen, Stick-Deadzones, Invertierung, separate
  Controller-/Maus-Empfindlichkeit, klare Fokusmarkierung und optional reduzierte Vibration.

**Abnahme:** fokussierte Godot-Headless-Tests, relevanter CI-Slice, manuelle Hardwarematrix
für Xbox 360 und Xbox One sowie dokumentierter Funktionsdurchlauf durch alle Menüs. Keine
Fertigmeldung allein aus synthetischen InputEvents.
