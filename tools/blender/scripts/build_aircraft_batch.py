#!/usr/bin/env python3
"""Build the first modular low-poly aircraft GLB batch.

The three assets are visual geometry only. Godot keeps vehicle physics,
colliders, cameras, gameplay and rotor animation. Geometry is authored in
meters, Blender Z-up, with local -Y facing forward; the GLB exporter converts
to the game's Y-up/-Z-forward convention. The top-level asset origin is at
the wheel/skid contact plane (Z=0).

Run with the pinned bpy environment:
    python tools/blender/scripts/build_aircraft_batch.py
"""
from __future__ import annotations

import argparse
import json
import math
import struct
import sys
from pathlib import Path

import bpy
import bmesh
from mathutils import Vector

SCRIPT_DIR = Path(__file__).resolve().parent
sys.path.insert(0, str(SCRIPT_DIR))
import blender_mesh_utils as mesh_utils

DEFAULT_OUTPUT = SCRIPT_DIR.parents[2] / "assets" / "models" / "generated" / "vehicles"
TRIANGLE_CAP = 5000


def _mesh_object(
    name: str,
    vertices: list[tuple[float, float, float]],
    faces: list[tuple[int, ...]],
    materials: list[bpy.types.Material],
    *,
    material_ids: list[int] | None = None,
    location: tuple[float, float, float] = (0.0, 0.0, 0.0),
    parent: bpy.types.Object | None = None,
    merge_doubles: bool = True,
) -> bpy.types.Object:
    mesh = bpy.data.meshes.new(f"{name}_Mesh")
    mesh.from_pydata(vertices, [], faces)
    mesh.update(calc_edges=True)
    for material in materials:
        mesh.materials.append(material)
    if material_ids is not None:
        if len(material_ids) != len(mesh.polygons):
            raise ValueError(f"{name}: material assignment count does not match faces")
        for polygon, material_id in zip(mesh.polygons, material_ids):
            polygon.material_index = material_id
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.location = location
    if parent is not None:
        obj.parent = parent
    bm = bmesh.new()
    try:
        bm.from_mesh(mesh)
        if bm.verts and merge_doubles:
            bmesh.ops.remove_doubles(bm, verts=list(bm.verts), dist=mesh_utils.EPSILON)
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


def _loft_body(
    name: str,
    stations: list[tuple[float, float, float, float]],
    materials: list[bpy.types.Material],
    *,
    parent: bpy.types.Object,
    ring_segments: int = 12,
    side_stripe: bool = False,
) -> bpy.types.Object:
    """Closed tapered fuselage; station=(forward-axis Y, half-width, half-height, center Z)."""
    vertices: list[tuple[float, float, float]] = []
    faces: list[tuple[int, ...]] = []
    face_materials: list[int] = []
    for y, rx, rz, cz in stations:
        for ring_index in range(ring_segments):
            angle = (2.0 * math.pi * ring_index) / ring_segments
            vertices.append((rx * math.cos(angle), y, cz + rz * math.sin(angle)))
    for station_index in range(len(stations) - 1):
        y_mid = (stations[station_index][0] + stations[station_index + 1][0]) * 0.5
        for ring_index in range(ring_segments):
            a = station_index * ring_segments + ring_index
            b = station_index * ring_segments + (ring_index + 1) % ring_segments
            c = (station_index + 1) * ring_segments + (ring_index + 1) % ring_segments
            d = (station_index + 1) * ring_segments + ring_index
            faces.append((a, b, c, d))
            # Optional painted police side stripe, assigned as a real material
            # band on the fuselage shell rather than a coplanar overlay mesh.
            stripe_face = side_stripe and -1.75 <= y_mid <= 1.75 and ring_index in (0, 1, 5, 6, 7, 11)
            face_materials.append(1 if stripe_face else 0)
    faces.append(tuple(reversed(tuple(range(ring_segments)))))
    face_materials.append(0)
    last = (len(stations) - 1) * ring_segments
    faces.append(tuple(last + i for i in range(ring_segments)))
    face_materials.append(0)
    return _mesh_object(name, vertices, faces, materials, material_ids=face_materials, parent=parent)


