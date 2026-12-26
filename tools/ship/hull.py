"""Draws the outside of the crew's ship, cut open where the rooms are. How to run it is at the top of kit.py.

It makes hull_0 (evening light) and hull_1 (portholes, headlight and the name sign lit). The rooms stay clear.
"""
import math
import os

import kit as K
import numpy as np
from scipy import ndimage as ndi
from scipy.spatial import cKDTree

TEAL, DEEP_TEAL, CREAM, RED, GOLD, STEEL, PRIMER = '#12a7a4', '#0b7f86', '#ffe9c4', '#ee3a2c', '#f7bd3a', '#cfd6e6', '#f6dcae'
OPEN = [K.ROOMS[n][:4] for n in ('bridge', 'lounge', 'bathroom', 'engine', 'office')]
EDGE, HIGH, CROWN, WIDE = .13, .12, .15, .34      # the body's rounded edge, how far it stands out, and how much more in its wide parts
DENTS = ((2.44, 5.62, .10, .055), (-2.52, 4.72, .08, .035), (2.93, 2.3, .06, .03), (-2.93, 2.45, .05, .03))      # x, y, size, depth
SIDE = ((2.88, 3.95, .15), (2.88, 3.5, .15), (2.915, 2.72, .24), (2.95, 1.1, .8), (-2.88, 4.0, .15), (-2.88, 3.1, .15), (-2.88, 3.55, .2), (-2.87, 2.1, .65), (-2.9, .75, .75))      # things at the sides, and half their height
LIP, ROUND = .01, .12        # how far the hull covers each room's edge, and how round it makes the corners
RIGHT = [(0, -.13), (1.0, -.13), (2.0, -.13), (2.62, -.10), (2.92, .18), (3.0, .8), (3.03, 1.7), (3.03, 2.8), (3.0, 3.7), (2.93, 4.35), (2.8, 4.95), (2.62, 5.55), (2.42, 6.15), (2.2, 6.65), (1.9, 6.92), (1.4, 6.99), (0, 7.0)]
LEFT = [(-x + (.1 if .1 < z < 2.0 else 0), z) for x, z in RIGHT[1:-1]][::-1]       # tucked in a little for the engine


def closed(P, n=3200):
    """smooth closed line through P"""
    P = np.array(P, float); q = K.spline(np.concatenate([P[-3:], P, P[:4]]), n * 2); a = np.hypot(*(q - P[0]).T)
    half = len(q) // 2; i = a[:half].argmin(); j = half + a[half:].argmin()
    return q[i:j]


def inside(P, X, Z):
    """distance from the closed line P at each point, above 0 inside it"""
    n = K.C.nrm(np.roll(P, -1, 0) - np.roll(P, 1, 0)); n = np.c_[-n[:, 1], n[:, 0]]; x, z = P.T
    if (x * np.roll(z, -1) - z * np.roll(x, -1)).sum() < 0:
        n = -n
    d, i = cKDTree(P).query(np.stack([X, Z], -1), workers=2); s = ((np.stack([X, Z], -1) - P[i]) * n[i]).sum(-1)
    return np.where(d < .03, s, np.sign(s) * d)


def opening(X, Z, grow=0):
    """distance from the nearest room opening, below 0 inside one. grow makes the openings larger"""
    out = np.full(X.shape, 9.)
    for l, r, b, t in OPEN:
        rnd = ROUND + max(grow, 0) * .5; qx = np.abs(X - (l + r) / 2) - ((r - l) / 2 - LIP + grow - rnd); qz = np.abs(Z - (b + t) / 2) - ((t - b) / 2 - LIP + grow - rnd)
        out = np.minimum(out, np.hypot(np.maximum(qx, 0), np.maximum(qz, 0)) + np.minimum(np.maximum(qx, qz), 0) - rnd)
    return out


def around(X, Z):
    """distance outside the block that holds all five rooms, and 0 anywhere in it"""
    return np.minimum(*[np.hypot(np.maximum(np.abs(X) - w, 0), np.maximum(np.abs(Z - (b + t) / 2) - (t - b) / 2, 0)) for w, b, t in ((2.7, 0, 4.5), (1.9, 4.5, 6.8))])


