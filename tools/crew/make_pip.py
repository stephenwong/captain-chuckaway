"""Sculpts Pip, the ship's engineer, and draws her portraits for game/ui/pip, framed like the captain's.

    uv run --no-project --python 3.11 --with bpy==5.0.1 --with numpy --with scipy --with pillow \
        python tools/crew/make_pip.py <folder> [moods, such as tired,amused] [size] [samples] [fineness] [face]

Fineness is the gap between sculpting points: .024 is a quick look, .0105 the finished picture.
Add the word face to leave out the body and mug. BASE is how she looks, and MOODS holds what each mood changes.
The game loads the .webp files that slim.py makes from these pictures, so run that afterwards.
Sizes follow crew_kit: her head is about 1 across from the middle, Z is up and she looks along -Y.
"""
import gc
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy  # mathutils only loads after bpy
import crew_kit as K
import numpy as np
from crew_kit import aim, at, hexc, mix, nrm, spline, sst, turn
from mathutils import Matrix, Vector
from PIL import Image
from scipy import ndimage as ndi
from scipy.spatial import cKDTree

BRASS, BRASSL, BRASSD = hexc('#f2a526'), hexc('#ffd672'), hexc('#8a4a0c')
STEEL, WHITE, INK, TEAL = hexc('#c9d3e2'), hexc('#fffaf0'), hexc('#120d14'), hexc('#12868a')
HC = np.array((0, .12, .42))        # middle of the hair, which is an egg round the skull
HR = np.array((.985, 1.03, 1.02))   # and its three radii
EYE = (.385, -.62, .13); ER = .325

BASE = dict(
    skin='#68381f', warm='#9c5a33', blush='#a8432c', deep='#36130d', lip='#8c3c38', lipl='#c8705f', lid='#5c2a1b', palm='#bd7f60',
    jaw=(.80, .74, .57), jawz=-.33, chin=(.27, .23, .18), chinz=-.77, cheek=(.48, -.57, -.09), cheekr=(.34, .31, .26), puff=(0, 0), neck=.34,
    nose=(.148, .132), nosez=-.09, bridge=.075, fold=.004, bag=.5, dimple=0, apple=(0, 0), press=None, line=0,
    mouth=dict(w=.31, z=-.475, c=.10, skew=.03, hu=.085, hl=.115, x=.02, ou=0, ol=0, teeth=0),
    up=(20, 22), lo=(-27, -27), slant=2, gaze=(-9, 1), iris=.62, brown=('#55260e', '#d98534', '#1a0806'), yaw=17, pitch=1, roll=-3, big=1.05,
    brow=((.64, .72, .60), (.66, .76, .63)), browr=.066,
    hair0='#100608', hair1='#47271f', bun=(0, .28, 1.55), bunr=.51, pencil=(-23, 9), fly=0,
    lens=('#0b2f8c', '#49b9ff'), strap='#4a2418', gog=(0, -7),
    wide=1.0, shirt='#e6d1ab', shirtd='#8a6646', cloth='#ec5a02', clothd='#7e2604', stitch='#ffd58a', shrug=0, lift=.15,
    mug='#ff5c93', mugd='#a81c55', mugat=(1.30, -1.04, -1.46), mugtip=(5, 13), elbow=(1.46, -.12, -2.72), splash=False, hand=None, grip=0,
    smear=((-.68, -.35, .27, .55, .080), (.31, -.70, .10, .5, .045)), seed=1)

MOODS = {
    'tired': dict(
        up=(10, 13), lo=(-15, -24), slant=-3, gaze=(-7, -5), brow=((.71, .69, .55), (.73, .72, .57)), bag=.85, fold=0, puff=(0, 0), press=(-.76, -.92, -.62),
        mouth=dict(w=.25, z=-.480, c=-.09, skew=-.05, hu=.080, hl=.110, x=.03, ou=0, ol=0, teeth=0),
        yaw=14, pitch=6, roll=-9, shrug=-.07, lift=.10, gog=(3, -5), mugat=(1.22, -1.10, -1.56), mugtip=(3, 13), hand='fist', pencil=(-15, 9)),
    'amused': dict(
        up=(27, 17), lo=(-12, -9), slant=5, gaze=(-15, 1), brow=((.71, .82, .61), (.60, .65, .58)), bag=.12, fold=.012, puff=(.05, .08), apple=(.7, 1), dimple=.016,
        mouth=dict(w=.36, z=-.475, c=.24, skew=.075, hu=.075, hl=.105, x=.03, ou=.028, ol=.085, teeth=1),
        yaw=19, pitch=-3, roll=5, gog=(-3, -9), mugat=(1.34, -1.06, -1.32), mugtip=(9, 13)),
    'alarmed': dict(
        up=(41, 43), lo=(-38, -38), slant=0, gaze=(2, 1), iris=.46, brow=((.98, .91, .66), (.99, .92, .68)), line=.15, bag=.1, fold=.003,
        jawz=-.38, chinz=-.90, mouth=dict(w=.235, z=-.56, c=-.10, skew=0, hu=.075, hl=.095, x=.01, ou=.135, ol=.185, teeth=1, gaps=.006),
        yaw=13, pitch=-5, roll=-2, shrug=.10, lift=.17, gog=(8, -24), fly=1, pencil=(-14, 9), mugat=(1.16, -1.06, -1.44), mugtip=(20, 14), splash=True, hand='open', grip=-.012),
}


# ------------------------------------------------------------------ small helpers
def many(s, V, Q, places, col, m, mw):
    """one object from the same shape put in many places"""
    n = len(V); W = np.concatenate([(np.array(p)[:3, :3] @ V.T).T + np.array(p)[:3, 3] for p in places])
    return s.obj(W, np.concatenate([Q + i * n for i in range(len(places))]), col, m, mw)


def shine(ob, wet):
    """makes points of a skin object wet (up to 1) or dull (down to -1)"""
    ob.data.attributes.new('Wet', 'FLOAT', 'POINT').data.foreach_set('value', np.clip(wet, -1, 1).astype(K.F)); return ob


def thin(s, ob):
    """asks for a thin outline instead of the thick one, if the scene can do that"""
    if hasattr(s, 'fine'):
        s.fine.append(ob)


def egg(seg=10):
    """points and faces of a plain ball"""
    a = np.linspace(0, np.pi, seg // 2 + 2); t = np.linspace(0, 2 * np.pi, seg, endpoint=False); r = np.sin(a)[:, None]
    return np.stack([r * np.cos(t), r * np.sin(t), -np.cos(a)[:, None] * np.ones(seg)], -1).reshape(-1, 3), K.gridq(len(a), seg, True)


def frame(p, t, n):
    """matrix at p with X along t and Z close to n"""
    x = nrm(np.asarray(t, float)); y = nrm(np.cross(n, x)); z = np.cross(x, y); M = np.eye(4); M[:3, :3] = np.stack([x, y, z], 1); M[:3, 3] = p
    return M


def stitches(s, P, N, col, mw, gap=.062, size=(.021, .0085, .008)):
    """a row of raised dashes along points P that lie on a surface facing N"""
    d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]; u = np.arange(gap / 2, d[-1], gap); f = lambda A: np.stack([np.interp(u, d, A[:, k]) for k in range(3)], -1)
    p, n, t = f(P), nrm(f(N)), nrm(f(np.gradient(P, axis=0))); V, Q = egg()
    if len(p):
        many(s, V * size, Q, [frame(*q) for q in zip(p, t, n)], col, 'cloth', mw)


def on_hair(d, lift=0):
    """the point on the hair's surface in direction d from its middle, and the way it faces"""
    d = nrm(np.asarray(d, float)); r = 1 / np.linalg.norm(d / HR, axis=-1, keepdims=True)
    return HC + d * (r + lift), nrm(d / HR ** 2)


def dent(g, P, depth, wide):
    """a groove along the points P, given as (x, z) and seen from the front. It fades at both ends. Below 0 makes a ridge"""
    P = spline(P, 40, 2); x, z = g.X[:, 0, :], g.Z[:, 0, :]; D = (x[..., None] - P[:, 0]) ** 2 + (z[..., None] - P[:, 1]) ** 2; i = D.argmin(-1)
    return (depth * np.sin(np.pi * (.06 + .88 * i / 39)) * np.exp(-D.min(-1) / wide ** 2))[:, None, :].astype(K.F) * sst(-.30, -.50, g.Y)


def oil(x, z, spots, soft=.45):
    """how oily each point is, from 0 to 1. Each spot is one wipe of a finger, (x, z, length, tilt, width): thick where it starts, fading to nothing"""
    on = np.zeros(len(x))
    for sx, sz, long, tilt, wide in spots:
        a, b = (x - sx) * math.cos(tilt) + (z - sz) * math.sin(tilt), -(x - sx) * math.sin(tilt) + (z - sz) * math.cos(tilt); u = np.clip(a / long, 0, 1); b = b - .16 * long * np.sin(u * 2.6)
        w = wide * (1 - .35 * u) * (1 + .06 * np.sin(a / wide * 3 + sx * 9)); q = np.hypot(a - u * long, b) / w; split = 1 - .45 * sst(.35, .8, u) * np.exp(-((b / w - .15) / .22) ** 2)      # the tail thins into two
        on = np.maximum(on, sst(1.0, 1 - soft, q) * (1 - .80 * u ** 1.6) * split)
    return on


