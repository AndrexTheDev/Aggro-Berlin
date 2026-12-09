# Phase 97 — Kamera, Spielfiguranimationen und Fahrzeugzustände

## Ausgangsaudit (Repository, keine externen Assets)

- `PlayerController` hatte genau zwei Modi: `FIRST_PERSON` und einen einzelnen
  `THIRD_PERSON`-SpringArm-Abstand (3,2 m). Kameraumschaltung war binär.
- `Viewmodel` erzeugt bereits Arme und ein Trittbein prozedural, hatte aber nur
  Idle-Sway, Lauf-Bob und Tritt. Trinken, Rauchen, Nahkampf und Point-Geste
  spielten über `PlayerBodyMesh` ausschließlich im Third-Person-Rig.
- `PlayerBodyMesh` nutzt das vorhandene CC0-GLB-Rig; die interne Pose-Tabelle
  führt keine separaten Fingerknochen. Deshalb muss die Ego-Geste eigenständig
  und sichtbar im prozeduralen Viewmodel sein, während Third-Person weiter das
  humanoide Rig nutzt.
- `SandboxVehicle` baut Karosserie und Räder aus bestehenden Meshes/CC0-Skins
  und hat vier `VehicleWheel3D`s. Seit Slice 97.5 existieren dedizierte
  Projektil-Hitzonen und unabhängige Radzustände; die älteren Spike-/Werkstatt-
  Verträge bleiben erhalten. Zerstörbare Scheiben fehlen weiterhin. Abwerfbare
  Karosseriepaneele gibt es als Crash-Reaktion.
- Spielerbewegung hat Mantle, Cover, Kick und Swim-Zustände, aber kein
  kontextsensitives Hauben-Rutschen. Vorhandene Posen sind vorrangig NPC-Clips,
  nicht automatisch als Player-Aktionen integriert.
- Die Projektregel für neue Inhalte bleibt: zuerst interne/prozedurale Lösung
  und vorhandene CC0-Assets. Keine Online-Komponente oder Modellintegration ohne
  nachvollziehbare Lizenz-/Herkunftsprüfung; in diesem Slice werden keine neuen
  Drittanbieterdateien eingebracht.

## Umsetzungsstand

97.1 und 97.2 sind implementiert und mit Godot-Headless geprüft (Run 48197507497,
Commit 480fc25): vier Kamera-Modi sowie Ego-Viewmodel für die prozedurale
Mittelfinger-Silhouette, Schlag, Tritt und Konsum-Aktionen.

97.3 ist implementiert und durch den Headless-Workflow geprüft (Run 48198670030,
Commit f105d13): Sprint + Sprung im engen Anlaufkorridor vor einem quasi stehenden,
haubentragenden Sandbox-PKW startet eine kurze fahrzeugrelative Bezier-Überquerung.
Welt-/Prop-/NPC-Kollisionen bleiben aktiv und brechen die Aktion bei Kontakt ab. Manuelle
Kollisions-/Lesbarkeitsprüfung steht weiterhin aus.

97.4 ist begonnen: Sandbox-PKW erhalten eine prozedurale, lizenzfreie Cockpit-Silhouette
mit Instrumentenbrett, Lenkrad, Sitzen und Türen; V wechselt während des Fahrens zwischen
Verfolger- und Cockpitkamera. Das vorhandene Außenmesh wird im Cockpitmodus ausgeblendet,
damit die Innenansicht nicht durch undurchsichtige Karosserieflächen blockiert wird. Rollenfilter,
Kamerazustand und Test-Slice sind im Headless-Workflow erfolgreich (Run 48199702039,
Commit 34a507f); Sichtfeld-/Clipping- und In-Game-Lesbarkeit müssen manuell geprüft werden.
Motorräder erhalten zusätzlich eine prozedurale Fahrer-Cockpitansicht mit Lenkergriffen
und Live-Tacho; V wechselt mit der Verfolgeransicht. Der Headless-Test ist erfolgreich
(Run 48204524231, Commit 41150e1); manuelle Sitz-/Sichtfeldprüfung bleibt offen.
Motorboote erhalten ein prozedurales Steuerstand-Cockpit (Instrumentenbrett, Steuerrad
und Gashebel) sowie eine optionale Verfolgeransicht per V. Die bisherige Steuerstand-
Kamera bleibt Standard. Kleinflugzeuge erhalten Instrumentenbrett und Steuerhorn; V wechselt
zwischen Cockpit und bestehender Verfolgerkamera. Der Außenrumpf wird im Cockpitmodus
ausgeblendet. Helikopter haben ein separates Pilotencockpit mit Instrumentenpanel,
zyklischem Steuerknüppel und Collective-Hebel; V schaltet mit der Verfolgerkamera. Die
M10-Tram erhält für den bidirektionalen Betrieb eine Führerkabine am +Z-Ende mit Fahr-/
Bremsbedienung. Transitbusse bekommen einen prozeduralen Fahrgastraum (Sitze/Griffe) mit
Innen- und Außenkamera; V wechselt während der Mitfahrt. Für Nutzfahrzeuge (Van,
Transporter, LKW, Abschlepp-, Feuerwehr- und Rettungswagen) wurde das generische PKW-
Cockpit durch höhere Augenanker sowie Radio-/Gangbedienelemente ergänzt. Die Headless-Tests
`phase103_test` bis `phase107_test` sowie die erweiterte Cockpit-Regression `phase99_test`
liefen im vollständigen Godot-4.7.2-Workflow erfolgreich (Run 48269080536, Commit
39dd139). Der Rhino-Panzer erhält nun einen Crewraum mit Periskopoptik und Fahrgriffen;
V wechselt zur bisherigen Richt-/Verfolgerkamera und blendet Wanne sowie Turm im Innenmodus
aus. `phase108_test` und die vollständigen Godot-4.7.2-Headless-Regressionen liefen
in Run 48272712189 auf Commit `b0e6a38` erfolgreich. Manuelle Sicht-, Clipping- und In-Game-
Lesbarkeit bleiben offen; weitere Sonderfahrzeuge benötigen passende Cockpits.

