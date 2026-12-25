"""Builds the five junk models that the game shows, and saves them in game/junk/models/.

Run it with a Python that has numpy and Blender's module (bpy), with godot on the PATH:
    python tools/make_junk.py
Each model is one mesh. Its vertex colours hold the paint, with soft contact shadows in the
alpha. The first texture coordinate says how much a spot is like dark glass, the second how
much it is like soft cloth.
"""

import json
import math
import subprocess
import tempfile
from pathlib import Path

import bpy  # noqa: F401  mathutils only loads after bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

ROOT = Path(__file__).resolve().parent.parent
RAYS = 160
# How far a contact shadow reaches, in metres.
SHADOW_REACH = 0.42


def rgb(code):
    return np.array([int(code[i:i + 2], 16) / 255 for i in (0, 2, 4)])


class Part:
    """A smooth surface in one paint. Paint is a colour, or a function of the points.

    Backing is a plain part behind others that only shows through their gaps."""

    def __init__(self, points, faces, paint, glass=0.0, cloth=0.0, backing=False):
        self.points = np.asarray(points, float)
        self.faces = np.asarray(faces, int)
        self.paint = paint
        self.glass = glass
        self.cloth = cloth
        self.backing = backing

    def move(self, x=0.0, y=0.0, z=0.0):
        self.points = self.points + [x, y, z]
        return self

    def turn(self, axis, degrees):
        a = math.radians(degrees)
        c, s = math.cos(a), math.sin(a)
        turns = {
            "x": [[1, 0, 0], [0, c, -s], [0, s, c]],
            "y": [[c, 0, s], [0, 1, 0], [-s, 0, c]],
            "z": [[c, -s, 0], [s, c, 0], [0, 0, 1]],
        }
        self.points = self.points @ np.array(turns[axis]).T
        return self

    def bend(self, change):
        self.points = change(self.points.copy())
        return self

    def normals(self):
        # Bigger faces count for more, which keeps flat sides flat next to a round edge.
        corners = self.points[self.faces]
        across = np.cross(corners[:, 1] - corners[:, 0], corners[:, 2] - corners[:, 0])
        total = np.zeros_like(self.points)
        for corner in range(3):
            np.add.at(total, self.faces[:, corner], across)
        return total / np.maximum(np.linalg.norm(total, axis=1, keepdims=True), 1e-12)


def weld(points, faces):
    points = np.asarray(points, float)
    _, first, where = np.unique(np.round(points, 6), axis=0, return_index=True, return_inverse=True)
    faces = where.reshape(-1)[np.asarray(faces, int)]
    good = (faces[:, 0] != faces[:, 1]) & (faces[:, 1] != faces[:, 2]) & (faces[:, 0] != faces[:, 2])
    return points[first], faces[good]


def grid_faces(rows, columns, start=0):
    faces = []
    for r in range(rows - 1):
        for c in range(columns - 1):
            a = start + r * columns + c
            faces += [[a, a + 1, a + columns], [a + 1, a + columns + 1, a + columns]]
    return faces


def box(size, edge, paint, steps=2, inside=(1, 1, 1), **looks):
    """A box with fat round edges. Inside is how many pieces its flat middle is cut into."""
    half = np.array(size, float) / 2
    edge = min(edge, half.min() - 1e-4)
    inner = half - edge
    lines = []
    for axis in range(3):
        # Even steps around the curve, not along the side.
        curve = edge * np.tan(np.linspace(-math.pi / 4, 0, steps + 1))
        middle = np.linspace(-inner[axis], inner[axis], inside[axis] + 1)
        lines.append(np.unique(np.round(np.concatenate(
            [-inner[axis] + curve, middle, inner[axis] - curve]), 7)))
    points, faces = [], []
    for axis in range(3):
        u, v = (axis + 1) % 3, (axis + 2) % 3
        for side in (-1, 1):
            start = len(points)
            for a in lines[u]:
                for b in lines[v]:
                    p = np.zeros(3)
                    p[axis], p[u], p[v] = side * half[axis], a, b
                    points.append(p)
            sheet = grid_faces(len(lines[u]), len(lines[v]), start)
            faces += [f[::-1] for f in sheet] if side > 0 else sheet
    points = np.array(points)
    middle = np.clip(points, -inner, inner)
    away = points - middle
    away /= np.linalg.norm(away, axis=1, keepdims=True)
    points, faces = weld(middle + away * edge, faces)
    return outward(Part(points, faces, paint, **looks))


