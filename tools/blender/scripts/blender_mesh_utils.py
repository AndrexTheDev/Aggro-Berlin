"""Small, deterministic bmesh helpers for the game's offline asset builds.

The helpers intentionally do not know about a specific asset. Keep gameplay,
placement, collisions, and animation in Godot; build reusable static meshes here.
"""
from __future__ import annotations

from pathlib import Path
from typing import Iterable

import bmesh
import bpy
from mathutils import Vector


EPSILON = 1.0e-6


def clear_scene() -> None:
    """Remove the startup scene's objects without changing Blender preferences."""
    active = bpy.context.view_layer.objects.active
    if active is not None and active.mode != "OBJECT":
        bpy.ops.object.mode_set(mode="OBJECT")
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    units = bpy.context.scene.unit_settings
    units.system = "METRIC"
    units.scale_length = 1.0
    units.length_unit = "METERS"


def create_material(
    name: str,
    color: tuple[float, float, float, float],
    *,
    metallic: float = 0.0,
    roughness: float = 0.7,
) -> bpy.types.Material:
    """Create a glTF-friendly Principled BSDF material (linear RGBA values)."""
    material = bpy.data.materials.new(name=name)
    material.diffuse_color = color
    material.use_nodes = True
    principled = material.node_tree.nodes.get("Principled BSDF")
    if principled is None:
        raise RuntimeError(f"Material {name!r} has no Principled BSDF node")
    principled.inputs["Base Color"].default_value = color
    principled.inputs["Metallic"].default_value = metallic
    principled.inputs["Roughness"].default_value = roughness
    return material


def _recalculate_bmesh(bm: bmesh.types.BMesh, merge_distance: float = EPSILON) -> None:
    if bm.verts:
        bmesh.ops.remove_doubles(bm, verts=list(bm.verts), dist=merge_distance)
    if bm.edges:
        bmesh.ops.dissolve_degenerate(bm, edges=list(bm.edges), dist=merge_distance)
    if bm.faces:
        bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))


def bevel_edges(
    bm: bmesh.types.BMesh,
    edges: Iterable[bmesh.types.BMEdge],
    width: float,
    *,
    segments: int = 2,
    profile: float = 0.5,
) -> None:
    """Bevel a selected edge set in-place; width is in meters in asset space."""
    selected = [edge for edge in edges if edge.is_valid]
    if width <= 0.0 or not selected:
        return
    if segments < 1:
        raise ValueError("Bevel segments must be at least one")
    bmesh.ops.bevel(
        bm,
        geom=selected,
        offset=width,
        segments=segments,
        profile=profile,
        clamp_overlap=True,
    )


def extrude_faces(
    bm: bmesh.types.BMesh,
    faces: Iterable[bmesh.types.BMFace],
    offset: tuple[float, float, float],
) -> list[bmesh.types.BMFace]:
    """Extrude a face region by a world-local offset vector and return new faces."""
    source = [face for face in faces if face.is_valid]
    if not source:
        return []
    result = bmesh.ops.extrude_face_region(bm, geom=source)
    new_geom = result.get("geom", [])
    new_verts = [element for element in new_geom if isinstance(element, bmesh.types.BMVert)]
    bmesh.ops.translate(bm, verts=new_verts, vec=Vector(offset))
    return [element for element in new_geom if isinstance(element, bmesh.types.BMFace)]


def make_box(
    name: str,
    dimensions: tuple[float, float, float],
    *,
    location: tuple[float, float, float] = (0.0, 0.0, 0.0),
    material: bpy.types.Material | None = None,
    bevel: float = 0.0,
    bevel_segments: int = 2,
    uv: bool = True,
) -> bpy.types.Object:
    """Create a meter-scaled, welded bmesh box with optional bevel and UVs."""
    if any(value <= 0.0 for value in dimensions):
        raise ValueError(f"Box dimensions must be positive, got {dimensions!r}")

    bm = bmesh.new()
    try:
        bmesh.ops.create_cube(bm, size=1.0)
        bmesh.ops.scale(bm, verts=list(bm.verts), vec=Vector(dimensions))
        if bevel > 0.0:
            bevel_edges(bm, list(bm.edges), bevel, segments=bevel_segments)
        _recalculate_bmesh(bm)

        mesh = bpy.data.meshes.new(f"{name}_Mesh")
        bm.to_mesh(mesh)
        mesh.validate(clean_customdata=True)
        mesh.update(calc_edges=True)
    finally:
        bm.free()

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.location = location
    if material is not None:
        obj.data.materials.append(material)
    if uv:
        smart_uv_project(obj)
    return obj


