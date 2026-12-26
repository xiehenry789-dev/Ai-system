from lib import *
def sky(k):
    x, y, z = k.sep(k.GEN); b = k.ramp(z, (0, (.62, .72, .82)), (.12, (.36, .52, .74)), (.45, (.115, .24, .50)), (1, (.05, .12, .32))); c, a = clouds(k, b, (-.35, -1.0), .445, .62, (1.75, 1.62, 1.42), (.255, .30, .38), .15, 11.6); return c, 1.
world(sky, 'sky')
SUN = Vector((-40, -100, 50))
with G('sun'): light('SUN', SUN, 7.5, (1, .86, .66), .009, (0, 0, 0))
# land: a clover hilltop looking down over hedged fields to cliffs and the sea
SS = lambda t: np.clip(t, 0, 1) ** 2 * (3 - 2 * np.clip(t, 0, 1)); FW, FH = 34., 44.
def coast(x, y): return (x + 60 - (y - 60) * .42 + 34 * np.sin(y * .0205 + .5) + 14 * np.sin(y * .057) + 20 * (fbm(x * .02, y * .02, 4, 5) - .5)) / 6.
def land(x, y):
    x, y = np.asarray(x, 'f8'), np.asarray(y, 'f8'); k = SS((y + .10 * x - 5.2) / 46); v = -21 + 26 * (fbm(x * .0085 + 3, y * .0085, 4, 2) - .45) + 34 * SS((x - 60) / 260) + 30 * SS((y - 260) / 500) * SS((x + 20) / 200) + (.45 + 1.1 * fbm(x * .011, y * .011, 6, 9)) * 120 * np.exp(-((x - 400) / 175) ** 2 - ((y - 660) / 170) ** 2) + (.45 + 1.1 * fbm(x * .010, y * .010, 6, 4)) * 105 * np.exp(-((x - 215) / 95) ** 2 - ((y - 900) / 150) ** 2) + 12 * np.exp(-((x + 30) / 26) ** 2 - ((y - 128) / 30) ** 2)
    c = SS(coast(x, y)); r = SS((y - 40) / 25); return .10 * (fbm(x * .55, y * .55, 3, 1) - .5) + k * (v * (1 - r + r * c) + r * (1 - c) * (-50 + 6 * fbm(x * .08, y * .08, 4, 3)))
wx = lambda y, s=np.sin: 8 * s(y * .031) + 4 * s(y * .083 + 1); wy = lambda x, s=np.sin: 8 * s(x * .027 + 2) + 4 * s(x * .069)
gk = K(); gx, gy, gz = gk.sep(gk.W); up = gk.sep(gk.n('NewGeometry').outputs['Normal'])[2]; fx = (gx + (gy * .031).sin() * 8 + (gy * .083 + 1).sin() * 4) / FW; fy = (gy + (gx * .027 + 2).sin() * 8 + (gx * .069).sin() * 4) / FH; n1 = gk.noise(gk.W, .9, 8, .7); n2 = gk.noise(gk.W, .05, 5)
h1 = gk.hash(fx.floor(), fy.floor(), 3.); h2 = gk.hash(fx.floor(), fy.floor(), 9.); fc = gk.mix(h1, (.040, .115, .014), (.135, .215, .030)); fc = gk.mix(h2 > .72, fc, (.27, .23, .065)); fc = gk.mix(h2 < .10, fc, (.115, .075, .040)); st_ = ((fx * 3.1 + fy * 2.3 * (h1 - .5)) * 7.).sin(); fc = gk.mix((st_ * .5 + .5) * .16, fc, (.03, .06, .01)); fc = gk.mix(n1 * .5, fc, (.035, .075, .012)); fc = gk.mix(gk.step(n2, .5, .72) * .35, fc, (.17, .19, .05)); far = gk.step(gz, 14., 44.); fc = gk.mix(far, fc, gk.mix(n1, (.10, .105, .045), (.075, .055, .045))); near = gk.step(gy, 40., 18.); fc = gk.mix(near, fc, gk.mix(n1, (.05, .12, .018), (.10, .17, .03)))
rk = gk.mix(gk.noise(gk.map(gk.W, (.12, .12, 1.3)), .5, 9, .7), (.27, .24, .20), (.055, .05, .046)); fc = gk.mix(gk.step(up, .84, .66), fc, rk); gm = gk.out(gk.pbr(fc, .95, spec=.1, nrm=gk.bump(n1, .25)))
terrain(land, -420, 620, .2, 1150, 700, 760, gm, 2.2)
hl = leafy((.022, .055, .012), (.050, .095, .020), .3, .7)
def shrub(n, r, l):
    V, F = [], []
    for _ in range(n): d = Vector((U(-1, 1), U(-1, 1), U(-.7, 1))).normalized() * r * R() ** .3; q = Euler((U(0, 6), U(0, 6), U(0, 6))).to_matrix(); b = len(V); V += [tuple(d + q @ Vector(p) * l) for p in ((0, -.5, 0), (.3, 0, .06), (0, .6, 0), (-.3, 0, .06))]; F.append((b, b + 1, b + 2, b + 3))
    return mesh('shrub', V, F, hl)
