"""Builds Clause's moving model, game/crew/clause.glb: a detailed sculpt, a light copy, bones and moves.

It needs Blender's Python package. Run it from the project's folder with:
    uv run --no-project --python 3.11 --with bpy==5.0.1 --with numpy --with scipy --with pillow python tools/crew/make_clause_model.py
Add "draft" for a quick rough one. out=<file.glb> saves it elsewhere, and sheet=<file.png> also draws every pose.
coarse=1.2 makes a coarser sculpt than the usual 1.04, for when 5.5 GB of memory is not enough.
The head, waistcoat, hands and clipboard are the very ones of the portraits in make_clause.py. The legs and feet are new.
"""
import ctypes
import gc
import math
import os
import sys

import bpy
import numpy as np
from scipy.interpolate import PchipInterpolator

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import crew_bake as B
import crew_kit as K
import make_clause as C
from crew_kit import at, gridq, hexc, mix, smax, smin, sst, turn
from mathutils import Vector

SET = dict(a.split('=', 1) for a in sys.argv[1:] if '=' in a)
DRAFT = 'draft' in sys.argv
OUT = SET.get('out', os.path.join(os.path.dirname(__file__), '../../game/crew/clause.glb'))
FLOOR = -4.65       # the height of its soles, where the middle of the head is about .3
PAINTED = .5        # how strongly the portrait's lights are painted into the colours
TALL = 1.75         # metres, to the top of its aerial
ANY = (1, 1, 1)     # light shapes take their colour from the sculpt
SIDES = ((-1, 'R'), (1, 'L'))               # its right hand is on the -X side

HEAD = at(0, -.08, .33) @ turn(-3, 'Y') @ turn(9, 'Z') @ turn(2, 'X') @ C.BIG
UPPER, FORE, PALM = .88, .92, .33           # PALM is how far the middle of the hand is from the wrist
SHOULDER = {'R': (-1.0, .05, -1.52), 'L': (1.0, .05, -1.52)}
BOARD = at(-1.28, -.98, -1.80) @ turn(-7, 'Y') @ turn(-8, 'Z') @ turn(80, 'X')      # where the clipboard is held
GRIP = Vector((-.60, -.42, -.28))           # the wrist, from the middle of the clipboard
PEN_END = (.20, -.22, .86)                  # the pen's blunt end, measured the same way as TIP
TIP = Vector((-.80, -.50, -.12))            # the pen's point, from the middle of the hand that holds it

# The face is the portrait's blank one. Its eyes, brows and mouth are lamps of their own, so they can move.
GLASS = dict(hw=.87, hh=.655, y=-.62, up=.10, bulge=.12)
LAMPS = {'eyeR': (-.40, -.0925, .19, .1275, .045), 'eyeL': (.38, -.0925, .19, .1275, .045), 'browR': (-.41, .255, .24, .034, .025), 'browL': (.39, .255, .24, .034, .025), 'mouth': (-.01, -.375, .13, .034, .025)}
LIDS = {'eyeR': (-.40, 0, .19, .16, .06), 'eyeL': (.38, 0, .19, .16, .06)}      # the closed part of each eye, dim behind it. It belongs to the eye, so a blink folds it away
GASP = (-.01, -.375, .115, .115, .10)       # an open mouth, made TINY so that it hides behind the other one until something shocks it
TINY = 1 / 8
HALO = .10          # how far a lamp's own glow reaches over the glass

s = K.Scene(draft=DRAFT, size=512, samples=24, h=.03 if DRAFT else .0155)
_bump = C.bump
C.bump = lambda m, scale, deep: _bump(m, scale, deep) if scale < 30 else None       # cloth threads are finer than the texture
C.materials(s); s.mat('bare', rough=.34, metal=.8); s.mat('glow', emit=.9)
for name, rough, metal in (('screen', .6, 1), ('steel', .22, .85)):         # black metal reflects nothing, so no lamp or sky can turn the glass grey
    v = s.MT[name].node_tree.nodes['Principled BSDF'].inputs; v['Roughness'].default_value = rough; v['Metallic'].default_value = metal
for name in ('screen', 'amber'):            # the bake reads the glow from the colour
    n = s.MT[name].node_tree; n.links.new(next(q for q in n.nodes if q.type == 'ATTRIBUTE').outputs['Color'], n.nodes['Principled BSDF'].inputs['Base Color'])
parts = []
fingers = []        # every finger that the portrait's hands ask for, so that each gets a light copy
_finger = C.finger


def _note(s, P, r, mw, *how):
    n = len(s.objects); _finger(s, P, r, mw, *how); fingers.append((P, r, mw, since(n)))


C.finger = _note
_outward = B.outward
B.outward = lambda o: None if o.data.materials and o.data.materials[0].name == 'paper' else _outward(o)       # it can only guess for a flat sheet, so part() turns those round


def fine(h):
    """how fine the next sculpts are"""
    if not DRAFT:
        s.h = h * float(SET.get('coarse', 1.04))


def since(n):
    return s.objects[n:]


def colours(o, change=None):
    """the colour of every point of a detailed object, or sets it to change(colours)"""
    q = o.data.attributes['Col'].data; a = np.empty(len(q) * 4, np.float32); q.foreach_get('color', a); a = a.reshape(-1, 4)
    if change:
        a[:, :3] = np.clip(change(a[:, :3]), 0, 1); q.foreach_set('color', a.ravel())
    return a


def polish(o):
    """paints a bright line and a dark band onto metal, because the phone has only a plain sky for it to reflect"""
    _outward(o); N = np.empty(len(o.data.vertices) * 3); o.data.vertex_normals.foreach_get('vector', N); N = K.nrm(N.reshape(-1, 3) @ np.array(o.matrix_world.to_3x3()).T); k = N @ (np.array((-.45, -.62, .64)) / .999)
    k = .74 + .34 * sst(-.6, .6, N[:, 2]) + 1.1 * np.exp(-((k - .97) / .035) ** 2) - .30 * np.exp(-((k - .80) / .07) ** 2) + .40 * np.exp(-((N @ [.30, -.74, -.60] - .97) / .025) ** 2)
    k += .9 * np.exp(-((N @ [-.20, -.80, .566] - .98) / .018) ** 2) + .5 * np.exp(-((N @ [-.566, -.80, .20] - .98) / .018) ** 2) - .20 * np.exp(-((N[:, 1] + 1) / .06) ** 2); colours(o, lambda c: c * k[:, None] * [1.08, 1.04, .94])


def part(name, bone, low, hi, **how):
    """one light part made from closed pieces. Where paint is chipped, the detailed one turns to metal"""
    for o in low:
        B.outward(o); o.hide_render = True
    for o in hi:
        kind = o.data.materials[0].name; tint = (.775, .75, .71) if kind in ('paint', 'enamel') else (.90, .86, .79) if kind == 'paper' and name == 'board' else (.78, .80, .80) if kind == 'suit' else (.86, .84, .86) if kind == 'shirt' else None     # the phone's lamp is brighter than the portrait's
        if tint:
            colours(o, lambda c: c * tint)
        if kind == 'steel':
            polish(o)
        if kind == 'paper':                 # some face backwards, and would be baked as if in the dark
            q = np.empty(len(o.data.polygons) * 3); o.data.polygons.foreach_get('normal', q)
            if q[2::3].mean() < 0:
                o.data.flip_normals()
        if kind == 'paint':
            n = len(o.data.polygons); a = np.empty(len(o.data.vertices) * 4, np.float32); o.data.attributes['Col'].data.foreach_get('color', a); v = np.empty(n * 4, np.int32); o.data.loops.foreach_get('vertex_index', v)
            o.data.materials.append(s.MT['bare']); o.data.polygons.foreach_set('material_index', (a[3::4][v.reshape(-1, 4)].mean(1) < .5).astype(np.int32))
    parts.append(B.Part(name, B.merge(low) if len(low) > 1 else low[0], hi, bone, **how))


def light(d, g, count, mw=K.I4):
    return B.lighten(s.obj(*K.nets(d, g), ANY, 'cloth', mw), count)


def loop(rings, mw=K.I4, closed=False):
    """light shape through rings of points, capped at both ends, or joined end to end"""
    R = np.asarray(rings, float)
    R = np.concatenate([R, R[:1]]) if closed else np.concatenate([np.broadcast_to(R[:1].mean(1, keepdims=True), R[:1].shape), R, np.broadcast_to(R[-1:].mean(1, keepdims=True), R[:1].shape)])
    return s.obj(R.reshape(-1, 3), gridq(len(R), R.shape[1], True), ANY, 'cloth', mw)


# ------------------------------------------------------------------ head
FAINT = [(.46, C.battery(1))]     # the battery sign


def glass(u, v):
    """a place on the curved screen"""
    q = GLASS; b = q['bulge'] * (1 - (u / q['hw']) ** 2 * .9) * (1 - (v / q['hh']) ** 2 * .9)
    return np.stack([u, q['y'] - b, v + q['up']], -1)


def corners(hw, hh, r, k):
    """rectangle with round corners and no points wasted on its straight sides"""
    t = np.radians(np.linspace(0, 90, k)); return np.concatenate([np.c_[x * (hw - r) + r * np.cos(t + a), z * (hh - r) + r * np.sin(t + a)] for x, z, a in ((1, 1, 0), (-1, 1, math.pi / 2), (-1, -1, math.pi), (1, -1, math.pi * 1.5))])


