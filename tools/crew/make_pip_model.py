"""Builds Pip's moving model, game/crew/pip.glb: a detailed sculpt, a light copy, bones and moves.

It needs Blender's Python package. Run it from the project's folder with:
    uv run --no-project --python 3.11 --with bpy==5.0.1 --with numpy --with scipy --with pillow python tools/crew/make_pip_model.py
Add "draft" for a quick rough one. out=<file.glb> saves it elsewhere, and sheet=<file.png> also draws every pose.
Her head, hair, goggles, tools, mug and the hand that holds it are the very ones of the portraits in make_pip.py. Her legs,
boots, arms and other hand are new. Lengths are in the sculpt's own units, where her head is about 1 across from the middle.
"""
import gc
import math
import os
import sys

import bpy  # bmesh and mathutils only load after bpy
import bmesh
import numpy as np
from scipy import ndimage as ndi, sparse
from scipy.interpolate import PchipInterpolator
from scipy.spatial import cKDTree

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import crew_bake as B
import crew_kit as K
import make_pip as P
from crew_kit import aim, at, gridq, hexc, mix, nrm, smax, smin, spline, sst, turn
from make_pip import BRASS, BRASSL, ER, EYE, HC, HR, INK, TEAL, WHITE
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
from mathutils.geometry import delaunay_2d_cdt

SET = dict(a.split('=', 1) for a in sys.argv[1:] if '=' in a)
DRAFT = 'draft' in sys.argv
OUT = SET.get('out', os.path.join(os.path.dirname(__file__), '../../game/crew/pip.glb'))
FLOOR = -4.95       # the height of her soles, where the middle of her head is 0
PAINTED = .6        # how strongly her portrait's lights are painted into her colours
TALL = 1.60         # metres, to the very top
ANY = (1, 1, 1)     # light shapes take their colour from the sculpt
SIDES = ((-1, 'R'), (1, 'L'))               # her right hand is on the -X side

# Her mood: tired, but quietly amused. Lists are for her right side, then her left.
o = {**P.BASE, **dict(up=(25, 18), lo=(-20, -19), slant=3, skin='#7d4b31', warm='#a86a47', shirt='#d6c09a', strap='#7d4727', gaze=(-7, -1), brow=((.71, .82, .61), (.61, .65, .56)), bag=.35, apple=(.55, .85), dimple=.012, hair1='#351c16', neck=.33,
                     jaw=(.77, .73, .56), chin=(.28, .22, .18), chinz=-.77, yaw=15, pitch=3, roll=-7, lift=.15, gog=(-2, -7),
                     mouth=dict(w=.335, z=-.485, c=.23, skew=.065, hu=.076, hl=.106, x=.02, ou=0, ol=0, teeth=0), smear=((-.68, -.35, .27, .55, .080), (.23, -.68, .15, .5, .055)), mugat=(1.04, -1.03, -1.60), mugtip=(5, 13))}
STARTLED = dict(lipU=(0, .01, .16), lipD=(0, .05, -.27), mouthR=(.13, 0, -.08), smile=(-.13, 0, -.16), jaw=(0, 0, -.10))      # how far each part of her mouth slides when a tap opens it, along her head's own directions
FOLD = 52                                   # where the upper lid slides out from under the brow
UP, LOW = o['up'], o['lo']
_NECK = at(0, 0, -.95)
HM = _NECK @ turn(o['roll'], 'Y') @ turn(o['yaw'], 'Z') @ turn(o['pitch'], 'X') @ Matrix.Scale(o['big'], 4) @ _NECK.inverted()
BO = at(0, 0, o['lift'])                    # her clothes are the portrait's, which sit this much higher than their own numbers
TOP, WAIST, HIPS, BIB = -1.74, -2.66, -.05, .56      # top of the bib, top of the trousers, how far her hips are to her right, half the bib's width

s = K.Scene(draft=DRAFT, size=512, samples=24, h=.03 if DRAFT else .0125)
s.MT['glow'].node_tree.nodes['Principled BSDF'].inputs['Emission Strength'].default_value = .9     # so the glints need no picture of their own
for name, look in dict(gold=dict(rough=.24, metal=.70), silver=dict(rough=.28, metal=.6), skin=dict(rough=.42), dull=dict(rough=.80), satin=dict(rough=.62), lid=dict(rough=.58), eye=dict(rough=.25), cloth=dict(rough=.66), hair=dict(rough=.42), brow=dict(rough=.78), crown=dict(rough=.53), boot=dict(rough=.34), twill=dict(rough=.72), linen=dict(rough=.76)).items():
    s.mat(name, **look)     # the phone shows less gloss than Blender does


def weave(m, ways, gap, tint, deep):
    """gives a cloth its threads, in colour and in bumps. ways are the directions across the threads"""
    nt = m.node_tree; b = nt.nodes['Principled BSDF'].inputs; new, link = nt.nodes.new, nt.links.new; where = new('ShaderNodeTexCoord').outputs['Object']; total = None
    for w in ways:
        d = new('ShaderNodeVectorMath'); d.operation = 'DOT_PRODUCT'; d.inputs[1].default_value = np.array(w) * 2 * math.pi / gap; link(where, d.inputs[0]); q = new('ShaderNodeMath'); q.operation = 'SINE'; link(d.outputs['Value'], q.inputs[0])
        if total:
            a = new('ShaderNodeMath'); a.operation = 'MULTIPLY'; link(total, a.inputs[0]); link(q.outputs[0], a.inputs[1]); q = a
        total = q.outputs[0]
    k = new('ShaderNodeMapRange'); k.inputs['From Min'].default_value = -1; k.inputs['To Min'].default_value = 1 - tint; k.inputs['To Max'].default_value = 1 + tint; link(total, k.inputs['Value'])
    c = new('ShaderNodeVectorMath'); c.operation = 'SCALE'; link(b['Base Color'].links[0].from_socket, c.inputs[0]); link(k.outputs[0], c.inputs['Scale']); link(c.outputs[0], b['Base Color'])
    u = new('ShaderNodeBump'); u.inputs['Strength'].default_value = 1; u.inputs['Distance'].default_value = deep; link(total, u.inputs['Height']); link(u.outputs[0], b['Normal'])


s.mat('inside', rough=.95)      # of her mouth
weave(s.MT['linen'], ((.7, .3, .7), (-.7, .3, .7)), .034, .02, .0006)
_stage = s.stage


def stage(*a, **k):
    """the portrait's lights, with a stronger cyan edge and more light from below than the captain needs, because her skin is dark"""
    _stage(*a, **k)
    for ob, k in zip(s.rig[2:4], (1.9, 1.8)):
        ob.data.energy *= k


s.stage = stage
parts, tucked = [], {}      # tucked is where some parts wait out of sight, after they are baked in full view: a move, or new places for their points


# ------------------------------------------------------------------ tools
def since(n):
    return s.objects[n:]


def part(name, bone, low, hi, **how):
    """one light part made from closed pieces, and the detailed objects it copies"""
    low = low if isinstance(low, list) else [low]
    for ob in low:
        B.outward(ob); ob.hide_render = True
    parts.append(B.Part(name, B.merge(low) if len(low) > 1 else low[0], list(hi), bone, **how))


def without(ob, hidden):
    """takes away the faces that nobody can see. hidden gets the middle of each face, in the object's own numbers"""
    bm = bmesh.new(); bm.from_mesh(ob.data); bm.faces.ensure_lookup_table(); bad = hidden(np.array([f.calc_center_median() for f in bm.faces]))
    bmesh.ops.delete(bm, geom=[f for f, b in zip(bm.faces, bad) if b], context='FACES'); bm.to_mesh(ob.data); bm.free(); ob.data.update(); return ob


def tint(ob, change):
    """repaints a detailed object. change gets its points and their colours, and gives new colours"""
    col = ob.data.color_attributes[0].data; C = np.empty(len(col) * 4, np.float32); col.foreach_get('color', C); C = C.reshape(-1, 4); C[:, :3] = change(B.points(ob), C[:, :3]); col.foreach_set('color', C.ravel())


def light(d, g, count, mw=K.I4, hidden=None):
    ob = s.obj(*K.nets(d.astype(K.F), g), ANY, 'cloth', mw)
    return B.lighten(without(ob, hidden) if hidden else ob, count)


def wrapped(hi, voxel, count, smooth=2, hidden=None):
    for q in hi:        # shapes that face different ways cut holes in each other
        B.outward(q)
    ob = B.wrap(hi, voxel, 10 ** 9, smooth)
    return B.lighten(without(ob, hidden) if hidden else ob, count)


def softer(ob, keep, steps=40):
    """makes the grooves of a detailed shape shallower. keep is how much of them is left"""
    V = B.points(ob); e = np.empty(len(ob.data.edges) * 2, np.int32); ob.data.edges.foreach_get('vertices', e); a, b = e.reshape(-1, 2).T; n = len(V)
    near = sparse.coo_matrix((np.ones(2 * len(a)), (np.r_[a, b], np.r_[b, a])), (n, n)).tocsr(); many = np.asarray(near.sum(1)).clip(1); W = V
    for _ in range(steps):
        W = near @ W / many
    ob.data.vertices.foreach_set('co', (W + (V - W) * keep).ravel()); ob.data.update()


def shrunk(hi, c, axis, reach, rows=20, cols=30):
    """a light ball with its middle at c, shrunk onto detailed shapes from every side. axis points at the end nobody sees"""
    ob = B.merge(hi); tree = BVHTree.FromPolygons([v.co for v in ob.data.vertices], [tuple(f.vertices) for f in ob.data.polygons]); B._bin(ob); M = aim(c, axis); a, b = np.meshgrid(np.linspace(.0, np.pi, rows), np.linspace(0, 2 * np.pi, cols, endpoint=False), indexing='ij')
    way = np.stack([np.sin(a) * np.cos(b), np.sin(a) * np.sin(b), -np.cos(a)], -1); far = np.empty(a.shape)
    for i in np.ndindex(a.shape):
        w = (M.to_3x3() @ Vector(way[i])).normalized(); hit = tree.ray_cast(M.translation + w * reach, -w, reach); far[i] = reach - hit[3] if hit[0] else .3
    far = ndi.gaussian_filter(far, .6, mode=('nearest', 'wrap')); far[[0, -1]] = far[[0, -1]].mean(1, keepdims=True); return s.obj((way * far[..., None]).reshape(-1, 3), gridq(rows, cols, True), ANY, 'cloth', M)


def follow(core, seg, many, n, grow=1.3):
    """a light tube round a detailed one made by sweep() with seg points in each ring"""
    V = B.points(core).reshape(-1, seg, 3); V = V[np.linspace(0, len(V) - 1, many).round().astype(int)][:, np.linspace(0, seg, n, endpoint=False).round().astype(int)]; c = V.mean(1, keepdims=True)
    return s.obj((c + (V - c) * grow).reshape(-1, 3), gridq(many, n, True)[:, ::-1], ANY, 'cloth', core.matrix_world)


def sleeve(hi, a, cols, rows):
    """a light copy of one sculpted sleeve piece: even rings round its length, from 0 to a, with round ends"""
    tree = BVHTree.FromPolygons([v.co for v in hi.data.vertices], [tuple(f.vertices) for f in hi.data.polygons]); q = np.pi / 2
    line = [(0, e) for e in (-q, -q * .66, -q * .33)] + [(z, 0) for z in np.linspace(0, a, rows)] + [(a, e) for e in (q * .33, q * .66, q)]; V = []
    for z, e in line:
        for th in np.linspace(0, 2 * np.pi, cols, endpoint=False):
            w = Vector((math.cos(e) * math.cos(th), math.cos(e) * math.sin(th), math.sin(e))); hit = tree.ray_cast(Vector((0, 0, z)) + w * .6, -w, .6); V.append(hit[0] if hit[0] else w * .2 + Vector((0, 0, z)))
    return s.obj(np.array(V), gridq(len(line), cols, True), ANY, 'cloth', hi.matrix_world)


def ridges(g, lines, tall, wide, back=False):
    """soft folds of cloth, raised along lines seen from the front, or from the back. Each line is points (x, z)"""
    x, z = g.X[:, 0, :], g.Z[:, 0, :]; total = np.zeros(x.shape)
    for q in lines:
        q = spline(q, 40, 2); D = (x[..., None] - q[:, 0]) ** 2 + (z[..., None] - q[:, 1]) ** 2; i = D.argmin(-1); total = np.maximum(total, np.sin(np.pi * (.04 + .92 * i / 39)) ** .7 * np.exp(-(np.sqrt(D.min(-1)) / wide) ** 1.5))
    return (tall * total)[:, None, :].astype(K.F) * (sst(.0, .25, g.Y) if back else sst(.0, -.25, g.Y))


def cast(b, f, start, way, lift=0):
    """where lines coming in from outside first meet the surface. start is the middle that they aim for, way points outwards"""
    start, way = np.broadcast_arrays(np.asarray(start, float), nrm(np.asarray(way, float))); r = np.linspace(1.7, .05, 700); Q = start[:, None] + way[:, None] * r[None, :, None]
    v = b.at(f, Q.reshape(-1, 3)).reshape(len(start), -1); return start + way * (r[np.argmax(v < 0, 1)] + lift)[:, None]