def outward(part):
    """Godot sees a face from the side where its corners run clockwise, so all must agree."""
    corners = part.points[part.faces]
    volume = np.einsum("ij,ij->i", corners[:, 0], np.cross(corners[:, 1], corners[:, 2])).sum()
    if volume < 0:
        part.faces = part.faces[:, ::-1]
    return part


def rounded(corners, steps=3):
    """A line through (radius, height, roundness) corners, with each corner rounded off."""
    line = []
    for i, (x, y, r) in enumerate(corners):
        here = np.array([x, y])
        if r == 0 or i in (0, len(corners) - 1):
            line.append(here)
            continue
        back = np.array(corners[i - 1][:2]) - here
        ahead = np.array(corners[i + 1][:2]) - here
        start = here + back / np.linalg.norm(back) * min(r, np.linalg.norm(back) * 0.49)
        end = here + ahead / np.linalg.norm(ahead) * min(r, np.linalg.norm(ahead) * 0.49)
        for t in np.linspace(0, 1, steps + 1):
            line.append((1 - t) ** 2 * start + 2 * t * (1 - t) * here + t * t * end)
    return np.array(line)


def lathe(corners, paint, around=28, steps=3, **looks):
    """Spins a line around the upright axis, like clay on a wheel."""
    line = rounded(corners, steps)
    points = []
    for r, y in line:
        for a in np.linspace(0, math.tau, around + 1):
            points.append([r * math.cos(a), y, r * math.sin(a)])
    points, faces = weld(points, grid_faces(len(line), around + 1))
    return outward(Part(points, faces, paint, **looks))


def tube(path, up, wide, high, paint, steps=8, **looks):
    """A round cord along a closed path. Up is which way is out, at each point."""
    path, up = np.asarray(path, float), np.asarray(up, float)
    along = np.roll(path, -1, axis=0) - np.roll(path, 1, axis=0)
    side = np.cross(along, up)
    side /= np.linalg.norm(side, axis=1, keepdims=True)
    points = []
    for i in list(range(len(path))) + [0]:
        for a in np.linspace(0, math.tau, steps + 1):
            points.append(path[i] + side[i] * wide * math.cos(a) + up[i] * high * math.sin(a))
    points, faces = weld(points, grid_faces(len(path) + 1, steps + 1))
    return outward(Part(points, faces, paint, **looks))


def crate():
    light, main, deep = rgb("ffab33"), rgb("ff9417"), rgb("dd6f0c")
    # The solid middle, seen only as dark gaps between the planks.
    parts = [box((0.66, 0.66, 0.66), 0.02, rgb("a34a08"), 1, backing=True)]
    post, beam = 0.17, 0.155
    for x in (-1, 1):
        for y in (-1, 1):
            parts.append(box((post, 0.8, post), 0.05, light, 2, (1, 4, 1))
                         .move(x * (0.4 - post / 2), 0, y * (0.4 - post / 2)))
            reach = 0.386 - beam / 2
            parts.append(box((0.62, beam, beam), 0.045, main, 2, (3, 1, 1)).move(0, x * reach, y * reach))
            parts.append(box((beam, beam, 0.62), 0.045, main, 2, (1, 1, 3)).move(y * reach, x * reach, 0))
    for face in range(6):
        side = []
        for plank in (-1, 0, 1):
            side.append(box((0.166, 0.56, 0.06), 0.022, deep, 1, (2, 4, 1)).move(plank * 0.172, 0, 0.318))
        side.append(box((0.128, 0.74, 0.06), 0.028, main, 2, (1, 6, 1)).turn("z", -45).move(0, 0, 0.352))
        for part in side:
            if face < 4:
                part.turn("y", 90 * face)
            else:
                part.turn("x", 90 if face == 4 else -90)
            parts.append(part)
    return parts