def noise(X, Z, size, seed):
    """soft random spots from about -1 to 1"""
    r = np.random.default_rng(seed).normal(size=(160, 160)); c = np.stack([(X + 4) / size, (Z + 2) / size]) % 159
    v = ndi.map_coordinates(ndi.gaussian_filter(r, .7, mode='wrap'), c, order=3, mode='wrap')
    return v / .45


def onto(V):
    """moves points that stand out from the front so they still show exactly where the plan of the front has them"""
    V = V.copy(); k = (K.FAR + V[:, 1]) / K.FAR; V[:, 0] *= k; V[:, 2] = K.EYE + (V[:, 2] - K.EYE) * k
    return V


def puff(s, lo, hi, dist, round_, high, paint, m='gloss', extra=None, back=.06, h=None):
    """inflated toy shape over part of the front. dist(X, Z) is the distance from its edge, above 0 inside.

    It rises 'high' over a rounded edge 'round_' wide. extra(X, Z) adds to its height. paint(X, Z, d) gives the colours"""
    h = h or (.02 if s.draft else .0085); g = K.Grid((lo[0], -high - .18, lo[1]), (hi[0], back, hi[1]), h); X, Z = g.X[:, 0], g.Z[:, 0]
    d = dist(X, Z).astype(np.float32); up = np.maximum(-(g.Y + (extra(X, Z).astype(np.float32)[:, None] if extra else 0)), 0)
    V, Q = K.C.nets((np.hypot(np.maximum(round_ - d, 0)[:, None], up * (round_ / high)) - round_).astype(np.float32), g)
    return s.obj(onto(V), Q, paint(V[:, 0], V[:, 2], dist(V[:, 0], V[:, 2])), m)


def front(x, z, y=0):
    """matrix for something on the front that shows at (x, z), standing y (below 0) out from it"""
    k = (K.FAR + y) / K.FAR
    return K.wall(x * k, K.EYE + (z - K.EYE) * k, y)


def porthole(s, A, r):
    """round window with a gold rim. Large ones get rivets and bars"""
    s.pipe_ring(r * 1.12, r * .24, GOLD, A @ K.at(0, 0, .02)); s.pipe_ring(r * .95, r * .1, '#a8660f', A @ K.at(0, 0, .02))
    glass = s.glow((.05, 1.25, 1.25), .08); s.turned([(r, 0), (r * .8, r * .14), (r * .4, r * .26), (0, r * .3)], '#ff9630', glass, A)
    s.levels.append((s.tint(glass, '#1c3766'), (1, 0, 0)))
    if r > .15:
        for i in range(8):
            a = i * math.pi / 4 + .39; s.rivets([(r * 1.12 * math.cos(a), r * 1.12 * math.sin(a), .02 + r * .2)], r * .1, '#fff0c0', n=(0, 0, 1), mw=A)
        s.box((0, 0, r * .3), (r * 1.9, r * .1, r * .1), GOLD, 'brass', .01, A); s.box((0, 0, r * .3), (r * .1, r * 1.9, r * .1), GOLD, 'brass', .01, A)


def tint(s, name, other):
    """gives a material a second colour. Calling the answer with 1 shows it, with 0 the object's own"""
    nt = s.MT[name].node_tree; v = nt.nodes['Principled BSDF'].inputs; m = nt.nodes.new('ShaderNodeMix'); m.data_type = 'RGBA'; own = nt.nodes['Attribute' if 'Attribute' in nt.nodes else 'Color Attribute'].outputs['Color']
    nt.links.new(own, m.inputs['A']); m.inputs['B'].default_value = (*K.hexc(other), 1); nt.links.new(m.outputs['Result'], v['Base Color']); nt.links.new(m.outputs['Result'], v['Emission Color'])
    return lambda k: setattr(m.inputs['Factor'], 'default_value', k)


K.Ship.tint = tint


def body(edge, X, Z, soft=.10):
    """distance from the edge of the painted body, above 0 inside it"""
    return K.smin(inside(edge, X, Z), around(X, Z) - .02, soft)


