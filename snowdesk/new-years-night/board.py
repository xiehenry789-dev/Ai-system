import bpy, math, random, sys
from mathutils import Vector
mode, out, W, H, SPP = sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4]), int(sys.argv[5])
random.seed(27); R = random.random; U = random.uniform
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene; col = sc.collection
FLASH = mode == 'flash'; MASK = mode == 'mask'; LIT = 0 if FLASH else 1
CAMZ = 34.0

class N:   # tiny helper for shader graphs
    def __init__(s, name):
        s.m = bpy.data.materials.new(name); s.m.use_nodes = True; s.t = s.m.node_tree; s.t.nodes.clear()
    def n(s, k, **kw):
        x = s.t.nodes.new(k); ins = kw.pop('i', {})
        for a, v in kw.items(): setattr(x, a, v)
        for a, v in ins.items(): s.set(x, a, v)
        return x
    def set(s, x, a, v):
        q = x.inputs[a]
        if isinstance(v, bpy.types.NodeSocket): s.t.links.new(v, q)
        else: q.default_value = v
    def math(s, op, a, b=0.0, c=None):
        x = s.n('ShaderNodeMath', operation=op); s.set(x, 0, a); s.set(x, 1, b)
        if c is not None: s.set(x, 2, c)
        return x.outputs[0]
    def out(s, sh): s.t.links.new(sh, s.n('ShaderNodeOutputMaterial').inputs[0]); return s.m

def simple(name, color, rough=.6, metal=0., emit=None, power=0., spec=.5, coat=0.):
    k = N(name); b = k.n('ShaderNodeBsdfPrincipled', i={'Base Color': (*color, 1), 'Roughness': rough, 'Metallic': metal, 'Coat Weight': coat})
    if emit: k.set(b, 'Emission Color', (*emit, 1)); k.set(b, 'Emission Strength', power * LIT)
    return k.out(b.outputs[0])

def facade(name, wu, wv, dens, band, base, rough, t0, t1, power, gapu, gapv, metal=0.):
    k = N(name); tc = k.n('ShaderNodeTexCoord'); oi = k.n('ShaderNodeObjectInfo').outputs['Random']
    p = k.n('ShaderNodeSeparateXYZ', i={0: tc.outputs['Object']}).outputs; nn = k.n('ShaderNodeSeparateXYZ', i={0: tc.outputs['Normal']}).outputs
    side = k.math('GREATER_THAN', k.math('ABSOLUTE', nn[0]), .5); top = k.math('GREATER_THAN', k.math('ABSOLUTE', nn[2]), .5)
    u = k.math('ADD', k.math('MULTIPLY', p[1], side), k.math('MULTIPLY', p[0], k.math('SUBTRACT', 1., side)))
    u = k.math('ADD', k.math('DIVIDE', u, wu), 500.); v = k.math('ADD', k.math('DIVIDE', p[2], wv), .001)
    cu, cv = k.math('FLOOR', u), k.math('FLOOR', v); fu, fv = k.math('FRACT', u), k.math('FRACT', v); seed = k.math('ADD', k.math('MULTIPLY', oi, 977.), k.math('MULTIPLY', side, 31.))
    def hsh(a, b, c): return k.n('ShaderNodeTexWhiteNoise', noise_dimensions='3D', i={'Vector': k.n('ShaderNodeCombineXYZ', i={0: a, 1: b, 2: c}).outputs[0]}).outputs
    h = hsh(cu, cv, seed); h2 = hsh(cu, cv, k.math('ADD', seed, 7.3)); fl = hsh(cv, 3.7, seed)['Value']; grp = hsh(k.math('FLOOR', k.math('DIVIDE', u, 4.)), cv, k.math('ADD', seed, 3.1))['Value']
    d = k.math('MULTIPLY', dens * .82, k.math('ADD', .35, k.math('MULTIPLY', oi, 1.1)))
    d = k.math('ADD', d, k.math('MULTIPLY', k.math('GREATER_THAN', fl, 1 - band), .55)); d = k.math('MULTIPLY', d, k.math('ADD', .25, k.math('MULTIPLY', grp, 1.5)))
    on = k.math('LESS_THAN', h['Value'], d)
    m = k.math('MULTIPLY', k.math('MULTIPLY', k.math('GREATER_THAN', fu, gapu), k.math('LESS_THAN', fu, 1 - gapu)), k.math('MULTIPLY', k.math('GREATER_THAN', fv, gapv), k.math('LESS_THAN', fv, .93)))
    m = k.math('MULTIPLY', m, k.math('SUBTRACT', 1., top)); lum = k.math('ADD', .12, k.math('POWER', h2['Value'], 4.2))
    grad = k.math('ADD', .55, k.math('MULTIPLY', fv, .75))      # brighter near the ceiling, like real rooms
    temp = k.math('ADD', t0, k.math('MULTIPLY', hsh(cv, cu, k.math('ADD', seed, 1.9))['Value'], t1 - t0)); bb = k.n('ShaderNodeBlackbody', i={0: temp}).outputs[0]
    e = k.math('MULTIPLY', k.math('MULTIPLY', k.math('MULTIPLY', on, m), k.math('MULTIPLY', lum, grad)), power * .42 * LIT)
    bc = k.n('ShaderNodeMix', data_type='RGBA'); k.set(bc, 0, m); k.set(bc, 6, (*base, 1)); k.set(bc, 7, (.012, .014, .018, 1))
    rr = k.math('SUBTRACT', rough, k.math('MULTIPLY', m, rough - .12))
    return k.out(k.n('ShaderNodeBsdfPrincipled', i={'Base Color': bc.outputs[2], 'Roughness': rr, 'Metallic': metal, 'Emission Color': bb, 'Emission Strength': e}).outputs[0])

