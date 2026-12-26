"""Draws Pip's engine room on the crew's ship. How to run it is at the top of kit.py.

The two dark plates on the back wall stay bare, because the game puts the twelve core sockets there. Anything in
front of them stays below the line z = .95 - .5 * y, which is where the lowest sockets begin for the viewer.
"""
import math

import numpy as np

import kit as K
from mathutils import Vector

WALL, PLATE, TEAL, DEEP_TEAL, COPPER = '#8c3b41', '#54243c', '#1f8a90', '#12565f', '#e98048'
TAPE, CREAM, GOLD, RED, NAVY = '#f5bb22', '#fff0d2', '#f2c14e', '#e23a2e', '#1b2547'
ENGINE = (-1.0, .9)                             # the middle of the big round engine, on the back wall
MUGS = ['#ff6f9f', '#fff0d2', '#3f8cf0', '#4fc26b', '#ffc62e', '#e23a2e', '#9a6bf0', '#35b8b4']


# ------------------------------------------------------------------ worn paint, wood and tape
def aged(s, name, chip='#f0dfc0', wear=1, grime=.55, grain=0, **look):
    """a material with paint knocked off its edges, dirt in its corners and, with grain=1, lines of wood along X"""
    m = s.mat(name, **look); nt = m.node_tree; N, link = nt.nodes.new, nt.links.new; base = nt.nodes['Principled BSDF'].inputs['Base Color']; col = base.links[0].from_socket

    def sums(kind, a, b, c=0):
        n = N('ShaderNodeMath'); n.operation = kind
        for i, v in enumerate((a, b, c)):
            if isinstance(v, (int, float)):
                n.inputs[i].default_value = v
            else:
                link(v, n.inputs[i])
        return n.outputs[0]

    def step(v, a, b):
        n = N('ShaderNodeMapRange'); n.interpolation_type = 'SMOOTHSTEP'; link(v, n.inputs[0]); n.inputs[1].default_value = a; n.inputs[2].default_value = b
        return n.outputs[0]

    def blend(a, b, t):
        n = N('ShaderNodeMix'); n.data_type = 'RGBA'; link(t, n.inputs[0]); link(a, n.inputs[6])
        if isinstance(b, str):
            n.inputs[7].default_value = (*K.hexc(b), 1)
        else:
            link(b, n.inputs[7])
        return n.outputs[2]

    def noise(scale, where):
        n = N('ShaderNodeTexNoise'); n.inputs['Scale'].default_value = scale; n.inputs['Detail'].default_value = 3; link(where, n.inputs['Vector'])
        return n.outputs[0]

    def corners(wide, inside):
        n = N('ShaderNodeAmbientOcclusion'); n.samples = 8; n.inside = n.only_local = inside; n.inputs['Distance'].default_value = wide
        return sums('SUBTRACT', 1, n.outputs['AO'])
    place = N('ShaderNodeNewGeometry').outputs['Position']
    if grain:
        long = N('ShaderNodeVectorMath'); long.operation = 'MULTIPLY'; link(N('ShaderNodeTexCoord').outputs['Object'], long.inputs[0]); long.inputs[1].default_value = (1.6, 26, 26)
        col = blend(col, '#2a1208', sums('MULTIPLY', step(noise(1, long.outputs[0]), .42, .72), .5 * grain))
    col = blend(col, '#120a18', sums('MULTIPLY', step(corners(.14, False), .25, .95), grime))
    col = blend(col, '#120a18', sums('MULTIPLY', step(noise(4, place), .52, .75), grime * .3))
    if wear:                                    # an edge is where the far side of the thing is close behind the surface
        edge = sums('MULTIPLY_ADD', noise(38, place), .9, sums('MULTIPLY', corners(.022, True), wear))
        col = blend(col, chip, step(edge, .80, .88))
    link(col, base)


def tape(s, w, h, mw, col=TAPE, seed=0):
    """strip of tape with torn ends, stuck flat"""
    r = np.random.default_rng(seed); n = 5; t = np.linspace(-1, 1, n)
    P = [(w / 2 + (.012 if i % 2 else 0) + r.random() * .006, y * h / 2) for i, y in enumerate(t)] + [(-w / 2 - (.012 if i % 2 else 0) - r.random() * .006, y * h / 2) for i, y in enumerate(t[::-1])]
    return s.plate(P, col, mw, 'tape', .006, .003)


def warmth(s, p, watts, col, size):
    """light at level 2 only, with no bright disc of it mirrored in the dome or the floor"""
    s.lamp(p, (0, 0, watts), col, size).visible_glossy = False


