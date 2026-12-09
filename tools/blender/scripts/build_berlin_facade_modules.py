#!/usr/bin/env python3
"""Build a compact set of Berlin residential facade-detail prototypes.

The assemblies are visual modules only; generated building shells, cell
anchors, placement, destruction, and runtime variation remain in Godot.
Coordinates are authored as (X, up, depth), stored/exported Blender Z-up.
The facade attachment plane is depth=0; visible details project toward -depth.
"""
from __future__ import annotations

import argparse
import json
import struct
import sys
from pathlib import Path

import bpy
import bmesh
from mathutils import Vector

SCRIPT_DIR = Path(__file__).resolve().parent
sys.path.insert(0, str(SCRIPT_DIR))
import blender_mesh_utils as mesh_utils

DEFAULT_OUTPUT = SCRIPT_DIR.parents[2] / "assets" / "models" / "generated" / "environment"
TRIANGLE_CAP = 1800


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
    x, up, depth = center
    hx, hy, hz = (component * 0.5 for component in size)
    base = len(vertices)
    vertices.extend((
        (x - hx, up - hy, depth - hz), (x + hx, up - hy, depth - hz),
        (x + hx, up + hy, depth - hz), (x - hx, up + hy, depth - hz),
        (x - hx, up - hy, depth + hz), (x + hx, up - hy, depth + hz),
        (x + hx, up + hy, depth + hz), (x - hx, up + hy, depth + hz),
    ))
    faces.extend(tuple(base + index for index in face) for face in (
        (0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4),
        (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7),
    ))


def _mesh_object(
    name: str,
    vertices: list[tuple[float, float, float]],
    faces: list[tuple[int, ...]],
    material: bpy.types.Material,
    parent: bpy.types.Object,
) -> bpy.types.Object:
    mesh = bpy.data.meshes.new(f"{name}_Mesh")
    # Keep the asset-authored facade convention but store actual Blender Z-up.
    mesh.from_pydata([(x, depth, up) for x, up, depth in vertices], [], faces)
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
        "stone": mesh_utils.create_material(f"{prefix}_LightSandstone", (0.58, 0.49, 0.37, 1.0), roughness=0.83),
        "plaster": mesh_utils.create_material(f"{prefix}_WarmPlaster", (0.72, 0.65, 0.53, 1.0), roughness=0.88),
        "frame": mesh_utils.create_material(f"{prefix}_PaintedWindowFrame", (0.19, 0.13, 0.085, 1.0), roughness=0.67),
        "glass": mesh_utils.create_material(f"{prefix}_OpaqueBlueGlass", (0.105, 0.23, 0.29, 1.0), metallic=0.08, roughness=0.28),
        "concrete": mesh_utils.create_material(f"{prefix}_BalconyConcrete", (0.43, 0.43, 0.40, 1.0), roughness=0.91),
        "rail": mesh_utils.create_material(f"{prefix}_DarkMetalRailing", (0.075, 0.09, 0.10, 1.0), metallic=0.58, roughness=0.43),
    }


