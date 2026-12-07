# Phase 59 — Spieler-Tod-Dismemberment (P56-Lücke schließen)

**Stand:** 2026-12-07 · **CI:** Run **47735196875** (success, alle Slices inkl. `phase59_test`)

## Ausgangslage
Seit Phase 55 konnten NPCs abgetrennt werden (`_sever_limb`); der Spieler starb in Phase 56
mit Physik-Ragdoll, aber **ohne** Dismemberment — die P56-Doku nannte das als Grenze.

## Umsetzung (Spieler = gleiche Behandlung wie NPCs)
`player_controller._try_sever_limb(hit_pos, dir, amount, can_dismember)`:
- Schwellen wie NPC: `can_dismember` und `amount >= 35.0`.
- Nächster abtrennbarer Bone < 0,45 m (`SEVER_LIMBS`: head/arm/forearm/thigh/shin).
- `rig.sever(limb)` → Skalen-0-Hide + Stumpf-Cap (Phase 55/HumanoidRig-Infrastruktur).
- GLB-Pfad: `extract_part(limb)` → `Gore.spawn_part(...)` (echtes, starr gebackenes
  Mesh-Teil als RigidBody3D, Impuls dir*5 + UP*3, Mass-Hints wie NPC);
  Fallback `Gore.spawn_chunk`.
- Bursts (arteriell/mist/blood), `rig.add_wound`, Knochen-Splitter bei Kopf, Guts sonst, Shake 0,35.
- **Kopf-Abtrennung erzwingt den Tod** (health = 0 → Death-Flow aus P56).
- Respawn stellt via `rig.reset_bind_pose()` (P56) alles wieder her — `_severed`-Clear,
  Skalen-1, Caps gefree't.

## Ehrliche Grenzen
- Spieler-Treffer > 35 mit Dismember-Flag werden von allen Waffen durchgereicht, die
  `can_dismember=true` setzen (Explosionen/Granaten-Naht); viele Bullet-Pfade setzen es nicht
  (unverändert).
- Headless prüft nur Mechanismen, kein Finishing-Feel.

## Regressionstest `tests/phase59_test.gd` (Slice f)
(A) Arm-Sever (amount 40): `is_severed("arm_l")`, Pool `get_parts_spawned()` +1, Spieler lebt (HP 60).
(B) Kopf-Sever (amount 200): `is_severed("head")`, erzwingt Tod (Death-Flow, Ragdoll).
(C) Auto-Respawn (2 s): Abtrennungen weg, Health 100.
CI-Historie: 47734782857 rot (AddChild-Busy im Test `_ready`) → 9c82b5d (Test-Fix) → 47735196875 grün.
