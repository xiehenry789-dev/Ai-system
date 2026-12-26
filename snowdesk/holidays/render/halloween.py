from lib import *
FIG = MODE == 'sprite'
def sky(k):
    x, y, z = k.sep(k.GEN); b = k.ramp(z, (0, (.042, .052, .068)), (.15, (.022, .030, .043)), (.5, (.0075, .012, .020)), (1, (.003, .005, .010))); c, a = clouds(k, b, (.2, .6), .42, 1.1, (.075, .088, .105), (.010, .013, .019), .24, 2.6); return c, 1.
if not FIG: world(sky, 'moon')
with G('moon'):
    if not FIG: light('SUN', (-52, -30, 38), 1.0, (.60, .76, 1), .012, (0, 0, 0))
with G('torch'): light('SPOT', (.10, .1, 1.42), 1500, (1, .93, .80), .03, (0, 10, 1.3), 1.9, blend=.35, glossy=False)
def land(x, y): return .9 * np.clip((np.asarray(y) - 9) / 20, 0, 1) ** 2 * 2.2 + .30 * (fbm(np.asarray(x) * .35, np.asarray(y) * .35, 4, 3) - .5) * np.clip(np.abs(np.asarray(x) - np.sin(np.asarray(y) * .22) * 1.1) / 1.4, .08, 1) + .10
gk = K(); gx, gy, _ = gk.sep(gk.W); n1 = gk.noise(gk.W, 2.2, 8, .7); n2 = gk.noise(gk.W, 26., 5, .7); pth = gk.step((gx - (gy * .22).sin() * 1.1).abs() + (n1 - .5) * .7, .75, 1.25); gm = gk.out(gk.pbr(gk.mix(pth, gk.mix(n2, (.085, .068, .052), (.035, .028, .022)), gk.mix(n1, (.040, .036, .018), (.018, .015, .010))), gk.step(n1, .4, .6) * .15 + .82, nrm=gk.bump(n1 * .8 + n2 * .25, .06)))
if not FIG: terrain(land, -45, 45, .4, 75, 420, 420, gm, 1.8)
bark = K(); bv = bark.map(bark.W, (9, 9, 1.4)); bn = bark.noise(bv, 1.6, 8, .7, .6); bark = bark.out(bark.pbr(bark.mix(bn, (.060, .050, .042), (.014, .012, .010)), .92, nrm=bark.bump(bn, .03)))
def tree(h, seed, spread=1.):
    random.seed(seed); V, F = [], []
    def limb(p, d, l, r, dep):
        n = max(3, int(l / .16)) if dep < 3 else 4; sg = max(4, 11 - dep * 2); rows = []; kids = []
        for i in range(n + 1):
            t = i / n; rr = r * (1 - .62 * t) * (1.35 - .35 * min(1, t * 9) if dep == 0 else 1); u = d.orthogonal().normalized(); w = d.cross(u); rows.append([p + (u * math.cos(a) + w * math.sin(a)) * rr * (1 + .13 * math.sin(a * 3 + i * .7)) for a in np.arange(sg) / sg * tau])
            if i < n: d = (d + Vector((U(-1, 1), U(-1, 1), U(-.55, .75))) * (.16 + .07 * dep)).normalized(); d.z += .02 if dep else .05; p = p + d * (l / n)
            if dep < 6 and i > n * (.30 if dep == 0 else .18) and R() < (.42 if dep == 0 else .55): kids.append((p.copy(), d.copy(), rr))
        b = len(V); V.extend(tuple(v) for q in rows for v in q); F.extend((b + i * sg + j, b + i * sg + (j + 1) % sg, b + (i + 1) * sg + (j + 1) % sg, b + (i + 1) * sg + j) for i in range(n) for j in range(sg)); kids.append((p, d, r * .38))
        if dep < 6 and r > .004:
            for q, dd, rr in kids: a = dd.orthogonal().normalized(); a.rotate(Matrix.Rotation(U(0, tau), 3, dd)); limb(q, (dd * U(.35, .9) + a * U(.6, 1.1) * spread + Vector((0, 0, U(-.15, .35)))).normalized(), l * U(.42, .68), min(rr * .72, r * .62), dep + 1)
    limb(Vector((0, 0, -.2)), Vector((U(-.1, .1), U(-.1, .1), 1)), h * .52, h * .030, 0); o = mesh('tree', V, F, bark, True); random.seed(seed * 7); return o