def _airfoil_wing(
    name: str,
    span: float,
    root_chord: float,
    tip_chord: float,
    z: float,
    material: bpy.types.Material,
    *,
    parent: bpy.types.Object,
    sweep: float = 0.4,
    thickness: float = 0.16,
) -> bpy.types.Object:
    """Low-poly, closed, tapered swept wing made from airfoil cross-sections."""
    half_span = span * 0.5
    middle_chord = (root_chord + tip_chord) * 0.56
    stations = [
        (-half_span, tip_chord, sweep),
        (-half_span * 0.48, middle_chord, sweep * 0.48),
        (0.0, root_chord, 0.0),
        (half_span * 0.48, middle_chord, sweep * 0.48),
        (half_span, tip_chord, sweep),
    ]
    vertices: list[tuple[float, float, float]] = []
    faces: list[tuple[int, ...]] = []
    section_size = 4
    for x, chord, swept in stations:
        leading = swept - chord * 0.5
        profile = (
            (leading, 0.0),
            (leading + chord * 0.32, thickness * 0.48),
            (leading + chord, 0.0),
            (leading + chord * 0.66, -thickness * 0.32),
        )
        for y_offset, z_offset in profile:
            vertices.append((x, y_offset, z + z_offset))
    for station_index in range(len(stations) - 1):
        for point_index in range(section_size):
            a = station_index * section_size + point_index
            b = station_index * section_size + (point_index + 1) % section_size
            c = (station_index + 1) * section_size + (point_index + 1) % section_size
            d = (station_index + 1) * section_size + point_index
            faces.append((a, b, c, d))
    faces.append(tuple(reversed(tuple(range(section_size)))))
    tip = (len(stations) - 1) * section_size
    faces.append(tuple(tip + i for i in range(section_size)))
    return _mesh_object(name, vertices, faces, [material], parent=parent)


def _fin_prism(
    name: str,
    outline_yz: list[tuple[float, float]],
    thickness: float,
    material: bpy.types.Material,
    *,
    parent: bpy.types.Object,
) -> bpy.types.Object:
    vertices = [(-thickness * 0.5, y, z) for y, z in outline_yz]
    vertices += [(thickness * 0.5, y, z) for y, z in outline_yz]
    count = len(outline_yz)
    faces: list[tuple[int, ...]] = [tuple(reversed(tuple(range(count)))), tuple(count + i for i in range(count))]
    for i in range(count):
        j = (i + 1) % count
        faces.append((i, j, count + j, count + i))
    return _mesh_object(name, vertices, faces, [material], parent=parent)


def _box(name: str, size: tuple[float, float, float], at: tuple[float, float, float], material: bpy.types.Material, parent: bpy.types.Object) -> bpy.types.Object:
    obj = mesh_utils.make_box(name, size, location=at, material=material, bevel=min(size) * 0.06, bevel_segments=1)
    obj.parent = parent
    mesh_utils.apply_transforms(obj)
    mesh_utils.validate_mesh(obj)
    return obj


def _torus(name: str, major: float, minor: float, at: tuple[float, float, float], material: bpy.types.Material, parent: bpy.types.Object, *, rotation: tuple[float, float, float] = (0.0, 0.0, 0.0)) -> bpy.types.Object:
    bpy.ops.mesh.primitive_torus_add(major_segments=12, minor_segments=6, major_radius=major, minor_radius=minor, location=at, rotation=rotation)
    obj = bpy.context.object
    obj.name = name
    obj.data.materials.append(material)
    obj.parent = parent
    mesh_utils.smart_uv_project(obj)
    mesh_utils.apply_transforms(obj)
    mesh_utils.validate_mesh(obj)
    return obj


def _sphere(name: str, scale: tuple[float, float, float], at: tuple[float, float, float], material: bpy.types.Material, parent: bpy.types.Object) -> bpy.types.Object:
    bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, radius=1.0, location=at)
    obj = bpy.context.object
    obj.name = name
    obj.scale = scale
    obj.data.materials.append(material)
    obj.parent = parent
    mesh_utils.apply_transforms(obj)
    mesh_utils.smart_uv_project(obj)
    mesh_utils.validate_mesh(obj)
    return obj


def _asset_root(name: str) -> bpy.types.Object:
    root = bpy.data.objects.new(name, None)
    root.empty_display_type = "PLAIN_AXES"
    bpy.context.scene.collection.objects.link(root)
    return root


def _join_meshes(parent: bpy.types.Object, names: set[str], merged_name: str) -> bpy.types.Object:
    """Merge static sibling meshes while retaining their material slots and UVs."""
    targets = [obj for obj in bpy.context.scene.objects if obj.type == "MESH" and obj.parent == parent and obj.name in names]
    if not targets:
        raise ValueError(f"No source meshes found for merged object {merged_name}")
    bpy.ops.object.select_all(action="DESELECT")
    for obj in targets:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = targets[0]
    if len(targets) > 1:
        bpy.ops.object.join()
    merged = bpy.context.view_layer.objects.active
    merged.name = merged_name
    merged.data.name = f"{merged_name}_Mesh"
    mesh_utils.validate_mesh(merged, require_manifold=True, require_uv=True)
    return merged


