"""Turns a detailed crew_kit sculpt into a light moving model: one .glb with bones and named moves, and its textures beside it.

It needs Blender's Python package. Import it from another script in this folder, and run that script with:
    uv run --no-project --python 3.11 --with bpy==5.0.1 --with numpy --with scipy --with pillow python tools/crew/<script>.py

    s = K.Scene(); ...                               # sculpt as usual; note which objects belong to which part
    parts = [B.Part('head', low, [skin, nose], 'head'), B.Part('lid', lid_low, [lid], 'lid', size=2)]
    B.unwrap(parts); B.bake(s, parts, 1024)          # low is a light object made with the same Scene tools
    rig = B.rig(parts, {'body': ((0, 0, -2), (0, 0, -1), None), 'head': ((0, 0, -1), (0, 0, 1), 'body')})
    B.move(rig, 'blink', {'lid': dict(turn=[(0, (0, 0, 0)), (.08, (80, 0, 0)), (.2, (0, 0, 0))])})
    B.export(rig, 'game/crew/captain.glb')

Each part is baked by itself, so an eyelid never picks up the eye behind it. Colour and metal are baked as
glow, because Blender has no metal bake and its colour bake makes metal too dark.
"""
import math
import time

import bpy
import numpy as np
from mathutils import Matrix, Quaternion, Vector
from mathutils.bvhtree import BVHTree

import crew_kit as K
from slim import slim
from scipy import ndimage as ndi
from scipy.interpolate import PchipInterpolator, make_interp_spline

FPS = 30
SHADELESS = .6      # how the shine picture marks the parts that stay clean and bright, such as teeth
LIT = .75            # painted light this strong leaves a colour as it is


class Part:
    """one light object, the detailed objects it copies, and the bone that carries it.

    bone: a name (stiff); a list of names (shared out by which bones are nearest, for sleeves and coats);
          or a function from points to {bone: weights}.
    size: how much of the texture it gets, for each bit of its surface. Give the face 2 and the boots .5
    reach: how far the two surfaces may be apart. Keep it above the largest gap, but small
    contact: False for a part that slides out from behind another, such as an eyelid or an elbow. It then gets
             no shade from its neighbours, which would show as a dirty mark once it moves
    laid: True if its texture layout is already made, as strip() does
    lit: False leaves the painted light off a part that turns a long way, such as a sleeve. Its colours come out about
         a tenth brighter than they are given"""
    def __init__(s, name, low, detail, bone, size=1, reach=.08, contact=True, laid=False, lit=True):
        s.name, s.low, s.detail, s.bone, s.size, s.reach, s.contact, s.laid, s.lit = name, low, detail, bone, size, reach, contact, laid, lit
        low.name = name


def triangles(o):
    return sum(len(f.vertices) - 2 for f in o.data.polygons)


def points(o):
    V = np.empty(len(o.data.vertices) * 3); o.data.vertices.foreach_get('co', V)
    return V.reshape(-1, 3)


def lighten(o, count, keep=None):
    """thins a mesh to about count triangles, keeping most of them where it bends. Start from a sculpt with h near .03

    keep, a function from points to 0..1, asks for finer triangles where it is high, such as round the eyes. Too much
    of that folds some triangles over, which shows as dark patches, so it asks for less until none are folded"""
    first = o.data.copy(); tree = BVHTree.FromPolygons([v.co for v in first.vertices], [tuple(f.vertices) for f in first.polygons]); best = None
    for most in (.97, .85, .7, .5, .3, 0) if keep else (0,):
        o.data = first.copy(); m = o.modifiers.new('thin', 'DECIMATE'); m.ratio = min(1, count / triangles(o))
        if most:
            g = o.vertex_groups.new(name='thin')
            for i, w in enumerate(1 - np.clip(keep(points(o)), 0, 1) * most):
                g.add([i], float(w), 'REPLACE')
            m.vertex_group = 'thin'; m.vertex_group_factor = 1
        _pick([o]); bpy.ops.object.modifier_apply(modifier='thin'); o.vertex_groups.clear()
        bad = sum(f.normal.dot(tree.find_nearest(f.center)[1]) < .2 for f in o.data.polygons)
        if best is None or bad < best[0]:
            best = bad, o.data, most
        if not bad:
            break
    o.data = best[1]
    if keep:
        print(f'  thinned to {triangles(o)} triangles, keeping {best[2]}, {best[0]} folded')
    o.data.polygons.foreach_set('use_smooth', np.ones(len(o.data.polygons), bool))
    return o


