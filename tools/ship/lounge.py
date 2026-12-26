"""Draws the lounge of the crew's ship: a saggy sofa, a crate for a table, an old telly and plenty of empty wall.

How to run it is at the top of kit.py. Jokes to find: the captain's slippers (the thief wore slippers), his face on the
telly's wanted picture, a note where a painting hung, a lamp that lights an empty shelf, and a crate that is upside down.
"""
import math
import os

import bpy
import kit as K
import numpy as np
from kit import C, I4, at, hexc, sst, turn
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage as ndi

GOLD, CREAM, PLUM, NAVY = '#f2b93c', '#fff1d6', '#8b3a6c', '#1b2450'
GREEN, GREEN_LIGHT, GREEN_DARK = '#0f7434', '#1c9145', '#063d1b'
FAIRY = ('#ff3b30', '#ffc928', '#35d45e', '#2fa8ff', '#ff5fc0')


# ------------------------------------------------------------------ materials with a little texture
def textured(s, name, stretch, dark, bump, worn=0, colour_scale=1.0, **look):
    """a material whose colour is marked by stretched noise, with fine bumps and lighter, worn edges"""
    m = s.mat(name, **look); nt = m.node_tree; N, L = nt.nodes.new, nt.links.new; v = nt.nodes['Principled BSDF'].inputs
    paint = v['Base Color'].links[0].from_socket; tc, mp, ob, no = N('ShaderNodeTexCoord'), N('ShaderNodeMapping'), N('ShaderNodeObjectInfo'), N('ShaderNodeTexNoise')
    mul = N('ShaderNodeVectorMath'); mul.operation = 'SCALE'; mul.inputs[0].default_value = (37, 11, 23); L(ob.outputs['Random'], mul.inputs['Scale'])
    mp.inputs['Scale'].default_value = stretch; L(tc.outputs['Object'], mp.inputs['Vector']); L(mul.outputs[0], mp.inputs['Location']); L(mp.outputs[0], no.inputs['Vector'])
    no.inputs['Scale'].default_value = colour_scale; no.inputs['Detail'].default_value = 5; no.inputs['Distortion'].default_value = .6
    ramp = N('ShaderNodeMapRange'); L(no.outputs[0], ramp.inputs[0])
    for i, n in enumerate((.32, .66, dark, 1.08)):
        ramp.inputs[i + 1].default_value = n
    k = N('ShaderNodeVectorMath'); k.operation = 'SCALE'; L(paint, k.inputs[0]); L(ramp.outputs[0], k.inputs['Scale']); out = k.outputs[0]
    if worn:
        geo, r2, mx = N('ShaderNodeNewGeometry'), N('ShaderNodeMapRange'), N('ShaderNodeMix'); mx.data_type = 'RGBA'
        L(geo.outputs['Pointiness'], r2.inputs[0]); r2.inputs[1].default_value = .515; r2.inputs[2].default_value = .58; r2.inputs[4].default_value = worn
        L(r2.outputs[0], mx.inputs[0]); L(out, mx.inputs[6]); mx.inputs[7].default_value = (1, .80, .50, 1); out = mx.outputs[2]
    L(out, v['Base Color'])
    if bump:
        fine, b = N('ShaderNodeTexNoise'), N('ShaderNodeBump'); fine.inputs['Scale'].default_value = bump[0]; L(mp.outputs[0] if bump[2] else tc.outputs['Object'], fine.inputs['Vector'])
        L(fine.outputs[0], b.inputs['Height']); b.inputs['Strength'].default_value = bump[1]; b.inputs['Distance'].default_value = .01; L(b.outputs[0], v['Normal'])
    return m


def paint(o, col):
    """gives every point of an object its own colour"""
    o.data.color_attributes['Col'].data.foreach_set('color', np.c_[np.clip(col, 0, 1), np.ones(len(col))].astype(np.float32).ravel())
    return o


def choose(lamp, *objects, only=False):
    """keeps a lamp's light off some objects, or with only=True lights nothing else"""
    c = bpy.data.collections.new('chosen'); lamp.light_linking.receiver_collection = c
    for i, o in enumerate(objects):
        c.objects.link(o); c.collection_objects[i].light_linking.link_state = 'INCLUDE' if only else 'EXCLUDE'


# ------------------------------------------------------------------ laying things on sculpted shapes
def way(g, v, p):
    e = g.h * 1.5
    return C.nrm(np.stack([g.at(v, p + np.eye(3)[k] * e) - g.at(v, p - np.eye(3)[k] * e) for k in range(3)], -1))


def snap(g, v, P, lift=0.):
    """moves points onto the surface of a field"""
    P = np.array(P, float)
    for _ in range(12):
        P = P - (g.at(v, P) - lift)[:, None] * way(g, v, P) * .8
    return P


def cast(g, v, P, d, far=1.2, n=260):
    """where lines from P along d first meet a field"""
    t = np.linspace(0, far, n); Q = P[:, None] + d[:, None] * t[None, :, None]; val = g.at(v, Q.reshape(-1, 3)).reshape(len(P), n)
    i = np.clip(np.argmax(val < 0, 1), 1, n - 1); r = np.arange(len(P)); a, b = val[r, i - 1], val[r, i]
    return P + d * (t[i - 1] + (t[1] - t[0]) * np.clip(a / (a - b + 1e-9), 0, 1))[:, None]


def cover(s, g, v, P, shape, col, m, mw, thick):
    """cloth laid on a field. P is a grid of points on it, and its edges are rounded down onto the surface"""
    n, k = shape; e = np.minimum.outer(np.minimum(np.arange(n), np.arange(n)[::-1]), np.full(k, 1e9)); f = np.minimum.outer(np.full(n, 1e9), np.minimum(np.arange(k), np.arange(k)[::-1]))
    edge = np.minimum(e, f).ravel(); up = np.sqrt(1 - (1 - np.clip(edge / 3, 0, 1)) ** 2) * (thick + .008) - .008
    V = P + way(g, v, P) * up[:, None]; q = C.gridq(n, k, False); a, b, c = V[q[0][0]], V[q[0][1]], V[q[0][3]]
    if np.cross(b - a, c - a) @ way(g, v, a[None])[0] < 0:
        q = q[:, ::-1]
    return s.obj(V, q, col, m, mw)


def stitches(s, g, v, P, col, mw, long=.034, gap=.052, r=.0065, across=False):
    """big hand stitches along a path that lies on a field"""
    d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]
    for a in np.arange(gap / 2, d[-1] - gap / 4, gap):
        at_ = lambda q: np.array([np.interp(q, d, P[:, i]) for i in range(3)])
        c = at_(a); t = C.nrm(at_(a + .01) - at_(a - .01)); N = way(g, v, c[None])[0]; t = np.cross(N, t) if across else t
        Q = c + np.linspace(-.5, .5, 9)[:, None] * t * long + N * (np.cos(np.linspace(-math.pi / 2, math.pi / 2, 9)) * r * 1.7 - r * .4)[:, None]
        s.sweep(Q, r, r, 'cloth', hexc(col), seg=10, face=tuple(N), mw=mw)