def bandage(s, a, b, r, seed=0):
    """tape wound round a pipe between a and b"""
    a, b = Vector(a), Vector(b); n = 3
    for i in range(n):
        p, q = a.lerp(b, i / n * .92), a.lerp(b, (i + 1.15) / n * .92); tilt = r * .1 * Vector((1, .5, 1)) * (1 if (i + seed) % 2 else -1); tilt -= (b - a) * tilt.dot(b - a) / (b - a).length_squared
        s.rod(p - tilt, q + tilt, r * (1.13 + .05 * (i % 2)), ('#f5bb22', '#e2a312', '#f8c93e')[(i + seed) % 3], 'tape', rnd=.005)


# ------------------------------------------------------------------ the engine
def engine(s):
    cx, cz = ENGINE; W = K.wall(cx, cz); y = 1.45
    s.box((cx, 1.47, .16), (1.12, .24, .32), DEEP_TEAL, 'worn', .05)
    s.box((cx, 1.45, .325), (1.16, .27, .032), GOLD, 'brass', .014)
    for sx in (-1, 1):                          # the furnace shows through the vents on each side of Pip's legs
        A = K.wall(cx + sx * .4, .165, 1.355); s.panel(.27, .19, '#1a0d14', A, 'enamel', .012, .03); hot = s.glow((.05, .12, 1.2), body=.35)
        for i in range(3):
            s.panel(.21, .032, '#ff7a1c', A @ K.at(0, (i - 1) * .056, .012), hot, .008, .014, .003)
        s.rivets([(cx + sx * .4 + a * .155, 1.345, .165 + b * .115) for a in (-1, 1) for b in (-1, 1)], .013)
        warmth(s, (cx + sx * .4, 1.0, .24), 11, (1, .42, .12), .3)
    spark = s.glow((0, .15, 3.6), body=.5)        # a little light on each cylinder
    for k in range(7):
        a = math.radians(90 + (k - 3) * 48); d, t = Vector((math.cos(a), 0, math.sin(a))), Vector((-math.sin(a), 0, math.cos(a))); c = Vector((cx, y, cz))
        s.rod(c + d * .38, c + d * .6, .088, '#7f8aa3', 'steel')
        for i in range(5):
            s.rod(c + d * (.435 + i * .032), c + d * (.453 + i * .032), .126 - .004 * i, '#dfe4f0', 'steel', rnd=.007)
        s.turned([(.108, 0), (.114, .012), (.112, .032), (.095, .05), (.05, .06), (0, .062)], RED, 'worngloss', K.aim(c + d * .588, d))
        side = t * (.075 if math.cos(a) <= 0 else -.075); f = lambda r, yy: c + d * r + side + Vector((0, yy - y, 0))
        s.pipe([f(.61, 1.43), f(.61, 1.335), f(.40, 1.335), f(.40, 1.43)], .022, COPPER, 'copper', .045, collars=False)
        q = c + d * .618 + Vector((0, -.108, 0)); s.rod(q, q + Vector((0, .03, 0)), .034, GOLD, 'brass', rnd=.005); s.egg(q, .024, '#ffe9a8', spark)
    s.turned([(.445, 0), (.445, .10), (.44, .13), (.42, .15), (.40, .155), (0, .156)], DEEP_TEAL, 'worn', W)
    s.pipe_ring(.408, .024, GOLD, W @ K.at(0, 0, .16))
    s.turned([(.385, .15), (.375, .18), (.33, .215), (.24, .245), (.12, .262), (0, .266)], TEAL, 'dome', W, 96)
    s.pipe_ring(.343, .013, '#ff9a2a', W @ K.at(0, 0, .206), s.glow((.02, .08, 1.15), body=.4)); warmth(s, (cx, 1.2, cz), 4, (1, .66, .3), .3)
    for a, q, n in ((152, 70, 1), (152, -8, 2), (-28, 60, 3)):       # it is mostly tape
        d = math.radians(a); tape(s, .2, .052, W @ K.aim((.345 * math.cos(d), .345 * math.sin(d), .214 + .004 * n), (.35 * math.cos(d), .35 * math.sin(d), 1)) @ K.turn(q, 'Z'), seed=n)
    s.rivets([(cx + .426 * math.cos(q), 1.452, cz + .426 * math.sin(q)) for q in np.linspace(0, 2 * np.pi, 20, endpoint=False) + .16], .015)