def toilet():
    main, light, shade = rgb("dac59f"), rgb("e8d8b8"), rgb("b39462")
    water = rgb("1d3f94")
    seat = 0.08
    parts = [
        # Foot, waist and the outside of the bowl, over the rim and down to the water.
        lathe([(0, -0.5, 0), (0.285, -0.5, 0.03), (0.285, -0.435, 0.04), (0.215, -0.39, 0.09),
               (0.205, -0.22, 0.14), (0.375, -0.03, 0.12), (0.385, 0.09, 0.03), (0.25, 0.1, 0.03),
               (0.225, 0.0, 0.05), (0.13, -0.09, 0.04), (0, -0.09, 0)], main, 32, 3).move(z=seat),
        lathe([(0.225, 0.09, 0), (0.225, 0.185, 0.045), (0.412, 0.185, 0.05), (0.412, 0.09, 0.045),
               (0.225, 0.09, 0)], light, 36, 3).move(z=seat),
        lathe([(0, 0.0, 0), (0.12, 0.004, 0), (0.235, 0.0, 0)], water, 28, glass=1.0).move(z=seat),
        # A darker sole, so that it reads as a foot from below.
        lathe([(0, -0.508, 0), (0.2, -0.508, 0), (0.215, -0.49, 0)], shade, 28, 1).move(z=seat),
        box((0.34, 0.2, 0.2), 0.06, main, 2, (2, 1, 1)).move(0, -0.01, -0.27),
        box((0.68, 0.5, 0.27), 0.085, main, 2, (3, 3, 1)).move(0, 0.165, -0.355),
        box((0.745, 0.115, 0.32), 0.05, light, 2, (3, 1, 2)).move(0, 0.448, -0.352),
        lathe([(0, 0.0, 0), (0.088, 0.0, 0), (0.088, 0.034, 0.02), (0, 0.034, 0)], shade, 20).move(0, 0.492, -0.352),
        lathe([(0, 0.02, 0), (0.056, 0.02, 0), (0.054, 0.056, 0.022), (0, 0.06, 0)], light, 18).move(0, 0.492, -0.352),
    ]
    for x in (-1, 1):
        parts.append(box((0.1, 0.07, 0.09), 0.032, shade, 2).move(x * 0.13, 0.17, -0.225))
    return parts


