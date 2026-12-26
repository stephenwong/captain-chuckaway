"""Builds Captain Chuckaway's moving model, game/crew/captain.glb: a detailed sculpt, a light copy, bones and moves.

It needs Blender's Python package. Run it from the project's folder with:
    uv run --no-project --python 3.11 --with bpy==5.0.1 --with numpy --with scipy --with pillow python tools/crew/make_captain_model.py
Add "draft" for a quick rough one. out=<file.glb> saves it elsewhere, and sheet=<file.png> also draws every pose.
His head, cap and coat are the shapes of his portrait in tools/make_captain.py, facing forwards.
"""
import gc
import math
import os
import sys

import numpy as np
from scipy import ndimage as ndi
from scipy.interpolate import PchipInterpolator, make_interp_spline

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import crew_bake as B
import crew_kit as K
from crew_kit import aim, at, gridq, hexc, mix, nrm, smax, smin, spline, sst, star, turn
from mathutils import Matrix, Vector

SET = dict(a.split('=', 1) for a in sys.argv[1:] if '=' in a)
DRAFT = 'draft' in sys.argv
OUT = SET.get('out', os.path.join(os.path.dirname(__file__), '../../game/crew/captain.glb'))
FLOOR = -5.3        # the height of his soles, where the middle of his head is 0
PAINTED = .6        # how strongly his portrait's lights are painted into his colours
TALL = 1.70         # metres, to the top of his cap

GOLD, GOLDL, GOLDD = hexc('#ffab16'), hexc('#ffc83e'), hexc('#ae5205')     # more orange than his portrait's, because the ship's sky is blue
RED, REDD, BLUE, BLACK, WHITE = hexc('#e0102c'), hexc('#8d0a26'), hexc('#1f3fd0'), hexc('#0a0d1c'), hexc('#fffaf0')
H0, H1 = hexc('#3a1606'), hexc('#a55016')
ANY = (1, 1, 1)     # light shapes take their colour from the sculpt

# His mood: a proud grin with one eyebrow up, facing forwards. Lists are for his right side, then his left.
NOD = at(0, 0, -.95) @ turn(16, 'Z') @ turn(-3, 'Y') @ turn(-5, 'X') @ at(0, 0, .95)       # turned to his left as in the portrait, chin up
UP, LOW, ROLL = (15, 22), -28, (-5, 4)      # edges of his eyelids, in degrees
FOLD = 50                                   # where the upper lid slides out from under the brow
GAZE = (5, 2)
BROW = ((.62, .70, .60), (.70, .90, .78))
MOUTH, TEETH = dict(w=.38, c=.08, skew=.05, hu=.03, hl=.12, x=.03), .100
EYE, ER = (.37, -.70, .30), .29
CAP = NOD @ at(0, .05, .95) @ turn(-10, 'X')

s = K.Scene(draft=DRAFT, size=512, samples=24, h=.03 if DRAFT else .0125)
s.MT['glow'].node_tree.nodes['Principled BSDF'].inputs['Emission Strength'].default_value = .9     # so the glints need no picture of their own
for name, look in dict(gold=dict(rough=.22, metal=.72), cloth=dict(rough=.58), skin=dict(rough=.41), lid=dict(rough=.6), hair=dict(rough=.40), mane=dict(rough=.45), boot=dict(rough=.24), visor=dict(rough=.42), mouth=dict(rough=.95)).items():
    s.mat(name, **look)     # the phone shows less gloss and warmth than Blender does
parts = []
SIDES = ((-1, 'R'), (1, 'L'))               # his right hand is on the -X side


def since(n):
    return s.objects[n:]


def part(name, bone, low, hi, **how):
    if isinstance(low, list):
        pieces = low; low = B.merge(pieces)
        for o in pieces:
            o.hide_render = True
    parts.append(B.Part(name, low, hi, bone, **how))


# ------------------------------------------------------------------ head
def head_field(h, light):
    """his head. The light one has a shallow mouth, with his teeth just inside it"""
    g = K.Grid((-1.35, -1.6, -1.45), (1.35, 1.2, 1.5), h)
    d = g.ell((0, .1, .36), (.96, 1.0, 1.08))
    d = smin(d, g.ell((0, -.12, -.52), (.90, .86, .56)), .38)
    d = smin(d, g.ell((.56, -.42, -.62), (.36, .36, .30), True), .2)                # jowls
    d = smin(d, g.ell((0, -.90, -.84), (.40, .32, .27)), .2)                        # chin
    d = smin(d, g.ell((.55, -.70, -.046), (.34, .32, .277), True), .2)              # cheeks
    d = smin(d, g.cap((.10, -.86, .60), (.58, -.70, .60), .13, .07, True), .22)     # brow ridge
    d = smax(d, -g.ell((.37, -1.02, .30), (.24, .24, .22), True), .16)              # sockets
    d = smin(d, g.cap((0, -.86, .52), (0, -1.12, .10), .10, .17), .14)              # nose
    d = smin(d, g.ell((.70, -.60, .14), (.13, .13, .15), True), .14)
    d = smin(d, smin(g.ell((0, -1.20, .02), (.275, .27, .25)), g.ell((.22, -1.05, -.04), (.135, .17, .125), True), .09), .07)
    if not light:
        d = smax(d, -g.ell((.115, -1.17, -.225), (.07, .09, .07), True), .05)       # nostrils
    d = smax(d, -g.cap((0, -1.25, -.82), (0, -1.23, -.95), .05), .12)               # chin dimple
    d = smax(d, -g.cap((.33, -1.02, -.02), (.60, -.93, -.42), .02, .035, True), .10)    # smile lines
    d = smax(d, -g.cap((.30, -1.10, -.70), (-.30, -1.10, -.70), .035), .14)         # under the lip
    ear = smax(g.ell((1.0, .12, .10), (.15, .24, .33), True), -g.ell((1.10, .0, .12), (.09, .15, .22), True), .07)
    ear = smin(ear, g.cap((1.03, -.02, .18), (1.03, .12, -.04), .045, None, True), .05)
    d = smin(d, ear, .07); d = smin(d, g.cap((0, .1, -.7), (0, .15, -1.45), .62), .15)
    # The upper lids are parts of their own. The head keeps the fold that they slide under, and the lower lids.
    lids = np.full(d.shape, 9, K.F)
    for i, (sx, _) in enumerate(SIDES):
        x, y, z = g.X - sx * EYE[0], g.Y - EYE[1], g.Z - EYE[2]; rr = np.sqrt(x * x + y * y + z * z); o = math.radians(ROLL[i]); zz = -x * math.sin(o) + z * math.cos(o)
        a, b = math.radians(FOLD), math.radians(LOW); top = y * math.sin(a) + zz * math.cos(a); low = -(y * math.sin(b) + zz * math.cos(b))
        lid = np.minimum(smax(rr - (ER + .080), -top, .03), smax(rr - (ER + .036), -low, .03))
        d = smin(d, (np.sqrt(x * x + (y + .20) ** 2 + ((z + .30) / .6) ** 2) - .17) * .7, .08)
        d = smax(d, -np.maximum(rr - (ER + .03), y), .03); d = smin(d, smax(lid, y - .05, .05), .035); d = smax(d, -(rr - (ER - .004)), .012); lids = np.minimum(lids, lid)
    m = MOUTH; X = (g.X - m['x']) / m['w']; q = np.clip(1 - X * X, 0, 1); c = -.585 + m['c'] * X * X + m['skew'] * X; zu, zl = c + m['hu'] * np.sqrt(q), c - m['hl'] * np.sqrt(q)
    d2 = np.maximum(np.maximum(g.Z - zu, zl - g.Z) * .92, (np.abs(X) - 1) * m['w']); front = np.maximum(0, g.Y + .55); skin = d.copy()
    lip = np.sqrt(np.maximum(d2, -.02) ** 2 + skin ** 2) - (.052 * np.sqrt(np.clip(1.08 - X * X, 0, 1)) * (1 + .45 * (g.Z < c)) + .004) + front; lip = np.where(np.abs(X) < 1.06, lip, 9)
    d = smin(d, lip, .045); d = smax(d, -(np.maximum(d2, -(skin + (.06 if light else .045 + .05 * sst(.010, -.010, g.Z - (zu - TEETH))))) + front), .02)
    d = smax(d, -(np.sqrt((np.abs(X) - 1.04) ** 2 * m['w'] ** 2 + (g.Z - c) ** 2 + skin ** 2) - .018 + front), .08)
    if light:       # his collar hides the rest of his neck
        d = np.maximum(d, -1.25 - g.Z)
    return g, d, skin, lids, lip, d2, zu


GRIN = np.array(((-.50, -1.45, -.88), (.56, -.50, -.40)))        # round his mouth. His lips get torn edges if it is not finer


def finer(V, Q, g, d, box, k=3):
    """the same skin with each face in the box cut into k x k, and the new points moved onto the surface d. It stays
    one skin: a finer piece laid over the other one left a dark line round its edge"""
    deep = np.minimum(V - box[0], box[1] - V).min(1); cut = (deep[Q] > 0).all(1); a, b = np.meshgrid(np.linspace(0, 1, k + 1), np.linspace(0, 1, k + 1), indexing='ij'); a, b = a.ravel(), b.ravel()
    new = np.einsum('kc,ncx->nkx', np.stack([(1 - a) * (1 - b), a * (1 - b), a * b, (1 - a) * b], -1), V[Q[cut]].astype(float)); n = len(V); q = gridq(k + 1, k + 1, False)[:, [0, 3, 2, 1]]
    F = np.concatenate([Q[~cut], (n + np.arange(len(new))[:, None, None] * (k + 1) ** 2 + q).reshape(-1, 4)]); _, first, same = np.unique(np.round(np.concatenate([V, new.reshape(-1, 3)]), 5), axis=0, return_index=True, return_inverse=True)
    V = np.concatenate([V, new.reshape(-1, 3)])[first]; F = same.ravel()[F]; e = np.eye(3) * g.h; N = np.stack([g.at(d, V + a) - g.at(d, V - a) for a in e], -1) / (2 * g.h)
    deep = np.minimum(V - box[0], box[1] - V).min(1); return V - N * (g.at(d, V) / np.maximum((N * N).sum(1), .1) * sst(.02, .06, deep))[:, None], F


def teeth(g, skin):
    """the upper teeth of his grin: one curved strip, so that their lower edge is clean"""
    m = MOUTH; X, w = np.meshgrid(np.linspace(-.95, .95, 15), [0, .5, .9, 1], indexing='ij'); q = np.sqrt(1 - X * X); c = -.585 + m['c'] * X * X + m['skew'] * X; top = c + m['hu'] * q + .03
    x = m['x'] + m['w'] * X; z = top - w * (.03 + TEETH * (1 - X ** 4)); P, _ = g.front(skin, x.ravel(), z.ravel()); P = P.reshape(15, 4, 3) + np.stack([0 * w, .028 + .03 * (w == 1) + .05 * X ** 8, 0 * w], -1)

    def enamel(w, u):
        gap = np.abs((u * 6.6 + .2) % 1 - .5); shade = .34 * sst(.41, .49, gap) + .5 * sst(.42, .22, w); return mix(np.broadcast_to(hexc('#fff8ec'), (*w.shape, 3)), hexc('#c08070'), shade), .010 * np.sqrt(1 - (2 * gap) ** 4), dict(tooth=w > -1)
    low, hi = B.strip(s, P.transpose(1, 0, 2), [0, .5, .9, 1], enamel)
    for o in (low, hi):
        o.matrix_world = NOD
    part('teeth', 'grin', low, [hi], size=2.4, reach=.02, laid=True)