def pipes(s):
    """copper pipes over the sockets, with windows that glow when the fuel runs, and a row of little fans"""
    z, y = 1.473, 1.46
    s.rod((-2.44, 1.6, z), (-2.44, 1.55, z), .09, GOLD, 'brass')
    s.pipe([(-2.44, 1.6, z), (-2.44, y, z), (-1.5, y, z), (-1.5, y, 1.34)], .046, COPPER, 'copper', .07)
    s.pipe([(-.5, y, 1.34), (-.5, y, z), (.585, y, z), (.585, y, .0)], .046, COPPER, 'copper', .09)
    run, fizz = s.glow((.03, .1, .62), .1, .4), s.glow((.01, .08, 1.4), .1, .3); up = Vector((0, -.92, .39)); pick = np.random.default_rng(3)
    for x in (-2.07, -.02):
        s.rod((x - .15, y, z), (x + .15, y, z), .049, '#ff6a08', run)
        for i in (-1, -.33, .33, 1):
            s.rod((x + i * .15 - .011, y, z), (x + i * .15 + .011, y, z), .058, GOLD, 'brass', rnd=.006)
        for i in range(9):                      # bubbles in the fuel
            a = pick.uniform(-.75, .75); q = Vector((x - .128 + i * .032, y, z)) + .047 * (math.cos(a) * up + math.sin(a) * Vector((0, .39, .92))); s.egg(q, (.006, .010, .013)[i * 2 % 3], '#ffc860', fizz)
        warmth(s, (x, 1.3, z - .02), 2.5, (1, .5, .12), .12)
    bandage(s, (-1.80, y, z), (-1.64, y, z), .046); bandage(s, (.585, y, 1.12), (.585, y, .98), .046, 1); bandage(s, (.25, y, z), (.38, y, z), .046, 1)
    for i, h in enumerate((.42, .76, 1.10)):    # fans. The game turns them at level 2, so they stay sharp here
        A = K.wall(-2.605, h, 1.57); s.rod((0, 0, 0), (0, 0, .02), .1, '#2a1626', 'enamel', mw=A); s.pipe_ring(.094, .016, GOLD if i % 2 == 0 else COPPER, A @ K.at(0, 0, .03))
        s.show(s.rod((0, 0, .02), (0, 0, .024), .084, '#1a9fb4', s.glow((0, 0, .4)), mw=A), (2,))
        for b in range(4):
            Q = A @ K.turn(b * 90 + 20 + i * 25, 'Z'); s.egg((.047, 0, .034), (.038, .025, .008), CREAM, mw=Q, rot=K.turn(28, 'X'))
        s.egg((0, 0, .034), (.024, .024, .018), RED, 'gloss', A)


def gauge(s, p, r, needle, face=CREAM):
    """dial with a green part, a red part and a needle, lit from level 1. needle is degrees from straight up"""
    A = K.wall(p[0], p[2], p[1]); s.rod((0, 0, -.05), (0, 0, .015), r * 1.02, NAVY, 'enamel', mw=A); s.pipe_ring(r, r * .16, GOLD, A @ K.at(0, 0, .012)); s.rod((0, 0, 0), (0, 0, .018), r * .95, face, s.glow((.05, .16, .3)), rnd=.003, mw=A)
    for a, b, c in ((-125, -5, '#38b868'), (5, 60, '#ffb21c'), (70, 125, RED)):
        q = np.radians(np.linspace(a, b, 12)); P = [(r * .8 * math.sin(v), r * .8 * math.cos(v)) for v in q] + [(r * .58 * math.sin(v), r * .58 * math.cos(v)) for v in q[::-1]]
        s.plate(P, c, A @ K.at(0, 0, .018), 'enamel', .003, .001)
    s.plate([(-.09 * r, -.15 * r), (.09 * r, -.15 * r), (.03 * r, .74 * r), (-.03 * r, .74 * r)], '#20142a', A @ K.turn(-needle, 'Z') @ K.at(0, 0, .024), 'enamel', .005, .002); s.egg((0, 0, .028), (r * .15, r * .15, .012), RED, 'gloss', A)


def gauges(s):
    x, y = -1.49, 1.02; s.pipe([(x, y, 0), (x, y, .96), (x - .0, 1.4, .96)], .03, COPPER, 'copper', .06)
    s.rod((x, y, 0), (x, y, .03), .075, GOLD, 'brass'); gauge(s, (x, .95, .82), .092, 62); gauge(s, (x, .95, .57), .075, -70)


