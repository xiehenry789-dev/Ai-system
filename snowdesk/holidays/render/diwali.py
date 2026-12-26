from lib import *
def sky(k): z = k.sep(k.GEN)[2]; return k.ramp(z, (0, (.050, .040, .065)), (.3, (.022, .030, .070)), (1, (.006, .011, .035))), 1.
world(sky, 'dusk')
with G('dusk'): light('AREA', (-4.5, -4.5, 6.5), 95, (.42, .55, 1), 3.5, (0, 3, 0), glossy=False)
sst = stone((.46, .30, .185), (.30, .175, .10), 1.3, .62, .008, wet=.55); sst2 = stone((.50, .36, .24), (.35, .22, .14), 1.6, .72, .008); plas = K(); a = plas.noise(plas.W, 1.1, 8, .65); plas = plas.out(plas.pbr(plas.mix(plas.step(a, .35, .7), (.60, .33, .13), (.44, .19, .07)), .85, nrm=plas.bump(a * .7 + plas.noise(plas.W, 18., 5) * .2, .010)))
# floor of worn slabs, left clear in the middle for the powder
for i in range(-9, 10):
    for j in range(-3, 6): x = i * .82 + (.41 if j % 2 else 0); y = j * .82 + .5; y + .41 < 4.86 and box(x + U(-.003, .003), y, -.10 + U(-.004, .002), .806, .806, .10, sst, U(-.003, .003), bevel=.008)
mesh('under', [(-9, -3, -.012), (9, -3, -.012), (9, 5, -.012), (-9, 5, -.012)], [(0, 1, 2, 3)], plain((.06, .04, .028), .95))
SY = (4.62, 4.98, 5.34); W_ = 3.7
for q, y in enumerate(SY):
    for i in range(5): box((i - 2) * (2 * W_ / 5), y + 1.6, 0, 2 * W_ / 5 - .006, 3.2, .17 * (q + 1), sst2, bevel=.012)
for s in (-1, 1): box(s * 5.4, 6.2, 0, 3.3, 3.2, .51, sst2, bevel=.012); box(s * 5.4, 4.62, .51, 3.4, .10, .05, sst2, bevel=.01)
PZ = .51; WY = 6.55
# doorway: cusped arch, carved frame, teak doors studded with brass
teak = wood((.19, .080, .030), (.075, .028, .011), 1.5, .5, 2, coat=.2); brass = metal((.82, .56, .22), .24, .4, 40.); gold = metal((.88, .62, .26), .18, .2, 40.)
def cusp(t, w, h0, h1, n=9): u = 2 * t - 1; b = h0 + (h1 - h0) * math.sqrt(max(0, 1 - abs(u) ** 2.1)); return u * w, b - .075 * w * abs(math.cos(t * pi * n)) ** .7 * (1 - abs(u) ** 8)
def wall_arch(cx, w, h0, h1, wid, top, y, d, m, n=9):
    A_ = [cusp(t, w, h0, h1, n) for t in np.linspace(0, 1, 181)]; xs = [-wid] + [-w] + [q[0] for q in A_] + [w, wid]; zs = [0, 0] + [q[1] for q in A_] + [0, 0]; xs[1] -= 1e-4; xs[-2] += 1e-4
    for yy in (y, y + d): grid([[(cx + x, yy, PZ + z) for x, z in zip(xs, zs)], [(cx + x, yy, PZ + top) for x in xs]], m, smooth=False)
    grid([[(cx + x, yy, PZ + z) for x, z in zip(xs, zs)] for yy in (y, y + d)], m, smooth=False); return A_
wall_arch(0, .92, 1.78, 2.42, 1.75, 3.7, WY, .5, plas); box(0, WY + .36, PZ, 2.4, .1, 2.6, teak)
for s in (-1, 1):
    for q in range(2):
        for j in range(5): box(s * (.235 + q * .46), WY + .30, PZ + .07 + j * .50, .38, .05, .42, teak, bevel=.012); [ball((s * (.235 + q * .46) + a_ * .13, WY + .272, PZ + .28 + j * .50 + b_ * .14), .017, brass, 8, 12) for a_ in (-1, 1) for b_ in (-1, 1)]; ball((s * (.235 + q * .46), WY + .270, PZ + .28 + j * .50), .034, brass, 10, 16)
    tube([(s * .06 + .042 * math.cos(a), WY + .25, PZ + 1.12 + .055 * math.sin(a)) for a in np.linspace(0, tau, 24)], .008, brass)