def swell(edge, X, Z):
    """how much further the body stands out in its wide parts, less its dents"""
    dents = sum(deep * np.exp(-((X - x) ** 2 + (Z - z) ** 2) / size ** 2) for x, z, size, deep in DENTS)
    return CROWN * K.sst(0, WIDE, body(edge, X, Z, .35)) - dents


def stuck(s, edge, x, z, spin=0, reach=.12, lift=0):
    """matrix for something stuck on the body at (x, z), lying along its curve. reach is about half its size"""
    def rise(x, z):
        a, b = np.array([x]), np.array([z]); d = float(body(edge, a, b)[0]); q = max(EDGE - d, 0) / EDGE
        return HIGH * math.sqrt(max(1 - q * q, 0)) + float(swell(edge, a, b)[0])
    e = reach * .7; gx, gz = [(rise(x + dx, z + dz) - rise(x - dx, z - dz)) / 2 / e for dx, dz in ((e, 0), (0, e))]; y = max(rise(x + a * e, z + b * e) - gx * a * e - gz * b * e for a in (-1, 0, 1) for b in (-1, 0, 1))
    p = front(x, z, -y - lift).translation
    return K.aim(p, K.Vector((-gx, -1, -gz))) @ K.turn(spin, 'Z')


def build(s):
    edge = closed(RIGHT + LEFT); skin = lambda X, Z: inside(edge, X, Z); seams = [2.25, 4.55]

    # the body: one inflated piece with seams, dents, chipped paint and a grubby bottom
    def paint(X, Z, d):
        out = skin(X, Z); c = K.mix(K.hexc(TEAL), K.hexc(DEEP_TEAL), K.sst(1.6, -.2, Z) * .7)
        c = K.mix(c, K.hexc('#17c0b4'), K.sst(4.4, 6.8, Z) * .6); stripe = K.sst(.010, -.006, np.abs(out - .2) - .03) * (Z > 4.62)
        c = K.mix(c, K.hexc(CREAM), stripe)
        for z in seams:
            c = K.mix(c, K.hexc('#064a55'), K.sst(.016, .006, np.abs(Z - z)) * .85)
        wear = noise(X, Z, .035, 3) * .6 + noise(X, Z, .12, 5) - K.sst(.0, .13, out) * 2.7; chip = K.sst(1.02, 1.12, wear); c = K.mix(c, K.hexc('#06535c'), K.sst(.86, .98, wear)); c = K.mix(c, K.hexc(PRIMER), chip)
        for x, z, size, _ in DENTS[:2]:        # scratches across the dents
            for i in (-1, 0, 1):
                a = (X - x) * .8 + (Z - z) * .6; b = -(X - x) * .6 + (Z - z) * .8 - i * .028 - .02 * noise(X, Z, .2, 11)
                c = K.mix(c, K.hexc(PRIMER), K.sst(.014, .002, np.abs(b)) * K.sst(size * (1.5 - .3 * abs(i)), size * .9, np.abs(a + i * .02)))
        return K.mix(c, K.hexc('#3a2a2a'), np.clip(noise(X, Z, .3, 8) * .16 + .12, 0, .3) * K.sst(1.2, -.1, Z))
    puff(s, (-3.12, -.2), (3.12, 7.08), lambda X, Z: body(edge, X, Z), EDGE, HIGH, paint, extra=lambda X, Z: swell(edge, X, Z))

    # floors and walls: one thick rounded frame round all five rooms
    puff(s, (-2.85, -.13), (2.85, 6.95), lambda X, Z: np.minimum(opening(X, Z), .075 - around(X, Z)), .045, .10, lambda X, Z, d: np.broadcast_to(K.hexc(CREAM), (len(X), 3)), h=.012 if s.draft else .007)

    # rivets along the outside edge, except where something else sits
    n = K.C.nrm(np.gradient(edge, axis=0)); q = edge + np.c_[-n[:, 1], n[:, 0]] * .062; q = q[:-20:len(q) // 118]; q = q[[not (z > 6.8 and abs(x) < 1.6) and all(abs(x - a) > .3 or abs(z - b) > c for a, b, c in SIDE) for x, z in q]]
    s.rivets([front(x, z, -.105).translation for x, z in q], .019, GOLD)

    # tail fin on the left
    fin = closed([(-2.60, 4.35), (-2.90, 4.75), (-3.05, 5.35), (-3.08, 6.1), (-3.05, 6.8), (-2.98, 7.02), (-2.82, 6.93), (-2.5, 6.45), (-2.2, 6.1), (-2.2, 5.2), (-2.35, 4.5)])
    o = puff(s, (-3.12, 4.25), (-2.1, 7.1), lambda X, Z: inside(fin, X, Z), .12, .09, lambda X, Z, d: K.mix(K.hexc(RED), K.hexc(CREAM), K.sst(.012, 0, np.abs(d - .13) - .022)), extra=lambda X, Z: .05 * K.sst(0, .2, inside(fin, X, Z)), back=.1); o.location.y = .14

    # engine on the left: a pod and a steel bell turned part way to the viewer, with a dark throat where the game puts its glow
    E = front(-2.86, 1.1, -.13) @ K.turn(-58, 'Y')
    s.turned([(0, -.09), (.26, -.09), (.295, -.07), (.31, -.035), (.295, 0), (.25, .02), (0, .02)], RED, 'gloss', E); s.pipe_ring(.31, .018, GOLD, E @ K.at(0, 0, -.035))
    s.turned([(.19, .0), (.20, .02), (.235, .05), (.275, .08), (.30, .10), (.305, .11), (.292, .118), (.262, .108), (.21, .07), (.15, .03), (0, .02)], [K.hexc(STEEL)] * 7 + [K.hexc(c) for c in ('#b8743e', '#5c3438', '#241a30', '#140f24')], 'steel', E)
    s.pipe_ring(.296, .018, GOLD, E @ K.at(0, 0, .11)); s.pipe_ring(.24, .014, '#8f98ad', E @ K.at(0, 0, .052), 'steel')
    s.pipe([(-2.87, -.17, 1.5), (-2.87, -.17, 2.02), (-2.87, -.17, 2.7)], .045, RED, 'gloss')
    s.pipe([(-2.87, -.15, .68), (-2.87, -.15, .12), (-2.45, -.12, -.03)], .04, GOLD, 'brass', trim=RED)

    # nose on the right: a rubber bumper and a headlight
    bump = closed([(2.79, .55), (2.92, .30), (3.04, .55), (3.06, 1.1), (3.04, 1.65), (2.92, 1.9), (2.79, 1.65), (2.77, 1.1)])
    puff(s, (2.7, .2), (3.12, 2.0), lambda X, Z: inside(bump, X, Z), .12, .2, lambda X, Z, d: K.mix(K.hexc(RED), K.hexc(CREAM), K.sst(.012, 0, np.abs((Z + X * .6 + 9) % .42 - .21) - .1)), back=0).location.y = -.1
    H = front(2.885, 2.72, -.13) @ K.turn(16, 'Y'); s.turned([(.12, -.06), (.165, .02), (.175, .06), (.165, .085), (.145, .08), (.14, .05), (0, .02)], STEEL, 'steel', H); s.pipe_ring(.158, .022, GOLD, H @ K.at(0, 0, .075))
    s.turned([(.14, .05), (.12, .10), (.07, .13), (0, .14)], '#fff1c4', s.glow((0, 1.7, 1.7), .1), H); s.pipe_ring(.075, .008, '#d9b25a', H @ K.at(0, 0, .128)); s.lamp(H @ K.Vector((0, 0, .5)), (0, 5, 5), K.WARM, .1)

    # shoulders and sides: portholes, patches, a mirror, and a dustbin lid for a dish
    porthole(s, stuck(s, edge, 2.31, 5.06, 0, .2), .22); porthole(s, stuck(s, edge, -2.31, 5.06, 0, .2), .22)
    for x, z in ((2.88, 3.95), (2.88, 3.5), (-2.88, 4.0), (-2.88, 3.1)):
        porthole(s, stuck(s, edge, x, z, 0, .09, -.01), .078)
    A = stuck(s, edge, -2.17, 5.80, -14, .17); s.panel(.36, .42, GOLD, A, 'gloss', .03, .05); s.rivets([A @ K.Vector((x * .13, z * .16, .03)) for x in (-1, 1) for z in (-1, 1)], .02, STEEL, 'steel')
    A = stuck(s, edge, 2.15, 6.05, 38, .16); s.panel(.52, .19, '#f3b58a', A, 'rubber', .022, .09); s.panel(.19, .185, '#ffd9b8', A @ K.at(0, 0, .02), 'cloth', .012, .02)
    s.rivets([A @ K.Vector((x, z, .02)) for x in (-.2, -.15, .15, .2) for z in (-.045, 0, .045)], .009, '#c98058', 'rubber')
    A = stuck(s, edge, -2.88, 3.55, 6, .05); s.panel(.2, .3, STEEL, A, 'steel', .025, .03); s.rivets([A @ K.Vector((x * .07, z * .115, .025)) for x in (-1, 1) for z in (-1, 0, 1)], .013, GOLD)
    s.pipe([(2.72, -.12, 4.72), (2.93, -.2, 4.86), (2.93, -.22, 5.1)], .03, STEEL, 'steel', bend=.08); A = front(2.95, 5.27, -.24) @ K.turn(-14, 'Y') @ K.turn(-6, 'Z')
    s.panel(.25, .36, RED, A @ K.at(0, 0, -.04), 'gloss', .08, .1, .03); s.panel(.18, .28, '#9fc4f2', A @ K.at(0, 0, .036), 'gloss', .012, .07, .003)
    D = K.at(2.68, .05, 6.62) @ K.turn(36, 'Y') @ K.turn(38, 'X'); s.rod((2.33, .06, 6.3), (2.62, .08, 6.56), .045, STEEL, 'steel')
    s.turned([(0, -.02), (.2, 0), (.30, .05), (.325, .075), (.315, .095), (.29, .08), (.2, .035), (.12, .03), (.10, .045), (0, .05)], '#b9c4dc', 'gloss', D); s.pipe_ring(.32, .02, '#e6ebf6', D @ K.at(0, 0, .085), 'steel')
    for r in (.17, .24):
        s.pipe_ring(r, .009, '#e6ecfa', D @ K.at(0, 0, .03 + (r - .17) * .4), 'silver')
    s.rod((0, 0, .04), (0, 0, .3), .014, STEEL, 'steel', mw=D); s.egg((0, 0, .32), .055, '#ffd23f', s.glow((.15, 1.6, 1.6)), D)

    # feet: two sprung pads, and a pile of books where the third one fell off
    for x in (-2.0, 0, 2.0):
        s.rod((x, .1, -.15), (x, .1, -.02), .13, RED, 'gloss', r2=.2, rnd=.03); s.rod((x, .1, -.26), (x, .1, -.1), .07, STEEL, 'steel')
    for x in (-2.0, 0):
        s.turned([(0, -.32), (.21, -.32), (.235, -.30), (.235, -.27), (.19, -.235), (.10, -.21), (0, -.205)], RED, 'gloss', K.at(x, .16, 0)); s.pipe_ring(.225, .014, GOLD, K.at(x, .16, -.285))
    for i, (c, w, x) in enumerate((('#7a45c8', .56, 2.02), ('#2f6fe0', .48, 1.97), ('#ffc23a', .52, 2.01))):
        z = -.322 + i * .056; R = K.turn((-4, 5, -2)[i], 'Z'); s.box((x, .16, z + .027), (w - .03, .28, .036), '#fff4dc', 'paper', .004, rot=R)
        for dz in (.006, .048):
            s.box((x, .16, z + dz), (w, .32, .011), c, 'enamel', .005, rot=R)
        s.box((x - w / 2 + .01, .16, z + .027), (.03, .32, .05), c, 'enamel', .012, rot=R)

    # name sign on the roof
    A = front(0, 6.985, -.2); s.panel(2.76, .29, GOLD, A @ K.at(0, 0, -.05), 'brass', .06, .13, .02); s.panel(2.68, .225, '#b3182a', A, 'gloss', .025, .1)
    s.label('THE CHUCKAWAY', .215, '#fff0c9', A @ K.at(0, -.002, .024), s.glow((.05, 1, 1)), deep=.012, gap=1.12)
    for x in (-1.22, -1.08, 1.08, 1.22):
        s.egg(A @ K.Vector((x, 0, .035)), .042, '#ffe2a0', s.glow((.05, 3, 3)))
    s.lamp(A @ K.Vector((0, .1, .7)), (0, 14, 14), K.WARM, .6)
    lights(s)


def lights(s):
    """the captain's six lights at the size of the ship. In the evening the warm ones are low and the edges stay bright"""
    k = 7.5 * 1.05 / K.C.PORTRAIT; mid = K.Vector((0, 0, 3.4))
    for p, to, e, col, size, dim in (
            ((-3.6, -6.2, 3.0), (0, -.3, .1), 520, (1, .91, .78), 1.4, 0), ((3.6, -7, .3), (0, 0, -.1), 130, (1, .86, .84), 4, .22), ((-.5, -6, -2.6), (0, 0, -.1), 70, (1, .74, .62), 4, .2),
            ((-4.0, 3.0, 1.8), (-.3, 0, -.1), 330, (.20, .68, 1), 2.0, .8), ((3.9, 3.7, 1.6), (.3, 0, -.1), 560, (.50, .32, 1), 2.2, .8), ((0, 3, 5), (0, 0, 1), 160, (.5, .6, 1), 3, .8), ((-3.6, -6.2, 3.0), (0, -.3, .1), 230, (.62, .74, 1), 1.6, 1)):
        on = 0 if dim == 1 else 1; e = e * k * k
        s.lamp(mid + K.Vector(p) * k, (e * dim, e * on, e * on), col, size * k, mid + K.Vector(to) * k)


def finish(a):
    """clears the room openings exactly, and draws the captain's dark outline round the ship"""
    n = a.shape[1]; L, R, B, T = K.ROOMS['hull'][:4]; px = n / (R - L); up = 3; h = a.shape[0]
    X, Z = np.meshgrid(L + (np.arange(n * up) + .5) / px / up, T - (np.arange(h * up) + .5) / px / up); d = opening(X, Z)
    clear = np.clip(d * px * up + .5, 0, 1).reshape(h, up, n, up).mean((1, 3)); im = K.develop(a, .16); im[..., 3] *= clear
    solid = ndi.binary_fill_holes(im[..., 3] > .5); far = ndi.distance_transform_edt(~solid); ink = np.clip(.02 * px - far + .5, 0, 1) * np.where(d[up // 2::up, up // 2::up] < 0, 0, 1)
    dark = np.dstack([np.broadcast_to(np.array([0x14, 0x1a, 0x30]) / 255, (h, n, 3)), ndi.gaussian_filter(ink, .5)]); out = K.C.over(im, dark); out[..., 3] *= clear
    for name, (l, r, b, t) in zip(('bridge', 'lounge', 'bathroom', 'engine', 'office'), OPEN):       # the openings, checked in numbers
        al = out[..., 3]; row, col = int((T - (b + t) / 2) * px), int(((l + r) / 2 - L) * px); y0, x0 = (T - t) * px, (l - L) * px; y1, x1 = (T - b) * px, (r - L) * px
        seen = [np.flatnonzero(al[row, col:] > .5)[0] + col, col - np.flatnonzero(al[row, col::-1] > .5)[0] + 1, np.flatnonzero(al[row:, col] > .5)[0] + row, row - np.flatnonzero(al[row::-1, col] > .5)[0] + 1]
        print('%s opening: hull covers right %.1f, left %.1f, bottom %.1f, top %.1f pixels of the room' % (name, x1 - seen[0], seen[1] - x0, y1 - seen[2], seen[3] - y0))
    print('ship cut off at the picture edges: %d pixels' % sum((e > .5).sum() for e in (solid[0], solid[-1], solid[:, 0], solid[:, -1])))
    return out


if __name__ == '__main__':
    K.run('hull', build, lights=False, finish=finish, levels='0,1')