# ------------------------------------------------------------------ head
def eyelids(g, d, c, r, up, lo, roll=0, bag=False):
    """what is left of an eye on her head when the upper lid is a part of its own: the fold it slides under, and the lower lid"""
    x, y, z = g.X - c[0], g.Y - c[1], g.Z - c[2]; rr = np.sqrt(x * x + y * y + z * z); a, b, t = math.radians(FOLD), math.radians(lo), math.radians(roll); zz = -x * math.sin(t) + z * math.cos(t)
    top = y * math.sin(a) + zz * math.cos(a); low = -(y * math.sin(b) + zz * math.cos(b)); lid = np.minimum(smax(rr - (r + .088), -top, .03), smax(rr - (r + .040), -low, .03))
    d = smax(d, -np.maximum(rr - (r + .034), y), .03); d = smin(d, smax(lid, y - .05, .05), .035); return smax(d, -(rr - (r - .004)), .012), lid


class Plain(K.Grid):
    """a block of space where the nostrils are only painted, because small holes fold the texture over and catch pale lines of light"""
    def ell(s, c, r, sym=False):
        return np.full(s.X.shape, 9, K.F) if tuple(r) == (.050, .064, .038) else super().ell(c, r, sym)


def lid(sx, i, n, m):
    """upper eyelid: a slice of a ball, from its edge up and back under the fold"""
    M = HM @ at(sx * EYE[0], EYE[1], EYE[2]) @ turn(-sx * o['slant'], 'Y'); u = np.linspace(math.radians(3), math.radians(177), m); r0 = ER + .052
    vv, uu = np.meshgrid(np.radians(np.linspace(UP[i], UP[i] + 105, n)), u, indexing='ij'); Q = lambda r: np.stack([r * np.cos(uu), -r * np.sin(uu) * np.cos(vv), r * np.sin(uu) * np.sin(vv)], -1).reshape(-1, 3)
    q = gridq(n, m, False); k = n * m; e = np.arange(m - 1); rim = np.stack([e, e + 1, e + 1 + k, e + k], -1); a = np.tile(np.degrees(vv.ravel()) - UP[i], 2); side = np.abs(np.tile(np.cos(uu).ravel(), 2))
    C = np.broadcast_to(mix(hexc(o['skin']), hexc(o['warm']), .30), (2 * k, 3)); C = mix(C, hexc(o['lid']), .7 * np.exp(-(a / 13) ** 2)); C = mix(C, hexc(o['lid']), .55 * sst(.6, 1, side)); C = mix(C, hexc(o['lid']), .35 * sst(18, 62, a))     # darker towards the fold, or a closed eye looks like a ball
    return s.obj(np.r_[Q(r0), Q(r0 - .036)], np.r_[q, q[:, ::-1] + k, rim[:, ::-1]], C, 'lid', M)


def hairline(x, y, z):
    """above 0 where her hair grows, as in make_pip.py"""
    return .60 * y + .80 * z - .350 + .17 * np.clip(np.abs(x) / .92, 0, 1.2) ** 2 * (y < .2)


MOUTH = o['mouth']
_BACK = np.array(HM.inverted())


def lip_line(x):
    """how high the line between her closed lips is"""
    X = np.clip((x - MOUTH['x']) / MOUTH['w'], -1.15, 1.15); return MOUTH['z'] + MOUTH['c'] * .55 * X * X + MOUTH['skew'] * X


def face_bones(side):
    """who carries her face: only a tap opens her mouth, and half a smile lifts one corner. side tells the points of her
    upper lip, 1, from those of her lower lip, -1, because they share one line while her mouth is shut"""
    def share(V):
        p = V @ _BACK[:3, :3].T + _BACK[:3, 3]; x, y, z = p.T; X = np.abs(x - MOUTH['x']) / MOUTH['w']; h = z - lip_line(x); front = sst(-.40, -.62, y); middle = .8 * front * (1 - np.minimum(X, 1) ** 2) ** .7
        lipU = middle * (side > 0) * sst(.25, .05, h); lipD = middle * (side < 0) * sst(-.42, -.08, h); corner = .8 * front * np.minimum(X, 1) ** 2 * np.exp(-(np.maximum(X - 1, 0) / .55) ** 2 - (h / .24) ** 2)
        jaw = (1 - lipU - lipD - corner) * sst(-.02, -.30, z - MOUTH['z']) * sst(-.10, -.50, y) * sst(.80, .30, np.abs(x - MOUTH['x'])) * sst(-1.20, -.98, z)
        return {'lipU': lipU, 'lipD': lipD, 'mouthR': corner * (x < MOUTH['x']), 'smile': corner * (x >= MOUTH['x']), 'jaw': jaw, 'head': 1 - lipU - lipD - corner - jaw}
    return share


def skin(V, C):
    """more warm and cool change in her skin than the portrait needs, because the phone's lights are plain, and freckles that show"""
    x, y, z = V.T; ax = np.abs(x); near = lambda c, r: np.exp(-((ax - c[0]) ** 2 + (y - c[1]) ** 2 + (z - c[2]) ** 2) / r ** 2); front = sst(-.35, -.60, y); clean = sst(.10, .22, C.max(1))
    C = mix(C, hexc('#4a1c22'), .42 * clean * sst(-.30, -.75, z) * sst(-1.1, -.9, z) + .30 * clean * sst(.62, .95, ax) * sst(.25, -.15, z)); C = mix(C, hexc('#c4562f'), clean * (.42 * near((.54, -.86, -.16), .20) + .40 * near((0, -1.18, -.10), .15)))
    C = mix(C, hexc('#d99a62'), clean * (.34 * near((.50, -.88, .00), .11) + .38 * near((.03, -1.20, -.05), .055) + .22 * near((0, -.92, .42), .17) + .16 * near((.05, -.95, o['chinz'] + .03), .10))); rng = np.random.default_rng(5)
    for i in range(34):
        fx, fz, r = (-1, 1)[i % 2] * rng.uniform(.16, .66), rng.normal(-.165, .050), rng.uniform(.011, .018); C = mix(C, hexc('#4a1a0e'), .58 * sst(1.3, .5, np.hypot(x - fx, z - fz) / r) * front * clean)
    return C


def dull(ob):
    """takes the shine off the skin under her nose and along her lips, and some off her forehead, where the violet lamp drew pale lines and patches"""
    V = B.points(ob); f = np.empty(len(ob.data.loops), np.int32); ob.data.loops.foreach_get('vertex_index', f); first = np.empty(len(ob.data.polygons), np.int32); ob.data.polygons.foreach_get('loop_start', first)
    x, y, z = V[f[first]].T; loose = np.random.default_rng(4).uniform(-.14, .14, len(z))       # so that the edge on her forehead is speckled, which looks soft
    ob.data.materials.append(s.MT['dull']); ob.data.materials.append(s.MT['satin']); ob.data.polygons.foreach_set('material_index', np.where((np.abs(x) < .42) & (y < -.55) & (z < -.14) & (z > -.62), 1, np.where((z + loose > .30) & (y + loose < .1), 2, 0)).astype(np.int32)); ob.data.update()


def slit(ob, fine):
    """gives her even lips, parted along their line, so that her own mouth can open. fine is the detailed face they lie on.
    Returns which side of the line each point is on, and the points round it: her right corner, along the top, her left corner, and back below"""
    bm = bmesh.new(); bm.from_mesh(ob.data); bmesh.ops.triangulate(bm, faces=bm.faces); tree = BVHTree.FromPolygons([v.co for v in fine.data.vertices], [tuple(f.vertices) for f in fine.data.polygons]); w = MOUTH['w']
    place = lambda x, h: Vector((x, tree.ray_cast(Vector((x, -2, h + lip_line(x))), Vector((0, 1, 0)))[0].y, h + lip_line(x))); high = lambda c: c.z - lip_line(c.x)
    bm.normal_update(); lips = lambda c: abs(c.x - MOUTH['x']) < w * 1.05 and abs(high(c)) < .11; old = [f for f in bm.faces if (f.normal.y < -.3 or lips(f.calc_center_median())) and all(v.co.y < -.5 and abs(v.co.x - MOUTH['x']) < w * 1.4 and -.21 < high(v.co) < .13 for v in f.verts)]; edge = [e for e in {e for f in old for e in f.edges} if sum(f in old for f in e.link_faces) == 1]; round_ = list(dict.fromkeys(v for e in edge for v in e.verts)); inner = {v for f in old for v in f.verts} - set(round_)
    X = np.linspace(-1, 1, 21); X = (X + np.sin(X * np.pi / 2)) / 2; full = np.sqrt(1 - X * X); new = [(x, 0.) for x in X] + [(x, h * q ** .8) for h in (.5 * MOUTH['hu'], MOUTH['hu'] + .012, -.5 * MOUTH['hl'], -MOUTH['hl'] - .015) for x, q in list(zip(X, full))[1:-1]] + [(sx * 1.10, h) for sx in (-1, 1) for h in (-.045, 0, .045)]
    inside = BVHTree.FromPolygons([(v.co.x, high(v.co), 0) for f in old for v in f.verts], [(3 * i, 3 * i + 1, 3 * i + 2) for i in range(len(old))]); within = lambda x, h: inside.ray_cast(Vector((x, h, -1)), Vector((0, 0, 1)))[0]; near = cKDTree([(v.co.x + (u.co.x - v.co.x) * k, high(v.co) + (high(u.co) - high(v.co)) * k) for v, u in (e.verts for e in edge) for k in np.linspace(0, 1, 9)])
    new = [(MOUTH['x'] + x * w, h) for x, h in new]; new = [place(*q) for i, q in enumerate(new) if i < 21 or within(*q) and near.query(q)[0] > .016]; flat = [(v.co.x, high(v.co)) for v in round_] + [(c.x, high(c)) for c in new]; apart = cKDTree(flat)
    spare = [v.co.copy() for v in inner if apart.query((v.co.x, high(v.co)))[0] > .040]; flat += [(c.x, high(c)) for c in spare]; n = len(round_)
    points, _, faces, first, _, _ = delaunay_2d_cdt([Vector(q) for q in flat], [(round_.index(e.verts[0]), round_.index(e.verts[1])) for e in edge] + [(n + i, n + i + 1) for i in range(20)], [], 0, 1e-6)
    assert len(points) == len(flat) and all(len(q) == 1 for q in first)
    here = round_ + [bm.verts.new(c) for c in new + spare]; here = [here[q[0]] for q in first]; at_ = {q[0]: i for i, q in enumerate(first)}; line = [at_[n + i] for i in range(21)]; below = {i: bm.verts.new(here[i].co) for i in line[1:-1]}; side = {v: -1 for v in below.values()} | {here[i]: 1 for i in line}
    bmesh.ops.delete(bm, geom=old, context='FACES_ONLY')
    for f in faces:
        c = sum((points[i] for i in f), Vector((0, 0))) / 3
        if within(*c):
            q = [below.get(i, here[i]) if c.y < 0 else here[i] for i in f]; a, b, c = [v.co for v in q]; bm.faces.new(q if (b - a).cross(c - a).y < 0 else q[::-1]).smooth = True
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS'); side = np.array([side.get(v, 1 if high(v.co) > 0 else -1) for v in bm.verts]); ring = np.array([v.co[:] for v in [here[i] for i in line] + [below[i] for i in line[-2:0:-1]]])
    bm.to_mesh(ob.data); bm.free(); ob.data.update(); return side, ring


