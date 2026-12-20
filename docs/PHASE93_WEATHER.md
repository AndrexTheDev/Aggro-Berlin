# Phase 93 — deterministic weather (first playable increment)

The world now has a six-game-hour deterministic forecast cycle: clear, overcast, rain,
fog, storm, overcast, then repeat. Weather profiles fade with a 12-second smoothstep.
Overcast blends the existing day/night sky, sun and ambient light; fog layers onto the
current baseline; rain/storm use one camera-following GPU particle emitter with a strict
quality budget (180 / 420 / 720 particles for low / medium / high). No particles are
simulated in clear, cloud or fog states. The active state and forecast segment are saved
under the existing save schema; older version-1 saves without weather default to clear.

Snow is intentionally omitted for this Berlin slice. The current implementation is
visual/atmospheric only: it does not yet wet road materials, change vehicle/pedestrian
handling, add lightning or weather audio, or expose a forecast UI. A low-frequency upward
ray against the world collision layer now stops rain under collidable roofs; current
procedural dressing interiors have no reliable roof volume, so those still need authored
weather/acoustic zones. The rain budget and compatibility with the project's GL
Compatibility renderer still need an in-game profile. It does not use volumetric fog or
new shadow-casting lights.

## Checks

`tests/phase93_test.gd` covers profile validity, repeatable forecast segments, smooth
transitions, invalid-state rejection, save/restore sanitization, a clear-weather baseline,
quality budgets and effect cleanup. A physics fixture also verifies that the actual upward
weather ray detects a collidable roof and returns to open-sky behavior when the roof is
removed. This headless fixture does not replace validation against streamed world geometry
or authored interior zones. It runs in CI slice `x` and locally with:

```sh
godot --headless --path . res://tests/phase93_test.tscn
```

## Remaining before calling weather complete

Capture representative weather in a rendered session; inspect rain visibility and cost on
the target low-spec GPU; validate roofs/interiors and streaming; then consider wet surfaces,
wind, lightning/audio and weather-aware vehicle/pedestrian behavior as separate, budgeted
features. Keep deterministic forecast behavior and no-weather baseline intact.