# ------------------------------------------------------------------ the workbench on the left
def spanner(s, mw, k=1, col='#e3e8f4'):
    """open at the top, with a ring at the bottom"""
    s.panel(.036 * k, .24 * k, col, mw, 'steel', .016, .01); q = np.radians(np.linspace(125, 415, 22)); R = .05 * k
    s.plate([(R * math.cos(a), R * math.sin(a)) for a in q] + [(.019 * k, .0), (-.019 * k, .0)], col, mw @ K.at(0, .135 * k, 0), 'steel', .02, .005); s.pipe_ring(.034 * k, .013 * k, col, mw @ K.at(0, -.135 * k, .01), 'steel')


def old_core(s, p, r=.1):
    """the last old core: patchy, cracked and held together with a plaster, clamped in a cradle and wired to the engine"""
    x, y, z = p; a = np.linspace(0, np.pi, 90); t = np.linspace(0, 2 * np.pi, 160, endpoint=False); A, T = np.meshgrid(a, t, indexing='ij'); D = np.stack([np.sin(A) * np.cos(T), np.sin(A) * np.sin(T), -np.cos(A)], -1)
    w = np.sin(D[..., 0] * 5 + 2.2 * np.sin(D[..., 2] * 4 + 1)) + np.sin(D[..., 2] * 7 + 2 * np.sin(D[..., 1] * 5)); c = K.mix(K.hexc('#0a4a63'), K.hexc('#35d6e0'), K.sst(-1.2, 1, w)); c = K.mix(c, K.hexc('#eaffff'), K.sst(1.1, 1.9, w))
    s.obj((D * r).reshape(-1, 3), K.C.gridq(90, 160, True), c.reshape(-1, 3), s.glow((1.9, 1.5, 1.5)), K.at(x, y, z)); s.lamp((x, y - .2, z + .22), (5, 2.5, 2.5), (.25, .85, 1), .09)
    for n in ((0, -1, .25), (1, -.5, .1), (.1, .3, 1)):
        s.pipe_ring(r * 1.09, .012, NAVY, K.aim((x, y, z), n), 'enamel')
    low = z - r - .075; s.rod((x, y, low), (x, y, low + .035), .125, '#3a3f58', 'worn'); s.pipe_ring(.12, .012, GOLD, K.at(x, y, low + .03))
    for q in (-150, -30, 90):
        d = Vector((math.cos(math.radians(q)), math.sin(math.radians(q)), 0)); c = Vector((x, y, low))
        s.sweep(K.spline([c + d * .10 + Vector((0, 0, .03)), c + d * .145 + Vector((0, 0, .08)), c + d * .125 + Vector((0, 0, .15)), c + d * .085 + Vector((0, 0, .185))], 24), .013, .013, 'brass', K.hexc(GOLD), seg=14, face=(.3, .3, .9))
    u, v = np.meshgrid(np.linspace(-1, 1, 60), np.linspace(-1, 1, 24), indexing='ij'); edge = np.clip(1 - np.maximum(np.abs(u) ** 9 + np.abs(v) ** 5 * .9, 0), 0, 1) ** .3; long, wide = u * .62, v * .21
    P = np.stack([np.sin(long) * np.cos(wide), np.sin(wide), np.cos(long) * np.cos(wide)], -1) * (r * (1.04 + .13 * edge + .03 * edge * (np.abs(u) < .33)))[..., None]     # the plaster
    dots = (np.abs(u) > .45) & ((np.round(u * 12) + np.round(v * 3)) % 2 == 0) & (np.hypot(u * 12 - np.round(u * 12), v * 3 - np.round(v * 3)) < .3); c = np.where((np.abs(u) < .33)[..., None], K.hexc('#ffd9ae'), K.hexc('#f0a070')); c = np.where(dots[..., None], K.hexc('#c9744a'), c)
    s.obj(P.reshape(-1, 3), K.C.gridq(60, 24, False), c.reshape(-1, 3), 'cloth', K.aim((x, y, z), (.34, -1, .34)) @ K.turn(38, 'Z'))
    for i, (c, dx) in enumerate(((RED, .10), ('#20263e', -.02))):        # jump leads
        s.sweep(K.spline([(x + dx, y - .02, low + .03), (x + dx + .1, y + .15, low + .11), (x + .27, y + .38, low - .06), (x + .36, 1.0, .2 + i * .05), (x + .34, 1.36, .26 + i * .05)], 60), .013, .013, 'rubber', K.hexc(c), seg=12, face=(.2, .1, 1))


