# Phase 53 — Gesichter, Gore, HL2-Grafik (Research + Maßnahmenplan)

Stand: 2026-12-07 · Branch `arena/d40fa17d-aggro-berlin` · Vorgänger: Phase 52 (CC0-Modellbibliothek, Merged PR #3)

Ziel: (1) animierte Gesichter, (2) übertriebene, aber glaubwürdige Gore wie in Actionfilmen
(Blutspritzer, Gibs, Sterbeanimationen, sichtbare Knochen/Eingeweide), (3) Grafik
systematisch mindestens auf Half-Life-2-Niveau — unter **iGPU-Gesetz** (kein GI/SSAO/SSR/
Volumetrisches, MSAA 2x, 720p, GL Compatibility).

## 1) Gesichter animieren — was ist möglich, was nicht

### Befund in unseren GLBs (Scitizia, CC0)

Alle 22 `*_h01…` (Polizei) und Zivilisten-GLBs tragen **genau 4 Morph-Targets**
(verifiziert per GLB-Chunk-Parse, Ziel-Namen aus `extras.targetNames`):

| targetNames | Bedeutung (PT) | Nutzung |
|---|---|---|
| `boca` | Mund | Schmerzschrei, Reden, offener Todesmund |
| `sorriso` | Lächeln | Jubel (torcer/comemorar), freundlich |
| `sobrancelha` | Augenbrauen | Angst/Halb-Zuwendung (+boca = Schrei) |
| `franze` | Stirn/Fangen (frown) | Schmerz, Wut, Todesgrimasse |

Keine Augenlider-/Augapfel-Blendshapes, keine Jaw-Bones. Skelett: 19 Knoten
(`Cabeca`, `Pescoco`, 10 Humanoid-Bones + Root). Animationsclips: parado, andar,
correr, pular, sentar, apontar, empurrar, acenar, comemorar, torcer (je 10).

### Bewertung der Optionen

1. **Blendshapes der vorhandenen GLBs (gewählt).** Godot importiert Morph-Targets
   automatisch als Blend Shapes am MeshInstance3D; via
   `find_blend_shape_by_name()` + `set_blend_shape_value()` steuerbar. Kein
   Neues Asset, iGPU-neutral (ein paar Vertex-Morphen auf 1 Mesh), kein
   Shader-Risiko. Quellen: Godot-Docs zu MeshInstance3D-Blendshapes
   ([Meshes & Materials – Blend Shapes](https://mintlify.wiki/godotengine/godot/3d/meshes-and-materials),
   [Godot-Forum – set_blend_shape_value-Semantik](https://forum.godotengine.org/t/how-to-change-blend-shape-blend-key-value-with-slider/104002)).
2. **Knochen-basierte Mimik (Zusatz, sparsam).** `Cabeca`-Bone via
   `Skeleton3D.set_bone_pose_rotation()` — nur für **Head-Snap/Death-Loll**
   (Clips pausieren im Tod; kein Konflikt mit dem AnimationPlayer). Volles
   Jaw-/Cheek-Rigging existiert nicht → nicht möglich.
3. **Texturen wechseln (Augenlid/Mund-Cutouts).** Abgelehnt: bricht das
   Surface-/Material-Modell (SkinLib teilt Materialien!) und bringt Per-Character-
   Texturen mit.
4. **Quaternius Universal Animation Library (CC0)** — 120+ Clips inkl. Death,
   "compatible with Godot" ([Quaternius](https://quaternius.com/packs/universalanimationlibrary.html),
   [itch.io](https://quaternius.itch.io/universal-animation-library)). **Nicht verwendet:**
   erfordert Retargeting auf das Scitizia-19-Bone-Rig (portugiesische Bone-Namen,
   anderes Hierarchie-Layout); Headless-CI kann Retarget-Qualität nicht verifizieren;
   die Scitizia-Clips decken Lokomotion/Emotes bereits ab, und prozedurale Death-
   anims sind gewollt (siehe §4). Als spätere Stufe dokumentiert, falls Death-Clips
   gewünscht werden (CC0, kein Attribution nötig).
5. **Mixamo.** Ausgeschlossen: kein CC0, Redistribution in einem öffentlichen
   GitHub-Repo lizenzrechtlich heikel.
6. **SANGUINE Blood&Gore VFX (itch.io, kommerziell nutzbar)** — beeindruckende
   Sprite-Sheets (57 Effekte, Godot-4-ready, [Seite](https://godboyhappy.itch.io/sanguine-hd-blood-gore-vfx)).
   **Nicht verwendet:** Nutzer hat prozedurale Blut-Methoden ausdrücklich erlaubt
   ("Blutspritzer ruhig prozedural") → keine neuen binären Assets nötig; unsere
   GPU-Partikel + Decal-Ring-Buffer sind weicher (echte 3D-Tropfen statt Billboards)
   und bleiben im Budget. Sanguines Aufbau-Prinzipien (Spurts in Angriffsrichtung,
   Spritzer die bleiben, Poolläufe, Knochen-Splitter) werden 1:1 nachgebaut.

### Geplante Expression-Sets (4 Blendshapes ⇒ kombinatorisch)

`boca` (m), `sorriso` (s), `sobrancelha` (b), `franze` (f)

| Expression | Werte | Auslöser |
|---|---|---|
| neutral | — | Spawn/Reset |
| smile | s 1.0 | torcer/comemorar-Emotes, Respawn-Freude |
| yell | m 1.0, b 0.75 | Panik-Schrei (P40), Polizeiangriff |
| pain | f 1.0, m 0.6 | Treffer ≥ 45 |
| wince | f 0.8, b 0.6, m 0.2 | Treffer ≥ 10 |
| fear | b 1.0, m 0.7, f 0.35 | Gesundheit ≤ 35 %, PANIK-State |
| anger | f 0.9, b 0.2 | Cop-ANGRIFF |
| dead | m 0.75, f 0.4 | Tod (offener Mund, Grimasse) |

Technisch: `FaceDriver`-Zustand direkt im `GLBHumanoidRig` (kein Extra-Knoten):
Preset als Ziel-Map, 10-Hz-Lerp, `face_pulse()` (aufschlagende Amplitude mit
Abklingzeit) obendrauf für kurze Schmerzensausbrüche, Talk-Loop
(`boca = 0.3+0.3·sin(t·11)+0.15·sin(t·17)`) für Idle-Gespräche in NpcAI.
**Entscheidung:** prozedural, deterministisch, komplett headless testbar
(`get_face_weight()` für Tests). HumanoidRig (prozedural) bekommt No-op-API
(Aufrufer kompatibel).

### Grenzen (ehrlich dokumentiert)

* Kein Blinken (keine Lid-Blendshapes). Augen wirken statisch — bei 22 Modellen
  akzeptiert, kein Material-Eingriff.
* NpcDummy direkt (ohne NpcAI) zeigt Gesicht nur über Schaden/Tod, nicht über
  PANIK/ANGRIFF (State-Machine liegt in NpcAI).
* Blendshape-Import muss pro Instanz gesucht werden (`find_blend_shape_by_name`
  kann je Mesh mehrere Instanzen haben) — gecached beim `setup()`.

## 2) Gore — systematisch mehr Actionfilm, aber kohärent

Ausgangslage (nach P35/P37/P52): Blut-Decals (1 MultiMesh, 150 Ring, variierte
Rotation/Größe/Farbe), Blutpfützen bei Tod, GPU-Partikel (Blut/Funken/Rauch,
gepoolt, 1-Shot), Gliedmaßen-Chunks (8 Kinds, Pool 20, Flesh-/Bone-Caps),
Stumpf-Caps bei Abtrennung, Ragdoll-Pool (25, LOD), `start_death_fall` (Pose).

Lücken vs. Actionfilm: (a) Blut spritzt nur als 32er-Kegel — kein arterieller
Spritzstrahl, (b) kein Blutnebel, (c) tropfende Opfer hinterlassen keine Spur,
(d) Innereien/Knochen-Splitter fehlen, (e) Sterbeanimationen identisch für alle,
(f) Stumpf wirkt "aufgeräumt" (Cap ohne Gefäß-Relief).

### Maßnahmen (alle prozedural, alles gepoolt)

1. **Arterien-Spritzer** (`arterial` Emitter, 4 Pools à 56 Partikel): enger
   Kegel (20°), 3.5–7.5 m/s, Lebensdauer 0.85 s, stärkere Gravitation (−12),
   dunklere Tropfen (`#4a0505` → `#1a0000`). Einsatz: Treffer ≥ 40, Abtrennung,
   Kopfschuss (doppelt + nach oben), Explosion.
2. **Blutnebel** (`mist` Emitter, 3 Pools à 40): 60°-Spread, 0.8–2.2 m/s,
   Alpha-arm, 0.7 s — Feuchte-/Explosionswolken, HL2-„Blood mist“.
3. **Tropfer-System** (`register_bleeder`): verwundetes NPC (≥ 1 Wunde) max.
   8 Bleeder gleichzeitig à 3 s; alle 0.4 s ein kleiner Blut-Decal unter den
   Füßen (Pool 6 Tropfen). Endlos-Schlamm ohne Pool-Explosion, Ring-Reuse.
4. **Eingeweide-Chunks** (`spawn_guts`, Pool 10): plattgedrückte Kugeln
   (SphereMesh skaliert), 3 Organfarben (maroon/olive/dark maroon, roughness .4,
   klare Glanz-Highlights), Radius ~7–9 cm, Physik (Masse .6), 1 g Schmier-Decal
   beim Aufprall optional (nicht implementiert — Scope).
5. **Knochen-Splitter** (`spawn_bone_shards`, Pool 16): Tetraeder (SurfaceTool),
   knochenweiß, ~4.5 cm, Masse .15 — Kopfschuss/Explosion.
6. **Stumpf-Veredelung** (`Gore.expose_guts`): beim Abtrennen zusätzlich
   (i) 2 Knochen-Spikes (CylinderMesh, MatLib bone), (ii) dunkle Gefäßscheibe
   (CircleMesh + Laufzeit-Textur "gutbed": sinusförmige dunkle Rot/Schwarz-Blobs,
   keine Datei), (iii) 2–4 Organchunks mit Impuls. HL2-„Open Wound“-Leseart.
7. **Kopfschuss**: `_sever_limb("head")` → Kopf-Chunk + arterieller Springbrunnen
   (2× arterial) + 6 Knochen-Splitter + Gesicht `dead` + Kopf-Snap-Back-Animation.
8. **Sterbeanimationen (4 Varianten, deterministisch aus Sache)** — Base-Klasse
   `HumanoidRig._update_death_fall(t, style)` mit geteilten Teilen:
   * `back` — klassischer Sturz nach hinten + Arm-Flattern (sin-Abkling-Flattern
     auf den Arm-Pivots/Bones), Kopf weggerissen nach hinten. (Default Ram/Explosion)
   * `forward` — Gesicht-voran (rotation.x positiv), Arme vorgestreckt. (Treffer ≥ 35)
   * `slump` — Knie knicken (Ober-/Unterschenkel-Pivots), Körper sinkt 0.9 m,
     Rücken rundet. (leichte Treffer < 20, Verbluten)
   * `headshot` — wie `back` + Kopf-Pitch −0.9 (Kinn zur Brust-Weg-Snap) +
     Torso-Twist leicht. (Kopf-Abtrennung)
   GLB-Rig: Rotationen direkt auf Skelett-Knochen (`Cabeca`, Braco_E/D, Coxa_E/D,
   Canela_E/D) via `Skeleton3D.set_bone_pose_rotation`, Bind-Pose beim `setup()`
   gecached (Clips im Tod pausiert). Prozedurales Rig: gleiche Varianten auf den
   Anim-Pivots.
9. **Blutfontänen-Regel**: `apply_damage` mit `amount ≥ 40` oder
   `can_dismember` → `burst_arterial` statt `burst_blood`; Torso-Trofpos ≥ 35 →
   zusätzlich `spawn_guts(pos, 2)`.
10. **Decal-Disziplin**: alle neuen Markierungen nutzen den vorhandenen
    Ring-Buffer (1 MultiMesh, 1 Draw Call); Wand-Blutspritzer = größere `size`
    (1.3–1.6) mit dunklerer Tint (0.32) — HL2-Wanddekor.

Budget: +4 Arterial- +3 Mist-Emitter (1-Shot, 30 Hz), +10 Guts, +16 Shards,
+2 OmniLight3D (Muzzle, siehe §3), +1 Bullet-Decal-MM (64) — Draw Calls +1
(Bullet-Decals), Partikel bleiben GPU. iGPU-sicher.

## 3) HL2-Grafik — systematische Anpassung unter iGPU-Gesetz

Source-Signaturen (Valve: "Radiosity Normal Mapping", Phong mit Fresnel-Rim,
HDR+Bloom, Decals, Nebel am Horizont, entsättigter City-17-Look —
[Shading in Source](https://advances.realtimerendering.com/s2006/Chapter7-Shading_in_Valve's_Source_Engine.pdf),
[Source Engine Features](https://developer.valvesoftware.com/wiki/Source_Engine_Features),
[Phong materials](https://developer.valvesoftware.com/wiki/Phong_materials),
[HL2 20th Anniversary – HDR/Fog/Sky-Tuning](https://store.steampowered.com/news/app/220/view/6633333780228604001))
→ Übersetzung in unser StandardMaterial3D+Compatibility (kein neues Licht,
kein GI):

| HL2-Element | Umsetzung (iGPU-sicher) |
|---|---|
| Radiosity/Lightmaps (gebaked) | vorhandene AO-Maps (Holz/Beton) + Vertex-AO-Fallback — kein Echtzeit-GI |
| Phong/Fresnel-Rim auf Alyx-Gesicht | PBR metallic-roughness, Rim-Akzent nur via Bloom (kein Custom-Shader auf iGPU) |
| HDR + Bloom | `glow_enabled` bleibt; Schwelle 1.15→1.05, Intensität 0.18→0.25 (nur >1.05-Emission; Lampen/Fenster/Mündungsfeuer) |
| Dichter Fog-Horizont | bereits vorhanden (Aerial 0.6 open world / 0.3 Safehouse) — bleibt, Warmtönung der 6.5/19.5-Keys unverändert |
| Decals überall | **Bullet-Hole-Decals neu** (Laufzeit-Textur: dunkler Loch-Kern + 5–6 Splitter-Sprenkel + schwach gerösteter Rand, 64er Ring-Buffer, 1 MM) + Wand-Blutspritzer vergrößert |
| Halbrundes Sun-Bloom | `sun_angle_max 8.0/curve 0.06` bleibt (P34) |
| Color Correction | saturation 1.06→1.10, contrast 1.08→1.12 (City-17-Kühle, Filmic) |
| Mündungsfeuer-Licht | **OmniLight-Pool (2)** ohne Schatten, 0.07 s, Warm (#ffd6a0), Reichweite 3.5 m, nur Emission >Schwelle sichtbar — HL2-„the world lights up when you fire“ |
| Schatten | 2 Cascades / 2048² (bleibt) |

**Bewusst ausgeschlossen (iGPU):** SSAO/SSIL/SDFGI (bleiben `false`), Clearcoat
(Kostenschub ohne erkennbaren iGPU-Gewinn bei 720p), Volumetric Fog, Custom
Rim-Shader. **Bekannte Restschuld:** statische GLB-Requisiten tragen kein
gebackenes AO — stattdessen AO-Maps wo PBR vorhanden; kein Lightmap-Baker
(headless-tauglich nein; dokumentiert).

## 4) Umsetzung / Dateien

* `scripts/gore/gore.gd` — Emitter-Profile (arterial/mist), Bleeder-System,
  Guts + Shards (Pools), `expose_guts()`, Bullet-Decal-MM, `flash_muzzle`,
  `spawn_wall_splat`, Zerlegungs-/Spur-Getter für Tests.
* `scripts/npc/humanoid_rig.gd` + `glb_humanoid_rig.gd` — Face-API (No-op bzw.
  GLB-Implementierung), Death-Styles, `set_bone_pose`-Helfer, Bind-Cache.
* `scripts/npc/npc_dummy.gd` — Damage→Face, Tod→dead-Face, Kopfschuss-Sequenz,
  Bleeder registrieren/beenden, Death-Style-Ableitung.
* `scripts/npc/npc_ai.gd` — PANIK→fear, ANGRIFF(Cop)→anger, Idle-Talk-Timer.
* `scripts/player/weapon_system.gd` — Muzzle-Flash + Bullet-Decal bei
  Welt-Treffern (nicht an NPCs).
* `scripts/world/day_night.gd`, `safehouse_builder.gd`, `world.gd` —
  HL2-Tuning (Glow/Saturation/Contrast/Nebelfarben).
* `tests/phase54_test.gd` — Face, Gore-Systeme, HL2-Environment, iGPU-Checks.
* CI (`headless-tests.yml`): `phase54_test` in Slice f.

## 5) Tests / Abnahme

Phase-54-Checks: Face-API vorhanden; `smile`-Preset setzt `sorriso ≈ 1` in
`_face_current`; `face_pulse("pain")` auf- und abklingend; Talk-Loop oszilliert
`boca`; Death-Style `slump/forward/headshot/back` je Bedingung; `get_guts_spawned`,
`get_shards_spawned`, `get_bleeder_count` > 0 nach simulierten Treffern;
Bullet-Decal-Zähler inkrementiert; Explosion-/Muzzle-API vorhanden; World-Env
(Glow an, Schwelle ≤ 1.1, Fog aerial ≥ 0.5, Adjustment saturation ≥ 1.05,
SSAO/SDFGI `false`); Systeme intakt; iGPU-Gesetz grün.

Bekannte Lücken (akzeptiert): kein Blinken; Talk nur über NpcAI (nicht nackte
Dummies); AO nur wo PBR vorhanden; keine echten Organ-Kollisionen (Deko-Chunks).