def _append_rotor_blade(
    vertices: list[tuple[float, float, float]],
    faces: list[tuple[int, ...]],
    angle: float,
    span: float,
    width: float,
    thickness: float,
    *,
    tail_axis: bool,
) -> None:
    """Append one closed local-pivot blade without welding the hub overlaps."""
    base = len(vertices)
    half_span = span * 0.5
    for radius, tangent, depth in (
        (0.0, -width * 0.5, -thickness * 0.5),
        (half_span, -width * 0.5, -thickness * 0.5),
        (half_span, width * 0.5, -thickness * 0.5),
        (0.0, width * 0.5, -thickness * 0.5),
        (0.0, -width * 0.5, thickness * 0.5),
        (half_span, -width * 0.5, thickness * 0.5),
        (half_span, width * 0.5, thickness * 0.5),
        (0.0, width * 0.5, thickness * 0.5),
    ):
        radial_u = radius * math.cos(angle) - tangent * math.sin(angle)
        radial_v = radius * math.sin(angle) + tangent * math.cos(angle)
        if tail_axis:
            vertices.append((depth, radial_u, radial_v))
        else:
            vertices.append((radial_u, radial_v, depth))
    faces.extend(
        (
            (base + 0, base + 1, base + 2, base + 3),
            (base + 4, base + 7, base + 6, base + 5),
            (base + 0, base + 4, base + 5, base + 1),
            (base + 1, base + 5, base + 6, base + 2),
            (base + 2, base + 6, base + 7, base + 3),
            (base + 3, base + 7, base + 4, base + 0),
        )
    )


def _materials(prefix: str, *, police: bool = False) -> dict[str, bpy.types.Material]:
    if police:
        body = mesh_utils.create_material(f"{prefix}_NavyPaint", (0.035, 0.085, 0.19, 1.0), metallic=0.28, roughness=0.42)
        stripe = mesh_utils.create_material(f"{prefix}_WhitePaint", (0.82, 0.86, 0.9, 1.0), metallic=0.18, roughness=0.46)
    else:
        body = mesh_utils.create_material(f"{prefix}_Paint", (0.72, 0.74, 0.72, 1.0), metallic=0.22, roughness=0.48)
        stripe = mesh_utils.create_material(f"{prefix}_Accent", (0.14, 0.28, 0.42, 1.0), metallic=0.24, roughness=0.46)
    dark = mesh_utils.create_material(f"{prefix}_DarkMetal", (0.075, 0.09, 0.11, 1.0), metallic=0.55, roughness=0.4)
    glass = mesh_utils.create_material(f"{prefix}_OpaqueGlass", (0.12, 0.25, 0.32, 1.0), metallic=0.12, roughness=0.24)
    rubber = mesh_utils.create_material(f"{prefix}_Rubber", (0.025, 0.028, 0.032, 1.0), roughness=0.88)
    return {"body": body, "stripe": stripe, "dark": dark, "glass": glass, "rubber": rubber}