sh = [shrub(520, 1., .34) for _ in range(5)] if MODE != 'sprite' else []; hide(*sh)
def hedge(x, y):
    if y > 26 and coast(x, y) > 1.3 and (z := float(land(x, y))) < 34:
        t = R() < .035; k = U(2.0, 4.2) if t else U(.65, 1.25) * (1 + y / 900); copy(pick(sh), (x, y, z + (k * .9 if t else k * .35)), (U(0, 6), U(-.3, .3), U(0, 6)), (k, k, k * U(.8, 1.1)))
if MODE != 'sprite':
    for i in range(-14, 20):
        y = 20.
        while y < 640: hedge(i * FW - wx(y) + U(-.4, .4), y); y += U(.8, 1.7) * (1 + y / 260)
    for j in range(0, 16):
        x = -420.
        while x < 520: y = j * FH - wy(x); abs(x) < 30 + y * .8 and hedge(x, y + U(-.4, .4)); x += U(.8, 1.7) * (1 + max(0, y) / 260)
    for _ in range(90): x, y = U(-260, 420), U(60, 620); hedge(x, y); hedge(x + 3, y + 2)
sk = K(); mesh('sea', [(-9000, 20, -44), (9000, 20, -44), (9000, 40000, -44), (-9000, 40000, -44)], [(0, 1, 2, 3)], sk.out(sk.pbr((.012, .045, .062), .14, ior=1.33, nrm=sk.bump(sk.noise(sk.map(sk.W, (.5, 1, 1)), .16, 7, .65), 1.3, .8))))
# clover
clv = K(); uu, vv, _ = clv.sep(clv.UV); ch = clv.step(((vv - .52 - (uu - .5).abs() * -.42)).abs(), .085, .02); cc = clv.mix(clv.rnd, (.040, .150, .022), (.085, .235, .040)); cc = clv.mix(ch * .42, cc, (.24, .40, .16)); cc = clv.mix(clv.step((uu - .5).abs(), .018, .004) * .5, cc, (.17, .30, .08)); clv = clv.out(clv.blend(.42, clv.pbr(cc, .48, spec=.35, sheen=.15), clv.n('BsdfTranslucent', {0: clv.mix(.35, cc, (.75, 1., .2), 'MULTIPLY')}).outputs[0])); stm = plain((.10, .20, .05), .5)
def clover(n=3, s=.021, stalk=.085):
    os_ = []
    for i in range(n):
        a = i / n * tau + U(-.1, .1); P = []; t_ = U(.05, .30)
        for v in np.linspace(0, 1, 11):
            row = []
            for u in np.linspace(-1, 1, 11): w = s * (.62 * math.sin(pi * min(1, v * .62 + .02)) ** .8) * 1.02; r = s * v * 1.02 * (1 - (.20 * math.exp(-(u * 3.2) ** 2)) * SS((v - .7) / .3)) - s * .16 * u * u * v; row.append(((r + .001) * math.cos(a) - u * w * math.sin(a), (r + .001) * math.sin(a) + u * w * math.cos(a), r * t_ + abs(u) * s * .13 * v - v * v * s * .14))
            P.append(row)
        os_.append(grid(P, clv))
    b = U(-.02, .02); os_.append(tube([(b, b * .4, -stalk), (b * .4, 0, -stalk * .45), (0, 0, .0005)], .0009, stm, 5)); return join(os_)
