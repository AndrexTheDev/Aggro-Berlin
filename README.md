# SPREE-SANDBOX (Aggro Berlin)

Prozedurale Open-World-Action-Sandbox (18+), angesiedelt in einer stilisierten,
komprimierten Karte von **Berlin & Brandenburger Umland**. Arbeitstitel: **SPREE-SANDBOX**.

> **Hartes Performance-Gesetz:** stabile **60 FPS** auf Laptop-iGPU
> (Intel UHD / AMD Vega) mit **max. 8 GB DDR4 Shared RAM**.
> Aktiver Spiel-Speicher: **2,5–3,5 GB**. Draw Calls: **300–500**.
> Physik: **Jolt, 60 Hz**, aggressives Sleeping, **≤ 25 aktive Ragdolls**.

---

## Assets & Speicherbudget

Alle Fremd-Assets im Repo sind **CC0-1.0** (Modelle/Texturen) oder **OFL-1.1**
(Rubik-Regular/Bold, seit 2026-12-07 Projekt-Default-Font) bzw. eigen —
Bestand, Budget und Import-Regeln sind in **`assets/ASSETS.md`** verbindlich
dokumentiert (GitHub-Limits: 100-MB-Datei-Block / <1-GB-Gesamtbudget,
Git LFS noch nicht aktiv, CI importiert `assets/**`). Rechtsnachweise
liegen aggregiert in **`THIRD_PARTY_NOTICES.md`**, Herkunft im Detail in
den jeweiligen `CREDITS.md`. Audio ist bewusst vollständig prozedural
(`SoundLib`), Himmel dynamisch (Tag/Nacht) — keine Fremd-Audios/HDRIs.


## Phase 88: NPC-Animationsbibliothek (verifiziert)

