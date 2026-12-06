# Phase 38 — „Audio/HL2-Sound“: SoundLib + HL2-Audio-Autoload

**Auftrag (2026-12-04, „Systematisch weiter“):** Schritt für Schritt Richtung
HL2-Niveau. Phase 38 schließt das größte verbliebene funktionale Defizit nach
dem Phase-37-Abschluss: **Das Spiel war komplett stumm** — kein einziger
`AudioStreamPlayer`/`AudioStreamPlayer3D`, kein `assets/audio`, keine
Audio-Zuordnung, nirgendwo. Half-Life 2 ist undenkbar ohne Audio
(Fußschritte je Oberfläche, Waffen-Events, Explosionen) — und jede GTA-
Referenz ebenso.

**Ergebnis (Status: implementiert + CI-verifiziert, 2026-12-06, Run
47642059736 — siehe D):**
Prozedurale SoundLib (14 Clips, 22,05 kHz mono 16-bit, ~113 KB PCM, **0
Fremdassets, 0 Lizenzfragen**), HL2-Audio-Autoload `Sound` (gepoolte
3D/2D-Player, max. 10, `get_play_counts()`-Diagnosehook), Fußschritte mit
Oberflächen-Parität über WorldStreamer-Meta-Tags (`sound_surface`) +
PhysicsMatLib-Umkehrmap, Schuss-Sound je Waffentyp, Explosions-Sound zentral
in `Gore.explode` (Granaten/Gasflaschen/Destruction), Ramm-Crash- und
Fleisch-Treffer-Sounds bei Fahrzeug-Impakt, Lande-Sound mit Sinkraten-
Lautstärke. iGPU-Gesetz unangetastet (reine CPU-Synthese).

## A — Diagnose
1. **Null Audio im Repo.** `grep -ri "AudioStream/AudioServer/AudioStreamPlayer"`
   über alle Quellen: keine Treffer; `assets/audio` existiert nicht.
   Kein Phase-*Test* prüfte Sound (ungetestet = nicht existent).
2. **HL2-Verhältnis.** Source speichert „material sound" direkt am
   `$surfaceprop` — genau die Achse, die Phase 36 mit PhysicsMatLib
   bereits materialisiert hat. Audio war die eine fehlende Verdrahtung.
3. **Keine fremdassetfreien Optionen für „echtes“ Audio.** Lizenzsaubere
   Downloads wären möglich gewesen (CC0), aber: Größe, Import-Cache,
   Laufzeit-GLB/WAV-Loads und Provenienz-Pflichten — bei einem iGPU-Ziel
   und diesem Deckungsgrad unnötig. Prozedurale Synthese ist deterministisch,
   ~120 KB, und für Schuss/Step/Explosion akustisch völlig ausreichend.