def wrap(objects, voxel, count, smooth=2):
    """a light object shrunk round detailed ones, whatever they are: hair, rope, medals. It is one closed skin.

    voxel must be smaller than the thinnest bit worth keeping, and about half the smallest gap"""
    o = merge(objects); _pick([o])
    m = o.modifiers.new('wrap', 'REMESH'); m.mode = 'VOXEL'; m.voxel_size = voxel; bpy.ops.object.modifier_apply(modifier='wrap')
    if smooth:
        m = o.modifiers.new('smooth', 'SMOOTH'); m.iterations = smooth; m.factor = .5; bpy.ops.object.modifier_apply(modifier='smooth')
    return lighten(o, count)


def strip(s, P, across, paint, ring=False, fine=10):
    """a ribbon or belt whose stripes stay perfectly straight. Returns the light object and the detailed one

    P is a grid of points, (rows across, columns along, 3), and across is a number for each row, such as -1 to 1.
    paint(across, along) gets two arrays, along from 0 to 1, and returns colours, how far each point is raised, and
    the materials as {name: where}. ring=True joins the last column to the first. Use the Part with laid=True"""
    P = np.asarray(P, float); m, n, _ = P.shape; low = s.obj(P.reshape(-1, 3), K.gridq(m, n, ring), (1, 1, 1), 'cloth'); wide = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=2).mean(1))]
    loop = np.concatenate([P, P[:, :1]], 1) if ring else P; far = np.r_[0, np.cumsum(np.linalg.norm(np.diff(loop, axis=1), axis=2).mean(0))]; i, j = np.meshgrid(np.arange(m - 1), np.arange(len(far) - 1), indexing='ij')
    uv = np.stack([np.stack([far[j + b], wide[i + a]], -1) for a, b in ((0, 0), (0, 1), (1, 1), (1, 0))], 2).reshape(-1, 2); low.data.uv_layers.new(name='UVMap'); low.data.uv_layers.active.uv.foreach_set('vector', (uv / far[-1]).astype(np.float32).ravel())
    t = np.linspace(0, len(far) - 1, (len(far) - 1) * fine + 1); w = np.linspace(0, m - 1, (m - 1) * fine + 1); pad = 3 if ring else 0; wrapped = np.concatenate([P[:, -pad:], P, P[:, :pad + 1]], 1) if ring else P
    D = make_interp_spline(np.arange(wrapped.shape[1]) - pad, wrapped, k=3, axis=1)(t); D = PchipInterpolator(np.arange(m), D, axis=0)(w); along, a = np.interp(t, np.arange(len(far)), far / far[-1]), np.interp(w, np.arange(m), across)
    A, B = np.meshgrid(a, along, indexing='ij'); col, up, looks = paint(A, B); N = K.nrm(np.cross(np.gradient(D, axis=0), np.gradient(D, axis=1))); N *= np.sign((N[..., :2] * (D[..., :2] - P[..., :2].mean((0, 1)) * ring)).sum()) if ring else np.sign(-N[..., 1].sum())
    k = D.shape[1]; hi = s.obj((D + N * up[..., None]).reshape(-1, 3), K.gridq(D.shape[0], k, False), col.reshape(-1, 3), next(iter(looks))); kind = np.zeros(A.shape, np.int32)
    for q, (name, where) in enumerate(looks.items()):
        if q:
            hi.data.materials.append(s.MT[name]); kind[where] = q
    hi.data.polygons.foreach_set('material_index', kind[:-1, :-1].ravel())
    return low, hi


def merge(objects):
    """one object made from copies of these"""
    o = _join(objects); o.hide_render = False
    return o


def _pick(objects, active=None):
    bpy.ops.object.select_all(action='DESELECT')
    for o in objects:
        o.hide_render = False; o.select_set(True)
    bpy.context.view_layer.objects.active = active or objects[0]