FAC = [facade('flat', 3.1, 3.2, .34, .02, (.10, .085, .07), .8, 2500, 3700, 7, .24, .30), facade('brick', 2.7, 3.5, .26, .03, (.075, .05, .042), .85, 2450, 3400, 7, .28, .32),
       facade('office', 1.55, 3.9, .22, .22, (.06, .065, .07), .5, 3300, 5200, 5, .07, .30), facade('glass', 1.5, 4.0, .15, .14, (.03, .036, .045), .22, 3000, 4800, 5, .04, .22, .3), facade('stone', 2.4, 3.7, .30, .08, (.16, .14, .115), .8, 2700, 3900, 6, .26, .28)]
OBJ = {'water': [], 'fg': []}
def mesh(name, v, f, mat, smooth=False, tag=None):
    me = bpy.data.meshes.new(name); me.from_pydata(v, [], f); me.materials.append(mat); o = bpy.data.objects.new(name, me); col.objects.link(o)
    if smooth: me.shade_smooth()
    if tag: OBJ[tag].append(o)
    return o
def box(x, y, z, w, d, h, mat, rot=0., name='b', taper=1., tag=None):
    a, b = w / 2, d / 2; t = taper; v = [(-a, -b, 0), (a, -b, 0), (a, b, 0), (-a, b, 0), (-a * t, -b * t, h), (a * t, -b * t, h), (a * t, b * t, h), (-a * t, b * t, h)]
    o = mesh(name, v, [(0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7), (4, 5, 6, 7), (3, 2, 1, 0)], mat, tag=tag); o.location = (x, y, z); o.rotation_euler[2] = rot; return o
def lathe(name, prof, mat, x, y, z, seg=96, tag=None):
    v = [(r * math.cos(2 * math.pi * i / seg), r * math.sin(2 * math.pi * i / seg), h) for r, h in prof for i in range(seg)]; f = [(j * seg + i, j * seg + (i + 1) % seg, (j + 1) * seg + (i + 1) % seg, (j + 1) * seg + i) for j in range(len(prof) - 1) for i in range(seg)]
    o = mesh(name, v, f, mat, True, tag); o.location = (x, y, z); return o
def ball(x, y, z, r, mat, n=12):
    return lathe('ball', [(r * math.sin(math.pi * i / n) + 1e-5, -r * math.cos(math.pi * i / n)) for i in range(n + 1)], mat, x, y, z, 14)
def rod(a, b, r, mat):
    a, b = Vector(a), Vector(b); d = b - a; o = lathe('rod', [(r, 0), (r, d.length)], mat, *a, seg=8); o.rotation_mode = 'QUATERNION'; o.rotation_quaternion = d.to_track_quat('Z', 'Y'); return o

roof = simple('roof', (.05, .05, .055), .9); red = simple('red', (.02, 0, 0), emit=(1, .04, .02), power=26); spire = simple('spire', (.25, .26, .28), .4, .8)
sodium = simple('sodium', (0, 0, 0), emit=(1, .52, .18), power=46); white = simple('lampw', (0, 0, 0), emit=(1, .82, .62), power=40); crownW = simple('crownw', (0, 0, 0), emit=(1, .8, .55), power=3.2); crownC = simple('crownc', (0, 0, 0), emit=(.75, .87, 1), power=2.6); quay = simple('quay', (.09, .08, .075), .8); land = simple('land', (.03, .03, .03), .95)

# --- the far shore ---
SH = 860
box(0, SH + 900, 0, 5200, 1800, 3.2, land); box(0, SH - 2, 0, 5200, 8, 4.2, quay)
def tower(x, y, w, d, h, st, rot, crown=None):
    m = FAC[st]; z = 3
    if h > 105 and R() < .7:
        cuts = sorted([U(.42, .66), U(.7, .9)]); hs = [cuts[0] * h, (cuts[1] - cuts[0]) * h, (1 - cuts[1]) * h]; k = 1.
        for q in hs: box(x, y, z, w * k, d * k, q, m, rot); z += q; k *= U(.68, .86)
        w *= k; d *= k
    else: box(x, y, z, w, d, h, m, rot); z += h
    if crown: box(x, y, z - .2, w * .9, d * .9, 2.6, crown, rot); z += 2.4
    box(x, y, z, w * .55, d * .55, U(3, 8), roof, rot); 
    for _ in range(3): box(x + U(-.3, .3) * w, y + U(-.3, .3) * d, z, U(2, 5), U(2, 5), U(1.5, 4), roof, rot)
    if h > 150: s = U(18, 46); rod((x, y, z), (x, y, z + s), .7, spire); ball(x, y, z + s, 1.0, red)
    elif h > 95 and R() < .5: ball(x + w * .2, y - d * .2, z + 8, .8, red)
