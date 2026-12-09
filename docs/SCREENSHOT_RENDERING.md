# Screenshot rendering — feasibility check

## Ergebnis dieser Arbeitsrunde

Ein lokaler In-Game-Renderweg ist weiterhin nicht verfügbar: Im Workspace gibt es kein
Godot-Binary, keine Display-/Wayland-Session und kein installiertes `Xvfb`. Für die
NPC-Lokomotionsübergänge wurde deshalb ein gezielter Render-Capture in CI ergänzt:

- `tests/phase91_capture.tscn` rendert das echte Shared-Rig-Modell auf einer neutralen
  Bühne und speichert fünf Zustände (Idle plus vier Übergänge), jeweils Front und Seite.
- Der optionale Job `animation_visual_capture` im Headless-Workflow nutzt Godot 4.7.2,
  Xvfb und Software-OpenGL. Er läuft nur bei manuellem `workflow_dispatch`; normale
  Push-/Headless-Läufe bleiben unverändert.
- Lauf [48329043942](https://github.com/AndrexTheDev/Aggro-Berlin/actions/runs/48329043942)
  ist grün und hat das Actions-Artefakt `phase91-locomotion-transition-captures`
  (10 PNGs, sieben Tage Aufbewahrung) erzeugt. Die Frames sind echte Godot-Renderausgaben,
  aber eine isolierte Rig-Bühne — keine In-Game-Screenshots aus der Welt.
- `tools/npc_anim_preview.py` bleibt eine getrennte Pillow-/Strichfigur-Vorschau und kein
  Renderer-Nachweis.

Die Capture-Erzeugung ist technisch bestätigt; die Bilder selbst konnten in dieser Sandbox
wegen des gesperrten GitHub-Artefakt-Downloadhosts nicht in den lokalen Workspace geholt
und von mir visuell geprüft werden. Damit bleibt die ästhetische Abnahme offen. Ein
Software-OpenGL-Bild ist außerdem kein Leistungsnachweis für eine iGPU.

## Geeignete Renderwege

1. **Lokaler GUI-Lauf (bevorzugt für echte Gameplay-Bilder):** Godot 4.7.2 mit dem
   Projekt unter `scenes/world/world.tscn` starten, Szene laden lassen, gewünschte
   Kameraposition einstellen und über das Betriebssystem bzw. eine Godot-Capture-Aktion
   als PNG speichern. Das zeigt den tatsächlich laufenden Renderer und Gameplay-Stand.
2. **Gezielter Rig-Capture:** Bereits eingerichtet unter `tests/phase91_capture.tscn`.
   Das ist eine isolierte Pose-/Übergangsbühne mit zwei festen Kamerawinkeln; es lädt keine
   offene Spielwelt und prüft weder Chunk-Streaming noch Gameplay-Kamera.
3. **CI-Artefakt:** Der optionale manuelle Job `animation_visual_capture` im bestehenden
   Workflow ist eingerichtet und einmal erfolgreich gelaufen. Weil er nur bei manuellem
   Dispatch startet, werden normale Headless-Push-Läufe nicht in Grafikläufe umgewandelt.
   Der erste Artefaktlauf ist oben verlinkt; die Bilder warten noch auf menschliche
   Renderer-Review.

## Nächster Schritt, wenn Rendering verfügbar ist

Ein Capture-Szenario mit mindestens drei klar reproduzierbaren Blicken (Innenstadt,
Industriebrache mit Wrack/Ruine, Wald mit Treehouse) aufsetzen. Pro Bild Spawnpunkt,
Kamera, aktive Chunk-Koordinaten, Renderer und Auflösung protokollieren. Die Screenshots
erst nach einer echten Godot-Renderprüfung als Spielbilder kennzeichnen.
