import bpy, math, random, sys, json, os, numpy as np
from mathutils import Vector, Matrix, Euler
from bpy_extras.object_utils import world_to_camera_view as wc
pi, tau = math.pi, math.tau; HERE = os.path.dirname(os.path.abspath(__file__))
A = dict(a.split('=') for a in sys.argv[1:] if '=' in a); MODE = A.get('mode', 'beauty'); W, H = int(A.get('w', 960)), int(A.get('h', 540)); SPP = int(A.get('spp', 24)); NAME = os.path.basename(sys.argv[0])[:-3]
FLAT = MODE in ('mask', 'uv', 'depth'); random.seed(7); np.random.seed(7); R = random.random; U = random.uniform; pick = random.choice
bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene; sc.render.engine = 'CYCLES'; col = sc.collection; vl = sc.view_layers[0]
TAG = {}; POS = {}; GROUPS = []; CUR = [None]
class G:   # everything that shines inside "with G(name)" becomes its own light layer
    def __init__(s, n): s.n = n
    def __enter__(s):
        if s.n not in GROUPS: GROUPS.append(s.n); vl.lightgroups.add(name=s.n)
        s.o = CUR[0]; CUR[0] = s.n
    def __exit__(s, *a): CUR[0] = s.o
def link(o, tag=None):
    col.objects.link(o)
    if CUR[0]: o.lightgroup = CUR[0]; o.visible_shadow = False   # flames and bulbs do not block their own light
    if tag: TAG.setdefault(tag, []).append(o)
    return o

# ---- shader expressions: ordinary arithmetic on node sockets ----
class X:
    def __init__(s, k, v): s.k, s.v = k, v
    def _(s, op, *a): return s.k.math(op, s, *a)
    def __add__(s, o): return s._('ADD', o)
    __radd__ = __add__
    def __mul__(s, o): return s._('MULTIPLY', o)
    __rmul__ = __mul__
    def __sub__(s, o): return s._('SUBTRACT', o)
    def __rsub__(s, o): return s.k.math('SUBTRACT', o, s)
    def __truediv__(s, o): return s._('DIVIDE', o)
    def __pow__(s, o): return s._('POWER', o)
    def __gt__(s, o): return s._('GREATER_THAN', o)
    def __lt__(s, o): return s._('LESS_THAN', o)
    def fract(s): return s._('FRACT')
    def floor(s): return s._('FLOOR')
    def abs(s): return s._('ABSOLUTE')
    def sin(s): return s._('SINE')
    def min(s, o): return s._('MINIMUM', o)
    def max(s, o): return s._('MAXIMUM', o)