if FIG:   # a figure under an old sheet
    k = K(); w = k.noise(k.map(k.P, (1, 1, .35)), 5., 6, .6); cl = k.out(k.pbr(k.mix(k.step(w, .4, .7) * .5, (.60, .57, .50), (.34, .31, .26)), .9, sheen=.3, nrm=k.bump(k.noise(k.P, 90., 3), .003))); P = []
    for z in np.linspace(0, 1, 120):
        zz = z * 1.72; hd = .118 * math.sqrt(max(0, 1 - ((zz - 1.57) / .15) ** 2)) if zz > 1.57 else (.118 if zz > 1.48 else 0); sh = .235 * math.sqrt(max(0, 1 - max(0, (zz - 1.18) / .30) ** 2.4)) if zz < 1.48 else 0; base = max(hd, sh, .10 if zz < 1.5 else 0) + .10 * (1 - z) ** 1.5; row = []
        for a in np.arange(200) / 200 * tau: f = (1 - min(1, zz / 1.45)) ** .8; fold = .040 * f * (math.sin(a * 9 + z * 3) + .6 * math.sin(a * 17 + 2 + z * 5)) + .008 * math.sin(a * 5 + z * 20); r = base + fold; row.append((r * 1.18 * math.cos(a), r * .72 * math.sin(a), zz + .015 * math.sin(a * 9)))
        P.append(row)
    grid(P, cl, True); dk = plain((.004, .004, .004), 1.); [ball((s * .045, -.083, 1.60), .021, dk, sz=1.35) for s in (-1, 1)]; sc.render.film_transparent = True; world(lambda k: ((0, 0, 0), 0.), 'moon'); camera((0, -6, 1.3), (0, 0, .86), 105); finish()
