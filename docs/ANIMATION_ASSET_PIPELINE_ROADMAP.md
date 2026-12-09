# Roadmap: kombinierte Animations-, Asset- und Beschriftungs-Pipeline

Stand: 2026-12-04. Diese Roadmap übernimmt den Kombi-Masterprompt als Arbeitsauftrag. Sie inventarisiert den bestehenden Zustand und ordnet Werkzeuge zu; sie ist **keine Behauptung von GTA-V-Parität**. Dafür fehlen noch repräsentative Godot-Renderer-Prüfungen und Messungen auf dem Ziel-Laptop. Laufzeitlogik bleibt in Godot; Blender ist ein headless Autorierungs-/Exportwerkzeug; statische, lesbare Beschriftungen können als 2D-PNG/Atlas entstehen.

## Phase 1 — Inventar und Zuordnung

### Verifizierter Bestand

- **Charaktermodelle:** 30 GLBs unter `assets/models/characters/`. GLB-JSON-Audit: 22 enthalten dieselben zehn Animationen (`parado`, `andar`, `correr`, `pular`, `apontar`, `empurrar`, `acenar`, `torcer`, `sentar`, `comemorar`); acht enthalten keine nativen Clips. `GLBHumanoidRig` bindet ein gemeinsames 19-Bone-Skelett an den vorhandenen Scitizia-Rig. `AnimationPlayer` wird manuell getickt, damit die Godot-Pose-Overlays danach deterministisch angewandt werden.
- **Godot-Posebibliothek:** `tools/npc_anim_build.py` erzeugt `scripts/npc/anim_pose_lib.gd`; `python3 tools/npc_anim_build.py --check` besteht mit 183 Posen und 98 Clips. Die Bibliothek liefert maskierte, prozedural aus Key-Posen interpolierte Aktionen/Overlays und Events; das ist kein Blender-Action-Export.
- **Framework-Census:** vorhandene Audit-Suite (`tests/audit_animations_and_states.gd`) kennt den einen aktiven GLB-`AnimationPlayer`-Pfad. Im Projekt gibt es keinen belegten `AnimationTree`-/BlendSpace-Aufbau. Die einzige gefundene `create_tween()`-Laufzeitverwendung ist Audio-Snapshot-Mischung in `scripts/core/sound.gd`; Bewegungsübergänge benutzen derzeit Code, `AnimationPlayer.play(..., blend)` und eigene Interpolation.
- **2D-/Beschriftungsbestand:** Straßen- und POI-Namen werden überwiegend als `Label3D` zur Laufzeit gerendert; Transit-/Tram-Informationen und HUD-Texte sind ebenfalls dynamisch. Es wurde noch kein PNG-Fahrplan-/Haltestellenatlas und kein dedizierter 2D-Buildskript-Pfad gefunden.
- **Headless-Authoring:** vorhandene Blender-Pipeline baut statische Geometrie, nicht Charakter-Animationsclips. `tools/npc_anim_build.py` ist ein Python-Daten-/GDScript-Generator und darf nicht mit einem Blender-Animator verwechselt werden.

Die Dateisuche umfasste GDScript, Szenen, Tests, Animations-/Tween-APIs, typische Bone-/Transform-Steuerung, Fahrzeugteile, Welt-Props und Beschriftung. Statische Positionierungs- und Gameplay-Aufrufe wurden nur dann als Animation eingeordnet, wenn sie tatsächlich über die Laufzeit bewegt/überblendet werden.

### Inventarliste und Werkzeug-Zuordnung