def frame(cx, w, h0, h1, y, off, r, m, n=9): A_ = [cusp(t, w, h0, h1, n) for t in np.linspace(0, 1, 181)]; tube([(cx - w - off, y, PZ)] + [(cx + x * (w + off) / w, y, PZ + z + off * (.3 + .7 * (1 - abs(x) / w))) for x, z in A_] + [(cx + w + off, y, PZ)], r, m, 10)
frame(0, .92, 1.78, 2.42, WY - .01, .035, .030, sst2); frame(0, .92, 1.78, 2.42, WY - .01, .11, .020, sst2)
def pillar(x, y, h, r): lathe([(r * 1.7, 0), (r * 1.7, .10), (r * 1.4, .13), (r * 1.5, .19), (r * 1.1, .25), (r, .32), (r * 1.02, h * .30), (r * 1.18, h * .32), (r * 1.02, h * .34), (r * .92, h * .78), (r * 1.15, h * .80), (r * .95, h * .83), (r * 1.3, h * .90), (r * 1.65, h * .95), (r * 1.65, h), (.0001, h)], sst2, (x, y, PZ), 24)
for s in (-1, 1):
    pillar(s * 1.36, WY - .16, 2.72, .115)
    wall_arch(s * 2.75, .46, 1.05, 1.42, 1.0, 3.7, WY, .34, plas, 7); box(s * 2.75, WY + .40, PZ, 1.2, .1, 1.7, plas); frame(s * 2.75, .46, 1.05, 1.42, WY - .008, .03, .020, sst2, 7); box(s * 2.75, WY + .10, PZ, .94, .5, .62, sst2, bevel=.01); box(s * 5.7, WY + .2, PZ, 3.9, .4, 3.7, plas)
    pillar(s * 3.86, WY - .16, 2.72, .115)
for x, w in ((0, 8.6),): box(x, WY - .16, PZ + 2.72, w, .46, .20, sst2, bevel=.012); box(x, WY - .20, PZ + 2.92, w + .1, .62, .07, sst2, bevel=.012)
for i in range(29): box(-4.2 + i * .30, WY - .36, PZ + 2.60, .10, .16, .12, sst2, bevel=.01)
# marigold garlands
def mari(c1, c2):
    k = K(); z = k.sep(k.UV)[1]; c = k.mix(z, c2, c1); c = k.mix(k.rnd * .5, c, tuple(q * .7 for q in c1)); m = k.out(k.blend(.25, k.pbr(c, .7, sheen=.3), k.n('BsdfTranslucent', {0: c}).outputs[0])); V, F, UVs = [], [], []; n = 90
    for i in range(n):
        z_ = 1 - 2 * (i + .5) / n; a = i * 2.39996; d = Vector((math.sqrt(1 - z_ * z_) * math.cos(a), math.sqrt(1 - z_ * z_) * math.sin(a), z_)); t = d.orthogonal().normalized(); t.rotate(Matrix.Rotation(U(0, tau), 3, d)); w = d.cross(t); b = len(V)
        for v in (0, .5, 1):
            for u in (-1, 0, 1): V.append(tuple(d * (.020 + .020 * v) + t * u * .017 * (.6 + .6 * v) + w * (.010 * v * v + .003 * abs(u)) + d * .004 * U(-1, 1) * v)); UVs.append((u * .5 + .5, v))
        F += [(b + r * 3 + c_, b + r * 3 + c_ + 1, b + r * 3 + c_ + 4, b + r * 3 + c_ + 3) for r in range(2) for c_ in range(2)]
    return mesh('mari', V, F, m, True, uv=UVs)