def env(x):   # height of the skyline from left to right: two clusters with a gap for the tower
    return 38 + 175 * math.exp(-((x + 235) / 135) ** 2) + 120 * math.exp(-((x - 60) / 110) ** 2) + 95 * math.exp(-((x - 480) / 120) ** 2)
for row, (y, sc_, dens) in enumerate([(SH + 32, .42, 1.), (SH + 85, .8, 1.), (SH + 150, 1.08, .95), (SH + 240, 1.22, .9), (SH + 380, 1.25, .9)]):
    x = -900 - row * 60
    while x < 900 + row * 60:
        w = U(18, 40) if row else U(15, 34); h = env(x + w / 2) * sc_ * U(.5, 1.12) if row else U(14, 38)
        if R() < dens: tower(x + w / 2, y + U(-9, 9), w * .94, U(18, 36), max(12, h), random.choice([0, 1, 4, 0, 1]) if h < 70 else random.choice([2, 3, 3, 0, 4, 2]), U(-.12, .12), (random.choice([crownW, crownC, crownW]) if h > 110 and R() < .4 else None))
        x += w + (U(0, 7) if row else U(1, 12))
for i in range(-90, 91):          # promenade lamps
    x = i * 9.5 + U(-.6, .6); rod((x, SH - 1, 4), (x, SH - 1, 9.4), .09, roof); ball(x, SH - 1, 9.6, .42, sodium if i % 9 else white, 8)
for _ in range(210): ball(U(-900, 900), SH + U(8, 26), U(4.5, 9), U(.14, .3), random.choice([sodium, white, white]), 6)

# --- a suspension bridge going off to the left ---
steel = simple('steel', (.16, .17, .19), .55, .4); bulbs = simple('bulbs', (0, 0, 0), emit=(1, .86, .68), power=42)
P0, P1 = Vector((-640, 560, 0)), Vector((-300, 1010, 0)); L = (P1 - P0).length; D = (P1 - P0) / L
def bp(s, z, o=0.): q = P0 + D * s; return (q.x + D.y * o, q.y - D.x * o, z)
for a in range(0, int(L) + 160, 8):
    q = bp(a - 80 + 4, 27); b = box(*q, 8.05, 16, 1.6, steel, math.atan2(D.y, D.x)); 
    if a % 24 == 0: ball(*bp(a - 80, 34, 7), .4, sodium, 7)
T0, T1, HT = L * .16, L * .80, 92
for s in (T0, T1):
    for o in (-7.5, 7.5): box(*bp(s, 0, o), 5, 4, HT, steel, math.atan2(D.y, D.x), taper=.72)
    for z in (20, 46, 70, 87): box(*bp(s, z), 3.4, 15, 3.4, steel, math.atan2(D.y, D.x))
    ball(*bp(s, HT + 2), 1., red)
def cable(s):
    if s < T0: return HT - (T0 - s) / T0 * 58 if T0 else HT
    if s > T1: return HT - (s - T1) / (L - T1) * 58
    q = (s - T0) / (T1 - T0) * 2 - 1; return 33 + (HT - 33) * q * q
s = 0.
while s < L - 5:
    for o in (-7.5, 7.5): rod(bp(s, cable(s), o), bp(s + 5, cable(s + 5), o), .33, steel)
    ball(*bp(s, cable(s) + .4, 7.5), .3, bulbs, 6)
    if int(s / 5) % 2 == 0: rod(bp(s, 28, 7.5), bp(s, cable(s), 7.5), .08, steel)
    s += 5

# --- the clock tower, on a stone pier of its own ---
stone = N('stone2'); nz = stone.n('ShaderNodeTexNoise', i={'Scale': .7, 'Detail': 8.}); br = stone.n('ShaderNodeTexBrick', i={'Vector': stone.n('ShaderNodeTexCoord').outputs['Object'], 'Scale': .55, 'Color1': (.40, .33, .25, 1), 'Color2': (.31, .25, .19, 1), 'Mortar': (.17, .14, .11, 1), 'Mortar Size': .012})
rmp = stone.n('ShaderNodeMix', data_type='RGBA', blend_type='MULTIPLY'); stone.set(rmp, 0, .55); stone.set(rmp, 6, br.outputs[0]); stone.set(rmp, 7, nz.outputs[0]); stone = stone.out(stone.n('ShaderNodeBsdfPrincipled', i={'Base Color': rmp.outputs[2], 'Roughness': .85}).outputs[0])
copper = simple('copper', (.10, .15, .14), .55, .5); gold = simple('gold', (.75, .5, .2), .3, 1.); dark = simple('dark', (.012, .012, .012), .5); glowin = simple('glowin', (0, 0, 0), emit=(1, .66, .34), power=5)
CX, CY, FZ, FR = 128, 430, 84, 7.4
box(CX, CY + 6, 0, 92, 46, 5, quay); box(CX, CY + 6, 5, 34, 32, 4.5, stone)
box(CX, CY, 9.5, 17, 17, 64, stone)
for sx in (-1, 1):
    for sy in (-1, 1): box(CX + sx * 8.2, CY + sy * 8.2, 9.5, 3.6, 3.6, 87, stone); box(CX + sx * 8.2, CY + sy * 8.2, 96.5, 3.4, 3.4, 9, copper, taper=.02); 