| Familie / Zweck | Aktuelle Fundorte und Umsetzung | Ziel-Kombination | Einschätzung: Bewegungsqualität und 8-GB/iGPU-Tauglichkeit |
|---|---|---|---|
| NPC-/Zivilisten-Lokomotion | `scripts/npc/glb_humanoid_rig.gd`, `scripts/npc/npc_anim_library.gd`, `scripts/npc/anim_pose_lib.gd`, `scripts/npc/npc_ai.gd`, `scripts/npc/npc_dummy.gd`; gemeinsames Rig, native Idle/Walk/Run-Clips plus prozedurale Overlays, Hysterese und 0,25-s-Wechselblend | **Kombination:** Headless Blender nur für fehlende/zu reparierende Rig-gebundene Clips; Godot für speedabhängige Clipwahl, Blend, Look-at, IK, Zustands-/Reaktions-Overlays und Distanzbudget | Gute Basis und geringe Datenredundanz; Hysterese/Clips sind getestet. Start-/Stop-Gewicht, Richtungswechsel, Fußkontakt/Sliding und Zielgerät-Profiling sind nicht belegt. GTA-V-Niveau ist damit nicht nachgewiesen. Shared Rig und wenige Tracks passen grundsätzlich zum Budget; NPC-CPU-/RAM-Peaks brauchen Messung. **Hoch.** |
| NPC-Aktionen, Kampf, Sitzen, Reaktionen, Tod | `npc_anim_build.py` / `anim_pose_lib.gd` (98 Clips), `npc_anim_library.gd`, `glb_humanoid_rig.gd`, `humanoid_rig.gd`; Bone-Masks, Look-At, Clip-Events, Sitz-/Kampfzustände, Fall-/Tod-Overrides | **Godot** für StateMachine/Überlagerungen, Events, Timing, IK und Fallback-Rig; **Headless Blender** nur für klar fehlende, gemeinsam riggbare gekoppelte Clips | Umfangreiche Abdeckung und Tests für Clipintegrität, Blending, Events und Reset. Poseausdruck/Footwork über visuelle QA und Framerate bei NPC-Menge offen. Schlanke Shared-Bone-Struktur ist budgetfreundlicher als individuelle Dense-Bakes. **Hoch/Mittel.** |
| Spielerbewegung und Ego-Viewmodel | `scripts/player/player_controller.gd`, `body_mesh.gd`, `viewmodel.gd`, `melee_system.gd`, `weapon_system.gd`, `scripts/core/proc_anim.gd`; Ego-Arme/Aktionen prozedural, Third-Person über Humanoid-Rig; Spring-Recoil und Look-/Arm-IK | **Godot** für Input, Bewegung, Kamera, prozedurale Ego-Aktionen, Recoil und Blend; **Kombination** nur falls ein gemeinsames Spieler-Rig/GLB-Clip für eine konkrete Aktion technisch besser passt | Reaktionsarm und ohne zusätzliche Clip-Assets im Ego-Viewmodel; bestehende Aktions-/Abbruchtests. Der Viewmodel-Primitive-Look und natürliches Körpergewicht sind nicht mit GTA V gleichzusetzen; Pose-/Sichtfeld-QA bleibt wichtig. **Hoch.** |
| Straßenfahrzeuge: Rad, Karosserie, Federung und Einstieg | `scripts/vehicle/sandbox_vehicle.gd`; vier `VehicleWheel3D`s, dynamische Fahrphysik und sichtbare Rad-/Schaden-Zustände; `on_interact()`/`_exit()` verwalten Spieler-Sichtbarkeit, Prozess und Kamera | **Godot** für Geschwindigkeit, Radrotation, Lenkung, Federung, Fahrreaktion, Kamera und Sitz-/Einstiegszustand; **Kombination** mit Blender-Pivots/Clips erst nach Klärung der passenden Tür-/Sitzgeometrie | Fahrphysik und Reifenreaktionen sind in Tests vertreten; sichtbares Karosserie-Wanken und animierter Tür-/Körper-Einstieg sind nicht als durchgängiger Clipablauf belegt. Physik bleibt CPU-relevant; Animation muss leichtgewichtig bleiben. **Hoch.** |
| Motorrad, Boot, Fluggeräte und Panzer | `sandbox_bike.gd` (Lean/Wheelie), `sandbox_boat.gd`, `sandbox_plane.gd`, `sandbox_heli.gd` (separat rotierende Rotoren), `sandbox_tank.gd` (Turm/Rohr); Bewegung überwiegend Physik und Transform-Code | **Godot** für zustands-/inputabhängige Physik und Pivots; **Kombination** für Blender-gebaute Fahrzeugteile und gekoppelte Gelenkclips, wenn importierte Pivots/Geometrie es erfordern | Kernmechaniken und Regressionstests vorhanden; glaubwürdige Gewichtsverlagerung je Fahrzeugfamilie, sichtbare Lenker-/Steuerbewegung und Zielhardware-Profiling sind nicht geschlossen nachgewiesen. Keine aufwendigen Bake-/Simulationsdaten nötig. **Hoch.** |
| Bahn/Bus/Tram, Türen und Ein-/Ausstieg | `scripts/world/transit_system.gd`, `transit_bus.gd`, `tram_line.gd`, `transit_door.gd`; Routenbewegung und sanftes Yaw in Code, die Tür schaltet primär die Interaktionskollision; Einstieg/Ausstieg setzt Spielerposition und -rotation | **Kombination:** Blender liefert nötige Türflügel/Scharnierpivots und kurze mechanische Clips; Godot synchronisiert Haltezustand, Tween-/Code-Blending, Kollision, Spieleranker und Gameplay | Routen-/Boarding-Logik wird getestet, aber ein sichtbarer Tür- und Körper-Einstiegsablauf ist nicht belegt. Hier ist der Unterschied zwischen funktionierendem Gameplay und glaubwürdiger Animation klar. Mechanik-Clips sind klein und gut teilbar. **Hoch.** |
| Weltzustände und Props | `day_night.gd`, `weather_system.gd`, `sandbox_fire.gd`, `destructible.gd`, `destruction_system.gd`, `transit_door.gd`, diverse Services; Shader-/Parameterblends, Physik/Code und diskrete Zustandswechsel; kein allgemeines Tween-System für Props gefunden | **Godot (Code/Tween/Shader)** für dynamische Zustände; **Kombination** nur für neue bewegliche Teile mit echtem Gelenk/Pivot (z. B. Tür, Klappe, Kranarm) | Zustands-/Gameplay-Tests existieren; einzelne Prop-Übergänge sind teils diskret und ihr visueller Eindruck nicht zentral geprüft. Shader/Tweens auf Material-/Transform-Parametern sind speicherschonend, müssen aber Draw-/Overdraw-Budget einhalten. **Mittel.** |
| Straßen-, Haltestellen- und Fahrplanbeschriftung | `world_streamer.gd` (`Label3D`-Straßennamen), `poi_builder.gd`, `safehouse_builder.gd`, `tram_line.gd` und UI-Canvas-Zeichnung; Text meist dynamisch | **2D-Python (Pillow/Cairo) → PNG/Atlas**, auf Godot-Träger-Mesh/Material; Godot behält dynamische Namen, Linienzustände, Platzierung und UI. Keine Textgeometrie aus Blender | Der vorhandene dynamische Text braucht keinen Asset-Speicher, doch Schärfe/Lesbarkeit kleiner diegetischer Schilder und Fahrpläne ist nicht als Atlas geprüft. PNG/Atlas nur für statische Layouts; dynamische Namen/Zeiten bleiben Text. **Mittel.** |
| Story-/Interaktionssequenzen und Missionsmarker | `docs/PHASE89_WORLD_CUTSCENES.md`, `scripts/core/story_system.gd`, `world_story_system.gd`, diverse Missions-/Service-Skripte; Zustands-/Positionscode und Marker, kein allgemeiner Character-Cutscene-Player etabliert | **Godot** für Regie, Trigger, Kamera, Zustands-/Abbruchlogik; **Kombination** nur bei tatsächlich benötigten Charakter-/Prop-Clips; **2D-Python** für statische Weltgrafik | Gameplay-/Resetpfade sind auditierbar, aber vollständige natürliche Ein-/Ausstiegs- und Interaktions-Choreografie ist noch offen. Kamerapfade/Animation dürfen Steuerung, Kollision und Streaming nicht umgehen. **Mittel.** |

