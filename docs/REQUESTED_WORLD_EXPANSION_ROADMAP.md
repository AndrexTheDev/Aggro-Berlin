# Roadmap — erwachsener Berlin-/Brandenburg-Ausbau

## Zweck und Leitplanken

Diese Roadmap fasst den Ausbauwunsch in überprüfbare Inkremente. Das Spiel ist ausdrücklich
für Erwachsene ab 18 gedacht. Die GTA-6-Referenz beschreibt eine Qualitätsrichtung für
Animation, Reaktion und Weltinszenierung; Inhalte, Code und Assets werden nicht übernommen.

Jeder Schritt soll an bestehende Systeme anschließen, deterministische Tests erhalten und
vor einem größeren Rollout im Zielrenderer sowie im Performance-Budget geprüft werden.
Neue Assets werden erst eingebunden, wenn Quelle, Lizenz, technische Eignung und
Selbstständigkeit der Dateien nachvollziehbar verifiziert sind. Unsichere oder restriktive
Lizenzen werden nicht verwendet. Für dieses Repository gilt außerdem: keine ungeprüften
Quaternius-Neuimporte; die vorhandenen Kopien und ihre Provenienz sind separat in
`assets/models/CREDITS.md` dokumentiert.

## In-Repo-Bestandsaufnahme

| Bereich | Vorhandene Basis | Offene Lücke aus dem Auftrag |
|---|---|---|
| Substanzen | `IntoxLib` hat im aktuellen Arbeitsbaum 7 Einträge, 4 Klassen, 13 Effekt-Schlüssel; `IntoxSystem` verwaltet Einnahme, Vorrat, Rausch und Kater. Der Späti bietet jetzt auch legale Zigaretten mit Spieler-Smoke-Clip. | Cannabis, Kokain und Ecstasy fehlen noch. Der Bestandstest, POI-Kauf und Clipvertrag wurden für Tabak erweitert. Bei weiteren Stoffen werden strafbare Einnahme, Erwerbskanal und Beschlagnahme als getrennte Policy-Felder modelliert; die konkrete Zuordnung muss quellengeprüft werden. |
| Spieleranimation | GLB-Spieler riggt Locomotion und Aim-IK; NPC-Bibliothek enthält Rauch-/Trinkposen, `punch_r/l`, `kick_r/l`, `throw` und Clip-Events. | Bier/Korn und Tabak sind auf kurze Third-Person-Trink-/Rauchclips geroutet. Punch- und Kick-Treffer werden im Third-Person am jeweiligen `hit`-Event aufgelöst; First-Person nutzt den direkten Fallback, bei fehlendem Event greift ein Timeout. Waffenspezifische Schlaganimationen bleiben offen. |
| Nahkampf / Werfen | `MeleeSystem` und Spielerkick nutzen jeweils eine einzelne Sphere-Query zum animierten Trefferzeitpunkt und wenden dann Schaden/Impuls, Reaktionen, Lärm, Heat und Haltbarkeit an. Kräftige Nahkampftreffer lösen jetzt eine Full-Body-Stagger-Pose aus; leichte Treffer behalten die Trefferort-Pose. NPC-Brawls verwerfen Pending-Treffer bei Abbruch, Gegnerwechsel oder wenn der NPC vom Spieler provoziert, in ein Fahrzeug gesetzt, getötet oder per Pool-Reuse umkonfiguriert wird. `PhysicsGrabber` wirft geeignete RigidBodies mit Physikimpuls. | Punch-/Kick-Trefferfenster sind an vorhandene Clips gekoppelt. Combo-Folgen mit vielfältigeren Reaktionen, Block-/Ausweichfenster und situative Prop-Würfe sind noch offen. |
| Missionen / Story / Dialog | `MissionSystem` hat einen festen Katalog mit einer dreiteiligen, reihenfolgegebundenen und persistierten Kurierroute; `StorySystem` verknüpft Storykontakte und Kapitel; Weltkontakte sind proximity-gestreamt. Stimmen und Dialoge sind prozedural. | Weitere Nebenmissionen, Geiselnahmen und Dialogreaktionen müssen die bestehenden Missions- und Story-Zustände nutzen, statt parallele Fortschrittssysteme einzuführen. |
| Tierwelt / Umland | Vegetation und chunkbasierte Props sind deterministisch; die Weltkarte ist stilisiert und komprimiert. Vorhandene Nature-Modelle sind Bäume und Busch. | Keine passenden Tiermodelle im Bestand gefunden. Es fehlen Tierverhalten, Platzierung, Laute und eine erkennbare Brandenburg-Umland-Ökologie mit Dörfern/Wäldern. |

Diese Bestandsaufnahme ist eine Repository-Prüfung, keine Rechtsberatung und keine externe
Lizenzverifikation. Die aktuelle Änderung nutzt ausschließlich bereits enthaltene Posen/Clips
und fügt keine heruntergeladenen Assets oder externen Bibliotheken hinzu.

## Umsetzung in Reihenfolge

### A — Substanzkatalog und Darstellungsregeln

1. Vollständige Feld- und Testinventur für `IntoxLib`, `IntoxSystem`, POI-/Hehler-Menüs,
   Save/Load, Beschlagnahme und bestehende Phasenverträge.