# ------------------------------------------------------------------ head
def head(s, o, HM):
    g = K.Grid((-1.25, -1.45, -1.75), (1.25, 1.2, 1.45), s.h); m = o['mouth']
    d = g.ell((0, .1, .36), (.92, .97, 1.0)); d = K.smin(d, g.ell((0, -.13, o['jawz']), o['jaw']), .40)
    d = K.smin(d, g.ell((0, -.60, o['chinz']), o['chin']), .30)
    for i, sx in enumerate((-1, 1)):
        cx, cy, cz = o['cheek']; p = o['puff'][i]; d = K.smin(d, g.ell((sx * (cx + p * .1), cy - p * .5, cz + p * .5), np.array(o['cheekr']) * (1 + p * .4)), .42)
    d = K.smin(d, g.ell((0, -.69, m['z']), (.35, .22, .24)), .30)                                    # round the mouth
    d = K.smin(d, g.ell((.27, -.73, -.27), (.17, .165, .15), True), .28)                              # fills the hollow beside her nose
    d = K.smin(d, g.cap((0, -.765, .50), (.50, -.63, .50), .08, .05, True), .25)                    # brow
    d = K.smax(d, -g.ell((.38, -1.00, .14), (.24, .22, .20), True), .20)
    for i, sx in enumerate((-1, 1)):                                                                  # cheeks lifted by a smile
        d = d - .11 * o['apple'][i] * np.exp(-(((g.X - sx * .53) / .24) ** 2 + ((g.Y + .82) / .30) ** 2 + ((g.Z + .235) / .15) ** 2))
    if o['press']:                                                                                    # a fist pushed into her cheek: the flesh rolls up round it
        c = np.array((HM.inverted() @ Vector(o['press']))[:]); away = np.sqrt((g.X - c[0]) ** 2 + (g.Y - c[1]) ** 2 + (g.Z - c[2]) ** 2)
        d = d - .13 * np.exp(-((away - .36) / .15) ** 2) * sst(-.05, .25, g.Z - c[2]) * (g.X < 0)
    d = ndi.gaussian_filter(d, .026 / s.h)                                                            # melts the ridges where the parts join
    nw, nh = o['nose']; nz = o['nosez']; d = K.smin(d, g.cap((0, -.78, .26), (0, -.97, nz + .05), o['bridge'], .092), .15)
    nose = K.smin(g.ell((0, -1.04, nz), (nw * .95, .165, nh)), g.ell((nw * .90, -.945, nz - .035), (.080, .110, .080), True), .055); d = K.smin(d, nose, .085)
    d = K.smax(d, -g.ell((nw * .58, -1.03, nz - .150), (.050, .064, .038), True), .035)
    beside = np.exp(-((g.AX - .27) / .10) ** 2 - ((g.Z + .23) / .11) ** 2) * (g.Y < -.55); d = d + beside * (ndi.gaussian_filter(d, .045 / s.h) - d)                 # smooths the skin beside her nose
    ear = g.ell((.94, .10, .06), (.12, .20, .26), True); ear = K.smax(ear, -g.ell((1.02, .0, .08), (.07, .12, .17), True), .06); ear = K.smin(ear, g.cap((.97, -.02, .12), (.97, .10, -.05), .035, None, True), .04)
    d = K.smin(d, ear, .06); d = K.smin(d, g.cap((0, .10, -.6), (0, .15, -1.75), o['neck'], o['neck'] * 1.04), .16)
    lids = np.full(d.shape, 9, K.F); ex, ey, ez = EYE
    for i, sx in enumerate((-1, 1)):                                                                  # eye bags, lids, and the crease from nose to mouth
        bag = np.sqrt((g.X - sx * ex) ** 2 + (g.Y - ey + .20) ** 2 + ((g.Z - ez + .31) / .6) ** 2) - (.122 + .012 * o['bag']); d = K.smin(d, bag * .7, .15)
        arc = [(sx * (ex + .25 * math.cos(a)), ez - .25 - .155 * math.sin(a)) for a in np.linspace(2.30, .75, 7)]; d = d + dent(g, arc, (.012, .006)[i] * o['bag'], .050)
        d, lid = K.eyelids(g, d, (sx * ex, ey, ez), ER, o['up'][i], o['lo'][i], sx * o['slant'], bag=False); lids = np.minimum(lids, lid)
        mx, mz = m['x'] + sx * m['w'], m['z'] + m['c'] * .55 + sx * m['skew']; d = d + dent(g, [(sx * (nw + .13), nz - .05), (sx * (nw + .20) + .3 * (mx - sx * .31), nz - .17), (mx + sx * .085, mz + .02), (mx + sx * .085, mz - .08)], o['fold'], .042)
        if o['dimple']:
            d = d + dent(g, [(mx + sx * .035, mz + .055), (mx + sx * .060, mz), (mx + sx * .040, mz - .055)], o['dimple'], .045)
    beside = np.exp(-((g.AX - .26) / .075) ** 2 - ((g.Z + .19) / .075) ** 2) * (g.Y < -.55); d = d + beside * (ndi.gaussian_filter(d, .05 / s.h) - d)
    # lips: raised cushions above and below a line, which can part to show the teeth
    X = (g.X - m['x']) / m['w']; q = np.sqrt(np.clip(1 - X * X, 0, 1)); c = m['z'] + m['c'] * X * X * .55 + m['skew'] * X; zu, zl = c + m['ou'] * q, c - m['ol'] * q; part = m['ou'] + m['ol'] > 0
    hu = m['hu'] * q * (1 - .24 * np.exp(-(X / .15) ** 2) + .10 * np.exp(-((np.abs(X) - .30) / .18) ** 2)) + 1e-3; hl = m['hl'] * q ** (.8 if part else 1.3) + 1e-3; tu, tl = np.clip((g.Z - zu) / hu, 0, 1), np.clip((zl - g.Z) / hl, 0, 1)
    front = sst(-.45, -.62, g.Y); bump = (lambda t: np.clip(1.9 * (t + .10) ** .45 * (1 - t) ** .8, 0, 1) * (t < 1)) if part else (lambda t: np.clip(4 * t * (1 - t), 0, 1) ** .75)
    lips = np.maximum(bump(tu) * .8 * (g.Z >= zu), bump(tl) * (g.Z <= zl)) * q ** .7 * front; lips = ndi.gaussian_filter(lips.astype(K.F), .014 / s.h * 1.1); d = (d - .070 * lips).astype(K.F)
    d = K.smax(d, -g.cap((0, -1.10, m['z'] - m['ol'] - m['hl'] - .075), (.001, -1.12, m['z'] - m['ol'] - m['hl'] - .075), .035), .11); skin0 = d
    seam = lambda w: np.exp(-((g.Z - c) / w) ** 2) * sst(1.10, .90, np.abs(X)) * front
    if part:
        hole = np.maximum(np.maximum(g.Z - zu, zl - g.Z) * .92, (np.abs(X) - 1) * m['w']) + np.maximum(0, g.Y + .5); d = K.smax(d, -np.maximum(hole, -(skin0 + .26)), .022); d = d + .012 * seam(.03) * sst(.86, 1.0, np.abs(X))
    else:
        d = d + .020 * seam(.026)
    V, Q = K.nets(d.astype(K.F), g); f = lambda v: g.at(v, V); cv = K.cavity(d, g, V); x, y, z = V.T; ax = np.abs(x); rng = np.random.default_rng(o['seed'])
    near = lambda c, r: np.exp(-((ax - c[0]) ** 2 + (y - c[1]) ** 2 + (z - c[2]) ** 2) / r ** 2)
    C = np.broadcast_to(hexc(o['skin']), V.shape).copy(); warm, blush, deep = [hexc(o[k]) for k in ('warm', 'blush', 'deep')]
    C = mix(C, warm, .60 * sst(.1, .9, z) * (y < 0)); C = mix(C, warm, .80 * near((.50, -.92, -.02), .25)); C = mix(C, blush, .42 * near((.56, -.85, -.12), .24)); C = mix(C, warm, .75 * near((0, -1.17, nz + .02), .14)); C = mix(C, warm, .5 * near((0, -.84, o['chinz']), .2))
    C = mix(C, blush, .34 * near((0, -1.18, nz - .02), .17)); C = mix(C, blush, .35 * near((1.0, .05, .06), .25)); C = mix(C, hexc(o['lid']), .65 * sst(.02, -.004, f(lids)))
    C = mix(C, deep, min(.50, .22 + .28 * o['bag']) * np.exp(-((ax - ex) / .27) ** 2 - ((z - ez + .345) / .075) ** 2) * (y < -.4) * (f(lids) > .01))                                   # shadows under the eyes
    C = mix(C, deep, np.clip(-cv * 1.0, 0, .60) * (1 - .80 * near((0, -1.0, (nz + m['z']) / 2), .24))); C = mix(C, hexc('#c87b4c'), np.clip(cv * .30 - .10, 0, .22)); C = mix(C, warm, .40 * near((0, -1.0, (nz + m['z']) / 2 - .02), .20))
    C = mix(C, mix(blush, warm, .80), .42 * np.exp(-(x / .42) ** 2 - ((z + .33) / .16) ** 2) * (y < -.5)); C = mix(C, warm, .22 * sst(-.30, -.55, z) * (y < 0))              # warmth round her mouth and chin
    lm = sst(.05, .32, f(lips)); low = sst(.01, -.05, z - f(c)); C = mix(C, mix(hexc(o['lip']) * .82, hexc(o['lip']), low), .88 * lm); C = mix(C, hexc(o['lipl']), .50 * lm * low * np.exp(-((x - m['x']) / m['w'] / .6) ** 2))
    if part:
        C = mix(C, mix(hexc('#a83034'), hexc('#4a0c12'), sst(-.95, -.60, y)), sst(-.020, -.05, f(skin0)) * sst(.03, -.002, f(hole)) * (y < -.4))
    else:
        C = mix(C, hexc('#22080a'), .85 * np.exp(-((z - f(c)) / .015) ** 2) * sst(1.10, .92, np.abs(x - m['x']) / m['w']) * (y < -.5))
    C = mix(C, deep * .5, .85 * np.exp(-((ax - nw * .58) ** 2 + (y + 1.0) ** 2 + (z - nz + .14) ** 2) / .047 ** 2))
    on = oil(x, z, o['smear']) * ((y < -.2) & (f(lids) > .02) & (lm < .1))
    for i in range(30):                                                                               # faint freckles on her cheeks, clear of the nose
        fx, fz = (-1, 1)[i % 2] * rng.uniform(.20, .60), rng.normal(-.185, .042); C = mix(C, deep, .30 * sst(1.3, .4, np.hypot(x - fx, z - fz) / rng.uniform(.012, .018)) * (y < -.5) * (1 - sst(0, .15, on)))
    C = mix(C, INK, .92 * on ** .7)
    shine(s.obj(V, Q, C, 'skin', HM), np.maximum.reduce([on * .30, .35 * lm * low, .35 * near((0, -1.18, nz + .03), .10)]) - 1.0 * near((nw * .58, -1.02, nz - .13), .085) - .8 * np.exp(-(x / .42) ** 2 - ((z - (nz + m['z']) / 2 - .02) / .09) ** 2) * (y < -.6) * (1 - lm))
    if m['teeth']:
        gap = .125; tx = np.abs(((g.X - m['x']) / gap + .5) % 1 - .5) * gap; t = np.maximum(skin0 + .066, hole - .03); t = K.smax(t, -(skin0 + .15), .02); t = t + m.get('gaps', .011) * sst(.043, .0625, tx); bite = m['z'] + m['ou'] - .078 + .10 * X * X if m['ou'] > .1 else np.maximum(zu - .070, m['z'] + m['ou'] - .105); t = K.smax(t, bite - m.get('gaps', .011) * np.sqrt(np.clip(1 - (tx / .0625) ** 2, 0, 1)) - g.Z, .02)
        TV, TQ = K.nets(t.astype(K.F), g); s.obj(TV, TQ, mix(np.broadcast_to(WHITE, TV.shape), hexc('#b98f78'), np.clip(-K.cavity(t, g, TV) * .8 - .1, 0, .5)), 'tooth', HM)
        tw = m['w'] * .72; tz = m['z'] - m['ol'] + (.02 if m['ou'] > .1 else -.01); b = K.Grid((m['x'] - tw - .05, -1.0, tz - .14), (m['x'] + tw + .05, -.5, tz + .14), .012)               # her tongue, with a groove down the middle
        u = b.ell((m['x'], -.735, tz), (tw, .19, .085)) + .020 * np.exp(-((b.X - m['x']) / .022) ** 2) * (b.Z > tz); TV, TQ = K.nets(u.astype(K.F), b); shine(s.obj(TV, TQ, mix(hexc('#b8484c'), hexc('#70161f'), np.clip(-K.cavity(u, b, TV) * .6, 0, .7)), 'skin', HM), np.full(len(TV), .7))
    for i, sx in enumerate((-1, 1)):
        P = K.lash_line((sx * ex, ey, ez), ER, o['up'][i], sx * o['slant'])[::sx * -1]; out = P[-1]; way = nrm(P[-1] - P[-6]); P = np.r_[P, [out + way * .03 + (sx * .012, 0, .008), out + way * .05 + (sx * .030, 0, .026)]]; P = spline(P[::3], 90); t = np.linspace(0, 1, 90)
        w = .007 + .023 * t ** .8 * sst(1.0, .80, t); s.sweep(P, w, w * .85, 'hair', hexc('#0c0508'), seg=14, mw=HM)
        for u in (.72, .84):
            p = P[int(u * 89)]; L = .05 + .02 * u; q = spline([p, p + (sx * L * .55, -L * .55, L * .12), p + (sx * L * 1.10, -L * .65, L * .62)], 14); s.sweep(q, np.linspace(.013, .002, 14), np.linspace(.011, .002, 14), 'hair', hexc('#0c0508'), seg=8, mw=HM)
        dark, light, rim = o['brown']; s.eye((sx * ex, ey, ez), ER, (o['gaze'][0] - o['yaw'] * .35, o['gaze'][1]), o['iris'], HM, dark, light, rim)
        zi, zm, zo = o['brow'][i]; px = np.array([.105, .25, .44, .60, .71]); pz = np.array([zi, zi * .4 + zm * .6, zm, zo * .55 + zm * .45, zo - .06]) - .06
        p, _ = g.front(ndi.gaussian_filter(d, 2), sx * px, pz, .024); r = o['browr']; s.bundle(p, [r * .45, r * .98, r, r * .66, .012], n=6, nn=80, seg=22, lob=6, depth=.5, ragged=.4, seed=20 + sx, mw=HM, c0=hexc('#0d0506'), c1=hexc(o['hair1']) * .5)
        s.ball((sx * .985, .0, -.17), (.045, .045, .045), 'gold', BRASSL, HM, seg=20)


