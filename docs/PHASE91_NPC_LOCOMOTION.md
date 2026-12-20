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

## Follow-up: start/stop overlays and pool-reset regression (headless verified; visual gate open)

A later pipeline increment adds four short, non-looping Godot overlays to the shared rig:
`start_walk`, `stop_walk`, `start_run` and `stop_run`. They affect only the upper-body mask;
the imported native leg/foot locomotion, movement thresholds, root motion and gameplay
remain authoritative. The phase test now checks that these clips exist and that the
corresponding transitions are requested. This remains a first procedural pass, not a
visual-quality or GTA-V-parity claim. The full Godot 4.7.2 headless workflow passed on
commit `524652f` (run [48326837720](https://github.com/AndrexTheDev/Aggro-Berlin/actions/runs/48326837720)),
including script compilation and `phase91_test` in slice `v`, now also covering one-shot
completion and overlay release. A dedicated renderer-capture path is now in place: run [48329043942](https://github.com/AndrexTheDev/Aggro-Berlin/actions/runs/48329043942)
produced the `phase91-locomotion-transition-captures` artifact (10 front/side PNGs using
software OpenGL). The artifact is available for visual review, but I could not fetch its
image bytes into this sandbox; therefore I have not signed off pose continuity or foot
sliding. Software rendering is not target-iGPU performance evidence.

A separate headless regression now covers NPC-pool reuse: `reset_bind_pose()` restores the
locomotion state to Idle, preventing a stationary reused rig from playing a stale `stop_run`
overlay after its previous Run state. `phase91_test` exercises Run → reset → stationary Idle;
the full Godot 4.7.2 workflow passed on commit `597e3d4` (run `50671882108`), including
slice `v`. No renderer capture was run for this increment.

Remaining follow-up: if/when visual review resumes, inspect the existing artifact frames in
Godot's renderer workflow, assess pose continuity and foot sliding, then decide whether targeted Blender-authored clips are needed. Turn-in-
place, directional gait, combat/react transitions and NPC-count frame budgets remain open.
Visual review requires a working Godot renderer; sandbox capture limitations are recorded
in [`SCREENSHOT_RENDERING.md`](SCREENSHOT_RENDERING.md).