HIDE = .55          # how far back in his head his frightened mouth waits


def gasp(g, skin):
    """the clenched mouth of his fright: wavy lips round two straight rows of teeth. It waits inside his head, and slides
    out over his grin when he is tapped"""
    wave = lambda x: .030 * np.sin(x * 9.5) + .02 * x * x; M = NOD @ at(0, HIDE, 0)

    def lips(k, rings):
        a = np.linspace(0, 2 * np.pi, k, endpoint=False); u, v = (np.sign(f(a)) * np.abs(f(a)) ** e for f, e in ((np.cos, .8), (np.sin, .75))); out = nrm(np.stack([np.cos(a) * .7, np.sin(a)], -1))
        P = np.array([np.stack([.02 + .45 * u + out[:, 0] * lip * .12, -.63 + wave(u) + .118 * v + out[:, 1] * lip * .12, np.full(k, lift)], -1) for lip, lift in rings])
        q, _ = g.front(skin, P[..., 0].ravel(), P[..., 1].ravel()); q = q.reshape(P.shape); q[..., 1] -= P[..., 2]; return q.reshape(-1, 3), gridq(len(rings), k, True)
    n = len(s.objects); V, q = lips(300, [(b, .022 * sst(-.1, 0, b) + .075 * math.sin(math.pi * np.clip(b, 0, 1) ** .8) - .10 * max(0, b - .62) / .38) for b in np.linspace(-.1, 1, 44)])
    ring = np.linspace(-.1, 1, 44).repeat(300)[:, None]; s.obj(V, q, mix(np.broadcast_to(hexc('#cc5644'), V.shape), hexc('#f08c58'), sst(.40, .80, ring[:, 0])), 'skin', M); hi = since(n)
    V, q = lips(32, [(-.1, 0), (0, .022), (.25, .085), (.6, .085), (1, -.078)]); part('gasp', 'gasp', s.obj(V, q, ANY, 'skin', M), hi, size=2.4, reach=.03, contact=False)
    # His teeth are one strip behind his lips, so the dark line between the two rows is straight. Its edges are under his lips.
    X, w = np.meshgrid(np.linspace(-.97, .97, 10), [0, 1, 2, 3, 4], indexing='ij'); tall = .155 * (1 - np.abs(X) ** 2.6) ** (1 / 2.6); mid = wave(X / .9); line = .008
    z = np.choose(w, [mid + tall, line + .03, line + 0 * X, line - .03, mid - tall]); P, _ = g.front(skin, (.02 + .50 * X).ravel(), (-.63 + z).ravel()); P = P.reshape(10, 5, 3); P[..., 1] -= np.choose(w, [.012, .040, .034, .034, .006])

    def enamel(w, u):
        low = w > 2; gap = np.abs((u * 7 + .5 * low) % 1 - .5); near = np.abs(w - 2); shade = np.maximum(.42 * sst(.44, .49, gap), .5 * sst(1.35, 1.9, near)); shade = np.maximum(shade, .5 * sst(.36, .46, np.abs(u - .5)))
        col = mix(np.broadcast_to(hexc('#fff8ec'), (*w.shape, 3)), hexc('#c08070'), shade); return mix(col, hexc('#5a1a1a'), sst(.42, .30, near)), .008 * np.sqrt(1 - (2 * gap) ** 4) * sst(.2, .6, near), dict(tooth=w > -1)
    low, hi = B.strip(s, P.transpose(1, 0, 2), [0, 1, 2, 3, 4], enamel)
    for o in (low, hi):
        o.matrix_world = M
    part('clench', 'gasp', low, [hi], size=2.4, reach=.02, contact=False, laid=True)


def head():
    g, d, skin, lids, lip, d2, zu = head_field(s.h, False); teeth(g, skin); gasp(g, skin); n = len(s.objects); V, Q = finer(*K.nets(d, g), g, d, GRIN); r = lambda v: g.at(v, V)
    sig = 3.2 * .014 / s.h; cav = r(ndi.gaussian_filter(d, sig) - d) / .014; x, y, z = V.T; ax = np.abs(x)
    ga = lambda c, w: np.exp(-((ax - c[0]) ** 2 + (y - c[1]) ** 2 + (z - c[2]) ** 2) / w ** 2)
    C = np.broadcast_to(hexc('#fb9c5e'), V.shape); C = mix(C, hexc('#ffbc84'), .55 * sst(.2, .9, z) * (y < 0)); C = mix(C, hexc('#ec5f46'), .62 * ga((.57, -.95, -.03), .27))
    C = mix(C, hexc('#e8432f'), .80 * ga((0, -1.38, .0), .31)); C = mix(C, hexc('#e2694b'), .6 * ga((1.08, .05, .1), .3)); C = mix(C, hexc('#e58f63'), .25 * sst(-.35, -.75, z) * sst(-.2, -.6, y))
    C = mix(C, hexc('#e98a62'), .55 * sst(.02, -.004, r(lids)) * (z < .4)); C = mix(C, hexc('#c5402f') * .8, np.clip(-cav * 1.1, 0, .62)); C = mix(C, hexc('#ffd3a6'), np.clip(cav * .35 - .12, 0, .3))
    C = mix(C, hexc('#8a4322'), .72 * sst(.46, .98, z) * sst(.35, -.2, y))       # the shade under his cap
    C = mix(C, hexc('#c23c3a'), .8 * sst(.018, -.006, r(lip))); hollow = sst(-.010, -.026, r(skin)) * sst(.022, .006, r(d2)) * (y < -.5); C = mix(C, hexc('#3d0a0c'), hollow)
    C = mix(C, hexc('#5a1410'), .75 * np.exp(-((ax - .115) ** 2 + (y + 1.17) ** 2 + (z + .225) ** 2) / .075 ** 2)); o = s.obj(V, Q, C, 'skin', NOD); Q = np.empty(len(o.data.loops), np.int32); o.data.loops.foreach_get('vertex_index', Q); Q = Q.reshape(-1, 4)      # Blender drops empty faces, so ask which are left
    o.data.materials.append(s.MT['mouth']); o.data.polygons.foreach_set('material_index', (hollow[Q].mean(1) > .5).astype(np.int32))
    hi = since(n); del d, skin, lids, lip, d2, zu, r, g; gc.collect()
    g, d = head_field(.03, True)[:2]; V, Q = K.nets(d, g); Q = Q[~((V[:, 1] > .55) & (V[:, 2] > .10) | (V[:, 2] > 1.30))[Q].any(1)]; seen = np.unique(Q); low = s.obj(V[seen], np.searchsorted(seen, Q), ANY, 'skin', NOD)     # his hair hides the rest
    part('head', mouth_bones, B.lighten(low, 1200 if DRAFT else 5200), hi, size=2, reach=.03)
    for i, (sx, side) in enumerate(SIDES):
        c = (sx * EYE[0], EYE[1], EYE[2]); n = len(s.objects); s.eye(c, ER, GAZE, mw=NOD); hi = since(n)
        part('eye' + side, 'eye' + side, s.lathe([(0, -ER * .3)] + [(ER * math.sin(a) * 1.01, -ER * math.cos(a) * 1.01) for a in np.radians(np.linspace(105, 180, 6))], 'eye', ANY, NOD @ aim(c, (0, -1, 0)), 16), hi, size=1.7, reach=.03)
        n = len(s.objects); lid(sx, i, 130, 110, 1); hi = since(n); n = len(s.objects); lid(sx, i, 5, 13, 0); part('lid' + side, 'lid' + side, since(n), hi, size=1.8, reach=.02, contact=False, lit=False)
        n = len(s.objects); lash(sx, i, 1); hi = since(n); n = len(s.objects); lash(sx, i, 0); part('lash' + side, 'lid' + side, since(n), hi, size=1.8, reach=.02, contact=False)


def mouth_bones(V):
    """his grin sinks into his face when his frightened mouth comes out over it, and his chin drops"""
    x, y, z = np.moveaxis(V @ np.array(NOD.inverted())[:3, :3].T + np.array(NOD.inverted())[:3, 3], -1, 0); front = sst(-.45, -.80, y)
    grin = sst(1.35, .95, np.sqrt(((x - MOUTH['x']) / .44) ** 2 + ((z + .62) / .21) ** 2)) * front; jaw = sst(-.60, -.80, z) * sst(-1.22, -.92, z) * sst(.75, .35, np.abs(x)) * front * (1 - grin)
    return {'grin': grin, 'jaw': jaw, 'head': 1 - grin - jaw}


def lid(sx, i, n, m, fine):
    """upper eyelid: a slice of a ball, from its edge up and back under the brow"""
    M = NOD @ at(sx * EYE[0], EYE[1], EYE[2]) @ turn(-ROLL[i], 'Y'); u = np.linspace(math.radians(3), math.radians(177), m); r0 = ER + .046
    vv, uu = np.meshgrid(np.radians(np.linspace(UP[i], UP[i] + 105, n)), u, indexing='ij'); P = lambda r: np.stack([r * np.cos(uu), -r * np.sin(uu) * np.cos(vv), r * np.sin(uu) * np.sin(vv)], -1).reshape(-1, 3)
    q = gridq(n, m, False); k = n * m; e = np.arange(m - 1); rim = np.stack([e, e + 1, e + 1 + k, e + k], -1); a = np.tile(np.degrees(vv.ravel()) - UP[i], 2); side = np.abs(np.cos(np.tile(uu.ravel(), 2)))
    C = mix(np.broadcast_to(hexc('#f59a63'), (2 * k, 3)), hexc('#d8604a'), .75 * np.exp(-(a / 15) ** 2)); C = mix(C, hexc('#b5532f'), .6 * sst(.62, .95, side)); C = mix(C, hexc('#8f3f22'), .85 * sst(30, 78, a))     # as warm as the skin round it, and in shade under his brow
    fold = .009 * np.exp(-((a[:k] - 36 - 9 * side[:k] ** 2) / 2.2) ** 2) * sst(.92, .45, side[:k]) if fine else np.zeros(k); C = mix(C, hexc('#8a3a22'), np.tile(fold / .009, 2) * .45)       # a soft crease, or it looks like a ball
    s.obj(np.r_[P(r0 - fold.reshape(n, m)), P(r0 - .034)], np.r_[q, q[:, ::-1] + k, rim[:, ::-1]], C, 'lid', M)


def lash(sx, i, fine):
    """the thick dark line along the edge of an upper eyelid"""
    M = NOD @ at(sx * EYE[0], EYE[1], EYE[2]) @ turn(-ROLL[i], 'Y'); r = ER + .046; t = np.radians(np.linspace(14, 166, 90 if fine else 16)); a = math.radians(UP[i] - 1); w = .031 * np.sin(np.linspace(0, np.pi, len(t))) ** .5 + .004
    s.sweep(np.stack([r * np.cos(t), -r * np.sin(t) * math.cos(a), r * np.sin(t) * math.sin(a)], -1), w, w * .8, 'hair', hexc('#2a0d08'), seg=20 if fine else 6, mw=M)


def skull(g):
    d = smin(g.ell((0, .1, .36), (.96, 1.0, 1.08)), g.ell((0, -.12, -.52), (.90, .86, .56)), .38)
    return smin(d, g.cap((0, .1, -.7), (0, .15, -1.45), .62), .15)


# Where the locks at the side and back of his head start, in degrees from the front, and how long each one is
LOCKS = np.array([48, 60, 71, 81, 92, 104, 115, 127, 140, 153, 167, 181])
LONG = np.array([.02, .05, .0, .02, -.01, .02, .05, .0, .06, .01, .05])


