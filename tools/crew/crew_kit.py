"""Shared tools for sculpting, lighting and drawing the crew. The parts come from tools/make_captain.py.

It needs Blender's Python package. Import it from another script in this folder, and run that script with:
    tools/blender.sh tools/crew/<script>.py

    import crew_kit as K
    s = K.Scene(draft=True)                          # quick and rough; leave draft out for the real thing
    g = K.Grid((-1, -1, -1), (1, 1, 1), s.h)         # a block of space to sculpt in
    d = K.smin(g.ell((0, 0, 0), (.8, .8, .9)), g.ell((0, -.8, 0), (.2, .2, .2)), .1)
    s.sculpt(d, g, K.hexc('#f4a271'), 'skin')
    s.render('head.png')                             # or view='body', low=-6 (feet), high=2 (top of the hat)

Sizes match the captain: the head is about 1 across from the middle, at (0, 0, 0). Z is up, he looks along -Y,
and his right hand is on the -X side.
"""
import math
import os

import bpy  # mathutils only loads after bpy
import numpy as np
from mathutils import Matrix, Vector
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage as ndi
from scipy.interpolate import make_interp_spline

F = np.float32
I4 = Matrix.Identity(4)
PORTRAIT = 4.64      # how much of the scene the captain's portrait shows, from top to bottom
MIDDLE = .10         # the height the portrait is centred on
BACKDROP = '#141a30'


# ------------------------------------------------------------------ field tools
# A field holds the distance to a surface at every point of a grid: below 0 is inside.
def smin(a, b, k):
    """joins two shapes, with a soft blend k wide"""
    h = np.maximum(k - np.abs(a - b), 0) / k
    return np.minimum(a, b) - h * h * k * .25


def smax(a, b, k):
    """keeps where two shapes overlap; smax(a, -b, k) cuts b out of a"""
    return -smin(-a, -b, k)


class Grid:
    """a block of space from lo to hi with points h apart. sym=True makes a shape on both sides"""
    def __init__(s, lo, hi, h):
        s.lo = np.array(lo, F); s.h = h; n = ((np.array(hi) - lo) / h).astype(int) + 1
        s.X, s.Y, s.Z = np.meshgrid(*[np.arange(n[i], dtype=F) * h + lo[i] for i in range(3)], indexing='ij')
        s.AX = np.abs(s.X)

    def ell(s, c, r, sym=False):
        """egg with middle c and radii r"""
        x, y, z = (s.AX if sym else s.X) - c[0], s.Y - c[1], s.Z - c[2]
        k0 = np.sqrt((x / r[0]) ** 2 + (y / r[1]) ** 2 + (z / r[2]) ** 2)
        k1 = np.sqrt((x / r[0] ** 2) ** 2 + (y / r[1] ** 2) ** 2 + (z / r[2] ** 2) ** 2)
        return (k0 * (k0 - 1) / (k1 + 1e-6)).astype(F)

    def cap(s, a, b, r, r2=None, sym=False):
        """rounded stick from a to b, r thick at a and r2 at b"""
        a = np.array(a, F); d = np.array(b, F) - a; r2 = r if r2 is None else r2
        x, y, z = (s.AX if sym else s.X) - a[0], s.Y - a[1], s.Z - a[2]
        t = np.clip((x * d[0] + y * d[1] + z * d[2]) / (d @ d), 0, 1)
        return (np.sqrt((x - t * d[0]) ** 2 + (y - t * d[1]) ** 2 + (z - t * d[2]) ** 2) - (r + (r2 - r) * t)).astype(F)

    def box(s, c, r, rnd=.1, sym=False, turn=None):
        """box with middle c, half sizes r and rounded edges. turn is a Matrix"""
        p = [(s.AX if sym else s.X) - c[0], s.Y - c[1], s.Z - c[2]]
        if turn is not None:
            m = np.array(turn.to_3x3().inverted(), F); p = [sum(m[i, j] * p[j] for j in range(3)) for i in range(3)]
        q = [np.abs(p[i]) - (r[i] - rnd) for i in range(3)]
        return (np.sqrt(sum(np.maximum(v, 0) ** 2 for v in q)) + np.minimum(np.maximum.reduce(q), 0) - rnd).astype(F)

    def at(s, v, p, order=1):
        """reads field v at the points p"""
        return ndi.map_coordinates(v, ((np.asarray(p) - s.lo) / s.h).T, order=order, mode='nearest')

    def front(s, v, x, z, lift=0):
        """where a line from the camera first meets the surface at (x, z), with the way it faces there"""
        x = np.atleast_1d(np.asarray(x, float)); z = np.atleast_1d(np.asarray(z, float)); n = v.shape[1]
        y = np.broadcast_to(s.lo[1] + np.arange(n) * s.h, (len(x), n))
        P = np.stack([np.repeat(x[:, None], n, 1), y, np.repeat(z[:, None], n, 1)], -1)
        val = s.at(v, P.reshape(-1, 3)).reshape(len(x), n); i = np.argmax(val < 0, 1); i = np.where(i == 0, n - 2, i)
        r = np.arange(len(x)); a = val[r, i - 1]; b = val[r, i]
        p = np.stack([x, s.lo[1] + (i - 1 + np.clip(a / (a - b + 1e-9), 0, 1)) * s.h, z], -1); e = s.h * 1.5
        N = nrm(np.stack([s.at(v, p + np.eye(3)[k] * e) - s.at(v, p - np.eye(3)[k] * e) for k in range(3)], -1))
        return p + N * lift, N


