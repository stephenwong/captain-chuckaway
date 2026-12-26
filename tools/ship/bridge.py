"""Draws the bridge, where the captain poses. How to run it is at the top of kit.py.

Left to right: a chute with a guilty note under the star map, the wheel in front of a round window, a gold
niche with stage bulbs for the captain to stand in, then his chair, which is too big, under a picture of himself.
"""
import math
import os

import kit as K
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont
from scipy import ndimage as ndi

BLUE, NAVY, GOLD, PALE_GOLD, RED, CREAM, STEEL, WOOD = '#2f5ff0', '#14247e', '#f2b52e', '#ffd766', '#e02a2a', '#fff1d6', '#d3daea', '#7a3f1c'
FLAT = K.DEEP - .03      # the front of the wall panels
NICHE, WINDOW, CONSOLE, CHAIR = .524, -.75, -.64, 1.42      # where the main things stand, left to right


# ------------------------------------------------------------------ painted pictures
def font(size, name='lilita'):
    return ImageFont.truetype(os.path.join(K.ROOT, K.FONTS[name]), size)


def rgb(h):
    return np.array([int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)])


def cloud(n, seed, size):
    """soft random clouds from 0 to 1, about 'size' of the picture across"""
    r = np.random.default_rng(seed); v = 0
    for k in (1, .5, .25, .12, .06):
        a = ndi.gaussian_filter(r.normal(size=(n, n)), n * size * k * .4, mode='wrap'); v = v + a / a.std() * k ** .8
    return np.clip(v / 4.4 + .5, 0, 1)


def ball(im, X, Y, x, y, r, paint, dark='#150a3a'):
    """paints a shaded planet at (x, y). paint(u, v) gives its colours"""
    u, v = (X - x) / r, (Y - y) / r; d = np.hypot(u, v); z = np.sqrt(np.clip(1 - d * d, 0, 1)); lit = np.clip(-.62 * u - .5 * v + .60 * z, 0, 1)
    c = K.mix(rgb(dark), paint(u, v), K.sst(-.05, .75, lit)) + (K.sst(.72, 1, d) * .5 * np.clip(-.6 * u - .5 * v + .2, 0, 1))[..., None] * rgb('#ffd9a0')
    return K.mix(im, np.clip(c, 0, 1), np.clip((1 - d) * r * len(im) + .5, 0, 1))


def space(n=1100):
    """the view from the window: a nebula, a ringed planet, a moon, and three cores getting away"""
    Y, X = (np.mgrid[:n, :n] + .5) / n; im = K.mix(rgb('#0b1550'), rgb('#2a1c80'), Y)
    a, b, c = cloud(n, 3, .5), cloud(n, 8, .35), cloud(n, 5, .25); band = np.exp(-((Y - .62 + (X - .5) * .7) / .22) ** 2)
    im = K.mix(im, rgb('#c0329c'), K.sst(.35, .95, a * (.45 + .75 * band)) * .95); im = K.mix(im, rgb('#ff8a4a'), K.sst(.55, 1.0, b * (.3 + band * .85)) * .8)
    im = K.mix(im, rgb('#22b7ff'), K.sst(.5, .95, c * (1.15 - band * .7)) * .55); im *= (.72 + .5 * cloud(n, 11, .12))[..., None]
    r = np.random.default_rng(4); dots = np.zeros((n, n)); p = (r.random((420, 2)) * n).astype(int); dots[p[:, 0], p[:, 1]] = r.random(420) ** 3 * 34 + 5
    im = im + ndi.gaussian_filter(dots, 1.25)[..., None] * rgb('#fff4e6')
    for x, y, k in ((.17, .21, 1), (.52, .10, .7), (.90, .47, .9), (.08, .60, .6), (.40, .30, .55)):
        u, v = np.abs(X - x) / (.05 * k), np.abs(Y - y) / (.05 * k); im = im + (np.exp(-(np.sqrt(u) + np.sqrt(v)) * 3.2) * 3.5 + np.exp(-(u * u + v * v) * 9) * .5)[..., None] * rgb('#e8f2ff')
    px, py, pr = .66, .33, .185; q = math.radians(-20); u, v = (X - px) * math.cos(q) + (Y - py) * math.sin(q), (-(X - px) * math.sin(q) + (Y - py) * math.cos(q)) / .27; d = np.hypot(u, v) / pr
    ring = K.sst(1.28, 1.32, d) * K.sst(1.98, 1.93, d) * (.62 + .38 * np.sin(d * 34) ** 2) * (1 - .8 * np.exp(-((d - 1.67) / .035) ** 2)); hue = K.mix(rgb('#ffe6b0'), rgb('#ff9d6a'), K.sst(1.3, 1.95, d))
    im = K.mix(im, hue, ring)
    im = ball(im, X, Y, px, py, pr, lambda u, v: K.mix(rgb('#ff9b3d'), rgb('#ffe0a0'), .5 + .5 * np.sin((v * .94 + u * .34) * 11 + 2.2 * a)))
    im = K.mix(im, hue, ring * (v > 0)); im = ball(im, X, Y, .27, .36, .062, lambda u, v: K.mix(rgb('#59d8d2'), rgb('#2a8fc0'), K.sst(.45, .6, c)))
    for x, y, k in ((.115, .44, .030), (.20, .52, .022), (.055, .375, .018)):
        d = np.hypot(X - x, Y - y) / k; im = im + (np.exp(-d * d * .35) * .55)[..., None] * rgb('#1fd8f0'); im = K.mix(im, rgb('#ffc53a'), K.sst(1.05, .95, d)); im = K.mix(im, rgb('#b8fbff'), K.sst(.72, .6, d))
    shine = K.sst(.03, .02, np.abs(X + Y * .55 - .42) - .045) * .10 + K.sst(.012, .006, np.abs(X + Y * .55 - .53) - .012) * .08
    im = im + shine[..., None]; edge = np.hypot(X - .5, Y - .5)
    return Image.fromarray((np.clip(im * (1 - .55 * K.sst(.38, .5, edge))[..., None], 0, 1) * 255).astype(np.uint8))