class K:
    def __init__(s, name='m', tree=None):
        if tree: s.t = tree
        else: s.m = bpy.data.materials.new(name); s.m.use_nodes = True; s.t = s.m.node_tree
        s.t.nodes.clear(); s._tc = s._oi = None
    def put(s, x, a, v):
        if v is None: return
        if isinstance(v, X): v = v.v
        q = x.inputs[a]
        if isinstance(v, bpy.types.NodeSocket): s.t.links.new(v, q)
        elif isinstance(v, (tuple, list)) and len(v) == 3 and q.type == 'RGBA': q.default_value = (*v, 1)
        else: q.default_value = v
    def n(s, kind, i={}, **kw):
        x = s.t.nodes.new('ShaderNode' + kind)
        for a, v in kw.items(): setattr(x, a, v)
        for a, v in i.items(): s.put(x, a, v)
        return x
    def math(s, op, *a): return X(s, s.n('Math', dict(enumerate(a)), operation=op).outputs[0])
    @property
    def P(s): s._tc = s._tc or s.n('TexCoord'); return s._tc.outputs['Object']
    @property
    def N(s): s._tc = s._tc or s.n('TexCoord'); return s._tc.outputs['Normal']
    @property
    def UV(s): s._tc = s._tc or s.n('TexCoord'); return s._tc.outputs['UV']
    @property
    def GEN(s): s._tc = s._tc or s.n('TexCoord'); return s._tc.outputs['Generated']
    @property
    def W(s): return s.n('NewGeometry').outputs['Position']
    @property
    def rnd(s): s._oi = s._oi or s.n('ObjectInfo'); return X(s, s._oi.outputs['Random'])
    def sep(s, v): return [X(s, q) for q in s.n('SeparateXYZ', {0: v}).outputs]
    def vec(s, x=0., y=0., z=0.): return s.n('CombineXYZ', {0: x, 1: y, 2: z}).outputs[0]
    def map(s, v, scale=(1, 1, 1), loc=(0, 0, 0), rot=(0, 0, 0)): return s.n('Mapping', {0: v, 'Scale': scale, 'Location': loc, 'Rotation': rot}).outputs[0]
    def shift(s, v, w): return s.n('VectorMath', {0: v, 1: w}, operation='ADD').outputs[0]
    def noise(s, v, scale=1., detail=4., rough=.55, dist=0., out=0):
        q = s.n('TexNoise', {'Vector': v, 'Scale': scale, 'Detail': float(detail), 'Roughness': rough, 'Distortion': dist}).outputs[out]; return X(s, q) if out == 0 else q
    def cells(s, v, scale=1., feature='F1', out='Distance', rand=1.):
        q = s.n('TexVoronoi', {'Vector': v, 'Scale': scale, 'Randomness': rand}, feature=feature).outputs[out]; return X(s, q) if out == 'Distance' else q
    def hash(s, *a): return X(s, s.n('TexWhiteNoise', {0: s.vec(*a)}, noise_dimensions='3D').outputs[0])
    def step(s, x, a, b, lo=0., hi=1.): return X(s, s.n('MapRange', {0: x, 1: a, 2: b, 3: lo, 4: hi}, interpolation_type='SMOOTHSTEP').outputs[0])
    def mix(s, f, a, b, mode='MIX'): x = s.n('Mix', {0: f, 6: a, 7: b}, data_type='RGBA', blend_type=mode); return x.outputs[2]
    def ramp(s, f, *st):
        x = s.n('ValToRGB', {0: f}); e = x.color_ramp.elements
        while len(e) < len(st): e.new(.5)
        for q, (p, c) in zip(e, st): q.position = p; q.color = (*c, 1)
        return x.outputs[0]
    def rgb(s, c, k): return s.n('VectorMath', {0: c, 1: s.vec(k, k, k)}, operation='MULTIPLY').outputs[0]
    def bump(s, h, dist=.01, strength=1., n=None): return s.n('Bump', {'Height': h, 'Distance': dist, 'Strength': strength, **({'Normal': n} if n else {})}).outputs[0]
    def pbr(s, c, r=.6, **kw):
        names = dict(metal='Metallic', nrm='Normal', spec='Specular IOR Level', coat='Coat Weight', coatr='Coat Roughness', trans='Transmission Weight', ior='IOR', alpha='Alpha', sss='Subsurface Weight', sssr='Subsurface Radius', ssss='Subsurface Scale', sheen='Sheen Weight', sheenr='Sheen Roughness', sheent='Sheen Tint', em='Emission Color', ems='Emission Strength')
        return s.n('BsdfPrincipled', {'Base Color': c, 'Roughness': r, **{names[a]: v for a, v in kw.items()}}).outputs[0]
    def blend(s, f, a, b): return s.n('MixShader', {0: f, 1: a, 2: b}).outputs[0]
    def out(s, sh): s.t.links.new(sh, s.n('OutputMaterial').inputs[0]); return s.m
def plain(c, r=.6, **kw): k = K(); return k.out(k.pbr(c, r, **kw))
def glow(c, p, cam=True): k = K(); return k.out(k.n('Emission', {0: c, 1: float(p)}).outputs[0])
def leafy(c1, c2, tr=.45, r=.5, vein=None, zscale=None):   # thin living things: light also comes through them
    k = K(); f = k.rnd; q = k.mix(f, c1, c2)
    if zscale: q = k.mix(k.step(k.sep(k.P)[2], 0., zscale), tuple(a * .25 for a in c1), q)
    q = k.mix(k.noise(k.P, 40., 3) * .5, q, tuple(a * .55 for a in c1)); a = k.pbr(q, r, spec=.35); b = k.n('BsdfTranslucent', {0: k.mix(.25, q, (1., .95, .25), 'MULTIPLY')}).outputs[0]; return k.out(k.blend(tr, a, b))