def helmet():
    main, light, deep = rgb("2a58ff"), rgb("4b78ff"), rgb("1538c0")
    glass_low, glass_high = rgb("050a22"), rgb("16307e")
    around, shell = 48, 0.487
    turns = np.linspace(0, math.tau, around + 1)
    # A wide, squarish opening that looks slightly up.
    power = 2.7
    edge = (np.abs(np.cos(turns) / math.radians(57)) ** power
            + np.abs(np.sin(turns) / math.radians(38)) ** power) ** (-1 / power)

    def dome(spread, radius):
        return np.stack([np.cos(turns) * np.sin(spread) * radius,
                         np.sin(turns) * np.sin(spread) * radius,
                         np.cos(spread) * radius], axis=1)

    def patch(rings, radius, paint, **looks):
        points, faces = weld(np.concatenate([dome(r, radius) for r in rings]), grid_faces(len(rings), around + 1))
        part = Part(points, faces, paint, **looks)
        if (part.normals() * points).sum() < 0:
            part.faces = part.faces[:, ::-1]
        return part

    def glass(points):
        high = np.clip((points[:, 1] + 0.25) / 0.6, 0, 1)[:, None]
        return glass_low + (glass_high - glass_low) * high ** 1.6

    lip = edge[:-1] + math.radians(4)
    out = np.stack([np.cos(turns[:-1]) * np.sin(lip), np.sin(turns[:-1]) * np.sin(lip), np.cos(lip)], axis=1)
    parts = [
        patch([edge + (math.pi - edge) * t for t in np.linspace(0, 1, 13) ** 1.15], shell, main),
        patch([(edge + 0.05) * t for t in np.linspace(0, 1, 9)], 0.478, glass, glass=1.0),
        tube(out * 0.478, out, 0.058, 0.044, light, 10),
        # The neck ring, so that it reads as a helmet and not as an eye.
        lathe([(0, -0.5, 0), (0.29, -0.5, 0.035), (0.325, -0.405, 0.04), (0.25, -0.36, 0)], deep, 32),
    ]
    # A raised band over the top, so that the back is not just a plain ball.
    across = [(-0.078, shell - 0.012), (-0.072, 0.499), (-0.045, 0.507), (0, 0.508), (0.045, 0.507), (0.072, 0.499),
              (0.078, shell - 0.012)]
    band = [[x, math.sqrt(r * r - x * x) * math.sin(a), math.sqrt(r * r - x * x) * math.cos(a)]
            for a in np.linspace(math.radians(48), math.radians(222), 25) for x, r in across]
    parts.append(outward(Part(band, grid_faces(25, len(across)), light)))
    tilt = -12
    for part in parts[:3]:
        part.turn("x", tilt)
    for x in (-1, 1):
        parts.append(lathe([(0, 0.545, 0), (0.105, 0.545, 0.035), (0.155, 0.5, 0.03), (0.165, 0.42, 0)], deep, 24)
                     .turn("z", -90 * x))
        parts.append(lathe([(0, 0.562, 0), (0.06, 0.56, 0.02), (0.07, 0.53, 0)], light, 16).turn("z", -90 * x))
    # A painted glint, so the glass shines from every side.
    for size, across, up in ((0.07, -20, 24), (0.03, -34, 12)):
        spot = lathe([(0, 0.004, 0), (size * 0.8, 0.003, 0), (size, -0.004, 0)], rgb("e6f0ff"), 16)
        spot.bend(lambda p: p * [1.5, 1, 0.75]).turn("x", 90).move(z=0.4785)
        parts.append(spot.turn("z", 24).turn("x", -up).turn("y", across).turn("x", tilt))
    return parts


def rocket():
    main, light, deep = rgb("ff7a8c"), rgb("ffd6d0"), rgb("cf3158")
    dark, ember = rgb("3d0a24"), rgb("ff4f86")
    parts = [
        lathe([(0, -0.49, 0), (0.245, -0.49, 0.03), (0.335, -0.1, 0.3), (0.3, 0.27, 0.1), (0.2, 0.27, 0)], main, 32, 4),
        lathe([(0.2, 0.2, 0), (0.335, 0.175, 0.04), (0.362, 0.225, 0.05), (0.27, 0.42, 0.24), (0.085, 0.6, 0.1),
               (0, 0.622, 0)], deep, 32, 4),
        lathe([(0.29, 0.03, 0), (0.33, 0.03, 0.014), (0.327, 0.115, 0.014), (0.29, 0.115, 0)], light, 32, 1),
        lathe([(0.1, -0.44, 0), (0.17, -0.46, 0.03), (0.25, -0.6, 0.02), (0.205, -0.6, 0.02), (0.15, -0.5, 0.02),
               (0, -0.5, 0)], deep, 24, 2),
        lathe([(0, -0.525, 0), (0.08, -0.522, 0), (0.17, -0.515, 0)], lambda p: dark + (ember - dark) * np.clip(
            1.15 - np.hypot(p[:, 0], p[:, 2]) / 0.13, 0, 1)[:, None], 20),
    ]
    parts[-1].faces = parts[-1].faces[:, ::-1] if parts[-1].normals()[:, 1].sum() > 0 else parts[-1].faces

    def sweep(p):
        out = np.clip((p[:, 0] + 0.11) / 0.22, 0, 1)
        p[:, 1] = p[:, 1] * (1 - 0.3 * out) - 0.13 * out
        p[:, 2] *= 1 - 0.2 * out
        return p

    for i in range(4):
        fin = box((0.27, 0.36, 0.12), 0.055, deep, 2, (2, 2, 1)).bend(sweep)
        parts.append(fin.move(0.325, -0.225, 0).turn("y", 45 + 90 * i))
    return parts