def _build_plane(output: Path) -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mesh_utils.clear_scene()
    mats = _materials("Aircraft")
    root = _asset_root("SmallAircraft_GroundPivot")
    # Fuselage and canopy sit above the wheel contact plane. Forward is -Y.
    stations = [(-4.25, 0.08, 0.10, 1.62), (-3.8, 0.42, 0.44, 1.62), (-2.8, 0.62, 0.58, 1.62), (-1.2, 0.68, 0.68, 1.62), (1.8, 0.58, 0.56, 1.62), (3.6, 0.36, 0.38, 1.62), (4.2, 0.08, 0.10, 1.62)]
    _loft_body("Fuselage", stations, [mats["body"]], parent=root)
    _airfoil_wing("MainWing", 11.0, 1.8, 0.62, 2.12, mats["body"], parent=root, sweep=0.55, thickness=0.20)
    _airfoil_wing("Tailplane", 3.4, 0.92, 0.42, 1.98, mats["body"], parent=root, sweep=0.12, thickness=0.12)
    _fin_prism("VerticalTail", [(3.05, 1.76), (4.05, 1.72), (3.88, 3.12), (3.45, 2.82)], 0.16, mats["body"], parent=root)
    _sphere("Canopy", (0.48, 0.95, 0.46), (0.0, -1.78, 2.12), mats["glass"], root)
    for side in (-1.0, 1.0):
        _box(f"MainGearLeg_{'L' if side < 0 else 'R'}", (0.13, 0.16, 0.76), (side * 1.34, 0.25, 0.54), mats["dark"], root)
        _torus(f"MainWheel_{'L' if side < 0 else 'R'}", 0.15, 0.055, (side * 1.34, 0.25, 0.21), mats["rubber"], root, rotation=(0.0, 1.57079632679, 0.0))
    _box("NoseGearLeg", (0.12, 0.14, 0.62), (0.0, -3.35, 0.44), mats["dark"], root)
    _torus("NoseWheel", 0.13, 0.05, (0.0, -3.35, 0.19), mats["rubber"], root, rotation=(0.0, 1.57079632679, 0.0))
    _join_meshes(root, {"Fuselage", "MainWing", "Tailplane", "VerticalTail"}, "Airframe")
    _join_meshes(root, {"MainGearLeg_L", "MainGearLeg_R", "NoseGearLeg"}, "LandingGear")
    _join_meshes(root, {"MainWheel_L", "MainWheel_R", "NoseWheel"}, "Wheels")
    _finish_asset("small_aircraft", root, output)


def _rotor(name: str, hub: tuple[float, float, float], material: bpy.types.Material, parent: bpy.types.Object, *, span: float, width: float, tail_axis: bool = False) -> bpy.types.Object:
    rotor = bpy.data.objects.new(name, None)
    rotor.empty_display_type = "CIRCLE"
    rotor.location = hub
    rotor.parent = parent
    bpy.context.scene.collection.objects.link(rotor)
    vertices: list[tuple[float, float, float]] = []
    faces: list[tuple[int, ...]] = []
    for index in range(4):
        _append_rotor_blade(
            vertices,
            faces,
            index * math.pi * 0.5,
            span,
            width,
            0.07,
            tail_axis=tail_axis,
        )
    _mesh_object(
        f"{name}_Blades",
        vertices,
        faces,
        [material],
        parent=rotor,
        merge_doubles=False,
    )
    return rotor


def _build_helicopter(output: Path, *, police: bool) -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mesh_utils.clear_scene()
    prefix = "PoliceHeli" if police else "Helicopter"
    mats = _materials(prefix, police=police)
    root = _asset_root(f"{prefix}_GroundPivot")
    body_stations = [(-2.75, 0.10, 0.12, 1.42), (-2.25, 0.72, 0.60, 1.42), (-1.4, 0.92, 0.78, 1.42), (0.9, 0.90, 0.74, 1.42), (2.25, 0.62, 0.58, 1.42), (2.65, 0.20, 0.20, 1.42)]
    body_materials = [mats["body"], mats["stripe"]] if police else [mats["body"]]
    _loft_body("Fuselage", body_stations, body_materials, parent=root, side_stripe=police)
    _sphere("Canopy", (0.72, 0.82, 0.58), (0.0, -1.72, 1.72), mats["glass"], root)
    _loft_body("TailBoom", [(1.65, 0.36, 0.34, 1.48), (3.4, 0.22, 0.22, 1.55), (5.95, 0.10, 0.11, 1.66)], [mats["body"]], parent=root, ring_segments=8)
    _fin_prism("TailFin", [(5.0, 1.62), (6.15, 1.58), (5.92, 2.62), (5.52, 2.48)], 0.12, mats["body"], parent=root)
    for side in (-1.0, 1.0):
        _box(f"SkidRail_{'L' if side < 0 else 'R'}", (0.12, 4.25, 0.12), (side * 0.88, 0.0, 0.06), mats["dark"], root)
        _box(f"SkidStrutFront_{'L' if side < 0 else 'R'}", (0.11, 0.12, 1.12), (side * 0.88, -1.25, 0.65), mats["dark"], root)
        _box(f"SkidStrutRear_{'L' if side < 0 else 'R'}", (0.11, 0.12, 1.12), (side * 0.88, 1.20, 0.65), mats["dark"], root)
    # Keep the swept rotor inside the 10 m longitudinal fit envelope when
    # combined with the rearward tail boom and tail rotor.
    _rotor("MainRotorPivot", (0.0, 0.0, 2.72), mats["dark"], root, span=6.5, width=0.28)
    _rotor("TailRotorPivot", (0.42, 5.88, 1.72), mats["dark"], root, span=1.6, width=0.18, tail_axis=True)
    if police:
        _box("SearchlightHousing", (0.40, 0.42, 0.28), (0.0, -2.35, 0.82), mats["dark"], root)
        _join_meshes(root, {"Fuselage", "TailBoom", "TailFin"}, "Airframe")
        _join_meshes(root, {"SkidRail_L", "SkidRail_R", "SkidStrutFront_L", "SkidStrutFront_R", "SkidStrutRear_L", "SkidStrutRear_R"}, "Skids")
        _finish_asset("police_helicopter", root, output)
    else:
        _join_meshes(root, {"Fuselage", "TailBoom", "TailFin"}, "Airframe")
        _join_meshes(root, {"SkidRail_L", "SkidRail_R", "SkidStrutFront_L", "SkidStrutFront_R", "SkidStrutRear_L", "SkidStrutRear_R"}, "Skids")
        _finish_asset("helicopter", root, output)