def wood(c1=(.23, .12, .055), c2=(.09, .042, .018), scale=1., r=.55, axis=0, coat=0., wear=.0, bump=.0015):
    k = K(); s = [9., 9., 9.]; s[axis] = .55; p = k.shift(k.P, k.vec(k.rnd * 37., k.rnd * 91., k.rnd * 13.)); v = k.map(p, tuple(q * scale for q in s)); w = k.noise(v, 1.3, 6, .6, 1.6); g = k.noise(k.map(p, tuple((q * 14 if q > 1 else 1.2) * scale for q in s)), 1., 3, .7)
    c = k.mix(k.step(w, .30, .70), c1, c2); c = k.mix(g * .55, c, tuple(a * .45 for a in c2)); c = k.mix(k.rnd * .45, c, tuple(a * 1.5 for a in c1))
    if wear: c = k.mix(k.step(k.noise(p, 3. * scale, 6, .7), .5, .75) * wear, c, (.36, .33, .29))
    return k.out(k.pbr(c, k.step(g, .2, .8) * .22 + (r - .1), nrm=k.bump(g * .6 + w * .5, bump), coat=coat, coatr=.15))
def stone(c1=(.34, .31, .27), c2=(.17, .155, .14), scale=1., r=.85, bump=.02, moss=None, wet=0.):
    k = K(); p = k.shift(k.P, k.vec(k.rnd * 31., k.rnd * 17., k.rnd * 7.)); a = k.noise(p, 1.6 * scale, 9, .62, .3); b = k.noise(p, 19. * scale, 6, .7); c = k.mix(k.step(a, .32, .68), c1, c2); c = k.mix(k.rnd * .5, c, tuple(q * .6 for q in c1)); c = k.mix(k.step(b, .5, .8) * .5, c, tuple(q * .4 for q in c2))
    if moss: z = k.sep(k.n('NewGeometry').outputs['Normal'])[2]; c = k.mix(k.step(a + z * .25 + b * .2, .62, .86), c, moss)
    return k.out(k.pbr(c, k.step(a, .4, .6) * wet * -.6 + r, nrm=k.bump(a * 1.2 + b * .28, bump / scale)))
def metal(c=(.78, .53, .24), r=.24, dirt=.4, scale=30.): k = K(); n = k.noise(k.P, scale, 6, .65); return k.out(k.pbr(k.mix(k.step(n, .45, .8) * dirt, c, tuple(q * .28 for q in c)), n * .28 + r - .1, metal=1., nrm=k.bump(n, .0006)))
def glass(c=(1, 1, 1), r=0., ior=1.5): return plain(c, r, trans=1., ior=ior)

# ---- geometry ----
def mesh(name, v, f, mat, smooth=False, tag=None, loc=None, rot=None, uv=None, scale=None):
    me = bpy.data.meshes.new(name); me.from_pydata(v if isinstance(v, list) else v.tolist(), [], f if isinstance(f, list) else f.tolist())
    for m in (mat if isinstance(mat, (list, tuple)) else [mat]): me.materials.append(m)
    if uv is not None: l = me.uv_layers.new(); idx = np.zeros(len(me.loops), 'i4'); me.loops.foreach_get('vertex_index', idx); l.data.foreach_set('uv', np.asarray(uv, 'f4')[idx].ravel())
    if smooth: me.shade_smooth()
    o = bpy.data.objects.new(name, me)
    if loc is not None: o.location = loc
    if rot is not None: o.rotation_euler = rot
    if scale is not None: o.scale = (scale,) * 3 if isinstance(scale, (int, float)) else scale
    return link(o, tag)
def grid(P, mat, closed=False, smooth=True, **kw):   # P: rows x cols x 3
    P = np.asarray(P, 'f8'); a, b = P.shape[:2]; i = np.arange(a * b).reshape(a, b); j = np.roll(i, -1, 1) if closed else i[:, 1:]; q = i if closed else i[:, :-1]
    f = np.stack([q[:-1], j[:-1], j[1:], q[1:]], -1).reshape(-1, 4); u, v = np.meshgrid(np.linspace(0, 1, b), np.linspace(0, 1, a)); return mesh('g', P.reshape(-1, 3), f, mat, smooth, uv=np.stack([u, v], -1).reshape(-1, 2), **kw)