def star_map(w=720, h=860):
    """an old-fashioned chart with a dotted trip all over it and one very confident arrow"""
    im = Image.new('RGB', (w, h), '#123fb4'); d = ImageDraw.Draw(im); r = np.random.default_rng(2)
    for i in range(1, 6):
        d.ellipse([w * .5 - i * 100, h * .5 - i * 100, w * .5 + i * 100, h * .5 + i * 100], outline='#2f6df0', width=5)
    for i in range(6):
        a = i * math.pi / 6 + .2; d.line([w * .5 - 700 * math.cos(a), h * .5 - 700 * math.sin(a), w * .5 + 700 * math.cos(a), h * .5 + 700 * math.sin(a)], fill='#2560e0', width=4)
    for x, y, k in zip(r.random(46) * w, r.random(46) * h, r.random(46) * 7 + 3):
        d.ellipse([x - k, y - k, x + k, y + k], fill='#bfe6ff')
    t = np.linspace(0, 1, 40); P = np.c_[w * (.12 + .5 * t + .26 * np.sin(t * 9)), h * (.93 - .50 * t + .10 * np.sin(t * 14))]
    for x, y in P:
        d.ellipse([x - 9, y - 9, x + 9, y + 9], fill='#ffd23f')
    for x, y, k, c in ((.80, .78, 62, '#ff7a3c'), (.20, .70, 40, '#7ff0d0'), (.80, .50, 34, '#ff5fae')):
        d.ellipse([x * w - k, y * h - k, x * w + k, y * h + k], fill=c); d.arc([x * w - k * 1.6, y * h - k * .5, x * w + k * 1.6, y * h + k * .5], -20, 200, fill=CREAM, width=9)
    d.text((w * .5, h * .185), 'HERE!', font=font(258), fill='#ffe04a', anchor='mm', stroke_width=16, stroke_fill='#0b2370')
    d.polygon([(w * .40, h * .33), (w * .60, h * .33), (w * .60, h * .42), (w * .72, h * .42), (w * .5, h * .56), (w * .28, h * .42), (w * .40, h * .42)], fill='#ff4030', outline='#0b2370', width=10)
    return im


def radar(w=600, h=460):
    """a green sweep that has found one rubber duck"""
    Y, X = np.mgrid[:h, :w]; x, y = (X - w * .5) / 210, (Y - h * .5) / 210; d = np.hypot(x, y); a = (np.arctan2(y, x) + 2.3) % (2 * np.pi)
    v = .20 + .75 * np.exp(-a * 1.5) * (d < 1) + sum(.55 * np.exp(-((d - k) / .02) ** 2) for k in (.34, .67, 1)) + .35 * np.exp(-(np.minimum(abs(x), abs(y)) / .012) ** 2) * (d < 1)
    im = Image.fromarray((np.clip(v[..., None] * rgb('#30ff8c') + rgb('#04351f') * .8, 0, 1) * 255).astype(np.uint8)); p = ImageDraw.Draw(im); q = '#ffe93b'; o = np.array((-42, -32))      # up and left, so the wheel never hides it
    for a, b in (((110, 185), (280, 300)), ((185, 85), (285, 192))):
        p.ellipse([*(o + a), *(o + b)], fill=q)
    p.polygon([tuple(o + k) for k in ((276, 120), (340, 142), (276, 164))], fill='#ff7a2a'); p.polygon([tuple(o + k) for k in ((116, 240), (80, 160), (170, 210))], fill=q); p.ellipse([*(o + (238, 112)), *(o + (256, 134))], fill='#0a2a18')
    return im


def fine(w=600, h=460):
    """a graph going down very fast, with the captain's own view of it"""
    im = Image.new('RGB', (w, h), '#0e63d8'); d = ImageDraw.Draw(im)
    for i in range(1, 6):
        d.line([0, i * 80, w, i * 80], fill='#2f86f5', width=4); d.line([i * 100, 0, i * 100, h], fill='#2f86f5', width=4)
    for c, k in (('#0a2c78', 66), ('#ff4a30', 44)):
        d.line([(-20, 60), (90, 44), (180, 200), (270, 180), (370, 330), (450, 290), (530, 390)], fill=c, width=k, joint='curve')
    d.polygon([(585, 450), (470, 412), (566, 318)], fill='#ff4a30')
    d.text((w * .60, h * .27), 'FINE!', font=font(190), fill='#fff27a', anchor='mm', stroke_width=14, stroke_fill='#0a2c78')
    return im