# ------------------------------------------------------------------ hair
def hair(s, o, HM):
    """hair swept up from her face into a big bun"""
    c0, c1 = hexc(o['hair0']), hexc(o['hair1']); B = np.array(o['bun'], float); R = o['bunr']; rng = np.random.default_rng(o['seed'] + 10)
    g = K.Grid((-1.25, -1.15, -.75), (1.25, 1.35, 1.65), s.h * .9); d = g.ell(HC, HR)
    ax = nrm(B - HC); e1 = nrm(np.cross(ax, (0, 1, 0))); e2 = np.cross(ax, e1); rel = [g.X - HC[0], g.Y - HC[1], g.Z - HC[2]]; dot = lambda e: sum(r * k for r, k in zip(rel, e))
    phi = np.arctan2(dot(e2), dot(e1)); away = np.arccos(np.clip(dot(ax) / np.sqrt(sum(r * r for r in rel) + 1e-6), -1, 1))       # round the bun, and down from it
    w = phi * 15 + .6 * np.sin(away * 4 + phi * 3); groove = np.abs(np.sin(w)) ** .6 * .66 + .34 * np.abs(np.sin(w * 4 + .5)); d = d + .020 - .066 * groove
    line = .60 * g.Y + .80 * g.Z - .350 - o['line'] + .17 * np.clip(g.AX / .92, 0, 1.2) ** 2 * (g.Y < .2)                      # where the hair starts
    d = d + .055 * np.exp(-np.maximum(line, 0) / .09); d = K.smax(d, -line, .03); d = K.smax(d, -g.ell((1.0, .05, .02), (.17, .20, .26), True), .05); d = K.smax(d, -(g.Z + .62 - .25 * g.Y), .10)
    V, Q = K.nets(d.astype(K.F), g); C = mix(c0 * .8, c1, np.clip(g.at(groove, V), 0, 1) ** 1.3); s.obj(V, Q, C, 'hair', HM)
    s.lathe([(R * .74, -.12), (R * .88, -.03), (R * .76, .06)], 'cloth', TEAL, HM @ aim(B - ax * R * .82, ax), 40, flute=(18, .03))      # hair tie
    BM = HM @ aim(B, ax) @ turn(14, 'X') @ turn(8, 'Y'); s.ball((0, 0, 0), (R * .84, R * .84, R * .76), 'hair', c0, BM)
    t = np.linspace(0, 1, 420); a = t * 2 * np.pi * 1.75 + .5; el = -.80 + t * 2.15 + .08 * np.sin(t * 15); q = np.stack([np.cos(a) * np.cos(el), np.sin(a) * np.cos(el), np.sin(el) * .94], -1) * R * .74; w = R * .54 * (1 - .40 * t) * np.clip((1 - t) / .06, .05, 1) ** .5
    s.sweep(q, w, w * .92, 'hair', c0, c1, seg=144, lobes=13, amp=.24, twist=7, mw=BM, face=nrm(q))
    for j, (a0, a1, e0, e1_, wd) in enumerate(((2.6, 5.4, -.45, .75, .20), (4.0, 6.7, .55, -.35, .17), (5.0, 7.4, -.55, .35, .15), (.6, 2.8, .1, .9, .18))):   # thick locks wrapped over it
        a = np.linspace(a0, a1, 9); el = np.linspace(e0, e1_, 9) + .15 * np.sin(np.linspace(0, 3, 9)); q = np.stack([np.cos(a) * np.cos(el), np.sin(a) * np.cos(el), np.sin(el) * .94], -1) * (R * (1.02 + .09 * np.sin(np.linspace(0, np.pi, 9))))[:, None]
        s.bundle(q, [.02, R * wd * .9, R * wd, R * wd * .85, .015], ragged=0, n=5, nn=130, seg=20, lob=6, depth=.55, seed=j, mw=BM, c0=c0, c1=c1 * 1.12, face=nrm(spline(q, 130)))
    for j, a in enumerate((1.3, 2.6, 5.7) if not o['fly'] else (.5, 1.25, 2.0, 2.75, 3.9, 5.6)):                                               # little tufts that work loose
        v = np.array([math.cos(a), math.sin(a) * .7, .45 + .4 * rng.random()]); v = v / np.linalg.norm(v); side = nrm(np.cross(v, (0, 1, 0))) * (1 if v[0] > 0 else -1); k = .75 + .55 * o['fly']
        for i in range(2 + (rng.random() > .4) + int(o['fly'])):
            L = R * rng.uniform(.30, .62) * k; c = side * rng.uniform(.05, .32) * L + np.array((0, 1, 0)) * rng.uniform(-.3, .3) * L; p = v * R * .90 + side * (i - 1) * .045; bend = rng.uniform(.5, 1.0)
            s.bundle([p - side * L * .35, p + v * L * .30, p + v * L * .72 + c * .6 * bend, p + v * L * (1.0 - .15 * bend) + c * 1.9 * bend], [.020, .026, .017, .002], n=3, nn=50, seg=12, lob=4, ragged=0, seed=j * 5 + i, mw=BM, c0=c0, c1=c1 * 1.1)