def locks(x, y, z):
    """for each place: the way it faces, in degrees from the front, how high its lock is raised, and its finer strands"""
    p = np.degrees(np.arctan2(np.abs(x), .1 - y)); u = p - 15 * sst(58, 84, p) * sst(179, 145, p) * (.95 - z)       # they sweep back as they go down
    i = np.clip(np.searchsorted(LOCKS, u) - 1, 0, len(LOCKS) - 2); f = np.clip((u - LOCKS[i]) / np.diff(LOCKS)[i], 0, 1)
    return p, np.sin(np.pi * f) ** .7, np.abs(np.sin(np.pi * (f * 4 + .15 * np.sin(z * 6 + i)))), i, f


def mane_field(h, fine):
    """the hair at the side and back of his head: one thick skin cut into locks that end in points"""
    g = K.Grid((-1.45, -.95, -.75), (1.45, 1.55, 1.45), h); p, lock, thin, i, f = locks(g.X, g.Y, g.Z); d = skull(g); C = np.array(CAP.inverted() @ NOD); x, y, z = (C[k, 0] * g.X + C[k, 1] * g.Y + C[k, 2] * g.Z + C[k, 3] for k in range(3))
    ends = np.interp(p, (50, 58, 66, 74, 84, 95, 104, 112, 124, 150, 180), (.30, .10, .02, .12, .36, .42, .36, .0, -.20, -.27, -.29)) - LONG[i] + .15 * np.abs(2 * f - 1) ** 1.5; up = g.Z - ends
    thick = (.075 + .045 * sst(100, 150, p)) * sst(-.03, .24, up) + .02; thick = thick * sst(53, 62, p) + (.035 * lock + (.010 * thin if fine else .005)) * sst(-.02, .10, up); thick = thick * sst(.30, .02, z)       # thinner under his cap, where the top begins
    d = smax(d - thick, -up, .035); d = np.maximum(d, (54 - p) * .017); inside = np.sqrt(x * x + (y / 1.04) ** 2) - .905 - np.maximum(0, -.05 - z)
    return g, np.maximum(smax(d, inside, .05), z - .34).astype(K.F)


def hair():
    g, d = mane_field(s.h, True); V, Q = K.nets(d, g); _, lock, thin, _, _ = locks(*V.T); bump = np.clip(.25 + .75 * lock, 0, 1) * (.72 + .28 * thin)
    hi = [s.obj(V, Q, mix(np.broadcast_to(H0 * .8, V.shape), H1 * .68, bump), 'mane', NOD)]; g, d = mane_field(.04, False); V, Q = K.nets(d, g); Q = Q[g.at(skull(g), V)[Q].max(1) > -.07]; seen = np.unique(Q)
    part('hair', 'head', B.lighten(s.obj(V[seen], np.searchsorted(seen, Q), ANY, 'mane', NOD), 860), hi, size=.9, reach=.06); n0 = len(s.objects)
    # the top, swept back from his forehead and flat enough to fit in his cap. It only shows when the cap flies off
    a = np.radians(np.linspace(47, 128, 9))
    for j, u in enumerate(np.linspace(-.64, .64, 6)):
        q = math.sqrt(1 - u * u); s.bundle(np.stack([.97 * u + .05 * np.sin(a * 2) * (1 - abs(u)), .1 - 1.0 * q * np.cos(a), .36 + 1.09 * q * np.sin(a)], -1), [.16, .23, .24, .20, .10], c0=H0 * .8, c1=H1 * .68, n=5, seed=100 + j, nn=70, seg=20, lob=7, face=(u, 0, 1), depth=.34, ragged=.05, mw=NOD)
    hi = since(n0); part('hairtop', 'head', B.wrap(hi, .035, 300), hi, size=.7, reach=.09, contact=False)       # apart, or it keeps the dark shade of his cap
    for i, (sx, side) in enumerate(SIDES):
        P = [(.0, -1.26, -.285), (.21, -1.255, -.28), (.49, -1.17, -.36), (.82, -.98, -.34), (1.11, -.83, -.17), (1.27, -.72, .11), (1.21, -.69, .29), (1.07, -.70, .27), (1.07, -.71, .17)]
        n = len(s.objects); s.bundle([(sx * a, b, c) for a, b, c in P], [.05, .17, .20, .18, .125, .085, .062, .05, .028], n=8, seed=3 + sx, ragged=.12, mw=NOD); hi = since(n)
        part('tache' + side, 'tache' + side, B.wrap(hi, .02, 620, 1), hi, size=2.3, reach=.05)
        zi, zm, zo = BROW[i]; P = [(sx * a, -1.03 + .42 * max(0, a - .12) ** 1.6, b - .03) for a, b in ((.10, zi), (.24, zi * .45 + zm * .55), (.44, zm), (.66, zo * .6 + zm * .4), (.80, zo - .05))]
        n = len(s.objects); s.bundle(P, [.10, .135, .125, .085, .015], n=6, seed=20 + sx, nn=90, seg=28, lob=7, depth=.6, ragged=.35, c0=H0 * .75, c1=H1 * .72, mw=NOD); hi = since(n)
        part('brow' + side, 'brow' + side, B.wrap(hi, .025, 260, 1), hi, size=2.2, reach=.05)


# ------------------------------------------------------------------ cap
def crown(rows, nf):
    """the blue top of his cap, with its seams, stitches and folds"""
    prof = np.array([(.955, .30), (.975, .33), (1.06, .38), (1.20, .49), (1.325, .62), (1.375, .72), (1.36, .79), (1.26, .85), (1.0, .875), (.6, .86), (.25, .85), (.0, .85)])
    u = np.linspace(0, 1, rows); sp = make_interp_spline(np.linspace(0, 1, len(prof)), prof, k=2)(u); sp[:, 1] = .30 + (sp[:, 1] - .30) * .80; ph = np.linspace(0, 2 * np.pi, nf, endpoint=False); fr = np.cos(ph)
    seam = np.minimum.reduce([np.abs((ph - a + np.pi) % (2 * np.pi) - np.pi) for a in np.arange(8) * np.pi / 4 + np.pi / 8]); tilt = np.minimum(sp[:, :1] / 1.2, 1) * fr; lift = sst(.3, .66, sp[:, 1])[:, None] * (.115 * tilt + .05 * tilt ** 2 - .03)
    fold = np.exp(-((u - .25) / .17) ** 2)[:, None] * (.016 * np.sin(ph * 11 + 2 * np.sin(ph * 3)) + .012 * np.sin(ph * 17 + 1.3)); gs = np.exp(-(seam / .017) ** 2) * sst(.01, .06, u)[:, None] * (sp[:, 0] > .12)[:, None]
    stitch = np.exp(-((seam - .045) / .008) ** 2) * (np.sin(u * 230) > 0)[:, None] * (sp[:, 0] > .3)[:, None] * sst(.02, .05, u)[:, None]
    if rows < 40:
        fold = gs = stitch = np.zeros((rows, nf))
    r = sp[:, :1] * (1 + fold - .018 * gs); V = np.stack([r * np.sin(ph), -r * 1.04 * np.cos(ph), sp[:, 1:] + lift - .012 * gs * (sp[:, 1:] > .70)], -1)
    c = mix(np.broadcast_to(BLUE, V.shape), hexc('#0a1566'), np.clip(.8 * gs, 0, 1)); c = mix(c, hexc('#6c8cff'), .75 * np.clip(stitch, 0, 1)); c = mix(c, hexc('#10238c'), np.clip(-fold * 18, 0, .5))
    s.obj(V.reshape(-1, 3), gridq(rows, nf, True), c.reshape(-1, 3), 'velvet', CAP)
    band = np.array([(.935, -.03), (.955, .0), (.96, .15), (.962, .30), (.95, .33)] if rows > 40 else [(.935, -.03), (.957, .0), (.96, .33)]); k = len(band)
    V = np.stack([band[:, :1] * np.sin(ph), -band[:, :1] * 1.04 * np.cos(ph), np.broadcast_to(band[:, 1:], (k, nf))], -1); s.obj(V.reshape(-1, 3), gridq(k, nf, True), hexc('#0d1330'), 'velvet', CAP)
    s.lathe([(0, .57), (.60, .54), (.90, .30), (.93, -.03), (.94, -.03), (.93, .32), (0, .60)], 'cloth', hexc('#3a0a18'), CAP, 60 if rows > 40 else 20)      # the lining, seen when it flies off


VM = math.radians(68)


def visor(p, t):
    L = .50 * np.clip(np.cos(p * np.pi / 2 / VM), 0, 1) ** .62; r = .95 + L * t * .92
    return np.stack([r * np.sin(p), -r * 1.04 * np.cos(p), .03 - .05 * t - L * t * .36 - .22 * (L * t) ** 2 - .05 * np.sin(p) ** 2 * t], -1)


def ropes(fine):
    """gold cords round the cap"""
    n = lambda a, b: a if fine else b; ring = lambda r, z, k: np.stack([r * np.sin(np.linspace(0, 2 * np.pi, k)), -r * 1.04 * np.cos(np.linspace(0, 2 * np.pi, k)), z * np.ones(k)], -1)
    k = n(300, 47); a = np.linspace(0, 2 * np.pi, k); P = ring(1.368, .636, k); P[:, 2] += sst(.3, .66, .636) * (.115 * np.cos(a) + .05 * np.cos(a) ** 2 - .03); s.sweep(P, .026, .026, 'gold', GOLD, seg=n(14, 4), face=(0, 0, 1), mw=CAP)
    s.sweep(ring(.968, .31, n(700, 33)), .034, .034, 'gold', GOLDD, GOLDL, seg=n(16, 4), lobes=n(3, 0), amp=.35, twist=110, pw=1.3, face=(0, 0, 1), mw=CAP)
    if fine:
        s.sweep(ring(.968, .03, 700), .022, .022, 'gold', GOLDD, GOLDL, seg=16, lobes=3, amp=.35, twist=150, face=(0, 0, 1), mw=CAP)
    c = np.linspace(-1.12, 1.12, n(260, 19)); s.sweep(np.stack([np.sin(c), -1.04 * np.cos(c), .12 - .045 * np.cos(c * 1.3)], -1), .056, .05, 'gold', GOLDD, GOLDL, seg=n(20, 6), lobes=n(4, 0), amp=.36, twist=52, pw=1.3, face=(0, 0, 1), mw=CAP)


def button(p, n, r, mw=K.I4, fine=True):
    L = mw @ aim(p, n) @ Matrix.Diagonal((r, r, r * 2.2, 1))
    if fine:
        s.lathe([(1.0, -.04), (1.0, .01), (.94, .045), (.82, .045), (.74, .02), (.62, .04), (.4, .05), (0, .05)], 'gold', np.array([GOLD, GOLD, GOLDL, GOLD, GOLDD, mix(GOLD, GOLDD, .5), mix(GOLD, GOLDD, .5), GOLD]), L, 36); s.poly(star(.60), .0, .11, 'gold', GOLDL, L, .02)
    else:
        s.lathe([(1.0, -.04), (.97, .05), (0, .075)], 'gold', GOLD, L, 12)


