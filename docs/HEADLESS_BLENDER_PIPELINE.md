# Headless Blender pipeline for game assets

## Purpose and tool choice

Use Blender as an **offline authoring/build tool**, not as a game runtime dependency. Blender is free software; its official Python API documents `bpy` as an importable Python module intended for automation, conversion, and pipeline work. The official Blender 4.5 API documentation says the module is mostly equivalent to background mode (`blender -b`), with differences: command-line arguments are not available through the module, the module starts with the default scene unless reset, one `.blend` can be edited at a time, and reloading `bpy` is unsupported. Run independent asset builds in separate processes and explicitly reset the scene at the beginning of each build.

The version selected for this project is **Blender/bpy 4.5.17**, pinned in `tools/blender/requirements.txt`. The package is the official Blender Python module published on PyPI; the PyPI release identifies GPL-3.0 as the module's license. It targets CPython 3.11 on Linux x86-64 (the tested sandbox's Python ABI) and is a large wheel (~373 MB). Install it in an isolated environment; do not bundle the authoring module with the game. Use a platform-matched Python and host runtime libraries. In this Debian 12 sandbox, installation succeeded, but importing `bpy` is currently blocked by the absent system library `libXrender.so.1`. The package itself is therefore installed only in a temporary external environment; no project asset has yet been built with it.

## Reproduce the first runtime test

```sh
python3.11 -m venv .venv-blender
.venv-blender/bin/python -m pip install -r tools/blender/requirements.txt
.venv-blender/bin/python tools/blender/smoke_test.py
```

The smoke test uses `tools/blender/scripts/blender_mesh_utils.py` to create a beveled bmesh box with Principled material, UVs, manifold/area/triangle validation, a ground pivot, a `.blend` source, and a binary glTF 2.0 (`.glb`). By default, outputs are temporary; `--output-glb PATH` retains the validated GLB for an engine test. `build_aircraft_batch.py` produces small-aircraft, helicopter, and police-helicopter visuals; `build_street_furniture_batch.py` is the isolated prototype batch (bench, public bin, and bollard). Builders check topology, UVs, triangle limits, pivots, bounds, and GLB packaging. In CI, Godot 4.7.2 loads each generated source GLB through `GLTFDocument`, instantiates it, and checks mesh surfaces/materials, triangle budgets, bounds, and named rotor pivots. The aircraft pipeline and the full Godot headless matrix passed on the runner in runs `48296972040` and `48296972159`; those aircraft are still pending visual review and runtime integration. Blender/Godot CLIs are not installed in the interactive sandbox, so headless asset validation runs on CI.

## Repository layout

- `tools/blender/scripts/` — shared bmesh/build helpers plus one deterministic script per asset family.
- `assets/models/generated/` — final `.glb` assets imported by Godot (source scripts and credits remain in the repo).
- `docs/PROCEDURAL_3D_MIGRATION_INVENTORY.md` — source audit, priorities, target paths, and the first three-asset batch proposal.
- `docs/ANIMATION_ASSET_PIPELINE_ROADMAP.md` — combined Godot animation, headless Blender clip/rig, 2D signage, and iGPU/8-GB roadmap.

The aircraft and street-furniture builders passed the Blender/Godot pipeline in run `48298455556`; the complete Godot headless matrix passed in `48298455430`. The latest Berlin facade-module batch also passed the Blender/Godot pipeline in `48301119289`, with the full headless matrix passing in `48301119224`. The checks cover nine model prototypes plus smoke geometry, including topology/UV audits, triangle limits, bounds, pivots, materials, and rotor node names. New Blender/Godot run `53299179978` passed the build, import, and three-view street-bench capture; its `street-bench-visual-review` artifact contains front, side, and three-quarter PNGs. Full headless matrix run `53299179972` also passed. The captures are not yet visually accepted, and none of the generated GLBs is wired into gameplay. Street furniture and facade details are derived from project-owned procedural blockouts. Generated GLBs and `.blend` sources are exposed as short-lived CI artifacts and remain outside the repository until visual/fit review and any runtime integration are separately approved. The smoke GLB remains temporary test geometry.

## Asset build / review protocol

For each proposed model:

1. **Search before modeling.** Inspect project assets and free, suitably licensed catalogues first. Prefer an existing asset if its silhouette, scale, style, topology, and license fit. Do not replace a detailed prop with primitive geometry; do not create a new asset that has no actual in-game use.
2. **Record the source and scope.** Save the source `.blend`, deterministic Python build script, exact Blender version, command, parameters/seed, exported GLB, and asset credits/license in the repo. Keep downloaded source packages and temporary render outputs out of Git unless required by the asset's provenance/redistribution terms.
3. **Model for the game.** Establish a metric scale, game pivot, forward/up axes, collision/LOD plan, and target camera distance before detailing. Use reusable modules and shared materials where appropriate. Apply transforms and normals; avoid unapplied scale, unsupported material graphs, unnecessary modifiers, cameras/lights, and hidden construction meshes in the export.
4. **Export deliberately.** The Blender glTF 2.0 exporter supports meshes, Principled BSDF metal/rough materials, textures, animation, cameras/lights, and documented extensions. glTF triangulates quads/ngons, may duplicate vertices at UV/flat-shading seams, and requires PNG/JPEG texture images. Bake procedural/shader-only looks to compatible texture maps or simplify them to exportable Principled inputs. Keep texture dependencies packed/embedded in GLB when the asset pipeline requires a single file.
5. **Validate the result.** Inspect GLB container and counts (mesh primitives, triangles, materials, textures, external URIs), bounds, axis, pivot, and packed resources. Import in the project's exact Godot version; test in a real representative scene and camera distance; review lighting, readability, clipping, collision and draw-call/memory cost. The manual Blender pipeline captures front, side, and three-quarter review PNGs for `street_bench` in a neutral Godot stage and uploads them as `street-bench-visual-review` (verified in run `53299179978`). These are inspection aids, not automated visual acceptance or a substitute for an in-game review.
6. **Keep runtime procedural logic separate.** Use authored meshes for detailed, camera-near hero props and vehicle/cockpit pieces when no suitable free asset fits. Leave low-salience repetition, simple variable city massing, and behavior/animation procedural only where that is a deliberate quality/performance choice.

External asset license and Blender's own software license are separate. Record the asset creator/source/license and redistribution conditions; do not infer that a GLB is GPL merely because the authoring tool is GPL, nor that a free download is redistributable without restrictions.

## Current first-asset decision

The repository includes KayKit Furniture Bits furniture GLBs (see `assets/models/loot/CREDITS.md`). The POI hospital and police cells use `fb_bed_single_A.glb` (four hospital beds and two cell bunks, 1.12 m wide); the workshop uses one `fb_cabinet_small` tool cabinet (1.2 m wide); the airport terminal uses three `fb_couch.glb` models (2.6 m wide); the regional-airfield terminal and each of the S-Bahn and U-Bahn stations use three sofas at 2.0 m wide; the property office uses one `fb_table_medium_long` plus four `fb_chair_A` models (2.4 m table width, 0.62 m chair width). Spätis build their rear and side shelving from 25 `fb_shelf_A_big` instances in five tiers; the supermarket builds its three long aisles from 84 instances stacked into four tiers per aisle; the gas station and pharmacy use respectively 20 and 15 instances in five-tier shelf stacks (1.8 m and 2.2 m modules). Repeated models are batched by source/fit into `MultiMeshInstance3D`; procedural furniture fallbacks remain where appropriate. The `SkinLib` furniture cache is keyed by both source model and target width. Phase 9 checks instance counts, surface counts, and normalized bounds for the migrated furniture while existing tests cover POI shell collision and gameplay plumbing. These are technical construction/runtime-structure checks, not subjective visual acceptance in a representative camera or full in-game appearance.

## Research references

- Blender 4.5 Python API, [Blender as a Python Module](https://docs.blender.org/api/4.5/info_advanced_blender_as_bpy.html): official pip module, background-mode equivalence and limitations.
- Blender 4.5 Manual, [Command Line Arguments](https://docs.blender.org/manual/en/4.5/advanced/command_line/arguments.html): `-b` background operation and command-line Python execution.
- Blender 4.5 Manual, [glTF 2.0](https://docs.blender.org/manual/en/4.5/addons/import_export/scene_gltf2.html): export features, material support and geometry/texture behavior.
- [PyPI bpy 4.5.17](https://pypi.org/project/bpy/4.5.17/): version, supported Python/platform packages, wheel and package license metadata.