def patch(s, g, v, x, z, w, h, col, mw, lean=0, thread=CREAM):
    """a patch sewn on the front of something, checked like a tea towel when col is a pair of colours"""
    n = int(w / .005); k = int(h / .005); u, t = np.meshgrid(np.linspace(-.5, .5, n), np.linspace(-.5, .5, k), indexing='ij'); a = math.radians(lean)
    X = x + u * w * math.cos(a) - t * h * math.sin(a); Z = z + u * w * math.sin(a) + t * h * math.cos(a); P, _ = g.front(v, X.ravel(), Z.ravel())
    if isinstance(col, tuple):
        sq = ((u * w / .042) % 1 < .5).astype(float) + ((t * h / .042) % 1 < .5); c = C.mix(hexc(col[0]), hexc(col[1]), sq.ravel() / 2)
    else:
        c = np.tile(hexc(col), (n * k, 1))
    cover(s, g, v, P, (n, k), c, 'weave', mw, .009); q = P.reshape(n, k, 3); i = 2
    for line in (q[:, i], q[:, -1 - i], q[i], q[-1 - i]):
        stitches(s, g, v, line, thread, mw, across=True)


# ------------------------------------------------------------------ furniture
def beam(s, c, size, col, mw=I4, m='plank', r=.014, rot=I4):
    """wooden bar with its grain running along the longest side"""
    i = int(np.argmax(size)); R = [I4, turn(90, 'Z'), turn(90, 'Y')][i]; q = [size, (size[1], size[0], size[2]), (size[2], size[1], size[0])][i]
    return s.box((0, 0, 0), q, col, m, r, mw @ at(*c) @ rot @ R)


def crate(s, mw, w, d, h, seed=0):
    """the game's junk crate, a bit battered. It stands on z = 0 of its matrix"""
    rnd = np.random.default_rng(seed); light, main, deep = '#ee9736', '#dd7d24', '#a9541a'; p = .075
    tone = lambda c: '#%02x%02x%02x' % tuple(int(np.clip(int(c[i:i + 2], 16) * k, 0, 255)) for k in [rnd.uniform(.88, 1.1)] for i in (1, 3, 5))
    s.box((0, 0, h / 2), (w - .07, d - .07, h - .07), '#4a2008', 'wood', .01, mw)
    n = max(3, round(h / .13)); a = (h - .03) / n
    for i in range(n):
        for y in (-1, 1):
            beam(s, (rnd.uniform(-.004, .004), y * (d / 2 - .03), .015 + a * (i + .5)), (w - .05, .03, a - .016), tone(deep), mw, rot=turn(rnd.uniform(-.7, .7), 'Y'))
        for x in (-1, 1):
            beam(s, (x * (w / 2 - .03), 0, .015 + a * (i + .5)), (.03, d - .05, a - .016), tone(deep), mw)
    n = max(3, round(d / .12)); a = d / n
    for i in range(n):
        beam(s, (rnd.uniform(-.006, .006), -d / 2 + a * (i + .5), h - .012), (w - .02, a - .012, .03), tone(main), mw, rot=turn(rnd.uniform(-.8, .8), 'X'))
    for x in (-1, 1):
        for y in (-1, 1):
            beam(s, (x * (w / 2 - p / 2), y * (d / 2 - .022), h / 2 - .004), (p, .05, h - .008), tone(light), mw)
    for z in (p / 2 + .006, h - p / 2 - .03):
        beam(s, (0, -d / 2 + .01, z), (w - 2 * p - .01, .045, p), tone(light), mw)
    s.rivets([(x * (w / 2 - p / 2), -d / 2 - .003, z) for x in (-1, 1) for z in (.045, h - .06)], .013, '#c9cede', 'steel', mw=mw)