if MODE == 'sprite':
    o = clover(4, .5, 1.2); o.rotation_euler = (.62, .10, .5); sc.render.film_transparent = True; camera((0, -4, 1.1), (0, 0, -.12), 100); [setattr(q, 'visible_camera', q is o) for q in col.objects if q.type == 'MESH']; finish()
else:
    cl = [clover(3, U(.018, .024)) for _ in range(9)]; hide(*cl); PXY = (.98, 3.0)
    def spots(n, y0, y1, p): 
        for _ in range(n):
            y = y0 + (y1 - y0) * R() ** p; x = U(-1, 1) * (.25 + y * .78)
            if (x - PXY[0]) ** 2 + (y - PXY[1]) ** 2 > .055: yield x, y
    for x, y in spots(26000, 1.5, 8.8, 1.3): d = .5 + .5 * math.sin(x * 3.1 + y * 1.7) * math.sin(y * 2.3 - x); copy(pick(cl), (x, y, float(land(x, y)) + U(.045, .088) + .03 * d), (U(-.28, .28) + .12, U(-.28, .28), U(0, tau)), U(.75, 1.35))
    gr = leafy((.060, .150, .020), (.12, .22, .040), .45, .5); tf = [blades(26, .07, .17, .0022, gr, .65) for _ in range(5)]; tb = [blades(40, .30, .24, .006, gr, .7) for _ in range(4)]; hide(*tf, *tb)
    scatter(tf, list(spots(2200, 1.6, 10, 1.2)), (.45, 1.0), ground=land); scatter(tb, [(U(-1, 1) * (1 + y * .8), y) for y in (6.5 + 22 * R() ** 1.4 for _ in range(9000))], (.35, .8), ground=land)
    daisy = plain((.82, .82, .78), .6); yel = plain((.85, .55, .04), .6); dz = join([mesh('d', [(0, 0, 0)] + [(.011 * (1 if i % 2 else .62) * math.cos(i / 26 * tau), .011 * (1 if i % 2 else .62) * math.sin(i / 26 * tau), .0012) for i in range(26)], [(0, i + 1, (i + 1) % 26 + 1) for i in range(26)], daisy), ball((0, 0, .001), .0036, yel, 8, 12, .6), tube([(0, 0, 0), (.002, 0, -.12)], .0007, stm, 5)]); hide(dz)
    for x, y in spots(260, 1.7, 9, 1.1): copy(dz, (x, y, float(land(x, y)) + U(.12, .17)), (U(-.35, .1) + .25, U(-.25, .25), 0), U(.9, 1.4))
    # dry-stone wall and the ruined tower house
    st = stone((.215, .20, .175), (.105, .10, .092), 1.2, .92, .03, moss=(.10, .13, .035)); st2 = stone((.27, .26, .235), (.14, .135, .125), 2., .95, .03)
    for i in range(2100):
        t = R(); x = 2.2 + 17 * t; y = 9.2 + 7.5 * t + .5 * math.sin(t * 7); q = int(U(0, 5)); a = math.atan2(7.5 + 3.5 * math.cos(t * 7), 17); s_ = U(.085, .17); w = .17 * (1.25 - q * .13); o = U(-w, w); m = ball((x - math.sin(a) * o, y + math.cos(a) * o, float(land(x, y)) + .08 + q * .155), s_, pick((st, st, st2)), 5, 8); m.scale = (U(1., 1.6), U(.8, 1.2), U(.55, .8)); m.rotation_euler = (U(-.3, .3), U(-.3, .3), a + U(-.4, .4)); m.data.shade_flat(); e = m.modifiers.new('b', 'BEVEL'); e.width = .02; e.segments = 2
    TX, TY = -30, 128; tz = float(land(TX, TY)); tw = K(); br = tw.n('TexBrick', {'Vector': tw.map(tw.P, rot=(pi / 2, 0, 0)), 'Scale': .9, 'Color1': (.27, .25, .22), 'Color2': (.19, .175, .155), 'Mortar': (.12, .11, .10), 'Mortar Size': .03}).outputs[0]; tw = tw.out(tw.pbr(tw.mix(tw.noise(tw.P, .5, 6) * .6, br, (.12, .13, .08)), .95, nrm=tw.bump(tw.noise(tw.P, 2., 6), .25))); dk = plain((.004, .004, .004), 1)
    box(TX, TY, tz - 2, 10, 9, 19, tw, .25); [box(TX + math.cos(.25) * (i * 2.5 - 3.75), TY + math.sin(.25) * (i * 2.5 - 3.75) - 4.2 * math.cos(.25), tz + 17, 1.4, .9, 1.7 * (1 if i != 2 else .4), tw, .25) for i in range(4)]; box(TX + 9.5, TY + 2.6, tz - 2, 10, 7, 8, tw, .25, .92); [box(TX + a, TY - 4.65 + a * .25, tz + z, .8, .5, 2.0, dk, .25) for a, z in ((-2, 11.5), (2, 11.5), (0, 5.5))]
    wool = K(); wool = wool.out(wool.pbr((.68, .65, .58), .95, sheen=.5, nrm=wool.bump(wool.noise(wool.P, 9., 4), .08))); blk = plain((.02, .018, .016), .8)
    for i in range(17): y = U(30, 120); x = U(-.16, .5) * y; z = float(land(x, y)); a = U(0, tau); q = [ball((0, 0, .78), .42, wool, 10, 14)]; q[0].scale = (1.35, .92, .9); q.append(ball((.62, 0, .88 if i % 2 else .42), .17, blk, 8, 10)); q += [box(dx, dy, 0, .09, .09, .5, blk) for dx in (-.32, .32) for dy in (-.17, .17)]; o = join(q); o.location = (x, y, z); o.rotation_euler = (0, 0, a)
    # the pot
    iron = K(); inn = iron.noise(iron.P, 26., 8, .7); iron = iron.out(iron.pbr(iron.mix(iron.step(inn, .55, .75) * .5, (.022, .021, .021), (.10, .045, .022)), .52, metal=.55, nrm=iron.bump(inn, .003))); px, py = PXY; pz = float(land(px, py)) + .03; r = .27
    lathe([(.0001, 0), (.14, .012), (.235, .075), (.272, .165), (.262, .25), (.222, .315), (.212, .335), (.235, .352), (.246, .366), (.243, .378), (.226, .376), (.205, .345), (.205, .30), (.0001, .29)], iron, (px, py, pz), 128)
    for s in (-1, 1): tube([(px + s * .235, py, pz + .30), (px + s * .315, py, pz + .315), (px + s * .315, py, pz + .235), (px + s * .262, py, pz + .215)], .013, iron, 12)
    gd = K(); gn = gd.noise(gd.P, 60., 5); gd = gd.out(gd.pbr(gd.mix(gn * .5, (.95, .62, .18), (.62, .34, .07)), gn * .16 + .13, metal=1., nrm=gd.bump(gd.noise(gd.P, 160., 4), .0008)))
    coin = lathe([(.0001, .0010), (.0150, .0010), (.0155, .0019), (.0178, .0019), (.0182, .0014), (.0182, -.0014), (.0178, -.0019), (.0155, -.0019), (.0150, -.0010), (.0001, -.0010)], gd, (0, -9999, 0), 40)
    for i in range(560): a = U(0, tau); q = math.sqrt(R()) * .205; z = pz + .315 + .115 * (1 - (q / .21) ** 2) + U(-.010, .006); copy(coin, (px + q * math.cos(a), py + q * math.sin(a), z), (U(-.75, .75), U(-.75, .75), U(0, 6)), 1.25)
    for x, y in ((-.30, -.24), (-.20, -.36), (-.42, -.10), (.02, -.40), (.31, -.25), (-.10, -.46), (.18, -.40)): copy(coin, (px + x, py + y, float(land(px + x, py + y)) + .135), (U(-.5, .3) + .4, U(-.5, .5), 0), 1.25)
    camera((0, 0, 1.30), (0, 10, .98), 26, 11., 3.4); mark('pot', (px, py, pz + .42), (px - .25, py, pz + .36), (px + .25, py, pz + .36), (px, py, pz)); mark('hz', (0, 1e5, 1.30)); mark('sun', tuple(-SUN * 100))
    for i in range(14): x, y = [q for q in spots(1, 2.3, 4.2, 1.)][0] if True else 0; mark(f'c{i}', (x, y, float(land(x, y)) + .13))
    finish({'sky': (0, 0, 1)}, mist=(4, 1400), clamp=6.)