def strands(s, o, HM):
    """the hair that got away. It throws no shadow, which looked like a stain on her temple"""
    first = len(s.objects)
    c0, c1 = hexc(o['hair0']), hexc(o['hair1']); lock = lambda P, w, j, n=3: s.bundle(P, [w * .6, w, w * .8, .006], n=n, nn=90, seg=16, lob=6, depth=.6, ragged=.35, seed=j, mw=HM, c0=c0, c1=c1 * 1.1); env = np.sin(np.linspace(.25, np.pi - .02, 60)) ** .6
    wisp = lambda P, w=.013: s.sweep(spline(P, 60), w * env + .001, w * env + .001, 'hair', c0, c1, seg=10, lobes=2, amp=.1, twist=8, mw=HM); k = o['fly']
    lock([(-.82, -.50, .84), (-.985, -.52, .60), (-1.05 - .08 * k, -.50, .26), (-1.00 - .20 * k, -.54, -.04), (-1.08 - .32 * k, -.54, -.22 + .18 * k)], .048, 1); lock([(.76, -.60, .80), (.89, -.58, .50), (.91 + .10 * k, -.58, .16), (.97 + .26 * k, -.60, -.04 + .1 * k)], .038, 2)
    for P, w, j in (([(-.10, -.74, 1.10), (-.05, -.93, .96), (.05, -1.02, .82), (.04 + .06 * k, -1.04, .68), (-.03 + .16 * k, -1.03, .58 + .10 * k)], .019, 3), ([(-.05, -.74, 1.10), (.01, -.93, .95), (.10, -1.01, .84), (.13 + .05 * k, -1.02, .74), (.11 + .16 * k, -1.02, .66 + .12 * k)], .013, 4)):
        lock(P, w, j, 2)                                                                              # the curl on her forehead, in two strands
    out = [[(-.74, -.6, .78), (-1.00, -.66, .5), (-1.09, -.6, .16), (-1.04, -.6, -.06)], [(.5, .5, 1.3), (.74, .3, 1.46), (.90, .2, 1.40)], [(-.4, .4, 1.32), (-.66, .3, 1.46), (-.84, .2, 1.38)], [(.70, -.5, .86), (.98, -.55, .74), (1.10, -.55, .50), (1.07, -.55, .32)]]
    if k:
        out = [[(-.74, -.6, .78), (-1.04, -.66, .62), (-1.28, -.6, .66)], [(.5, .4, 1.3), (.80, .3, 1.52), (.98, .2, 1.80)], [(-.66, .1, 1.18), (-.96, .0, 1.30), (-1.18, -.1, 1.30)], [(.70, -.5, .86), (.98, -.55, .92), (1.17, -.55, 1.08)]]
    for P in out:
        thin(s, wisp(P, .012))
    for ob in s.objects[first:]:
        ob.visible_shadow = False


def pencil(s, o, HM):
    """a yellow pencil through the bun: sharp at one end, chewed at the other"""
    n, m = 300, 48; L = 1.86; t = np.linspace(0, L, n); th = np.linspace(0, 2 * np.pi, m, endpoint=False); k = (th + np.pi / 6) % (np.pi / 3) - np.pi / 6; hexa = .9 / np.cos(k); rng = np.random.default_rng(3); r0 = .068
    tip = np.clip(t / .27, 0, 1)[:, None]; r = r0 * np.where(tip < 1, tip * (1 + (hexa - 1) * sst(.7, 1, tip)), hexa); wood, yel, lead = hexc('#eec58b'), hexc('#ffc21a'), hexc('#2b2b38')
    C = mix(np.broadcast_to(yel, (n, m, 3)), hexc('#e08a00'), (.55 * (np.abs(k) > .42))[None] * np.ones((n, 1))); C = mix(C, wood, sst(1.02, .97, tip + .05 * np.cos(th * 6)[None]) * np.ones((1, m))); C = mix(C, lead, (tip < .33) * np.ones((1, m)))
    bite = np.zeros((n, m)); chew = sst(1.20, 1.32, t) * sst(1.70, 1.64, t)
    for _ in range(30):
        a, b = rng.uniform(1.28, 1.63), rng.uniform(0, 2 * np.pi); bite = np.maximum(bite, np.exp(-((t[:, None] - a) / .020) ** 2 - ((np.angle(np.exp(1j * (th - b)))[None]) / .42) ** 2))
    r = r * (1 - .34 * bite * chew[:, None]); C = mix(C, wood * .75, np.clip(bite * 1.7 - .25, 0, 1) * chew[:, None])
    fer = sst(1.655, 1.66, t); r = np.where(t[:, None] > 1.655, r0 * 1.03 * (1 + .05 * np.sin((t[:, None] - 1.655) * 150)), r); C = mix(C, STEEL, fer[:, None] * np.ones((1, m))); rub = t > 1.76; r = np.where(rub[:, None], r0 * .96 * np.sqrt(np.clip(1 - ((t[:, None] - 1.78) / .085).clip(0, 1) ** 2, 0, 1)), r); C[rub] = hexc('#f0647c')
    V = np.stack([r * np.cos(th), r * np.sin(th), t[:, None] - L * .50 + 0 * r], -1) * 1.17; b = o['bun']; roll, lean = o['pencil']
    s.obj(V.reshape(-1, 3), K.gridq(n, m, True), C.reshape(-1, 3), 'enamel', HM @ at(b[0], b[1] - .12, b[2] + .13) @ turn(lean, 'X') @ turn(90 + roll, 'Y'))


# ------------------------------------------------------------------ goggles
def lens(s, r, dome, M, dark, light, seed):
    """domed glass with a painted reflection and scratches"""
    n, m = 90, 220; q = np.linspace(1, 0, n)[:, None]; th = np.linspace(0, 2 * np.pi, m, endpoint=False)[None]; u, v = q * np.cos(th), q * np.sin(th); rng = np.random.default_rng(seed)
    C = mix(hexc(dark), hexc(light), sst(-1.0, .9, -v * .75 + u * .35 + .15)); C = mix(C, hexc('#9be6ff'), .55 * np.exp(-((u - .25) ** 2 + (v + .62) ** 2) / .16)); C = mix(C, hexc(dark) * .4, sst(.78, 1, q) * np.ones((1, m)) * .85); d = u * .80 + v * .60 + .10 * (u * .6 - v * .8) ** 2; edge = sst(.93, .80, q)
    C = mix(C, hexc('#f2fbff'), (.85 * sst(.17, .14, np.abs(d + .28)) + .65 * sst(.055, .03, np.abs(d + .56))) * edge * sst(-.95, .5, v - u * .3)); C = mix(C, hexc('#f2fbff'), .30 * sst(.14, .10, np.abs(d - .50)) * edge)
    for _ in range(12):
        a = rng.uniform(-.65, .65, 2); w = rng.normal(.5, .5); e = np.array([math.cos(w), math.sin(w)]); L = rng.uniform(.08, .32); k = np.clip((u - a[0]) * e[0] + (v - a[1]) * e[1], -L, L)
        C = mix(C, hexc('#eaf6ff'), .75 * sst(.015, .005, np.hypot(u - a[0] - e[0] * k, v - a[1] - e[1] * k)))
    s.obj(np.stack([u * r, v * r, dome * (1 - q * q) * np.ones((1, m))], -1).reshape(-1, 3), K.gridq(n, m, True), C.reshape(-1, 3), 'gloss', M)


def goggles(s, o, HM):
    askew, tip = o['gog']; HM = HM @ at(*HC) @ turn(askew, 'Y') @ turn(tip, 'X') @ at(*-HC)
    strap = hexc(o['strap']); dark, light = o['lens']; b = np.linspace(-np.pi, np.pi, 241); a = np.abs(b) / np.pi; r = .290
    d = np.stack([np.sin(b), -np.cos(b), .70 - .90 * sst(.12, .95, a)], -1); P, N = on_hair(d, .035)
    s.sweep(P, .105, .030, 'velvet', strap, seg=20, mw=HM, face=-N); T = np.gradient(P, axis=0); up = nrm(np.cross(N, T))
    for e in (-.078, .078):
        stitches(s, P + N * .028 + up * e, N, mix(strap, WHITE, .55), HM, gap=.07)
    for sx in (-1, 1):
        p, n = on_hair((sx * .385, -.86, .68), .05); n = nrm(n + (sx * -.10, -.15, -.14)); M = HM @ aim(p, n)
        s.lathe([(r * .90, -.24), (r * 1.10, -.19), (r * 1.06, -.05), (r * 1.10, .0)], 'cloth', hexc('#6b3318'), M, 64)
        s.lathe([(r * 1.10, -.075), (r * 1.235, -.065), (r * 1.265, -.03), (r * 1.265, .015), (r * 1.23, .035), (r * 1.10, .04)], 'enamel', hexc('#3b3a4c'), M, 168, flute=(28, .022))     # dark ridged grip
        s.lathe([(r * 1.10, -.05), (r * 1.17, .0), (r * 1.19, .045), (r * 1.15, .080), (r * 1.06, .088), (r * .97, .06), (r * .95, .02)], 'gold', BRASS, M, 96)
        s.lathe([(r * .99, .070), (r * .965, .074), (r * .94, .045), (r * .94, .02)], 'gold', BRASSD, M, 64); lens(s, r * .97, .055, M @ at(0, 0, .025), dark, light, 7 + sx + o['seed'])
        for j in range(4):                                                                             # little screws round the rim
            a = (j + .5) * math.pi / 2; W = M @ at(r * 1.10 * math.cos(a), r * 1.10 * math.sin(a), .082); s.lathe([(.032, 0), (.030, .012), (0, .016)], 'gold', BRASSL, W, 16); s.ball((0, 0, .015), (.024, .005, .004), 'gold', BRASSD * .5, W @ turn(40 * j, 'Z'), seg=8)
        q, nn = on_hair((sx * .76, -.66, .62), .05); s.poly([(-.06, -.12), (.06, -.12), (.06, .12), (-.06, .12)], -.03, .035, 'gold', BRASS, HM @ aim(q, nn), .015)
    p, _ = on_hair((0, -.86, .65), .075); q, _ = on_hair((.13, -.86, .65), .075); w = q[0]
    s.sweep(spline([p + (-w * .8, 0, 0), p + (0, -.045, .02), p + (w * .8, 0, 0)], 40), .040, .040, 'gold', BRASS, seg=16, mw=HM)


