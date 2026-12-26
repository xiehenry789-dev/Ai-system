from lib import *; import lib
SPR = MODE == 'sprites'
def sky(k):
    x, y, z = k.sep(k.GEN); b = k.ramp(z, (0, (.150, .175, .235)), (.10, (.085, .118, .190)), (.32, (.028, .050, .110)), (1, (.006, .013, .042))); c, a = clouds(k, b, (-.5, .6), .56, .9, (.150, .165, .200), (.030, .040, .070), .22, 5.); return c, 1.
world(sky, 'dusk')
with G('dusk'): light('SUN', (-46, -22, 44), .85, (.66, .80, 1), .012, (0, 0, 0))
snow = K(); s1 = snow.noise(snow.W, .55, 7); s2 = snow.noise(snow.W, 38., 4, .7); sg = snow.step(snow.noise(snow.W, 420., 2, .5), .70, .74); snow = snow.out(snow.pbr((.86, .88, .92), snow.mix(sg, (.72,) * 3, (.18,) * 3), sss=.35, sssr=(.035, .05, .08), ssss=1., nrm=snow.bump(s1 * 1. + s2 * .05, .10)))
coalm = K(); cn = coalm.noise(coalm.P, 6., 7, .7); coalm = coalm.out(coalm.pbr(coalm.mix(cn, (.030, .030, .033), (.007, .007, .008)), cn * .5 + .12, spec=.6, nrm=coalm.bump(cn, .15)))
def knit(c1, c2, n=46., rows=40., ax='tube'):   # stocking-stitch wool
    k = K(); u, v, _ = k.sep(k.UV); a = (u * n).fract() - .5; b = ((v * rows) + a.abs() * 1.1).fract() - .5; h = (1. - (b * 2).abs() ** 2) * (1. - ((a.abs() - .25) * 4).abs() ** 2 * .8); fz = k.noise(k.P, 60., 4, .7); return k, u, v, h, fz
def wool(c1, c2, n=46., rows=40., stripes=None):
    k, u, v, h, fz = knit(c1, c2, n, rows); c = c1
    if stripes: c = k.mix(((v * stripes).fract() > .62), c1, c2)
    c = k.mix((1. - h) * .55, c, (0, 0, 0)); return k.out(k.pbr(c, .92, sheen=.6, sheenr=.4, nrm=k.bump(h * .8 + fz * .5, .03)))