def cap():
    n = len(s.objects); ropes(True); hi = since(n); n = len(s.objects); ropes(False); part('capcords', 'cap', since(n), hi, size=1.1, reach=.03)      # apart, or its gold smears on the blue
    n = len(s.objects); crown(150, 480)
    for sx, _ in SIDES:
        button((sx * .93, -.44, .13), (sx, -.5, 0), .085, CAP)
    hi = since(n); n = len(s.objects); crown(10, 46)
    for sx, _ in SIDES:
        button((sx * .93, -.44, .13), (sx, -.5, 0), .085, CAP, False)
    part('cap', 'cap', since(n), hi, size=1.1, reach=.055)
    n = len(s.objects); a, b = np.meshgrid(np.linspace(0, 1, 40), np.linspace(-VM, VM, 121), indexing='ij'); T = visor(b, a).reshape(-1, 3); q = gridq(40, 121, False)
    s.obj(np.r_[T, T - [0, 0, .035]], np.r_[q[:, ::-1], q + len(T)], BLACK, 'visor', CAP); s.sweep(visor(b[0], np.ones(121)) - [0, 0, .015], .032, .034, 'gold', GOLD, seg=16, face=(0, 0, 1), mw=CAP)
    a = np.linspace(0, np.pi, 24); lp = np.c_[np.sin(a), -np.cos(a)]
    for sx, _ in SIDES:     # laurel leaves on the visor
        for j in range(6):
            for row, off in ((.36, .62), (.72, -.62)):
                f = lambda dp, dr: visor(np.array([sx * (.13 + j * .155) + dp]), np.array([row + dr]))[0]; p = f(0, 0); t1, t2 = nrm(f(sx * .03, 0) - p), nrm(f(0, .05) - p); nn = np.cross(t1, t2); nn *= np.sign(nn[2])
                y = Vector(t1 * math.cos(off) - t2 * math.sin(off)).normalized(); z = Vector(nn).normalized(); x = y.cross(z).normalized(); k = 1 - .07 * j
                s.lathe(lp, 'gold', GOLDL, CAP @ at(*(p + nn * .008)) @ Matrix((x, z.cross(x), z)).transposed().to_4x4() @ Matrix.Diagonal((.066 * k, .124 * k, .055, 1)), 20)
    hi = since(n); n = len(s.objects); m = 19; a, b = np.meshgrid(np.linspace(0, 1, 5), np.linspace(-VM, VM, m), indexing='ij'); T = visor(b, a).reshape(-1, 3); q = gridq(5, m, False)
    s.obj(np.r_[T + [0, 0, .005], T - [0, 0, .035]], np.r_[q[:, ::-1], q + len(T)], ANY, 'gloss', CAP); s.sweep(visor(b[0], np.ones(m)) - [0, 0, .015], .034, .036, 'gold', GOLD, seg=6, face=(0, 0, 1), mw=CAP)
    part('visor', 'cap', since(n), hi, size=1.9, reach=.09, lit=False)
    n = len(s.objects); M = CAP @ aim((0, -1.33, .44), (0, -1, -.16)) @ Matrix.Diagonal((1.45, 1.45, 1.3, 1))     # a winged dustbin on a gold sunburst
    for sx, _ in SIDES:
        for j in range(5):
            an = math.radians(8 + j * 17); L = .33 - .035 * j; v = Vector((sx * math.cos(an), math.sin(an) * .9, 0)); s.ball((v.x * (L * .62 + .07), v.y * L * .62, .012 + .007 * j), (L * .52, .045, .026), 'gold', GOLDL if j % 2 else GOLD, M, rot=Matrix.Rotation(math.atan2(v.y, v.x), 4, 'Z'), seg=20)
    s.lathe([(0, -.2), (.13, -.2), (.175, .0), (.182, .03), (.165, .055), (.150, .045), (.148, .03), (0, .03)], 'gold', GOLD, M, 48); s.lathe([(.148, .034), (0, .04)], 'enamel', hexc('#b80c2a'), M, 48)
    N = M @ at(0, -.02, .07) @ turn(-90, 'X'); s.lathe([(0, -.10), (.062, -.10), (.070, -.09), (.088, .055), (.088, .06), (0, .06)], 'silver', hexc('#dfe8f5'), N, 48, flute=(12, .045))
    s.lathe([(0, .055), (.10, .055), (.104, .075), (.088, .09), (.04, .105), (0, .108)], 'silver', hexc('#f2f6ff'), N, 40); s.ball((0, 0, .115), (.03, .012, .018), 'silver', WHITE, N, seg=16)
    hi = since(n); part('badge', 'cap', B.wrap(hi, .018, 720, 1), hi, size=1.7, reach=.04)


# ------------------------------------------------------------------ coat
BELT = -2.84


FOLDS = .055


def folds(x, y, z):
    """the pleats of his coat's skirt, from -1 in a groove to 1 on top: broad on top and narrow between"""
    w = np.arctan2(x, y); return 1 - 2 * np.abs(np.sin(w * 5 + .30 * np.sin(w * 2) + .2 * np.sin(z * 4 + w * 3) * np.sin(w))) ** 4


def coat_field(h, fine):
    b = K.Grid((-1.75, -1.35, -3.75), (1.75, 1.6, -.95), h)
    f = b.ell((0, .02, -2.15), (1.36, .98, .98)); f = smin(f, b.cap((.55, .12, -1.42), (1.22, .10, -1.56), .36, .33, True), .3); f = smin(f, b.ell((.55, -.45, -1.95), (.60, .42, .50), True), .25)
    f = smin(f, b.ell((0, .0, -2.68), (1.15, .97, .62)), .3); t = sst(-2.75, -3.6, b.Z)
    q = np.sqrt((b.X / (1.15 + .33 * t)) ** 2 + ((b.Y - .04) / (.95 + .30 * t)) ** 2); q = (q - 1) * .95 + t * FOLDS * folds(b.X, b.Y, b.Z)      # the skirt of the coat
    k = np.maximum(np.maximum(q, b.Z - BELT), -3.62 - b.Z); k = smax(k, -np.maximum(q + .10, b.Z + 3.05), .03); k = smax(k, -np.maximum(np.maximum(b.AX - .04 - .62 * np.maximum(-3.0 - b.Z, 0) - .16 * sst(-3.44, -3.64, b.Z), b.Z + 2.98), b.Y), .04); f = smin(f, k, .06)
    pw = .50 + .20 * sst(-2.5, -1.35, b.Z); f = np.where(b.Z > BELT, smin(f, np.maximum(smax(f - .035 * (1 - sst(-1.52, -1.40, b.Z) * sst(.30, .55, b.AX)), (b.AX - pw) * .9, .03), b.Y), .015), f)
    if fine:
        f = f + .010 * np.sin(b.Z * 9 - b.AX * 11) * sst(.75, 1.15, b.AX) * sst(-2.7, -2.4, b.Z); f = f + .012 * np.sin(b.AX * 9 + b.Z * 3) * np.exp(-((b.Z - BELT + .12) / .16) ** 2)
        f = smax(f, -np.maximum(np.abs(b.X) - .006, -(f + .02)), .02)
        f = smax(f, -np.maximum(np.maximum(np.abs(b.AX - .34 - .42 * sst(-2.7, -1.5, b.Z)) - .008, -(f + .022)), .1 - b.Y), .02)     # the seams down his back
    return b, f.astype(K.F)


def ring(b, f, z, angles, lift):
    """points round the coat at height z. Angle 0 is straight ahead, and it goes towards his left"""
    z = np.broadcast_to(z, angles.shape); r = np.linspace(1.9, .3, 400); D = np.stack([np.sin(angles), -np.cos(angles)], -1); P = np.concatenate([D[:, None] * r[None, :, None], np.broadcast_to(z[:, None, None], (len(angles), 400, 1))], -1)
    v = b.at(f, P.reshape(-1, 3)).reshape(len(angles), 400); r = r[np.argmax(v < 0, 1)] + lift
    return np.c_[D * r[:, None], z]