def glassy(U, V, halo=0.):
    """the glass with no lamps on it, but with their light in it. halo adds the close glow that moves with them"""
    d = C.field(U, V, [('eye', *q, 0) for q in LAMPS.values()], GLASS['hw'], GLASS['hh'], 4); wide = .034 * np.exp(-(U / .80) ** 4 - (V / .62) ** 4)       # nearly even all over, or a moving lamp would carry a patch of brighter glass along
    rim = sst(0, 1.6, (U / GLASS['hw']) ** 2 + (V / GLASS['hh']) ** 2); return 1.25 * C.face(U, V, [], GLASS['hw'], GLASS['hh'], 4, FAINT) + hexc('#171c4a') * .6 * rim[..., None] + hexc('#ff9a1e') * (wide + halo * near_glow(d))[..., None]


def near_glow(d, far=HALO):
    """how strong the light just outside a lamp is, d away from its edge. It is gone at far"""
    d = np.maximum(d, 0); return (.46 * np.exp(-d / .024) + .13 * np.exp(-d / .06)) * sst(far, far * .3, d)


def rings_of(x, z, w, h, r, n, *steps):
    """rings round one lamp, from its middle (0) to its edge (1), and beyond that how far outside it (1.05 is .05)"""
    def ring(k):
        m = max(k - 1, 0); p = corners(w + m, h + m, r + m, n)
        if n > 8:                           # points along the straight sides too, or the scan lines are lost there
            p = np.concatenate([np.concatenate([e, e[-1] + np.outer(np.linspace(0, 1, 42)[1:-1], f[0] - e[-1])]) for e, f in zip(np.split(p, 4), np.roll(np.split(p, 4), -1, 0))])
        return p * min(k, 1) + [x, z]
    return np.array([ring(k) for k in steps])


def scan(V):
    return (.94 + .06 * np.cos(V * 2 * np.pi / .036))[..., None]


def lamp(name):
    """one glowing shape in front of the glass. It is a piece of its own, so its edge stays sharp, with its glow on another piece behind it"""
    x, z, w, h, r = LAMPS[name]; eye = name in LIDS; full = lambda *k: rings_of(x, z, w, h, r, 40, *k); few = lambda *k: rings_of(x, z, w, h, r, 6, *k)
    q = full(*np.linspace(0, 1, 40)); U, V = q[..., 0], q[..., 1]; d = -C.field(U, V, [('eye', x, z, w, h, r, 0)], GLASS['hw'], GLASS['hh'], 4)
    c = mix(mix(hexc('#ffb20c'), hexc('#ffe62e'), sst(.0, .022, d)), hexc('#fff9b4'), .85 * np.exp(-((U - x) / (w * .62)) ** 2 - ((V - z) / (h * .62)) ** 2)) * scan(V); on_screen(name, name, q, .038, c, few(0, 1), 1.5)
    q = full(.9, *np.linspace(1, 1 + HALO, 40)); on_screen(name + 'glow', name, q, .010 if eye else .020, glassy(q[..., 0], q[..., 1], 1), few(.9, 1, 1 + HALO), 1.0)


def lid(name):
    """the closed part of one eye: a dim shutter that catches the light of the eye below it"""
    q, few = (rings_of(*LIDS[name], n, *np.linspace(0, 1, k)) for n, k in ((40, 40), (6, 2))); U, V = q[..., 0], q[..., 1]
    on_screen('eyelid' + name[-1], 'eyelid' + name[-1], q, .026, glassy(U, V, .75) + hexc('#ff9a2c') * (.13 + .17 * sst(.16, -.02, V))[..., None] * scan(V) ** 3, few, 1.1)


def gasp():
    """a round, open mouth: a glowing ring, and the dark inside and glow behind it"""
    x, z, w, h, r = GASP; size = lambda q: (q - [x, z]) * TINY + [x, z]; ring = lambda n, ks: np.array([corners(w - k, h - k, r - k, n) + [x, z] for k in ks]); q = ring(40, np.linspace(.040, 0, 24)); on = np.sin(np.linspace(0, np.pi, 24))[:, None] * np.ones(q.shape[1])
    on_screen('gasp', 'gasp', size(q), .030, mix(hexc('#ffb20c'), hexc('#fff27a'), on) * scan(q[..., 1]), size(ring(8, (.040, 0))), 1.5 / TINY)
    q = rings_of(x, z, w, h, r, 40, *np.linspace(0, 1, 40), *np.linspace(1, 1.06, 30)[1:]); U, V = q[..., 0], q[..., 1]; d = np.abs(-C.field(U, V, [('eye', *GASP, 0)], GLASS['hw'], GLASS['hh'], 4) - .020) - .020; on_screen('gaspglow', 'gasp', size(q), .025, glassy(U, V) + hexc('#ff9a1e') * near_glow(d, .06)[..., None], size(rings_of(x, z, w, h, r, 8, 0, .7, 1, 1.06)), 1.0 / TINY)


def on_screen(name, bone, P, out, c, L, size):
    """a glowing patch that stands out in front of the glass, from rings of places on it: P with colours c in full, and L for the light copy"""
    hi, low = (s.obj((glass(p[..., 0], p[..., 1]) - [0, out, 0]).reshape(-1, 3), gridq(len(p), p.shape[1], True)[:, ::-1], k, kind, HEAD) for p, k, kind in ((P, c.reshape(-1, 3), 'screen'), (L, ANY, 'cloth')))
    for o in (hi, low):
        k = np.empty(len(o.data.polygons) * 3); o.data.polygons.foreach_get('normal', k)
        if k[1::3].mean() > 0:
            o.data.flip_normals()
    part(name, bone, [low], [hi], size=size, reach=.03, contact=False)


