# Phase 65 — Actionfilm-Gore-Overhaul (prozedural): Streaks, Knochen-Gibs, Sterbeanimationen++

Stand: 2026-12-07 · Branch `arena/d40fa17d-aggro-berlin` · Vorgänger: Phase 64 (Visme-Lip-Sync + Lipsync-Bugfix)

Ziel (User 2026-12-07): Gore wie in Actionfilmen — übertrieben, aber kohärent;
mehr Blutspritzer (**prozedural**), mehr Gibs, Sterbeanimationen, sichtbare
Knochen/Eingeweide bei Verletzung, GTA/HL2-nah. Keine neuen binären Assets;
alles im iGPU-Gesetz (Compatibility, <500 Draw Calls, MSAA 2×).

## 1) Ausgangslage (nach P35/P37/P53–P63)

- Blut-Decals (1 MultiMesh, 150 Ring, variierte Größe/Rotation/Farbe) + 24er
  Blutpfützen-Ebene + 64er Bullet-Hole-Decals.
- GPU-Partikel-Pools (blood 6×32, arterial 4×56, mist 3×40, spark/smoke).
- Dismemberment: GLB-Teile mit echtem Mesh (P55/P59), procedural Chunks
  (Pool 20), Guts (10 Organe), Knochen-Splitter (16 Tetra), Stumpf-Caps,
  Bleeder-System, 4 Sterbe-Posen.
- Lücken: Streaks waren Billboard-Punktwolken (keine Längs-Staffelung,
  keine Aufprall-Logik), keine Wand-Treffer-Ringe, keine eigenen Knochen-Gibs
  (Rippen/Schädel/Wirbel/Becken), Knochen nur am abgetrennten Stumpf sichtbar,
  Sterbe-Posen endeten ruckartig beim Fallende.

## 2) Maßnahmen (alle prozedural, alle gepoolt)

### A. Blut-Streak-System (CPU-Ballistik, 1 MultiMesh, 1 Draw Call)
- `MAX_STREAKS = 48` lange, quaderförmige Tropfen (BoxMesh 0,032×0,032×1),
  `StandardMaterial3D` unbeleuchtet, dunkles Blutrot (`#4d0303`-nah).
- `spawn_streaks(pos, dir, count, speed_min..max, life, spread)` —
  Kegel-Streuung (0,45 default), Geschwindigkeit 4–13 m/s.
- `_tick_streaks(delta)` — Gravitation 9,8, **Längs-Staffelung** `stretch = clamp(speed*0.075, 0.18, 1.1)`,
  Orientierung entlang des Vektors (`Basis × velocity`), Verblassen auf den
  letzten 0,3 s, **Aufprall auf Boden (y ≤ 0,03) → kleiner Blut-Decal**, kein
  Körper, keine GC-Spitzen (Ring-Buffer).
- Einsatz: Treffer ≥ 25 (3–6 Streaks), Abtrennung (8), Kopfschuss (10 himmelwärts),
  Explosion (14, breiter Kegel), Wand-Splats (2 Split-Tropfen).
- Warum CPU statt GPU: Directional-Stretching unmöglich mit stock
  ParticleProcessMaterial (Billboards, keine velocity-Orientierung ohne
  Custom-Shader); 48 Ballistik-Matrizen pro Frame sind vernachlässigbar.
  HL2/„blood spurt“-Leseart, deterministisch, headless testbar.

### B. Splatter-Ringe (1 MultiMesh, 1 Draw Call)
- `MAX_RINGS = 8` Quads mit Laufzeit-Textur (64²): Annulus mit innerer Kante
  smoothstep 0,38→0,52 → weich, Zackenrand via `sin(7θ)+sin(22d)`-Modulation,
  radialer Ausläufer bis r=1,0.
- `spawn_ring(pos, normal, size)` — orientiert wie Decals, z-Offset 0,022,
  Zufalls-Roll. Automatisch in `spawn_wall_splat()` (jeder Wand-Splat bekommt
  einen Ring + 2 Streaks). HL2-"Impact ring"-Wirkung.

### C. Knochen-Gibs (neue Chunk-Arten)
- `rib` (Torus 0,075/0,105), `pelvis` (Box 0,22), `skull` (Sphere 0,105),
  `spine` (Cylinder 0,035/0,042) — Laufzeit-Meshes, 1 Bone-Material
  (`MatLib.get_mat("bone")`), **keine Fleisch-Caps**, Massen 0,8/3,5/2,4/1,6.
- Pool MAX_CHUNKS 20→24. Einsatz: **Explosionen** (2 Rippen + Wirbel + Becken,
  Impuls radial, ab 40 Schaden), **Kopfschuss** (Schädel-Gib + Splitter).
- Zähler: `get_chunks_spawned()` (Tests/HUD).

