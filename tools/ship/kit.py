"""Shared tools for drawing the crew's ship: the camera, lamps, materials, small parts and saving.

It builds on tools/crew/crew_kit.py, so the ship is made of the same stuff as the crew. A room script looks like this:

    import kit as K

    def build(s):                                   # s is an empty room, ready to furnish
        s.shell(wall='#2f6fd0', floor='#8a4a2a')
        s.box((s.L + .4, 1.2, s.B + .4), (.6, .5, .8), '#e8372c')

    K.run('bridge', build)

Run it with Blender's Python:
    uv run --no-project --python 3.11 --with bpy==5.0.1 --with numpy --with scipy --with pillow python \
        tools/ship/bridge.py draft out=/some/folder     (half size, few samples)
    the same without 'draft' and 'out=' saves the real pictures into game/ship/pictures.
    levels=0,2 draws only those levels.

Places are in metres. X goes right, Z goes up and Y goes away from the viewer: the cut-open front is y = 0 and the
back wall is y = 1.6. X and Z are the game's x and y. The eye looks from high above, at (0, -16, 9).
"""
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), 'crew'))
import bpy  # noqa: E402  mathutils only loads after bpy
import crew_kit as C  # noqa: E402
import numpy as np  # noqa: E402
from crew_kit import Grid, I4, aim, at, hexc, mix, smax, smin, spline, sst, star, turn  # noqa: E402, F401
from mathutils import Matrix, Vector  # noqa: E402, F401
from PIL import Image, ImageDraw, ImageFont  # noqa: E402
from scipy import ndimage as ndi  # noqa: E402

PICTURES = os.path.join(ROOT, 'game/ship/pictures')
FONTS = dict(lilita='game/fonts/lilita-one.ttf', fredoka='game/fonts/fredoka.ttf')
FAR = 16             # from the eye to the cut-open front
EYE = 9              # how high the eye is
DEEP = 1.6           # from the front to the back wall
# left, right, bottom, top, picture size, where someone stands (x, y) and how tall they are
ROOMS = dict(
    bridge=(-1.9, 1.9, 4.6, 6.8, (1368, 792), (.5, .8, 1.70)),
    lounge=(-2.7, .5, 2.3, 4.5, (1152, 792), None),
    bathroom=(.6, 2.7, 2.3, 4.5, (756, 792), (1.65, .8, 1.0)),
    engine=(-2.7, .7, 0, 2.2, (1224, 792), (-.9, .8, 1.60)),
    office=(.8, 2.7, 0, 2.2, (684, 792), (1.75, .8, 1.75)),
    hull=(-3.1, 3.1, -.35, 7.15, (1860, 2250), None))
SOCKETS = [(x, z) for z in (1.2, .8, .4) for x in (-2.3, -1.85, -.15, .3)]      # on the engine room's wall, y = 1.5
WARM, COOL, RED = (1, .80, .52), (.42, .60, 1), (1, .10, .05)


def colour(c):
    """'#rrggbb' or a colour that is already plain light"""
    return hexc(c) if isinstance(c, str) else np.asarray(c, float)


def wall(x, z, y=DEEP):
    """matrix for something flat on a wall facing the viewer: +X right, +Y up and +Z towards the eye"""
    return at(x, y, z) @ turn(90, 'X')