def lathe(prof, mat, loc=(0, 0, 0), seg=64, **kw):
    p = np.array(prof, 'f8'); a = np.arange(seg) / seg * tau; return grid(np.stack([p[:, :1] * np.cos(a), p[:, :1] * np.sin(a), np.repeat(p[:, 1:], seg, 1)], -1), mat, True, loc=loc, **kw)
def ball(loc, r, mat, n=14, seg=20, sz=1., **kw): return lathe([(r * math.sin(pi * i / n) + 1e-6, -r * sz * math.cos(pi * i / n)) for i in range(n + 1)], mat, loc, seg, **kw)
def box(x, y, z, w, d, h, mat, rot=0., taper=1., bevel=0., **kw):   # z = bottom
    a, b, t = w / 2, d / 2, taper; o = mesh('b', [(-a, -b, 0), (a, -b, 0), (a, b, 0), (-a, b, 0), (-a * t, -b * t, h), (a * t, -b * t, h), (a * t, b * t, h), (-a * t, b * t, h)], [(0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7), (4, 5, 6, 7), (3, 2, 1, 0)], mat, loc=(x, y, z), rot=rot if isinstance(rot, tuple) else (0, 0, rot), **kw)
    if bevel: m = o.modifiers.new('b', 'BEVEL'); m.width = bevel; m.segments = 3; m.limit_method = 'NONE'; o.data.shade_smooth()
    return o
def tube(pts, r, mat, seg=8, **kw):
    P = [Vector(p) for p in pts]; n = len(P); rs = r if isinstance(r, (list, tuple)) else [r] * n; rows = []; up = Vector((.13, .27, .95))
    for i, p in enumerate(P):
        d = (P[min(i + 1, n - 1)] - P[max(i - 1, 0)]).normalized(); a = d.cross(up); a = a.normalized() if a.length > 1e-4 else Vector((1, 0, 0)); b = a.cross(d).normalized(); up = -b if False else up; rows.append([tuple(p + (a * math.cos(t) + b * math.sin(t)) * rs[i]) for t in np.arange(seg) / seg * tau])
    return grid(rows, mat, True, **kw)
def sag(a, b, d, n=24): a, b = Vector(a), Vector(b); return [tuple(a.lerp(b, i / n) - Vector((0, 0, d * 4 * (i / n) * (1 - i / n)))) for i in range(n + 1)]
def copy(o, loc, rot=(0, 0, 0), s=1., tag=None): q = bpy.data.objects.new('i', o.data); q.location = loc; q.rotation_euler = rot; q.scale = (s,) * 3 if isinstance(s, (int, float)) else s; [q.modifiers.new(m.name, m.type) for m in []]; return link(q, tag)
def hide(*os_): [setattr(o, 'location', (0, -9999, -9999)) for o in os_]
def bake(o):   # apply modifiers so copies carry them
    d = bpy.context.evaluated_depsgraph_get(); me = bpy.data.meshes.new_from_object(o.evaluated_get(d)); o.modifiers.clear(); o.data = me; return o
def join(objs, tag=None):   # one mesh from several
    dg = bpy.context.evaluated_depsgraph_get(); V, F, M, mats, SM = [], [], [], [], []; bpy.context.view_layer.update()
    for o in objs:
        me = o.evaluated_get(dg).to_mesh(); b = len(V); mw = o.matrix_world; V += [tuple(mw @ v.co) for v in me.vertices]; mp = [mats.index(m) if m in mats else (mats.append(m) or len(mats) - 1) for m in o.data.materials]
        for p in me.polygons: F.append([b + i for i in p.vertices]); M.append(mp[p.material_index] if mp else 0); SM.append(p.use_smooth)
    for o in objs:
        for l in TAG.values():
            if o in l: l.remove(o)
        bpy.data.objects.remove(o)
    o = mesh('j', V, F, mats, tag=tag); o.data.polygons.foreach_set('material_index', M); o.data.polygons.foreach_set('use_smooth', SM); return o
def fbm(x, y, o=5, seed=0, g=.5):   # value noise for terrain
    x, y = np.asarray(x, 'f8') + seed * 17.3, np.asarray(y, 'f8') - seed * 9.1; s = 0.; a = 1.; t = 0.
    for i in range(o):
        xi, yi = np.floor(x), np.floor(y); fx, fy = x - xi, y - yi; fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy); h = lambda p, q: np.modf(np.abs(np.sin(p * 127.1 + q * 311.7) * 43758.5453))[0]
        s = s + a * ((h(xi, yi) * (1 - fx) + h(xi + 1, yi) * fx) * (1 - fy) + (h(xi, yi + 1) * (1 - fx) + h(xi + 1, yi + 1) * fx) * fy); t += a; a *= g; x, y = x * 2.03 + 5.1, y * 2.03 + 1.7
    return s / t
