# Phase 96 — Fluch-/Provokationssystem mit NPC-Reaktionen (Plan)

## Ziel

Eine konfigurierbare Fluch-/Provokationsaktion für den Spieler ergänzen: sichtbare
Mittelfinger-Geste, passende verbale Reaktionen und ein erweitertes, situationsabhängiges
NPC-Reaktionssystem. Die Richtung orientiert sich an der Lesbarkeit und unmittelbaren
Reaktivität eines Open-World-Spiels wie GTA V, übernimmt aber weder dessen Code, Texte,
Animationen, Audio noch andere geschützte Assets.

Diese Phase wird inkrementell umgesetzt. Implementiert sind InputMap-Aktion,
Keyboard-Rebind im Pausemenü (persistiert in den Settings), kurze deutsche Spieler- und
NPC-Textvarianten, NPC-Cooldowns sowie zivile/Fraktions-/Polizeireaktionen. Zivilisten
reagieren zusätzlich mit einem ruhigen Ton bei niedrigem und einer deutlich empörten
Antwort bei hohem Persönlichkeitsstolz. Fraktions- und Gang-NPCs warnen beim ersten
gezielten Insult; ein zweiter gültiger Insult innerhalb von 12 Sekunden provoziert sie.
Cooldown, Eskalationsfenster, Profilton, Ignorieren während Panik/Kampf sowie kein
unmittelbarer Schaden/Wanted-Zuwachs durch die Geste sind in `tests/phase96_test.gd`
abgedeckt. Nicht-alltägliche Zustände, Sitzen und Lasso blockieren eine neue Reaktion,
ohne Cooldown oder Eskalationszähler zu verbrauchen. Das ist ausdrücklich noch kein
Abschluss der Phase: Third-Person nutzt vorerst den vorhandenen Point-Clip und liefert dort
noch keine geprüfte Mittelfinger-Silhouette. Ein separates prozedurales Finger-Overlay für
First-Person wurde in Phase 97 ergänzt; der Headless-Workflow für den aktuellen Gameplay-Stand
ist erfolgreich (Run 48198670030, Commit f105d13). Manuelle Bildprüfung und präzise
Third-Person-Fingerpose bleiben offen. Der aktuelle Inkrement ergänzt Reichweiten- und
Sichtlinienprüfung gegen Welt-, Prop- und Fahrzeugkollisionen; Phase-96-Regressionsprüfungen
decken eine blockierte und eine freie Sichtlinie ab. Die vollständige Reaktionsmatrix,
profilbezogene Reaktionsstufen und die manuelle Gesten-/Kameraabnahme bleiben offen. Für
Gesten und NPC-Stimmen sind nun persistente Untertitel- und Lautstärkeoptionen vorgesehen.

## Bestandsfund und Integrationspunkte

- `NpcAI._say()` kennt bereits Anlässe und Fraktions-Taunts; `FactionLib.voice_spec()`
  und `NpcAI.provoked` sind vorhandene Hooks für Stimme, Fraktion und Eskalation.
- `AnimPoseLib.BONE_KEYS` hat 19 Körper-/Hand-Posekanäle (einschließlich `hand_l/r`),
  aber keine einzelnen Fingerkanäle. Ob die verwendeten GLB-Skelette zusätzliche
  Fingerknochen besitzen, ist noch separat zu verifizieren; eine klare Mittelfinger-
  Silhouette ist durch die aktuelle Pose-Tabelle allein nicht garantiert.
- `GLBHumanoidRig` und `AnimPoseLib` sind die bestehenden Animationspfade. Vor einer
  Fremdkomponente ist zu prüfen, ob eine prozedurale Pose oder ein kleines, eigens
  erzeugtes Hand-Overlay in den vorhandenen Rig-Vertrag passt.
