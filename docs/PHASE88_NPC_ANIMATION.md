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
`scripts/npc/anim_pose_lib.gd`. Der Basisstand hatte **183 Posen und 96 Clips**; der aktuelle
Arbeitsbaum ergänzt die nicht-loopenden Spielerclips `consume_drink` und `consume_smoke` und
hat **183 Posen und 98 Clips**:

| Kategorie | Clips |
|---|---:|
| ambient | 14 |
| combat | 11 |
| idle | 22 |
| panic | 2 |
| police | 4 |
| react | 18 |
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
den Loop-Übergang. `GLBHumanoidRig` reicht sie als `pose_event`, `PlayerBodyMesh` als
`action_event` weiter. Ein Nahkampfangriff merkt Clip und Token vor dem Start der Pose vor.
Trifft das `hit`-Event ein, wird die Sphere-Query in diesem Animationsframe aufgelöst; ein
0,65-s-Fallback deckt ausbleibende Events ab. Waffentausch, Tod und bestehende Reichweiten-,
Bogen- und Zielregeln begrenzen den Treffer weiterhin.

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

Der Godot-4.7.2-Workflow [Run 48091721228](https://github.com/AndrexTheDev/Aggro-Berlin/actions/runs/48091721228)
auf Commit `2d4b512` ist **erfolgreich**: Script-Load/Compiler-Check prüfte 333 Skripte
mit 0 Fehlern, und `phase88_test` meldet alle 10 Checks grün (183 Posen, 96 Clips).
Auch die übrigen Headless-Slices des Laufs waren erfolgreich. Damit sind Katalog,
Pose-Mixer, Park-Sitzen und die zugehörigen Godot-Laufzeitprüfungen für Phase 88
verifiziert. Eine manuelle In-Game-Sichtprüfung bleibt ergänzend möglich. Phase 89
startet erst auf diesem verifizierten Stand.

### Spätere Spieler-Action-Erweiterung (Arbeitsbaum)

Der Bestand wird jetzt auch für klar begrenzte Spieleraktionen verwendet: `consume_drink` und
`consume_smoke` (nicht-loopend, Oberkörpermaske) sowie Third-Person-Nahkampf über abwechselndes
`punch_r`/`punch_l` für Fäuste. Die Tests prüfen Katalog-/Zuordnungsregeln und den Spielereintritt
in den Punch-Clip.
Diese nachträgliche Änderung ist lokal noch nicht mit Godot ausgeführt und hat noch keinen
CI-Nachweis; der oben verlinkte Lauf verifiziert nur den damaligen 96-Clip-Basisstand.
