"""Builds logo.glb, the puffy 3D letters of the title and the snow that rests on them.

Run it from the project folder:
    tools/blender.sh tools/make_logo.py
"""

import math
import os
import random

import bpy
from mathutils import Vector
from mathutils.geometry import interpolate_bezier

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FONT = os.path.join(ROOT, "game/fonts/lilita-one.ttf")
OUT = os.path.join(ROOT, "game/title/logo.glb")
# Taller than the font draws them, so the long second word still fills a phone screen.
STRETCH = 1.62
SPACING = 0.026
SOFTEN = 2
GAP = 0.085
KERN = {"PT": -0.02, "TA": -0.06, "KA": -0.03, "AW": -0.07, "WA": -0.07, "AY": -0.07}
# Each layer sticks out by its bevel. The number is stored in the UVs and picks the colour.
LAYERS = [
    {"layer": 0.0, "extrude": 0.05, "bevel": 0.034, "z": 0.235, "holes": True, "steps": 3},
    {"layer": 0.5, "extrude": 0.10, "bevel": 0.075, "z": 0.09, "holes": False, "steps": 2},
    {"layer": 1.0, "extrude": 0.09, "bevel": 0.150, "z": -0.09, "holes": False, "steps": 4},
]


def area(ring) -> float:
    return sum(a.x * b.y - b.x * a.y for a, b in zip(ring, ring[1:] + ring[:1])) / 2


def smooth_ring(spline) -> list:
    """The outline as evenly spaced points with softened corners, so bevels cannot spike."""
    points = spline.bezier_points
    line = []
    for a, b in zip(points, list(points[1:]) + [points[0]]):
        line += interpolate_bezier(a.co, a.handle_right, b.handle_left, b.co, 13)[:-1]
    line = [Vector((p.x, p.y * STRETCH)) for p in line]
    line.append(line[0])
    lengths = [(b - a).length for a, b in zip(line, line[1:])]
    count = max(int(sum(lengths) / SPACING), 12)
    step = sum(lengths) / count
    ring, gone, i = [], 0.0, 0
    for k in range(count):
        while i < len(lengths) - 1 and gone + lengths[i] < k * step:
            gone += lengths[i]
            i += 1
        part = (k * step - gone) / lengths[i] if lengths[i] > 0 else 0.0
        ring.append(line[i].lerp(line[i + 1], min(part, 1.0)))
    for _ in range(SOFTEN):
        ring = [(ring[k - 1] + ring[k] * 2 + ring[(k + 1) % count]) / 4 for k in range(count)]
    return ring


def rings_of(letter: str) -> list:
    text = bpy.data.curves.new("t", "FONT")
    text.body = letter
    text.font = bpy.data.fonts.load(FONT, check_existing=True)
    holder = bpy.data.objects.new("t", text)
    bpy.context.collection.objects.link(holder)
    bpy.context.view_layer.objects.active = holder
    bpy.ops.object.select_all(action="DESELECT")
    holder.select_set(True)
    bpy.ops.object.convert(target="CURVE")
    rings = [smooth_ring(spline) for spline in holder.data.splines]
    bpy.data.objects.remove(holder)
    return rings


def slab(rings: list, look: dict):
    """One layer of a letter, as a mesh."""
    biggest = max(abs(area(ring)) for ring in rings)
    curve = bpy.data.curves.new("t", "CURVE")
    for ring in rings:
        if not look["holes"] and abs(area(ring)) < biggest * 0.5:
            continue
        spline = curve.splines.new("POLY")
        spline.points.add(len(ring) - 1)
        for point, place in zip(spline.points, ring):
            point.co = (place.x, place.y, 0.0, 1.0)
        spline.use_cyclic_u = True
    curve.dimensions = "2D"
    curve.fill_mode = "BOTH"
    curve.extrude = look["extrude"]
    curve.bevel_depth = look["bevel"]
    curve.bevel_resolution = look["steps"]
    holder = bpy.data.objects.new("t", curve)
    bpy.context.collection.objects.link(holder)
    bpy.context.view_layer.objects.active = holder
    bpy.ops.object.select_all(action="DESELECT")
    holder.select_set(True)
    bpy.ops.object.convert(target="MESH")
    for vertex in holder.data.vertices:
        vertex.co.z += look["z"]
    return holder


