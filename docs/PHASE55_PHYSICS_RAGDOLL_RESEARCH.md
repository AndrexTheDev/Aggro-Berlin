# Phase 55 — Physik & Ragdoll für ALLE NPCs

**Datum:** 2026-12-07 · **Branch:** `arena/d40fa17d-aggro-berlin` · **CI-Run:** 47730825556 (alle Slices grün, inkl. `phase55_test` und der Backlogs phase35–41/53/54)
**Anlass:** Nutzerwunsch „Alle NPCs und deren Einzelteile müssen Physik und Ragdoll-Physik besitzen."

## Ausgangslage (ehrliche Bestandsaufnahme)

| | Prozedurales Rig (HumanoidRig) | GLB-Rig (GLBHumanoidRig, Standard seit P52) |
|---|---|---|
| Tod ≤ 25 m | 10-Body-Ragdoll (Boxen, sichtbar), LOD-LOD Bone-Anim > 25 m | **nur Bone-Pose-Animation — null Physik** |
| Tod > 25 m | Bone-Animation (Fallback) | Bone-Animation |
| Abgetrennte Teile | Pool-RigidBody3D mit prozeduralem Teil-Mesh (`HumanoidRig.get_limb_mesh`) — **physikalisch**, Optik = Standard-Teil | Pool-RigidBody3D — **physikalisch**, Optik = Standard-Teil statt echtem Modell |
| Skelett-Drive | — | — |

Konkret: GLB-Leiche war `rig.visible=true`, `start_death_fall()` schrieb lokale Bone-Rotationen,
der Skinned-Mesh blieb im starren Fall stehen. Kein Knochen trug einen Collider, kein Teil
eines echten Modells existierte als physikalisches Objekt.

## Ziel & Scope (mit Nutzer abgestimmt)

1. **Scope „Tod/Abtrennung"**: Physik für Leichen und abgetrennte Teile; lebende NPCs bleiben
   CharacterBody3D (iGPU-Gesetz, Tests unverändert gültig).
2. **GLB-Ragdoll = Skelett-Drive**: die 10 RigidBody3D des gepoolten Ragdolls treiben das
   echte Skeleton3D per `Skeleton3D.set_bone_global_pose_override()` (persistent, amount=1.0).
   Das CC0-Modell bleibt **durchgehend sichtbar** — kein Mesh-Wechsel, kein Pop, keine doppelten Gewichte.
3. **Abgetrennte GLB-Teile = echtes Mesh**: Vertex-Partition nach Nachfahren-Gewicht, eingefroren
   in die Welt-Pose zum Trefferzeitpunkt, als eigenständiges RigidBody3D mit AABB-Collider.

## Implementierung

### 1) Skelett-Drive (`scripts/npc/ragdoll.gd`)