def head():
    look = dict(C.MOODS['blank'], face=[], faint=FAINT, bulb=.9); C.head(s, HEAD, look); o = since(0); assert len(o) == 57
    shell, rings, screen, dials, stalk = o[0], o[1:4], o[4], (o[17:23], o[32:38]), o[49:]; hw, hh, up = GLASS['hw'], GLASS['hh'], GLASS['up']
    P = B.points(screen); c = glassy(P[:, 0], P[:, 2] - up); colours(screen, lambda _: c)
    for q, most in zip(rings, (.50, .30, .65)):         # the lamps light up the inside of the frame
        P = B.points(q); U, V = P[:, 0], P[:, 2] - up; d = np.hypot(np.maximum(np.abs(U) - hw + .27, 0), np.maximum(np.abs(V) - hh + .27, 0)) - .27; k = most * sst(.045, -.015, d) * (.35 + .65 * np.exp(-np.maximum(C.field(U, V, [('eye', *w, 0) for w in LAMPS.values()], hw, hh, 4), 0) / .22)); colours(q, lambda c: mix(c, hexc('#ffa02a'), k))
    P = B.points(stalk[7]); k = P[:, 2] / .30; n = K.nrm((P - [0, 0, .1825]) @ np.array((HEAD @ stalk_way()).to_3x3()).T)[:, 1]; colours(stalk[7], lambda _: mix(mix(hexc('#ff9a14'), hexc('#ffd83a'), sst(.1, .75, k)), hexc('#fffbc8'), sst(.62, .97, np.abs(n))))      # hot in the middle from the front and from the back
    g = K.Grid((-1.32, -1.12, -1.16), (1.32, 1.0, 1.16), .045); d = np.minimum(C.slab(g, (1.09, .36, .95), .24, (.045, .05, .045), (0, -.44, 0)), C.slab(g, (1.04, .66, .90), .30, (.05, .05, .05), (0, .14, 0)))
    for x, z, r, k in ((.98, .93, .30, .045), (-1.05, -.72, .22, .035)):
        d = d + k * np.exp(-((g.X - x) ** 2 + (g.Y + .72) ** 2 + (g.Z - z) ** 2) / r ** 2)
    p, w = g.front(d, -.66 + np.arange(5) * .075, np.full(5, -.735)); slot = np.concatenate([np.c_[.024 * np.cos(q := np.radians(np.linspace(a, a + 180, 9))), .024 * np.sin(q) + y] for a, y in ((0, .056), (180, -.056))])      # the slots on the chin are too thin for this coarser sculpt
    for i in range(5):
        s.poly(slot, 0, .012, 'rubber', C.DARK * .25, HEAD @ K.aim(p[i], w[i]), bev=.002)
    grille = s.objects[-5:]; P = B.points(shell); k = sst(-.05, .55, P[:, 1]); dirt = np.clip(1.3 * C.fbm(P * [1, 1, .5], 3.2, 77, 4) - .42 + .35 * sst(.45, .95, np.abs(P[:, 2])), 0, .55) * k; colours(shell, lambda c: mix(c * (1 - k[:, None] * [.13, .16, .22]), hexc('#7d6350'), dirt))       # the back is older and dirtier
    J = K.aim((0, .845, .06), (0, 1, 0)); n = len(s.objects); s.poly(C.roundrect(.62, .47, .10)[:-1], -.03, .016, 'enamel', C.WHITE * [.70, .64, .56], HEAD @ J, bev=.010); C.decal(s, C.sticker('asset'), HEAD @ J @ at(-.02, .10, .022) @ turn(-3, 'Z'), .86, .43)      # a hatch with a label
    for x, z in ((-1, -1), (-1, 1), (1, -1), (1, 1)):
        C.screw(s, J @ Vector((x * .52, z * .37, .016)), (0, 1, 0), .045, HEAD, spin=x + z * .4)
    for x in np.linspace(-.40, .40, 9):
        s.poly(slot, .0, .020, 'rubber', C.DARK * .25, HEAD @ J @ at(x, -.29, .0), bev=.002)
    grille += since(n); fragile = next(q for q in o if q.data.materials[0].name == 'paper'); q = np.empty(len(fragile.data.loops), np.int32); fragile.data.loops.foreach_get('vertex_index', q); t = B.points(fragile)[np.unique(q)]; a, b = t.min(0), t.max(0); p = np.array([(x, y) for y in np.linspace(a[1], b[1], 3) for x in np.linspace(a[0], b[0], 6)])
    p = np.c_[p, t[np.argmin(((t[None, :, :2] - p[:, None]) ** 2).sum(-1), 1), 2] + .010]; part('fragile', 'head', [disc(p, gridq(3, 6, False).tolist(), fragile.matrix_world)], [fragile], size=2.6, reach=.03)
    part('head', 'head', [light(smax(d, -C.hole(g, hw + .02, hh + .02, .26, up, -.54), .05), g, 2700, HEAD)], [shell] + grille + [q for q in o[5:17] + o[23:32] + o[38:49] if q is not fragile], size=1.5, reach=.055)
    rim = [np.c_[(q := corners(hw + k, hh + k, .27, 11))[:, 0], np.full(44, y), q[:, 1] + up] for k, y in ((.080, -.70), (.090, -.80), (.062, -.850), (.030, -.858), (-.004, -.835), (-.040, -.79), (-.068, -.735), (-.070, -.60))]
    part('rim', 'head', [loop(rim, HEAD, True)], rings, size=1.2, reach=.05)
    u, v = np.meshgrid(np.linspace(-hw, hw, 11), np.linspace(-hh, hh, 9), indexing='xy'); part('screen', 'head', [s.obj(glass(u, v).reshape(-1, 3), gridq(9, 11, False), ANY, 'cloth', HEAD)], [screen], size=1.6, reach=.04)
    for (x, n), hi in zip(SIDES, dials):    # the dials turn while it thinks
        r = .25; low = [s.lathe([(0, -.05), (.38, -.04), (.425, .05), (.40, .12), (.33, .155), (0, .155)], 'cloth', ANY, HEAD @ K.aim((x * 1.07, .16, .02), (x, 0, 0)), 20), s.lathe([(r * 1.25, -.03), (r * 1.22, .05), (r * 1.03, .075), (r * 1.01, r * .62), (r * .86, r * .76), (r * .58, r * .74), (r * .40, r * .89), (0, r * .92)], 'cloth', ANY, HEAD @ K.aim((x * 1.21, .16, .02), (x, 0, 0)), 18)]
        part('dial' + n, 'dial' + n, low, hi, reach=.04)
    P = np.array(look['aerial']); r = .034; t = np.linspace(0, 2 * np.pi, 11)[:-1]
    part('stalk', 'head', [s.lathe([(0, -.05), (.24, -.05), (.24, .0), (.16, .07), (.12, .12), (.105, .17), (.105, .26), (.03, .30), (0, .30)], 'cloth', ANY, HEAD @ at(*P[0]), 20)], stalk[:3], reach=.05)
    J = [P[0], P[1] - [0, 0, .05], P[1] + [.012, 0, .03], (P[1] + P[2]) / 2, P[2] - [.025, 0, .03], P[2] + [.04, 0, .0], (P[2] + P[3]) / 2, P[3]]; way = K.nrm(np.gradient(np.array(J), axis=0)); side = np.cross(way, [0, -1, 0])
    part('rod', stalk_bones, [loop([p + np.outer(np.cos(t), a) * r * k + np.outer(np.sin(t), [0, -1, 0]) * r * k for p, a, k in zip(J, side, (1, 1.2, 1.2, .85, 1.1, 1.1, .7, .7))], HEAD)], stalk[3:6], reach=.03, contact=False)
    b = .15; M = HEAD @ K.aim(P[3], P[3] - P[2]); part('bulb', 'aerial2', [s.lathe([(0, -.05), (b * .45, -.05), (b * .56, .0), (b * .63, .046), (b * .64, .058), (b * .67, .062)] + [(b * 1.01 * math.cos(q), .1825 + .163 * math.sin(q)) for q in np.radians(np.linspace(-42, 90, 9))], 'cloth', ANY, M, 26)], stalk[6:], size=1.4, reach=.035, contact=False)
    for name in LAMPS:
        lamp(name)
    for name in LIDS:
        lid(name)
    gasp()
    a, b = Vector((0, 0, -1.32)), HEAD @ Vector((0, .10, -.93)); n = len(s.objects); C.hose(s, [a, a.lerp(b, .5) + Vector((0, .02, 0)), b], .25, .10, .105); s.lathe([(0, -.05), (.34, -.05), (.37, .0), (.35, .06), (.27, .09), (0, .09)], 'steel', C.STEEL * .92, HEAD @ at(0, .10, -.985), 64); hi = since(n)
    t = np.linspace(0, 2 * np.pi, 15)[:-1]; part('neck', lambda V: {'head': (k := sst(-1.05, -.80, V[:, 2])), 'chest': 1 - k}, [loop([[(*(p := a.lerp(b, k))[:2], p.z) + np.array([math.cos(q), math.sin(q), 0]) * .27 for q in t] for k in np.linspace(0, 1, 7)]), s.lathe([(0, -.07), (.345, -.06), (.38, .0), (.355, .07), (.27, .10), (0, .10)], 'cloth', ANY, HEAD @ at(0, .10, -.985), 18)], hi, reach=.045)


def stalk_way():
    """how the bulb at the end of the aerial is turned"""
    P = [Vector(p) for p in C.MOODS['blank']['aerial']]; return K.aim(P[3], P[3] - P[2])


def stalk_bones(V):
    P = [HEAD @ Vector(p) for p in C.MOODS['blank']['aerial']]; a = sst(P[1].z - .03, P[1].z + .02, V[:, 2]); b = sst(P[2].x - .03, P[2].x + .03, V[:, 0])
    return {'head': 1 - a, 'aerial1': a * (1 - b), 'aerial2': a * b}


# ------------------------------------------------------------------ body
def hem(a):
    """how low the waistcoat hangs, for each angle round the body: two points in front"""
    return -2.43 - .155 * np.exp(-((np.abs(a + .06) - .30) / .16) ** 2)


def trunk(g):
    """the shirt under everything, as in the portrait"""
    return smin(g.box((0, .05, -2.05), (.90, .52, .88), .34), g.ell((0, -.02, -2.2), (1.02, .74, .85)), .2)


def disc(P, faces, mw):
    """a small round light shape facing +Z of mw, for a sticker"""
    me = bpy.data.meshes.new('m'); me.from_pydata([tuple(p) for p in P], [], faces); me.polygons.foreach_set('use_smooth', np.ones(len(faces), bool)); me.materials.append(s.MT['paper']); o = bpy.data.objects.new('m', me); o.matrix_world = mw; bpy.context.scene.collection.objects.link(o); s.objects.append(o)
    return o


def round_body(d, g, a, z, lift=0):
    """where a line from outside first meets the body, for each angle and height"""
    way = np.stack([np.sin(a), -np.cos(a), 0 * a], -1); r = np.linspace(1.25, .2, 260); P = way[:, None] * r[None, :, None] + np.stack([0 * a, 0 * a + .05, z], -1)[:, None]
    i = np.argmax(g.at(d, P.reshape(-1, 3)).reshape(len(a), -1) < 0, 1); return P[np.arange(len(a)), i] + way * lift


