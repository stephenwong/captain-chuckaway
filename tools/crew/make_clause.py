"""Sculpts the finished portraits of Clause, the insurance robot, to sit beside the captain's.

    uv run --no-project --python 3.11 --with bpy==5.0.1 --with numpy --with scipy --with pillow python tools/crew/make_clause.py all out_folder/ [draft|good|full]

Give one mood (blank, suspicious or delighted), some joined with commas, or all. MOODS holds what changes with each mood:
the face on the screen, the way the head leans, the aerial and what the hands do. clause() builds the rest from shared parts.
The game loads the .webp files that slim.py makes from these pictures, so run that afterwards.
The head is built round (0, 0, 0) looking along -Y, then moved into place with one matrix. The body has its own matrix.
"""
import gc
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import crew_kit as K
import numpy as np
from mathutils import Matrix, Vector
from PIL import Image, ImageDraw, ImageFilter, ImageFont
from scipy import ndimage as ndi

FONTS = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../game/fonts/')
H = K.hexc
WHITE, METAL, GRIME = H('#ece7da'), H('#b4b9c8'), H('#4a4152')
STEEL, DARK, RUBBER, BRASS = H('#b9c0d2'), H('#23243a'), H('#2b2c44'), H('#ffb52c')
HOT = H('#ffe640')


# ------------------------------------------------------------------ worn paint
def noise(P, f, seed=0):
    """smooth random value from 0 to 1 at points P, with f bumps to each unit of length"""
    r = np.random.default_rng(seed).random((32, 32, 32)).astype(np.float32); p = np.asarray(P) * f + 100.37
    i = np.floor(p); t = p - i; t = t * t * (3 - 2 * t)
    return ndi.map_coordinates(r, ((i + t) % 32).T, order=1, mode='grid-wrap')


def fbm(P, f, seed=0, n=4):
    """noise with finer noise added on top"""
    return sum(noise(P, f * 2 ** i, seed + i) * .5 ** i for i in range(n)) / sum(.5 ** i for i in range(n))


def bump(m, scale, deep):
    """fine unevenness for cloth and old paint"""
    nt = m.node_tree; c, n, b = [nt.nodes.new('ShaderNode' + k) for k in ('TexCoord', 'TexNoise', 'Bump')]; n.inputs['Scale'].default_value = scale; n.inputs['Detail'].default_value = 3
    b.inputs['Distance'].default_value = deep; b.inputs['Strength'].default_value = .8; nt.links.new(c.outputs['Object'], n.inputs['Vector']); nt.links.new(n.outputs[0], b.inputs['Height']); nt.links.new(b.outputs[0], nt.nodes['Principled BSDF'].inputs['Normal'])


def materials(s):
    s.sc.cycles.caustics_reflective = s.sc.cycles.caustics_refractive = False      # gold trim threw pale scratches of light on the cloth
    s.mat('rubber', rough=.42, coat=.15); s.mat('screen', rough=.22, coat=0, emit=1.2); s.mat('amber', rough=.15, coat=1, emit=1.0)
    n = s.MT['screen'].node_tree; b = n.nodes['Principled BSDF'].inputs['Base Color']; n.links.remove(b.links[0]); b.default_value = (.004, .005, .012, 1)     # only its own light
    n.nodes['Principled BSDF'].inputs['Specular IOR Level'].default_value = .16
    s.mat('paper', rough=.7, emit=.02); s.mat('steel', rough=.28, metal=.75, coat=.25); s.mat('wood', rough=.42, coat=.3); s.mat('tie', rough=.38, sheen=.05, coat=.25); s.mat('suit', rough=.62, sheen=.25); s.mat('satin', rough=.32, sheen=.1, coat=.2); s.mat('shirt', rough=.6, sheen=.08)
    s.MT['tie'].node_tree.nodes['Principled BSDF'].inputs['Coat Roughness'].default_value = .30      # silk, not varnish
    for name, scale, deep in (('suit', 170, .005), ('shirt', 150, .004), ('enamel', 16, .004), ('tie', 130, .004)):
        bump(s.MT[name], scale, deep)
    # 'paint' turns to bare metal where the colour's alpha is 0
    m = s.mat('paint', rough=.30, coat=.35); nt = m.node_tree; v = nt.nodes['Principled BSDF'].inputs
    a = next(n for n in nt.nodes if n.type == 'ATTRIBUTE')
    for name, bare, whole in (('Metallic', .55, 0), ('Roughness', .36, .30), ('Coat Weight', 0, .4)):
        r = nt.nodes.new('ShaderNodeMapRange'); r.inputs['To Min'].default_value = bare; r.inputs['To Max'].default_value = whole
        nt.links.new(a.outputs['Alpha'], r.inputs[0]); nt.links.new(r.outputs[0], v[name])
    bump(m, 14, .004)