def mouth(ring):
    """what is behind her lips: a dish with a tongue, and her upper teeth. The dish hangs from her lips, so it folds up behind them when they shut.
    It is baked wide open, and folded afterwards"""
    n = len(ring) // 2; w = np.array(HM); shares = face_bones(np.where((np.arange(2 * n) > 0) & (np.arange(2 * n) < n), 1, -1))(ring @ w[:3, :3].T + w[:3, 3]); slide = sum(np.outer(q, STARTLED.get(k, (0, 0, 0))) for k, q in shares.items()); wide = ring + slide

    def dish(P, rows):
        """rings between the edge of her lips and the back of her mouth. Each row is how wide it is, and how deep"""
        c = (P.min(0) + P.max(0)) / 2; return np.array([(P - c) * (k, k, k) + c + (0, deep, 0) for k, deep in rows])
    keys, rows = np.array((0, 1, 2, 3, 4)), np.array(((1, 0), (.95, .018), (.86, .050), (.52, .110), (.003, .125))); t = np.repeat(np.linspace(0, 4, 101), 8 * n); u = np.arange(8 * n) / 4; k = u.astype(int); fine = wide[k] + (wide[(k + 1) % (2 * n)] - wide[k]) * (u - k)[:, None]
    P = dish(fine, PchipInterpolator(keys, rows)(np.linspace(0, 4, 101))).reshape(-1, 3); x, z = P[:, 0] - (wide[:, 0].min() + wide[:, 0].max()) / 2, P[:, 2]; low = wide[:, 2].min()
    C = mix(mix(np.broadcast_to(hexc('#2a0a0c'), P.shape), hexc('#7a1c22'), sst(.1, .8, t)), hexc('#260609'), sst(1.3, 2.7, t)); tongue = np.sqrt((x / .150) ** 2 + ((z - low - .035) / .100) ** 2); C = mix(C, mix(hexc('#cf5c60'), hexc('#8a2630'), sst(.5, 1.0, tongue) + .5 * np.exp(-(x / .012) ** 2) * (z > low + .02)), sst(1.05, .95, tongue) * sst(.7, 1.1, t))
    q = gridq(101, 8 * n, True)[:, ::-1]

    def shell(P, m):    # its hidden back makes it a solid thing, so that the baking can tell its inside from its outside
        return np.concatenate(dish(P, ((1.04, .10), (1.10, .28), (.02, .30)))), gridq(3, m, True)
    B1, Q1 = shell(fine[::16], n // 2); hi = s.obj(np.r_[P, B1], np.r_[q, Q1 + len(P)], np.r_[C, 0 * B1 + hexc('#1c0406')], 'inside', HM)
    L = dish(wide, rows).reshape(-1, 3); B1, Q1 = shell(wide[::4], n // 2); low = s.obj(np.r_[L, B1], np.r_[gridq(5, 2 * n, True)[:, ::-1], Q1 + len(L)], ANY, 'cloth', HM); much = np.r_[np.repeat(rows[:, 0], 2 * n), np.repeat((1, 1, 0), n // 2)]; who = np.r_[np.tile(np.arange(2 * n), 5), np.tile(np.arange(0, 2 * n, 4), 3)]
    part('mouth', lambda V: {**(q := {k: v[who] * much for k, v in shares.items() if k != 'head'}), 'head': 1 - sum(q.values())}, low, [hi], size=1.4, reach=.03, contact=False); tucked['mouth'] = B.points(low) - slide[who] * much[:, None]

    def teeth(cols, rows):
        """a white arch just behind her upper lip, with its lower edge turned in"""
        x, v = np.meshgrid(np.linspace(-.20, .20, cols), np.linspace(0, 1, rows)); line = np.clip(v / .8, 0, 1); inn = np.clip(v / .8 - 1, 0, 1); gap = np.abs((x / .078 + .5) % 1 - .5) * .078
        P = np.stack([x + (wide[:, 0].min() + wide[:, 0].max()) / 2, ring[n // 2, 1] + .042 + .9 * x * x + .05 * inn, wide[:, 2].max() + .02 - (.115 - .9 * x * x) * line - .004 * inn], -1); return s.obj(P.reshape(-1, 3), gridq(rows, cols, False)[:, ::-1], mix(np.broadcast_to(WHITE, (*x.shape, 3)), hexc('#c9a48c'), .75 * np.exp(-(gap / .0035) ** 2)).reshape(-1, 3), 'tooth', HM)
    hi, low = teeth(161, 81), teeth(9, 6); part('teeth', lambda V: {'lipU': np.full(len(V), .76), 'head': np.full(len(V), .24)}, low, [hi], size=1.4, reach=.02, contact=False); tucked['teeth'] = B.points(low) - .76 * np.array(STARTLED['lipU'])


def head():
    keep = K.eyelids, K.Grid; K.eyelids, K.Grid = eyelids, Plain; n = len(s.objects); P.head(s, o, HM); gc.collect(); hi = since(n); assert len(hi) == 29; tint(hi[0], skin); dull(hi[0])
    n, h, s.h = len(s.objects), s.h, .03; P.head(s, {**o, 'fold': 0, 'dimple': 0}, HM); s.h = h; low, extra = s.objects[n], since(n + 1); K.eyelids, K.Grid = keep
    for ob in extra:
        s.objects.remove(ob); B._bin(ob)
    low = without(low, lambda V: (hairline(*V.T) > .10) & (V[:, 2] > -.40 + .25 * V[:, 1]) & ~((np.abs(V[:, 0]) > .80) & (np.abs(V[:, 1] - .05) < .26) & (V[:, 2] < .36)) | (V[:, 2] < -1.45))
    down = np.empty(len(hi[0].data.vertices) * 3); hi[0].data.vertex_normals.foreach_get('vector', down); down = -down[2::3]
    under = lambda V: np.maximum(.8 * sst(.35, .95, down) * sst(-.45, -.80, V[:, 2]), sst(.52, .42, np.hypot(V[:, 0], V[:, 1] - .12)) * sst(-.70, -.95, V[:, 2]) * (1 - .55 * sst(-1.05, -1.5, V[:, 2]))); tint(hi[0], lambda V, C: mix(C, hexc(o['deep']), .55 * under(V)))     # the shade of her jaw on her neck
    low = B.lighten(low, 4600); side, ring = slit(low, hi[0]); part('head', face_bones(side), low, [hi[0]], size=2, reach=.03); part('studs', 'head', [s.ball((sx * .985, .0, -.17), (.05, .05, .05), 'gold', ANY, HM, seg=9) for sx, _ in SIDES], [hi[14], hi[28]], reach=.03)
    for i, (sx, side) in enumerate(SIDES):
        lashes, ball, brow = hi[1 + 14 * i:4 + 14 * i], hi[4 + 14 * i:7 + 14 * i], hi[7 + 14 * i:14 + 14 * i]
        for ob in brow + lashes:
            ob.data.materials[0] = s.MT['brow']     # hair this thin only shines grey
        c = (sx * EYE[0], EYE[1], EYE[2])
        part('eye' + side, 'eye' + side, s.lathe([(0, -ER * .3)] + [(ER * math.sin(a) * 1.01, -ER * math.cos(a) * 1.01) for a in np.radians(np.linspace(105, 180, 6))], 'eye', ANY, HM @ aim(c, (0, -1, 0)), 16), ball, size=1.8, reach=.03)
        part('lid' + side, 'lid' + side, lid(sx, i, 5, 13), [lid(sx, i, 50, 110)], size=1.8, reach=.02, contact=False)
        part('lash' + side, 'lid' + side, [follow(lashes[0], 14, 15, 5, 1.1)] + [follow(q, 8, 3, 3, 1.2) for q in lashes[1:]], lashes, size=1.8, reach=.02, contact=False)
        part('brow' + side, 'brow' + side, B.wrap(brow, .025, 260, 1), brow, size=2.2, reach=.05, contact=False)
    gc.collect(); mouth(ring)


def hair():
    n = len(s.objects); P.hair(s, o, HM); hi = since(n); gc.collect(); hi[0].data.materials[0] = s.MT['crown']; tint(hi[0], lambda V, C: mix(C, hexc('#241009'), .50)); softer(hi[0], .4)     # as brown as the bun, with shallower grooves, or they shine blue
    inside = lambda V: np.linalg.norm((V - HC) / HR, axis=1) < .90
    n = len(s.objects); P.strands(s, o, HM); loose = since(n); inverse = np.array(HM.inverted()); buried = lambda V: inside(V @ inverse[:3, :3].T + inverse[:3, 3])
    part('hair', 'head', wrapped(hi[:1], .035, 1400, 2, buried), hi[:1], size=1.1, reach=.07)
    ax = nrm(np.array(o['bun']) - HC); R = o['bunr']; c = np.array(o['bun']) - ax * R * .82; part('tie', 'bun', s.lathe([(R * .6, -.14), (R * .88, -.05), (R * .86, .0), (R * .7, .08)], 'cloth', ANY, HM @ aim(c, ax), 18), hi[1:2], reach=.04)
    part('bun', 'bun', shrunk(hi[2:28], HM @ Vector(o['bun']), HM.to_3x3() @ Vector(-ax), 1.3), hi[2:28], size=1.2, reach=.08)
    tufts = hi[28:]; part('tufts', 'bun', [follow(q, 64, 6, 3, 1.4) for q in tufts[::4]], tufts, reach=.025)
    part('locks', 'head', [follow(loose[0], 64, 11, 6), follow(loose[4], 64, 10, 6)], loose[:8], size=1.3, reach=.035, contact=False)
    part('curl', 'head', [follow(loose[8], 64, 10, 5), follow(loose[11], 64, 9, 4)], loose[8:14], size=1.3, reach=.03, contact=False)
    part('wisps', 'head', [follow(q, 10, 9, 3, 1.25) for q in loose[14:]], loose[14:], reach=.02, contact=False)
    n = len(s.objects); P.pencil(s, o, HM); hi = since(n); r = .068 * 1.17; f = lambda t: (t - .93) * 1.17; b = o['bun']; roll, lean = o['pencil']
    part('pencil', 'bun', s.lathe([(0, f(0)), (r * .95, f(.27)), (r * .98, f(1.65)), (r * 1.05, f(1.66)), (r * 1.0, f(1.79)), (r * .75, f(1.845)), (0, f(1.867))], 'enamel', ANY, HM @ at(b[0], b[1] - .12, b[2] + .13) @ turn(lean, 'X') @ turn(90 + roll, 'Y'), 8), hi, size=1.8, reach=.03)


GM = HM @ at(*HC) @ turn(o['gog'][0], 'Y') @ turn(o['gog'][1], 'X') @ at(*-HC)


def strap_bones(V):
    """the front of the strap goes where the goggles go, and the rest hugs her head"""
    p = V - np.array((HM @ Vector(HC))[:]); w = sst(.35, .75, -p @ np.array((HM.to_3x3() @ Vector((0, 1, 0)))[:])); return {'goggles': w, 'strap': 1 - w}


def goggles():
    n = len(s.objects); P.goggles(s, o, HM); hi = since(n); assert len(hi) == 32; p, q = P.on_hair((0, 1, -.20), .035); end = s.poly([(-.055, -.122), (.055, -.122), (.055, .122), (-.055, .122)], -.02, .046, 'cloth', hexc('#5a2a14'), GM @ Matrix(P.frame(p, (1, 0, 0), q)), .012); b = np.linspace(-np.pi, np.pi, 31); a = np.abs(b) / np.pi; r = .290
    Q, N = P.on_hair(np.stack([np.sin(b), -np.cos(b), .70 - .90 * sst(.12, .95, a)], -1), .035); part('strap', strap_bones, s.sweep(Q, .108, .036, 'cloth', ANY, seg=6, mw=GM, face=-N), [*hi[:3], end], size=1.1, reach=.05, contact=False)
    cups, detail = [], []
    for i, sx in enumerate((-1, 1)):
        mine = hi[3 + 14 * i:17 + 14 * i]; p, q = P.on_hair((sx * .385, -.86, .68), .05); M = GM @ aim(p, nrm(q + (sx * -.10, -.15, -.14))); detail += mine[:4] + mine[5:]
        cups.append(s.lathe([(r * .92, -.20), (r * 1.09, -.15), (r * 1.10, -.08), (r * 1.26, -.055), (r * 1.27, .02), (r * 1.19, .045), (r * 1.13, .088), (r * 1.00, .078), (r * .945, .030)], 'gold', ANY, M, 22))
        part('lens' + 'RL'[i], 'goggles', s.lathe([(r * .98, .022), (r * .70, .055), (r * .36, .074), (0, .081)], 'gloss', ANY, M, 20), mine[4:5], size=1.6, reach=.03, contact=False)
        q, nn = P.on_hair((sx * .76, -.66, .62), .05); cups.append(s.poly([(-.06, -.12), (.06, -.12), (.06, .12), (-.06, .12)], -.03, .04, 'gold', ANY, GM @ aim(q, nn), .015))
    p, w = P.on_hair((0, -.86, .65), .075)[0], P.on_hair((.13, -.86, .65), .075)[0][0]; cups.append(s.sweep(spline([p + (-w * .8, 0, 0), p + (0, -.045, .02), p + (w * .8, 0, 0)], 5), .042, .042, 'gold', ANY, seg=6, mw=GM)); part('cups', 'goggles', cups, detail + hi[31:], size=1.5, reach=.04, contact=False)


# ------------------------------------------------------------------ clothes
KNEE = ((-.37 + HIPS, .03, -3.68), (.44 + HIPS, .0, -3.68))     # where her knees are, below the clothes' own zero
FOOT = ((-.43, .06), (.45, .02))                                # and the middle of each ankle


# Folds of her trousers, as points (x, z): out from the crotch, over the knees, and bunched above the turn-ups. Then the back
FRONT = [[(-.10, -3.30), (-.28, -3.25), (-.52, -3.27)], [(-.13, -3.40), (-.28, -3.40), (-.44, -3.45)], [(-.02, -3.31), (.16, -3.24), (.44, -3.24)], [(.0, -3.42), (.14, -3.45), (.32, -3.54)],
         [(-.66, -3.94), (-.44, -4.00), (-.20, -3.93)], [(-.68, -4.13), (-.42, -4.09), (-.20, -4.16)], [(-.64, -4.22), (-.45, -4.27), (-.24, -4.21)], [(.18, -3.86), (.40, -3.93), (.64, -3.85)], [(.18, -4.03), (.46, -4.09), (.68, -4.02)], [(.24, -4.22), (.44, -4.18), (.68, -4.25)], [(.66, -2.78), (.54, -2.94), (.40, -3.00)], [(-.76, -2.80), (-.64, -2.93), (-.50, -2.97)]]
REAR = [[(-.68, -3.24), (-.40, -3.36), (-.12, -3.27)], [(-.62, -3.42), (-.38, -3.49), (-.18, -3.43)], [(.60, -3.23), (.32, -3.36), (.02, -3.28)], [(.60, -3.41), (.36, -3.49), (.14, -3.42)], [(-.66, -3.68), (-.42, -3.75), (-.20, -3.68)], [(.66, -3.67), (.42, -3.74), (.18, -3.67)], [(-.66, -3.86), (-.42, -3.84), (-.20, -3.89)], [(.66, -3.88), (.42, -3.86), (.20, -3.90)],
        [(-.66, -4.12), (-.42, -4.16), (-.22, -4.10)], [(.68, -4.10), (.44, -4.15), (.22, -4.09)], [(-.60, -2.60), (-.30, -2.68), (.02, -2.63)], [(.55, -2.52), (.25, -2.58), (-.06, -2.53)]]


def clothes(h, fine):
    """her body in a shirt, and the dungarees over it"""
    b = K.Grid((-1.32, -1.15, -4.52), (1.32, .95, -1.05), h); wave = lambda *k: np.sin(b.X * k[0] + b.Y * k[1] + b.Z * k[2] + k[3])
    f = b.ell((0, .06, -2.13), (.90, .62, .88)); f = smin(f, b.cap((.28, .12, -1.52), (.84, .10, -1.70), .25, .25, True), .22); f = smin(f, b.ell((.34, -.34, -2.20), (.38, .30, .36), True), .20); f = smin(f, b.ell((0, .24, -1.46), (.47, .32, .22)), .16); chest = f
    whole = smin(chest, b.ell((HIPS, .08, -2.95), (.735, .625, .54)), .35) - .056
    for i, sx in enumerate((-1, 1)):
        k, (x, y) = KNEE[i], FOOT[i]; leg = np.minimum(b.cap((sx * .36 + HIPS, .08, -3.05), k, .40, .345), b.cap(k, (x, y, -4.40), .335, .270))
        if fine:
            leg = leg + .010 * np.sin(b.Z * 9 + b.Y * 5 * sx + b.X * 3 + i)
        whole = smin(whole, leg, .13)
    bib = np.maximum(b.AX - (BIB + .20 * sst(TOP - .10, -2.6, b.Z)), b.Z - TOP - .02 * np.cos(b.X * 4)); cut = smin(bib, b.Z - WAIST, .26)
    if fine:
        crease = 1 - np.abs(np.sin(b.AX * 7 - b.Z * 5.5 + .7 * wave(3, 2, 5, 0))) ** .5; f = f - .022 * crease * sst(.55, .82, b.AX) * sst(-2.6, -2.0, b.Z) + .008 * wave(-6, 4, 11, 1.5); f = f - .018 * np.abs(np.sin(b.Z * 9 + b.Y * 2)) * np.exp(-((b.Z + 2.45) / .2) ** 2)
        whole = whole - ridges(b, FRONT, .015, .045) - ridges(b, REAR, .030, .042, True)
    f = smax(f, -np.maximum(b.cap((0, -.02, -1.10), (0, .10, -1.62), o['neck'] * 1.22, o['neck'] * 1.10), b.Y - .26), .05); f = np.maximum(f, -2.85 - b.Z)
    e = smax(np.maximum(whole, -4.36 - b.Z), cut * .9, .035); pocket = smax(chest - .140, np.maximum(b.AX - .27, np.maximum(b.Z - TOP + .17, -(b.Z - TOP + .75))), .03); e = smin(e, np.maximum(pocket, b.Y), .012)
    if fine:        # a waistband, so her middle is not one smooth egg
        e = np.minimum(e, smax(whole - .024, np.abs(b.Z - WAIST + .13) - .095, .016))
    side = np.abs(np.abs(b.X - HIPS) - .335); seat = np.maximum(side - .175, np.maximum(b.Z + 2.80, -(b.Z + 3.16) + .30 * side)); e = np.minimum(e, np.maximum(smax(whole - .026, seat, .014), -b.Y))       # two pockets on the seat
    return b, f.astype(K.F), e.astype(K.F), chest


def cloth_bones(V):
    """which bones carry each point of her clothes. The breast swells when she breathes, and carries nothing else"""
    z = V[:, 2] - o['lift']; feet = sst(-3.2, -4.2, z); low = sst(-2.45, -2.85, z); b = sst(-2.65, -2.2, z) * sst(-1.35, -1.75, z)
    return {'root': feet, 'hips': low * (1 - feet), 'breast': b * (1 - low), 'chest': (1 - b) * (1 - low)}


def body():
    shirt, sd, thread = hexc(o['shirt']), hexc(o['shirtd']), hexc(o['stitch']); b, f, e, chest = clothes(max(.016, s.h), True); n = len(s.objects)
    V, Q = K.nets(f, b); cv = K.cavity(f, b, V); x, y, z = V.T; C = mix(np.broadcast_to(shirt, V.shape), sd, np.clip(-cv * .9, 0, .75)); C = mix(C, WHITE, np.clip(cv * .5 - .1, 0, .5)); s.obj(V, Q, mix(C, INK, .55 * (y < .1) * P.oil(x, z, ((-.66, -1.60, .09, .3, .035),), .7)), 'linen', BO); fs = ndi.gaussian_filter(f, 2)
    for sx, _ in SIDES:
        zz = np.linspace(-1.56, -2.4, 70); P.stitches(s, *b.front(fs, sx * (.80 - .10 * np.sin((zz + 1.5) * 3.2)), zz, .003), mix(shirt, sd, .8), BO)
    shirts = since(n); n = len(s.objects)
    V, Q = K.nets(e, b); cv = K.cavity(e, b, V); x, y, z = V.T; C = mix(np.broadcast_to(hexc(o['cloth']), V.shape), hexc(o['clothd']), np.clip(-cv * .9, 0, .75)); C = mix(C, hexc('#ffc27a'), np.clip(cv * .75 - .32, 0, .42))
    k = KNEE[0]; patch = np.maximum(np.abs(x - k[0]) - .19, np.abs(z - k[2] + .02 + .2 * (x - k[0])) - .17); on = (patch < 0) & (y < 0); C = mix(C, TEAL * 1.15, on * 1.); C = mix(C, hexc('#bff0e4'), on * .55 * (np.abs(((x + z) * 9) % 1 - .5) < .11)); C = mix(C, INK, .60 * (y > .1) * P.oil(x, z, ((.22, -2.98, .20, .5, .050), (-.52, -2.30, .15, -.6, .040)), .7)); C = mix(C, hexc(o['clothd']), .6 * (y < 0) * np.exp(-(np.maximum(patch, 0) / .016) ** 2) * (patch > 0))      # a mended knee
    k = KNEE[1]; C = mix(C, hexc('#ffb469'), .35 * np.exp(-((x - k[0]) ** 2 + (z - k[2]) ** 2) / .16 ** 2) * (y < 0))                                        # and a worn one
    C = mix(C, INK, .70 * (y < 0) * P.oil(x, z, ((-.43, -2.10, .16, .8, .050), (.36, -1.98, .09, -.5, .035), (.28, -3.10, .22, -.5, .055), (.50, -3.98, .14, .7, .045)), .7))
    s.obj(V, Q, C, 'twill', BO); es = ndi.gaussian_filter(e, 1.3).astype(K.F); row = lambda X, Z, col=thread: P.stitches(s, *b.front(es, np.asarray(X), np.asarray(Z), .003), col, BO)
    row(np.linspace(-BIB + .06, BIB - .06, 80), np.full(80, TOP - .055)); row(np.linspace(-.23, .23, 40), np.full(40, TOP - .215)); row(np.linspace(-.23, .23, 40), np.full(40, TOP - .71)); row(np.linspace(-.62, .58, 80), np.full(80, WAIST - .06)); row(np.linspace(-.62, .58, 80), np.full(80, WAIST - .20))
    row(np.full(30, HIPS), np.linspace(WAIST - .22, WAIST - .55, 30)); k = KNEE[0]
    for sx, _ in SIDES:
        zz = np.linspace(TOP - .06, -2.45, 60); row(sx * (BIB - .045 + .20 * sst(TOP - .10, -2.6, zz)), zz); zz = np.linspace(TOP - .20, TOP - .72, 40); row(np.full(40, sx * .235), zz)
        t = np.linspace(0, 1, 40); row(HIPS + sx * (.28 + .42 * t), -2.90 - .32 * t ** 2); zz = np.linspace(-3.4, -4.1, 50); row(np.interp(zz, (-4.4, -3.4), (FOOT[sx > 0][0] + sx * .16, sx * .60 + HIPS)), zz)      # hip pockets and leg seams
    for u, w in ((np.linspace(-.165, .165, 20), .145), (np.linspace(-.165, .165, 20), -.145)):
        row(k[0] + u, k[2] - .02 - .2 * u + w, hexc('#eafff8'))
    for u in (-.165, .165):
        w = np.linspace(-.14, .14, 20); row(np.full(20, k[0] + u), k[2] - .02 - .2 * u + w, hexc('#eafff8'))
    def seam(X, Z):       # the same at the back
        p = cast(b, es, np.stack([np.asarray(X), 0 * Z, np.asarray(Z)], -1), (0, 1, 0), .003); k = np.eye(3) * b.h * 1.5; P.stitches(s, p, nrm(np.stack([b.at(es, p + q) - b.at(es, p - q) for q in k], -1)), thread, BO)
    seam(np.full(40, HIPS), np.linspace(WAIST - .16, -3.14, 40)); seam(np.linspace(-.62, .58, 80), np.full(80, WAIST - .06)); seam(np.linspace(-.62, .58, 80), np.full(80, WAIST - .20))
    for sx, _ in SIDES:
        c = HIPS + sx * .335; w = np.linspace(-.15, .15, 24); seam(c + w, np.full(24, -2.83)); seam(c + w, np.full(24, -2.875)); seam(c + w, -3.135 + .30 * np.abs(w)); zz = np.linspace(-2.90, -3.08, 16); seam(np.full(16, c - .152), zz); seam(np.full(16, c + .152), zz)
    trousers = since(n); g, lf, le, _ = clothes(.04, False)
    part('dungarees', cloth_bones, light(le, g, 2450, BO, lambda V: g.at(lf, V) < -.055), trousers, size=1.1, reach=.06); part('shirt', cloth_bones, light(lf, g, 1000, BO, lambda V: g.at(le, V) < -.03), shirts, size=1, reach=.06, lit=False); gc.collect()

    # straps: over her shoulders from the bib to the back of the dungarees, with stitches along both edges
    soft = ndi.gaussian_filter(chest, .05 / b.h); across = np.array([-1.18, -1.0, 0, 1.0, 1.18]); ang = np.radians(np.linspace(6, 176, 20)); outs = np.array([.006, .062, .070, .062, .006])
    for sx, side in SIDES:
        w, a = np.meshgrid(across, ang, indexing='ij'); x = sx * (.475 + .06 * np.sin(a)) + sx * .118 * np.clip(w, -1, 1) - 0 * a; w2 = np.repeat(outs[:, None], len(ang), 1)
        G = cast(b, soft, np.stack([x, np.full(x.shape, .10), np.full(x.shape, -1.86)], -1).reshape(-1, 3), np.stack([0 * a, -np.cos(a), np.sin(a)], -1).reshape(-1, 3)) + np.stack([0 * a, -np.cos(a), np.sin(a)], -1).reshape(-1, 3) * w2.reshape(-1, 1)

        def paint(A, U):
            d = (np.abs(A) - .72) / .075; dash = (np.abs(d) < 1) & ((U * 30) % 1 < .66) & (np.abs(A) < 1); c = mix(np.broadcast_to(hexc(o['cloth']), (*A.shape, 3)), hexc(o['clothd']), .55 * sst(.92, 1.1, np.abs(A)) + .15 * (np.sin(U * 260) > .5) * (np.abs(d) > 1))
            return mix(c, thread, dash * 1.), .008 * dash, dict(cloth=np.ones(A.shape, bool))
        low, hi = B.strip(s, (G + (0, 0, o['lift'])).reshape(5, -1, 3), across * 1.0, paint); part('strap' + side, cloth_bones, low, [hi], size=1.2, reach=.03, laid=True)
        # its brass buckle
        p, q = b.front(ndi.gaussian_filter(chest, 2), sx * .455, TOP - .075, .085); L = BO @ aim(p[0], q[0]) @ turn(-sx * 4, 'Z'); n = len(s.objects)
        s.lathe([(0, -.03), (.066, -.03), (.072, .015), (.056, .032), (.040, .020), (0, .024)], 'gold', BRASS, L, 36); s.poly(K.star(.030), .016, .034, 'gold', BRASSL, L, .008)
        ring = [(0, -.125, .02), (.075, -.10, .02), (.10, .0, .03), (.088, .13, .045), (.125, .20, .05), (.115, .285, .05), (0, .30, .05), (-.115, .285, .05), (-.125, .20, .05), (-.088, .13, .045), (-.10, 0, .03), (-.075, -.10, .02), (0, -.125, .02)]
        s.sweep(spline(ring, 150), .021, .021, 'gold', BRASS, seg=14, mw=L, face=(0, 0, 1)); s.sweep(np.linspace((-.12, .205, .052), (.12, .205, .052), 20), .021, .021, 'gold', BRASSL, seg=12, mw=L, face=(0, 0, 1)); hi = since(n)
        part('buckle' + side, 'breast', [s.lathe([(.075, -.03), (.070, .025), (0, .032)], 'gold', ANY, L, 10), s.sweep(np.array(ring), .023, .023, 'gold', ANY, seg=4, mw=L, face=(0, 0, 1)), s.sweep(np.linspace((-.12, .205, .052), (.12, .205, .052), 2), .023, .023, 'gold', ANY, seg=4, mw=L, face=(0, 0, 1))], hi, size=1.4, reach=.025)
    n = len(s.objects); P.tools(s, b, es, TOP - .03, BO); hi = since(n); assert len(hi) == 10
    buried = lambda V: b.at(e, V - (0, 0, o['lift'])) < -.02      # the spanner is too thin for wrap(), which tears it
    part('tools', 'breast', [B.lighten(without(B.merge(hi[:1]), buried), 320), wrapped([hi[3]], .018, 240, 1, buried)], [hi[0], hi[3]], size=1.8, reach=.03)
    part('driver', 'breast', s.lathe([(.05, -.03), (.056, .03), (.063, .12), (.046, .185), (0, .208)], 'enamel', ANY, hi[1].matrix_world, 9), hi[1:3], size=1.8, reach=.03)
    p, q = b.front(ndi.gaussian_filter(chest, 2), -.50, TOP + .33, .078)        # her gear badge, on the strap
    for ob in hi[8:]:
        ob.matrix_world = BO @ aim(p[0], q[0])
    part('badge', 'chest', s.lathe([(.092, -.03), (.090, .020), (.048, .032), (0, .036)], 'gold', ANY, BO @ aim(p[0], q[0]), 12), hi[8:], size=2, reach=.025)
    a = np.linspace(0, 2 * np.pi, 18, endpoint=False); p, q = b.front(es, 0, TOP - .375, .006); part('name', 'breast', s.poly(np.stack([.185 * np.cos(a), .100 * np.sin(a)], -1), -.03, .020, 'cloth', ANY, BO @ aim(p[0], q[0]) @ turn(-4, 'Z')), hi[4:8], size=2.4, reach=.02)
    n = len(s.objects); P.neckline(s, o, BO, b, fs, shirt, sd); hi = since(n); part('collar', 'chest', [collar(sx) for sx, _ in SIDES], hi, size=1.1, reach=.045)


def collar(sx, n=9, m=4):
    """a light copy of one wing of her shirt collar, with some thickness"""
    k = o['neck']; a = np.linspace(.20, math.pi, n)[:, None]; v = np.linspace(0, 1, m)[None]; L = .20 + .24 * np.exp(-((a - .52) / .34) ** 2); lean = .55 + .25 * np.exp(-(a / .7) ** 2)
    r = k * 1.12 + .02 + L * v * lean + .035 * np.sin(v * np.pi); z = -1.30 - .13 * np.cos(a) - L * v * .92 + .05 * np.sin(v * np.pi) ** .6; V = np.stack([sx * r * np.sin(a), .07 - r * 1.05 * np.cos(a), z + 0 * r], -1)
    N = nrm(np.cross(np.gradient(V, axis=0), np.gradient(V, axis=1))) * -sx; t = n * m; q = gridq(n, m, False); i = np.arange(t).reshape(n, m); edge = np.r_[i[:-1, 0], i[-1, :-1], i[:0:-1, -1], i[0, :0:-1]]; e2 = np.roll(edge, -1)
    return s.obj(np.r_[(V + N * .010).reshape(-1, 3), (V - N * .030).reshape(-1, 3)], np.r_[q, q[:, ::-1] + t, np.stack([edge, edge + t, e2 + t, e2], -1)], ANY, 'cloth', BO)


# ------------------------------------------------------------------ boots
def legs():
    y0 = FLOOR
    for i, (sx, side) in enumerate(SIDES):      # rolled-up trouser legs, odd socks and heavy boots
        x, y = FOOT[i]; n = len(s.objects); c = at(x, y, y0 + .73 + .06 * i); r = .312; roll = [(.0, .02), (r * .80, .0), (r * .97, -.045), (r * 1.10, -.01), (r * 1.13, .06), (r * 1.09, .125), (r * 1.15, .16), (r * 1.17, .23), (r * 1.08, .32), (r * .9, .34), (0, .34)]
        q = np.array(roll); q = PchipInterpolator(np.r_[0, np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))], q)(np.linspace(0, np.linalg.norm(np.diff(q, axis=0), axis=1).sum(), 110)); th = np.linspace(0, 2 * np.pi, 120, endpoint=False); wob = 1 + .016 * np.sin(th * 5 + i)[None] + .010 * np.sin(th * 11 + q[:, 1:] * 14)
        inside, dark = hexc('#f58534'), hexc(o['clothd']); C = mix(np.broadcast_to(inside, (110, 120, 3)), dark, (.6 * np.exp(-((q[:, 1:] - .118) / .016) ** 2) + .6 * (q[:, 1:] < .05) * (q[:, :1] < r * .93)) * np.ones((1, 120)))
        s.obj(np.stack([q[:, :1] * wob * np.cos(th), q[:, :1] * wob * np.sin(th), q[:, 1:] + 0 * wob], -1).reshape(-1, 3), gridq(110, 120, True), C.reshape(-1, 3), 'cloth', c); a = np.r_[th, th[:3]]; ring = np.stack([r * 1.13 * np.cos(a), r * 1.13 * np.sin(a), .05 + 0 * a], -1); P.stitches(s, ring, ring * (1, 1, 0), hexc(o['stitch']), c, gap=.055); hi = since(n)      # noted before the light copy is made, or that would be baked onto itself
        part('hem' + side, 'root', s.lathe([roll[k] for k in (1, 2, 3, 4, 7, 8, 10)], 'cloth', ANY, c, 16), hi, size=.9, reach=.05)
        n = len(s.objects); zz = np.linspace(y0 + .35, y0 + .95, 60); band = (np.floor((zz - y0) * 13) % 2)[:, None]; col = mix(np.broadcast_to((TEAL, hexc('#ff5c93'))[i], (60, 3)), hexc('#fff0d8'), band[:, 0]); q = np.c_[.215 + .010 * np.abs(np.sin(zz * 40)), zz]
        s.lathe(q, 'cloth', col, at(x, y, 0), 60, flute=(30, .012)); hi = since(n); part('sock' + side, 'root', s.lathe([(.222, y0 + .40), (.222, y0 + .85)], 'cloth', ANY, at(x, y, 0), 12), hi, reach=.04)

    def boots(h):
        g = K.Grid((-1.12, -1.10, y0 - .06), (1.12, .60, y0 + .72), h); d = None
        for i, sx in enumerate((-1, 1)):
            x0, yy = FOOT[i]; q = np.clip(yy - g.Y, 0, 1.2); x = sx * (g.X - x0) - (.10, .30)[i] * q; z = g.Z - y0; r0 = np.sqrt(x * x + (g.Y - yy) ** 2)
            shaft = np.maximum(r0 - .255 - .035 * sst(.35, .62, z), np.maximum(z - .56, .12 - z)); shaft = smax(shaft, -np.maximum(r0 - .225, .40 - z), .02); shaft = smin(shaft, np.sqrt((r0 - .275) ** 2 + (z - .555) ** 2) - .045, .03)
            egg = lambda cy, cz, r: (np.sqrt((x / r[0]) ** 2 + ((g.Y - yy - cy) / r[1]) ** 2 + ((z - cz) / r[2]) ** 2) - 1) * min(r)
            one = smin(shaft, egg(-.42, .17, (.315, .44, .30)), .13); one = smin(one, egg(.03, .20, (.29, .32, .32)), .1); one = np.maximum(one - .013 * np.exp(-((g.Y - yy + .52) / .018) ** 2), .10 - z); sole = smax(np.maximum(one - .040, np.abs(z - .075) - .075), -(z + .0), .02); one = smin(one, sole, .012); d = one if d is None else np.minimum(d, one)
        return g, d.astype(K.F)
    n = len(s.objects); g, d = boots(max(.0145, s.h)); V, Q = K.nets(d, g); z = V[:, 2] - y0; cv = K.cavity(d, g, V); C = mix(np.broadcast_to(hexc('#7a3420'), V.shape), hexc('#2c0d0a'), np.clip(-cv, 0, .8)); C = mix(C, hexc('#c4693c'), np.clip(cv * .5 - .1, 0, .4))
    where = np.where(V[:, 0] > 0, 1, 0); fy = np.array([FOOT[0][1], FOOT[1][1]])[where]; toe = sst(-.50, -.54, V[:, 1] - fy); C = mix(C, hexc('#4a1c16'), .8 * toe); C = mix(C, hexc('#ffb347'), (z < .152) * 1.); C = mix(C, hexc('#a85c14'), (z < .152) * .7 * (np.abs(((z - .02) / .045) % 1 - .5) > .36))      # toe caps and thick yellow soles
    hi = [s.obj(V, Q, mix(C, INK, .5 * P.oil(V[:, 0], z, ((-.52, .34, .1, .5, .04),), .7)), 'boot')]; g, d = boots(.04); n = len(s.objects); laces = []
    for i, (sx, side) in enumerate(SIDES):      # teal laces, tied in bows that are coming undone
        x, y = FOOT[i]; k = (.10, .30)[i]; up = lambda t, w: np.array([x + sx * (k * (.27 + .20 * (1 - t))) + w * .13, y - .29 - .22 * (1 - t) ** 1.4 + .04 * abs(w), y0 + .43 + .20 * t - .06 * abs(w) * 0])
        for j in range(3):
            t = j / 2; laces.append(spline([up(t, -1), up(t, 0) + (0, -.035, .02), up(t, 1)], 14))
        c = up(.75, 0) + (0, -.05, .02)
        for w in (-1, 1):
            laces += [spline([c, c + (w * .10, -.05, .05), c + (w * .15, -.04, -.01), c + (w * .08, -.05, -.03), c], 24), spline([c, c + (w * .05, -.06, -.06), c + (w * (.08 + .03 * i), -.06, -.14)], 12)]
    for q in laces:
        s.sweep(q, .017, .017, 'cloth', TEAL * 1.2, TEAL * 1.8, seg=8)
    ties = since(n); part('boots', 'root', light(d, g, 1150), hi, size=.9, reach=.05); part('laces', 'root', [s.sweep(q[np.linspace(0, len(q) - 1, 8 if len(q) == 24 else 3).round().astype(int)], .021, .021, 'cloth', ANY, seg=3) for q in laces], ties, reach=.02)


# ------------------------------------------------------------------ arms: stiff pieces with round ends, so they turn any way
UPPER, FORE = .92, .94
SHOULDER = {'R': (-.95, .08, -1.60), 'L': (.95, .08, -1.60)}
GRIP = Vector((.505, .28, -.24))            # her left wrist, from the middle of the mug
# Wrist, the way her elbow sticks out, the way her fingers point, and the way her palm faces
HIP = ((-1.08, .16, -2.50), (-1, .35, -.05), (.10, -.84, -.54), (1, .05, -.12))
KNUCKLES, MIDDLE = .37, (.045, 0, .55)
THUMB = [np.array(p) for p in ((.03, .13, .10), (.085, .275, .21), (.130, .375, .33), (.150, .435, .45))]
MUG = P.mug_place(o)[0]


def holding(M, out):
    """the pose of her left arm that puts the mug at M"""
    r = M.to_3x3().normalized(); return tuple(M.translation + r @ GRIP), out, tuple(r.col[2]), tuple(r.col[0])


REST = dict(R=B.arm(SHOULDER['R'], *HIP, UPPER, FORE), L=B.arm(SHOULDER['L'], *holding(MUG, (.45, .30, -1)), UPPER, FORE))


def hand(h, elbow):
    """her bare right hand, half open with its fingers apart: Z runs along the fingers, +X is the palm, and the thumb is on the +Y side"""
    g = K.Grid((-.42, -.60, -.66), (.62, .66, .98), h); d = g.ell((-.01, 0, .20), (.112, .250, .27)); d = smin(d, g.ell((.05, .13, .14), (.105, .12, .17)), .07); d = smin(d, g.ell((.04, -.14, .15), (.09, .10, .17)), .07); d = smin(d, g.cap((0, 0, .06), np.array(elbow) * .56, .132, .185), .13); nails = []
    for i, (L, r, y, out) in enumerate(((.41, .068, .186, 11), (.445, .071, .062, 3), (.42, .068, -.062, -5), (.34, .060, -.180, -15))):      # first finger to little finger, bending over the palm
        q = np.array((-.005, y, KNUCKLES - (.01, 0, .015, .055)[i])); f, a, pts, out = None, 0, [q], math.radians(out)
        for k, bone, r0, r1 in zip((9 + 3 * i, 20, 15), (.44, .31, .25), (1.06, .99, .93), (.99, .93, .82)):
            a += math.radians(k); way = np.array((math.sin(a), math.sin(out) * math.cos(a), math.cos(out) * math.cos(a))); q = pts[-1] + way * L * bone; m = (pts[-1] + q) / 2; c = np.minimum(g.cap(pts[-1], m, r * r0, r * (r0 + r1) * .48), g.cap(m, q, r * (r0 + r1) * .48, r * r1)); f = c if f is None else smin(f, c, .015); pts.append(q)
        back = np.array((-math.cos(a), 0, math.sin(a))); back = nrm(back - way * (back @ way)); d = smin(d, f, .022); nails.append((pts[3] + back * r * .66, back, nrm(way), r * .95))
    f = None
    for i, (r0, r1) in enumerate(((.105, .086), (.086, .079), (.079, .063))):
        c = g.cap(THUMB[i], THUMB[i + 1], r0, r1); f = c if f is None else smin(f, c, .02)
    d = smin(d, f, .05); way = nrm(THUMB[3] - THUMB[2]); n = nrm(np.array((-.45, 1, 0)) - way * (np.array((-.45, 1, 0)) @ way)); nails.append((THUMB[3] + n * .046, n, way, .073)); return g, d, nails


def far_from(p, a, b):
    """how far each point is from the line between a and b"""
    a, d = np.array(a, float), np.array(b, float) - a; k = np.clip((p - a) @ d / (d @ d), 0, 1); return np.linalg.norm(p - a - k[:, None] * d, axis=1)


def hand_bones(rest):
    back = np.array(rest.inverted())

    def share(V):       # the thumb only moves what is nearer to it than to the palm and first finger, so no skin is pulled between them
        p = V @ back[:3, :3].T + back[:3, 3]; far = sst(.03, -.13, p[:, 2]); near = np.minimum(far_from(p, THUMB[1], THUMB[2]), far_from(p, THUMB[2], THUMB[3])); rest = np.minimum(far_from(p, (0, .186, KNUCKLES - .05), (.10, .25, .75)), far_from(p, (0, .05, .05), (0, .08, .32)))
        thumb = sst(.03, -.05, near - rest) * sst(.02, .16, (p - THUMB[0]) @ nrm(THUMB[3] - THUMB[0])); f = sst(KNUCKLES - .07, KNUCKLES + .06, p[:, 2]) * (1 - sst(.05, -.02, near - rest)); f = np.minimum(f, 1 - thumb)
        tips = f * sst(-.06, .06, (p[:, 0] - MIDDLE[0]) * .50 + (p[:, 2] - MIDDLE[2]) * .87); return {'thumbR': thumb, 'fingersR': f - tips, 'tipsR': tips, 'foreR': far * (1 - thumb), 'handR': np.maximum((1 - far) * (1 - thumb) - f, 0)}
    return share


# Folds of her sleeves: how far along, how tall, how they slant, where round the arm (0 is the inside of the elbow) and how wide
FOLDS = dict(upper=((.06, .030, .16, 2.6, 1.3), (.20, .026, -.14, -2.2, 1.2), (.34, .024, .12, 1.0, 1.1), (.47, .024, -.07, -.5, 1.3), (.60, .026, .06, .25, 1.5), (.73, .026, -.05, -.2, 1.5), (.86, .020, .04, .1, 1.5)),
             fore=((-.02, .016, .05, .1, 1.4), (.10, .024, -.05, -.2, 1.6), (.21, .026, .04, .3, 1.8), (.12, .022, .10, 2.8, 1.0)))


def arms():
    shirt, sd = hexc(o['shirt']), hexc(o['shirtd']); h = max(.0145, s.h)
    for sx, side in SIDES:
        U, L, H = REST[side]
        for name, M, a, r0, r1, top, rows in (('upper', U, UPPER, .262, .218, 1.3, 8), ('fore', L, .36, .230, .205, .7, 5)):
            g = K.Grid((-.40, -.40, -.40), (.40, .40, top), h); d = g.cap((0, 0, 0), (0, 0, a), r0, r1); th = np.arctan2(g.X, -g.Y); up = 0
            for z, tall, slant, mid, wide in FOLDS[name]:
                q = np.angle(np.exp(1j * (th - mid * sx))); up = np.maximum(up, tall * np.exp(-(np.abs(g.Z - z - slant * q * sx) / .046) ** 1.5 - (q / wide) ** 4))
            d = d - up; V, Q = K.nets(d.astype(K.F), g); cv = K.cavity(d, g, V); C = mix(np.broadcast_to(shirt, V.shape), sd, np.clip(-cv * .9, 0, .70)); C = mix(C, WHITE, np.clip(cv * .4 - .1, 0, .3))
            hi = [s.obj(V, Q, mix(C, INK, .5 * P.oil(V[:, 0], V[:, 2], ((-.02, .5, .2, .9, .055),), .7) * (name == 'upper') * (V[:, 1] > 0)), 'linen', M)]; part(name + side, name + side, sleeve(hi[0], a, 18, rows), hi, reach=.05, contact=False, lit=False)
        c, way, r = L @ Vector((0, 0, .50)), L.to_3x3().col[2], .215; n = len(s.objects); P.cuff(s, o, tuple(c), tuple(way), r); hi = since(n)
        part('cuff' + side, 'fore' + side, s.lathe([(r * .72, .005), (r * .93, .055), (r * 1.08, .035), (r * 1.13, -.06), (r * 1.18, -.21), (r * 1.02, -.32)], 'cloth', ANY, aim(c, way), 16), hi, reach=.04, contact=False, lit=False)
    U, L, H = REST['R']; e = np.array((H.inverted() @ L.translation)[:]); n = len(s.objects); g, d, nails = hand(.0115 if not DRAFT else .02, e); P.skin_hand(s, {**o, 'palm': '#c98a68'}, g, d, H, nails, lambda V: sst(-.03, .05, V[:, 0]) * sst(-.05, .12, V[:, 2])); hi = since(n)

    def palm(V, C):
        for q in ([(.21, .43), (.06, .37), (-.10, .26), (-.17, .10)], [(-.23, .36), (-.08, .38), (.06, .46), (.12, .53)], [(.20, .45), (.06, .33), (.03, .18), (.07, .06)]):         # the lines of her palm
            q = spline(q, 40, 2) * (1, .82); far = np.min(np.hypot(V[:, 1:2] - q[:, 0], V[:, 2:] - q[:, 1]), 1); C = mix(C, hexc(o['deep']), .55 * np.exp(-(far / .013) ** 2) * sst(.0, .06, V[:, 0]))
        return C
    tint(hi[0], palm); g, d, _ = hand(.021, e); part('handR', hand_bones(H), light(d, g, 1250, H), hi, size=1.4, reach=.035, contact=False, lit=False)
    q = nrm(e); a = np.linspace(0, 2 * np.pi, 80); ring = lambda k: np.stack([np.cos(k), np.sin(k), 0 * k], -1) * .165; M = H @ aim(q * .20, q); n = len(s.objects); s.sweep(ring(a), .024, .024, 'cloth', TEAL * .7, TEAL * 1.6, seg=16, lobes=6, amp=.3, twist=50, mw=M, face=(0, 0, 1)); hi = since(n)
    part('band', 'foreR', s.sweep(ring(np.linspace(0, 2 * np.pi, 14)), .028, .028, 'cloth', ANY, seg=4, mw=M, face=(0, 0, 1)), hi, reach=.03, contact=False)

    # her mug, and the hand round it
    U, L, H = REST['L']; n = len(s.objects); P.mug(s, {**o, 'elbow': tuple(L.translation), 'splash': False, 'grip': -.004}); hi = since(n); gc.collect(); R, T = .335, .36
    for ob in hi[9:]:       # the steam is only for pictures
        s.objects.remove(ob); B._bin(ob)
    inside = lambda V: (np.hypot((V @ inv[:3, :3].T + inv[:3, 3])[:, 0], (V @ inv[:3, :3].T + inv[:3, 3])[:, 1]) < R - .004) & ((V @ inv[:3, :3].T + inv[:3, 3])[:, 2] < T - .02); inv = np.array(MUG.inverted()); down = nrm(np.array((L.translation - H.translation)[:])); wrist = np.array(H.translation[:])

    def share(V):
        far = sst(-.02, .14, (V - wrist) @ down); return {'handL': 1 - far, 'foreL': far}
    part('handL', share, wrapped(hi[3:4], .026, 1100, 1, inside), hi[3:9], size=1.4, reach=.035, contact=False)
    part('mug', 'handL', [s.lathe([(0, -T), (R * .93, -T), (R, -T + .07), (R, T - .02), (R * .96, T + .012), (R * .89, T - .015), (R * .88, T - .083), (0, T - .083)], 'gloss', ANY, MUG, 24), s.sweep(spline([(-R * .92, 0, .21), (-R - .14, 0, .235), (-R - .27, 0, .13), (-R - .28, 0, -.05), (-R - .17, 0, -.19), (-R * .92, 0, -.21)], 14), .063, .047, 'gloss', ANY, seg=7, mw=MUG @ turn(-12, 'Z'), face=(0, 1, 0))], hi[:3], size=1.3, reach=.03, contact=False)
    n = len(s.objects); P.coffee(s, MUG, R, T); hi = since(n); part('splash', 'coffee', wrapped(hi, .016, 900, 1), hi, size=.8, reach=.04, contact=False)
    tucked['splash'] = MUG @ at(0, 0, .23) @ Matrix.Scale(1 / SPLASH, 4) @ at(0, 0, -SUNK) @ at(0, 0, .085 - T) @ MUG.inverted()       # small enough to hide under the coffee


def steam():
    """two wisps over her mug. Each is nine thin sheets, one inside the other, so that its edges look soft without a picture"""
    m = s.mat('steam', rough=1); b = m.node_tree.nodes['Principled BSDF'].inputs; b['Alpha'].default_value = .048; b['Emission Strength'].default_value = .45
    for name in ('Base Color', 'Emission Color'):
        for l in list(b[name].links):
            m.node_tree.links.remove(l)
        b[name].default_value = (.80, .88, 1, 1)
    b['Specular IOR Level'].default_value = b['Coat Roughness'].default_value = 0; m.surface_render_method = 'BLENDED'; x0, y0, z0 = MUG @ Vector((0, 0, .27))
    for name, x, tall, wide, turn_ in (('steamA', -.08, .98, .125, .3), ('steamB', .11, .72, .085, 2.2)):
        sheets = []
        for k, (thin, short) in enumerate(np.linspace((1, 1), (.14, .58), 9)):
            u = np.linspace(0, 1, 11)[:, None]; up = tall * (.02 + (.98 * short - .02) * u); mid = x * (1 - .3 * up / tall) + (.02 + .10 * up) * np.sin(up * 6.0 + turn_); half = wide * thin * np.sin(np.pi * np.clip(u ** .8 * .97 + .02, 0, 1)) ** 1.1 * (.75 + .35 * np.sin(up * 8 + turn_ * 2) + .3 * u)
            sheets.append(s.obj(np.stack([mid + half * (-1, 1), np.full((11, 2), -.006 * k) - .06 * np.sin(up * 4), up + 0 * half * (1, 1)], -1).reshape(-1, 3), gridq(11, 2, False), ANY, 'steam', at(x0, y0, z0)))
        parts.append(B.Part(name, B.merge(sheets), [], name))


WIDE = 1.12         # her goggles grow this much while they are over her eyes, to clear her brow
SPLASH, SUNK = 9, 1.0        # the coffee jumps out by growing this many times. SUNK keeps it under the surface until then


# ------------------------------------------------------------------ bones and moves
HEAD = Vector((0, .05, -1.1))


def bones():
    spot = lambda p: tuple(HM @ Vector(p)); hc = Vector(HC); mug = lambda p: tuple(MUG @ Vector(p))
    b = dict(root=((0, 0, FLOOR), (0, 0, -4.0), None), hips=((HIPS, .05, -2.95), (HIPS, .05, -2.6), 'root'), chest=((0, .1, -2.5), (0, .1, -1.4), 'hips'), breast=((0, .20, -2.35), (0, .20, -1.4), 'chest'), head=(tuple(HEAD), (0, 0, .9), 'chest'),
             bun=(spot((0, .20, 1.10)), spot((0, .28, 1.9)), 'head'), goggles=(spot(hc), spot(hc + Vector((0, -1, 0))), 'head'), strap=(spot(hc), spot(hc + Vector((0, -1, 0))), 'head'))
    mouth = np.array((MOUTH['x'], -.7, MOUTH['z'])); steam_at = Vector(mug((0, 0, .27))); b.update({n: (spot(mouth + q), spot(mouth + q + (0, -.3, 0)), 'head') for n, q in dict(lipU=(0, 0, .06), lipD=(0, 0, -.08), mouthR=(-MOUTH['w'], 0, 0), smile=(MOUTH['w'], 0, 0), jaw=(0, 0, -.3)).items()})
    for i, (sx, n) in enumerate(SIDES):
        e = np.array([sx * EYE[0], EYE[1], EYE[2]]); U, L, H = REST[n]; k = lambda M, p: tuple(M @ Vector(p))
        b.update({'eye' + n: (spot(e), spot(e + [0, -.3, 0]), 'head'), 'lid' + n: (spot(e), spot(e + [0, -.35, 0]), 'head'), 'brow' + n: (spot((sx * .42, -.85, o['brow'][i][1] - .06)), spot((sx * .75, -.8, .55)), 'head'),
                  'upper' + n: (k(U, (0, 0, 0)), k(U, (0, 0, UPPER)), 'chest'), 'fore' + n: (k(L, (0, 0, 0)), k(L, (0, 0, FORE)), 'upper' + n), 'hand' + n: (k(H, (0, 0, 0)), k(H, (0, 0, .4)), 'fore' + n)})
    H = REST['R'][2]; k = lambda p: tuple(H @ Vector(p)); b.update(fingersR=(k((0, 0, KNUCKLES)), k(MIDDLE), 'handR'), tipsR=(k(MIDDLE), k((.22, 0, .64)), 'fingersR'), thumbR=(k(THUMB[0]), k(THUMB[2]), 'handR'), coffee=(mug((0, 0, .23)), mug((0, 0, .60)), 'handL'), **{n: (tuple(steam_at), tuple(steam_at + Vector((0, 0, .5))), 'handL') for n in ('steamA', 'steamB')})
    return b


def arm_moves(side, keys, shrug=((0, (0, 0, 0)), (1, (0, 0, 0)))):
    """turns for one arm from poses at a few times, worked out for every frame so that her hand stays on its path.
    shrug is how far her shoulder moves with it"""
    rise = PchipInterpolator(*zip(*shrug)); T = [k[0] for k in keys]; path = PchipInterpolator(T, np.array([np.concatenate(k[1]) for k in keys])); out = {n + side: dict(turn=[]) for n in ('upper', 'fore', 'hand')}
    for t in np.arange(round(T[-1] * B.FPS) + 1) / B.FPS:
        for n, q in zip(('upper', 'fore', 'hand'), B.reach_for(REST[side], B.arm(np.array(SHOULDER[side]) + rise(np.clip(t, 0, shrug[-1][0])), *path(t).reshape(4, 3), UPPER, FORE))):
            out[n + side]['turn'].append((t, q))
    out['upper' + side]['slide'] = [(t, tuple(rise(np.clip(t, 0, shrug[-1][0])))) for t, _ in out['upper' + side]['turn']]; return out


def face(v):
    """a turn about her own face's axes, for bones that sit on her tilted head"""
    r = HM.to_quaternion(); return r @ B._euler(v) @ r.inverted()


def grip(v):
    """a turn about her right hand's own axes. +y closes the fingers"""
    r = REST['R'][2].to_quaternion(); return r @ B._euler(v) @ r.inverted()


def keys(where, *k):
    return dict(turn=[(t, where(v)) for t, v in k])


HOOK, RIM = (12, 26), 240         # how far her fingers and their ends bend to hold the goggles, and where on the rim they hold it


def fingertip(bend, more):
    """where the end of her middle finger touches something in front of her palm, in her hand's own numbers, when her fingers bend that far"""
    turned = lambda p, c, a: c + np.array(((math.cos(a), math.sin(a)), (-math.sin(a), math.cos(a)))) @ (p - c); a = np.radians(np.cumsum((12, 20, 15))); p = np.array((-.005, KNUCKLES)) + .445 * (np.array((.44, .31, .25)) @ np.stack([np.sin(a), np.cos(a)], -1))       # as hand() makes it
    x, z = turned(turned(p, np.array(MIDDLE)[[0, 2]], math.radians(more)), np.array((0, KNUCKLES)), math.radians(bend)); return x + .060, .085, z


def nod(v):
    """where her head goes when its bone turns by v"""
    return at(*HEAD) @ B._euler(v).to_matrix().to_4x4() @ at(*-HEAD)


def at_lips(v, tilt, off=(0, 0, 0)):
    """the mug with its rim at her lips, tipped by tilt degrees, while her head is turned by v"""
    M = nod(v) @ HM @ at(.05 + off[0], -1.00 + off[1], -.52 + off[2]); r = M.to_3x3().normalized().to_4x4() @ turn(-tilt, 'X') @ turn(-8, 'Z')
    return at(*M.translation) @ r @ at(0, -.325, -.36)


def moves(rig):
    O = (0, 0, 0); m = lambda n, b: B.move(rig, n, b); one, gone = (1, 1, 1), (.02, .02, .02)
    # Two slow breaths. She shifts her weight in the first, and in the second she drums her fingers on her hip with half a smile
    twice = lambda *k: [(sec + b * 4.2, v) for b in (0, 1) for sec, v in k if b == 0 or sec]; end = 8.4
    m('idle-loop', {'hips': dict(slide=[(0, O), (2.1, (-.045, 0, -.022)), (4.2, (-.03, 0, -.012)), (6.3, (.030, 0, -.018)), (end, O)], turn=[(0, O), (2.3, (0, -1.0, 0)), (6.4, (0, .8, 0)), (end, O)]),
                    'chest': dict(turn=twice((0, O), (1.8, (-1.6, .2, 0)), (4.2, O)), slide=twice((0, O), (1.8, (0, 0, .024)), (4.2, O))), 'breast': dict(size=twice((0, one), (1.8, (1.02, 1.012, 1.05)), (4.2, one))),
                    'upperR': dict(turn=twice((0, O), (1.8, (1.0, 1.4, 0)), (4.2, O))), 'handR': dict(turn=twice((0, O), (1.8, (-.8, -1.6, 0)), (4.2, O))), 'upperL': dict(turn=twice((0, O), (1.9, (1.6, -1.0, 0)), (4.2, O))), 'handL': dict(turn=twice((0, O), (1.9, (-1.2, 1.4, 0)), (4.2, O))), 'bun': dict(turn=twice((0, O), (2.2, (.9, 0, 0)), (4.2, O))),
                    'fingersR': keys(grip, (0, O), (5.0, O), (5.1, (0, -16, 0)), (5.2, O), (5.3, (0, -14, 0)), (5.4, O), (5.6, (0, -16, 0)), (5.7, O), (end, O)),
                    'browR': dict(slide=[(0, O), (4.9, O), (5.2, (0, 0, .035)), (6.6, (0, 0, .035)), (7.1, O), (end, O)]), 'smile': dict(slide=[(0, O), (4.9, O), (5.3, (.012, 0, .030)), (6.7, (.012, 0, .030)), (7.3, O), (end, O)]),
                    # the steam sways and stretches, each wisp at its own pace
                    'steamA': dict(turn=[(0, O), (1.5, (2, 5, 0)), (3.4, (0, -4, 0)), (5.0, (-2, 4, 0)), (6.8, (0, -5, 0)), (end, O)], size=[(0, one), (1.2, (1.10, 1.08, 1)), (2.8, (.85, 1.0, 1)), (4.4, (1.12, 1.12, 1)), (6.2, (.88, .94, 1)), (end, one)]),
                    'steamB': dict(turn=[(0, O), (1.1, (0, -6, 0)), (2.7, (0, 5, 0)), (4.6, (0, -4, 0)), (6.4, (0, 6, 0)), (end, O)], size=[(0, one), (1.0, (.8, .85, 1)), (2.4, (1.15, 1.12, 1)), (4.0, (.85, .92, 1)), (5.8, (1.12, 1.14, 1)), (7.2, (.9, .9, 1)), (end, one)])})
    # Looking around: at the gauges, up at whatever is rattling, then straight at you
    eyes = [(0, O), (1.0, O), (1.15, (-3, 0, -20)), (2.7, (-3, 0, -16)), (2.9, (-14, 0, 6)), (4.1, (-14, 0, 10)), (4.3, (6, 0, 12)), (5.6, (6, 0, 10)), (5.8, O), (8.6, O)]
    m('look-loop', {'head': dict(turn=[(0, O), (1.05, O), (1.75, (1, -3, -30)), (2.75, (1, -3, -30)), (3.45, (-9, 4, 2)), (4.15, (-9, 4, 5)), (4.9, (6, 3, 10)), (5.6, (6, 3, 10)), (6.6, O), (8.6, O)]), 'eyeL': keys(face, *eyes), 'eyeR': keys(face, *eyes)})
    shut = {n: UP[i] - LOW[i] + 2 for i, (_, n) in enumerate(SIDES)}
    m('blink', {'lid' + n: keys(face, (0, O), (.07, (shut[n], 0, 0)), (.13, (shut[n], 0, 0)), (.30, O)) for n in 'LR'})

    # Habit: she takes a sip with her eyes shut, looks into the mug, and sighs. It is never empty
    end = 4.5; a, c = (5, -2, 3), (-7, -2, 3); wide = (1, .15, -.55); peer = nod((9, 2, 6)) @ at(.62, -1.45, -1.20) @ turn(-16, 'X') @ turn(4, 'Y')
    b = arm_moves('L', [(0, holding(MUG, (.45, .30, -1))), (.95, holding(at_lips(a, 6, (0, -.03, -.03)), wide)), (1.15, holding(at_lips(a, 10), wide)), (1.50, holding(at_lips(c, 30), wide)), (2.05, holding(at_lips(c, 26), wide)), (2.35, holding(at_lips(a, 4, (.02, -.10, -.06)), wide)), (2.85, holding(peer, (.8, .2, -.8))), (3.5, holding(peer, (.8, .2, -.8))), (4.3, holding(MUG, (.45, .30, -1))), (end, holding(MUG, (.45, .30, -1)))])
    sight = keys(face, (0, O), (.25, (9, 0, 12)), (.9, (8, 0, 5)), (2.4, (8, 0, 3)), (2.8, (13, 0, 6)), (3.6, (13, 0, 6)), (3.9, O), (end, O)); half = lambda n, k: ((shut[n] - 2) * k, 0, 0)
    b.update({'head': dict(turn=[(0, O), (.45, (6, 0, 7)), (1.0, a), (1.15, a), (1.50, c), (2.05, c), (2.40, a), (2.9, (9, 2, 6)), (3.2, (8, 2, 6)), (3.6, (12, -4, 5)), (4.3, O), (end, O)]), 'eyeL': sight, 'eyeR': sight,
              'chest': dict(turn=[(0, O), (1.0, (2, 0, 0)), (1.5, (-3, 0, 0)), (2.1, (-3, 0, 0)), (2.9, (-2, 0, 0)), (3.5, (5, 0, 0)), (4.3, O), (end, O)], slide=[(0, O), (2.6, O), (3.0, (0, 0, .03)), (3.55, (0, 0, -.06)), (4.3, O), (end, O)]),
              'breast': dict(size=[(0, one), (2.4, one), (3.0, (1.03, 1.02, 1.08)), (3.5, (.99, .99, .97)), (4.3, one), (end, one)]), 'upperR': dict(turn=[(0, O), (2.7, O), (3.0, (0, 3, 0)), (3.5, (0, -3, 0)), (4.3, O), (end, O)]), 'bun': dict(turn=[(0, O), (1.6, (-3, 0, 0)), (2.3, (2, 0, 0)), (3.5, (5, 0, 0)), (4.3, O), (end, O)]),
              'browR': dict(slide=[(0, O), (.9, (0, 0, .03)), (1.5, (0, 0, .045)), (2.1, (0, 0, .045)), (2.8, (0, 0, .06)), (3.2, (0, 0, .06)), (3.6, (0, 0, -.02)), (4.3, O), (end, O)], turn=[(0, O), (2.6, O), (3.6, (0, -9, 0)), (4.3, O), (end, O)]),
              'browL': dict(slide=[(0, O), (.9, (0, 0, .04)), (1.5, (0, 0, .055)), (2.1, (0, 0, .055)), (2.8, (0, 0, .06)), (3.2, (0, 0, .06)), (3.6, (0, 0, .0)), (4.3, O), (end, O)], turn=[(0, O), (2.6, O), (3.6, (0, 9, 0)), (4.3, O), (end, O)])})
    for n in 'LR':
        b['lid' + n] = keys(face, (0, O), (.3, half(n, .35)), (.95, half(n, .4)), (1.25, half(n, 1.05)), (2.15, half(n, 1.05)), (2.45, half(n, .45)), (3.2, half(n, .45)), (3.45, half(n, 1.05)), (3.75, half(n, 1.05)), (4.1, half(n, .2)), (4.3, O), (end, O))
    b.update({n: dict(size=[(0, one), (.2, (.5, .5, 1)), (.45, gone), (3.3, gone), (3.9, (.6, .5, 1)), (end, one)]) for n in ('steamA', 'steamB')}); m('habit', b)

    # Tapped: she jumps, the coffee does too, and her goggles drop over her eyes. She pushes them up and gives you a long look
    end, low = 3.0, 53; fall = lambda k: (low * k, 0, 0); on_eyes = HM.to_3x3() @ Vector((0, -.15, .0)); there = lambda x, y, z: tuple(HM.to_3x3() @ Vector((x, y, z))); pivot = HM @ Vector(HC); p, q = P.on_hair((-.385, -.86, .68), .05); lens = GM @ aim(p, nrm(q + (.10, -.15, -.14)))
    bow = lambda k: (14 + 6 * k, -20 + 6 * k, -14 - 1 * k)         # she bends her head to her hand, which cannot reach her forehead otherwise
    rise = lambda sec: 1 - float(sst(1.30, 1.63, sec)); lifting = [f / B.FPS for f in range(36, 53)]; tip = fingertip(*HOOK); rim = np.array((math.cos(math.radians(RIM)), math.sin(math.radians(RIM)))) * .27      # how far her goggles still have to go, frame by frame

    def push(k, off=(0, 0, 0)):
        """the pose of her right arm with her fingertips on the front of the goggles' rim. k is 1 over her eyes and 0 on her hair"""
        M = nod(bow(k)) @ at(*(on_eyes * k)) @ at(*pivot) @ face(fall(k)).to_matrix().to_4x4() @ Matrix.Scale(1 + (WIDE - 1) * k, 4) @ at(*-pivot) @ lens; n = M.to_3x3().col[2].normalized(); way = Vector((.10, 0, 1)); way = (way - n * way.dot(n)).normalized(); side = way.cross(-n)
        return tuple(M @ Vector((*rim, .080)) + n * tip[0] - side * tip[1] - way * tip[2] + Vector(off)), (-1, .15, -.6), tuple(way), tuple(-n)
    up = ((-1.55, -.85, -1.9), (-1, .2, -.4), (.10, -.55, .8), (.8, .6, 0))
    b = arm_moves('R', [(0, HIP), (.10, HIP), (.24, ((-1.95, -.55, -1.25), (-.5, .2, -1), (-.35, -.4, .85), (.3, -1, 0))), (.46, ((-1.90, -.62, -1.32), (-.5, .2, -1), (-.3, -.5, .8), (.35, -1, 0))), (.85, ((-1.65, -.85, -1.55), (-.8, .2, -.8), (-.05, -.5, .85), (.6, -.6, 0))), (1.06, push(1, (-.10, -.20, -.10)))] + [(sec, push(rise(sec))) for sec in lifting] + [(1.86, push(0, (-.22, -.24, -.12))), (2.15, up), (2.6, HIP), (end, HIP)], ((0, O), (.9, O), (1.2, (.03, -.10, .10)), (1.42, (.03, -.12, .20)), (1.62, (.03, -.14, .33)), (1.74, (.03, -.14, .33)), (2.2, O), (end, O)))
    jolt = lambda z, x, tip: MUG @ at(0, 0, 0) if z is None else at(*(MUG.translation + Vector((x, 0, z)))) @ MUG.to_3x3().to_4x4() @ turn(tip, 'Y'); side = (.6, .3, -1)
    b.update(arm_moves('L', [(0, holding(MUG, (.45, .30, -1))), (.10, holding(jolt(-.07, 0, 0), side)), (.24, holding(jolt(.42, .20, 9), side)), (.42, holding(jolt(.30, .22, 14), side)), (.58, holding(jolt(-.14, .10, -4), side)), (.80, holding(jolt(.03, .04, 2), side)), (1.05, holding(MUG, (.45, .30, -1))), (end, holding(MUG, (.45, .30, -1)))]))
    b.update({'hips': dict(slide=[(0, O), (.10, (0, 0, -.15)), (.24, (0, .04, .26)), (.36, (0, .04, .22)), (.52, (0, 0, -.15)), (.70, (0, 0, .02)), (.85, O), (end, O)]), 'chest': dict(turn=[(0, O), (.10, (4, 0, 0)), (.24, (-7, 0, 0)), (.52, (7, 0, 0)), (.85, (1, 0, 0)), (1.6, (-3, 0, 0)), (2.4, (-3, 0, 0)), (2.8, O), (end, O)]),
              'breast': dict(size=[(0, one), (1.6, one), (2.0, (1.02, 1.02, 1.06)), (2.8, one), (end, one)]), 'head': dict(turn=[(0, O), (.10, (5, 0, 0)), (.24, (-8, 0, 0)), (.52, (10, 0, 0)), (.75, (1, 0, 0)), (1.08, bow(1))] + [(sec, bow(rise(sec))) for sec in lifting] + [(2.05, (4, -4, -8)), (2.4, (4, -4, -8)), (2.8, O), (end, O)]),
              'bun': dict(turn=[(0, O), (.12, (-6, 0, 0)), (.28, (10, 0, 4)), (.52, (-14, 0, -4)), (.70, (9, 0, 0)), (.90, (-4, 0, 0)), (1.1, O), (end, O)], size=[(0, one), (.12, (1.04, .92, 1.04)), (.28, (.95, 1.12, .95)), (.54, (1.08, .86, 1.08)), (.72, (.98, 1.05, .98)), (.95, one), (end, one)]),
              **{n: dict(turn=[(0, O), (.12, O), (.28, face((-20, 0, 0))), (.40, face((-12, 0, 0))), (.54, face((low + 5, 0, 0))), (.62, face((low - 6, 0, 0))), (.72, face(fall(1)))] + [(sec, face(fall(rise(sec)))) for sec in lifting] + [(1.84, face((-4, 0, 0))), (1.94, O), (end, O)],
                         slide=[(0, O), (.28, tuple(on_eyes * .1 * k)), (.40, tuple(on_eyes * .6 * k)), (.54, tuple(on_eyes * k))] + [(sec, tuple(on_eyes * rise(sec) * k)) for sec in lifting] + [(end, O)], size=[(0, one), (.40, one), (.54, (big,) * 3)] + [(sec, (1 + (big - 1) * rise(sec),) * 3) for sec in lifting] + [(end, one)]) for n, k, big in (('goggles', 1, WIDE), ('strap', .15, .97))},
              'coffee': dict(size=[(0, one), (.12, one), (.24, (SPLASH, SPLASH, SPLASH)), (.36, (SPLASH, SPLASH, SPLASH)), (.50, (SPLASH * 1.15, SPLASH * .7, SPLASH * 1.15)), (.66, one), (end, one)], slide=[(0, O), (.12, O)] + [(sec, tuple(MUG.to_3x3() @ Vector((0, 0, k)))) for sec, k in ((.24, SUNK + .03), (.36, SUNK + .05), (.50, SUNK * .7 + .04))] + [(.66, O), (end, O)]),
              # her mouth falls open, and stays open under the goggles
              **{n: dict(slide=[(sec, there(*np.array(v) * k)) for sec, k in ((0, 0), (.10, 0), (.20, 1.06), (.28, 1), (.50, .92), (.66, .86), (.82, 0), (end, 0))]) for n, v in STARTLED.items()},
              **{n: dict(size=[(0, one), (.12, gone), (1.2, gone), (2.2, one), (end, one)]) for n in ('steamA', 'steamB')},
              'fingersR': keys(grip, (0, O), (.10, O), (.24, (0, -14, 0)), (.5, (0, -14, 0)), (.9, (0, -4, 0)), (1.06, (0, -8, 0)), (1.20, (0, HOOK[0], 0)), (1.73, (0, HOOK[0], 0)), (1.86, (0, -6, 0)), (2.6, O), (end, O)), 'tipsR': keys(grip, (0, O), (.10, O), (.24, (0, -24, 0)), (.5, (0, -22, 0)), (.9, (0, -10, 0)), (1.06, (0, -10, 0)), (1.20, (0, HOOK[1], 0)), (1.73, (0, HOOK[1], 0)), (1.86, (0, -8, 0)), (2.6, O), (end, O)), 'thumbR': keys(grip, (0, O), (.24, (-10, 0, 0)), (.5, (-10, 0, 0)), (1.06, (-6, 0, 0)), (1.20, (8, 14, 0)), (1.73, (8, 14, 0)), (1.86, O), (end, O)),
              'browR': dict(slide=[(0, O), (.12, O), (.24, there(0, -.02, .10)), (.48, there(0, -.02, .09)), (.62, there(0, -.02, .05)), (1.50, there(0, -.02, .05)), (1.66, (0, 0, -.03)), (1.95, there(0, -.01, .065)), (2.4, there(0, -.01, .065)), (2.75, O), (end, O)], turn=[(0, O), (.12, O), (.24, (0, -13, 0)), (.48, (0, -13, 0)), (.65, O), (1.75, O), (1.95, (0, 6, 0)), (2.4, (0, 6, 0)), (2.75, O), (end, O)]),
              'browL': dict(slide=[(0, O), (.12, O), (.24, there(0, -.02, .11)), (.48, there(0, -.02, .10)), (.62, there(0, -.02, .05)), (1.50, there(0, -.02, .05)), (1.7, (0, 0, -.05)), (2.4, (0, 0, -.05)), (2.75, O), (end, O)], turn=[(0, O), (.12, O), (.24, (0, 13, 0)), (.48, (0, 13, 0)), (.65, O), (1.75, O), (1.95, (0, 5, 0)), (2.4, (0, 5, 0)), (2.75, O), (end, O)])})
    for n in 'LR':
        b['lid' + n] = keys(face, (0, O), (.10, half(n, 1.05)), (.20, (-24, 0, 0)), (.46, (-24, 0, 0)), (.56, half(n, 1.05)), (.62, half(n, 1.05)), (.80, half(n, .05)), (1.42, half(n, .05)), (1.58, half(n, 1.05)), (1.72, half(n, 1.05)), (1.90, half(n, .32)), (2.4, half(n, .32)), (2.75, O), (end, O))
        b['eye' + n] = keys(face, (0, O), (.24, (2, 0, 4)), (.8, O), (1.7, O), (1.95, (-3, 0, 8)), (2.4, (-3, 0, 8)), (2.75, O), (end, O))
    m('tapped', b)


def main():
    say = lambda what: print(what, flush=True)
    head(); gc.collect(); say('head'); hair(); goggles(); gc.collect(); say('hair'); body(); gc.collect(); say('clothes'); legs(); arms(); gc.collect(); say(f'{len(s.objects)} objects, light {sum(B.triangles(p.low) for p in parts)} triangles')
    top = max((p.low.matrix_world @ v.co).z for p in parts for v in p.low.data.vertices); B.unwrap(parts); size = int(SET.get('size', 1024 if DRAFT else 2048)); B.bake(s, parts, size, contact=not DRAFT, over=1 if DRAFT else 2, crease=.25, vivid=1.12, painted=0 if DRAFT else PAINTED, raw=SET.get('raw'))
    for p in parts:
        if p.name in tucked:
            to = tucked[p.name]
            if isinstance(to, Matrix):
                p.low.matrix_world = to @ p.low.matrix_world
            else:
                me = p.low.data; me.vertices.foreach_set('co', to.ravel()); me.edges.foreach_set('use_edge_sharp', np.ones(len(me.edges), bool)); me.update(); me.normals_split_custom_set_from_vertices([(0, -1, 0)] * len(to))     # lit as if it all faced forwards, or the violet light behind her would shine into her mouth
    steam(); rig = B.rig(parts, bones(), FLOOR, TALL / (top - FLOOR)); moves(rig); s.objects = [rig.children[0]]
    if 'sheet' in SET:
        for ob in list(bpy.data.objects):        # leave only the light model in the pictures
            if ob not in (rig, rig.children[0]) and ob.type == 'MESH':
                ob.hide_render = True
        shots = [(None, 0, a) for a in (0, 35, -60, 180)] + [('blink', .1, 0), ('look-loop', 2.2, 0), ('habit', 1.15, 0), ('habit', 1.8, 0), ('habit', 1.8, -50), ('habit', 3.2, 0), ('tapped', .1, 0), ('tapped', .3, 0), ('tapped', .9, 0), ('tapped', 1.35, 0), ('tapped', 1.52, 0), ('tapped', 2.1, 0)]; out = SET['sheet']; files = []
        for i, (n, t, a) in enumerate(shots):
            B.pose(rig, n, t); files.append(f'{out[:-4]}_{i}.png'); s.render(files[-1], 'body', low=0, high=1.9, spin=a)
        for i, tail in ((0, ''), (4, '_b'), (10, '_c')):
            K.sheet(files[i:{0: 4, 4: 10, 10: 16}[i]], out[:-4] + tail + '.png')
        for f in files:
            os.remove(f)
    B.export(rig, os.path.abspath(OUT))


if __name__ == '__main__':
    main()