else:
    tr = [tree(9.5, s, 1.) for s in (3, 8, 21)]; hide(*tr); random.seed(4)
    for x, y, i, s in ((-3.5, 6.4, 0, 1.0), (4.6, 8.6, 1, 1.05), (-6.8, 11.5, 2, 1.1), (-3.6, 15.5, 1, .95), (9.2, 13.5, 0, 1.1), (-11, 17, 0, 1.2), (12.5, 21, 2, 1.2), (-7.5, 23, 2, 1.1), (-14, 27, 1, 1.3), (15, 31, 0, 1.3), (-4.8, 33, 0, 1.1), (-19, 34, 2, 1.3), (20, 27, 1, 1.2), (2, 46, 1, 1.4), (-11, 45, 1, 1.4), (17, 46, 2, 1.4)): copy(tr[i], (x, y, float(land(x, y)) - .05), (0, 0, U(0, tau)), s)
    # the house
    HX, HY = 4.6, 31; hz = float(land(HX, HY)) - .2; sd = K(); _, _, z = sd.sep(sd.P); sn = sd.noise(sd.W, 1.4, 8, .7); lap = (z * 6.2).fract(); sd = sd.out(sd.pbr(sd.mix(sd.step(sn, .42, .66), (.115, .115, .115), (.045, .038, .032)), .85, nrm=sd.bump(lap, .05))); rf = K(); rx, ry, rz = rf.sep(rf.P); rf = rf.out(rf.pbr(rf.mix(rf.noise(rf.W, 3., 6), (.040, .040, .044), (.014, .013, .013)), .8, nrm=rf.bump((rz * 4.5).fract(), .05))); trim = wood((.16, .155, .14), (.06, .055, .05), 1., .8, 2); dk = plain((.004, .004, .005), .15)
    def bx(x, y, z, w, d, h, m, **kw): return box(HX + x, HY + y, hz + z, w, d, h, m, **kw)
    def gable(x, y, z, w, d, h, over=.35):
        a, b = w / 2 + over, d / 2 + over; o = mesh('gab', [(-w / 2, -d / 2, 0), (w / 2, -d / 2, 0), (0, -d / 2, h), (-w / 2, d / 2, 0), (w / 2, d / 2, 0), (0, d / 2, h)], [(0, 1, 2), (3, 5, 4)], sd, loc=(HX + x, HY + y, hz + z)); e = over * h / (w / 2); mesh('rf', [(-a, -b, -e), (0, -b, h), (0, b, h), (-a, b, -e), (a, -b, -e), (a, b, -e), (-a, -b, -e + .16), (0, -b, h + .2), (0, b, h + .2), (-a, b, -e + .16), (a, -b, -e + .16), (a, b, -e + .16)], [(0, 1, 2, 3), (1, 4, 5, 2), (6, 9, 8, 7), (7, 8, 11, 10), (0, 6, 7, 1), (1, 7, 10, 4)], rf, loc=(HX + x, HY + y, hz + z))
    WIN = []
    def window(x, y, z, w, h, lit=0):
        g = [dk, None][0]; bx(x, y - .02, z, w, .06, h, g)
        if lit:
            with G('win'): mesh('wl', [(-w / 2, 0, 0), (w / 2, 0, 0), (w / 2, 0, h), (-w / 2, 0, h)], [(0, 1, 2, 3)], glow((1, .50, .16), 2.6), loc=(HX + x, HY + y - .055, hz + z)); light('AREA', (HX + x, HY + y - .3, hz + z + h / 2), 9, (1, .55, .22), w, (HX + x, HY + y - 9, hz - 1), sy=h, glossy=False)
        for a, b_, c, e in ((-w / 2 - .06, 0, .12, h + .2), (w / 2 + .06, 0, .12, h + .2), (0, 0, .05, h)): bx(x + a, y - .08, z - .1 + (0 if e != h else .1), c, .08, e, trim)
        for q in (-.12, h, h * .5): bx(x, y - .08, z + q, w + (.36 if q != h * .5 else 0), .1, .12 if q != h * .5 else .05, trim)
        mark(f'win{len(WIN)}', (HX + x, HY + y, hz + z + h / 2), (HX + x + w / 2, HY + y, hz + z + h)); WIN.append(1)
    bx(0, 0, 0, 8.4, 7, 6.4, sd); gable(0, 0, 6.4, 8.4, 7, 4.2); bx(-2.9, -3.3, 0, 3.0, 1.6, 6.9, sd); gable(-2.9, -3.3, 6.9, 3.0, 1.6, 2.6, .25); bx(4.1, -2.2, 0, 3.0, 3.0, 9.4, sd); mesh('sp', [(-1.8, -1.8, 0), (1.8, -1.8, 0), (1.8, 1.8, 0), (-1.8, 1.8, 0), (0, 0, 5.2)], [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4), (0, 3, 2, 1)], rf, loc=(HX + 4.1, HY - 2.2, hz + 9.35)); tube([(HX + 4.1, HY - 2.2, hz + 14.4), (HX + 4.1, HY - 2.2, hz + 15.7)], .04, dk); bx(-1.2, 1.5, 8, .9, .9, 4.2, stone((.12, .06, .045), (.05, .03, .025), 2.))
    window(-2.9, -4.11, 1.2, 1.1, 1.9, 1); window(-2.9, -4.11, 4.5, 1.0, 1.7, 1); window(4.1, -3.71, 1.2, 1.0, 1.9, 1); window(4.1, -3.71, 4.4, .95, 1.7); window(4.1, -3.71, 7.3, .85, 1.4, 1); window(.7, -3.51, 4.5, .95, 1.6); window(-.0, -3.51, 7.2, .8, 1.3, 1)
    bx(.6, -4.4, 0, 4.0, 1.9, .45, trim); bx(.6, -4.5, 3.05, 4.4, 2.2, .18, rf); [bx(.6 + a, -5.2, .45, .16, .16, 2.6, trim) for a in (-1.85, -.6, .6, 1.85)]; bx(.6, -3.54, .45, 1.15, .1, 2.35, dk); [bx(.6, -5.6 - i * .3, 0, 1.8, .3, .34 - i * .11, trim) for i in range(3)]
    # iron fence, stones, dead grass, fallen leaves
    iron = plain((.014, .013, .013), .55, metal=.6)
    for i in range(150):
        x = -17 + i * .235
        if abs(x - 1.05) < 1.35: continue
        y = 17.5; z = float(land(x, y)); lean = U(-.05, .05); tube([(x, y, z - .1), (x + lean, y, z + 1.45), (x + lean, y, z + 1.6)], [.014, .014, .001], iron, 6)
    for x0, x1 in ((-17, -.3), (2.4, 18.2)):
        for h in (.35, 1.25): tube([(x, 17.5, float(land(x, 17.5)) + h) for x in np.linspace(x0, x1, 30)], .016, iron, 6)
    st = stone((.20, .20, .19), (.09, .09, .085), 2., .92, .02, moss=(.045, .055, .02)); [box(x, 17.5, float(land(x, 17.5)) - .1, .55, .55, 2.05, st, bevel=.03) for x in (-.35, 2.45)]; [ball((x, 17.5, float(land(x, 17.5)) + 2.18), .24, st) for x in (-.35, 2.45)]
    for x, y, a, h in ((-2.7, 9.6, .15, .85), (-4.4, 9.1, -.1, .7), (-1.75, 12.4, .05, .95), (-5.6, 13.2, .2, .8), (3.4, 12.2, -.18, .85), (5.9, 11.6, .1, .7), (4.9, 15.0, .05, .95)):
        z = float(land(x, y)); n = 18; w = .30; pr = [(-w, 0), (w, 0), (w, h - .2)] + [(w * math.cos(t), h - .2 + .26 * math.sin(t)) for t in np.linspace(0, pi, n)[1:-1]] + [(-w, h - .2)]; m = len(pr); o = mesh('gs', [(p, -.07, q) for p, q in pr] + [(p, .07, q) for p, q in pr], [tuple(range(m)), tuple(range(2 * m - 1, m - 1, -1))] + [(i, i + m, (i + 1) % m + m, (i + 1) % m) for i in range(m)], st, loc=(x, y, z - .08), rot=(U(-.12, .05), U(-.09, .09), a)); b = o.modifiers.new('b', 'BEVEL'); b.width = .012; b.segments = 2
    gr = leafy((.075, .066, .030), (.110, .090, .042), .3, .8); tf = [blades(30, .16, .34, .0035, gr, .9) for _ in range(5)]; hide(*tf); pts = []; PKS = ((-2.02, 5.35, .36), (-1.18, 4.95, .235), (1.98, 5.25, .31), (2.78, 5.75, .27), (-3.0, 6.3, .27))
    while len(pts) < 5200:
        y = 1.6 + 30 * R() ** 1.6; x = U(-1, 1) * (1.6 + y * .75)
        if abs(x - math.sin(y * .22) * 1.1) > 1.0 + U(-.15, .25) and not any(abs(x - q) < p + .16 and w - p - 1.1 < y < w + p for q, w, p in PKS): pts.append((x, y))
    scatter(tf, pts, (.5, 1.35), .25, land); lvm = [leafy(a, b, .2, .7) for a, b in (((.16, .055, .014), (.21, .10, .022)), ((.075, .036, .016), (.12, .055, .02)))]
    def leaf(m, s): V = [(0, 0, 0)]; n = 30; V += [((.45 + .32 * abs(math.cos(2.5 * a)) ** .7) * s * math.cos(a), (.45 + .32 * abs(math.cos(2.5 * a)) ** .7) * s * math.sin(a), U(-.10, .22) * s) for a in np.arange(n) / n * tau]; return mesh('lf', V, [(0, i + 1, (i + 1) % n + 1) for i in range(n)], m)
    lv = [leaf(m, .062) for m in lvm for _ in range(3)]; hide(*lv)
    for _ in range(3600): y = 1.4 + 17 * R() ** 1.7; x = U(-1, 1) * (1.4 + y * .7); copy(pick(lv), (x, y, float(land(x, y)) + .012), (U(-.5, .5), U(-.5, .5), U(0, 6)), U(.6, 1.3))
    # carved pumpkins, hollow, each with its own candle
    skin = K(); a = skin.math('ARCTAN2', skin.sep(skin.P)[1], skin.sep(skin.P)[0]); sk = skin.noise(skin.P, 7., 7, .65); skin = skin.out(skin.pbr(skin.mix(skin.step(sk, .35, .7), (.62, .19, .022), (.40, .095, .012)), .38, coat=.25, sss=.06, sssr=(.02, .006, .002), ssss=1., nrm=skin.bump(sk, .006))); flesh = plain((.75, .40, .09), .7, sss=.35, sssr=(.03, .012, .004), ssss=1.); stemm = wood((.22, .19, .09), (.10, .085, .04), 9., .8, 2)
    TRI = lambda x, z, s, f=1: [(x - s, z - s * .7), (x + s, z - s * .7), (x + s * .45 * f, z + s * .9)]
    def mouth(w, zc, up, th, teeth):
        n = 45; X_ = np.linspace(-w, w, n); top = lambda x: zc + up * (x / w) ** 2; T_ = lambda x: th * (1 - (x / w) ** 2) + .02; tooth = lambda i, k: teeth and abs(X_[i]) < .62 * w and i % 14 in k
        return [(float(x), float(top(x) - (.42 * T_(x) if tooth(i, (4, 5, 6)) else 0))) for i, x in enumerate(X_)] + [(float(x), float(top(x) - T_(x) + (.42 * T_(x) if tooth(n - 1 - i, (10, 11, 12)) else 0))) for i, x in enumerate(X_[::-1])]
    FACES = [[TRI(-.34, .26, .20, 1), TRI(.34, .26, .20, -1), TRI(0, .02, .09, 0), mouth(.56, -.24, .20, .24, 1)], [[(-.5, .38), (-.16, .16), (-.46, .12)], [(.5, .38), (.46, .12), (.16, .16)], mouth(.60, -.30, .30, .20, 1)], [[(-.34 + .15 * math.cos(t), .22 + .21 * math.sin(t)) for t in np.linspace(0, tau, 18)[:-1]], [(.34 + .15 * math.cos(t), .22 + .21 * math.sin(t)) for t in np.linspace(0, tau, 18)[:-1]], [(.17 * math.cos(t), -.30 + .20 * math.sin(t)) for t in np.linspace(0, tau, 20)[:-1]]], [TRI(-.32, .24, .17, 0), TRI(.32, .24, .17, 0), mouth(.50, -.18, .26, .15, 0)], [TRI(-.30, .22, .19, 1.6), TRI(.30, .22, .19, -1.6), TRI(0, .0, .07, 0), mouth(.52, -.22, .14, .26, 1)]]
    def pumpkin(i, x, y, r, sq, yaw):
        z = float(land(x, y)); n, m = 160, 60; P, Q = [], []; ribs = pick((11, 12, 13)); sd_ = U(0, 6)
        def surf(rr): 
            G_ = []
            for j in range(m + 1):
                t = pi * j / m; row = []
                for a in np.arange(n) / n * tau: rb = 1 - .085 * abs(math.cos(a * ribs / 2 + sd_)) ** 7 * math.sin(t) - .03 * math.sin(a * 2 + sd_); q = rr * rb * (math.sin(t) ** .82 + 1e-4); zz = -rr * sq * math.cos(t) - (.17 * rr * math.exp(-(q / rr / .30) ** 2) if t > pi / 2 else -.06 * rr * math.exp(-(q / rr / .3) ** 2)); row.append((q * math.cos(a), q * math.sin(a), zz))
                G_.append(row)
            return G_
        o = grid(surf(r), skin, True); inn = grid(surf(r * .84), flesh, True)
        for q, op in ((inn, 'DIFFERENCE'),): b = o.modifiers.new('b', 'BOOLEAN'); b.object = q; b.operation = op; b.solver = 'EXACT'
        cut = []
        for sh in FACES[i]: sh = sh[::-1] if sum(p[0] * q[1] - q[0] * p[1] for p, q in zip(sh, sh[1:] + sh[:1])) > 0 else sh; k_ = len(sh); c = mesh('cut', [(px * r, -r * 1.6, pz * r * sq) for px, pz in sh] + [(px * r * .72, -r * .25, pz * r * sq * .9) for px, pz in sh], [tuple(range(k_))[::-1], tuple(range(k_, 2 * k_))] + [(e, (e + 1) % k_, (e + 1) % k_ + k_, e + k_) for e in range(k_)], flesh); cut.append(c); b = o.modifiers.new('c', 'BOOLEAN'); b.object = c; b.operation = 'DIFFERENCE'; b.solver = 'EXACT'
        o.data.materials.append(flesh); bake(o); [bpy.data.objects.remove(q) for q in cut + [inn]]; o.location = (x, y, z + r * sq * .93); o.rotation_euler = (U(-.06, .02), U(-.07, .07), yaw); TAG.setdefault('pk', []).append(o); tp = z + r * sq * 1.75; tube([(x, y, tp - .03), (x + .1 * r, y, tp + .16 * r), (x + .28 * r, y - .06 * r, tp + .34 * r)], [.13 * r, .085 * r, .10 * r], stemm, 9)
        with G(f'P{i}'): light('POINT', (x, y - .05 * r, z + r * sq * .55), 2.2 * (r / .22) ** 2, (1, .47, .13), .012, glossy=False); ball((x, y, z + r * sq * .5), .028, glow((1, .55, .18), 60), 8, 10, 1.6)
        mark(f'pk{i}', (x, y, z + r * sq * .93), (x + r, y, z + r * sq * .93), (x, y, z), (x, y, z + r * sq * 1.8))
    pumpkin(0, -2.02, 5.35, .36, .82, .24); pumpkin(1, -1.18, 4.95, .235, .95, .14); pumpkin(2, 1.98, 5.25, .31, 1.02, -.24); pumpkin(3, 2.78, 5.75, .27, .82, -.36); pumpkin(4, -3.0, 6.3, .27, .92, .34)
    camera((0, 0, 1.35), (0, 10, 1.78), 26, 7., 4.2); mark('hz', (0, 1e5, 1.35)); [mark(f'fig{i}', (x, y, float(land(x, y))), (x, y, float(land(x, y)) + 1.72)) for i, (x, y) in enumerate(((-2.4, 14.2), (2.9, 14.6), (-5.0, 18.8), (6.6, 17.2), (-.2, 24), (.95, 26.2)))]
    [mark(f'eye{i}', (x, y, z)) for i, (x, y, z) in enumerate(((-3.0, 6.6, 3.1), (4.3, 8.7, 3.6), (-6.2, 11.5, 1.0), (5.2, 11.2, .5), (-4.6, 9.4, .35), (8.3, 13.4, 2.6)))]
    finish({'pk': (1, 0, 0), 'sky': (0, 0, 1)}, mist=(3, 70), bounces=5, clamp=4.)