def finer(V, Q):
    """splits each face in four, so paint can have sharper edges"""
    n = len(V); E = np.stack([Q, np.roll(Q, -1, 1)], -1).reshape(-1, 2); E.sort(1); k, back = np.unique(E[:, 0] * n + E[:, 1], return_inverse=True); e = n + back.reshape(-1, 4)
    c = n + len(k) + np.arange(len(Q)); W = np.concatenate([V, (V[k // n] + V[k % n]) / 2, V[Q].mean(1)])
    return W, np.concatenate([np.stack([Q[:, i], e[:, i], c, e[:, i - 1]], -1) for i in range(4)])


def paint(s, d, g, mw=K.I4, base=WHITE, seed=0, wear=1., whole=None, drips=(), stripe=None, worn=None, dirt=None):
    """object from field d in scuffed enamel. whole is the field before slots were cut, so their insides go dark. drips are (point, length) of rust runs. stripe is (depth, half width, colour) of a faded painted line. worn(points) says where knocks land: above 0 more chips, below 0 fewer. dirt(points) is how grubby each place is, 0 to 1"""
    V, Q = finer(*K.nets(d, g)); e = g.h * 1.5
    N = K.nrm(np.stack([g.at(d, V + np.eye(3)[k] * e) - g.at(d, V - np.eye(3)[k] * e) for k in range(3)], -1))
    c = K.cavity(d, g, V, .05); col = np.broadcast_to(base, V.shape).copy()
    col = col * (.76 + .24 * fbm(V, 1.6, seed + 40, 3))[:, None]                         # uneven, faded paint
    if stripe:
        col = K.mix(col, stripe[2], (.72 + .28 * noise(V, 4, seed + 6)) * K.sst(.006, -.006, np.abs(V[:, 1] - stripe[0]) - stripe[1]))
    streak = K.sst(.56, .80, fbm(V * [6, 6, .8], 1.3, seed + 9, 3)) * (np.abs(N[:, 2]) < .5)
    col = K.mix(col, H('#a98d6c'), .20 * streak * wear)                                  # old drips
    col = K.mix(col, GRIME, np.clip(-c * .85, 0, .62) * (.55 + .6 * noise(V, 7, seed + 3)))  # dirt in the corners
    if dirt is not None:
        col = K.mix(col, H('#8a6f5c'), np.clip(dirt(V), 0, 1) * np.clip(.15 + 1.1 * fbm(V * [1, 1, .6], 7, seed + 15, 3), 0, 1))
    r = np.random.default_rng(seed + 70)
    for i in range(min(48, int(9 * wear * np.ptp(V, 0).max() ** 2))):                                                    # fine scratches
        p = V[r.integers(len(V))]; n = N[np.argmin(((V[::50] - p) ** 2).sum(1)) * 50]; t = np.cross(n, r.normal(size=3)); t /= np.linalg.norm(t) + 1e-9; L = .06 + .30 * r.random() ** 2
        q = V - p; near = np.abs(q).max(1) < L; u = q[near] @ t; w = np.linalg.norm(q[near] - u[:, None] * t, axis=1)
        k = (np.clip(1.3 - w / .0065, 0, 1) * (np.abs(u) < L)); col[near] = K.mix(col[near], H('#8b8494') if i % 3 else H('#fffaf0'), .55 * k)
    for p, L in drips:                                                                  # rust below screws and seams
        q = V - p; k = -q[:, 2]; near = (np.abs(q[:, 1]) < .16) & (k > -.10) & (k < L); q, k = q[near], k[near]; w = .045 * (1 - k / L * .6) + .02 * (noise(V[near] * [8, 8, 1.5], 2, seed + 12) - .5)
        run = K.sst(1.3, .5, np.abs(q[:, 0] + .02 * np.sin(k * 9 + p[0] * 20)) / w) * K.sst(1, .1, k / L) * K.sst(-.10, .0, k); col[near] = K.mix(col[near], H('#a35a24'), .85 * run)
    f = fbm(V, 10, seed + 20, 4); f2 = fbm(V, 2.6, seed + 30, 3)
    raised = c if whole is None else K.cavity(whole, g, V, .05)                          # cut slots do not count as edges
    score = np.clip(raised, 0, 1.0) * .30 * wear + (f - .5) * 1.0 + (f2 - .5) * .8 * wear + (0 if worn is None else worn(V))
    bare = K.sst(.405, .418, score); thin = .040 * noise(V, 3.5, seed + 60) ** .7; rim = K.sst(.365 + thin - .012, .378 + thin, score) - bare       # the undercoat shows more in some places
    col = K.mix(col, H('#8a5a4a'), .80 * np.clip(rim, 0, 1)); col = K.mix(col, METAL * (.75 + .5 * noise(V, 30, 5))[:, None], bare)
    V = V - N * (.010 * bare)[:, None]
    if whole is not None:
        k = K.sst(.010, .05, -g.at(whole, V)); col = K.mix(col, DARK * .45, .93 * k); bare = bare * (1 - k)
    o = s.obj(V, Q, col, 'paint', mw)
    o.data.attributes['Col'].data.foreach_set('color', np.c_[np.clip(col, 0, 1), 1 - bare].astype(np.float32).ravel())
    return o


def slab(g, r, rnd, bulge=(.05, .05, .05), c=(0, 0, 0), taper=0, sq=None):
    """box with rounded edges and softly swollen sides. taper widens the bottom"""
    x, y, z = g.X - c[0], g.Y - c[1], g.Z - c[2]; kx = 1 - taper * z / r[2]; x = x / kx
    X, Y, Z = [np.clip(v / q, -1, 1) ** 2 for v, q in ((x, r[0]), (y, r[1]), (z, r[2]))]
    q = [np.abs(x) - (r[0] - rnd + bulge[0] * (1 - Y) * (1 - Z)), np.abs(y) - (r[1] - rnd + bulge[1] * (1 - X) * (1 - Z)), np.abs(z) - (r[2] - rnd + bulge[2] * (1 - X) * (1 - Y))]
    return (np.sqrt(sum(np.maximum(v, 0) ** 2 for v in q)) + np.minimum(np.maximum.reduce(q), 0) - rnd).astype(np.float32)


def hole(g, hw, hh, r, z, back):
    """rounded-corner hole from the front to depth back, for a screen"""
    e = np.hypot(np.maximum(np.abs(g.X) - hw + r, 0), np.maximum(np.abs(g.Z - z) - hh + r, 0)) - r
    return np.maximum(e, g.Y - back).astype(np.float32)


def groove(d, plane, w=.012, deep=.022):
    """cuts a thin seam into d where plane is 0"""
    return K.smax(d, -np.maximum(np.abs(plane) - w, -(d + deep)), .012)


# ------------------------------------------------------------------ pictures laid on surfaces
def font(size, bold=True):
    return ImageFont.truetype(FONTS + ('lilita-one.ttf' if bold else 'fredoka.ttf'), size)


def decal(s, img, mw, w, h, m='paper', step=.0055, hit=None, lift=.005, curl=None, tone=1.):
    """lays a picture on a w by h patch facing +Z of mw. hit(P, n) moves points onto a surface; curl(u, v) lifts them"""
    im = np.asarray(img.convert('RGBA')).astype(float) / 255; nx, ny = max(8, int(w / step)), max(8, int(h / step))
    u, v = np.meshgrid(np.linspace(-1, 1, nx), np.linspace(-1, 1, ny), indexing='xy'); uv = [((1 - v) / 2 * (im.shape[0] - 1)).ravel(), ((u + 1) / 2 * (im.shape[1] - 1)).ravel()]
    k = max(1, im.shape[1] / nx); im = ndi.gaussian_filter(im, (k * .4, k * .4, 0)); C = np.stack([ndi.map_coordinates(im[..., i], uv, order=1) for i in range(4)], -1)
    P = np.stack([u * w / 2, v * h / 2, np.full_like(u, lift)], -1).reshape(-1, 3)
    if curl is not None:
        P[:, 2] += curl(u, v).ravel()
    if hit is not None:
        P = hit(P)
    Q = K.gridq(ny, nx, False); Q = Q[(C[Q, 3] > .5).all(1)]; c = C[:, :3]; c = np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)
    return s.obj(P, Q, c * tone, m, mw)


def onto(d, g, place, reach=.6):
    """for decal(): drops each point of a patch along its own -Z until it meets the surface d. place is the patch's matrix in d's space"""
    M = np.array(place)

    def hit(P):
        W = P @ M[:3, :3].T + M[:3, 3]; n = -M[:3, 2]; W0 = W - n * reach / 2; done = np.zeros(len(W), bool); t = np.zeros(len(W))
        for _ in range(60):
            v = g.at(d, W0 + n * t[:, None]); t = np.where(done, t, t + np.maximum(v * .8, .0005)); done |= v < .002
        return np.c_[P[:, :2], P[:, 2] + reach / 2 - t + .008]
    return hit


def sticker(kind):
    """old labels: 'pass', 'asset' or 'fragile'. Returns a see-through picture"""
    W, Hh = dict(**{'pass': (420, 420), 'fragile': (760, 300)}).get(kind, (640, 320)); im = Image.new('RGBA', (W, Hh)); p = ImageDraw.Draw(im); mid = W // 2
    def t(y, words, size, fill, x=mid):
        p.text((x, y), words, font=font(size), fill=fill, anchor='mm')
    if kind == 'pass':
        p.ellipse((6, 6, 414, 414), fill='#f4ecd6'); p.ellipse((22, 22, 398, 398), fill='#1fa06a'); p.ellipse((54, 54, 366, 366), fill='#f4ecd6')
        p.rounded_rectangle((8, 96, 412, 190), 16, fill='#17794f'); t(142, 'PASSED', 104, '#fdf6e2'); t(250, 'BARELY', 82, '#c8303a'); p.line((176, 316, 200, 340, 248, 288), fill='#1fa06a', width=20, joint='curve')
    elif kind == 'asset':
        p.rounded_rectangle((4, 4, 636, 316), 26, fill='#f3ead2'); t(62, 'ASSET 27B', 82, '#2a2f55'); r = np.random.default_rng(4); x = 50
        while x < 580:
            w = int(r.integers(5, 18)); p.rectangle((x, 122, x + w, 236), fill='#22243a'); x += w + int(r.integers(6, 16))
        t(276, 'DO NOT HUG', 52, '#c23a3a')
    else:
        p.rounded_rectangle((4, 4, 756, 296), 26, fill='#ffb92e'); p.rounded_rectangle((18, 18, 742, 282), 16, outline='#2a2338', width=8); t(100, 'FRAGILE', 150, '#2a2338'); t(222, '(FEELINGS)', 98, '#8a1f33')
    a = np.asarray(im).astype(float); y, x = np.mgrid[0:Hh, 0:W]; n = fbm(np.c_[x.ravel() / 60, y.ravel() / 60, np.full(x.size, len(kind))], 1, 11, 4).reshape(Hh, W)
    wear = K.sst(.70, .73, n + .10 * (np.minimum.reduce([x, y, W - x, Hh - y]) < 14)); a[..., :3] = a[..., :3] * (1 - wear[..., None]) + np.array([214, 200, 178]) * wear[..., None]    # rubbed patches
    a[..., :3] *= (.86 + .2 * n)[..., None]
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), 'RGBA')


def form(kind=0):
    """the claim form: big enough words to read at portrait size"""
    im = Image.new('RGBA', (760, 940), '#fbf6e8'); p = ImageDraw.Draw(im); ink = '#232a55'
    p.rectangle((0, 96, 760, 262), fill='#6b36c9'); p.text((380, 180), 'CLAIM 1', font=font(158), fill='#fff6dc', anchor='mm')
    rows = [('MISSING CORES', None), ('THIEF', '?'), ('SOFAS LOST', '9'), ('REGRETS', '0')]
    p.text((380, 322), rows[0][0], font=font(88), fill=ink, anchor='mm')
    for i, (a, b) in enumerate(rows[1:]):
        y = 432 + i * 112; p.rounded_rectangle((44, y - 34, 112, y + 34), 10, outline=ink, width=9)
        if i != 1 or kind == 1:
            p.line((56, y, 78, y + 24, 122, y - 40), fill='#e0364a', width=17, joint='curve')
        p.text((142, y), a, font=font(76), fill=ink, anchor='lm'); p.text((690, y), b, font=font(98), fill='#e0364a', anchor='mm')
    if kind == 2:                           # the thief is ringed, twice
        for q in (0, 9):
            p.arc((630 - q, 366 + q, 752 + q, 500 - q), 20 + q * 5, 372 + q * 5, fill='#e0364a', width=9)
    for i in range(2):
        p.rounded_rectangle((44, 746 + i * 40, 420 - i * 90, 760 + i * 40), 7, fill='#aab0cc')
    st = Image.new('RGBA', (430, 150)); q = ImageDraw.Draw(st); pen, word = ('#158a58', 'LOVELY') if kind == 1 else ('#e0364a', 'PENDING'); q.rounded_rectangle((8, 8, 422, 142), 22, outline=pen, width=12); q.text((215, 76), word, font=font(94), fill=pen, anchor='mm')
    st = st.rotate(9, expand=True, resample=Image.BICUBIC); im.alpha_composite(st, (318, 752))
    mug = Image.new('RGBA', im.size); q = ImageDraw.Draw(mug)                      # somebody put a mug down on it, and it has been folded
    q.ellipse((-70, 640, 190, 900), outline=(150, 92, 40, 105), width=15); q.ellipse((-58, 650, 182, 890), outline=(150, 92, 40, 60), width=8); q.line((0, 498, 760, 490), fill=(120, 100, 120, 70), width=5); q.line((0, 504, 760, 496), fill=(255, 255, 255, 120), width=5); im.alpha_composite(mug)
    return im


# ------------------------------------------------------------------ the screen face
def field(U, V, shapes, hw, hh, seed):
    """how far each place on the glass is from the nearest shape"""
    rng = np.random.default_rng(seed); row = np.floor(V / .03); slip = .6 * rng.normal(size=200)[row.astype(int) % 200]; u = U + .0016 * slip; d = np.full(U.shape, 9.)
    for q in shapes:
        if q[0] == 'line':
            P = K.spline(q[1], 24); e = np.full(U.shape, 9.)
            for a, b in zip(P[:-1], P[1:]):
                t = np.clip(((u - a[0]) * (b - a)[0] + (V - a[1]) * (b - a)[1]) / ((b - a) @ (b - a)), 0, 1); e = np.minimum(e, np.hypot(u - a[0] - t * (b - a)[0], V - a[1] - t * (b - a)[1]))
            e = e - q[2]
        else:
            _, x, z, w, h, rr, lean = q[:7]; k = math.radians(lean); a = (u - x) * math.cos(k) + (V - z) * math.sin(k); b = -(u - x) * math.sin(k) + (V - z) * math.cos(k)
            qx, qz = np.abs(a) - w + rr, np.abs(b) - h + rr; e = np.hypot(np.maximum(qx, 0), np.maximum(qz, 0)) + np.minimum(np.maximum(qx, qz), 0) - rr
            if len(q) > 7 and q[7] is not None:
                e = np.maximum(e, V - (z + q[7] + q[8] * (u - x)))
        d = np.minimum(d, e)
    return d


def face(U, V, shapes, hw, hh, seed=0, faint=()):
    """picture on the screen, as light: glowing shapes, soft halo, faint lines. U and V are places on the glass.

    shapes: ('eye', x, z, half width, half height, corner, lean, lid height or None, lid slope), ('bar', ... same first seven)
    or ('line', points, half thickness). faint is a list of (how bright, shapes) drawn dimly behind them"""
    dim = np.zeros(U.shape)
    for power, q in faint:
        dim = np.maximum(dim, power * np.clip(-field(U, V, q, hw, hh, seed) / .012 + .5, 0, 1))
    d = field(U, V, shapes, hw, hh, seed)
    r2 = (U / hw) ** 2 + (V / hh) ** 2; bg = K.mix(H('#171c4a'), H('#04050f'), K.sst(.0, 1.6, r2))
    lines = .5 + .5 * np.cos(V * 2 * np.pi / .036); bg = bg * (.55 + .70 * lines)[..., None]
    halo = np.exp(-np.maximum(d, 0) / .035) * .26 + np.exp(-np.maximum(d, 0) / .13) * .075; on = K.sst(.007, -.007, d)
    lit = K.mix(H('#ffb300'), HOT, K.sst(.0, .022, -d)) * (.80 + .20 * lines)[..., None]
    a = (U + hw) * .82 - (hh - V) * .57; edge = K.sst(1.0, .86, np.abs(U / hw)) * K.sst(1.0, .84, np.abs(V / hh)) * K.sst(.15, .75, V / hh)      # two crisp streaks of light in one corner of the glass
    streak = (K.sst(.0, .012, a - .20) * K.sst(.0, .012, .33 - a) + K.sst(.0, .012, a - .39) * K.sst(.0, .012, .43 - a)) * edge; bg = bg + (H('#8d9cf0') * .16)[None, None] * streak[..., None] + H('#ffa51e')[None, None] * (dim * (.6 + .4 * lines))[..., None]
    c = bg * (1 - on[..., None]) + H('#ffa51e') * (halo * (1 - on))[..., None] + lit * on[..., None]
    return np.clip(c, 0, 1)


def screen(s, mw, hw, hh, y, shapes, z0=0, bulge=.09, seed=0, faint=()):
    """curved glass with the face on it, hw by hh (half sizes), its edge at depth y"""
    st = max(.003, s.h * .28); nx, ny = int(2 * hw / st), int(2 * hh / st); u, v = np.meshgrid(np.linspace(-hw, hw, nx), np.linspace(-hh, hh, ny), indexing='xy')
    b = bulge * (1 - (u / hw) ** 2 * .9) * (1 - (v / hh) ** 2 * .9); V = np.stack([u, y - b, v + z0], -1)
    return s.obj(V.reshape(-1, 3), K.gridq(ny, nx, False), face(u, v, shapes, hw, hh, seed, faint).reshape(-1, 3), 'screen', mw)


def roundrect(hw, hh, r, n=160):
    """points round a rectangle with rounded corners, evenly spaced, joined end to start"""
    P = []
    for cx, cz, a in ((hw - r, hh - r, 0), (-hw + r, hh - r, 90), (-hw + r, -hh + r, 180), (hw - r, -hh + r, 270)):
        t = np.radians(np.linspace(a, a + 90, 14)); P += list(np.c_[cx + r * np.cos(t), cz + r * np.sin(t)])
    P = np.array(P + P[:1]); L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]; q = np.linspace(0, L[-1], n)
    return np.c_[np.interp(q, L, P[:, 0]), np.interp(q, L, P[:, 1])]


