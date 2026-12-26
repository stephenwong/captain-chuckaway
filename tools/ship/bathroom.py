"""Draws the bathroom of the crew's ship. How to run it is at the top of kit.py.

The golden toilet is a model that stands on the red stand, so it is not drawn here: only the shape taped on the wall
where it used to be. Level 2 lights the mirror and lets out soap bubbles. The game paints the steam from the hot tap itself.
"""
import math

import kit as K
import numpy as np

CREAM, TEAL, RED, BLUE, GOLD, CARD = '#fff0cf', '#128a92', '#e5322b', '#2b4fd6', '#f7bd3a', '#b87a45'
FACE = 1.565                                # just proud of the tiles on the back wall
TILES = 9, 4, .045, .455                    # the teal tiles: how many along and up, and the part of the wall they cover


def shades(cols, seed, odd=None):
    """a tile colour for each place, with a little wear. odd swaps the colours of a few"""
    r = np.random.default_rng(seed).uniform(.86, 1.1, (40, 40))
    return lambda i, j: K.hexc((odd or {}).get((i, j), cols[(i + j) % len(cols)])) * r[i, j]


def moustache(s, mw, wide, col='#8a4a22', light=None, m='enamel', thick=.5):
    """the captain's moustache, flat against mw and 'wide' across"""
    P = np.array([(0, .02, 0), (.10, -.045, .01), (.24, -.085, .012), (.38, -.03, .008), (.47, .08, 0), (.43, .165, 0), (.36, .13, 0)]) * wide
    for side in (1, -1):
        q = K.spline(P * (side, 1, 1), 60); t = np.linspace(0, 1, 60); w = wide * np.interp(t, (0, .12, .35, .6, .8, 1), (.055, .09, .085, .05, .026, .012))
        s.sweep(q, w, w * thick, m, K.colour(col), None if light is None else K.colour(light), seg=36, lobes=8 if light else 0, amp=.12 if light else 0, face=(0, 0, 1), mw=mw)
        s.egg(q[-1], w[-1] * 1.05, col, m, mw)


def ringed(s, r, col, mw, m='gloss', thick=.03, rim=.014):
    """round plate with a gold rim"""
    s.rod((0, 0, 0), (0, 0, thick), r, col, m, mw=mw, seg=64); s.pipe_ring(r, rim, GOLD, mw @ K.at(0, 0, thick * .8), 'gold')


def chip(s, mw, r, seed, col='#e2cda6'):
    """a spot where the glaze has chipped off, flat against mw"""
    k = np.random.default_rng(seed).uniform(.6, 1.15, 9); t = np.arange(9) * 2 * math.pi / 9
    s.plate([(r * a * math.cos(b), r * a * .8 * math.sin(b)) for a, b in zip(k, t)], '#fff8ea', mw @ K.at(0, 0, -.004), 'gloss', .005, .001); s.plate([(r * a * .78 * math.cos(b), r * a * .62 * math.sin(b)) for a, b in zip(k, t)], col, mw @ K.at(0, 0, -.003), 'paper', .0047, .001)