Die bestehenden GLB-Rigs bleiben erhalten; der prozedurale Mixer ergänzt sie um **183 Posen und 96 Clips**. Die Vorschau auditiert alle 30 Figuren, darunter 22 native `sentar`-Tracks und 8 prozedurale Sitz-Fallbacks. Ruhende Parkbesucher können zeitlich begrenzt sechs orientierte, reservierte Parkplätze nutzen. Der Godot-4.7.2-Workflow [Run 48091721228](https://github.com/AndrexTheDev/Aggro-Berlin/actions/runs/48091721228) bestätigt 333 fehlerfrei geladene Skripte und 10/10 Phase-88-Headless-Checks. Details: [`docs/PHASE88_NPC_ANIMATION.md`](docs/PHASE88_NPC_ANIMATION.md).

## Phase 89: Cutscenes direkt aus der Spielwelt (verifiziert)

Die Story-Kontakte Murat, Ronny und Jenny erscheinen nahe ihren Berliner Treffpunkten als sichtbare, raycast-interagierbare Figuren. E startet die bestehende Dialog-/Missionskette mit auf Sprecher und Spieler gestagter Kamera, räumlichen Stimmen und NPC-Talk-Posen; die Kontakte werden distanzbasiert gestreamt. Der KiezFon-Einstieg bleibt als Fallback erhalten. Der Godot-4.7.2-Workflow [Run 48095092365](https://github.com/AndrexTheDev/Aggro-Berlin/actions/runs/48095092365) ist grün; Details: [`docs/PHASE89_WORLD_CUTSCENES.md`](docs/PHASE89_WORLD_CUTSCENES.md).

## Phase 90: Welt-Props (verifiziert)

Chunks erhalten seltene, deterministische Ruinen und Wracks im Industriegebiet sowie Treehouses im Wald. Die Landmarken werden nur in LOD0 als statische, kollidierbare Low-Poly-Meshes aufgebaut; das bestehende Chunk-Binärschema und die Welt-Layout-Seeds bleiben erhalten. `GEN_VERSION` 8 erneuert den Cache. `phase90_test` prüft Verteilung, deterministische Daten, Binär-Roundtrip und den Streamer-Spawn. Der vollständige Godot-4.7.2-Workflow [Run 48108489371](https://github.com/AndrexTheDev/Aggro-Berlin/actions/runs/48108489371) ist grün, einschließlich Phase-90-Test, Validate und übriger Matrix-Jobs. Details: [`docs/PHASE90_WORLD_PROPS.md`](docs/PHASE90_WORLD_PROPS.md).

## Phase 91: NPC-Locomotion-Hysterese (verifiziert)

Idle/Walk/Run wechseln jetzt mit getrennten Eintritts- und Austrittsschwellen. Das reduziert Clip-Flattern bei schwankender Bewegung und unbeabsichtigtes Aufstehen bei geringer Restbewegung. `phase91_test` prüft die Übergänge in Slice `v`; der vollständige Godot-4.7.2-Workflow [Run 48118455946](https://github.com/AndrexTheDev/Aggro-Berlin/actions/runs/48118455946) ist grün. Godot-Render-Screenshots waren in dieser Sandbox nicht möglich (kein lokaler Godot-Runner/Display); Renderwege und Grenzen: [`docs/SCREENSHOT_RENDERING.md`](docs/SCREENSHOT_RENDERING.md). Dies ist ein erster Locomotion-Polish, kein vollständiger Animationsausbau oder GTA-V-Paritätsanspruch. Details: [`docs/PHASE91_NPC_LOCOMOTION.md`](docs/PHASE91_NPC_LOCOMOTION.md).

## Phase 92: Bullet Time (erste Implementierung; Godot-4.7.2-CI grün)

Q aktiviert für drei Echtzeit-Sekunden Zeitlupe mit 0,35× Simulationstempo, sanften Übergängen und 10 Sekunden Cooldown. Menü, Pause, Cutscene oder Tod stellen Normalzeit wieder her. `phase92_test` prüft die Zustandsfolge; vollständiges Audio-/UI-/Physik-Tuning und Multiplayer-Regeln bleiben offen. Details: [`docs/PHASE92_SLOW_MOTION.md`](docs/PHASE92_SLOW_MOTION.md).

## Phase 93: Wetter (erste spielbare Ausbaustufe; Godot-4.7.2-CI grün)

Deterministische Wetterwechsel (klar, bewölkt, Regen, Nebel, Sturm) mit 12-Sekunden-Blends, Day/Night-Integration und qualitätsgebremsten Regenpartikeln. Wetterzustand wird gespeichert; `phase93_test` ist in CI-Slice `x`; der vollständige Godot-4.7.2-Lauf [48128097895](https://github.com/AndrexTheDev/Aggro-Berlin/actions/runs/48128097895) ist grün. Ein kollisionsbasierter Decken-Ray stoppt Partikel unter World-Layer-Dächern; Innenraumgeometrie braucht noch verlässliche Zonen. Nasse Oberflächen, Wind, Blitz/Audio und Fahrverhalten bleiben offen. Details: [`docs/PHASE93_WEATHER.md`](docs/PHASE93_WEATHER.md). Online-Koop ist weiterhin nicht implementiert.

## Audio-Raumakustik: erster Werkstatt-Slice

Die überdachte Werkstatthalle routet räumliche Quellen auf einen Interior-Reverb-Send; beim
Betreten werden Außengeräusche über 0,4 s gefiltert und leicht abgesenkt. UI, Funk und Musik
bleiben unverändert. `phase95_test` prüft Busse, Hall-Send und Ein-/Austritt; echte Hörtests
und Low-Spec-Audio-Profiling stehen noch aus. Recherche, Inventar und offene Schritte:
[`docs/ACOUSTIC_SPACES_RESEARCH.md`](docs/ACOUSTIC_SPACES_RESEARCH.md).

## Status: Phase 1–77 + Validate grün (alle CI-Suites grün — 2026-12-07, P1–P54 Run 47721605925, P55 Run 47730825556, P56 Run 47732956773, P57 Run 47733593454, P58 Run 47734323760, P59 Run 47735196875, P60 Run 47735652279, P61 Run 47736175303, P62 Run 47736714772, P63 Run 47737127121; Phase 46 = HL2-Physik-Komplettpaket (Jolt-Sleep-Budget verifiziert, WaterLib-Strömung/Auftrieb, Prop-Buoyancy 'buoyant'-Gruppe mit Pontton-Kraft, HL2-Physgun-Impacts in NPCs/Gasflaschen, phase46_test in Slice f) + Phase 47 = HL2-Grafik-Invarianten & Detailpass (docs/PHASE47_AUDIT.md: GLB-Dreiecks-Audit 122.441 Tris, Fassaden PBR-Roughness + Detail-Normal, HAZARD 512², Teich/Polizei-Klarlack, phase47_test in Slice f) + Phase 48 = HL2-Stadtboden & Waffenfinish (docs/PHASE48_RESEARCH.md: Berliner Gehweg — PavingStones001 CC0 als PBR-Streifen je Straßen-Chunk, gunmetal PBR-Roughness/Metallic, phase48_test in Slice f; PBR jetzt 34 PNGs / ~9.7 MB, Cap 10 MB dokumentiert) + Phase 49 = HL2-Finish (docs/PHASE49_RESEARCH.md: Fahrzeuglack metallic 0.45 / roughness 0.35 und Waffenstahl 0.70 / 0.30 in SkinLib, polierter Chrome/Sport-Felgenstahl + matte Reifen in WheelLib, Polizei-Heli-Enamel, Trailer-Frachtkiste; phase49_test in Slice f; 0 neue Dateien, 0 Draw Calls, Mensch/Stoff/POI unverändert) + Phase 50 = Legacy-Textur-Bereinigung (docs/PHASE50_RESEARCH.md: 10 unbenutzte Phase-32-Fallbacks entfernt — Loader-Check; phase32_test 16→6 PNGs, Budget 700→400 KB; 0 Code-Änderungen) + Phase 51 = Downtown-Tower-LoD (docs/PHASE51_RESEARCH.md: GLB ab 100→120 m per FADE_SELF auf 12-Tris-Box (exakte GLB-AABB, facade_platte, kein Schatten), phase51_test in Slice f; Bestandsfehler gefixt: Tower-Collider war seit Phase 42 nie zugewiesen); Phase 45 = HL2-Grafikpaket (Aniso 4x, Debanding, HDR-Glow-Lampen, Kino-Vignette, phase45_test in slice f); Asset-Detail-Audit (Textur-Nähte, Fassaden-Details, Locomotion) + **Phase 43 = CC0-Gras-PBR-Import (Grass001, CC0-1.0)** + **Phase 44 = CC0-Vollaustausch der Rest-Oberflächen (Rust002/Rock001/Fabric001 + Grass001-AO; Fassaden prozedural mit 512²-Detail; phase34-Cap 7→9 MB, 31 PNGs; Details docs/ASSET_RESEARCH_2026-12.md)** — Validate exit=0, 0 ERRORs / 2 gewollte WARNs; **Phase 42**=UI-Detail: 10 CC0-Icons (Pause/KiezFon/HUD/Mission-Passed/Vollkarte), weiche Gore-Partikel, SoundLib Clip 16 `ui_click` (Pause/KiezFon-Tick), echte CC0-Vegetation (q-nature150 MultiMesh), 3 CC0-Downtown-Tower am Potsdamer Platz (LOD0), SoundLib Clips 16–19 (Menü-Tick, Münze, Kasse, Auftrags-Dreiklang); **Berliner Funk-System (VoiceManager)**: Simlinerisch-NPC-Stimmen (seed-deterministisch) + BVG-/S-Bahn-Durchsagen + Polizeifunk + KiezFunk-Autoradio (3 eigene Busse, Priorität Police > Transit > Radio, 0 Assets — Details `docs/VOICE_SYSTEM.md`)) + **Phase 52 = echtes CC0-GLB-Menschenmodell** (Skinned + 10 AnimationClips, tief-dupliziert, Face-Blendshapes, Crowd-Varianten — `docs/PHASE52_RESEARCH.md`), **Phase 53/54 = Actionfilm-Gore** (arterieller Spritzer, Blutnebel, Bleeder, Eingeweide/Knochen-Splitter, 4 Todes-Posen, Face-FX, Blendshape-Compilefixes — `docs/PHASE53_FACE_GORE_HL2_RESEARCH.md`, `tests/phase54_test.gd`) und **Phase 55 = Physik & Ragdoll für ALLE NPCs**: GLB-Skelett-Drive per Pose-Override (echtes Modell bleibt durchgehend sichtbar), abgetrennte GLB-Teile als echtes Mesh + RigidBody3D (Pool 12), LOD-Kette nah→fern→nah ohne Pop, Respawn mit `clear_bones_global_pose_override` — `docs/PHASE55_PHYSICS_RAGDOLL_RESEARCH.md`, `tests/phase55_test.gd` in Slice f) + **Phase 56 = Spielertod = physikalisches Leichen-Event** (GTA-Wasted: Tod erzwingt Third-Person-Death-Cam, GLB-Ragdoll des Spielers aus dem Gore-Pool mit Treffer-Impuls, Blutpfütze + Shake, Respawn gibt Ragdoll frei + `reset_bind_pose` — `docs/PHASE56_RESEARCH.md`, `tests/phase56_test.gd` in Slice f) + **Phase 57 = Gore/Ragdoll-Politur** (zweite Blut-Decal-Ebene: eigener Ring-Buffer MAX_BLOOD_POOLS=24 für Todes-Blutpfützen — kein Ring-Konflikt/Z-Fight mit den 150 Splats, z=0.025, neue Getter + Perf-HUD; `docs/PHASE57_RESEARCH.md`, `tests/phase57_test.gd` in Slice f) + **Phase 58 = perf_probe-Baseline im CI** (`-- p11` als eigene `perf_probe_p11`-Annotation; Δ zu Vollausbau dokumentiert: +27 Surfaces / +1.292 Tris / +2,9 MB — `docs/PHASE58_RESEARCH.md`), **Phase 59 = Spieler-Tod-Dismemberment** (GLB-Abtrennung am Spieler wie NPCs, Kopf erzwingt Tod — `docs/PHASE59_RESEARCH.md`, `tests/phase59_test.gd`), **Phase 60 = Polizei-Zielwahl** (GTA-gerecht: bewaffnete Gang-Mitglieder im Feuergefecht zuerst, Fallback Spieler — `docs/PHASE60_RESEARCH.md`, `tests/phase60_test.gd`), **Phase 61 = Komfort-Audio** (SoundLib 19→22: splash/explosion_underwater/grenade_throw; Verdrahtung Schwimmen/Explosion/Granatenwurf — `docs/PHASE61_RESEARCH.md`, `tests/phase61_test.gd`), **Phase 62 = Fleisch-Cap am abgetrennten GLB-Teil** (CutCap, beidseitig — `docs/PHASE62_RESEARCH.md`, `tests/phase62_test.gd`) und **Phase 63 = Fahrzeug-Suspension-Tuning** (Achsspreizung 45/55 Auto, 60/65 Bike — Feel, nicht headless verifizierbar — `docs/PHASE63_RESEARCH.md`, `tests/phase63_test.gd`)) — **Stand 2026-12-07:** Phasen 64–77 ebenfalls grün (Körperzustand, Rausch, Klamotten, Kiez-Ruf, Hehler-Netz, Beute-Inventar, Immobilien, Nahkampf, Integration, Klamottenläden — `docs/PHASE70…77_*_RESEARCH.md`); letzter Lauf 47927202104 zu Commit `f969b02`: 13 Jobs grün, Audit 0 Fehler / 22 Warnungen, Validate 0 Fehler.

**Phase 1** (Fundament), **Phase 2** (Animation/Gore), **Phase 3**
(Waffen-Werkbank), **Phase 4** (Open-World-Streaming), **Phase 5**
(KI-FSM / Polizei / Fahrzeuge), **Phase 6** (Verkehr & Polizei-Eskalation),
**Phase 7** (fest authorte Berlin-Karte + Persistenz), **Phase 8**
(Aufträge & Berlin-Minimap) und **Phase 9** (Lebendiges Berlin: begehbare
Spätis, Dönerläden, Supermärkte, Polizeistationen, Bahnhöfe, U-Bahn, BER,
Charité — mit Innenräumen, Leben und GTA5-orientierten Services) und
**Phase 10** (GTA5-Vollausbau: „Berlin HD"-Grafik, Tag/Nacht, GTA5-HUD,
Waffenrad, **benutzbare Bahnen**, **Gang-Rekrutierung bis 3**) und
**Phase 11** (GTA5-Frontend & Story: **Vollkarte**, **KiezFon-Telefon**,
**Pause-Menü mit Tabs + Einstellungen**, **Kiez-Bosse mit Auftragsketten
und Cutscene-Kamera**, **Fahrzeug-Tuning/Werkstätten**) sind
vollständig und direkt ausführbar:

- Low-Spec-`project.godot` (gl_compatibility, Jolt, 720p-Viewport-Budget)
- Hybrid-**1st/3rd-Person-Player-Controller** (`V` zum Umschalten)
- **HL2-Physik-Greifer** (`E` greifen, `LMB` werfen, `RMB` drehen, Mausrad Distanz)
- Prozedurale **Hinterhof-Werkstatt (Safehouse)** als testbare Szene
- Perf-HUD (`F3`) gegen die Budgets, Pause-Menü (`Esc`)

**Phase 2 — neu:**

- **Prozedurale Animation + IK**: Feder-Dämpfer (`ProcAnim.Spring`), analytische
  **Two-Bone-IK** (Kosinussatz, O(1)), gewichteter Look-At. Laufzyklus aus
  Sinus-Schwüngen, Kopf-Aim, Arm-IK zum Greifer-Haltepunkt (Third Person).
- **10-Bone-HumanoidRig** (geteilte, vertex-gefärbte Meshes) für Spieler, NPCs
  und Ragdolls — 1 Material, kein Skin-Import, kein AnimationPlayer.
- **LOD-gesteuerte Active Ragdolls**: Tod in ≤ 25 m = 10-Bone-Physik-Ragdoll
  (Generic6DOF, Box-Collider, kein Self-Collision); > 25 m = reine Bone-Animation
  (Pose wird nahtlos zurückgeschrieben). Pool **max. 25**, aggressives Sleeping.
- **Gore**: Wund-Shader mit **12 Treffer-Sphären als `vec4`-Uniform-Array**
  (keine Render-Targets), **Dismemberment** mit gepoolten RigidBody3D-Chunks
  (**max. 20**, Ring-Reuse, Fleisch-/Knochen-Caps), **Blut-Decal-Ring-Buffer**
  (**max. 150**, 1 MultiMesh = 1 Draw Call), **GPU-Partikel** (gepoolt,
  Transform-Feedback im Compatibility-Renderer, `one_shot` + `restart()`).
- **Zerstörbare Welt**: Gasflaschen-Explosion mit radialem Impuls + Schaden +
  Kamera-Shake; Tritte verursachen Schaden an NPCs.
- 3 Test-NPCs im Hof (Wander-Dummy; die volle KI-FSM liefert Phase 5).

**Phase 3 — neu:**

- **3D-Waffen-Werkbank** (`E` am Tisch): 360°-Inspektion (Maus), Zoom (Rad),
  **Zerlegung** (`Tab`, Teile gleiten auseinander), Slot-System **1–7**
  (Receiver / Lauf / Unterlauf / Magazin-Tank / Visier / Mündung / Spezial),
  Modulwahl `Q`/`E`, Einbau/Craften `F`, **Tuning** `T`/`G`.
- **WeaponResource + AttachmentModule**: reine Daten-Resources, geteilte
  Modul-Definitionen. Tuning (ein Skalar) verschiebt Feuerrate/Streuung/
  Rückstoß/Schaden als Trade-off; Module ändern Impuls/Feuerrate/Streuung/
  Rückstoß/Gewicht/Haltbarkeit/Munitionstyp/Magazin/Reichweite.
- **Cross-Crafting**: Unterlauf-**Kettensäge** (Kette+Zahnrad+Schrott) und
  Unterlauf-**Flammenwerfer** (Tank+Elektronik, Fuel-Munition, kurze Reichweite);
  **Gravitations-Manipulator** (`M`, Elektronik+Federn+Schrott+Zellen).
- **Prozeduraler Mesh-Assembler**: baut die Waffe aus Modulen, **identisch in
  FP und TP** (geteilte Meshes/Materialien), ~7–9 Draw Calls.
- **Waffenhandling**: Hitscan-Feuer (`LMB`, Streuungs-Kegel, Rückstoß-Feder,
  Kamera-Shake), Nachladen (`R`), Haltbarkeits-Verschleiß, Munitionstypen.
  Schaden koppelt an das Phase-2-Gore-System (Wunden/Dismemberment/Ragdoll).
- **Gravitations-Manipulator**: Pull/Hold ohne Massenlimit, Launch (`RMB`)
  mit riesigem Impuls + radialer Gore-/Zerstörungs-Kopplung.

**Phase 4 — neu (Open World):**

- **Prozedurale Karte Berlin/Brandenburg**: Spree-Mäander + Landwehrkanal,
  Landstraßen-Raster, Stadtkern (**Altbau**/**Plattenbau**), Industrie-Brachen,
  Parks, **Kiefernwälder** und **Seen** — deterministisch aus Seed + Noise.
- **4-Stufen-Chunk-Streaming** (64-m-Chunks, Update 4 Hz):
  - **0–80 m**: volle Geometrie, begehbare Gebäude-Hüllen, Props, Bäume
  - **80–250 m**: Merged-Static (**1 Draw Call/Chunk**) + Box-Collider
  - **250–600 m**: Impostor-Silhouette (1 Draw Call, keine Kollision)
  - **> 600 m**: entladen, Fog-Horizont verdeckt die Grenze
- **Binäre Chunks** (`PackedByteArray` via `StreamPeerBuffer`) mit Platten-Cache
  (`user://chunks/*.bin`): einmal generieren, danach nur laden.
- **MultiMesh-Fassaden/Bäume**: hunderte Kiefern = 1 Draw Call pro Chunk.
- **On-Demand-Innenräume**: erst bei Tür-Nähe (< 7 m) instanziiert (Pool max 6),
  beim Verlassen (> 11 m) freigegeben.
- Hauptszene ist jetzt `world.tscn` (Safehouse als Ort in der gestreamten Welt).

**Phase 5 — neu (KI, Polizei & Fahrzeuge):**

- **Gepoolte NPC-KI-FSM** (`NpcAI`, erbt Rig/Gore/Ragdoll von `NpcDummy`):
  Zustände **Alltag → Panik → Flucht → Angriff**. Wahrnehmung über das
  `Game.danger_event`-Signal (Schuss/Explosion), kein Dauer-Polling.
  Zivilisten geraten bei Gefahr < 45 m in Panik (0,8 s) und fliehen dann
  4 s mit 4,5 m/s; ein `match` pro Physik-Tick, keine Behavior-Trees/Assets.
- **Polizei-Wanted-Level** (0–5) aus „Heat": NPC-Tod +25, Explosion +15,
  Schuss/Manipulator meldet Gefahr. Heat klingt mit 3/s ab, Level = Heat/20.
  **Wanted-Sterne-HUD** oben rechts, nur per `wanted_changed`-Signal aktualisiert.
  Polizei (blaue Mütze) spawnt ab Level 2, verfolgt den Spieler und feuert
  ab < 25 m (1 Raycast/Schuss, Cooldown 0,8 s, 8 Schaden).
- **NPC-Pool** (`NpcPool`): hartes Budget **max. 8 Zivilisten + max. 5 Polizei**
  (Polizei-Ziel = Wanted-Level − 1). Spawn 25–55 m um den Spieler, Despawn
  > 140 m zurück in die **Free-List** (Node deaktivieren statt `queue_free`,
  keine GC-Spikes); Verwaltung nur **1 Hz**. `respawn()` stellt Kollisions-Layer
  wieder her, recycelte NPCs bleiben für Rays sichtbar.
- **Raycast-Wheel-Fahrzeuge** (`SandboxVehicle`, `VehicleBody3D` + 4
  `VehicleWheel3D`): Federung/Dämpfung, **Drift** via Handbremse (`Space`,
  Rear-`wheel_friction_slip` senken), geschwindigkeitsabhängiger Antrieb.
  **Crash** ab 10 m/s wirft ein **Karosserie-Panel** aus dem Gore-Pool
  (max. 12, Ring-Reuse) mit radialem Impuls ab + Kamera-Shake.
  **Einstieg** (`E` am Fahrzeug): Spieler wird deaktiviert, eigene Kamera;
  Ausstieg (`E`) reaktiviert den Spieler neben dem Fahrzeug.
- **Spieler-Gesundheit** (100 HP) mit `apply_damage()` und **2-s-Respawn**
  zum Spawn-Punkt bei Tod (Polizei/NPC-Angriffe koppeln daran).

**Phase 6 — neu (Verkehr & Polizei-Eskalation):**

- **Ambient-Verkehr** (`TrafficManager`): gepoolte Autos (**max. 6**) fahren
  auf den echten **ROAD-Chunks** der prozeduralen Karte (Spurfolge ±X,
  Rechtsverkehr mit zwei Spur-Mittenlinien). Spawn nur auf verifizierten
  ROAD-Zonen (`ChunkGenerator.zone_at`), Despawn > 170 m zurück in die
  **Free-List** (Reuse statt `queue_free`), Verwaltung **1 Hz**.
- **KI-Fahrmodi** im `SandboxVehicle` (`DriveMode`): **TRAFFIC** folgt der
  Spur per Seek-Servo + **1 Hindernis-Raycast** (bremst vor Hindernissen),
  **POLICE** verfolgt den Spieler (Seek, rammt bei Kontakt > 4 m/s für
  12 Schaden). Vorwärts = +Z (Godot-VehicleBody-Konvention), Verfolgerkamera
  sitzt hinter dem Wagen.
- **Polizei-Verfolgungswagen** ab **Wanted-Level 3** (Ziel = Level − 2,
  **max. 2**), spawnen 30–50 m um den Spieler, gleich auf ihn ausgerichtet,
  blaues Lichtdach. Bei Level-Abbau werden sie despawnt.
- **Straßensperren ab Wanted-Level 4**: 3 Beton-Barrieren (StaticBody,
  Layer 1, Hazard-Material) quer über die nächste Straße (~42 m voraus);
  bei Level < 4 wieder entfernt, bei Spieler-Entfernung neu gesetzt.
- **Eskalations-HUD**: Wanted-Sterne werden ab Level 3 rötlich; Sperren
  und Verfolgung koppeln direkt an das Phase-5-Wanted-System.

**Phase 7 — neu („Berlin bleibt Berlin" — feste Karte + Persistenz):**

- **Fest authorte Berlin-Karte** (`BerlinMap`): Die Stadt ist **kein
  Zufalls-Noise** mehr, sondern eine feste, in Code geschriebene Datenkarte.
  Jeder Chunk holt seine Zone aus dieser Karte → **identisch über jede
  Session hinweg**. Komprimierter Maßstab (Stadt ~2,8 km), stilisiert.
- **20 feste Bezirke** mit echten Namen: Mitte, Kreuzberg, Prenzlauer Berg,
  Friedrichshain, Neukölln, Charlottenburg, Moabit, Wedding, Schöneberg,
  Treptow, Marzahn, Hellersdorf, Gropiusstadt, Oberschöneweide, Tiergarten,
  Grunewald, Wannsee, Müggelsee, Köpenicker Forst, Spandau.
- **Feste Gewässer**: Spree-Mäander (Ost→West) + Landwehrkanal als feste
  Polylinien; **9 Wahrzeichen** als reine Code-Modelle (`BerlinLandmarks`):
  Fernsehturm, Brandenburger Tor, Reichstag (Glaskuppel), Berliner Dom,
  Siegessäule, Funkturm, Rotes Rathaus, Oberbaumbrücke, Checkpoint Charlie.
  Jede Landmarke = 1–2 gemergte Meshes + Box-Collider; LOD1/2 = Silhouette
  (1 Draw Call), damit die **Skyline auch aus der Ferne Berlin bleibt**.
- **Bezirks-HUD** oben Mitte: aktueller Bezirk + nächste Landmarke mit
  Distanz (2 Hz) — Navigation durch das feste Berlin.
- **Persistenz** (`Game.save_game/load_game`): Spielstand (Position, HP,
  Kamera, Inventar, Wanted) als Binärdatei `user://save.bin`. **Autosave
  alle 30 s**, beim Pausieren, beim Fenster-Schließen; **F5 speichern /
  F9 laden**; Load beim Start. Die Welt generiert sich nicht neu — Berlin
  und dein Fortschritt bleiben erhalten.
- **Karten-Version** (`MAP_VERSION`) im Cache-Seed: alte Binär-Chunks
  werden bei Karten-Änderung automatisch verworfen, neue einmalig erzeugt
  und danach nur noch geladen (`user://chunks/*.bin`).

**Phase 8 — neu (Aufträge & Berlin-Minimap):**

- **MissionSystem** (Autoload `Missions`): **6 feste Aufträge** an festen
  Berlin-Orten, **4 Typen**: Lieferung (mit Fahrzeug zum Ziel), Ziel
  ausschalten (markierter NPC), Sabotage (3 Gasflaschen sprengen), Flucht
  (Wanted abbauen + Safehouse erreichen). Objektive werden **4 Hz** geprüft,
  Belohnungen als Werkbank-Komponenten, Abschluss/Abbruch mit HUD-Hinweis.
- **Auftragsmenü** (`M`): Liste aller Aufträge mit Bezirk/Typ/Belohnung,
  erledigte markiert, aktiven Auftrag abbrechen, `Esc` schließt. Spieler,
  Waffe, Greifer und Fahrzeug sind im Menü eingefroren (`mission_menu_active`).
- **Berlin-Minimap** (`BerlinMinimap`): reine `Control.draw`-Karte (keine
  Textur/VRAM) unten rechts — Bezirke, Spree/Kanal, Wahrzeichen, Spieler-
  Richtungspfeil und grünes Auftragsziel. Redraw **4 Hz**.
- **Auftrags-Marker**: 1 prozedurales Beam-Mesh (1 Draw Call, kein Licht)
  am Ziel; Ziel-NPC/Gasflaschen werden **gepoolt** (1 NPC + 3 Flaschen,
  Reset statt `queue_free`). Lieferungen nutzen existierende Welt-Fahrzeuge.
- **Persistenz**: aktiver Auftrag + erledigte Aufträge wandern in
  `Game.save_game`/`load_game` (`user://save.bin`) — Berlin bleibt Berlin,
  Fortschritt bleibt erhalten.

**Phase 9 — neu (Lebendiges Berlin, GTA5-orientierte Services):**

- **16 feste, extrem überspitzte Berliner Orte** (`BerlinPOI`), 8 Typen:
  **Späti** (Kotti/Wedding/Fhain), **Döner** (Mustafas Gemüsekebab, „mit allem
  und scharf"), **Supermarkt** (Kaiser's Ruine, EDEKA Über-alles),
  **Polizeistation** (Abschnitt 53, Formular A38), **Bahnhof** (Zoo,
  Hauptbahnhof-Glasmonster, Ostbahnhof), **U-Bahn** (U8 Kotti „Ersatzverkehr
  seit 1987", U2 Rosa-Luxemburg-Platz), **Flughafen BER** („Baustelle seit
  2006, Eröffnung morgen") und **Charité** („Wartezimmer des Grauens").
- **Begehbare Innenräume** (`POIBuilder`): pro Typ eigene Möbel aus Code —
  Regale, Theken, Kühlschränke, Döner-Spieß, Zellen mit Gitterstäben,
  Bahnsteige + Gleise, Check-in/Security-Gates, Betten, rotes Kreuz.
  Statische Möbel pro Material in **ein Mesh gemergt** (~6–9 Draw Calls).
- **Leben** (`POIManager`, Muster: PedAI MIT): Keeper am Tresen + Kunden/
  Polizei/Reisende (eigener NPC-Pool, max 6, fern = deaktiviert). Nur der
  nächste Ort ist „lebendig" (34/42 m Hysterese). **Züge fahren ein/aus**
  (BVG-gelbe U-Bahn, rote S-Bahn, reine Transform-Animation). Der BER hat
  Runway + geparktes Code-Flugzeug.
- **GTA5-orientierte Services** (`POIService`, `E` am Tresen):
  **Einkaufen** (Sternburg/Club-Mate/Döner heilen), **Kasse knacken**
  (+Geld, +Wanted — Store-Robbery mit 90-s-Cooldown), **Polizei bestechen**
  (€300 → Wanted 0) + Asservatenkammer, **Charité-Behandlung**,
  **Schnellreise** per U-Bahn (€4)/Bahn (€5)/BER-Flug (€89) zu jedem Ort —
  bei Fahndung Stufe 4+ gesperrt.
- **Ökonomie** (`Game.money`, GTA-Cash-HUD oben rechts): Aufträge zahlen
  jetzt zusätzlich **Cash** (€300–650), Shops/Services kosten Geld.
  Geld wird im Spielstand persistiert.
- **Streaming-LOD**: ≤260 m begehbare Hülle + Leuchtschild, ≤600 m
  Typfarben-Silhouette (1 Draw Call), ≤34 m Innenraum + Leben. Die
  Minimap zeigt alle Orte als Typfarben-Quadrate. `MAP_VERSION 8` räumt
  POI-Flächen im Chunk-Generator frei (alte Caches werden verworfen).
- **GitHub-Recherche** (`docs/GITHUB_RESEARCH.md`): freie MIT/ODbL-Quellen
  geprüft und **Architektur-Muster adaptiert** (PedAI-Pooling,
  building-generator-Mesh-Merge, OpenCity-Ökonomie) — alles als eigener,
  getesteter GDScript-Code, **100 % eigener Code** (kein Fremdcode). Textur-Bilder: prozedurale Noise-Maps plus seit **Phase 32** kleine **CC0-Maps** (~391 KB). Seit **Phase 33** kleine **CC0-Low-Poly-Modelle** für Menschen/Waffen/Fahrzeuge (~825 KB, Runtime-GLB-Load, siehe `assets/models/CREDITS.md`). Seit **Phase 34** scan-basierte **CC0-PBR-Maps** (Albedo+Normal+Roughness[+Metallic], ~651 KB, `assets/textures/pbr/CREDITS.md`) und **realistische, nicht-blockige Scitizia-Menschen** (8 Crowd-Varianten mit PNG-Textur, Animationen gestrippt, ~1,38 MB). Seit **Phase 35** HL2-Grafikziel: **512²-PBR + AO-Map** (Holz, ~5,1 MB PBR gesamt), skulpturaler **Hauptcharakter-Skin** (nicht blockig), Gore+ (Blutpfützen) — Größenlimit jetzt **GitHub** (Repo < 1 GB, Datei < 100 MB) statt Arena-Cap, siehe `docs/PHASE35_RESEARCH.md`. Seit **Phase 36** zusätzlich **PhysicsMatLib** (14 Source-$surfaceprop-artige PhysicsMaterial-Presets), **SUV + Sportwagen** (Quaternius Cars, CC0 verifiziert), eigene **Wasser-Normal-Map** und **HL2-Detail-Micro-Normale** sowie prozedurale **Hit-/Lande-Reaktionen** am Humanoid-Rig — Details in `docs/PHASE36_RESEARCH.md`. Seit **Phase 37** kinetische Fahrzeug-Überfahren-Physik (HL2/GTA-Kern: NPCs kollidieren mit Wagen, Geschwindigkeits-Schaden, Katapult, Spieler-Taumel — Code-only, keine neuen Assets) — Details in `docs/PHASE37_RESEARCH.md`. Seit **Phase 38** HL2-Audio: **SoundLib** (15 prozedural synthetisierte Clips, 22,05 kHz mono 16-bit, ≈ 154 KB PCM analytisch — 0 Fremdassets, 0 Lizenzfragen) + **HL2-Audio-Autoload `Sound`** (gepoolter 3D/2D-Wiedergabe, max. 10 Player), Fußschritte mit Oberflächen-Parität (WorldStreamer-Meta-Tags + PhysicsMatLib-Umkehrmap), Schuss-Sound je Waffentyp, Explosions-Sound zentral in `Gore.explode`, Fahrzeug-Crash/Fleisch-Sounds, HL2-Phase-38-Test geschrieben und in CI ausgeführt (**P38 PASS; P1–P38 grün — Run 47642059736, siehe `docs/PHASE38_RESEARCH.md`, D**); CI zur Headless-Verifikation hinzugefügt — Details in `docs/PHASE38_RESEARCH.md`. Seit **Phase 39** **Panik-Kettenreaktion** (GTA-Mengenpanik): Fahrzeug-Fleisch-Treffer und Crashes ≥ 10 m/s emittieren jetzt `Game.danger_event` (bislang stumm), fliehende/panische NPCs ziehen nahe ALLTAG-NPCs per 8-m-Puls (1×/s, ein Hop) mit — die Menge gerät in Panik; Gang immun, Polizei Wanted-gesteuert, Decay PANIK→FLUCHT→ALLTAG; P39 PASS — Details in `docs/PHASE39_RESEARCH.md`. Seit **Phase 40** **Panik-Schrei**: synthetischer Aufschrei als 15. SoundLib-Clip (absteigende Kontur 760 → 470 Hz + Vibrato + Atemspur), **globaler 1,5-s-Cooldown** in `Sound.play_scream` — Gang/Polizei ohne Wanted lautlos; P38-Contract auf 15 Clips aktualisiert; **P40 PASS (Runs 47646681495/47646997713) — Details in `docs/PHASE40_RESEARCH.md`**. Seit **Phase 41** **Panik-Intensität ∝ Opferzahl**: Leichen-Sichtung (25 m) am PANIK-Eintritt → Intensität 1/2/3; Flucht 4,5/5,25/6,0 m/s × 4/5/6 s; Decay > 40 m bleibt; Gang immun; **P41 PASS (Run 47651495040) — Details in `docs/PHASE41_RESEARCH.md`**.

**Phase 10 — neu (GTA5-Vollausbau, „Berlin HD"):**

- **Grafik-Upgrade** (100 % prozedural, iGPU-Budget): Fassaden-Texturen mit
  **Fensterraster + Normal-Maps + Nacht-Emission** (Altbau/Platte, Weltmaß-UVs
  1 Kachel = 4 m), Normal-Maps für Beton/Asphalt/Backstein/Putz, **2× MSAA +
  4× Aniso + lineare Mipmaps**, FILMIC-Tonemap + Sättigung/Kontrast,
  Straßen-Mittelstriche + emissive Laternen.
- **Tag/Nacht-Zyklus** (`DayNight`): 48 Echtminuten = 24 Spielstunden (wie GTA5),
  wandernde Sonne, **prozeduraler Himmel** (`ProceduralSkyMaterial`), Farb-Keyframes
  für Himmel/Ambient/Fog, nachts leuchten ~40 % der Fenster.
- **GTA5-HUD**: Minimap **unten links** mit grünem Health-Balken + Gang-Icons,
  **5 Wanted-Sterne** (aktiv gold/rot, inaktiv grau), Geld + **Waffe/Munition**
  oben rechts, **Gebiets-Popup unten rechts** (blendet bei Bezirkswechsel),
  Auftragsziel über der Minimap, **„Mission Passed"-Screen** (goldener Titel +
  Belohnung + RESPEKT), Pause-Menü mit Statistiken (Geld/Aufträge/Gang/Zeit/Ort).
- **Waffenrad** (`Tab` halten, `weapon_wheel.gd`): radiale Sektoren (Muster:
  godot-radial-menu MIT), Mauswahl, Loslassen rüstet. Slot 0 = Fäuste, danach
  **Waffen-Locker** (max 8, serialisiert + persistiert). Jede Werkbank-Waffe
  wandert automatisch ins Rad.
- **Benutzbare öffentliche Verkehrsmittel** (`TransitSystem`): **U8** (gelb,
  Kotti ↔ Rosa-Luxemburg-Platz) und **S-Bahn** (rot, Zoo ↔ Hbf ↔ Ostbahnhof)
  fahren echte Linien, halten 8 s, Türen öffnen. **`E` Einsteigen** (Fahrpreis
  €4/€5), Spieler wird an den Zug gekoppelt und fährt mit (Welt streamt mit),
  **`E` Aussteigen** am nächsten Halt. Muster: Road-Generator (MIT) Lane-Following.
- **Gang-Rekrutierung** (`GangSystem`, bis zu **3 Mitglieder**): Zivilist mit
  **`G` anvisieren + rekrutieren** → folgt in Formation, kämpft gegen Polizei
  (bei Wanted) und vom Spieler markierte Feinde (Schuss/Tritt). `G` erneut =
  entlassen. Gang-Icons an der Minimap. Muster: gamespice npc-ai (MIT) Squad-Taktik.
- **GTA5-Abgleich** (`docs/GTA5_AUDIT.md`): systematischer Soll/Ist-Katalog
  aller GTA5-Kernsysteme (World, Kampf, Polizei, Missionen, Gang, Transit,
  HUD, Grafik, Ökonomie) mit Berlin-Umsetzung und offenen Folgephasen-Details.

**Phase 11 — neu (Vollkarte, KiezFon, Story & Tuning):**

- **Vollkarte** (`berlin_full_map.gd`): GTA5-Pause-Karte als reines
  `Control.draw` (**keine Kartentextur, kein VRAM**) — alle **20 Bezirke mit
  Namen**, Spree/Landwehrkanal, **9 Wahrzeichen** (gold + Name), **18 POIs**
  in Typfarben, Spieler-Richtungspfeil, grüner Ring am Auftragsziel, Legende.
  **Maus über einen Ort zeigt dessen Namen.** Zwei Zugänge: Pause-Tab „Karte"
  und **`N` als Schnellkarten-Overlay** (Welt läuft weiter, Spieler eingefroren).
- **GTA5-Pause-Menü mit Tabs** (`Esc`): **Karte / Statistik / Einstellungen**.
  Einstellungen-Panel mit **Maus-Sensitivitäts-Slider** und **Invert-Y**,
  beide werden im Spielstand persistiert (`Game.get_settings`/`apply_settings`).
- **KiezFon** (`P`, `kiez_phone.gd`): GTA5-Smartphone unten rechts mit
  **Spielzeit-Uhr** (aus dem Tag/Nacht-Zyklus), Tab **Kontakte** (5 Einträge)
  und Tab **Aufträge** — **Aufträge direkt vom Handy annehmen**, ohne zum
  Boss laufen zu müssen. Anruf → Cutscene oder Service.
- **Story-Charaktere & Auftragsketten** (`story_system.gd`, Autoload `Story`):
  **3 Kiez-Bosse** — **Murat** (Späti-Imperium, Kreuzberg), **Ronny**
  (Plattenbau-Kombinat, Marzahn), **Jenny** (Checkpoint-Crew, Mitte) — mit
  je **2 Kapiteln**, die die 6 Aufträge zur Story verbinden. Abschluss eines
  Kapitels schaltet das nächste frei („Murat hat ein neues Kapitel — P → Anrufen").
  Fortschritt wird persistiert. Zwei Service-Kontakte: **Kalle** (liefert den
  Personal-Wagen zum Spieler, €200) und **BVG-Leitstelle** (nächster Halt).
- **Cutscene-Kamera**: **Letterbox-Kinobalken**, Sprecher (gold) + Untertitel,
  **Kamerafahrt** über die Shots *wide → close → low* (smooth lerp),
  **`E` weiter** oder Auto-Advance nach 4 s, Zeilenzähler „2/4". Nach dem
  Briefing wird der Auftrag automatisch angenommen und die **vorherige
  Kamera wiederhergestellt** (auch beim Sitzen im Fahrzeug).
- **Fahrzeug-Upgrades — Kiez-Customs** (`vehicle_tuning.gd`): **2 neue
  Tuning-Werkstätten** (Kreuzberg „Lack & Lügen", Marzahn „Tieferlegung
  inklusive") mit prozeduralem Innenraum (Hebebühne, Werkzeugwagen,
  Reifenstapel, Lackierkabine — **8 gemergte Meshes**). `E` am Tresen:
  - **Motor** 3 Stufen, **+25 % Schub pro Stufe** (€400 / €900 / €1800)
  - **Panzerung** 2 Stufen, **+250 kg Masse pro Stufe** (€600 / €1400)
  - **8 Lackfarben** (Kotti-Rot, BVG-Gelb, Spree-Blau, Platten-Grau,
    Tannengrün, Nachtschwarz, Weißwal, Kiez-Türkis) für €150, Original gratis
  - **Personal-Wagen liefern lassen** (€200), wenn kein Wagen in Reichweite ist
  Upgrades werden **pro `vehicle_id` gespeichert** und beim Laden wieder
  aufgetragen; Käufe scheitern sauber bei zu wenig Geld.
- **Zentrale Eingabesperre** (`Game.input_blocked()`): ein einziger Check für
  Pause/Werkbank/Mission/Shop/Waffenrad/Bahnfahrt/Telefon/Karte/Tuning/Cutscene
  statt acht verteilter Bedingungen — mit Ausnahme-Parameter, damit ein Menü
  sich selbst wieder schließen kann.
- `MAP_VERSION 9` räumt die Werkstatt-Flächen im Chunk-Generator frei
  (alte Chunk-Caches werden verworfen).

---

## Ausführen

Voraussetzung: **Godot 4.7+** (Standard-Build, kein Mono nötig).

```bash
godot --path .            # Spiel starten (Hauptszene = gestreamte Open World)
```

Audit-Suite (Phase 42 — deterministische Gesamt-Invarianten über den Projektbaum, Details: `docs/AUDITS.md`):

```bash
# Alle Audits (Exit 1 bei >= 1 ERROR)
godot --headless --path . --script res://tests/run_all_audits.gd

# Einzelnes Modul
godot --headless --path . res://tests/audit_scene_integrity.tscn
```

Läuft in CI als non-blocking `audit`-Job (Ergebnis: Annotations, kein Blocker).
CI-Status (Commit `d177e7f`, 2026-12-06): **grün — exit=0, 0 Fehler, 14 Warnungen, ≈ 1,6 s Laufzeit**;
alle 6 Module laden und laufen im Headless-Runner inkl. aller Phase-Slices grün
(Details & Falsch-Positiv-Fixes: `docs/AUDITS.md`).

Validation-Framework (Asset/Layout/Physik, Details: `docs/VALIDATION.md`):

```bash
# Validierung der Testkarte (Exit 1 bei >= 1 ERROR)
godot --headless --path . --script res://tests/validate_world.gd

# mit JSON-Report
godot --headless --path . --script res://tests/validate_world.gd -- --json=user://validation_report.json
```

Prüft Größenfaktoren/Determinante/Pivot getaggter Assets (vehicle, pedestrian,
building_small/large, prop_tree, prop_street, road_segment), Straßen-/Gebäude-/
Spawn-Überlappungen (Daten-Modus, räumlich gehasht) und Collider-/Freiraum-/
Boden-Checks via Physik-Queries. Läuft in CI als non-blocking `validate`-Job.

Headless-Tests (auf offiziellem Godot-**4.7.2**-Binary — aktuell automatisch via CI `.github/workflows/headless-tests.yml`; früher lokal verifiziert):

```bash
# Phase 1: Laden, Greifen, Werfen, Physik, Kamera, Tritt, Ducken
godot --headless --path . res://tests/smoke_test.tscn

# Phase 2: IK, Gore, Dismemberment, Ragdoll-LOD, Decal-Ring, Partikel, Explosion
godot --headless --path . res://tests/phase2_test.tscn

# Phase 3: Resource/Module, Assembler, Werkbank, Feuer, Manipulator
godot --headless --path . res://tests/phase3_test.tscn

# Phase 4: Chunk-Daten/Binär-Cache, Zonen, 4-LOD-Streaming, Innenräume
godot --headless --path . res://tests/phase4_test.tscn

# Phase 5: Wanted-Level, NPC-FSM, Polizei-Angriff, Pool-Budget, Fahrzeug/Drift/Crash
godot --headless --path . res://tests/phase5_test.tscn

# Phase 6: Verkehr/Spurfolge/Despawn, Polizei-Verfolgung/Ramm, Straßensperre
godot --headless --path . res://tests/phase6_test.tscn

# Phase 7: Feste Berlin-Karte/Landmarken, Streaming, Spielstand-Persistenz
godot --headless --path . res://tests/phase7_test.tscn

# Phase 8: Auftragskatalog, Menü/Minimap, 4 Auftragstypen, Persistenz
godot --headless --path . res://tests/phase8_test.tscn

# Phase 9: POI-Katalog, Hüllen/Innenräume (8 Typen), Streaming+Leben,
# Shop/Raub/Bestechung/Schnellreise, Zug, Geld-Persistenz
godot --headless --path . res://tests/phase9_test.tscn

# Phase 10: Grafik/Tag-Nacht, GTA5-HUD, Waffenrad+Locker, benutzbare
# Bahnen (Einsteigen/Fahrt/Aussteigen), Gang (3), Persistenz
godot --headless --path . res://tests/phase10_test.tscn

# Phase 11: Vollkarte/Pause-Tabs/Einstellungen, KiezFon (Kontakte/Aufträge/Uhr),
# Story-Ketten + Cutscene-Kamera, Werkstatt-POI + Tuning (Motor/Lack/Panzerung),
# Wagenlieferung, Persistenz (Story/Upgrades/Einstellungen)
godot --headless --path . res://tests/phase11_test.tscn

# Phase 12: Berlin-Detail (Ortsteile/benannte Straßen/Fassaden/Dächer/Straßenmöbel,
# 6 neue Wahrzeichen, 8 neue POIs) + Kiez-Mod-Zerstörung (Lazy Fracture,
# Zellen-Schnitt, Stützlogik/Einsturz, Trümmer-Physik, Crush, Persistenz)
godot --headless --path . res://tests/phase12_test.tscn

# Phase 13: Spree & Boote — Boden-Kollision der offenen Welt, Schwimmen/Tauchen
# (Luft/Lunge/Ertrinken), Ponton-Auftrieb, Boot steuern/einsteigen, Berliner
# Schifffahrtsregeln, Reederei/Charter, treibende Trümmer, Shader-Validierung
godot --headless --path . res://tests/phase13_test.tscn

# Phase 14: Kampf-Feel — Deckung (andocken/gleiten/peek/blindfire/übersteigen/
# Cover-to-Cover/zerstörbare Deckung), Ziel-Assist (Kegel, Sichtstrahl,
# Zielwechsel, Stärke), Granaten (Bogen-Parität, Wurf, Abbruch, Explosion)
godot --headless --path . res://tests/phase14_test.tscn

# Phase 15: Luft & Eigentum — Flugrechnung (Auftrieb/Stall/Selbstaufrichtung),
# echter Startlauf + Abheben, Fahrwerk, Absprung/Freifall, Fallschirm
# (Öffnungszeit/Mindesthöhe/Flare/Einweg/Kappen), Fallschaden, Landeprognose-
# Parität, Immobilien (Kauf/Wochenmiete/Verfall/Safehouse/Persistenz)
godot --headless --path . res://tests/phase15_test.tscn

# Phase 16: Straße & Zufall — Motorrad (Lean-Formel/Wheelie/Fahrt), BVG-Bus
# (Route/Fahrpreis/Tür-Interlock/board/alight), Taxi (rufen/Skip-Trip/
# Distanz-Fahrpreis/Pleite-Sperre), Zufalls-Events (Überfall zurückgeben/
# behalten, Tramper, Panne, Einweg, Persistenz), Crew im Fahrzeug
godot --headless --path . res://tests/phase16_test.tscn

# Phase 17: Hubschrauber & Luftmissionen — Heli (Schweben=Kollektiv, Auftrieb,
# Zyklisch-Nicken, Landung/Crash, Ein-/Ausstieg), Flugschule (Rundflug-Ringe,
# Präzisionssprung mit Gold/Silber/Bronze), neue Zufalls-Events (Bike-Diebstahl,
# Geldtransporter), Heli-Save + Helipad-Freihaltung
godot --headless --path . res://tests/phase17_test.tscn

# Phase 18: Rennen, Garagen & Rettungsdienst — Rennen (Medaillen/Start-Sprung/
# Countdown/geordnete Tore/Bestzeit), Garage (einlagern/herausholen/Upgrades/
# Persistenz), Rettungsdienst (Patient abholen → Krankenhaus, 50×Level²,
# Timeout-Fehlschlag), KiezFon-Kontakte + P18-Save-Block
godot --headless --path . res://tests/phase18_test.tscn

# Phase 19: Feuerwehr, KI-Rennen & Hangar-Garage — Feuerwehr (Stufen-Mathe
# 50×(L+1)², Wasserkanone LMB, Zeitbonus, Timeout-Fail), KI-Rennen (2 Runden,
# 2 Gegner, Platzierung/Sieg-Bonus), Hangar (Heli/Flugzeug einlagern/herausholen),
# Werkstatt-Rabatt (−25 % bei Immobilien-Besitz), P19-Save-Block
godot --headless --path . res://tests/phase19_test.tscn

# Phase 20: Maßstab, Terrain, Vegetation & Parks — ScaleLib (1:4/1:2.6,
# Landmarken-Audit), TerrainLib (flacher Kern, Hügel, Kantenglättung),
# VegetationLib (MultiMesh), ParkLib (12+1 Parks, PKS-Kriminal-Index),
# ParkSystem (Leben, Überfall, Görli nachts, Persistenz), P20-Save-Block
godot --headless --path . res://tests/phase20_test.tscn

# Phase 21: Nebenjobs, Renn-Serien, Jahreszeiten & neue Parks — SeasonLib
# (32-Tage-Jahr, Laubwechsel, Wasserfall/Karaoke/Flohmarkt-Regeln), Vigilante
# (50×n², Fang/Fail), Taxi-Schicht (Sterne/Serie/Trinkgeld), RaceLib (3 Kurse,
# Championat), Mauerpark/Viktoriapark-Specials, P21-Save-Block
godot --headless --path . res://tests/phase21_test.tscn

# Phase 22: Panzer, bewaffnetes Boot, Immobilien-Ausbau & Feuer-Ausbreitung —
# TankLib (95 % Kugelschutz, Explosivgranate, Ketten-Crush), BoatGunLib
# (Bug-MG, Überhitzung), Hangar-Kauf spawnt Heli + Flieger, 2 neue Werkstätten,
# FireLib-Spread (Fahrzeug-Brände, Rauch-Mesh, Budget 12), WarStock + P22-Save
godot --headless --path . res://tests/phase22_test.tscn

# Phase 23: Tram M10, Polizei-Vertiefung & Abschleppdienst — TramLib
# (3072-m-Schleife, 8 M10-Stationen, KI-Bremsen + 4 s Halt, kapern mit E),
# PoliceLib (Decay 30–90 s/Stern, Sperren ab 3★ mit 12/18/30 % Chance,
# 2/4 Polizeiautos, Nagelstreifen → Reifen platzen, Panzer immun),
# TowLib/TowService (Pannenwagen haken, Werkstatt-Abgabe, 50×(L+1)²)
godot --headless --path . res://tests/phase23_test.tscn

# Phase 24: Polizei-Heli, panzerfeste Reifen, Kurier & Kiez-Coup —
# PoliceHeliLib (Deploy ab 3★/2 ab 5★, Orbit 26 m/40 m, Spotlight-Lock 2,5 s,
# abschießbar + Trudeln), Bulletproof Tires (€4000, Nagelstreifen-immun),
# CourierLib (4 Level GTA-SA, Asset €2000/Tag), HeistLib (3 Setups → Finale,
# Crew-Cut 15 %, Payout €42500 + Elite €5000, Unlock 6 Story-Aufträge)
godot --headless --path . res://tests/phase24_test.tscn

# Phase 25: SEK/NOOSE, Drift-Tuning, Anhänger & Safehouse-Upgrades —
# NooseLib/NooseManager (ab 4★ 1 Team/5★ 2 Teams, Body Armor ×0.4 Schaden,
# Carbine 12/0.6 s, Rückzug <4★), DriftLib (Low-Grip €500 halbiert Haftung,
# Reifenrauch 9 Farben €1000–2500, 1 Mesh), TrailerLib/TrailerService
# (Hängen ≤4 m/≤3 m/s, Folgen 5,5 m, Abgabe 40×(L+1)²), SafehouseLib
# (Garage €8000/Waffenkammer €12000/Sanitätsstation €6000, Radius 8 m)
godot --headless --path . res://tests/phase25_test.tscn

# Phase 26: Tränengas, Neon/Felgen, Boots-Spedition & Safehouse-Innenraum —
# TearGasLib (Wurf ≤20 m + Deckung + 8 s Cooldown, Wolke 4 m/6 s, 3 DoT/0.5 s),
# NeonLib (Kit €1500 + Farbe €650, 8 Farben, 1 Quad kein Licht), WheelLib
# (5 Stile €800–1200), BoatTrailerLib/BoatHaulService (Launch 14/2, Laden 7/2,
# Depot Reederei Treptow, 60×(L+1)²), SafehouseLib-Innenraum (Bett 6 h +
# Speichern bei Fahndung blockiert, Waffenschrank)
godot --headless --path . res://tests/phase26_test.tscn

# Phase 27: Verhaftung/Busted, Xenon/Kennzeichen, Kleiderschrank/TV & Drehleiter —
# ArrestLib (Fuß 1–2★/3 m + Stillstand, Auto 60 s/10 m + Stillstand, Kaution
# 100×L, nächstes Revier, Munition weg), XenonLib (€650 = Neon-Farben, 2
# Emissive-Quads kein Licht), PlateLib (€600, A–Z/0–9/Space max 8, Label3D),
# OutfitLib (4 Kiez-Looks, geteiltes Material), LadderLib (3 Stufen, +2.5 m
# Höhe/+4 m Reichweite), SafehouseLib (Kleiderschrank + TV 1 h)
godot --headless --path . res://tests/phase27_test.tscn

# Phase 28: Verwahrstelle, Lowrider-Hydraulik, Abschlepp-Seilwinde & Safehouse-Deko —
# ImpoundLib (€250 auslösen / Klauen = 2★, Hof neben Wache Mitte), HydraulicLib
# (3 Stufen €3000/7000/15000, Hop + Tilt per B), WinchLib (Pannenwagen aus ≤15 m
# mit 4 m/s heranziehen), DecorLib (Deko-Paket €4500: Bilder/Pflanzen/Lampe)
godot --headless --path . res://tests/phase28_test.tscn

# Phase 29: Gewahrsam & Profil — Criminal-Profile, Asservatenkammer & Ergeben —
# ProfileLib (5 Stufen Professional→Irredeemable, Schwellen 0/40/90/150/220,
# Cop-Kill +15 / Zivilist +10 / Cop-Treffer +2, sauberer Decay −1/s, ab 220
# permanent), ConfiscationLib (Busted → Waffe in der Hand weg, €150 auslösen),
# ArrestLib.can_surrender (Y: Fäuste + still + Officer ≤4 m + 1–2★ + ≤Violent)
godot --headless --path . res://tests/phase29_test.tscn

# Phase 30: Justiz & Bewährung — Bewährung, Widerstand & Sozialstunden —
# ProbationLib (90 s sauber bleiben nach Busted → Profil −10; Rückfall widerruft),
# ArrestLib.resist_heat (loslaufen im Festnahme-Countdown → +1★, 2-s-Cooldown),
# RehabLib (Sozialstunden €80 → Profil −20 + 2 h; Irredeemable gesperrt)
godot --headless --path . res://tests/phase30_test.tscn

# Phase 31: Metropole — Börse (LCN/BAWSAQ), Ammu-Nation, Straßen-Detail, Leben —
# StockLib/StockService (8 Ticker, Mean-Reversion + Missions-Schock, KiezFon-Tab Börse),
# AmmuLib (4 Waffen + Munition €24 + Schutzweste €250, Rüstung absorbiert 50 %),
# RoadDetailLib (Bordsteine/Zebrastreifen/Spurkanten/Street-Props), LifeLib (Tagesplan),
# CrowdSystem (120 Fern-Passanten in 1 MultiMesh), Pool-Cap 16 / Traffic-Cap 10
godot --headless --path . res://tests/phase31_test.tscn

# Phase 32: Textur-Upgrade — kleine CC0-Maps (Albedo 256 + Normal 128) auf allen Oberflächen —
# MatLib._upgrade_textures (Runtime-Load via FileAccess, geteilt, Fallback prozedural),
# assets/textures/ (14 PNGs ~391 KB, CC0-1.0), Repo-Budget < 420 KB, 0 neue Draw Calls
godot --headless --path . res://tests/phase32_test.tscn

# Phase 33: Low-Poly-Skins — CC0-GLBs für Menschen/Waffen/Fahrzeuge, passend gemacht —
# SkinLib (Runtime-GLB via GLTFDocument, Merge→1 Mesh + Vertex-Color-Baking, Normalisierung),
# Integration Chassis/Crowd/FP-Waffe (Physik/Stats/Paint bleiben), assets/models/ (8 GLBs ~825 KB)
godot --headless --path . res://tests/phase33_test.tscn

# Phase 34: Realismus-Push — scan-basierte PBR-Maps (Albedo+Normal+Roughness[+Metallic])
# + realistische, nicht-blockige Scitizia-Menschen (seit P36: 8 Crowd-Varianten, PNG-Textur, Anim
# gestrippt) + Himmel-Politur. assets/textures/pbr/ (16 PNGs ~651 KB) + characters/ (8 GLBs ~1,38 MB seit P36)
godot --headless --path . res://tests/phase34_test.tscn

# Phase 35: HL2-Grafikziel — 512²-PBR + AO (Holz) + Atmosphäre, skulpturaler Hero-Skin
# (nicht blockig, Gore/Outfit/IK bleiben), Waffen-Koexistenz (Skin/Assembler), Gore+
# (Blutpfützen), GitHub-Größenlimit (Repo < 1 GB, Datei < 100 MB), Systeme intakt
godot --headless --path . res://tests/phase35_test.tscn

# Phase 36: HL2-Physik + Grafik-Finalisierung — Source-$surfaceprop-PhysicsMatLib
# (14 geteilte PhysicsMaterial-Presets, Trümmer/Props/Ragdoll), Tempolenkbegrenzung
# (Spieler+KI), SUV+Sportwagen (Quaternius Cars, CC0 verifiziert), 8 Scitizia-Crowd-
# Varianten, eigene Wasser-Normal-Map, HL2-Detail-Micro-Normale, prozedurale
# Hit-Reaktionen (Flinch/Lande-Dip) am Humanoid-Rig
godot --headless --path . res://tests/phase36_test.tscn

# Phase 37: Überfahren — Fahrzeug-Fleisch-Physik (HL2/GTA-Kern):
# NPCs kollidieren jetzt physisch mit Wagen (Mask-Fix), Tx-Schaden skaliert
# mit Geschwindigkeit, Katapult-Wurf, Taumel-Fenster am Spieler, synthetische
# Arena (y=400) für deterministische Tests
godot --headless --path . res://tests/phase37_test.tscn

# Phase 38: Audio/HL2 — SoundLib (15 prozedurale Clips, 0 Assets) +
# HL2-Audio-Autoload: Fußschritte je Oberfläche (Meta-Tag/PhysikMatLib),
# Schuss je Waffentyp, Explosion (zentral via Gore.explode), Fahrzeug-
# Crash/Fleisch, Lande-Sound; Arena-Test (y=400), Determinismus via Invariante
godot --headless --path . res://tests/phase38_test.tscn

# Phase 39: Panik-Kettenreaktion (GTA-Mengenpanik) — Fahrzeug-Fleisch-Signal /
# Crash ≥ 10 m/s → danger_event; 8-m-Puls-Propagation (1×/s, ein Hop);
# 45-m-Cutoff; Gang-Immunität; Wanted-Regel Polizei; Decay PANIK→FLUCHT→ALLTAG
godot --headless --path . res://tests/phase39_test.tscn

# Phase 40: Panik-Schrei — synthetischer Aufschrei (SoundLib Clip 15,
# globaler 1,5-s-Cooldown) bei PANIK-Eintritt; Gang/Polizei lautlos
godot --headless --path . res://tests/phase40_test.tscn

# Phase 41: Panik-Intensität ∝ Opferzahl — Leichen-Sichtung (25 m) →
# Intensität 1/2/3; Flucht 4,5/5,25/6,0 m/s × 4/5/6 s; Reset bei ALLTAG
godot --headless --path . res://tests/phase41_test.tscn

# Budget-Messung (geladene Geometrie; -- p11 schaltet die P12-Deko ab)
godot --headless --path . res://tests/perf_probe.tscn
godot --headless --path . res://tests/perf_probe.tscn -- p11

# Voll-Regression P1–P41 (alle Phasen, 0 Errors/0 Warnungen erwartet):
for t in smoke_test phase2_test phase3_test phase4_test phase5_test \
         phase6_test phase7_test phase8_test phase9_test phase10_test \
         phase11_test phase12_test phase13_test phase14_test phase15_test \
         phase16_test phase17_test phase18_test phase19_test phase20_test \
         phase21_test phase22_test phase23_test phase24_test phase25_test phase26_test phase27_test phase28_test phase29_test phase30_test phase31_test phase32_test phase33_test phase34_test phase35_test phase36_test phase37_test phase38_test phase39_test phase40_test phase41_test; do
  godot --headless --path . res://tests/$t.tscn
done
```

Stand **Phase 41** (CI, 2026-12-06, Run 47651495040, Branch `arena/d40fa17d-aggro-berlin`): **P1–P41 PASS** (6 Matrix-Slices + smoke_test, perf_probe ✓, phase15_probe ✓ non-blocking; Slice-Annotations weisen jedes Test einzeln aus — `phase41_test :: [P41] PASS`, `phase14_test :: [P14] PASS`; **phase15_probe seit 6dcfc90: 3× PASS (Run 47654936900)**). Stand **Phase 40** (CI, Runs 47646681495/47646997713): **P1–P40 PASS**. Stand **Phase 39** (CI, Run 47643982106): **P1–P39 PASS**. Stand **Phase 38** (CI, Run 47642059736): **P1–P38 PASS**. Stand **Phase 37** (lokal, echte Binary): **35/36 PASS**, 0 Fehler / 0 Warnungen — Phase 15-Test ist **flaky** (vorbestehend, Flugzeug-Fahrwerk/Auftrieb; in 2 von 3 isolierten Wiederholungen grün). Checks: Phase 12 = 28, Phase 13 = 39, Phase 14 = 33, Phase 15 = 35, Phase 16 = 22, Phase 17 = 13, Phase 18 = 12, Phase 19 = 16, Phase 20 = 15, Phase 21 = 19, Phase 22 = 19, Phase 23 = 19, Phase 24 = 20, Phase 25 = 24, Phase 26 = 23, Phase 27 = 17, Phase 28 = 16, Phase 29 = 24, Phase 30 = 21, Phase 31 = 20, Phase 32 = 12, Phase 33 = 11, Phase 34 = 12, Phase 35 = 11, Phase 36 = 14, Phase 37 = 7. Die gemergte Geometrie nutzt
Godots Clockwise-Winding (identisch zu `BoxMesh`, Normalen korrekt nach außen).

**Phase 38** ist **implementiert und auf offiziellem Godot-4.7.2-Binary via CI verifiziert** (2026-12-06, Run 47642059736): Smoke-Test + P2–P38 alle grün (Matrix-Slices a–f, pro Test 180-s-Timeout), perf_probe ✓ und phase15_probe ✓ (non-blocking). Auf dem Weg gab es echte Fehlschläge, die in `docs/PHASE38_RESEARCH.md` (D) vollständig dokumentiert sind (PackedInt16Array → PackedInt32Array; `get_floor_collider()` existiert nicht in Godot 4.7 → Slide-Collision-Helper; `global_position` vor `add_child` → `!is_inside_tree()`-Fehler; CI: bash `-e` brach Slice-Schritte ohne Log ab; Binary im Workspace sprengte das P35/P36/P37-Budget (res://-Walk maß 139,6 MB > 100-MB-GitHub-Limit → Binary jetzt in `$RUNNER_TEMP`); P27-Test hinterließ `save.bin` mit besessenem Safehouse → P28-Kauf fehlgeschlagen (Test-Hygiene gefixt); Parse-Fehler `d.get_size()` → `FileAccess.get_size`). Für Template-Builds liegt die Klassen-Cache-Regenerierung bei (`python3 tools/regen_class_cache.py`). Details und ehrliche Verifikationslage: `docs/PHASE38_RESEARCH.md` (D).

**Phase 39** ist **implementiert und via CI verifiziert** (2026-12-06, Run 47643982106): GTA-Mengenpanik — Fahrzeug-Fleisch-Treffer (Spieler+NPC) und Crashes ≥ 10 m/s emittieren `danger_event` (vorher stumm), fliehende NPCs pulsieren 1×/s mit 8-m-Radius auf Nachbarn (Panik „pflanzt“ sich fort); Gang-Mitglieder immun, Polizei Wanted ≥ 1 → ANGRIFF, Decay nach 4,8 s zurück nach ALLTAG. Auf dem Weg gefunden: P37-Player-Ram war im CI **flaky** (Freiflug hinter dem TRACK landete nach Vollstellung des Kiez-Plaza nicht immer) → Determinismus-Fallback im Phase-5-Muster (direkter Impact-Aufruf bei verfehltem Kontakt). Details: `docs/PHASE39_RESEARCH.md`.

**Phase 40** ist **implementiert und via CI verifiziert** (2026-12-06, Runs 47646681495 + 47646997713): **Panik-Schrei** — synthetischer Aufschrei als 15. SoundLib-Clip (`_scream_voice`: absteigende Kontur 760 → 470 Hz mit Vibrato, 3 Obertöne, Attack ≈ 60 ms; dazu Atemspur `_bandpass` 1300 Hz; 0,95 s @ 22050 Hz mono 16-bit; ≈ 41 KB PCM). `Sound.play_scream(pos)` mit **globalem Cooldown 1,5 s** (Einzel-Schrei trägt die Szene, schützt den Player-Pool), verdrahtet an den 45-m-Zivilisten-Pfad in `_on_danger` — Gang (Early-Return) und Polizei ohne Wanted lösen keinen Schrei aus. `phase38_test`-Contract von 14 auf 15 Clips aktualisiert (bewusste Vertrags-Evolution). **Nicht** verifiziert: die wahrgenommene Klangqualität (headless kein Audio-Hörtest); verifiziert sind Synthese-Kontrakt (PCM-Größe/Amplitude), Cooldown-Semantik, Verdrahtung und Laustärke-Disziplin per Test. Details: `docs/PHASE40_RESEARCH.md`.

**Phase 41** ist **implementiert und via CI verifiziert** (2026-12-06, Runs 47650707139 → 47651080160 → **47651495040**): **Panik-Intensität ∝ Opferzahl** — GTA-Eskalation statt Binärpanik. Am PANIK-Eintritt zählt `_witnessed_victims()` die Leichen (Gruppe `npc`, `is_dead()`) innerhalb 25 m (grober „was habe ich gerade gesehen“-Proxy, kein Sichtkegel-Test): **0–1 → Intensität 1, 2–3 → Intensität 2, ≥ 4 → Intensität 3.** Wirkung nur im Zivilisten-Pfad: FLUCHT-Tempo **4,5 / 5,25 / 6,0 m/s**, FLUCHT-Dauer **4 / 5 / 6 s**; PANIK-Dwell 0,8 s und Decay (> 40 m → ALLTAG) unverändert; Reset auf Intensität 1 bei ALLTAG. Gang immun, Polizei/Wanted unangetastet. Auf dem Weg gefunden: **FLUCHT-Decay ist eine 40-m-Regel** (> 40 m vom Gefahrenpunkt → sofort ALLTAG beim ersten Tick) — Zeugen ≥ 40 m von der Quelle rennen praktisch nie; P41-Test postiert Zeugen jetzt < 40 m. Gang-Testfall mit 4 Opfern bewiesen lautlos (ALLTAG). Test `tests/phase41_test.gd` (Arena y=400, Slice f): Intensität 1/2/3, exakte Fluchtgeschwindigkeiten (± 0,05 m/s), Gang-Immunität, Decay + Reset, Systeme/iGPU/Budget. Δ P40→P41: ±0 Geometrie, +2 Funktionen, +1 Feld. Details: `docs/PHASE41_RESEARCH.md`.

**P15-Härtung (2026-12-06, Runs 47652363174 → 47654936900, Commits `184331c…6dcfc90`):** **Der Flugzeug-Startlauf war strukturell flaky — jetzt deterministisch (3/3 Läufe PASS).** Wurzel (Telemetrie aus den CI-Annotations): die frame-fixen Gates (Frame 780 = S bei 85 % Rotationstempo; Frame 898 Fahrwerk; Frame 901 Abheben) feuerten, **bevor der Vogel physikalisch abheben konnte** — die CI-Zeitleiste zeigte einen Widerstand R(v) ≈ 600 + 4,75·v + 3,0·v² N (gemessen an v(120)=10,1 → v(850)=100,9 → v(901)=103,2 km/h bei a 4,4 → 0,8 m/s²), sodass das Rotationstempo (103,64 km/h) erst bei ~Frame 900–960 erreicht wird. Dazu kamen Physik-Ticks ≠ Frames unter Last (lauf1 lief ~150 m hinter lauf2/3 bei identischer Tick-Zahl). Umbau: (1) **Rotations-Wächter** — S erst bei `rotation_speed`, S sofort loslassen nach Abheben (Stall-Schutz); (2) **WAYPOINT- statt FRAME-basiert** ab dem Abheben — die komplette Absprung→Finale-Kette startet asynchron beim Abheben (Alt ≥ Basis + 3,0 m); (3) **isolierte Flug-Arena bei y=400** (Stadt/NPCs/Landmarken können den Startlauf nicht treffen; Boarding/Bahn/POI/HUD/Parität bleiben Welt-Tests); (4) Bahn-/Helipad-Collider auf Reibung 0,02 (Default 1,0 kombinierte mit der Rad-Material-Reibung 0,02 zu μ_eff ≈ 0,3–0,45 → Schub-Deckel bei ~103 km/h); (5) Watchdog @Frame 3000 (Abheben hängt → expliziter FAIL + Fail-Summary), Voll-Logs-Artefakt + diag-Annotations im Probe-Schritt für künftige Flakes. Ergebnis (Run **47654936900**): `phase15 lauf1/2/3 PASS` — Rotate 103,6–103,7 km/h, Abheben bei 95,7 km/h (AoA 12,2°, Höhe 3,03 m über Bahn), alle P15-Checks grün (0 Fehler). **GAME-BALANCE-Nachschlag (Run 47656446730):** die Welt-Viabilität war physikalisch unmöglich (Rotate erst ~246 m — hinter dem 260-m-Bahnende von Tempelhof). Fix: **Schub 4200→5000 N** (FlugLib) + **Bahn-/Helipad-Platte bei y=+0,25 angehoben** (Chunk-Böden trugen Default-Reibung 1,0 und fraßen die Kontakte). Gemessen: **Rotate @ 158 m, Abheben @ 206 m — in allen 3 Läufen identisch** (Bahnlänge jetzt Teil der Probe-Annotations). Der Probe bleibt **non-blocking**; der Test `tests/phase15_test.gd` ist in Viewport-Checks weiterhin unberührt von P1–P41.

**CI-Härtung nach Phase 39** (2026-12-06, Runs 47644781327 → 47651495040, Commit-Serie 8703f22…0035734): **P14-Flakiness gefunden + dreistufig gefixt** — der Aim-Assist-Abschnitt von `phase14_test` lud die offene Welt und die Sichtstrahl-Maske 1|8|16 sieht Welt-NPCs (Layer 8) und Welt-Fahrzeuge (Layer 16). Stufe 1 (Ent-Gruppieren + Einfrieren) reichte nicht — ein Welt-NPC blockierte die Sichtlinie, der Lock riss, der Folgefehler kaskadierte in einen `queue_free()`-Absturz auf `null`. Stufe 2 (Run 47646165049 grün): Fremd-NPCs komplett entfernt (physisch aus der Sichtlinie), Null-Guard am Blocker. **Stufe 3** (Run 47651080160 rot, `[P14] FAIL: Assist findet nach Sichtfreigabe kein Ziel mehr`): Welt-Fahrzeuge blockierten weiterhin intermittierend die Sichtlinie — Fix: Assist-Abschnitt komplett in eine isolierte Arena bei y=400 verlagert (Welt unangetastet), Spieler-Restore vor Sektion 5; **Run 47651495040 grün** (`phase14_test :: [P14] PASS`). **phase15_probe** unterlag bash `-e` (bei einem Fail-Lauf brach die Step ab, bevor die Fehler-Annotation emittiert wurde) — Fix `set +e`; P15 war **vorbestehend flaky** (Lauf 2 PASS / Läufe 1+3 FAIL, identisch `L schaltet das Fahrwerk nicht` + `Flugzeug hebt nicht ab`), Ursache (frame-fixe Gates + anämische Startbeschleunigung) gefunden und **behoben** — siehe „P15-Härtung“ oben (Run 47654936900, 3/3 PASS). **perf_probe**-Kennzahlen sind als `::notice::`-Annotation ablesbar (Run 47645468194): Vollausbau **706 Mesh-Instanzen / Draw-Call-Obergrenze 714 / 230 932 Dreiecke / 368 Kollisionsformen / 120 MultiMesh-Instanzen / RAM 108,6 MB / 2 298 Nodes**; die `p11`-Baseline wird im CI nicht gefahren — der P11-Delta bleibt **ungemessen**. Details: `docs/PHASE39_RESEARCH.md` (D6).

> Beim ersten Öffnen im Editor erzeugt Godot den globalen Klassen-Cache
> (`.godot/`) automatisch. In einem reinen Template-Build (ohne Editor) muss
> die Datei `.godot/global_script_class_cache.cfg` manuell gepflegt werden —
> genau das tut `python3 tools/regen_class_cache.py` (160 Einträge, Format
> exakt wie unten).
> **Wichtig:** Jeder Eintrag braucht die Felder `base`, `class`, `icon`,
> `is_abstract`, `is_tool`, `language`, `path` — fehlen `is_abstract`/`is_tool`,
> überspringt `ScriptServer::init_languages()` den Eintrag still und die
> Klasse fehlt im Parser („Identifier X not declared"), obwohl
> `get_global_class_list()` sie anzeigt. Format: `list=[{ "base": &"Node3D",
> "class": &"Foo", "icon": "", "is_abstract": false, "is_tool": false,
> "language": &"GDScript", "path": "res://…" }]`.

---

## Steuerung

**Wasser (Phase 13):** Schwimmen beginnt automatisch, sobald das Wasser zu
tief zum Stehen ist. `Shift` schwimmt schneller (Ausdauer), `C` taucht ab
und wieder auf, unter Wasser ist die Steuerung invertiert (`W` tiefer,
`S` auftauchen), `Space` klettert ans Ufer. Die blaue Luftleiste sitzt über
der Gesundheit; ist sie leer, ertrinkt man. Schusswaffen funktionieren
unter Wasser nicht, und Untertauchen baut die Fahndung schneller ab.

**Kampf (Phase 14):** `Q` geht an der nächsten Wand in Deckung und wieder
heraus. In Deckung gleitet `A`/`D` an der Wand entlang, bei **niedriger**
Deckung duckt man sich automatisch. **Rechte Maustaste halten** lehnt
heraus (Peek, präzise); ohne Zielen ist es **Blindfeuer** mit deutlich
höherer Streuung. `Q` erneut springt zur nächsten Deckung in Blickrichtung
(Cover-to-Cover), `Space` steigt über niedrige Deckung. Deckung ist
**zerstörbar** — wird die Wand zerschossen, steht man frei.
Ziel-Assist rastet beim Zielen weich auf das nächste sichtbare Ziel ein
(`X` wechselt das Ziel, Stärke im Pause-Menü → Einstellungen).
`H` **halten** zeigt die Flugbahn einer Granate, **Loslassen** wirft,
rechte Maustaste bricht ab (verbraucht nichts). Nachkaufen im Späti
(Polenböller, € 45) oder in der Asservatenkammer (2 für € 60).

**Flugzeug (Phase 15):** Am Flugplatz Tempelhofer Feld steht eine Maschine
am Anfang der Startbahn 09. `E` steigt ein (dabei gibt es automatisch einen
Fallschirm). `Shift`/`Strg` Gas, `W`/`S` Nicken (**S = Nase hoch**),
`A`/`D` Rollen, `Q`/`X` Seitenruder, `L` Fahrwerk. Vollgas bis etwa
100 km/h, dann `S` zum Rotieren. `E` in der Luft springt ab — man landet
im Freifall, nicht auf dem Boden. Zu harter Aufschlag oder Frontalflug in
ein Gebäude ist ein Crash.

**Fallschirm (Phase 15):** `F` öffnet in der Luft (am Boden bleibt `F` der
Tritt — Kontext-Regel statt Doppelbelegung). Der Schirm braucht **0,9 s**
zum Öffnen und unter **12 m** Resthöhe rettet er nicht mehr. `W` sinkt
schneller, `S` langsamer, `A`/`D` lenken, `C` macht scharfe Turns,
**`Shift` ist die Präzisionslandung** (Flare). `F` unter offener Kappe
kappt den Schirm. Beschuss/Explosion zerstört ihn ebenfalls. Der Schirm
ist **Einweg** — nach der Landung weg, Nachkaufen im Späti oder am
Flugplatz (€ 350). Wasserlandungen sind gnädiger. **Ohne Schirm tut jeder
Sturz weh** — Fallschaden gab es vorher nicht.

**Immobilien (Phase 15):** Sechs Objekte stehen mit „Zu verkaufen"-Schild
in der Stadt. `E` am Schild zeigt Kaufpreis, Wochenrate und Break-even in
Wochen. Gekaufte Objekte zahlen **einmal pro Spielwoche** (168 Spielstunden
über DayNight) automatisch Miete. Ohne Instandhaltung verwahrlosen sie
nach 3 Tagen und die Rate sinkt bis auf 35 % — Auffrischen am Schild für
€ 400. Jedes Objekt kann als **Safehouse** gesetzt werden und wird dann
zum Respawn-Punkt. Verkauf gibt 60 % zurück.

**Motorrad (Phase 16):** Im Kiez steht ein Bike. `E` steigt auf (der Fahrer
ist sichtbar), `W`/`S` Gas, `A`/`D` lenken. Bei Tempo **neigt sich das
Motorrad in die Kurve** (θ = atan(v²/(g·r)), aus der Lenkung berechnet),
richtet sich aber von selbst wieder auf — kein Umkippen. Hartes Gas bei
Tempo macht einen **Wheelie** (Vorderrad hoch, begrenzt). `Space` bremst,
`E` steigt ab. Ein harter Aufprall wirft den Fahrer ab.

**BVG-Bus (Phase 16):** Zwei Linien (M41, 100) fahren feste Haltestellen
ab. Am Halt ist die Tür offen — `E` steigt ein (Fahrkarte € 2), der Bus
fährt weiter und man wird mitgenommen, am nächsten Halt `E` zum Aussteigen.
Nur am Halt ein-/aussteigen (Tür-Interlock), Pleite = kein Einstieg.

**Taxi (Phase 16):** Im KiezFon (`P`) die **Taxi-Zentrale** anrufen → ein
Taxi fährt vor. `E` einsteigen wählt „Skip Trip": sofort ans nächste POI,
Fahrpreis **proportional zur Distanz** (Grundpreis € 3 + € 2/km). Pleite
wird abgelehnt.

**Zufalls-Events (Phase 16/17):** Auf den Straßen tauchen Events auf (blauer
Blip = Hilfe, roter = Feind). Näherkommen löst sie aus: **Überfall**
(`E` Brieftasche zurückgeben = € 120 ohne Fahndung, `F` behalten = € 600
mit Fahndung), **Tramper** (`E` mitnehmen = € 90), **Panne** (`E` reparieren
= € 150), **Bike-Diebstahl** (Phase 17, `E` Dieb stellen = € 200 ohne
Fahndung), **Geldtransporter** (Phase 17, `E` ausrauben = € 1500 + Fahndung 2).
Jedes Event ist **Einweg pro Typ** und wird im Spielstand gespeichert — kein Farmen.

**Crew im Fahrzeug (Phase 16):** Rekrutierte Gangmitglieder (`G`) steigen
mit ins Fahrzeug, wenn der Spieler einsteigt — sie sitzen sichtbar dabei,
fahren mit und steigen beim Ausstieg wieder aus und folgen.

**Hubschrauber (Phase 17):** Am Helipad neben der Startbahn in Tempelhof
steht ein Heli (nur geladen, wenn man nah genug ist). `E` steigt ein.
**`Shift`/`Strg` ist das Kollektiv** (Auftrieb rauf/runter) — bei etwa
**53 % Kollektiv schwebt** der Heli (Auftrieb = Gewicht). `W`/`S`/`A`/`D`
ist **zyklisch**: neigt den Heli für Horizontalflug (Vorwärts = Nase runter).
`Q`/`X` ist der **Heckrotor** (Gieren). Ohne zyklischen Input richtet sich
der Heli von selbst waagerecht auf (Schwebeflug-Hilfe). `E` in der Luft
springt ab (Freifall + Schirm). Weiche Landung auf den Kufen ist sicher,
ein harter Aufschlag (> 5 m/s Sinken) kostet HP, > 18 m/s ist ein Crash.
Auftrieb wirkt **zentral** (`apply_central_force`), Neigung nur über
Drehmomente — sonst rollt der Heli unkontrolliert (die klassische Falle).

**Flugschule (Phase 17):** Das Schild am Helipad (`E`) startet die nächste
offene Prüfung. **Rundflug:** 5 Ringe in der Luft über dem Flugplatz der
Reihe nach durchfliegen (Flugzeug **oder** Heli) → € 800. **Präzisionssprung:**
man wird über dem Ziel in den Freifall versetzt, öffnet den Schirm (`F`) und
landet auf der Matte — **Gold/Silber/Bronze** nach Distanz zum Zentrum
(≤ 3 m / ≤ 8 m / ≤ 20 m → € 600/400/200). Bestandene Prüfungen werden gespeichert.

**Rennen (Phase 18, KI + Runden in Phase 19):** Am Kiez (Ursprung) steht das
AVUS-Schild. Fahr im **Auto oder Motorrad ins Startfeld** — der Countdown
(3…2…1…LOS) startet automatisch. Dann die **8 Tore der Reihe nach** über
**2 Runden** durchfahren (Abkürzen zählt nicht, nur das nächste Tor). Wer vor
„GO" rollt, bekommt **+5 s Strafe**. **2 KI-Gegner** fahren den Kurs mit
(Transform-animiert, kein Physik-Body); am Ziel zählt die **Platzierung** —
**Platz 1 gibt +€ 500 Sieg-Bonus**. Medaille nach Gesamtzeit für 2 Runden
(Gold ≤ 95 s / Silber ≤ 120 s / Bronze ≤ 150 s → € 1000/600/300),
**Bestzeit + Siege werden gespeichert**. Aussteigen oder Zeitlimit (300 s)
bricht das Rennen ab. Kein Renn-Start, während Feuerwehr/Rettung im Einsatz
sind (deren Dienstwagen stehen sonst im Startfeld).

**Garage / Hangar (Phase 18, Heli + Flugzeug in Phase 19):** Im KiezFon (`P`)
die **Kiez-Garage** anrufen → Menü. „Nächstes Fahrzeug einlagern" snapshotet
das parkende Fahrzeug in der Nähe (Typ + ID + Upgrades + Lack bzw. Zustand)
und despawnt es; „Herausholen" stellt es mit vollem Zustand vor dir wieder
hin. **6 Slots**, eigene **Autos, Motorräder, Hubschrauber und Flugzeuge**
(kein KI-Verkehr). Die Garage durchsucht auch die Gruppe `plane` (Flugzeuge
hängen nur dort, nicht in `vehicle`). Roster wird im Spielstand gespeichert.

**Feuerwehr (Phase 19):** Im KiezFon die **Feuerwehr-Leitstelle** anrufen →
ein roter Feuerwehrwagen (mit Leiter) spawnt und du steigst ein. Fahr zu den
**Bränden** (prozedurale emissive Flammen-Kegel auf einer Straßenzeile) und
**halte die linke Maustaste** = Wasserkanone: das nächste Feuer in Reichweite
(20 m) wird gelöscht, ein dünner blauer Wasserstrahl zeigt das Ziel. Pro
gelöschtem Feuer **+12 s Zeitbonus**. Sind alle Feuer aus, steigt die **Stufe**
(mehr Feuer, mehr Zeit) und die Belohnung **50 × (Stufe+1)²** wird kassiert
(Stufe 1 = € 200, Stufe 2 = € 450, Stufe 3 = € 800, … Stufe 12 = € 8450).
**Zeit abgelaufen oder ausgestiegen = Fehlschlag**, zurück auf Stufe 1.
Gelöschte Feuer + beste Stufe werden gespeichert. Keine GPU-Partikel, keine
Licht-Quellen — die Flammen sind emissive Meshes mit Sinus-Flackern.

**Werkstatt-Rabatt (Phase 19):** Besitz du eine **Werkstatt-Immobilie**
(z. B. die Schrauberhalle Neukölln, über das Immobilienbüro kaufbar), gibt
**Kiez-Customs −25 % auf alle Umbauten** (Motor, Panzerung, Lackierung). Der
Rabatt wird im Tuning-Menü angezeigt und beim Kauf automatisch abgezogen
(z. B. Motor Stufe 1 statt € 400 nur € 300).

**Maßstab, Terrain & Vegetation (Phase 20):** Die gesamte Karte folgt einem
**dokumentierten, realistischen Maßstab** (`ScaleLib`): **1:4 horizontal**
(1 Spiel-Meter = 4 reale Meter, der ~3 km Kern entspricht ~12 km realer
Innenstadt) und **1:2,6 vertikal** (Höhen = real ÷ 2,6). Die Wahrzeichen sind
maßstäblich korrigiert (Fernsehturm 368 m → 141 m, Funkturm 147 m → 56 m,
Dom 114 m → 44 m, Siegessäule 67 m → 26 m); kleine Strukturen bleiben
lebensgroß 1:1. **Terrain:** Berlin ist flach (~34 m üNN) — der Kern
(Straßen/Häuser/Wasser/Startbahn) bleibt eben, nur **Wald und Parks** bekommen
maßstäbliche Hügel (Teufelsberg 120 m → 33 m, Müggelberg 115 m → 31 m,
Kreuzberg 66 m → 12 m) als begehbare/fahrbare Heightmap mit Kantenglättung
(keine Klippen zur Stadt). **Vegetation:** Kiefern, Laubbäume, Büsche und
Grasbüschel als **MultiMesh** (1 Draw Call für hunderte Instanzen), dichter
im Wald, gemischt in Parks.

**Parks & Kriminalität (Phase 20):** Die **12 größten Berliner Parks** sind
eingebaut — Tempelhofer Feld (300 ha), Großer Tiergarten (210 ha), Volkspark
Wuhlheide (166 ha), Gärten der Welt (100 ha), Britzer Garten (90 ha),
Treptower Park (88 ha), Volkspark Rehberge (78 ha), Schlosspark
Charlottenburg (55 ha), Volkspark Friedrichshain (52 ha), Volkspark
Hasenheide (50 ha), Botanischer Garten (43 ha), Volkspark Schönholzer Heide
(35 ha) — **plus Görlitzer Park** als Kriminalitäts-Hotspot. Jeder Park hat
Rasen, Wege, Bänke, Laternen, Teiche, ein Schild und **echte PKS-Kriminalität
2024** (`ParkLib`): der Kriminal-Index ist aus den realen Taten pro Hektar
normiert (Görlitzer Park 936 Taten = Index 100, Großer Tiergarten 48 = sehr
niedrig). **Alle Parks sind belebt:** Jogger, Gassigeher, Familien und
Radfahrer (Tageszeit steuert die Mischung), in Parks mit erhöhtem Index
zusätzlich **Dealer und Polizei** sowie **Überfall-Events**, die du vereiteln
kannst (+€ 80). Der Görlitzer Park ist als **kbO** markiert und **nachts
(22–6 Uhr) geschlossen** — dann kontrolliert die Polizei. Beim Betreten
zeigt das HUD Parkname + Kriminalitätsstufe; besuchte Parks und vereitelte
Überfälle werden gespeichert.

**Nebenjobs (Phase 21):** Zwei neue GTA-Nebenjobs über das KiezFon:
- **Vigilante (Polizei-Revier):** Ein Polizeiwagen spawnt, du steigst ein und
  jagst ein **fliehendes Verbrecher-Auto** (rot). Halte es im Fang-Radius
  (10 m, 2 s) → verhaftet. **12 Stufen**, Belohnung **50 × n²** (Stufe 1 = € 50,
  Stufe 12 = € 7.200 + € 2.000 Legend-Bonus), Zeitlimit sinkt, Tempo steigt.
  **Aussteigen = Abbruch**, Fail → Reset auf Stufe 1 (wie GTA Vice City).
- **Taxi-Schicht (Taxi-Zentrale):** Du **fährst** das Taxi (beige), holst
  Fahrgäste ab und lieferst sie zum Ziel. Fahrpreis nach Distanz, **Trinkgeld
  wächst mit der Serie** (Deckel nach 10 Fahrten). Bewertung **1–5 Sterne** aus
  Restzeit + Schaden (Crashes); gute Fahrt (≥4 Sterne) hält die Serie, schlechte
  (≤2) bricht sie. Aussteigen beendet die Schicht (Statistik bleibt).

**Renn-Serien (Phase 21):** Über das KiezFon („Renn-Serie") startest du ein
**Championat über 3 Kurse** — AVUS-Kiez-Ring, Tempelhof-Sprint und Tiergarten-
Runde (alle auf dem Straßenraster). Pro Platz gibt es Punkte (10/6/3), nach
3 Rennen wird abgerechnet: **Champion** (≥20 Punkte) = € 1.500, sonst € 300
Teilnahme. Ohne Serie bleibt der Kiez-Rundkurs wie gehabt (Einfahrt ins
Startfeld). Jedes Kurs-Startfeld hat ein Schild.

**Jahreszeiten & neue Parks (Phase 21):** Ein **32-Tage-Jahr** (8 Tage je
Jahreszeit, Tag 0 = Frühling/Montag) färbt Laub/Busch/Gras/Rasen über die
geteilten Materialien — **Frühling** frisches Grün, **Sommer** satt, **Herbst**
Orange/Braun (Laubwechsel), **Winter** kahl/bereift (Kiefern bleiben immergrün).
Die Uhr im KiezFon zeigt Tag + Jahreszeit. Zwei neue Parks mit **echter PKS 2024**:
- **Mauerpark** (15 ha, 207 Taten → Index 21): **Flohmarkt jeden Sonntag 10–18 Uhr**
  (bunte Stände, ganzjährig), **Bearpit-Karaoke** im Amphitheater (Sommer-Sonntag
  ab 15 Uhr) und die **Hinterlandmauer** mit Graffiti. Flohmarkt/Karaoke ziehen
  extra Besucher an; die Marktverwaltung warnt real vor Taschendieben.
- **Viktoriapark** (12,8 ha, 25 Taten → Index 3): begehbare **Kreuzberg-Kuppel**
  (10 m) mit **künstlichem Wasserfall** (real 24 m → 9 m, Betrieb April–Oktober
  9–21 Uhr, **im Winter aus**) samt Felsen und Teich, dazu das **Schinkel-
  Nationaldenkmal** auf dem Gipfel. Bäume/Bänke sitzen auf der Kuppel.

**Panzer & bewaffnetes Boot (Phase 22):** Neuer KiezFon-Kontakt **„Kiez-Warstock"**
(Militär-Surplus, GTA-Online-Warstock-Rezept):
- **Rhino-Panzer (€ 250.000):** Lieferung vor den Spieler, `E` einsteigen.
  WASD fahren (langsam, ~43 km/h), **Maus zielt** (Turm + Rohr folgen der Kamera,
  konvergent auf 80 m), **LMB = 120-mm-Explosivgranate** (gerade Linie, 70 m/s,
  Radius 8 m — ein Treffer zerlegt ungeschützte Fahrzeuge, Nachladen 2,5 s).
  **Ketten zermalmen Autos** (Impuls + Brand, der nach 30 s ausbrennt) und
  plätten Fußgänger. **95 % Kugelschutz**, Explosionen wirken voll → 2–4 Treffer
  bis zum Aus (GTA-Parität). Besitz persistiert; erneuter Anruf = kostenlose
  Ersatzlieferung.
- **Bewaffnetes Boot (€ 90.000, Charter nötig):** Bug-MG-Turm (±45° Schwenk),
  **LMB = Hitscan-MG** aus der Helm-Kamera, **Überhitzung nach 13 Schüssen**
  (3 s Sperre, Predator-Rezept). Fahrleistung identisch zum 40-PS-Boot.
  Auch an der **Reederei mietbar (€ 650)**.

**Immobilien-Ausbau (Phase 22):** Der **Hangar-Kauf** (Hangar 3, Tempelhof)
stellt jetzt **persönlichen Heli + Flieger direkt vor das Tor** (außerhalb
von Startbahn/Helipad); Verkauf entfernt sie, Besitz wird geladen. Zwei neue
kaufbare Werkstätten — **Havel-Schrauber Spandau** (€ 58.000) und **Platten-
Schmiede Marzahn** (€ 54.000) — neben den bestehenden Tuning-Buden; Besitz
gibt automatisch den P19-Rabatt (−25 %). Katalog jetzt **8 Objekte**.

**Feuer-Ausbreitung (Phase 22):** Während des Feuerwehr-Einsatzes breiten
sich Brände **alle 8 s** aus — bevorzugt auf **nahe Fahrzeuge** (Brand wandert
mit, brennt nach 30 s aus → kleine Explosion), sonst auf einen Bodenpunkt im
18-m-Ring. Hart budgetiert: **max. 2 Generationen, 12 Feuer total**. Jedes
Feuer hat jetzt eine **Rauch-Säule** (3 Quads in einem Mesh, transparent,
keine GPU-Partikel/Lichter). Wasser löscht auch Fahrzeug-Brände.

**Tram M10 (Phase 23):** Die **BVG-Tram M10** fährt als feste 3.072-m-Schleife
durch den Norden der Karte (Naturkundemuseum → **S+U Hauptbahnhof** →
Eberswalder Str. → Frankfurter Tor → Warschauer Str. → Bersarinplatz →
Nordbahnhof → Gedenkstätte Berliner Mauer, **8 Stationen**, Vorbild: reale
M10 Turmstraße ↔ Warschauer Straße). Schienen + Unterstände sind **2 gemergte
Meshes**; die Tram streamed in Nähe (350 m) und despawnt bei 450 m. Die KI
bremst vor Stationen (Bremsweg v²/2a) und vor Hindernissen (1 Ray), hält
**4 s** und fährt weiter — wie die GTA-Metro. **`E` kapert die Tram** und
fährt selbst (`W`/`S` Gas/Bremse entlang der Schiene, Ausstieg → KI übernimmt).
Die Tram ist **unzerstörbar** (GTA-Parität) und **zermalmt** Fußgänger/Autos
bei Tempo ≥ 3 m/s über eine Crush-Area. HUD-Hinweis bei Nähe (Slot 390).

**Polizei-Vertiefung (Phase 23):** Straßensperren jetzt **GTA-getreu**:
ab **3 ★**, Chance **12/18/30 %** je Sternstufe (Wurf alle 6 s), **2 quer
gestellte Polizeiautos bei 3 ★, 4 bei 4–5 ★** plus 3 Absperr-Barrieren und
**Nagelstreifen**. Wer über den Streifen fährt, dem **platzen die Reifen**:
Tempo ×0,45 + permanenter Lenk-Zug zur Seite — Werkstatt/Reifenwechsel
(`repair_tires`) hilft. **Panzer (Ketten) und Tram sind immun.** Der
Wanted-Abbau ist jetzt stufenabhängig: **30/45/60/75/90 s pro Stern**
(5 ★ brauchen 75 s je Stern — GTA-V-Rezept), statt fixer Rate.

**Abschleppdienst (Phase 23):** Neuer KiezFon-Kontakt **„Abschleppdienst
Kreuzberg"**: Ein oranger Abschleppwagen spawnt, `E` einsteigen, rückwärts
an den markierten **Pannenwagen** (≤ 6,5 m, langsam) → er wird eingehakt
(folgt eingefroren hinter dem Wagen). Zur **Werkstatt Kreuzberg** bringen
und **stillstehen** in der Abgabezone → Belohnung **50 × (Stufe+1)²**
(Stufe 1 = € 200, Stufe 3 = € 800), nächster Pannenwagen weiter weg.
Hartes Bremsen/Rammen (> 12 m/s) löst den Haken. Aussteigen = Abbruch,
Statistik (Abgeschleppt / Verdienst / beste Stufe) wird gespeichert.

**Polizei-Heli (Phase 24):** Ab **3★** kreist ein **Polizei-Heli** (Police
Maverick) über dir — nachts mit **Suchscheinwerfer**. Feuer frei erst, wenn
der Spotlight dich **2,5 s** erfasst hat: ständiges Bewegen bricht den
Ziel-Lock (GTA-Rezept). Zwei Schützen feuern aus den Türen (7 Schaden/Salve).
Ab **5★** kommt ein zweiter Heli. Der Heli ist **abschießbar** (MG braucht
viele Treffer, RPG/Granate einen) — er trudelt ab, explodiert am Boden, und
der Abschied **erhöht die Fahndung**. Rückzug bei <3★ oder wenn du in Bahn /
unter Wasser tauchst. Reine Transform-Animation (kein Flug-Solver), ~4 Draw
Calls, emissiver Kegel statt Licht (iGPU).

**Panzerfeste Reifen (Phase 24):** Neues Tuning-Upgrade bei Kiez-Customs —
**Bulletproof Tires für €4.000** (GTA-V-Preis, −25 % bei eigener Werkstatt).
Damit sind deine Reifen **immun gegen Nagelstreifen** (und Kugeln/Feuer):
die P23-Sperren platzen sie nicht mehr. Geplatzte Reifen kannst du günstig
**reparieren (€150)**. Besitz wird im Fahrzeug-Upgrade gespeichert.

**Kiez-Kurier (Phase 24):** Neuer KiezFon-Kontakt **„Kiez-Kurier"** (GTA-SA-
Courier-Rezept): Ein gelbes Kurier-Moped spawnt, du lieferst Pakete in **gelbe
Ringe** (einfahren = abgegeben, nicht durchrasen). **4 Level** mit steigenden
Zielen (3/4/5/6) und Zeitlimits (3/5/5/10 min). Absteigen = **20-s-Karenz**,
dann Abbruch. Zahlung = **Zeitbonus + €100 je übrigem Paket**. Nach Level 4
wird das Depot (Späti Alex) zum **Asset: €2.000/Tag**, am grünen Ring abholen.

**Der Große Kiez-Coup (Phase 24):** Endgame-Heist nach GTA-V-Struktur. Neuer
KiezFon-Kontakt **„Lasse"** (Planungsbüro), freigeschaltet nach **allen 6
Story-Aufträgen**. Planungsbrett → **3 Setups** (Fluchtwagen ins Versteck
stellen, Bohrer & Masken an der Werkstatt, KaDeWe ausgucken) → **Finale**:
zum KaDeWe (Juwelier-Etage = „Jewel Store Job"), Tresor anbohren (6 s in der
Zone), Beute secured → **4★ Alarm** → Flucht ins Versteck. Payout **€50.000 ×
85 %** (Lasse/Fahrer/Schütze je 5 % Crew-Cut) = **€42.500**, **Elite-Bonus
+€5.000** unter 5 min + lebendig. Fahndung verfällt, Crew taucht unter.
Replay nach 1 Tag Cooldown (Setups zurückgesetzt).

**SEK/NOOSE-Eskalation (Phase 25):** Ab **4★** rückt das **SEK** an (GTA5
NOOSE TRU): ein dunkelgrüner SEK-Wagen rammt aggressiv, **2 gepanzerte
Officer** (Taktik-Helm, Body Armor — halten **2.5×** so viel aus) feuern
**Carbine** (12 Schaden, 0.6 s Takt, Reichweite 28 m). Ab **5★** zwei Teams
(2 Wagen + 4 Officer). Rückzug bei <4★, in Transit oder unter Wasser.
Gefallene Officer werden ersetzt, Leichen nach 20 s abgeräumt.

**Drift-Tuning (Phase 25):** Bei Kiez-Customs gibt es **Low-Grip-Reifen**
(€500, GTA Online LS Car Meet) — halbiert die Hinterachs-Haftung, der Wagen
geht quer. Dazu **Reifenrauch** in 9 Farben (Weiß €1000 … Pink €2500):
Handbremse bei Tempo = Burnout-Wolke, mit Low-Grip + Lenkung = Drift-Rauch.
Rauch ist **1 Mesh pro Wagen** (kein GPU-Partikel), nur sichtbar beim
Rauchen. Beide Upgrades persistieren im Fahrzeug-Upgrade-Block.

**Kiez-Spedition (Phase 25):** Neuer KiezFon-Kontakt **„Kiez-Spedition"** —
ein **Cargo-Anhänger** (neue Fahrzeuggattung) spawnt neben dir. Beliebigen
Wagen nehmen, **rückwärts ≤4 m bei ≤3 m/s** → automatisch eingehängt
(GTA Tow Hitch). Der Anhänger folgt kinematisch (5,5 m), Fracht zur
**blauen Zone** liefern (Stillstand ≤2 m/s) → **40 × (L+1)²** (Stufe 1 =
€160). Aussteigen hängt ab (Job läuft weiter), harter Ruck >16 m/s reißt
den Haken ab. Zeitlimit 120 s + 20 s je Stufe. Statistik wird gespeichert.

**Safehouse-Upgrades (Phase 25):** Jedes besessene Objekt kann am Makler
aufgerüstet werden (GTA-Online-Mansion-Rezept): **Garage €8000** (Personal-
wagen steht am Safehouse, zieht beim Safehouse-Wechsel mit), **Waffenkammer
€12000** (Magazin wird am Safehouse aufgefüllt), **Sanitätsstation €6000**
(volle Heilung). Benefits wirken in **8 m** Nähe mit **30 s** Cooldown.
Upgrades verfallen beim Verkauf und werden gespeichert.

**SEK-Tränengas (Phase 26):** Verschanzt du dich bei **4★+ in Deckung**,
wirft das SEK **Tränengas** (GTA-NOOSE-Rezept): Officer ≤20 m + 8 s Cooldown
→ Wolke an deiner Position (0.5 s Zünder, **4 m Radius, 6 s Leben**).
In der Wolke: **3 Schaden/0.5 s** + deine Deckung wird zwangsweise
verlassen — rauslaufen! Max 2 Wolken gleichzeitig, 1 Mesh pro Wolke
(kein GPU-Partikel). Rückzug des SEK räumt die Wolken ab.

**Neon & Felgen (Phase 26):** Bei Kiez-Customs: **Neon-Unterboden** —
Kit €1500 einmalig + Farbe €650 (8 Farben, GTA-V-Preise). Ein emissives
Quad unter dem Wagen, **kein echtes Licht** (iGPU-Gesetz). Dazu
**Felgen-Kategorien**: Sport €800, Chrome €1200, Offroad €1000 (größere
Räder), Lowrider/Whitewall €900, Serie gratis. Beide Upgrades persistieren
im Fahrzeug-Upgrade-Block, Werkstatt-Rabatt gilt.

**Boots-Spedition (Phase 26):** Neuer KiezFon-Kontakt **„Boots-Spedition"**
(GTA-6-Hitch-Rezept): Trailer mit Boot spawnt — das Boot kann **nicht vom
Trailer besteigen** werden. Wagen nehmen, Trailer hängen (≤4 m/≤3 m/s),
zur **blauen Wasserzone** an der Spree (≤14 m, Stillstand) → Boot wird zu
Wasser gelassen und ist frei fahrbar. Zurück an den Trailer (≤7 m,
langsam) = **aufgeladen** (Zwei-Wege-System), dann zur **gelben Depotzone**
an der Reederei Treptow → **60 × (L+1)²** (Stufe 1 = €240). Zeitlimit
150 s + 25 s je Stufe, Aussteigen hängt ab (Job läuft weiter). Statistik
wird gespeichert.

**Safehouse-Innenräume (Phase 26):** Dein aktives Safehouse wird im
begehbaren POI-Innenraum **möbliert**: **Bett** (E) = heilen + speichern +
**6 h Zeit vorspulen** (GTA-Michael-Rezept) — aber **bei Fahndung
blockiert** („erst die Polizei abschütteln"). **Waffenschrank** (E) =
Magazin auffüllen. Die Zeit läuft echt vor (Miete/Wochen bleiben korrekt).
Safehouse-Wechsel oder Verkauf räumt die Möbel ab, Besitz wird geladen.

**Verhaftung / Busted (Phase 27):** Die Polizei nimmt dich jetzt **fest**
statt nur zu schießen. **Zu Fuß** bei **1–2★**: steht ein Officer ≤3 m neben
dir und du **bleibst stehen**, läuft ein 3-s-Countdown → **Busted**. **Im
Wagen**: erst nach **~1 min Verfolgung ohne einen Cop zu verletzen** +
Streifenwagen ≤10 m + **Stillstand** (GTA-Regel). Jeder Cop-Treffer wirft
die Verfolgungsuhr zurück. **Busted** = Kaution **€100 × Level** (gedeckelt
auf dein Konto), **Munition konfisziert**, Respawn an der **nächsten
Polizeiwache**, Fahndung weg, HP 100. **1★-Cops schießen nicht** — sie
halten dich nur an („hold at gunpoint"), ab 2★ wird geschossen, NOOSE
(≥4★) verhaftet nie.

**Xenon & Kennzeichen (Phase 27):** Bei Kiez-Customs: **Xenon-Scheinwerfer**
in **8 Farben** (€650, geteilt mit Neon) — 2 emissive Quads vorn, **kein
echtes Licht** (iGPU). **Wunschkennzeichen** (€600): Text eingeben
(**A–Z/0–9/Leerzeichen, max 8 Zeichen**, GTA-Online-Regel), wird als
**Label3D** auf weiße Platte hinten montiert. Beide werden am Fahrzeug
gespeichert und bei jedem Laden wieder angelegt.

**Kleiderschrank & TV (Phase 27):** Im möblierten Safehouse: **Kleiderschrank**
(E) wechselt den **Kiez-Look** (Standard → Blau → Rot → Grau → Grün, als
geteiltes Material auf dem Player-Rig — NPCs bleiben unberührt), wird
gespeichert. **TV** (E) = **1 h Zeitvertreib** (Zeit läuft echt vor, Miete/
Wochen bleiben korrekt).

**Feuerwehr-Drehleiter (Phase 27):** Im Feuerwehrwagen schaltet **L** die
**Drehleiter** durch (Stufe 0–3, telescoping Mesh). Jede Stufe hebt den
Sprüh-Ursprung **+2.5 m** und die Wasserkanonen-Reichweite **+4 m** (20 →
24 → 28 → 32 m) — so löschst du weiter entfernte oder höher gelegene Herde.

**Verwahrstelle / Impound (Phase 28):** Wirst du **verhaftet (Busted)**,
wandert dein gefahrener Wagen zur **Verwahrstelle** (Hof neben der Wache
Mitte) und wird eingefroren. Zurückholen: am Schalter **€250** zahlen
(freie Fahrt, kein Wanted) — oder über den Zaun steigen und **selbst
klauen** (ins Auto steigen) → sofort **2★ Fahndung** (GTA-Online-Regel).
Der Wagen bleibt in der Verwahrstelle, bis er ausgelöst oder geklaut wird.

**Lowrider-Hydraulik (Phase 28):** Bei Kiez-Customs: **Hydraulik** in 3
Stufen (Standard €3000 / Custom €7000 / Competition €15000, GTA-Benny's-
Rezept). Im Wagen: **B tippen = Hop** (Hüpfen), **B halten + WASD = Tilt**
(Front/Heck/Seite neigen). Höhere Stufe = stärkerer Hop/Tilt, **kein
Top-Speed-Effekt** (nur Show/Federung). Wird am Fahrzeug gespeichert.

**Abschlepp-Seilwinde (Phase 28):** Im Abschleppwagen zieht **LMB halten**
das Pannenauto aus **bis zu 15 m** mit 4 m/s heran (Kabel sichtbar), bis es
in Haken-Reichweite ist und automatisch greift — echtes Heranziehen statt
nur Hinterherfahren (GTA-Tonya-Winde).

**Safehouse-Deko (Phase 28):** Am Makler: **Deko-Paket €4500** (GTA-Online-
Interior-Stil) — Wandbilder, Topfpflanzen, Teppich + **Stehlampe** (emissiv,
*kein echtes Licht*). Wird im möblierten Safehouse-Innenraum ergänzt, nur
bei Besitz + aktivem Safehouse, persistiert.

**Criminal-Profile (Phase 29):** GTA-VI-System — misst **WIE** du Verbrechen
begehst, getrennt vom Wanted und **persistent** (überlebt Busted/Flucht).
5 Stufen: **Professional → Hardened (40) → Violent (90) → Psycho (150) →
Irredeemable (220, permanent)**. Cop-Kill +15, Zivilisten-Kill +10,
Cop-Treffer +2; bei sauberer Zeit (kein Wanted, 10 s Karenz) driftet das
Profil mit −1/s zurück. Wirkung: Professional/Hardened → Polizei hält bei
1★ nur an (schießt ab 2★), ab Violent tödlich schon ab 1★; **ab Psycho
keine Verhaftung und kein Ergeben mehr** — die Polizei schießt sofort.
HUD-Zeile ab Hardened (Slot 660), gespeichert im Spielstand.

**Asservatenkammer (Phase 29):** Busted konfisziert jetzt die **Waffe in
der Hand** (GTA V: Waffe + Munition weg) — sie landet in der Asservatenkammer
der **nächsten Wache**. Am Schalter (E) für **€150** auslösen → Waffe
zurück (Munition bleibt konfisziert, GTA-Regel). Eine Waffe gleichzeitig,
persistiert; der Schalter existiert nur, solange eine Waffe verwahrt wird.

**Ergeben / Surrender (Phase 29):** Mit **Y** ergibst du dich — sofortige
Verhaftung ohne Countdown/Eskalation (GTA VI). Bedingungen: zu Fuß,
**Fäuste** (Waffe holstern), **Stillstand**, Officer ≤4 m, **1–2★**,
Profil ≤ Violent und **kein Cop-Treffer** in dieser Verfolgung. Es gelten
die normalen Busted-Folgen (Kaution, Waffe/Munition weg, nächste Wache).

**Bewährung (Phase 30):** Nach jeder Verhaftung stehst du **90 s unter
Bewährung** (HUD-Zeile). Bleibst du sauber (kein Wanted), sinkt dein
**Criminal-Profile um 10** („Bewährung erfolgreich"). Wirst du rückfällig
(Wanted >0), wird die Bewährung **widerrufen** — kein Bonus. GTA-VI-Regel:
Busted/Ergeben schaden dem Profil nicht, sauber bleiben ist der sichere Weg.

**Widerstand / Resisting Arrest (Phase 30):** Läuft der Festnahme-Countdown
und du **läufst los** (statt stehen zu bleiben), reißt du dich los — der
Countdown bricht ab, aber die **Fahndung steigt um 1★** (GTA IV/V/VI:
Widerstand eskaliert). 2 s Sperre gegen Spam; im Wagen = einfach weiterfahren.

**Sozialstunden / Rehabilitation (Phase 30):** Auf der **Wache** (E-Menü)
kannst du **Sozialstunden ableisten (€80)** → dein **Criminal-Profile sinkt
um 20** und **2 Spielstunden** vergehen. Aktiver Profil-Abbau (GTA VI:
saubere Aktionen senken das Profil). **Irredeemable** ist permanent — dort
wirken Sozialstunden nicht.

**Börse / Aktienmarkt (Phase 31):** Im **KiezFon** der Tab **„Börse"** —
**8 Aktien** an **2 Börsen**: **LCN** (offline, missionsgetrieben, ruhiger)
und **BAWSAQ** (volatiler, schnell). Kurse schwanken pro Tick (Mean-Reversion
zum Basispreis + Noise). **Aufträge bewegen den Markt** (GTA-Lester-Rezept):
ein erfolgreicher Coup lässt den Gewinner **+18 %** steigen und den Verlierer
**−14 %** fallen — vorher beim Gewinner kaufen, danach beim Verlierer auf den
Rebound setzen. **+1/−1** kauft/verkauft je Ticker, der Depot-Wert steht im
Kopf. Kurse + Portfolio werden gespeichert.

**Ammu-Nation (Phase 31):** Zwei **Waffenläden** (Mitte, Neukölln), `E` am
Tresen: **4 Waffen** (Pistole €550 / MP €1200 / Pumpgun €1500 / AK €2500),
**Munition €24** (füllt das Magazin), **Schutzweste €250**. Gekaufte Waffen
sind **„owned"** und landen im **Weapon-Locker** (nach Busted wiederholbar).
Die **Rüstung absorbiert 50 %** des eingehenden Schadens (volle Weste halbiert
ihn); bei **Busted/Wasted** wird sie konfisziert.

**Leben & Straßen-Detail (Phase 31):** Berlin folgt einem **Tagesplan** —
zur **Rush-Hour (7–10, 16–19 Uhr)** sind Gehwege und Straßen voll (Pool-Cap
**16** Passanten, **10** Autos), **nachts** leert sich die Stadt (Faktor 0.30).
**120 Fern-Passanten** bevölkern den Horizont in **einem einzigen MultiMesh**
(kein Draw-Call-Overhead). Straßen haben jetzt **Bordsteine, weiße Spurkanten,
Zebrastreifen an Kreuzungen** und **Street-Props** (Hydranten, Bänke,
Mülleimer, Fahrradständer, Pflanzkübel) — alles statische Merge-Geometrie
ohne Per-Frame-Kosten. Das iGPU-Gesetz bleibt: keine neuen echten Lichter,
kein GI/SSR, keine GPU-Partikel.

**Echte Oberflächentexturen (Phase 32):** Straßen, Gehwege, Fassaden, Holz, Metall, Vegetation und Wasserbetten tragen jetzt **realistische CC0-Texturen** (Albedo + Normal-Maps) statt reinem Noise — Asphalt-Aggregat, Backstein-Fugen, Beton-Poren, Holzmaserung, Grasnarbe. Die Maps sind winzig (~391 KB im Repo, 256²/128²), werden geteilt und zur Laufzeit geladen (kein Editor-Import, Fallback auf prozedural). **0 neue Draw Calls**, iGPU-Gesetz bleibt. Lizenz CC0 1.0, Herkunft in `assets/textures/CREDITS.md`.

**Low-Poly-Modelle (Phase 33):** Fahrzeuge, Fern-Passanten und Waffen sind jetzt **echte Low-Poly-3D-Modelle** (CC0 von Kenney/Quaternius) statt Box-Konstruktionen — richtige Karosserien (Sedan/Polizei/Taxi), menschliche Silhouetten und detaillierte Waffen. Die Modelle werden zur Laufzeit aus GLB geladen, zu **einem Mesh pro Modell** gemerged (Material-Farben als Vertex-Colors gebacken → **1 Draw Call**) und aufs Spiel normalisiert. **Physik, Waffen-Stats, Paint und das modulare Waffen-System bleiben erhalten** (Collider/Räder unverändert, Werkbank weiter modular). Ergebnis: mehr Dreiecke, aber **weniger Draw Calls und Nodes**. ~825 KB im Repo, iGPU-Gesetz bleibt. Lizenz CC0 1.0, Herkunft in `assets/models/CREDITS.md`.

**Realismus-Push (Phase 34):** Die Grafik wird **drastisch** aufgewertet. (1) **Scan-basierte PBR-Texturen** (ambientCG, CC0) für Asphalt/Beton/Backstein/Putz/Metall bekommen zusätzlich eine **Roughness-Map** (realistischer Glanz: nasser Asphalt, matter Beton, glänzendes Metall) und Metall eine **Metallic-Map** — Albedo 256², Normal/Roughness/Metallic 128², **16 PNGs ~651 KB** fest im Repo (`assets/textures/pbr/`), geteilt → **0 neue Draw Calls**. (2) **Keine Blocky-Menschen mehr:** Die Fern-Crowd nutzt jetzt **4 realistische, durchgehende Scitizia-Menschen** (CC0, ~1.2k Tris, eingebettete 256×512-PNG-Textur, Männer/Frauen/Alt/Jung) statt der Kenney-Box-Figur — eine MultiMeshInstance pro Variante (1 Draw Call/Variante), Round-Robin verteilt → lebendige Vielfalt. Die ungenutzten Skelett-Animationen wurden **gestrippt** (Footprint: je ~165–179 KB, ~695 KB gesamt). (3) **Himmel-Politur:** schärfere Sonnenscheibe. Die realistischen Menschen erhöhen die Dreieckszahl bewusst (+135k bei nur 4 Crowd-Draw-Calls, iGPU-tauglich). **Assets gesamt 2,40 MiB** — weit unter dem Plattform-Limit, hartes Budget in Tests verankert. Physik/KI/Waffen-Stats/Paint bleiben, iGPU-Gesetz unangetastet (kein GI/SSR/SSAO/GPU-Partikel/neue Lichter). Lizenzen CC0 1.0, Herkunft in `assets/textures/pbr/CREDITS.md` + `assets/models/CREDITS.md`, Recherche in `docs/PHASE34_RESEARCH.md`.

**Half-Life-2-Grafikziel + Hauptcharakter (Phase 35):** Grafik-Ziel ist jetzt **Half-Life 2** (Source-Engine-Look: Normal-Maps + Cubemap-Specular + baked-Radiosity-Tiefe + HDR-Tonemapping + industriell-kühle Palette). iGPU-sicher angenähert durch: (1) **512²-PBR** (Albedo+Normal) + **AO-Map** (Holz, weiche Crevice-Tiefe ≈ baked Lightmaps) + vertiefte Normal-Reliefs + mehr Distanz-Fog + entsättigter Industrie-Ton (FILMIC). Sky-Reflections auf Metall = HL2-`$envmap`. (2) **Hauptcharakter-Skin:** Der Spieler ist nicht mehr blockig — ein **skulpturaler Hero-Körper** (gerundete Limbs, Ei-Kopf mit Gesicht, Hände/Stiefel) ersetzt die Boxen, mit Stoff-/Haut-Relief. Das geteilte 10-Bone-Rig bleibt → **Gore/Outfit/Aim-IK/Ragdoll funktionieren unverändert**. (3) **Waffen-Koexistenz:** Standard-Waffen zeigen den Low-Poly-Skin, an der **Werkbank veränderte** Waffen den modularen Assembler (sichtbare Aufsätze) — beide funktionieren nebeneinander. (4) **Gore+:** varied Blut-Splats (Rotation/Jitter) + **Blutpfützen** an Todesstellen. **Red-Faction-Geo-Mod** (zerstörbare Umgebung) und das komplette Gore-System wurden explizit verifiziert (phase12/phase2/phase3 PASS). Größenlimit jetzt **GitHub** (Repo < 1 GB, Datei < 100 MB) — Spielinhalt ~8,85 MiB, riesiger Spielraum. iGPU-Gesetz unangetastet. Recherche im Detail in `docs/PHASE35_RESEARCH.md`.

**Half-Life-2-Physik + Grafik-Finalisierung (Phase 36):** Physik UND Grafik nähern sich HL2. (1) **PhysicsMatLib** — 14 geteilte, gecachte PhysicsMaterial-Presets im **Source-$surfaceprop**-Stil (asphalt/concrete/plaster/brick/wood/metal/glass/plastic/rubber/grass/dirt/flesh/ice/default), verdrahtet an **Destruction-Trümmer** (Material-Kategorie des Blocks), **Welt-Props** (rust/metal/wood/brick/concrete/rubber/glass/grass-Mapping) und **Ragdoll** (flesh, leicht höhere Dämpfung) — Havok-Kategorien-Parität über Godot/Jolt ohne absolute Konstanten-Behauptungen. (2) **Tempolenkbegrenzung** `steering *= clampf(1 − speed/55, 0.28, 1.0)` zentral für Spieler und KI — volle Sperre nur bei niedriger Geschwindigkeit, iGPU-kostenfrei. (3) **Fahrzeuge +2:** SUV (`q-cars-suv`) und Sportwagen (`q-cars-sportscar`) — **Quaternius Cars Pack, License „CC0“** (Pack-Seite verifiziert 2026-12-04; Repack-ATTRIBUTION.md CC0-1.0), ~377 KB, self-contained; die Welt spawnt `kiez_suv` + `kiez_sport`. Die Kenney-k-cars wurden verworfen (fehlende externe `colormap.png`). (4) **Crowd 8 statt 4 Varianten** (Scitizia multidao_05..08, CC0) → lebendigere Fern-Bevölkerung (MultiMesh, 1 Draw Call/Variante). (5) **Eigene Wasser-Normal-Map** (kachelbar, 2 UV-Oktaven, RGB) ersetzt das Sinus-Paar im Wasser-Shader — WaterLib-Wellenphysik unverändert. (6) **HL2-Detail-Micro-Normale** (`detail_n.png`, Mischstärke eingebacken) als `detail_normal` auf allen PBR-Oberflächen (DETAIL_UV_1). (7) **Prozedurale Hit-Reaktionen** am Humanoid-Rig: Feder-gedämpftes **Flinch** bei Treffern (Spieler und NPCs) und **Lande-Dip** bei harten Landungen (sink > 4 m/s) — keine neuen Systeme, Gore/IK/Ragdoll bleiben. (8) **GitHub-Budget** bleibt (Repo < 1 GB; Spielinhalt ~10 MB). Δ P35→P36: **+14 Surfaces / +8 004 Dreiecke / +2 Shapes / +3,4 MB RAM / +28 Nodes** (perf_probe, 280 Chunks). Volle Regression **35/35 PASS**. iGPU-Gesetz unangetastet. Detail-Recherche in `docs/PHASE36_RESEARCH.md`.

**Rettungsdienst (Phase 18):** Im KiezFon die **Rettungsleitstelle** anrufen →
ein Krankenwagen (RTW, weiß + rotes Kreuz) spawnt und du steigst ein. Fahr
zum **Patienten** (blau markiert, auf einer Straße), hol ihn ab (Nähe gibt
+20 s Zeitbonus), dann zur **Charité** liefern. Belohnung **50 × Level²**
(Stufe 1 = € 50, Stufe 2 = € 200, …), jede Stufe ein Patient weiter weg.
**Zeit abgelaufen oder ausgestiegen = Fehlschlag**, zurück auf Stufe 1.
Gerettete Patienten + beste Stufe werden gespeichert.

**Boot (Phase 13):** `E` am Boot besteigt/verlässt es, `W`/`S` Gas,
`A`/`D` Ruder. An der Reederei (`E` am Tresen) Boot mieten (15 PS ohne
Schein), Schnellboot 40 PS erst nach Charterbescheinigung, Lieferung zum
Standort. Es gilt das Tempolimit der Wasserstraße — zu schnell kostet Geld.

| Taste | Aktion |
|---|---|
| `WASD` / Pfeile | Bewegen |
| `Shift` | Sprinten |
| `C` / `Strg` | Ducken |
| `Space` | Springen / an Kante **klettern (Mantling)** |
| `F` | Nahkampf-**Tritt** (stößt Props weg, Schaden an NPCs) |
| `E` | Objekt **greifen** / loslassen / **Werkbank benutzen** / **POI-Shop/Service** (Phase 9) |
| `LMB` | **Feuern** (Waffe) bzw. gehaltenes Objekt **werfen** (Greifer) |
| `RMB` | gehaltenes Objekt **drehen** / Manipulator-**Launch** |
| `R` | **Nachladen** |
| `Q` | **In Deckung gehen** / Deckung wechseln / lösen (Phase 14) |
| `RMB` halten | **Zielen** — Peek aus der Deckung, Ziel-Assist (Phase 14) |
| `X` | **Ziel wechseln** (Phase 14) |
| `H` halten | **Granate zielen** (Bogen-Vorschau), Loslassen = Wurf (Phase 14) |
| `F` in der Luft | **Fallschirm öffnen** / unter Kappe **kappen** (Phase 15) |
| `Shift` unter Kappe | **Präzisionslandung** (Flare) (Phase 15) |
| `L` im Flugzeug | **Fahrwerk** ein-/ausfahren (Phase 15) |
| `Mausrad` | Halte-Distanz (Greifer / Manipulator) |
| `V` | **Kamera** Ego ↔ Dritte Person |
| `E` (am Fahrzeug) | **Einsteigen** / Aussteigen |
| `WASD` (im Fahrzeug) | Fahren / Lenken |
| `Space` (im Fahrzeug) | **Handbremse (Drift)** / Motorrad-Bremse |
| `W` (Motorrad, Vollgas) | **Wheelie** bei Tempo (Phase 16) |
| `E` (am Bus-Halt) | **Bus einsteigen** (€ 2) / am Halt aussteigen (Phase 16) |
| `P` → Taxi-Zentrale | **Taxi rufen**, `E` = Skip-Trip ans Ziel (Phase 16) |
| `E` / `F` (am Event) | Zufalls-Event lösen: helfen (`E`) / behalten (`F`, Überfall) (Phase 16/17) |
| `Shift` / `Strg` (im Heli) | **Kollektiv** — Auftrieb rauf/runter, ~53 % = Schwebeflug (Phase 17) |
| `WASD` (im Heli) | **Zyklisch** — Neigen für Horizontalflug (Phase 17) |
| `Q` / `X` (im Heli) | **Heckrotor** — Gieren (Phase 17) |
| `E` (am Flugschul-Schild) | **Rundflug** (Ringe) / **Präzisionssprung** starten (Phase 17) |
| Einfahrt ins Startfeld (Auto/Bike) | **AVUS-Rennen** startet (Countdown → 8 Tore, 2 Runden, 2 KI-Gegner) (Phase 18/19) |
| `P` → Kiez-Garage | Fahrzeug **einlagern / herausholen** (6 Slots, Auto/Bike/Heli/Flugzeug) (Phase 18/19) |
| `P` → Rettungsleitstelle | **Paramedic**: Patient abholen → Charité (Phase 18) |
| `P` → Feuerwehr-Leitstelle | **Firefighter**: roter Wagen, Brände löschen (Phase 19) |
| `LMB` halten (im Feuerwehrwagen) | **Wasserkanone** — nächstes Feuer in 20 m löschen (Phase 19) |
| `L` (im Feuerwehrwagen) | **Drehleiter** Stufe 0–3 durchschalten (+2,5 m Höhe / +4 m Reichweite je Stufe) (Phase 27) |
| `B` (im Wagen mit Hydraulik) | **Lowrider-Hop** (tippen) / **Tilt** (halten + WASD neigen) (Phase 28) |
| `LMB` halten (im Abschleppwagen) | **Seilwinde** — Pannenwagen aus ≤15 m heranziehen, bis Haken greift (Phase 28) |
| `E` (an der Verwahrstelle) | Eingezogenen Wagen **auslösen (€250)** — oder ins Auto steigen = **klauen (2★)** (Phase 28) |
| `Y` (zu Fuß, Fäuste, 1–2★) | **Ergeben** — sofortige Verhaftung ohne Eskalation, Officer ≤4 m, Profil ≤ Violent, kein Cop-Treffer (Phase 29) |
| `E` (an der Asservatenkammer) | Konfiszierte Waffe **auslösen (€150)** — Schalter an der nächsten Wache, nur bei beschlagnahmter Waffe (Phase 29) |
| `E` (im Safehouse) | **Bett** (schlafen/speichern) / **Kleiderschrank** (Look) / **TV** (1 h) / **Waffenschrank** (Phase 26/27) |
| `F3` | Perf-HUD (FPS / Draw Calls / VRAM / RAM / Gore) |
| `M` | **Auftragsmenü** (Phase 8, Minimap unten links) |
| `P` | **KiezFon** (Phase 11: Kontakte anrufen, Aufträge annehmen) |
| `N` | **Vollkarte** (Phase 11, auch als Pause-Tab „Karte") |
| `E` (in Cutscene) | **Dialog weiterschalten** (Phase 11) |
| `E` (an der Werkstatt) | **Kiez-Customs**: Motor/Lack/Panzerung (P11), Reifen/Drift (P24/25), Neon/Felgen (P26), Xenon/Kennzeichen (P27), Hydraulik (P28) |
| `Tab` (halten) | **Waffenrad** (Phase 10, Maus wählen, Loslassen rüsten) |
| `G` | **Gang**: Zivilist rekrutieren / Mitglied entlassen (Phase 10, max 3) |
| `E` (am Zug) | **Einsteigen / Aussteigen** öffentliche Bahn (Phase 10) |
| `F5` / `F9` | **Spielstand speichern / laden** (Phase 7) |
| `Esc` | **Pause mit Tabs** (Karte/Statistik/Einstellungen, speichert automatisch) / schließt Auftrags-, POI-, Tuning-Menü und Karte |

**Werkbank-Modus** (`E` am Tisch): Maus = 360°-Inspektion, Rad = Zoom,
`1`–`7` = Slot, `Q`/`E` = Modul wählen, `F` = einbauen/craften, `T`/`G` = Tuning,
`Tab` = Zerlegung, `M` = Gravitations-Manipulator bauen, `Esc` = verlassen & ausrüsten.

---

## Ordnerstruktur

```
project.godot                  # Low-Spec-Konfiguration (Renderer, Jolt, Input, Layer)
icon.svg
scenes/
  player/player.tscn           # CharacterBody3D + Kamera-Rig + Grabber + Viewmodel
  world/safehouse.tscn         # Hinterhof-Werkstatt + Player (Ort in der Open World)
scripts/
  core/game.gd                 # Autoload: Maus, Pause, HUD, Perf-HUD, Kamera-Shake, Save/Load
  core/mission_system.gd       # Autoload Missions: feste Aufträge, Objektive, Menü, Marker, Persistenz
  core/mat_lib.gd              # Autoload: prozedurale Materialien/Texturen (256²) + Blut-Splat
  ui/berlin_minimap.gd         # Prozedurale 2D-Minimap des festen Berlin (Control.draw, 4 Hz)
  core/proc_anim.gd            # Feder-Dämpfer, Two-Bone-IK, Look-At (Phase 2)
  destruction/fracture_lib.gd  # Box -> konvexe Scherben (Mesh-Cache, Schnitt-Budget)
  destruction/destructible.gd  # Zerstörbare Struktur: Lazy-Fracture-Zellen, Stützung, Einsturz
  destruction/destruction_system.gd  # Autoload Destruction: Trümmer-Ringpool, Rebuild-Queue, Persistenz
  world/berlin_detail.gd       # 52 Ortsteile, 22 benannte Straßen, Dach-/Möbel-Taxonomie
  world/berlin_facade.gd       # Dächer (Sattel/Mansard/Shed/Attika), Gesimse, Balkone, Schaufenster
  world/berlin_props.gd        # 12 Straßenmöbel-Typen (Litfaßsäule, BVG-Halt, BSR-Tonne, Bauzaun …)
  world/water_lib.gd           # Gewässer/Wellen/Strömung/Regeln + Ponton-Auftrieb (eine Wahrheit für Grafik & Physik)
  world/water.gdshader         # Wasserfläche: Vertex-Wellen + Kräusel-Normale, kein Screen-Read
  world/boat_service.gd        # Reederei: Boot mieten, Charterbescheinigung, Lieferung
  world/ferry_traffic.gd       # Ausflugsschiffe auf der Spree (Vorfahrt, Anleger)
  vehicle/sandbox_boat.gd      # Motorboot: 4 Pontons, Ruder, Bußgelder, Ein-/Ausstieg
  player/cover_system.gd       # Deckung: andocken/gleiten/peek/blindfire/übersteigen/Cover-to-Cover, zerstörbar
  player/aim_assist.gd         # Ziel-Assist: Kegel + getrennter Sichtstrahl, Zielwechsel, 3 Stärken
  player/grenade_lib.gd        # EINE Flugformel für Bogen-Vorschau und echten Wurf (Parität getestet)
  player/grenade.gd            # Wurfgeschoss: Zünder, Abpraller, Explosion über Gore/Destruction
  player/grenade_system.gd     # Halten = Vorschau, Loslassen = Wurf, Abbruch, Pool-Deckel, Kauf/Persistenz
  vehicle/flight_lib.gd        # EINE Flugrechnung: Auftrieb/Stall/Widerstand hinter CG (Physik + HUD)
  vehicle/sandbox_plane.gd     # Kleinflugzeug: Startlauf, Nicken/Rollen/Gieren, Fahrwerk, Absprung, Crash
  vehicle/heli_lib.gd          # EINE Heli-Rechnung: Auftrieb/Schweben=Kollektiv/Widerstand/Landung (Physik + HUD)
  vehicle/sandbox_heli.gd      # Hubschrauber: Kollektiv/Zyklisch/Heckrotor, Selbst-Nivellierung, Rotor-Meshes, Absprung
  player/parachute_lib.gd      # EINE Schirm-Rechnung: Öffnungsgrad, Sinkrate, Flare, Landeprognose
  player/parachute.gd          # Freifall → Öffnen → Sinkflug → Landung, Einweg, Kappen, Fallschaden
  world/airfield.gd            # Flugplatz Tempelhof: Startbahn + Helipad (je 1 Mesh) + Flugzeug-/Heli-Streaming
  world/property_lib.gd        # Immobilien-Katalog, Wochenrate, Break-even, Verwahrlosung
  world/property_system.gd     # Kauf/Verkauf, Wochenmiete, Instandhaltung, Safehouse, Persistenz
  vehicle/bike_lib.gd          # EINE Motorrad-Rechnung: Kurvenneigung θ=atan(v²/(g·r)), Wheelie-Gate
  vehicle/sandbox_bike.gd      # Motorrad: 2 Räder, Lean + Selbstaufrichtung, Wheelie, Fahrer, Ein-/Ausstieg
  world/bus_lib.gd             # EINE Bus-Rechnung: feste BVG-Linien, Haltestellen, Fahrpreis, Tür-Interlock
  world/transit_bus.gd         # Befahrbare BVG-Busse: Autopilot entlang der Spur, Halte, board/alight
  world/taxi_service.gd        # Taxi rufen (KiezFon), Anfahrt, Skip-Trip, Distanz-Fahrpreis, Pleite-Sperre
  world/random_event_lib.gd    # EINE Event-Rechnung: Katalog (Überfall/Tramper/Panne/Bike-Diebstahl/Geldtransporter), Belohnung, Trigger
  world/random_event_system.gd # Zufalls-Events: spawn/auslösen/auflösen, Blip, Einweg + Persistenz
  world/flight_school_lib.gd   # EINE Flugschul-Rechnung: Ring-Kurs, Sprung-Bewertung (Distanz → Gold/Silber/Bronze)
  world/flight_school.gd       # Rundflug (Ringe durchfliegen) + Präzisionssprung, Schild, Persistenz
  world/flight_school_sign.gd  # E-interagierbares Flugschul-Schild am Helipad (prozedural, kein Asset)
  world/race_lib.gd            # EINE Renn-Rechnung: AVUS-Kurs, Medaillen, Start-Sprung, Runden/KI-Polyline (P19)
  world/race_system.gd         # Street-Race: Einfahrt-Start, Countdown, Tore, 2 Runden + 2 KI-Gegner + Platzierung (P19)
  world/race_sign.gd           # AVUS-Schild am Start (Visual + Hinweis, prozedural)
  world/garage_lib.gd          # EINE Garage-Rechnung: Slot-Limit, Snapshot (Auto/Bike/Heli/Flugzeug, P19)
  world/garage_system.gd       # Kiez-Garage/Hangar: einlagern/herausholen (auch Gruppe plane), Menü, Roster-Persistenz
  world/medic_lib.gd           # EINE Rettungsdienst-Rechnung: 50×Level², Zeitlimit, Zeitbonus, Patienten-Spawn
  world/medic_service.gd       # Paramedic: RTW + Patient abholen → Charité, Stufen, Timer, Fehlschlag, Persistenz
  world/fire_lib.gd            # EINE Feuerwehr-Rechnung: 50×(L+1)², Feuer-Anzahl/Zeitlimit, Wasser-Reichweite, Straßen-Spawn
  world/sandbox_fire.gd        # Prozedurale emissive Flammen-Kegel (Sinus-Flackern, take_water), keine Partikel/Lichter
  world/fire_service.gd        # Firefighter: roter Wagen + Wasserkanone (LMB), Stufen, Zeitbonus, Timeout-Fail, Persistenz
  world/scale_lib.gd           # EINE Maßstabs-Wahrheit: 1:4 horizontal / 1:2.6 vertikal, Real-Referenzen, Landmarken-Audit
  world/terrain_lib.gd         # EINE Terrain-Wahrheit: flacher Kern, maßstäbliche Hügel (Teufelsberg/Müggelberg), Kantenglättung
  world/vegetation_lib.gd      # Prozedurale Vegetation (Kiefer/Laubbaum/Busch/Gras) als MultiMesh-Meshes, Arten je Zone
  world/park_lib.gd            # EINE Park-Wahrheit: 12 größte Parks + Görli + Mauerpark/Viktoriapark (15), PKS-Index, Kuppel-Mathe
  world/park_system.gd         # Parks beleben, Dealer/Polizei je Index, Überfall-Events; Specials: Flohmarkt/Karaoke/Wasserfall/Denkmal
  world/park_sign.gd           # Interagierbares Park-Schild (Name + Kriminalitätsstufe, prozedural)
  world/season_lib.gd          # EINE Jahreszeiten-Wahrheit: 32-Tage-Jahr, Laub-/Gras-Färbung, Saison-Regeln (Wasserfall/Karaoke/Flohmarkt)
  world/vigilante_lib.gd       # EINE Vigilante-Rechnung: 50×n², 12 Stufen, Zeit/Tempo, Flucht-Ziel
  world/vigilante_service.gd   # Polizei-Nebenjob: Polizeiwagen + fliehendes Verbrecher-Auto, Fang-Radius, Aussteigen=Fail
  world/taxi_lib.gd            # EINE Taxi-Schicht-Rechnung: Tarif, Trinkgeld-Serie (max 10), Sterne aus Zeit+Schaden
  world/taxi_job.gd            # Taxi-Fahrer-Nebenjob: Fahrgast abholen→liefern, Bewertung, Serie, Persistenz
  world/gang_system.gd         # Gang (max 3) + Crew-Sitze: Mitglieder fahren im Wagen mit, steigen mit aus
  gore/gore.gd                 # Autoload: Decal-Ring, Chunk-/Ragdoll-/Panel-/Partikel-Pools, Explosion
  gore/wound.gdshader          # 12 Treffer-Sphären (vec4-Array), keine Render-Targets
  gore/blood.gdshader          # MultiMesh-Decal-Shader (1 Draw Call für 150 Flecken)
  npc/humanoid_rig.gd          # 10-Bone-Rig, Vertex-Color-Meshes, Lauf-Anim, Wunden, Dismember
  npc/ragdoll.gd               # 10-Bone Active Ragdoll (Generic6DOF), Pool/LOD
  npc/npc_dummy.gd             # Phase-2-Test-NPC (Wander-Dummy, Damage-Schnittstelle)
  npc/npc_ai.gd                # Gepoolte KI-FSM (Alltag/Panik/Flucht/Angriff), Polizei
  npc/npc_pool.gd              # NPC-Budget/Free-List (max 8 Civ + 5 Polizei), Spawn/Despawn
  vehicle/sandbox_vehicle.gd   # Raycast-Wheel-Fahrzeug (Drift, Federung, Crash-Panel, Einstieg, KI-Modi)
  player/player_controller.gd  # Hybrid-Controller, Mantling, Tritt, Headbob/Sway, Shake, HP/Respawn
  player/physics_grabber.gd    # HL2-Greifer (Feder-Regler, Wurf, Rotation, Haltepunkt)
  player/weapon_system.gd      # FP/TP-Waffe, Hitscan, Rückstoß, Nachladen, Manipulator
  player/viewmodel.gd          # Prozedurale Ego-Arme + Tritt-Stiefel
  player/body_mesh.gd          # Third-Person-Körper via HumanoidRig + Aim-/Arm-IK
  weapons/weapon_resource.gd   # Waffen-Datenmodell + Stat-Berechnung + Tuning
  weapons/attachment_module.gd # Modul-Resource (Slot, Modifikatoren, Rezept)
  weapons/module_library.gd    # Geteilter Modul-/Rezept-Katalog (Cross-Crafting)
  weapons/weapon_mesh_assembler.gd  # Prozeduraler Zusammenbau (FP=TP), Zerlegung
  world/safehouse_builder.gd   # Merge-Geometrie (1 Draw Call/Material), Lighting, NPCs
  world/prop_factory.gd        # Geteilte/gepoolte Physik-Props (Fass, Kiste, Stuhl …)
  world/gas_bottle.gd          # Zerstörbare Gasflasche (Explosion, Pool-Reuse)
  world/workbench.gd           # 3D-Werkbank (Inspektion, Slots, Crafting, Tuning)
  world/world_chunk.gd         # Binär serialisierbare Chunk-Daten (PackedByteArray)
  world/chunk_generator.gd     # Prozedurale Zonen/Karte + Binär-Platten-Cache
  world/world_streamer.gd      # 4-Stufen-LOD-Streaming, MultiMesh, On-Demand-Innenräume
  world/traffic_manager.gd     # Verkehr + Polizei-Eskalation (Pool, Verfolgung, Straßensperren)
  world/berlin_map.gd          # FEST authorte Berlin-Karte (Bezirke, Spree, Landmarken-Positionen)
  world/berlin_landmarks.gd    # Prozedurale Code-Modelle der 9 Wahrzeichen + LOD-Silhouetten
  world/berlin_poi.gd          # FESTER Katalog: 18 überspitzte Berliner Orte (9 Typen, Phase 9+11)
  world/poi_builder.gd         # Prozedurale POI-Hüllen + Innenräume + Zug/Flugzeug (Material-Merge)
  world/poi_manager.gd         # POI-Streaming (Hülle/Silhouette/Innenraum) + Leben + Zug-Animation
  world/poi_service.gd         # GTA5-Services: Shop/Kassen-Raub/Bestechung/Heilung/Schnellreise
  world/poi_service_point.gd   # E-interagierbarer Tresen/Automat (Layer 32, wie Werkbank)
  world/day_night.gd           # Tag/Nacht-Zyklus + prozeduraler Himmel + Nacht-Fenster (Phase 10)
  world/transit_system.gd      # Benutzbare Bahnen: U8/S-Bahn-Linien, Einsteigen/Fahrt/Aussteigen
  world/transit_door.gd        # E-interagierbarer Zug-Einstieg (nur am Halt aktiv)
  world/gang_system.gd         # Gang-Rekrutierung (max 3), Formation, gemeinsames Ziel
  ui/weapon_wheel.gd           # GTA5-Waffenrad (Tab halten, radial, Mauswahl) + Fäuste
  ui/berlin_full_map.gd        # GTA5-Vollkarte (Control.draw, Bezirke/POIs/Legende/Hover, Phase 11)
  ui/map_overlay.gd            # Schnellkarten-Overlay (N), wiederverwendet die Vollkarte
  ui/kiez_phone.gd             # KiezFon: Kontakte/Aufträge-Tabs + Spielzeit-Uhr (Phase 11)
  ui/vehicle_tuning.gd         # Kiez-Customs: Motor/Panzerung/Lack + Wagenlieferung (Phase 11)
  core/story_system.gd         # Autoload Story: Kiez-Bosse, Auftragsketten, Cutscene-Kamera
  world/world.gd               # Open-World-Wurzel (Safehouse + Streamer + Verkehr + POIs + Transit + Gang)
docs/GITHUB_RESEARCH.md        # Phase-9/10/11-Recherche: freie MIT/ODbL-Quellen + adaptierte Muster
docs/GTA5_AUDIT.md             # Systematischer GTA5-Soll/Ist-Abgleich (Berlin-Umsetzung)
scenes/world/world.tscn        # Hauptszene: gestreamte Open World
tests/smoke_test.gd/.tscn      # Headless-Validierung Phase 1
tests/phase2_test.gd/.tscn     # Headless-Validierung Phase 2
tests/phase3_test.gd/.tscn     # Headless-Validierung Phase 3
tests/phase4_test.gd/.tscn     # Headless-Validierung Phase 4
tests/phase5_test.gd/.tscn     # Headless-Validierung Phase 5
tests/phase6_test.gd/.tscn     # Headless-Validierung Phase 6
tests/phase7_test.gd/.tscn     # Headless-Validierung Phase 7
tests/phase8_test.gd/.tscn     # Headless-Validierung Phase 8
tests/phase9_test.gd/.tscn     # Headless-Validierung Phase 9
tests/phase10_test.gd/.tscn    # Headless-Validierung Phase 10
tests/phase11_test.gd/.tscn    # Headless-Validierung Phase 11
```

---

## Performance-Architektur (Phase 1)

| Budget | Umsetzung |
|---|---|
| **Renderer** | `gl_compatibility` (OpenGL 3.3 / ANGLE), kein Forward+, kein SSR/SDFGI/Volumetric |
| **Auflösung** | 1280×720 Viewport-Stretch (konstante GPU-Last), VSync, 60-FPS-Deckel |
| **Schatten** | 1 direktionales Licht, 2048²-Atlas, 16-bit, 2 Cascades, max. 70 m |
| **Draw Calls** | Statische Geometrie pro Material gemergt (~10 für die ganze Hütte); Props teilen sich Meshes |
| **Physik** | Jolt, 60 Hz, `allow_sleep`, kleine Buffer, Convex-Primitive statt Trimesh |
| **RAM/VRAM** | Prozedurale 256²-Texturen + kleine CC0-Maps (Phase 32: 14 Maps ~391 KB Repo, Albedo 256/Normal 128, geteilt, Runtime-Load) |
| **Animation** | 100 % prozedural (Sinus/Lerp), keine Animations-Dateien |
| **GC** | Query-Objekte gecacht, HUD 4 Hz, keine Allokationen im 60-FPS-Hot-Path |

### Kollisions-Layer

| Layer | Name | Zweck |
|---|---|---|
| 1 | world | Statische Geometrie |
| 2 | player | Spieler-Body |
| 3 | props | Greifbare Physik-Objekte |
| 4 | npc | NPCs + Ragdoll-Bones + Gliedmaßen-Chunks (Phase 2) |
| 5 | vehicle | Raycast-Wheel-Fahrzeuge (Phase 5) |
| 6 | interactable | Werkbank (Phase 3), Türen (Phase 4), Fahrzeug-Einstieg (Phase 5), POI-Tresen (Phase 9) |

---

## Performance-Architektur (Phase 2)

| System | Budget | Umsetzung |
|---|---|---|
| **Wund-Shader** | keine Render-Targets | 12× `vec4`-Uniform-Array (192 B/NPC), 1 Shader-Programm, lazy Material pro verwundetem NPC, Reset bei Respawn |
| **Blut-Decals** | max. 150, **1 Draw Call** | 1 `MultiMeshInstance3D`, Ring-Buffer überschreibt den ältesten Fleck, pro-Instanz-Farbe |
| **Dismemberment** | max. 20 Chunks | RigidBody3D-Pool, Ring-Reuse (kein `queue_free`), Fleisch-/Knochen-Caps, geteilte Limb-Meshes |
| **Ragdolls** | max. 25 aktiv | 10 Bones + 9 Generic6DOF, Box-Collider, `mask=1` (keine Self-Collision), Jolt-Sleeping |
| **Ragdoll-LOD** | 25 m / 70 m | ≤ 25 m Physik; > 25 m Bone-Anim (Pose nahtlos zurückkopiert); > 70 m ausgeblendet |
| **GPU-Partikel** | gepoolt | `GPUParticles3D` via Transform-Feedback (Compatibility!), `one_shot`+`restart()`, `fixed_fps=30`, 6 Blut / 4 Funken / 3 Rauch |
| **Animation/IK** | O(1) pro Gelenk | Feder-Dämpfer (2 Mul/Achse), analytische Two-Bone-IK (Kosinussatz), 1 Slerp für Look-At |
| **Corpse-Verwaltung** | 4 Hz LOD-Tick | Distanz quadratisch, TTL-Respawn reused die Node (Pooling, keine GC-Spikes) |
| **Explosion** | 1 Sphere-Query | radialer Impuls + Schaden gecacht, kein Dauer-Polling |

---

## Performance-Architektur (Phase 3)

| System | Budget | Umsetzung |
|---|---|---|
| **Waffen-Daten** | reine Resources | `WeaponResource`/`AttachmentModule` ohne Nodes; Stats O(#Module ≤ 7) nur bei Bedarf |
| **Modul-Katalog** | geteilt | eine Definition im RAM (`static var`), beliebig viele Waffen referenzieren sie |
| **Mesh-Assembler** | ~7–9 Draw Calls/Waffe | Box/Cylinder-Meshes gecacht, FP=TP identisch, Materialien aus MatLib geteilt |
| **Zerlegung** | kein Rebuild | `set_explode` versetzt nur Teil-Positionen (Meta `base_pos`/`explode_dir`) |
| **Feuer** | 1 Raycast/Schuss | Hitscan statt Projektil-Body, Streuungs-Kegel, Cooldown aus Feuerrate |
| **Rückstoß** | 1 Feder-Skalar | `ProcAnim.Spring`, kein AnimationPlayer; Kamera-Shake über `Game.trauma` |
| **Werkbank** | eigene Kamera | `make_current` statt Szenen-Reload, HUD 4 Hz, Spieler eingefroren (`workbench_active`) |
| **Manipulator** | max 1 Body | Feder-Regler ohne Massenlimit, Launch koppelt an `Gore.explode` |

---

## Performance-Architektur (Phase 4)

| System | Budget | Umsetzung |
|---|---|---|
| **Streaming** | 4 Hz, Radius 9 Chunks | Distanz-LOD (80/250/600 m), Update gedrosselt, kein Per-Frame-Scan |
| **LOD1/LOD2** | **1 Draw Call/Chunk** | alle Gebäude in EIN `ArrayMesh` gemergt (SurfaceTool, CW-Winding) |
| **Bäume** | 1 Draw Call/Chunk | `MultiMeshInstance3D` (Kiefern), LOD1 halbierte Anzahl |
| **Boden** | 1 globaler Draw Call | eine 2048²-Plane statt Boden-Quad pro Fern-Chunk |
| **Chunk-Daten** | Binär-Cache | `StreamPeerBuffer` → `user://chunks/*.bin`, deterministisch reproduzierbar |
| **Innenräume** | Pool max 6 | Tür-Nähe < 7 m spawnen, > 11 m freigeben; schattenlose Omni-Lampe |
| **Kollision** | Convex-Boxen | LOD0 Wand-Boxen (begehbar), LOD1 1 Box/Gebäude, LOD2 keine |
| **Fog-Horizont** | verdeckt 600 m | `fog_density=0.0035`, Kamera `far=700`, keine harte Ladekante |

---

## Performance-Architektur (Phase 5)

| System | Budget | Umsetzung |
|---|---|---|
| **NPC-KI** | 1 `match`/Tick | FSM ohne Behavior-Tree/Assets; Wahrnehmung per `danger_event`-Signal statt Dauer-Scan |
| **NPC-Pool** | max 8 Civ + 5 Polizei | Free-List-Reuse (kein `queue_free`), Despawn > 140 m = Node deaktivieren, Verwaltung 1 Hz |
| **Polizei-Schuss** | 1 Raycast/Schuss | Cooldown 0,8 s, kein Projektil-Body; Aggro nur bei Wanted-Level (1 Vergleich) |
| **Wanted-HUD** | nur bei Level-Wechsel | `wanted_changed`-Signal, keine Per-Frame-String-Allokation; Heat-Decay 3/s |
| **Fahrzeug** | ~5 Draw Calls | 1 gemergtes Chassis-Mesh + 4 geteilte Rad-Meshes; Raycast-Federung, kein Reifen-Collider |
| **Drift** | kein Extra-Body | Handbremse senkt Rear-`wheel_friction_slip`, kein separater Physik-Body |
| **Crash-Panel** | max 12, Ring-Reuse | Karosserie-Teile aus Gore-Pool, 1 Impuls-Check pro Kontakt (Cooldown 0,6 s), kein Dauer-Scan |
| **Spieler-HP** | 1 Float + Timer | `apply_damage`/2-s-Respawn zum Spawn-Punkt, keine Allokation |

---

## Performance-Architektur (Phase 6)

| System | Budget | Umsetzung |
|---|---|---|
| **Verkehr** | max 6 Autos | Free-List-Reuse (kein `queue_free`), Spawn nur auf ROAD-Zonen, Despawn > 170 m, Verwaltung 1 Hz |
| **Verkehrs-KI** | 1 Seek + 1 Raycast/Tick | Spurfolge ohne Pfadfinder, Hindernis-Bremse via gecachtem Ray, keine Allokation |
| **Polizei-Wagen** | max 2 | Ziel = Wanted-Level − 2 (ab 3), Seek-Verfolgung, Ramm-Schaden bei Kontakt, Despawn bei Level-Abbau |
| **Straßensperre** | 1 pro Eskalation | 3 StaticBody-Barrieren (Layer 1) ab Level 4, einmalig; bei Level < 4 frei, bei Entfernung neu gesetzt |
| **Fahrzeug-Pool** | ~5 Draw Calls/Wagen | gemergtes Chassis + geteilte Rad-Meshes, Polizei-Lichtdach teilt Material, Freeze im Despawn |
| **KI-Forward** | korrekt +Z | Godot-VehicleBody schiebt bei positivem Antrieb entlang +Z; Seek-Servo & Spawn-Rotation darauf abgestimmt |

---

## Performance-Architektur (Phase 7)

| System | Budget | Umsetzung |
|---|---|---|
| **Feste Karte** | O(#Bezirke ~20)/Chunk | reine Daten-Query (BerlinMap), kein Noise pro Chunk; deterministisch, 4 Hz |
| **Landmarken** | 1–2 Draw Calls/Wahrzeichen | gemergte Code-Meshes + 1 Box-Collider (Convex); Materialien aus MatLib geteilt |
| **Fern-Skyline** | 1 Draw Call/Landmarke | LOD1/2-Silhouette (gemergtes Mesh, keine Kollision), Wahrzeichen bleiben sichtbar |
| **Chunk-Cache** | einmalig generieren | Binär-Cache `user://chunks/*.bin`, MAP_VERSION im Seed invalidiert alte Stände |
| **Persistenz** | 1 Write/30 s | `StreamPeerBuffer.put_var` (Position/HP/Inventar/Wanted), Autosave + Pause + Close + F5 |
| **Bezirks-HUD** | 2 Hz | Label-Update gedrosselt, keine Per-Frame-String-Allokation |

---

## Performance-Architektur (Phase 8)

| System | Budget | Umsetzung |
|---|---|---|
| **Objektive** | 4 Hz | MissionSystem prüft Aufträge gedrosselt, kein Per-Frame-Scan; Menü nur bei Wechsel |
| **Auftrags-Entities** | 1 NPC + 3 Flaschen | gepoolt (respawn/reset statt queue_free), Physik erst < 70 m (LOD0); Lieferungen nutzen Welt-Fahrzeuge |
| **Marker** | 1 Draw Call | 1 Beam-Mesh, kein Licht/Partikel-Dauerlauf, nur am aktiven Ziel sichtbar |
| **Minimap** | 4 Hz Redraw | reines Control.draw (~20 Rects + 2 Polylinien + 9 Punkte), keine Textur/VRAM |
| **Menü-Block** | 0 CPU im Spieler | mission_menu_active friert Spieler/Waffe/Greifer/Fahrzeug ein (wie Werkbank) |
| **Persistenz** | im Save enthalten | active/completed in Game.save_game, keine Extra-Datei, Load beim Start |

---

## Performance-Architektur (Phase 9)

| System | Budget | Umsetzung |
|---|---|---|
| **POI-Streaming** | 4 Hz, 16 Orte | Distanz-LOD: ≤260 m Hülle, ≤600 m Silhouette (1 Draw Call), ≤34 m Innenraum; Hysterese gegen Flattern |
| **Innenraum-Meshes** | ~6–9 Draw Calls | Statische Möbel pro Material in ein ArrayMesh gemergt (SurfaceTool-Buckets, Muster building-generator MIT) |
| **Leben** | max 6 NPCs, 1 Ort | Eigener Pool (Keeper/Kunden/Polizei/Reisende), fern = PROCESS_MODE_DISABLED statt free; nur nächster Ort lebendig |
| **Zug/Flugzeug** | Transform-Anim | Zug einfahren/halten/ausfahren = reine Positions-Lerp (kein Physik-Body); Flugzeug/Runway statisch gemergt |
| **POI-Menü** | nur bei Öffnung/Kauf | rebuild bei Interaktion, _process synct nur Sichtbarkeit/Maus; travel_menu_active friert Spieler ein |
| **Ökonomie** | Signal-HUD | Game.money nur per money_changed aktualisiert (kein Per-Frame-String), im Save persistiert |
| **Chunk-Räumung** | einmalig | BerlinPOI.blocks() im Generator hält POI-Flächen frei; MAP_VERSION 8 invalidiert alte Caches |

---

## Performance-Architektur (Phase 10)

| System | Budget | Umsetzung |
|---|---|---|
| **Grafik-Upgrade** | +~3 MB VRAM | 256²-Texturen (Fassade Albedo/Normal/Emission + 4 Normal-Maps), keine Asset-Imports; Weltmaß-UVs auf bestehender Merge-Geometrie (0 extra Draw Calls für Fassaden); **Phase 32: echte CC0-Albedo/Normal-Maps auf allen Oberflächen, 0 neue Draw Calls** |
| **MSAA/Aniso** | 2× MSAA, 4× Aniso | iGPU-verträglich bei <500 Draw Calls; lineare Mipmaps gegen Flimmern |
| **Tag/Nacht** | 1 Transform/Frame | Sonnen-Rotation pro Frame, Farb-Lerp nur 2 Hz; ProceduralSky = 1 Draw Call; Nacht-Emission über geteiltes Material (1 Update für alle Häuser) |
| **Straßendetails** | +3 Meshes/Straßen-Chunk | Dashes + Laternen-Mast + Glow-Kopf gemergt; emissive Köpfe statt echter Lichter |
| **Bahnen** | 2 Züge, 4 Draw Calls | Transform-Animation ohne Physik-Body; Sichtbarkeit >650 m aus; Spieler-Position gekoppelt (keine Charakter-Physik während Fahrt) |
| **Gang** | max 3 NPCs | Eigener Besitz (aus Pool übernommen), Ziel-Scan 2 Hz; ferne Mitglieder teleporten statt quer zu laufen |
| **Waffenrad** | nur bei Tab | `_draw` nur bei Auswahlwechsel; blockiert Spieler wie Menü; keine Per-Frame-Allokation |
| **HUD** | Signal/4 Hz | Geld/Wanted per Signal, Waffen-HUD 4 Hz, Gebiets-Popup nur bei Wechsel; Minimap-Redraw 4 Hz |

---

## Performance-Architektur (Phase 11)

| System | Budget | Umsetzung |
|---|---|---|
| **Vollkarte** | 0 VRAM, kein Per-Frame-Draw | reines `Control.draw` (20 Bezirks-Rects + 2 Polylinien + 9 Landmarken + 18 POIs + Legende); Redraw nur bei Öffnung/Hover-Wechsel |
| **Karten-Overlay** | 1 Control-Instanz | Pause-Tab und `N`-Overlay nutzen dieselbe Karte (kein zweiter Karten-Code) |
| **KiezFon** | Rebuild nur bei Tab/Kauf | Uhr 4 Hz, Liste nur bei Öffnung/Tab-Wechsel; `remove_child` vor `queue_free` (keine klickbaren Alt-Buttons) |
| **Cutscene** | 1 Zusatz-Kamera, nur während aktiv | Letterbox = 2 ColorRects (kein Shader/Post-Prozess), Kamera-Lerp pro Frame, **kein Tick außerhalb** aktiver Cutscenes; Kamera wird zurückgegeben statt neu gebaut |
| **Story-Daten** | reine Datenarrays | 3 Bosse × 2 Kapitel als `static var` (kein Node pro Dialog), Fortschritt = 1 Dictionary im Save |
| **Tuning** | 0 Extra-Draw-Calls | Motor = Kraft-Skalar, Panzerung = `mass`, Lack = 1 `StandardMaterial3D` nur bei Kauf (Standard nutzt geteiltes MatLib-Material) |
| **Werkstatt-POI** | 8 Meshes Innenraum | Hebebühne/Werkbank/Reifen/Kabine pro Material gemergt wie alle POIs; Hülle/Silhouette über bestehendes POI-Streaming |
| **Eingabesperre** | 1 Bool-Ausdruck | `Game.input_blocked()` statt 8 verteilter Bedingungen; keine Per-Frame-Allokation |

---

## Performance-Architektur (Phase 12)

| System | Budget | Umsetzung |
|---|---|---|
| **Lazy Fracture** | 0 Kosten bis zum ersten Treffer | Unbeschädigte Struktur = 1 Mesh + 1 Box-Collider. Zellen entstehen erst bei Schaden (`BASE_CELL` 2,5 m, max. 200 Zellen) |
| **Zellen-Schnitt** | achsenparallele Boxen, kein CSG | Subtraktion über Zell-Tod statt Boolean/Voronoi → **keine T-Joints**, keine Splitter-Dreiecke (die Geo-Mod-Krankheit) |
| **Collider** | vertikale Läufe statt 1 Shape/Zelle | Zusammenhängende lebende Zellen einer Spalte = **eine** Box. Gemessen: 12 Zellen → 4 Collider |
| **Rebuild** | **1 Struktur pro Frame** | Dirty-Queue im Autoload; Mesh + Collider werden nie für alle Beschädigten im selben Frame neu gebaut |
| **Trümmer** | Ring-Pool **48**, TTL 22 s | Ältester Slot wird recycelt statt neu alloziert; Schatten aus, Masse = Volumen · 180 (3–220 kg) |
| **Einsturz** | 1 Signal, keine Rest-Collider | Stützprüfung pro Spalte; > 55 % tote Zellen → Totaleinsturz, Collider + Details weg |
| **Fassaden-Details** | 3–4 Meshes pro Haus, geteilte Materialien | Dach/Gesims/Balkone/Schaufenster gemergt; **Anker-Bindung**: stirbt die tragende Zelle, verschwindet das Detail (keine schwebenden Balkone) |
| **Straßenmöbel** | max. 5 pro Chunk, nur LOD0 | 1 Mesh pro Möbelstück, 12 Typen; massive Kleinigkeiten (Bank/Poller/Hydrant) unzerstörbar |
| **Straßenschilder** | 1 `Label3D` + 1 Mast | Engine-Text, **kein Font-Asset**; nur an benannten Hauptstraßen |
| **LOD-Fernwirkung** | unverändert | Nur LOD0 ist zerstörbar; LOD1/2 bleiben gemergte Silhouetten |

**Gemessener Delta** (`perf_probe`, gleiche Szene/Spawn, 280 aktive Chunks):

| Kennzahl | P11-Deko aus | Phase 12 an | Delta |
|---|---|---|---|
| Surfaces (Draw-Call-Obergrenze) | 537 | 563 | **+26** |
| Dreiecke | 22.874 | 24.284 | +1.410 |
| CollisionShapes | 202 | 301 | +99 |
| Statischer RAM | 67,2 MB | 70,0 MB | +2,8 MB |

> Headless hat **kein Render-Device**: `RenderingServer`-Counter (Draw Calls, VRAM)
> sind dort immer 0. Gezählt wird deshalb die **geladene Geometrie** über alle
> LOD-Stufen — die obere Schranke. Frustum-Culling senkt die echten Draw Calls.
> Zusätzlich lief `--script` anfangs **ohne Autoloads** (Game/MatLib fehlen →
> Compile-Fehler); Messwerkzeuge müssen als **Szene** starten.

---

## Performance-Architektur (Phase 15)

| System | Budget | Umsetzung |
|---|---|---|
| **Boden-Kollision** | 1 Box pro Chunk, nur LOD 0/1 | Die offene Welt hatte **gar keine** Boden-Kollision (siehe unten). Oberkante = 0 an Land, Sohle im Gewässer → Schwimmen hat echten Grund |
| **Fern-Boden** | **1 Draw Call**, 8.192 Dreiecke | Ein Mesh mit 32-m-Raster, Wasser-Zellen auf Sohle abgesenkt — keine grüne Wiese unter der Oberfläche |
| **Wasserfläche** | 1 geteiltes `ShaderMaterial` | Vertex-Wellen (16 m / 8 m), LOD0 = 2-m-Raster, LOD1 = 8 m. **Kein** Screen-/Depth-Texture-Read (Backbuffer-Copy auf iGPU verboten) |
| **Wellen-Sync** | 1 Uniform-Set pro Frame | `WaterLib.t` **ist** `sync_time` des Shaders — Auftrieb sitzt auf der Fläche, die man sieht. Eigene Zeit statt `TIME` (Godot-Rollover nach 3600 s) |
| **Ponton-Auftrieb** | 4 Rechenpunkte pro Boot, keine Nodes | Kugelkalotte `PI/3·h²·(3r−h)` × 9810 N/m³, Kraft am Ponton → Rollen/Stampfen gratis. Phasen: Auftrieb → Steuerung → Antrieb |
| **Boote** | 1 Personal-Boot + max. 2 Dampfer | Dampfer nur in Spielernähe (260 m), Route = bestehende `BerlinMap.SPREE`, kein Pathfinding |
| **Treibende Trümmer** | nur aktive Pool-Slots (≤ 48) | Ein Auftrieb-Punkt pro Brocken + Strömung; zerstörte Mauern versinken nicht mehr in der Spree |
| **Schwimmen** | keine Extra-Nodes | Zustände im bestehenden Controller, Luftleiste im bestehenden Minimap-`draw`, Unterwasser-Tönung = **1 ColorRect** (kein Post-Prozess) |
| **Deckung** | **0 Draw Calls, 0 Collider** | Deckung ist ein *Zustand*, kein Objekt. Rays nur im Tasten-Moment (2 Höhen × 4 Richtungen) plus 1 Erhaltungs-Ray alle 0,2 s. Deckung blockiert NPC-Schüsse **physikalisch** — kein Prozentwurf |
| **Ziel-Assist** | ≤ 3 Sicht-Rays alle 0,1 s, nur beim Zielen | Kegelprüfung über die gepoolte NPC-Gruppe (≤ 13). Sichtstrahl getrennt vom Zielkegel, sonst rastet man durch Wände ein |
| **Granaten** | max. 4 live, 1 Vorschau-Mesh | Vorschau = **ein** `ImmediateMesh` (24 Punkte, `PRIMITIVE_LINE_STRIP`), nur beim Halten sichtbar. Schatten aus. Vorschau und Wurf teilen `GrenadeLib` — Parität ist getestet |
| **Flugzeug** | 1 Mesh, 6 primitive Collider, 1 Boden-Ray | Rumpf/Flügel/Leitwerk als Boxen + Fahrwerk als **3 Kugeln** in einem gemergten Mesh. Kugeln statt Boxen: Flächenkontakte würden jedes Nickmoment wegprojizieren (kein Abheben). Primitive statt Trimesh. **Ein** Boden-Ray statt vier Rad-Rays. Nick-Begrenzung unter 4 m Höhe (Heckfreiheit) verhindert Penetrations-Explosion. Trägheitsmomente + Schwerpunkt explizit, damit das Flugverhalten reproduzierbar ist |
| **Flugplatz** | 1 Bahn-Mesh + 1 Collider, Flugzeug nur in Nähe | Bahn + Mittellinie in einem Mesh. Flugzeug streamed ab 320 m und wird **nicht** despawnet, solange jemand drin sitzt oder es fliegt |
| **Fallschirm** | 1 Kappen-Mesh, 1 Ray alle 0,1 s | Kappe nur sichtbar beim Sinkflug, wächst mit dem Öffnungsgrad. Landeprognose (40 Schritte) nur alle 0,25 s und nur unter offener Kappe. Kamera-`far` wird **nur in der Luft** auf 4000 gesetzt, am Boden bleibt 220 (iGPU-Budget) |
| **Immobilien** | 1 Node, 1 Prüfung pro Sekunde | Keine Schild-Nodes — die POI-Kette aus P9 stellt Schild und Interaktion. Auszahlung beim Überschreiten der Wochengrenze, kein Tick pro Objekt |

**Gemessener Delta** gegenüber Phase 12 (gleiche Szene, 277 aktive Chunks):

| Kennzahl | Phase 12 | Phase 13 | Phase 14 | Phase 15 | Phase 16 | Phase 17 | Phase 18 | Phase 19 | Phase 20 | Phase 21 | Phase 22 | Phase 23 | Phase 24 | Phase 25 | Phase 26 | Phase 27 | Phase 28 | Phase 29 | Phase 30 | Phase 31 | Phase 32 | Phase 33 | Phase 34 | Phase 35 | Phase 36 | Phase 37 | Δ P36→P37 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Surfaces (Draw-Call-Obergrenze) | 563 | 565 | 565 | 569 | 577 | 579 | 580 | 580 | 580 | 582 | 582 | 587 | **587** | **587** | **587** | **587** | **587** | **587** | **587** | **705** | **705** | **697** | **700** | **700** | **714** | **714** | ±0 |
| Dreiecke | 24.284 | 33.346 | 33.346 | 33.514 | 34.006 | 34.078 | 34.102 | 34.102 | 34.228 | 34.276 | 34.276 | 34.924 | **34.924** | **34.924** | **34.924** | **34.924** | **34.924** | **34.924** | **34.924** | **43.564** | **43.564** | **83.408** | **218.288** | **223.000** | **231.004** | **231.004** | ±0 |
| CollisionShapes | 301 | 347 | 347 | 344 | 347 | 349 | 350 | 350 | 350 | 352 | 352 | 354 | **354** | **354** | **354** | **354** | **354** | **354** | **354** | **366** | **366** | **366** | **366** | **366** | **368** | **368** | ±0 |
| Statischer RAM | 70,0 MB | 71,9 MB | 73,6 MB | 74,9 MB | 75,6 MB | 76,0 MB | 76,5 MB | 76,8 MB | 77,3 MB | 78,0 MB | 78,5 MB | 79,1 MB | **80,0 MB** | **80,4 MB** | **80,9 MB** | **81,3 MB** | **81,5 MB** | **81,7 MB** | **81,8 MB** | **83,3 MB** | **83,1 MB** | **83,9 MB** | **86,9 MB** | **100,0 MB** | **103,4 MB** | **103,5 MB** | +0,1 MB |
| Nodes | — | 1.842 | 1.861 | 1.868 | 1.894 | 1.903 | 1.924 | 1.926 | 1.929 | 1.947 | 1.955 | 1.972 | **1.996** | **2.003** | **2.007** | **2.010** | **2.013** | **2.017** | **2.018** | **2.271** | **2.271** | **2.256** | **2.259** | **2.259** | **2.287** | **2.287** | ±0 |

**Phase 31 hebt das Grafik-Budget bewusst an** (Nutzerwunsch „sämtliche Grafikdetails erhöhen"): +118 Surfaces / +8.640 Dreiecke / +12 Shapes / +253 Nodes gegenüber P30. Quelle: Bordsteine + Spurkanten + Zebrastreifen + Street-Props (Hydrant/Bank/Mülleimer/Fahrradständer/Kübel) pro ROAD-Chunk (Bordstein = 1 neues Concrete-Mesh/Chunk, Props gemergt ins bestehende Laternen-Mesh), zwei Ammu-Nation-Interiors, und **120 Fern-Passanten in genau einem MultiMesh** (Schatten aus, 1 Material, 4 Hz Transform-Update). Das iGPU-Gesetz bleibt unangetastet: **keine** neuen echten Lichter, kein GI/SSR/SDFGI, keine GPU-Partikel, kein Render-Target. Die Straßen-Details sind statische Merge-Geometrie ohne Per-Frame-Kosten; die Crowd ist ein einziger Draw Call.

**Phase 32 wertet die Grafik ohne Geometrie-Kosten auf** (Nutzerwunsch „kleine freie Texturen, fest ins Repo, alle Grafikdetails systematisch verbessern"): 14 **CC0-Maps** (7 Oberflächen × Albedo 256² + Normal 128², ~391 KB Repo) ersetzen die Noise-Texturen auf **allen natürlichen Oberflächen** (Asphalt/Beton/Backstein/Putz/Holz/Metall/Rost/Gras/Dach/Flussbett/Bootsdeck/Rumpf/Waffen + Vegetation). Fassaden behalten Fenster-Albedo + Nacht-Emission und bekommen echtes Backstein-/Beton-Relief. Die Maps werden zur Laufzeit per `FileAccess` geladen und **geteilt** → **0 neue Draw Calls / 0 neue Nodes** (Surfaces/Dreiecke/Shapes/Nodes identisch zu P31, RAM −0,2 MB). iGPU-Gesetz unangetastet (kein SSR/SDFGI/SSAO, keine neuen Lichter/GPU-Partikel). Lizenz: CC0 1.0 (`andrewnakas/skate-base-cc0-pack`), Provenienz in `assets/textures/CREDITS.md`.

**Phase 34 treibt den Realismus bei minimalem Draw-Call-Preis** (Nutzerwunsch „realistischer aussehende Assets, keine Blocky-Menschen, benötigte PNGs fest ins Repo, weitere kleine freie Komponenten, drastische Grafikverbesserung, innerhalb der Größenrichtlinien"): scan-basierte **PBR-Maps** (Albedo+Normal+**Roughness**[+Metallic]) auf den 5 Hauptflächen (+3 Surfaces durch 3 zusätzliche Crowd-Varianten-MultiMeshes, **0 neue Draw Calls durch die PBR-Maps selbst** — sie teilen Materialien) und **4 realistische Scitizia-Menschen** (~1,2k Tris, PNG-Textur) statt Blocky-Boxen. Δ P33→P34: **+3 Surfaces / +134.880 Dreiecke / ±0 Shapes / +3,0 MB RAM / +3 Nodes**. Der Dreiecks-Sprung stammt allein aus den realistischen Passanten (120 × ~1,2k Tris) — bewusst und iGPU-tauglich, da die Crowd in nur **4 Draw Calls** rendert (Frustum-Culling reduziert die tatsächlich gezeichneten Dreiecke deutlich). Assets **2,40 MiB** (PBR 651 KB + Menschen 695 KB), hartes Budget in `phase34_test` (Assets < 4 MiB). iGPU-Gesetz unangetastet. Lizenzen CC0 1.0 (ambientCG + Scitizia), Provenienz in `assets/textures/pbr/CREDITS.md` + `assets/models/CREDITS.md`.

**Phase 35 zielt auf Half-Life-2-Grafik bei iGPU-Budget** (Nutzerwunsch „HL2-Grafik, Hauptcharakter-Skin, Gore prüfen/verbessern, modulare Waffen+Werkbank+Skins, zerstörbare Umgebung, GitHub-Limit"): **512²-PBR + AO** (Holz) + Atmosphäre heben die Oberflächentiefe, der **skulpturale Hero-Skin** macht den Spieler nicht-blockig (Rig/Gore/Outfit bleiben), **Waffen-Koexistenz** (Skin ↔ Assembler) und **Gore+** (Blutpfützen) runden ab. Δ P34→P35: **±0 Surfaces / +4.712 Dreiecke / ±0 Shapes / +13,1 MB RAM / ±0 Nodes** (RAM durch 512²-Texturen + AO). Größenlimit auf **GitHub** umgestellt (Repo < 1 GB, Datei < 100 MB; Spielinhalt ~8,85 MiB, größte Datei 0,48 MB), in `phase35_test` verankert. Gore/Werkbank/Destruction explizit verifiziert (phase2/phase3/phase12 PASS, 21 zerstörbare Strukturen). iGPU-Gesetz unangetastet (HL2-Look via PBR/AO/Fog/Sky-Reflections statt Echtzeit-GI/SSR). Detail-Recherche in `docs/PHASE35_RESEARCH.md`.

**Phase 36 zieht HL2-Physik nach und finalisiert die Grafik** (Nutzerwunsch „Grafik UND sämtliche Physik-Systeme systematisch auf mindestens HL2-Niveau — alles, inkl. Assets/Modelle/Skins/Animationen“): **Source-$surfaceprop → PhysicsMatLib** (14 geteilte PhysicsMaterial-Presets, verdrahtet an Trümmer, Welt-Props, Ragdoll), zentrale Tempolenkbegrenzung für Spieler+KI, **SUV + Sportwagen** (Quaternius Cars, CC0 verifiziert; Kenney k-cars wegen fehlender externer Textur verworfen), **8 statt 4 Scitizia-Crowd-Varianten** (CC0), eigene **Wasser-Normal-Map**, **HL2-Detail-Micro-Normale** auf allen PBR-Flächen und **prozedurale Hit-/Lande-Reaktionen** am Humanoid-Rig (Flinch/Lande-Dip, keine neuen Systeme). Δ P35→P36: **+14 Surfaces / +8.004 Dreiecke / +2 Shapes / +3,4 MB RAM / +28 Nodes** (714 Surfaces, 231.004 Tris, 103,4 MB RAM, 2.287 Nodes @280 Chunks). Assets ~10 MiB im Repo, weit unter GitHub-Budget. Volle Regression **35/35 PASS**. iGPU-Gesetz unangetastet. Detail-Recherche in `docs/PHASE36_RESEARCH.md`.

**Überfahren — Fahrzeug↔Fleisch-Physik (Phase 37):** GTA-Kern geschlossen. (1) **Bugfix:** NPCs kollidierten **physisch nicht** mit Fahrzeugen (NPC-Mask ohne Bit 16) — ein Sedan bei 38 m/s fuhr durch Fußgänger. Jetzt mutuell → Peds werden angeschoben und getroffen. (2) **Kinetischer Impakt:** Ab **5 m/s** Schaden skaliert mit Geschwindigkeit (Spieler 10+v·1,6 = 18–65 HP, NPC 16+v·2,6 = 25–140 HP), `can_dismember` ab 16 m/s; gilt für **alle Fahrmodi** (Polizei-Sonderfall vereinigt). Pro Opfer 1 s Gnadenfrist (Niedermähen möglich), Fahrzeug bremst (×0,72/×0,78). (3) **Katapult-Wurf:** horizontale Wurfgeschwindigkeit + Hebeimpuls am NPC-Rig; Tod-Impuls ×1,6. (4) **Spieler-Taumel:** `_hit_stun` 1,1 s (kein Bewegungs-Input) + vertikaler Kick — GTA-Gefühl. (5) **Parkrempler** (< 5 m/s) bleibt folgenlos. (6) Test in **synthetischer Arena** (y=400, statischer Boden — der Kiez-Plaza lenkte Testwagen aus). Δ P36→P37: **±0 Surfaces / ±0 Tris / ±0 Shapes / +0,1 MB RAM / ±0 Nodes** — reine Physik-Logik ohne Grafikkosten. Volle Regression **35/36 PASS** (P15-Flugzeug-Test flaky vorbestehend, nicht betroffen). iGPU-Gesetz unangetastet. Recherche in `docs/PHASE37_RESEARCH.md`.

**Audio/HL2-Sound (Phase 38):** Das Spiel war bislang **komplett stumm** — jetzt HL2-Kern-Audio. (1) **SoundLib** (`scripts/core/sound_lib.gd`): 15 Clips (6 Fußschritte je Oberfläche + 4 Schüsse + Explosion/Ramm/Aufkommen/Fleisch + **Panik-Schrei** (Phase 40)), mathematisch synthetisiert (22,05 kHz mono 16-bit, deterministische Seeds, ≈ 154 KB PCM analytisch, **0 Assets, 0 Lizenzfragen**, iGPU-neutral). (2) **HL2-Audio-Autoload `Sound`** (`scripts/core/sound.gd`): `_ready` erzeugt alle Clips lokal; gepoolte 3D/2D-Player (max. 10, Auto-Free), `get_play_counts()`-Diagnosehook, `surface_for()`-Resolver (WorldStreamer-`sound_surface`-Meta > PhysikMatLib-Reibungs-Umkehrmap > `"hard"`). (3) **Fußschritte** mit distanzbasierter Cadenz (Spieler 2,1–3,0 m, NPCs 2,3 m, nur grounded), Lande-Sound ∝ Sinkrate. (4) **Schuss-Sound je Waffentyp** (`weapon_system.gd` → `Sound.play_shot(SoundLib.shot_kind_for(display_name))` — Ammu-Nation-Sortiment + Spree-9-Pistole). (5) **Explosions-Sound zentral** in `Gore.explode` — deckt Granaten/Gasflaschen/Destruction ab. (6) **Fahrzeug-Audio** (`_on_body_entered`): Fleisch-Treffer (Spieler+NPC, 1-s-Gnadenfrist respektiert) → `flesh_hit`; Crash-Zweig (≥ CRASH_SPEED, Panel-Cooldown) → `ram`. (7) **Keine Physikänderung**: Oberflächen-Tags sind reine Metadaten (Jolt-Gefühl identisch). Verifikation: **CI-Run 47642059736 (2026-12-06) — P38 PASS, P1–P38 grün** (6 Slices, perf_probe ✓, phase15_probe ✓). In dieser Arbeitsumgebung bleibt das Binary weiterhin nicht erreichbar; die Verifikation läuft ausschließlich über den Workflow (`.github/workflows/headless-tests.yml`, offizielles Godot-4.7.2, SHA-512). Statische Vorab-Verifikation: Parser×3, exakte Synthese-Simulation, API-Review (Details `docs/PHASE38_RESEARCH.md` D). Δ P37→P38: **±0 Surfaces/Tris/Shapes/Nodes**, RAM +0,11 MB, +2 neue Dateien +8 geänderte. iGPU-Gesetz unangetastet. Recherche & ehrliche Verifikationslage in `docs/PHASE38_RESEARCH.md`.

**Panik-Kettenreaktion (Phase 39):** GTA-Mengenpanik systematisch geschlossen. (1) **Fahrzeug → Gefahr-Signal:** Jeder Fleisch-Treffer (Spieler und NPC, grace-limitiert 1 s/Opfer) und jeder Crash ≥ CRASH_SPEED (Panel-Cooldown 0,6 s) emittiert `Game.emit_danger(...)` — zuvor reagierte die Menge nie auf Wagen (Phase 5 verdrahtete danger_event nur für Schüsse/Explosionen). (2) **Propagation:** Panisches/fliehendes NPC-Rudel ruft nahe ALLTAG-NPCs mit (8 m, 1 Pulse/s, ein Hop: Bereits-Panische und Gang ignoriert; Polizei/SEK reagieren über die Wanted-Regel in `_on_danger`). (3) **Decay unverändert** (PANIK 0,8 s → FLUCHT 4,0 s → ALLTAG). **Keine neuen Assets, kein Physik-Eingriff** — reine Signal-/FSM-Logik; CPU: O(k·n) bei 1 Hz (k fliehend, n aktiv), bei ~60 NPCs trivial; RAM ±0; iGPU-Gesetz unangetastet. Test `tests/phase39_test.gd` (Arena y=400, deterministisch): 45-m-Cutoff, Kettenreaktion über 7,5 m trotz >45-m-Quelldistanz, Gang-Immunität, Wanted-Angriff, Fahrzeug-Fleisch-Signal, Decay, Budget/iGPU. Verifikation: **CI-Run 47643982106 (2026-12-06) — P39 PASS, P1–P39 grün**; lokal kein Binary erreichbar (Verifikation ausschließlich via CI-Workflow). Details in `docs/PHASE39_RESEARCH.md`.

**Panik-Schrei (Phase 40):** Die Mengenpanik aus Phase 39 war noch stumm. (1) **SoundLib Clip 15 `scream`** (`scripts/core/sound_lib.gd`): synthetischer Aufschrei — absteigende Kontur 760 → 470 Hz mit 8,5-Hz-Vibrato, drei gewichtete Obertöne, Attack ≈ 60 ms mit exponenziellem Abfall, gemischt mit einer gefilterten Rausch-Atemspur (`_bandpass` 1300 Hz); 0,95 s @ 22050 Hz mono 16-bit, ≈ 41 KB PCM, keine Assets/Lizenzen, CPU-Synthese. (2) **`Sound.play_scream(pos)`** (`scripts/core/sound.gd`): 3D-Wiedergabe mit **globalem 1,5-s-Cooldown** (`SCREAM_COOLDOWN_S`) — ein Einzel-Schrei trägt die Szene, Massenpanik überlädt weder Ohr noch Player-Pool (max. 10); Rückgabe `true/false` macht den Cooldown testbar. (3) **Verdrahtung** (`scripts/npc/npc_ai.gd`): Aufruf direkt am PANIK-Eintritt im 45-m-Zivilisten-Pfad von `_on_danger` — Gang (Early-Return) und Polizei ohne Wanted lösen keinen Schrei aus (Test beweist: Danger auf Gang zählt exakt +1 Schrei von B). (4) **`phase38_test`-Contract** von 14 auf 15 Clips aktualisiert. Test `tests/phase40_test.gd` (Arena y=400, deterministisch, Slice f): Synthese-Kontrakt (IDS/PCM-Summen/Amplitude), Cooldown-Semantik (play → throttle → fake-Expiry → re-arm), PANIK-Integration, Gang/Polizei-Lautstärke-Disziplin, Systeme/iGPU/Budget. **Ehrlich:** Audio-Qualität headless nicht hör-prüfbar — verifiziert sind Kontrakt, Cooldown und Verdrahtung, nicht der wahrgenommene Klang. Verifikation: **CI-Runs 47646681495 + 47646997713 (2026-12-06) — P40 PASS, P1–P40 grün** (Slice-Annotations zeigen `phase40_test :: [P40] PASS`). Details in `docs/PHASE40_RESEARCH.md`.

Phase 14 fügte **keine einzige** Surface hinzu (Deckung/Ziel-Assist/Wurf
sind reine Logik). Phase 15 legt nur **4 Surfaces / 168 Dreiecke** drauf:
die zwei neuen POI-Innenräume (Immobilienbüro, Flugplatz-Terminal) und die
Startbahn. Flugzeug und Schirm streamen **nur in Nähe** und sind im
Probe-Lauf nicht aktiv — sie kosten im Normalflug nichts. Die Immobilien
sind ein Node + eine Prüfung pro Sekunde, keine Schild-Nodes.

Phase 16 legt **8 Surfaces / 492 Dreiecke** drauf: das Motorrad im Kiez
(Rahmen + 2 Räder + Fahrer) und die zwei BVG-Busse (Karosserie + Fensterband).
Taxi, Zufalls-Event-Marker und Crew-Sitze sind **nur bei Bedarf** aktiv
(Taxi spawnt erst beim Anruf, Event-Marker erst beim Spawn, Crew sitzt nur
im besetzten Wagen) — im Probe-Lauf kosten sie nichts. Bus-Logik ist eine
Transform-Animation ohne Physik-Body (wie die Bahn), das Event-System prüft
1 Hz ein einziges Event, die Crew koppelt nur die Position von max 3 NPCs.

Phase 23 legt **5 Surfaces / 648 Dreiecke** drauf: die M10-Schleife
(Schienen + 8 Unterstände als **2 gemergte Meshes**, 4 Surfaces) und die
Abschlepp-Abgabezone (1 Surface). Tram, Abschleppwagen und Pannenwagen
spawnen **nur bei Bedarf** (Nähe 350 m bzw. Anruf) und kosten im Probe-Lauf
nur die Schiene. Straßensperren-Nagelstreifen sind 1 Area + 1 Quad, nur bei
aktiver Sperre ab 3 ★. Polizei-Decay und Tow-Logik sind reine Mathematik.

Phase 24 legt **0 Surfaces / 0 Dreiecke** drauf (idle): Polizei-Heli, Kurier-
Moped und Heist spawnen **nur bei Bedarf** (3★ / Anruf / Coup), der Depot-
Marker ist hidden. Die +24 Nodes / +0,9 MB sind die drei Manager (PoliceAir,
CourierService, HeistService) + HUD/Marker. Bulletproof-Reifen sind ein Bool
am Fahrzeug. Gemessen mit **sauberem Save** (Default-Spawn) — Headless-Tests
teilen `user://`, ein Test-Save würde die Probe sonst am Versteck laden.

Phase 25 legt **0 Surfaces / 0 Dreiecke** drauf (idle): SEK-Wagen + Officer
spawnen **nur ab 4★**, der Anhänger nur während der Spedition, Reifenrauch
nur beim Burnout (1 Mesh, lazy), der Garage-Wagen nur bei gekauftem Upgrade.
Die +7 Nodes / +0,4 MB sind die zwei Manager (NooseManager, TrailerService)
+ HUD-Labels. Low-Grip ist ein Bool am Fahrzeug, Safehouse-Upgrades sind ein
Dict im PropertySystem. Gemessen mit **sauberem Save** (Default-Spawn).

Phase 26 legt **0 Surfaces / 0 Dreiecke** drauf (idle): Tränengas-Wolken
spawnen **nur bei Deckung + 4★** (max 2), Neon/Felgen existieren nur bei
gekauftem Upgrade, Boot + Trailer nur während der Boots-Spedition, die
Safehouse-Möbel nur bei Besitz + aktivem Safehouse. Die +4 Nodes /
+0,5 MB sind der BoatHaulService + HUD. Neon ist 1 dünne Box (kein Licht),
Felgen restylen die bestehenden 4 Rad-Meshes. Gemessen mit **sauberem
Save** (Default-Spawn).

Phase 27 legt **0 Surfaces / 0 Dreiecke** drauf (idle): Xenon/Kennzeichen
existieren nur bei gekauftem Upgrade (2 Emissive-Quads bzw. 1 Platte +
1 Label3D), die Drehleiter nur im Feuerwehr-Einsatz (1 Mesh am LFW),
Kleiderschrank/TV nur im besessenen Safehouse (bestehende 3 Buckets),
Outfit ist ein **Material-Tausch** auf dem Player-Rig (0 neue Nodes).
Die +3 Nodes / +0,4 MB sind der ArrestService + HUD (CanvasLayer + Label).
Verhaftung tickt nur bei Wanted ≥1 (0,5 s), Nähe-Scan über bestehende
Gruppen. Gemessen mit **sauberem Save** (Default-Spawn).

Phase 28 legt **0 Surfaces / 0 Dreiecke** drauf (idle): Hof-Marker +
Schalter der Verwahrstelle existieren nur bei eingezogenem Wagen,
Hydraulik ist ein **Impuls auf den bestehenden Body** (0 neue Nodes),
das Winden-Kabel nur im Abschlepp-Job beim Ziehen (1 dünne Box), Deko
nur im besessenen Safehouse (bestehende Buckets + 1 emissiver Lampen-
Quad). Die +3 Nodes / +0,2 MB sind der ImpoundService + HUD (CanvasLayer
+ Label). Gemessen mit **sauberem Save** (Default-Spawn).

Phase 29 legt **0 Surfaces / 0 Dreiecke / 0 Shapes** drauf (idle):
Criminal-Profile ist reine Mathematik + 1 HUD-Label (Update nur per
Signal), die Asservatenkammer (EvidenceSpot, 1 Box-Shape) existiert
**nur bei konfiszierter Waffe**, Ergeben ist Logik im bestehenden
ArrestService-Tick. Die +4 Nodes / +0,2 MB sind ConfiscationService +
ProfileSystem (CanvasLayer + Label). Gemessen mit **sauberem Save**.

Phase 30 legt **0 Surfaces / 0 Dreiecke / 0 Shapes** drauf (idle):
Bewährung ist reine Game-Logik + 1 HUD-Label (Tick nur bei aktiv),
Widerstand ist Logik im bestehenden ArrestService-Tick, Sozialstunden
sind eine Menü-Aktion. Das +1 Node / +0,1 MB ist das Bewährungs-HUD-Label
(im bestehenden ProfileSystem-Canvas). Gemessen mit **sauberem Save**.

---

## Performance-Architektur (Phase 17)

| System | Budget | Umsetzung |
|---|---|---|
| **Hubschrauber** | 1 gemergtes Mesh, 4 Kugel-Kufen, 1 Boden-Ray | Rumpf + Heck + Haupt-/Heckrotor in einem Mesh. Auftrieb/Drag **zentral** (`apply_central_force`), Neigung/Gieren über explizite Drehmomente + Trägheitsmomente — kein unkontrolliertes Rollen. **Ein** kurzer Boden-Ray (Kufen-Höhe) für Landung, ein langer für die Höhenanzeige. Selbst-Nivellierung ohne zyklischen Input hält den Schwebeflug stabil |
| **Helipad** | 1 Mesh + 1 Collider | Pad + „H"-Markierung in einem Mesh (wie die Startbahn). `blocks_runway()` hält jetzt **auch** das Pad von Chunk-Bebauung frei (Gen-Version 2, nur Platten-Cache — Layout bleibt) |
| **Heli-Streaming** | nur in Nähe (320 m) | Wie Flugzeug/Dampfer: despawnt nicht, solange jemand drin sitzt oder der Heli fliegt. Im Probe-Lauf (Spieler fern) **nicht aktiv** |
| **Flugschule** | 5 Torus-Ringe **nur im Kurs**, 1 Schild | Ringe werden erst beim Rundflug erzeugt und danach freigegeben. Erkennung = **ein** Distanz-Check pro Physik-Tick, nur wenn ein Kurs läuft. Schild = 1 Mesh + 1 Collider. Im Probe-Lauf: 0 Ringe live |
| **Präzisionssprung** | keine Extra-Nodes | Nutzt den bestehenden Fallschirm (P15); Bewertung = eine Distanz Rechnung in `FlightSchoolLib`. Medaille/Belohnung beim `touchdown`-Signal |
| **Neue Events** | 0 Extra-Nodes im Idle | Bike-Diebstahl/Geldtransporter erweitern nur den bestehenden Event-Katalog (1 Hz, ein Event). NPCs aus dem bestehenden Pool |

**Gemessener Delta** gegenüber Phase 16 (gleiche Szene/Spawn, 280 aktive
Chunks): **+2 Surfaces / +72 Dreiecke / +2 CollisionShapes / +0,4 MB RAM /
+9 Nodes**. Das sind ausschließlich Helipad (1 Mesh + 1 Collider) und
Flugschul-Schild (1 Mesh + 1 Collider) — die einzigen *immer* geladenen
P17-Objekte. Heli und Ringe streamen **nur in Nähe / nur im Kurs** und sind
im Probe-Lauf nicht aktiv (`Heli aktiv: false`, `Ringe live=0`). Die
Heli-Physik ist eine Kraft-/Moment-Rechnung in `_integrate_forces` ohne
Extra-Nodes; die Flugschul-Erkennung ein einziger Distanz-Check.

---

## Performance-Architektur (Phase 18)

| System | Budget | Umsetzung |
|---|---|---|
| **Rennen** | 8 Torus-Tore **nur im Rennen**, 1 Schild | Tore werden erst beim Countdown erzeugt, danach freigegeben. Erkennung = **ein** Distanz-Check pro Physik-Tick (nur wenn Rennen läuft). Verfolgt die **Fahrzeugposition** (Spieler ist beim Fahren deaktiviert). Start-Sprung-Strafe aus einer Distanz Messung, keine Extra-Nodes |
| **Garage** | 1 Node + 1 Menü-Panel | Kein Schild, Zugang über KiezFon. Menü wird nur bei Öffnung/Klick neu gebaut. Snapshots sind reine Daten (Typ/ID/Upgrades), keine Node-Referenzen. Herausholen spawnt erst bei Klick |
| **Rettungsdienst** | 1 RTW + 1 Patienten-NPC **nur im Job** | Krankenwagen = bestehendes `SandboxVehicle` (weißer Lack + 1 rotes Kreuz-Box), Patient aus dem bestehenden `NpcPool`. Erkennung = 2 Distanz-Checks pro Tick. Nach Job bleibt der RTW stehen (kein Extra-Streaming nötig) |
| **KiezFon-Kontakte** | 2 zusätzliche Buttons | „Kiez-Garage"/„Rettungsleitstelle" erweitern nur die Kontaktliste; Anruf routed zum Service (wie Taxi/BVG) |

**Gemessener Delta** gegenüber Phase 17 (gleiche Szene/Spawn, 280 aktive
Chunks): **+1 Surface / +24 Dreiecke / +1 CollisionShape / +0,5 MB RAM /
+21 Nodes**. Die Surface/der Collider sind ausschließlich das **AVUS-Schild**
(1 Mesh + 1 Collider) — das einzige *immer* geladene P18-Geometrie-Objekt.
Die +21 Nodes sind Logik/UI (RaceSystem/GarageSystem/MedicService mit
HUD-Labels und Menü-Panel), keine Geometrie. Tore, Krankenwagen und Patient
sind **nur bei Aktivität** geladen (`Tore live=0`, `Rettungsdienst: aktiv=false`,
`Garage: 0/6` im Probe-Lauf).

---

## Performance-Architektur (Phase 19)

| System | Budget | Umsetzung |
|---|---|---|
| **Feuerwehr** | 1 Wagen + N Flammen **nur im Einsatz** | Feuerwehrwagen = bestehendes `SandboxVehicle` (roter Lack + 1 Leiter-Box). Feuer = `SandboxFire`: **3 emissive Kegel + 1 Glut-Box** pro Brand, Sinus-Flackern in `_process`, **keine GPU-Partikel, keine Licht-Quellen, kein Fremd-Shader**. Wasserstrahl = **eine** dünne Box. Erkennung = 1 Distanz-Check pro Tick (nächstes Feuer in 20 m). Nach Einsatz werden alle Feuer freigegeben |
| **KI-Rennen** | 2 Gegner **nur im Rennen**, 0 Physik-Bodies | KI-Wagen sind **Transform-animiert** (1 gemergtes Mesh, kein RigidBody — wie Bus/Taxi). Position/Richtung aus `RaceLib.point_at_distance`/`dir_at_distance` auf der Kurs-Polyline. Rundenzählung + Platzierung = reine Fortschritts-Rechnung, keine Extra-Nodes. Nach Rennen freigegeben |
| **Hangar-Garage** | 0 Extra-Nodes im Idle | Erweitert nur die bestehende Garage: Snapshot-Typen `heli`/`plane`, durchsucht zusätzlich die Gruppe `plane`. Heli/Flugzeug spawnen **erst beim Herausholen** (bestehende Klassen, kein neues Streaming) |
| **Werkstatt-Rabatt** | 0 Extra-Nodes | Reine Preis-Rechnung in `VehicleTuning` (`discount_factor()` über `PropertySystem`-Besitz, Kind WERKSTATT). Eine Besitz-Prüfung pro Menü-Aufbau, keine Schilder/Geometrie |
| **KiezFon-Kontakt** | 1 zusätzlicher Button | „Feuerwehr-Leitstelle" erweitert nur die Kontaktliste; Anruf routed zum Service (wie Taxi/Rettung) |

**Gemessener Delta** gegenüber Phase 18 (gleiche Szene/Spawn, ~280 aktive
Chunks): **+0 Surfaces / +0 Dreiecke / +0 CollisionShapes / +0,3 MB RAM /
+2 Nodes**. Phase 19 fügt **keine einzige** immer geladene Surface hinzu:
Feuerwehrwagen, Flammen, Wasserstrahl und KI-Gegner existieren **nur bei
Aktivität** (`Feuerwehr: aktiv=false, Feuer live=0`, `Renn-KI: Gegner live=0`
im Probe-Lauf). Die +2 Nodes sind das `FireService`-Logik/UI (HUD-Label +
versteckter Wasserstrahl), keine Geometrie. Hangar und Rabatt sind reine
Daten-/Preis-Erweiterungen bestehender Systeme.

---

## Performance-Architektur (Phase 20)

**Warum die neue Welt fast nichts kostet.** Terrain, Vegetation und Parks sind
entweder **MultiMesh** oder **nur in Spielernähe aktiv**:

- **Terrain:** nur Wald/Park haben eine Heightmap (9×9 = 81 Vertices); Kern/
  Straßen/Wasser/Bebauung bleiben **flach** (eine Plane). Die Heightmap ersetzt
  den Quad (kein Extra-Body), der `HeightMapShape3D` ersetzt den Box-Collider
  (kein Extra-Shape) — deshalb **Surfaces +0, Shapes +0**. Die +126 Dreiecke sind
  die gestreamten Wald-Höhenzüge im Probe-Lauf.
- **Vegetation:** Kiefer/Laubbaum/Busch/Gras sind **je ein gecachtes Mesh** in
  **MultiMeshes** (1 Draw Call pro Art/Chunk statt pro Pflanze) — keine neuen
  Surfaces. Dichte nach Zone, keine im bebauten Kern (0 Flächen im Probe-Radius).
- **Parks:** genau **ein** aktiver Park (der den Spieler enthält); seine Deko
  (Rasen/Wege/Bänke) wird erst beim Betreten gebaut und wieder abgerüstet, die
  Bäume/Büsche sind MultiMeshes. Im Probe-Lauf ist der Spieler im Kern → kein
  Park aktiv, nur das `ParkSystem`-Logik/HUD (+3 Nodes) und die Terrain-Höhen.
- **Maßstab:** reine Zahlen/Konverter (`ScaleLib`) und eine Y-Skalierung der
  Landmarken — **null** zusätzliche Geometrie.

Die +3 Nodes und +0,5 MB sind das `ParkSystem`-Logik/HUD; Terrain/Vegetation
streamen mit den Chunks und tauchen im Budget nur auf, wenn der Spieler dort ist.

---

## Performance-Architektur (Phase 30)

**Warum Bewährung, Widerstand und Sozialstunden idle nichts kosten:**

- **Bewährung:** 2 Game-Felder + reine Lib-Mathematik. Der Tick läuft im
  bestehenden Game-`_physics_process` und **nur bei aktiver Bewährung**;
  Widerruf/Erfolg sind je ein einmaliger Call. HUD = 1 Label (Slot 690) im
  bestehenden ProfileSystem-Canvas, Update gedrosselt (0,25 s) + Signal.
  0 neue Bodies/Meshes.
- **Widerstand:** eine zusätzliche Verzweigung im bestehenden
  ArrestService-Fuß-Tick (Countdown >0 + Bewegung). Kein neuer Timer/Body —
  bricht den Countdown ab und hebt das Wanted um 1★ (Lib-Mathematik).
- **Sozialstunden:** reine Menü-Aktion im bestehenden POIService (Wache).
  Geld + Profil-Abbau + `advance_hours(2)`. Kein neuer Node, kein Tick.

## Performance-Architektur (Phase 29)

**Warum Criminal-Profile, Asservatenkammer und Ergeben idle nichts kosten:**

- **Criminal-Profile:** 2 Game-Felder + reine Lib-Mathematik (5 Stufen).
  Kills/Cop-Treffer melden sich per Call (kein Polling), der Decay läuft
  im bestehenden Game-Tick und nur bei Wanted 0 + abgelaufener Karenz.
  HUD = 1 Label (Slot 660), Update **nur bei `profile_changed`-Signal**,
  ab Hardened sichtbar. 0 neue Bodies/Meshes.
- **Asservatenkammer:** ConfiscationService = 1 Node, **kein Prozess-Tick**.
  EvidenceSpot (1 Box-Shape, Layer 32, kein Mesh) wird **nur bei
  konfiszierter Waffe** an der nächsten Wache gebaut und beim Auslösen
  entfernt. Waffe = 1 serialisiertes Dict im Save (kein Waffen-Duplikat).
- **Ergeben:** 1 Input-Abfrage im bestehenden ArrestService-Tick (nur bei
  Wanted ≥1), Bedingungen als reine Lib-Mathematik (`can_surrender`).
  Kein neuer Timer, kein neuer Body — sofortiges `_busted`.
- **Polizei-Aggressivität:** `hold_only` liest `lethal_star(tier)` — eine
  Verzweigung mehr im bestehenden AI-Tick, keine zusätzlichen Scans.

## Performance-Architektur (Phase 28)

**Warum Verwahrstelle, Hydraulik, Seilwinde und Deko idle nichts kosten:**

- **Verwahrstelle:** ImpoundService = 1 Node + HUD (CanvasLayer + Label).
  Hof-Marker (1 Quad) + Schalter-Spot (1 Box-Shape, Layer 32) werden
  **nur bei eingezogenem Wagen** gebaut und beim Auslösen/Klauen wieder
  entfernt. Kein Prozess-Tick — Interaktion nur bei Spieler-E. Idle: 0.
- **Hydraulik:** reiner **Impuls** (apply_central_impulse / apply_torque_
  impulse) auf den bestehenden VehicleBody3D — **0 neue Nodes**, kein
  Federungs-Solver, kein Custom-Physik-Step. Nur bei gekauftem Upgrade
  + gedrückter B-Taste aktiv.
- **Seilwinde:** 1 Kabel-Mesh (dünne Box, wie Feuerwehr-Strahl) **nur im
  Abschlepp-Job beim Ziehen** (LMB). Zug = kinematische Position (kein
  Joint-Solver). Idle / ohne Job: 0.
- **Deko:** bestehende Material-Buckets des Safehouse-Interior + 1
  emissiver Lampen-Quad (unshaded, **kein Licht**), **nur bei gekauftem
  Upgrade + aktivem Safehouse**. Kein Prozess-Tick.

## Performance-Architektur (Phase 27)

**Warum Verhaftung, Xenon, Kennzeichen, Kleiderschrank/TV und Drehleiter idle nichts kosten:**

- **Verhaftung:** ArrestService = 1 Node + HUD (CanvasLayer + Label),
  tickt **nur bei Wanted ≥1** im 0,5-s-Takt. Nähe-Scan über bestehende
  Gruppen (npc/vehicle), keine neuen Bodies. Cop-Treffer-Reset über
  `Game.police_hurt`-Signal (kein Dauer-Polling). Busted = Teleport +
  Kaution, kein Respawn-Body. Idle (0★): 0 Arbeit.
- **Xenon:** 2 dünne Quads (12 Dreiecke) vorn in **1 Mesh**, unshaded,
  Schatten aus — **kein Licht**. Lazy beim Kauf, 1 Draw Call pro Wagen
  mit Upgrade. Idle ohne Kauf: 0.
- **Kennzeichen:** 1 weiße Platte (BoxMesh) + **1 Label3D** hinten,
  lazy beim Kauf. Label3D = 1 Text-Draw-Call, kein Render-Target.
  Idle ohne Kauf: 0.
- **Kleiderschrank/TV:** Möbel in den **bestehenden 3 Material-Buckets**
  des Safehouse-Interior (kein neuer Bucket), 2 zusätzliche Layer-32-
  Spots + 2 Box-Shapes, **nur bei Besitz + aktivem Safehouse**. Outfit =
  geteiltes Material (OutfitLib-Cache, 1 pro Look über alle Saves) auf
  den Player-Rig-Parts — **0 neue Nodes**. TV = `advance_hours(1)`.
- **Drehleiter:** 1 telescoping Mesh am LFW (Basis + je Stufe 1 Segment),
  **nur im Einsatz**. Reichweiten-/Höhen-Bonus ist reine Mathe (LadderLib),
  kein neuer Body, kein Licht. Taste L schaltet durch (sonst nur Flugzeug-Fahrwerk).

## Performance-Architektur (Phase 26)

**Warum Gas, Neon, Boots-Trailer und Innenräume idle nichts kosten:**

- **Tränengas:** Wolken spawnen **nur bei Deckung + 4★** (NooseManager-
  0,5-s-Tick, 8 s Cooldown, max 2). Wolke = 4 Quads in **1 Mesh**
  (SandboxFire-Muster), unshaded/transparent, kein Licht/Partikel,
  DoT im 0,5-s-Takt. Ablauf nach 6.5 s → queue_free. Idle: 0 Wolken.
- **Neon:** 1 dünne Box (12 Dreiecke) unter dem Chassis, unshaded +
  Alpha 0.5, Schatten aus — **kein Licht**, nur emissiver Look. Lazy
  gebaut beim Kauf, 1 Draw Call pro Wagen mit Upgrade. Idle ohne Kauf: 0.
- **Felgen:** restylen die **bestehenden** 4 Rad-Meshes (Radius/Breite/
  Material) — kein neuer Node. Materialien sind **statisch geteilt**
  (1 pro Stil über alle Wagen, WheelLib-Cache).
- **Boots-Spedition:** 1 Trailer (1 Mesh) + 1 Boot + 2 Zonen-Marker
  **nur während des Jobs**. Boot friert auf dem Trailer ein (kein
  Physik-Solver), 3 Distanz-Checks/Physik-Tick. Idle: 0 Geometrie.
- **Innenräume:** 3 Material-Buckets (Bett/Schrank/Teppich) + 2 Box-
  Shapes + 2 Layer-32-Spots, **nur bei Besitz + aktivem Safehouse**.
  Kein Prozess-Tick — Interaktion nur bei Spieler-E. `advance_hours`
  schiebt _elapsed echt vor (kein set_hour-Wrap → Miete korrekt).
- **Perf-Messung:** mit sauberem Save — 587 Surfaces / 34.924 Dreiecke /
  354 Shapes / 280 Chunks wie P25, +4 Nodes / +0,5 MB (BoatHaulService).

## Performance-Architektur (Phase 25)

**Warum SEK, Drift, Anhänger und Safehouse-Upgrades idle nichts kosten:**

- **SEK/NOOSE:** spawnt **nur ab 4★** (max 2 Wagen + 4 Officer), Manager
  tickt 0,5 s wie PoliceAir. Officer kommen aus dem **NpcPool** (release →
  Manager-Besitz, kein zweiter Pool), Body Armor ist ein `damage_scale`-
  Float in `apply_damage` — kein Extra-Node. Leichen werden nach 20 s
  entfernt (**vor** dem Gore-Respawn bei 40 s → kein Zombie-SEK). Idle: 0.
- **Drift:** Low-Grip ist ein Bool (`tires_low_grip`), das die Hinterachs-
  `wheel_friction_slip` halbiert — kein neuer Node/Tick. Reifenrauch ist
  **1 lazy Mesh** (6 Quads in einem Surface, unshaded/transparent, kein
  Licht/Partikel), sichtbar nur bei Burnout/Drift unter Spieler-Kontrolle.
- **Anhänger:** 1 RigidBody (freeze = kinematisch eingehängt, TowService-
  Muster) + 1 Zonen-Marker **nur während der Spedition**. 2 Distanz-Checks
  pro Physik-Tick, Crash-Erkennung über `body_entered` (kein Dauer-Scan).
  Idle: 0 Geometrie.
- **Safehouse-Upgrades:** ein Dict im PropertySystem (`upgrades`), Benefits
  laufen im bestehenden **1-s-Tick** (Nähe 8 m, Cooldown 30 s). Garage
  spawnt **max 1** Personal-Wagen (am aktiven Safehouse). Idle ohne Kauf: 0.
- **Perf-Messung:** mit sauberem Save (Default-Spawn) — 587 Surfaces /
  34.924 Dreiecke / 354 Shapes / 280 Chunks wie P24, +7 Nodes / +0,4 MB
  für die zwei Manager + HUD.

## Performance-Architektur (Phase 24)

**Warum Heli, Kurier und Heist idle nichts kosten:**

- **Polizei-Heli:** spawnt **nur ab 3★** (max 2), AnimatableBody3D mit
  `sync_to_physics=false`, layer 16 / mask 0 — Orbit ist reine Transform-
  Animation (kein Flug-Solver), 1 LOS-Ray + 1 Feuer-Ray/Tick. 1 gemergtes
  Mesh + 2 Rotoren + 1 emissiver Spotlight-Kegel (**kein Licht**). Rückzug
  bei <3★/Transit/unter Wasser, Respawn-Cooldown 20 s. Idle: 0 Helis.
- **Bulletproof-Reifen:** ein Bool am Fahrzeug (`tires_bulletproof`),
  `burst_tires()` wird no-op. Kein neuer Node, kein Extra-Tick. Persistiert
  im bestehenden Upgrade-Block.
- **Kurier:** 1 Moped + N Ring-Meshes (unshaded, transparent) **nur während
  des Jobs**. 2 Distanz-Checks/Physik-Tick, Asset-Check 1 Hz. Depot-Marker
  hidden bis Asset aktiv. Idle: 0 sichtbare Geometrie.
- **Heist:** 1 Node + Brett-Menü nur bei Öffnung, Marker-Ringe nur während
  Setup/Finale. Auto-Bohren in Zone (kein E-Konflikt). Idle: 0 Geometrie.
- **Perf-Messung:** mit sauberem Save (Default-Spawn) — Headless-Tests teilen
  `user://`, sonst lädt die Probe den Test-Save am Versteck (+70 Surfaces
  Streaming-Varianz, kein P24-Geometrie-Zuwachs).

## Performance-Architektur (Phase 23)

**Warum Tram, Sperren und Abschleppdienst im Budget bleiben:**

- **Tram M10:** Schienen + Unterstände sind **2 gemergte Meshes** für die
  gesamte 3-km-Schleife (4 Draw Calls total, kein Chunk-Overhead). Die Tram
  selbst ist 1 AnimatableBody3D mit 3 Meshes + 1 Box-Collider + 1 Crush-Area,
  streamed ab 350 m. KI = 1 Ray + Bremsweg-Formel, kein Wegfindungs-Graph.
- **Straßensperren:** wie P6 gepoolt — max. **4 Polizeiautos** (bestehender
  Polizei-Pool) + 3 Barrieren + 1 Nagelstreifen-Quad/Area, nur ab 3 ★ und
  nur nach Chance-Wurf (alle 6 s). Abbau räumt alles ab, Cooldown 6 s.
- **Nagelstreifen:** 1 Area3D-Callback → `burst_tires()` setzt einen Bool +
  zwei floats am Fahrzeug. Kein Partikel, kein Extra-Node pro Reifen.
- **Abschleppdienst:** Truck + Pannenwagen = 2 normale SandboxVehicles
  (nur während des Jobs), Haken = `freeze` + kinematisches Folgen
  (kein Joint, kein Constraint-Solver), 1 Ziel-Ring-Mesh. Prüfung 10 Hz.

## Performance-Architektur (Phase 22)

**Warum Panzer, Bug-MG und Feuer-Ausbreitung fast nichts kosten:**

- **Panzer:** existiert **nur nach Kauf/Lieferung** — 1 RigidBody, ~4 Draw Calls
  (Wanne+Ketten gemergt, Turm, Rohr), 1 Box-Collider + 1 Area (Crush-Zone).
  Die Granate ist ein **Raycast-Flug** (kein Physik-Body pro Schuss), die
  Explosion nutzt den bestehenden Gore-Pool. Ketten gleiten mit Reibung 0,
  Seitenhalt kommt aus einer Kraft-Regelung — kein VehicleBody/Rad-Solver.
- **Bug-MG:** Hitscan aus der Helm-Kamera (wie das WeaponSystem), **kein
  Projektil-Body**, Turm = 1 gemergtes Mesh. Hitze/Überhitzung sind zwei floats.
- **Feuer-Ausbreitung:** nur während des Einsatzes, hart budgetiert
  (12 Feuer, 2 Generationen). Rauch = **3 Quads in EINEM Mesh** pro Feuer
  (1 Draw Call, ein geteiltes transparentes Material) — keine GPU-Partikel,
  keine Lichter. Fahrzeug-Brände sind Kind-Nodes (wandern mit, kein Extra-Tick).
- **Immobilien-Ausbau:** Hangar-Fluggeräte spawnen **nur bei Besitz** (2 Nodes,
  die schon existierenden Heli/Flieger-Klassen). Werkstätten nutzen die
  POI-Kette — keine neuen Schild-Nodes. WarStock ist 1 Node + Menü bei Öffnung.

Im Probe-Lauf (Leerlauf, kein Kauf): **±0 Surfaces/Dreiecke/Shapes**, +8 Nodes
(WarStock-Menübaum) und +0,5 MB. Alles andere streamt bzw. spawnt nur im Einsatz.

## Performance-Architektur (Phase 21)

**Warum Nebenjobs, Serien und Jahreszeiten fast nichts kosten:**

- **Jahreszeiten:** `SeasonLib` ändert nur die **Albedo-Farbe** der geteilten
  MatLib-Materialien (leaf/bush/grass/park_lawn) — eine Farb-Änderung wirkt sofort
  auf alle MultiMeshes/Chunks. **Null** zusätzliche Geometrie, kein Mesh-Tausch.
- **Nebenjobs:** Vigilante hält 1 Polizeiwagen + 1 Verbrecher-Auto (Transform-
  animiert wie die Renn-KI, **kein Physik-Body**), die Taxi-Schicht 1 Taxi +
  1 Fahrgast-NPC (Pool) — alles **nur während des Jobs**. Im Probe-Lauf inaktiv:
  nur die zwei Logik/HUD-Nodes (+6).
- **Renn-Serien:** reine Zahlen (Punkte/Champion). Die **+2 Surfaces/+2 Shapes**
  sind die zwei zusätzlichen Kurs-Schilder (Tempelhof/Tiergarten neben Kiez),
  die immer als Wegweiser stehen. Die Kurs-Geometrie (Tore/KI) spawnt nur im Rennen.
- **Neue Parks:** Specials (Flohmarkt-Stände, Amphitheater, Mauer, Wasserfall,
  Denkmal, Kuppel) werden **nur im aktiven Park** gebaut; Wasserfall-Wasser und
  Stände sind nur bei Betrieb sichtbar. Im Probe-Radius (Kern) ist kein Park aktiv.

Die +18 Nodes/+0,7 MB sind die zwei Job-HUDs, die zwei Extra-Schilder und die
Park-System-Erweiterung; alles andere streamt bzw. ist nur im Einsatz da.

---

## Der schwerwiegendste Bestandsfund (Phase 13)

**Die offene Welt hatte keine Boden-Kollision.** `WorldStreamer`
baute Boden nur als `MeshInstance3D`; Kollision existierte ausschließlich
im Safehouse und an Gebäuden. Headless bewiesen: Spieler bei (200, 3, 200)
fiel in 150 Frames auf **y = −17**, `is_on_floor()` blieb `false`, ein
Boden-Raycast traf nichts. Alle Tests der Phasen 1–12 hatten das übersehen,
weil sie Zonen-Daten, Streaming-Zähler und Gebäude-Kollision prüften —
nie das freie Gehen.

Jetzt: eine Boden-Box pro Chunk (LOD 0/1), Oberkante an Land 0 und im
Gewässer auf der Sohle. `phase13_test` erzwingt Boden-Raycasts an drei
Open-World-Punkten plus Flusssohle.

**Zwei weitere echte Fehler, die erst der Test fand:**
1. **Tauchen war unerreichbar.** Die Bedingung prüfte die *aktuelle*
   Eintauchtiefe — an der Oberfläche ist der Kopf aber immer frei.
   Jetzt entscheidet die *Wassertiefe*, und ohne Eingabe hält der
   Spieler den Kopf knapp unter dem Spiegel.
2. **Test-Aufbau-Falle:** der Spieler landete auf dem Testboot und
   „schwamm nicht". Boote sind also solide — der Test bekam ein
   eigenes Wasserstück.

**Shader sind headless prüfbar.** Ein absichtlich kaputter Shader
erzeugt `SHADER ERROR … Shader compilation failed` auch ohne GPU.
`phase13_test` lädt und weist deshalb alle drei Projekt-Shader zu —
Syntaxfehler würden die Regression sofort brechen.

---

## Zwei Godot-Fallen aus Phase 12 (beide headless bewiesen)

1. **`CollisionShape3D` muss direktes Kind des `CollisionObject3D` sein.**
   Unter einem Zwischen-`Node3D` (etwa einem „Colliders"-Holder) registriert
   Godot 4.7.2 die Shape **nicht** am Body — ohne jede Fehlermeldung. Der Effekt
   ist brutal still: Mauern sehen solide aus, aber Spieler, Kugeln und Autos
   fahren durch. Der Phase-12-Test erzwingt jetzt beides: Hierarchie-Check
   *und* einen echten Raycast gegen die Struktur.
2. **`SurfaceTool` verbietet gemischte Vertices mit/ohne UV** in einer Surface.
   Neue Dachflächen ohne `set_uv()` erzeugten 144 Engine-Fehler
   (`!first && !(format & ARRAY_FORMAT_TEX_UV)`), obwohl der Test durchlief.
   Alle neuen Flächen setzen jetzt Weltmaß-UVs wie `WorldStreamer._append_box`.

---

## Lizenz

Eigenständiger Code unter **MIT**. Verwendete Engine-Bausteine:
- **Godot Engine** (MIT) — inkl. **Jolt Physics** (`jrouwe/JoltPhysics`, MIT),
  seit Godot 4.4 als `Jolt Physics` eingebaut (kein externes GDExtension nötig).

Die in der Vision referenzierten Repos (`godot-jolt`, `OSM2World`, `material-maker`,
`SkinGore`, …) dienen als **Architektur-Referenzen** für die Folgephasen und werden
dort als freie Bausteine (MIT/Apache-2.0/BSD/CC0/ODbL) integriert.

**Phase 9 + 10 + 11** haben freie GitHub-Komponenten systematisch recherchiert
(`docs/GITHUB_RESEARCH.md`). Adaptierte **Architektur-Muster** (kein Code-/Asset-Import,
alles eigener getesteter GDScript): **PedAI-System-Godot** (MIT, distanz-basiertes
gepooltes Pedestrian-Spawning), **building-generator** (MIT, 1 Material/Mesh + LOD),
**OpenCity/opencity** (MIT/CC0, Traffic/Ökonomie), **gamespice economy** (MIT,
Money/Shop), **godot-radial-menu-control** (MIT, Waffenrad-Sektoren),
**godot_weapon_manager** (MIT, Waffen-Locker), **gamespice npc-ai** (MIT,
Squad-Taktik für die Gang), **godot-road-generator** (MIT, Lane-Following für
die Bahnen), Godots eingebauter **ProceduralSkyMaterial** (MIT, Himmel),
**godot_dialogue_manager** (MIT, stateless Dialogzeilen), **digression**
(MIT, sequentielle Cutscene-Schritte), **GDrama** (MIT, Cutscene-Trennung
Kamera/Dialog), **open-theft-auto** (MIT, `phone.gd`-Kontaktliste +
Pause-Menü), **godot-pause-menu** (MIT, `process_mode` When Paused) und
**godot-menu-system** (MIT, persistiertes Options-Panel).
**OpenStreetMap** (ODbL 1.0, © OpenStreetMap contributors) und **Code430Game**
(MIT/ODbL) dienen als Referenz für reale Berliner Ortsnamen/Positionen — die Karte
bleibt stilisiert/überspitzt. Ausgeschlossen: MPL-2.0 (roommate), C#/.NET (PGodot),
C++-GDExtension (Godot-Economy-System) und Addons mit Font-/Theme-Assets — nicht
kompatibel mit der 100 %-GDScript/Code-Vorgabe. In Phase 11 zusätzlich
ausgeschlossen: **Candy-Dialogue-Engine** (nicht frei — Royalties bzw.
€100–500 für kommerzielle Nutzung) und MIT-Addon-ZIPs mit Theme-/Font-Assets.
Der systematische GTA5-Soll/Ist-Abgleich steht in `docs/GTA5_AUDIT.md`.

**Phase 12** hat frei lizenzierte Komponenten für **Berlin-Detailgrad** und
**Red-Faction-artige Zerstörung** recherchiert — vollständig mit Lizenzprüfung
über die GitHub-API in `docs/PHASE12_RESEARCH.md`. Übernommen wurden
**Architektur und Taxonomien**, kein Fremdcode und keine Fremdassets:
**OSM2World** (MIT — Straßenmöbel-/Dach-/Material-Tags als Checkliste),
**OSM Simple 3D Buildings** (`roof:shape`-Taxonomie → Dach-Enum),
**Zylann/godot_voxel** (MIT — Zeitbudget pro Frame, Persistenz, Warnung dass
Collider-Bau 3–5× teurer ist als Meshing), **Destructibles-CSharp** (MIT —
Shard-Budget pro Frame), **godot-destruction-core-lite** (MIT — Zellen +
zusammenhängende Komponenten → fallende Stücke + Crush-Schaden),
**the-dunk/Godot-Destruction** (MIT — nur konvexe Schnitte),
**Destructible Maker** (MIT — Etagen fallen, wenn Wände fehlen),
**V-HACD** (BSD-3) / **CoACD** (MIT) als Offline-Vorzerlegungs-Referenz.
Die Geo-Mod-Originaltechnik ist über den Engine-Autor **John Slagel** und
Interviews mit **Alan Lawrance** belegt (Boolean-Subtraktion, Face-Adjazenz,
T-Joint-Reparatur, Arbeit über mehrere Frames, Geometrie-Inseln werden
Physik-Objekte; Geo-Mod 2.0 = vorzerlegte Chunks + Stress-System).
**Berliner Geodaten**: LoD2-Geoportal und BVG/ÖPNV-WFS stehen unter
**dl-de/zero-2.0**, VBB-GTFS unter **CC BY 4.0**, OSM unter **ODbL** —
sie dienen nur als **Namens-/Lagen-/Farbreferenz**; es werden keine
Daten importiert (RAM-Budget, Share-Alike, Laufzeit-Netzabhängigkeit).
Ausgeschlossen: **ShatterKit** (kostenpflichtig, nicht frei),
**berlin-architecture-geometry** (keine Lizenz), **blender-osm/Blosm**
(GPL + Premium, Google-3D-Tiles für EU/EWR gesperrt), **OSMBuildings**
(Backend proprietär) sowie alle C#-/GDExtension-Binaries.

**Phase 13** hat freie Komponenten für **Wasser, Schwimmen und Boote**
recherchiert (`docs/PHASE13_RESEARCH.md`, Lizenzprüfung über die GitHub-API):
**WaterBox** (MIT — Volumen + Auftriebs-Marker), **ocean3d-lite** (MIT —
**eine** Gerstner-Funktion für Optik *und* Physik), **NikBellini/godot-ocean-packages**
(MIT — `_integrate_forces` in drei Phasen, Kugelkalotte `V = PI/3·h²·(3r−h)`),
**taillight/pixelated-water** (MIT — `sync_time` pro Frame statt `TIME`,
Wasser nie rotieren/skalieren). Ausgeschlossen: **hydro** (C++-Modul),
**GodotOceanWaves** (C#/Compute), **stvgale** (keine Lizenz),
**FloatableBody** (Repo nicht auffindbar), **StylizedWater/Tidewater**
(kostenpflichtig). Berliner Schifffahrtsregeln und die Reederei-Anleger
dienen als Sachreferenz; es werden keine Geodaten importiert.

**Phase 14** hat freie Komponenten für **Deckung, Ziel-Assist und
Wurfobjekte** recherchiert (`docs/PHASE14_RESEARCH.md`). Dabei kamen zwei
**Lizenzfallen** ans Licht, die die Asset-Library-Beschreibung verschweigt:
**godotengine/tps-demo** liefert `NOASSERTION` — die echte `LICENSE.md`
stellt Assets und Musik unter **CC-BY 3.0**, nur der Code ist MIT.
**gdquest-demos/godot-4-3d-third-person-controller** liefert ebenfalls
`NOASSERTION` — Code MIT, **Art-Assets CC-BY-NC-SA 4.0** (nicht kommerziell,
Share-Alike). Von beiden wurden **nur Architektur-Muster** übernommen
(Ziel-Zustand, Wurf-/Melee-Trennung), **keine Assets**.
**OscarVezz/all-projectiles** (MIT) ist die Referenz für Projektil-Verwaltung.
Ausgeschlossen: **Nokorpo/LibreAim** (**GPL-3.0**, Copyleft),
**danilko/third-person-shooter-godot-jvm** (MIT, aber Java/Kotlin mit
pflichteigenem Editor — die KI-Ideen „Sichtstrahl ≠ Zielstrahl" und
Reaktionszeit wurden sprachneutral übernommen),
**Kobu-Labs/drycastle** (**keine Lizenz**, C# — nur die öffentlich
beschriebene UX-Regel „Halten zeigt Bogen, dieselbe Rechnung wie der echte
Wurf" wurde unabhängig implementiert), **luisarmada/godot-arc-projectile**
(Repo nicht auffindbar) und **Smart Cover System** (kostenpflichtig,
Unreal-Blueprints — nur als Soll-Katalog gelesen).
Die Mechanik-Geschichte des Deckungssystems (kill.switch, Gears of War,
Splinter Cell: Conviction, Vanquish) ist über Wikipedia/Codex Gamicus belegt.

**Phase 15** hat freie Komponenten für **Flugzeug, Fallschirm und
Immobilien** recherchiert (`docs/PHASE15_RESEARCH.md`, Lizenzprüfung über
die GitHub-API). Von acht Flug-Kandidaten sind nur **drei** zugleich frei,
GDScript und Godot 4: **fbcosentino/godot-simplified-flightsim** (MIT,
313★ — Auftrieb an einem Punkt, Widerstand hinter dem Schwerpunkt als
Selbstaufrichtung, Front-Widerstand < Auftrieb als Start-Invariante),
**andrew-wilkes/gd-flight** (MIT — Wind in Körperachsen zerlegen und
quadrieren; Godot-3-Code, nur die Rechnung ist übernommen) und
**nsumia/sky-fling** (MIT — Flug-Regeln in reinen, headless testbaren
Skripten). Ausgeschlossen: **mlavik1/GodotSimpleAirplaneController** und
**Feeflak/Flight-sim** (beide MIT, aber **C#/.NET**; letzteres nutzt
Compute-Shader-Wolken, in `gl_compatibility` unmöglich),
**mp3928482/flight-sim** und **owentech30/Jetsim** (**keine Lizenz** —
„Free to use" in einer README ist kein Lizenztext),
**Joesh_Snipper/FlightPhysics** (kostenpflichtig, $5).
Beim Fallschirm: **kevzettler/parachute** ohne Lizenz und 2D/Mode-7 —
ausgeschlossen; **acegiak/g4climbnglide** (MIT) kann nur Gleiten, keinen
Schirm mit Öffnungszeit. Die GTA5-Regeln (manuelles Öffnen, Öffnungszeit,
Mindesthöhe, Flare, Einweg, zerstörbarer Schirm, gnädige Wasserlandung)
sind über GTA Wiki, StrategyWiki und IGN belegt.
Bei Immobilien/Wirtschaft: **gamespice-platform/economy** (MIT, schon
P9/P10 — „Shop verkauft nur IDs, das Spiel gewährt die Sache"),
**CodingQuests/godot-save-system** und **youssof20/savestate** (MIT Lite,
persist-Gruppen-Muster). Ausgeschlossen: **selodev Save/Load** und
**RPG Toolkit** ($14,99–29,99), **SaveState Pro** ($4,99),
**Gwynbleidd** (**AGPL-3.0**), **Persist-Godot** (MIT, aber laut README
„early development, APIs may change").

**Phase 16** hat freie Komponenten für **Motorrad, Bus/Taxi und
Zufalls-Events** recherchiert (`docs/PHASE16_RESEARCH.md`, Lizenzprüfung
über die GitHub-API). **nano13/GodotFirstPersonController** (**CC0-1.0**)
liefert die Motorrad-Lean-Formel `θ = atan(v²/(g·r))` und das Aufrichten
über den Schwerpunkt; **EAGLEYECORP/the-game-of-life** (MIT) das
Taxi-Nebenjob-Muster (Fahrgast → Ziel → Distanz-Fahrpreis) und den
Ein-/Ausstieg mit Kamera-Übergabe; **gamespice-platform/vehicle** (MIT)
das Muster „Sitze als Daten" und sicherer Ausstieg;
**AnidemDex/Godot-EventSystem** und **Amethyst-szs/godot-event-sequencer**
(beide MIT) nur die Idee einer Event-Timeline. Ausgeschlossen:
**TeacherEvan/kiepie-quad**, **piotrroz/GdanskBusSim** und
**curtisblack80/drivershooter-game** (alle **ohne Lizenzdatei** — nur
generische Lehrbuchmuster gelesen, kein Code). Kein C#, keine Fremdassets.

**Phase 17** hat freie Komponenten für **Hubschrauber, Flugschule und
Sprungmissionen** recherchiert (`docs/PHASE17_RESEARCH.md`, Lizenzprüfung
über die GitHub-API). Alle fünf geprüften Repos sind **MIT**:
**ghedwards/rotorlift** (Godot-4.7-Heli-Rettungsspiel — Momentum-Flug,
Wind, Missions-Struktur), **wmigor/godot-aircraft-plugin** (`VehicleRotor3D`:
Rotor-Auftrieb, zyklisch/kollektiv, Anti-Torque — aber **Forward+-Renderer**,
daher nur Konzept), **dreed47/simworks** (Flug-Ringe `sky_path.gd`,
Checkpoint-Flug). **mmiller84/SimpleRotors** und **brihernandez/simplewings**
sind zwar MIT, aber **Unity/C#** — ausgeschlossen, nur die aerodynamische
Lehre gelesen (Swashplate, Heckrotor-Anti-Torque, gyroscopic precession).
Die zentrale Physik-Regel „Auftrieb **zentral** angreifen (`apply_central_force`),
Neigung nur über Momente — sonst rollt der Heli unkontrolliert" ist über das
Godot-Forum belegt. GTA-Soll (Flugschule mit Ringen und „Parachute onto
Target" mit Bronze/Silber/Gold, Bike-Diebstahl, Geldtransporter) über
GTA Wiki/StrategyWiki. Kein C#, keine GDExtension, keine Fremdassets.

**Phase 18** hat freie Komponenten für **Rennen, Garagen und Rettungsdienst**
recherchiert (`docs/PHASE18_RESEARCH.md`, Lizenzprüfung über die GitHub-API).
Für Rennen sind **drei** Repos MIT und GDScript/Godot 4.7:
**dreed47/simworks** (Runden-Timer, Bestzeit-Datei, geordnete Checkpoints),
**ntirushwajeanmarc/astra-racer** (geordnete Checkpoint-Ebenen,
Start-Sprung-Strafe — Code MIT, Assets/Geodaten eigene Terms, nur die Idee
übernommen) und **rakshithkalmadi/lapmates-3d** (Tore der Reihe nach,
Belohnung pro Runde, alles prozedural). Ausgeschlossen: **akuhir/Games**
(**ohne Lizenzdatei**).
Für die Garage ein **Lizenz-Fund**: die GitHub-API meldet für
**KamCioGIT/bGarage** nur `NOASSERTION`; die echte LICENSE-Datei ist ein
**modifiziertes MIT mit Non-Commercial-Klausel** („may not be sold …
commercial profit") — **kein freies MIT**, ausgeschlossen.
**bd53/fivem-parking** hat eine leere Unterordner-LICENSE → keine
verwertbare Lizenz, ausgeschlossen. Die Garage nutzt stattdessen das
MIT-Spawner-Muster aus **gamespice-platform/vehicle** + eigene Persistenz.
Der Rettungsdienst nutzt das MIT-Taxi-Muster aus
**EAGLEYECORP/the-game-of-life** (abholen → liefern → Fahrpreis); die
Paramedic-Regeln (50×Level², Zeitlimit, Zeitbonus, Fehlschlag bei
Timeout/Aussteigen) sind über GTA Wiki/StrategyWiki/GamerGuides belegt.
Kein C#, keine GDExtension, keine Fremdassets.

**Phase 19** hat freie Komponenten für **Feuerwehr, KI-Rennen und Hangar**
recherchiert (`docs/PHASE19_RESEARCH.md`, Lizenzprüfung über die GitHub-API).
Als Muster dienen erneut die MIT-Repos **dreed47/simworks** (KI-Fahrer,
Runden-Timer, Bestzeit), **ntirushwajeanmarc/astra-racer** (ecken-bewusste KI,
geordnete Checkpoints, Rundenzählung — Code MIT, Assets eigene Terms, nur die
Idee übernommen), **gamespice-platform/vehicle** (Spawner für die Hangar-Garage)
und **EAGLEYECORP/the-game-of-life** (Nebenjob fahren → Aktion → Belohnung).
Die Feuerwehr-Regeln (Wasserkanone per Attack-Button, Zeitbonus pro Feuer,
Belohnung **50×(Stufe+1)²**, Fehlschlag bei Timeout/Aussteigen) sind über
GTA Wiki/StrategyWiki/IGN belegt. **Ausgeschlossen:** die GitHub-Suche
`godot flame` liefert Feuer-Repos **ohne Lizenzdatei**
(`makkaX2/DroneFlames-PC-Port`, `CasualGarageCoder/godot-flame`,
`zikaura/jet-flame-vfx-demo`, `MrEliptik/gameOff2019-flamer`); das
„prozedurales Feuer ohne Textur"-Konzept (arlez80 fire2d MIT / CaptainLaptop
Torch CC0, beide 2D) wurde nur als **Idee** übernommen — die Flammen sind
eigener emissiver Mesh-Code. **PYROLUX Lite** und **GameIdea Fire VFX** sind
zwar prozedural, aber **Do-not-redistribute** → als Code-Quelle ausgeschlossen.
Kein C#, keine GDExtension, keine Fremdassets.


---

# Phase 86: Autoradio — drei prozedurale Sender + Ordner-Sender

Beim Einsteigen ins Auto läuft das Radio los, **U** schaltet den Sender weiter.

| Sender | Stil | Tempo |
|---|---|---|
| KiezFunk 98,2 | Untergrund-HipHop der 90er (Boom-Bap mit Swing, Rhodes-Akkorde, Vinyl-Knistern, Scratch) | 90 BPM |
| Kotti 130 | Techno/Elektro der 2000er (Kick auf jeder Eins, Rumble-Bass, Acid-Linie, Stabs mit Echo) | 130 BPM |
| Yaam Riddim | Reggae/Dancehall (One-Drop, Steppers, Dancehall/Dembow) | 75 / 96 BPM |
| Eigene Dateien | MP3/OGG/WAV aus `user://radio` und `res://music` | — |

Die drei Musiksender werden vollständig im Code erzeugt (`scripts/audio/`), es liegen keine
Audiodateien im Repo. Tracks entstehen im Hintergrund-Thread, damit das Spiel nicht ruckelt.
Eigene Dateien: Ordner `radio` im Benutzerverzeichnis anlegen (Windows:
`%APPDATA%\Godot\app_userdata\<Projekt>\radio`) und MP3s hineinkopieren.

# Phase 87: Simlish-Dialoge und fehlende Sounds

Sämtliche Dialoge sind jetzt prozedurales Simlish: NPC-Stimmen, Fraktions-Sprechblasen,
Funk-Durchsagen (Polizei, BVG/S-Bahn, Autoradio), die Untertitel der Story-Cutscenes und
das Telefon. Gesprochen wird über die Sim-Stimmen-Engine, in den Sprechblasen steht
dasselbe Simlish — kein deutscher oder englischer Klartext mehr.

* **Satzbau** (`scripts/voice/simlish_phrase.gd`): Jedes Wort besteht aus 1–3 Silben
  (Anfang + Vokal + Endung) mit demselben Vokal; dazu kommt je nach Stimmung ein Ausruf
  („genervt“, „panisch“, „empört“ …). Jeder Archetyp hat ein eigenes Klangbild
  (Polizei hart, Rentner weich, Kurier schnell).
* **Keine echten Wörter** (`scripts/voice/simlish_avoid.gd`): Der Generator würfelt ein
  Wort so lange neu, bis es nicht auf der Sperrliste steht; findet er nach 10 Versuchen
  nichts, wächst das Wort um eine Silbe (bis 3) — kurze Kombinationen sind in irgendeiner
  Sprache fast immer echte Wörter, lange fast nie. Die Liste enthält alle
  Wörter aus Häufigkeitslisten von 100+ Sprachen, die das Silbenmuster erfüllen
  (Deutsch 400.000, Englisch 200.000, Türkisch/Arabisch/Russisch/Polnisch/Französisch/
  Spanisch/Italienisch/Niederländisch/Kurdisch je 30.000 …), plus eine Hand-Ergänzung.
  Erzeugt wird sie mit `python3 tools/simlish_avoid_build.py` (braucht `wordfreq`).
* **Anlass-Texte** (z. B. eine lange Durchsage) steuern nur noch die Wortzahl, nie den
  Inhalt. Die früheren deutschen Phrasen-Tabellen wurden entfernt.
* **Sprechblasen** zeigen Simlish mit Stimmungs-Symbol und -Farbe; Fraktions-NPCs
  sprechen jetzt auch hörbar (vorher nur Textblase).
* **Cutscenes** (`StorySystem`): Untertitel und Stimme sind Simlish, die Zeilendauer
  richtet sich nach der Sprachlänge.

## Fehlende Sounds (Phase 87, Audio)

Die Sound-Bibliothek (`scripts/core/sound_lib.gd`) hat jetzt 43 statt 28 prozedurale
Clips. Neu sind die Dauerschall-Schleifen und die Ereignis-Sounds, die bisher fehlten:

* **Motor-Schleifen** für Auto, Motorrad, Tram, Boot, Heli, Flugzeug und Panzer
  (nahtlos, Tonhöhe = Drehzahl, Lautstärke = Last) und das **Martinshorn** der Polizei.
* **Hupe** (im Fahrzeug Taste H), **Reifenquietschen** (Handbrems-Drift, hartes Einlenken
  bei Tempo, durchdrehende Low-Grip-Reifen), **Türen** beim Ein- und Aussteigen,
  **U-Bahn-Türen** (Piepen, Druckluft, Einrasten) an jeder Tram-Station.
* **Nachladen** und **leerer Abzug** bei Schusswaffen, **Hieb-Whoosh** im Nahkampf.
* **Dauerschall-Budget**: `Sound.attach_loop()` erlaubt höchstens 8 gleichzeitige Loops;
  Sirenen und der Spielermotor haben Vorrang und verdrängen den entferntesten
  Verkehrs-Loop. KI-Fahrzeuge klingen nur in Kameranähe. Beim Despawn (Pool) verstummen
  sie (`VehicleAudio.stop_all()`), freigegebene Fahrzeuge hinterlassen keine Loops.
* `scripts/vehicle/vehicle_audio.gd` bündelt das je Fahrzeug (Auto, Motorrad, Tram, Boot,
  Heli, Flugzeug, Panzer, Polizei-Heli).

Test: `tests/phase87_test.gd` (20.000 erzeugte Wörter + 18.000 Ausrufe gegen die
Sperrliste, 294 Äußerungen der Bank-Matrix, Fraktions-Blasen, Cutscene, Funk, UI-Stimme,
NPC-Blase, Aufräumen nach Despawn, 43 Clips/7 nahtlose Schleifen, Loop-Budget und
Vorrang, Ereignis-Sounds).