def ring(s, P, r, m, col, mw=K.I4, face=(0, -1, 0), seg=16, flat=1.):
    """tube round the closed path P, with no gap where it joins"""
    P = np.asarray(P)[:-1]; T = K.nrm(np.roll(P, -1, 0) - np.roll(P, 1, 0)); S = K.nrm(np.cross(T, np.array(face, float))); N = K.nrm(np.cross(S, T)); th = np.linspace(0, 2 * np.pi, seg, endpoint=False)
    V = P[:, None] + S[:, None] * (r * np.cos(th))[None, :, None] + N[:, None] * (r * flat * np.sin(th))[None, :, None]; n = len(P); q = K.gridq(n + 1, seg, True) % (n * seg)
    return s.obj(V.reshape(-1, 3), q[:, ::-1], col, m, mw)


# ------------------------------------------------------------------ small parts
def screw(s, p, n, r=.05, mw=K.I4, spin=.5, col=STEEL):
    M = mw @ K.aim(p, n, spin); s.lathe([(0, -r * .4), (r * 1.25, -r * .4), (r * 1.25, r * .05), (r, r * .12), (r * .95, r * .42), (r * .7, r * .6), (0, r * .66)], 'steel', col, M, 28)
    s.poly([(-r * .72, -r * .13), (r * .72, -r * .13), (r * .72, r * .13), (-r * .72, r * .13)], 0, r * .7, 'rubber', DARK * .6, M, bev=.001)


def knob(s, p, n, r, mw=K.I4, big=True, spin=0., cap=BRASS):
    """side dial: rubber foot, grooved grip, metal cap and a pointer"""
    M = mw @ K.aim(p, n, spin); s.lathe([(0, -.05), (r * 1.22, -.05), (r * 1.25, .02), (r * 1.12, .06), (0, .06)], 'rubber', RUBBER, M, 64)
    s.lathe([(r * .92, .05), (r * 1.0, .08), (r * .97, r * .62), (r * .86, r * .74), (r * .72, r * .76), (r * .70, r * .70), (0, r * .70)], 'steel', STEEL * .95, M, 144, flute=(18, .045))
    s.lathe([(0, r * .6), (r * .56, r * .69), (r * .54, r * .80), (r * .40, r * .87), (0, r * .90)], 'gold' if big else 'steel', cap, M, 48)
    s.poly([(-r * .07, r * .60), (r * .07, r * .60), (r * .07, r * .94), (-r * .07, r * .94)], r * .5, r * .80, 'glow', H('#ff5a3c'), M, bev=.003)


def aerial(s, P, mw, r=.034, bulb=.135, spring=False, base=1., glow=1.):
    """bent rod along P with a glowing bulb on the end"""
    P = np.array(P, float); M = mw @ K.at(*P[0]); b = base; P = ndi.gaussian_filter1d(K.spline(P, 120, 1), 2.5, axis=0, mode='nearest')
    s.lathe([(0, -.08), (.23 * b, -.08), (.24 * b, -.01), (.20 * b, .04), (.15 * b, .05), (.13 * b, .11), (.09 * b, .13), (.08 * b, .19), (0, .19)], 'rubber', RUBBER, M, 48); s.lathe([(.165 * b, .035), (.185 * b, .05), (.165 * b, .068), (.14 * b, .05)], 'gold', BRASS, M, 48)
    if spring:
        t = np.linspace(0, 1, 220); q = t * 2 * np.pi * 6.5; c = np.array([P[min(119, int(v * 40))] for v in t]); end = np.sqrt(np.clip(np.minimum(t, 1 - t) / .035, 0, 1)); s.sweep(c + np.c_[np.cos(q), np.sin(q), np.zeros(220)] * (.045 + .040 * end)[:, None], .022 * end + 1e-4, .022 * end + 1e-4, 'steel', STEEL, seg=10, mw=mw)
    w = np.interp(np.linspace(0, 1, 120), [0, .34, .345, .68, .685, 1], [r, r, r * .8, r * .8, r * .62, r * .62]); s.sweep(P, w, w, 'steel', STEEL, seg=16, mw=mw)
    for i in (41, 82):
        s.ball(P[i], (r * 1.25,) * 3, 'steel', STEEL, mw, seg=16)
    e = P[-1]; M = mw @ K.aim(e, P[-1] - P[-6]); s.lathe([(0, -.05), (bulb * .42, -.05), (bulb * .55, 0), (bulb * .62, .05), (bulb * .5, .07), (0, .07)], 'gold', BRASS, M, 32)
    a = np.linspace(0, np.pi, 30); prof = np.c_[np.sin(a) * bulb, -np.cos(a) * bulb * 1.08 + bulb * .95 + .04]; th = np.linspace(0, 2 * np.pi, 48, endpoint=False); R = np.array(M.to_3x3()); face = -(np.stack([np.outer(np.sin(a), np.cos(th)), np.outer(np.sin(a), np.sin(th)), -np.outer(np.cos(a), np.ones(48))], -1) @ R.T)[..., 1]      # hot in the middle, amber at the rim
    c = K.mix(K.mix(H('#ff7a00'), H('#ffc820'), K.sst(.1, .62, face)), H('#fff3a0'), K.sst(.66, .97, face)) * glow; o = np.stack([np.outer(prof[:, 0], np.cos(th)), np.outer(prof[:, 0], np.sin(th)), np.outer(prof[:, 1], np.ones(48))], -1); s.obj(o.reshape(-1, 3), K.gridq(30, 48, True), c.reshape(-1, 3), 'amber', M)


