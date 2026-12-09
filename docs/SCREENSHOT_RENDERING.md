# Screenshot rendering — feasibility check

## Ergebnis dieser Arbeitsrunde

Für einen belastbaren Screenshot des echten Spiels war der lokale Renderweg hier nicht
verfügbar:

- Die Projekt-Startszene ist `res://scenes/world/world.tscn`.
- Im Workspace ist weder `godot`, `godot4` noch ein Godot-Binary vorhanden.
- Es gibt keine gesetzte Display-/Wayland-Session und kein installiertes `Xvfb`.
- Die bestehende CI startet Godot 4.7.2 im Headless-Modus für Tests/Validierung; sie
  erzeugt oder veröffentlicht keine Spiel-Screenshots.
- `tools/npc_anim_preview.py` ist eine Pillow-Vorschau der prozeduralen Skelettposen,
  kein Screenshot der 3D-Spielwelt.

Daher wurden keine Bilddateien als „In-Game-Screenshots“ ausgegeben. Ein künstlich
ähnliches Bild wäre kein Beleg des tatsächlichen Spiels.

## Geeignete Renderwege

1. **Lokaler GUI-Lauf (bevorzugt für echte Gameplay-Bilder):** Godot 4.7.2 mit dem
   Projekt unter `scenes/world/world.tscn` starten, Szene laden lassen, gewünschte
   Kameraposition einstellen und über das Betriebssystem bzw. eine Godot-Capture-Aktion
   als PNG speichern. Das zeigt den tatsächlich laufenden Renderer und Gameplay-Stand.
2. **Deterministischer Godot-Capture-Runner:** Eine separate Capture-Szene startet die
   Spielwelt mit festem Spawn-/Kamerapunkt, wartet mindestens auf Imports, Chunk-Streaming
   und einen gerenderten Frame, ruft `get_viewport().get_texture().get_image()` auf und
   speichert PNGs unter `user://` oder einem übergebenen Zielpfad. Vorher muss der Runner
   in einer GUI-/Offscreen-Render-Session laufen; reines `--headless` garantiert keine
   sichtbare 3D-Ausgabe.
3. **CI-Artefakt:** Einen eigenen Screenshot-Job mit Godot 4.7.2, virtuellem Display und
   explizitem Renderer hinzufügen; Bilder nach dem Capture als Actions-Artefakt
   veröffentlichen. Das bestehende Headless-Test-Jobset sollte nicht stillschweigend in
   einen Grafikjob umgewandelt werden. Ein solcher Job ist noch nicht eingerichtet oder
   verifiziert.

## Nächster Schritt, wenn Rendering verfügbar ist

Ein Capture-Szenario mit mindestens drei klar reproduzierbaren Blicken (Innenstadt,
Industriebrache mit Wrack/Ruine, Wald mit Treehouse) aufsetzen. Pro Bild Spawnpunkt,
Kamera, aktive Chunk-Koordinaten, Renderer und Auflösung protokollieren. Die Screenshots
erst nach einer echten Godot-Renderprüfung als Spielbilder kennzeichnen.
