# Phase 92 — slow-motion ability

## First implementation

The `SlowMotion` autoload owns `Engine.time_scale`; no other gameplay system writes it.
Press **Q** to activate a short bullet-time window or press Q again to cancel. The ability
is unavailable while the game is paused, a blocking menu/cutscene is active, or the player
is dead. Opening pause/KiezFon or disabling the ability restores normal time immediately.

| Setting | Value |
|---|---:|
| Slow-time scale | 0.35 |
| Fade in | 0.25 real seconds, smoothstep |
| Hold | 3.0 real seconds |
| Fade out | 0.30 real seconds, smoothstep |
| Cooldown after end/cancel | 10 real seconds |

The system converts its scaled process delta back to real seconds so hold duration and
cooldown do not stretch with bullet time. It polls no expensive scene data each frame;
the player lookup happens only on activation/context checks. `Engine.time_scale` affects
simulation, NPCs, physics and gameplay timers globally. The initial increment deliberately
has no stamina cost, charge bar or special camera/audio post-effect; those require a
separate design and accessibility/performance pass.

## Acceptance test

`tests/phase92_test.gd` checks the configured input action; activation rejection while the
phone, pause, player-death or disabled guards are active; eased in/out ramps, real-time hold
and cooldown; manual cancellation; phone, pause and death interruption; disabling during
an active effect; and restoration of `Engine.time_scale` to 1.0. Scene transitions are wired
to abort through `SceneTree.scene_changed`, but do not yet have a dedicated regression test.
The test is in workflow slice `w`:

```sh
godot --headless --path . res://tests/phase92_test.tscn
```

## Follow-up

Add a dedicated headless regression for scene-change cleanup. Profile physics/NPC behavior at 0.35 scale in a real render session. Verify audio pitch,
UI timing, death and scene-change cleanup, and decide whether ability charge should be
player progression or a simple cooldown. This is a playable first pass, not a completed
GTA-style ability suite.