97.5 ist begonnen: vier getrennte, dedizierte Hitscan-Hitzonen führen Projektilschaden
an ein einzelnes Rad. Die Reifenintegrität durchläuft intakt/beschädigt/geplatzt; Radius,
Reibung, Lenkzug und Antrieb reagieren radlokal, bestehende Nagelstreifen platzen weiterhin
alle Räder und Reparatur/Bulletproof-Upgrade bleiben kompatibel. Schaden ist transient und
wird nicht in Tuningdaten gespeichert. Headless-Test und bestehende Regressionen sind
bereits erfolgreich (Run 48201337661, Commit 1755acc). Für Skins mit eigener `Windows`-
Oberfläche folgt jetzt ein begrenzter Glasslice: separate Windschutz-/Heck-/Seitenscheiben,
lokaler Risszustand, Bruchloch und Projektil-Durchgang. Quaternius-Texturatlas-Fahrzeuge ohne
separates Fenstermesh bleiben unvollständig. Der Headless-Test und die Regressionen sind
erfolgreich (Run 48203205154, Commit 9fd283d); manuelle Sicht-/Clipping- und Fahr-/Treffer-QA
stehen weiterhin aus.

## Inkremente und Abnahme

### Abnahme-Nachtrag (4bf847c)

- Ego-Aktionsabbrüche sind jetzt an den Kameramoduswechsel gebunden: beim Verlassen
  der Egoansicht werden Viewmodel-Finger/-Pose und Rig-Aktionsclip gemeinsam beendet;
  bei der Rückkehr wird kein eingefrorener Viewmodel-Clip fortgesetzt. `phase109_test`
  deckt aktive Geste, Geometrie-Aufräumen sowie Ego-Rückkehr ab; der vollständige
  Godot-4.7.2-Workflow auf Commit `4bf847c` lief in Run `48274689612` mit 40 Jobs
  ohne Fehlschlag.
- Reifen besitzen zusätzlich den Zustand `REMOVED`: ein weiterer lokaler Treffer
  nach dem Platzen blendet das Rad-/Reifenvisual aus und reduziert Raycast-Radius
  und Grip auf einen kontrollierten Felgenzustand. Die Suspension bleibt bewusst
  als Raycast-Wheel erhalten; es wird kein separates loses RigidBody erzeugt.
  Schaden bleibt transient; Repair und Tuning-Load stellen keinen zerstörten Reifen
  wieder her. Regression wird in `phase100_test` erweitert.
- Offene Abdeckung bleibt explizit: GLB-Inventar bestätigt benannte Fensterflächen
  nur bei `sedan`, `police`, `taxi`, `sport` und `suv`. Die 13 übrigen Straßen-Skins
  (`ambulance`, `delivery`, `delivery_flat`, `firetruck`, `garbage_truck`,
  `hatchback_sports`, `race`, `race_future`, `sedan_sports`, `suv_luxury`, `truck`,
  `truck_flat`, `van`) besitzen nur eine Atlas-/Karosseriefläche ohne separat
  identifizierbares Glas. Bei ihnen wäre ein bloßes Overlay kein echtes Bruchloch;
  daher vorerst keine falsche Abdeckungsbehauptung. Nächster technischer Schritt:
  Geometrie-/UV-Strategie oder begründete Ausschlussmatrix mit gezielten Tests.
  Zusätzlich offen sind manuelle Sicht-/Clipping-/Fahrtreffer-QA sowie Save-/Load-,
  Performance- und Bulletproof-Kombinationen für alle betroffenen Skins.

### 97.1 — Spieler-Kamera

- Vier Zustände: Ego + Third-Person nah, Standard und weit; weiche Distanz- und
  Schulteroffset-Übergänge über den bestehenden kollisionsprüfenden SpringArm.
- Ein zyklischer Kamera-Input läuft deterministisch durch alle vier Modi; Tod und
  Respawn erhalten den vorherigen Modus. Alle `is_first_person()`-Nutzer bleiben
  mit der neuen Enum kompatibel.
