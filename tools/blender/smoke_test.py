#!/usr/bin/env python3
"""Headless Blender-Python smoke test: save a .blend and export/validate a GLB.

Run with the pinned environment from tools/blender/requirements.txt:
    python tools/blender/smoke_test.py

Pass --output-glb PATH to retain the validated GLB for an engine import test.
The .blend and default GLB outputs live in a temporary directory.
"""
from __future__ import annotations

import argparse
import json
import struct
import sys
import tempfile
from pathlib import Path

EXPECTED_VERSION = (4, 5, 17)


def read_glb(path: Path) -> dict:
    data = path.read_bytes()
    if len(data) < 20:
        raise AssertionError(f"GLB is truncated ({len(data)} bytes)")
    magic, version, total_length = struct.unpack_from("<4sII", data, 0)
    if magic != b"glTF" or version != 2 or total_length != len(data):
        raise AssertionError(
            f"Invalid GLB header: magic={magic!r}, version={version}, "
            f"declared={total_length}, actual={len(data)}"
        )
    json_length, chunk_type = struct.unpack_from("<II", data, 12)
    if chunk_type != 0x4E4F534A:  # JSON
        raise AssertionError(f"First GLB chunk is not JSON: {chunk_type:#x}")
    return json.loads(data[20 : 20 + json_length].decode("utf-8").rstrip(" \t\r\n\0"))


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--output-glb",
        type=Path,
        help="also write the validated GLB here instead of keeping it temporary",
    )
    args = parser.parse_args()

    try:
        import bpy
    except ImportError as exc:
        print(
            "Unable to import bpy. Install tools/blender/requirements.txt and "
            "the host's Blender runtime libraries (on Debian/Ubuntu, at least "
            "libXrender1 may be required).",
            file=sys.stderr,
        )
        raise exc

    if tuple(bpy.app.version) != EXPECTED_VERSION:
        raise RuntimeError(
            f"Expected Blender {EXPECTED_VERSION}, got {bpy.app.version_string}"
        )

    sys.path.insert(0, str(Path(__file__).resolve().parent / "scripts"))
    import blender_mesh_utils as mesh_utils

    print(f"Blender {bpy.app.version_string}; background={bpy.app.background}")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mesh_utils.clear_scene()
    material = mesh_utils.create_material(
        "SmokeTest_PaintedMetal", (0.18, 0.42, 0.78, 1.0), metallic=0.35, roughness=0.48
    )
    obj = mesh_utils.make_box(
        "BlenderPipelineSmokeMesh",
        (1.0, 1.0, 1.0),
        location=(0.0, 0.0, 0.5),
        material=material,
        bevel=0.025,
        bevel_segments=2,
    )
    report = mesh_utils.validate_mesh(obj)
    if report["triangles"] <= 12 or not report["has_uv"]:
        raise AssertionError(f"BMesh bevel/UV helpers were not exercised: {report}")
    mesh_utils.set_origin_to_ground(obj)
    mesh_utils.apply_transforms(obj)
    if abs(obj.location.z) > 1.0e-5 or min(v.co.z for v in obj.data.vertices) < -1.0e-5:
        raise AssertionError("Ground pivot is not at the mesh bottom")

    with tempfile.TemporaryDirectory(prefix="aggro-blender-smoke-") as temp_dir:
        blend_path = Path(temp_dir) / "smoke.blend"
        if args.output_glb is None:
            glb_path = Path(temp_dir) / "smoke.glb"
        else:
            glb_path = args.output_glb.expanduser().resolve()
            glb_path.parent.mkdir(parents=True, exist_ok=True)
        bpy.ops.wm.save_as_mainfile(filepath=str(blend_path), check_existing=False)
        mesh_utils.export_glb([obj], glb_path)

        if not blend_path.is_file() or blend_path.stat().st_size == 0:
            raise AssertionError("Blender did not write a non-empty .blend source")
        gltf = read_glb(glb_path)
        if len(gltf.get("meshes", [])) != 1:
            raise AssertionError(f"Expected one mesh, got {len(gltf.get('meshes', []))}")
        if len(gltf.get("materials", [])) != 1:
            raise AssertionError(
                f"Expected one material, got {len(gltf.get('materials', []))}"
            )
        if not gltf.get("nodes"):
            raise AssertionError("Exported GLB has no scene nodes")
        print(
            "BLENDER_PIPELINE_SMOKE_OK "
            f"blend_bytes={blend_path.stat().st_size} "
            f"glb_bytes={glb_path.stat().st_size} "
            f"meshes={len(gltf['meshes'])} materials={len(gltf['materials'])}"
        )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
