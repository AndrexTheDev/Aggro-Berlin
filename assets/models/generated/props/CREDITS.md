# Generated Berlin street furniture

These models are newly authored, procedural project assets. No external meshes,
source packages, or image textures are included.

| GLB | In-project reference | Notes |
|---|---|---|
| `street_bench_lod0.glb` | `BerlinProps.build(BerlinDetail.Prop.BENCH, ...)` | Outdoor bench blockout, revised into separate wood slats and metal side frames. |
| `street_bin_lod0.glb` | `BerlinProps.build(BerlinDetail.Prop.BIN, ...)` | BSR-red public bin blockout, refined as a faceted body, lid, and steel details. |
| `street_bollard_lod0.glb` | `BerlinProps.build(BerlinDetail.Prop.BOLLARD, ...)` | Powder-coated bollard with a ground flange and reflective band. |

The geometry is built by `tools/blender/scripts/build_street_furniture_batch.py`.
The reference script's OSM2World-inspired prop taxonomy is contextual only; no
third-party mesh geometry or textures are copied. These GLBs are prototypes for
visual review and are not wired into runtime placement, collision, destruction,
or gameplay. Those behaviors remain in Godot.