def hose(s, P, r, rib=.10, pitch=.085, col=RUBBER, m='rubber', mw=K.I4):
    """ribbed pipe along P"""
    P = K.spline(P, 260); L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]; w = r * (1 + rib * np.sin(L / pitch * 2 * np.pi)); g = np.sin(L / pitch * 2 * np.pi) * .5 + .5
    s.sweep(P, w, w, m, col, seg=36, mw=mw, tone=.55 + .6 * g)


def finger(s, P, r, mw, tip='rubber', shell=WHITE):
    """jointed finger through points P: enamel or steel links, dark ball joints with pins, a soft tip"""
    P = [np.array(p, float) for p in P]
    for i, (a, b) in enumerate(zip(P[:-1], P[1:])):
        k = r * (1 - .08 * i); L = np.linalg.norm(b - a); last = i == len(P) - 2; M = mw @ K.aim(a, b - a)
        s.ball(a, (k * .92,) * 3, 'steel', STEEL * .7, mw, seg=24)
        q = [(0, k * .45), (k * .72, k * .45), (k * .98, k * .62), (k * 1.02, L * .5), (k * .96, L - k * .62), (k * .70, L - k * .45), (0, L - k * .45)] if not last else \
            [(0, k * .45), (k * .72, k * .45), (k * .98, k * .62), (k * .98, L * .52), (k * .80, L * .56), (0, L * .56)]
        s.lathe(q, 'enamel', shell, M, 32)
        if last:
            a = np.linspace(0, np.pi / 2, 10); s.lathe([(0, L * .5), (k * .88, L * .5)] + [(k * .9 * math.cos(t), L * .62 + (L * .42) * math.sin(t)) for t in a], tip, RUBBER * 1.3 if tip == 'rubber' else STEEL, M, 32)