def body():
    n = len(s.objects); C.body(s, K.I4); o = since(n); g = K.Grid((-1.25, -.95, -2.75), (1.25, .85, -.98), .02); full = trunk(g) - .05
    V = B.points(o[1]); x, y, z = V.T; q = o[1].data.attributes['Col'].data; c = np.empty(len(q) * 4, np.float32); q.foreach_get('color', c); c = c.reshape(-1, 4)      # take out the threads: they are finer than the texture and turn into blotches
    band = np.abs((np.abs(x) * 1.42 - z - 1.90) / math.hypot(1, 1.42) - .055) * (y < .1) + (y >= .1); a, b = np.array((.84, .05, -1.50)), np.array((.48, -.07, -.48)); k = np.stack([np.abs(x), y, z], -1) - a; k = np.linalg.norm(k - np.clip(k @ b / (b @ b), 0, 1)[:, None] * b, axis=1) - .27
    c[:, :3] /= np.where((band < .060) | (k < .070), 1, .90 + .12 * np.sin(z * 330 + x * 330))[:, None]; q.foreach_set('color', np.clip(c, 0, 1).ravel())
    for i in (0, 1):                        # cut the cloth off along the hem
        V = B.points(o[i]); q = np.empty(len(o[i].data.loops), np.int32); o[i].data.loops.foreach_get('vertex_index', q); q = q.reshape(-1, 4); m = V[q].mean(1); c = np.empty(len(V) * 4, np.float32); o[i].data.attributes['Col'].data.foreach_get('color', c)
        new = s.obj(V, q[(m[:, 2] > hem(np.arctan2(m[:, 0], .05 - m[:, 1]))) & ((i == 1) | (m[:, 1] < .15) & (m[:, 2] > -2.05) | (m[:, 2] > -1.4))], c.reshape(-1, 4)[:, :3], ('shirt', 'suit')[i]); s.objects.remove(o[i]); B._bin(o[i]); o[i] = new
    n = len(s.objects); a = np.linspace(-np.pi, np.pi, 400); path = round_body(full, g, a, hem(a) + .012, .004); path = np.stack([np.convolve(np.r_[p[-6:-1], p, p[1:6]], np.ones(11) / 11, 'valid') for p in path.T], -1); C.cord(s, path, .024, 'gold', C.BRASS); C.stitches(s, round_body(full, g, a, hem(a) + .085, .006), hexc('#aab6f5'))
    V, q = C.finer(*K.nets(full + .007 - .022 * sst(.60, .70, g.Y), g)); m = V[q].mean(1); pin = sst(.0095, .0045, np.abs((V[:, 0] / .135 + .5) % 1 - .5) * .135)      # the portrait's waistcoat has a hole low on the back
    s.obj(V, q[(m[:, 1] > .60) & (m[:, 2] > -2.42)], mix(hexc('#2f3f8c'), hexc('#a9b6f2'), pin), 'suit')
    p, w = g.front(full, .02, -2.41); C.button(s, p[0], w[0], .062); more = since(n); pens, badge, chain, collar, tie = o[12:21], o[21:23], o[24:-10], o[-10:-4], o[-4:]; t = B.points(tie[1]); c = mix(hexc('#5a22c4'), hexc('#8d4cf0'), sst(-.14, .12, t[:, 2])); colours(tie[1], lambda _: c)       # stripes looked torn on something so small
    B.lighten(tie[0], 100000); B.lighten(tie[1], 60000)
    g = K.Grid((-1.25, -.95, -2.75), (1.25, .85, -.98), .04); d = smax(trunk(g) - .055, hem(np.arctan2(g.X, .05 - g.Y)) - g.Z, .03); share = lambda V: {'hips': (k := .8 * sst(-2.15, -2.55, V[:, 2])), 'chest': 1 - k}
    part('badge', 'chest', [plate(corners(.195, .088, .03, 3), -.05, .034, badge[0].matrix_world)], badge, size=2.4, reach=.03)
    under = K.Grid((-1.25, -.95, -2.75), (1.25, .85, -2.25), .03); V, q = K.nets(smax(trunk(under) - .05, hem(np.arctan2(under.X, .05 - under.Y)) + .010 - under.Z, .01), under); m = V[q]; m = np.cross(m[:, 1] - m[:, 0], m[:, 2] - m[:, 0]); lining = s.obj(V, q[np.abs(m[:, 2]) > .7 * np.linalg.norm(m, axis=1)], hexc('#141936'), 'suit')      # closes it from below, or the bake finds scraps of trim there
    part('waistcoat', share, [light(d, g, 2100)], o[:12] + chain + more + [lining], size=1.25, reach=.085)
    q = np.empty(len(o[23].data.loops), np.int32); o[23].data.loops.foreach_get('vertex_index', q); t = B.points(o[23])[np.unique(q)]; h = np.r_[.01, np.full(8, .55), np.full(16, 1)] * np.hypot(t[:, 0], t[:, 1]).max() * .99; a = np.r_[0, np.arange(8) * math.pi / 4, np.arange(16) * math.pi / 8]; p = np.stack([h * np.cos(a), h * np.sin(a)], -1); p = np.c_[p, t[np.argmin(((t[None, :, :2] - p[:, None]) ** 2).sum(-1), 1), 2] + .014]
    f = [(0, 1 + i, 1 + (i + 1) % 8) for i in range(8)] + [(1 + i, 9 + 2 * i, 10 + 2 * i, 9 + (2 * i + 2) % 16) for i in range(8)] + [(1 + i, 9 + (2 * i + 2) % 16, 1 + (i + 1) % 8) for i in range(8)]; part('sticker', 'chest', [disc(p, f, o[23].matrix_world)], o[23:24], size=2.6, reach=.03)
    part('collar', 'chest', [B.lighten(B.merge([q]), 300) for q in (collar[0], collar[3])], collar, size=1.1, reach=.03)
    part('tie', lambda V: {'tie': (k := sst(-1.42, -1.60, V[:, 2])) * (1 - (q := sst(-1.64, -1.84, V[:, 2]))), 'tie2': k * q, 'chest': 1 - k}, [B.lighten(B.merge([tie[0]]), 380), B.lighten(B.merge([tie[1]]), 420)], tie[:2], size=1.3, reach=.03)
    q = np.linspace(0, 2 * np.pi, 11)[:-1]; part('clip', 'tie', [loop([np.c_[np.full(10, x), .031 * k * np.cos(q), .021 * k * np.sin(q)] for x, k in ((-.137, .7), (-.130, 1), (.130, 1), (.137, .7))], tie[2].matrix_world)], tie[2:], size=1.4, reach=.02)
    low = []
    for q in pens[::3]:
        b = [q.matrix_world @ Vector(c) for c in q.bound_box]; mid = sum(b, Vector()) / 8; top = max(c.z for c in b); low.append(s.lathe([(0, top - .32), (.040, top - .32), (.042, top - .05), (.034, top - .012), (0, top + .004)], 'cloth', ANY, at(mid.x, mid.y, 0), 14))
    part('pens', 'chest', low, pens, size=1.2, reach=.03)
    n = len(chain); C3 = np.array([sum((q.matrix_world @ Vector(c) for c in q.bound_box), Vector()) / 8 for q in chain]); C3 = C3[np.linspace(0, n - 1, 11).astype(int)]; way = K.nrm(np.gradient(C3, axis=0)); up = K.nrm(np.cross(way, [0, -1, 0]))
    V = B.points(o[1]); q = np.empty(len(o[1].data.loops), np.int32); o[1].data.loops.foreach_get('vertex_index', q); q = q.reshape(-1, 4); m = V[q].mean(1); c = np.empty(len(V) * 4, np.float32); o[1].data.attributes['Col'].data.foreach_get('color', c)
    cloth = s.obj(V, q[(m[:, 1] < 0) & (np.abs(m[:, 0] - .4) < .45) & (np.abs(m[:, 2] + 2.13) < .14)], c.reshape(-1, 4)[:, :3], 'suit')        # seen through the links. It must not shade the waistcoat, which is in the same place
    part('chain', 'chest', [loop([p + np.array([u * .030, [0, -.028, 0], -u * .030, [0, .02, 0]]) for p, u in zip(C3, up)])], chain + [cloth], reach=.03, contact=False)


def patch(x, z):
    """how far a place on the trousers is from the edge of the patch on its left knee"""
    a = math.radians(-6); x, z = x - .55, z + 3.32; return np.maximum(np.abs(x * math.cos(a) + z * math.sin(a)) - .19, np.abs(z * math.cos(a) - x * math.sin(a)) - .17)


