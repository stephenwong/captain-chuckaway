"""Draws the claims office of the crew's ship, which is a broom cupboard. How to run it is at the top of kit.py."""
import math

import kit as K
import numpy as np

INK, RED, PAPER, CARD, GOLD = '#1d2340', '#e8372c', '#fff6e0', '#f3d9a0', '#f2c14e'
UP = (0, 0, 1)


def worn(s, name, under, wear=.36, **look):
    """paint for boxes and planks: its edges are chipped and show 'under', and it has faint patches. A place whose normal is not square to the object is an edge"""
    m = s.mat(name, **look); nt = m.node_tree; N = nt.nodes.new; link = nt.links.new; base = nt.nodes['Principled BSDF'].inputs['Base Color']; paint = base.links[0].from_socket

    def sums(kind, a, b, clamp=False):
        n = N('ShaderNodeMath'); n.operation = kind; n.use_clamp = clamp
        for i, v in enumerate((a, b)):
            if isinstance(v, (int, float)):
                n.inputs[i].default_value = v
            else:
                link(v, n.inputs[i])
        return n.outputs[0]

    def noise(scale, detail):
        n = N('ShaderNodeTexNoise'); n.inputs['Scale'].default_value = scale; n.inputs['Detail'].default_value = detail; link(place, n.inputs['Vector'])
        return n.outputs[0]
    place = N('ShaderNodeNewGeometry').outputs['Position']; n = N('ShaderNodeVectorMath'); n.operation = 'ABSOLUTE'; link(N('ShaderNodeTexCoord').outputs['Normal'], n.inputs[0])
    xyz = N('ShaderNodeSeparateXYZ'); link(n.outputs[0], xyz.inputs[0]); most = sums('MAXIMUM', sums('MAXIMUM', xyz.outputs[0], xyz.outputs[1]), xyz.outputs[2])
    chip = sums('MULTIPLY', sums('SUBTRACT', sums('ADD', sums('MULTIPLY', sums('SUBTRACT', 1, most), wear * 3.4), noise(16, 4)), .86), 16, True)
    old = N('ShaderNodeMix'); old.data_type = 'RGBA'; old.blend_type = 'MULTIPLY'; old.inputs['Factor'].default_value = 1; link(paint, old.inputs['A'])
    tone = sums('ADD', sums('MULTIPLY', noise(4, 4), .5), .75); c = N('ShaderNodeCombineColor')
    for i in range(3):
        link(tone, c.inputs[i])
    link(c.outputs[0], old.inputs['B']); o = N('ShaderNodeMix'); o.data_type = 'RGBA'; link(chip, o.inputs['Factor']); link(old.outputs['Result'], o.inputs['A'])
    o.inputs['B'].default_value = (*K.hexc(under), 1); link(o.outputs['Result'], base)


def cork(s):
    """cork for the wall board: sandy crumbs, some darker and some paler"""
    m = s.mat('cork', rough=.9); nt = m.node_tree; N = nt.nodes.new; link = nt.links.new; base = nt.nodes['Principled BSDF'].inputs['Base Color']; plain = base.links[0].from_socket
    place = N('ShaderNodeNewGeometry').outputs['Position']; crumbs = N('ShaderNodeTexVoronoi'); crumbs.inputs['Scale'].default_value = 78; link(place, crumbs.inputs['Vector'])
    one = N('ShaderNodeSeparateColor'); link(crumbs.outputs['Color'], one.inputs[0]); tone = N('ShaderNodeValToRGB'); tone.color_ramp.interpolation = 'CONSTANT'; link(one.outputs[0], tone.inputs[0]); e = tone.color_ramp.elements
    e.remove(e[1]); e[0].color = (.55, .55, .55, 1)
    for at, v in ((.1, .88), (.45, 1), (.85, 1.2)):
        e.new(at).color = (v, v, v, 1)
    mix = N('ShaderNodeMix'); mix.data_type = 'RGBA'; mix.blend_type = 'MULTIPLY'; mix.inputs['Factor'].default_value = 1; link(plain, mix.inputs['A']); link(tone.outputs[0], mix.inputs['B']); link(mix.outputs['Result'], base)