def tie(s, d, g, xs, zs, ws, thick=.06, lift=.045, m='tie', c1=H('#5a22c4'), c2=H('#8d4cf0'), line=BRASS * .95, knot=(.2, .17, .13), stripes=True, mw=K.I4, off=None):
    """neck tie lying on the front of body d. xs and ws are its middle and half width at the heights zs; the knot sits at the top"""
    n = 520; seg = 480; z = np.linspace(zs[0], zs[-1], n); x = K.spline(np.c_[zs[::-1], xs[::-1]], 400); x = np.interp(z, x[:, 0], x[:, 1]); w = np.interp(z, zs[::-1], ws[::-1]); p, _ = g.front(d, x, z)
    y = ndi.gaussian_filter1d(ndi.minimum_filter1d(p[:, 1], 21), 16, mode='nearest') - lift
    if off is not None:
        y = y + off(z)
    P = np.c_[x, y, z]; th = np.linspace(0, 2 * np.pi, seg, endpoint=False); cs, sn = np.cos(th), np.sin(th); T = K.nrm(np.gradient(P, axis=0)); S = K.nrm(np.cross(np.broadcast_to([0, -1., 0], P.shape), T)) ; S *= np.sign(S[:, :1]); N = K.nrm(np.cross(S, T)); N *= -np.sign(N[:, 1:2])
    a = np.sign(cs) * np.abs(cs) ** .7; b = np.sign(sn) * np.abs(sn) ** .7; run = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]; W = w[:, None] * a
    fold = -.034 * np.exp(-(W / .05) ** 2) * np.exp(-((run[:, None] - .12) / .2) ** 2) + .010 * np.sin(run[:, None] * 5 + W * 9)
    V = P[:, None] + S[:, None] * W[..., None] + N[:, None] * (thick * b * np.clip(w / .1, .2, 1)[:, None] + fold * (b > 0))[..., None]
    f = ((run[:, None] - W * .85) / .30) % 1 if stripes else np.full(W.shape, .3); col = K.mix(c1, c2, K.sst(.49, .51, f) * stripes)
    if stripes:
        col = K.mix(col, line, K.sst(.040, .018, np.abs(f - .5))); col = K.mix(col, line, K.sst(.040, .018, np.minimum(f, 1 - f)))
    o = V.reshape(-1, 3); q = K.gridq(n, seg, True); A, B, C = o[q[5000, 0]], o[q[5000, 1]], o[q[5000, 2]]; mid = P[q[5000, 0] // seg]
    if np.cross(B - A, C - A) @ (A - mid) < 0:
        q = q[:, ::-1]
    s.obj(o, q, col.reshape(-1, 3), m, mw)
    kx, ky, kz = knot; G = K.Grid((-kx - .1, -ky - .1, -kz - .1), (kx + .1, ky + .1, kz + .1), min(s.h, .0075)); t = np.clip((G.Z + kz) / (2 * kz), 0, 1); X = G.X / (.62 + .38 * t)
    v = (np.sqrt(np.maximum(np.abs(X) - kx + .06, 0) ** 2 + np.maximum(np.abs(G.Y) - ky + .06, 0) ** 2 + np.maximum(np.abs(G.Z) - kz + .05, 0) ** 2) - .055).astype(np.float32); v = v + .012 * np.exp(-((G.X * .9 + G.Z - .02) / .02) ** 2)
    VV, Q = finer(*finer(*K.nets(v, G))); f = ((VV[:, 2] - VV[:, 0] * .75) / .26 + .3) % 1; cc = K.mix(c1, c2, K.sst(.48, .52, f) * stripes); cc = cc if not stripes else K.mix(cc, line, K.sst(.047, .021, np.abs(f - .5)))
    lean = math.degrees(math.atan2(xs[1] - xs[0], zs[0] - zs[1])) * .6; s.obj(VV, Q, cc, m, mw @ K.at(P[0, 0], P[0, 1] - .035, P[0, 2] + kz * .55) @ K.turn(-lean, 'Y'))
    return P


def collar(s, c, rn, high=.24, drop=.34, wide=.26, gap=6, spread=.42, point=.20, col=H('#e4dfea'), mw=K.I4, lift=(0, 0), flat=.85, wing=0.):
    """turned-down shirt collar round a neck at c of radius rn, open at the front. lift raises one side's point; wing flares both"""
    for side, up in zip((-1, 1), lift):
        th = np.radians(np.linspace(gap, 186, 90)); prof_t = np.linspace(0, 1, 40); front = np.exp(-(th / .75) ** 2)
        rows = []
        for t in prof_t:                    # up the inside, over the fold, then down the outside
            if t < .3:
                k = t / .3; r = rn + .0 * th; z = high * k - .02 + 0 * th; f = 0
            else:
                k = (t - .3) / .7; r = rn + .045 + (wide + wing * front) * k ** .85 + .05 * np.sin(k * np.pi); z = high + .035 * np.sin(min(k * 5, 1) * np.pi) - (drop + point * front) * k + up * front * k ** 1.5; f = k
            a = th + spread * f * front; rows.append(np.stack([c[0] + side * r * np.sin(a), c[1] - r * np.cos(a) * flat, c[2] + z], -1))
        A = np.array(rows).transpose(1, 0, 2); du = np.gradient(A, axis=0); dv = np.gradient(A, axis=1); n = K.nrm(np.cross(du, dv)); n = ndi.gaussian_filter(n, (1, 1, 0)); hh = .017 * np.clip(np.minimum(np.arange(90), 89 - np.arange(90)) / 2 + .15, 0, 1)[:, None, None]
        L = np.concatenate([A + n * hh, (A - n * hh)[:, ::-1]], 1); q = K.gridq(90, 80, True)
        P = L.reshape(-1, 3); e = P[q[2000]]; m = A.reshape(-1, 3)[(q[2000, 0] // 80) * 40 + min(q[2000, 0] % 80, 79 - q[2000, 0] % 80)]
        if np.cross(e[1] - e[0], e[2] - e[0]) @ (e[0] - m) < 0:
            q = q[:, ::-1]
        s.obj(P, q, col, 'shirt', mw); path = A[4:70, 35]; stitches(s, A[3, 13:37] + [0, -.024, .004], H('#8478b4'), mw, r=.0075); stitches(s, path + [0, -.030, .006], H('#8478b4'), mw, r=.0075)


def clipboard(s, M, w=.56, h=.74, kind=0, fold=1):
    """board, claim form and steel clip facing +Z of M, with y up"""
    g = K.Grid((-w - .06, -h - .06, -.09), (w + .06, h + .06, .09), min(s.h, .016)); d = g.box((0, 0, 0), (w, h, .035), .03); q = np.maximum(np.hypot(np.maximum(np.abs(g.X) - w + .10, 0), np.maximum(np.abs(g.Y) - h + .10, 0)) - .10, d); V, Q = K.nets(q.astype(np.float32), g)
    grain = fbm(V * [9, 1.1, 1], 2, 3, 3); c = K.mix(H('#7a3f1c'), H('#b8692f'), K.sst(.3, .7, grain)); edge = np.minimum(w - np.abs(V[:, 0]), h - np.abs(V[:, 1])); c = K.mix(c, H('#dc9a58'), K.sst(.035, .0, edge + .05 * (fbm(V, 6, 8) - .5)) * .8); s.obj(V, Q, c, 'wood', M)
    pw, ph = w * 2 - .13, h * 2 - .20
    blank = Image.new('RGBA', (60, 80), '#e6dcc4')
    decal(s, blank, M @ K.at(.012, -.045, .040) @ K.turn(-2.2, 'Z'), pw, ph, step=.03); decal(s, blank, M @ K.at(-.006, -.05, .046) @ K.turn(1.6, 'Z'), pw, ph, step=.03)
    bend = lambda u, v: fold * .16 * np.clip((u - v - 1.35) / .65, 0, 1) ** 2 + .008 * np.sin(u * 2 + 1) * (1 - v) / 2
    decal(s, form(kind), M @ K.at(0, -.05, .055), pw, ph, step=max(.0042, s.h * .35), curl=bend, tone=.69)
    G = K.Grid((-.34, -.16, -.04), (.34, .24, .16), min(s.h, .014)); k = G.box((0, 0, .055), (.27, .085, .035), .03); k = K.smin(k, G.box((0, .085, .06), (.13, .075, .032), .03), .05); k = K.smax(k, -(np.hypot(G.X, G.Y - .10) - .035).astype(np.float32), .012); s.sculpt(k, G, STEEL, 'steel', M @ K.at(0, h - .07, .03), shade=DARK)
    s.sweep(np.c_[np.linspace(-.24, .24, 30), np.full(30, h - .085), np.full(30, .125)], .03, .03, 'steel', STEEL, seg=18, mw=M)


def pencil(s, a, b, r=.045, mw=K.I4):
    """pen from its tip a to its end b"""
    a, b = np.array(a, float), np.array(b, float); L = np.linalg.norm(b - a); M = mw @ K.aim(a, b - a)
    s.lathe([(0, 0), (.012, .01), (r * .55, .12), (r * .9, .17)], 'gold', BRASS, M, 24); s.lathe([(r * .9, .17), (r, .19), (r, L * .72), (r * .98, L * .73)], 'gloss', H('#c8313f'), M, 24); s.lathe([(r * 1.1, L * .72), (r * 1.1, L * .76), (0, L * .76)], 'gold', BRASS, M, 24); s.lathe([(r * .95, L * .75), (r * .9, L * .98), (r * .6, L), (0, L)], 'gloss', H('#2a2f55'), M, 24)


def grip(s, M, side=-1, w=.56, ys=(.16, -.08, -.32), r=.088, arm=None, shell=WHITE, tip='rubber', palm=True, reach=.17):
    """hand behind a clipboard with its fingers curled round one edge. side -1 is the edge on the viewer's left"""
    x = side * w
    for i, y in enumerate(ys):
        finger(s, [(x + side * .02, y - .02, -.17), (x + side * .13, y, .0), (x + side * .03, y + .01, .15), (x - side * reach * (1 - .10 * abs(i - 1)), y + .03, .125)], r, M, tip, shell)
    if palm:
        g = K.Grid((-.42, -.52, -.24), (.42, .52, .24), s.h); d = slab(g, (.26, .36, .15), .12, (.03, .02, .02)); mid = (ys[0] + ys[-1]) / 2
        paint(s, groove(d, g.Y + .22), g, M @ K.at(x + side * .02, mid - .05, -.24), base=shell, seed=5)
    if arm:
        hose(s, arm, .15); s.lathe([(0, -.09), (.2, -.09), (.215, -.04), (.215, .06), (.18, .1), (0, .1)], 'steel', STEEL, K.aim(arm[0], np.array(arm[0]) - np.array(arm[1])), 48)


def label(s, kind, d, g, mw, p, n, w, spin=0, curl=None):
    """sticks a label w wide on a painted part, near point p on the side facing n"""
    im = sticker(kind); L = K.aim(p, n, math.radians(spin)); decal(s, im, mw @ L, w, w * im.height / im.width, 'paper', max(.0025, s.h * .24), onto(d, g, L), curl=curl, tone=.92)


# ------------------------------------------------------------------ sewing, chain and buttons
def stitches(s, P, col, mw=K.I4, long=.040, gap=.022, r=.0085, m='satin'):
    """row of real stitches along the points P"""
    P = np.asarray(P, float); L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]; at = lambda q: np.stack([np.interp(q, L, P[:, i]) for i in range(3)], -1)
    th = np.linspace(0, 2 * np.pi, 8, endpoint=False); V, Q = [], []
    for i, a in enumerate(np.arange(gap, L[-1] - long, long + gap)):
        p, q = at(a), at(a + long); M = np.array(K.aim(p, q - p)); t = np.array([0, .12, .5, .88, 1]); w = np.array([.25, .85, 1.1, .85, .25]) * r
        c = np.stack([np.outer(w, np.cos(th)), np.outer(w, np.sin(th)), np.outer(t * np.linalg.norm(q - p), np.ones(8))], -1).reshape(-1, 3); V.append(c @ M[:3, :3].T + M[:3, 3]); Q.append(K.gridq(5, 8, True) + i * 40)
    if V:
        s.obj(np.concatenate(V), np.concatenate(Q), col, m, mw)


def cord(s, P, r, m, col, mw=K.I4):
    """thin round edging along the points P"""
    w = np.full(len(P), r); w[[0, -1]] = r * .3; s.sweep(np.asarray(P, float), w, w, m, col, seg=14, mw=mw)


def chain(s, P, mw=K.I4, r=.036):
    """watch chain: links along P, each turned a quarter from the last"""
    P = np.asarray(P, float); L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]; n = max(2, int(L[-1] / (r * 1.45))); q = np.linspace(0, L[-1], n); C = np.stack([np.interp(q, L, P[:, i]) for i in range(3)], -1); T = K.nrm(np.gradient(C, axis=0))
    t = np.linspace(0, 2 * np.pi, 25); link = np.c_[np.cos(t) * r * .62, np.zeros(25), np.sin(t) * r]
    for i in range(n):
        ring(s, link, r * .27, 'gold', BRASS, mw @ K.aim(C[i], T[i], math.radians(25 if i % 2 else 100)), seg=10)


def button(s, p, n, r, mw=K.I4):
    """gold button with a rim and a star, like the captain's"""
    M = mw @ K.aim(p, n); s.lathe([(0, -.02), (r, -.02), (r * 1.04, .0), (r, .022), (r * .86, .030), (r * .76, .018), (0, .022)], 'gold', BRASS, M, 40); s.poly(K.star(r * .62), .015, .034, 'gold', BRASS * 1.1, M, bev=.005)


# ------------------------------------------------------------------ arms and hands
def sleeve(s, P, r, mw=K.I4, seed=0, band=.52):
    """shirt sleeve along P: creases, a purple arm band and a rolled, stitched cuff at the end"""
    n, seg = 260, 120; P = K.spline(P, n); t = np.linspace(0, 1, n)[:, None]; th = np.linspace(0, 2 * np.pi, seg, endpoint=False)[None]; T = K.nrm(np.gradient(P, axis=0)); S = K.nrm(np.cross(T, np.broadcast_to([0, -1., 0], P.shape))); N = K.nrm(np.cross(S, T))
    ruck = .35 + np.exp(-((t - band) / .10) ** 2) + .8 * np.exp(-((t - .96) / .14) ** 2) + .5 * np.exp(-(t / .12) ** 2)      # more creases at the shoulder, band and cuff
    fold = lambda a: 1.6 * np.abs(np.sin(a / 2)) - 1; w = fold(t * 40 + 1.6 * np.sin(th + seed) + 1.1 * np.sin(th * 2 + t * 9)) * .55 + fold(t * 25 - 1.3 * np.sin(th * 1 + 2) + seed) * .55; R = r * (1 - .10 * t) * (1 + .115 * w * ruck - .10 * np.exp(-((t - band) / .035) ** 2))
    V = P[:, None] + S[:, None] * (R * np.cos(th))[..., None] + N[:, None] * (R * np.sin(th))[..., None]; c = K.mix(H('#6a639a'), H('#dcd6e4'), np.clip(.74 + .60 * w * np.minimum(ruck, 1), 0, 1))
    s.obj(V.reshape(-1, 3), K.gridq(n, seg, True)[:, ::-1], c.reshape(-1, 3), 'shirt', mw); s.ball(P[0], (r * 1.02,) * 3, 'shirt', H('#d3cddd'), mw)
    i = int(band * n); w = r * (1 - .10 * band) * np.array([.86, .94, .97, .97, .94, .86]); s.sweep(P[np.linspace(i - 9, i + 9, 6).astype(int)], w, w, 'satin', H('#6a2fd6'), seg=48, mw=mw)
    M = mw @ K.aim(P[-1], T[-1]); q = r * .9; s.lathe([(q * .7, .0), (q * .98, .02), (q * 1.12, .0), (q * 1.17, -.05), (q * 1.17, -.15), (q * 1.12, -.20), (q * .98, -.215)], 'shirt', H('#e2dce8'), M, 64)
    a = np.linspace(0, 2 * np.pi, 120); stitches(s, np.c_[np.cos(a) * q * 1.18, np.sin(a) * q * 1.18, np.full(120, -.045)], H('#8c7fb8'), M, r=.007)


def forearm(s, a, b, mw=K.I4, r=.15):
    """steel and enamel forearm from the cuff at a to the wrist at b"""
    a, b = Vector(a), Vector(b); L = (b - a).length; M = mw @ K.aim(a, b - a); k = L * .50
    s.lathe([(0, -.12), (r * .8, -.12), (r * .8, .02), (r * 1.02, .05), (r * 1.06, k - .05), (r * .98, k), (0, k)], 'enamel', WHITE, M, 48)
    for z in (.07, k - .06):
        s.lathe([(r * 1.0, z - .03), (r * 1.13, z - .022), (r * 1.13, z + .022), (r * 1.0, z + .03)], 'steel', STEEL, M, 48)
    hose(s, [M @ Vector((0, 0, k - .05)), M @ Vector((0, 0, (k + L) / 2)), M @ Vector((0, 0, L))], r * .78, .13, .072); s.lathe([(0, L - .09), (r * 1.15, L - .09), (r * 1.25, L - .04), (r * 1.18, L + .05), (0, L + .05)], 'steel', STEEL, M, 48)


def palm(s, G, seed=9, bolt=True):
    """the body of a hand, with its fingers pointing along +Z of G and its back away from the camera"""
    g = K.Grid((-.38, -.32, -.40), (.38, .32, .40), min(s.h, .012)); d = slab(g, (.24, .15, .27), .11, (.03, .03, .02), taper=-.10); w = d; d = groove(d, g.Z + .15)
    paint(s, d, g, G, seed=seed, whole=w, wear=.7)
    if bolt:
        p, n = g.front(d, .10, -.02); screw(s, p[0], n[0], .038, G)


def beside(a, b, t, way, off):
    """a place next to the stick from a to b, t of the way along, off from its middle on the side facing way"""
    a, b, way = Vector(a), Vector(b), Vector(way); d = (b - a).normalized()
    return a.lerp(b, t) + (way - d * way.dot(d)).normalized() * off


def pen_hand(s, G):
    """pen pinched ready to write, with its tip to the viewer's left"""
    a, b = (-.80, -.50, -.12), (.20, -.22, .86); palm(s, G, bolt=False); pencil(s, a, b, .050, G)
    finger(s, [(-.17, -.05, .25), (-.22, -.20, .50), (-.40, -.42, .48), beside(a, b, .31, (-.62, -.70, .62), .112)], .080, G)      # first finger presses from above
    finger(s, [(-.24, -.08, -.12), (-.33, -.36, -.12), beside(a, b, .36, (.62, -.72, -.62), .116)], .086, G)                        # thumb from below
    finger(s, [(.01, -.05, .28), (.00, -.28, .40), (-.19, -.35, .28), (-.35, -.34, .13)], .080, G)                                  # the next one behind
    finger(s, [(.18, -.05, .24), (.19, -.30, .30), (.11, -.42, .12), (.03, -.35, -.03)], .074, G)


TAP = (-.56, -.30, .62)     # the pen's blunt end in point_hand


def point_hand(s, G):
    """pen held up between thumb and first finger, to tap a chin with its blunt end"""
    a, b = (-.10, -.50, -.36), TAP; palm(s, G, bolt=False); pencil(s, a, b, .050, G)
    finger(s, [(-.17, -.05, .25), (-.10, -.30, .43), (-.09, -.50, .35), beside(a, b, .52, (.30, -.95, .1), .118)], .080, G)
    finger(s, [(-.24, -.08, -.14), (-.50, -.34, -.10), beside(a, b, .40, (-.20, -.95, 0), .122)], .086, G)
    for x, y, r in ((.02, .25, .080), (.18, .20, .074)):
        finger(s, [(x, -.05, .25), (x * 1.05, -.30, y + .08), (x * .95 + .01, -.43, y - .10), (x * .8, -.34, y - .25)], r, G)


def copy(i, shade=()):
    """one of three copies of a form, each a different colour. shade is where fingers darken it, from -1 to 1"""
    paper, bar, head, foot = (('#fbf6e8', '#6b36c9', 'FORM 27B', 'TOP COPY'), ('#ffd9e4', '#d8437a', 'FORM 27B', 'COPY'), ('#ffedae', '#d98a13', 'FORM 27B', 'COPY COPY'))[i]
    im = Image.new('RGBA', (560, 720), paper); p = ImageDraw.Draw(im); p.rectangle((0, 60, 560, 200), fill=bar); p.text((280, 132), head, font=font(112), fill='#fff8e4', anchor='mm'); p.text((280, 262) if i == 0 else (524, 262), foot, font=font(72), fill='#232a55', anchor='mm' if i == 0 else 'rm')
    for j in range(5):
        p.rounded_rectangle((50, 334 + j * 62, 510 - (j * 97) % 210, 354 + j * 62), 10, fill='#a5a4c4')
    p.line((320, 640, 350, 600, 372, 652, 410, 606, 430, 646, 500, 622), fill='#2b3fae', width=9, joint='curve')
    dark = Image.new('L', im.size); q = ImageDraw.Draw(dark)
    for u, v, z in shade:
        x, y = (u + 1) * 280, (1 - v) * 360; q.ellipse((x - z, y - z, x + z, y + z), fill=150)
    ink = Image.new('RGBA', im.size, '#3a2c5c'); ink.putalpha(dark.filter(ImageFilter.GaussianBlur(26))); im.alpha_composite(ink)
    return im


def fan_hand(s, G):
    """three copies of a form, fanned out like a winning hand of cards"""
    palm(s, G); thumb = [(-.24, -.10, -.16), (-.30, -.38, -.10), (-.17, -.47, .08), (-.05, -.43, .21)]
    tips = [[(.16, -.01, .25), (.43, .03, .33), (.55, -.17, .33), (.40, -.335, .31)], [(.21, .00, .12), (.45, .03, .16), (.52, -.18, .16), (.36, -.335, .15)], [(.21, .00, -.03), (.40, .02, -.01), (.46, -.18, -.01), (.31, -.335, -.01)]]
    for i, (a, x, y) in enumerate(((25, .03, -.215), (1, .0, -.255), (-23, -.03, -.295))):
        L = K.at(x, y, .10) @ K.turn(a, 'Y') @ K.at(0, 0, .50) @ K.turn(90, 'X'); bend = lambda u, v, i=i: .035 * np.sin(u * 1.6 + i) + .03 * v * v + .045 * np.clip((u * (i - 1) + v - 1.1) / .9, 0, 1) ** 2
        hit = [L.inverted() @ Vector(P[k]) for P in ([thumb] if i == 2 else tips if i == 0 else []) for k in (-1, -2)]
        decal(s, copy(2 - i, [(p.x / .32, p.y / .41 - .03, 62) for p in hit]), G @ L, .64, .82, step=max(.0045, s.h * .4), curl=bend, tone=.70)
    for P, r in zip(tips, (.080, .080, .074)):
        finger(s, P, r, G)                                                                                 # round the back and over the edge
    finger(s, thumb, .090, G)                                                                              # thumb in front


# ------------------------------------------------------------------ head and body
def head(s, M, look, seed=41):
    """old television of a head: front shell, back shell, a big screen with a face on it, dials and an aerial"""
    g = K.Grid((-1.32, -1.12, -1.16), (1.32, 1.0, 1.16), s.h); hw, hh, up = .87, .655, .10
    fr = slab(g, (1.09, .36, .95), .24, (.045, .05, .045), (0, -.44, 0)); back = slab(g, (1.04, .66, .90), .30, (.05, .05, .05), (0, .14, 0)); d0 = np.minimum(fr, back)
    for x, z, r, k in ((.98, .93, .30, .045), (-1.05, -.72, .22, .035)):                                   # two old knocks
        d0 = d0 + k * np.exp(-((g.X - x) ** 2 + (g.Y + .72) ** 2 + (g.Z - z) ** 2) / r ** 2)
    w0 = d0; d = K.smax(d0, -hole(g, hw + .02, hh + .02, .26, up, -.54), .05); d = groove(d, g.Y + .115, .014, .05)
    for i in range(5):                      # speaker slots on the chin
        d = K.smax(d, -np.maximum(np.hypot(g.X + .66 - i * .075, np.maximum(np.abs(g.Z + .735) - .055, 0)) - .019, g.Y + .60), .010)
    for i in range(4):                      # air slots on both sides, behind the dials
        d = K.smax(d, -np.maximum(np.hypot(g.Y - .50 - i * .085, np.maximum(np.abs(g.Z) - .34, 0)) - .022, .92 - g.AX), .012)
    at4 = [(x * .945, z) for x in (-1, 1) for z in (.815, -.785)]; sp, sn = g.front(d, [a[0] for a in at4], [a[1] for a in at4])
    rust = [(p, .24 + .1 * i) for i, p in enumerate(sp)] + [(np.array([x, -.80, -.60]), L) for x, L in ((-.30, .20), (.70, .26))] + [(np.array([-.93, -.75, .30]), .5)]
    knock = [(-1.02, -.74, .62, .20), (.98, -.74, .90, .22), (.80, -.70, -.93, .17), (-1.08, -.55, -.72, .20), (-.45, -.72, .96, .16), (.62, -.76, -.90, .13), (1.10, -.60, -.10, .16)]
    def worn(P):                            # chips gather at the edges, the corners and a few old knocks
        q = np.sort(np.stack([np.abs(P[:, 0]) / 1.12, np.abs(P[:, 1]) / .82, np.abs(P[:, 2]) / .97], -1), 1)[:, 1]
        return -.095 + .150 * K.sst(.78, .98, q) + sum(.25 * np.exp(-((P - k[:3]) ** 2).sum(1) / k[3] ** 2) for k in knock)
    def dirt(P):                            # grime that no cloth reaches: round the screen, the screws and under the lip
        a = np.hypot(np.maximum(np.abs(P[:, 0]) - .66, 0), np.maximum(np.abs(P[:, 2] - up) - .45, 0)) - .285; near = np.min([np.linalg.norm(P - q, axis=1) for q in sp], 0)
        return (.75 * np.exp(-np.maximum(a, 0) / .035) + .80 * K.sst(.15, .06, near)) * (P[:, 1] < -.66) + .40 * K.sst(-.80, -.98, P[:, 2]) + .55 * np.exp(-np.abs(P[:, 1] + .115) / .035)
    paint(s, d, g, M, seed=seed, wear=1.1, worn=worn, dirt=dirt, whole=w0, drips=rust, stripe=(-.36, .055, H('#6a45c8')))
    for k, y, r, m, c in ((.034, -.800, .056, 'steel', STEEL * .95), (-.018, -.785, .026, 'gold', BRASS), (-.030, -.735, .040, 'rubber', DARK)):
        ring(s, np.insert(roundrect(hw + k, hh + k, .27), 1, y, 1) + [0, 0, up], r, m, c, M)
    screen(s, M, hw, hh, -.62, look['face'], up, .12, 4, look.get('faint', ()))
    for i, (p, n) in enumerate(zip(sp, sn)):
        screw(s, p, n, .056, M, spin=.5 + i * 1.3)
    for x, c in ((-.215, '#38d07a'), (-.105, '#ff4a3a')):                                               # two little lamps
        p, n = g.front(w0, x, -.735); J = M @ K.aim(p[0], n[0]); s.lathe([(0, -.02), (.046, -.02), (.048, .010), (.036, .020), (0, .016)], 'steel', STEEL, J, 32); s.ball((0, 0, .012), (.031, .031, .026), 'amber', H(c) * (1 if (c == '#38d07a') == (look['lamp'] == 'green') else .12), J, seg=20)
    for x in (-1, 1):                       # dials, and rivets along the seam
        s.lathe([(0, -.05), (.37, -.05), (.41, -.02), (.42, .05), (.40, .11), (.33, .15), (0, .15)], 'rubber', H('#57468f'), M @ K.aim((x * 1.07, .16, .02), (x, 0, 0)), 64); s.lathe([(.385, .105), (.40, .12), (.385, .135), (.36, .13)], 'gold', BRASS, M @ K.aim((x * 1.07, .16, .02), (x, 0, 0)), 64); knob(s, (x * 1.21, .16, .02), (x, 0, 0), .25, M, spin=look['dial'] if x < 0 else -1.6)
        for z in np.linspace(-.72, .72, 9):
            p = np.array([x * (1.132 - .10 * (z / .95) ** 4), -.215, z]); s.lathe([(0, -.02), (.026, -.02), (.026, .004), (.018, .014), (0, .017)], 'steel', STEEL, M @ K.aim(p, (x, -.05, 0)), 16)
    label(s, 'fragile', w0, g, M, (.44, -.86, -.755), (.0, -1, -.20), .55, 2.5); label(s, 'asset', w0, g, M, (-1.10, -.52, -.55), (-1, -.55, -.1), .30, -4)
    aerial(s, look['aerial'], M, spring=True, bulb=.15, glow=look['bulb'])


def body(s, B):
    """shirt, waistcoat, collar and tie. It stops just below the picture"""
    b = K.Grid((-1.25, -.95, -2.62), (1.25, .75, -1.02), s.h); t = b.box((0, .05, -2.05), (.90, .52, .88), .34); t = K.smin(t, b.ell((0, -.02, -2.2), (1.02, .74, .85)), .2); shirt = t
    slope = 1.42; dip = -1.90; vee = (b.Z - dip) - np.abs(b.X) * slope; cut = np.where(b.Y < .1, vee, -1).astype(np.float32); full = t - .045
    pull = np.sin(b.Z * 9 + b.AX * 10 + 1.6 * np.sin(b.X * 4 + 1) + 1.1 * np.sin(b.Z * 7)); fold = .050 * (np.abs(pull) - .6) * (.45 + .55 * np.sin(b.Z * 5 + b.X * 3)) * K.sst(.34, .60, b.AX) * K.sst(1.02, .82, b.AX) + .008 * np.sin(b.X * 12 - b.Z * 6); full = full + fold.astype(np.float32)                                                    # soft pulls in the cloth
    band = np.abs(-cut / math.hypot(1, slope) - .055); wc = full - .018 * K.sst(.060, .045, band).astype(np.float32); px, pz, pw, ph = .56, -1.90, .24, .22       # shiny band round the neck
    box = np.hypot(np.maximum(np.abs(b.X - px) - pw + .05, 0), np.maximum(np.abs(b.Z - pz) - ph + .05, 0)) - .05; box = np.where(b.Y < 0, box, 1); wc = wc - .050 * K.sst(.014, -.014, box).astype(np.float32); lip = np.where((box < .02) & (b.Z > pz + ph - .085), 1, 0); wc = wc - .012 * ndi.gaussian_filter(lip.astype(np.float32), 1)
    arm = b.cap((.84, .05, -1.50), (1.32, -.02, -1.98), .27, sym=True); wc = wc - .022 * K.sst(.075, .060, arm).astype(np.float32)          # the same band round the arms
    plain = wc; wc = K.smax(wc, cut, .022); wc = groove(wc, np.where(b.Y < 0, b.X + .06, 1), .009, .035)
    V, Q = finer(*K.nets(shirt, b)); s.obj(V, Q, H('#ddd7e4') * (.84 + .16 * K.sst(-.15, .12, V[:, 2] - (dip + np.abs(V[:, 0]) * slope)))[:, None], 'shirt', B)
    V, Q = finer(*K.nets(wc, b)); rd = lambda f: g_at(b, f, V); front = V[:, 1] < .1; wob = V[:, 0] + .004 * np.sin(V[:, 2] * 9); pin = K.sst(.0095, .0045, np.abs((wob / .135 + .5) % 1 - .5) * .135) * (.75 + .25 * np.sin(V[:, 2] * 260)); thread = .90 + .12 * np.sin(V[:, 2] * 330 + V[:, 0] * 330)
    col = K.mix(H('#2f3f8c'), H('#a9b6f2'), pin) * thread[:, None]; near = np.maximum(K.sst(.064, .056, rd(band)) * front, K.sst(.074, .066, rd(arm))); col = K.mix(col, H('#1d2560'), near); edge = K.sst(.014, .004, np.abs(rd(box))) * front; col = K.mix(col, H('#18204f'), .8 * edge); top = (rd(box) < 0) * K.sst(.090, .080, pz + ph - V[:, 2]) * front; col = K.mix(col, H('#1d2560'), top)
    col = col * np.clip(1 + .5 * np.minimum(K.cavity(wc, b, V, .06), 0), .45, 1)[:, None]      # darker in the creases
    down = pz + ph - V[:, 2]; col = col * (1 - .62 * K.sst(-.10, .0, down) * (down < .004) * K.sst(.24, .17, np.abs(V[:, 0] - px + .02)) * front)[:, None]      # shadow behind the pens
    s.obj(V, Q, col, 'suit', B)
    on = lambda f, x, z, lift: b.front(f, np.broadcast_to(np.asarray(x, float), np.broadcast(np.asarray(x), np.asarray(z)).shape), np.broadcast_to(np.asarray(z, float), np.broadcast(np.asarray(x), np.asarray(z)).shape), lift)[0]
    thread, x = H('#aab6f5'), np.linspace(.02, .60, 120); k = math.hypot(1, slope)
    top = b.front(plain, x, dip + x * slope - .012 * k)[1]; x = x[:int(np.argmax(np.r_[top[:, 1] > -.12, True]))]           # as far as the shoulder, then over it
    for q in (-1, 1):
        cord(s, on(plain, q * x, dip + x * slope - .012 * k, .006), .0150, 'gold', BRASS, B); stitches(s, on(plain, q * (x + .0), dip + x * slope - .135 * k, .003), thread, B)
    stitches(s, on(wc, -.115, np.linspace(-1.98, -2.55, 60), .003), thread, B); a = np.linspace(0, 1, 60)
    P = np.concatenate([np.c_[np.full(60, px - pw + .035), np.linspace(pz + ph - .11, pz - ph + .035, 60)], np.c_[np.linspace(px - pw + .035, px + pw - .035, 60), np.full(60, pz - ph + .035)], np.c_[np.full(60, px + pw - .035), np.linspace(pz - ph + .035, pz + ph - .11, 60)]]); stitches(s, on(wc, P[:, 0], P[:, 1], .003), thread, B)
    for z in (-1.99, -2.20):
        p, n = b.front(wc, .02, z); button(s, p[0], n[0], .062, B)
    for i, (x, c, h) in enumerate(((-.135, '#d5323f', .17), (-.02, '#2f7fd8', .225), (.095, '#2fae6c', .14))):                    # pens deep in the pocket, held by their clips
        p = on(plain, px + x, pz + ph, 0)[0]; p[1] = on(wc, px + x, pz + ph - .05, 0)[0][1] + .058; J = B @ K.at(*p) @ K.turn((-5, 2, 7)[i], 'Y'); s.lathe([(0, -.2), (.037, -.2), (.037, h - .045), (.039, h - .04), (.039, h - .022), (.034, h - .018), (.031, h), (.016, h + .012), (0, h + .014)], 'gloss', H(c), J, 32); s.lathe([(.038, h - .062), (.0415, h - .058), (.0415, h - .042), (.038, h - .038)], 'gold', BRASS, J, 32)
        s.sweep(np.array([(0, -.030, h - .05), (0, -.058, h - .055), (0, -.070, h - .09), (0, -.071, .0), (0, -.066, -.052), (0, -.060, -.060)]), [.011, .013, .013, .011, .014, .008], .007, 'gold', BRASS, seg=12, mw=J)
    p, n = b.front(wc, px, pz - .02); N = K.aim(p[0] + n[0] * .004, n[0], math.radians(-3)); s.poly(roundrect(.195, .088, .03, 60)[:-1], 0, .024, 'gold', BRASS, B @ N, bev=.008)       # name badge
    im = Image.new('RGBA', (400, 170), '#fbf4e0'); q = ImageDraw.Draw(im); q.text((200, 62), 'CLAUSE', font=font(106), fill='#4a22a8', anchor='mm'); q.text((200, 136), 'CLAIMS (ALL)', font=font(44), fill='#c8303a', anchor='mm'); decal(s, im, B @ N @ K.at(0, 0, .026), .355, .152, step=max(.003, s.h * .3), lift=.004)
    label(s, 'pass', wc, b, B, on(wc, -.47, -1.89, 0)[0], (-.10, -1, .05), .35, 9)
    x = np.linspace(0, 1, 70); chain(s, on(wc, .02 + .74 * x, -2.05 - .115 * np.sin(np.pi * x) - .02 * x, .034), B)
    collar(s, (0, -.02, -1.24), .38, .20, .23, .26, gap=8, point=.22, spread=.5, mw=B); L = [-1.37, -1.55, -1.72, -1.84, -1.965]
    P = tie(s, shirt, b, [0, .0, .01, .015, .02], L, [.10, .15, .185, .20, .012], knot=(.18, .14, .13), lift=.045, thick=.055, mw=B, off=lambda z: -.055 * K.sst(-1.45, -1.7, z))
    i = int(np.argmin(np.abs(P[:, 2] + 1.60))); J = B @ K.at(*(P[i] + [0, -.066, 0])) @ K.turn(90, 'X') @ K.turn(-4, 'Z'); u = np.linspace(-1, 1, 40); w = .030 * np.sqrt(np.clip(1 - np.abs(u) ** 24, 0, 1)) + .001; s.sweep(np.c_[u * .135, 0 * u, 0 * u], w, w * .62, 'gold', BRASS, seg=20, face=(0, 0, 1), mw=J); s.ball((.095, 0, .018), (.022, .022, .014), 'amber', H('#b13cff') * .5, J, seg=16)


def g_at(g, f, V):
    return g.at(np.asarray(f, np.float32), V)


def arc(x, z, w, h, r=.052):
    """a happy closed eye"""
    return ('line', [(x - w, z - h * .5), (x - w * .75, z + h * .25), (x, z + h * .55), (x + w * .75, z + h * .25), (x + w, z - h * .5)], r)


def outline(x0, x1, z0, z1, r):
    return [('line', P, r) for P in ([(x0, z0), (x1, z0)], [(x0, z1), (x1, z1)], [(x0, z0), (x0, z1)], [(x1, z0), (x1, z1)])]


def battery(bars):
    """the little sign in the corner of the screen. Paperwork charges it up"""
    return outline(.50, .67, -.485, -.395, .010) + [('bar', .695, -.44, .010, .020, .004, 0)] + [('bar', .533 + .035 * i, -.44, .013, .028, .004, 0) for i in range(bars)]


BIG = Matrix.Scale(1.08, 4)
MOODS = {
    'blank': dict(      # head sunk a little, half shut: it has heard this before
        head=K.at(.0, -.10, .46) @ K.turn(-2, 'Y') @ K.turn(20, 'Z') @ K.turn(5, 'X') @ BIG, body=K.at(0, 0, .15) @ K.turn(2, 'Y'), lamp='green', dial=.2, bulb=.34,
        face=[('eye', -.40, -.01, .19, .21, .045, 0, .045, 0), ('eye', .38, -.01, .19, .21, .045, 0, .045, 0), ('bar', -.41, .255, .24, .032, .025, 2), ('bar', .39, .255, .24, .032, .025, -2), ('bar', -.01, -.375, .13, .032, .025, 0)],
        lids=[('eye', -.40, -.01, .19, .21, .045, 0, None, 0), ('eye', .38, -.01, .19, .21, .045, 0, None, 0)],
        aerial=[(.40, .05, .92), (.40, .05, 1.20), (.52, .05, 1.42), (.80, .05, 1.36)],
        board=K.at(-1.34, -1.05, -1.26) @ K.turn(-6, 'Y') @ K.turn(-10, 'Z') @ K.turn(80, 'X'), form=0,
        hand=(pen_hand, K.at(1.62, -.80, -1.50) @ K.turn(4, 'Y')), elbow=(1.60, -.05, -2.40)),
    'suspicious': dict(     # leans in and gives a sideways look, tapping its chin
        head=K.at(-.02, -.28, .32) @ K.turn(9, 'Y') @ K.turn(20, 'Z') @ K.turn(7, 'X') @ BIG, body=K.at(0, -.05, .06) @ K.turn(3, 'Y'), lamp='red', dial=1.1, bulb=.9,
        face=[('eye', -.48, -.02, .20, .20, .045, 0, -.01, -.22), ('eye', .21, .03, .18, .255, .05, 0, None, 0), ('bar', -.48, .105, .26, .050, .03, -12.4), ('bar', .24, .455, .225, .046, .03, 13), ('bar', -.12, -.385, .23, .034, .03, 12)],
        lids=[],
        aerial=[(.40, .05, .92), (.40, .05, 1.20), (.26, .05, 1.34), (.50, .05, 1.46), (.42, .05, 1.59)],
        board=K.at(-1.225, -1.12, -1.28) @ K.turn(5, 'Y') @ K.turn(14, 'Z') @ K.turn(82, 'X'), form=2,
        hand=(point_hand, None), elbow=(1.62, .05, -2.74)),
    'delighted': dict(      # head back, everything up, three copies of a form
        head=K.at(-.16, -.02, .38) @ K.turn(-10, 'Y') @ K.turn(17, 'Z') @ K.turn(-6, 'X') @ BIG, body=K.at(-.04, 0, .12) @ K.turn(-3, 'Y'), lamp='green', dial=1.3, bulb=1.15,
        face=[arc(-.41, .10, .180, .27, .056), arc(.41, .10, .180, .27, .056), ('bar', -.41, .46, .195, .045, .03, 12), ('bar', .41, .46, .195, .045, .03, -12), ('eye', 0, -.235, .25, .25, .245, 0, .0, 0)],
        lids=[],
        aerial=[(.40, .05, .92), (.41, .05, 1.20), (.33, .05, 1.36), (.44, .05, 1.57)],
        board=K.at(-1.38, -1.05, -1.18) @ K.turn(-13, 'Y') @ K.turn(-8, 'Z') @ K.turn(80, 'X'), form=1,
        hand=(fan_hand, K.at(1.26, -.95, -1.46) @ K.turn(4, 'Y')), elbow=(1.38, -.05, -2.40)),
}
q = MOODS['suspicious']; q['hand'] = (point_hand, K.at(*(q['head'] @ Vector((.80, -.88, -.86)))) @ K.turn(-8, 'Y') @ K.at(*[-v for v in TAP]))         # so the pen meets the chin
BLUSH = [('bar', x + i * .055, -.215, .013, .050, .01, -25) for x in (-.72, .61) for i in range(3)]
for name, extra in (('blank', []), ('suspicious', []), ('delighted', BLUSH)):
    MOODS[name]['faint'] = [(.46, battery(dict(blank=1, suspicious=2, delighted=4)[name]))] + [(k, q) for k, q in ((.13, MOODS[name]['lids']), (.26, extra)) if q]


def clause(s, mood):
    """the whole portrait in one mood"""
    q = MOODS[mood]; M, B, C = q['head'], q['body'], q['board']; head(s, M, q); body(s, B); gc.collect()
    n = M @ Vector((0, .10, -.93)); p = B @ Vector((0, .0, -1.32)); hose(s, [p, p.lerp(n, .5) + Vector((0, .02, 0)), n], .25, .10, .105); s.lathe([(0, -.05), (.34, -.05), (.37, .0), (.35, .06), (.27, .09), (0, .09)], 'steel', STEEL * .92, M @ K.at(0, .10, -.985), 64)
    clipboard(s, C, kind=q['form']); grip(s, C, r=.092, ys=(.12, -.12, -.36), reach=.12); w = C @ Vector((-.60, -.42, -.28))
    sleeve(s, [B @ Vector((-.84, .05, -1.50)), B @ Vector((-1.10, .0, -1.75)), (-1.42, -.1, -2.35)], .27, seed=1); forearm(s, (-1.50, -.25, -2.45), w)
    hand, G = q['hand']; hand(s, G); e = Vector(q['elbow']); sh = B @ Vector((.84, .05, -1.50)); sleeve(s, [sh, sh.lerp(e, .5) + Vector((.10, .02, .10)), e], .27, seed=4); forearm(s, e, G @ Vector((0, .02, -.30)))


# ------------------------------------------------------------------ pictures
def sheet(folder, out):
    """contact sheet: captain and all three moods large, the faces at full size, and a row at phone size"""
    ims = [Image.open(p).convert('RGBA') for p in [FONTS + '../ui/captain/proud.png'] + [f'{folder}{m}.png' for m in MOODS]]; page = Image.new('RGBA', (2600, 1690), K.BACKDROP); x = 20
    for i, im in enumerate(ims):
        page.alpha_composite(im.resize((630, 630), Image.LANCZOS), (20 + i * 643, 20)); page.alpha_composite(im.crop((190, 190, 820, 720)), (20 + i * 643, 690))
        for size in (260, 150, 96):
            page.alpha_composite(im.resize((size, size), Image.LANCZOS), (20 + i * 643 + {260: 0, 150: 290, 96: 470}[size], 1260 + (260 - size)))
    for y in (670, 1240):
        ImageDraw.Draw(page).line((20, y, 2580, y), fill='#3a4270', width=2)
    page.crop((0, 0, 2600, 1550)).convert('RGB').save(out)


if __name__ == '__main__':
    which, out = sys.argv[1], sys.argv[2]; how = sys.argv[3] if len(sys.argv) > 3 else 'full'
    look = dict(draft=dict(size=640, samples=24, h=.022), good=dict(size=1024, samples=64, h=.014), full=dict(size=1024, samples=256, h=.0105))[how]
    for mood in MOODS if which == 'all' else which.split(','):
        s = K.Scene(**look); materials(s); clause(s, mood); s.render(f'{out}{mood}.png'); print('made', mood, len(s.objects), flush=True); del s; gc.collect()
    if all(os.path.exists(f'{out}{m}.png') for m in MOODS):
        sheet(out, out + 'sheet.png')
