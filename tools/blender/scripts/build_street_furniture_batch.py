#!/usr/bin/env python3
"""Build a small, deterministic batch of modular Berlin street furniture.

These assets are geometry-only prototypes based on the in-project BerlinProps
blockouts. Placement, destruction, collision, and gameplay remain in Godot.
Blender coordinates are meters, Z-up, with the pivot at ground contact.
"""
from __future__ import annotations

import argparse
import json
import math
import struct
from pathlib import Path

import bpy
import bmesh
from mathutils import Vector

SCRIPT_DIR = Path(__file__).resolve().parent
import sys
sys.path.insert(0, str(SCRIPT_DIR))
import blender_mesh_utils as mesh_utils

DEFAULT_OUTPUT = SCRIPT_DIR.parents[2] / "assets" / "models" / "generated" / "props"
TRIANGLE_CAP = 1500


def _reset_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mesh_utils.clear_scene()


def _asset_root(name: str) -> bpy.types.Object:
    root = bpy.data.objects.new(name, None)
    root.empty_display_type = "PLAIN_AXES"
    bpy.context.scene.collection.objects.link(root)
    return root


def _append_box(
    vertices: list[tuple[float, float, float]],
    faces: list[tuple[int, ...]],
    center: tuple[float, float, float],
    size: tuple[float, float, float],
) -> None:
    x, y, z = center
    hx, hy, hz = (component * 0.5 for component in size)
    base = len(vertices)
    vertices.extend((
        (x - hx, y - hy, z - hz), (x + hx, y - hy, z - hz),
        (x + hx, y + hy, z - hz), (x - hx, y + hy, z - hz),
        (x - hx, y - hy, z + hz), (x + hx, y - hy, z + hz),
        (x + hx, y + hy, z + hz), (x - hx, y + hy, z + hz),
    ))
    faces.extend(tuple(base + index for index in face) for face in (
        (0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4),
        (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7),
    ))


def _append_cylinder(
    vertices: list[tuple[float, float, float]],
    faces: list[tuple[int, ...]],
    center: tuple[float, float, float],
    radius_bottom: float,
    radius_top: float,
    height: float,
    *,
    segments: int = 12,
) -> None:
    x, y, z = center
    base = len(vertices)
    for ring_y, radius in ((y - height * 0.5, radius_bottom), (y + height * 0.5, radius_top)):
        for index in range(segments):
            angle = math.tau * index / segments
            vertices.append((x + radius * math.cos(angle), ring_y, z + radius * math.sin(angle)))
    faces.append(tuple(base + index for index in reversed(range(segments))))
    faces.append(tuple(base + segments + index for index in range(segments)))
    for index in range(segments):
        nxt = (index + 1) % segments
        faces.append((base + index, base + nxt, base + segments + nxt, base + segments + index))


def _mesh_object(
    name: str,
    vertices: list[tuple[float, float, float]],
    faces: list[tuple[int, ...]],
    material: bpy.types.Material,
    parent: bpy.types.Object,
) -> bpy.types.Object:
    mesh = bpy.data.meshes.new(f"{name}_Mesh")
    # Geometry above is authored in easy-to-read Godot-style (X, up, depth)
    # coordinates; store it as Blender Z-up (X, depth, up) before export.
    blender_vertices = [(x, depth, up) for x, up, depth in vertices]
    mesh.from_pydata(blender_vertices, [], faces)
    mesh.update(calc_edges=True)
    mesh.materials.append(material)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.parent = parent
    bm = bmesh.new()
    try:
        bm.from_mesh(mesh)
        if bm.faces:
            bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
        bm.to_mesh(mesh)
    finally:
        bm.free()
    mesh.validate(clean_customdata=True)
    mesh.update(calc_edges=True)
    mesh_utils.smart_uv_project(obj)
    mesh_utils.validate_mesh(obj, require_manifold=True, require_uv=True)
    return obj