# ------------------------------------------------------------------ body
def cuff(s, o, p, way, r):
    """a sleeve rolled up twice, at p, with the arm coming out along way"""
    M = aim(p, way); col, dark = hexc(o['shirt']), hexc(o['shirtd'])
    prof = np.array([(r * .80, .015), (r * .93, .055), (r * 1.06, .040), (r * 1.13, -.02), (r * 1.10, -.11), (r * 1.04, -.135), (r * 1.13, -.150), (r * 1.19, -.20), (r * 1.15, -.29), (r * 1.02, -.32)]); q = spline(prof, 60, 2)
    th = np.linspace(0, 2 * np.pi, 96, endpoint=False); wob = 1 + .018 * np.sin(th * 5 + 1)[None] + .012 * np.sin(th * 11 + q[:, 1:] * 14); V = np.stack([q[:, :1] * wob * np.cos(th), q[:, :1] * wob * np.sin(th), q[:, 1:] + .012 * np.sin(th * 3)], -1)
    C = mix(np.broadcast_to(col, V.shape), dark, (.75 * np.exp(-((q[:, 1:] + .135) / .014) ** 2) + .6 * sst(.02, .06, q[:, 1:]) * (q[:, :1] < r * .95)) * np.ones((1, 96)))
    s.obj(V.reshape(-1, 3), K.gridq(60, 96, True)[:, ::-1], C.reshape(-1, 3), 'cloth', M)
    a = np.r_[th, th[:3]]; ring = np.stack([r * 1.145 * np.cos(a), r * 1.145 * np.sin(a), -.065 + 0 * a], -1); stitches(s, ring, ring * (1, 1, 0), dark, M, gap=.05)


def body(s, o, arms):
    """shirt, dungarees and tools. arms holds the elbow and wrist of each arm (her right, her left), or None for one that hangs down"""
    lift = o['lift']; BO = at(0, 0, lift); w = o['wide']; b = K.Grid((-1.95, -1.25, -2.60), (1.95, .85, -1.05), max(.0135, s.h * 1.1)); shirt, sd = hexc(o['shirt']), hexc(o['shirtd']); sh = o['shrug']; wave = lambda *k: np.sin(b.X * k[0] + b.Y * k[1] + b.Z * k[2] + k[3])
    f = b.ell((0, .06, -2.25), (.92 * w, .66, 1.0)); f = K.smin(f, b.cap((.28, .12, -1.52), (.88 * w, .10, -1.70 + sh), .25, .25 * w, True), .22); f = K.smin(f, b.ell((.34, -.34, -2.20), (.38 * w, .30, .36), True), .20); chest = f
    crease = 1 - np.abs(np.sin(b.AX * 7 - b.Z * 5.5 + .7 * wave(3, 2, 5, 0))) ** .5; f = f - .022 * crease * sst(.58, .85, b.AX) * sst(-2.6, -2.0, b.Z) + .008 * wave(-6, 4, 11, 1.5)                                                                                         # creases
    for sx, arm in zip((-1, 1), arms):
        S = np.array((sx * 1.00 * w, .08, -1.74 + sh)); E, W = (np.array(arm[0]) - (0, 0, lift), np.array(arm[1]) - (0, 0, lift)) if arm else (np.array((sx * 1.22 * w, .02, -2.9)), None)
        a = b.cap(S, E, .275 * w, .25 * w); u = nrm(E - S); t = (b.X - S[0]) * u[0] + (b.Y - S[1]) * u[1] + (b.Z - S[2]) * u[2]
        fold = lambda q: 1 - np.abs(np.sin(q)) ** .55; a = a - (.034 * fold(t * 5.5 + b.Y * 4.5 + .8 * np.sin(b.Z * 5) + 1) + .026 * fold(t * 7 - b.Y * 6 - b.X * 2 + sx)) * sst(.10, .40, t)
        if arm:
            c = E + (W - E) * .58; v = nrm(W - E); k = (b.X - E[0]) * v[0] + (b.Y - E[1]) * v[1] + (b.Z - E[2]) * v[2]; fore = b.cap(E, c - v * .16, .255, .215) - .030 * fold(k * 9 + b.Y * 5 + 1.3 * np.sin(b.X * 5)) + .012; a = K.smin(a, fore, .10)
        f = K.smin(f, a, .07)
        if arm:
            cuff(s, o, c + (0, 0, lift), v, .215)
    f = K.smax(f, -b.cap((0, -.02, -1.10), (0, .10, -1.62), o['neck'] * 1.22, o['neck'] * 1.10), .05)
    V, Q = K.nets(f.astype(K.F), b); cv = K.cavity(f, b, V); C = mix(np.broadcast_to(shirt, V.shape), sd, np.clip(-cv * .9, 0, .75)); x, y, z = V.T; C = mix(C, WHITE, np.clip(cv * .5 - .1, 0, .5)); C = mix(C, sd, .05 * (np.sin(x * 150) * np.sin(z * 150) > .2))
    s.obj(V, Q, mix(C, INK, .55 * (y < .1) * oil(x, z, ((-1.02, -2.02, .20, .9, .055), (-.66, -1.60, .09, .3, .035)), .7)), 'cloth', BO); fs = ndi.gaussian_filter(f, 2)
    # dungarees: a shell a little outside the shirt, cut to a bib with two straps
    top = -1.74; bw = .56 * w; bib = np.maximum(b.AX - (bw + .20 * sst(top - .10, -2.6, b.Z)), b.Z - top - .02 * np.cos(b.X * 4)); sx0, sx1 = bw - .12, .53 * w; run = np.clip((b.Z - top) / .49, 0, 1); straps = np.abs(b.AX - (sx0 + (sx1 - sx0) * run)) - .118
    straps = np.maximum(straps, -(b.Z - top + .10)); shell = np.maximum(chest - .056 + .006 * np.sin(b.Z * 15 + b.X * 9 + 2 * np.sin(b.X * 5)), -(chest + .03))
    e = K.smax(shell, np.minimum(bib, straps) * .9, .035); pocket = K.smax(np.maximum(chest - .140, -chest), np.maximum(b.AX - .27, np.maximum(b.Z - top + .17, -(b.Z - top + .75))), .03); e = K.smin(e, np.maximum(pocket, b.Y), .012)
    V, Q = K.nets(e.astype(K.F), b); cv = K.cavity(e, b, V); C = np.broadcast_to(hexc(o['cloth']), V.shape); C = mix(C, hexc(o['clothd']), np.clip(-cv * .9, 0, .75)); x, y, z = V.T; C = mix(C, hexc('#ffc27a'), np.clip(cv * .75 - .32, 0, .42) * sst(top + .10, top, z))
    C = mix(C, hexc(o['clothd']), .14 * (np.sin((x + z) * 120) > .3)); C = mix(C, INK, .70 * (y < 0) * oil(x, z, ((-.43, -2.10, .16, .8, .050), (.36, -1.98, .09, -.5, .035)), .7))
    s.obj(V, Q, C, 'cloth', BO); es = ndi.gaussian_filter(e, 1.3).astype(K.F); thread = hexc(o['stitch']); row = lambda X, Z, sm=es, col=thread: stitches(s, *b.front(sm, np.asarray(X), np.asarray(Z), .003), col, BO)
    row(np.linspace(-bw + .06, bw - .06, 80), np.full(80, top - .055)); row(np.linspace(-.23, .23, 40), np.full(40, top - .215))
    for sx in (-1, 1):
        zz = np.linspace(top - .06, -2.45, 60); row(sx * (bw - .045 + .20 * sst(top - .10, -2.6, zz)), zz); zz = np.linspace(top - .20, -2.45, 50); row(np.full(50, sx * .235), zz)
        p, n = b.front(es, sx * (sx0 + .005), top - .075, .022); L = BO @ aim(p[0], n[0]) @ turn(-sx * 4, 'Z')                                                                                              # button
        s.lathe([(0, -.03), (.066, -.03), (.072, .015), (.056, .032), (.040, .020), (0, .024)], 'gold', BRASS, L, 36); s.poly(K.star(.030), .016, .034, 'gold', BRASSL, L, .008)
        zz = np.linspace(top + .16, top + .43, 60); mid = sx0 + (sx1 - sx0) * (zz - top) / .49
        for q in (-.085, .085):
            row(sx * (mid + q), zz)
        q = spline([(0, -.125, .02), (.075, -.10, .02), (.10, .0, .03), (.088, .13, .045), (.125, .20, .05), (.115, .285, .05), (0, .30, .05), (-.115, .285, .05), (-.125, .20, .05), (-.088, .13, .045), (-.10, 0, .03), (-.075, -.10, .02), (0, -.125, .02)], 150)
        s.sweep(q, .021, .021, 'gold', BRASS, seg=14, mw=L, face=(0, 0, 1)); s.sweep(np.linspace((-.12, .205, .052), (.12, .205, .052), 20), .021, .021, 'gold', BRASSL, seg=12, mw=L, face=(0, 0, 1))
        zz = np.linspace(-1.56 + sh * .5, -2.4, 70); stitches(s, *b.front(fs, sx * w * (.80 - .10 * np.sin((zz + 1.5) * 3.2)), zz, .003), mix(shirt, sd, .8), BO)                                                # seam where the sleeve is sewn on
    tools(s, b, es, top, BO)
    neckline(s, o, BO, b, fs, shirt, sd)


