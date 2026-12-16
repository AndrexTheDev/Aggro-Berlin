# Phase 90 — streamed world landmarks

## Scope

Add sparse, deterministic environmental landmarks to the existing chunk generator and
LOD0 streamer without changing the serialized `WorldChunk` schema, the map/layout seed,
or the existing barrel/crate/tire prop IDs:

- **Ruined outbuilding** in industrial wasteland chunks: broken low masonry walls and
  rubble, with a walkable opening and compact static collision.
- **Wrecked hatchback** in industrial chunks: stripped body, fragmented glass, bumpers
  and low-poly wheels. It is a static scenery prop—not a drivable `SandboxVehicle`, so
  it adds no vehicle AI, audio loop, or active physics simulation.
- **Treehouse** in forest chunks: stilt platform, cabin, roof, ladder and a small canopy.

At most one landmark is recorded per chunk. Placement uses the existing chunk RNG,
checks building footprints, generic props, POI/runway exclusion, and road clearance.
Each is generated from the chunk coordinate and placed only at LOD0; the remote LODs
retain the existing low-cost behavior. Geometry is merged per landmark and materials
are shared. Colliders are static and limited to a small number of boxes.

The new record type IDs (3–5) reuse the existing `[type, x, y, z]` packed-float prop
record; IDs 0–2 remain barrel, crate and tire. `GEN_VERSION` advances to 8 to invalidate
old on-disk chunks while `_layout_seed` remains unchanged, preserving existing building
and tree layouts.

## Acceptance checks

`tests/phase90_test.gd` checks the three generated static landmark builders, checks that
all three types occur in the fixed Berlin map, and verifies chunk determinism and binary
round-trip preservation. Run with:

```sh
godot --headless --path . res://tests/phase90_test.tscn
```

The test is registered in the headless CI workflow as slice `u`. Run
[48108489371](https://github.com/AndrexTheDev/Aggro-Berlin/actions/runs/48108489371)
on commit `cee00aa` completed successfully on Godot 4.7.2: the Phase-90 slice, script
validation, asset/layout validation, performance probes, audit and all other workflow
matrix jobs passed.

## Limits / next iteration

These are deliberately low-poly procedural scene props, not photogrammetry or full
vehicle wreck simulation. The treehouse is scenery and is not currently climbable or
enterable.

A post-sync Jolt placement pass now resolves the stored `y = 0.0` feature candidate
against the streamed LOD0 ground collider, checks center plus four footprint corners,
slope and box clearance, and rejects unsupported placements. The same queue corrects
LOD0 vegetation MultiMesh transforms against the Jolt surface while keeping
`ChunkGenerator` data deterministic and unchanged. `tests/phase110_test.gd` passed in
Godot 4.7.2 CI run `49730252757` (commit `b29404c`), covering ruin, wrecked car, and
treehouse snapping plus urban road-tangent and natural surface-up alignment. It also
covers the placement API, gentle slope, clearance, vegetation snap, and LOD0/1 tree
queue eligibility. LOD1 tree MultiMeshes are included in the post-sync pass; legacy
props outside Phase 90 and other unmarked LOD1 instances remain outside this audit. Visual scale, collision feel,
target-device cost and rendered screenshots still require manual/renderer review.