def terrain(fn, x0, x1, y0, y1, nx, ny, mat, power=1., **kw):
    x = np.linspace(x0, x1, nx); y = y0 + (y1 - y0) * np.linspace(0, 1, ny) ** power; X_, Y_ = np.meshgrid(x, y); return grid(np.stack([X_, Y_, fn(X_, Y_)], -1)[::1], mat, **kw)
def blades(n, spread, h, w, mat, lean=.5, seg=4):   # a tuft of grass
    V, F = [], []
    for _ in range(n):
        a = U(0, tau); r = spread * math.sqrt(R()); x, y = r * math.cos(a), r * math.sin(a); d = U(0, tau); l = U(.2, 1) * lean; hh = h * U(.5, 1.1); b = len(V); nx, ny = -math.sin(d), math.cos(d)
        for i in range(seg + 1): t = i / seg; k = w * (1 - t ** 1.6) + 1e-5; q = l * hh * t * t; z = hh * t * (1 - .25 * l * t); V += [(x + math.cos(d) * q + nx * k, y + math.sin(d) * q + ny * k, z), (x + math.cos(d) * q - nx * k, y + math.sin(d) * q - ny * k, z)]
        F += [(b + 2 * i, b + 2 * i + 1, b + 2 * i + 3, b + 2 * i + 2) for i in range(seg)]
    return mesh('grass', V, F, mat, True)
def scatter(protos, pts, s=(.8, 1.2), tilt=.12, ground=None, tag=None):
    for x, y in pts: copy(pick(protos), (x, y, float(ground(x, y)) if ground else 0), (U(-tilt, tilt), U(-tilt, tilt), U(0, tau)), U(*s), tag)
def fir(h, mat, trunk, snow=None, n=None, dens=1., droop=.35):   # a fir made of needle-covered boughs
    V, F, M = [], [], []; n = n or int(h * 9 * dens)
    for i in range(n):
        t = (i / n) ** .85; z = h * (.06 + .93 * t); L = h * .24 * (1 - t) ** .8 * U(.75, 1.12) + .06; k = max(4, int(9 * (1 - t) + 4)); ph = U(0, tau)
        for j in range(k):
            a = ph + j / k * tau + U(-.2, .2); ca, sa = math.cos(a), math.sin(a); m = 7
            for q in range(m):
                u = (q + .5) / m; r = L * u; zz = z - droop * L * u + L * .16 * u * u; wd = L * .30 * (1 - u * .72) * U(.8, 1.2)
                for sd in (-1, 1):
                    b = len(V); tx, ty = -sa * sd, ca * sd; V += [(ca * r, sa * r, zz), (ca * (r + L * .09), sa * (r + L * .09), zz), (ca * (r + L * .20) + tx * wd, sa * (r + L * .20) + ty * wd, zz - wd * U(.15, .5)), (ca * (r + L * .08) + tx * wd * .9, sa * (r + L * .08) + ty * wd * .9, zz - wd * U(.25, .6))]; F.append((b, b + 1, b + 2, b + 3)); M.append(1 if snow and R() < .8 - .25 * (sd * ca < 0) else 0)
    b = len(V); V += [(h * .018 * math.cos(q / 7 * tau) * (1 - e * .95), h * .018 * math.sin(q / 7 * tau) * (1 - e * .95), e * h) for e in (0, 1) for q in range(7)]; F += [(b + q, b + (q + 1) % 7, b + 7 + (q + 1) % 7, b + 7 + q) for q in range(7)]; M += [2] * 7
    o = mesh('fir', V, F, [mat, snow or mat, trunk], False); o.data.polygons.foreach_set('material_index', M); return o