def sofa(s, mw):
    """saggy green sofa in the shape of the game's, on a 1.8 m wide space of its own with its front at y = -.4"""
    g = K.Grid((-.98, -.52, .02), (.98, .5, 1.04), .02 if s.draft else .0085); rnd = np.random.default_rng(4); parts = []
    k = .05 / g.h
    lump = ndi.gaussian_filter(rnd.standard_normal(g.X.shape).astype(np.float32), k) * k ** 1.5 * .017; g.Z = g.Z + .095 * np.cos(np.clip(g.X / .8, -1, 1) * math.pi / 2) ** 2         # the middle hangs down
    X, Y, Z = g.X, g.Y, g.Z

    def add(v, col, shade, m='sofa'):
        v = v + lump; parts.append(v); V, Q = K.C.nets(v, g); cav = K.C.cavity(v, g, V); c = C.mix(hexc(col), hexc(shade), np.clip(-cav * .8, 0, .75))
        s.obj(V, Q, C.mix(c, hexc('#a9d98a'), np.clip(cav * .6 - .12, 0, .28)), m, mw)
        return v
    add(g.box((0, .03, .20), (.76, .35, .10), .05), GREEN, GREEN_DARK)
    hump = .035 * np.cos(np.clip((np.abs(X) - .36) / .4, -1, 1) * math.pi / 2)
    keep = g.Z; g.Z = Z - hump; add(g.box((0, .33, .56), (.80, .11, .36), .10), GREEN, GREEN_DARK); g.Z = keep
    cushions = []
    for x, tilt, low in ((-.345, -2.5, 0), (.345, 5, -.035)):
        q = (X - x) * math.cos(math.radians(tilt)) + (Z - .62) * math.sin(math.radians(tilt)); w = (Z - .62 - low) * math.cos(math.radians(tilt)) - (X - x) * math.sin(math.radians(tilt)); d = Y - .14 - w * .20
        puff = np.clip(1 - (q / .36) ** 2, 0, 1) * np.clip(1 - (w / .27) ** 2, 0, 1); f = [np.abs(q) - .335 + .08, np.abs(d) - .05 + .04 - .055 * puff, np.abs(w) - .235 + .08]
        v = np.sqrt(sum(np.maximum(a + (.04 if i == 1 else 0), 0) ** 2 for i, a in enumerate(f))) - .08; rr = np.hypot(q, w); an = np.arctan2(w, q)
        v = v + .055 * np.exp(-(rr / .045) ** 2) + .010 * np.cos(an * 6 + x * 9) * np.exp(-((rr - .09) / .06) ** 2); v = np.where(Y < .3, v, np.maximum(v, .02)); cushions.append((x, tilt, low, add(v, GREEN_LIGHT, GREEN_DARK)))
    seats = []
    for x, tilt, deep in ((-.345, 2.5, .022), (.345, -4, .075)):
        z = Z - .365 + (X - x) * math.sin(math.radians(tilt)); dent = np.exp(-(((X - x) / .2) ** 2 + ((Y + .08) / .19) ** 2)) * deep; puff = np.clip(1 - ((X - x) / .36) ** 2, 0, 1) * np.clip(1 - ((Y + .1) / .36) ** 2, 0, 1)
        f = [np.abs(X - x) - .338 + .075, np.abs(Y + .11) - .31 + .075 - .02 * np.clip(1 - ((X - x) / .34) ** 2, 0, 1), np.abs(z + dent * (z > -.03)) - .02 - .03 * puff]
        seats.append((x, add(np.sqrt(sum(np.maximum(a, 0) ** 2 for a in f)) - .07, GREEN_LIGHT, GREEN_DARK)))
    g.Z = Z - .095 * np.cos(np.clip(X / .8, -1, 1) * math.pi / 2) ** 2; arms = []
    for x in (-.80, .80):
        v = K.smin(g.cap((x, -.6, .59), (x, .36, .59), .135), g.box((x * .985, .0, .32), (.105, .37, .28), .06), .05); v = K.smax(v, -(Y + .37), .05) + .005 * np.cos(np.arctan2(Z - .59, X - x) * 14) * np.exp(-((Y + .27) / .07) ** 2) * (Z > .46); arms.append((x, add(v, GREEN, GREEN_DARK)))
    g.Z = keep; whole = np.minimum.reduce(parts)

    # Piping, buttons and the round faces of the arms.
    t = np.linspace(0, 2 * math.pi, 160); sq = lambda c, k=.42: np.sign(c) * np.abs(c) ** k
    for x, tilt, low, v in cushions:
        a = math.radians(tilt); q, w = .33 * sq(np.cos(t)), .235 * sq(np.sin(t)); P = snap(g, v, np.c_[x + q * math.cos(a) - w * math.sin(a), .055 + .17 * w, .60 + low + w * math.cos(a) + q * math.sin(a)], .003); s.sweep(P, .011, .011, 'sofa', hexc(GREEN_DARK), seg=12, face=(.1, -1, .2), mw=mw)
        p, _ = g.front(v, x, .60 + low, .006); s.egg(p[0], (.030, .016, .030), GOLD, 'velvet', mw)
    for x, v in seats:
        a = np.linspace(-1, 1, 70); P = snap(g, v, np.c_[x + a * .33, np.full(70, -.40) + .06 * np.abs(a) ** 8, np.full(70, .375)], .003); s.sweep(P, .011, .011, 'sofa', hexc(GREEN_DARK), seg=12, face=(0, -.3, 1), mw=mw)
    for x, v in arms:
        F = mw @ at(x, -.368, .59) @ turn(90, 'X'); s.turned([(.105, -.01), (.105, .010), (.092, .020), (.05, .024), (.012, .018), (0, .018)], GREEN_LIGHT, 'sofa', F); s.pipe_ring(.108, .010, GREEN_DARK, F @ at(0, 0, .008), 'sofa')
        s.turned([(.026, .010), (.026, .024), (.018, .031), (0, .033)], GOLD, 'brass', F)

    # Repairs: a checked patch, a plain one, and a sticking plaster.
    patch(s, g, cushions[0][3], -.18, .53, .19, .17, ('#ffd23f', '#e8452f'), mw, 8)
    patch(s, g, arms[0][1], -.80, .27, .13, .15, '#ef6d2c', mw, -7, NAVY)
    for lean in (38, -40):
        a = math.radians(lean); u, k = np.meshgrid(np.linspace(-.5, .5, 44), np.linspace(-.5, .5, 12), indexing='ij'); X1 = .155 + u * .15 * math.cos(a) - k * .055 * math.sin(a); Z1 = .47 + u * .15 * math.sin(a) + k * .055 * math.cos(a)
        P, _ = g.front(cushions[1][3], X1.ravel(), Z1.ravel()); cover(s, g, cushions[1][3], P, (44, 12), np.where((np.abs(u) < .16).ravel()[:, None], hexc('#ffe2c0'), hexc('#f0a878')), 'cloth', mw, .008 if lean > 0 else .014)

    # A spring has had enough, and some stuffing came with it.
    p = cast(g, whole, np.array([[.40, -.27, .8]]), np.array([[0, 0, -1.]]))[0]
    for i in range(9):
        a = i * 2.4; r = .028 + .022 * (i % 3) / 2; s.egg(p + (math.cos(a) * r * 1.9, math.sin(a) * r * 1.5, .004), (.036, .030, .024), '#fff3dc', 'weave', mw)
    a = np.linspace(0, 2 * math.pi * 3.4, 260); k = a / a[-1]; R = .060 - .014 * k; E = p + (R[-1] * math.cos(a[-1]) + .05, R[-1] * math.sin(a[-1]) - .01, .21); s.egg(E, .0135, '#dfe6f5', 'chrome', mw)
    s.sweep(np.c_[p[0] + R * np.cos(a) + .05 * k ** 2, p[1] + R * np.sin(a) - .01 * k, p[2] - .01 + .22 * k], .0125, .0125, 'chrome', hexc('#dfe6f5'), seg=12, face=(.02, .03, 1), mw=mw)

    # A crocheted blanket over the back.
    n, k = (90, 110) if s.draft else (190, 230); x = np.linspace(.10, .60, n); f = np.radians(np.linspace(118, -58, 150)); O = np.array([(q, .30, .70) for q in x]); d = np.stack([0 * f, np.cos(f), -np.sin(f)], -1)
    P = cast(g, whole, (O[:, None] - d[None] * .7).reshape(-1, 3), np.tile(d, (n, 1)), .75).reshape(n, 150, 3); P = ndi.gaussian_filter(P, (1.5, 3, 0), mode='nearest'); out = np.zeros((n, k, 3)); long = .47
    for i in range(n):
        q = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P[i], axis=0), axis=1))]; e = np.linspace(0, min(long + .012 * math.sin(i / n * 19), q[-1]), k); out[i] = np.stack([np.interp(e, q, P[i, :, j]) for j in range(3)], -1)
    u, w = np.meshgrid(np.linspace(0, .5, n) / .125, np.linspace(0, long, k) / .125, indexing='ij'); r = np.maximum(np.abs(u % 1 - .5), np.abs(w % 1 - .5)) * 2; j = (u.astype(int) + 2 * w.astype(int)) % 4
    c = np.array([hexc(q) for q in ('#ff6f91', '#ffc845', '#38b6c9', '#ff7a3a')])[j]; c = np.where((r < .80)[..., None], c, hexc('#28255e')); c = np.where((r < .40)[..., None], hexc('#fff0d8'), c); c = np.where((r < .2)[..., None], hexc('#d6336c'), c)
    cover(s, g, whole, out.reshape(-1, 3), (n, k), c.reshape(-1, 3), 'crochet', mw, .020)
    for i in range(3, n - 2, max(1, n // 21)):
        q = out[i, -1]; e = np.linspace(0, 1, 8)[:, None]; s.sweep(q + e * (.006 * math.sin(i), -.006, -.055) + (0, -.012, .006), .008, .008, 'weave', hexc('#fff0d8'), seg=8, mw=mw)

    # A cushion with a star on it, in the corner that is least worn.
    q = K.Grid((-.2, -.13, -.2), (.2, .13, .2), .012 if s.draft else .006); a, b = np.abs(q.X) / .16, np.abs(q.Z) / .16; far = np.sqrt(np.clip(1 - a ** 3.2, 0, 1) * np.clip(1 - b ** 3.2, 0, 1)); v = np.maximum(np.abs(q.Y) - .012 - .062 * far, np.maximum(a, b) * .16 - .16 - .006 * np.cos(a * b * 3)) * .8
    A = mw @ at(-.565, -.045, .60) @ turn(9, 'Y') @ turn(-20, 'X') @ turn(14, 'Z'); s.sculpt(ndi.gaussian_filter(v, .8), q, hexc('#e8352b'), 'weave', A, hexc('#8c1220')); s.plate(K.star(.085, .52), GOLD, A @ at(0, -.062, 0) @ turn(90, 'X'), 'velvet', .016, .007)
    for x in (-1, 1):
        for z in (-1, 1):
            s.egg((x * .163, 0, z * .163), .022, GOLD, 'velvet', A)

    # The left cushion squeaks, so it wears a warning. Three short feet, and books for the fourth.
    T = mw @ at(-.30, -.435, .335) @ turn(5, 'Y') @ turn(78, 'X'); s.panel(.235, .088, CREAM, T, 'paper', .008, .012, .003); s.label('SQUEAKS', .062, '#c2261c', T @ at(0, 0, .009), 'ink', deep=.002, width=.2)
    for x, y in ((.72, -.28), (-.72, .3), (.72, .3)):
        s.turned([(.036, -.07), (.036, -.05), (.055, .05), (.055, .13)], '#5b2c12', 'gloss', mw @ at(x, y, 0))
    for i, (c, w, a) in enumerate((('#2f6fd0', .25, 6), ('#ffc93c', .22, -9), ('#d8443a', .235, 3))):
        B = mw @ at(-.73, -.27, -.05 + i * .047) @ turn(a, 'Z'); s.box((0, 0, 0), (w, .19, .043), c, 'enamel', .008, B); s.box((.004, -.002, 0), (w - .008, .182, .028), '#fff4dc', 'paper', .003, B @ at(.006, -.006, 0))


def telly_picture():
    """what is on: the wanted man, drawn by a robot. Returns colours, rows from the top"""
    w, h = 880, 660; im = Image.new('RGB', (w, h), '#39c6f0'); d = ImageDraw.Draw(im); font = lambda n: ImageFont.truetype(os.path.join(K.ROOT, K.FONTS['lilita']), n)
    for i in range(24):
        a, b = i * math.pi / 12, (i + .5) * math.pi / 12; d.polygon([(440, 290), (440 + 900 * math.cos(a), 290 + 900 * math.sin(a)), (440 + 900 * math.cos(b), 290 + 900 * math.sin(b))], fill='#7fe2fb')
    ink = '#17103f'; d.ellipse((320, 120, 560, 440), fill=ink); d.rounded_rectangle((220, 420, 660, 700), 110, fill=ink); d.ellipse((262, 60, 618, 210), fill=ink); d.rounded_rectangle((322, 160, 558, 225), 20, fill='#ffc93c'); d.ellipse((410, 85, 470, 145), fill='#ffc93c')
    for x in (-1, 1):       # the moustache gives him away
        P = C.spline([(440, 330), (440 + x * 80, 322), (440 + x * 160, 356), (440 + x * 222, 322), (440 + x * 214, 262), (440 + x * 176, 270)], 160)
        for i, (a, b) in enumerate(P):
            r = np.interp(i / 159, [0, .3, .7, 1], [26, 40, 20, 9]); d.ellipse((a - r, b - r, a + r, b + r), fill='#ff9a2e')
        d.ellipse((440 + x * 52 - 25, 238, 440 + x * 52 + 25, 284), fill='#ffffff')
    d.rectangle((0, 500, w, h), fill='#e4261d'); d.text((440, 572), 'WANTED', font=font(150), fill='#ffffff', anchor='mm')
    a = ndi.gaussian_filter(np.asarray(im, float) / 255, (1.5, 1.5, 0)); a = np.where(a <= .04045, a / 12.92, ((a + .055) / 1.055) ** 2.4)
    return a * (1 - .22 * (np.sin(np.arange(h) / h * 2 * math.pi * 44) > .3))[:, None, None]


def telly(s, mw, floor):
    """small round-cornered telly, .72 m wide, standing on z = 0 and facing -Y"""
    g = K.Grid((-.42, -.3, -.02), (.42, .28, .62), .016 if s.draft else .007); X, Y, Z = g.X, g.Y, g.Z; sx, sz, sw, sh = -.085, .295, .225, .175
    k = np.clip((Y + .05) / .3, 0, 1) * .10; g.X = X * (1 + k * 1.4); v = g.box((0, .0, .295), (.36, .22, .255), .085); g.X = X       # narrower at the back
    hole = np.sqrt(np.maximum(np.abs(X - sx) - sw + .06, 0) ** 2 + np.maximum(np.abs(Z - sz) - sh + .06, 0) ** 2) - .085; v = K.smin(v, K.smax(np.abs(hole) - .016, np.abs(Y + .205) - .03, .02), .02); v = K.smax(v, -np.maximum(hole + .008, Y + .165), .012)
    V, Q = C.nets(v, g); c = C.cavity(v, g, V); s.obj(V, Q, C.mix(C.mix(hexc('#00aeb4'), hexc('#043c48'), np.clip(-c * .8, 0, .7)), hexc('#c9f2e2'), np.clip(c * .9 - .75, 0, .35)), 'enamel', mw)
    n, k = (200, 150) if s.draft else (420, 320); u, w = np.meshgrid(np.linspace(-1, 1, n), np.linspace(-1, 1, k), indexing='ij'); f = .30; x = u * np.sqrt(1 - f * w * w / 2); z = w * np.sqrt(1 - f * u * u / 2); y = -.150 - .050 * (1 - .5 * x * x - .5 * z * z)
    P = np.stack([sx + x * (sw + .02), y, sz + z * (sh + .02)], -1).reshape(-1, 3); q = C.gridq(n, k, False); pic = telly_picture(); h1, w1 = pic.shape[:2]
    c = np.stack([ndi.map_coordinates(pic[..., i], [((1 - w) / 2 * (h1 - 1) * 1.04 - h1 * .02).ravel(), ((u + 1) / 2 * (w1 - 1) * 1.04 - w1 * .02).ravel()], order=1, mode='nearest') for i in range(3)], -1)
    c = c * (1 - .35 * (np.maximum(np.abs(u), np.abs(w)) ** 6).ravel())[:, None]; s.show(s.obj(P, q, hexc('#141a33'), 'gloss', mw), (0, 1)); s.show(s.obj(P, q, c, s.glow((0, 0, 1.15), .2, .1), mw), (2,))
    top = mw @ K.Vector((sx - .10, -.50, sz + .20))       # the picture's light, clear of its own crate. The brown floor needs a lot more blue than the table and sofa do
    choose(s.lamp(top, (0, 0, 54), (0, .16, 1), .5, mw @ K.Vector((-.05, -1.1, -.5)), 110), floor, only=True); s.lamp(top, (0, 0, 4), (.25, .65, 1), .5, mw @ K.Vector((-.79, -.66, -.4)), 115)

    # Two knobs, one of them a bottle top, and slots for the sound.
    for z, col, m in ((.43, '#e8372c', 'gloss'), (.32, '#d9dde8', 'steel')):
        A = mw @ at(.262, -.218, z) @ turn(90, 'X')
        if m == 'gloss':
            s.turned([(.042, 0), (.042, .012), (.034, .03), (.030, .046), (0, .048)], col, m, A); s.box((0, .016, .05), (.008, .026, .006), CREAM, 'enamel', .002, A)
        else:
            s.lathe([(.040, 0), (.038, .012), (.030, .022), (0, .024)], m, hexc(col), A, 84, (21, .07)); s.label('C', .035, '#c2261c', A @ at(0, 0, .024), 'ink', deep=.002)
    for i in range(4):
        s.rod((.225, -.219, .14 + i * .034), (.30, -.219, .14 + i * .034), .0075, '#07383f', 'rubber', mw=mw, rnd=.006)
    for x in (-.25, .25):
        s.rod((x, -.12, -.03), (x, -.12, .06), .022, '#5b2c12', 'gloss', r2=.035, mw=mw)
    T = mw @ at(.26, -.225, .515) @ turn(28, 'Z') @ turn(66, 'X'); s.panel(.17, .05, '#8b93a8', T, 'silver', .004, .006, .001)      # sticky tape

    # The aerial is a coat hanger, and a sock helps the picture.
    A = mw @ at(-.02, .06, .55) @ turn(-13, 'Y'); s.turned([(.07, 0), (.065, .02), (.03, .035), (.016, .05), (0, .05)], '#5b2c12', 'gloss', A); s.rod((0, 0, .03), (0, 0, .13), .010, '#d9dde8', 'chrome', mw=A)
    P = np.array([(-.215, 0, .125), (-.16, 0, .165), (0, 0, .262), (.16, 0, .165), (.215, 0, .125), (.18, 0, .118), (0, 0, .125), (-.18, 0, .118), (-.215, 0, .125)]); P = np.concatenate([np.linspace(P[i], P[i + 1], 14, endpoint=False) for i in range(8)] + [P[-1:]])
    P = np.c_[ndi.gaussian_filter1d(P[:, 0], 1.6), P[:, 1], ndi.gaussian_filter1d(P[:, 2], 1.6)]; s.sweep(P, .0095, .0095, 'chrome', hexc('#dfe6f5'), seg=12, face=(0, 1, 0), mw=A)
    a = np.linspace(-.5, 1.18, 40) * math.pi; s.sweep(np.c_[-.040 * np.cos(a) * 1, 0 * a, .335 + .040 * np.sin(a)], .0095, .0095, 'chrome', hexc('#dfe6f5'), seg=12, face=(0, 1, 0), mw=A); s.rod((0, 0, .25), (0, 0, .30), .0095, '#dfe6f5', 'chrome', mw=A)
    P = C.spline([(.135, -.012, .185), (.138, -.022, .10), (.135, -.022, .02), (.150, -.024, -.045), (.200, -.03, -.072), (.248, -.032, -.075)], 120, 2); t = np.linspace(0, 1, 120); wide = np.interp(t, [0, .06, .55, .72, .93, .98, 1], [.036, .041, .040, .046, .036, .022, .004])
    j = (t * 11).astype(int); c = np.where((j % 2 == 0)[:, None], hexc('#ff4a3d'), hexc('#fff6e6')); c = np.where(((t > .9) | (t < .08))[:, None], hexc('#2f7de0'), c); paint(s.sweep(P, wide, wide * .55, 'weave', hexc('#ffffff'), seg=24, mw=A), np.repeat(c, 24, 0))


def slippers(s, x, y):
    """the captain's red slippers. The thief wore slippers too"""
    for dx, dy, a, lie in ((-.095, .0, 14, 0), (.10, -.055, -24, 0)):
        g = K.Grid((-.11, -.2, -.02), (.11, .2, .17), .011 if s.draft else .005); A = at(x + dx, y + dy, s.B + .024) @ turn(a, 'Z')
        v = K.smin(g.ell((0, -.055, .045), (.074, .115, .070)), g.ell((0, .055, .030), (.064, .115, .055)), .05); v = K.smax(v, -(g.Z - .004), .012); v = K.smax(v, -g.ell((0, .065, .085), (.048, .112, .070)), .012)
        s.sculpt(v, g, hexc('#e02a2a'), 'velvet', A, hexc('#7c0d18')); s.sculpt(K.smin(g.ell((0, -.06, 0), (.080, .120, .016)), g.ell((0, .055, 0), (.070, .120, .016)), .04), g, hexc('#5b2c12'), 'rubber', A)
        t = np.linspace(0, 2 * math.pi, 90); P = snap(g, v, np.c_[.056 * np.cos(t), .055 + .115 * np.sin(t), .075 - .012 * np.sin(t)], .004); s.sweep(P, .010, .010, 'gold', hexc('#8a5608'), hexc('#ffcf55'), seg=16, lobes=3, amp=.3, twist=70, face=(0, 0, 1), mw=A)
        for q in (-1, 1):
            R = C.spline([(0, -.085), (q * .022, -.094), (q * .044, -.080), (q * .060, -.058), (q * .052, -.040)], 40); P = cast(g, v, np.c_[R[:, 0], R[:, 1], np.full(40, .16)], np.tile((0, 0, -1.), (40, 1)), .2); w = np.interp(np.linspace(0, 1, 40), [0, .35, .8, 1], [.012, .018, .009, .004]); s.sweep(P + (0, 0, .003), w, w * .7, 'gold', hexc('#ffc93c'), seg=12, face=(0, 0, 1), mw=A)


def rug(s, x, y):
    """round rug of plaited rope, with one end coming loose"""
    ring = ['#ffc845', '#e8452f', '#fff0d8', '#2aa0b8', '#fff0d8', '#e8452f', '#ffc845', '#2aa0b8', '#fff0d8', '#e8452f']; r0 = .056
    s.rod((x, y, s.B), (x, y, s.B + .016), r0 * 10.2, '#7c3324', 'weave', rnd=.006, seg=90); s.egg((x, y, s.B + .016), (.036, .036, .022), '#e8452f', 'weave')
    for i, c in enumerate(ring):
        R = r0 * (i + .82); n = int(R * (260 if s.draft else 620)); t = np.linspace(0, 2 * math.pi, n); wob = 1 + .010 * np.sin(t * 3 + i * .3) + .006 * np.sin(t * 7)
        P = np.c_[x + R * wob * np.cos(t), y + R * wob * np.sin(t), s.B + .020 + .003 * np.sin(t * 5 + i)]; s.sweep(P, .030, .019, 'weave', hexc(c) * .45, hexc(c), seg=20 if s.draft else 30, lobes=3, amp=.22, twist=R * 190, face=(0, 0, 1))
    P = C.spline([(x + .47, y - .335, s.B + .02), (x + .53, y - .34, s.B + .02), (x + .60, y - .37, s.B + .018), (x + .66, y - .33, s.B + .018), (x + .70, y - .36, s.B + .018)], 90)
    w = np.interp(np.linspace(0, 1, 90), [0, .85, 1], [1, 1, .45]); s.sweep(P, .024 * w, .016 * w, 'weave', hexc(ring[-1]) * .45, hexc(ring[-1]), seg=20, lobes=3, amp=.22, twist=40, face=(0, 0, 1))
    s.sweep(P[74:83], .023, .018, 'weave', hexc(GOLD), seg=20, face=(0, 0, 1)); e = np.linspace(0, 1, 12)[:, None]      # tied with string, and frayed past it
    for i, a in enumerate((-78, -50, -24, 2, 30)):
        d, b = [np.array((math.cos(math.radians(q)), math.sin(math.radians(q)), 0)) for q in (-34, a)]; s.sweep(P[84] + e * d * .055 + e ** 2 * b * .045 + (0, 0, .002 * (i % 2)) - e * (0, 0, .008), .0085 - .006 * e[:, 0], .0085 - .006 * e[:, 0], 'weave', hexc(('#ff6a50', ring[-1])[i % 2]), seg=10, face=(0, 0, 1))


def table_things(s, mw):
    """on the crate: a mug the captain bought himself, popcorn, and the telly's remote"""
    A = mw @ at(-.17, -.03, 0); s.turned([(.050, 0), (.058, .006), (.062, .03), (.064, .15), (.060, .156), (.055, .15), (.053, .03), (0, .025)], '#2f6fd0', 'gloss', A); s.rod((0, 0, .12), (0, 0, .128), .054, '#5a2a10', 'gloss', mw=A)
    k = np.linspace(0, 1, 90); w = .004 + .024 * np.sin(k ** .7 * math.pi) ** .8       # steam, once the ship can boil a kettle
    s.show(s.sweep(np.c_[.034 * np.sin(k * 7.5) * k, 0 * k, .150 + .26 * k], w, w * .7, 'steam', hexc('#ffffff'), seg=24, mw=A), (2,)).visible_shadow = False
    a = np.linspace(-1.35, 1.35, 40); s.sweep(np.c_[-.060 - .046 * np.cos(a), 0 * a, .08 + .045 * np.sin(a)], .011, .011, 'gloss', hexc('#2f6fd0'), seg=14, face=(0, 1, 0), mw=A)
    s.label('BEST\nCAPTAIN', .038, CREAM, A @ at(.004, -.0645, .08) @ turn(90, 'X'), 'enamel', deep=.004, width=.082, line=.85)
    A = mw @ at(.12, .03, 0); s.turned([(.07, 0), (.075, .008), (.115, .05), (.135, .10), (.140, .105), (.135, .112), (.128, .105), (.10, .05), (0, .03)], '#e8372c', 'gloss', A); s.pipe_ring(.137, .006, CREAM, A @ at(0, 0, .108), 'enamel'); r = np.random.default_rng(3); s.egg((0, 0, .092), (.124, .124, .050), '#eec46a', 'cloth', A)
    for i in range(72):
        q = r.uniform(0, 1) ** .5 * .112 if i < 46 else .102; a = r.uniform(0, 7) if i < 46 else i * 2 * math.pi / 26; z = (.10 if i < 46 else .108) + .058 * (1 - (q / .115) ** 2) + r.uniform(-.008, .008); p = np.array((q * math.cos(a), q * math.sin(a), z))
        for j in range(3):
            s.egg(p + r.uniform(-.013, .013, 3), r.uniform(.013, .019), ('#f7dfa6', '#f2c25a', '#fbeccb')[j], 'cloth', A)
    for x, y in ((.27, -.10), (.0, -.14), (-.04, -.09)):
        for j in range(3):
            s.egg((x + .011 * math.cos(j * 2.1), y + .011 * math.sin(j * 2.1), .014), .015, '#f7dfa6', 'cloth', mw)


def standing_lamp(s, x, y):
    """crooked old lamp with a fringe. It is the room's one good light"""
    A = at(x, y, s.B) @ turn(4, 'Y'); s.turned([(.14, 0), (.145, .012), (.13, .03), (.06, .045), (.03, .07), (.018, .10), (0, .10)], GOLD, 'brass', at(x, y, s.B)); s.rod((0, 0, .05), (0, 0, 1.22), .016, GOLD, 'brass', mw=A)
    for z in (.42, .84):
        s.turned([(.016, -.03), (.030, -.012), (.030, .012), (.016, .03)], GOLD, 'brass', A @ at(0, 0, z), 32)
    s.box((0, -.002, .62), (.040, .040, .10), '#c9cede', 'silver', .006, A)
    prof = [(.235, 0), (.232, .02), (.205, .09), (.165, .17), (.125, .235), (.118, .25), (.110, .25), (.150, .17), (.190, .09), (.222, .01)]
    c = np.array([hexc(q) for q in ('#f08a1c', '#f59a28', '#ffd166', '#ffdc7c', '#ffb23e', '#f79a2a', '#ffc860', '#ffe9b8', '#ffe9b8', '#ffd58a')])
    shade = s.lathe(prof, s.glow((0, .68, .68), .6), c, A @ at(0, 0, 1.13), 128, (16, .045)); shade.visible_shadow = False
    paint(shade, (c[:, None] * (.84 + .16 * np.cos(np.linspace(0, 32 * math.pi, 128, endpoint=False)))[None, :, None]).reshape(-1, 3))      # darker down in the pleats
    for z, r in ((0, .234), (.25, .116)):
        s.pipe_ring(r, .010, '#d6336c', A @ at(0, 0, 1.13 + z), 'velvet').visible_shadow = False
    for i in range(26):
        a = i / 26 * 2 * math.pi; s.egg((.234 * math.cos(a), .234 * math.sin(a), 1.13 - .028), (.013, .013, .022), '#ff7aa8', 'velvet', A).visible_shadow = False
    s.rod((.12, -.12, 1.15), (.12, -.12, .98), .004, GOLD, 'brass', mw=A); s.egg((.12, -.12, .965), .016, GOLD, 'brass', A)
    s.lamp(A @ K.Vector((0, 0, 1.22)), (0, 15, 12), K.WARM, .09); choose(s.lamp(A @ K.Vector((.05, -.35, 1.12)), (0, 7, 7), (1, .66, .34), .2), shade)


# ------------------------------------------------------------------ the wall
MARKS = [('box', -1.80, 3.43, .60, .44, -1), ('egg', -1.20, 3.46, .30, .40, 0)]


def paper(X, Z, r):
    """the paper's stripes and stars, gone dull and as they once were. X runs along the wall"""
    base, light = hexc('#7f3463'), hexc('#93406f'); c = C.mix(base, light, sst(-.12, .12, np.sin(X * 2 * math.pi / .32))); i = np.floor(X / .16); u = (X / .16) % 1 - .5; w = ((Z / .20) + .5 * (i % 2)) % 1 - .5; a = np.arctan2(u * .16, w * .20); q = np.hypot(u * .16, w * .20)
    star = sst(.003, -.003, q - .017 * (1 + .42 * np.cos(5 * a))); c = C.mix(c, hexc('#c06a8e'), star * .75); blot = ndi.zoom(r.standard_normal((X.shape[0] // 40 + 2, X.shape[1] // 40 + 2)), 40, order=3)[:X.shape[0], :X.shape[1]]
    clean = C.mix(hexc('#c2709a'), hexc('#d484aa'), sst(-.12, .12, np.sin(X * 2 * math.pi / .32))); return c * (1 + .06 * np.clip(blot, -1.6, 1.6))[..., None], C.mix(clean, hexc('#ffd9a0'), star)


def wallpaper(s):
    """striped, starry paper that has gone dull, except where things used to hang. Returns the paper on the side walls"""
    lo, hi, h = s.B + .74, s.T, .011 if s.draft else .0042; x = np.arange(s.L - .02, s.R + .02, h); z = np.arange(lo, hi, h); X, Z = np.meshgrid(x, z, indexing='ij'); r = np.random.default_rng(8); c, clean = paper(X, Z, r); sides = []
    y = np.arange(-.3, K.DEEP, h); Y, W = np.meshgrid(y, np.arange(lo, hi + .1, h), indexing='ij')
    for wall, q in ((s.L, 1), (s.R, -1)):       # the stripes carry on round the corners, wider because we see these walls from the side
        sides.append(s.obj(np.stack([np.full(Y.shape, wall + q * .012), Y, W], -1).reshape(-1, 3), C.gridq(*Y.shape, False)[:, ::q], paper(wall - q * (K.DEEP - Y) / 2.5, W, r)[0].reshape(-1, 3), 'matt'))
    s.fixed += sides
    for kind, mx, mz, mw, mh, lean in MARKS:
        a = math.radians(lean); p, q = (X - mx) * math.cos(a) + (Z - mz) * math.sin(a), (Z - mz) * math.cos(a) - (X - mx) * math.sin(a)
        d = np.maximum(np.abs(p) - mw / 2, np.abs(q) - mh / 2) if kind == 'box' else (np.hypot(p / mw * 2, q / mh * 2) - 1) * min(mw, mh) / 2
        grime = np.exp(-(np.clip(d, 0, 9) / .035) ** 1.0) * (1 + .5 * sst(0, -1, q / mh * 2)); c = c * (1 - .42 * np.clip(grime, 0, 1) * (d > 0))[..., None]; c = C.mix(c, clean, sst(.004, -.006, d))
    s.fixed.append(s.obj(np.stack([X, np.full(X.shape, K.DEEP - .006), Z], -1).reshape(-1, 3), C.gridq(len(x), len(z), False)[:, ::-1], c.reshape(-1, 3), 'papered'))
    for kind, mx, mz, mw, mh, lean in MARKS:
        p = (mx + .01, K.DEEP - .01, mz + mh / 2 - .035); s.rod(p, (p[0], p[1] - .04, p[2] + .012), .007, '#c9cede', 'steel'); s.rod((p[0], p[1] - .038, p[2] + .012), (p[0], p[1] - .046, p[2] + .015), .015, '#c9cede', 'steel')
    N = K.wall(-1.79, 3.40, K.DEEP - .012) @ turn(-5, 'Z'); s.panel(.30, .215, '#fff6d8', N, 'paper', .006, .01, .002); s.label('I.O.U.', .115, '#c2261c', N @ at(0, .035, .007), 'ink', deep=.002, width=.25); s.label('ONE PAINTING', .042, NAVY, N @ at(0, -.055, .007), 'ink', deep=.0015, width=.25); s.egg((0, .092, .016), .017, '#2f7de0', 'gloss', N)
    return sides


def wall_panels(s):
    for x in (s.L, s.R):
        s.fixed.append(s.box((x, .65, s.B + .4), (.028, 1.9, .68), '#5c2650', 'matt', .004))
    s.rod((s.L + .005, -.3, s.B + .735), (s.L + .005, 1.6, s.B + .735), .034, GOLD, 'brass', rnd=.005)
    top = s.B + .72; n = 9; a = s.w / n
    for i in range(n):
        x = s.L + a * (i + .5); s.panel(a - .03, .56, '#6a2c5c', K.wall(x, s.B + .40), 'enamel', .022, .03, .010); s.panel(a - .13, .44, '#7a366a', K.wall(x, s.B + .40, K.DEEP - .02), 'enamel', .014, .03, .008)
    s.rod((s.L - .1, K.DEEP - .01, top + .015), (s.R + .1, K.DEEP - .01, top + .015), .034, GOLD, 'brass', rnd=.005); s.rivets([(s.L + a * i, K.DEEP - .040, top + .015) for i in range(1, n)], .016, '#fff0c0')


def shelf(s, x, z):
    """an empty shelf with its own lamp, keeping a place for whatever comes next"""
    beam(s, (x, 1.47, z), (.56, .24, .042), '#d98a3e')
    for q in (-.20, .20):
        s.rod((x + q, 1.585, z - .13), (x + q, 1.40, z - .025), .013, GOLD, 'brass'); s.rod((x + q, 1.585, z - .16), (x + q, 1.585, z - .02), .016, GOLD, 'brass')
    s.rod((x, 1.46, z + .0215), (x, 1.46, z + .0235), .085, '#f6c98a', 'wood', rnd=.0005)      # the dust is missing in a ring
    P = K.wall(x, z - .145, 1.35); s.panel(.40, .165, CREAM, P, 'enamel', .02, .03, .008); s.panel(.37, .135, NAVY, P @ at(0, 0, .016), 'enamel', .008, .02, .003); s.label('WATCH\nTHIS SPACE', .072, '#ffd23f', P @ at(0, 0, .024), 'enamel', deep=.003, width=.335, line=.86)
    for q in (-.17, .17):
        s.rod((x + q, 1.345, z - .07), (x + q, 1.345, z + .0), .006, GOLD, 'brass')
    A = at(x + .02, 1.40, z + .37); s.sweep(C.spline([(x + .02, 1.59, z + .30), (x + .02, 1.53, z + .40), (x + .02, 1.45, z + .425), (x + .02, 1.40, z + .39)], 40), .010, .010, 'brass', hexc(GOLD), seg=14, face=(1, 0, 0)); s.rod((x + .02, 1.595, z + .30), (x + .02, 1.575, z + .30), .035, GOLD, 'brass')
    s.turned([(.075, -.035), (.072, -.02), (.045, .01), (.022, .022), (0, .026)], '#e8372c', 'gloss', A); s.egg((x + .02, 1.40, z + .335), .034, '#fff0c0', s.glow((0, .05, 3.5))).visible_shadow = False
    s.lamp((x + .02, 1.38, z + .31), (0, 0, 2.2), (1, .86, .62), .08, (x, 1.47, z), 110)


def fairy_lights(s):
    """five colours of bulb along the top of the wall. One hook has given up, so tape holds it"""
    hooks = [(-2.86, 3.90), (-2.02, 3.985), (-.98, 3.95), (-.02, 3.985), (.62, 3.86)]; sag = (.15, .19, .10, .13); on = s.glow((0, .03, 1.5), .2); n = 0; y = 1.50
    for i, (a, b) in enumerate(zip(hooks, hooks[1:])):
        s.cable((a[0], y, a[1]), (b[0], y, b[1]), sag[i], .009, '#173322'); k = round((b[0] - a[0]) / .165)
        for j in range(k):
            t = (j + .5) / k; x, z = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t - 4 * t * (1 - t) * sag[i]; col = FAIRY[n % 5]; A = at(x, y, z) @ turn((n * 67 % 30) - 15, 'Y'); n += 1
            if x > s.R - .05:
                break       # the wire goes on into the wall
            s.rod((0, 0, .004), (0, 0, -.030), .015, '#173322', 'rubber', mw=A); o = s.turned([(.013, -.026), (.026, -.045), (.030, -.062), (.024, -.084), (.010, -.100), (0, -.104)][::-1], col, on, A, 28); o.visible_shadow = False
            if n % 2:
                s.lamp((x, y - .10, z - .08), (0, 0, 2.3), tuple(hexc(col) * .95 + .05), .05)
    for x, z in hooks[1:4]:
        if x == -.98:
            T = K.wall(x, z + .005, 1.52) @ turn(24, 'Z'); s.panel(.17, .058, '#f0a070', T, 'cloth', .012, .028, .003); s.panel(.06, .05, '#ffe2c0', T @ at(0, 0, .010), 'cloth', .006, .008, .002)
        else:
            s.rod((x, 1.6, z), (x, 1.48, z), .012, GOLD, 'brass'); s.egg((x, 1.48, z), .020, GOLD, 'brass')


def build(s):
    textured(s, 'plank', (2.2, 26, 26), .62, (3, .25, True), .35, rough=.42, coat=.35)
    textured(s, 'floor', (1.3, 20, 20), .66, (3, .18, True), 0, rough=.34, coat=.45)
    textured(s, 'sofa', (5, 5, 5), .86, (150, .30, False), 0, rough=.62, sheen=.25, coat=.08)
    textured(s, 'weave', (6, 6, 6), .9, (190, .35, False), 0, rough=.75, sheen=.25)
    textured(s, 'crochet', (6, 6, 6), .9, (95, .8, False), 0, rough=.8, sheen=.3)
    textured(s, 'papered', (3, 3, 3), .93, (60, .06, False), 0, rough=.72)
    s.mat('matt', rough=1).node_tree.nodes['Principled BSDF'].inputs['Specular IOR Level'].default_value = 0      # a shine turned the side walls grey
    s.mat('steam', rough=1, steam=.20, emit=.25)
    s.shell(wall=PLUM, floor='#4a2412', side='#6f3059', skirting='#ffe7bd')
    r = np.random.default_rng(5); tone = r.permutation(80); floor = s.tiles('floor', 5, 9, lambda i, j: ['#a85f33', '#9a5229', '#b56a39', '#8f4a25'][tone[(i + j * 7) % 80] % 4], gap=.008, thick=.012, r=.005, m='floor', brick=True)
    sides = wallpaper(s); wall_panels(s); shelf(s, -.62, 3.36); fairy_lights(s); s.alarm(K.wall(.32, 3.52))
    standing_lamp(s, -2.50, 1.34); sofa(s, at(-1.56, 1.02, s.B + .085) @ turn(1.2, 'Y') @ turn(3, 'Z') @ K.Matrix.Scale(.93, 4))
    rug(s, -.88, .60); T = at(-.72, .47, s.B + .03) @ turn(7, 'Z'); crate(s, T, .60, .40, .32, 2); table_things(s, T @ at(0, 0, .325)); slippers(s, -1.72, .36)
    T = at(.05, 1.03, s.B + .012) @ turn(-11, 'Z'); crate(s, T, .62, .50, .46, 5); F = T @ at(0, -.262, .235) @ turn(90, 'X') @ turn(180, 'Z')      # upside down, so its words are too
    s.panel(.40, .205, CREAM, F @ at(0, .025, 0) @ turn(-2, 'Z'), 'paper', .010, .008, .002)
    s.label('THIS WAY UP', .085, '#c2261c', F @ at(0, -.035, .010), 'ink', deep=.003, width=.36)
    for q in (-.10, .10):
        s.plate([(q - .016, .035), (q + .016, .035), (q + .016, .085), (q + .042, .085), (q, .135), (q - .042, .085), (q - .016, .085)], '#c2261c', F @ at(0, -.018, .008), 'ink', .006, .001)
    telly(s, T @ at(.0, .0, .49) @ turn(-4, 'Z'), floor)
    s.lights(.60)
    for o in [o for o in s.sc.collection.objects if o.type == 'LIGHT'][-2:]:       # the blue and violet edges turned the side walls grey
        choose(o, *sides)


K.run('lounge', build, lights=False)