def trousers():
    def cloth(h):
        g = K.Grid((-1.2, -.95, -4.2), (1.2, .95, -2.1), h); d = np.maximum(trunk(g) + .006, g.Z + 2.25); leg = g.cap((.46, .03, -2.8), (.52, .05, -4.2), .47, .33, True); c = .46 + .06 * (-2.8 - g.Z) / 1.4
        leg = leg - .030 * np.exp(-((g.AX - c) / .035) ** 2) * (g.Y < 0) * sst(-2.8, -3.1, g.Z) * sst(-3.74, -3.60, g.Z)     # pressed crease
        d = smin(d, leg, .14)
        for leg, z, lean, side, wide in ((-1, -3.24, .34, 1, .5), (-1, -3.43, -.30, -1, .55), (-1, -3.63, .22, 1, .8), (-1, -2.93, .62, -1, .5), (1, -2.99, .50, 1, .6), (1, -3.60, -.26, -1, .7), (1, -3.70, .12, 1, .6)):      # a few soft folds at the knee and above the cuff, deepest on one side, and not the same on both legs
            u = g.Z - z - lean * (g.AX - .48) - .10 * g.Y; k = np.clip(.5 + side * (g.AX - .48) / wide, 0, 1) * sst(-.04, .04, leg * g.X); d = d + (.020 * np.exp(-(u / .030) ** 2) - .013 * np.exp(-((u - .070) / .050) ** 2)) * k * sst(-3.75, -3.66, g.Z)
        d = d - .014 * sst(.012, -.012, patch(g.X, g.Z)) * (g.Y < 0); cuff = np.maximum(d - .035, np.abs(g.Z + 3.86) - .10); return g, np.minimum(np.maximum(d, -3.92 - g.Z), smin(cuff, cuff, .01)).astype(K.F), d
    g, d, _ = cloth(s.h); V, Q = C.finer(*K.nets(d, g)); N = K.nrm(np.stack([g.at(d, V + e) - g.at(d, V - e) for e in np.eye(3) * .03], -1)); low = V[:, 2] < -3.76; trim = hexc('#c9c4ea')
    side = N[:, 0] * np.sign(V[:, 0]) > .6; k = np.abs(V[:, 1] - .04); c = np.broadcast_to(hexc('#6f6c9c'), V.shape) * (.90 + .16 * C.fbm(V, 2.4, 31, 3))[:, None]; c = mix(c, hexc('#4b2a9a'), sst(.075, .065, k) * side); c = mix(c, trim, .8 * sst(.007, .003, np.abs(k - .088)) * (np.sin(V[:, 2] * 100) > -.3) * side); c = mix(c, hexc('#4a4678'), low * .8)
    k = patch(V[:, 0], V[:, 2]); pin = sst(.0165, .0095, np.abs(((V[:, 0] + .07 * V[:, 2]) / .115) % 1 - .5) * .115); c = mix(c, mix(hexc('#3a50b4'), hexc('#c3ccff'), pin), sst(.004, -.004, k) * (V[:, 1] < 0))       # mended with cloth from the waistcoat
    c = c * np.clip(1 + .45 * np.minimum(K.cavity(d, g, V, .06), 0), .4, 1)[:, None]; c = mix(c, hexc('#0d0b1c'), sst(-3.915, -3.925, V[:, 2])); hi = [s.obj(V, Q, c, 'suit')]
    n = len(s.objects); t = np.linspace(0, 2 * np.pi, 90)
    for x, _ in SIDES:
        r = np.linspace(.25, .60, 200); P = np.stack([x * .51 + np.outer(np.cos(t), r), .05 + np.outer(np.sin(t), r), np.full((90, 200), -3.80)], -1); q = r[np.argmax(g.at(d, P.reshape(-1, 3)).reshape(90, -1) > 0, 1)] + .004; C.stitches(s, np.stack([x * .51 + q * np.cos(t), .05 + q * np.sin(t), np.full(90, -3.80)], -1), trim, r=.011)
    t = np.linspace(-1, 1, 24); a = math.radians(-6); q = np.concatenate([np.c_[t * .165, 0 * t + .145], np.c_[0 * t + .165, -t * .145], np.c_[-t * .165, 0 * t - .145], np.c_[0 * t - .165, t * .145]]) @ np.array([[math.cos(a), math.sin(a)], [-math.sin(a), math.cos(a)]]) + [.55, -3.32]; C.stitches(s, g.front(d, q[:, 0], q[:, 1], .003)[0], hexc('#ffcf5a'), long=.055, gap=.035, r=.012)
    hi += since(n); g, d, _ = cloth(.045); part('trousers', lambda V: {'root': (k := sst(-2.9, -3.75, V[:, 2])), 'hips': 1 - k}, [light(d, g, 1400)], hi, size=.95, reach=.06)


def sole(g):
    return smax(C.slab(g, (.41, .66, .20), .18, (.03, .04, .05), (0, -.26, -4.80)), np.abs(g.Z + 4.95) - .05, .022).astype(K.F)


def feet():
    for x, n in SIDES:
        M = at(x * .53, .05, FLOOR + 5) @ turn(x * 11, 'Z')      # drawn with its sole at -5

        def boot(h):
            g = K.Grid((-.52, -1.02, -5.02), (.52, .52, -4.30), h); d = C.slab(g, (.37, .62, .20), .19, (.03, .04, .05), (0, -.26, -4.74)); d = smin(d, g.ell((0, .02, -4.62), (.30, .33, .22)), .16); return g, np.maximum(d, -4.92 - g.Z)
        k = len(s.objects); g, d = boot(s.h); w = d; C.paint(s, C.groove(d, g.Y + .14, .010, .03), g, M, seed=61 + x, wear=1.0, whole=w, stripe=(.03, .05, hexc('#6a45c8')), dirt=lambda P: .8 * sst(-4.74, -4.92, P[:, 2]) + .5 * np.exp(-np.abs(P[:, 1] + .14) / .03))
        s.sculpt(smax(d - .024, np.abs(g.Z + 4.835) - .055, .022).astype(K.F), g, C.STEEL, 'steel', M, shade=C.DARK); s.sculpt(sole(g), g, C.RUBBER * 1.25, 'rubber', M)      # a steel band and a plain sole, all the way round
        for y in (-.30, .22):
            for side in (-1, 1):
                p = Vector((side * .385, y, -4.74)); C.screw(s, p, (side, 0, .15), .042, M, spin=y * 5)
        s.lathe([(.27, -4.52), (.29, -4.46), (.27, -4.41), (.20, -4.39), (0, -4.39)], 'steel', C.STEEL * .9, M, 48); C.hose(s, [(0, 0, -4.05), (0, 0, -4.25), (0, 0, -4.42)], .20, .12, .085, mw=M); hi = since(k)
        g, d = boot(.04)
        part('foot' + n, 'root', [light((d - .012).astype(K.F), g, 560, M), light(sole(g), g, 260, M), s.lathe([(0, -4.6), (.29, -4.56), (.295, -4.45), (.22, -4.385), (.215, -4.05), (0, -4.05)], 'cloth', ANY, M, 14)], hi, size=.9, reach=.05)


# ------------------------------------------------------------------ arms: stiff pieces, joined by a steel ball at each elbow
def hold(T, out):
    """the arm pose that puts the clipboard at T"""
    R = T.to_3x3(); return tuple(T @ GRIP), out, tuple(R @ Vector((0, 1, 0))), tuple(R @ Vector((0, 0, 1)))


def write(tip, out, way, palm):
    """the arm pose that puts the pen's point at tip"""
    return tuple(Vector(tip) - B.frame(way, palm) @ (turn(90, 'Z') @ at(0, 0, PALM) @ TIP)), out, way, palm


HELD = hold(BOARD, (-.6, .5, -1))
POISED = ((1.58, -.80, -1.98), (1, .5, -.8), (.05, -.05, 1), (-.1, -1, 0))


def arm_at(side, pose):
    return B.arm(SHOULDER[side], *pose, UPPER, FORE)


REST = dict(R=arm_at('R', HELD), L=arm_at('L', POISED))


def light_finger(P, r, mw, _=None):
    """light copy of one finger: a ball for each joint and a sleeve for each link, just like the detailed one"""
    P = [np.array(p, float) for p in P]; low = []
    for i, (a, b) in enumerate(zip(P[:-1], P[1:])):
        k = r * (1 - .08 * i); L = np.linalg.norm(b - a); M = mw @ K.aim(a, b - a); q = np.linspace(0, np.pi, 6); low.append(s.lathe(np.c_[np.sin(q), -np.cos(q)] * k * .925, 'cloth', ANY, M, 10))
        row = [(k * .72, k * .45), (k * .98, k * .62)]; row += [(k * 1.02, L * .5), (k * .96, L - k * .62), (k * .70, L - k * .45)] if i < len(P) - 2 else [(k * .98, L * .52), (k * .90, L * .60)] + [(k * .9 * math.cos(u), L * .62 + L * .42 * math.sin(u)) for u in np.radians((32, 62, 90))]; low.append(s.lathe(row, 'cloth', ANY, M, 11))
    return low


def digits(name, bone, size):
    """makes one part of every finger noted so far. Nothing else is in it, so nothing else can smear onto it"""
    part(name, bone, [q for f in fingers for q in light_finger(*f)], [q for f in fingers for q in f[3]], size=size, reach=.014, contact=False)


def pen_hand(G):
    """the portrait's hand with a pen, but with three fingers closed right round it and the last one tucked in"""
    a, b = tuple(TIP), PEN_END; near = lambda t, way, off: C.beside(a, b, t, way, off); C.palm(s, G, bolt=False); n = len(s.objects); C.pencil(s, a, b, .050, G); pen = since(n)
    C.finger(s, [(-.17, -.05, .25), (-.22, -.20, .50), (-.40, -.42, .48), near(.31, (-.62, -.70, .62), .100)], .080, G); C.finger(s, [(-.24, -.08, -.12), (-.33, -.36, -.12), near(.37, (.62, -.72, -.62), .102)], .086, G)
    C.finger(s, [(.01, -.05, .28), (.01, -.29, .42), (-.17, -.31, .28), near(.27, (.25, .9, -.35), .100)], .080, G); C.finger(s, [(.18, -.05, .24), (.19, -.30, .27), (.11, -.38, .08), (.05, -.24, -.02)], .074, G); return pen


def plate(edge, z0, z1, mw):
    return loop([np.c_[edge, np.full(len(edge), z)] for z in (z0, z1)], mw)