def petal_flower(n, r, h, mat, open_=(4, 66), wid=1.0, curl=.5, rows=9, cols=9, tag=None, power=1.25):   # roses, tulips, marigolds
    rows_, V, F = [], [], []
    for i in range(n):
        t = i / max(1, n - 1); ph = i * 2.39996 + U(-.1, .1); til = math.radians(open_[0] + (open_[1] - open_[0]) * t ** power) + U(-.05, .05); r0 = r * (.05 + .20 * t); hh = h * (.72 + .28 * math.sin(pi * min(1, t * .8 + .25))) * U(.95, 1.05); ww = r * (.42 + .62 * t) * wid; b = len(V); s1, s2 = U(0, 9), U(0, 9)
        for a in range(rows):
            v = a / (rows - 1); w = ww * (math.sin(pi * (v * .62 + .10)) ** .8) * (1 if v < .85 else 1 - (v - .85) * 1.7); th = til * (.35 + .65 * v); rad = r0 + hh * v * math.sin(th); z = hh * v * math.cos(th) - curl * hh * max(0, v - .72) ** 2 * (2.2 * t); rad += curl * hh * max(0, v - .66) ** 2 * 2.6 * t
            for c in range(cols):
                u = c / (cols - 1) * 2 - 1; cup = (1 - t * .55) * .8; x = u * w; wrap = min(1.25, abs(x) / max(rad, r * .13)) * (1 if x > 0 else -1); q = rad * (1 - .0) ; wob = .012 * r * 6 * (math.sin(u * 4 + s1 + v * 3) * v * t * .5); an = wrap * cup; X0 = (q + wob) * math.cos(an) + (1 - cup) * 0; Y0 = (q + wob) * math.sin(an) + x * (1 - cup); zz = z - abs(u) ** 2 * hh * .10 * v + wob * .8
                V.append((X0 * math.cos(ph) - Y0 * math.sin(ph), X0 * math.sin(ph) + Y0 * math.cos(ph), zz))
        F += [(b + a * cols + c, b + a * cols + c + 1, b + (a + 1) * cols + c + 1, b + (a + 1) * cols + c) for a in range(rows - 1) for c in range(cols - 1)]
    return mesh('flower', V, F, mat, True, tag)

# ---- light, sky, camera ----
def light(kind, loc, power, c=(1, 1, 1), size=.1, to=None, spot=None, sy=None, glossy=True, cam=False, blend=.6):
    l = bpy.data.lights.new('l', kind); l.energy = power; l.color = c; o = bpy.data.objects.new('l', l); o.location = loc
    if kind == 'AREA': l.size = size; l.shape = 'RECTANGLE' if sy else 'DISK'; l.size_y = sy or size
    elif kind == 'SUN': l.angle = size
    else: l.shadow_soft_size = size
    if spot: l.spot_size = spot; l.spot_blend = blend
    if to is not None: o.rotation_mode = 'QUATERNION'; o.rotation_quaternion = (Vector(to) - Vector(loc)).to_track_quat('-Z', 'Y')
    o.visible_glossy = glossy; o.visible_camera = cam; return link(o)
def world(fn, group='sky'):
    w = bpy.data.worlds.new('w'); sc.world = w; w.use_nodes = True; k = K(tree=w.node_tree); c, s = fn(k); k.t.links.new(k.n('Background', {0: c, 1: s}).outputs[0], k.n('OutputWorld').inputs[0])
    if group:
        with G(group): w.lightgroup = group
    w.mist_settings.start = 0; w.mist_settings.depth = 1000; return w
def hdri(k, name, rot=0.): im = bpy.data.images.load(f'{HERE}/hdri/{name}.exr'); x = k.n('TexEnvironment', {0: k.map(k.GEN, rot=(0, 0, rot))}); x.image = im; return x.outputs[0]
def clouds(k, base, sun, cover=.5, scale=1., lit=(1, .96, .9), dark=(.36, .40, .48), soft=.16, seed=0., amount=1.):   # billowing clouds lit from the sun's side
    x, y, z = k.sep(k.GEN); q = z.max(.0) + .11; p = k.vec(x / q * scale + seed, y / q * scale, seed); d1 = k.noise(p, 1.1, 9, .56, .25); sx, sy = sun; p2 = k.vec(x / q * scale + seed + sx * .10, y / q * scale + sy * .10, seed); d2 = k.noise(p2, 1.1, 6, .56, .25)
    a = k.step(d1, cover, cover + soft) * k.step(z, .0, .10) * amount; sh = k.step((d1 - d2) * 1.0 + .5 - (d1 - cover) * .55, .36, .60); return k.mix(a, base, k.mix(sh, dark, lit)), a
