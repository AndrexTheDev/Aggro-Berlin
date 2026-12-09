# Generated Berlin facade-detail modules

These are project-authored procedural review prototypes. No external meshes,
textures, or source packages are included. Geometry is informed by the in-game
`BerlinFacade.build_details` modules and the `WorldStreamer` shell dimensions;
no third-party geometry is copied.

| GLB | In-project reference | Anchor and intended use |
|---|---|---|
| `berlin_altbau_window_bay_lod0.glb` | `scripts/world/berlin_facade.gd` | Paired window, opaque panes, painted sash, stone sill/lintel; wall attachment plane at local depth 0. |
| `berlin_altbau_balcony_lod0.glb` | `BerlinFacade.build_details` Altbau balcony proportions | Slab and metal guard; facade attachment plane at local depth 0, projection toward the street. |
| `berlin_plattenbau_loggia_lod0.glb` | `BerlinFacade.build_details` Plattenbau loggia proportions | Shallow loggia frame and railing; attaches to the existing wall shell at local depth 0. |

Builder: `tools/blender/scripts/build_berlin_facade_modules.py`. The modules
use project-authored Principled materials with no image textures. These GLBs are
review prototypes, not runtime replacements: variable shells, placement,
destruction cells, collisions, and procedural variation remain in Godot.
