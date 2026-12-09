# Shared texture pool — credits and license register

This is the file-level provenance index for every PNG currently under
`assets/textures/`. The runtime's canonical material pool is
`MatLib` (`scripts/core/mat_lib.gd`); its texture cache loads each image once,
generates mipmaps, and shares the resulting texture across materials. The
PBR files remain in `assets/textures/pbr/` for compatibility with that loader.
Category folders under `assets/textures/shared/` are reserved for future
reviewed additions; do not copy existing maps there.

All third-party maps below are **CC0 1.0 Universal** (SPDX: `CC0-1.0`),
verified against the source/mirror records in `CREDITS.md` and `pbr/CREDITS.md`.
CC0 permits commercial use and redistribution without attribution. Attribution
is retained here for provenance. The two project-authored maps are identified
separately and are not represented as third-party CC0 assets.

## Active PBR pool (`pbr/`)

| Filename | Source URL | License | Use in project |
|---|---|---|---|
| `pbr/asphalt_c.png` | [ambientCG](https://ambientcg.com/) · [documented mirror](https://github.com/itz019/tls-textures) | CC0-1.0 | Asphalt road and yard albedo |
| `pbr/asphalt_n.png` | [ambientCG](https://ambientcg.com/) · [documented mirror](https://github.com/itz019/tls-textures) | CC0-1.0 | Road and yard surface relief |
| `pbr/asphalt_r.png` | [ambientCG](https://ambientcg.com/) · [documented mirror](https://github.com/itz019/tls-textures) | CC0-1.0 | Road and yard roughness |
| `pbr/brick_c.png` | [ambientCG](https://ambientcg.com/) · [documented mirror](https://github.com/itz019/tls-textures) | CC0-1.0 | Brick facade albedo |
| `pbr/brick_n.png` | [ambientCG](https://ambientcg.com/) · [documented mirror](https://github.com/itz019/tls-textures) | CC0-1.0 | Brick facade relief |
| `pbr/brick_r.png` | [ambientCG](https://ambientcg.com/) · [documented mirror](https://github.com/itz019/tls-textures) | CC0-1.0 | Brick facade roughness |
| `pbr/concrete_c.png` | [ambientCG](https://ambientcg.com/) · [documented mirror](https://github.com/itz019/tls-textures) | CC0-1.0 | Concrete ground and shared park-path albedo |
| `pbr/concrete_n.png` | [ambientCG](https://ambientcg.com/) · [documented mirror](https://github.com/itz019/tls-textures) | CC0-1.0 | Concrete ground and facade relief |
| `pbr/concrete_r.png` | [ambientCG](https://ambientcg.com/) · [documented mirror](https://github.com/itz019/tls-textures) | CC0-1.0 | Concrete ground and park-path roughness |
| `pbr/fabric_n.png` | [ambientCG](https://ambientcg.com/) · source record: [`pbr/CREDITS.md`](pbr/CREDITS.md) | CC0-1.0 | Cloth micro-relief; vertex-color albedo is retained |
| `pbr/grass_ao.png` | [ambientCG Grass001 mirror](https://github.com/zuujis-cc0/ambientcg-materials-grass) | CC0-1.0 | Grass/foliage crevice occlusion (AO) |
| `pbr/grass_c.png` | [ambientCG Grass001 mirror](https://github.com/zuujis-cc0/ambientcg-materials-grass) | CC0-1.0 | Grass, lawn and foliage albedo |
| `pbr/grass_n.png` | [ambientCG Grass001 mirror](https://github.com/zuujis-cc0/ambientcg-materials-grass) | CC0-1.0 | Grass, lawn and foliage relief |
| `pbr/grass_r.png` | [ambientCG Grass001 mirror](https://github.com/zuujis-cc0/ambientcg-materials-grass) | CC0-1.0 | Grass, lawn and foliage roughness |
| `pbr/metal_c.png` | [ambientCG](https://ambientcg.com/) · [documented mirror](https://github.com/itz019/tls-textures) | CC0-1.0 | Metal props and shared metal/gunmetal albedo |
| `pbr/metal_m.png` | [ambientCG](https://ambientcg.com/) · [documented mirror](https://github.com/itz019/tls-textures) | CC0-1.0 | Metal props and weapon metallic response |
| `pbr/metal_n.png` | [ambientCG](https://ambientcg.com/) · [documented mirror](https://github.com/itz019/tls-textures) | CC0-1.0 | Metal props and shared metal/gunmetal relief |
| `pbr/metal_r.png` | [ambientCG](https://ambientcg.com/) · [documented mirror](https://github.com/itz019/tls-textures) | CC0-1.0 | Metal props and weapon roughness |
| `pbr/paving_c.png` | [ambientCG PavingStones001 mirror](https://github.com/zuujis-cc0/ambientcg-materials-paving-stones) | CC0-1.0 | Berliner sidewalk / paving albedo |
| `pbr/paving_n.png` | [ambientCG PavingStones001 mirror](https://github.com/zuujis-cc0/ambientcg-materials-paving-stones) | CC0-1.0 | Berliner sidewalk / paving relief |
| `pbr/paving_r.png` | [ambientCG PavingStones001 mirror](https://github.com/zuujis-cc0/ambientcg-materials-paving-stones) | CC0-1.0 | Berliner sidewalk / paving roughness |
| `pbr/plaster_c.png` | [ambientCG](https://ambientcg.com/) · [documented mirror](https://github.com/itz019/tls-textures) | CC0-1.0 | Plaster facade albedo |
| `pbr/plaster_n.png` | [ambientCG](https://ambientcg.com/) · [documented mirror](https://github.com/itz019/tls-textures) | CC0-1.0 | Plaster facade relief |
| `pbr/plaster_r.png` | [ambientCG](https://ambientcg.com/) · [documented mirror](https://github.com/itz019/tls-textures) | CC0-1.0 | Plaster facade roughness |
| `pbr/rock_c.png` | [ambientCG Rock001 mirror](https://github.com/zuujis-cc0/ambientcg-materials-rock) | CC0-1.0 | Tinted roof and riverbed albedo |
| `pbr/rock_n.png` | [ambientCG Rock001 mirror](https://github.com/zuujis-cc0/ambientcg-materials-rock) | CC0-1.0 | Roof and riverbed relief |
| `pbr/rock_r.png` | [ambientCG Rock001 mirror](https://github.com/zuujis-cc0/ambientcg-materials-rock) | CC0-1.0 | Roof and riverbed roughness |
| `pbr/rust_c.png` | [ambientCG Rust002 mirror](https://github.com/zuujis-cc0/ambientcg-materials-rust) | CC0-1.0 | Rusted barrels, pipes and tanks albedo |
| `pbr/rust_n.png` | [ambientCG Rust002 mirror](https://github.com/zuujis-cc0/ambientcg-materials-rust) | CC0-1.0 | Rusted props relief |
| `pbr/rust_r.png` | [ambientCG Rust002 mirror](https://github.com/zuujis-cc0/ambientcg-materials-rust) | CC0-1.0 | Rusted props roughness |
| `pbr/wood_ao.png` | [ambientCG WoodSiding001 mirror](https://github.com/zuujis-cc0/ambientcg-materials-wood-siding) | CC0-1.0 | Wood props and deck ambient occlusion |
| `pbr/wood_c.png` | [ambientCG WoodSiding001 mirror](https://github.com/zuujis-cc0/ambientcg-materials-wood-siding) | CC0-1.0 | Wood props and boat-deck albedo |
| `pbr/wood_n.png` | [ambientCG WoodSiding001 mirror](https://github.com/zuujis-cc0/ambientcg-materials-wood-siding) | CC0-1.0 | Wood props and boat-deck relief |
| `pbr/wood_r.png` | [ambientCG WoodSiding001 mirror](https://github.com/zuujis-cc0/ambientcg-materials-wood-siding) | CC0-1.0 | Wood props and boat-deck roughness |

## Legacy/root maps still used by runtime

| Filename | Source URL | License | Use in project |
|---|---|---|---|
| `brick_n.png` | [andrewnakas/skate-base-cc0-pack](https://github.com/andrewnakas/skate-base-cc0-pack) | CC0-1.0 | Supplemental brick-facade normal |
| `concrete_n.png` | [andrewnakas/skate-base-cc0-pack](https://github.com/andrewnakas/skate-base-cc0-pack) | CC0-1.0 | Supplemental concrete-facade normal |
| `detail_n.png` | [Project-authored; generation record](../../docs/PHASE36_RESEARCH.md) | Project-authored | Shared micro-normal detail overlay on world materials |
| `metal_c.png` | [andrewnakas/skate-base-cc0-pack](https://github.com/andrewnakas/skate-base-cc0-pack) | CC0-1.0 | Legacy metal/gunmetal/hull albedo path |
| `metal_n.png` | [andrewnakas/skate-base-cc0-pack](https://github.com/andrewnakas/skate-base-cc0-pack) | CC0-1.0 | Legacy metal/gunmetal/hull relief path |
| `water_n.png` | [Project-authored; generation record](../../docs/PHASE36_RESEARCH.md) | Project-authored | Shared water-surface normal map |

## Constraints and change control

- Current PBR maps are at most 512×512; project-authored/root maps are smaller.
  Future reviewed additions: roads/ground ≤1024², buildings ≤1024², vehicles
  and props ≤512². No 2K/4K maps, height/displacement, or per-model baked maps.
- Reuse the existing shared image cache and material instances. Use tint/vertex
  color for variants instead of copying texture files. Preserve the existing
  procedural facade/window/emission logic and flat/emissive/UI/special materials.
- Every new image must be added to this register with its exact filename,
  source URL, license evidence, and actual material/use before it is wired in.
  Check tiling seams and dimensions first. Do not put a texture into a material
  solely because a folder exists.
- Detailed acquisition, transformation, and license evidence remains in
  [`CREDITS.md`](CREDITS.md), [`pbr/CREDITS.md`](pbr/CREDITS.md), and the linked
  phase research records.