### D. Sichtbare Knochen an Wunden (nicht-tödlich)
- `GLBHumanoidRig.add_bone_stub(local_pos, world_dir)` — prozeduraler
  konischer Zylinder (0,009/0,017, h=0,085), bone-Material, 20–35°-Tilt,
  parentet am nächstgelegenen Knochen-Attachment (wie Wund-Discs).
  Zähler `get_bone_stub_count()/get_bone_stubs_spawned()`; `clear_wounds()`
  räumt Stubs auf (Respawn-sicher). Prozedurales Rig: No-op (Wund-Shader-Pfad).
- Verdrahtung: schwere Treffer ≥ 55 Schaden **ohne Abtrennung** → 1 Stub +
  2 Organ-Chunks (`spawn_guts`). Wund-Discs (P53) zeigen die Öffnung, der
  Stub zeigt den Knochen — HL2/S.T.A.L.K.E.R.-Lesbarkeit.

### E. Sterbeanimationen — Settle-Phase (beide Rigs)
- `_death_t` läuft jetzt bis **1,35** (statt 1,0). Zwei neue Phasen:
  - **Auskling-Wippe** (`s=0..1`): `sin(s·π)·0,10·(1−s)` entlang der
    Fall-Achse — Körper "schlägt auf" und federt ab (0,10 rad, gedämpft).
  - **Kopf-Loll** (`s·0,22`): Kopf sinkt nach dem Fall nach vorn.
- **Arm-Versatz**: rechte Seite flailt 0,9 rad versetzt zur linken
  (`flail_r`) — symmetrisches "Marionetten-Flattern“ war zu steif.
- **headshot**: zusätzlich Torso-Twist `rotation.y = 0,38·t·dir_sign`
  + Körper-Gegen-Roll; **forward**: Rückenstreckung; **slump**: Sink-Bogen
  mit Settle-Anteil; **back**: Knieknick + Settle (wie gehabt, erweitert).
- Posen-Endstand identisch gehalten (falls Clip-/Pose-Tests greifen).

### F. Budget-Erweiterungen
- `MAX_GUTS` 10→14, `MAX_SHARDS` 16→24, `MAX_CHUNKS` 20→24.
- +1 MultiMesh (48 Streaks) +1 MultiMesh (8 Ringe) = **+2 Draw Calls**.
- Alle Pools Ring-Buffer; kein `queue_free` im Hot-Path; LOD-Disziplin unverändert.

## 3) Tests / Abnahme

`phase65_test` (Slice f):
- (A) Streak-Spawn/Zähler/aktive Anzahl; Ballistik tickt.
- (B) Wand-Splat → Splatter-Ring (+1 Ring beim Spawn).
- (C) Knochen-Gibs (rib/pelvis/spine/skull) spawnen; Explosionspfad
  (type=explosion, ≥40) erzeugt ≥ 4 Gibs über `apply_damage`.
- (D) Schwere Treffer ≥55 ohne Abtrennung → Knochen-Stub am GLB-Rig.
- (E) Kopfschuss → Skull-Gib + `death_style_pref == "headshot"`.
- (F) Settle-Animation läuft zu `_death_t ≥ 1.3` und `_dying == false`.
- (G) Budgets: 48 Streaks / 8 Ringe / 24 Chunks / 14 Guts / 24 Shards;
  Decals/Pools unverändert (150/24).

## 4) Grenzen (ehrlich)

1. **Kein Blood-Sheet/Decal-Spray auf Körpern selbst** — Körper sind
   Skin-Mesh shared material; Blutflecken am Körper nur via Wund-Discs (P53).
2. **Streak-Aufprall = Boden (y=0,03)**, Dach-/Trümmer-Höhen nicht berücksichtigt
   (vereinfacht; Decal unter der geschätzten Höhe ist vertretbar).
3. **Settle-Bounce ist kinematisch** (keine echte Boden-Kollision des Ragdolls —
   GLB-Ragdoll schaltet erst bei LOD/Seitenlage ein).
4. **Kopfschuss-Gib** spawnt Schädel + Splitter, aber kein Gesichts-Mesh-Detail
   (GLB-Teil wird bereits via `extract_part` abgetrennt).
5. **Feel = Spieltest** (Spray-Menge, Treffer-Wucht) — Nutzerabnahme.
6. Organ-Chunks beim nicht-tödlichen Treffer sind maximal 2 (Budget),
   kein "Eingeweide-Schleppen" (nicht HL2-kanonisch ohne Physik-Anhänger).

## 5) Offene Punkte / nächste Schritte

- CI-Lauf dieses Commits (Slice f) abwarten; README-Status aktualisieren.
- HL2-Grafik-Audit als eigenes Phase 66 (Glow/SSAO/Fog/Anisotropie/Sky,
  iGPU-Gesetz; verbleibende Shader-GLSL-Prüfung).
- Ggf. PR nach `main` nach grünem Lauf + explizitem User-OK.