def overlap(o, size=1024):
    """how much of an object's texture layout is used twice, from 0 to 1. Such places show dark or wrong patches"""
    me = o.data; me.calc_loop_triangles(); L = np.empty(len(me.loop_triangles) * 3, np.int32); me.loop_triangles.foreach_get('loops', L)
    uv = np.empty(len(me.loops) * 2, np.float32); me.uv_layers.active.uv.foreach_get('vector', uv); T = uv.reshape(-1, 2)[L].reshape(-1, 3, 2) * size; used = np.zeros((size + 2, size + 2), np.uint8)
    for a, b, c in T:
        lo = np.maximum(np.floor(np.minimum(np.minimum(a, b), c)).astype(int), 0); hi = np.minimum(np.ceil(np.maximum(np.maximum(a, b), c)).astype(int), size)
        x, y = np.meshgrid(np.arange(lo[0], hi[0] + 1) + .5, np.arange(lo[1], hi[1] + 1) + .5, indexing='ij'); side = lambda p, q: (q[0] - p[0]) * (y - p[1]) - (q[1] - p[1]) * (x - p[0])
        d = np.stack([side(a, b), side(b, c), side(c, a)]); used[lo[0]:hi[0] + 1, lo[1]:hi[1] + 1] += (d > .01).all(0) | (d < -.01).all(0)
    return (used > 1).sum() / max((used > 0).sum(), 1)


def unwrap(parts, gap=.004):
    """lays all the light objects out on one shared texture. Large pieces are best, but where a piece folds over
    itself, that object is cut smaller until nothing is used twice"""
    lows = [p.low for p in parts]
    for p in parts:
        o = p.low; _pick([o])
        if not o.data.uv_layers:
            o.data.uv_layers.new(name='UVMap')
        for angle in () if p.laid else (80, 65, 50, 40, 30, 20):
            bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.smart_project(angle_limit=math.radians(angle), island_margin=0); bpy.ops.object.mode_set(mode='OBJECT'); twice = overlap(o)
            if twice < .001:
                break
        if not p.laid:
            print(f'  {p.name}: cut at {angle} degrees, {100 * twice:.2f}% used twice')
    _pick(lows); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.select_all(action='SELECT'); bpy.ops.uv.average_islands_scale()
    bpy.ops.object.mode_set(mode='OBJECT')
    for p in parts:
        n = len(p.low.data.loops); uv = np.empty(n * 2, np.float32); layer = p.low.data.uv_layers.active.uv
        layer.foreach_get('vector', uv); layer.foreach_set('vector', uv * p.size)
    _pick(lows); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.select_all(action='SELECT')
    bpy.ops.uv.pack_islands(rotate=True, rotate_method='AXIS_ALIGNED', margin=gap, margin_method='FRACTION'); bpy.ops.object.mode_set(mode='OBJECT')


def _glow(m, kind):
    """makes a detailed material shine with the thing being baked, or puts it back when kind is None"""
    nt = m.node_tree; b = nt.nodes['Principled BSDF']; out = next(n for n in nt.nodes if n.type == 'OUTPUT_MATERIAL')
    if kind is None:
        nt.links.new(b.outputs[0], out.inputs[0]); return
    if kind == 'light':
        d = nt.nodes.get('plain') or nt.nodes.new('ShaderNodeBsdfDiffuse'); d.name = 'plain'; d.inputs[0].default_value = (.8, .8, .8, 1); nt.links.new(d.outputs[0], out.inputs[0]); return
    e = nt.nodes.get('bake') or nt.nodes.new('ShaderNodeEmission'); e.name = 'bake'; e.inputs[1].default_value = 1
    for l in list(e.inputs[0].links):
        nt.links.remove(l)
    strong = b.inputs['Emission Strength'].default_value
    if kind == 'orm':
        e.inputs[0].default_value = (SHADELESS if m.name == 'tooth' else 1, b.inputs['Roughness'].default_value, b.inputs['Metallic'].default_value, 1)
    elif kind == 'glow' and strong < 1:
        e.inputs[0].default_value = (0, 0, 0, 1)
    elif b.inputs['Base Color'].links:
        nt.links.new(b.inputs['Base Color'].links[0].from_socket, e.inputs[0])
    else:
        e.inputs[0].default_value = b.inputs['Base Color'].default_value
    nt.links.new(e.outputs[0], out.inputs[0])