class Ship(C.Scene):
    """an empty room or hull, with its camera. L, R, B and T are its left, right, bottom and top, w and h its size"""
    def __init__(s, name, draft=False, samples=None):
        super().__init__(draft=draft, size=1, samples=samples or (24 if draft else 256), h=.02 if draft else .008)
        s.name = name; s.L, s.R, s.B, s.T, s.pixels, s.stand = ROOMS[name]
        s.w, s.h_room = s.R - s.L, s.T - s.B; s.cx, s.cz = (s.L + s.R) / 2, (s.B + s.T) / 2
        s.levels = []; s.front = []; s.fixed = []; s.fonts = {}; s.level = 0
        s.mat('wood', rough=.42, coat=.35); s.mat('rubber', rough=.6, coat=.1); s.mat('fabric', rough=.8, sheen=.3)
        s.mat('steel', rough=.3, metal=.85, coat=.2); s.mat('brass', rough=.24, metal=.75, coat=.3); s.mat('paper', rough=.7)
        s.mat('chrome', rough=.06, metal=1); s.mat('mirror', rough=.02, metal=1); s.mat('ink', rough=.5)
        s._camera(); s._sky()

    # -------------------------------------------------------------- where things show in the picture
    def see(s, y):
        """(left, right, bottom, top) of what the picture shows at depth y. Things outside it are cut off"""
        k = (FAR + y) / FAR
        return s.L * k, s.R * k, EYE + (s.B - EYE) * k, EYE + (s.T - EYE) * k

    def spot(s, u, v, y=0):
        """the place at depth y that shows at (u, v) in the picture: (0, 0) is bottom left and (1, 1) top right"""
        a = s.see(y)
        return Vector((a[0] + (a[1] - a[0]) * u, y, a[2] + (a[3] - a[2]) * v))

    def _camera(s):
        cam = bpy.data.cameras.new('c'); o = bpy.data.objects.new('c', cam); s.sc.collection.objects.link(o); s.sc.camera = o
        o.location = (0, -FAR, EYE); o.rotation_euler = (math.pi / 2, 0, 0); cam.sensor_fit = 'HORIZONTAL'
        cam.lens = cam.sensor_width * FAR / s.w; cam.shift_x = s.cx / s.w; cam.shift_y = (s.cz - EYE) / s.w; cam.clip_end = 60
        s.cam = o

    # -------------------------------------------------------------- what changes with the level
    def _by_level(s, put, values):
        """values is one number for every level, or three: dark, lamp on, everything on"""
        v = (values,) * 3 if np.isscalar(values) else tuple(values); s.levels.append((put, v))

    def set_level(s, n):
        """0 is dark, 1 has the lamp on, 2 has everything on"""
        s.level = n
        for put, v in s.levels:
            put(v[n])

    def glow(s, power, rough=.25, body=1):
        """makes a material that glows in its object's own colour. power is (dark, lamp on, everything on). Returns its name.

        Keep coloured things near 1, because more turns them white. body darkens them when they are off: use .2 for a screen."""
        n = 'glow%d' % len(s.MT); m = s.mat(n, rough=rough, coat=.6, emit=1); nt = m.node_tree; v = nt.nodes['Principled BSDF'].inputs; e = v['Emission Strength']
        if body != 1:
            k = nt.nodes.new('ShaderNodeVectorMath'); k.operation = 'SCALE'; k.inputs['Scale'].default_value = body
            nt.links.new(v['Base Color'].links[0].from_socket, k.inputs[0]); nt.links.new(k.outputs[0], v['Base Color'])
        s._by_level(lambda v: setattr(e, 'default_value', v), power)
        return n

    def show(s, o, levels):
        """shows an object only at some levels: show(steam, (2,))"""
        s._by_level(lambda v: setattr(o, 'hide_render', not v), [n in levels for n in range(3)])
        return o

    def lamp(s, p, power, col=WARM, size=.25, to=None, spread=180):
        """soft light with nothing to see. power is (dark, lamp on, everything on) in watts. Without 'to' it shines all round"""
        L = bpy.data.lights.new('l', 'AREA' if to is not None else 'POINT'); L.color = col; o = bpy.data.objects.new('l', L); s.sc.collection.objects.link(o); o.location = p
        if to is None:
            L.shadow_soft_size = size
        else:
            L.size = size; L.spread = math.radians(spread); o.rotation_euler = (Vector(to) - Vector(p)).to_track_quat('-Z', 'Y').to_euler()
        o.visible_camera = False; s._by_level(lambda v: setattr(L, 'energy', v), power)
        return o

    def _sky(s):
        w = bpy.data.worlds.new('w'); s.sc.world = w; w.use_nodes = True; nt = w.node_tree; N = nt.nodes.new; bg = nt.nodes['Background']
        tc, sep, mr, rp = N('ShaderNodeTexCoord'), N('ShaderNodeSeparateXYZ'), N('ShaderNodeMapRange'), N('ShaderNodeValToRGB'); mr.inputs[1].default_value = -1; ramp = rp.color_ramp.elements
        ramp[0].color = (.10, .04, .08, 1); ramp[1].color = (.75, .85, 1, 1); ramp.new(.5).color = (.26, .24, .42, 1)
        nt.links.new(tc.outputs['Generated'], sep.inputs[0]); nt.links.new(sep.outputs[2], mr.inputs[0]); nt.links.new(mr.outputs[0], rp.inputs[0]); nt.links.new(rp.outputs[0], bg.inputs[0])
        s._by_level(lambda v: setattr(bg.inputs[1], 'default_value', v), (.22, .5, .62))

    def lights(s, power=1):
        """the captain's lights, moved to fit a room: soft warm key from the top left, pink fill, blue and violet edges"""
        c, k = Vector((s.cx, .6, s.cz)), power * (s.w / 3.8 * .5 + .5)
        s.lamp(c + Vector((-2.6, -5.6, 3.2)), (0, 250 * k, 360 * k), (1, .88, .70), 1.6, c)
        s.lamp(c + Vector((3.0, -6, .2)), (0, 60 * k, 90 * k), (1, .84, .84), 3.5, c)
        s.lamp(c + Vector((-1.5, -6, 3)), (62 * k, 0, 0), COOL, 3, c)                     # starlight, so a dark room still reads
        s.lamp((s.L + .12, .25, s.T - .15), (7, 9, 12), (.20, .68, 1), .5, (s.cx, 1.3, s.B + .5))
        s.lamp((s.R - .12, .25, s.T - .15), (7, 11, 15), (.52, .32, 1), .5, (s.cx, 1.3, s.B + .5))

    # -------------------------------------------------------------- the room itself
    def shell(s, wall='#3f6fc4', floor='#8a5232', side=None, skirting='#f2c14e', m='enamel', floor_m='wood'):
        """floor, back wall, two side walls and a ceiling that fill the picture, with a rounded skirting. side colours the side walls"""
        a = len(s.objects); side = wall if side is None else side; y0, t, D = -.3, .2, DEEP; mid = (y0 + D) / 2; long = D - y0
        s.box((s.cx, D + t / 2, s.cz), (s.w + 1, t, s.h_room + 1), wall, m, .01)
        s.box((s.cx, mid, s.B - t / 2), (s.w + .6, long, t), floor, floor_m, .01)
        s.box((s.cx, D / 2 + .01, s.T + t / 2), (s.w + .6, D, t), wall, m, .01)      # it starts at the front, or its edge would show
        for x in (s.L - t / 2, s.R + t / 2):
            s.box((x, mid, s.cz), (t, long, s.h_room + .6), side, m, .01)
        if skirting is not None:
            s.box((s.cx, D, s.B + .05), (s.w, .06, .1), skirting, m, .025)
            for x in (s.L, s.R):
                s.box((x, mid, s.B + .05), (.06, long, .1), skirting, m, .025)
        s.fixed += s.objects[a:]

    def tiles(s, face, nx, nz, cols, gap=.012, thick=.03, r=.012, m='enamel', lo=0, hi=1, brick=False):
        """rounded tiles, planks or panels over a face: 'back', 'floor', 'left' or 'right'. nx along, nz up (or away, on the floor).

        cols is a list used in turn, or a function of (i, j) giving a colour. lo and hi keep it to part of the height
        (or depth). The tiles stand 'thick' proud of the face. brick=True shifts every other row by half a tile."""
        long = s.w if face in ('back', 'floor') else DEEP; tall = DEEP if face == 'floor' else s.h_room
        a, b = long / nx, tall * (hi - lo) / nz; V, Q, K = [], [], []; pick = cols if callable(cols) else (lambda i, j: cols[(i + j) % len(cols)])
        for j in range(nz):
            for i in range(nx + (brick and j % 2)):
                u0, u1 = [np.clip((i + e - (.5 if brick and j % 2 else 0)) * a, 0, long) for e in (0, 1)]; v0 = lo * tall + j * b
                c = ((u0 + u1) / 2, v0 + b / 2); hs = ((u1 - u0 - gap) / 2, (b - gap) / 2)
                if hs[0] < r:
                    continue
                Q.append(CUBE + 8 * len(V)); V.append(np.array(CORNERS) * (*hs, thick) + (*c, 0)); K.append(np.tile(colour(pick(i, j)), (8, 1)))
        V = np.concatenate(V); mw = {'back': wall(s.L, s.B), 'floor': at(s.L, 0, s.B), 'left': at(s.L, 0, s.B) @ turn(90, 'Z') @ turn(90, 'X'),
                                     'right': at(s.R, DEEP, s.B) @ turn(-90, 'Z') @ turn(90, 'X')}[face]
        o = s.soft(s.obj(V, np.concatenate(Q), np.concatenate(K), m, mw), r); s.fixed.append(o)
        return o

    # -------------------------------------------------------------- small parts. Colours are '#rrggbb'. Each returns its object
    def soft(s, o, r=.02, parts=4):
        """rounds every sharp edge of an object"""
        b = o.modifiers.new('b', 'BEVEL'); b.width = r; b.segments = 3 if s.draft else parts; b.limit_method = 'ANGLE'; b.angle_limit = math.radians(40); b.harden_normals = True
        return o

    def box(s, c, size, col, m='enamel', r=.03, mw=I4, rot=None):
        """rounded box with middle c and whole sizes (x, y, z). rot is a Matrix"""
        V = np.array(CORNERS) * (np.array(size) / 2); r = min(r, min(size) * .49)
        return s.soft(s.obj(V, CUBE, colour(col), m, mw @ at(*c) @ (rot or I4)), r)

    def rod(s, a, b, r, col, m='enamel', r2=None, rnd=.01, mw=I4, seg=40):
        """solid round bar from a to b with rounded ends, r thick at a and r2 at b. Short and wide makes a disc"""
        a, b = Vector(a), Vector(b); n = b - a; L = n.length; r2 = r if r2 is None else r2; rnd = min(rnd, L * .49, r * .9, max(r2, .001) * .9); t = np.linspace(0, math.pi / 2, 5)
        p = [(0, 0)] + [(r - rnd + rnd * math.sin(q), rnd - rnd * math.cos(q)) for q in t] + [(r2 - rnd + rnd * math.cos(q), L - rnd + rnd * math.sin(q)) for q in t] + [(0, L)]
        return s.lathe(p, m, colour(col), mw @ aim(a, n), seg)

    def turned(s, prof, col, m='enamel', mw=I4, seg=64):
        """turned shape such as a vase or knob. prof is a list of (radius, height), bottom to top, and gets smoothed by its spacing"""
        return s.lathe(prof, m, colour(col), mw, seg)

    def egg(s, c, r, col, m='enamel', mw=I4, rot=None):
        """ball or egg with middle c. r is one radius or three"""
        return s.ball(c, (r,) * 3 if np.isscalar(r) else r, m, colour(col), mw, rot)

    def pipe(s, pts, r, col, m='enamel', bend=.12, collars=True, trim='#f2c14e', mw=I4):
        """pipe through the corners pts, with rounded bends and a collar at each end and beside each bend"""
        P = [Vector(p) for p in pts]; out = [P[0]]; rings = [(P[0], P[1] - P[0]), (P[-1], P[-2] - P[-1])]
        for i in range(1, len(P) - 1):
            a, b = (P[i - 1] - P[i]), (P[i + 1] - P[i]); k = min(bend, a.length * .45, b.length * .45); a, b = P[i] + a.normalized() * k, P[i] + b.normalized() * k
            out += [a * (1 - t) ** 2 + P[i] * 2 * t * (1 - t) + b * t * t for t in np.linspace(0, 1, 13)]; rings += [(a, P[i - 1] - P[i]), (b, P[i + 1] - P[i])]
        out.append(P[-1]); face = (0, -1, 0) if all(abs((P[i + 1] - P[i]).normalized().y) < .9 for i in range(len(P) - 1)) else (.31, .2, .93)
        o = s.sweep(np.array(out, float), r, r, m, colour(col), seg=28, face=face, mw=mw)
        for p, n in rings if collars else ():
            n = n.normalized() * r * .32; s.rod(p - n, p + n, r * 1.28, trim, 'brass', rnd=r * .12, mw=mw, seg=28)
        return o

    def cable(s, a, b, sag=.15, r=.012, col='#1b2036', m='rubber', mw=I4):
        """hanging cable between two places"""
        t = np.linspace(0, 1, 40)[:, None]; P = np.array(a) * (1 - t) + np.array(b) * t; P[:, 2] -= (4 * t * (1 - t))[:, 0] * sag
        return s.sweep(P, r, r, m, colour(col), seg=12, mw=mw)

    def rivets(s, pts, r=.018, col='#f2c14e', m='brass', n=(0, -1, 0), mw=I4):
        """round-headed rivets at the places pts, all in one object. n is the way they face, or one for each"""
        a = np.linspace(0, math.pi / 2, 5); k = 14; V, Q = [], []; q = C.gridq(5, k, True); th = np.linspace(0, 2 * np.pi, k, endpoint=False)
        D = np.stack([np.outer(np.cos(a) + 1e-4, np.cos(th)), np.outer(np.cos(a) + 1e-4, np.sin(th)), np.outer(np.sin(a), np.ones(k)) * .62], -1).reshape(-1, 3) * r; N = np.broadcast_to(n, (len(pts), 3))
        for p, nn in zip(pts, N):
            R = np.array(aim(p, nn)); Q.append(q + len(V) * len(D)); V.append(D @ R[:3, :3].T + R[:3, 3])
        return s.obj(np.concatenate(V), np.concatenate(Q), colour(col), m, mw)

    def screw(s, p, r=.022, col='#d9dde8', m='steel', n=(0, -1, 0), spin=None, mw=I4):
        """screw head with a slot at p, facing n. Its slot turns with its place unless spin (degrees) is given"""
        spin = (p[0] * 977 + p[2] * 613) % 180 if spin is None else spin; A = mw @ aim(p, n, math.radians(spin)); s.turned([(r, 0), (r, r * .3), (r * .85, r * .5), (r * .45, r * .62), (0, r * .66)], col, m, A, 24)
        return s.box((0, 0, r * .62), (r * 1.3, r * .26, r * .2), '#232a45', 'rubber', .001, A)

    def panel(s, w, h, col, mw, m='enamel', thick=.03, r=.06, bev=.01):
        """flat plate with round corners on a wall: panel(.6, .4, '#fff1d6', K.wall(x, z))"""
        r = min(r, w * .49, h * .49); q = np.linspace(0, math.pi / 2, 9); P = []
        for i, (sx, sy) in enumerate(((1, 1), (-1, 1), (-1, -1), (1, -1))):
            P += [(sx * (w / 2 - r) + r * math.cos(t + i * math.pi / 2), sy * (h / 2 - r) + r * math.sin(t + i * math.pi / 2)) for t in q]
        return s.plate(P, col, mw, m, thick, bev)

    def plate(s, pts, col, mw, m='enamel', thick=.03, bev=.01):
        """flat shape with any outline pts (anticlockwise) and a rounded edge, 'thick' towards +Z of its matrix"""
        p = np.array(pts, float); x, y = p.T; n = len(p)
        if (x * np.roll(y, -1) - y * np.roll(x, -1)).sum() < 0:
            p = p[::-1]
        me = bpy.data.meshes.new('p'); me.from_pydata([(*q, 0) for q in p] + [(*q, thick) for q in p], [], [tuple(range(n))[::-1], tuple(range(n, 2 * n))] + [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)])
        s._paint(me, col); me.polygons.foreach_set('use_smooth', np.ones(len(me.polygons), bool))
        return s.soft(s.add(bpy.data.objects.new('o', me), m, mw), min(bev, thick * .9))

    def _paint(s, me, col):
        a = me.color_attributes.new('Col', 'FLOAT_COLOR', 'POINT'); a.data.foreach_set('color', np.tile(np.r_[colour(col), 1], len(me.vertices)).astype(np.float32))

    def label(s, text, size, col, mw, m='enamel', font='lilita', deep=.006, fat=0, width=None, line=.9, gap=1):
        """raised letters in one of the game's own fonts ('lilita' or 'fredoka'), centred on mw and facing its +Z.

        size is the height of a line. width squeezes the letters to fit, fat thickens them, and gap spreads them out."""
        c = bpy.data.curves.new('t', 'FONT'); c.body = text; c.size = size; c.extrude = deep; c.offset = fat; c.align_x = 'CENTER'; c.align_y = 'CENTER'; c.space_line = line; c.space_character = gap
        c.resolution_u = 4; c.bevel_depth = min(deep * .5, size * .02); c.bevel_resolution = 1
        c.font = s.fonts.setdefault(font, None) or bpy.data.fonts.load(os.path.join(ROOT, FONTS[font])); s.fonts[font] = c.font
        t = bpy.data.objects.new('t', c); s.sc.collection.objects.link(t); me = bpy.data.meshes.new_from_object(t); bpy.data.objects.remove(t); s._paint(me, col)
        V = np.array([v.co for v in me.vertices]); mid = (V.max(0) + V.min(0)) / 2; k = min(1, width / np.ptp(V[:, 0])) if width else 1
        return s.add(bpy.data.objects.new('o', me), m, mw @ Matrix.Diagonal((k, 1, 1, 1)) @ at(-mid[0], -mid[1], deep))

    def bulb(s, p, r=.05, col='#ffd98a', on=(0, 6, 7), light=(0, 14, 16), tint=WARM):
        """glowing bulb with its own light. on is how bright it looks and light how much it gives, at each level"""
        o = s.egg(p, r, col, s.glow(on)); o.visible_shadow = False
        if np.any(light):
            s.lamp(p, light, tint, r * 1.5)
        return o

    def hanging_lamp(s, x, y, z, col='#e8372c', r=.2, light=(0, 30, 34)):
        """enamel lampshade on a cord with a bulb at (x, y, z), lit from level 1. Keep z below see(y)[3]"""
        A = at(x, y, z); s.rod((x, y, z + r * .9), (x, y, s.T), .012, '#1b2036', 'rubber')
        s.turned([(r, 0), (r * 1.03, .012), (r * .98, .03), (r * .8, r * .38), (r * .45, r * .68), (r * .2, r * .8), (r * .18, r * 1.0), (0, r * 1.02)], col, 'gloss', A)
        s.turned([(r * .97, .004), (r * .76, r * .36), (0, r * .6)][::-1], '#fff4dc', s.glow((0, 1.2, 1.4)), A); s.pipe_ring(r * 1.01, .012, '#f2c14e', at(x, y, z + .008))
        return s.bulb((x, y, z), r * .34, light=light)

    def pipe_ring(s, R, r, col, mw, m='brass', seg=72):
        """ring of radius R and thickness r, lying flat round +Z of its matrix. Use K.wall(x, z) to stand it on a wall"""
        t = np.linspace(0, 2 * np.pi, seg, endpoint=False); u = np.linspace(0, 2 * np.pi, 16, endpoint=False); a, b = np.meshgrid(t, u, indexing='ij')
        V = np.stack([(R + r * np.cos(b)) * np.cos(a), (R + r * np.cos(b)) * np.sin(a), r * np.sin(b)], -1).reshape(-1, 3); q = C.gridq(seg + 1, 16, True) % (seg * 16)
        return s.obj(V, q[:, ::-1], colour(col), m, mw)

    def alarm(s, mw, r=.07):
        """the red emergency lamp: glows in the dark and goes out when the lamp comes on. mw is its place on a wall"""
        s.rod((0, 0, 0), (0, 0, r * .5), r * 1.3, '#d9dde8', 'steel', mw=mw)
        s.turned([(r, r * .4), (r, r * .9), (r * .8, r * 1.4), (r * .4, r * 1.7), (0, r * 1.78)], '#ff2a1c', s.glow((5, 0, 0)), mw); p = mw @ Vector((0, 0, r * 3.2))
        s.pipe_ring(r * 1.05, r * .1, '#d9dde8', mw @ at(0, 0, r), 'steel')
        return s.lamp(p, (9, 0, 0), RED, r)

    def screen(s, w, h, mw, col='#58e0ff', case='#e9edf7', power=(0, .03, 1), light=5, r=.05):
        """telly or computer screen in a rounded case, dark until level 2. Draw on it with shapes at a depth of .05 and more"""
        s.panel(w + .1, h + .1, case, mw, 'enamel', .04, r + .04, .015); s.panel(w, h, '#0b1230', mw @ at(0, 0, .036), 'gloss', .008, r, .004)
        s.panel(w * .96, h * .94, col, mw @ at(0, 0, .041), s.glow(power, .15, .12), .006, r, .002)
        return s.lamp(mw @ Vector((0, 0, .25)), (0, 0, light), tuple(colour(col)), .15)

    def shadow(s):
        """invisible lump at the standing place, so the floor there has a soft shadow for the crew's feet"""
        x, y, _ = s.stand; o = s.egg((x, y, s.B + .16), (.27, .2, .15), '#808080', 'cloth'); o.visible_camera = o.visible_glossy = False; s.fixed.append(o)
        return o

    def in_front(s, *objects):
        """moves objects into the clear picture that goes in front of the crew. They still cast shadows on the room"""
        s.front += objects

    # -------------------------------------------------------------- checks and pictures
    def points(s, o):
        """every corner of an object, in the room's own metres"""
        V = np.zeros(len(o.data.vertices) * 3); o.data.vertices.foreach_get('co', V); M = np.array(o.matrix_world)
        return V.reshape(-1, 3) @ M[:3, :3].T + M[:3, 3]

    def check(s):
        """says what stands in the way of the crew or of the engine room's core sockets, and checks the camera in numbers"""
        from bpy_extras.object_utils import world_to_camera_view as see
        bpy.context.view_layer.update(); r = s.sc.render; r.resolution_x, r.resolution_y = s.pixels
        off = max(abs(see(s.sc, s.cam, Vector((x, 0, z)))[i] - want[i]) * s.pixels[i] for x, z, want in ((s.L, s.B, (0, 0)), (s.R, s.T, (1, 1)), (s.L, s.T, (0, 1)), (s.R, s.B, (1, 0))) for i in (0, 1))
        print('%s: room corners land %.4f pixels from the picture corners at most' % (s.name, off)); assert off < .01
        for o in [o for o in s.objects if o not in s.fixed + s.front]:
            p = s.points(o)
            if s.stand:
                x, y, tall = s.stand; bad = (np.hypot(p[:, 0] - x, p[:, 1] - y) < .5) & (p[:, 2] > s.B + .06) & (p[:, 2] < s.B + tall)
                if bad.any():
                    print('  IN THE WAY of whoever stands here:', o.data.name, p[bad][0].round(2))
            if s.name == 'engine':
                k = FAR / (FAR + p[:, 1]); u, v = p[:, 0] * k, EYE + (p[:, 2] - EYE) * k
                for x, z in SOCKETS:
                    q = FAR / (FAR + 1.5); hit = (np.hypot(u - x * q, v - EYE - (z - EYE) * q) < .17) & (p[:, 1] < DEEP - .035)
                    if hit.any():
                        print('  OVER THE SOCKET at', (x, z), o.data.name, p[hit][0].round(2))

    def shoot_numbers(s):
        """draws the picture and returns it as light, not yet cut off at white: rows from the top, four numbers each"""
        C.gpu(); r = s.sc.render; r.engine = 'CYCLES'; c = s.sc.cycles; c.device = 'GPU'; c.samples = s.samples; c.use_denoising = True; c.sample_clamp_indirect = 6
        k = 2 if s.draft else 1; r.resolution_x, r.resolution_y = [n // k for n in s.pixels]; r.film_transparent = True; r.use_persistent_data = False
        p = os.path.join(bpy.app.tempdir, 'ship.exr'); r.filepath = p; r.image_settings.file_format = 'OPEN_EXR'; r.image_settings.color_mode = 'RGBA'; r.image_settings.color_depth = '16'
        bpy.ops.render.render(write_still=True); im = bpy.data.images.load(p, check_existing=False); a = np.empty(len(im.pixels), np.float32); im.pixels.foreach_get(a)
        a = a.reshape(im.size[1], im.size[0], 4)[::-1].astype(float); bpy.data.images.remove(im); os.remove(p)
        return a

    def draw(s, folder, levels=(0, 1, 2), finish=None):
        """draws the room at each level, then the things in front, and saves them all as webp"""
        os.makedirs(folder, exist_ok=True); s.check(); out = []; finish = finish or develop
        for o in s.front:
            o.visible_camera = False
        for n in levels:
            s.set_level(n); out.append(save(finish(s.shoot_numbers()), os.path.join(folder, '%s_%d.webp' % (s.name, n))))
        if s.front:
            s.set_level(1); seen = {o: o.visible_camera for o in s.objects}
            for o in s.objects:
                o.visible_camera = o in s.front
            out.append(save(finish(s.shoot_numbers()), os.path.join(folder, s.name + '_front.webp')))
            for o, v in seen.items():
                o.visible_camera = v
        return out


CORNERS = [(x, y, z) for z in (-1, 1) for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
CUBE = np.array([(3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)])


def develop(a, bloom=.22):
    """turns light into a picture from 0 to 1: a little glow round bright lamps, then the captain's colours and contrast"""
    al = a[..., 3:]; c = np.maximum(a[..., :3], 0); hot = np.clip(c - 1.1, 0, 5); n = a.shape[1]
    if bloom:
        c = c + bloom * sum(ndi.gaussian_filter(hot, (n * k, n * k, 0)) for k in (.004, .012, .03)) * al
    c = c / np.maximum(al, 1e-4); c = np.where(c <= .0031308, c * 12.92, 1.055 * np.maximum(c, .0031308) ** (1 / 2.4) - .055)
    return C.grade(np.dstack([np.clip(c, 0, 1), np.clip(al, 0, 1)]))


def save(im, path):
    """saves a picture of numbers from 0 to 1. A picture with no clear parts is saved without them"""
    p = Image.fromarray((np.clip(im, 0, 1) * 255 + .5).astype(np.uint8), 'RGBA'); solid = im[..., 3].min() > .995
    (p.convert('RGB') if solid else p).save(path, quality=95, method=6); print('%s %dx%d%s' % (path, *p.size, '' if solid else ', clear in places'))
    return path


def doll_house(folder, out, level=2, tall=1284, hull=True):
    """the whole ship put together flat, as the phone shows it, from the pictures in folder. A missing room is plain grey.

    1284 is about the height the ship has on a 1080 by 1920 phone."""
    L, R, B, T, _, _ = ROOMS['hull']; k = tall / (T - B); page = Image.new('RGBA', (round((R - L) * k), tall), C.BACKDROP)

    def lay(name, n):
        l, r, b, t, _, _ = ROOMS[name]; box = [round(v * k) for v in (l - L, T - t, r - L, T - b)]; size = (box[2] - box[0], box[3] - box[1]); p = os.path.join(folder, '%s_%s.webp' % (name, n))
        if os.path.exists(p):
            page.alpha_composite(Image.open(p).convert('RGBA').resize(size, Image.LANCZOS), (max(box[0], 0), max(box[1], 0)))
        elif name != 'hull' and n != 'front':
            page.paste(('#2b3048', '#6d7488', '#8d94a8')[n], box)
    for name in ROOMS:
        if name != 'hull':
            lay(name, level); lay(name, 'front')
    if hull:
        lay('hull', min(level, 1))
    page.convert('RGB').save(out)
    return out


def sheet(pictures, out, tall=500, names=()):
    """pictures side by side on dark blue, to compare them"""
    ims = [Image.open(p).convert('RGBA') for p in pictures]; ims = [i.resize((round(i.width * tall / i.height), tall), Image.LANCZOS) for i in ims]
    page = Image.new('RGBA', (sum(i.width + 16 for i in ims) + 16, tall + 60), C.BACKDROP); x = 16; pen = ImageDraw.Draw(page)
    for i, im in enumerate(ims):
        page.alpha_composite(im, (x, 44)); pen.text((x, 8), names[i] if names else os.path.basename(pictures[i]), fill='#aab8ff', font=ImageFont.load_default(24)); x += im.width + 16
    page.convert('RGB').save(out)
    return out


def run(name, build, lights=True, finish=None, levels='0,1,2'):
    """builds one room and draws it, following the words after the script's name (see the top of this file).

    lights=False leaves out the kit's lights, and finish turns light into a picture in place of develop()"""
    a = sys.argv[1:]; opt = dict(v.split('=') for v in a if '=' in v); draft = 'draft' in a; folder = opt.get('out')
    if draft and not folder:
        sys.exit('A draft needs somewhere to go: out=/some/folder')
    s = Ship(name, draft, int(opt.get('samples', 0)) or None); build(s)
    if lights:
        s.lights()
    if s.stand:
        s.shadow()
    pics = s.draw(folder or PICTURES, [int(n) for n in opt.get('levels', levels).split(',')], finish)
    if draft:
        sheet(pics, os.path.join(folder, name + '_sheet.png'))
        for n in opt.get('levels', levels).split(','):
            doll_house(folder, os.path.join(folder, 'ship_%s.png' % n), int(n))
    return s


if __name__ == '__main__':      # a quick corner of the bridge, to prove the camera, lamps and parts
    def corner(s):
        s.shell('#2c62c9', '#7d4426', side='#2553ad')
        s.tiles('back', 5, 2, ['#3672dc', '#2f69d0'], gap=.03, r=.02, lo=.06, hi=.86); s.tiles('floor', 9, 3, ['#a4602f', '#955429', '#b06a36'], r=.008, m='wood', brick=True)
        for i in range(6):
            s.screw((s.L + .06 + i * (s.w - .12) / 5, DEEP - .03, 5.35), .03)
        s.screen(.9, .5, wall(-.75, 5.9)); s.label('ON COURSE', .13, '#fff6dc', wall(-.75, 5.9, DEEP - .06)); s.alarm(wall(1.5, 6.2)); s.hanging_lamp(-.3, .7, 6.35)
        s.pipe([(-1.7, 1.45, 4.6), (-1.7, 1.45, 6.0), (-1.45, 1.45, 6.0), (-1.45, 1.45, 6.9)], .06, '#e8372c')
        s.box((-1.1, 1.1, 5.0), (.9, .6, .8), '#e8372c', r=.08); s.box((-1.1, 1.1, 5.42), (1.0, .7, .07), '#f2c14e', 'brass')
        for i, c in enumerate(('#ff4b3a', '#ffd23f', '#46e08a')):
            s.egg((-1.35 + i * .25, .95, 5.47), .06, c, s.glow((0, .1, 1.1)))
        s.in_front(s.box((1.4, .1, 4.85), (.6, .2, .5), '#8a4fd0', r=.06))
    run('bridge', corner)