def ring(a, b, h, n=64):
    """points and faces of a flat-sided ring from radius a to b, h thick, such as a roll of tape"""
    q = np.linspace(0, 2 * np.pi, n, endpoint=False); V = np.concatenate([np.c_[r * np.cos(q), r * np.sin(q), 0 * q + z] for r, z in ((a, 0), (b, 0), (b, h), (a, h))])
    return V, K.C.gridq(5, n, True) % (4 * n)


def bench(s):
    l, r = -2.64, -1.52; x = (l + r) / 2; w = r - l; top = .50
    s.box((x, .38, top - .035), (w + .05, .58, .07), '#b8703a', 'plank', .018); s.box((x, .40, .22), (w - .04, .42, .43), '#32477c', 'worn', .02)
    for sx in (l + .035, r - .035):
        s.box((sx, .15, .215), (.07, .07, .43), '#a4602f', 'plank', .015)
    A = K.wall(x, .235, .185); s.panel(w - .15, .38, '#e6c68a', A, 'enamel', .015, .02)
    s.rivets([(x + (i - 6.5) * .07, .172, .235 + (j - 2) * .075) for i in range(14) for j in range(5)], .0075, '#8d6234', 'rubber')
    B = A @ K.at(0, 0, .02)                     # the tool board: a gap in the shape of the mug that Pip is holding
    spanner(s, B @ K.at(-.40, .0, 0) @ K.turn(-12, 'Z'), 1.02); H = B @ K.at(-.235, 0, 0) @ K.turn(8, 'Z')
    s.rod((0, -.15, .012), (0, .10, .012), .017, '#d98a3f', 'plank', mw=H); s.box((0, .105, .02), (.15, .055, .05), RED, 'worngloss', .015, H); s.box((.085, .105, .02), (.03, .07, .062), '#dfe4f0', 'steel', .01, H)
    s.panel(.085, .1, '#3f7fd8', B @ K.at(-.085, -.045, -.008), 'paper', .006, .014, .002); s.pipe_ring(.03, .008, '#3f7fd8', B @ K.at(-.036, -.045, -.004), 'paper'); s.rod((-.085, .055, 0), (-.085, .055, .05), .009, GOLD, 'brass', mw=B)
    s.panel(.43, .092, RED, B @ K.at(.245, .128, 0), 'gloss', .014, .02); s.label('SPARE PARTS', .072, '#fff6dc', B @ K.at(.245, .128, .014), width=.38)
    for i, c in enumerate((TAPE, '#f28a2a', TAPE, '#59c7e8')):        # nothing but tape
        P = B @ K.at(.075 + i * .114, -.035 - .012 * (i % 2), .012) @ K.turn(4, 'X'); s.soft(s.obj(*ring(.036, .055, .042), K.hexc(c), 'tape', P), .003); s.soft(s.obj(*ring(.030, .037, .046), K.hexc('#c08a50'), 'paper', P), .002)
        tape(s, .03, .034, P @ K.at(.052, -.028, .021) @ K.turn(90, 'Y') @ K.turn(90, 'Z'), c, i); s.rod((0, .02, -.02), (0, .02, .06), .008, GOLD, 'brass', mw=P)
    v = K.at(-2.40, .30, top)                   # a vice, holding a slice of toast
    s.box((0, 0, .02), (.17, .16, .04), '#2a5fc4', 'worngloss', .015, v); s.box((0, .035, .075), (.15, .05, .12), '#2f6fdc', 'worngloss', .015, v); s.box((0, -.045, .075), (.15, .045, .12), '#2f6fdc', 'worngloss', .015, v); s.box((0, -.02, .122), (.14, .02, .035), '#dfe4f0', 'steel', .004, v); s.rod((0, -.06, .07), (0, -.16, .07), .02, '#dfe4f0', 'steel', mw=v); s.rod((-.065, -.15, .045), (.065, -.15, .095), .009, '#dfe4f0', 'steel', mw=v)
    for a, b in ((-.065, .045), (.065, .095)):
        s.egg((a, -.15, b), .016, RED, 'gloss', v)
    toast = [(-.062, -.05), (.062, -.05), (.064, .035), (.08, .06), (.07, .09), (.035, .102), (0, .096), (-.035, .102), (-.07, .09), (-.08, .06), (-.064, .035)]
    T = v @ K.at(0, .004, .15) @ K.turn(4, 'Y') @ K.turn(90, 'X'); s.plate(toast, '#a8571c', T, 'fabric', .026, .008); s.plate(np.array(toast) * .84 + (0, .004), '#f3c56e', T @ K.at(0, 0, .024), 'fabric', .006, .003); s.box((.012, .035, .033), (.04, .034, .012), '#ffe680', 'gloss', .005, T @ K.turn(14, 'Z'))
    d = K.at(-2.14, .24, top) @ K.turn(-28, 'Z')           # every engineer needs a duck
    s.egg((0, .0, .04), (.05, .062, .042), '#ffd21f', 'gloss', d); s.egg((0, -.03, .105), .037, '#ffd21f', 'gloss', d); s.egg((0, -.068, .1), (.02, .02, .009), '#ff7a1c', 'gloss', d); s.egg((0, .062, .062), (.02, .026, .016), '#ffd21f', 'gloss', d, K.turn(30, 'X'))
    for sx in (-1, 1):
        s.egg((sx * .017, -.061, .116), .0065, '#10131f', 'gloss', d)
    old_core(s, (-1.79, .29, .678)); P = K.wall(-1.79, top + .042, .135) @ K.turn(-14, 'X'); s.panel(.2, .066, CREAM, P, 'paper', .008, .008, .002); s.label('LAST ONE', .05, '#7a1f2e', P @ K.at(0, 0, .008), 'ink', width=.17, deep=.002)


