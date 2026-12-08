# Phase 89 — Cutscenes direkt aus der Spielwelt

## Ziel und Umfang

Die bisherigen Story-Cutscenes starten weiterhin über das KiezFon. Zusätzlich können
Spieler die drei Kampagnenkontakte an ihren Treffpunkten in Berlin aufsuchen und dort
persönlich ansprechen. Die Interaktion startet dieselbe Kapitel-, Voice- und
Missionslogik wie der Telefonanruf; authored deutsche Untertitel ergänzen das
prozedurale Simlinerisch als sekundäre Stilzeile. Es entsteht kein zweiter
Fortschritts- oder Missionspfad.

## Weltkontakte und Streaming

`WorldStorySystem` verwaltet Murat am Späti Kotti, Ronny an der Werkstatt Marzahn und
Jenny am Checkpoint Charlie. Kontaktfiguren werden innerhalb von 180 m aufgebaut und
erst jenseits von 220 m entfernt. Während einer Cutscene bleibt der Sprecher geladen.
Jede Figur basiert auf einem vorhandenen GLB-Rig, erhält eine gut erkennbare
Interaktionsmarkierung und stellt über `collision_layer = 32` denselben Raycast-/E-
Vertrag wie vorhandene POI-Servicepunkte bereit. Die Figuren werden nur in der Nähe
aufgebaut; außerhalb der Hysterese gibt es keinen aktiven NPC- oder Animations-Tick.

## Inszenierung und Ablauf

`StorySystem.start_world_cutscene()` nutzt die bestehende deutsche Untertitel-,
Simlish-Voice-, Skip-, Kapitel- und Missionsübergabe. In der Welt kommt `VoiceManager.say_npc()` für
räumliche Sprecherstimmen zum Einsatz; der bisherige KiezFon-Ablauf bleibt bei seiner
nicht-räumlichen Telefonstimme. Die Cutscene-Kamera verwendet für `wide`, `close`
und `low` die Weltpositionen von Spieler und Kontakt; sie bleibt also am tatsächlichen
Treffpunkt statt relativ zum Spieler-Screen-Offset. Bei Kontaktzeilen läuft eine
Talk-Pose, bei Spielerzeilen steht der Kontakt wieder neutral. Beim Ende werden Pose,
Kamera, Eingabesperre und Voice-Zustand zurückgesetzt. `start_cutscene()` ohne
Weltparameter erhält den bisherigen KiezFon-Ablauf.

## Prüfung

```sh
godot --headless --path . res://tests/phase89_test.tscn
```

Der Test prüft distanzbasiertes Spawnen/Entfernen, Kontakt-Hinweis und E-Start, aktive
Weltkamera und Sprecherpose, Close-Shot-Ziel, Sprechwechsel bei Spielerzeilen,
Streaming-Schutz während einer Cutscene, Aufräumen/Missionsübergabe sowie den
unveränderten Telefon-Fallback sowie deutsche Untertitel und die passende Bedeutung in
der Welt-Sprechblase. Der Test ist im Workflow `Headless-Tests` als Slice `t`
eingetragen.

## Status

Der Godot-4.7.2-Workflow [Run 48095092365](https://github.com/AndrexTheDev/Aggro-Berlin/actions/runs/48095092365)
auf Commit `148dcf1` ist **erfolgreich**: 336 Skripte wurden mit 0 Compilerfehlern
geladen, `phase89_test` meldet Weltkontakt, Kamera-/Actor-Staging, Missionsübergabe und
Telefon-Fallback als bestanden, und alle übrigen Jobs des Laufs sind grün. Zusätzlich
bestanden lokal GDScript-Parsing, YAML- und Generatorprüfung.