def nets(v, g):
    """turns field v into points and four-sided faces"""
    s = v < 0
    c = sum(s[i:s.shape[0] - 1 + i, j:s.shape[1] - 1 + j, k:s.shape[2] - 1 + k].astype(np.uint8) for i in (0, 1) for j in (0, 1) for k in (0, 1))
    act = (c > 0) & (c < 8); I = np.stack(np.nonzero(act), -1); idx = np.full(act.shape, -1, np.int64); idx[act] = np.arange(len(I))
    acc = np.zeros((len(I), 3)); cnt = np.zeros(len(I))
    for ax in range(3):
        o = [a for a in range(3) if a != ax]
        for p in (0, 1):
            for q in (0, 1):
                a = np.zeros(3, int); a[o[0]] = p; a[o[1]] = q; b = a.copy(); b[ax] = 1
                va = v[tuple((I + a).T)]; vb = v[tuple((I + b).T)]; m = (va < 0) != (vb < 0); t = np.where(m, va / (va - vb + 1e-12), 0)
                acc += m[:, None] * (a + t[:, None] * (b - a)); cnt += m
    Q = []
    for ax in range(3):
        u, w = (ax + 1) % 3, (ax + 2) % 3; A = np.moveaxis(s, (ax, u, w), (0, 1, 2)); m = A[:-1, 1:-1, 1:-1] != A[1:, 1:-1, 1:-1]
        i, j, k = np.nonzero(m); j += 1; k += 1; ins = A[i, j, k]; ID = np.moveaxis(idx, (ax, u, w), (0, 1, 2))
        q = np.stack([ID[i, j - 1, k - 1], ID[i, j, k - 1], ID[i, j, k], ID[i, j - 1, k]], -1); q[~ins] = q[~ins][:, ::-1]; Q.append(q)
    return g.lo + g.h * (I + acc / cnt[:, None]), np.concatenate(Q)


def cavity(v, g, V, wide=.045):
    """how hollow (below 0) or raised (above 0) the surface is at points V, about -1 to 1. Use it to shade creases"""
    return g.at(ndi.gaussian_filter(v, wide / g.h) - v, V) / .014


def eyelids(g, d, c, r, up, lo, roll=0, bag=True):
    """cuts an eye socket into head d and adds two lids round an eyeball at c of radius r.

    up and lo are the angles in degrees of the lid edges: up=14, lo=-30 is relaxed, up=42, lo=-42 is wide open.
    Returns the new head and the field of the lids alone, for colouring them."""
    k = r / .29; x, y, z = g.X - c[0], g.Y - c[1], g.Z - c[2]; rr = np.sqrt(x * x + y * y + z * z)
    a, b, o = math.radians(up), math.radians(lo), math.radians(roll); zz = -x * math.sin(o) + z * math.cos(o)
    top = y * math.sin(a) + zz * math.cos(a); low = -(y * math.sin(b) + zz * math.cos(b))
    lid = np.minimum(smax(rr - (r + .058 * k), -top, .03 * k), smax(rr - (r + .036 * k), -low, .03 * k))
    if bag:
        d = smin(d, (np.sqrt(x * x + (y + .20 * k) ** 2 + ((z + .30 * k) / .6) ** 2) - .17 * k) * .7, .08 * k)
    d = smax(d, -np.maximum(rr - (r + .03 * k), y), .03 * k)
    d = smin(d, smax(lid, y - .05 * k, .05 * k), .035 * k)
    return smax(d, -(rr - (r - .004)), .012), lid