for i in range(5): box(CX - 4.8 + i * 2.4, CY - 8.6, 12, .8, .9, 58, stone)
for i in range(4):
    for z in range(6): box(CX - 3.6 + i * 2.4, CY - 8.53, 17 + z * 8.6, .85, .1, 4.4, glowin if (i * 7 + z * 5) % 3 else dark)
for z, e in ((38, 1.), (72.6, 1.8), (95.2, 2.2)): box(CX, CY, z, 18 + e, 18 + e, 1.5, stone)
box(CX, CY, 74, 18, 18, 21.5, stone); box(CX, CY, 96.7, 15, 15, 9.5, stone)
for i in range(5): box(CX - 5.2 + i * 2.6, CY - 7.55, 97.8, 1.5, .12, 6.8, glowin)
box(CX, CY, 106.2, 16.6, 16.6, 1.1, stone); box(CX, CY, 107.3, 15.6, 15.6, 25, copper, taper=.05); rod((CX, CY, 131), (CX, CY, 142), .28, gold); ball(CX, CY, 137, .9, gold); ball(CX, CY, 142, .55, red)
dial = N('dial'); dd = dial.n('ShaderNodeVectorMath', operation='LENGTH', i={0: dial.n('ShaderNodeTexCoord').outputs['Object']}).outputs['Value']; dial = dial.out(dial.n('ShaderNodeEmission', i={0: (1, .90, .70, 1), 1: dial.math('MULTIPLY', dial.math('SUBTRACT', 1.12, dial.math('MULTIPLY', dd, .055)), 0.62 * LIT)}).outputs[0]) if not FLASH else simple('dialf', (.8, .76, .66), .5)
def disc(r, y, mat, r0=0., seg=96):
    v = [(r0 * math.cos(2 * math.pi * i / seg), 0, r0 * math.sin(2 * math.pi * i / seg)) for i in range(seg)] + [(r * math.cos(2 * math.pi * i / seg), 0, r * math.sin(2 * math.pi * i / seg)) for i in range(seg)]; o = mesh('disc', v, [(i, (i + 1) % seg, seg + (i + 1) % seg, seg + i) for i in range(seg)], mat); o.location = (CX, y, FZ); return o
yf = CY - 9.05; disc(FR, yf, dial); disc(FR + .9, yf - .25, gold, FR); disc(FR * .99, yf - .06, dark, FR * .955); disc(FR * .74, yf - .06, dark, FR * .725)
for i in range(60):
    a = i * math.pi / 30; big = i % 5 == 0; r0, r1, w = (.75, .945, .034) if big else (.90, .945, .011); c, s_ = math.sin(a), math.cos(a); q = [(r0, -w), (r1, -w), (r1, w), (r0, w)]
    o = mesh('tick', [((r * c + t * s_) * FR, 0, (r * s_ - t * c) * FR) for r, t in q], [(0, 1, 2, 3)], dark); o.location = (CX, yf - .08, FZ)

def light(kind, loc, power, color, size=1., tgt=None, spot=None, glossy=True):
    l = bpy.data.lights.new('l', kind); l.energy = power; l.color = color; o = bpy.data.objects.new('l', l); col.objects.link(o); o.location = loc
    if kind == 'AREA': l.size = size
    else: l.shadow_soft_size = size
    if spot: l.spot_size = spot; l.spot_blend = .9
    if tgt: o.rotation_mode = 'QUATERNION'; o.rotation_quaternion = (Vector(tgt) - Vector(loc)).to_track_quat('-Z', 'Y')
    o.visible_glossy = glossy; o.visible_camera = False; return o
if not FLASH:
    for sx in (-1, 0, 1): light('SPOT', (CX + sx * 15, CY - 30, 6), 210000, (1, .72, .42), 1., (CX + sx * 4, CY - 8, 66), .85, False)
    for sx in (-1, 1): light('SPOT', (CX + sx * 9, CY - 13, 74), 26000, (1, .78, .5), .4, (CX + sx * 2, CY - 6, 110), 1.2, False)
    for i in range(-4, 5): ball(CX + i * 10.5, CY - 16.5, 9.2, .32, sodium, 8); rod((CX + i * 10.5, CY - 16.5, 5), (CX + i * 10.5, CY - 16.5, 9), .07, roof)