def letter_object(letter: str, name: str):
    rings = rings_of(letter)
    parts = [slab(rings, look) for look in LAYERS]
    face = parts[0].data
    left = min(v.co.x for v in face.vertices)
    right = max(v.co.x for v in face.vertices)
    top = max(v.co.y for v in face.vertices)
    for part, look in zip(parts, LAYERS):
        mesh = part.data
        while mesh.uv_layers:
            mesh.uv_layers.remove(mesh.uv_layers[0])
        uv = mesh.uv_layers.new(name="UVMap")
        for loop in mesh.loops:
            height = mesh.vertices[loop.vertex_index].co.y / top
            uv.data[loop.index].uv = (look["layer"], height)
    bpy.ops.object.select_all(action="DESELECT")
    for part in parts:
        part.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    joined = bpy.context.view_layer.objects.active
    middle = (left + right) / 2
    for vertex in joined.data.vertices:
        vertex.co.x -= middle
        vertex.co.y -= top / 2
    # Nothing ever sees the back.
    drop_back(joined)
    bpy.ops.object.shade_smooth()
    bpy.ops.object.modifier_add(type="WEIGHTED_NORMAL")
    joined.modifiers[-1].weight = 100
    bpy.ops.object.modifier_apply(modifier=joined.modifiers[-1].name)
    joined.name = name
    return joined, right - left, top


def drop_back(thing) -> None:
    import bmesh

    shape = bmesh.new()
    shape.from_mesh(thing.data)
    bmesh.ops.remove_doubles(shape, verts=shape.verts, dist=0.0004)
    gone = [f for f in shape.faces if f.normal.z < -0.5]
    bmesh.ops.delete(shape, geom=gone, context="FACES")
    shape.to_mesh(thing.data)
    shape.free()


def top_edge(letter_mesh, x: float) -> float:
    """The highest point of the front of the letter above x."""
    best = -9.0
    for edge in letter_mesh.edges:
        a, b = (letter_mesh.vertices[i].co for i in edge.vertices)
        if min(a.z, b.z) < 0.2 or (a.x - x) * (b.x - x) > 0 or a.x == b.x:
            continue
        best = max(best, a.y + (b.y - a.y) * (x - a.x) / (b.x - a.x))
    return best


def snow_for(thing, wide: float, top: float, name: str):
    rng = random.Random(name)
    data = bpy.data.metaballs.new("snow")
    data.resolution = 0.026
    data.threshold = 0.5
    drift = bpy.data.objects.new("snow", data)
    bpy.context.collection.objects.link(drift)
    step = 0.045
    x = -wide / 2 + 0.035
    while x < wide / 2 - 0.02:
        y = top_edge(thing.data, x)
        if y > top * 0.5 - 0.09:
            edge = min(x + wide / 2, wide / 2 - x)
            size = 0.115 + min(edge, 0.12) * 0.42 + rng.uniform(-0.012, 0.02)
            for z in (0.06, 0.17, 0.27):
                ball = data.elements.new()
                ball.co = (x, y + 0.012, z)
                ball.radius = size
            if rng.random() < 0.3:
                for drip in (0.035, 0.075):
                    ball = data.elements.new()
                    ball.co = (x, y - drip, 0.3)
                    ball.radius = 0.085
        x += step
    bpy.context.view_layer.update()
    ready = drift.evaluated_get(bpy.context.evaluated_depsgraph_get())
    mesh = bpy.data.meshes.new_from_object(ready)
    bpy.data.objects.remove(drift)
    snow = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(snow)
    for polygon in mesh.polygons:
        polygon.use_smooth = True
    shrink = snow.modifiers.new("fewer", "DECIMATE")
    shrink.ratio = 0.6
    snow.parent = thing
    return snow


def word(text: str, first: int, size: float, bottom: float, radius: float) -> None:
    """Places a word on an arch, with each letter leaning a little its own way."""
    made = [letter_object(c, f"Letter{first + i:02d}") for i, c in enumerate(text)]
    total = sum(w for _, w, _ in made) + GAP * (len(text) - 1)
    total += sum(KERN.get(a + b, 0.0) for a, b in zip(text, text[1:]))
    x = -total / 2
    for i, (thing, wide, top) in enumerate(made):
        across = (x + wide / 2) * size
        angle = across / radius
        lean = 0.045 * (1 if i % 2 else -1)
        thing.location = (
            math.sin(angle) * radius,
            bottom + (math.cos(angle) - 1) * radius + 0.02 * (1 if i % 2 else -1),
            0.012 * (i % 2),
        )
        thing.rotation_euler = (0, 0, -angle + lean)
        thing.scale = (size, size, size)
        snow_for(thing, wide, top, f"Snow{first + i:02d}")
        x += wide + GAP + (KERN.get(text[i : i + 2], 0.0))
    print(text, "width", total * size)


bpy.ops.wm.read_factory_settings(use_empty=True)
word("CAPTAIN", 0, 1.1, 1.25, 7.0)
word("CHUCKAWAY", 7, 1.0, 0.0, 8.5)
bpy.ops.export_scene.gltf(
    filepath=OUT, export_yup=False, export_apply=True, export_materials="NONE", export_normals=True
)