def walls(s):
    nx, nz, lo, hi = TILES; s.shell(wall='#dcc79c', floor='#cdb78c', skirting=None, floor_m='enamel')
    teal = shades([TEAL, '#17959b', '#0f7f8a'], 4, {(6, 3): '#e9a23a', (2, 0): '#2aa9a2'}); cream = shades([CREAM, '#fbe6bf', '#fff4dc'], 7)
    back = s.tiles('back', nx, nz, teal, gap=.014, r=.014, m='gloss', lo=lo, hi=hi)
    lost = nx * 1 + 6                                                       # one tile has come off
    keep = [p for p in back.data.polygons if p.vertices[0] // 8 != lost]
    me = back.data; col = np.zeros(len(me.vertices) * 4); me.color_attributes['Col'].data.foreach_get('color', col); V = [v.co[:] for v in me.vertices]
    new = s.obj(V, [tuple(p.vertices) for p in keep], col.reshape(-1, 4)[:, :3], 'gloss', back.matrix_world.copy()); s.soft(new, .014); s.fixed.append(new); back.hide_render = True
    a = s.w / nx; b = s.h_room * (hi - lo) / nz; x, z = s.L + 6.5 * a, s.B + lo * s.h_room + 1.5 * b
    s.panel(a - .02, b - .02, '#a89a86', K.wall(x, z), 'paper', .006, .02)
    for k in range(4):
        s.box((x, 1.592, z - b * .3 + k * b * .2), (a * .8, .012, .012), '#c9bba4', 'paper', .005, rot=K.turn(9, 'Y'))
    s.tiles('back', 17, 1, [RED, CREAM], gap=.012, r=.012, m='gloss', lo=.462, hi=.508); s.tiles('back', 7, 3, cream, gap=.012, r=.014, m='gloss', lo=.53, hi=.98)
    s.tiles('right', 6, nz, teal, gap=.014, r=.014, m='gloss', lo=lo, hi=hi); s.tiles('right', 13, 1, [CREAM, RED], gap=.012, r=.012, m='gloss', lo=.462, hi=.508)
    s.tiles('right', 5, 3, cream, gap=.012, r=.014, m='gloss', lo=.53, hi=.98)
    for z in (s.B + .458 * s.h_room, s.B + .519 * s.h_room):
        s.rod((s.L, 1.575, z), (s.R, 1.575, z), .02, GOLD, 'gold'); s.rod((s.R - .025, 1.03, z), (s.R - .025, 1.6, z), .02, GOLD, 'gold')      # it stops at the door
    s.box((s.cx, 1.57, s.B + .05), (s.w, .07, .1), CREAM, 'gloss', .03); s.box((s.R - .03, .8, s.B + .05), (.07, 1.7, .1), CREAM, 'gloss', .03)
    s.tiles('floor', 8, 6, shades([CREAM, '#1b8f95'], 11, {(6, 1): '#e9a23a'}), gap=.012, thick=.02, r=.012, m='gloss')
    f, d = s.w / 8, K.DEEP / 6                                               # chips at the corners of tiles
    for k, (i, j, dx, dy, r) in enumerate(((1, 1, .045, .035, .034), (7, 2, -.045, .035, .03), (6, 5, .04, -.035, .03), (2, 3, -.04, -.035, .028), (7, 1, .035, -.03, .024))):
        chip(s, K.at(s.L + i * f + dx, j * d + dy, s.B + .02), r, k)
    for k, (i, j, dx, dz, r) in enumerate(((3, 3, .038, .034, .026), (7, 2, -.042, -.036, .03), (3, 1, .036, -.03, .024), (6, 4, -.036, -.03, .024))):
        chip(s, K.wall(s.L + i * a + dx, s.B + lo * s.h_room + j * b + dz, 1.57), r, k + 20)
    for k, (cx, cz, r) in enumerate(((1.845, 3.605, .03), (1.465, 3.59, .024))):
        chip(s, K.wall(cx, cz, 1.57), r, k + 40, '#b79c78')
    s.fixed += [o for o in s.objects if o not in s.fixed]


def stand(s):
    """the low round stand that waits for the golden toilet, and the space it left"""
    x, y = 1.65, .56; A = K.at(x, y, s.B + .015); s.stand = (x, y, 1.0)       # a step nearer than the toilet, so its red top shows right under the toilet's feet
    s.turned([(.485, 0), (.49, .012), (.482, .034), (.46, .042), (.42, .044), (0, .045)], CREAM, 'gloss', A, 96); s.pipe_ring(.445, .014, GOLD, A @ K.at(0, 0, .043), 'gold')
    s.turned([(.41, .03), (.415, .06), (.405, .082), (.385, .088), (0, .088)], CREAM, 'gloss', A, 96); s.pipe_ring(.385, .013, GOLD, A @ K.at(0, 0, .087), 'gold')
    s.turned([(.37, .08), (.37, .092), (.355, .10), (0, .101)], '#c4161f', 'velvet', A, 96)
    s.rivets([(x + .414 * math.cos(t), y + .414 * math.sin(t), s.B + .08) for t in np.linspace(0, 2 * math.pi, 24, endpoint=False)], .013, GOLD, 'gold', n=(0, -1, .3)); s.fixed += s.objects[-6:]
    s.shadow = lambda: None                                                 # the stand is often empty, so no shadow is drawn on it
    cx, z0 = 1.73, s.B + .2; W = K.wall(0, 0, FACE)
    tape = [((-.21, .72), (.21, .72)), ((-.2, .74), (-.17, .40)), ((.2, .74), (.17, .40)), ((-.27, .41), (-.13, .41)), ((.27, .41), (.13, .41)), ((-.26, .43), (-.25, .28)), ((.26, .43), (.25, .28)),
            ((-.26, .3), (-.11, .14)), ((.26, .3), (.11, .14)), ((-.12, .17), (-.15, -.02)), ((.12, .17), (.15, -.02)), ((-.17, 0), (.17, 0))]
    for i, (a, b) in enumerate(tape):
        a, b = np.array(a), np.array(b); d = b - a; t = math.degrees(math.atan2(d[1], d[0]))
        s.box((cx + (a[0] + b[0]) / 2, z0 + (a[1] + b[1]) / 2, .004 + .001 * (i % 3)), (np.hypot(*d), .034, .005), '#fff6df', 'paper', .002, W, K.turn(t, 'Z'))
    q = K.at(cx, 1.57, s.B + .37) @ K.turn(90, 'X')                          # the capped pipe
    s.turned([(.10, 0), (.10, .015), (.085, .025), (.06, .03)], GOLD, 'gold', q); s.rod((0, 0, 0), (0, 0, .13), .055, '#e9edf7', 'gloss', mw=q); s.pipe_ring(.058, .012, GOLD, q @ K.at(0, 0, .12), 'gold')
    s.rod((0, 0, .10), (0, 0, .19), .044, '#c98d55', 'cloth', r2=.052, mw=q)


def basin(s):
    x, y, top = 1.01, 1.29, s.B + .84; h = .016 if s.draft else .006; g = K.Grid((x - .4, y - .4, top - .36), (x + .4, 1.6, top + .1), h)
    v = K.smin(g.box((x, y, top - .06), (.315, .285, .075), .07), g.ell((x, y + .02, top - .13), (.25, .22, .16)), .07); v = K.smin(v, g.box((x, 1.52, top + .02), (.30, .07, .06), .05), .05)
    v = K.smax(v, -g.ell((x, y - .05, top + .03), (.255, .175, .17)), .035); V, Q = K.C.nets(v, g)
    for k, (cx, cz, r) in enumerate(((x + .17, top - .055, .036), (x + .215, top - .04, .018), (x - .13, top - .085, .02))):
        p, n = g.front(v, cx, cz); chip(s, K.aim(p[0], n[0]), r, k + 60, '#8d6f66')
    s.obj(V, Q, K.hexc('#fff6e4'), 'gloss'); s.rod((x, y - .05, top - .138), (x, y - .05, top - .128), .035, GOLD, 'gold')
    A = K.at(x, y + .05, s.B); s.turned([(.19, 0), (.2, .03), (.19, .07), (.13, .11), (.105, .2), (.10, .36), (.13, .5), (.17, .58), (0, .6)], '#fff2da', 'gloss', A); s.pipe_ring(.108, .018, GOLD, A @ K.at(0, 0, .25), 'gold')
    for side, c in ((-1, RED), (1, BLUE)):                                   # hot and cold pipes and taps
        px = x + side * .22; s.pipe([(px, 1.5, top - .1), (px, 1.5, s.B + .42), (px + side * .02, 1.5, s.B + .3), (px + side * .02, 1.5, s.B)], .026, c, 'gloss', collars=True)
        t = K.at(x + side * .19, 1.47, top + .05); s.turned([(.055, 0), (.055, .02), (.032, .035), (.028, .09), (.04, .10), (0, .11)], GOLD, 'gold', t)
        for k in range(2):
            e = K.turn(90 * k + 28, 'Z') @ K.Vector((.075, 0, 0)); p = t @ K.Vector((0, 0, .115)); s.rod(p - e, p + e, .018, GOLD, 'gold', rnd=.016)
            for w in (-1, 1):
                s.egg(p + e * w, .026, GOLD, 'gold')
        s.egg(t @ K.Vector((0, 0, .135)), (.042, .042, .03), c, s.glow((0, .15, .9)) if c == RED else 'gloss')
    p = K.spline([(x, 1.48, top + .04), (x, 1.48, top + .18), (x, 1.43, top + .27), (x, 1.32, top + .27), (x, 1.26, top + .20), (x, 1.255, top + .17)], 60)
    s.sweep(p, .036, .036, 'gold', K.hexc(GOLD), seg=28, face=(1, 0, 0)); s.turned([(.07, 0), (.07, .02), (.045, .04), (.04, .08)], GOLD, 'gold', K.at(x, 1.48, top + .03)); s.rod((x, 1.255, top + .185), (x, 1.255, top + .145), .044, GOLD, 'gold')
    s.show(s.rod((x, 1.255, top + .15), (x, 1.25, top - .13), .02, '#c9f4ff', s.glow((0, 0, .25), .08), r2=.028), (2,))
    s.show(s.egg((x, y - .06, top - .115), (.17, .115, .012), '#8fe6f5', s.glow((0, 0, .25), .06)), (2,))
    for side, c, w in ((-1, RED, 'HOT'), (1, BLUE, 'NOT')):
        W = K.wall(x + .035 + side * .268, 3.38, FACE); ringed(s, .07, c, W, thick=.02, rim=.01); s.label(w, .085, CREAM, W @ K.at(0, 0, .022), fat=.001, width=.105)
    return top


def mirror(s):
    x, z, k = 1.0, 3.72, .9; W = K.wall(x, z, FACE) @ K.Matrix.Scale(k, 4); ringed(s, .325, RED, W, thick=.05, rim=.02); q = W @ K.at(0, 0, .052)
    r, t = np.meshgrid(np.linspace(0, .232, 200), np.linspace(0, 2 * np.pi, 480, endpoint=False), indexing='ij'); X, Y = r * np.cos(t), r * np.sin(t)
    c = K.mix(np.broadcast_to(K.hexc('#3f86b8'), X.shape + (3,)), K.hexc('#bfeaf6'), np.clip(.5 + (Y * .8 - X * .5) * 2.2, 0, 1)); u = X * .75 + Y * .66
    c = K.mix(c, K.hexc('#f2fdff'), .75 * (K.sst(.052, .062, u) * K.sst(.127, .117, u) + K.sst(.142, .152, u) * K.sst(.173, .163, u)))
    s.obj(np.stack([X, Y, .004 * (1 - (r / .232) ** 2)], -1).reshape(-1, 3), K.C.gridq(200, 480, True), c.reshape(-1, 3), 'gloss', q)
    s.pipe_ring(.236, .02, GOLD, q, 'gold'); moustache(s, q @ K.at(0, -.055, .012) @ K.turn(-3, 'Z'), .30, '#4a200c', '#a85a22', 'hair')      # so that everyone who looks wears one
    lit = s.glow((0, 0, 3.6), body=.6)
    for i in range(10):
        a = math.pi * (i + .5) / 5; p = q @ K.Vector((.281 * math.cos(a), .281 * math.sin(a), .012)); s.pipe_ring(.034 * k, .007 * k, GOLD, K.wall(p.x, p.z, p.y), 'gold', 28); o = s.egg(p, .034 * k, '#ffe9b8', lit); o.visible_shadow = False
    s.lamp((x, 1.2, z), (0, 0, 5), K.WARM, .3)


def sign(s):
    x, z = 1.805, 3.862; W = K.wall(x, z, FACE) @ K.turn(-1.6, 'Z'); w, h = .94, .30      # above the hat that the toilet wears at Christmas
    s.panel(w, h, GOLD, W, 'gold', .035, .09, .012); s.panel(w - .045, h - .045, '#1d3fb8', W @ K.at(0, 0, .024), 'gloss', .02, .07, .008); q = W @ K.at(0, 0, .046)
    for side in (-1, 1):
        s.screw(q @ K.Vector((side * (w / 2 - .055), 0, 0)), .018, GOLD, 'gold')
    o = s.label('Captaın fırst', .2, CREAM, q @ K.at(0, -.032, 0), 'enamel', deep=.007, gap=1.11, width=.78)
    for k in (5, 8):                                                        # each i has a moustache for a dot, as in all the captain's writing
        cx, cz = dot(o, k); p = o.matrix_world @ K.Vector((cx, cz + .020, .012)); moustache(s, K.at(*p) @ W.to_3x3().to_4x4(), .125, GOLD, m='gold', thick=.7)


def dot(o, k):
    """where the dot of the letter goes: over the k-th letter of a label, counted from the left by its separate parts"""
    V = np.array([v.co[:] for v in o.data.vertices]); n = len(V); E = np.array([e.vertices[:] for e in o.data.edges])
    from scipy.sparse import coo_matrix
    from scipy.sparse.csgraph import connected_components
    c, part = connected_components(coo_matrix((np.ones(len(E)), E.T), (n, n)), directed=False); box = sorted((V[part == i, 0].min(), V[part == i, 0].max(), V[part == i, 1].max()) for i in range(c)); letters = []
    for l, r, t in box:                                                     # joins the front, back and sides of one letter
        if letters and l < letters[-1][1] - .4 * (r - l):
            letters[-1] = [letters[-1][0], max(r, letters[-1][1]), max(t, letters[-1][2])]
        else:
            letters.append([l, r, t])
    print('  letters', len(letters), np.round(letters[k], 3)); l, r, t = letters[k]
    return (l + r) / 2, t + .025


def towel(s, x0, x1, bar, z0, z1, paint, folds=2.5, deep=.02, seed=0):
    """towel over a rail at (y, z) = bar, hanging to z0 in front and z1 behind. paint(u, v) gives colours, u across and v down from 0"""
    y, z = bar; R = .032; lf, lb = z - z0, z - z1; n, m = 150, 60; d = np.linspace(-lf, lb + math.pi * R, n); u = np.linspace(0, 1, m); D, U = np.meshgrid(d, u, indexing='ij')
    a = np.clip(D / R, 0, math.pi); down = np.where(D < 0, -D, np.maximum(D - math.pi * R, 0)); wave = deep * np.minimum(down / .12, 1) * np.sin(U * folds * 2 * math.pi + seed + down * 1.5)
    V = np.stack([x0 + (x1 - x0) * U + .012 * np.sin(down * 9 + seed) * (U - .5), y - R * np.cos(a) - np.where(D < 0, 1, -1) * (.012 * np.minimum(down / .1, 1)) + wave * np.where(D < 0, 1, .3), z + R * np.sin(a) - down], -1)
    o = s.obj(V.reshape(-1, 3), K.C.gridq(n, m, False), paint(U, np.where(D < 0, -D, 0)).reshape(-1, 3), 'fabric'); t = o.modifiers.new('t', 'SOLIDIFY'); t.thickness = .022; t.offset = 0; s.soft(o, .008)
    return o


def rail(s):
    y, z = 1.44, 3.42; a, b = 2.16, 2.665
    s.rod((a, y, z), (b, y, z), .018, GOLD, 'gold')
    for x in (a, b):
        s.egg((x, y, z), .034, GOLD, 'gold'); s.rod((x, y, z), (x, 1.57, z), .016, GOLD, 'gold'); s.rod((x, 1.55, z), (x, 1.575, z), .045, GOLD, 'gold')

    def his(u, v):
        c = np.broadcast_to(K.hexc(BLUE), u.shape + (3,)); k = K.sst(.40, .404, v) * K.sst(.436, .432, v) + K.sst(.452, .456, v) * K.sst(.470, .466, v)
        return K.mix(c, K.hexc('#ffd98a'), np.clip(k, 0, 1))

    def crews(u, v):
        c = np.broadcast_to(K.hexc('#ef7d2a'), u.shape + (3,)); c = K.mix(c, K.hexc('#c9601c'), .5 * (np.sin(u * 40) * np.sin(v * 150) > 0)); p = (np.abs(u - .62) < .2) & (np.abs(v - .10) < .03)
        return np.where(p[..., None], K.hexc('#8fd0c0'), c)
    towel(s, 2.18, 2.50, (y, z), 2.90, 3.1, his, 1.5, .018, .6); moustache(s, K.wall(2.34, z - .2, y - .085), .25, GOLD, m='gold', thick=.6)
    towel(s, 2.535, 2.65, (y, z), 3.22, 3.28, crews, 1, .008, 2)


def rolls(s):
    """the holders for the loo roll, with not one sheet left"""
    x, y = 2.40, .98; A = K.at(x, y, s.B + .02); wide = .165
    s.turned([(.2, 0), (.2, .025), (.17, .045), (.0, .055)], RED, 'gloss', A @ K.Matrix.Diagonal((1, .62, 1, 1))); s.rod((x - wide, y, s.B + .05), (x - wide, y, s.B + .72), .018, GOLD, 'gold'); s.rod((x + wide, y, s.B + .05), (x + wide, y, s.B + .72), .018, GOLD, 'gold')
    for side in (-1, 1):
        s.egg((x + side * wide, y, s.B + .735), .035, GOLD, 'gold')
    for k, z in enumerate((.17, .37, .57)):
        z += s.B; tilt = (4, -3, 5)[k]; B = K.at(x, y - .01, z) @ K.turn(tilt, 'Y'); s.rod((-wide - .035, 0, 0), (wide + .035, 0, 0), .014, '#d9dde8', 'silver', mw=B)
        for side in (-1, 1):
            s.egg((side * (wide + .035), 0, 0), .026, RED, 'gloss', B)
        L = .125; t = np.linspace(0, 2 * np.pi, 48, endpoint=False); X, T = np.meshgrid(np.linspace(-L, L, 60), t, indexing='ij'); R = .066
        seam = ((T / (2 * np.pi) + X * 5 + k * .3) % 1); c = K.mix(np.broadcast_to(K.hexc(CARD), X.shape + (3,)), K.hexc('#7d4d28'), .75 * (np.abs(seam - .5) < .035))
        o = s.obj(np.stack([X, R * np.cos(T), R * np.sin(T)], -1).reshape(-1, 3), K.C.gridq(60, 48, True)[:, ::-1], c.reshape(-1, 3), 'paper', B); m = o.modifiers.new('t', 'SOLIDIFY'); m.thickness = .012; m.offset = -1
    W = K.wall(x + .02, s.B + .80, y - .05) @ K.turn(5, 'Z'); s.panel(.27, .17, '#fffaf0', W, 'paper', .008, .012, .003); s.label('I.O.U.', .125, '#d3202a', W @ K.at(0, 0, .009), 'ink', deep=.002, width=.22, fat=.001)
    s.egg(W @ K.Vector((0, .07, .012)), .018, BLUE, 'gloss')


def odds(s):
    x, y = .84, .62                                                        # the plunger
    s.turned([(.115, 0), (.125, .015), (.12, .05), (.10, .095), (.055, .125), (.045, .16), (.03, .175), (0, .18)], '#d92a22', 'gloss', K.at(x, y, s.B + .02)); s.rod((x, y, s.B + .16), (x + .03, y + .05, s.B + .56), .02, '#e0a257', 'wood'); s.egg((x + .03, y + .05, s.B + .57), .035, GOLD, 'gold')
    s.pipe_ring(.03, .012, GOLD, K.at(x, y, s.B + .19), 'gold')
    a, b = s.w / 9, .225; W = K.wall(2.13, s.B + .11, 1.42) @ K.turn(-14, 'X') @ K.turn(9, 'Z'); s.panel(a - .02, b - .03, TEAL, W, 'gloss', .025, .02)      # the tile that came off
    D = K.at(s.R - .03, .62, s.B) @ K.turn(-90, 'Z') @ K.turn(90, 'X')                 # the door, on the right-hand wall
    s.panel(.84, 1.66, GOLD, D @ K.at(0, .83, 0), 'gold', .03, .10); s.panel(.76, 1.58, '#b3271f', D @ K.at(0, .82, .02), 'ink', .03, .08); s.panel(.54, .52, '#c9362c', D @ K.at(0, .38, .045), 'ink', .02, .05); s.rod((0, 0, 0), (0, 0, .02), .2, '#9fdcf0', 'gloss', mw=D @ K.at(0, 1.2, .045)); s.pipe_ring(.2, .03, GOLD, D @ K.at(0, 1.2, .055), 'gold'); s.egg((s.R - .12, .95, s.B + .8), .05, GOLD, 'gold')


def mended(s):
    """a cracked tile held together with a sticking plaster, and a bar of soap"""
    W = K.wall(1.415, 3.10, FACE); P = np.array([(-.10, .07), (-.05, .035), (-.035, .05), (.0, 0), (.02, .012), (.045, -.04), (.10, -.08)]); s.sweep(np.c_[P, np.full(7, .008)], .005, .003, 'ink', K.hexc('#0a3c46'), seg=8, face=(0, 0, 1), mw=W)
    q = W @ K.at(0, 0, .006) @ K.turn(38, 'Z'); s.panel(.19, .062, '#f3b98c', q, 'cloth', .008, .03, .004); s.panel(.062, .05, '#ffdcb8', q @ K.at(0, 0, .006), 'cloth', .006, .008, .003)
    s.rivets([q @ K.Vector((sx * (.055 + .018 * i), sy * .013, .008)) for sx in (-1, 1) for sy in (-1, 1) for i in range(2)], .0035, '#a96a48', 'cloth')
    s.box((.80, 1.09, 3.155), (.13, .075, .035), '#ff8fc0', 'gloss', .017, rot=K.turn(14, 'Z'))


def alive(s, top):
    """soap bubbles, only when everything is on"""
    s.mat('bubble', rough=.02, coat=1, emit=.12, steam=.0001); nt = s.MT['bubble'].node_tree; v = nt.nodes['Principled BSDF'].inputs['Alpha']; f = nt.nodes.new('ShaderNodeLayerWeight'); f.inputs['Blend'].default_value = .35; nt.links.new(f.outputs['Facing'], v)
    for bx, y, z, r, c in ((1.22, 1.05, .12, .045, '#ffb8e6'), (1.33, 1.1, .27, .032, '#a8f0ff'), (1.42, 1.15, .45, .055, '#c9b6ff'), (1.12, 1.0, .06, .035, '#a8f0ff'), (.87, 1.0, .05, .04, '#c9b6ff'), (1.36, 1.2, .70, .035, '#ffc9ea'), (1.0, .98, .04, .05, '#d8f8ff'), (1.30, 1.0, .10, .06, '#a8f0ff'), (1.46, 1.1, .62, .045, '#ffb8e6'), (.78, .95, .12, .04, '#ffc9ea')):
        s.show(s.egg((bx, y, top + z), r, c, 'bubble'), (2,)).visible_shadow = False; s.show(s.egg((bx - r * .35, y - r * .8, top + z + r * .4), r * .16, '#ffffff', s.glow((0, 0, 2))), (2,))


def build(s):
    walls(s); stand(s); top = basin(s); mirror(s); sign(s); rail(s); rolls(s); odds(s); mended(s); alive(s, top)
    s.hanging_lamp(2.40, .8, 3.86, '#0c8f86', .17, light=(0, 19, 16)).visible_glossy = False; s.sc.collection.objects[-1].visible_glossy = False      # neither bulb nor light, or the tiles beside the sign show a glaring white spot
    red = s.alarm(K.wall(2.19, 3.58, FACE), .06); red.location.y = .95; red.visible_glossy = False; (glow, _), (light, _) = s.levels[-2:]
    s.levels[-2:] = [(glow, (1.5, 0, 0)), (light, (6, 0, 0))]               # softer than the kit's, so that the lamp stays red and the tiles keep their joints
    n = len(s.levels); s.lights(.8); s.levels[n:] = [(put, (a * .6, b * .95, b * 1.05)) for put, (a, b, c) in s.levels[n:]]      # pale tiles need less light than the kit gives
    s.lamp((1.65, .2, 4.4), (0, .8, 3), (1, .85, .55), .3, (1.65, .56, 2.3), 26)      # a small spotlight on the empty stand


K.run('bathroom', build, lights=False)