- Die Eingaben sind bereits belegt (u. a. `F` Tritt, `G` Crew, `P` Telefon, `N` Karte,
  `Tab` Waffenrad). Die endgültige Taste darf erst nach einer vollständigen Input-/Rebind-
  Prüfung festgelegt werden; die neue Aktion muss als InputMap-Aktion konfigurierbar sein.

## Geplante Inkremente und Abnahmekriterien

### 96.1 — Steuerung und Zustandsvertrag

- Eingabeaktion `insult` mit V als Standard (Keyboard-Rebind im Pausemenü, R3/Right-Stick-Button als zweite Eingabe).
- Im Tutorial/HUD klarer, zustandsabhängiger Hinweis; Aktion nur in zulässigen Zuständen
  (z. B. lebend, zu Fuß, nicht in Menüs, Cutscene, Leiter-/Interaktionsanimation).
- Festlegen, ob kurzer Tastendruck eine Standardgeste auslöst und Halten ein kleines
  Auswahlrad öffnet. Keine kollidierende Belegung mit bestehenden Aktionen.
- Eingabe unterbrechen/abbrechen bei Tod, Fahrzeugwechsel, Pause, Cutscene und Despawn.

**Abnahme:** InputMap-/Rebind-Test, Zustandsmatrix für zulässig/gesperrt, keine versehentliche
Kampf-, Interaktions- oder Menüaktion.

### 96.2 — Geste: Mittelfinger zuerst, Erweiterung danach

- Zunächst eine gut erkennbare, kurze Mittelfinger-Geste in Third Person mit sauberem
  Übergang zurück zur aktuellen Locomotion-Pose.
- First-Person erhält eine passende, nicht störende Darstellung; Waffenhaltung,
  Fahrzeugzustand und Hand-IK dürfen nicht beschädigt werden.
- Hand-Rig-Limit aus dem Bestandsfund praktisch prüfen: Silhouette in Zielkamera-/LOD-
  Distanzen aufnehmen und bewerten. Falls erforderlich, intern prozedurale Fingergeometrie
  oder ein sehr kleines prozedurales Hand-Overlay untersuchen.
- Weitere Gesten erst ergänzen, wenn Steuerung, Lesbarkeit und Animationsbudget der ersten
  Geste nachgewiesen sind.

**Abnahme:** Pose-/Clip-Integrität, Third-/First-Person-Sichtbarkeit, Blend-/Abbruchtests,
keine Hand-/Arm-Pose-Reste nach Abschluss.

### 96.3 — Verständliche Flüche und Dialogdarstellung

- Deutsche, authored Textzeilen mit Varianten nach Intensität, Archetyp und Anlass;
  Simlinerisch darf als Audio-/Stilebene bestehen bleiben, Klartext muss separat verständlich
  angezeigt werden.
- Zufallswahl deterministisch anhand Seed; Wiederholungen werden durch Cooldown/Varianz
  begrenzt. Kein Anlass-Text darf unbeabsichtigt in die Simlish-Audio-Synthese gelangen.
- Spieloptionen für verbale Inhalte: Lautstärke/Stummschalten und Untertitel ein/aus;
  Geste bleibt unabhängig davon sichtbar.

**Umgesetzt:** Die Pauseneinstellungen speichern eine Untertiteloption für Geste/NPC-Dialoge
und einen NPC-Stimmenregler mit 0 als Stummschaltung. Einstellungen wirken sofort; die Geste
bleibt bei ausgeblendeten Untertiteln verfügbar. Spieler- und NPC-Insults nutzen die
prozedurale Simlish-Stimme; authored deutsche Zeilen bleiben separat als Bedeutung und
fließen nur als Wortzahl in die Synthese ein.

**Abnahme:** Text-/Kontextmatrix, deterministische Tests, Untertitel- und Stummschalt-Tests,
keine Klartext-Leaks in der Simlish-Zeile.

### 96.4 — Wahrnehmung und abgestufte NPC-Reaktionen