def sofa():
    main, light, deep = rgb("147a36"), rgb("269449"), rgb("0b4a20")
    foot = rgb("08321a")

    def puff(amount, axis, size):
        across = [a for a in range(3) if a != axis]

        def change(p):
            fall = np.ones(len(p))
            for a in across:
                fall *= np.clip(1 - (2 * p[:, a] / size[a]) ** 2, 0, 1)
            p[:, axis] += np.sign(p[:, axis]) * fall * amount
            return p
        return change

    def cushion(size, axis, amount, paint):
        cuts = [3, 3, 3]
        cuts[axis] = 1
        return box(size, 0.06, paint, 2, cuts, cloth=1.0).bend(puff(amount, axis, size))

    parts = [
        box((0.9, 0.2, 0.62), 0.05, deep, 2, (4, 1, 3), cloth=1.0).move(0, -0.175, 0.035),
        cushion((0.66, 0.05, 0.4), 1, 0.012, main).move(0, -0.272, 0.03),
        box((1.08, 0.64, 0.25), 0.115, main, 3, (6, 4, 1), cloth=1.0)
        .bend(lambda p: p + np.stack([p[:, 0] * 0, (p[:, 1] > 0.1) * 0.035 * np.cos(p[:, 0] * 2.6), p[:, 0] * 0], 1))
        .move(0, 0.035, -0.3),
    ]
    for x in (-1, 1):
        parts.append(cushion((0.402, 0.17, 0.5), 1, 0.028, light).move(x * 0.196, -0.035, 0.115))
        # Two padded panels, since a sofa in the pile is often seen from behind.
        parts.append(cushion((0.47, 0.5, 0.07), 2, 0.018, light).move(x * 0.243, 0.03, -0.396))
        back = cushion((0.375, 0.29, 0.13), 2, 0.03, light).turn("x", -8).move(x * 0.183, 0.19, -0.165)
        parts.append(back)
        parts.append(lathe([(0, 0.0, 0), (0.032, 0.0, 0), (0.028, 0.018, 0.012), (0, 0.02, 0)], main, 12, cloth=1.0)
                     .turn("x", 90 - 8).move(x * 0.183, 0.19, -0.078))
        # Rolled arms with a round face on the front.
        parts.append(box((0.165, 0.4, 0.53), 0.06, main, 2, (1, 3, 4), cloth=1.0).move(x * 0.472, -0.085, 0.085))
        roll = lathe([(0, -0.275, 0), (0.121, -0.275, 0.045), (0.121, 0.275, 0.045), (0, 0.275, 0)], main, 24, 4,
                     cloth=1.0)
        parts.append(roll.turn("x", 90).move(x * 0.47, 0.095, 0.085))
        parts.append(lathe([(0, 0.0, 0), (0.07, 0.0, 0), (0.066, 0.016, 0.01), (0, 0.02, 0)], deep, 18, cloth=1.0)
                     .turn("x", 90).move(x * 0.47, 0.095, 0.355))
        for z in (-0.3, 0.27):
            parts.append(lathe([(0, -0.33, 0), (0.042, -0.33, 0.015), (0.06, -0.24, 0)], foot, 12, 2)
                         .move(x * 0.44, 0, z))
    return parts


def ray_fan():
    """Directions over half a ball, more of them near the middle, so light is weighed fairly."""
    steps = np.arange(RAYS) + 0.5
    out = np.sqrt(steps / RAYS)
    turn = steps * math.pi * (1 + math.sqrt(5))
    return np.stack([out * np.cos(turn), out * np.sin(turn), np.sqrt(1 - out ** 2)], axis=1)


def assemble(parts):
    points, normals, colours, looks, faces, backing = [], [], [], [], [], []
    count = 0
    for part in parts:
        paint = part.paint(part.points) if callable(part.paint) else np.tile(part.paint, (len(part.points), 1))
        points.append(part.points)
        normals.append(part.normals())
        colours.append(paint)
        looks.append(np.tile([part.glass, part.cloth], (len(part.points), 1)))
        faces.append(part.faces + count)
        backing.append(np.full(len(part.faces), part.backing))
        count += len(part.points)
    return tuple(np.concatenate(each) for each in (points, normals, colours, looks, faces, backing))