def coat():
    b, f = coat_field(max(.016, s.h), True); fs = ndi.gaussian_filter(f, .02 / b.h); n = len(s.objects)
    V, Q = K.nets(f, b); cv = b.at(ndi.gaussian_filter(f, .042 / b.h) - f, V) / .016; C = mix(np.broadcast_to(RED, V.shape), REDD, np.clip(-cv * .9, 0, .75)); C = mix(C, hexc('#ff4a4a'), np.clip(cv * .4 - .1, 0, .35))
    x, y, z = V.T; C = mix(C, REDD * .8, sst(-2.95, -3.45, z) * .75 * sst(.5, -.9, folds(x, y, z))); s.obj(V, Q, C, 'cloth'); zz = np.linspace(-1.29, BELT, 142)
    hi = since(n); g, d = coat_field(.05, False); part('coat', body, B.lighten(s.obj(*K.nets(d, g), ANY, 'cloth'), 1650), hi, size=1, reach=.09); del g, d
    lines = [b.front(fs, sx * (.50 + .20 * sst(-2.5, -1.35, zz)), zz, .012)[0] for sx, _ in SIDES]; n = len(s.objects)
    lines[1][:, 1] += .06 * sst(-2.34, -2.46, zz) + .05 * sst(-1.34, -1.29, zz)       # his left one passes under the sash
    lines[1][:, 1] -= .025 * sst(-1.70, -1.60, zz)      # and stands clear of the edge it follows
    lines[0] = lines[0][lines[0][:, 2] < -1.74]       # and his right one starts there
    for p in lines:
        s.sweep(p, .024, .024, 'gold', GOLD, seg=12)
    hi = since(n); part('piping', body, [s.sweep(np.r_[p[::11], p[-1:]], .027, .027, 'gold', GOLD, seg=3) for p in lines], hi, size=1.2, reach=.03)
    # gold cord round the hem and up both sides of the split
    n = len(s.objects); z = np.linspace(-3.08, -3.52, 30); x = .07 + .62 * (-3.0 - z) + .16 * sst(-3.44, -3.64, z); p = [b.front(fs, sx * x, z, .005)[0] for sx in (1, -1)]; a0 = math.atan2(p[0][-1][0], -p[0][-1][1]) + .06
    hem = np.r_[p[0], ring(b, fs, -3.575, np.linspace(a0, 2 * np.pi - a0, 260), .015), p[1][::-1]]; hem = ndi.gaussian_filter1d(hem, 3, axis=0, mode='nearest'); s.sweep(spline(hem[::4], 700), .036, .036, 'gold', GOLDD, GOLDL, seg=14, lobes=3, amp=.3, twist=130, face=(0, 0, 1)); hi = since(n)
    part('hem', body, s.sweep(spline(hem[::4], 76), .042, .042, 'gold', GOLD, seg=4, face=(0, 0, 1)), hi, size=.8, reach=.05)
    # belt, with a big gold buckle
    waist = ndi.gaussian_filter(f, .05 / b.h); a = np.linspace(0, 2 * np.pi, 38, endpoint=False); edge = [(-.12, -.04), (-.12, .052), (-.095, .072), (.095, .072), (.12, .052), (.12, -.04)]

    def stripes(w, u):
        q = (np.abs(w) - .080) / .017; line = np.abs(q) < 1; return mix(np.broadcast_to(hexc('#0b0e1e'), (*w.shape, 3)), GOLD, line * 1.), .010 * np.sqrt(np.clip(1 - q * q, 0, 1)), dict(boot=~line, gold=line)
    low, hi = B.strip(s, [ring(b, waist, BELT, a, l) * [1, 1, 0] + [0, 0, BELT + z] for z, l in edge], [z for z, _ in edge], stripes, ring=True); part('belt', body, low, [hi], reach=.03, laid=True)
    n = len(s.objects); M = aim(ring(b, fs, BELT, np.zeros(1), .075)[0], (0, -1, 0)); box = lambda w, h, r=.05: [(x * (w - r) + r * math.cos(a), y * (h - r) + r * math.sin(a)) for x, y, q in ((1, 1, 0), (-1, 1, 1), (-1, -1, 2), (1, -1, 3)) for a in np.linspace(q, q + 1, 6) * math.pi / 2]
    s.poly(box(.23, .185), -.02, .045, 'gold', GOLD, M, .02); s.poly(box(.17, .125), .03, .05, 'enamel', hexc('#b80c2a'), M, .008); s.poly(star(.115), .04, .075, 'gold', GOLDL, M, .015); hi = since(n)
    n = len(s.objects); s.poly(box(.23, .185)[::2], -.02, .05, 'gold', GOLD, M, .02); part('buckle', body, since(n), hi, size=1.5, reach=.05)
    # collar
    def collar(k, fine):
        a = np.linspace(0, 2 * np.pi, k, endpoint=False); cr = [(.70, -1.50), (.735, -1.42), (.745, -1.22), (.79, -1.02), (.775, -.985), (.73, -1.0), (.70, -1.2)]; cr = cr if fine else [(.72, -1.5), (.755, -1.2), (.80, -1.01), (.775, -.955), (.72, -1.0), (.70, -1.2)]
        V = np.stack([np.stack([r * np.sin(a) * 1.04, .06 - r * np.cos(a), z - .10 * np.cos(a) * sst(-1.5, -1.1, z) - .02], -1) for r, z in cr]); s.obj(V.reshape(-1, 3), gridq(len(cr), k, True), hexc('#14247e'), 'velvet'); return V
    n = len(s.objects); V = collar(200, True); hi = since(n); n = len(s.objects); collar(38, False); part('collar', body, since(n), hi, reach=.05); n = len(s.objects)
    for i, r in ((4, .032), (1, .026)):
        s.sweep(np.r_[V[i], V[i][:2]] + [0, 0, .01], r, r, 'gold', GOLDD if i == 1 else GOLD, GOLDL if i == 1 else None, seg=14, lobes=3 if i == 1 else 0, amp=.3, twist=90, face=(0, 0, 1))
    hi = since(n); n = len(s.objects)
    for i, r in ((4, .034), (1, .030)):
        P = V[i][::8]; s.sweep(np.r_[P, P[:2]] + [0, 0, .01], r, r, 'gold', GOLD, seg=4, face=(0, 0, 1))
    part('collarcords', body, since(n), hi, reach=.03)
    # sash, from his right shoulder down to the belt
    across = np.array([-1, -1, -.84, -.42, 0, .42, .84, 1, 1]); w, u = np.meshgrid(across, np.linspace(0, 1.09, 23), indexing='ij'); d = np.array([1.85, -1.58]) / math.hypot(1.85, 1.58)
    x = -1.02 + 1.85 * u - w * .185 * d[1]; z = np.minimum(-1.28 - 1.58 * u + w * .185 * d[0], -1.27); p, nn = b.front(waist, x.ravel(), z.ravel())
    flat = sst(-2.45, -2.70, z); lift = .034 * np.sqrt(np.clip(1 - w ** 4, 0, 1)) * (1 - .8 * flat) + .028 - .010 * flat; lift[[0, -1]] = -.03; lift -= .12 * sst(-2.73, -2.82, z)       # it goes under his belt

    def ribbon(w, u):
        q = (np.abs(w) - .91) / .09; gold = np.abs(q) < 1; c = mix(np.broadcast_to(hexc('#2450f2'), (*w.shape, 3)), hexc('#122c9c'), .8 * sst(.72, .82, np.abs(w))); c = mix(c, WHITE, (np.abs(w) < .20) * 1.)
        return mix(c, GOLD, gold * 1.), .010 * np.sqrt(np.clip(1 - q * q, 0, 1)) * gold, dict(velvet=~gold, gold=gold)
    low, hi = B.strip(s, (p + nn * lift.ravel()[:, None]).reshape(9, 23, 3), across, ribbon); part('sash', body, low, [hi], size=1.3, reach=.03, laid=True)
    n = len(s.objects); spots = [(b.front(fs, sx * .33, z, .05 if sx < 0 else .0105), .088) for sx, _ in SIDES for z in (-1.60, -1.92, -2.24) if (sx, z) != (-1, -1.92)] + [((np.array([[sx * .36, -.655, -1.20]]), np.array([[sx * .42, -1, .05]])), .075) for sx, _ in SIDES]
    for (p, nn), r in spots:
        button(p[0], nn[0], r)
    hi = since(n); n = len(s.objects)
    for (p, nn), r in spots:
        button(p[0], nn[0], r, fine=False)
    part('buttons', body, since(n), hi, size=1.3, reach=.04)
    cords = [(b.front(ndi.gaussian_filter(f, .032 / b.h), *spline([(-1.02, -1.33), (xm - .16, zm + .12), (xm + .10, zm), (-.50, -1.76), (-.33, -1.60)], 160).T, .075)[0], r) for zm, xm, r in ((-1.98, -.86, .036), (-1.80, -.74, .034))]
    for p, _ in cords:      # the outer ends go into the coat, under his epaulette
        p[:, 1] += .16 * sst(26, 0, np.arange(len(p)))
    n = len(s.objects)
    for p, r in cords:
        s.sweep(p, r, r, 'gold', GOLDD, GOLDL, seg=20, lobes=3, amp=.42, twist=34, pw=1.4)
    hi = since(n); part('cords', body, [s.sweep(p[::12], r * 1.08, r * 1.08, 'gold', GOLD, seg=6) for p, r in cords], hi, size=1.2, reach=.03)
    n = len(s.objects); soft = ndi.gaussian_filter(f, .064 / b.h); medal(b, soft, .62, -1.62, ['#ffffff', '#e01030', '#ffffff'], 'loo', .05); medal(b, soft, .93, -1.60, ['#ffcf2e', '#2b55f0', '#ffcf2e'], 'star', 0); medal(b, soft, 1.22, -1.68, ['#22c56b', '#ffffff', '#7a3cf0'], 'bin', -.06)
    hi = since(n); n = len(s.objects)
    for x, z, kind, tilt in ((.62, -1.62, 'loo', .05), (.93, -1.60, 'star', 0), (1.22, -1.68, 'bin', -.06)):
        medal(b, soft, x, z, None, kind, tilt)
    part('medals', body, since(n), hi, size=2.4, reach=.035)
    for sx, side in SIDES:
        n = len(s.objects); M = epaulette(sx); hi = since(n); part('epau' + side, 'epau' + side, B.wrap(hi, .03, 500), hi, size=1.1, reach=.06)
        part('star' + side, 'epau' + side, s.poly(star(.19), .02, .075, 'enamel', RED, M, .02), [s.poly(star(.19), .02, .075, 'enamel', hexc('#e81836'), M, .02)], reach=.02)


def medal(b, f, x, z, cols, kind, tilt):
    p, n = b.front(f, x, z, .03); n = nrm(n[0] * [.75, 1, .35]); A = aim(p[0], n, tilt) @ Matrix.Scale(1.18, 4); w, h = .115, .23; D = A @ at(0, -.255, .045)
    if not cols:        # the light copy
        box = lambda x, y, m: [(-x, m - y), (x, m - y), (x, m + y), (-x, m + y)]; s.poly(box(w, h * .5, 0), 0, .036, 'cloth', ANY, A, .008); s.poly(box(w * 1.15, .028, h * .5), 0, .055, 'gold', ANY, A, .01)
        if kind == 'star':
            s.poly(star(.187, .56, 8), -.03, .03, 'gold', ANY, D, .008); s.lathe([(.108, .02), (.10, .05), (0, .068)], 'gold', ANY, D, 12)
        else:
            r = .16 if kind == 'loo' else .165; s.lathe([(r, -.03), (r, .03), (r * .85, .032), (0, .032 if kind == 'loo' else .048)], 'gold', ANY, D, 16)
        if kind == 'loo':
            s.poly(box(.055, .044, .053), 0, .066, 'tooth', ANY, D, .008); s.ball((0, -.02, .062), (.076, .048, .048), 'tooth', ANY, D, seg=10); s.poly(box(.045, .03, -.08), 0, .07, 'tooth', ANY, D, .008)
        if kind == 'bin':
            s.lathe([(.046, -.07), (.064, .035), (.074, .05), (0, .078)], 'gold', ANY, D @ at(0, -.01, .075) @ turn(-90, 'X'), 10)
        return
    k = len(cols) * 6; xs = np.repeat(np.linspace(-w, w, k + 1), 2)[1:-1]; cc = np.repeat(np.array([hexc(c) for c in cols]), 12, 0)
    V = np.concatenate([np.c_[xs, np.full(len(xs), q), np.full(len(xs), y)] for q, y in ((h * .5, .0), (h * .5, .03), (-h * .32, .036), (-h * .5, .03), (-h * .5, 0), (h * .5, 0))]); s.obj(V, gridq(6, len(xs), False)[:, ::-1], np.tile(cc, (6, 1)), 'cloth', A, smooth=False)
    a = np.linspace(0, np.pi, 24); s.lathe(np.c_[np.sin(a), -np.cos(a)], 'gold', GOLD, A @ at(0, h * .5, .025) @ Matrix.Diagonal((w * 1.18, .03, .03, 1)), 20);
    if kind == 'star':
        s.poly(star(.185, .56, 8), -.01, .03, 'gold', GOLD, D); s.lathe([(0, .0), (.105, .0), (.108, .045), (.09, .05), (0, .05)], 'enamel', hexc('#d61738'), D, 40); s.poly(star(.075), .04, .075, 'gold', GOLDL, D)
    if kind == 'loo':
        r = .155; s.lathe([(0, -.02), (r, -.02), (r * 1.04, .01), (r, .03), (r * .86, .032), (r * .82, .014), (0, .014)], 'gold', GOLD, D, 48); W = hexc('#ffffff'); T = D @ at(0, -.01, .02)
        s.poly([(-.055, .02), (.055, .02), (.055, .105), (-.055, .105)], 0, .045, 'tooth', W, T); s.ball((0, -.01, .045), (.075, .042, .05), 'tooth', W, T, seg=28); s.ball((0, .004, .075), (.048, .022, .03), 'enamel', hexc('#35b6ff'), T, seg=24)
        s.lathe([(0, 0), (.045, 0), (.034, .03), (.052, .075), (0, .075)], 'tooth', W, T @ at(0, -.10, .035) @ turn(-90, 'X'), 24)
    if kind == 'bin':
        s.poly(star(.17, .86, 12), -.01, .03, 'silver', hexc('#e6edf8'), D); s.lathe([(0, .03), (.115, .03), (.118, .045), (0, .05)], 'enamel', hexc('#18a05a'), D, 40); T = D @ at(0, -.01, .075) @ turn(-90, 'X')
        s.lathe([(0, -.07), (.045, -.07), (.062, .035), (0, .035)], 'gold', GOLDL, T, 36, flute=(10, .05)); s.lathe([(0, .035), (.072, .035), (.074, .05), (.05, .066), (0, .07)], 'gold', GOLDL, T, 30); s.ball((0, 0, .078), (.02, .01, .012), 'gold', GOLD, T, seg=12)