def stroke(s, pts, r, col, mw, m='ink', n=60, deep=.004):
    """a line drawn on a flat thing. r is its thickness, or a list of them along the line"""
    P = K.spline(np.array(pts, float), n); r = r if np.isscalar(r) else np.interp(np.linspace(0, 1, n), np.linspace(0, 1, len(r)), r)
    return s.sweep(np.c_[P, np.zeros(n)], r, deep, m, K.hexc(col), seg=10, face=UP, mw=mw)


def papers(s, x, y, z, tall, seed, w=.25, d=.32, lean=(0, 0), folders=('#e8372c', '#f2b52e', '#3f7fe0', '#8a4fd0')):
    """a leaning tower of forms, with a coloured folder here and there. Returns the height of its top"""
    r = np.random.default_rng(seed); at = z; i = 0
    while at < z + tall:
        t = r.uniform(.016, .034); f = i % 5 == 3; k = (at - z) / tall; i += 1
        s.box((x + lean[0] * k + r.normal(0, .009), y + lean[1] * k + r.normal(0, .009), at + t / 2), (w + f * .02, d + f * .02, t), folders[(i // 5 + seed) % len(folders)] if f else ('#fff6e0', '#f4e4bf', '#ffffff')[r.integers(3)],
              'enamel' if f else 'paper', .005, rot=K.turn(r.normal(0, 7), 'Z')); at += t + .002
    return at


def form(s, w, h, mw, title=None, lines=4, col=PAPER, rows=.045):
    """a sheet of paper with printed lines"""
    s.panel(w, h, col, mw, 'paper', .006, .012, .002); top = h / 2 - .05
    if title:
        s.label(title, .07, INK, mw @ K.at(0, top - .01, .006), 'ink', deep=.002, width=w * .82); top -= .075
    for i in range(lines):
        stroke(s, [(-w * .38, top - i * rows), (w * (.38 if i % 3 != 2 else .1), top - i * rows)], .006, '#8d97b8', mw @ K.at(0, 0, .007), n=4)


def thief(s, mw):
    """Clause's drawing of the thief: tall, dashing, and with a truly magnificent moustache"""
    p = mw @ K.at(0, 0, .010); q = mw @ K.at(0, 0, .016); u = mw @ K.at(0, 0, .022)
    s.panel(.44, .66, '#fffaf0', mw, 'paper', .008, .012, .002)
    s.plate([(-.055, -.12), (.055, -.12), (.075, .02), (.045, .05), (-.045, .05), (-.075, .02)], '#fffaf0', p, 'paper', .003, .001)      # a striped jumper on a very long body
    for i in range(4):
        w = .058 + .005 * i; stroke(s, [(-w, -.10 + .04 * i), (w, -.10 + .04 * i)], .011, INK, q, n=6)
    for x in (-1, 1):
        stroke(s, [(x * .03, -.12), (x * .034, -.2), (x * .036, -.27), (x * .075, -.275)], .011, INK, q)
    stroke(s, [(-.07, .02), (-.13, -.04), (-.085, -.09)], .010, INK, q); stroke(s, [(.07, .02), (.12, -.01), (.135, -.075)], .010, INK, q)
    s.plate([(.14 + .058 * math.cos(a) * (1 - .25 * math.sin(a)), -.135 + .066 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 28, False)], '#b9772f', q, 'ink', .003, .001)
    s.plate([(.14 + .026 * math.cos(a), -.14 + .026 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 20, False)], '#35d0e8', u, 'gloss', .003, .001)      # with a core in his sack
    face = [(.082 * math.cos(a), .148 + .108 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 40, False)]; s.plate(face, '#ffc58f', p, 'ink', .004, .001); stroke(s, face + face[:1], .006, INK, q, n=90)
    s.plate([(-.092, .165), (.092, .165), (.095, .205), (.05, .215), (0, .2), (-.05, .215), (-.095, .205)], INK, q, 'ink', .003, .001)
    for x in (-1, 1):
        s.plate([(x * .038 + .02 * math.cos(a), .188 + .013 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 16, False)], '#ffffff', u, 'ink', .002, .0005); stroke(s, [(x * .038 + .006, .194), (x * .038 + .006, .184)], .006, INK, u, n=4)
        stroke(s, [(0, .118), (x * .05, .088), (x * .115, .085), (x * .168, .125), (x * .165, .172), (x * .132, .168), (x * .138, .142)], [.012, .032, .034, .021, .013, .009, .006], '#7a3512', u, deep=.007)
    s.plate([(-.082, .236), (.082, .236), (.064, .314), (-.064, .314)], INK, q, 'ink', .003, .001); s.plate([(-.080, .252), (.080, .252), (.075, .272), (-.075, .272)], RED, u, 'ink', .002, .0005); stroke(s, [(-.135, .243), (-.07, .236), (.07, .236), (.135, .243)], [.010, .015, .015, .010], INK, u, deep=.005)
    stroke(s, [(-.185, -.27), (-.185, .29)], .006, RED, q, n=8)
    for y, k in ((-.275, 1), (.295, -1)):
        stroke(s, [(-.205, y + k * .032), (-.185, y)], .006, RED, q, n=4); stroke(s, [(-.165, y + k * .032), (-.185, y)], .006, RED, q, n=4)
    s.label('TALL', .075, RED, q @ K.at(-.116, -.180, 0) @ K.turn(90, 'Z'), 'ink', deep=.002)


def tag(s, text, mw, col=CARD, size=.082):
    """a luggage tag with a hole in it"""
    w, h = .37, .15; s.plate([(-w / 2 + .05, -h / 2), (w / 2, -h / 2), (w / 2, h / 2), (-w / 2 + .05, h / 2), (-w / 2, h / 4), (-w / 2, -h / 4)], col, mw, 'paper', .012, .004)
    s.pipe_ring(.016, .006, RED, mw @ K.at(-w / 2 + .035, 0, .013), 'enamel', 24)
    return s.label(text, size, INK, mw @ K.at(.045, 0, .012), 'ink', 'fredoka', .002, width=.25)


def board(s):
    """the wall board: empty at first, and full of evidence at level 2"""
    x0, x1, z0, z1, y = .93, 2.24, .67, 1.41, 1.565; c = ((x0 + x1) / 2, (z0 + z1) / 2); at = lambda x, z, up=0: K.wall(x, z, y - .045 - up)      # noqa: E731
    s.box((c[0], y, c[1]), (x1 - x0, .06, z1 - z0), '#ba8850', 'cork', .02)
    for z in (z0, z1):
        s.box((c[0], y - .02, z), (x1 - x0 + .07, .09, .06), '#c98a3c', 'planks', .018)
    for x in (x0, x1):
        s.box((x, y - .025, c[1]), (.06, .09, z1 - z0 + .07), '#c98a3c', 'planks', .018)
    s.rod((1.35, y - .19, 1.475), (1.98, y - .19, 1.475), .035, GOLD, 'brass'); s.rod((1.40, y - .19, 1.448), (1.93, y - .19, 1.448), .018, '#fff0c8', s.glow((0, .05, 3)))
    for x in (1.45, 1.88):
        s.pipe([(x, y - .02, 1.42), (x, y - .1, 1.50), (x, y - .19, 1.49)], .010, GOLD, 'brass', .05, False)
    s.lamp((1.50, y - .62, 1.62), (0, 0, 7), K.WARM, .5, (1.45, y, .95))

    a = len(s.objects); form(s, .36, .5, at(1.19, 1.05) @ K.turn(3, 'Z'), None, 0); s.label('?', .42, '#8d97b8', at(1.19, 1.05, .007) @ K.turn(3, 'Z'), 'ink', deep=.002)
    s.egg((1.19, y - .07, 1.27), .02, RED, 'gloss')
    s.panel(.27, .33, '#e4c08c', K.wall(1.93, 1.03, y - .029) @ K.turn(-4, 'Z'), 'cork', .004, .01, .001)      # a notice hung here for years. Only its corner and its pins are left
    s.plate([(-.045, .035), (.035, .042), (.012, .004), (-.012, -.008), (-.032, -.045)], PAPER, at(1.835, 1.165) @ K.turn(-4, 'Z'), 'paper', .006, .001)
    for x, z, c in ((1.822, 1.180, '#ffd23f'), (2.045, 1.165, '#46e08a'), (1.58, 1.24, '#ffd23f')):
        s.egg((x, y - .06, z), .02, c, 'gloss')
    for o in s.objects[a:]:
        s.show(o, (0, 1))
    a = len(s.objects); pins = [(1.375, 1.375), (1.460, 1.288), (1.856, 1.258), (2.135, 1.03), (1.66, .86), (1.47, .78)]
    thief(s, at(1.185, 1.035) @ K.turn(2, 'Z')); tag(s, 'Chuck away', at(1.60, 1.27) @ K.turn(-7, 'Z')); tag(s, 'B\u0131n th\u0131s', at(2.0, 1.27) @ K.turn(6, 'Z'), '#ffe9ad', .095)
    for i in (-.015, .120):      # every i is dotted with a tiny moustache
        for q in (-1, 1):
            stroke(s, [(i, .030), (i + q * .012, .025), (i + q * .024, .034)], [.007, .006, .002], INK, at(2.0, 1.27, .014) @ K.turn(6, 'Z'), n=12, deep=.002)
    form(s, .2, .24, at(2.045, .915) @ K.turn(-5, 'Z'), 'CLAIM 1', 3)
    for i, j in ((0, 1), (1, 4), (2, 4), (2, 3), (4, 5), (5, 0)):
        p, q = [np.array((pins[k][0], y - .085, pins[k][1])) for k in (i, j)]; s.cable(p, q, .012, .0055, '#ff3a2a', 'enamel')
    a1, b1, c1, d1 = (2.135, y - .085, 1.035), (2.20, 1.11, .80), (2.30, .99, .64), (2.545, .455, .86)      # the string leads to a drawer, and then to the mop
    for p, q, sag in ((a1, b1, .03), (b1, c1, .01), (c1, d1, .07), ((1.47, y - .085, .78), (1.06, 1.20, .725), .04)):
        s.cable(p, q, sag, .0055, '#ff3a2a', 'enamel')
    s.egg((1.06, 1.20, .73), .023, '#ffd23f', s.glow((0, 0, 1.1))); s.pipe_ring(.022, .008, '#ff3a2a', K.at(2.527, .466, .86), 'enamel', 24)
    for i, (x, z) in enumerate(pins):
        s.egg((x, y - .085, z), .023, ('#ff4b3a', '#ffd23f', '#46e08a')[i % 3], s.glow((0, 0, 1.1)))
    for o in s.objects[a:]:
        s.show(o, (2,))


def cabinet(s):
    """three filing drawers. Nearly is much the fullest"""
    x, y, w, d, tall = 2.445, 1.365, .43, .44, .96; blue = '#4a6fc0'; front = y - d / 2
    s.box((x, y, tall / 2 + .02), (w, d, tall), blue, 'paint', .025); s.box((x, front + .02, .03), (w - .04, .03, .05), INK, 'rubber', .01)
    for i, (name, wide, left) in enumerate((('PIRATES', .31, 0), ('NEARLY', .31, 0), ('YES', .19, .08))):
        z = .20 + i * .295; out = .17 if i == 1 else 0; f = front - .02 - out
        s.box((x, f, z), (w - .05, .045, .265), '#5b82d6', 'paint', .02)
        if out:
            for q in (-1, 1):
                s.box((x + q * (w / 2 - .045), f + out / 2, z - .02), (.018, out, .2), '#38549a', 'paint', .005)
            for k, c in enumerate(('#fff6e0', '#f2b52e', '#fff6e0', '#e8372c', '#ffffff', '#8a4fd0', '#fff6e0')):
                s.box((x + (-1) ** k * .012, f + .04 + k * .02, z + .075 + (k * 7 % 4) * .014), (.31, .010, .23), c, 'paper', .004, rot=K.turn((-1) ** k * 4 + k - 3, 'Y') @ K.turn(-8, 'X'))
        mw = K.wall(x - left, z + .035, f - .022); s.panel(wide, .125, GOLD, mw, 'brass', .012, .02, .005); s.panel(wide - .025, .10, PAPER, mw @ K.at(0, 0, .008), 'paper', .008, .01, .002)
        s.label(name, .085, RED if i == 1 else INK, mw @ K.at(0, 0, .016), 'ink', deep=.002, width=wide - .06)
        x -= left; s.pipe([(x - .07, f - .02, z - .07), (x - .07, f - .055, z - .075), (x + .07, f - .055, z - .075), (x + .07, f - .02, z - .07)], .012, GOLD, 'brass', .03, False); x += left
    m = K.wall(2.36, tall + .115, 1.19); s.box((2.36, 1.25, tall + .115), (.3, .13, .19), '#2a2f4c', 'enamel', .03); s.panel(.255, .135, '#0c0a18', m @ K.at(0, 0, -.002), 'gloss', .008, .02, .003)
    s.label('CLAIM 1', .10, '#ff3524', m @ K.at(0, 0, .007), s.glow((.02, .05, 1.6), body=.12), deep=.003, width=.215)


def broom(s, a, b, col, band):
    """a broom standing on its head from a to b, with its bristles at b, spread out like a fan towards the viewer"""
    s.rod(a, b, .017, col, 'wood'); r = np.random.default_rng(4); up = K.Vector(np.subtract(b, a)).normalized(); side = K.Vector((1, 0, 0)); side = (side - up * side.dot(up)).normalized()
    A = K.at(*b) @ K.Matrix((side, up.cross(side), up)).transposed().to_4x4(); wide = lambda k: .040 + .078 * k ** 1.25; deep = lambda k: .034 + .018 * k      # noqa: E731
    s.turned([(.02, -.05), (.045, -.03), (.06, .03), (.058, .06), (0, .065)], band, 'gloss', A)
    k = np.linspace(0, .8, 9); s.sweep(np.c_[0 * k, 0 * k, .03 + .25 * k], wide(k) * .85, deep(k) * .8, 'fabric', K.hexc('#b87a1c'), face=(0, 1, 0), mw=A)
    for i in range(210):
        t, q = r.uniform(0, 2 * math.pi), math.sqrt(r.uniform()); x, y = q * math.cos(t), q * math.sin(t); k = np.linspace(0, 1, 12)
        s.sweep(np.c_[x * wide(k), y * deep(k), .03 + k * (.255 - .045 * x * x + r.normal(0, .008))], .0085 * (1 - .4 * k), .0085 * (1 - .4 * k), 'fabric', K.hexc('#f7bd3c') * r.uniform(.68, 1.05), seg=6, mw=A)
    for h in (.088, .122):      # the binding sits tight on the bristles
        k = (h - .03) / .25; c = np.linspace(0, 2 * math.pi, 49); s.sweep(np.c_[(wide(k) + .008) * np.cos(c), (deep(k) + .008) * np.sin(c), 0 * c + h], .0085, .0085, 'enamel', K.hexc(RED), seg=12, face=UP, mw=A)


def mop(s, a, b):
    """a mop in a bucket, hair side up. Clause thinks that it knows something"""
    s.rod(a, b, .019, '#e0a350', 'wood'); A = K.aim(b, np.subtract(b, a)); r = np.random.default_rng(9)
    s.turned([(.02, -.07), (.04, -.06), (.05, 0), (.04, .035), (0, .04)], '#3f7fe0', 'gloss', A)
    for i in range(46):
        t = i * 2.39996; q = math.sqrt((i + .5) / 46); wide = .055 + .115 * q; drop = .06 + .20 * q + r.normal(0, .012); top = .10 * (1 - q * q) + .055; c, d = math.cos(t), math.sin(t)
        P = K.spline(np.array([(0, 0, .02), (c * wide * .45, d * wide * .45, top), (c * wide * .95, d * wide * .95, top - drop * .35), (c * wide * 1.08, d * wide * 1.08, top - drop)]), 26)
        s.sweep(P, .021, .021, 'fabric', K.hexc('#b39f7c'), K.hexc('#e6d9ba'), 10, 4, .16, 16, (.3, .2, .9), A)


def bucket(s, x, y):
    """the mop's bucket, and the card that Clause gave it"""
    A = K.at(x, y, 0); s.turned([(0, 0), (.118, 0), (.125, .012), (.165, .27), (.18, .28), (.18, .295), (.155, .295), (.112, .03), (0, .03)], RED, 'enamel', A)
    s.turned([(.1385, .10), (.143, .105), (.152, .165), (.1505, .17)], PAPER, 'enamel', A); s.turned([(.151, .235), (0, .24)], '#7fd4e6', 'drop', A)
    s.pipe([(x - .176, y - .02, .26), (x - .15, y - .13, .20), (x, y - .20, .175), (x + .15, y - .13, .20), (x + .176, y - .02, .26)], .008, '#d9dde8', 'steel', .08, False)
    r = np.random.default_rng(2)
    for i in range(16):
        t = r.uniform(0, 2 * math.pi); q = .05 + r.uniform(0, .085); s.egg((x + q * math.cos(t), y + q * math.sin(t), .25 + r.uniform(0, .02)), r.uniform(.018, .038), '#f4fbff', 'gloss')


def desk(s):
    """a desk for somebody much smaller, with the stamp. It stands in front of the crew"""
    a = len(s.objects); x, y, w, d, top = 1.165, .15, .62, .27, .40; wood, dark = '#dd9242', '#b06a2e'
    s.box((x, y, top), (w + .05, d + .03, .05), wood, 'planks', .018); s.box((x, y - .07, .235), (w - .08, .03, .29), dark, 'planks', .01)
    for q in (-1, 1):
        for v in (-1, 1):
            s.turned([(0, 0), (.022, 0), (.03, .03), (.02, .07), (.028, .14), (.034, .2), (.024, .25), (.032, .30), (.032, .38), (0, .38)], wood, 'wood', K.at(x + q * (w / 2 - .035), y + v * (d / 2 - .035), 0), 24); s.rod((x + q * (w / 2 - .035), y + v * (d / 2 - .035), 0), (x + q * (w / 2 - .035), y + v * (d / 2 - .035), .035), .031, GOLD, 'brass')
    m = K.wall(x, .235, y - .087) @ K.turn(-2, 'Z'); s.panel(.48, .225, '#2f8a58', m, 'paint', .014, .03, .005); s.label('BROOMS', .125, PAPER, m @ K.at(0, .045, .014), 'enamel', deep=.003, width=.40)
    for q in (-.215, .215):
        s.screw((x + q, y - .10, .285), .012)
    n = m @ K.at(.0, -.045, .02) @ K.turn(5, 'Z'); s.panel(.43, .125, PAPER, n, 'paper', .006, .008, .002); s.label('CLAIMS', .115, '#5b35b0', n @ K.at(0, -.002, .006), 'ink', deep=.002, width=.35)
    for q in (-1, 1):
        s.panel(.10, .035, '#e8cf7a', n @ K.at(q * .21, .045, .005) @ K.turn(q * -40, 'Z'), 'cloth', .005, .004, .001)
    t = top + .025; h = papers(s, x - .205, y + .01, t, .10, 5, .19, .2); s.label('NO', .13, RED, K.at(x - .205, y + .0, h + .001) @ K.turn(8, 'Z'), 'ink', deep=.002)
    s.box((x + .035, y + .02, t + .018), (.21, .15, .034), '#3a2a6a', 'enamel', .012); s.box((x + .035, y + .02, t + .036), (.175, .115, .012), '#8a4fd0', 'velvet', .005)      # the ink pad and the big stamp
    A = K.at(x + .045, y + .02, t + .045) @ K.turn(9, 'Y'); s.box((0, 0, .025), (.16, .10, .05), '#d9883e', 'planks', .014, A); s.box((0, 0, .0), (.165, .105, .016), RED, 'rubber', .005, A)
    s.turned([(.028, .045), (.034, .055), (.020, .075), (.016, .11), (.026, .135), (.046, .155), (.052, .185), (.040, .215), (0, .226)], RED, 'gloss', A); s.pipe_ring(.024, .007, GOLD, A @ K.at(0, 0, .066))
    B = K.at(x + .235, y + .0, t); s.turned([(0, 0), (.062, 0), (.062, .012), (.05, .016), (0, .017)], INK, 'gloss', B); s.turned([(.054, .020), (.053, .035), (.042, .058), (.02, .070), (0, .073)], GOLD, 'gold', B); s.egg((x + .235, y, t + .082), .012, GOLD, 'gold')
    s.in_front(*s.objects[a:])


def build(s):
    worn(s, 'paint', '#dfe3f0', .41, rough=.32, coat=.5); worn(s, 'planks', '#f3cd92', .42, rough=.42, coat=.35); worn(s, 'wall', '#c9b78a', .41, rough=.45, coat=.3); worn(s, 'side', '#86a35c', .27, rough=.8); cork(s)
    s.MT['side'].node_tree.nodes['Principled BSDF'].inputs['Specular IOR Level'].default_value = .15      # the eye sees this wall nearly edge-on, where any shine turns it to glass
    green = ['#5f9140', '#578639', '#66994a']; s.shell('#2e4a22', '#4a2a18', side='#2e4a22', skirting=None)
    s.tiles('back', 9, 1, lambda i, j: green[i * 5 % 3], .014, m='wall', lo=.03); s.tiles('right', 7, 1, lambda i, j: green[i * 5 % 3], .014, m='side', lo=.03)
    s.tiles('floor', 8, 1, lambda i, j: ('#80503f', '#724539', '#8d5a48')[i * 5 % 3], .012, r=.008, m='planks').location.z = -.03      # so that the crew stand on the boards, not in them
    s.fixed[1].location.z -= .03
    s.box((s.cx, 1.57, .05), (s.w, .07, .11), '#d9a441', 'planks', .022); s.box((s.R - .03, .65, .05), (.07, 1.9, .11), '#d9a441', 'planks', .022)
    s.rivets([(s.L + s.w * (i + .5) / 9, 1.57, z) for i in range(9) for z in (.16, .62)], .010, '#c9ced8', 'steel')
    form(s, .24, .32, K.at(1.57, 1.30, .002) @ K.turn(24, 'Z'), 'FORM', 4)
    board(s); cabinet(s); desk(s)
    broom(s, (2.44, 1.50, .1), (2.525, 1.49, 1.20), '#d98a3c', '#8a4fd0')
    mop(s, (2.45, .42, .06), (2.575, .50, 1.16)); bucket(s, 2.47, .43)
    m = K.wall(2.47, .15, .235) @ K.turn(-4, 'Z') @ K.turn(-12, 'X'); s.panel(.29, .125, PAPER, m, 'paper', .008, .012, .002); s.label('WITNESS', .09, INK, m @ K.at(0, 0, .008), 'ink', deep=.002, width=.25)
    papers(s, .99, 1.32, 0, .70, 1, lean=(.03, 0)); papers(s, 1.10, .92, 0, .44, 2, .24, .28, lean=(-.02, 0)); papers(s, .95, .60, 0, .22, 3)
    s.pipe([(.7, 1.50, .50), (1.62, 1.50, .50), (1.62, 1.50, .28), (2.8, 1.50, .28)], .042, '#e8935a', 'brass')
    s.pipe_ring(.075, .015, RED, K.wall(1.30, .50, 1.40), 'gloss', 40); s.rod((1.30, 1.50, .50), (1.30, 1.39, .50), .018, GOLD, 'brass')
    for q in (0, 60, 120):
        s.rod(*[K.wall(1.30, .50, 1.40) @ K.turn(q, 'Z') @ K.Vector((v, 0, 0)) for v in (-.07, .07)], .009, RED, 'gloss')
    mat = K.at(2.02, .19, .001) @ K.turn(-3, 'Z'); s.panel(.60, .28, '#6a3fa8', mat, 'fabric', .014, .04, .006); s.panel(.55, .235, '#7d4fc0', mat @ K.at(0, 0, .010), 'fabric', .006, .03, .003)
    s.label('NO PIRATES', .20, '#ffe08a', mat @ K.at(0, 0, .016), 'fabric', deep=.003, width=.50)
    x, y, z = 2.225, .58, 1.70; s.rod((x, y, z + .13), (x, y, 2.3), .010, INK, 'rubber'); s.turned([(.034, .055), (.038, .06), (.036, .11), (.024, .13), (0, .135)], GOLD, 'brass', K.at(x, y, z))      # one bare bulb
    o = s.turned([(0, -.078), (.03, -.072), (.055, -.050), (.066, -.015), (.060, .018), (.042, .046), (.032, .066), (0, .07)], '#ffe2a0', s.glow((.03, 6, 7)), K.at(x, y, z)); o.visible_shadow = False; s.lamp((x, y, z), (0, 14, 11), K.WARM, .08)
    s.cable((x + .036, y, z + .09), (x + .05, y, z - .18), 0, .0035, PAPER, 'cloth'); s.egg((x + .05, y, z - .19), .016, RED, 'gloss')
    s.alarm(K.at(s.R - .03, .98, 1.30) @ K.turn(-90, 'Y'), .055)
    s.lights(); s.sc.collection.objects[-1].location.y = -.3      # the violet lamp is so near the right wall that its light stopped there in a hard line. Further forward, the line is out of sight


K.run('office', build, lights=False)