def shade(points, normals, faces):
    """How open each point is, from 0 in a deep corner to 1, and which points nobody can see."""
    tree = BVHTree.FromPolygons([Vector(p) for p in points], faces.tolist())
    fan = ray_fan()
    openness = np.zeros(len(points))
    hidden = np.zeros(len(points), bool)
    for i, (point, normal) in enumerate(zip(points, normals)):
        helper = np.array([0.0, 1.0, 0.0]) if abs(normal[1]) < 0.9 else np.array([1.0, 0.0, 0.0])
        side = np.cross(helper, normal)
        side /= np.linalg.norm(side)
        start = Vector(point + normal * 0.004)
        light, free = 0.0, 0
        for ray in fan @ np.stack([side, np.cross(normal, side), normal]):
            distance = tree.ray_cast(start, Vector(ray))[3]
            light += 1 if distance is None else min(distance / SHADOW_REACH, 1) ** 1.5
            free += distance is None
        openness[i] = light / RAYS
        hidden[i] = free < RAYS * 0.02
    # A big face can show in the middle although all its corners are covered.
    for face in faces[hidden[faces].all(axis=1)]:
        middle, normal = points[face].mean(axis=0), normals[face].mean(axis=0)
        normal /= max(np.linalg.norm(normal), 1e-9)
        if tree.ray_cast(Vector(middle + normal * 0.004), Vector(normal))[3] is None:
            hidden[face[0]] = False
            openness[face[0]] = 0.35
    return openness, hidden


def soften(openness, hidden, faces):
    """Fills in the hidden points from their neighbours, then smooths out the speckle."""
    edges = np.concatenate([faces[:, [0, 1]], faces[:, [1, 2]], faces[:, [2, 0]]])
    edges = np.concatenate([edges, edges[:, ::-1]])

    def around(value, known):
        total, count = np.zeros(len(value)), np.zeros(len(value))
        use = edges[known[edges[:, 0]]]
        np.add.at(total, use[:, 1], value[use[:, 0]])
        np.add.at(count, use[:, 1], 1)
        return total / np.maximum(count, 1), count > 0

    value, known = np.where(hidden, 0.0, openness), ~hidden
    for _ in range(12):
        near, found = around(value, known)
        fresh = ~known & found
        value[fresh] = near[fresh] * 0.75
        known |= fresh
    for _ in range(3):
        near, found = around(value, known)
        value = np.where(found, value * 0.5 + near * 0.5, value)
    return value


def build(name, parts, folder):
    points, normals, colours, looks, faces, backing = assemble(parts)
    openness, hidden = shade(points, normals, faces)
    openness = soften(openness, hidden, faces)
    faces = faces[~hidden[faces].all(axis=1) | backing]
    used, faces = np.unique(faces, return_inverse=True)
    faces = faces.reshape(-1, 3)
    data = {
        "points": points[used].round(5).ravel().tolist(),
        "normals": normals[used].round(5).ravel().tolist(),
        "colours": np.column_stack([colours[used], openness[used]]).clip(0, 1).round(4).ravel().tolist(),
        "looks": looks[used].ravel().tolist(),
        # Godot wants the corners the other way around.
        "faces": faces[:, ::-1].ravel().tolist(),
    }
    (folder / f"{name}.json").write_text(json.dumps(data))
    low, high = points[used].min(axis=0).round(3), points[used].max(axis=0).round(3)
    print(f"{name}: {len(faces)} triangles, {len(used)} points, from {low} to {high}")


def main():
    with tempfile.TemporaryDirectory() as made:
        for model in (crate, toilet, helmet, rocket, sofa):
            build(model.__name__, model(), Path(made))
        subprocess.run(["godot", "--headless", "--path", str(ROOT), "-s", "res://tools/save_junk.gd", "--", made],
                       check=True)


if __name__ == "__main__":
    main()