# ------------------------------------------------------------------ tea on the right
def mug(s, p, col, spin=0, k=1, down=False, stripe=None, tea=False):
    A = K.at(*p) @ K.turn(spin, 'Z') @ (K.at(0, 0, .105 * k) @ K.turn(180, 'X') if down else K.I4) @ K.Matrix.Scale(k, 4)
    s.turned([(0, 0), (.044, 0), (.05, .006), (.052, .02), (.053, .098), (.051, .104), (.046, .104), (.044, .098), (.043, .02), (0, .014)], col, 'gloss', A, 40); s.sweep(K.spline([(.05, 0, .085), (.082, 0, .083), (.09, 0, .055), (.078, 0, .03), (.05, 0, .026)], 26), .009, .009, 'gloss', K.hexc(col), seg=12, mw=A)
    if stripe:
        s.turned([(.0535, .04), (.0545, .042), (.0545, .066), (.0535, .068)], stripe, 'gloss', A, 40)
    if tea:
        s.rod((0, 0, .08), (0, 0, .088), .044, '#7a3d16', 'gloss', rnd=.002, mw=A)


def tea(s):
    l, r = -.27, .645; x, w, y, d = (l + r) / 2, r - l, .30, .40; top = .54; c = '#e8a92f'
    s.box((x, y + d / 2 - .02, top / 2), (w, .04, top), '#5a2a3a', 'worn', .01)
    for sx in (l + .02, r - .02):
        s.box((sx, y, top / 2), (.04, d, top), c, 'worn', .014)
    for z in (.045, .29):
        s.box((x, y, z), (w - .04, d - .02, .03), c, 'worn', .01)
    s.box((x, y, top - .02), (w + .04, d + .04, .045), '#b8703a', 'plank', .015); S = K.wall(x, top + .006, y - d / 2 - .022) @ K.turn(-1, 'Z'); s.panel(.56, .088, CREAM, S, 'enamel', .018, .02); s.label('TEA FIRST', .08, RED, S @ K.at(0, 0, .018), width=.46)     # on the edge, so every mug shows
    row = [(MUGS[i % 8], v) for i, v in enumerate((25, -30, 160, 15, -20))]
    for i, (m, v) in enumerate(row):
        mug(s, (l + .125 + i * .167, y - .06, .305), m, v, 1, stripe=(None, RED, CREAM, None, '#2f6fdc')[i])
        if i != 3:
            mug(s, (l + .125 + i * .167, y - .06, .06), MUGS[(i + 5) % 8], v + 40, 1.12, down=i == 1, stripe=(None, None, None, None, CREAM)[i])
    q = np.radians(np.linspace(75, 375, 30)); B = K.at(l + .125 + 3 * .167, y - .05, .115) @ K.turn(78, 'X') @ K.turn(12, 'Z'); bite = [(.040, .010), (.022, .014), (.018, .030), (.006, .040)]
    s.plate([(.056 * math.cos(a), .056 * math.sin(a)) for a in q] + bite, '#d99a52', B, 'fabric', .022, .008)        # a bitten biscuit where a mug should be
    for a, b in ((-.03, .02), (-.012, -.022), (.022, -.022), (-.034, -.018), (.0, .012), (.004, -.043)):
        s.egg((a, b, .022), (.008, .008, .005), '#3a1a0c', 'enamel', B)
    for i, (m, dx) in enumerate(((MUGS[2], 0), (MUGS[0], .012), (MUGS[3], -.008))):
        mug(s, (-.13 + dx, .22, top + .004 + i * .083), m, 200 + i * 75, .8, stripe=CREAM if i == 1 else None)
    s.turned([(.052, 0), (.055, .01), (.055, .11), (.045, .125), (.045, .135)], '#bfe8ea', 'gloss', K.at(.10, .3, top)); s.turned([(.05, 0), (.05, .03), (.02, .04), (.018, .055), (0, .058)], RED, 'gloss', K.at(.10, .3, top + .132))      # tea bags
    k = K.at(.42, .28, top)                     # the kettle, on a ring that glows
    s.rod((0, 0, 0), (0, 0, .018), .13, '#23273c', 'enamel', mw=k); s.pipe_ring(.112, .011, '#ff5a1c', k @ K.at(0, 0, .02), s.glow((.05, .9, 1.4)))
    s.turned([(.10, .022), (.118, .03), (.124, .055), (.118, .10), (.092, .145), (.06, .165), (.056, .17)], '#2fa7d8', 'worngloss', k); s.turned([(.062, .165), (.062, .175), (.045, .188), (.018, .194), (.014, .204), (.02, .214), (0, .224)], GOLD, 'brass', k)
    s.sweep(K.spline([(.10, 0, .07), (.15, 0, .10), (.168, 0, .15), (.195, 0, .172)], 30), np.linspace(.03, .016, 30), np.linspace(.03, .016, 30), 'worngloss', K.hexc('#2fa7d8'), seg=18, mw=k)
    s.sweep(K.spline([(-.085, 0, .14), (-.10, 0, .21), (-.03, 0, .262), (.05, 0, .25), (.085, 0, .20), (.075, 0, .15)], 40), .012, .015, 'wood', K.hexc('#6a3318'), seg=14, mw=k); tape(s, .09, .034, k @ K.aim((-.02, -.121, .09), (-.1, -1, .25)) @ K.turn(30, 'Z'), seed=7)