def _activate_object(obj: bpy.types.Object) -> None:
    if bpy.context.view_layer.objects.active is not None:
        bpy.context.view_layer.objects.active.select_set(False)
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj


def smart_uv_project(obj: bpy.types.Object, *, island_margin: float = 0.02) -> None:
    """Create a basic, non-overlapping UV map using Blender's headless UV operator."""
    if obj.type != "MESH":
        raise TypeError(f"UV projection requires a mesh object, got {obj.type}")
    _activate_object(obj)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(island_margin=island_margin)
    bpy.ops.object.mode_set(mode="OBJECT")
    obj.data.update()


def apply_transforms(
    obj: bpy.types.Object,
    *,
    location: bool = False,
    rotation: bool = True,
    scale: bool = True,
) -> None:
    """Apply selected object transforms while retaining the world-space shape."""
    if obj.type != "MESH":
        raise TypeError(f"Transform application requires a mesh object, got {obj.type}")
    _activate_object(obj)
    bpy.ops.object.transform_apply(location=location, rotation=rotation, scale=scale)


def set_origin_to_ground(obj: bpy.types.Object) -> None:
    """Move the mesh origin to its local bottom-center without moving the asset."""
    if obj.type != "MESH" or not obj.data.vertices:
        raise ValueError("Ground pivot requires a non-empty mesh object")
    bottom = min(vertex.co.z for vertex in obj.data.vertices)
    for vertex in obj.data.vertices:
        vertex.co.z -= bottom
    # Compensate in world space so the visible mesh remains exactly in place.
    world = obj.matrix_world.copy()
    world.translation += world.to_3x3() @ Vector((0.0, 0.0, bottom))
    obj.matrix_world = world
    obj.data.update()


def audit_mesh(obj: bpy.types.Object) -> dict[str, int | bool]:
    """Return inexpensive topology/UV counters for build logs and CI assertions."""
    if obj.type != "MESH":
        raise TypeError(f"Mesh audit requires a mesh object, got {obj.type}")
    bm = bmesh.new()
    try:
        bm.from_mesh(obj.data)
        return {
            "vertices": len(bm.verts),
            "edges": len(bm.edges),
            "faces": len(bm.faces),
            "triangles": sum(max(0, len(face.verts) - 2) for face in bm.faces),
            "non_manifold_edges": sum(not edge.is_manifold for edge in bm.edges),
            "zero_area_faces": sum(face.calc_area() <= EPSILON * EPSILON for face in bm.faces),
            "has_uv": len(obj.data.uv_layers) > 0,
        }
    finally:
        bm.free()


def validate_mesh(
    obj: bpy.types.Object,
    *,
    require_manifold: bool = True,
    require_uv: bool = True,
) -> dict[str, int | bool]:
    """Raise on empty, degenerate, unexpectedly open, or un-UV-mapped geometry."""
    report = audit_mesh(obj)
    if report["vertices"] == 0 or report["faces"] == 0 or report["triangles"] == 0:
        raise ValueError(f"{obj.name}: empty mesh: {report}")
    if report["zero_area_faces"]:
        raise ValueError(f"{obj.name}: zero-area faces: {report}")
    if require_manifold and report["non_manifold_edges"]:
        raise ValueError(f"{obj.name}: non-manifold edges: {report}")
    if require_uv and not report["has_uv"]:
        raise ValueError(f"{obj.name}: missing UV map")
    return report


def export_glb(objects: Iterable[bpy.types.Object], filepath: str | Path) -> Path:
    """Export only the supplied objects as a self-contained binary glTF 2.0."""
    selected = [obj for obj in objects if obj is not None and obj.name in bpy.data.objects]
    if not selected:
        raise ValueError("GLB export requires at least one scene object")
    output = Path(filepath).expanduser().resolve()
    if output.suffix.lower() != ".glb":
        raise ValueError(f"Expected a .glb output path, got {output}")
    output.parent.mkdir(parents=True, exist_ok=True)

    bpy.ops.object.select_all(action="DESELECT")
    for obj in selected:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = selected[0]
    bpy.ops.export_scene.gltf(
        filepath=str(output),
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_cameras=False,
        export_lights=False,
        export_yup=True,
    )
    if not output.is_file() or output.stat().st_size < 20:
        raise RuntimeError(f"Blender did not create a valid GLB at {output}")
    return output