### Qualitäts- und Budgetbewertung (Baseline)

- **Nicht als GTA-V-Parität ausgeben:** weder Headless-Tests noch Clipzahlen beweisen glaubwürdige Gewichtsverlagerung, Foot-Planting oder sauberes Bild im Spiel. Ziel ist ein Qualitätsmaßstab; Abnahme braucht Rig-Wiedergabe im Godot-Renderer und Bewegungs-/Übergangschecks.
- **RAM:** 30 Figuren mit gemeinsamem Rig und 22 identischen Clip-Sets reduzieren Redundanz; acht Figuren ohne native Clips fallen auf die Godot-Posebibliothek zurück. Speicher in MB pro Instanz und Spitzen-RAM auf einem 8-GB-System sind noch nicht gemessen.
- **CPU/iGPU:** vorhandene Mesh-/Skelett-/Spring-Operationen sind leichtgewichtig ausgelegt; es fehlt jedoch ein dokumentiertes aktives-NPC-Profil inklusive unsichtbarer/ferner Actors. Distanz-LOD, Tick-Reduktion oder Pause müssen anhand eines reproduzierbaren Belastungsfalls geprüft werden.
- **Godot-Blend:** `AnimationTree` ist nicht Voraussetzung. Vor Einführung ist gegen den vorhandenen manuellen `AnimationPlayer`-Crossfade und `NpcAnimLibrary` zu messen; nicht parallel zwei Systeme betreiben, ohne einen getesteten Nutzen.
- **Beschriftung:** bei Beschriftungen bleibt Text/TextMesh-Laufzeit in Godot nur dort, wo Inhalt dynamisch ist. Statische Schilder, Zieltafeln und Fahrpläne werden als 2D-Textur/Atlas erzeugt und nicht in Blender-3D-Text umgewandelt.