# --- water ---
k = N('water'); tc = k.n('ShaderNodeTexCoord').outputs['Object']; mp = k.n('ShaderNodeMapping', i={0: tc, 'Scale': (.55, 1., 1.)}).outputs[0]
a = k.n('ShaderNodeTexNoise', i={'Vector': mp, 'Scale': .16, 'Detail': 5., 'Roughness': .62}).outputs[0]; b = k.n('ShaderNodeTexNoise', i={'Vector': mp, 'Scale': .9, 'Detail': 4., 'Roughness': .6}).outputs[0]
hgt = k.math('ADD', k.math('MULTIPLY', a, 1.5), k.math('MULTIPLY', b, .30)); bump = k.n('ShaderNodeBump', i={'Strength': .34, 'Distance': 1., 'Height': hgt}).outputs[0]
wat = k.out(k.n('ShaderNodeBsdfPrincipled', i={'Base Color': (.004, .008, .012, 1), 'Roughness': .06, 'IOR': 1.333, 'Normal': bump}).outputs[0]); mesh('water', [(-3000, 5, 0), (3000, 5, 0), (3000, SH, 0), (-3000, SH, 0)], [(0, 1, 2, 3)], wat, tag='water')
hull = simple('hull', (.035, .04, .05), .5)
for x, y, s in ((-95, 520, 1.), (40, 640, 1.2), (265, 610, 1.), (-205, 380, .8)):
    box(x, y, .2, 22 * s, 5, 2.2, hull); box(x + 1, y, 2.4, 13 * s, 4, 1.7, hull); box(x + 1, y - .2, 3, 11 * s, 4, .6, glowin); ball(x - 9 * s, y, 6.5, .3, white, 6)
    for i in range(7): ball(x - 9 * s + i * 3 * s, y - 2.7, 3.2, .16, white, 6)

# --- the ledge, the bottle and two flutes ---
k = N('granite'); tc = k.n('ShaderNodeTexCoord').outputs['Object']; n1 = k.n('ShaderNodeTexNoise', i={'Vector': tc, 'Scale': 190., 'Detail': 6., 'Roughness': .8}).outputs[0]; n2 = k.n('ShaderNodeTexNoise', i={'Vector': tc, 'Scale': 7., 'Detail': 5.}).outputs[0]
cr = k.n('ShaderNodeValToRGB', i={0: n1}); cr.color_ramp.elements[0].position = .42; cr.color_ramp.elements[0].color = (.008, .008, .010, 1); cr.color_ramp.elements[1].position = .72; cr.color_ramp.elements[1].color = (.09, .09, .095, 1)
wet = k.n('ShaderNodeMapRange', i={0: n2, 1: .42, 2: .6, 3: .04, 4: .26}).outputs[0]; granite = k.out(k.n('ShaderNodeBsdfPrincipled', i={'Base Color': cr.outputs[0], 'Roughness': wet, 'Coat Weight': .6, 'Coat Roughness': .03}).outputs[0])
LZ = CAMZ - .215; led = box(0, 1.42, LZ - .2, 5, .62, .2, granite, tag='fg'); bv = led.modifiers.new('b', 'BEVEL'); bv.width = .008; bv.segments = 4
def glass(name, color, rough=0., ior=1.5):
    k = N(name); return k.out(k.n('ShaderNodeBsdfPrincipled', i={'Base Color': (*color, 1), 'Roughness': rough, 'IOR': ior, 'Transmission Weight': 1.}).outputs[0])
crystal = glass('crystal', (1, 1, 1)); wine = glass('wine', (1., .78, .36), 0, 1.34); bottleg = glass('bottleg', (.05, .16, .06), .02); foil = simple('foil', (.80, .56, .22), .28, 1.); label = simple('label', (.72, .68, .58), .6)
def flute(x, y, fill=.72):
    outer = [(.0001, 0), (.030, 0), (.0315, .0012), (.030, .0026), (.012, .0055), (.0045, .011), (.0036, .03), (.0036, .078), (.0052, .088), (.012, .099), (.0195, .118), (.0245, .145), (.0262, .170), (.0255, .2), (.0236, .226), (.0232, .2275), (.0228, .226)]
    inner = [(.0244, .2), (.0250, .170), (.0234, .145), (.0184, .119), (.0105, .1015), (.004, .0955), (.0001, .0945)]
    lathe('flute', outer + inner, crystal, x, y, LZ, 128, 'fg'); hf = .0948 + fill * .118
    pts = [(.0001, .0950), (.0039, .0958), (.0104, .1018), (.0183, .1192), (.0233, .1452), (.0249, .170)]; pts = [q for q in pts if q[1] < hf] + [(.0246, hf), (.0236, hf - .0006), (.0001, hf - .0006)]; lathe('wine', pts, wine, x, y, LZ, 128, 'fg')
    fz = glass('bub', (1, .95, .8), 0, 1.0 / 1.33)
    for _ in range(46):
        h = U(.105, hf - .002); r = min(.0225, .004 + (h - .0955) * .75) * math.sqrt(R()) * .85; a = U(0, 6.28); o = ball(x + r * math.cos(a), y + r * math.sin(a), LZ + h, U(.00035, .0008), fz, 8); OBJ['fg'].append(o)