- Tests für Zyklus, Distanzwerte, Schalterückkehr und den Third-Person-Standard
  nach Tod. Sichtlinien-/Kollisionstest für Wandnähe bleibt im In-Game-QA.

### 97.2 — First-Person-Aktions-Viewmodel

- Die Mittelfinger-Silhouette wird eigenständig prozedural auf der Ego-Hand
  erzeugt, zeitlich begrenzt eingeblendet und mit Hebe-/Rückblendbewegung animiert.
- Der gemeinsame Aktionsvertrag routet Point-Geste, Schläge, Tritte, Trinken und
  Rauchen bei Ego an das Viewmodel; Third-Person bleibt beim Rig.
- Aktionen müssen enden und Arme/Finger zurücksetzen, auch bei Abbruch oder
  Wechsel der Kamera. Sichtbarkeit von Waffen, Aim/Grab-IK und Kostengrenzen
  werden separat geprüft.
- Abnahme: Headless-Tests für Zustandswechsel/Timer; In-Game-Aufnahme für
  Lesbarkeit und Handposition (Headless kann Bildkomposition nicht bewerten).

### 97.3 — Kontextanimationen

- Kleine Daten-/Zustandsmaschine statt Einzel-Hacks: Aktions-ID, erlaubter
  Bewegungszustand, Bewegungs-/Kollisionsfenster, Kamera-Viewmodel-/Rig-Clip,
  Abbruchsignale und sauberer Rückkehrzustand.
- Zuerst sichere, wiederverwendbare Aktionen (Geste, Schlag/Tritt, Konsum), dann
  Mantle-/Cover-Übergänge und erst danach Hauben-Rutschen. Hauben-Rutschen braucht
  eine gezielte Motorhauben-Hitbox/Normale, Geschwindigkeits- und Zustandsprüfung,
  kollisionsbewahrende Bahnkurve, Abbruch bei Hindernis und passende Ragdoll-/Fall-
  Rückfallebene; nicht bloß eine animierte Teleportbewegung.
- Abnahme: Zustandsmatrix, Bewegungskollision, Unterbrechung/Tod/Fahrzeugwechsel,
  keine anhaltenden Pose-Overrides.

### 97.4 — Fahrzeug-Innenansichten

- Fahrzeugfamilien erfassen (Auto/Transporter, Bus/Tram/Bahn, Boot/Fluggerät,
  Zweirad, Panzer) und pro Familie Sitz-/Augenanker, Lenkrad-/Armbewegung,
  Cockpit-Geometrie und Instrumente festlegen.
- Erst Autos: echte Cockpitkamera mit Blendung/Glas-/Dach-Clipping, Ein-/Ausstieg
  über den vorhandenen Sitzvertrag, Wechsel zur Verfolgerkamera. Danach je Fahrzeug
  passende Steuer-/Mitfahreransichten; keine pauschale Kamera im Ursprung.
- Bestehende spielbare Transit- und Fahrzeugkameras nicht regressieren.
- Abnahme: Sitzanker-/Kamera-Tests für jede Familie, Sichtfeld-/Clipping-Manuelltest.

### 97.5 — Reifen und Scheiben als lokalisierte Destruktion

- Treffer muss Vehicle-Teil-ID plus Trefferpunkt erhalten. Vier Reifen bekommen
  unabhängigen Zustand (intakt/angeschossen/geplatzt/abgenommen), Treffer-Schwelle,
  Reifenvisual, Rad-Physik/Grip-Verlust und optionale lose RigidBody-Komponente.
  Bulletproof-Upgrades gelten pro Rad und bleiben mit Save-/Repair-Verträgen kompatibel.
- Scheiben werden als eigene, identifizierbare Flächen/Zonen modelliert. Treffer
  tauscht intaktes Glas gegen freies Öffnungsloch/Bruchshader und begrenzte
  Partikel-/Shard-Physik; Innenraum, Projektil-Raycast, Windgeräusch und Insassen-
  Schutz reagieren konsistent. Kein Glas-Scherbenregen ohne Pool-/Budgetlimit.
- Frühere zerstörte Zustände müssen pro Fahrzeug/Save sauber persistiert oder
  bewusst als transient markiert werden.
- Abnahme: Trefferzonen-, Multiplayer-unabhängiger Reproduktions-, Bulletproof-,
  Performance-, Repair- und Save/Load-Tests.

## Arbeitsreihenfolge

1. Kamera- und Ego-Viewmodel-Grundlage (97.1–97.2), per Headless-CI absichern.
2. Kontextanimationsvertrag (97.3) vor Hauben-Rutschen einführen.
3. Cockpit-Anker für Fahrzeugfamilien (97.4), zuerst Auto.
4. Trefferzonen und Einzelzustände für Reifen/Scheiben (97.5), iterativ und
   ohne fremde Assets.
5. Manuelle In-Game-QA in Ego-/drei Third-Person-Distanzen sowie Lizenz-/Credit-
   Audit, falls ein zukünftiger Slice überhaupt Fremdmaterial erwägt.