def tools(s, b, es, top, BO):
    """a spanner, a screwdriver and a spotted rag in the bib pocket, her name patch, and a gear badge"""
    slot = lambda x, tilt: BO @ at(x, b.front(es, x, top - .17)[0][0][1] + .045, top - .15) @ turn(tilt, 'Y'); a = np.linspace(0, 2 * np.pi, 48, endpoint=False)
    g = K.Grid((-.15, -.07, -.16), (.15, .07, .36), .0065); d = K.smin(np.maximum(g.cap((0, 0, -.14), (0, 0, .18), .036), np.abs(g.Y) - .022), np.maximum(g.ell((0, 0, .245), (.105, .2, .095)), np.abs(g.Y) - .034), .035)                 # the spanner
    d = K.smax(d, -g.box((.012, 0, .325), (.040, .2, .085), .015, turn=turn(12, 'Y')), .012); d = K.smax(d, -(np.maximum(g.cap((0, -.04, -.10), (0, -.04, .14), .017), g.Y + .012)), .008); s.sculpt(d.astype(K.F), g, hexc('#b4c2d4'), 'silver', slot(-.165, 8), shade=hexc('#3a4860'))
    s.lathe([(.036, -.14), (.036, 0), (.054, .03), (.060, .12), (.048, .18), (.030, .20), (0, .205)], 'enamel', hexc('#e0304a'), slot(.0, -4), 48, flute=(6, .10)); s.lathe([(.056, .035), (.060, .045), (.057, .06)], 'enamel', hexc('#ffc21a'), slot(.0, -4), 48)
    g = K.Grid((-.24, -.18, -.22), (.24, .18, .26), .010); d = g.ell((0, 0, -.02), (.105, .055, .13)); d = K.smin(d, g.cap((.02, -.03, .04), (.115, -.07, -.10), .055, .035), .04); d = K.smin(d, g.cap((-.03, 0, .05), (-.05, 0, .15), .055, .02), .05); d = d + .010 * np.sin(g.X * 55 + g.Z * 30)
    V, Q = K.nets(d.astype(K.F), g); u = np.stack([V[:, 0], V[:, 2]], -1) * 13; u[:, 0] += .5 * (np.floor(u[:, 1]) % 2); C = mix(np.broadcast_to(TEAL, V.shape), hexc('#06363f'), np.clip(-K.cavity(d, g, V, .03), 0, .7)); s.obj(V, Q, mix(C, WHITE, .9 * sst(.28, .20, np.hypot(*(u % 1 - .5).T))), 'cloth', slot(.165, 0) @ at(0, 0, .035))
    p, n = b.front(es, 0, top - .345, .006); M = BO @ aim(p[0], n[0]) @ turn(-4, 'Z'); oval = lambda w, h: np.stack([w * np.cos(a), h * np.sin(a)], -1)                                                           # her name
    s.poly(oval(.185, .100), -.03, .012, 'cloth', TEAL, M); s.poly(oval(.160, .078), -.02, .018, 'cloth', hexc('#fff3d8'), M, .006); s.words('PIP', .135, 'cloth', hexc('#1c2350'), M @ at(0, -.002, .022))
    q = np.stack([.172 * np.cos(a), .089 * np.sin(a), .014 + 0 * a], -1); stitches(s, np.r_[q, q[:1]], np.tile((0, 0, 1.), (49, 1)), hexc('#bff0e4'), M, gap=.042, size=(.013, .006, .005))
    p, n = b.front(es, -.44, top + .335, .01); M = BO @ aim(p[0], n[0]); c = np.linspace(0, 2 * np.pi, 72, endpoint=False); r = .080 + .014 * np.clip(np.sin(c * 8) * 3, -1, 1)                                  # gear badge
    s.poly(np.stack([r * np.cos(c), r * np.sin(c)], -1), -.02, .022, 'gold', BRASSL, M, .008); s.lathe([(.050, .02), (.050, .030), (.038, .034), (0, .036)], 'gloss', TEAL, M, 32)


def neckline(s, o, BO, b, fs, shirt, sd):
    """a shirt collar in two folded wings, open at the front, with a button below"""
    k = o['neck']; th = np.linspace(0, 2 * np.pi, 160, endpoint=False); zz = np.linspace(-1.62, -1.72, 30)
    for x in (-.075, .075):
        stitches(s, *b.front(fs, np.full(30, x), zz, .004), sd, BO, gap=.05)
    p, n = b.front(fs, 0, -1.64, .01); s.lathe([(0, 0), (.036, 0), (.038, .014), (.028, .018), (0, .012)], 'tooth', WHITE, BO @ aim(p[0], n[0]), 24)
    for sx in (-1, 1):
        a = np.linspace(.20, math.pi, 90)[:, None]; v = np.linspace(0, 1, 24)[None]; L = .20 + .24 * np.exp(-((a - .52) / .34) ** 2); lean = .55 + .25 * np.exp(-(a / .7) ** 2)
        r = k * 1.12 + .02 + L * v * lean + .035 * np.sin(v * np.pi) + .008 * np.sin(a * 9 + sx); z = -1.30 - .13 * np.cos(a) - L * v * .92 + .05 * np.sin(v * np.pi) ** .6; V = np.stack([sx * r * np.sin(a), .07 - r * 1.05 * np.cos(a), z + 0 * r], -1); q = K.gridq(90, 24, False)
        ob = s.obj(V.reshape(-1, 3), q if sx > 0 else q[:, ::-1], shirt, 'cloth', BO); md = ob.modifiers.new('thick', 'SOLIDIFY'); md.thickness = .035; md.offset = 0
        N = nrm(np.cross(np.gradient(V, axis=0), np.gradient(V, axis=1))) * -sx; stitches(s, V[3:-2, 20] + N[3:-2, 20] * .018, N[3:-2, 20], sd, BO, gap=.05); e = V[4, 2:20]; stitches(s, e + N[4, 2:20] * .018, N[4, 2:20], sd, BO, gap=.05)
    th = np.linspace(.62, 2 * np.pi - .62, 150); q = np.stack([k * 1.13 * np.sin(th), .07 - k * 1.17 * np.cos(th), -1.36 - .13 * np.cos(th)], -1); s.sweep(q, .09, .03, 'cloth', sd * .9, seg=14, mw=BO, face=nrm(q - (0, .07, -1.36)))


# ------------------------------------------------------------------ hands, mug and steam
def skin_hand(s, o, g, d, M, nails, palm=None, lines=False):
    """turns the field of a hand into an object with creases, warm knuckles, a pale palm and nails"""
    V, Q = K.nets(d.astype(K.F), g); cv = K.cavity(d, g, V, .035); C = np.broadcast_to(mix(hexc(o['skin']), hexc(o['warm']), .35), V.shape); C = mix(C, hexc(o['warm']), .65 * sst(.0, .9, cv))
    if palm is not None:
        C = mix(C, hexc(o['palm']), .80 * palm(V))
        for P in () if not lines else ([(.21, .43), (.06, .37), (-.10, .26), (-.17, .10)], [(-.23, .36), (-.08, .38), (.06, .46), (.12, .53)], [(.20, .45), (.06, .33), (.03, .18), (.07, .06)]):         # the lines of her palm
            P = spline(P, 40, 2); D = np.min(np.hypot(V[:, :1] - P[:, 0], V[:, 2:] - P[:, 1]), 1); C = mix(C, hexc(o['deep']), .50 * np.exp(-(D / .011) ** 2) * palm(V))
    C = mix(C, hexc(o['deep']), np.clip(-cv * 1.1, 0, .72)); s.obj(V, Q, C, 'skin', M); e, eq = egg(28)
    for p, n, t, r in nails:
        many(s, e * (r * .70, r * .60, r * .20), eq, [frame(p, t, n)], hexc('#cf9479'), 'enamel', M)