flute(-.355, 1.36); flute(-.272, 1.30, .66)
bp_ = [(.0001, 0), (.036, 0), (.0435, .006), (.0442, .02), (.0442, .165), (.041, .195), (.030, .225), (.0195, .252), (.0158, .275), (.0150, .300), (.0001, .3005)]
lathe('bottle', bp_, bottleg, -.475, 1.44, LZ, 128, 'fg'); lathe('winein', [(.0001, .004), (.034, .004), (.0415, .01), (.0420, .165), (.039, .194), (.028, .223), (.0001, .224)], glass('w2', (.75, .62, .25), 0, 1.34), -.475, 1.44, LZ, 96, 'fg')
lathe('foil', [(.0305, .2255), (.0202, .2525), (.0166, .275), (.0163, .296), (.0172, .298), (.0172, .306), (.0165, .312), (.012, .3185), (.0001, .3200)], foil, -.475, 1.44, LZ, 96, 'fg'); lathe('label', [(.0446, .052), (.0446, .128)], label, -.475, 1.44, LZ, 96, 'fg'); lathe('l2', [(.0448, .058), (.0448, .0595)], foil, -.475, 1.44, LZ, 96, 'fg'); lathe('l3', [(.0448, .1205), (.0448, .122)], foil, -.475, 1.44, LZ, 96, 'fg')
def wrap(txt, size, z, mat, bx=-.475, by=1.44, r=.0449):
    cu = bpy.data.curves.new('t', 'FONT'); cu.body = txt; cu.size = size; cu.align_x = 'CENTER'; cu.space_character = 1.25; o = bpy.data.objects.new('t', cu); col.objects.link(o); bpy.context.view_layer.update()
    me = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get())); bpy.data.objects.remove(o)
    face = math.atan2(-by, -bx)   # turn the label to the viewer
    for v in me.vertices: a = face + v.co.x / r; h = v.co.y; v.co = (r * math.cos(a), r * math.sin(a), z + h)
    me.materials.clear(); me.materials.append(mat); p = bpy.data.objects.new('txt', me); col.objects.link(p); p.location = (bx, by, LZ); OBJ['fg'].append(p)
ink = simple('ink', (.02, .02, .02), .6); wrap('BRUT', .0165, .088, ink); wrap('CHAMPAGNE', .0062, .110, foil); wrap('750 ml', .0045, .067, ink)
if not FLASH:   # a warm room behind the viewer
    light('AREA', (-1.5, -.9, CAMZ + .9), 5.2, (1, .74, .48), .9, (-.35, 1.4, LZ + .1)); light('AREA', (1.7, .1, CAMZ + .7), 1.7, (1, .82, .62), .5, (-.2, 1.4, LZ + .05))

# --- the countdown board: a wall of light bulbs on a pontoon, in the open water between the glasses and the clock tower ---
SIGN = []; LAB = sys.argv[6] == '1' if len(sys.argv) > 6 else False
def sg(o): SIGN.append(o); return o
SX, SY, BP, NC, NR = -2.0, 430., 2.06, 67, 9           # middle, distance, bulb spacing, columns, rows
BW, Z0 = NC * BP + 5.4, 7.2; ZL, ZM, ZH = Z0 + 1.6, Z0 + 8.2, Z0 + 8.2 + NR * BP; ZT = ZH + 9.4   # labels, bulbs, heading, top
panel = N('panel'); pn = panel.n('ShaderNodeTexNoise', i={'Vector': panel.n('ShaderNodeTexCoord').outputs['Object'], 'Scale': .35, 'Detail': 6.}).outputs[0]
panel = panel.out(panel.n('ShaderNodeBsdfPrincipled', i={'Base Color': (.016, .017, .020, 1), 'Roughness': panel.n('ShaderNodeMapRange', i={0: pn, 1: .35, 2: .7, 3: .35, 4: .75}).outputs[0]}).outputs[0])
trim = simple('trim', (.42, .30, .14), .38, .9); girder = simple('girder', (.10, .105, .115), .55, .5); cup = simple('cup', (.05, .048, .045), .5, .6); bulbg = simple('bulbg', (.16, .145, .12), .14, 0., coat=1.)
letter = simple('letter', (.50, .47, .40), .5, emit=(1, .80, .52), power=.95 if LAB else 0.)
sg(box(SX, SY + 5, 0, BW + 16, 24, 3.2, quay)); sg(box(SX, SY - 7.2, 2.4, BW + 16.4, .5, .9, girder))
sg(box(SX, SY + 1.2, Z0, BW, 2.2, ZT - Z0, panel))
for z, h in ((Z0 - .5, 1.0), (ZT - .5, 1.0), (ZM - 1.05, .55), (ZH + .45, .55)): sg(box(SX, SY - .25, z, BW + 1.2, .9, h, trim))
for q in (-1, 1): sg(box(SX + q * (BW / 2 + .1), SY - .25, Z0 - .5, 1.0, .9, ZT - Z0 + 1.0, trim))
def join(name, parts, mat):   # many small same-material pieces as one mesh
    V, F = [], []
    for v, f in parts: n = len(V); V += v; F += [tuple(i + n for i in q) for q in f]
    return sg(mesh(name, V, F, mat, True))