def epaulette(sx):
    M = at(sx * 1.30, -.05, -1.205) @ turn(sx * 13, 'Y'); th = np.linspace(0, 2 * np.pi, 80, endpoint=False); o = np.stack([.42 * np.sign(np.cos(th)) * np.abs(np.cos(th)) ** .62, .36 * np.sign(np.sin(th)) * np.abs(np.sin(th)) ** .62], -1)
    rings = [(0, -.06), (1, -.06), (1.02, 0), (1.0, .05), (.93, .075), (.80, .078), (.77, .055), (.0, .07)]; s.obj(np.concatenate([np.c_[o * k, np.full(80, z)] for k, z in rings]), gridq(8, 80, True), np.repeat(np.array([GOLD, GOLD, GOLD, GOLDL, GOLDL, GOLD, GOLDD, GOLD]), 80, 0), 'gold', M)
    fa = np.linspace(-2.05, .75, 90) if sx > 0 else np.linspace(-np.pi - .75, -np.pi + 2.05, 90)
    s.sweep(np.stack([.44 * np.cos(fa), .38 * np.sin(fa), np.full(90, -.02)], -1), .052, .052, 'gold', GOLDD, GOLDL, seg=18, lobes=3, amp=.36, twist=36, pw=1.4, face=(0, 0, 1), mw=M)
    for j, a in enumerate(np.linspace(fa[0] + .05, fa[-1] - .05, 21)):
        L = .30 + .02 * math.sin(j * 2.1); t = np.linspace(0, 1, 26); k = 1 + .13 * np.sin(t * 2.2); r = np.r_[np.full(23, .040), .035, .024, .002]
        s.sweep(np.stack([.445 * math.cos(a) * k, .385 * math.sin(a) * k, -.03 - L * t], -1), r, r, 'gold', GOLDD, GOLDL, seg=16, lobes=2, amp=.42, twist=11, pw=1.4, face=(math.cos(a), math.sin(a), 0), mw=M @ turn(-sx * 13, 'Y'))
    return M


def body(V):
    """which bones carry each point of his coat. The breast swells when he breathes, and carries nothing else"""
    z = V[:, 2]; low = sst(-2.65, -3.0, z); b = sst(-2.75, -2.25, z) * sst(-1.2, -1.6, z)
    return {'hips': low, 'breast': b * (1 - low), 'chest': (1 - b) * (1 - low)}


# ------------------------------------------------------------------ legs
def legs():
    def trousers(h):
        g = K.Grid((-1.15, -.85, -4.6), (1.15, .95, -2.9), h); d = g.ell((0, .06, -3.2), (.98, .78, .45)); leg = g.cap((.47, .05, -3.3), (.50, .05, -4.3), .50, .36, True)
        return g, smin(d, leg + .022 * np.sin(g.Z * 15 + g.Y * 6 * np.sign(g.X) + g.AX * 4) * sst(-3.5, -4.0, g.Z), .10)
    g, d = trousers(max(.016, s.h)); V, Q = K.nets(d, g); C = np.broadcast_to(hexc('#fff0d2'), V.shape); C = mix(C, hexc('#b08a62'), np.clip(-K.cavity(d, g, V) * 1.1, 0, .7)); y = np.abs(V[:, 1] - .05); out = np.abs(V[:, 0]) > .55
    C = mix(C, RED, (y < .12) * out * 1.); hi = [s.obj(V, Q, C, 'cloth')]; g, d = trousers(.05); part('trousers', leg_bones, B.lighten(s.obj(*K.nets(d, g), ANY, 'cloth'), 520), hi, size=.9, reach=.08, lit=False)       # painted light turned their cream grey

    def boots(h):
        g = K.Grid((-1.1, -1.1, -5.36), (1.1, .75, -3.95), h); x = g.AX - .10 * np.clip(-g.Y, 0, 1)       # toes a little outwards
        leg = np.sqrt((g.AX - .50) ** 2 + (g.Y - .06) ** 2) - (.36 + .10 * sst(-4.55, -4.1, g.Z)); d = np.maximum(leg, np.maximum(g.Z + 4.10, -5.1 - g.Z)); d = smax(d, -np.maximum(leg + .06, -4.2 - g.Z), .02)
        toe = lambda c, r: (np.sqrt(((x - c[0]) / r[0]) ** 2 + ((g.Y - c[1]) / r[1]) ** 2 + ((g.Z - c[2]) / r[2]) ** 2) - 1) * min(r); d = smin(d, toe((.50, -.34, -5.10), (.36, .66, .34)), .16); d = smin(d, toe((.50, .12, -5.0), (.38, .42, .40)), .1)
        sole = np.maximum(d - .035, np.abs(g.Z + 5.245) - .055); d = smin(np.maximum(d, -5.25 - g.Z), sole, .012)
        return g, d.astype(K.F)
    n = len(s.objects); g, d = boots(max(.016, s.h)); V, Q = K.nets(d, g); C = mix(np.broadcast_to(hexc('#1d2658'), V.shape), hexc('#8a4a1c'), (V[:, 2] < -5.192) * 1.); hi = [s.obj(V, Q, C, 'boot')]; g, d = boots(.04); part('boots', 'root', B.lighten(s.obj(*K.nets(d, g), ANY, 'boot'), 950), hi, size=.8, reach=.06); n = len(s.objects); a = np.linspace(0, 2 * np.pi, 300)
    for sx, _ in SIDES:
        s.sweep(np.stack([sx * .5 + .45 * np.cos(a), .06 + .45 * np.sin(a), np.full(300, -4.12)], -1), .04, .04, 'gold', GOLDD, GOLDL, seg=14, lobes=3, amp=.3, twist=60, face=(0, 0, 1)); button((sx * .53, -.42, -4.28), (sx * .1, -1, .1), .075)
    hi = since(n); n = len(s.objects); a = np.linspace(0, 2 * np.pi, 21)
    for sx, _ in SIDES:
        s.sweep(np.stack([sx * .5 + .45 * np.cos(a), .06 + .45 * np.sin(a), np.full(21, -4.12)], -1), .044, .044, 'gold', GOLD, seg=4, face=(0, 0, 1)); button((sx * .53, -.42, -4.28), (sx * .1, -1, .1), .075, fine=False)
    part('bootcords', 'root', since(n), hi, reach=.04)


def leg_bones(V):
    t = sst(-3.3, -4.15, V[:, 2])
    return {'hips': 1 - t, 'root': t}


# ------------------------------------------------------------------ arms: stiff pieces with round ends, so they turn any way
UPPER, FORE = 1.0, .96
SHOULDER = {'R': (-1.31, .08, -1.62), 'L': (1.31, .08, -1.62)}
# Wrist, the way his elbow sticks out, the way his fingers point, and the way his palm faces
HIP = ((-1.56, .17, -2.62), (-1, .25, .05), (.36, -.84, -.38), (1, .2, -.05))
BACK = ((.62, 1.07, -2.62), (1, .15, -.1), (-.95, -.02, -.12), (0, 1, 0))
TIP, PINCH, THUMB_IN = (-1.27, -.71, .14), (.29, .26, .52), Vector((.14, .31, .31)).rotation_difference(Vector((.62, .20, .75)))       # the end of his moustache, and where his finger and thumb meet on it
KNUCKLES, THUMB, MIDDLE, BIG = .40, (.03, .18, .14), (.068, 0, .56), Matrix.Scale(1.16, 4)


def arm_at(side, pose):
    return B.arm(SHOULDER[side], *pose, UPPER, FORE)


def hand(t, h):
    """gloved hand: Z runs along the fingers, +X is the palm, and the thumb is on the t side"""
    g = K.Grid((-.42, -.66, -.45), (.72, .66, 1.05), h); d = g.ell((0, 0, .22), (.17, .29, .30)); d = smin(d, g.cap((0, 0, -.02), (0, 0, .1), .205, .19), .1); f = None
    for i in range(4):
        y = (i - 1.5) * .142; k = np.array([.0, y, KNUCKLES - .025 * abs(i - 1.3)]); L = .20 - .02 * abs(i - 1.3); r = .076 - .006 * (i == 3); y2 = (i - 1.5) * .10 - t * .05; a, b = math.radians(22), math.radians(62)
        p = k + np.array([math.sin(a), y2, math.cos(a)]) * L; q = p + np.array([math.sin(b), y2, math.cos(b)]) * (L + .01); one = smin(g.cap(k, p, r + .004, r), g.cap(p, q, r, r * .92), .02); f = one if f is None else smin(f, one, .008)
    d = smin(d, f, .045); a, b, c = np.array(THUMB) * [1, t, 1], np.array([.08, t * .39, .29]), np.array([.17, t * .49, .45])
    d = smin(d, smin(g.cap(a, b, .12, .092), g.cap(b, c, .092, .082), .03), .07)
    for y in (-.125, 0, .125):      # raised seams on the back of the glove
        d = smin(d, g.cap((-.155, y, .10), (-.135, y, .36), .024), .02)
    return g, smin(d, np.maximum(d - .022, np.abs(g.Z - .035) - .03), .012)       # and its hem


def hand_bones(rest):
    back = np.array(rest.inverted())

    def share(V):
        p = V @ back[:3, :3].T + back[:3, 3]; t = 1 if 'R' in share.side else -1; thumb = sst(.14, .27, p[:, 1] * t) * sst(.08, .20, p[:, 2]) * (p[:, 2] < .62); thumb = thumb * (1 - sst(.34, .42, p[:, 2]) * sst(.40, .35, p[:, 1] * t))
        f = sst(KNUCKLES - .07, KNUCKLES + .06, p[:, 2]) * (1 - thumb); far = f * sst(-.06, .06, (p[:, 0] - MIDDLE[0]) * .88 + (p[:, 2] - MIDDLE[2]) * .47); one = sst(.122, .162, p[:, 1] * t - .5 * np.maximum(p[:, 2] - KNUCKLES, 0) * .2)       # his forefinger moves by itself
        return {'thumb' + share.side: thumb, 'fingers' + share.side: (f - far) * (1 - one), 'tips' + share.side: far * (1 - one), 'fore1' + share.side: (f - far) * one, 'fore2' + share.side: far * one, 'hand' + share.side: 1 - thumb - f}
    return share


def cuff(side, M):
    """a turned-back blue cuff with a gold rope round each edge, made as one strip so that the ropes stay crisp"""
    z = FORE; edge = [(.02, -.10), (.27, -.075), (.37, -.028), (.408, -.045), (.404, -.105), (.372, -.395), (.375, -.45), (.33, -.475), (.25, -.44)]; a = np.linspace(0, 2 * np.pi, 18, endpoint=False)
    P = np.stack([np.stack([r * np.cos(a), r * np.sin(a), np.full(18, z + q)], -1) for r, q in edge])

    def paint(w, u):
        col = np.broadcast_to(hexc('#14247e'), (*w.shape, 3)); up = np.zeros(w.shape); gold = up > 1
        for lo, hi in ((1.7, 4.1), (5.0, 7.3)):
            q = (w - (lo + hi) / 2) / (hi - lo) * 2; on = np.abs(q) < 1; k = np.sin(2 * np.pi * u * 22 + q * 2.2); col = mix(col, mix(np.broadcast_to(GOLDD, col.shape), GOLDL, sst(-.8, .3, k)), on * 1.); up = np.where(on, (.022 + .012 * k) * np.sqrt(np.clip(1 - q * q, 0, 1)), up); gold = gold | on
        return col, up, dict(velvet=~gold, gold=gold)
    low, hi = B.strip(s, P, np.arange(len(edge)), paint, ring=True, fine=14)
    for o in (low, hi):
        o.matrix_world = M
    part('cuff' + side, 'fore' + side, low, [hi], size=1.3, reach=.045, contact=False, laid=True)