def outward(o):
    """turns a mesh the right way out: shapes copied from make_captain.py are often inside out"""
    n = len(o.data.polygons); c, d, a = np.empty(n * 3), np.empty(n * 3), np.empty(n); f = o.data.polygons
    f.foreach_get('center', c); f.foreach_get('normal', d); f.foreach_get('area', a); c = c.reshape(-1, 3); c -= np.average(c, axis=0, weights=a + 1e-12)
    if ((c * d.reshape(-1, 3)).sum(1) * a).sum() < 0:
        o.data.flip_normals()


def _join(objects, shift=None):
    """one hidden object made from copies of these. Baking takes about two seconds for each detailed object, so it gets one"""
    copies = []
    for o, x in zip(objects, shift or [0] * len(objects)):
        c = o.copy(); c.matrix_world = K.at(x, 0, 0) @ o.matrix_world; bpy.context.scene.collection.objects.link(c); copies.append(c)
    c = copies[0]; c.data = c.data.copy(); _pick(copies); bpy.ops.object.join(); c.data.transform(c.matrix_world); c.matrix_world = K.I4; c.hide_render = True
    return c


def _apart(parts, solid):
    """all the parts spread out in a row, so that none can touch: the light ones as one object, a skin just
    outside them that the baking looks in from, and the detailed ones as one object"""
    lows, shifts, x = [], [], 0
    for p, d in zip(parts, solid):
        size = [(o.matrix_world @ Vector(c)).x for o in (d, p.low) for c in o.bound_box]; shift = x - min(size); x += max(size) - min(size) + 1
        c = _join([p.low], [shift]); lows.append(c); shifts.append(shift)
        c.data.attributes.new('reach', 'FLOAT', 'POINT').data.foreach_set('value', np.full(len(c.data.vertices), p.reach, np.float32))
    low, high = _join(lows), _join(solid, shifts); skin = _join([low]); low.visible_shadow = low.visible_diffuse = low.visible_glossy = False
    for o in lows:
        _bin(o)
    n = len(skin.data.vertices); V, N, R = np.empty(n * 3), np.empty(n * 3), np.empty(n); skin.data.vertices.foreach_get('co', V); skin.data.vertex_normals.foreach_get('vector', N)
    skin.data.attributes['reach'].data.foreach_get('value', R); skin.data.vertices.foreach_set('co', V + N * np.repeat(R, 3)); skin.data.update()
    return low, skin, high


def _bin(o):
    me = o.data; bpy.data.objects.remove(o); bpy.data.meshes.remove(me)