org = [mari((.86, .27, .012), (.55, .10, .006)) for _ in range(3)]; yel = [mari((.88, .53, .025), (.70, .28, .01)) for _ in range(3)]; hide(*org, *yel); glf = leafy((.045, .11, .02), (.08, .17, .035), .3, .4)
def garland(pts, s=1., alt=4):
    L = 0.; P = [Vector(p) for p in pts]; n = 0
    for a_, b_ in zip(P, P[1:]):
        l = (b_ - a_).length
        while L < l: p = a_.lerp(b_, L / l); copy(pick(yel if (n // alt) % 3 == 1 else org), tuple(p + Vector((U(-.004, .004), U(-.006, .006), 0))), (U(0, 6), U(0, 6), U(0, 6)), s * U(.92, 1.1)); L += .056 * s; n += 1
        L -= l
for i in range(7): x0 = -4.05 + i * 8.1 / 7; garland(sag((x0, WY - .46, PZ + 2.70), (x0 + 8.1 / 7, WY - .46, PZ + 2.70), .20, 20), 1.05); garland([(x0, WY - .47, PZ + 2.70), (x0, WY - .47, PZ + 2.70 - (.62 if i % 7 else 1.1))], 1.05)
garland([(4.05, WY - .47, PZ + 2.70), (4.05, WY - .47, PZ + 1.6)], 1.05)
for s in (-1, 1): [garland([(s * (1.0 + d), WY - .05 - d * .4, PZ + 2.35), (s * (1.0 + d), WY - .05 - d * .4, PZ + 2.35 - l)], .95, 3) for d, l in ((0, 1.35), (.085, 1.05))]
def leafstring(a, b, n):
    for i in range(n): p = Vector(a).lerp(Vector(b), (i + .5) / n) - Vector((0, 0, .10 * 4 * ((i + .5) / n) * (1 - (i + .5) / n))); P = [[(x * .028 * math.sin(pi * (v * .86 + .1)) + p.x, p.y - .015 - .02 * abs(x), p.z - v * .20) for x in (-1, 0, 1)] for v in np.linspace(0, 1, 8)]; grid(P, glf)
leafstring((-.86, WY - .04, PZ + 2.34), (.86, WY - .04, PZ + 2.34), 19)
# clay lamps
clay = K(); cn = clay.noise(clay.P, 60., 6); clay = clay.out(clay.pbr(clay.mix(cn, (.50, .185, .075), (.34, .11, .045)), .72, nrm=clay.bump(cn, .0012))); paintw = plain((.78, .72, .62), .7); oil = K(); oil = oil.out(oil.pbr((.42, .20, .035), .03, coat=.6)); wick = plain((.72, .66, .55), .9); burnt = plain((.02, .015, .012), .95)
def bowl():
    pr = [(.0001, 0), (.026, 0), (.036, .006), (.050, .020), (.055, .031), (.053, .033), (.046, .024), (.030, .012), (.0001, .010)]; seg = 72; P = []
    for r, z in pr: P.append([((r + (.028 * (r / .055) ** 3 * max(0, math.cos(a)) ** 14)) * math.cos(a), (r - .010 * (r / .055) ** 2 * math.exp(-((abs(a if a < pi else a - tau) - .42) / .16) ** 2)) * math.sin(a), z - .003 * (r / .055) ** 3 * max(0, math.cos(a)) ** 10) for a in np.arange(seg) / seg * tau])
    q = [grid(P, clay, True), lathe([(.0001, .0235), (.0455, .0235)], oil, seg=48), tube([(-.012, .004, .0235), (.02, -.002, .0255), (.052, 0, .031), (.066, 0, .034)], .0032, wick), tube([(.066, 0, .034), (.071, 0, .040)], .0026, burnt)]; q += [ball((.0545 * math.cos(a), .0545 * math.sin(a), .021), .0028, paintw, 6, 8) for a in np.arange(3, 21) / 24 * tau]; return join(q)
bw = bowl(); hide(bw); LAMPS = []
def diya(x, y, z, yaw, g, s=1.25, lit=True):
    copy(bw, (x, y, z), (0, 0, yaw), s); f = (x + .071 * s * math.cos(yaw), y + .071 * s * math.sin(yaw), z + .040 * s); mark(f'd{len(LAMPS)}', f, (f[0], f[1], f[2] + .055 * s), (x, y, z)); LAMPS.append(g)
    with G(f'L{g}'): light('POINT', (f[0], f[1], f[2] + .024 * s), .62 * s, (1, .52, .19), .007, glossy=False)
CX, CY, RR = 0., 1.95, 1.34
for i in range(18): a = (i + .5) / 18 * tau; x, y = CX + RR * math.cos(a), CY + RR * math.sin(a); diya(x, y, .0, a + pi, (0 if x < 0 else 1) if y < CY else (2 if x < 0 else 3))
for q, y in enumerate(SY):
    for i in range(9 if q < 2 else 7): x = (i - (4 if q < 2 else 3)) * .78 + U(-.02, .02); abs(x) < .1 and q == 2 or diya(x, y + .13, .17 * (q + 1), -pi / 2 + U(-.35, .35), 4 if x < -.01 or (x < .01 and q == 0) else 5, 1.3)
for s in (-1, 1): [diya(s * 2.75 + dx, WY - .02, PZ + .62, -pi / 2 + dx, 6, 1.3) for dx in (-.24, 0, .24)]
# brass: water bowls with petals, standing lamps
def urli(x, y, r, g):
    lathe([(.0001, 0), (.34 * r, 0), (.42 * r, .02 * r), (.80 * r, .20 * r), (.98 * r, .33 * r), (1.08 * r, .35 * r), (1.08 * r, .37 * r), (.96 * r, .355 * r), (.78 * r, .24 * r), (.0001, .06 * r)], brass, (x, y, 0), 96); wk = K(); lathe([(.0001, .29 * r), (.90 * r, .29 * r)], wk.out(wk.pbr((.01, .012, .010), .02, ior=1.33, nrm=wk.bump(wk.noise(wk.P, 9., 3), .004))), (x, y, 0), 64)
    for _ in range(int(90 * r / .4)): a = U(0, tau); d = r * .84 * math.sqrt(R()); (d > .16) and copy(pick(org + yel), (x + d * math.cos(a), y + d * math.sin(a), .30 * r), (U(0, 6), U(0, 6), 0), (.9, .9, .45)) if R() < .45 else mesh('pt', [(x + d * math.cos(a) + p * .018, y + d * math.sin(a) + q * .014, .294 * r + .003 * abs(p)) for p, q in ((-1, 0), (0, -1), (1, 0), (0, 1))], [(0, 1, 2, 3)], pick((plain((.55, .015, .03), .6), plain((.82, .25, .01), .6), plain((.8, .45, .3), .6))))
    [diya(x + a * r * .30, y + b * r * .30, .292 * r, U(0, 6), g, 1.05) for a, b in ((0, 1), (.87, -.5), (-.87, -.5))]
urli(-2.55, 2.55, .46, 7); urli(2.55, 2.55, .46, 7)
def deepam(x, y):
    z0 = PZ; lathe([(.0001, 0), (.17, 0), (.175, .02), (.14, .05), (.06, .075), (.035, .11), (.05, .14), (.028, .17), (.022, .30), (.045, .33), (.022, .36), (.020, .62), (.048, .65), (.020, .68), (.020, .92), (.05, .945), (.125, .965), (.135, .985), (.12, .985), (.04, .97), (.018, 1.0), (.018, 1.10), (.035, 1.13), (.012, 1.18), (.03, 1.22), (.0001, 1.27)], gold, (x, y, z0), 64)
    for i in range(5): a = i / 5 * tau - pi / 2; p = (x + .125 * math.cos(a), y + .125 * math.sin(a), z0 + .992); mark(f'd{len(LAMPS)}', p, (p[0], p[1], p[2] + .07), (x, y, z0)); LAMPS.append(6)
    with G('L6'): light('POINT', (x, y - .10, z0 + 1.03), 6.5, (1, .52, .19), .05, glossy=False); light('POINT', (x, y + .02, z0 + 1.32), 1.2, (1, .52, .19), .05, glossy=False)
with G('L6'): [light('POINT', (x, WY - 1.05, PZ + 2.05), 5.5, (1, .54, .21), .12, glossy=False) for x in (-2.75, 0, 2.75)]
deepam(-1.72, 5.72); deepam(1.72, 5.72)
pts = [mesh('p', [(.016 * math.cos(q), .010 * math.sin(q), .003 * math.cos(2 * q)) for q in np.arange(8) / 8 * tau], [tuple(range(8))], plain(c, .6)) for c in ((.60, .02, .035), (.85, .28, .012), (.86, .50, .03), (.60, .02, .035))]; hide(*pts)
for _ in range(420):   # loose petals
    a = U(0, tau); r = U(1.5, 3.6); x, y = CX + r * math.cos(a) * 1.25, CY + r * math.sin(a) * .8
    if -1 < y < 4.4 and (abs(abs(x) - 2.55) > .55 or abs(y - 2.55) > .55): copy(pick(pts), (x, y, .006), (U(-.25, .25), U(-.25, .25), a), U(.8, 1.7))
camera((0, -2.75, 2.46), (0, 3.6, .80), 27, 8., 5.2)
for n, p in (('fc', (CX, CY, 0)), ('fx', (CX + 1, CY, 0)), ('fy', (CX, CY + 1, 0))): mark(n, p)
POS['groups'] = []; open(HERE + '/diwali_groups.json', 'w').write(json.dumps(LAMPS)); print('lamps', len(LAMPS)); POS.pop('groups'); finish({}, mist=(0, 12), bounces=6, clamp=3.)