def arms():
    REST.update(R=arm_at('R', HIP), L=arm_at('L', BACK))
    for sx, side in SIDES:
        U, L, H = REST[side]; H = H @ BIG; h = max(.0145, s.h); fold = lambda g, k: .013 * np.sin(g.Z * 15 + g.X * 6 + k) + .008 * np.sin(g.Z * 27 - g.Y * 9 + k); sleeve = lambda h, a, r0, r1, top: (lambda g: (g, g.cap((0, 0, 0), (0, 0, a), r0, r1)))(K.Grid((-.45, -.45, -.45), (.45, .45, top), h))
        for name, M, a, r0, r1, top, tris in (('upper', U, UPPER, .355, .325, 1.42, 340), ('fore', L, FORE - .22, .345, .285, 1.1, 260)):
            g, d = sleeve(h, a, r0, r1, top); d = d + fold(g, sx + a) * sst(-.1, .2, g.Z); n = len(s.objects); s.sculpt(d, g, RED, 'cloth', M, shade=REDD); g, d = sleeve(.05, a, r0, r1, top); low = [B.lighten(s.obj(*K.nets(d, g), ANY, 'cloth', M), tris)]; hi = [s.objects[n]]
            if name == 'fore':      # turned-back blue cuff with gold edges and a button
                z = FORE; cuff(side, M)
                q = M.to_3x3().inverted() @ Vector((sx * .5, -1, 0)); q.z = 0; q.normalize()
                n = len(s.objects); button(q * .392 + Vector((0, 0, z - .24)), q, .085, M); stud = since(n); n = len(s.objects); button(q * .396 + Vector((0, 0, z - .24)), q, .085, M, False); part('stud' + side, name + side, since(n), stud, size=1.3, reach=.03, contact=False)
            part(name + side, name + side, low, hi, reach=.05, contact=False)
        n = len(s.objects); g, d = hand(-sx, .0115 if not DRAFT else .02); V, Q = K.nets(d, g); s.obj(V, Q, mix(np.broadcast_to(hexc('#f4ecdf'), V.shape), hexc('#7d6474'), np.clip(-K.cavity(d, g, V, .045) * 1.4, 0, .9)), 'cloth', H); hi = since(n)
        g, d = hand(-sx, .022); f = hand_bones(H); f.side = side; part('hand' + side, f, B.lighten(s.obj(*K.nets(d, g), ANY, 'cloth', H), 1050 if side == 'R' else 620), hi, size=1.3, reach=.03, contact=False)


REST = {}


# ------------------------------------------------------------------ bones and moves
def bones():
    spot = lambda p: tuple(NOD @ Vector(p)); b = dict(root=((0, 0, FLOOR), (0, 0, -4.4), None), hips=((0, .05, -3.2), (0, .05, -2.8), 'root'), chest=((0, .1, -2.75), (0, .1, -1.5), 'hips'), breast=((0, .30, -2.7), (0, .30, -1.5), 'chest'),
                                                      head=((0, .05, -1.1), (0, 0, .9), 'chest'), cap=(tuple(CAP @ Vector((0, 0, 0))), tuple(CAP @ Vector((0, 0, .8))), 'head'), jaw=(spot((0, -.95, -.80)), spot((0, -1.15, -.80)), 'head'), grin=(spot((0, -.95, -.60)), spot((0, -1.15, -.60)), 'head'), gasp=(spot((0, -.95 + HIDE, -.60)), spot((0, -1.15 + HIDE, -.60)), 'head'))
    for i, (sx, n) in enumerate(SIDES):
        e = np.array([sx * EYE[0], EYE[1], EYE[2]]); U, L, H = REST[n]; H = H @ BIG; k = lambda M, p: tuple(M @ Vector(p)); t = np.array(THUMB) * [1, -sx, 1]
        b.update({'eye' + n: (spot(e), spot(e + [0, -.3, 0]), 'head'), 'lid' + n: (spot(e), spot(e + [0, -.35, 0]), 'head'), 'brow' + n: (spot((sx * .45, -.95, BROW[i][1])), spot((sx * .75, -.9, BROW[i][2])), 'head'),
                  'tache' + n: (spot((sx * .05, -1.2, -.27)), spot((sx * .8, -1.02, -.3)), 'head'), 'epau' + n: ((sx * .95, -.05, -1.25), (sx * 1.7, -.05, -1.35), 'chest'),
                  'upper' + n: (k(U, (0, 0, 0)), k(U, (0, 0, UPPER)), 'chest'), 'fore' + n: (k(L, (0, 0, 0)), k(L, (0, 0, FORE)), 'upper' + n), 'hand' + n: (k(H, (0, 0, 0)), k(H, (0, 0, .4)), 'fore' + n),
                  'fingers' + n: (k(H, (0, 0, KNUCKLES)), k(H, MIDDLE), 'hand' + n), 'tips' + n: (k(H, MIDDLE), k(H, (.22, 0, .64)), 'fingers' + n), 'fore1' + n: (k(H, (0, -sx * .21, .36)), k(H, (.06, -sx * .24, .51)), 'hand' + n), 'fore2' + n: (k(H, (.06, -sx * .24, .51)), k(H, (.21, -sx * .26, .59)), 'fore1' + n), 'thumb' + n: (k(H, t), k(H, t + [.05, -sx * .2, .2]), 'hand' + n)})
    return b


def arm_moves(side, keys):
    """turns for one arm from poses at a few times, worked out 15 times a second so that his hand stays on its path"""
    T = [k[0] for k in keys]; path = PchipInterpolator(T, np.array([np.concatenate(k[1]) for k in keys])); times = np.unique(np.r_[np.arange(0, T[-1], 1 / 15), T]); out = {n + side: dict(turn=[]) for n in ('upper', 'fore', 'hand')}
    for t in times:
        for n, q in zip(('upper', 'fore', 'hand'), B.reach_for(REST[side], arm_at(side, path(t).reshape(4, 3)))):
            out[n + side]['turn'].append((t, q))
    return out


def face(side, t):
    """a turn about his own face's axes, for bones that sit on his tilted head"""
    r = NOD.to_quaternion() if not isinstance(t, str) else None
    return r @ B._euler(t) @ r.inverted()


def grip(side, t):
    """a turn about the hand's own axes. +y closes the fingers"""
    r = REST[side][2].to_quaternion()
    return r @ B._euler(t) @ r.inverted()


def forefinger(moves, sides):
    """his forefinger goes with the other fingers"""
    moves.update({new + n: moves[old + n] for n in sides for new, old in (('fore1', 'fingers'), ('fore2', 'tips'))})


def keys(where, side, *k):
    return dict(turn=[(t, where(side, v)) for t, v in k])