def half(x, y, z, r, d, n=5, m=14):   # a dome looking at the viewer
    v = [(x + r * math.sin(a) * math.cos(b), y - d * math.cos(a), z + r * math.sin(a) * math.sin(b)) for a in [math.pi / 2 * i / n for i in range(n + 1)] for b in [2 * math.pi * j / m for j in range(m)]]; return v, [(i * m + j, (i + 1) * m + j, (i + 1) * m + (j + 1) % m, i * m + (j + 1) % m) for i in range(n) for j in range(m)]
cells = [(SX + (i - (NC - 1) / 2) * BP, ZM + (j + .5) * BP) for i in range(NC) for j in range(NR)]
join('cups', [half(x, SY + .1, z, .90, .10, 2) for x, z in cells], cup); join('bulbs2', [half(x, SY + .0, z, .60, .62) for x, z in cells], bulbg)
def words(txt, x, z, size, sp=1.12):
    cu = bpy.data.curves.new('w', 'FONT'); cu.body = txt; cu.size = size; cu.align_x = 'CENTER'; cu.space_character = sp; cu.extrude = .22; cu.offset = .012 * size; o = bpy.data.objects.new('w', cu); col.objects.link(o); bpy.context.view_layer.update()
    me = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get())); bpy.data.objects.remove(o); me.materials.clear(); me.materials.append(letter); p = bpy.data.objects.new('words', me); col.objects.link(p); p.location = (x, SY - .15, z); p.rotation_euler[0] = math.pi / 2; return sg(p)
words('COUNTDOWN TO THE NEW YEAR', SX, ZH + 3.0, 7.2, 1.20)
colx = lambda c: SX + (c - (NC - 1) / 2) * BP
for t_, c in (('DAYS', 9), ('HOURS', 28), ('MINUTES', 44), ('SECONDS', 60)): words(t_, colx(c), Z0 + 2.0, 5.6)
for i in range(9):            # legs, braces and a walkway with lamps
    x = SX + (i - 4) * BW / 8.4; sg(box(x, SY + 1, 3, 1.3, 1.3, Z0 - 3, girder)); sg(rod((x, SY + 2, 3.2), (x, SY + 11, 3.2 + 9), .35, girder))
    if i < 8: sg(rod((x, SY + .6, 3.4), (x + BW / 8.4, SY + .6, Z0 - .4), .28, girder)); sg(rod((x + BW / 8.4, SY + .6, 3.4), (x, SY + .6, Z0 - .4), .28, girder))
for i in range(-7, 8):
    x = SX + i * 10.6; sg(rod((x, SY - 5.6, 3), (x, SY - 5.6, 5.6), .10, girder)); sg(ball(x, SY - 5.6, 5.9, .36, sodium, 8))
for q in (-1, 1): sg(ball(SX + q * BW / 2, SY, ZT + 1.2, .55, red, 10)); sg(box(SX + q * (BW / 2 + 4.6), SY + 5, 3.2, 4.2, 6, 4.4, girder)); sg(box(SX + q * (BW / 2 + 4.6), SY + 1.9, 4.6, 1.7, .2, 1.5, glowin))
if not FLASH:
    for i in (-2, -1, 0, 1, 2): light('SPOT', (SX + i * BW / 5, SY - 9, 3.4), 5200, (1, .80, .56), .5, (SX + i * BW / 5, SY, ZM + 9), 1.9, False)

# --- sky ---
w = bpy.data.worlds.new('w'); sc.world = w; w.use_nodes = True; t = w.node_tree; t.nodes.clear()
class WN(N):
    def __init__(s): s.t = t
