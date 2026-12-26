"""Regenerate dummy.blend and dummy.fbx with Blender -b --factory-startup -P."""

from math import cos, sin, tau
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector


BASE = Path(__file__).resolve().parents[2] / "assets/models/dummy/dummy"
SIDES = 16
# Height and radius of each circular section, from the foot to the crown.
PROFILE = [
    (0, 1.42), (0.06, 1.51), (0.20, 1.55), (0.75, 1.53),
    (1.26, 1.45), (1.74, 1.29), (2.16, 1.08), (2.49, 0.84),
    (2.73, 0.56), (2.86, 0.28),
]
HEAD = ((0, 0, 3.93), 0.94, 16, 10)
# Height, inner edge, outer edge and depth radius from the front silhouette.
HAND = [
    (0.87, 1.91, 2.14, 0.12),
    (0.92, 1.82, 2.22, 0.21),
    (1.05, 1.73, 2.28, 0.28),
    (1.28, 1.68, 2.31, 0.31),
    (1.57, 1.61, 2.29, 0.32),
    (1.90, 1.51, 2.21, 0.31),
    (2.17, 1.38, 2.05, 0.29),
    (2.42, 1.19, 1.81, 0.26),
    (2.56, 1.20, 1.62, 0.20),
    (2.67, 1.30, 1.47, 0.09),
]


def make_hand(bm, side):
    previous = None
    for z, inner, outer, depth in HAND:
        center = side * (inner + outer) / 2
        radius = (outer - inner) / 2
        ring = []
        for i in range(10):
            angle = tau * i / 10
            ring.append(bm.verts.new((center + radius*cos(angle), depth*sin(angle), z)))
        if previous is None:
            bm.faces.new(ring[::-1])
        else:
            for i in range(len(ring)):
                bm.faces.new((previous[i-1], previous[i], ring[i], ring[i-1]))
        previous = ring
    bm.faces.new(ring)


def make_dummy():
    bm = bmesh.new()
    previous = None
    for height, radius in PROFILE:
        ring = []
        for i in range(SIDES):
            angle = tau * i / SIDES
            ring.append(bm.verts.new((radius * cos(angle), radius * sin(angle), height)))
        if previous is None:
            bm.faces.new(ring[::-1])
        else:
            for i in range(SIDES):
                bm.faces.new((previous[i-1], previous[i], ring[i], ring[i-1]))
        previous = ring
    top = bm.verts.new((0, 0, 2.89))
    for i in range(SIDES):
        bm.faces.new((ring[i-1], ring[i], top))

    center, radius, segments, rings = HEAD
    bmesh.ops.create_uvsphere(
        bm, u_segments=segments, v_segments=rings, radius=radius,
        matrix=Matrix.Translation(center), calc_uvs=False,
    )
    for side in (-1, 1):
        make_hand(bm, side)
    for face in bm.faces:
        face.smooth = True
    bm.normal_update()
    mesh = bpy.data.meshes.new("dummy")
    bm.to_mesh(mesh)
    bm.free()
    material = bpy.data.materials.new("Color")
    material.diffuse_color = (0.8, 0.8, 0.8, 1)
    material.roughness = 0.68
    mesh.materials.append(material)
    obj = bpy.data.objects.new("dummy", mesh)
    bpy.context.collection.objects.link(obj)
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    for area in bpy.context.screen.areas:
        if area.type == "VIEW_3D":
            view = area.spaces.active.region_3d
            view.view_location = (0, 0, 2.435)
            view.view_distance = 8
            view.view_perspective = "ORTHO"
            view.view_rotation = (0.70710678, 0.70710678, 0, 0)


def validate():
    obj, = bpy.context.scene.objects
    mesh = obj.data
    assert obj.name == "dummy" and obj.location.length < 1e-5
    assert len(mesh.materials) == 1 and not mesh.uv_layers and not bpy.data.images
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bm.transform(obj.matrix_world)
    assert all(edge.is_manifold and edge.is_contiguous for edge in bm.edges)
    assert all(face.calc_area() > 1e-7 for face in bm.faces)
    assert bm.calc_volume(signed=True) > 0
    assert all(p.use_smooth for p in mesh.polygons)
    center, radius, segments, rings = HEAD
    points = [v.co for v in bm.verts if v.co.z > 2.9]
    assert len(points) == segments * (rings - 1) + 2
    assert all(abs((p - Vector(center)).length - radius) < 1e-5 for p in points)
    for z, inner, outer, depth in HAND:
        for side in (-1, 1):
            xs = [side*v.co.x for v in bm.verts if abs(v.co.z-z) < 1e-5 and side*v.co.x > 0]
            assert len(xs) == 10 and abs(min(xs)-inner) < 1e-5 and abs(max(xs)-outer) < 1e-5
    assert abs(min(v.co.z for v in bm.verts)) < 1e-5
    triangles = len(bm.calc_loop_triangles())
    assert triangles < 1000
    print(f"Verified {obj.name}: {triangles} triangles, dimensions {tuple(obj.dimensions)}")
    bm.free()


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    make_dummy()
    bpy.context.view_layer.update()
    validate()
    BASE.parent.mkdir(parents=True, exist_ok=True)
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(BASE.with_suffix(".blend")), compress=True)
    fbx = str(BASE.with_suffix(".fbx"))
    bpy.ops.export_scene.fbx(
        filepath=fbx, use_selection=True, object_types={"MESH"}, use_triangles=True,
        mesh_smooth_type="FACE", bake_anim=False, apply_scale_options="FBX_SCALE_ALL",
        axis_forward="-Z", axis_up="Y",
    )
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=fbx)
    validate()
