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

The smoke test uses `tools/blender/scripts/blender_mesh_utils.py` to create a beveled bmesh box with Principled material, recalculate/weld its topology, create UVs, validate manifold/area/triangle counters, move the pivot to the ground, apply transforms, save a `.blend` source, and export a binary glTF 2.0 (`.glb`). By default, outputs are temporary; `--output-glb PATH` keeps a validated GLB at a caller-selected path for an engine import test. The first asset builder, `tools/blender/scripts/build_aircraft_batch.py`, creates the small-aircraft, helicopter, and police-helicopter visual GLBs plus deterministic `.blend` sources. It checks manifold topology, UV presence, 200–5,000 triangle budgets, ground contact pivots, and separated helicopter rotor-pivot nodes. GitHub Actions imports the smoke GLB and all three aircraft models into the project with Godot 4.7.2, instantiates each as a `PackedScene`, and verifies mesh surfaces/materials, triangle counts, and rotor node names. The existing helper-inclusive Blender-to-Godot path passed on Ubuntu 24.04 in run `48291396055` for commit `d59fe4d`; this aircraft batch still requires a fresh CI run before any game integration. The interactive sandbox still cannot import `bpy` because its system image lacks `libXrender.so.1`.

## Repository layout

- `tools/blender/scripts/` — shared bmesh/build helpers plus one deterministic script per asset family.
- `assets/models/generated/` — final `.glb` assets imported by Godot (source scripts and credits remain in the repo).
- `docs/PROCEDURAL_3D_MIGRATION_INVENTORY.md` — source audit, priorities, target paths, and the first three-asset batch proposal.

The aircraft build script is now present, but no asset-family GLB has been accepted or wired into gameplay yet. The GLBs and `.blend` sources are generated and exposed as a short-lived CI artifact; they remain outside the repository until the Blender and Godot checks pass and the visual/fit review is accepted. The current smoke GLB remains temporary test geometry.

## Asset build / review protocol

For each proposed model:

1. **Search before modeling.** Inspect project assets and free, suitably licensed catalogues first. Prefer an existing asset if its silhouette, scale, style, topology, and license fit. Do not replace a detailed prop with primitive geometry; do not create a new asset that has no actual in-game use.
2. **Record the source and scope.** Save the source `.blend`, deterministic Python build script, exact Blender version, command, parameters/seed, exported GLB, and asset credits/license in the repo. Keep downloaded source packages and temporary render outputs out of Git unless required by the asset's provenance/redistribution terms.
3. **Model for the game.** Establish a metric scale, game pivot, forward/up axes, collision/LOD plan, and target camera distance before detailing. Use reusable modules and shared materials where appropriate. Apply transforms and normals; avoid unapplied scale, unsupported material graphs, unnecessary modifiers, cameras/lights, and hidden construction meshes in the export.
4. **Export deliberately.** The Blender glTF 2.0 exporter supports meshes, Principled BSDF metal/rough materials, textures, animation, cameras/lights, and documented extensions. glTF triangulates quads/ngons, may duplicate vertices at UV/flat-shading seams, and requires PNG/JPEG texture images. Bake procedural/shader-only looks to compatible texture maps or simplify them to exportable Principled inputs. Keep texture dependencies packed/embedded in GLB when the asset pipeline requires a single file.
5. **Validate the result.** Inspect GLB container and counts (mesh primitives, triangles, materials, textures, external URIs), bounds, axis, pivot, and packed resources. Import in the project's exact Godot version; test in a real representative scene and camera distance; review lighting, readability, clipping, collision and draw-call/memory cost. Headless validation is not a substitute for visual acceptance or an in-game screenshot.
6. **Keep runtime procedural logic separate.** Use authored meshes for detailed, camera-near hero props and vehicle/cockpit pieces when no suitable free asset fits. Leave low-salience repetition, simple variable city massing, and behavior/animation procedural only where that is a deliberate quality/performance choice.

External asset license and Blender's own software license are separate. Record the asset creator/source/license and redistribution conditions; do not infer that a GLB is GPL merely because the authoring tool is GPL, nor that a free download is redistributable without restrictions.

## Current first-asset decision

The repository includes KayKit Furniture Bits `fb_bed_single_A.glb` and `fb_bed_double_A.glb` (see `assets/models/loot/CREDITS.md`). Inspection shows one mesh and one material each, with 474 and 540 triangles respectively. They are generic beds and are not currently referenced as a hospital prop in the project, so no hospital-specific Blender replacement is justified yet. Select a concrete in-game use and test whether the existing licensed asset fits before authoring a replacement.

## Research references

- Blender 4.5 Python API, [Blender as a Python Module](https://docs.blender.org/api/4.5/info_advanced_blender_as_bpy.html): official pip module, background-mode equivalence and limitations.
- Blender 4.5 Manual, [Command Line Arguments](https://docs.blender.org/manual/en/4.5/advanced/command_line/arguments.html): `-b` background operation and command-line Python execution.
- Blender 4.5 Manual, [glTF 2.0](https://docs.blender.org/manual/en/4.5/addons/import_export/scene_gltf2.html): export features, material support and geometry/texture behavior.
- [PyPI bpy 4.5.17](https://pypi.org/project/bpy/4.5.17/): version, supported Python/platform packages, wheel and package license metadata.