def arms():
    for x, n in SIDES:
        U, L, _ = REST[n]; k = len(s.objects); C.sleeve(s, [(0, 0, 0), (0, .01, UPPER * .45), (0, 0, UPPER - .16)], .27, U, seed=x + 2); hi = since(k)
        part('upper' + n, 'upper' + n, [s.lathe([(0, -.29), (.16, -.23), (.27, -.08), (.29, .08), (.285, .30), (.265, UPPER - .42), (.29, UPPER - .37), (.292, UPPER - .20), (.25, UPPER - .125), (0, UPPER - .16)], 'cloth', ANY, U, 26)], hi, reach=.06, contact=False)
        k = len(s.objects); s.ball((0, 0, 0), (.185,) * 3, 'steel', C.STEEL * .8, L); C.forearm(s, (0, 0, .02), (0, 0, FORE), L, .17); m = .02 + (FORE - .02) / 2; hi = since(k)
        part('fore' + n, 'fore' + n, [s.lathe([(0, -.19), (.11, -.155), (.18, -.06), (.185, .05), (.187, .07), (.19, m - .02), (.145, m + .02), (.145, FORE - .12), (.208, FORE - .08), (.212, FORE - .02), (.195, FORE + .055), (0, FORE + .055)], 'cloth', ANY, L, 14)], hi, reach=.045, contact=False)
    # Its right hand and the clipboard, which it never puts down
    del fingers[:]; k = len(s.objects); C.clipboard(s, BOARD, kind=0); C.label(s, 'asset', *flat(), BOARD, (0, -.05, -.035), (0, 0, -1), .72, 184); C.grip(s, BOARD, r=.092, ys=(.12, -.12, -.36), reach=.12); C.finger(s, [(-.52, -.44, -.30), (-.32, -.50, -.22), (-.12, -.44, -.12)], .092, BOARD); own = {q for f in fingers for q in f[3]}; hi = [q for q in since(k) if q not in own]; w, h = .56, .74; shade(hi, h); digits('grip', 'handR', 1.7)
    low = []; g = K.Grid((-.42, -.52, -.24), (.42, .52, .24), .045); low.append(light(C.slab(g, (.26, .36, .15), .12, (.03, .02, .02)), g, 130, BOARD @ at(-.58, -.17, -.24)))
    low.append(plate(corners(w, h, .10, 5), -.036, .036, BOARD)); pw, ph = w * 2 - .13, h * 2 - .20; u, v = np.meshgrid(np.linspace(-1, 1, 8), np.linspace(-1, 1, 9), indexing='xy'); z = .16 * np.clip((u - v - 1.35) / .65, 0, 1) ** 2 + .062
    P = np.stack([u * pw / 2, v * ph / 2 - .05, z], -1); edge = np.concatenate([P[0], P[1:, -1], P[-1, -2::-1], P[-2:0:-1, 0]]); page = np.concatenate([P.reshape(-1, 3), edge, edge * [1.015, 1.01, 0] + [0, 0, .034]]); m = len(edge); low.append(s.obj(page, np.concatenate([gridq(9, 8, False), (gridq(2, m, True) + 72)[:, ::-1]]), ANY, 'cloth', BOARD))
    g = K.Grid((-.36, -.18, -.04), (.36, .24, .18), .03); d = smin(g.box((0, 0, .055), (.275, .09, .04), .03), g.box((0, .085, .06), (.135, .08, .037), .03), .05); d = smin(d, g.cap((-.22, -.015, .095), (.22, -.015, .095), .034), .02); low.append(light(d, g, 200, BOARD @ at(0, h - .07, .03)))
    part('board', 'handR', low, hi, size=1.8, reach=.035, contact=False)
    del fingers[:]; k = len(s.objects); G = REST['L'][2] @ turn(90, 'Z') @ at(0, 0, PALM); pen = pen_hand(G); own = {q for f in fingers for q in f[3]} | set(pen); hi = [q for q in since(k) if q not in own]; digits('fingers', 'handL', 1.35); low = []; g = K.Grid((-.38, -.32, -.40), (.38, .32, .40), .045); low.append(light(C.slab(g, (.24, .15, .27), .11, (.03, .03, .02), taper=-.10), g, 150, G))
    part('palm', 'handL', low, hi, size=1.25, reach=.035, contact=False); b = Vector(PEN_END); L = (b - TIP).length
    part('pen', 'handL', [s.lathe([(0, 0), (.02, .03), (.047, .17), (.051, .20), (.051, L * .71), (.057, L * .74), (.049, L * .77), (.046, L * .97), (0, L)], 'cloth', ANY, G @ K.aim(TIP, b - TIP), 14)], pen, size=1.3, reach=.02, contact=False)


def shade(hi, h):
    """paints the soft shadows of the clip and the fingers onto the form, and darkens the edges of the sheets below it"""
    form = max((o for o in hi if o.data.materials[0].name == 'paper'), key=lambda o: len(o.data.vertices)); M = np.array(BOARD.inverted() @ form.matrix_world); P = B.points(form) @ M[:3, :3].T + M[:3, 3]; q = P[:, :2] - [.018, -.022]
    dark = .42 * np.exp(-np.hypot(np.maximum(np.abs(q[:, 0]) - .25, 0), np.maximum(h - .155 - q[:, 1], 0)) / .045)
    for p, r, _, _ in fingers[:3]:
        a, b = (np.array(v[:2], float) for v in p[-2:]); d = b - a; k = np.clip((q - a) @ d / (d @ d), 0, 1); dark = np.maximum(dark, .45 * np.exp(-np.maximum(np.linalg.norm(q - a - k[:, None] * d, axis=1) - r * .7, 0) / .040))
    colours(form, lambda c: c * (1 - dark[:, None] * [.80, 1, 1.02]))
    for o in hi:
        if o.data.materials[0].name == 'paper' and o is not form:
            colours(o, lambda c: c * .72)


def flat():
    """the back of the clipboard, for sticking a label on"""
    g = K.Grid((-.6, -.8, -.3), (.6, .8, .3), .05); return g.box((0, 0, 0), (.56, .74, .035), .02), g


# ------------------------------------------------------------------ bones and moves
def bones():
    spot = lambda p: tuple(HEAD @ Vector(p)); k = lambda M, z: tuple(M @ Vector((0, 0, z))); P = C.MOODS['blank']['aerial']
    b = dict(root=((0, 0, FLOOR), (0, 0, -3.9), None), hips=((0, .05, -2.95), (0, .05, -2.5), 'root'), chest=((0, .05, -2.45), (0, .05, -1.4), 'hips'), tie=((0, -.62, -1.42), (0, -.62, -1.72), 'chest'), tie2=((0, -.66, -1.72), (0, -.66, -2.0), 'tie'), head=(spot((0, .10, -.95)), spot((0, .10, .6)), 'chest'),
             eyes=(spot((0, -.7, .1)), spot((0, -.7, .4)), 'head'), aerial1=(spot(P[1]), spot(P[2]), 'head'), aerial2=(spot(P[2]), spot(P[3]), 'aerial1'))
    for name, (x, z, *_) in (LAMPS | {'gasp': GASP}).items():
        p = glass(np.array(x), np.array(z)) - [0, .03, 0]; b[name] = (spot(p), spot(p + [0, 0, .2]), 'eyes')
    for name in LIDS:                       # scaled from the middle of its eye
        b['eyelid' + name[-1]] = (*b[name][:2], name)
    for x, n in SIDES:
        U, L, H = REST[n]; b.update({'dial' + n: (spot((x * 1.07, .16, .02)), spot((x * 1.4, .16, .02)), 'head'), 'upper' + n: (k(U, 0), k(U, UPPER), 'chest'), 'fore' + n: (k(L, 0), k(L, FORE), 'upper' + n), 'hand' + n: (k(H, 0), k(H, .5), 'fore' + n)})
    return b


def arm_moves(side, keys):
    """turns for one arm from poses at a few times, worked out 15 times a second so that the hand stays on its path"""
    T = [k[0] for k in keys]; path = PchipInterpolator(T, np.array([np.concatenate(k[1]) for k in keys])); out = {n + side: dict(turn=[]) for n in ('upper', 'fore', 'hand')}
    for t in np.unique(np.r_[np.arange(0, T[-1], 1 / 15), T]):
        for n, q in zip(('upper', 'fore', 'hand'), B.reach_for(REST[side], arm_at(side, path(t).reshape(4, 3)))):
            out[n + side]['turn'].append((t, q))
    return out


O, ONE = (0, 0, 0), (1, 1, 1)


def on_head(*k):
    """turns about the head's own axes, which lean a little"""
    r = HEAD.to_quaternion(); return [(t, r @ B._euler(v) @ r.inverted()) for t, v in k]


def on_glass(*k):
    """slides along the glass: across, up, and if need be further out in front of it"""
    return [(t, tuple(HEAD.to_3x3() @ Vector((x, -.10 * abs(x) - .06 * abs(z) - sum(out), z)))) for t, x, z, *out in k]       # a little forward too, because the glass is curved


