# Shared runtime material pool

The active shared material library is `MatLib` in `scripts/core/mat_lib.gd`.
It owns material IDs, variants, fallbacks, and a shared texture cache; world
systems retrieve those same instances with `MatLib.get_mat(id)`. This preserves
the existing runtime loading path (raw PNG + one cached mipmapped ImageTexture)
and avoids introducing a parallel imported `.tres` library or duplicate maps.

| Material family | Current IDs | Existing texture source |
|---|---|---|
| Roads / ground | `asphalt`, `concrete`, `paving`, `park_path` | `assets/textures/pbr/` |
| Buildings | `brick`, `plaster`, `facade_alt`, `facade_platte`, `roof` | `assets/textures/pbr/` plus procedural facade details |
| Natural ground | `grass`, `park_lawn`, `leaf`, `bush`, `pine`, `riverbed` | `assets/textures/pbr/` |
| Props / metal / wood | `metal`, `rust`, `wood`, `deck`, `gunmetal`, `hull` | `assets/textures/pbr/` |
| Special / intentionally flat | `glass`, `lamp`, `police`, `poi_*`, `humanoid`, gore and water | Existing procedural or authored material logic |
| Vehicle body color | Existing tintable materials (`police`, `metal`, `poi_*`) | No dedicated vehicle texture set |

Do not mutate shared base colors for per-instance variation; use instance tint or
vertex colors when adding variants. Preserve the current facade emission,
transparent glass, stylized palette, water shader, and character vertex colors.
A `.tres` conversion should only be considered as a separately tested migration
that keeps identical sharing, fallback, mipmap, memory, and draw-call behavior.