def camera(loc, to, lens=35., fstop=None, focus=None, shift=(0, 0)):
    c = bpy.data.cameras.new('c'); o = bpy.data.objects.new('c', c); col.objects.link(o); sc.camera = o; o.location = loc; o.rotation_mode = 'QUATERNION'; o.rotation_quaternion = (Vector(to) - Vector(loc)).to_track_quat('-Z', 'Y'); c.lens = lens; c.clip_end = 20000; c.clip_start = .01; c.shift_x, c.shift_y = shift
    if fstop: c.dof.use_dof = True; c.dof.aperture_fstop = fstop; c.dof.focus_distance = focus
    return o
def mark(name, *p): POS[name] = [tuple(Vector(q)) for q in p]
def finish(masks=None, bounces=8, clamp=8., mist=None, caustics=False):   # masks: tag -> colour
    bpy.context.view_layer.update(); cam = sc.camera; sc.render.resolution_x, sc.render.resolution_y = W, H
    d = {n: [[round(v.x, 5), round(1 - v.y, 5), round(v.z, 4)] for v in (wc(sc, cam, Vector(q)) for q in ps)] for n, ps in POS.items()}; m = cam.matrix_world; c = cam.data; d['_cam'] = dict(pos=list(cam.location), x=list(m.col[0][:3]), y=list(m.col[1][:3]), z=list(m.col[2][:3]), f=c.lens / 36, sx=c.shift_x, sy=c.shift_y); MODE in ('beauty', 'mask', 'json') and json.dump(d, open(f'{HERE}/{NAME}.json', 'w'))
    if MODE == 'json': print('DONE json'); sys.exit(0)
    if MODE in ('uv', 'depth'): sc.camera.data.dof.use_dof = False
    if MODE == 'depth': far = float(masks.get('far', 4.)) if masks else 4.; masks = {'sky': (1, 1, 1)}
    if FLAT:
        def flat(q): k = K(); return k.out(k.n('Emission', {0: q, 1: 1.}).outputs[0])
        mats = {t: q if isinstance(q, bpy.types.Material) else flat(q) for t, q in (masks or {}).items()}; blk = flat((0, 0, 0)) if MODE != 'depth' else (lambda k: k.out(k.n('Emission', {0: k.n('CombineColor', {i: X(k, k.n('CameraData').outputs['View Z Depth']) * (1 / far) for i in range(3)}).outputs[0], 1: 1.}).outputs[0]))(K()); inv = {o.name: t for t, os_ in TAG.items() for o in os_ if t in mats}
        for o in col.objects:
            if o.type == 'MESH':
                if o.data.users > 1 and o.name in inv: o.data = o.data.copy()   # only tagged ones need a copy of their own
                o.data.materials.clear(); o.data.materials.append(mats.get(inv.get(o.name), blk)); o.data.polygons.foreach_set('material_index', [0] * len(o.data.polygons))
            elif o.type == 'LIGHT': o.data.energy = 0
        world(lambda k: ((masks or {}).get('sky', (0, 0, 0)), 1.), 'm')
    sc.render.engine = 'CYCLES'; cy = sc.cycles; cy.samples = SPP; cy.use_adaptive_sampling = True; cy.adaptive_threshold = .015; cy.use_denoising = False; cy.max_bounces = bounces; cy.transmission_bounces = bounces; cy.transparent_max_bounces = 16; cy.sample_clamp_indirect = clamp; cy.caustics_reflective = cy.caustics_refractive = caustics
    if not FLAT: vl.cycles.denoising_store_passes = True; vl.use_pass_mist = True; w = sc.world; w.mist_settings.start, w.mist_settings.depth = mist or (0, 100)
    sc.view_settings.view_transform = 'Raw' if FLAT else 'Standard'; f = sc.render.image_settings
    try: f.media_type = 'MULTI_LAYER_IMAGE'
    except Exception: pass
    f.file_format = 'OPEN_EXR_MULTILAYER'; f.color_depth = '16'; sc.render.filepath = f'{HERE}/out/{NAME}_{MODE}.exr'; bpy.ops.render.render(write_still=True); print('DONE', NAME, MODE, flush=True)