def free_hand(s, o, M, kind, elbow):
    """her right hand. Its wrist is at the middle of M, the fingers point along +Z, the palm faces -Y and the thumb is on the +X side"""
    g = K.Grid((-.62, -.72, -1.05), (.72, .34, 1.12), min(s.h, .013)); fist = kind == 'fist'; nails = []
    d = g.box((0, .01, .29), (.265, .105, .27), .10); d = K.smin(d, g.ell((.16, -.09, .15), (.135, .125, .18)), .07); d = K.smin(d, g.ell((-.17, -.065, .17), (.10, .095, .20)), .07); d = K.smin(d, g.ell((.0, -.02, .30), (.22, .115, .26)), .08)
    e = np.array((M.inverted() @ Vector(elbow))[:]); d = K.smin(d, g.cap((0, .01, .08), e * .75, .140, .20), .13)
    if fist:                                                                                          # fingers folded down flat over the palm, with the thumb across two of them
        thumb = [(.21, -.05, .10), (.375, -.21, .20), (.24, -.385, .30), (.02, -.405, .335)]
        for x, top, low, r in ((.198, .535, .235, .090), (.064, .575, .245, .093), (-.070, .550, .245, .088), (-.192, .485, .230, .077)):
            p = [(x, .02, top - .09), (x * 1.04, -.225, top - .01), (x * .99, -.275, low + .01), (x * .95, -.12, low - .03)]; f = K.smin(g.cap(p[0], p[1], r * 1.04, r), g.cap(p[1], p[2], r * 1.02, r * .93), .02); f = K.smin(f, g.cap(p[2], p[3], r * .93, r * .8), .02)
            f = K.smax(f, -(g.Y + .275 + r * .80), .05); f = f + .012 * np.exp(-((g.Z - low - .075) / .016) ** 2) * (g.Y < -.25); d = K.smin(d, f, .018)
    else:
        thumb = [(.17, -.03, .13), (.36, -.09, .30), (.50, -.10, .46), (.56, -.12, .60)]
        for (x, z, L, r), c, sp in zip(((.195, .50, .43, .083), (.065, .535, .47, .086), (-.065, .515, .44, .083), (-.190, .455, .35, .072)), [(4, 14, 10), (-4, 8, 8), (0, 16, 12), (6, 26, 20)], (13, 2, -10, -25)):
            p = np.array((x, .0, z)); pts, sp, a = [p], math.radians(sp), 0; along = lambda a: np.array((math.sin(sp) * math.cos(a), -math.sin(a), math.cos(sp) * math.cos(a))); back = lambda a: np.array((math.sin(sp) * math.sin(a), math.cos(a), math.cos(sp) * math.sin(a)))
            for k, bone in zip(c, (.44, .31, .25)):
                a += math.radians(k); p = p + along(a) * L * bone; pts.append(p)
            f = None
            for i in range(3):                                                                        # each bone is thinner in the middle than at its joints
                m = (pts[i] + pts[i + 1]) / 2; r0, r1 = r * (1.06 - .08 * i), r * (1.06 - .08 * (i + 1)); q = np.minimum(g.cap(pts[i], m, r0, (r0 + r1) * .48), g.cap(m, pts[i + 1], (r0 + r1) * .48, r1 * (1 if i < 2 else .92))); f = q if f is None else K.smin(f, q, .015)
            d = K.smin(d, f, .035); nails.append((pts[3] - along(a) * r * .05 + back(a) * r * .74, back(a), along(a), r))
    q = e / np.linalg.norm(e); a = np.linspace(0, 2 * np.pi, 80); s.sweep(np.stack([np.cos(a), np.sin(a), 0 * a], -1) * .172, .024, .024, 'cloth', TEAL * .7, TEAL * 1.6, seg=16, lobes=6, amp=.3, twist=50, mw=M @ aim(q * .20, q), face=(0, 0, 1))     # a spare hair tie
    f = None
    for i, (r0, r1) in enumerate(((.115, .098), (.098, .094), (.094, .076))):
        q = g.cap(thumb[i], thumb[i + 1], r0, r1); f = q if f is None else K.smin(f, q, .02)
    d = K.smin(d, f, .022 if fist else .05); t = nrm(np.array(thumb[3]) - thumb[2]); d = d + .013 * np.exp(-((g.Z - .015 - .04 * np.cos(g.X * 9)) / .018) ** 2) * (g.Y < 0) * (g.AX < .22)       # crease of the wrist
    if fist:
        n = nrm(np.array((.05, -1, .30))); n = nrm(n - t * (n @ t)); nails.append((np.array(thumb[3]) + n * .064 + t * .012, n, t, .082))
    inside = (lambda V: sst(.03, -.05, V[:, 1]) * sst(-.08, .10, V[:, 2]) * sst(.27, .20, V[:, 2]) * sst(.36, .24, V[:, 0]) * sst(-.31, -.22, V[:, 1])) if fist else (lambda V: sst(.02, -.06, V[:, 1]) * sst(-.05, .12, V[:, 2]))
    skin_hand(s, o, g, d, M, nails, inside, not fist)


def fading(m):
    """makes a steam material come softly out of the coffee, warm at first, then thin out towards the top"""
    nt = m.node_tree; new = nt.nodes.new; tc, sep, up, k, tint = new('ShaderNodeTexCoord'), new('ShaderNodeSeparateXYZ'), new('ShaderNodeValToRGB'), new('ShaderNodeMath'), new('ShaderNodeValToRGB'); v = nt.nodes['Principled BSDF'].inputs; k.operation = 'MULTIPLY'
    for ramp, stops in ((up.color_ramp.elements, ((0, 0), (.14, .10), (.36, 1), (.62, .62), (1, .04))), (tint.color_ramp.elements, ((0, (1, .80, .66)), (.45, (.93, .95, 1)), (1, (.70, .84, 1))))):
        while len(ramp) < len(stops):
            ramp.new(.5)
        for e, (p, c) in zip(ramp, stops):
            e.position = p
        for e, (p, c) in zip(ramp, stops):
            e.color = (*c, 1) if isinstance(c, tuple) else (c, c, c, 1)
    old = v['Alpha'].links[0].from_socket; nt.links.new(tc.outputs['Generated'], sep.inputs[0])
    for n in (up, tint):
        nt.links.new(sep.outputs[2], n.inputs[0])
    nt.links.new(up.outputs[0], k.inputs[0]); nt.links.new(old, k.inputs[1]); nt.links.new(k.outputs[0], v['Alpha']); nt.links.new(tint.outputs[0], v['Base Color']); nt.links.new(tint.outputs[0], v['Emission Color'])


def mug_place(o):
    """where the mug stands, and her left wrist"""
    M = at(*o['mugat']) @ turn(o['mugtip'][0], 'Y') @ turn(o['mugtip'][1], 'X')
    return M, M @ Vector((.335 + .17, .28, -.24))


def mug(s, o):
    """her left hand round a pink mug. Everything is built round the mug's middle, then tipped towards us"""
    R, H = .335, .36; MM, wrist = mug_place(o); pink, dark = hexc(o['mug']), hexc(o['mugd'])
    prof = [(0, -H), (R * .88, -H), (R * .97, -H + .03), (R, -H + .08), (R, H - .02), (R * .99, H), (R * .95, H + .012), (R * .90, H), (R * .89, H - .03), (R * .89, H - .10)]; q = spline(prof, 200, 1); hi = q[:, 1]
    n = 240; th = np.linspace(0, 2 * np.pi, n, endpoint=False); C = np.broadcast_to(pink, (200, n, 3)).copy(); C = mix(C, dark, .35 * sst(-H + .10, -H, hi)[:, None] * np.ones((1, n)))
    chip = np.exp(-(np.angle(np.exp(1j * (th + 2.15))) / .10) ** 2)[None] * sst(H - .035, H, hi)[:, None]; C = mix(C, hexc('#fff0e4'), sst(.35, .5, chip)); r = q[:, :1] * (1 - .045 * chip)
    drip = np.abs(np.angle(np.exp(1j * (th + 1.35)))) < .05 + .02 * np.sin(hi[:, None] * 40); C = mix(C, hexc('#6b3315'), .75 * drip * sst(-.02, .02, hi)[:, None] * (np.hypot(*q.T)[:, None] > .30))                     # a coffee drip down the side
    s.obj(np.stack([r * np.cos(th), r * np.sin(th), hi[:, None] - .02 * chip], -1).reshape(-1, 3), K.gridq(200, n, True), C.reshape(-1, 3), 'gloss', MM)
    s.lathe([(R * .90, H - .085), (R * .84, H - .080), (R * .6, H - .082), (0, H - .082)], 'gloss', np.array([hexc('#c98a4e'), hexc('#6b3315'), hexc('#371406'), hexc('#2c0f05')]), MM, 60)
    h = spline([(-R * .92, 0, .21), (-R - .14, 0, .235), (-R - .27, 0, .13), (-R - .28, 0, -.05), (-R - .17, 0, -.19), (-R * .92, 0, -.21)], 80); s.sweep(h, .062, .046, 'gloss', pink, seg=24, mw=MM @ turn(-12, 'Z'), face=(0, 1, 0))
    g = K.Grid((-.62, -.72, -1.1), (.95, .95, .62), min(s.h, .013)); ring = lambda a, r, z: np.array([r * math.cos(math.radians(a)), r * math.sin(math.radians(a)), z]); elbow = np.array((MM.inverted() @ Vector(o['elbow']))[:]); w = np.array((MM.inverted() @ wrist)[:])
    d = g.box((R + .125, .12, -.01), (.085, .24, .255), .080, turn=turn(-6, 'Z')); d = K.smin(d, g.cap(w, w + (elbow - w) * .55, .145, .20), .14); d = K.smin(d, g.ell((R + .12, .28, .0), (.115, .15, .20)), .1); nails = []; g0 = o['grip']
    for j, (z, a, dip, r) in enumerate(((.205, (4, -36, -74, -93), (0, .030, .020, -.020), .082), (.058, (2, -39, -86, -113), (0, .004, -.004, -.014), .087), (-.092, (2, -36, -80, -105), (0, -.010, -.004, .010), .082), (-.228, (2, -30, -66, -82), (0, -.026, -.010, .022), .068))):     # first finger to little finger
        rad = (R + .165, R + .150 + g0, R + .118 + g0, R + .052); p = np.array([ring(*q) for q in zip(a, rad, z + np.array(dip))]); f = None                  # straight bones between clear joints
        for i, (r0, r1) in enumerate(((1.04, 1.02), (1.01, .93), (.92, .76))):
            m = (p[i] + p[i + 1]) / 2; q = np.minimum(g.cap(p[i], m, r0 * r, (r0 + r1) * .482 * r), g.cap(m, p[i + 1], (r0 + r1) * .482 * r, r1 * r)); f = q if f is None else K.smin(f, q, .012)
        for q in (p[1], p[2]):                                                                         # wrinkles over the joints
            n = nrm(q * (1, 1, 0)); side = np.cross((0, 0, 1), n); u = (g.X - q[0]) * side[0] + (g.Y - q[1]) * side[1]; far = np.sqrt((g.X - q[0] - n[0] * r) ** 2 + (g.Y - q[1] - n[1] * r) ** 2 + (g.Z - q[2]) ** 2)
            f = f + .0050 * np.cos(np.clip(u / .021, -4.5, 4.5) * 2.1) * np.exp(-(far / (r * .85)) ** 2)
        d = K.smin(d, f, .016 if j else .03); n = ring(a[3] - 4, 1, 0); nails.append((p[3] + n * r * .66, n, nrm(p[3] - p[2]), r * .95))
    b = [(R + .10, .20, .16), (R + .075, .07, .37), (R * .86, -.02, .455), (R * .40, -.05, .440)]; f = None                             # her thumb, hooked over the rim
    for i, (r0, r1) in enumerate(((.110, .092), (.092, .086), (.086, .068))):
        q = g.cap(b[i], b[i + 1], r0, r1); f = q if f is None else K.smin(f, q, .02)
    d = K.smin(d, f, .05); q = nrm(np.array(b[3]) - b[2]); n = nrm(np.array((.1, -.55, 1.)) - q * (np.array((.1, -.55, 1.)) @ q)); nails.append((np.array(b[3]) + n * .054, n, q, .075))
    skin_hand(s, o, g, d, MM, nails)
    puffs = []; fading(s.mat('steam', rough=1, emit=.5, steam=.70)); x0, y0, z0 = MM @ Vector((0, 0, H - .06))
    if o['splash']:
        coffee(s, MM, R, H)
    for x, L, w, ph in () if o['splash'] else ((-.07, 1.32, .105, .3), (.12, .98, .070, .5), (-.02, 1.12, .030, 2.4), (.16, 1.26, .022, 1.5), (-.15, .72, .040, 1.2), (.04, .60, .055, 3.6)):
        t = np.linspace(0, 1, 110); up = L * t; q = np.stack([x * (1 - .3 * t) + (.03 + .11 * up) * np.sin(up * 5.2 + ph), -.02 + .05 * np.cos(t * 5 + ph), .0 + L * t], -1); r = w * np.sin(np.pi * np.clip(t * .97 + .02, 0, 1)) ** .7 * (.62 + .30 * np.sin(up * 7.5 + ph * 2) + .55 * t) + .002
        puffs.append(s.sweep(q, r, r * .7, 'steam', hexc('#e6efff'), seg=32, mw=at(x0, y0 - .04, z0)))
    return puffs