# ------------------------------------------------------------------ the floor, the wall and the famous box
def room(s):
    s.shell(WALL, '#3b3a58', side='#71303c', skirting=None, m='dull', floor_m='worn')
    s.box((s.cx, K.DEEP, .05), (s.w, .06, .1), GOLD, 'brass', .025)
    for x, n in ((s.L, 1), (s.R, -1)):          # riveted plates on the side walls
        s.box((x, .8, .05), (.05, 1.6, .1), GOLD, 'brass', .02)
        for a, b in ((-.28, .56), (.60, 1.44)):
            for c, d in ((.13, .92), (.96, 2.3)):
                s.box((x, (a + b) / 2, (c + d) / 2), (.03, b - a, d - c), '#7d3541', 'side', .012)
                s.rivets([(x + n * .015, y, z) for y in (a + .06, b - .06) for z in np.arange(c + .07, d, .185)], .017, n=(n, 0, 0))
    pick = np.random.default_rng(5); s.tiles('floor', 8, 4, lambda i, j: ('#5a5c86', '#525480', '#62648f', '#565a88')[pick.integers(4)], gap=.018, thick=.02, r=.012, m='worn')
    for x, gone in ((-2.075, (-1, 1)), (.075, (1, -1))):     # plates for the sockets. Tape holds the corner where a rivet is gone
        s.panel(.86, 1.24, PLATE, K.wall(x, .74), 'plate', .022, .05); s.rivets([(x + a * .39, 1.574, .74 + b * .575) for a in (-1, 1) for b in (-1, 1) if (a, b) != gone], .018)
    for a, b, q, n in ((-2.482, 1.306, 40, 1), (.487, .205, 42, 2)):
        tape(s, .2, .06, K.wall(a, b, 1.576) @ K.turn(q, 'Z'), seed=n)
    A = K.at(-1.04, .2, .02); s.panel(.56, .3, '#caa04a', A, 'brass', .014, .03); s.panel(.5, .24, '#1a0d14', A @ K.at(0, 0, .012), 'enamel', .004, .015); hot = s.glow((.03, .06, .9), body=.4)
    for i in range(5):                          # warm air comes up through the grille
        s.panel(.46, .026, '#ff8a2a', A @ K.at(0, (i - 2) * .045, .014), hot, .006, .012, .002)
    warmth(s, (-1.04, .2, .22), 4, (1, .5, .16), .25)
    q = np.linspace(0, 2 * np.pi, 48, endpoint=False); R = 1 + .04 * np.sin(2 * q + .6) + .08 * np.sin(3 * q + 2) + .05 * np.sin(5 * q)       # spilt oil, thin and flat
    for x, y, w, d in ((-1.33, .56, .16, .105), (-1.09, .455, .032, .022)):
        s.plate(np.c_[w * R * np.cos(q), d * R * np.sin(q)], '#08060f', K.at(x, y, .019), 'oil', .005, .004)
    red = s.alarm(K.wall(-.42, 1.09), .045); red.location.y -= .3; s._by_level(lambda v: setattr(red.data, 'energy', v), (5, 0, 0))        # softer than the kit's, so the sockets stay dark
    s.hanging_lamp(-1.47, .62, 1.735, '#f4b52a', .125, (0, 32, 30)); s.lamp((-1.0, .15, 1.75), (0, 24, 20), K.WARM, .4, (-.9, 1.2, .2))


