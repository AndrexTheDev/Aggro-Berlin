# Phase 56 — Spielertod = physikalisches Leichen-Event (GTA-Wasted)

**Stand:** 2026-12-07 · **Branch:** `arena/d40fa17d-aggro-berlin` · **CI:** Run **47732956773** (success, alle Slices inkl. `phase56_test` in Slice f)

## Ausgangslage

Nach Phase 55 (Ragdoll für alle NPCs) blieb der Spieler der einzige „körperlose“ Tote:

- `player_controller.apply_damage()` setzte bei 0 HP lediglich `_player_dead = true`, einen
  2-Sekunden-`_respawn_timer` und den Hint „Ausgeschaltet — Respawn …“.
- Der Spielerkörper blieb bis zum Respawn statisch/steif stehen; kein Body-Wechsel, kein
  Physik-Fall, kein Bild des eigenen Leichen-Moments (GTA5/III: „WASTED“ in Third-Person).
- Selbst die „Wasted“-Kameraexistenz fehlte — der Spieler musste im Ego sehen, wie der
  Respawn-Text erschien.

## Design

1. **Death-Trigger in `apply_damage()`** — der 0-HP-Pfad ruft jetzt `_enter_death(dir, hit_pos)`
   auf; alle übrigen Schadens-/Flinch-Pfad-Semantiken bleiben unverändert.
2. **Death-Cam** — `cam_mode` wird erzwungen auf `THIRD_PERSON` (mit `_apply_cam_mode()`, springt
   automatisch `_camera.spring_length`/`_apply_cam_mode` wie beim normalen Toggle) und in
   `_pre_death_cam_mode` gemerkt; Respawn stellt den vorherigen Modus wieder her.
3. **Physikalischer Leichen-Ragdoll** — der GLB-Menschenrig des Spielers (`BodyMesh.get_rig()`)
   wird pausiert, und ein Ragdoll aus dem Gore-Pool (`Gore.acquire_ragdoll()`) wird auf den Rig
   synchronisiert und aktiviert — exakt der GLB-Skelett-Drive-Pfad aus Phase 55, mit denselben
   FK-Delta-Pose-Overrides. Hit-Impuls `dir * 6.0 + Vector3.UP * 2.5` am Trefferpunkt.
   Bei Pool-Leere: Fallback auf `rig.start_death_fall(...)` (Pose-Animation, niemand bleibt steif).
4. **Gore/Blut** — `Gore.spawn_blood_pool()` an der Todesstelle + `Game.add_shake(0.5)`.
5. **Respawn** — `_respawn()` gibt den Spieler-Ragdoll frei (`deactivate()` +
   `Gore.release_ragdoll()`), ruft `rig.reset_bind_pose()` (löst Phase-55-Pose-Overrides und
   setzt IDLE-Animation zurück), stellt `cam_mode` wieder her und restartet Health=100 (unverändert;
   `Game.armor = 0` bleibt Phase-31-GTA-Regel).

## Ehrliche Grenzen

- Der Ragdoll nutzt denselben Skelett-Drive wie NPC-Leichen (Pose-Override-Timing ist in
  Phase 55 dokumentiert: Abhängig von der SkeletonModifier-Reihenfolge; praktisch verifiziert
  in CI Runs 47730825556/47732956773, Kopf liegt ≤ 8 cm auf dem Kopf-Body).
- Tod-Schäden lassen den Körper **nicht dismembern** (kein `_sever_limb`-Pfad für den Spieler;
  nur Treffer-Impuls + Physik + Blutpool) — bewusste Scope-Entscheidung, kann später erweitert
  werden.
- Death-Cam erzwingt Third-Person auch, wenn der Spieler gerade First-Person nutzte — das ist
  genau das gewünschte „Wasted“-Erlebnis, nicht ein Bug.
- `apply_damage`-Parameter, die Phase 55/56 berühren, sind unverändert `(_hit_pos, _type …)` —
  ein versehentlicher alter Parametername (`hit_pos`) wurde in e245159 korrigiert (Compilefehler
  0399d6c→e245159, alle Suites rot → mit dem Fix waren alle Slices bis auf P56 grün; der
  Typed-Inference-Parsefehler im Test wurde in 7dce8aa gefixt → komplett grün).
- Headless-CI kann das „Wasted“-Gefühl nicht bewerten; geprüft wird nur: is_dead, cam_mode,
  Ragdoll-Aktivierung, Body-Bewegung, Skelett-Follow (≤ 0.08 m), Respawn (Health/POOL/Overrides/
  Kamera-Modus).

## Regressionstest `tests/phase56_test.gd` (Slice f)

- **A** lethaler Treffer (500) → `is_dead()`, Kamera Third-Person, GLB-Rig sichtbar,
  Ragdoll erworben + aktiv, Pool-Zähler steigt.
- **B** Ragdoll-Body bewegt sich physikalisch; `Cabeca`-Knochen-Weltpose liegt ≤ 0.08 m auf
  Kopf-Body (Skelett-Drive).
- **C** Auto-Respawn (2-s-Timer): `is_dead() == false`, Health 100, Kamera wieder
  FIRST_PERSON, Ragdoll freigegeben (Pool-Zähler zurück), `get_bone_global_pose` des Kopf-Knochens
  nahe `get_bone_global_rest` (Overrides gelöst, IDLE steuert).

## Δ zum Workflow

- 1 neue Datei: `tests/phase56_test.{gd,tscn}`.
- 1 modifiziertes Modul: `scripts/player/player_controller.gd` (Tod-Pfad).
- Workflow Slice f: `phase56_test` ergänzt.
- Kein Budget-Impact (keine neuen Assets, keine neuen Draw Calls im Live-Spiel — Ragdoll-Bodies
  sind erst bei Tod aktiv und nach Respawn released).
