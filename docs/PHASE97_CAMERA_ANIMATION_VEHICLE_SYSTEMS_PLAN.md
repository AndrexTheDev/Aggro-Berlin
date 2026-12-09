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
- Asset-Regel (aktualisiert nach `docs/ASSET_FIT_FREE_ALTERNATIVES_AUDIT.md`):
  vorhandene und freie passende Modelle zuerst suchen und auf Maßstab, Stil,
  Lizenz sowie Laufzeitkosten prüfen. Sichtbares Hero-Detail nicht als Primitive
  nachbauen, wenn ein passendes Asset oder ein reproduzierbarer Blender-Python-
  Build möglich ist. Prozedural bleiben vor allem Animation/IK, dynamische
  Zustände und unauffällige Hilfsgeometrie. Kein ungeprüftes Drittmaterial.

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

97.5 besitzt vier dedizierte Hitscan-Hitzonen für lokale Reifenschäden. Reifen durchlaufen
intakt/beschädigt/geplatzt/abgenommen; Radius, Reibung, Lenkzug und Antrieb reagieren radlokal.
Der abgenommene Zustand blendet das Wheelvisual aus, hält aber eine kontrollierte
Felgen-Raycastsuspension aufrecht; Schaden bleibt transient und ist nicht Teil der
Tuning-Persistenz. Nagelstreifen, Reparatur und Bulletproof-Upgrades bleiben kompatibel.

Scheibengeometrie wird aus benannten `Windows`-Nodes oder, bei den Quaternius-Atlas-Skins,
aus der Glass-Palette-UV-Insel separiert. Die extrahierten Dreiecke werden aus der opaken
Karosserie entfernt und je Scheibenfläche separat hittable gemacht — kein bloßes Overlay.
Intakte Glasflächen werden pro Auto zu einer Mesh-Oberfläche kombiniert; ein Bruch baut nur
die verbleibenden Flächen neu auf. `phase101_test` prüft die Extraktion aller 18 Straßen-
Skins, maximal 12 Paneelgruppen pro Skin, den einzelnen Glas-Draw-Surface sowie den
Bruch-/Reparaturpfad am Atlas-Van. `phase100_test`/`phase101_test` prüfen auch Garage-Snapshot
und Load: Tuning bleibt erhalten, Reifen- und Glasschaden bleibt transient. Der vollständige
Godot-4.7.2-Workflow auf Commit `8d4864b` (Run `48282055308`) ist erfolgreich. Manuelle
Sicht-/Clipping-/Fahrtreffer-QA und ein Profiling auf Zielhardware bleiben offen.

## Inkremente und Abnahme

### Abnahme-Nachtrag (4bf847c)

- Ego-Aktionsabbrüche sind an Kameramoduswechsel und Tod gebunden: beim Verlassen der
  Egoansicht sowie im Third-Person-Tod werden Viewmodel-Finger/-Pose und Rig-Aktionsclip
  beendet. `phase109_test` prüft Kamerarückkehr; `phase56_test` prüft nun den Tod mit
  versteckter Ego-Geste. Der vollständige Godot-4.7.2-Workflow auf Commit `933dd4a`
  (Run `48283029127`) ist erfolgreich.
- Reifen-Regression `phase100_test` deckt den Übergang burst→removed, reduzierte
  Radphysik, Repair und Nicht-Persistenz bei Tuning-Load ab (Run `48276320455`, Commit
  `dc43e09`, erfolgreich).
- Atlas-Glasslice: 18/18 Straßen-Skins, geclippte Opak-Hülle, lokalisierte Hitzonen und
  eine kombinierte Glasoberfläche pro Auto. `phase101_test` deckt zusätzlich Garage-Snapshot/
  Load mit transienten Reifen-/Glasschäden ab; `phase100_test` prüft weiter Bulletproof,
  Reifenreparatur und Nagelstreifen. Vollständiger Godot-4.7.2-Workflow auf `8d4864b`,
  Run `48282055308`: erfolgreich. Offen bleiben manuelle Sicht-/Clipping-/Fahrtreffer-QA
  und Profiling auf Zielhardware.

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