def _build_altbau_window(output: Path) -> None:
    _reset_scene()
    root = _asset_root("AltbauWindowBay_WallAnchor")
    mats = _materials("BerlinFacade")
    stone_v: list[tuple[float, float, float]] = []
    stone_f: list[tuple[int, ...]] = []
    frame_v: list[tuple[float, float, float]] = []
    frame_f: list[tuple[int, ...]] = []
    glass_v: list[tuple[float, float, float]] = []
    glass_f: list[tuple[int, ...]] = []
    # A tall paired sash with projecting lintel, sill, jambs and a restrained
    # center mullion. The rear plane stays open so it can dress a runtime wall.
    _append_box(stone_v, stone_f, (0.0, 2.58, -0.075), (2.40, 0.16, 0.24))
    _append_box(stone_v, stone_f, (0.0, 0.12, -0.085), (2.42, 0.18, 0.28))
    _append_box(stone_v, stone_f, (-1.12, 1.35, -0.015), (0.14, 2.50, 0.12))
    _append_box(stone_v, stone_f, (1.12, 1.35, -0.015), (0.14, 2.50, 0.12))
    _append_box(frame_v, frame_f, (-0.99, 1.35, -0.085), (0.075, 2.16, 0.09))
    _append_box(frame_v, frame_f, (0.99, 1.35, -0.085), (0.075, 2.16, 0.09))
    _append_box(frame_v, frame_f, (0.0, 2.40, -0.085), (2.05, 0.075, 0.09))
    _append_box(frame_v, frame_f, (0.0, 0.30, -0.085), (2.05, 0.075, 0.09))
    _append_box(frame_v, frame_f, (0.0, 1.35, -0.095), (0.075, 2.05, 0.09))
    _append_box(frame_v, frame_f, (0.0, 1.35, -0.095), (1.97, 0.065, 0.09))
    for x in (-0.49, 0.49):
        _append_box(glass_v, glass_f, (x, 1.35, -0.045), (0.91, 1.93, 0.035))
    _mesh_object("AltbauWindow_StoneTrim", stone_v, stone_f, mats["stone"], root)
    _mesh_object("AltbauWindow_PaintedSash", frame_v, frame_f, mats["frame"], root)
    _mesh_object("AltbauWindow_OpaquePanes", glass_v, glass_f, mats["glass"], root)
    _finish_asset("berlin_altbau_window_bay", root, output, Vector((2.7, 0.5, 2.9)))


def _build_altbau_balcony(output: Path) -> None:
    _reset_scene()
    root = _asset_root("AltbauBalcony_WallAnchor")
    mats = _materials("BerlinFacade")
    concrete_v: list[tuple[float, float, float]] = []
    concrete_f: list[tuple[int, ...]] = []
    rail_v: list[tuple[float, float, float]] = []
    rail_f: list[tuple[int, ...]] = []
    _append_box(concrete_v, concrete_f, (0.0, 0.09, -0.48), (2.0, 0.18, 1.04))
    # Two understated cantilever brackets, attached on the wall side.
    for x in (-0.72, 0.72):
        _append_box(concrete_v, concrete_f, (x, -0.02, -0.13), (0.11, 0.12, 0.28))
        _append_box(concrete_v, concrete_f, (x, 0.0, -0.37), (0.09, 0.09, 0.45))
    front = -0.94
    _append_box(rail_v, rail_f, (0.0, 0.89, front), (2.0, 0.065, 0.075))
    _append_box(rail_v, rail_f, (0.0, 0.28, front), (2.0, 0.055, 0.065))
    for index in range(13):
        x = -0.92 + index * 0.1533
        _append_box(rail_v, rail_f, (x, 0.585, front), (0.035, 0.56, 0.04))
    for side in (-1.0, 1.0):
        _append_box(rail_v, rail_f, (side * 0.965, 0.585, -0.50), (0.04, 0.56, 0.82))
        _append_box(rail_v, rail_f, (side * 0.965, 0.89, -0.50), (0.07, 0.065, 0.86))
    _mesh_object("AltbauBalcony_ConcreteSlab", concrete_v, concrete_f, mats["concrete"], root)
    _mesh_object("AltbauBalcony_MetalRailing", rail_v, rail_f, mats["rail"], root)
    _finish_asset("berlin_altbau_balcony", root, output, Vector((2.3, 1.2, 1.2)))