def moves(rig):
    m = lambda n, b: B.move(rig, n, b)
    m('idle-loop', {'hips': dict(slide=[(0, O), (1.8, (0, 0, -.022)), (3.6, O)]), 'chest': dict(turn=[(0, O), (1.7, (-1.3, 0, .6)), (3.6, O)], slide=[(0, O), (1.7, (0, 0, .026)), (3.6, O)]), 'tie': dict(turn=[(0, O), (1.9, (1.5, 0, 0)), (3.6, O)]), 'tie2': dict(turn=[(0, O), (2.0, (1, 0, 0)), (3.6, O)]),
                    'aerial1': dict(turn=on_head((0, O), (.9, (0, 3, 0)), (1.8, O), (2.7, (0, -3, 0)), (3.6, O))), 'aerial2': dict(turn=on_head((0, O), (.45, (0, -5, 0)), (1.35, (0, 7, 0)), (2.25, (0, 5, 0)), (3.1, (0, -7, 0)), (3.6, O))),
                    'upperR': dict(turn=[(0, O), (1.7, (1.4, 1, 0)), (3.6, O)]), 'upperL': dict(turn=[(0, O), (1.8, (1.5, -1.5, 0)), (3.6, O)]), 'handL': dict(turn=[(0, O), (.9, (0, 2, 0)), (2.4, (0, -3, 0)), (3.6, O)])})
    # It looks round in short, stiff turns, eyes first.
    m('look-loop', {'head': dict(turn=[(0, O), (1.2, O), (1.5, (0, -1, 21)), (3.1, (0, -1, 21)), (3.4, (3, 0, -2)), (4.3, (3, 0, -2)), (4.6, (-3, 3, -27)), (6.2, (-3, 3, -27)), (6.6, (0, 6, -9)), (7.3, (0, 6, -9)), (7.6, O), (8.4, O)]),
                    'eyes': dict(slide=on_glass((0, 0, 0), (.95, 0, 0), (1.1, .12, 0), (2.4, .12, 0), (2.55, .05, .03), (3.0, .05, .03), (3.15, -.04, -.05), (4.0, -.04, -.05), (4.15, -.13, .02), (5.4, -.13, .02), (5.6, -.06, 0), (6.3, -.06, 0), (6.6, .03, 0), (7.4, 0, 0), (8.4, 0, 0)))})
    m('blink', {n: dict(size=[(0, ONE), (.07, (1.06, .14, 1)), (.12, (1.06, .14, 1)), (.24, ONE)]) for n in ('eyeR', 'eyeL')})

    # Habit: it writes two lines on the form, dots the end, then slowly looks up at the player.
    desk = at(-.30, -1.15, -1.70) @ turn(-8, 'Y') @ turn(32, 'Z') @ turn(76, 'X'); R = desk.to_3x3(); reach = (.9, .1, -.8)

    def on(x, y, z=.075, sway=0):           # the pen's point at a place on the form. sway tips the pen over, so its far end swings
        T = R @ turn(sway, 'Z').to_3x3(); return write(desk @ Vector((x, y, z)), reach, tuple(T @ Vector((0, 1, 0))), tuple(T @ Vector((-.91, 0, .42))))
    ks = [(0, POISED), (.30, ((1.35, -1.15, -1.75), (1, .2, -.8), (-.05, -.1, 1), (-.4, -.9, 0))), (.6667, on(-.26, -.40, .20)), (.80, on(-.26, -.40))]
    for i in range(1, 8):                   # big strokes, up and down as it goes along, or nobody would notice on a phone
        ks.append((.80 + i * 2 / 15, on(-.26 + .052 * i, *((-.50, .075, -7) if i % 2 else (-.385, .075, 7)))))
    ks += [(1.8667, on(-.05, -.44, .24)), (2.0, on(-.24, -.47))] + [(2.0 + i * 2 / 15, on(-.24 + .060 * i, *((-.56, .075, -7) if i % 2 else (-.46, .075, 7)))) for i in range(1, 6)] + [(2.80, on(.12, -.46, .30, 6)), (2.90, on(.12, -.53))]
    ks += [(3.0667, on(.16, -.44, .20)), (3.9, on(.18, -.40, .22)), (4.25, ((1.30, -1.10, -1.80), (1, .2, -.8), (0, -.1, 1), (-.4, -.9, 0))), (4.7, POISED)]
    far = [(Vector(k[1][0]) - Vector(SHOULDER['L'])).length for k in ks]; print(f'  writing: the wrist is at most {max(far):.2f} from the shoulder, and it can reach {UPPER + FORE:.2f}')
    b = arm_moves('L', ks); b.update(arm_moves('R', [(0, HELD), (.6, hold(desk, (-1, .3, -.7))), (3.9, hold(desk, (-1, .3, -.7))), (4.6, HELD), (4.7, HELD)]))
    b.update({'head': dict(turn=[(0, O), (.15, O), (.65, (14, 3, -27)), (1.8, (15, 2, -22)), (2.0, (15, 4, -27)), (2.75, (15, 2, -23)), (2.9, (16, 2, -23)), (3.0, (15, 2, -23)), (3.75, (-3, -4, -6)), (4.2, (-3, -4, -6)), (4.7, O)]),
              'eyes': dict(slide=on_glass((0, 0, 0), (.2, -.08, -.08), (.85, -.10, -.09), (1.75, -.02, -.09), (2.05, -.10, -.10), (2.8, -.02, -.10), (3.05, -.02, -.10), (3.35, .02, .03), (4.2, .02, .03), (4.7, 0, 0))),
              'chest': dict(turn=[(0, O), (.65, (4, 0, -5)), (2.9, (4, 0, -5)), (3.8, (-1, 0, -1)), (4.7, O)]), 'mouth': dict(size=[(0, ONE), (.7, (.55, 1, 1)), (2.9, (.55, 1, 1)), (3.6, (1.25, 1, 1)), (4.2, (1.25, 1, 1)), (4.7, ONE)]),
              'browR': dict(turn=on_head((0, O), (.6, (0, 3, 0)), (2.9, (0, 3, 0)), (3.5, O), (4.7, O)), slide=on_glass((0, 0, 0), (.6, 0, -.03), (2.9, 0, -.03), (3.5, 0, .05), (4.2, 0, .05), (4.7, 0, 0))), 'browL': dict(turn=on_head((0, O), (.6, (0, -3, 0)), (2.9, (0, -3, 0)), (3.5, (0, -10, 0)), (4.2, (0, -10, 0)), (4.7, O)), slide=on_glass((0, 0, 0), (.6, 0, -.03), (2.9, 0, -.03), (3.5, 0, .13), (4.2, 0, .13), (4.7, 0, 0))),
              'aerial1': dict(turn=on_head((0, O), (.65, (0, 6, 0)), (1.0, O), (2.82, O), (2.95, (0, 9, 0)), (3.15, (0, -5, 0)), (3.6, (0, -16, 0)), (4.2, (0, -16, 0)), (4.7, O))), 'aerial2': dict(turn=on_head((0, O), (.65, (0, 12, 0)), (.9, (0, -6, 0)), (1.2, O), (2.82, O), (2.95, (0, 16, 0)), (3.15, (0, -10, 0)), (3.6, (0, -22, 0)), (4.2, (0, -22, 0)), (4.7, O))), 'dialR': dict(turn=on_head((0, O), (.85, O), (2.8, (70, 0, 0)), (3.4, (70, 0, 0)), (4.6, O), (4.7, O)))})
    for n in ('eyeR', 'eyeL'):              # half shut while it writes, one slow blink, then a steady stare
        b[n] = dict(size=[(0, ONE), (.5, (1, .62, 1)), (2.95, (1, .62, 1)), (3.12, (1.05, .14, 1)), (3.22, (1.05, .14, 1)), (3.6, (1, 1.18, 1)), (4.2, (1, 1.18, 1)), (4.7, ONE)], slide=on_glass((0, 0, 0), (.5, 0, -.045), (2.95, 0, -.045), (3.12, 0, 0), (4.7, 0, 0)))
        b['eyelid' + n[-1]] = dict(size=[(0, ONE), (.5, (1, 1.55, 1)), (2.95, (1, 1.55, 1)), (3.12, ONE), (3.6, (1, .85, 1)), (4.2, (1, .85, 1)), (4.7, ONE)])
    m('habit', b)

    # Tapped: it jumps, its aerial shoots up straight, then it leans in and looks at the player with one eye narrowed.
    up = at(-1.62, -.70, -1.35) @ turn(-24, 'Y') @ turn(-16, 'Z') @ turn(84, 'X'); lean = at(-1.30, -1.02, -1.88) @ turn(-10, 'Y') @ turn(-6, 'Z') @ turn(76, 'X')
    b = arm_moves('R', [(0, HELD), (.10, hold(at(0, 0, -.08) @ BOARD, HELD[1])), (.26, hold(up, (-1, .4, -.6))), (.45, hold(up, (-1, .4, -.6))), (.85, hold(lean, HELD[1])), (1.7, hold(lean, HELD[1])), (2.3, HELD), (2.4, HELD)])
    b.update(arm_moves('L', [(0, POISED), (.10, ((1.62, -.80, -2.06), *POISED[1:])), (.26, ((2.05, -.55, -1.15), (.6, .5, -1), (.30, -.05, 1), (-.1, -1, 0))), (.45, ((2.03, -.55, -1.2), (.6, .5, -1), (.30, -.05, 1), (-.1, -1, 0))), (.85, ((1.30, -1.10, -1.80), (1, .4, -.8), (-.15, -.25, 1), (-.2, -1, -.2))), (1.7, ((1.30, -1.10, -1.80), (1, .4, -.8), (-.15, -.25, 1), (-.2, -1, -.2))), (2.3, POISED), (2.4, POISED)]))
    b.update({'hips': dict(slide=[(0, O), (.10, (0, 0, -.15)), (.25, (0, .05, .22)), (.36, (0, .05, .19)), (.50, (0, 0, -.11)), (.64, (0, 0, .02)), (.85, (0, -.04, -.03)), (1.7, (0, -.04, -.03)), (2.3, O), (2.4, O)]), 'chest': dict(turn=[(0, O), (.10, (4, 0, 0)), (.25, (-7, 0, 0)), (.50, (4, 0, 0)), (.85, (8, 2, 0)), (1.7, (8, 2, 0)), (2.3, O), (2.4, O)]),
              'head': dict(turn=[(0, O), (.10, (6, 0, 0)), (.25, (-9, 0, -4)), (.50, (4, 0, -6)), (.90, (3, 9, -9)), (1.7, (3, 9, -9)), (2.3, O), (2.4, O)], slide=[(0, O), (.10, (0, 0, -.03)), (.25, (0, 0, .13)), (.42, (0, 0, .11)), (.56, (0, 0, -.03)), (.7, O), (2.4, O)]), 'tie': dict(turn=[(0, O), (.12, O), (.28, (-16, 20, 0)), (.42, (-12, -10, 0)), (.60, (3, 5, 0)), (.72, (-4, -3, 0)), (.86, O), (2.4, O)]), 'tie2': dict(turn=[(0, O), (.12, (0, -6, 0)), (.28, (-14, 22, 0)), (.42, (-20, -14, 0)), (.60, (4, -8, 0)), (.74, (-5, 5, 0)), (.90, O), (2.4, O)]),
              'eyes': dict(slide=on_glass((0, 0, 0), (.26, 0, .04), (.5, 0, .02), (.9, .05, .02), (1.7, .05, .02), (2.3, 0, 0), (2.4, 0, 0))), 'mouth': dict(size=[(0, ONE), (.12, ONE), (.20, (.3, .6, 1)), (.60, (.3, .6, 1)), (.85, (1.5, 1, 1)), (1.7, (1.5, 1, 1)), (2.3, ONE), (2.4, ONE)], turn=on_head((0, O), (.55, O), (.85, (0, -9, 0)), (1.7, (0, -9, 0)), (2.3, O), (2.4, O))),
              'browR': dict(slide=on_glass((0, 0, 0), (.12, 0, 0), (.26, 0, .165, .02), (.52, 0, .155, .02), (.85, 0, -.085), (1.7, 0, -.085), (2.3, 0, 0), (2.4, 0, 0)), turn=on_head((0, O), (.12, O), (.26, (0, -12, 0)), (.52, (0, -10, 0)), (.85, (0, 13, 0)), (1.7, (0, 13, 0)), (2.3, O), (2.4, O))), 'browL': dict(slide=on_glass((0, 0, 0), (.12, 0, 0), (.26, 0, .165, .02), (.52, 0, .155, .02), (.85, 0, .17, .02), (1.7, 0, .17, .02), (2.3, 0, 0), (2.4, 0, 0)), turn=on_head((0, O), (.12, O), (.26, (0, 12, 0)), (.52, (0, 10, 0)), (.85, (0, -12, 0)), (1.7, (0, -12, 0)), (2.3, O), (2.4, O))),
              'eyeR': dict(size=[(0, ONE), (.08, (1, .14, 1)), (.13, (1, .14, 1)), (.26, (1.10, 1.5, 1)), (.52, (1.08, 1.45, 1)), (.68, (1, .14, 1)), (.88, (1.05, .72, 1)), (1.7, (1.05, .72, 1)), (2.3, ONE), (2.4, ONE)], slide=on_glass((0, 0, 0), (.13, 0, 0), (.26, 0, .085), (.52, 0, .08), (.88, 0, -.03), (1.7, 0, -.03), (2.3, 0, 0), (2.4, 0, 0))), 'eyeL': dict(size=[(0, ONE), (.08, (1, .14, 1)), (.13, (1, .14, 1)), (.26, (1.10, 1.5, 1)), (.52, (1.08, 1.45, 1)), (.68, (1, .14, 1)), (.88, (.98, 1.55, 1)), (1.7, (.98, 1.55, 1)), (2.3, ONE), (2.4, ONE)], slide=on_glass((0, 0, 0), (.13, 0, 0), (.26, 0, .085), (.52, 0, .08), (.88, 0, .10), (1.7, 0, .10), (2.3, 0, 0), (2.4, 0, 0))),
              'eyelidR': dict(size=[(0, ONE), (.13, ONE), (.20, (.8, .2, 1)), (.60, (.8, .2, 1)), (.68, ONE), (.88, (1, 1.35, 1)), (1.7, (1, 1.35, 1)), (2.3, ONE), (2.4, ONE)]), 'eyelidL': dict(size=[(0, ONE), (.13, ONE), (.20, (.8, .2, 1)), (1.8, (.8, .2, 1)), (2.3, ONE), (2.4, ONE)]),
              'gasp': dict(size=[(0, ONE), (.12, ONE), (.26, (1.05 / TINY, 1.2 / TINY, 1)), (.52, (1 / TINY, 1.05 / TINY, 1)), (.62, ONE), (2.4, ONE)], slide=on_glass((0, 0, 0), (.12, 0, 0), (.20, 0, -.03, .035), (.58, 0, -.03, .035), (.62, 0, 0), (2.4, 0, 0))),
              'aerial1': dict(turn=on_head((0, O), (.12, (0, 10, 0)), (.28, (0, -34, 0)), (.42, (0, -18, 0)), (.56, (0, -36, 0)), (.72, (0, -24, 0)), (.9, (0, -30, 0)), (1.7, (0, -30, 0)), (2.1, (0, 6, 0)), (2.3, O), (2.4, O))), 'aerial2': dict(turn=on_head((0, O), (.12, (0, 14, 0)), (.28, (0, -84, 0)), (.42, (0, -50, 0)), (.56, (0, -88, 0)), (.72, (0, -58, 0)), (.9, (0, -70, 0)), (1.7, (0, -70, 0)), (2.1, (0, 10, 0)), (2.3, O), (2.4, O))),
              'dialR': dict(turn=on_head((0, O), (.12, O), (.5, (-160, 0, 0)), (1.8, (-160, 0, 0)), (2.1, (-80, 0, 0)), (2.4, O))), 'dialL': dict(turn=on_head((0, O), (.12, O), (.5, (160, 0, 0)), (1.8, (160, 0, 0)), (2.1, (80, 0, 0)), (2.4, O)))})
    m('tapped', b)


