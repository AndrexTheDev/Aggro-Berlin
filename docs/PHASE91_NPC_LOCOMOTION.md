# Phase 91 — locomotion transition stability

## Scope of this increment

The GLB NPC rig previously chose its base clip directly from the instantaneous speed on
every update (`< 0.4` idle, `0.4–3.4` walk, `>= 3.4` run). Small speed fluctuations at
either threshold could switch the base AnimationPlayer clip back and forth, repeatedly
starting its 0.25-second crossfade. Sitting also ended at the lower raw threshold, so minor
residual motion could pop a seated NPC upright.

`GLBHumanoidRig` now stores an Idle/Walk/Run mode and uses hysteresis:

| Transition | Speed |
|---|---:|
| Idle → Walk | 0.55 m/s |
| Walk → Idle | 0.35 m/s |
| Walk → Run | 3.55 m/s |
| Run → Walk | 3.15 m/s |

An Idle NPC enters Run directly if speed reaches the run-entry threshold. While seated,
small speed noise below the walk-entry threshold is tolerated; reaching the same threshold
ends the sitting state. The existing imported GLB clips, 0.25-second animation blend,
clip-rate scaling, procedural overlays and rig/bone APIs remain in place. This phase does
not add new motion-capture clips or claim visual parity with GTA V.

## Acceptance

`tests/phase91_test.gd` checks the selected base clip and state across noisy samples around
both thresholds, both directions of the run transition, and sitting exit behavior. It is
registered as headless workflow slice `v`. The full Godot-4.7.2 workflow
[48118455946](https://github.com/AndrexTheDev/Aggro-Berlin/actions/runs/48118455946)
passed, including script compilation, this phase test, the remaining test slices,
validation, audit and performance jobs. Run the focused test locally with:

```sh
godot --headless --path . res://tests/phase91_test.tscn
```

## Follow-up needed for the broader animation request

This is a stability improvement, not a complete animation-set rewrite. Further work should
audit actual motion by archetype and add/test start-stop, turn-in-place, directional gait,
foot planting, combat/react transitions and NPC-count frame budgets. Visual review requires
a working Godot renderer; the sandbox capture limitations are recorded in
[`SCREENSHOT_RENDERING.md`](SCREENSHOT_RENDERING.md).