2. Für Tabak, Alkohol, Cannabis, Kokain und Ecstasy in-world-Kategorien, Erwerbsorte,
   Rechtsstatus, Wirkungsabstraktion und Darstellung festlegen. Die Rechts-/Verkaufsregeln
   müssen vor dem Flaggen von Cannabis als „legal“ oder „illegal“ quellengeprüft werden.
3. Daten, Effektvektoren, Vorrats-/Kaufpfade, Alterskontext (18+), Lokalisierung und Tests
   zusammen ändern. Keine Überdosis-, Abhängigkeit- oder medizinischen Anleitungsmechaniken
   ergänzen, ohne sie ausdrücklich als Spielmechanik neu abzustimmen.
4. Pro vorhandener Spielerpose eine passende, kurze Aktion routen; nicht verfügbare
   Darstellung bleibt lieber neutral als falsch zugeordnet. Test: Katalogintegrität,
   Konsumroute, Save/Load, Einkaufsorte, Third-/First-Person-Verhalten.

### B — Spieler-Nahkampf und Wurfaktionen

1. Animierte Angriffs- und Erholungsfenster ergänzen; Angriffe sollen nicht bei jedem
   Eingabeframe die gleiche Pose neu starten. Trefferzeit und Clip-Event synchronisieren,
   Reichweite/Bogen beim aktiven Trefferframe erneut validieren.
2. Leichte Combo-Abwechslung, Trefferreaktionen, Block-/Ausweichfenster und getrennte
   Reaktionen für Faust, stumpfe Waffe und Stichwaffe als eigene, testbare Schritte.
3. Geeignete RigidBody-Props dürfen mit vorhandener Physik geworfen werden. Abgrenzen:
   Masse-/Wurfgrenzen, Kollisionsschaden, NPC-Reaktion, Rückholung/Verbrauch, Mehrfachtreffer
   und Missionsziele. Geiselnahmen erst als Folgeaktion mit klaren Zustandsübergängen
   (ergibt sich, bedroht, befreit, entkommt, verletzt) aufbauen.
4. Test: Clip-Events, Zustandswechsel, Zielvalidierung, Cooldown, FP/TP, Abbruch durch Tod,
   Waffentausch und Menüs. Performance: nur punktuelle Queries, keine zusätzlichen
   Per-Frame-Suchen oder Licht-/Partikeldauerläufe.

### C — Missionen, Nebenmissionen und Dialoge

1. Geiselnahmen nicht als isolierte Sandbox-Aktion: Auftraggeber, Tatort, Fluchtweg,
   Zeugen/Polizei, Verhandlung/Übergabe und Folgen in Kiez-Ruf einbetten.
2. Nebenmissionen über `MissionSystem`/`MissionCatalog`, Beziehungen über vorhandene
   `StorySystem`-/`FactionSystem`-Zustände; Dialoge und Audio über vorhandene
   `VoiceManager`-/`BerlinDialogueBank`-APIs. Keine neue Missionsautorität aufbauen.
3. Test: Mission speichern/laden/abbrechen/abschließen, Polizei-/Rufreaktionen,
   Dialogzustand und Cleanup der gestreamten Akteure.

### D — Tiere und Brandenburg-Umland

1. Vor Asset-Auswahl Lizenzquellen prüfen. Kandidaten müssen Tiere der gewünschten Arten
   (Insekten, Tauben, Wildschweine, Rehe, Eichhörnchen, Katzen, Ratten) technisch passend,
   low-cost und frei nutzbar abdecken; falls nicht, kleine stilisierte Eigenmodelle/-laute
   statt unklarer Downloads.
2. Ökologische Verteilung nach Habitat: Insekten an Grün/Wasser, Tauben im Stadtbereich,
   Kleintiere an Gärten/Parks, größere Wildtiere abseits dichter Straßen; Nacht-/Tages- und
   Distanzverhalten. Keine Tiere als zufällige Deko mitten auf Fahrbahnen.
3. Vegetation variieren und ländliche Siedlungen/Waldkanten als deterministische,
   cache-versionierte Chunk-Features hinzufügen. Bestehende Kartenmaßstäbe, POIs,
   Chunk-Limits und iGPU-Budget nicht unbemerkt verändern.
4. Tierlaute als sparsame räumliche Ambience mit Abstands-/Stimmenlimit; Wegstreaming muss
   Audio und Actor-Pools sauber freigeben.
5. Test: gleiche Seed-Geometrie, Arten-/Habitatregeln, Streaming-Spawn/Despawn, Audio-Cap,
   Lizenzinventar, Geometrie-/Draw-Call-/CPU-Budget.

## Arbeitsmodus und Definition of Done

- Ein Inkrement pro Änderung: begrenzter Umfang, vorhandene Architektur verwenden,
  Ablehnungs-/Abbruchpfade mitprüfen.
- Bei Asset-Inkrementen die Quelle und exakte Lizenz in `CREDITS.md` dokumentieren, die
  Lizenzdatei bzw. belastbare Quellseite archivieren/verlinken und Selbstständigkeit,
  Dateigröße, Import und Laufzeitpfad verifizieren.
- Headless-Test, Script-Load/Parser, `git diff --check` und passende Integrations-/Budgettests
  ausführen. Wenn die lokale Godot-Laufzeit fehlt, ausdrücklich offen markieren und CI als
  verbleibenden Gate benennen.
- Keine GTA-Assets, keine Inhalte mit unklarer Lizenz und keine Behauptung visueller Parität.