def glow_only():
    """darkens the plain colour of what glows, or the lamps would wash it out"""
    col, glow = (bpy.data.images[n] for n in ('col', 'glow')); a, b = (np.empty(len(i.pixels), np.float32) for i in (col, glow)); col.pixels.foreach_get(a); glow.pixels.foreach_get(b); a, b = a.reshape(-1, 4), b.reshape(-1, 4)
    a[:, :3] *= 1 - .97 * sst(.02, .08, b[:, :3].max(1))[:, None]; col.pixels.foreach_set(a.ravel()); col.update(); col.pack()


def main():
    fine(.0160); head(); gc.collect(); print('head', flush=True); fine(.0137); body(); gc.collect(); print('body', flush=True); fine(.0205); trousers(); fine(.019); feet(); fine(.017); arms(); gc.collect(); print(f'{len(s.objects)} objects, {sum(B.triangles(o) for o in s.objects)} triangles, light {sum(B.triangles(p.low) for p in parts)}', flush=True)
    ctypes.CDLL(None).malloc_trim(0)        # hands back the memory that the sculpting used
    top = max((p.low.matrix_world @ v.co).z for p in parts for v in p.low.data.vertices); B.unwrap(parts); size = int(SET.get('size', 1024 if DRAFT else 2048)); B.bake(s, parts, size, contact=not DRAFT, over=1 if DRAFT else 2, crease=.30, vivid=1.12, painted=0 if DRAFT else PAINTED, raw=SET.get('raw')); glow_only()
    rig = B.rig(parts, bones(), FLOOR, TALL / (top - FLOOR)); moves(rig); s.objects = [rig.children[0]]
    if 'sheet' in SET:
        for o in list(bpy.data.objects):    # leave only the light model in the pictures
            if o not in (rig, rig.children[0]) and o.type == 'MESH':
                o.hide_render = True
        shots = [(None, 0, a) for a in (0, 35, -60, 180)] + [('blink', .1, 0), ('look-loop', 2.0, 0), ('look-loop', 5.0, 0), ('habit', .4, 0), ('habit', 1.2, 0), ('habit', 1.2, 50), ('habit', 3.75, 0), ('tapped', .1, 0), ('tapped', .28, 0), ('tapped', 1.2, 0), ('tapped', 1.2, -50)]; out = SET['sheet']; files = []
        for i, (n, t, a) in enumerate(shots):
            B.pose(rig, n, t); files.append(f'{out[:-4]}_{i}.png'); s.render(files[-1], 'body', low=0, high=2.0, spin=a)
        K.sheet(files[:4], out); K.sheet(files[4:9], out[:-4] + '_b.png'); K.sheet(files[9:], out[:-4] + '_c.png')
        for f in files:
            os.remove(f)
    B.export(rig, os.path.abspath(OUT))


main()