## Phase 2 — Pfade und Konventionen

Diese Struktur wird jetzt angelegt, ohne Animationen, GLBs, Texturen oder Laufzeitcode zu ändern:

- `tools/blender/scripts/animations/` — deterministische Blender-CLI-Skripte; ausführen ausschließlich als `blender --background --python <skript.py>`.
- `assets/models/animated/` — geprüfte GLB-Laufzeitziele; keine parallelen Kopien bestehender Charaktere/Clips.
- `tools/2d_assets/scripts/` — Pillow-/Cairo-Buildskripte für statische Typografie-/Beschriftungstexturen.
- `assets/textures/generated/signage/` — kompakte PNG-/Atlas-Ausgabe für Godot. Temporäre Render-/Exportzwischenstände kommen unter `.cache/` bzw. als CI-Artefakte, nicht als zufälliger Git-Buildmüll.

### Konventionen für die nächsten Batches

- **Rig:** vorhandenes Scitizia-kompatibles 19-Bone-Rig als Ausgangspunkt. Bone-Mapping in `tools/npc_anim_build.py` (u. a. `Quadril`, `Coluna`, `Peito`, `Pescoco`, `Cabeca`, `Braco_E/D`, `Antebraco_E/D`, `Mao_E/D`, `Coxa_E/D`, `Canela_E/D`, `Pe_E/D`) bleibt maßgeblich. Keine Mikrobones ohne belegte Gameplay-/Qualitätsfunktion.
- **Clip-IDs:** künftig in Godot kanonische englische `lower_snake_case`-IDs (z. B. `idle`, `walk`, `run`, `sprint`, `jump`, `land`, `crouch`, `enter_vehicle`, `exit_vehicle`, `aim`, `interact`, `melee`, `shoot`); bestehende GLB-Namen wie `andar` werden über eine explizite Zuordnung beibehalten, nicht unbemerkt umbenannt.
- **Pivots/Einheiten:** Blender 1 Einheit = 1 m; angewandte Objekt-Skalierung; `Y` oben. Fahrzeugmeshes folgen der vorhandenen Spielkonvention `+Z` nach vorn; Humanoid-Ausrichtung bleibt beim Source-Rig und wird nicht blind umorientiert. Mechanische Pivot-Knoten erhalten sprechende Namen wie `<Part>Pivot`; lokale Achse und Drehrichtung werden im Builder dokumentiert. Export ohne Kameras/Lichter/Construction-Meshes.
- **Keyframes:** nur erforderliche Keys; Loop-Ende stimmt mit Loop-Anfang überein; Antizipation/Follow-through über gezielte Keys/Easing statt Dense-Bakes. Shared Rig/Clipressourcen bevorzugen.
- **Iterationen:** maximal drei gezielte Läufe je Clip/Animation: (1) Hierarchie/Kernpose, (2) Timing/Weight shift/Loop, (3) Export + Godot-Prüfung. Nach jedem Lauf CLI-Exitcode, Actions/NLA, Track-/Boneziele, GLB und Logs kontrollieren. Keine Cycles-/High-Poly-/Subsurf-Schleifen, Cloth-/Softbody-Bakes oder komplexen Blender-Shader.
- **Datenaufteilung:** Godot besitzt Zustände, Eingaben, Geschwindigkeit, Physik, Blend, Kollision, Streaming, Kamera, LOD und Gameplay. Blender besitzt authored Geometrie, schlanke Rigs, gekoppelte mehrteilige Clips und Korrektur falscher Pivots. 2D-Python besitzt nur statische Rastergrafik/Textur-Atlanten.