k = WN(); g_ = k.n('ShaderNodeTexCoord').outputs['Generated']; z = k.n('ShaderNodeSeparateXYZ', i={0: g_}).outputs; rp = k.n('ShaderNodeValToRGB', i={0: z[2]}); e = rp.color_ramp.elements
e[0].position = 0; e[0].color = (.115, .072, .046, 1); e[1].position = 1; e[1].color = (.0022, .0036, .0085, 1)
for p, c in ((.06, (.060, .046, .040, 1)), (.16, (.022, .024, .032, 1)), (.36, (.0075, .0110, .0205, 1))): q = e.new(p); q.color = c
cl = k.n('ShaderNodeMapping', i={0: g_, 'Scale': (2.2, 2.2, 9.)}).outputs[0]; cn = k.n('ShaderNodeTexNoise', i={'Vector': cl, 'Scale': 1.5, 'Detail': 9., 'Roughness': .58, 'Distortion': .5}).outputs[0]; cm = k.n('ShaderNodeMapRange', i={0: cn, 1: .46, 2: .80, 3: 0., 4: 1.}).outputs[0]
fade = k.n('ShaderNodeMapRange', i={0: z[2], 1: .0, 2: .5, 3: 1., 4: .22}).outputs[0]; mx = k.n('ShaderNodeMix', data_type='RGBA', blend_type='ADD'); k.set(mx, 0, k.math('MULTIPLY', cm, fade)); k.set(mx, 6, rp.outputs[0]); k.set(mx, 7, (.034, .029, .028, 1))
bg = k.n('ShaderNodeBackground', i={0: mx.outputs[2], 1: .6 * LIT}); t.links.new(bg.outputs[0], k.n('ShaderNodeOutputWorld').inputs[0])
if FLASH:   # light from bursts on the left, in the middle and on the right, one per colour channel
    for x, c in ((-330, (1, 0, 0)), (0, (0, 1, 0)), (330, (0, 0, 1))): light('POINT', (x, 560, 300), 6.5e7, c, 45, glossy=False)

cam = bpy.data.cameras.new('c'); co = bpy.data.objects.new('c', cam); col.objects.link(co); sc.camera = co; co.location = (0, 0, CAMZ); co.rotation_euler = (math.pi / 2, 0, 0)
cam.lens = 34; cam.sensor_width = 36; cam.shift_y = .098; cam.clip_end = 9000; cam.clip_start = .05; cam.dof.use_dof = True; cam.dof.focus_distance = 4.2; cam.dof.aperture_fstop = 11
if MASK:
    def flat(c): k = N('f'); return k.out(k.n('ShaderNodeEmission', i={0: (*c, 1), 1: 1.}).outputs[0])
    A, B, C, G2 = flat((1, 0, 0)), flat((0, 1, 0)), flat((0, 0, 0)), flat((.5, 1, 0))
    for o in col.objects:
        if o.type == 'MESH': o.data.materials.clear(); o.data.materials.append(A if o in OBJ['water'] else (G2 if o is led else B) if o in OBJ['fg'] else C)
    TW = flat((0, 0, .5))
    for o in col.objects:
        if o.type == 'MESH' and o not in OBJ['fg'] and o not in OBJ['water'] and abs(o.location.x - CX) < 60 and abs(o.location.y - CY) < 25: o.data.materials.clear(); o.data.materials.append(TW)
    for o in SIGN: o.data.materials.clear(); o.data.materials.append(TW)
    t.nodes.clear(); k = WN(); t.links.new(k.n('ShaderNodeBackground', i={0: (0, 0, 1, 1), 1: 1.}).outputs[0], k.n('ShaderNodeOutputWorld').inputs[0])
from bpy_extras.object_utils import world_to_camera_view as wc
bpy.context.view_layer.update()
for nme, q in (('dial', (CX, yf, FZ)), ('dialtop', (CX, yf, FZ + FR)), ('horizon', (0, SH, 0)), ('fl1', (-.355, 1.36, LZ + .0955)), ('fl1t', (-.355, 1.36, LZ + .18)), ('fl2', (-.272, 1.30, LZ + .0955)), ('fl2t', (-.272, 1.30, LZ + .1727)), ('barge', (0, 640, 0)), ('bd0', (colx(-.5), SY - .3, ZH)), ('bd1', (colx(NC - .5), SY - .3, ZM)), ('bdtop', (SX - BW / 2 - .6, SY - .7, ZT + .5)), ('bdfoot', (SX + BW / 2 + 8, SY - 7.4, 0)), ('bdline', (SX, SY - .3, 0))):
    v = wc(sc, co, Vector(q)); print('POS', nme, round(v.x, 5), round(1 - v.y, 5), flush=True)
sc.render.engine = 'CYCLES'; cy = sc.cycles; cy.samples = SPP; cy.use_adaptive_sampling = True; cy.adaptive_threshold = .02; cy.use_denoising = not MASK; cy.denoiser = 'OPENIMAGEDENOISE'; cy.max_bounces = 10; cy.transmission_bounces = 10; cy.sample_clamp_indirect = 6; cy.caustics_reflective = cy.caustics_refractive = False
sc.render.resolution_x, sc.render.resolution_y = W, H; sc.view_layers[0].use_pass_mist = True; w.mist_settings.start = 300; w.mist_settings.depth = 1500; sc.view_settings.view_transform = 'Raw' if MASK else 'Standard'
sc.render.use_border = True; sc.render.use_crop_to_border = False; sc.render.border_min_x, sc.render.border_max_x, sc.render.border_min_y, sc.render.border_max_y = .300, .700, 1 - .905, 1 - .600   # only the board and its reflection
f = sc.render.image_settings
try: f.media_type = 'MULTI_LAYER_IMAGE'
except Exception: pass
f.file_format = 'OPEN_EXR_MULTILAYER'; f.color_depth = '16'; sc.render.filepath = out; bpy.ops.render.render(write_still=True); print('DONE', flush=True)