def rug(w=1050, h=850):
    """thick blue weave, darker in the middle, with a gold star for him to stand on"""
    Y, X = np.mgrid[:h, :w]; x, y = X - w / 2, Y - h / 2; edge = np.maximum(np.abs(x) / w, np.abs(y) / h) * 2; c = K.mix(rgb('#101f86'), rgb('#2144c8'), K.sst(.35, 1, edge))
    im = Image.new('L', (w, h), 0); d = ImageDraw.Draw(im); star = [(w / 2 + k * 310 * math.sin(i * math.pi / 5), h / 2 - k * 310 * math.cos(i * math.pi / 5)) for i in range(10) for k in ((1, .45)[i % 2],)]
    d.ellipse([w / 2 - 365, h / 2 - 365, w / 2 + 365, h / 2 + 365], outline=255, width=18); d.polygon(star, fill=255)
    for sx in (-1, 1):
        for sy in (-1, 1):
            a, b = w / 2 + sx * 425, h / 2 + sy * 325; d.polygon([(a - 46, b), (a, b - 46), (a + 46, b), (a, b + 46)], fill=255)
    c = K.mix(c, rgb('#e6a02a'), np.asarray(im.filter(ImageFilter.GaussianBlur(2)), float) / 255); weave = 1 + .13 * np.sin(X * 2 * np.pi / 25) * np.sin(Y * 2 * np.pi / 85) + .10 * (cloud(200, 4, .1)[(Y * 200 // h), (X * 200 // w)] - .5)
    return Image.fromarray((np.clip(c * weave[..., None], 0, 1) * 255).astype(np.uint8))


def portrait(w=620, h=760):
    """the captain in oils, as he sees himself"""
    Y, X = np.mgrid[:h, :w]; d = np.hypot((X - w * .42) / w, (Y - h * .40) / h); g = .75 + .5 * ndi.zoom(cloud(200, 6, .3), (h / 200, w / 200), order=1)[:h, :w]
    im = Image.fromarray((np.clip(K.mix(rgb('#e8a840'), rgb('#4a2a12'), K.sst(.05, .75, d)) * g[..., None], 0, 1) * 255).astype(np.uint8)).convert('RGBA')
    p = Image.open(os.path.join(K.ROOT, 'game/ui/captain/proud.png')).convert('RGBA').resize((760, 760), Image.LANCZOS); im.alpha_composite(p.crop((46, 0, 46 + w, 730)), (0, 30))
    return im.convert('RGB').filter(ImageFilter.ModeFilter(5)).filter(ImageFilter.GaussianBlur(.8))


def note(w=520, h=480):
    """the guilty note, signed with a moustache"""
    im = Image.new('RGB', (w, h), '#fff3c4'); d = ImageDraw.Draw(im)
    for i in range(6):
        d.line([0, 74 + i * 74, w, 74 + i * 74], fill='#d9d2b0', width=5)
    d.text((w * .5, 105), 'It was', font=font(150), fill='#1a2f9c', anchor='mm'); d.text((w * .5, 245), 'NOT me', font=font(150), fill='#1a2f9c', anchor='mm')
    for sx in (-1, 1):
        q = K.spline([(0, 372), (50, 350), (100, 372), (150, 392), (188, 362), (172, 330)], 60)
        for i, (x, y) in enumerate(q):
            k = 27 * math.sin(math.pi * min(1, .16 + i / 62)) ** .8 + 4; d.ellipse([w * .5 + sx * x - k, y - k, w * .5 + sx * x + k, y + k], fill='#8a3f12')
    return im


def art(s, im, w, h, mw, power=0, body=1, rough=.25, coat=.6, disc=False, corner=0):
    """a painted picture w by h on a wall. power is how much it glows at each level, body how much it shows unlit,
    and corner rounds its corners"""
    n = 'art%d' % len(s.MT); m = s.mat(n, rough=rough, coat=coat, emit=1); nt = m.node_tree; v = nt.nodes['Principled BSDF'].inputs; e = v['Emission Strength']
    a = np.asarray(im.convert('RGBA'), np.float32)[::-1] / 255; b = K.bpy.data.images.new(n, im.width, im.height); b.pixels.foreach_set(a.ravel()); b.update()
    t = nt.nodes.new('ShaderNodeTexImage'); t.image = b; t.extension = 'EXTEND'; k = nt.nodes.new('ShaderNodeVectorMath'); k.operation = 'SCALE'; k.inputs['Scale'].default_value = body
    nt.links.new(t.outputs[0], k.inputs[0]); nt.links.new(k.outputs[0], v['Base Color']); nt.links.new(t.outputs[0], v['Emission Color']); s._by_level(lambda q: setattr(e, 'default_value', q), power)
    P = [(math.cos(q) / 2, math.sin(q) / 2) for q in np.linspace(0, 2 * math.pi, 97)[:-1]] if disc else [(x / w, y / h) for x, y, _ in round_box(w, h, corner)[:-1]] if corner else [(-.5, -.5), (.5, -.5), (.5, .5), (-.5, .5)]
    me = K.bpy.data.meshes.new(n); me.from_pydata([(x * w, y * h, 0) for x, y in P], [], [tuple(range(len(P)))]); uv = me.uv_layers.new()
    for i, (x, y) in enumerate(P):
        uv.data[i].uv = (x + .5, y + .5)
    return s.add(K.bpy.data.objects.new('art', me), n, mw)


# ------------------------------------------------------------------ worn paint and cloth
def spots(V, size, seed):
    """soft random spots all through space, from about -2 to 2"""
    r = ndi.gaussian_filter(np.random.default_rng(seed).normal(size=(48,) * 3), .7, mode='wrap'); return ndi.map_coordinates(r / r.std(), ((V / size) % 48).T, order=1, mode='wrap')


def worn(s, v, g, col, under, m='enamel', mw=K.I4, amount=1., shade='#0a1440'):
    """sculpted shape whose paint has chipped along its edges, with the colour 'under' showing through"""
    V, Q = K.C.nets(v, g); c = np.broadcast_to(K.hexc(col), V.shape) if isinstance(col, str) else col(V); bump = K.C.cavity(v, g, V, .03)
    c = K.mix(c, K.hexc(shade), np.clip(-bump * 1.2, 0, .6)); w = np.clip(bump, 0, 1.2) * 1.5 * amount + spots(V, .022, 3) * .22 + spots(V, .07, 5) * .32
    c = K.mix(c, c * .45, K.sst(1.05, 1.2, w)); c = K.mix(c, K.hexc(under), K.sst(1.22, 1.34, w)); c = c * (1 + .06 * spots(V, .3, 9))[:, None]
    return s.obj(V, Q, c, m, mw)


def grain(s, name, stretch):
    """adds a varnished wood with dark streaks. The streaks run the way 'stretch' is smallest"""
    m = s.mat(name, rough=.40, coat=.35); nt = m.node_tree; N, link = nt.nodes.new, nt.links.new; v = nt.nodes['Principled BSDF'].inputs; own = v['Base Color'].links[0].from_socket
    tc, mp, ns, rp, mul = N('ShaderNodeTexCoord'), N('ShaderNodeMapping'), N('ShaderNodeTexNoise'), N('ShaderNodeMapRange'), N('ShaderNodeVectorMath'); mp.inputs['Scale'].default_value = stretch
    ns.inputs['Scale'].default_value = 1; ns.inputs['Detail'].default_value = 5; ns.inputs['Distortion'].default_value = .6; rp.inputs[1].default_value, rp.inputs[2].default_value, rp.inputs[3].default_value, rp.inputs[4].default_value = .34, .62, .52, 1.12
    mul.operation = 'SCALE'; link(tc.outputs['Object'], mp.inputs[0]); link(mp.outputs[0], ns.inputs['Vector']); link(ns.outputs[0], rp.inputs[0]); link(own, mul.inputs[0]); link(rp.outputs[0], mul.inputs['Scale']); link(mul.outputs[0], v['Base Color'])


def arch(w, h, y0=0, n=48):
    """outline of a door with a round top: w wide, h tall at the middle, anticlockwise from the bottom right"""
    r = w / 2; a = np.linspace(0, math.pi, n)
    return np.array([(r, y0)] + [(r * math.cos(q), h - r + r * math.sin(q)) for q in a] + [(-r, y0)])


def along(P, step):
    """points evenly spaced along a line"""
    d = np.r_[0, np.cumsum(np.hypot(*np.diff(P, axis=0).T))]; q = np.linspace(0, d[-1], max(2, round(d[-1] / step) + 1)); return np.stack([np.interp(q, d, P[:, i]) for i in range(P.shape[1])], -1)


def rope(s, P, r, mw=K.I4, face=(0, 0, 1)):
    """twisted gold rope along P"""
    P = along(np.array(P, float), r * .5); s.sweep(P, r, r, 'gold', K.hexc('#8f5207'), K.hexc('#ffcf5a'), seg=20, lobes=4, amp=.3, twist=len(P) * .16, face=face, mw=mw)


def round_box(w, h, r, n=12):
    q = np.linspace(0, math.pi / 2, n); P = [(sx * (w / 2 - r) + r * math.cos(t + i * math.pi / 2), sy * (h / 2 - r) + r * math.sin(t + i * math.pi / 2), 0) for i, (sx, sy) in enumerate(((1, 1), (-1, 1), (-1, -1), (1, -1))) for t in q]
    return P + P[:1]


# ------------------------------------------------------------------ the furniture
def emblem(s, A, k=1):
    """the winged dustbin from his cap"""
    A = A @ K.Matrix.Diagonal((k, k, k, 1))
    for sx in (-1, 1):
        for j in range(5):
            a = math.radians(6 + j * 17); n = .36 - .035 * j; x, y = sx * math.cos(a), math.sin(a); s.egg((x * (n * .62 + .08), y * n * .62, .02 + .008 * j), (n * .52, .046, .03), PALE_GOLD if j % 2 else GOLD, 'gold', A, K.Matrix.Rotation(math.atan2(y, x), 4, 'Z'))
    s.turned([(.20, 0), (.205, .05), (.185, .08), (.165, .06), (.160, .045), (0, .045)], GOLD, 'gold', A); s.turned([(.165, .05), (0, .056)], '#c0102c', 'gloss', A)
    B = A @ K.at(0, -.015, .09) @ K.turn(-90, 'X'); s.lathe([(0, -.115), (.072, -.115), (.082, -.10), (.102, .06), (.102, .065)], 'silver', K.hexc('#dfe8f5'), B, 60, flute=(12, .05))
    s.turned([(.116, .06), (.12, .08), (.10, .10), (.045, .118), (0, .12)], '#f2f6ff', 'silver', B); s.egg((0, 0, .128), (.034, .014, .02), '#ffffff', 'silver', B)


def wheel(s, A):
    """ship's wheel: wood with brass, one handle lost and swapped for a plunger"""
    s.turned([(.215, -.03), (.29, -.03), (.30, -.015), (.30, .015), (.29, .03), (.215, .03), (.205, .015), (.205, -.015), (.215, -.03)], '#a5521f', 'wood', A)
    for r in (.224, .281):
        s.pipe_ring(r, .010, GOLD, A @ K.at(0, 0, .03))
    s.rivets([(.2525 * math.cos(a), .2525 * math.sin(a), .03) for a in np.arange(8) * math.pi / 4 + math.pi / 8], .012, PALE_GOLD, n=(0, 0, 1), mw=A)
    for i in range(8):
        B = A @ K.turn(45 * i + 90, 'Z') @ K.turn(90, 'Y'); s.turned([(.020, .05), (.024, .09), (.015, .115), (.030, .15), (.018, .19), (.024, .21)], '#8a4218', 'wood', B)
        if i == 0:
            s.rod((0, 0, .29), (0, 0, .36), .017, '#e9c48a', 'wood', mw=B); s.turned([(.02, .345), (.035, .352), (.062, .372), (.068, .41), (.066, .418), (.05, .41), (0, .395)], '#f0452f', 'rubber', B)
        else:
            s.turned([(.026, .295), (.017, .31), (.017, .325), (.028, .36), (.027, .39), (.016, .412), (0, .417)], '#b4602a', 'wood', B); s.rod((0, 0, .298), (0, 0, .312), .028, GOLD, 'brass', mw=B)
    s.turned([(.085, -.03), (.09, .02), (.075, .05), (.055, .055), (.05, .07), (0, .078)], GOLD, 'gold', A); s.plate(K.star(.04), PALE_GOLD, A @ K.at(0, 0, .07), 'gold', .02, .004)


def console(s):
    """the command desk, with the wheel, two screens and too many buttons"""
    x, y, z = CONSOLE, .78, s.B; A = K.at(x, y, z); g = K.Grid((-.55, -.35, -.02), (.55, .35, .80), .012 if s.draft else .007)
    v = g.box((0, 0, .40), (.41, .25, .345), .07); v = K.smax(v, -(g.box((0, -.27, .36), (.31, .06, .215), .05)), .025); s_ = K.smin(v, g.box((0, 0, .06), (.445, .285, .05), .035), .02)
    worn(s, s_, g, lambda V: K.mix(K.hexc(BLUE), K.hexc('#1d3bb8'), K.sst(.6, 0, V[:, 2]) * .8), '#9c9078', mw=A, amount=.35)
    rope(s, [(px, 0, pz + .36) for px, pz, _ in round_box(.66, .47, .06)], .012, A @ K.at(0, -.255, 0), (0, -1, 0)); emblem(s, K.wall(x, z + .33, y - .215), .84); s.lamp((x, y - .55, z + .5), (0, 0, 1.1), K.WARM, .1)
    s.box((0, 0, .745), (.90, .56, .05), '#8a4218', 'wood', .02, A); s.box((0, -.281, .745), (.86, .02, .028), GOLD, 'brass', .008, A)
    D = A @ K.at(0, .02, .80) @ K.turn(16, 'X'); s.box((0, 0, 0), (.85, .46, .10), '#1b2a6a', 'cloth', .03, D); cols = ('#ff3b30', '#ffd23f', '#46e08a', '#ff8a2a', '#4fd4ff', '#ff5fae')
    for sx in (-1, 1):
        for j in range(2):
            c = cols[(2 + j + (sx > 0) * 3) % 6]; p = (sx * .37, -.15 + j * .125, .05); s.rod(p, (p[0], p[1], .062), .043, STEEL, 'steel', mw=D); s.egg((p[0], p[1], .064), (.034, .034, .024), c, s.glow((0, .05, 1.25), body=.55), D)
    s.box((0, .27, .85), (.52, .05, .20), '#1b2a6a', 'cloth', .02, A)      # hides the bright edge of the window behind the spokes
    s.rod((x, y - .06, z + .80), (x, y - .33, z + .90), .035, GOLD, 'brass'); wheel(s, K.at(x, y - .36, z + .915) @ K.turn(80, 'X') @ K.turn(15, 'Z') @ K.Matrix.Diagonal((.9, .9, 1, 1)))      # turned so no handle crosses a joke
    for sx, im, t in ((-1, radar(), 9), (1, fine(), -9)):
        B = K.at(x + sx * .375, y + .17, z + 1.03) @ K.turn(t, 'Z') @ K.turn(82, 'X'); s.rod((x + sx * .375, y + .2, z + .72), (x + sx * .375, y + .2, z + .95), .03, STEEL, 'steel')
        s.panel(.37, .30, GOLD, B @ K.at(0, 0, -.05), 'brass', .06, .06, .02); s.panel(.33, .26, '#0b1230', B @ K.at(0, 0, .008), 'gloss', .008, .045, .004); art(s, im, .305, .235, B @ K.at(0, 0, .018), (0, .02, 1.15), .10, .12, 1)
        s.lamp(B @ K.Vector((0, 0, .3)), (0, 0, 3), ((.2, 1, .5), (.3, .6, 1))[sx > 0], .12).visible_glossy = False
    # the learner's plate he hoped nobody would see
    L = K.wall(x + .345, z + .135, y - .262) @ K.turn(-9, 'Z'); s.panel(.17, .17, '#ffffff', L, 'gloss', .014, .02, .004); s.label('L', .19, '#e8202a', L @ K.at(0, 0, .014), deep=.004, fat=.004)
    duck(s, K.at(x + .355, y + .17, z + 1.175) @ K.turn(-28, 'Z'), .75)


def duck(s, A, k):
    A = A @ K.Matrix.Diagonal((k, k, k, 1)); g = K.Grid((-.13, -.15, -.02), (.13, .15, .24), .009 if s.draft else .005)
    v = K.smin(g.ell((0, .01, .06), (.085, .11, .065)), g.cap((0, .10, .085), (0, .14, .125), .035, .008), .04); v = K.smin(v, g.ell((0, -.055, .155), (.058, .06, .056)), .025); v = K.smin(v, g.ell((.085, .02, .075), (.02, .06, .035), True), .012)
    s.sculpt(v, g, K.hexc('#ffcc14'), 'skin', A, K.hexc('#b86a00')); s.egg((0, -.12, .148), (.032, .035, .012), '#ff6a1f', 'gloss', A)
    for sx in (-1, 1):
        s.egg((sx * .026, -.104, .172), .011, '#0a0a18', 'gloss', A)


def chair(s):
    """a throne fit for a much larger captain, and the little steps he needs to get into it"""
    A = K.at(CHAIR, 1.21, s.B) @ K.turn(-9, 'Z') @ K.Matrix.Diagonal((1, 1, .86, 1)); h = .013 if s.draft else .007; lit, dark = K.hexc('#c8142e'), K.hexc('#4c0616')
    g = K.Grid((-.40, -.10, .36), (.40, .34, 1.22), h); w, top, r = .27, 1.13, .2; lean = g.Y - (g.Z - .4) * .13
    qx, qz = np.abs(g.X) - (w - r), g.Z - (top - r); d = np.hypot(np.maximum(qx, 0), np.maximum(qz, 0)) + np.minimum(np.maximum(qx, qz), 0) - r; q = np.maximum(d, np.abs(lean - .1) - .02)
    v = np.hypot(np.maximum(d + .05, 0), np.maximum(np.abs(lean - .1) - .035, 0)) - .05; u, t = g.X / .135, (g.Z - .47) / .125
    but = [((i - (j % 2) * .5) * .135, .47 + j * .125) for j in range(5) for i in (-1, 0, 1, 2) if abs((i - (j % 2) * .5) * .135) < .2 and not (j == 4 and abs((i - (j % 2) * .5)) > .6)]
    line = np.minimum(np.abs((u + t / 2) - np.round(u + t / 2)), np.abs((u - t / 2) - np.round(u - t / 2))); front = lean < .1
    v = v + front * (.020 * np.exp(-(line / .10) ** 2) * (d < -.03) + sum(.045 * np.exp(-((g.X - a) ** 2 + (g.Z - b) ** 2) / .028 ** 2) for a, b in but)) * K.sst(-.02, -.07, d)
    s.sculpt(v.astype(np.float32), g, lit, 'velvet', A, dark)
    for a, b in but:
        s.egg((a, .055 + (b - .4) * .13 + .028, b), (.016, .012, .016), GOLD, 'gold', A)
    a = np.linspace(-.2, math.pi + .2, 60); edge = [(w + .02, .1 + .06 * .13, .45)] + [(((w - r) * np.sign(math.cos(k)) if abs(math.cos(k)) > .02 else 0) + (r + .02) * math.cos(k), .1 + (top - r + (r + .02) * math.sin(k) - .4) * .13, top - r + (r + .02) * math.sin(k)) for k in a if 0 <= k <= math.pi] + [(-w - .02, .1 + .06 * .13, .45)]
    s.sweep(along(np.array(edge), .01), .032, .05, 'gold', K.hexc(GOLD), seg=20, mw=A); s.plate(K.star(.085), PALE_GOLD, A @ K.at(0, .1, top + .075) @ K.turn(90, 'X'), 'gold', .035, .012)
    for sx in (-1, 1):
        s.egg((sx * (w - .03), .18, top - .01), .045, GOLD, 'gold', A)
        arm = K.Grid((-.09, -.36, .38), (.09, .16, .78), h); s.sculpt(K.smin(arm.box((0, -.08, .53), (.045, .21, .13), .04), arm.cap((0, -.27, .665), (0, .1, .665), .062), .04), arm, lit, 'velvet', A @ K.at(sx * .29, 0, 0), dark)
        s.turned([(.066, 0), (.07, .012), (.055, .024), (.02, .03), (.018, .04), (0, .042)], GOLD, 'gold', A @ K.at(sx * .29, -.325, .665) @ K.turn(90, 'X')); s.rod((sx * .29, -.29, .60), (sx * .29, -.29, .40), .022, GOLD, 'gold', mw=A)
    s.box((0, -.09, .47), (.50, .44, .14), '#c8142e', 'velvet', .06, A); s.box((0, -.08, .37), (.68, .46, .07), GOLD, 'gold', .025, A)
    s.turned([(.10, .335), (.07, .30), (.06, .22), (.085, .18), (.10, .14), (.24, .08), (.27, .05), (.27, 0)][::-1], GOLD, 'gold', A)
    # a lumpy cushion, because it is still not comfortable
    g = K.Grid((-.24, -.12, -.24), (.24, .12, .24), h); q = np.maximum(np.abs(g.X), np.abs(g.Z)); s.sculpt((np.hypot(np.maximum(K.smax(np.abs(g.X), np.abs(g.Z), .05) - .10 - .02 * (np.abs(g.X) + np.abs(g.Z)), 0), g.Y * 1.05) - .055).astype(np.float32), g, K.hexc('#ffbf2e'), 'fabric', A @ K.at(.04, -.07, .665) @ K.turn(-24, 'X') @ K.turn(12, 'Y'))        # its star
    s.plate(K.star(.085), BLUE, A @ K.at(.04, -.07, .665) @ K.turn(66, 'X') @ K.turn(-12, 'Z') @ K.at(0, 0, .046), 'fabric', .014, .006)
    B = K.at(CHAIR + .085, .78, s.B) @ K.turn(-18, 'Z'); side = [(-.14, 0), (-.085, 0), (-.055, .04), (.055, .04), (.085, 0), (.14, 0), (.14, .185), (0, .185), (0, .085), (-.14, .085)]
    for x in (-.165, .135):
        s.plate(side, '#b8692e', B @ K.at(x, 0, 0) @ K.turn(90, 'Z') @ K.turn(90, 'X'), 'wood', .03, .006)
    for y, top in ((-.075, .10), (.07, .20)):
        s.box((0, y - .05, top - .05), (.28, .02, .09), '#8a4218', 'wood', .004, B); s.box((0, y, top), (.36, .165, .032), RED, 'enamel', .012, B); s.rod((-.18, y - .082, top), (.18, y - .082, top), .0165, GOLD, 'gold', rnd=.006, mw=B)


def chute(s):
    """where the cores went. The door will not stay shut, and the note does not help"""
    x, z = -1.645, s.B + .62; A = K.wall(x, z, FLAT) @ K.Matrix.Diagonal((.86, .86, 1, 1)); ring = [(.26, 0), (.265, .03), (.25, .05), (.185, .05), (.175, .035), (.175, 0)]; n = 200
    V, Q = K.spline(ring, 40), K.C.gridq(40, n * 2, True)
    th = np.linspace(0, 2 * math.pi, n * 2, endpoint=False); P = np.stack([V[:, :1] * np.cos(th), V[:, :1] * np.sin(th), np.repeat(V[:, 1:], n * 2, 1)], -1); band = np.sin(th[None] * 10 + .1) > 0
    s.obj(P.reshape(-1, 3), Q, K.mix(K.hexc('#ffc21f'), K.hexc('#1b1b28'), np.broadcast_to(band, P.shape[:2]).astype(float)).reshape(-1, 3), 'enamel', A)
    s.turned([(.18, .012), (.12, .006), (0, .004)], '#060814', 'rubber', A); s.pipe_ring(.18, .012, STEEL, A @ K.at(0, 0, .05), 'steel'); s.pipe_ring(.262, .013, STEEL, A @ K.at(0, 0, .02), 'steel')
    D = A @ K.at(-.19, 0, .06) @ K.turn(-58, 'Y') @ K.at(.19, 0, 0); s.turned([(0, 0), (.185, 0), (.195, .015), (.185, .035), (.13, .05), (0, .058)], '#c9d2e6', 'steel', D); s.pipe_ring(.15, .009, '#98a3bd', D @ K.at(0, 0, .047), 'steel')
    s.rod((-.07, 0, .075), (.07, 0, .075), .017, RED, 'gloss', mw=D); s.rod((-.25, -.05, .05), (-.25, .05, .05), .024, STEEL, 'steel', mw=A @ K.at(.045, 0, 0))
    s.panel(.40, .115, RED, K.wall(x + .02, z + .315, FLAT), 'gloss', .02, .035); s.label('CHUTE', .11, CREAM, K.wall(x + .02, z + .315, FLAT - .02), width=.33)
    N = K.wall(-1.295, z + .03, FLAT - .004) @ K.turn(-7, 'Z'); s.panel(.245, .225, '#fff3c4', N @ K.at(0, 0, -.006), 'paper', .006, .008, .002); art(s, note(), .24, .22, N @ K.at(0, 0, .002), (0, .04, .06), rough=.7, coat=0)
    s.panel(.11, .042, '#ff9ec4', N @ K.at(0, .11, .002) @ K.turn(5, 'Z'), 'rubber', .004, .004, .001)


def window(s):
    """the big round window. Starlight comes in at every level"""
    z = 5.90; A = K.wall(WINDOW, z, FLAT); art(s, space(), 1.0, 1.0, A @ K.at(0, 0, .012), (.62, .85, 1.05), .1, .6, 0, disc=True)
    s.turned([(.575, 0), (.58, .05), (.565, .075), (.52, .085), (.495, .075), (.485, .05), (.48, .012)], GOLD, 'gold', A, seg=128); s.pipe_ring(.545, .014, '#a8620c', A @ K.at(0, 0, .076)); s.pipe_ring(.497, .016, STEEL, A @ K.at(0, 0, .072), 'satin', 128)
    for i in range(14):
        a = i * math.pi / 7 + .22; s.screw((WINDOW + .535 * math.cos(a), FLAT - .08, z + .535 * math.sin(a)), .022)
    for o in (s.lamp((WINDOW, 1.25, z), (9, 4, 4), (.38, .55, 1), .7, (WINDOW + .4, -.2, s.B)), s.lamp((WINDOW, 1.1, z + .1), (2.5, 1, 1), (.9, .4, .9), .2)):
        o.visible_glossy = False


def niche(s):
    """a gold arch for posing in, with the plain wall his face needs, two globe lamps and stage bulbs"""
    A = K.wall(NICHE, s.B, FLAT); P = arch(1.0, 1.76, n=80); k = np.linspace(0, 1, 60)[:, None, None]; V = np.array([0, 1.2]) * (1 - k) + P * k; d = k[..., 0] * np.ones(len(P)); m = K.sst(1.02, .55, d)
    c = K.mix(K.hexc('#0a3148'), K.hexc('#2a8796'), m * K.sst(-.2, 1.1, V[..., 1])); s.obj(np.dstack([V, np.full(d.shape, .004)]).reshape(-1, 3), K.C.gridq(60, len(P), True), c.reshape(-1, 3), 'paper', A)
    O = along(arch(1.0, 1.76), .012); O = np.c_[O, np.full(len(O), .02)]; s.sweep(O, .055, .035, 'gloss', K.hexc('#c21a2c'), seg=28, face=(0, 0, 1), mw=A)
    for k in (.89, 1.11):
        q = along(arch(k, 1.76 + (k - 1) / 2), .012); s.sweep(np.c_[q, np.full(len(q), .03)], .017, .024, 'gold', K.hexc(GOLD), seg=16, face=(0, 0, 1), mw=A)
    for x, z in along(arch(1.0, 1.76, .20), .128):
        s.rod((x, z, .045), (x, z, .062), .026, GOLD, 'brass', mw=A); s.egg((x, z, .074), .021, '#ffe6b0', s.glow((0, .12, 5)), A)
    s.lamp((NICHE, .9, s.B + 1.5), (0, 0, 9), K.WARM, .5)
    for x in (-.115, 1.165):
        z = 5.86; s.turned([(.05, 0), (.052, .012), (.035, .024), (0, .03)], GOLD, 'gold', K.wall(x, z - .12, FLAT)); s.pipe([(x, FLAT - .02, z - .12), (x, FLAT - .11, z - .12), (x, FLAT - .11, z - .03)], .013, GOLD, 'gold', .05, False)
        s.turned([(.02, -.05), (.05, -.035), (.055, -.02), (.04, -.012)], GOLD, 'gold', K.at(x, FLAT - .11, z)); s.bulb((x, FLAT - .11, z + .045), .058, '#fff0cc', (0, 1.9, 2.1), None); s.lamp((x, FLAT - .11, z + .045), (0, 9, 10) if x < 0 else (0, 5.5, 6), K.WARM, .06).visible_glossy = False


def gallery(s):
    """the star map on the left and the picture of himself on the right"""
    A = K.wall(-1.605, 6.01, FLAT); s.panel(.52, .60, WOOD, A, 'wood', .03, .05, .012); s.panel(.475, .555, GOLD, A @ K.at(0, 0, .022), 'brass', .018, .03, .008); art(s, star_map(), .43, .51, A @ K.at(0, 0, .0415), (0, .05, 1.15), .16, .15, 1)
    for x in (-1, 1):
        for z in (-1, 1):
            s.screw((-1.60 + x * .225, FLAT - .04, 6.01 + z * .265), .016)
    s.lamp((-1.6, 1.25, 6.01), (0, 0, 4), (.3, .55, 1), .2).visible_glossy = False
    A = K.wall(1.495, 6.045, FLAT) @ K.turn(-3, 'Z') @ K.Matrix.Diagonal((.92, .9, 1, 1)); g = K.Grid((-.31, -.36, -.01), (.31, .36, .10), .009 if s.draft else .005); q = np.maximum(np.abs(g.X) - .215, np.abs(g.Y) - .265); lift = .05 + .022 * np.cos(np.clip(q, 0, .07) / .07 * 5.5)
    v = np.maximum(np.maximum(q - .062, -q), g.Z - lift) * .8; s.sculpt(v.astype(np.float32), g, K.hexc(GOLD), 'gold', A, K.hexc('#7a4206')); art(s, portrait(), .45, .55, A @ K.at(0, 0, .015), (0, .12, .16), rough=.35)
    for x in (-1, 1):
        for y in (-1, 1):
            s.egg((x * .262, y * .312, .05), (.05, .05, .03), PALE_GOLD, 'gold', A)
    rope(s, round_box(.505, .605, .02), .015, A @ K.at(0, 0, .062)); s.panel(.235, .145, GOLD, A @ K.at(0, -.315, .055), 'gold', .02, .028); s.panel(.21, .12, '#8a0f1e', A @ K.at(0, -.315, .06), 'gloss', .022, .02); s.label('ME', .125, '#fff6dc', A @ K.at(0, -.315, .082))


def pelmet(s):
    """red velvet across the whole front, because a bridge is a kind of stage. The picture's edges cut it off, not the walls"""
    a = len(s.objects); _curtain(s, -.4); front = s.objects[a:]; _curtain(s, 1.22)
    for o in s.objects[a:]:      # the front one is only seen. One by the back wall, never seen, throws the shadow, or half the room would be dark
        if o in front:
            o.visible_shadow = o.visible_diffuse = o.visible_glossy = False
        else:
            o.visible_camera = False


def _curtain(s, y):
    x0, _, _, top = s.see(y); k = (K.FAR + y) / K.FAR; top += .03; n = 6; W = s.w * k / n; m = 60; u, v = np.meshgrid(np.linspace(0, 1, m), np.linspace(0, 1, 40)); f = np.sin(np.pi * u) ** .8
    for i in range(-1, n + 1):
        drop = (.088 + .093 * f) * k; fold = .012 * np.sin(v * 26 - 3 * f) * f * K.sst(0, .15, v); V = np.stack([x0 + (i + u) * W, y - .05 * np.sin(v * 2.4) * (.4 + .6 * f) - fold, top - v * drop], -1); c = K.mix(K.hexc('#4a0410'), K.hexc('#cc1a32'), np.clip(.55 + fold * 42, 0, 1) * (.72 + .28 * v))
        s.obj(V.reshape(-1, 3), K.C.gridq(40, m, False)[:, ::-1], c.reshape(-1, 3), 'fabric'); e = V[-1]; rope(s, e + (0, -.012, .008), .013, face=(0, -1, 0)); q = along(e, .0022); t = np.arange(len(q))
        S = np.stack([q + (0, -.008 - .007 * k, -h) for h, k in ((0, 0), (.02, 1), (.045, 1.2))]); S[..., 1] -= .006 * np.sin(t * .95); s.obj(S.reshape(-1, 3), K.C.gridq(3, len(q), False)[:, ::-1], K.hexc('#f0aa28'), 'cloth')
    for i in range(n + 1):
        s.turned([(0, .02), (.024, 0), (.024, -.02), (.014, -.035), (.026, -.05), (.03, -.10), (0, -.10)][::-1], GOLD, 'gold', K.at(x0 + i * W, y - .06, top - .075))


def floor(s):
    s.tiles('floor', 7, 6, lambda i, j: ('#a3602c', '#94531f', '#b06a34', '#8a4b1d')[(i * 3 + j * 5 + i * j) % 4], .01, .012, .008, 'planks', brick=True); z = s.B + .012
    for w, h, c, m, t in ((1.32, 1.12, GOLD, 'cloth', .010), (1.24, 1.04, '#2046d8', 'paper', .014), (1.08, .88, '#ffcf4a', 'cloth', .0155)):
        s.fixed.append(s.panel(w, h, c, K.at(s.stand[0], s.stand[1], z), m, t, .16, .003))
    s.fixed.append(art(s, rug(), 1.05, .85, K.at(s.stand[0], s.stand[1], z + .0165), rough=.85, coat=0, corner=.145))
    # stage lights along the front, so he is always lit from his good side
    for i in range(9):
        x = s.cx + (i - 4) * .41
        if abs(x + 1.62) < .1:
            continue
        s.turned([(.062, 0), (.066, .02), (.06, .05), (.035, .075), (0, .08)], GOLD, 'brass', K.at(x, .06, s.B) @ K.turn(-20, 'X')); s.egg((x, .10, s.B + .055), .034, '#ffdf9a', s.glow((0, .5, 5))); s.lamp((x, .18, s.B + .09), (0, 0, .8), K.WARM, .05).visible_glossy = False
    # a box somebody has relabelled in a hurry
    A = K.at(-1.55, .42, s.B) @ K.turn(9, 'Z'); s.box((0, 0, .16), (.44, .36, .30), '#c98a4a', 'paper', .012, A); s.box((0, -.02, .312), (.09, .37, .012), '#e9cf9a', 'rubber', .003, A)
    for x, t in ((-.12, 14), (.12, -9)):
        s.box((x, 0, .318), (.21, .35, .010), '#d79a58', 'paper', .003, A, K.turn(t * .4, 'Y'))
    F = A @ K.wall(0, .0, -.18); s.label('CORES', .135, '#3a2212', F @ K.at(0, .085, 0), 'ink', deep=.002); s.box((0, .087, .004), (.38, .02, .003), RED, 'ink', .001, F, K.turn(4, 'Z')); s.label('hats', .165, RED, F @ K.at(.0, .205, 0) @ K.turn(5, 'Z'), 'ink', deep=.002)


def build(s):
    s.mat('satin', rough=.34, metal=1); grain(s, 'planks', (2.2, 34, 34)); grain(s, 'boards', (34, 2.2, 34)); s.shell('#2748b0', '#5a2e12', side='#2341a0', skirting=GOLD, m='paper'); s.tiles('back', 15, 1, ['#8a4620', '#7c3d1a', '#93501f'], .012, .03, .012, 'boards', 0, .245); s.tiles('back', 5, 1, ['#2b4fc0'], .014, .03, .012, lo=.25)
    for a, low, b in ((-1.41, s.L, 0), (1.05, 1.05, s.R)):
        s.box(((a + b) / 2, FLAT, s.B + .54), (b - a, .05, .045), GOLD, 'brass', .015); s.box(((low + b) / 2, FLAT, s.B + .05), (b - low, .05, .1), '#5a2a10', 'wood', .02)
    for face, x in (('left', s.L), ('right', s.R)):
        s.tiles(face, 6, 1, ['#7c3d1a', '#8a4620'], .012, .02, .008, 'boards', 0, .245); s.box((x, .8, s.B + .54), (.07, 1.6, .045), GOLD, 'brass', .015)
    floor(s); window(s); niche(s); gallery(s); chute(s); console(s); chair(s); pelmet(s)
    for x, c in ((s.L + .035, RED), (s.R - .07, GOLD)):
        s.pipe([(x, 1.44, s.B), (x, 1.44, 5.75), (x, 1.44, 7)], .042, c, 'gloss' if c == RED else 'brass', trim=GOLD if c == RED else STEEL)
    s.alarm(K.wall(1.165, 6.22, FLAT), .05)


if __name__ == '__main__':
    K.run('bridge', build)