def coffee(s, MM, R, H):
    """coffee jumping out of the mug: one thin curling sheet that breaks into strings and drops. MM is the place of the mug"""
    a, v = np.meshgrid(np.linspace(-200, 60, 420), np.linspace(0, 1, 150), indexing='ij'); peaks = ((-168, .30, 15), (-120, .54, 17), (-72, .36, 13), (-34, .52, 19), (14, .28, 14)); tall = .10 + sum(h * np.exp(-((a - p) / w) ** 2) for p, h, w in peaks)
    fade = sst(-200, -178, a) * sst(60, 38, a); up = tall * v * fade; th = np.radians(a + 10 * v * np.sin(a / 23)); out = R * .70 + .10 * v + .16 * up ** 1.6; P = np.stack([out * np.cos(th) + .02 * up, out * np.sin(th) * .92 - .02, up - .05 * up ** 3], -1).reshape(-1, 3)
    thick = (.024 + .016 * sst(.80, 1, v) + .030 * sst(.25, 0, v)).ravel(); edge = sst(.45, 1.0, v).ravel(); beads, wet = [], []
    for p, h, w in peaks:                                                                             # each peak is pulled into a string with a bead on the end
        i = np.argmin(np.abs(a[:, 0] - p)); q = P.reshape(*a.shape, 3)[i]; way = nrm(q[-1] - q[-25]); L = .10 + .20 * h; u = np.linspace(0, 1, 40)[:, None]; tail = q[-1] + way * L * u + np.array((.02, 0, -.04)) * L * u ** 2; beads.append(tail); wet.append(.036 * (1 - u[:, 0]) + .015 + .034 * (.6 + h) * np.exp(-((u[:, 0] - .94) / .13) ** 2))
    P = np.concatenate([P, *beads]); thick = np.concatenate([thick, *wet]); edge = np.r_[edge, np.full(len(P) - len(edge), .9)]
    g = K.Grid((-.75, -.65, -.12), (1.25, .55, 1.35), .0125); d = np.full(g.X.shape, .2, K.F); near = (g.Z < 1.34); far, who = cKDTree(P).query(np.stack([g.X[near], g.Y[near], g.Z[near]], -1), distance_upper_bound=.14); ok = np.isfinite(far); q = np.full(len(far), .2); q[ok] = far[ok] - thick[who[ok]]; d[near] = q
    d = ndi.gaussian_filter(d, .9); V, Q = K.nets(d.astype(K.F), g); _, who = cKDTree(P).query(V); dark, light = hexc('#1f0a04'), hexc('#8a4617')
    s.obj(V, Q, mix(dark, light, .75 * edge[who] ** 2), 'gloss', MM @ at(0, 0, H - .085))
    for c, way, r in (((.34, -.16, .98), (.3, 0, 1), .052), ((-.06, -.14, .95), (0, 0, 1), .034), ((-.44, -.20, .78), (-.6, 0, 1), .042), ((.52, -.1, .74), (.8, 0, .7), .034), ((.16, -.12, 1.16), (.1, 0, 1), .024)):          # loose drops, stretched along their way
        M = aim(c, way); u = np.linspace(-1, 1, 40); thin(s, s.lathe([(r * 1.1 * math.sqrt(max(0, 1 - q * q)) * (1 - .32 * q), r * 1.45 * q) for q in u], 'gloss', mix(dark, light, .55), MM @ at(0, 0, H - .085) @ M, 40))


class Studio(K.Scene):
    """the captain's stage, with changes that dark skin needs, and thin things such as loose hair drawn with a thin outline"""
    def __init__(s, **k):
        super().__init__(**k); s.fine = []
        nt = s.MT['skin'].node_tree; v = nt.nodes['Principled BSDF'].inputs; v['Coat Roughness'].default_value = .36        # broad, soft highlights
        a, r = nt.nodes.new('ShaderNodeAttribute'), nt.nodes.new('ShaderNodeMapRange'); a.attribute_name = 'Wet'; r.inputs[3].default_value, r.inputs[4].default_value = .44, .16
        c = nt.nodes.new('ShaderNodeMapRange'); c.inputs[1].default_value, c.inputs[4].default_value = -1, .52; nt.links.new(a.outputs['Fac'], c.inputs[0]); nt.links.new(c.outputs[0], v['Coat Weight'])
        nt.links.new(a.outputs['Fac'], r.inputs[0]); nt.links.new(r.outputs[0], v['Roughness'])

    def stage(s, *a, **k):
        super().stage(*a, **k); skin, rest = [bpy.data.collections.new(n) for n in ('skin', 'rest')]
        for ob in s.objects:
            (skin if ob.data.materials[0] == s.MT['skin'] else rest).objects.link(ob)
        s.rig[3].light_linking.receiver_collection = rest                                              # the blue light made a patch beside her eye
        for loc, tgt, e, col, size in (((-2.6, -6.6, 2.6), (0, -.3, 0), 270, (1, .88, .74), 3.0), ((3.0, -6.6, -1.2), (0, 0, -.3), 150, (1, .80, .74), 3.5), ((-2.6, 5.5, 1.4), (-.5, 0, 0), 260, (.25, .70, 1), 2.0)):
            s.light(loc, tgt, e, col, size); s.rig[-1].light_linking.receiver_collection = skin

    def render(s, out, after=()):
        """the finished picture: her with the captain's outline, then thin things with a thin one, then the steam with none"""
        s.stage(); p = out[:-4] + '_part.png'; n = s.size
        def part(show):
            for ob in s.objects:
                ob.is_holdout = show is not None and ob not in show; ob.hide_render = show is None and (ob in s.fine or ob in after)
            s.shoot(p); return np.asarray(Image.open(p).convert('RGBA')).astype(float) / 255
        part(None); K.finish(p, out, n); im = np.asarray(Image.open(out)).astype(float) / 255
        if s.fine:
            top = K.grade(part(s.fine)); a = np.asarray(Image.fromarray((top[..., 3] * 255).astype(np.uint8)).resize((n * 4, n * 4), Image.LANCZOS)); d = ndi.distance_transform_edt(a < 128) / 4
            ink = np.asarray(Image.fromarray((np.clip(4.5 * n / 1024 - d + .5, 0, 1) * 255).astype(np.uint8)).resize((n, n), Image.BOX)) / 255. * (1 - im[..., 3])
            im = K.over(top, K.over(im, np.dstack([np.broadcast_to(np.array((20, 26, 48)) / 255., (n, n, 3)), ink])))
        if after:
            t = K.grade(part(after)); t[..., :3] *= t[..., 3:]; t = ndi.gaussian_filter(t, (n / 300, n / 300, 0)); im = K.over(np.dstack([t[..., :3] / np.maximum(t[..., 3:], 1e-6), t[..., 3]]), im)
        Image.fromarray((np.clip(im, 0, 1) * 255 + .5).astype(np.uint8), 'RGBA').save(out); os.remove(p)


def build(s, mood=None, face=False):
    """puts Pip in scene s and returns the steam, which must be drawn after the outline. Without a mood she looks plain"""
    s.mat('eye', rough=.25).node_tree.nodes['Principled BSDF'].inputs['Specular IOR Level'].default_value = .08     # shiny dark pupils showed the lamps as grey squares
    o = {**BASE, **MOODS.get(mood, {})}; piv = at(0, 0, -.95); HM = piv @ turn(o['roll'], 'Y') @ turn(o['yaw'], 'Z') @ turn(o['pitch'], 'X') @ Matrix.Scale(o['big'], 4) @ piv.inverted()
    head(s, o, HM); gc.collect(); hair(s, o, HM); strands(s, o, HM); pencil(s, o, HM); goggles(s, o, HM); gc.collect()
    if face:
        return []
    right = None
    if o['hand']:
        p, e, M = dict(fist=((-.80, -.90, -1.02), (-1.36, -.62, -2.75), turn(12, 'Y') @ turn(14, 'Z') @ turn(-6, 'X')), open=((-1.42, -.72, -1.32), (-1.50, -.10, -2.60), turn(-10, 'Y') @ turn(12, 'Z') @ turn(-6, 'X')))[o['hand']]
        free_hand(s, o, at(*p) @ M, o['hand'], e); right = (e, p)
    body(s, o, (right, (o['elbow'], tuple(mug_place(o)[1])))); gc.collect(); return mug(s, o)


if __name__ == '__main__':
    a = sys.argv[1:]; words = [w for w in a if w != 'face']; pick = lambda i, d: words[i] if len(words) > i else d
    for mood in pick(1, ','.join(MOODS)).split(','):
        s = Studio(size=int(pick(2, 1024)), samples=int(pick(3, 256)), h=float(pick(4, .0105))); steam = build(s, mood, 'face' in a); s.render(f'{words[0]}/{mood}.png', after=steam); gc.collect()