def _materials(prefix: str) -> dict[str, bpy.types.Material]:
    return {
        "wood": mesh_utils.create_material(f"{prefix}_WeatheredWood", (0.24, 0.115, 0.047, 1.0), roughness=0.82),
        "metal": mesh_utils.create_material(f"{prefix}_PowderCoatedMetal", (0.12, 0.14, 0.16, 1.0), metallic=0.62, roughness=0.42),
        "steel": mesh_utils.create_material(f"{prefix}_GalvanizedSteel", (0.42, 0.45, 0.47, 1.0), metallic=0.72, roughness=0.38),
        "red": mesh_utils.create_material(f"{prefix}_BSRRed", (0.72, 0.12, 0.10, 1.0), metallic=0.08, roughness=0.55),
        "reflective": mesh_utils.create_material(f"{prefix}_ReflectiveAmber", (0.92, 0.56, 0.08, 1.0), metallic=0.15, roughness=0.36),
    }


def _build_bench(output: Path) -> None:
    _reset_scene()
    root = _asset_root("ParkBench_GroundPivot")
    mats = _materials("StreetFurniture")
    wood_vertices: list[tuple[float, float, float]] = []
    wood_faces: list[tuple[int, ...]] = []
    frame_vertices: list[tuple[float, float, float]] = []
    frame_faces: list[tuple[int, ...]] = []
    # Five distinct seat slats and four back slats retain a recognizable,
    # lightweight Berlin park-bench silhouette rather than one solid box.
    for index in range(5):
        _append_box(wood_vertices, wood_faces, (0.0, 0.48, -0.20 + index * 0.10), (1.92, 0.055, 0.075))
    for index in range(4):
        _append_box(wood_vertices, wood_faces, (0.0, 0.69 + index * 0.145, 0.245), (1.92, 0.105, 0.055))
    # Two side frames, feet, seat supports, and back uprights.
    for side in (-1.0, 1.0):
        x = side * 0.82
        _append_box(frame_vertices, frame_faces, (x, 0.22, -0.015), (0.07, 0.44, 0.52))
        _append_box(frame_vertices, frame_faces, (x, 0.47, -0.20), (0.075, 0.08, 0.10))
        _append_box(frame_vertices, frame_faces, (x, 0.83, 0.25), (0.07, 0.88, 0.065))
    _mesh_object("Bench_WoodSlats", wood_vertices, wood_faces, mats["wood"], root)
    _mesh_object("Bench_MetalFrame", frame_vertices, frame_faces, mats["metal"], root)
    _finish_asset("street_bench", root, output, Vector((2.3, 1.0, 1.5)))


def _build_bin(output: Path) -> None:
    _reset_scene()
    root = _asset_root("BSRBin_GroundPivot")
    mats = _materials("StreetFurniture")
    body_vertices: list[tuple[float, float, float]] = []
    body_faces: list[tuple[int, ...]] = []
    steel_vertices: list[tuple[float, float, float]] = []
    steel_faces: list[tuple[int, ...]] = []
    red_vertices: list[tuple[float, float, float]] = []
    red_faces: list[tuple[int, ...]] = []
    _append_cylinder(body_vertices, body_faces, (0.0, 0.53, 0.0), 0.27, 0.32, 1.06, segments=12)
    # Narrow raised lid rim and tapered, low-profile top cap.
    _append_cylinder(steel_vertices, steel_faces, (0.0, 1.10, 0.0), 0.34, 0.34, 0.08, segments=12)
    _append_cylinder(red_vertices, red_faces, (0.0, 1.165, 0.0), 0.31, 0.25, 0.07, segments=12)
    # Front access slot and a compact foot-pedal hint, both separate parts.
    _append_box(steel_vertices, steel_faces, (0.0, 0.76, -0.303), (0.34, 0.16, 0.025))
    _append_box(steel_vertices, steel_faces, (0.0, 0.17, -0.33), (0.16, 0.08, 0.12))
    _mesh_object("BSRBin_RedBody", body_vertices, body_faces, mats["red"], root)
    _mesh_object("BSRBin_SteelDetails", steel_vertices, steel_faces, mats["steel"], root)
    _mesh_object("BSRBin_RedLid", red_vertices, red_faces, mats["red"], root)
    _finish_asset("street_bin", root, output, Vector((1.2, 1.2, 1.4)))


