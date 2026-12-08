# Phase 88 — NPC-Animationsbibliothek

## Ziel und Grenzen

Die Phase ergänzt die vorhandenen Charaktere, statt ihre GLB-Rigs oder deren importierte
Locomotion-Clips zu ersetzen. Die prozeduralen Bone-Posen werden nach dem manuellen
`AnimationPlayer.advance()` auf das Skelett gemischt. Bone-Namen, `GLBHumanoidRig.bones`,
`BoneAttachment3D`, Wunden, Tod/Pose-Pool-Reset und die vorhandenen Charaktermodelle
bleiben die Integrationsbasis. Die Sitz- und Animationsarbeit ändert nicht die NPC-Schadens-
oder Kampfregeln, abgesehen vom Zeitpunkt, an dem ein bereits ausgelöster Nahkampftreffer
angewendet wird.

Nicht enthalten sind neue Charakter-Assets, allgemeine Sitzmarker für alle Weltobjekte,
Spieler-Interaktion mit Bänken und die Welt-Cutscene-Werkzeuge aus Phase 89.

## Datenkatalog

`tools/npc_anim_build.py` ist die autoritative Quelle und generiert
`scripts/npc/anim_pose_lib.gd`. Der aktuelle Katalog hat **183 Posen und 96 Clips**:

| Kategorie | Clips |
|---|---:|
| ambient | 14 |
| combat | 11 |
| idle | 22 |
| panic | 2 |
| police | 4 |
| react | 16 |
| sit | 6 |
| talk | 12 |
| vehicle | 4 |
| walk | 5 |

Der Generator prüft die Posenwerte, FSM-State-Fallbacks, Clip-Key-Reihenfolge, Masken,
Event-Zeitpunkte und geschlossene Loops. Die sechs Fallbacks sind `ALLTAG → idle_stand`,
`PANIK → panic_freeze`, `FLUCHT → run_panic`, `ANGRIFF → aim_pistol`,
`FOLLOW → idle_stand` und `KAMPF → fight_guard`; situative KI- und Waffenaktionen
können sie überschreiben.

## Ereignisse und Kampf

`NpcAnimLibrary.clip_event` meldet Clip-Events beim Überqueren ihrer Zeitmarke, auch über
den Loop-Übergang. `GLBHumanoidRig` reicht sie als `pose_event` weiter. Ein Nahkampfangriff
merkt Ziel, Clip und Fallbackzeit vor dem Start der Pose vor. Trifft das `hit`-Event ein,
wird der Treffer sofort an diesem Animationsframe aufgelöst; der Timer deckt nur den Fall
ab, dass ein Event nicht geliefert wird. Trefferreichweite, Schaden und Zielvalidierung
bleiben die vorhandenen Spielregeln.

## Sitzen und Parkbänke

`NpcDummy.sit_at(transform, pose_clip, duration)` übernimmt einen Marker-Transform und hält
den NPC physikalisch an. Eine positive `duration` lässt den NPC automatisch wieder
aufstehen; `0` bedeutet unbegrenztes Sitzen. `stand_up()` beendet die Pose; Treffer, Tod,
Respawn und Recycling beenden sie ebenfalls. Auf den GLBs mit nativem `sentar` dient dieser
Clip als Unterkörper-Basis, während ein Sit-Overlay die Oberkörperaktion übernimmt. Modelle
ohne importierte Animationen verwenden die Vollpose `sit_bench`.

`ParkSystem` erzeugt sechs orientierte Bänke mit je einem gespeicherten Sitzmarker pro
aktivem Park. Ruhende zivile Besucher können in der Nähe einen freien Marker belegen.
Parkbesucher sitzen zufällig 10 bis 28 Sekunden; Zustandswechsel aus `ALLTAG`, Provokation,
Lasso, Treffer, Tod, Respawn und Recycling beenden das Sitzen. Der Headless-Test prüft die
zeitbegrenzte Sitzdauer und den Ausstieg in `KAMPF`. Reservierungen verhindern
Doppelbelegung und werden beim Aufstehen, Ungültigwerden oder Recycling des NPCs
beziehungsweise beim Entfernen der Parkdetails freigegeben.

## Validierung

Generator und Posevorschau:

```sh
python tools/npc_anim_build.py --check
python tools/npc_anim_preview.py
```

Die Vorschau landet unter `.cache/anim_sheets/` (Pillow erforderlich). Die FK-Diagnostik
prüft alle 30 Charakter-GLBs: **0 Warnungen**. Zusätzlich validiert sie die `sentar`-
Beckentracks in **22** nativen GLBs (Beckenhöhe 0,459–0,546 m); **8** Figuren ohne
importierte Animationen verwenden `sit_bench`. Die Vorschau zeigt die Sitzclips, ersetzt
aber keine Prüfung im Godot-Renderer.

Headless-Test und CI:

```sh
godot --headless --path . res://tests/phase88_test.tscn
```

Der Phase-88-Test prüft Katalog, Pose-Kompilierung, Clip-Integrität, GLB-Skelett und
manuelle Mischung, normale und gewrappte Events (auch bei langen Frames), native/
prozedurale Sitz-API samt Sitzdauer, `KAMPF`-Ausstieg und Freigabe einer Sitzreservierung,
eindeutige Parkbankmarker, Blick-Overlay und Pool-Reset. Er gehört im Workflow `Headless-Tests`
zu Slice `s`.

### Status dieser Arbeitsrunde

Bestanden sind der Generator-Check, Python-Syntaxkompilierung, GDScript-Parsing aller
Skripte unter `scripts/`, `tests/` und die FK-Diagnostik über die 30 GLBs. Ein früherer
Godot-4.7.2-Headless-CI-Lauf ist bestätigt: [Run 48039245350](https://github.com/AndrexTheDev/Aggro-Berlin/actions/runs/48039245350)
auf Remote-Commit `2aa2bdabe5096ac8c5090e05976e7880e5d10327` war mit 22/22 Jobs grün,
inklusive Compiler-Check und `phase87_test`. Der dortige Baum enthält jedoch weder den
Phase-88-Test noch diese lokalen Änderungen; der Lauf ist daher **Baseline, keine
Verifikation von Phase 88**. **Noch nicht bestätigt** sind Godot-Script-Load, der
Phase-88-Headless-Test, CI für diesen Stand und die Prüfung im Spiel. Lokal ist kein
Godot-Binary vorhanden. Phase 89 sollte erst nach diesen Laufzeitprüfungen beginnen.