def lash_line(c, r, up, roll=0, n=70):
    """points along the edge of an upper lid made by eyelids(), for a dark sweep"""
    a, o = math.radians(up), math.radians(roll); t = np.linspace(math.radians(24), math.radians(156), n); q = r * (1 + .052 / .29)
    u = np.cos(t) * q; y = -np.sin(t) * math.cos(a) * q; z = np.sin(t) * math.sin(a) * q
    return np.stack([c[0] + u * math.cos(o) - z * math.sin(o), c[1] + y, c[2] + u * math.sin(o) + z * math.cos(o) - .004], -1)


# ------------------------------------------------------------------ colour and curve helpers
def hexc(h):
    """'#rrggbb' as the plain-light colour Blender wants"""
    c = np.array([int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)])
    return np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)


def mix(a, b, t):
    """colour a where t is 0, b where t is 1"""
    t = np.asarray(t)[..., None]
    return a * (1 - t) + b * t


def sst(a, b, x):
    """smooth step from 0 at a to 1 at b"""
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def spline(P, n, k=3):
    """n points along a smooth curve through P"""
    P = np.array(P, float); t = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]; t /= t[-1]
    return make_interp_spline(t, P, k=min(k, len(P) - 1))(np.linspace(0, 1, n))


def nrm(v):
    """the same directions, 1 long"""
    return v / (np.linalg.norm(v, axis=-1, keepdims=True) + 1e-9)


# ------------------------------------------------------------------ places and outlines
def at(x, y, z):
    return Matrix.Translation((x, y, z))


def turn(degrees, axis):
    return Matrix.Rotation(math.radians(degrees), 4, axis)


def aim(p, n, spin=0):
    """matrix at p with +Z along n and +Y as near to up as it can be"""
    z = Vector(n).normalized(); x = Vector((0, 0, 1)).cross(z)
    if x.length < 1e-3:
        x = Vector((1, 0, 0))
    x.normalize(); R = Matrix((x, z.cross(x), z)).transposed().to_4x4()
    return Matrix.Translation(Vector(p)) @ R @ Matrix.Rotation(spin, 4, 'Z')


def star(r, k=.5, n=5):
    """outline of a star for poly()"""
    return [(r * (1 if i % 2 == 0 else k) * math.sin(i * math.pi / n), r * (1 if i % 2 == 0 else k) * math.cos(i * math.pi / n)) for i in range(2 * n)][::-1]


def gridq(n, m, wrap):
    """faces for n rows of m points; wrap joins each row into a ring"""
    i, j = np.meshgrid(np.arange(n - 1), np.arange(m if wrap else m - 1), indexing='ij'); j2 = (j + 1) % m
    return np.stack([i * m + j, i * m + j2, (i + 1) * m + j2, (i + 1) * m + j], -1).reshape(-1, 4)