* Modus-Flag `_mode` (0 = prozedural, unverändert; 1 = GLB-Skelett-Drive).
* `sync_from_rig()` erkennt `rig.is_glb()`, liest `Skeleton3D`, baut das Drive-Mapping:
  je Skelett-Knochen der besitzende Body (Nachfahren des Mapping-Knochens, sonst Body 0
  = Becken/„Coluna"-Anker für Wurzelknochen wie Quadril) plus Ruhe-Posen
  (`get_bone_global_rest`).
* Pro Physikframe: `p = skel_inv * body_world` je Body; Override je Knochen:
  `override = p[owner] * rest[owner_bone]⁻¹ * rest[i]` (FK-Delta-Komposition,
  19 Knochen abgedeckt, Einheiten skelett-lokal — konsistent mit
  `set_bone_global_pose_override`, dessen Pose-Parameter skelett-lokal ist).
* Knochen ohne Body-Mapping (Peito, Pescoco, Ombro/Schulterblätter, Quadril, Hände/Füße)
  folgen dem nächst-Mapping-Kind über dieselbe Delta-Komposition starr.
* Bodies unsichtbar (`Mesh`-Kinder aus), keine Doppel-Renderings; GLB-Rig bleibt sichtbar.
* LOD nah→fern: Bodies einfrieren, **Overrides bleiben persistent gesetzt** — die
  Skelett-Pose bleibt exakt eingefroren (kein Pop), Anim-Clips sind pausiert.
  Wiedereinstieg nah: Re-Sync aus der eingefrorenen Pose (Attachments liefern gültige
  Welt-Transforms), Physics startet dort weiter.
* Prozedurales Rig: Verhalten unverändert (copy_to_rig / sichtbare Boxen / phase2 unangetastet).

### 2) Respawn (`glb_humanoid_rig.gd`)

* `reset_bind_pose()` ruft jetzt zusätzlich `_skeleton.clear_bones_global_pose_override()` —
  die Persistenz-Overrides werden gelöst, Idle-Clip steuert wieder (mit Pose-Reset, Schuppen
  und Gesicht „neutral").

### 3) Abtrennung mit echtem Mesh (`GLBHumanoidRig.extract_part`)

* Nachfahren-Menge des abgetrennten Knochens (inkl. Self; `get_bone_parent`-Abstieg, 19 Knochen, O(n²) trivial).
* Je Vertex: Summe der Gewichte auf Nachfahren-Knochen ≥ 0.5 → behalten; Skinning an der
  AKTUELLEN Pose (`get_bone_global_pose`, nicht Ruhe!), bake in Knochen-lokale Koordinaten
  (Teil-Body-Ursprung = Gelenk, Body-Rotation = Knochen-Welt-Rotation).
* Flächen mit ausschließlich behaltenen Ecken übernehmen; Material geklont mit `CULL_DISABLED`
  (offene Schnittkante bleibt von beiden Seiten sichtbar); UVs/Normalen übernommen
  (Normalen über die gewichteten Rotations-Matrizen, orthonormalisiert).
* Rückgabe: `mesh`, `aabb_c/aabb_s` (Box-Collider relativ zum Gelenk), `xf` (Welt-Pose).
* Fallback bei Fehler: bisheriger prozeduraler Chunk-Pool (`Gore.spawn_chunk`) — nie stumm.

### 4) Gore-Pool (`scripts/gore/gore.gd`)

* `_parts: Array[RigidBody3D]`, Pool 12 (Ring-Reuse, wie Chunks), `physics_material_override`
  flesh, `collision_layer=4`, `mask=1`, can_sleep, Dämpfungen 0.15/0.45, AABB-Box-Collider.
* `spawn_part(part, impulse, mass)`; Zähler `get_parts_spawned()`.
* NPC-Abtrennung (`NpcDummy._sever_limb`): GLB → `extract_part` + `spawn_part`,
  sonst unverändert `spawn_chunk`.
* Todesablauf (`NpcDummy.die`): GLB-Rig pausiert den Anim-Clip sofort; LOD-nah erwirbt
  `_ragdoll` wie beim prozeduralen Rig (Impuls über `apply_impulse_at` wie gehabt);
  `_rig.visible` bleibt `true`; kein `start_death_fall` (Drive ersetzt es).
* LOD-fern (> 25 m): Bone-Anim wie gehabt (kostenloses Verhalten für neue Ferntode).

### 5) `NpcDummy._sever_limb`

GLB-Zweig VOR dem Chunk-Fallback; `GLBHumanoidRig`-Cast defensiv.

## Verifikation

* **Headless-Test `tests/phase55_test.gd`** (neu, Slice f):
  (A) GLB-NPC-Leiche in Nähe: Ragdoll erworben + aktiv, Rig sichtbar, Body bewegt sich
      (>2 cm nach 500-Schaden-Tod), **Kopf-Knochen folgt dem Kopf-Body** (<8 cm),
      Near-NPC rotiert 2.1 rad (Deckt Knochenraum-Fehler auf);
  (B) LOD-Kette nah→fern→nah: Ferntod ohne Ragdoll, Wiedereinstieg nah;
  (C) Abtrennung linker Arm: `is_severed`, `Gore.get_parts_spawned() ≥ 1`, Teil-Mesh
      ≥1 Fläche & >10 Vertices, Collider >0.05;
  (D) Respawn: `clear_bones_global_pose_override` wirkt (Kopf nahe Ruhe-Pose),
      Ragdoll freigegeben, Rig sichtbar.
* **CI grün:** Run **47730825556** (2026-12-07): audit/validate/phase15_probe/perf_probe ✓,
  Slice a–e ✓, Slice f ✓ (inkl. P55, P53, P54, Canary). Keine bestehenden Tests gebrochen
  (P2 proc-Ragdoll-LOD, P53 GLB-Leiche-sichtbar, P54 Gesichter).
* API-Vertrag verifiziert gegen 4.7.2-XML-Doku (Mesh/ArrayMesh, Skeleton3D:
  `set_bone_global_pose_override`, `get_bone_global_rest`, `clear_bones_global_pose_override`).
* Vorab Fehlerklassen analytisch geprüft: `:=`-Inferenz auf Variant (2 Fundstellen → gefixt),
  ArrayMesh-Blende-Shape-Methoden, Material-`.duplicate()`-Typisierung.

## ehrliche Grenzen / Risiken

* **Schnittkante offen**: Vertex-Partition ≫ planare Schnittebene → jagged Edge, von
  Cap-Meshes (Stumpf) und CULL_DISABLED-Material optisch abgefangen; kein Volumen-Capping.
* **Skinned-Mesh-Bakedrifft** normal: Finger/Zehennägel folgen starr dem nächsten
  Mapping-Knochen (keine eigene Gewichte), Schweißnähte bleiben texturkonsistent.
* **Transform-Frame**: Override skelett-lokal (dokumentiert); Test (A) prüft
  Knochen↔Body-Abstand <8 cm nach Tod.
* **Ragdoll-Pool 25** (unverändert): GLB-Leichen konkurrieren mit prozeduralen um Poolplätze —
  ok bei ≤25; bei Erschöpfung Fallback = ferne Bone-Anim (kein Crash).
* **Jolt**: Generic6DOFJoint3D ohne Winkeldämpfung (wie vorher) — Körper dämpfen über
  angular_damp; Self-Collision weiterhin aus (mask=1).
* **Partikel/Wunden unverändert**; prozedurale Rigs unverändert (keine API-Änderung).

## Δ Budget

* 0 neue Assets, 0 neue Lichter/Partikel; 0 Draw Calls im Leerlauf (Overrides = CPU-Matrix
  einmal pro Physik-Frame je Knochen, 19× — <0.05 ms).
* RAM: 1 ArrayMesh je Abtrennung (transient, Ring-Reuse → max 12 živ), +1 Pool à 12 Bodies
  (~0). iGPU-Gesetz unangetastet.