def bake(s, parts, size=1024, crease=.35, name='', contact=True, over=2, vivid=1.1, painted=0, raw=None):
    """bakes every part onto one shared texture, and hides the detailed ones.

    It prints how much of each part missed the sculpt: over 1% means reach is too small, or the light shape is off.
    'open' is how much light gets in: near 0% means a part is buried, or a sheet of it faces inwards.
    crease darkens the colour where little light gets in, because a phone does not work that out by itself.
    vivid makes the colours stronger, as the portraits' finishing step does.
    painted, from 0 to 1, paints the portraits' own lights into the colour: warm from the upper left, a cool edge on
    his right and a violet one on his left. The phone's few lights are too plain for that. raw is a file for the
    pictures it is made from, to try other amounts quickly.
    contact=False is much quicker, but leaves out the shade that one part throws on another.
    over bakes larger and then shrinks, for clean fine lines. Pictures above 2048 need too much memory, so there it
    bakes over x over times instead, each time a fraction of a dot to one side, and takes the average."""
    steps = [0] if size * over <= 2048 else [(i + .5) / over - .5 for i in range(over)]
    if len(steps) > 1:
        over = 1
    s.stage()
    if painted:     # the game has a strong violet light of its own, and no cyan one
        for o, k in zip(s.rig[3:5], (1.4, .5)):
            o.data.energy *= k
    s.sc.world.light_settings.distance = .5; K.gpu(); c = s.sc.cycles; s.sc.render.engine = 'CYCLES'; c.device = 'GPU'; c.use_denoising = False; t0 = time.time()     # denoising smears detail
    lows = [p.low for p in parts]; detail = list({o: 0 for p in parts for o in p.detail}); mats = {m for o in detail for m in o.data.materials}
    for o in lows + detail:
        outward(o); o.hide_render = True
    for o in lows:          # or the light surface throws blotches of shade on the detailed one just below it
        o.visible_shadow = o.visible_diffuse = o.visible_glossy = False
    mat = bpy.data.materials.new(name or 'crew'); mat.use_nodes = True; nt = mat.node_tree; b = nt.nodes['Principled BSDF']; px, tex = {}, {}
    for o in lows:
        o.data.materials.clear(); o.data.materials.append(mat)
    bpy.context.view_layer.update(); solid = [_join(p.detail) for p in parts]; low, skin, high = _apart(parts, solid); big = size * over; margin = big // 340
    kinds = ['col', 'orm', 'nrm', 'ao'] + ['light'] * (painted > 0) + ['glow'] * any(m.node_tree.nodes['Principled BSDF'].inputs['Emission Strength'].default_value >= 1 for m in mats)
    layer = low.data.uv_layers.active.uv; home = np.empty(len(low.data.loops) * 2, np.float32); layer.foreach_get('vector', home); together = [p for p in parts if contact and p.contact]
    for kind in kinds:      # baked larger and shrunk, or fine grooves turn into dots
        moves = [(x, y) for x in steps for y in steps] if kind not in ('ao', 'light') else [(0, 0)]; total = 0; c.samples = dict(ao=48, light=160).get(kind, 1)
        for m in mats:
            _glow(m, kind if kind in ('col', 'orm', 'glow', 'light') else None)
        for step in moves:
            im = bpy.data.images.new('bake', big, big, float_buffer=kind == 'light'); im.colorspace_settings.name = 'sRGB' if kind in ('col', 'glow') else 'Non-Color'
            im.generated_color = dict(nrm=(.5, .5, 1, 1), ao=(1, 1, 1, 1), light=(1, 1, 1, 1)).get(kind, (0, 0, 0, 1)); t = nt.nodes.new('ShaderNodeTexImage'); t.image = im; nt.nodes.active = t
            how = dict(type=dict(nrm='NORMAL', ao='AO', light='DIFFUSE').get(kind, 'EMIT'), pass_filter={'DIRECT', 'INDIRECT'} if kind == 'light' else set(), use_selected_to_active=True, use_clear=False, margin=margin)
            layer.foreach_set('vector', home + np.tile(np.array(step, np.float32) / size, len(home) // 2))
            low.hide_render = high.hide_render = False; _pick([high, low], low)
            if kind not in ('ao', 'light') or kind == 'ao' and len(together) < len(parts):
                bpy.ops.object.bake(use_cage=True, cage_object=skin.name, max_ray_distance=2 * max(p.reach for p in parts), **how)
            if kind == 'ao' and together:       # in place, one part at a time, so each is shaded by the others
                low.hide_render = high.hide_render = True
                for p, o in zip(parts, solid):      # parts that move away leave no shade behind
                    o.hide_render = not p.contact
                for p, d in zip(parts, solid):
                    if p in together:
                        _pick([d, p.low], p.low); bpy.ops.object.bake(cage_extrusion=p.reach, max_ray_distance=p.reach * 2, **how); p.low.hide_render = True
                for o in solid:
                    o.hide_render = True
            if kind == 'light':
                low.hide_render = high.hide_render = True
                for p, d in zip(parts, solid):      # a part that moves away is lit as if it stood alone
                    if not p.lit:
                        p.low.hide_render = True; continue
                    for q, o in zip(parts, solid):
                        o.hide_render = not (q.contact if p.contact else q is p)
                    _pick([d, p.low], p.low); bpy.ops.object.bake(cage_extrusion=p.reach, max_ray_distance=p.reach * 2, **how); p.low.hide_render = True
                for o in solid:
                    o.hide_render = True
            a = np.empty(big * big * 4, np.float32); im.pixels.foreach_get(a); total = total + a.reshape(size, over, size, over, 4).mean((1, 3)) / len(moves); nt.nodes.remove(t); bpy.data.images.remove(im)
        px[kind] = total; print(f'  {kind} at {time.time() - t0:.0f}s', flush=True)
    layer.foreach_set('vector', home)
    for o in solid + [low, skin, high]:
        _bin(o)
    for m in mats:
        _glow(m, None)
    for p in parts:
        me = p.low.data; uv = np.empty(len(me.loops) * 2, np.float32); me.uv_layers.active.uv.foreach_get('vector', uv); uv = uv.reshape(-1, 2); p.low.hide_render = False
        i, j = np.clip((np.array([uv[list(f.loop_indices)].mean(0) for f in me.polygons]) * size).astype(int), 0, size - 1).T
        print(f'  {p.name}: {triangles(p.low)} triangles, {100 * (px["orm"][j, i, 0] < .5).mean():.1f}% missed, {100 * px["ao"][j, i, 0].mean():.0f}% open')
    n = px['nrm'][..., :3] * 2 - 1; n *= np.where(n[..., 2:] < 0, -1, 1); n[..., 2] = np.maximum(n[..., 2], .45); px['nrm'][..., :3] = K.nrm(n) * .5 + .5      # some detailed sheets face backwards, and the sides of deep grooves catch pale lines of light
    if raw:
        np.savez(raw, **{k: v[..., :3].astype(np.float16) for k, v in px.items()})
    # Deep creases go dull as well as dark, or they shine grey between his hairs. Metal keeps its gloss.
    ao = px.pop('ao')[..., :1]; dirt = np.clip((px['orm'][..., :1] - SHADELESS) / (1 - SHADELESS), 0, 1); ao = 1 - (1 - ao) * dirt; light = px.pop('light', None); dull = np.clip((.32 - ao) / .2, 0, 1) * (px['orm'][..., 2:3] < .2) * (px['orm'][..., 1:2] > .02); px['orm'][..., 1:2] += (np.maximum(px['orm'][..., 1:2], .85) - px['orm'][..., 1:2]) * dull; px['orm'][..., :1] = 1 - .7 * (1 - ao); c = px['col'][..., :3]; l = (c @ np.array([.3, .59, .11], np.float32))[..., None]
    px['col'][..., :3] = np.clip(l + (c - l) * vivid, 0, 1) * (1 - crease * (1 - ao) * np.array([.75, 1.1, 1.1], np.float32))      # creases go warm, not grey
    if painted:
        px['col'][..., :3] = paint_light(px['col'][..., :3], light[..., :3], px['orm'][..., 1:2] > .02, painted * (.3 + .7 * dirt))
    # Fill the gaps between the pieces with the nearest colour, or the small copies used far away get dark seams.
    empty = px['orm'][..., 1] < .02; i = ndi.distance_transform_edt(empty, return_distances=False, return_indices=True)
    for kind in px:
        px[kind] = px[kind][i[0], i[1]].astype(np.float32); px[kind][..., 3] = 1
    if size > 1024:         # shine does not need as many dots as colour and bumps do
        px['orm'] = px['orm'].reshape(size // 2, 2, size // 2, 2, 4).mean((1, 3))
    for kind, a in px.items():
        im = bpy.data.images.new(f'{name}_{kind}' if name else kind, *a.shape[:2]); im.colorspace_settings.name = 'sRGB' if kind in ('col', 'glow') else 'Non-Color'
        im.pixels.foreach_set(a.ravel()); im.update(); im.pack(); tex[kind] = nt.nodes.new('ShaderNodeTexImage'); tex[kind].image = im
    _wire(nt, b, tex); print(f'baked {len(parts)} parts at {size} in {time.time() - t0:.0f}s')


def paint_light(col, light, solid, much):
    """lays baked light over the colours. Light is smoothed inside each piece first, because it comes out grainy"""
    solid = solid.astype(np.float32); soft = lambda a: ndi.gaussian_filter(a, (1.6, 1.6, 0)); gain = soft(np.minimum(light, 4) * solid) / np.maximum(soft(solid), 1e-3)
    gain = gain / LIT; gain = np.where(gain < 1, np.maximum(gain, 1e-3) ** np.array([.80, 1.05, 1.12], np.float32), gain)     # shade goes warm
    line = np.where(col <= .04045, col / 12.92, ((col + .055) / 1.055) ** 2.4) * (1 - much + much * gain); line /= np.maximum(line.max(-1, keepdims=True), 1)     # too bright keeps its hue
    return np.where(line <= .0031308, line * 12.92, 1.055 * line ** (1 / 2.4) - .055).astype(np.float32)


def _wire(nt, b, tex):
    """joins the baked pictures to the light material, the way the .glb exporter expects them"""
    link = nt.links.new; link(tex['col'].outputs[0], b.inputs['Base Color'])
    sep = nt.nodes.new('ShaderNodeSeparateColor'); link(tex['orm'].outputs[0], sep.inputs[0]); link(sep.outputs[1], b.inputs['Roughness']); link(sep.outputs[2], b.inputs['Metallic'])
    n = nt.nodes.new('ShaderNodeNormalMap'); link(tex['nrm'].outputs[0], n.inputs['Color']); link(n.outputs[0], b.inputs['Normal'])
    if 'glow' in tex:
        link(tex['glow'].outputs[0], b.inputs['Emission Color']); b.inputs['Emission Strength'].default_value = 1
    g = bpy.data.node_groups.new('glTF Material Output', 'ShaderNodeTree'); g.interface.new_socket('Occlusion', in_out='INPUT', socket_type='NodeSocketFloat')
    o = nt.nodes.new('ShaderNodeGroup'); o.node_tree = g; link(sep.outputs[0], o.inputs[0])


def near(V, bones, names):
    """shares each point out between the named bones, mostly to the nearest"""
    W = {}
    for n in names:
        a, b = np.array(bones[n][0], float), np.array(bones[n][1], float); d = b - a; t = np.clip((V - a) @ d / (d @ d), 0, 1)
        W[n] = 1 / (np.linalg.norm(V - a - t[:, None] * d, axis=1) + 1e-3) ** 4
    total = sum(W.values())
    return {n: w / total for n, w in W.items()}


def rig(parts, bones, floor=0, scale=1):
    """joins the light objects into one mesh on a skeleton. bones is {name: (start, end, parent or None)}.

    floor is the height of the soles in the sculpt: it becomes 0. scale then sets the size in the game"""
    M = Matrix.Scale(scale, 4) @ K.at(0, 0, -floor); arm = bpy.data.armatures.new('rig'); r = bpy.data.objects.new('rig', arm); bpy.context.scene.collection.objects.link(r)
    for p in parts:
        o = p.low; o.data.transform(o.matrix_world); o.matrix_world = K.I4; V = np.empty(len(o.data.vertices) * 3); o.data.vertices.foreach_get('co', V); V = V.reshape(-1, 3)
        W = {p.bone: np.ones(len(V))} if isinstance(p.bone, str) else p.bone(V) if callable(p.bone) else near(V, bones, p.bone)
        for n, w in W.items():
            g = o.vertex_groups.new(name=n)
            for i in np.nonzero(w > .01)[0]:
                g.add([int(i)], float(w[i]), 'REPLACE')
        o.data.transform(M)
    _pick([r]); bpy.ops.object.mode_set(mode='EDIT')
    for n, (a, b, up) in bones.items():
        e = arm.edit_bones.new(n); e.head = M @ Vector(a); e.tail = M @ Vector(b); e.parent = arm.edit_bones[up] if up else None
    bpy.ops.object.mode_set(mode='OBJECT'); lows = [p.low for p in parts]; _pick(lows); bpy.ops.object.join(); o = lows[0]; o.name = 'model'; o.data.validate()
    o.parent = r; o.modifiers.new('rig', 'ARMATURE').object = r; r.animation_data_create(); bpy.context.scene.render.fps = FPS; r['scale'] = scale
    return r


def move(r, name, bones):
    """adds a named move. End the name with -loop if it repeats, and give it the same first and last pose.

    bones is {bone: dict(turn=[(seconds, (x, y, z)), ...], slide=[...], size=[...])}. turn is in degrees about the
    model's own axes, whatever way the bone points: +x nods down, +y tips to its left, +z turns to its left.
    A turn may also be a Quaternion about those axes, which is what reach_for() gives.
    slide is in sculpt units along the same axes. size is (across, along the bone, across).
    Times go to the nearest 30th of a second, because the .glb loses anything in between.
    Only the bones named here are saved, so a blink can play on top of the breathing."""
    a = bpy.data.actions.new(name); r.animation_data.action = a
    for n, tracks in bones.items():
        pb = r.pose.bones[n]; rest = pb.bone.matrix_local.to_quaternion(); pb.rotation_mode = 'QUATERNION'; last = None
        for sec, v in tracks.get('turn', ()):
            q = rest.inverted() @ _euler(v) @ rest
            if last and q.dot(last) < 0:
                q.negate()
            pb.rotation_quaternion = last = q; pb.keyframe_insert('rotation_quaternion', frame=round(sec * FPS))
        for sec, v in tracks.get('slide', ()):
            pb.location = rest.inverted() @ (Vector(v) * r['scale']); pb.keyframe_insert('location', frame=round(sec * FPS))
        for sec, v in tracks.get('size', ()):
            pb.scale = v; pb.keyframe_insert('scale', frame=round(sec * FPS))
    rest_pose(r); t = r.animation_data.nla_tracks.new(); t.name = name; t.strips.new(name, 0, a); t.mute = True; r.animation_data.action = None


def _euler(v):
    if isinstance(v, Quaternion):
        return v.copy()
    return (K.turn(v[2], 'Z') @ K.turn(v[1], 'Y') @ K.turn(v[0], 'X')).to_quaternion()


def frame(way, side):
    """turned so that Z goes along way and X is as near to side as it can be"""
    z = Vector(way).normalized(); x = Vector(side); x = (x - z * x.dot(z)).normalized()
    return Matrix((x, z.cross(x), z)).transposed()


def elbow(shoulder, wrist, out, upper, fore):
    """where the elbow goes, and the wrist if it can be reached. out is the way the elbow should stick out"""
    S, W = Vector(shoulder), Vector(wrist); d = W - S; far = min(d.length, (upper + fore) * .999); d.normalize(); W = S + d * far
    a = (upper ** 2 - fore ** 2 + far ** 2) / (2 * far); n = Vector(out); n = (n - d * n.dot(d)).normalized()
    return S + d * a + n * math.sqrt(max(upper ** 2 - a ** 2, 0)), W


def arm(shoulder, wrist, out, way, palm, upper, fore):
    """three places, as matrices, for the upper arm, forearm and hand. Z runs along each one.

    The hand points along way, and its X side is the palm. The arms fold about their X side."""
    S = Vector(shoulder); E, W = elbow(shoulder, wrist, out, upper, fore); fold = (E - S).cross(W - E)
    return [Matrix.Translation(p) @ f.to_4x4() for p, f in ((S, frame(E - S, fold)), (E, frame(W - E, fold)), (W, frame(way, palm)))]


def reach_for(rest, there):
    """turns for the upper arm, forearm and hand bones, to go from the arm() called rest to the one called there"""
    d = [(b.to_3x3() @ a.to_3x3().inverted()).to_quaternion() for a, b in zip(rest, there)]
    return [d[0], d[0].inverted() @ d[1], d[1].inverted() @ d[2]]


def rest_pose(r):
    for pb in r.pose.bones:
        pb.matrix_basis = K.I4


def pose(r, name, sec):
    """holds the model at one moment of a move, for a picture in Blender. pose(r, None, 0) lets go"""
    rest_pose(r); r.animation_data.action = bpy.data.actions[name] if name else None; bpy.context.scene.frame_set(round(sec * FPS))


def export(r, path):
    """saves the model and every move in one .glb, and its textures as .webp files beside it. It faces +Z in Godot"""
    pose(r, None, 0); body = r.children[0]
    for t in r.animation_data.nla_tracks:
        t.mute = False
    _pick([body, r], r)
    while body.data.color_attributes:
        body.data.color_attributes.remove(body.data.color_attributes[0])
    bpy.ops.export_scene.gltf(filepath=path, use_selection=True, export_animation_mode='NLA_TRACKS', export_tangents=True, export_optimize_animation_size=True, export_optimize_animation_keep_anim_armature=False)
    slim(path); print(f'saved {path}: {triangles(body)} triangles, {len(r.animation_data.nla_tracks)} moves')