## Phase 3 — Prioritäten und Batch 1

Batches umfassen 2–4 konkrete Clips/Animationsfälle und ändern keine Gameplay-Regeln, bevor der jeweilige Übergangsvertrag getestet ist.

### Batch 1 (Vorschlag, noch nicht implementiert)

Vier NPC-Lokomotionsclips für dasselbe vorhandene Shared Rig: **`start_walk`, `stop_walk`, `start_run`, `stop_run`**. Diese schließen die auffälligste Lücke zwischen statischen Idle/Walk/Run-Loops und bewegungsabhängigem Körpergewicht. Godot behält Geschwindigkeitswahl, Hysterese und Blend; Blender liefert nur klare, sparsame Antizipations-/Abbrems-Keyframes, falls die vorhandenen Clips nach Renderer-Playback diese Übergänge nicht abdecken. Vor einem GLB-Export werden Track-/Root-Konventionen und die Clip-Zuordnung geklärt. Korrektheit: nahtlose/saubere Startpose, kein unerwarteter Root-Drift, keine Pose-Sprünge beim Crossfade, Clip- und Bone-Integrität. Visuelle Annahme erst nach Godot-Wiedergabe; Headless genügt nicht.

**Nächster Hochprioritäts-Batch danach:** Fahrzeug `enter_vehicle`/`exit_vehicle` und transitbezogene Türbewegung als Kombination aus authored Clips/Pivots und Godot-Sitz-/Kollisionszustand. Das verlangt vor Umsetzung einen Testplan für Abbruch (Tod, Fahrzeugwechsel, Kollision), Tür-/Sitzanker und Rückkehr der Sichtbarkeit/Kamera.

## Phase 4 — technische Qualitäts- und Performance-Gates

Pro Batch: Script-Load/Parser, deterministischer Builder und Fehlerlog; Action-/NLA-/Track-/Bone-/Pivot-Prüfung; GLB-Bounds, Scale, Ressourcen und Import in die exakte Godot-Version; Übergangstests mit Grenzgeschwindigkeiten und Abbruchfällen; visuelle Referenz-Wiedergabe im Godot-Renderer. Bei locomotion zusätzlich Loop-/Foot-contact-/Root-drift-Probe. Bei mechanischen Teilen zusätzlich Pivot-Sweep, Kollisionszustand und Gameplay-Synchronität.

Vor einer Aussage „8 GB/iGPU-tauglich“: dieselbe reproduzierbare Szene auf Zielhardware mit definierter NPC-Zahl/Distanzverteilung testen; CPU-Framezeit (Median/P95), Draw Calls, GPU-/Render-Framezeit und Prozess-RAM/Peak-RAM protokollieren. Unsichtbare/ferne Figuren pausieren oder mit reduzierter Update-Rate betreiben, sofern Tests zeigen, dass Pop-in/State-Drift vermieden werden. Headless CI deckt Parsing, Daten, Zustände und Import ab, nicht Bildqualität oder echte Laptop-Framerate.

## Phase 5 — Abschlussübersicht

Nach jedem Batch Stand aktualisieren: Clips/Mechaniken in Godot, authored Blender-GLBs, 2D-Texturatlanten, geänderte Dateien, Tests, CPU/RAM-/Draw-Call-Messungen, Renderer-Playback und offene Zielgeräte-QA. Keinen Qualitäts- oder Hardware-Erfolg aus reinen Strukturdaten ableiten.

## Vorhandene relevante Prüfpfade

- `python3 tools/npc_anim_build.py --check` — Posen-/Clipdaten prüfen.
- `python3 tools/npc_anim_preview.py` — Posekontaktbogen (Pillow; ersetzt keine Godot-Wiedergabe).
- `tests/phase88_test.gd`, `phase91_test.gd`, `phase53_test.gd`, `phase36_test.gd`, `phase65_test.gd` sowie `tests/audit_animations_and_states.gd` — bestehende Clip-, Rig-, Blend-, Übergangs- und Resetabdeckung.
- `docs/PHASE88_NPC_ANIMATION.md`, `docs/PHASE91_NPC_LOCOMOTION.md`, `docs/PHASE97_CAMERA_ANIMATION_VEHICLE_SYSTEMS_PLAN.md` — frühere Umsetzungsschritte und verbleibende QA.