if not SPR:
    def ground(x, y): x, y = np.asarray(x, 'f8'), np.asarray(y, 'f8'); p = np.abs(x - 1.15 - 2.6 * np.clip((y - 2) / 10, 0, 1) ** 1.5); return .50 * (fbm(x * .20 + 4, y * .20, 4, 6) - .5) - .13 * np.exp(-(p / .55) ** 2) * np.clip((13 - y) / 3, 0, 1) + .05 * np.clip(y - 13, 0, 99) + .012 * np.clip(y - 20, 0, 99) ** 1.5
    terrain(ground, -60, 60, .3, 90, 520, 520, snow, 1.9)
    terrain(lambda x, y: 118 * (.12 + 1.5 * np.clip(fbm(x / 210 + 2, y / 330, 6, 12) - .30, 0, 1)) * np.clip(1 - np.abs(y - 620) / 260, 0, 1) - 3, -900, 900, 380, 860, 460, 120, (lambda k: k.out(k.pbr(k.mix(k.step(k.sep(k.n('NewGeometry').outputs['Normal'])[2] + (k.noise(k.W, .03, 7) - .5) * .7, .52, .70), (.055, .062, .075), (.62, .67, .74)), .9)))(K()))
    nd = leafy((.010, .024, .015), (.020, .040, .021), .12, .8); tk = plain((.050, .034, .024), .92); sm = plain((.78, .81, .87), .75, sss=.2, sssr=(.03, .04, .06), ssss=1.)
    fr = [fir(U(6, 8.5), nd, tk, sm, dens=.95) for _ in range(4)]; hide(*fr)
    for i in range(330):
        y = 15 + 58 * R() ** 1.25; x = U(-1, 1) * (7 + y * .95)
        if (y < 23 and -1.8 < x < 11.5) or (y < 17.5 and abs(x) < 6): continue
        copy(pick(fr), (x, y, float(ground(x, y)) - .25), (U(-.03, .03), U(-.03, .03), U(0, 6)), U(.75, 1.35) * (1 + y / 120))
    for x, y, s in ((-7.4, 9.6, .82), (-9.6, 12.4, 1.), (-5.6, 13.4, .9), (9.9, 9.4, .80), (12.4, 13, 1.05), (-12.6, 16, 1.2)): copy(fr[int(abs(x * 3)) % 4], (x, y, float(ground(x, y)) - .2), (0, 0, x), s)
    # ---- the Christmas tree: real twigs with needles ----
    ndl = leafy((.014, .040, .020), (.034, .075, .030), .2, .5); TX, TY, TH = -2.35, 8.3, 5.1; tz = float(ground(TX, TY)) - .05
    def twig(l=.32, n=190, sn=0):
        V, F, M = [], [], []
        def needles(p0, d, L_, n_):
            u = d.orthogonal().normalized(); w = d.cross(u)
            for i in range(n_):
                t = R(); a = U(0, tau); p = p0 + d * L_ * t; e = (d * .75 + (u * math.cos(a) + w * math.sin(a)) * U(.7, 1.1) + Vector((0, 0, .12))).normalized() * U(.024, .036); s = e.cross(Vector((R(), R(), R()))).normalized() * .0014; b = len(V); V.extend([tuple(p - s), tuple(p + s), tuple(p + e)]); F.append((b, b + 1, b + 2)); M.append(0)
        needles(Vector((0, 0, 0)), Vector((1, 0, 0)), l, n)
        for i in range(4): s = 1 if i % 2 else -1; needles(Vector((l * (.18 + .17 * i), 0, 0)), Vector((.72, s * .66, -.05)).normalized(), l * (.52 - .08 * i), n // 3)
        o = mesh('twig', V, F, [ndl]); return o
    tw = [twig() for _ in range(5)]; hide(*tw); clump = [ball((0, 0, 0), 1, sm, 8, 12, .42) for _ in range(1)]; hide(*clump); TIPS = []
    tube([(TX, TY, tz), (TX, TY, tz + TH * .5), (TX, TY, tz + TH)], [.095, .06, .008], tk, 10); wood_ = plain((.075, .05, .035), .9); N = 800
    for i in range(N):
        t = (i / N) ** .80; z = TH * (.085 + .905 * t); L = 1.62 * (1 - t) ** .92 * U(.80, 1.06) + .07; a = i * 2.39996 + U(-.25, .25); ca, sa = math.cos(a), math.sin(a)
        if sa > .70 and i % 2: continue   # the far side needs less
        f = lambda u: (TX + ca * L * u, TY + sa * L * u, tz + z - .26 * L * u + .20 * L * u * u); tube([f(u) for u in np.linspace(0, 1, 6)], [.011, .010, .008, .006, .005, .003], wood_, 5); m = max(2, int(L / .100))
        for j in range(m):
            u = .22 + .78 * (j + .8) / m; p = f(min(1, u)); sl = -.26 + .4 * u
            for s in ((-1, 1) if j < m - 1 else (0,)): copy(pick(tw), p, (U(-.5, .5), -math.atan(sl) + U(-.05, .22), a + s * U(.45, .85)), U(.75, 1.05) * (.62 + .5 * (1 - t)))
            if R() < .36: k_ = U(.030, .072) * (.7 + .6 * (1 - t)); copy(clump[0], (p[0] + U(-.02, .02), p[1] + U(-.02, .02), p[2] + .022), (U(-.2, .2), U(-.2, .2), a), (k_ * U(1.2, 2.), k_ * U(.7, 1.1), k_ * .8))
        TIPS.append((Vector(f(1.0)), t, sa))
    front = [q for q in TIPS if q[2] < .35]; random.shuffle(front); BC = [((1, .035, .018), 'T0'), ((1, .50, .07), 'T1'), ((.03, .75, .10), 'T2'), ((.05, .16, 1), 'T3')]; cap = plain((.02, .06, .03), .5)
    for i, (p, t, sa) in enumerate(front[:190]):
        c, g = BC[i % 4]; q = (p.x * .99 + TX * .01, p.y - .012, p.z - .030)
        with G(g): ball(q, .0165, glow(c, 13 if g != 'T3' else 22), 8, 10, 1.45); (i < 72) and light('POINT', (q[0], q[1] - .05, q[2]), .62 if g != 'T3' else 1.1, c, .03, glossy=False)
        ball((q[0], q[1], q[2] + .026), .0085, cap, 6, 8)
    bs = [K() for _ in range(3)]; bm = [k.out(k.pbr(c, .12, metal=.85, coat=.6)) for k, c in zip(bs, ((.62, .018, .022), (.78, .52, .20), (.55, .58, .62)))]
    for i, (p, t, sa) in enumerate(front[190:285]): r = U(.036, .055) * (1.1 - .4 * t); q = (p.x, p.y - .01, p.z - r - .03); ball(q, r, bm[i % 3], 14, 20); tube([(q[0], q[1], q[2] + r), (q[0], q[1], q[2] + r + .04)], .003, bm[1], 5)
    with G('T1'): st = mesh('star', [(0, -.045, 0), (0, .045, 0)] + [((.17 if i % 2 == 0 else .072) * math.sin(i * pi / 5), 0, (.17 if i % 2 == 0 else .072) * math.cos(i * pi / 5)) for i in range(10)], [(0, 2 + (i + 1) % 10, 2 + i) for i in range(10)] + [(1, 2 + i, 2 + (i + 1) % 10) for i in range(10)], glow((1, .66, .26), 5), loc=(TX, TY, tz + TH + .12)); light('POINT', (TX, TY - .25, tz + TH + .12), 5, (1, .62, .25), .1, glossy=False)
    mark('tree', (TX, TY, tz + TH + .3), (TX, TY, tz), (TX - 1.7, TY, tz + .5), (TX + 1.7, TY, tz + .5)); mark('star', (TX, TY, tz + TH + .12))
    # ---- log cabin ----
    HX, HY = 5.0, 14.2; hz = float(ground(HX, HY - 2)) - .15; WD, DP, WH = 6.4, 4.6, 2.5; lg = [wood((.24, .125, .058), (.105, .048, .022), 1.1, .72, 0, wear=.10, bump=.006), wood((.24, .125, .058), (.105, .048, .022), 1.1, .72, 1, wear=.10, bump=.006)]; dkw = wood((.12, .06, .03), (.055, .026, .013), 1.5, .7, 2); fy = HY - DP / 2; r = .125
    holes = [(-2.05, .95, 1.25, 1.05), (1.95, .95, 1.25, 1.05), (.0, .0, 1.0, 2.02)]   # windows and door: middle, bottom, width, height
    for j in range(int(WH / (2 * r * .93)) + 1):
        z = r + j * 2 * r * .93; cuts = sorted([(c - w / 2, c + w / 2) for c, b, w, h in holes if b - .06 < z < b + h + .06]); x = -WD / 2 - .28
        for a, b in cuts + [(WD / 2 + .28, 0)]: tube([(HX + x, fy, hz + z), (HX + (x + a) / 2, fy, hz + z + U(-.006, .006)), (HX + a, fy, hz + z)], r, lg[0], 14); (lambda e: [ball((HX + q, fy, hz + z), r, lg[0], 6, 14) for q in ()])(0); x = b
        for s in (-1, 1): tube([(HX + s * WD / 2, fy - .28, hz + z + r), (HX + s * WD / 2, fy + DP, hz + z + r)], r, lg[1], 12); o = lathe([(.0001, 0), (r, 0)], plain((.34, .20, .10), .8), (HX + s * WD / 2, fy - .281, hz + z + r), 16, rot=(pi / 2, 0, 0))
    gh = 2.1; P = [(-WD / 2 - .1, WH), (WD / 2 + .1, WH), (0, WH + gh)]
    for j in range(8): z = WH + r + j * 2 * r * .93; w = (WD / 2 + .1) * (1 - (z - WH) / gh); w > .15 and tube([(HX - w, fy, hz + z), (HX + w, fy, hz + z)], r, lg[0], 12)
    ov, od = .62, .75; sl = gh / (WD / 2 + .1); L_ = WD / 2 + .1 + ov
    def roofm(t0, t1, m, ext, wob=0., n=60):   # both slopes of the roof as slabs with soft edges
        for s in (-1, 1):
            V = []
            for i in range(n + 1):
                u = i / n; row = []
                for q in range(13):
                    v = q / 12; e = min(1, min(u, 1 - u) * 14) ** .4 if wob else 1; x = s * (L_ + ext) * u; y = fy - od - ext + (DP + 2 * od + 2 * ext) * v; b = WH + gh - sl * abs(x) + .05; th = t1 * (.62 + .38 * e) * (1 + wob * (float(fbm(x * 1.4 + 3, y * 1.4, 3, 2)) - .5)) if wob else t1; row.append((HX + x, y, hz + b + (t0 + th) + (-.30 * wob * max(0, u - .93) / .07 * t1)))
                V.append(row)
            lo = [[(p[0], p[1], hz + WH + gh - sl * abs(p[0] - HX) + .05 + t0) for p in row] for row in V]; A_ = np.array(V); B_ = np.array(lo); grid(A_, m, smooth=bool(wob)); grid(B_, m); grid([A_[-1], B_[-1]], m); grid([A_[:, 0], B_[:, 0]], m); grid([A_[:, -1], B_[:, -1]], m)
    roofm(0, .10, dkw, 0); roofm(.10, .34, snow, .09, .55)
    ice = K(); ice = ice.out(ice.pbr((.80, .88, .95), .06, trans=.85, ior=1.31, coat=.4))
    for s in (-1, 1):
        for i in range(46): v = i / 45; q = s * L_ * v; x = HX + q; z = hz + WH + gh - sl * abs(q) + .12; l = U(.05, .30) * (R() ** .5); tube([(x, fy - od - .03, z), (x, fy - od - .03, z - l * .5), (x + .003, fy - od - .03, z - l)], [.018, .011, .001], ice, 7)
    for x, m in ((-1.55, 0), (1.55, 0)): tube([(HX + x * 1.9, fy - od + .10, hz), (HX + x * 1.9, fy - od + .10, hz + WH + gh - sl * abs(x * 1.9) + .03)], .10, lg[0], 12)
    warmg = K(); wn = warmg.noise(warmg.P, 1.2, 4); wz = warmg.sep(warmg.P)[2]
    for i, (c, b, w, h) in enumerate(holes[:2]):
        with G('lamps'): mesh('w', [(-w / 2, 0, 0), (w / 2, 0, 0), (w / 2, 0, h), (-w / 2, 0, h)], [(0, 1, 2, 3)], (lambda k: k.out(k.n('Emission', {0: k.mix(k.step(k.sep(k.P)[2] + (k.noise(k.P, 2.4, 4) - .5) * .7, .15, .95), (1, .44, .13), (1, .66, .32)), 1: 3.4}).outputs[0]))(K()), loc=(HX + c, fy + .03, hz + b)); light('AREA', (HX + c, fy - .30, hz + b + h / 2), 24, (1, .56, .23), w, (HX + c * 1.05, fy - 5, hz - 1.2), sy=h, glossy=False)
        for x, z, a, e in ((-w / 2 - .05, -.08, .11, h + .2), (w / 2 + .05, -.08, .11, h + .2), (0, 0, .045, h)): box(HX + c + x, fy - .12, hz + b + z, a, .08, e, dkw)
        for z, a, e in ((-.13, w + .36, .11), (h, w + .3, .12), (h / 2 - .02, w, .045)): box(HX + c, fy - .13, hz + b + z, a, .10, e, dkw)
        n = 40; grid([[(HX + c + (w / 2 + .16) * u, fy - .17 + .10 * q, hz + b - .02 + (.085 * (1 - abs(u) ** 5) * (1 if q in (.35, .8) else .0))) for u in np.linspace(-1, 1, n)] for q in (-.25, 0, .35, .8, 1.)], snow); mark(f'win{i}', (HX + c, fy, hz + b + h / 2), (HX + c + w / 2, fy, hz + b + h))
        with G('dusk'): pass
    box(HX, fy + .02, hz, 1.0, .06, 2.02, wood((.16, .030, .022), (.09, .015, .012), 1.6, .5, 2)); [box(HX + x, fy - .12, hz, .10, .08, 2.12, dkw) for x in (-.55, .55)]; box(HX, fy - .12, hz + 2.02, 1.3, .10, .12, dkw); ball((HX + .38, fy - .04, hz + .98), .035, metal((.8, .55, .25), .2), 10, 14); mark('door', (HX, fy, hz + 1.0), (HX + .5, fy, hz + 2.0))
    for i in range(260): a = U(0, tau); rr = .235 + U(-.05, .05); copy(pick(tw), (HX + rr * math.cos(a), fy - .06 + U(-.03, .02), hz + 1.48 + rr * math.sin(a)), (U(-.6, .6), -a - pi / 2 + U(-.5, .5), 0), .42)
    rb = plain((.52, .012, .02), .45, sheen=.4); [ball((HX + s * .055, fy - .15, hz + 1.23), .055, rb, 8, 12, .7) for s in (-1, 1)]; ball((HX, fy - .17, hz + 1.23), .026, rb, 8, 12); [ball((HX + .24 * math.cos(a), fy - .12, hz + 1.48 + .24 * math.sin(a)), .020, plain((.6, .015, .02), .2, coat=.5), 8, 10) for a in np.arange(9) / 9 * tau + .3]
    stn = stone((.24, .225, .205), (.12, .11, .10), 1.6, .9, .03); CX_ = HX + 2.05; [ball((CX_ + U(-.40, .40), HY - .6 + pick((-.40, .40)) * (1 if R() < .8 else U(-1, 1)), hz + 3.0 + i * .0135 * 2.0), U(.10, .17), stn, 6, 9, .75) for i in range(95)]; box(CX_, HY - .6, hz + 2.6, .82, .82, 2.95, stn); box(CX_, HY - .6, hz + 5.52, 1.0, 1.0, .10, stn, bevel=.02); ball((CX_, HY - .6, hz + 5.62), .58, snow, 10, 20, .34); mark('chim', (CX_, HY - .6, hz + 5.75))
    # porch lantern, lantern post, firewood, fence, sledge
    bk = plain((.016, .016, .016), .45, metal=.6)
    def lamp(x, y, z, s, p):
        box(x, y, z, .16 * s, .16 * s, .02 * s, bk); box(x, y, z + .27 * s, .20 * s, .20 * s, .03 * s, bk, taper=.7); box(x, y, z + .30 * s, .10 * s, .10 * s, .05 * s, bk, taper=.4); [box(x + a * .07 * s, y + b * .07 * s, z, .012 * s, .012 * s, .28 * s, bk) for a in (-1, 1) for b in (-1, 1)]; ball((x, y, z + .345 * s), .125 * s, snow, 8, 16, .45)
        with G('lamps'): ball((x, y, z + .14 * s), .034 * s, glow((1, .60, .25), 70), 8, 12, 1.5); light('POINT', (x, y, z + .14 * s), p, (1, .56, .23), .03 * s, glossy=False)
    lamp(HX + .92, fy - .26, hz + 1.62, 1.1, 16)
    PX, PY = -.42, 7.4; pz = float(ground(PX, PY)); tube([(PX, PY, pz - .2), (PX, PY, pz + 2.0)], .045, dkw, 10); tube([(PX, PY, pz + 1.96), (PX + .22, PY, pz + 2.02), (PX + .40, PY, pz + 1.98)], .018, bk, 8); tube([(PX + .36, PY, pz + 1.98), (PX + .36, PY, pz + 1.86)], .006, bk, 6); lamp(PX + .36, PY, pz + 1.46, 1.05, 30); ball((PX, PY, pz + 2.02), .075, snow, 8, 14, .6); mark('post', (PX + .36, PY, pz + 1.62), (PX + .5, PY, pz + 1.8))
    end = K(); ex, _, ez = end.sep(end.P); rg = (((ex * ex + ez * ez) ** .5) * 150.).sin(); end = end.out(end.pbr(end.mix(rg * .5 + .5, (.46, .29, .15), (.32, .18, .085)), .85))
    for i in range(46): q, j = i % 8, i // 8; x = HX - 4.75 + q * .215 + (j % 2) * .10; z = hz + .12 + j * .185; rr = U(.085, .108); tube([(x, fy + .1, z), (x, fy + .75, z)], rr, lg[1], 12); lathe([(.0001, 0), (rr, 0)], end, (x, fy + .099, z), 16, rot=(pi / 2, 0, 0))
    grid([[(HX - 4.95 + 1.95 * u, fy + .05 + .80 * v, hz + 1.10 + .16 * (1 - abs(2 * u - 1) ** 4) * (1 - abs(2 * v - 1) ** 4)) for u in np.linspace(0, 1, 30)] for v in np.linspace(0, 1, 14)], snow)
    def fence(p, q, n):
        for i in range(n + 1): t = i / n; x, y = p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t; z = float(ground(x, y)); tube([(x, y, z - .2), (x + U(-.03, .03), y, z + .88)], .055, dkw, 9); ball((x, y, z + .89), .080, snow, 8, 12, .55)
        for h in (.36, .70):
            pts = []; [pts.append((p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t - .05, float(ground(p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t)) + h + .02 * math.sin(t * 40))) for t in np.linspace(0, 1, n * 4 + 1)]; tube(pts, .036, dkw, 8); tube([(a, b, c + .040) for a, b, c in pts], [.030 + .012 * math.sin(i * 1.7) for i in range(len(pts))], snow, 8)
    fence((-9.5, 8.2), (-4.7, 10.4), 5); fence((8.2, 9.6), (13.5, 8.0), 5)
    camera((0, -1.4, 1.75), (0, 9, 2.62), 26, 9., 8.5); mark('hz', (0, 1e5, 1.75)); mark('moon', (-40, 90, 60)); finish({'sky': (0, 0, 1)}, mist=(6, 160), clamp=5.)
else:   # ---- loose pieces for the live snow: rendered one by one on nothing ----
    import shutil
    for o in list(col.objects): bpy.data.objects.remove(o)
    TAG.clear(); vl.lightgroups.clear() if hasattr(vl.lightgroups, 'clear') else [vl.lightgroups.remove(vl.lightgroups[0]) for _ in range(len(vl.lightgroups))]; GROUPS.clear(); CUR[0] = None
    world(lambda k: (k.ramp(k.sep(k.GEN)[2] * .5 + .5, (0, (.16, .19, .27)), (.5, (.13, .16, .24)), (1, (.26, .33, .47))), 1.), None); ONLY = A.get('only', '').split(',') if A.get('only') else None; sc.render.film_transparent = True; os.makedirs(HERE + '/out/x', exist_ok=True); INFO = {}
    KEEP = [light('SUN', (-46, -40, 60), 2.9, (.80, .89, 1), .10, (0, 0, 0)), light('SUN', (60, -26, 10), .85, (1, .60, .30), .3, (0, 0, 0))]
    cd = bpy.data.cameras.new('c'); cam = bpy.data.objects.new('c', cd); col.objects.link(cam); cd.type = 'ORTHO'; cd.clip_end = 200; cam.rotation_mode = 'QUATERNION'; sc.camera = cam; KEEP.append(cam); keep = {o.name for o in col.objects}
    def shot(name, cx, cz, w, h, px, spp=None):   # everything built since the last shot, seen straight on; w,h in units
        if not ONLY or any(name.startswith(q) for q in ONLY):
            cam.location = (cx, -40, cz); cam.rotation_quaternion = Euler((pi / 2, 0, 0)).to_quaternion(); lib.W, lib.H = round(w * px), round(h * px); cd.ortho_scale = max(w, h); finish(bounces=6, clamp=4.); shutil.move(f'{HERE}/out/{NAME}_{MODE}.exr', f'{HERE}/out/x/{name}.exr')
        INFO[name] = [cx, cz, w, h, px]
    def clear():
        for o in list(col.objects):
            if o.name not in keep: bpy.data.objects.remove(o)
    ssn = K(); a1 = ssn.noise(ssn.P, 3.2, 7, .62); a2 = ssn.noise(ssn.P, 26., 5, .7); ssn = ssn.out(ssn.pbr((.88, .895, .93), .78, sss=.35, sssr=(.06, .08, .12), ssss=1., nrm=ssn.bump(a1 * 1.1 + a2 * .22, .13)))
    def lump(s=0, n=110, m=200):
        P = []
        for t in np.linspace(0, pi, n):
            row = []
            for a in np.arange(m) / m * tau: d = np.array((math.sin(t) * math.cos(a), math.sin(t) * math.sin(a), math.cos(t))); r = .985 + .018 * math.sin(d[0] * 5 + s) * math.sin(d[2] * 4 + 1) + .012 * math.sin(d[1] * 9 + d[0] * 7 + s) + .008 * math.sin(d[2] * 15 + d[0] * 11); row.append(tuple(d * r))
            P.append(row)
        return grid(P, ssn, True)
    b = lump()
    for i in range(12): b.rotation_euler = (0, i / 12 * tau, 0); shot(f'ball{i:02d}', 0, 0, 2.1, 2.1, 150)
    clear()
    for i in range(3): V = lathe([(max(1e-4, .095 * math.sin(t) * U(.8, 1.12)), -.085 * math.cos(t) * U(.85, 1.1)) for t in np.linspace(0, pi, 8)], coalm, (0, 0, 0), 9, smooth=False, rot=(U(0, 3), U(0, 3), U(0, 3))); shot(f'coal{i}', 0, 0, .26, .26, 400); clear()
    ck = K(); _, cv_, _ = ck.sep(ck.UV); rn = ck.noise(ck.map(ck.P, (2, 2, 26)), 1., 5, .7); carrot = ck.out(ck.pbr(ck.mix(ck.step(rn, .4, .7), (.80, .235, .022), (.52, .12, .012)), .42, sss=.15, sssr=(.05, .02, .005), ssss=1., nrm=ck.bump(rn, .02)))
    for i in range(7): yaw = (i - 3) / 3 * 1.35; P = [(max(1e-4, .125 * (1 - (q / 14)) ** .85 * (1 + .05 * math.sin(q * 2.2)) if q else 1e-4), q / 14 * .80) for q in range(15)]; P.insert(1, (.115, .004)); o = lathe(P, carrot, (0, 0, 0), 40); d = Vector((math.sin(yaw), -math.cos(yaw), -.13)); o.rotation_mode = 'QUATERNION'; o.rotation_quaternion = d.to_track_quat('Z', 'Y'); shot(f'nose{i}', 0, -.03, 1.8, .42, 330); clear()
    # hats: rim at z = 0, head of radius 1 below
    felt = K(); fn = felt.noise(felt.P, 50., 5, .7); felt = felt.out(felt.pbr((.022, .022, .026), .85, sheen=.6, nrm=felt.bump(fn, .008))); rib = plain((.50, .014, .022), .45, sheen=.5)
    lathe([(.0001, .02), (.46, .02), (.80, .05), (.86, .10), (.85, .13), (.79, .10), (.50, .065), (.475, .09), (.465, .45), (.49, .85), (.485, .90), (.44, .915), (.0001, .90)], felt, (0, 0, 0), 96); lathe([(.478, .075), (.486, .08), (.482, .27), (.474, .275)], rib, (0, 0, 0), 96)
    for a in (-1, 1): P = [[(.30 + a * .02 + (x * .02) + a * v * .24 * 1, -.50 - .03 * math.sin(pi * v), .20 + (u * .085 * math.sin(pi * (v * .9 + .08))) + a * v * .06) for u in np.linspace(-1, 1, 9) for x in (0,)] for v in np.linspace(0, 1, 16)]; grid(P, leafy((.018, .085, .025), (.03, .11, .03), .1, .3))
    [ball((.30 + q * .05, -.55, .20 + w * .045), .036, plain((.62, .015, .02), .18, coat=.6), 10, 14) for q, w in ((0, 1), (-1, -.6), (1, -.6))]; lathe([(.0001, .985), (.20, .975), (.36, .945), (.46, .905), (.44, .895)], ssn, (0, 0, -.02), 60); shot('hat0', 0, .50, 1.9, 1.24, 220); clear()
    def beanie(c1, c2, name):
        P = [(.80, -.20), (.86, -.17), (.885, -.05), (.86, .08), (.82, .10)]; lathe(P, wool(c2, c1, 60., 7.), (0, 0, 0), 120); lathe([(.80, .06), (.79, .22), (.72, .44), (.58, .63), (.38, .76), (.18, .83), (.0001, .85)], wool(c1, c2, 60., 22., 4.), (0, 0, 0), 120); V, F = [], []
        for _ in range(9000): d = Vector((random.gauss(0, 1), random.gauss(0, 1), random.gauss(0, 1))).normalized(); s = d.orthogonal().normalized() * .006; b_ = len(V); q = Vector((0, 0, .98)); e = d * .23 * U(.85, 1.05) + Vector((U(-1, 1), U(-1, 1), U(-1, 1))) * .012; V += [tuple(q - s), tuple(q + s), tuple(q + e)]; F.append((b_, b_ + 1, b_ + 2))
        mesh('pom', V, F, plain((.80, .79, .76), .9, sheen=.4)); shot(name, 0, .50, 1.9, 1.5, 220); clear()
    beanie((.42, .020, .026), (.72, .70, .66), 'hat1'); beanie((.022, .10, .060), (.72, .70, .66), 'hat2')
    # scarf round the neck: neck at z = 0
    for i, (c1, c2) in enumerate((((.46, .020, .026), (.70, .67, .60)), ((.020, .11, .062), (.62, .10, .05)), ((.030, .072, .20), (.66, .64, .60)))):
        m = wool(c1, c2, 9., 90., 9.); P = []
        for t in np.linspace(0, tau, 160): P.append([((.70 + .155 * math.cos(q)) * math.cos(t), (.70 + .155 * math.cos(q)) * math.sin(t), .135 * math.sin(q) + .05 * math.sin(t) - .02 + .012 * math.sin(t * 7)) for q in np.arange(25) / 24 * tau])
        grid(P, m)
        for sx, l, rot in ((.30, .92, .16), (.46, .68, .34)):
            P = []
            for v in np.linspace(0, 1, 40): c = Vector((sx + math.sin(rot) * l * v + .03 * math.sin(v * 5), -.80 - .16 * math.sin(v * pi * .6), -.02 - math.cos(rot) * l * v)); P.append([(c.x + .135 * math.cos(q) * math.cos(rot), c.y + .035 * math.sin(q), c.z + .135 * math.cos(q) * math.sin(rot)) for q in np.arange(17) / 16 * tau])
            grid(P, m); [tube([(c.x + u * .135 * math.cos(rot), c.y, c.z + u * .135 * math.sin(rot)), (c.x + u * .16 + .02 * math.sin(u * 9), c.y - .01, c.z - .13)], .010, plain(c1, .9), 5) for u in np.linspace(-1, 1, 12)]
        ball((.34, -.84, -.03), .165, wool(c1, c1, 16., 9.), 14, 24, .85); shot(f'scarf{i}', .05, -.42, 1.9, 1.34, 220); clear()
    bark = wood((.17, .105, .065), (.07, .042, .026), 5., .85, 0, bump=.012); arm = [(-.12, 0, 0), (.25, 0, .10), (.55, 0, .32), (.92, 0, .52)]; tube(arm, [.050, .042, .034, .022], bark, 9); tube([(.55, 0, .32), (.66, 0, .60), (.64, 0, .80)], [.028, .020, .010], bark, 7); tube([(.62, 0, .36), (.95, 0, .38), (1.12, 0, .30)], [.026, .018, .009], bark, 7); tube([(.92, 0, .52), (1.08, 0, .70)], [.021, .008], bark, 7); tube([(.92, 0, .52), (1.16, 0, .54)], [.020, .008], bark, 7); tube([(.42, 0, .20), (.50, -.02, .06)], [.02, .008], bark, 6)
    for x, z, l in ((.12, .075, .13), (.42, .25, .12), (.80, .485, .10)): ball((x, 0, z + .028), l, ssn, 8, 14, .22)
    shot('arm', .52, .38, 1.5, 1.05, 220); clear()
    # presents, three papers, body and lid apart: base centre at z = 0, one unit wide
    def paper(c1, c2, kind):
        k = K(); x, y, z = k.sep(k.P); u = x + y
        if kind == 0: q = ((u * 5.).fract() > .5); c = k.mix(q, c1, c2)
        elif kind == 1: a, b_ = (u * 6.).fract() - .5, (z * 6. + (u * 6.).floor() * .5).fract() - .5; q = ((a * a + b_ * b_) ** .5) < .17; c = k.mix(q, c1, c2)
        else: a, b_ = ((u + z) * 4.).fract() - .5, ((u - z) * 4.).fract() - .5; q = (a.abs().min(b_.abs()) < .045); c = k.mix(q, c1, c2)
        return k.out(k.pbr(c, .34, coat=.15, nrm=k.bump(k.noise(k.P, 5., 4), .02)))
    PAP = (((.50, .016, .022), (.66, .62, .55), 0, (.78, .56, .22)), ((.020, .085, .050), (.76, .58, .25), 1, (.55, .016, .022)), ((.030, .060, .165), (.68, .70, .74), 2, (.72, .73, .76)))
    for i, (c1, c2, kd, rc) in enumerate(PAP):
        pm = paper(c1, c2, kd); sat = K(); sat = sat.out(sat.pbr(rc, .28, metal=.35, sheen=.4)); rz = .42; hh = (.72, .60, .84)[i]
        def turn(q): q.rotation_euler = (0, 0, rz); return q
        turn(box(0, 0, 0, .94, .94, hh, pm, bevel=.012)); [turn(o) for o in (box(0, 0, -.001, .13, .952, hh, sat), box(0, 0, -.001, .952, .13, hh, sat))]; shot(f'box{i}', 0, .5, 1.6, 1.12, 190); clear()
        turn(box(0, 0, 0, 1.02, 1.02, .17, pm, bevel=.012)); [turn(o) for o in (box(0, 0, -.001, .135, 1.032, .176, sat), box(0, 0, -.001, 1.032, .135, .176, sat))]
        for a in range(8):
            an = a / 8 * tau + .2; P = []
            for t in np.linspace(0, tau, 40): r_ = .15 * (1 - math.cos(t)); zz = .17 + .11 * math.sin(t) * (1 if t < pi else .35) + .07 * (1 - math.cos(t)) / 2; P.append([(math.cos(an) * r_ - math.sin(an) * w_, math.sin(an) * r_ + math.cos(an) * w_, zz + .02) for w_ in np.linspace(-.058, .058, 5)])
            grid(P, sat)
        ball((0, 0, .235), .055, sat, 10, 14); shot(f'lid{i}', 0, .22, 1.6, .66, 190); clear()
    # toys
    fur = K(); fn = fur.noise(fur.P, 34., 6, .8); fur = fur.out(fur.pbr(fur.mix(fn, (.40, .215, .095), (.22, .105, .042)), .95, sheen=.12, nrm=fur.bump(fn, .06))); lf = plain((.62, .43, .26), .95, sheen=.1); blk = plain((.012, .010, .010), .2, coat=.6)
    E_ = lambda x, y, z, r, m, sz=(1, 1, 1), rot=(0, 0, 0): setattr(ball((x, y, z), r, m, 24, 36, rot=rot), 'scale', sz)
    E_(0, 0, .36, .30, fur, (1, .85, 1.08)); E_(0, -.17, .35, .20, lf, (1, .55, 1.1)); E_(0, -.02, .84, .255, fur, (1.05, .92, .95)); E_(0, -.23, .775, .12, lf, (1.1, .8, .85)); E_(0, -.325, .815, .035, blk, (1.25, .8, .9)); [E_(s * .215, 0, 1.04, .095, fur, (1, .55, 1)) for s in (-1, 1)]; [E_(s * .215, -.04, 1.035, .058, lf, (1, .4, 1)) for s in (-1, 1)]; [E_(s * .092, -.225, .895, .026, blk) for s in (-1, 1)]; [E_(s * .345, -.10, .46, .105, fur, (.9, .9, 1.75), (0, s * -.75, 0)) for s in (-1, 1)]; [E_(s * .205, -.24, .12, .125, fur, (.95, 1.5, .95)) for s in (-1, 1)]; [E_(s * .205, -.43, .12, .075, lf, (1, .35, 1)) for s in (-1, 1)]; [E_(s * .085, -.24, .625, .075, rib, (1.25, .5, .8), (0, s * .3, 0)) for s in (-1, 1)]; E_(0, -.265, .625, .033, rib); shot('toy0', 0, .57, 1.1, 1.2, 210); clear()
    pr, pg, py_, pb = [plain(c, .25, coat=.5) for c in ((.55, .018, .02), (.02, .16, .07), (.78, .48, .06), (.02, .07, .30))]; box(-.05, 0, .16, 1.10, .34, .10, pg, bevel=.02); tube([(-.02, 0, .40), (.44, 0, .40)], .155, pr, 32); [lathe([(.0001, 0), (.155, 0)], pr, (.44, 0, .40), 32, rot=(0, pi / 2, 0))]; lathe([(.0001, 0), (.10, 0), (.085, .02), (.0001, .02)], py_, (.44, 0, .40), 24, rot=(0, pi / 2, 0)); box(-.30, 0, .25, .40, .36, .42, pr, bevel=.02); box(-.30, 0, .67, .50, .46, .05, pg, bevel=.02); box(-.30, -.185, .42, .20, .02, .17, plain((.02, .03, .05), .1), bevel=.01); lathe([(.05, 0), (.05, .10), (.085, .20), (.07, .20), (.0001, .19)], py_, (.32, 0, .53), 24); lathe([(.06, 0), (.055, .06), (.0001, .085)], py_, (.10, 0, .545), 24)
    for x, r_ in ((-.38, .14), (-.02, .14), (.36, .11)): o = lathe([(.0001, -.02), (r_ * .3, -.03), (r_ * .8, -.02), (r_, -.02), (r_, .03), (.0001, .03)], pb, (x, -.20, r_), 36, rot=(pi / 2, 0, 0)); ball((x, -.235, r_), .03, py_, 8, 12)
    shot('toy1', .02, .40, 1.3, .86, 210); clear()
    gm = K(); gm = gm.out(gm.pbr((.58, .012, .020), .10, metal=.9, coat=.8)); ball((0, 0, .42), .40, gm, 40, 60); lathe([(.11, 0), (.115, .10), (.09, .12), (.0001, .12)], metal((.85, .62, .28), .2, .1), (0, 0, .80), 32); tube([(.055 * math.cos(a), 0, .965 + .055 * math.sin(a)) for a in np.linspace(0, tau, 24)], .010, metal((.85, .62, .28), .2, .1)); shot('toy2', 0, .54, .96, 1.12, 210); clear()
    # signboard on two posts: board from z = 0 up, 3.3 wide
    bw = wood((.27, .150, .075), (.13, .064, .030), .9, .75, 0, wear=.22, bump=.010); bp = wood((.20, .11, .055), (.095, .045, .022), .9, .8, 2, wear=.2, bump=.010)
    for i in range(3): box(U(-.02, .02), 0, .02 + i * .53, 3.30 + U(-.06, .04), .10, .515, bw, bevel=.014)
    for s in (-1, 1): tube([(s * 1.28, .12, -2.2), (s * 1.28 + .02, .12, .6), (s * 1.28, .12, 1.72)], [.105, .10, .095], bp, 16); [ball((s * 1.28, -.055, .28 + i * .53), .035, plain((.02, .02, .022), .45, metal=.7), 8, 12, 1.) for i in range(3)]
    shot('sign', 0, -.20, 3.6, 4.1, 170); clear()
    # Santa's sleigh and a reindeer in eight strides, seen from the side, flying to the right
    red = plain((.40, .012, .016), .35, coat=.5); gold = metal((.85, .60, .25), .25, .2); red2 = plain((.46, .014, .018), .85, sheen=.5); furw = plain((.80, .80, .78), .95, sheen=.5); skin = plain((.62, .32, .22), .6, sss=.2, sssr=(.03, .01, .005), ssss=1.); lea = plain((.05, .028, .016), .6)
    side = [(-1.05, .30), (-1.12, .62), (-1.10, 1.02), (-.98, 1.10), (-.80, .98), (-.62, .74), (-.20, .66), (.42, .68), (.70, .84), (.92, 1.02), (1.05, .98), (1.02, .80), (.86, .52), (.62, .32)]
    for y0, y1 in ((-.42, -.36), (.36, .42)): n = len(side); mesh('s', [(x, y, z) for y in (y0, y1) for x, z in side], [tuple(range(n)), tuple(range(2 * n - 1, n - 1, -1))] + [(i, i + n, (i + 1) % n + n, (i + 1) % n) for i in range(n)], red)
    box(-.1, 0, .30, 1.7, .74, .06, red); tube([(x, -.44, z) for x, z in side[1:12]], .022, gold, 8); grid([[(x, y, z) for x, z in side[:4]] for y in (-.4, .4)], red); grid([[(x, y, z) for x, z in side[8:13]] for y in (-.4, .4)], red)
    for y in (-.36, .36): tube([(-1.15, y, .02), (-.6, y, 0), (.6, y, 0), (1.0, y, .06), (1.28, y, .24), (1.36, y, .46), (1.26, y, .60), (1.16, y, .54)], .028, gold, 10); [tube([(x, y, 0), (x * .95, y, .32)], .020, gold, 8) for x in (-.7, 0, .62)]
    P = []; [P.append([(-.62 + (.40 * math.sin(pi * min(1, t * .8 + .12)) ** .7 * (1 + .05 * math.sin(a * 6 + t * 5))) * math.cos(a), .36 * math.sin(pi * min(1, t * .8 + .12)) ** .7 * math.sin(a), .55 + t * 1.12) for a in np.arange(30) / 30 * tau]) for t in np.linspace(0, 1, 24)]; grid(P, plain((.17, .095, .045), .95), True)
    E_(.10, 0, .98, .30, red2, (1, .92, 1.15)); E_(.13, 0, 1.44, .155, skin); E_(.20, 0, 1.33, .165, furw, (.95, 1, 1.15)); E_(.13, 0, 1.52, .172, furw, (1, 1, .35)); tube([(.12, 0, 1.55), (.07, 0, 1.72), (-.06, 0, 1.82), (-.18, 0, 1.76)], [.155, .11, .07, .035], red2, 16); E_(-.20, 0, 1.73, .055, furw); E_(.10, 0, .80, .305, lea, (1, .95, .18)); tube([(.10, -.26, 1.18), (.34, -.32, 1.02), (.58, -.26, 1.10)], [.10, .085, .065], red2, 12); E_(.62, -.26, 1.12, .07, lea); E_(.55, -.26, 1.10, .078, furw, (.5, 1, 1)); E_(.28, -.05, 1.455, .032, plain((.70, .22, .16), .5))
    for s, c in ((.0, .3), (-.25, .1)): box(-.86 + s, -.1, 1.02 + c * .2, .28, .28, .30, plain(((.02, .10, .06) if s else (.05, .08, .24)), .4), .4, bevel=.01)
    shot('sleigh', .08, .93, 2.7, 1.95, 200); clear()
    hide_ = K(); hn = hide_.noise(hide_.P, 14., 5, .7); hide_ = hide_.out(hide_.pbr(hide_.mix(hn, (.235, .130, .065), (.135, .068, .032)), .9, sheen=.1)); pale = plain((.30, .205, .125), .9, sheen=.1); ant = plain((.40, .29, .18), .7); hoof = plain((.03, .02, .016), .5)
    for f in range(8):
        ph = f / 8 * tau; bob = .05 * math.sin(ph * 1 + .6); Z0 = 1.02 + bob; pit = .06 * math.sin(ph); R3 = lambda x, z: (x * math.cos(pit) - z * math.sin(pit), Z0 + x * math.sin(pit) + z * math.cos(pit))
        body = [(-.62, .04, .06), (-.60, .02, .16), (-.45, .02, .235), (-.15, -.01, .245), (.15, -.02, .255), (.38, .02, .25), (.52, .10, .18), (.60, .18, .10)]; tube([(R3(x, z)[0], 0, R3(x, z)[1]) for x, z, r in body], [r for _, _, r in body], hide_, 22)
        neck = [(.42, .08, .17), (.58, .28, .135), (.72, .48, .11), (.80, .60, .105)]; tube([(R3(x, z)[0], 0, R3(x, z)[1]) for x, z, r in neck], [r for _, _, r in neck], pale, 18); hd = [(.74, .62, .06), (.80, .63, .105), (.90, .60, .10), (1.03, .54, .072), (1.14, .49, .058), (1.18, .475, .02)]; tube([(R3(x, z)[0], 0, R3(x, z)[1]) for x, z, r in hd], [r for _, _, r in hd], hide_, 18); q = R3(1.18, .49); ball((q[0], 0, q[1]), .032 if f >= 0 else 0, hoof, 10, 12); q = R3(-.64, .10); ball((q[0], 0, q[1]), .075, furw, 10, 14, 1.2); q = R3(.88, .645); ball((q[0], -.092, q[1]), .016, hoof, 8, 10)
        for s in (-1, 1):
            A0 = [(.78, .70), (.70, .86), (.56, 1.02), (.50, 1.20), (.58, 1.34)]; tube([(R3(x, z)[0], s * (.05 + .16 * i / 4), R3(x, z)[1]) for i, (x, z) in enumerate(A0)], [.022, .020, .018, .014, .005], ant, 8)
            for x, z, dx, dz, t in ((.72, .83, .20, .10, .3), (.58, 1.00, .16, .16, .55), (.50, 1.16, -.14, .12, .8)): tube([(R3(x, z)[0], s * (.05 + .16 * t), R3(x, z)[1]), (R3(x + dx, z + dz)[0], s * (.08 + .16 * t), R3(x + dx, z + dz)[1])], [.014, .004], ant, 6)
            e = R3(.76, .70); tube([(e[0], s * .07, e[1]), (e[0] - .10, s * .17, e[1] + .04)], [.035, .006], hide_, 8)
            for hx, off, fr_ in ((.38, 0., 1), (-.48, pi * .9, 0)):   # gallop: front pair reaches as the hind pair pushes
                p = ph + off + s * .35; sw = math.sin(p) * .72 + (.18 if fr_ else -.12); kn = max(0, math.cos(p)) * 1.25 + .15; hp = R3(hx, -.10); a1 = -pi / 2 + sw; k1 = (hp[0] + .40 * math.cos(a1), hp[1] + .40 * math.sin(a1)); a2 = a1 - kn if fr_ else a1 - kn * .4 + (.35 if not fr_ else 0); k2 = (k1[0] + .40 * math.cos(a2), k1[1] + .40 * math.sin(a2)); tube([(hp[0], s * .10, hp[1] + .08), (hp[0], s * .115, hp[1] - .04), (k1[0], s * .11, k1[1]), (k2[0], s * .11, k2[1])], [.12, .10, .046, .030], hide_, 12); ball((k1[0], s * .11, k1[1]), .047, hide_, 8, 12); tube([(k2[0], s * .11, k2[1]), (k2[0] + .07 * math.cos(a2 + .3), s * .11, k2[1] + .07 * math.sin(a2 + .3))], [.034, .044], hoof, 10)
        q = [R3(.28, z) for z in (.262, .1, -.1, -.262)]; tube([(R3(.26 + .02 * math.cos(a), .262 * math.sin(a) - .02)[0], .262 * math.cos(a), R3(.26, .262 * math.sin(a) - .02)[1]) for a in np.linspace(0, tau, 30)], .022, red, 8); shot(f'deer{f}', .22, 1.10, 2.3, 2.3, 130); clear()
    json.dump(INFO, open(HERE + '/christmas_sprites.json', 'w')); print('SPRITES', len(INFO))