def _build_plattenbau_loggia(output: Path) -> None:
    _reset_scene()
    root = _asset_root("PlattenbauLoggia_WallAnchor")
    mats = _materials("BerlinFacade")
    concrete_v: list[tuple[float, float, float]] = []
    concrete_f: list[tuple[int, ...]] = []
    rail_v: list[tuple[float, float, float]] = []
    rail_f: list[tuple[int, ...]] = []
    _append_box(concrete_v, concrete_f, (0.0, 0.10, -0.36), (3.0, 0.20, 0.78))
    # Side cheeks and header define a shallow loggia recess without a rear
    # wall; Godot keeps the variable building shell and destruction cells.
    for side in (-1.0, 1.0):
        _append_box(concrete_v, concrete_f, (side * 1.40, 1.33, -0.27), (0.20, 2.46, 0.60))
    _append_box(concrete_v, concrete_f, (0.0, 2.58, -0.28), (2.9, 0.16, 0.56))
    front = -0.70
    _append_box(rail_v, rail_f, (0.0, 0.98, front), (2.78, 0.075, 0.065))
    _append_box(rail_v, rail_f, (0.0, 0.30, front), (2.78, 0.055, 0.055))
    for index in range(17):
        x = -1.30 + index * 0.1625
        _append_box(rail_v, rail_f, (x, 0.64, front), (0.035, 0.62, 0.035))
    _mesh_object("PlattenbauLoggia_ConcreteFrame", concrete_v, concrete_f, mats["concrete"], root)
    _mesh_object("PlattenbauLoggia_MetalRailing", rail_v, rail_f, mats["rail"], root)
    _finish_asset("berlin_plattenbau_loggia", root, output, Vector((3.3, 0.95, 2.9)))


def _finish_asset(asset_name: str, root: bpy.types.Object, output: Path, max_dimensions: Vector) -> None:
    meshes = [obj for obj in bpy.context.scene.objects if obj.type == "MESH" and obj.parent == root]
    triangles = 0
    bounds_min = Vector((float("inf"), float("inf"), float("inf")))
    bounds_max = Vector((float("-inf"), float("-inf"), float("-inf")))
    for obj in meshes:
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
    if not meshes:
        raise RuntimeError(f"{asset_name}: no mesh parts")
    dimensions = bounds_max - bounds_min
    if triangles < 12 or triangles > TRIANGLE_CAP:
        raise ValueError(f"{asset_name}: triangle budget failed ({triangles}, expected 12..{TRIANGLE_CAP})")
    if any(dimensions[index] <= 0.0 or dimensions[index] > max_dimensions[index] for index in range(3)):
        raise ValueError(f"{asset_name}: fit bounds failed ({tuple(round(v, 3) for v in dimensions)} m; max {tuple(max_dimensions)} m)")
    glb_path = output / f"{asset_name}_lod0.glb"
    blend_path = output / f"{asset_name}.blend"
    bpy.ops.wm.save_as_mainfile(filepath=str(blend_path), check_existing=False)
    mesh_utils.export_glb([root, *meshes], glb_path)
    data = glb_path.read_bytes()
    magic, version, total_length = struct.unpack_from("<4sII", data, 0)
    json_length, json_type = struct.unpack_from("<II", data, 12)
    if magic != b"glTF" or version != 2 or total_length != len(data) or json_type != 0x4E4F534A:
        raise ValueError(f"{asset_name}: malformed GLB header")
    gltf = json.loads(data[20 : 20 + json_length].decode("utf-8").rstrip())
    if any(item.get("uri") for key in ("buffers", "images") for item in gltf.get(key, [])):
        raise ValueError(f"{asset_name}: GLB contains external URIs")
    print(
        f"BERLIN_FACADE_ASSET_OK name={asset_name} triangles={triangles} "
        f"meshes={len(meshes)} dimensions={tuple(round(v, 3) for v in dimensions)} "
        f"glb_bytes={len(data)}"
    )


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output-dir", type=Path, default=DEFAULT_OUTPUT)
    args = parser.parse_args()
    output = args.output_dir.expanduser().resolve()
    output.mkdir(parents=True, exist_ok=True)
    _build_altbau_window(output)
    _build_altbau_balcony(output)
    _build_plattenbau_loggia(output)
    print(f"BERLIN_FACADE_BATCH_OK assets=3 output={output}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