# ------------------------------------------------------------------ scene
class Scene:
    """an empty Blender scene with the captain's materials. It only holds one character: making another clears it"""
    def __init__(s, draft=False, size=None, samples=None, h=None):
        s.size = size or (384 if draft else 1024); s.samples = samples or (16 if draft else 256)
        s.h = h or (.03 if draft else .0105); s.draft = draft; s.objects = []; s.MT = {}; s.rig = []
        bpy.ops.wm.read_factory_settings(use_empty=True); s.sc = bpy.context.scene
        for name, look in dict(
                skin=dict(rough=.47, coat=.05, sss=.22), hair=dict(rough=.33, coat=.12), gold=dict(rough=.24, metal=.72, coat=.3),
                cloth=dict(rough=.5, sheen=.04, coat=.12), velvet=dict(rough=.45, sheen=.05, coat=.2), gloss=dict(rough=.12, coat=1),
                eye=dict(rough=.12, coat=1), tooth=dict(rough=.2, coat=.6, emit=.2), glow=dict(emit=2.2), silver=dict(rough=.25, metal=.7, coat=.3),
                drop=dict(rough=.03, coat=1, trans=.55), enamel=dict(rough=.35, coat=.45)).items():
            s.mat(name, **look)

    def mat(s, name, rough=.4, metal=0, coat=0, sss=0, sheen=0, emit=None, trans=0, steam=0):
        """adds a material. Its colour comes from the object. steam=.5 makes a soft see-through puff, half solid in the middle"""
        m = bpy.data.materials.new(name); m.use_nodes = True; nt = m.node_tree; b = nt.nodes['Principled BSDF']; v = b.inputs
        a = nt.nodes.new('ShaderNodeAttribute'); a.attribute_name = 'Col'; nt.links.new(a.outputs['Color'], v['Base Color'])
        v['Roughness'].default_value = rough; v['Metallic'].default_value = metal; v['Coat Weight'].default_value = coat; v['Coat Roughness'].default_value = .08
        if sss:
            v['Subsurface Weight'].default_value = sss; v['Subsurface Radius'].default_value = (1, .32, .18); v['Subsurface Scale'].default_value = .09
        if sheen:
            v['Sheen Weight'].default_value = sheen; v['Sheen Roughness'].default_value = .4
        if emit:        # the captain's glowing parts are white; a coloured part glows in its own colour
            nt.links.new(a.outputs['Color'], v['Emission Color']); v['Emission Strength'].default_value = emit
        if trans:
            v['Transmission Weight'].default_value = trans; v['IOR'].default_value = 1.33
        if steam:
            f = nt.nodes.new('ShaderNodeLayerWeight'); p = nt.nodes.new('ShaderNodeMath'); p.operation = 'POWER'; p.inputs[1].default_value = 2
            i = nt.nodes.new('ShaderNodeMath'); i.operation = 'SUBTRACT'; i.inputs[0].default_value = 1; k = nt.nodes.new('ShaderNodeMath'); k.operation = 'MULTIPLY'; k.inputs[1].default_value = steam
            nt.links.new(f.outputs['Facing'], i.inputs[1]); nt.links.new(i.outputs[0], p.inputs[0]); nt.links.new(p.outputs[0], k.inputs[0]); nt.links.new(k.outputs[0], v['Alpha'])
        s.MT[name] = m
        return m

    def obj(s, V, Q, col, m, mw=I4, smooth=True):
        """object from points, faces, and one colour or a colour for each point. Faces go anticlockwise, seen from outside"""
        V = np.asarray(V, np.float64); Q = np.asarray(Q, np.int32); me = bpy.data.meshes.new('m')
        me.vertices.add(len(V)); me.vertices.foreach_set('co', V.ravel()); me.loops.add(Q.size); me.loops.foreach_set('vertex_index', Q.ravel())
        me.polygons.add(len(Q)); me.polygons.foreach_set('loop_start', np.arange(len(Q)) * Q.shape[1])
        ca = me.color_attributes.new('Col', 'FLOAT_COLOR', 'POINT'); col = np.broadcast_to(np.asarray(col, float), (len(V), 3))
        ca.data.foreach_set('color', np.c_[np.clip(col, 0, 1), np.ones(len(V))].astype(F).ravel())
        me.update(calc_edges=True); me.validate(); me.polygons.foreach_set('use_smooth', np.full(len(me.polygons), bool(smooth)))
        return s.add(bpy.data.objects.new('o', me), m, mw)

    def add(s, o, m, mw=I4):
        o.data.materials.clear(); o.data.materials.append(s.MT[m]); s.sc.collection.objects.link(o); o.matrix_world = mw; s.objects.append(o)
        return o

    def sculpt(s, v, g, col, m, mw=I4, shade=None):
        """object from a field, as nets() then obj(). shade is a dark colour painted into the creases"""
        V, Q = nets(v, g); col = np.broadcast_to(np.asarray(col, float), V.shape)
        if shade is not None:
            col = mix(col, np.asarray(shade), np.clip(-cavity(v, g, V) * .9, 0, .7))
        return s.obj(V, Q, col, m, mw)

    def sweep(s, P, A, B, m, dark, light=None, seg=24, lobes=0, amp=0, twist=0, face=(0, -1, 0), mw=I4, phase=0, pw=.7, tone=None):
        """tube along points P, A wide and B deep. lobes, amp and twist turn it into rope, light colours its ridges"""
        n = len(P); T = nrm(np.gradient(P, axis=0)); S = nrm(np.cross(T, np.broadcast_to(np.array(face, float), P.shape))); N = nrm(np.cross(S, T))
        A = np.broadcast_to(A, n); B = np.broadcast_to(B, n); th = np.linspace(0, 2 * np.pi, seg, endpoint=False)[None]; t = np.linspace(0, 1, n)[:, None]
        g = np.abs(np.sin(th * lobes / 2 + phase + twist * t)) if lobes else np.ones((n, seg)); rr = 1 + amp * (g - .7)
        V = P[:, None] + S[:, None] * (A[:, None] * np.cos(th) * rr)[..., None] + N[:, None] * (B[:, None] * np.sin(th) * rr)[..., None]
        c = np.broadcast_to(dark, V.shape) if light is None else mix(np.asarray(dark), np.asarray(light), np.clip(g ** pw, 0, 1))
        if tone is not None:
            c = c * tone[:, None, None]
        return s.obj(V.reshape(-1, 3), gridq(n, seg, True)[:, ::-1], c.reshape(-1, 3), m, mw)

    def lathe(s, prof, m, col, mw=I4, seg=48, flute=None):
        """turned shape: prof is a list of (radius, height) from bottom to top. flute=(count, depth) adds grooves"""
        p = np.array(prof, float); th = np.linspace(0, 2 * np.pi, seg, endpoint=False); r = p[:, 0][:, None] * np.ones((1, seg))
        if flute:
            r = r * (1 + flute[1] * np.cos(th * flute[0])[None] * (r > .02))
        V = np.stack([r * np.cos(th), r * np.sin(th), p[:, 1][:, None] * np.ones((1, seg))], -1); c = np.asarray(col, float)
        c = np.broadcast_to(c[:, None] if c.ndim == 2 else c, V.shape)
        return s.obj(V.reshape(-1, 3), gridq(len(p), seg, True), c.reshape(-1, 3), m, mw)

    def ball(s, c, r, m, col, mw=I4, rot=None, seg=40):
        """egg with middle c and three radii r"""
        a = np.linspace(0, np.pi, seg // 2 + 1); L = Matrix.Translation(Vector(c))
        if rot is not None:
            L = L @ rot
        return s.lathe(np.c_[np.sin(a), -np.cos(a)], m, col, mw @ L @ Matrix.Diagonal((*r, 1)), seg)

    def poly(s, pts, z0, z1, m, col, mw=I4, bev=.012):
        """flat shape with a bevelled edge, facing +Z of its matrix. Every edge must be in sight of the middle"""
        p = np.array(pts, float); c = p.mean(0); rings = [(1, z0), (1, z1 - bev), (1 - bev / np.abs(p - c).max() * 1.2, z1), (0, z1 + .004)]
        V = np.concatenate([np.c_[c + (p - c) * k, np.full(len(p), z)] for k, z in rings])
        q = gridq(4, len(p), True); x, y = p.T; left = (x * np.roll(y, -1) - y * np.roll(x, -1)).sum() > 0
        return s.obj(V, q if left else q[:, ::-1], col, m, mw, smooth=False)

    def words(s, text, size, m, col, mw=I4, deep=.004):
        """raised letters facing +Z of the matrix, centred on it, for labels and paperwork"""
        c = bpy.data.curves.new('t', 'FONT'); c.body = text; c.size = size; c.extrude = deep; c.align_x = 'CENTER'; c.align_y = 'CENTER'; c.resolution_u = 3
        t = bpy.data.objects.new('t', c); s.sc.collection.objects.link(t); me = bpy.data.meshes.new_from_object(t); bpy.data.objects.remove(t)
        ca = me.color_attributes.new('Col', 'FLOAT_COLOR', 'POINT'); ca.data.foreach_set('color', np.tile(np.r_[col, 1], len(me.vertices)).astype(F))
        return s.add(bpy.data.objects.new('o', me), m, mw)

    def bundle(s, P, Rw, n=7, depth=.62, mw=I4, seed=0, seg=40, lob=9, face=(0, -1, 0), c0=hexc('#3a1606'), c1=hexc('#a55016'), nn=170, ragged=.25, m='hair'):
        """lock of hair: n tapered, grooved strands along P, Rw wide. c0 is the dark of the grooves, c1 the ridges"""
        r = np.random.default_rng(seed); P = spline(P, nn); t = np.linspace(0, 1, nn)
        Rr = make_interp_spline(np.linspace(0, 1, len(Rw)), Rw, k=2)(t); Rr = np.maximum(Rr * np.sqrt(np.clip(t / .07, 0, 1)), .004)
        T = nrm(np.gradient(P, axis=0)); S = nrm(np.cross(T, np.broadcast_to(np.array(face, float), P.shape))); N = nrm(np.cross(S, T))
        s.sweep(P, Rr * .8, Rr * .8 * depth * 1.15, m, c0 * .8, c1 * .55, seg=64, lobes=26, amp=.10, mw=mw, face=face)
        for i, u in enumerate(np.linspace(-.92, .92, n)):
            e = 1 - ragged * r.random() * (abs(u) > .3); L = max(12, int(nn * e)); a = r.random() * 6; wob = .10 * np.sin(t * 7 + a)
            q = P + S * ((u + wob * .6) * Rr * .74)[:, None] + N * ((math.sqrt(max(0, 1 - u * u * .9)) * .72 + .06 * math.sin(i * 2.4)) * Rr * depth)[:, None]
            tt = np.linspace(0, 1, L); w = np.maximum(Rr[:L] * (1.55 / n + .10) * 1.15 * np.clip((1 - tt) / .16 if e < .995 else 1, 0, 1) ** .6 * np.clip(tt / .05 + .05, 0, 1), .002)
            v = .86 + .30 * r.random()
            s.sweep(q[:L], w, w * .9, m, c0, c1 * v, seg=seg, lobes=lob, amp=.16, twist=1.3 * (r.random() - .5), phase=a, mw=mw, face=face, tone=.82 + .35 * np.sin(np.pi * tt) ** 2)

    def eye(s, c, r, look=(0, 0), iris=.6, mw=I4, dark='#0e7fc4', light='#54e0ff', rim='#081236', white='#fbf7f2', glints=True):
        """glossy eyeball. look is (degrees to the +X side, degrees up). dark, light and rim colour the iris"""
        gx, gz = [math.radians(v) for v in look]; n = Vector((math.sin(gx) * math.cos(gz), -math.cos(gx) * math.cos(gz), math.sin(gz)))
        aa, tt = np.meshgrid(np.r_[np.linspace(0, iris * 1.2, 90), np.linspace(iris * 1.21, np.pi, 60)], np.linspace(0, 2 * np.pi, 160, endpoint=False), indexing='ij')
        q = aa / iris; V = np.stack([np.sin(aa) * np.cos(tt), np.sin(aa) * np.sin(tt), np.cos(aa)], -1) * r; V[..., 2] += .048 * r * np.clip(1 - q ** 2, 0, 1)
        ray = .5 + .5 * np.sin(tt * 23 + 3 * np.sin(tt * 5))
        ic = mix(mix(hexc(dark), hexc(light), np.clip(-np.sin(tt) * .65 + .35, 0, 1)), hexc(dark) * .45, .45 * ray * sst(.4, .9, q))
        col = mix(np.broadcast_to(hexc(white), V.shape), hexc('#e8b9a8'), .5 * sst(2.0, 3.2, q)); col = mix(col, hexc(rim), sst(1.045, 1.01, q))
        col = mix(col, ic, sst(.90, .80, q)); col = mix(col, hexc('#04060f'), sst(.56, .51, q)); em = mw @ aim(c, n)
        s.obj(V.reshape(-1, 3), gridq(len(aa), 160, True)[:, ::-1], col.reshape(-1, 3), 'eye', em)
        for ox, oy, k in ((-.36, .40, .214), (.34, -.36, .097)) if glints else ():
            v = Vector((ox * iris, oy * iris, 1)).normalized()
            s.ball(v * (r + .004), (k * r, k * r, .034 * r), 'glow', (1, .955, .87), em, rot=v.to_track_quat('Z', 'Y').to_matrix().to_4x4(), seg=28)

    # -------------------------------------------------------------- light, camera, picture
    def light(s, loc, tgt, energy, col, size):
        """soft square light at loc, shining at tgt"""
        L = bpy.data.lights.new('l', 'AREA'); L.energy = energy; L.color = col; L.size = size; o = bpy.data.objects.new('l', L); s.sc.collection.objects.link(o)
        o.location = loc; o.rotation_euler = (Vector(tgt) - Vector(loc)).to_track_quat('-Z', 'Y').to_euler(); s.rig.append(o)

    def stage(s, view='portrait', low=-6, high=2.1, spin=0):
        """puts in the captain's six lights, sky and camera, replacing any there already.

        'portrait' is framed as his portraits are. 'body' fits everything from height low to high, with the same
        light at a larger scale. spin walks the camera and lights round the character, in degrees."""
        for o in s.rig:
            bpy.data.objects.remove(o)
        s.rig = []; k = 1 if view == 'portrait' else (high - low) * 1.12 / PORTRAIT; mid = MIDDLE if view == 'portrait' else (low + high) / 2
        for loc, tgt, e, col, size in (
                ((-3.6, -6.2, 3.0), (0, -.3, .1), 520, (1, .91, .78), 1.8), ((3.6, -7, .3), (0, 0, -.1), 190, (1, .86, .84), 4), ((-.5, -6, -2.6), (0, 0, -.1), 90, (1, .74, .62), 4),
                ((-4.0, 3.0, 1.8), (-.3, 0, -.1), 270, (.20, .68, 1), 2.0), ((3.9, 3.7, 1.6), (.3, 0, -.1), 500, (.50, .32, 1), 2.2), ((0, 3, 5), (0, 0, 1), 160, (.5, .6, 1), 3)):
            s.light(Vector(loc) * k, Vector(tgt) * k, e * k * k, col, size * k)
        cam = bpy.data.cameras.new('c'); co = bpy.data.objects.new('c', cam); s.sc.collection.objects.link(co); s.sc.camera = co; s.rig.append(co)
        co.location = (0, -14.6 * k, MIDDLE * k); co.rotation_euler = (math.pi / 2, 0, 0); cam.lens = 36 * 14 / PORTRAIT; cam.clip_end = 100 * k
        bpy.context.view_layer.update(); W = turn(spin, 'Z') @ at(0, 0, mid - MIDDLE * k)
        for o in s.rig:
            o.matrix_world = W @ o.matrix_world
        if s.sc.world:
            return
        w = bpy.data.worlds.new('w'); s.sc.world = w; w.use_nodes = True; nt = w.node_tree; N = nt.nodes.new; bg = nt.nodes['Background']; bg.inputs[1].default_value = .55
        tc, sep, mr, rp = N('ShaderNodeTexCoord'), N('ShaderNodeSeparateXYZ'), N('ShaderNodeMapRange'), N('ShaderNodeValToRGB'); mr.inputs[1].default_value = -1; ramp = rp.color_ramp.elements
        ramp[0].color = (.10, .04, .08, 1); ramp[1].color = (.75, .85, 1, 1); ramp.new(.5).color = (.26, .24, .42, 1)
        nt.links.new(tc.outputs['Generated'], sep.inputs[0]); nt.links.new(sep.outputs[2], mr.inputs[0]); nt.links.new(mr.outputs[0], rp.inputs[0]); nt.links.new(rp.outputs[0], bg.inputs[0])

    def shoot(s, path):
        """plain Cycles picture on the graphics card, with a see-through background and no outline"""
        gpu(); r = s.sc.render; r.engine = 'CYCLES'; c = s.sc.cycles; c.device = 'GPU'; c.samples = s.samples; c.use_denoising = True; c.sample_clamp_indirect = 6
        r.resolution_x = r.resolution_y = s.size; r.film_transparent = True; s.sc.view_settings.view_transform = 'Standard'
        r.filepath = path; r.image_settings.file_format = 'PNG'; r.image_settings.color_mode = 'RGBA'; r.image_settings.color_depth = '8'; bpy.ops.render.render(write_still=True)

    def render(s, out, view='portrait', low=-6, high=2.1, spin=0, after=(), size=None):
        """finished picture with the ink outline. Objects in after, such as steam, go on top without an outline"""
        s.stage(view, low, high, spin); raw, top = out[:-4] + '_raw.png', out[:-4] + '_top.png' if after else None
        for o in after:
            o.hide_render = True
        s.shoot(raw)
        if after:       # everything else becomes a cut-out, so steam still passes behind a hand
            for o in s.objects:
                o.is_holdout = o not in after; o.hide_render = False
            s.shoot(top)
            for o in s.objects:
                o.is_holdout = False
        finish(raw, out, size or s.size, top)
        for p in (raw, top):
            if p:
                os.remove(p)


def gpu():
    """draws on the graphics card, in its quicker OptiX mode if it has one. In WSL it does not"""
    p = bpy.context.preferences.addons['cycles'].preferences
    for kind in ('OPTIX', 'CUDA'):
        p.compute_device_type = kind; p.get_devices()
        for d in p.devices:
            d.use = d.type == kind
        if any(d.use for d in p.devices):
            return


def grade(im):
    """the captain's stronger colours and contrast, on a picture of numbers from 0 to 1"""
    c = im[..., :3]; l = (c @ np.array([.3, .59, .11]))[..., None]; c = np.clip(l + (c - l) * 1.12, 0, 1)
    return np.dstack([c * .72 + .28 * (c * c * (3 - 2 * c)), im[..., 3]])


def over(top, a):
    """lays picture top on picture a"""
    ta, aa = top[..., 3:], a[..., 3:]; al = ta + aa * (1 - ta)
    return np.dstack([(top[..., :3] * ta + a[..., :3] * aa * (1 - ta)) / np.maximum(al, 1e-6), al])


def finish(raw, out, size=1024, top=None):
    """grades a raw picture, draws the dark outline round it, lays top over it if there is one, and saves it at size"""
    load = lambda p: np.asarray(Image.open(p).convert('RGBA')).astype(float) / 255
    im = grade(load(raw)); n = im.shape[0]; w = 12 * n / 1024; pad = np.pad(im, ((0, 60), (0, 0), (0, 0)), mode='edge'); a = pad[..., 3]
    solid = ndi.binary_fill_holes(a > .5); up = 4 if n < 800 else 2
    A = np.where(solid, np.maximum(a, ndi.binary_erosion(solid)), a)
    A = np.asarray(Image.fromarray((A * 255).astype(np.uint8)).resize((n * up, (n + 60) * up), Image.LANCZOS)).astype(float) / 255
    dist = ndi.gaussian_filter(ndi.distance_transform_edt(A < .5), 1.5 * up); o = np.clip((w * up - dist) / up + .5, 0, 1)
    o = np.asarray(Image.fromarray((o * 255).astype(np.uint8)).resize((n, n + 60), Image.BOX)).astype(float) / 255
    ink = np.dstack([np.broadcast_to(np.array([0x14, 0x1a, 0x30]) / 255., (*o.shape, 3)), o]); r = over(pad, ink)[:n]
    if top:             # smoothed a little, because thin steam comes out grainy
        t = grade(load(top)); t[..., :3] *= t[..., 3:]; t = ndi.gaussian_filter(t, (n / 300, n / 300, 0)); r = over(np.dstack([t[..., :3] / np.maximum(t[..., 3:], 1e-6), t[..., 3]]), r)
    img = Image.fromarray((np.clip(r, 0, 1) * 255 + .5).astype(np.uint8), 'RGBA')
    if n != size:       # shrink with the colours weighted by how solid they are, so edges stay clean
        pm = np.asarray(img).astype(F) / 255; pm[..., :3] *= pm[..., 3:]
        ch = np.dstack([np.asarray(Image.fromarray(pm[..., i]).resize((size, size), Image.LANCZOS)) for i in range(4)]); al = np.clip(ch[..., 3:], 0, 1)
        img = Image.fromarray((np.dstack([np.clip(ch[..., :3] / np.maximum(al, 1e-4), 0, 1), al]) * 255 + .5).astype(np.uint8), 'RGBA')
    img.save(out)


def sheet(pictures, out, big=560, phone=260, names=()):
    """contact sheet on dark blue: the pictures side by side, large above and at phone size below"""
    ims = [Image.open(p).convert('RGBA') for p in pictures]; gap = 20; bar = 34 if names else 0
    fit = lambda im, h: im.resize((round(im.width * h / im.height), h), Image.LANCZOS)
    rows = [[fit(im, h) for im in ims] for h in (big, phone)]; wide = max(im.width for im in rows[0])
    page = Image.new('RGBA', (gap + len(ims) * (wide + gap), big + phone + bar + 3 * gap), BACKDROP); pen = ImageDraw.Draw(page)
    for i in range(len(ims)):
        x = gap + i * (wide + gap)
        if names:
            pen.text((x + 4, 12), names[i], fill='#aab8ff', font=ImageFont.load_default(24))
        page.alpha_composite(rows[0][i], (x, bar + gap)); page.alpha_composite(rows[1][i], (x + (wide - rows[1][i].width) // 2, bar + big + 2 * gap))
    page.convert('RGB').save(out)