- Reaktion benötigt plausiblen Kontext: Ziel im Blickfeld bzw. nachvollziehbare Nähe,
  Distanz-/Sichtlinienprüfung, Fraktion/Beziehung, Temperament, aktueller NPC-Zustand,
  Flucht-/Kampfstatus und Polizeipräsenz.
- Reaktionsleiter statt pauschalem Angriff: ignorieren/wegsehen → verärgerter Blick oder
  verbale Antwort → zurückbeleidigen/Abstand schaffen → bei wiederholter oder gezielter
  Provokation fliehen, Unterstützung rufen oder Konflikt beginnen.
- Unterschiedliche Profile für Zivilisten, Crew/Fraktionen und Polizei. Eine einzelne
  harmlose Geste löst nicht automatisch Wanted, Schaden oder Gewalt aus; Wanted/Heat nur
  über einen ausdrücklich getesteten Eskalationsvertrag.
- Cooldowns, Reaktionsbudget und bestehende Voice-/NPC-Pools verwenden; Gruppenreaktionen
  begrenzen, damit keine Audio-/Animationslawine entsteht.

**Abnahme:** deterministische Reaktionsmatrix (Archetyp × Nähe/Sicht × Provokationszahl ×
Fraktion/Zustand), Sichtlinien-/Reichweitentests, Cooldown-/Spam-Test, kein Angriff bei
fehlendem Kontext und kein ungeplanter Wanted-Zuwachs.

**Umgesetzt in der aktuellen Reaktionsstufe:** Die Gesten-Reichweite ist für Zielstrahl und
NPC-Prüfung auf 18 m vereinheitlicht. Zivilisten reagieren innerhalb dieser Reichweite nach
Nähe: empört unter 4,5 m, genervt von 4,5 bis unter 9 m, knapp ab 9 m. Niedriger Stolz
bleibt gelassen; hoher Stolz ist innerhalb von 9 m deutlich empört und bleibt auf Distanz
knapp. Reichweiten- und Matrixfälle sind in `tests/phase96_test.gd` deterministisch geprüft.
Weitere Temperament-/Reaktionsstufen sowie Untertitel-/Audiooptionen bleiben offen.

### 96.5 — Integration, Qualität und Lizenz-Gate

- Mit bestehenden Fraktions-, Story-, Voice-, Wanted- und Konfliktsystemen verbinden, ohne
  parallele Reputation oder NPC-FSM einzuführen.
- Manuelle In-Game-Prüfung aus Ego-/Third-Person sowie niedrige Zielauflösung; CPU-/Voice-
  Budget bei mehreren NPCs messen.
- Bevorzugt bestehende Eigenentwicklungen und prozedurale Animationen verwenden. Falls eine
  externe freie Komponente oder ein Asset nötig wird: vor Integration konkrete Quelle,
  Urheber, exakte Lizenz, Nutzungs-/Verkaufsbedingungen, Änderungs-/Weitergabeauflagen und
  technische Herkunft prüfen; danach Credits/Notices ergänzen. Unklare oder restriktive
  Quellen nicht verwenden.

**Abnahme:** fokussierte Godot-Headless-Tests, kompletter relevanter CI-Slice, manuelle
Animations-/Lesbarkeitsprüfung und dokumentierte Lizenzprüfung für jedes neu integrierte
Fremd-Asset. Keine GTA-Assets oder -Animationen.

## Noch offene Designentscheidungen

- Standardtaste und exakter Halte-/Auswahlrad-Vertrag nach InputMap-Audit.
- Ob die verbale Variante pro Taste/Untermenü gewählt wird oder automatisch zur Geste passt.
- Umfang der Inhaltseinstellungen und lokale Alters-/Inhaltskennzeichnung.
- Welche NPC-Profile tatsächlich auf Polizei-/Fraktionseskalation zugreifen.

Diese Entscheidungen werden vor dem Gameplay-Rollout mit Bestandsprüfung und Tests
festgelegt; die Implementierung erfolgt inkrementell, nicht als ein großer Umbau.