def _finish_asset(asset_name: str, root: bpy.types.Object, output: Path) -> None:
    objects = [obj for obj in bpy.context.scene.objects if obj == root or obj.parent == root or (obj.parent is not None and obj.parent.parent == root)]
    mesh_objects = [obj for obj in objects if obj.type == "MESH"]
    if not mesh_objects:
        raise RuntimeError(f"{asset_name}: no mesh objects were built")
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
    if triangles < 200 or triangles > TRIANGLE_CAP:
        raise ValueError(f"{asset_name}: triangle budget failed ({triangles}, target 200..{TRIANGLE_CAP})")
    if abs(bounds_min.z) > 0.02:
        raise ValueError(f"{asset_name}: contact surface is {bounds_min.z:.4f} m from the ground pivot")
    per_asset_bounds = {
        "small_aircraft": Vector((12.0, 10.0, 4.0)),
        "helicopter": Vector((11.0, 10.0, 4.0)),
        "police_helicopter": Vector((11.0, 10.0, 4.0)),
    }
    max_dimensions = per_asset_bounds[asset_name]
    if any(dimensions[index] <= 0.0 or dimensions[index] > max_dimensions[index] for index in range(3)):
        raise ValueError(f"{asset_name}: fit bounds failed ({tuple(round(v, 3) for v in dimensions)} m; max {tuple(max_dimensions)} m)")
    glb_path = output / f"{asset_name}_lod0.glb"
    blend_path = output / f"{asset_name}.blend"
    bpy.ops.wm.save_as_mainfile(filepath=str(blend_path), check_existing=False)
    mesh_utils.export_glb(objects, glb_path)
    data = glb_path.read_bytes()
    magic, version, total_length = struct.unpack_from("<4sII", data, 0)
    json_length, json_type = struct.unpack_from("<II", data, 12)
    if magic != b"glTF" or version != 2 or total_length != len(data) or json_type != 0x4E4F534A:
        raise ValueError(f"{asset_name}: malformed exported GLB header")
    gltf = json.loads(data[20 : 20 + json_length].decode("utf-8").rstrip())
    external_uris = [item["uri"] for key in ("buffers", "images") for item in gltf.get(key, []) if item.get("uri")]
    if external_uris:
        raise ValueError(f"{asset_name}: GLB has external dependencies: {external_uris}")
    if gltf.get("images"):
        raise ValueError(f"{asset_name}: this untextured material batch unexpectedly contains image maps")
    node_names = {node.get("name", "") for node in gltf.get("nodes", [])}
    if root.name not in node_names or "Airframe" not in node_names:
        raise ValueError(f"{asset_name}: GLB lost root/airframe node names")
    if asset_name != "small_aircraft":
        for pivot in ("MainRotorPivot", "TailRotorPivot"):
            if pivot not in node_names:
                raise ValueError(f"{asset_name}: GLB lost named rotor pivot {pivot}")
    print(f"AIRCRAFT_ASSET_OK name={asset_name} triangles={triangles} meshes={len(mesh_objects)} dimensions={tuple(round(v, 3) for v in dimensions)} min_z={bounds_min.z:.3f} glb_bytes={glb_path.stat().st_size}")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output-dir", type=Path, default=DEFAULT_OUTPUT, help="directory for GLB and source BLEND files")
    args = parser.parse_args()
    output = args.output_dir.expanduser().resolve()
    output.mkdir(parents=True, exist_ok=True)
    _build_plane(output)
    _build_helicopter(output, police=False)
    _build_helicopter(output, police=True)
    print(f"AIRCRAFT_BATCH_OK output={output}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