## B — Umsetzung
| Ort | Änderung | Zweck |
|---|---|---|
| `scripts/core/sound_lib.gd` (`class_name SoundLib`, RefCounted) | Statische Synthese: `_tone` (sinus/square/triangle-Chirp mit `exp(-4t/T)`-Hüllkurve), `_noise` (Weißes Rauschen → 1-poliger Tiefpass, `exp(-5t/T)`), `_bandpass`, `_mix`, `_wav` (AudioStreamWAV 22050 Hz mono, `bytes.encode_s16`). Clips: 6 Fußschritte je Oberfläche (hard/grass/wood/metal/ice/water), 4 Schüsse (pistol/smg/shotgun/rifle), explosion, ram, land, flesh_hit. Deterministische Seeds (11..34) | HL2-$surfaceprop-Parität ohne Fremdassets; ~113 KB PCM, einmalig erzeugt |
| `scripts/core/sound.gd` (Autoload **Sound**, nach `Game`, vor `Gore`) | `_ready` erzeugt alle Clips lokal; `play_3d`/`play_2d` mit Pool (max 10, `AudioStreamPlayer3D`, unit_size 4, max_distance 60/30, `volume_db` FOOTSTEP −6 / SHOT −2 / EXPLOSION +2), `finished→queue_free`; `surface_for(collider)` (Meta `sound_surface` > PhysikMaterial-Umkehrmap > `"hard"`); `get_play_counts()` (Diagnose/Tests) | HL2-Audio-Autoload, kein Hot-Path-Alloc (nur Ereignis), Verwerfen statt Overload |
| `scripts/core/sound_lib.gd` | `shot_kind_for(display_name)`: Pump/Flinte→shotgun, MP/Uzi/Maschinen→smg, Sturmgewehr/AK/Karabiner→rifle, Rest→pistol (deckt Ammu-Nation-Sortiment *und* `ModuleLibrary.build_default_pistol()` („Spree-9 Pistole") ab) | Schuss-Event je Waffentyp |
| `scripts/world/world_streamer.gd` | `_add_ground_collision`: Boden-Collider bekommt `set_meta("sound_surface", …)` aus Chunk-Zone (FOREST/PARK/LAKE/WATER→grass, sonst hard) + `_surface_for_zone()` | Fußschritt-Oberfläche ohne Physikänderung (reine Metadaten) |
| `scripts/player/player_controller.gd` | Fußschritt-Cadenz (Distanz-Akkumulator `_step_acc`, Stride 2,1 m ≤ 1,3·WALK / 3,0 m Sprint, nur grounded + > 1 m/s), Lande-Sound (`play_land`, Stärke ∝ `_air_peak_sink/9`, > 0,5 m/s Sinkrate), `_play_footstep()` via `get_floor_collider()` | Player-Audio |
| `scripts/npc/npc_dummy.gd` | Wie Spieler (Stride 2,3 m; Oberflächentag vom Boden-Collider) | NPC-Audio |
| `scripts/player/weapon_system.gd` | Nach `Game.emit_danger(from, true)`: `Sound.play_shot(SoundLib.shot_kind_for(str(weapon.display_name)), from)` | Schuss |
| `scripts/gore/gore.gd` | In `explode()` nach `emit_danger`: `Sound.play_explosion(pos)` — deckt **alle** Explosionsquellen ab (Granate, Gasflasche, Destruction-Carve) | Explosion |
| `scripts/vehicle/sandbox_vehicle.gd` | Bei Fahrzeug-Fleisch-Impakt (Spieler + NPC-Zweig): `Sound.play_flesh_hit(…)`; im Crash-Zweig (≥ `CRASH_SPEED`, Panel-Cooldown): `Sound.play_ram(…)` | Überfahren/Rammstoß |
| `project.godot` | `Sound="*res://scripts/core/sound.gd"` Autoload (nach Game, vor Gore) | Registrierung |
| `tests/phase38_test.gd` (+`.tscn`) | Headless-Test: (A) SoundLib-Vertrag (14 IDs, WAV-Format/mix_rate/PCM>0, shot_kind_for/footstep_id_for/surface_for_friction-Mapping, alle Ammu-Nation-Namen), (B) Autoload-Bereitstellung + `surface_for`-Priorität (Meta > PhysikMatLib > hard), (C) Arena y=400: 38-m/s-Ramm auf NPC → `flesh_hit`+`ram` Zähler, Schusswaffe → `shot_pistol`, `_play_footstep()` → footstep_*, `Gore.explode` → `explosion`; (D) Systeme intakt, iGPU-Gesetz, GitHub-Budget | Deterministische Prüfung der Verdrahtung |
| `tests/perf_probe.gd` | P38-Zeile | Budget-Sichtbarkeit |
| `tools/regen_class_cache.py` | NEU (Commit): regeneriert `.godot/global_script_class_cache.cfg` für Headless-Läufe mit reinem Template-Binary | Test-Fähigkeit sichern |
| `.github/workflows/headless-tests.yml` | NEU: CI (workflow_dispatch + Push): OFFICIAL Godot-4.7.2-Editor-Binary (linux.x86_64) aus GitHub-Release, SHA-512-Check gegen die offizielle SHA512-SUMS.txt (beide Formate gehandelt), Import, P1–P38-Suite (P15 nicht-blockierend) | Automatische Verifikation trotz Sandbox-Limitierung |

## C — HL2/GTA-Design-Entscheidung
1. **Prozedurale Synthese statt CC0-Samples.** Half-Life 2 selbst erzeugt
   viele Effekte in Source procedural. Deterministische Seeds → bit-identische
   Clips auf jeder Maschine, keine Import-/Cache-Abhängigkeit, keine
   Provenienz-Kette nötig (0 Fremdassets), iGPU-neutral, ~113 KB statt MB.
2. **Lautheitsleiter** (Peak-Messung aus exakter Integer-Simulation des
   GDScript-Pfads, siehe D-(3)): Schüsse 0,95–0,99, Explosion 0,98,
   Ram 0,68, Aufkommen 0,58, Schritte 0,47–0,95, Fleisch 0,62. Schüsse/
   Explosion tönen durch Hüllkurven; **kein Clip clippt** (Making-up via
   `NOISE_MAKEUP=2.4` für den 1-poligen Tiefpass: Weißes Rauschen verliert
   ~9 dB durch die Glättung).
3. **Kein Stereo, Mono 22,05 kHz.** 3D-Positionalität rechnet der
   AudioServer (Panorama/Attenution); Mono spart Budget, 22 kHz ist für
   Impuls-/Step-Material mehr als genug (Nyquist 11 kHz).
4. **Pool 10 + Verwerfen** statt unbegrenzter Player: HL2-Hardware-Erbe,
   WM-freundlich, verhindert Audio-Stampede bei Massen-Events; Fußschritte
   tragen nur 30 m Radius (Hörbarkeitsfenster über eine Straße, kein
   Karten-weite Geräuschkulisse).
5. **Keine Physikänderung durch Meta-Tags.** `sound_surface` ändert keine
   Jolt-Kontakte — reine Metadaten, Jolt-Fahrgefühl identisch zu Phase 37.
6. **Bewusst NICHT drin:** Schwimm/Splash, Menü-/UI-Sounds, Weapon-
   Manipulator, Bewerbungs-Loops, Ambient/Reverb, Musik. Scope = HL2-Kern
   (Waffe/Schritte/Explosion/Fahrzeug). Kandidaten siehe F.
7. **iGPU-Gesetz unangetastet** — Audio ist CPU + AudioServer; keine
   Lichter, keine Partikel, keine Render-Pässe hinzugekommen.

## D — Verifikation (CI, 2026-12-06: P1–P38 PASS)
**In dieser Sandbox bleibt kein Godot-Binary ausführbar** (alle Release-
Hosts blockiert; Source-Build auf 2 Kernen/3 GB nicht darstellbar; PyPI/npm
liefern keinen Linux-Editor; `apt` ohne Rechte). Die Verifikation lief
deshalb vollständig über GitHub Actions (`.github/workflows/headless-tests.yml`;
offizielles Godot-4.7.2-Editor-Binary, SHA-512-geprüft, Binary in
`$RUNNER_TEMP` außerhalb des Workspaces; 6 Matrix-Slices a–f + perf_probe +
phase15_probe; pro Test 180-s-Timeout).
**Finale Ergebnisse (Run 47642059736, Branch `arena/d40fa17d-aggro-berlin`,
Commit 27f634a):**
- Slices a–f: **alle success** — smoke_test, P2–P38 **grün** (P38 inklusive).
- phase15_probe: **success** (3 Isolations-Läufe, continue-on-error; flaky
  vorbestehend), perf_probe: **success** (continue-on-error).
- Erstversuch-Fehlschläge (alle analysiert und behoben):
  1. `get_floor_collider()` existiert in Godot 4.7 nicht → Parse Error
     (npc_dummy.gd:102) → kaskadierende Compile Errors → alle Slices rot;
     Fix: `Sound.floor_collider(body)`-Slide-Collision-Helper (normal.y≥0.5).
  2. `PackedInt16Array` existiert in Godot 4 nicht → Parse Errors in
     sound_lib.gd → gleiches Kaskadenbild; Fix: `PackedInt32Array`
     (Werte vor `encode_s16` auf int16 geklemmt).
  3. CI-Slice-Skript unter `bash -e` (GitHub-Wrapper) brach beim ersten
     Test-Fehlschlag ab — kein Log, kein Artefakt, keine Annotation;
     Fix: `set +e` im Slice-Schritt (plus Artefakt-Upload + escaped
     `::error::`-Annotationen als Diagnosekanal; lokale Simulation
     bewies die Logik).
  4. Binary lag im Workspace → P35/P36/P37 „GitHub-Budget"-Test
     (res://-Walk, versteckte Ordner übersprungen) maß **139,6 MB >
     100-MB-Limit** → FAIL; Fix: Binary/Zip/SUMS nach `$RUNNER_TEMP`,
     Cache-Key v2 (Pfad geändert).
  5. `sound.gd play_3d`: `p.global_position = pos` vor `add_child(p)` →
     `!is_inside_tree()`-ERROR in jedem Fußschritt/Lande-Sound;
     Fix: `add_child` vor `global_position`.
  6. `phase38_test.gd`: `d.get_size()` (unbekannt/nicht getippt) →
     „Cannot infer the type of sz" → Scene nicht ladbar, 180-s-Timeout
     (exit 124); Fix: `FileAccess.get_size(p)` wie in P35–P37.
  7. `phase27_test.gd` ließ `save.bin` mit besessenem Safehouse liegen →
     `phase28_test` lud es beim Boot → „Safehouse-Kauf fehlgeschlagen"
     (+ Kaskade „Deko kostet nicht €4500"); Fix: `save.bin`-Cleanup in
     P27s `_finish` (Muster von P25/P26).
- perf_probe-Werte (Surfaces/RAM/etc.) sind in diesem Umfeld nicht
  ablesbar (Actions-Logs enden mit EOF und Artefakt-Blob-Downloads sind
  vom Sandbox-Host nicht erreichbar) — der Job ist grün; die P36→P38-
  Deltas bleiben wie in E dokumentiert (+0,11 MB RAM).

Vorherige statische Befunde (Parser/Synthese-Simulation) behalten ihre
Gültigkeit; ursprüngliche Checkliste (Stand vor dem ersten Engine-Lauf):

1. **Parse-Prüfung (unabhängiger Parser):** `tree-sitter-gdscript` über
   **alle 205 .gd-Dateien — 0 Parse-Fehler**. `gdparse` (gdtoolkit) auf den
   neuen Dateien OK; `gdlint` nur vorbestehende Stil-Klassen (Zeilenlänge).
2. **Exakte Integer-Simulation des Synthese-Pfads in Python**
   (PackedInt32Array (Godot 4 hat kein PackedInt16Array) gespiegelt; Werte vor encode_s16 auf int16 geklemmt): **14/14 Clips** rendern,
   **0 geclippte Samples**, deterministische Peaks/Dauern/Bytes
   (Gesamtpayload 115.978 B = 113 KB), `encode_s16`-Wertebereich sicher.
3. **GDScript-API-Review gegen Godot 4.7** (manuell): `AudioStreamWAV`
   (`format`/`mix_rate`/`stereo`/`data`, `FORMAT_16_BITS`), `AudioStreamPlayer3D`
   (`unit_size`/`max_distance`/`max_db`/`global_position`/`finished`),
   Slide-Collision-Boden-Auflösung (`Sound.floor_collider`, ersetzt das
   in Godot 4.7 nicht existierende `CharacterBody3D.get_floor_collider()`),
   `Object.get/has_meta/get_meta`,
   `PackedByteArray.encode_s16`, `signf/asin/exp/lerpf/clampf`, `match`,
   Lambda-`connect` (Muster bereits im Bestand). Klassen-Auflösung: `SoundLib`
   via `class_name` (Cache-Regenerierung für Template-Builds:
   `tools/regen_class_cache.py`, 160 Einträge).
4. **Phase-38-Test fertig** (`tests/phase38_test.tscn`), deterministisch
   gestaltet (Arena y=400; NPC-Fußschritt-Cadenz als Invariante statt
   RRNG-abhängige Step-Zählung; Spieler-Probe separat). Nach einem echten
   Parse-Fehler (`d.get_size()`) ist der Test in CI **grün** — P38 PASS.
5. **CI als Ausführungsweg:** `.github/workflows/headless-tests.yml`
   (6 Slices, `gh release download` mit `GITHUB_TOKEN`, Split-Caches
   godot-bin/.godot, Binary außerhalb des Workspaces) führt die komplette
   Suite P1–P38 (P15 non-blocking) auf GitHub-Runnern aus und ist grün
   (Run 47642059736). Lokal (ohne Binary hier nicht nutzbar):
   ```
   python3 tools/regen_class_cache.py   # nur bei Template-Binary
   godot --headless --path . res://tests/phase38_test.tscn
   ```
6. **Voll-Regression (P1–P38) via CI grün** (Run 47642059736).
   Referenzstand davor: **35/36 PASS** (P15 flaky, vorbestehend) bei
   Commit `bfa5005`. Phase 38 ist rein additiv: 2 neue Dateien, 8
   geänderte (+ 3 CI-Fix-Commits); keine bestehenden Systeme umgebaut
   (world_streamer nur Meta-Tag; gore/weapon/vehicle nur Insertions an
   Trigger-Punkten).
7. **GitHub-Budget:** neue Textdatei-Masse ~25 KB; Repo ~10,12 MiB (< 1 GB),
   größte Datei < 1 MB — unverändert komfortabel.
8. **iGPU-Gesetz:** unangetastet (siehe C-7). **Lizenzen:** keine neuen
   Assets; Gore/IK/Ragdoll/Destruction unverändert aktiv (P38 ruft sie nur).

## E — iGPU / Budget
Keine Surfaces/Tris/Shapes/Nodes hinzugefügt (reiner Code + PCM im Speicher).
PCM-RAM +113 KB einmalig; 0–10 kurzlebige Player-Knoten nur bei Ereignissen.

## F — Offene Punkte / nächste Kandidaten
1. ~~Phase-38-Test auf echter Godot-4.7-Maschine ausführen~~ — erledigt
   via CI (Run 47642059736): **P38 PASS, P1–P38 grün**.
2. Kandidat (2) **Panik-Kettenreaktion**: Fahrzeug-Treffer → `Game.emit_danger`
   (NPC_PANIK-FSM existiert, reagiert; Fahrzeug-Rammen emittiert bislang
   *kein* danger_event).
3. Kandidat (3) Gore/Ragdoll-Politur, (4) Fahrzeug-Suspension-Tuning,
   (5) P15-Flakiness beheben (bekannter Vorbehalt).
4. Komfort-Audio: Schwimm-/Splash-Sounds, Explosion-Unterwasser-Variante,
   UI-Klick, Granaten-Abschuss — bewusst verschoben (Scope).
5. perf_probe-Delta P37→P38 im CI-Log nachlesen (Logs hier nicht
   abrufbar) und ggf. E mit exakten Werten ergänzen.