def box(s):
    """the empty wooden box that the old cores were thrown out in. It stands in front of Pip's boots"""
    a = len(s.objects); A = K.at(-.535, .16, 0) @ K.turn(6, 'Z'); w, d, h = .5, .25, .3; p = 'plank'
    s.box((0, 0, .03), (w - .03, d - .03, .04), '#8a5228', p, .008, A)
    for z, c in ((.085, '#c98446'), (.225, '#d4904e')):
        s.box((0, -d / 2, z), (w, .024, .132), c, p, .01, A); s.box((0, d / 2, z), (w, .024, .132), '#a8662f', p, .01, A)
        for sx in (-1, 1):
            s.box((sx * (w / 2 - .012), 0, z), (.024, d - .02, .132), '#b4713a', p, .01, A)
    for sx in (-1, 1):
        s.box((sx * (w / 2 - .035), -d / 2 - .018, .155), (.055, .02, .28), '#a8662f', p, .008, A); s.rivets([(sx * (w / 2 - .035), -d / 2 - .029, z) for z in (.06, .11, .2, .255)], .009, mw=A)
    s.box((0, 0, .19), (w - .05, d - .03, .03), '#e9c98a', 'fabric', .01, A)                # packing, with a round dent for each missing core
    for i in range(4):
        for j in range(2):
            c = (-.165 + i * .11, .05 - j * .1, .206); s.rod(c, (c[0], c[1], .209), .043, '#3a1c22', 'fabric', rnd=.001, mw=A); s.pipe_ring(.045, .008, '#f3d79c', A @ K.at(*c), 'fabric')
    P = A @ K.at(0, -d / 2 - .013, .155) @ K.turn(90, 'X') @ K.turn(3, 'Z'); s.panel(.37, .15, '#fff6de', P, 'paper', .006, .012, .002); s.label('Old stuff', .115, '#3a2350', P @ K.at(0, -.002, .006), 'ink', width=.32, deep=.002, fat=.0015)
    for sx in (-1, 1):
        tape(s, .09, .036, P @ K.at(sx * .17, .066, .006) @ K.turn(sx * -38, 'Z'), seed=9 + sx)
    s.in_front(*s.objects[a:])


def build(s):
    s.mat('copper', rough=.22, metal=.82, coat=.35); s.mat('tape', rough=.38, coat=.25); oil = s.mat('oil', rough=.1)
    for k, v in (('Thin Film Thickness', 520), ('Thin Film IOR', 1.5)):        # a hint of rainbow
        oil.node_tree.nodes['Principled BSDF'].inputs[k].default_value = v
    aged(s, 'dull', wear=0, rough=.6, coat=.05); aged(s, 'side', wear=0, rough=.75); s.MT['side'].node_tree.nodes['Principled BSDF'].inputs['Specular IOR Level'].default_value = .15; aged(s, 'worn', rough=.36, coat=.4); aged(s, 'plate', '#b58a86', .78, rough=.4, coat=.3); aged(s, 'worngloss', wear=.9, grime=.4, rough=.16, coat=.9); aged(s, 'dome', wear=0, grime=.25, rough=.3, coat=.5); aged(s, 'plank', '#e9b577', .9, .5, 1, rough=.45, coat=.3)
    room(s); engine(s); pipes(s); gauges(s); bench(s); tea(s); box(s)
    s.lights()
    for o in s.sc.collection.objects[-2:]:      # the two edge lights, further out, or the wall behind them stays unlit in a hard wedge
        o.location.y = -.4


if __name__ == '__main__':
    K.run('engine', build, lights=False)