def moves(rig):
    O = (0, 0, 0); m = lambda n, b: B.move(rig, n, b); swell = lambda v: dict(size=[(0, (1, 1, 1)), (1.7, v), (3.8, (1, 1, 1))])
    rise = lambda sx: dict(turn=[(0, O), (1.75, (0, sx * 1.8, 0)), (3.8, O)])
    m('idle-loop', {'hips': dict(slide=[(0, O), (1.9, (.02, 0, -.015)), (3.8, O)]), 'chest': dict(turn=[(0, O), (1.7, (-1.4, .5, 0)), (3.8, O)], slide=[(0, O), (1.7, (0, 0, .022)), (3.8, O)]), 'breast': swell((1.018, 1.012, 1.045)),
                    'epauR': rise(1), 'epauL': rise(-1), 'upperR': dict(turn=[(0, O), (1.7, (1.2, 1.2, 0)), (3.8, O)]), 'handR': dict(turn=[(0, O), (1.7, (-1, -1.5, 0)), (3.8, O)])})
    eyes = [(0, O), (.9, O), (1.05, (1, 0, 17)), (2.6, (1, 0, 13)), (2.8, (-7, 0, -8)), (3.6, (-7, 0, -8)), (3.75, (0, 0, -20)), (5.4, (2, 0, -15)), (5.6, O), (8.0, O)]
    m('look-loop', {'head': dict(turn=[(0, O), (.95, O), (1.6, (2, -2, 13)), (2.7, (2, -2, 13)), (3.3, (-6, 1, -10)), (3.7, (-6, 1, -12)), (4.4, (1, 4, -34)), (5.4, (1, 4, -34)), (6.3, O), (8.0, O)]), 'eyeL': keys(face, 'L', *eyes), 'eyeR': keys(face, 'R', *eyes)})
    shut = {n: UP[i] - LOW + 2 for i, (_, n) in enumerate(SIDES)}
    m('blink', {'lid' + n: keys(face, n, (0, O), (.07, (shut[n], 0, 0)), (.12, (shut[n], 0, 0)), (.26, O)) for n in 'LR'})
    # Habit: he turns his face to his right hand, which pinches the end of his moustache, twirls it twice and lets it spring back.
    pivot = np.array((-.05, -1.2, -.27)); neck = Vector((0, .05, -1.1)); aside = turn(-12, 'Z'); curl = lambda i: (9 + 7 * math.cos(i / 16 * 4 * math.pi), 9 * math.sin(i / 16 * 4 * math.pi))
    tip = lambda i: np.array(neck + aside @ (NOD @ Vector(pivot + np.array(B._euler((0, *curl(i))).to_matrix()) @ (np.array(TIP) - pivot)) - neck)); way = np.array((.45, -.10, .85)); palm = (.55, -.83, 0); out = (-1, .1, -.3); pinch = np.array(PINCH) * 1.16; H = lambda w, p, g: g - np.array(B.frame(w, p)) @ pinch; hold = [H(way, palm, tip(i)) for i in range(17)]
    lift = ((-1.95, -.75, -1.9), (-1, .1, -.3), (.25, -.75, .5), (1, .1, 0)); ks = [(0, HIP), (.45, lift), (.95, (hold[0], out, way, palm))]
    for i in range(1, 17):
        ks.append((.95 + i * .085, (hold[i], out, way, palm)))        # his hand goes where the curl goes
    ks += [(2.75, ((-1.95, -.8, -.75), (-1, .1, -.4), (.1, -.5, .8), (.3, -1, 0))), (3.2, lift), (3.7, HIP)]; b = arm_moves('R', ks); spin = [(.95 + i * .085, (0, *curl(i))) for i in range(17)]
    b.update({'tacheR': keys(face, 'R', (0, O), (.60, O), *spin, (2.45, (0, -13, 0)), (2.6, (0, 9, 0)), (2.75, (0, -5, 0)), (2.9, (0, 2, 0)), (3.1, O)), 'head': dict(turn=[(0, O), (.35, O), (.95, (0, 0, -12)), (2.31, (0, 0, -12)), (2.6, (-6, 0, -8)), (3.0, (-6, 0, -4)), (3.7, O)]), 'tacheL': keys(face, 'L', (0, O), (2.35, O), (2.5, (0, 5, 0)), (2.7, (0, -3, 0)), (2.95, O)),
              'epauR': dict(turn=[(0, O), (.5, (0, 9, 0)), (.95, (0, 26, 0)), (2.4, (0, 26, 0)), (3.5, O)]), **{n + 'R': keys(grip, 'R', (0, O), (.6, (0, -12, 0)), (.95, shut), (2.3, shut), (2.5, (0, -26, 0)), (2.9, (0, -12, 0)), (3.6, O)) for n, shut in (('fingers', (0, 48, 0)), ('tips', (0, 62, 0)), ('fore1', (0, 10, 0)), ('fore2', (0, 14, 0)), ('thumb', THUMB_IN))},
              'browR': dict(slide=[(0, O), (.9, (0, 0, .05)), (2.3, (0, 0, .05)), (2.5, (0, 0, .13)), (3.0, (0, 0, .1)), (3.5, O)]),
              'browL': dict(slide=[(0, O), (.9, (0, 0, -.03)), (2.3, (0, 0, -.03)), (2.5, (0, 0, .08)), (3.0, (0, 0, .06)), (3.5, O)]), 'chest': dict(turn=[(0, O), (.9, (-3, 0, 0)), (2.4, (-4, 0, 0)), (3.7, O)]), 'breast': dict(size=[(0, (1, 1, 1)), (2.4, (1.02, 1.01, 1.07)), (3.7, (1, 1, 1))])})
    for i, (_, n) in enumerate(SIDES):
        half = (shut[n] - 2) * .5; b['lid' + n] = keys(face, n, (0, O), (.6, O), (.9, (half, 0, 0)), (2.3, (half, 0, 0)), (2.45, (-8, 0, 0)), (3.0, (-8, 0, 0)), (3.12, (shut[n], 0, 0)), (3.3, O)); b['eye' + n] = keys(face, n, (0, O), (.6, (3, 0, -14)), (2.3, (3, 0, -14)), (2.5, O), (3.7, O))
    m('habit', b)
    # Tapped: he jumps out of his skin and his cap flies up, then he salutes as if nothing had happened.
    touch = np.array(NOD @ Vector((-.99, -.60, .80))); sw = np.array((.52, -.30, .70)); sw /= np.linalg.norm(sw); sp = (.35, .55, -.45); salute = touch - sw * .95
    b = arm_moves('R', [(0, HIP), (.10, ((-1.49, .18, -2.66), (-1, .25, 0), (.2, -.85, -.5), (1, 0, -.1))), (.24, ((-2.35, -.75, -1.25), (-.4, .2, -1), (-.35, -.5, .8), (.4, -1, 0))), (.44, ((-2.25, -.85, -1.3), (-.5, .2, -1), (-.3, -.6, .75), (.4, -1, 0))),
                          (.72, (salute + [-.18, -.12, .05], (-1, .1, -.6), sw, sp)), (.80, (salute, (-1, .1, -.6), sw, sp)), (1.55, (salute, (-1, .1, -.6), sw, sp)), (1.95, lift), (2.35, HIP)])
    b.update(arm_moves('L', [(0, BACK), (.10, ((1.15, 1.10, -2.85), (1, .4, -.1), (-.45, .1, -.85), (-.4, .9, .3))), (.17, ((2.00, .55, -2.62), (.7, .9, 0), (.45, 0, -.9), (-.9, .1, -.4))), (.24, ((2.50, -.02, -1.95), (.3, .9, -.7), (.9, -.3, .25), (.1, -.6, -.8))), (.30, ((2.35, -.20, -1.45), (.4, .3, -1), (.35, -.4, .85), (-.4, -1, 0))),
                               (.47, ((2.28, -.25, -1.5), (.5, .3, -1), (.3, -.5, .8), (-.4, -1, 0))), (.60, ((2.45, .05, -2.05), (.4, .9, -.6), (.9, -.2, -.1), (.1, -.5, -.8))), (.73, ((1.95, .70, -2.65), (.8, .8, 0), (.3, .1, -.9), (-.8, .5, -.2))), (.87, ((1.20, 1.15, -2.80), (1, .4, -.1), (-.5, .1, -.8), (-.3, 1, .2))), (1.05, BACK), (2.35, BACK)]))      # out to the side and round, never up behind his shoulder
    flap = lambda sx: dict(turn=[(0, O), (.1, (0, sx * -4, 0)), (.24, (0, sx * 24, 0)), (.5, (0, sx * -8, 0)), (.8, (0, sx * (34 if sx > 0 else 2), 0)), (1.55, (0, sx * (34 if sx > 0 else 0), 0)), (2.2, O), (2.35, O)])
    b.update({'hips': dict(slide=[(0, O), (.10, (0, 0, -.16)), (.24, (0, .05, .30)), (.36, (0, .05, .26)), (.50, (0, 0, -.13)), (.64, (0, 0, .03)), (.80, O), (2.35, O)]), 'chest': dict(turn=[(0, O), (.10, (5, 0, 0)), (.24, (-7, 0, 0)), (.50, (5, 0, 0)), (.80, (-6, 0, 0)), (1.6, (-6, 0, 0)), (2.2, O), (2.35, O)]),
              'breast': dict(size=[(0, (1, 1, 1)), (.5, (1, 1, 1)), (.85, (1.03, 1.02, 1.14)), (1.6, (1.03, 1.02, 1.14)), (2.2, (1, 1, 1))]), 'head': dict(turn=[(0, O), (.10, (6, 0, 0)), (.24, (-7, 0, 0)), (.50, (7, 0, 0)), (.80, (1, 0, 0)), (1.6, (1, 0, 0)), (2.2, O), (2.35, O)]),
              'cap': dict(slide=[(0, O), (.12, (0, 0, -.02)), (.34, (0, .04, .56)), (.42, (0, .04, .54)), (.62, O), (.70, (0, 0, .05)), (.78, O), (2.35, O)], turn=[(0, O), (.12, O), (.34, (9, 15, 0)), (.62, (0, -3, 0)), (.78, O), (2.35, O)]), 'epauR': flap(1), 'epauL': flap(-1),
              'fingersR': keys(grip, 'R', (0, O), (.10, O), (.24, (0, -34, 0)), (.5, (0, -34, 0)), (.8, (0, -20, 0)), (1.55, (0, -20, 0)), (2.2, O)), 'tipsR': keys(grip, 'R', (0, O), (.10, O), (.24, (0, -34, 0)), (.5, (0, -30, 0)), (.8, (0, -58, 0)), (1.55, (0, -58, 0)), (2.2, O)), 'tipsL': keys(grip, 'L', (0, O), (.24, (0, -34, 0)), (.5, (0, -30, 0)), (1.0, O), (2.35, O)), 'thumbR': keys(grip, 'R', (0, O), (.24, (-14, 0, 0)), (.5, (-14, 0, 0)), (.8, (20, 0, 0)), (1.55, (20, 0, 0)), (2.2, O)), 'fingersL': keys(grip, 'L', (0, O), (.24, (0, -34, 0)), (.5, (0, -30, 0)), (1.0, O), (2.35, O)),
              'browR': dict(slide=[(0, O), (.12, O), (.20, (0, 0, .24)), (.5, (0, 0, .22)), (.67, (0, 0, .06)), (1.6, (0, 0, .06)), (2.2, O)], turn=[(0, O), (.12, O), (.20, (0, -24, 0)), (.5, (0, -22, 0)), (.67, O), (2.35, O)]), 'browL': dict(slide=[(0, O), (.12, O), (.20, (0, 0, .13)), (.5, (0, 0, .12)), (.67, O), (2.2, O)], turn=[(0, O), (.12, O), (.20, (0, 26, 0)), (.5, (0, 24, 0)), (.67, O), (2.35, O)]),
              'tacheR': keys(face, 'R', (0, O), (.12, (0, -8, 0)), (.26, (0, 22, 0)), (.5, (0, -12, 0)), (.65, (0, 7, 0)), (.8, (0, -3, 0)), (1.0, O), (2.35, O)), 'tacheL': keys(face, 'L', (0, O), (.12, (0, 8, 0)), (.26, (0, -22, 0)), (.5, (0, 12, 0)), (.65, (0, -7, 0)), (.8, (0, 3, 0)), (1.0, O), (2.35, O))})
    # His mouths change over behind his lids: the frightened one comes out as he blinks, and his grin is back before his lids are half down. The way
    # out goes a little too far at first, because the game is still mixing this move in.
    swap = lambda *way: dict(slide=[(sec, tuple(NOD.to_3x3() @ Vector(way) * k)) for sec, k in ((0, 0), (.10, 0), (.17, 1.2), (.20, 1.06), (.23, 1), (.53, 1), (.57, 0), (2.35, 0))]); b.update(gasp=swap(0, -HIDE, 0), grin=swap(0, .14, 0), jaw=swap(0, 0, -.07)); forefinger(b, 'LR')
    for i, (_, n) in enumerate(SIDES):
        b['lid' + n] = keys(face, n, (0, O), (.10, (shut[n], 0, 0)), (.17, (shut[n], 0, 0)), (.20, (-26, 0, 0)), (.53, (-26, 0, 0)), (.60, (shut[n], 0, 0)), (.67, (shut[n], 0, 0)), (.87, (12, 0, 0)), (1.6, (12, 0, 0)), (2.2, O)); b['eye' + n] = keys(face, n, (0, O), (.24, (3, 0, 0)), (.8, O), (2.35, O))
    m('tapped', b)


def polish():
    """deepens the baked gold: brighter on top, darker in its grooves and more amber, because the game's few lights make it flat"""
    import bpy
    read = lambda n: np.array(bpy.data.images[n].pixels, np.float32).reshape(*bpy.data.images[n].size, 4); col, orm = read('col'), read('orm'); k = len(col) // len(orm); big = orm.repeat(k, 0).repeat(k, 1); c = col[..., :3]
    gold = (np.clip((big[..., 2] - .05) / .4, 0, 1) * (c[..., 0] > c[..., 2] * 1.35))[..., None]; c = np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4); top = c.max(-1, keepdims=True)
    new = np.minimum(c / np.maximum(top, 1e-4) * .3 + np.array((1, .44, .02), np.float32) * .7, 1) * np.minimum(top ** 1.8 * 2.2, 1); c = c + (new - c) * gold; col[..., :3] = np.where(c <= .0031308, c * 12.92, 1.055 * np.maximum(c, 1e-6) ** (1 / 2.4) - .055)
    gold = gold[::k, ::k, 0]; orm[..., 0] = 1 - (1 - orm[..., 0]) * (1 - .6 * gold)       # what it reflects is dimmed less by the creases
    for name, a in (('col', col), ('orm', orm)):
        im = bpy.data.images[name]; im.pixels.foreach_set(a.ravel()); im.update(); im.pack()


def main():
    head(); gc.collect(); print('head', flush=True); hair(); cap(); print('cap', flush=True); coat(); gc.collect(); legs(); arms(); gc.collect(); print(f'{len(s.objects)} objects, light {sum(B.triangles(p.low) for p in parts)} triangles', flush=True)
    top = max((p.low.matrix_world @ Vector(v)).z for p in parts for v in p.low.bound_box); B.unwrap(parts); size = int(SET.get('size', 1024 if DRAFT else 2048)); B.bake(s, parts, size, contact=not DRAFT, over=1 if DRAFT else 2, crease=.25, vivid=1.12, painted=0 if DRAFT else PAINTED, raw=SET.get('raw')); polish()
    rig = B.rig(parts, bones(), FLOOR, TALL / (top - FLOOR)); moves(rig); s.objects = [rig.children[0]]
    if 'sheet' in SET:
        import bpy
        for o in list(bpy.data.objects):        # leave only the light model in the pictures
            if o not in (rig, rig.children[0]) and o.type == 'MESH':
                o.hide_render = True
        shots = [(None, 0, a) for a in (0, 35, -60, 180)] + [('blink', .1, 0), ('look-loop', 2.2, 0), ('habit', .45, 0), ('habit', 1.4, 0), ('habit', 2.5, 0), ('tapped', .1, 0), ('tapped', .3, 0), ('tapped', 1.2, 0), ('tapped', 1.95, 0), ('habit', 1.4, -50), ('tapped', 1.2, -50)]; out = SET['sheet']; files = []
        for i, (n, t, a) in enumerate(shots):
            B.pose(rig, n, t); files.append(f'{out[:-4]}_{i}.png'); s.render(files[-1], 'body', low=0, high=2.0, spin=a)
        K.sheet(files[:4], out); K.sheet(files[4:9], out[:-4] + '_b.png'); K.sheet(files[9:], out[:-4] + '_c.png')
        for f in files:
            os.remove(f)
    B.export(rig, os.path.abspath(OUT))


main()