def _build_bollard(output: Path) -> None:
    _reset_scene()
    root = _asset_root("Bollard_GroundPivot")
    mats = _materials("StreetFurniture")
    metal_vertices: list[tuple[float, float, float]] = []
    metal_faces: list[tuple[int, ...]] = []
    reflective_vertices: list[tuple[float, float, float]] = []
    reflective_faces: list[tuple[int, ...]] = []
    _append_cylinder(metal_vertices, metal_faces, (0.0, 0.08, 0.0), 0.17, 0.17, 0.16, segments=12)
    _append_cylinder(metal_vertices, metal_faces, (0.0, 0.51, 0.0), 0.105, 0.105, 0.78, segments=12)
    _append_cylinder(metal_vertices, metal_faces, (0.0, 0.91, 0.0), 0.105, 0.085, 0.12, segments=12)
    _append_cylinder(reflective_vertices, reflective_faces, (0.0, 0.73, 0.0), 0.108, 0.108, 0.12, segments=12)
    _mesh_object("Bollard_PowderCoatedBody", metal_vertices, metal_faces, mats["metal"], root)
    _mesh_object("Bollard_ReflectiveBand", reflective_vertices, reflective_faces, mats["reflective"], root)
    _finish_asset("street_bollard", root, output, Vector((0.6, 0.6, 1.2)))


def _finish_asset(asset_name: str, root: bpy.types.Object, output: Path, max_dimensions: Vector) -> None:
    mesh_objects = [obj for obj in bpy.context.scene.objects if obj.type == "MESH" and (obj == root or obj.parent == root)]
    if not mesh_objects:
        raise RuntimeError(f"{asset_name}: no meshes were built")
    triangles = 0
    bounds_min = Vector((float("inf"), float("inf"), float("inf")))
    bounds_max = Vector((float("-inf"), float("-inf"), float("-inf")))
    for obj in mesh_objects:
        report = mesh_utils.validate_mesh(obj, require_manifold=True, require_uv=True)
        triangles += int(report["triangles"])
        for corner in obj.bound_box:
            point = obj.matrix_world @ Vector(corner)
            bounds_min.x = min(bounds_min.x, point.x)
            bounds_min.y = min(bounds_min.y, point.y)
            bounds_min.z = min(bounds_min.z, point.z)
            bounds_max.x = max(bounds_max.x, point.x)
            bounds_max.y = max(bounds_max.y, point.y)
            bounds_max.z = max(bounds_max.z, point.z)
    dimensions = bounds_max - bounds_min
    if triangles < 12 or triangles > TRIANGLE_CAP:
        raise ValueError(f"{asset_name}: triangle budget failed ({triangles}, expected 12..{TRIANGLE_CAP})")
    if abs(bounds_min.z) > 0.02:
        raise ValueError(f"{asset_name}: ground contact pivot offset is {bounds_min.z:.4f} m")
    if any(dimensions[index] <= 0.0 or dimensions[index] > max_dimensions[index] for index in range(3)):
        raise ValueError(f"{asset_name}: fit bounds failed ({tuple(round(v, 3) for v in dimensions)} m; max {tuple(max_dimensions)} m)")
    glb_path = output / f"{asset_name}_lod0.glb"
    blend_path = output / f"{asset_name}.blend"
    bpy.ops.wm.save_as_mainfile(filepath=str(blend_path), check_existing=False)
    mesh_utils.export_glb([root, *mesh_objects], glb_path)
    data = glb_path.read_bytes()
    magic, version, total_length = struct.unpack_from("<4sII", data, 0)
    json_length, json_type = struct.unpack_from("<II", data, 12)
    if magic != b"glTF" or version != 2 or total_length != len(data) or json_type != 0x4E4F534A:
        raise ValueError(f"{asset_name}: malformed exported GLB header")
    gltf = json.loads(data[20 : 20 + json_length].decode("utf-8").rstrip())
    if any(item.get("uri") for key in ("buffers", "images") for item in gltf.get(key, [])):
        raise ValueError(f"{asset_name}: GLB has external buffer/image URIs")
    print(
        f"STREET_FURNITURE_ASSET_OK name={asset_name} triangles={triangles} "
        f"meshes={len(mesh_objects)} dimensions={tuple(round(v, 3) for v in dimensions)} "
        f"min_z={bounds_min.z:.3f} glb_bytes={len(data)}"
    )


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output-dir", type=Path, default=DEFAULT_OUTPUT)
    args = parser.parse_args()
    output = args.output_dir.expanduser().resolve()
    output.mkdir(parents=True, exist_ok=True)
    _build_bench(output)
    _build_bin(output)
    _build_bollard(output)
    print(f"STREET_FURNITURE_BATCH_OK assets=3 output={output}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
