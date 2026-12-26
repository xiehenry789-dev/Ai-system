from lib import *
LEAFY = MODE == 'sprite'
def sky(k): z = k.sep(k.GEN)[2]; return k.mix(.45, hdri(k, 'sunset', 1.2), k.ramp(z, (0, (1.05, .72, .42)), (.25, (.72, .66, .58)), (1, (.26, .38, .58)))), 1.05
def maple(n=180):   # outline of a sugar-maple leaf, points round the middle
    out = []; L = [(-90, .30, 0), (-52, .62, 1), (-24, .40, 0), (6, .93, 1), (34, .47, 0), (90, 1.12, 1), (146, .47, 0), (174, .93, 1), (204, .40, 0), (232, .62, 1), (270, .30, 0)]
    for (a0, r0, k0), (a1, r1, k1) in zip(L, L[1:]):
        for i in range(14):
            t = i / 14; r = r0 + (r1 - r0) * (t ** (1.7 if k1 else .62)); r *= 1 + .085 * (1 if (i // 2) % 2 else -1) * (1 if max(r0, r1) > .6 and .15 < t < .9 else 0); a = math.radians(a0 + (a1 - a0) * t); out.append((r * math.cos(a), r * math.sin(a)))
    return out
OUTL = maple()
def leafmat(c1, c2, c3):
    k = K(); x, y, _ = k.sep(k.P); r = (x * x + y * y) ** .5; a = k.math('ARCTAN2', y, x); vein = 0.
    for t in (90, 174, 6, 232, -52): w = math.radians(t); d = (x * math.sin(w) - y * math.cos(w)).abs(); f = (x * math.cos(w) + y * math.sin(w)) > 0.; q = x * math.cos(w) + y * math.sin(w); s2 = ((q * 7. + d * -6.).fract() - .5).abs(); vein = vein.max(k.step(d, .022, .006) * f) if vein != 0. else k.step(d, .022, .006) * f; vein = vein.max(k.step(s2, .045, .0) * .45 * f * (d < .30))
    n = k.noise(k.shift(k.P, k.vec(k.rnd * 40., 0., 0.)), 2.6, 6, .6); c = k.mix(k.step(n + r * .22, .42, .74), c1, c2); c = k.mix(k.step(k.noise(k.P, 9., 5), .62, .72) * .6, c, c3); c = k.mix(vein * .55, c, tuple(min(1, q * 1.5 + .06) for q in c1)); return k.out(k.blend(.38, k.pbr(c, .5, spec=.35, nrm=k.bump(vein * 1. + n * .4, .03)), k.n('BsdfTranslucent', {0: c}).outputs[0]))
LM = [leafmat(*c) for c in (((.62, .115, .018), (.42, .035, .012), (.20, .03, .012)), ((.72, .29, .030), (.60, .13, .018), (.30, .08, .02)), ((.74, .46, .055), (.70, .27, .030), (.35, .14, .03)), ((.40, .19, .075), (.26, .10, .04), (.12, .05, .025)))]
def leaf(m, curl, seed):
    n = len(OUTL); V = []; F = []; rg = 7; f = lambda x, y: curl * ((x * x) * .42 + .22 * y * abs(y)) + .06 * math.sin(x * 4 + seed) + .05 * math.sin(y * 5 + seed * 2)
    for j in range(1, rg + 1): t = j / rg; V += [(x * t, y * t, f(x * t, y * t)) for x, y in OUTL]
    V.append((0, 0, f(0, 0))); c = len(V) - 1; F += [(c, i, (i + 1) % n) for i in range(n)]
    for j in range(rg - 1): F += [(j * n + i, (j + 1) * n + i, (j + 1) * n + (i + 1) % n, j * n + (i + 1) % n) for i in range(n)]
    a = mesh('lf', V, F, m, True); b = tube([(0, -.28, f(0, -.28)), (.02, -.75, -.05), (.06, -1.15, .02)], [.022, .018, .026], plain((.32, .12, .03), .6), 6); return join([a, b])
if LEAFY:   # eight leaves seen flat on, for the live ones
    world(lambda k: ((.8, .8, .8), 1.), 'sky')
    with G('sun'): light('SUN', (-1, 2, 3), 2.2, (1, .95, .88), .02, (0, 0, 0))
    for i in range(8): o = leaf(LM[(0, 1, 2, 3, 1, 0, 2, 1)[i]], .25, i * 1.7); o.location = ((i % 4 - 1.5) * 2.5, (.5 - i // 4) * 2.5, 0); o.rotation_euler = (0, 0, U(-.1, .1))
    sc.render.film_transparent = True; camera((0, 0, 40), (0, .0001, 0), 36 * 40 / 10.); sc.camera.rotation_mode = 'XYZ'; sc.camera.rotation_euler = (0, 0, 0); finish(); sys.exit()
world(sky, 'sky')
with G('sun'): light('SUN', (-6.4, 9.5, 5.0), 8.5, (1, .72, .42), .014, (0, 0, 0))
top = wood((.36, .215, .115), (.18, .095, .046), 1., .55, 0, wear=.18, coat=.12, bump=.003)
for i in range(7): box(U(-.012, .012), -.50 + i * .162, -.042, 2.6, .1575, .042, top, bevel=.005)
# pumpkins, squash, corn, a pie, apples, a storm lantern
def pumpkin(x, y, r, sq, c1, c2, ribs=11, z=0., tilt=(0, 0)):
    k = K(); sk = k.noise(k.P, 1.6 / r, 7, .65); m = k.out(k.pbr(k.mix(k.step(sk, .35, .7), c1, c2), .36, coat=.3, sss=.08, sssr=(.02, .006, .002), ssss=1., nrm=k.bump(sk, .004))); n, q = 180, 60; P = []; sd = U(0, 6)
    for j in range(q + 1):
        t = pi * j / q; row = []
        for a in np.arange(n) / n * tau: rb = 1 - .12 * abs(math.cos(a * ribs / 2 + sd)) ** 6 * math.sin(t) ** .7 - .035 * math.sin(a * 2 + sd); w = r * rb * (math.sin(t) ** .78 + 1e-4); row.append((w * math.cos(a), w * math.sin(a), r * sq - r * sq * math.cos(t) - (.22 if t > pi / 2 else -.10) * r * math.exp(-(w / r / .30) ** 2)))
        P.append(row)
    grid(P, m, True, loc=(x, y, z), rot=(*tilt, 0)); st = wood((.27, .23, .11), (.11, .09, .045), 8., .8, 2); tp = z + 1.80 * r * sq; tube([(x, y, tp - .05 * r), (x + .04 * r, y, tp + .13 * r), (x + .16 * r, y - .03 * r, tp + .30 * r), (x + .24 * r, y - .05 * r, tp + .36 * r)], [.17 * r, .095 * r, .085 * r, .11 * r], st, 11)
O1, O2 = (.68, .215, .022), (.46, .115, .012); pumpkin(-.62, .30, .155, .78, O1, O2); pumpkin(-.345, .40, .105, .92, (.72, .60, .40), (.52, .42, .26), 9); pumpkin(-.80, .02, .080, .70, (.60, .16, .02), (.34, .07, .01), 9); pumpkin(.80, .36, .135, .85, (.36, .40, .28), (.18, .22, .15), 13); pumpkin(.62, .47, .095, .80, O1, O2, 10)
PX, PY = .20, .09; tin = metal((.62, .60, .57), .28, .5, 40.); lathe([(.0001, .003), (.108, .003), (.137, .034), (.143, .036), (.143, .033), (.110, 0), (.0001, 0)], tin, (PX, PY, 0), 96)
cr = K(); cn = cr.noise(cr.P, 22., 7, .65); cz = cr.sep(cr.P)[2]; crust = cr.out(cr.pbr(cr.mix(cr.step(cn, .38, .66), (.62, .345, .125), (.36, .145, .035)), .46, coat=.35, coatr=.2, sss=.1, sssr=(.01, .005, .002), ssss=1., nrm=cr.bump(cn, .003))); fl = K(); fn = fl.noise(fl.P, 34., 6); fill = fl.out(fl.pbr(fl.mix(fn, (.26, .045, .012), (.10, .012, .006)), .10, coat=.7, nrm=fl.bump(fn, .006)))
lathe([(.0001, .033), (.06, .034), (.125, .030)], fill, (PX, PY, 0), 64); P = []
for t in np.arange(10) / 10 * tau: P.append([((.131 + (.0095 + .003 * math.cos(a * 34)) * math.cos(t)) * math.cos(a), (.131 + (.0095 + .003 * math.cos(a * 34)) * math.cos(t)) * math.sin(a), .038 + (.0085 + .0035 * math.sin(a * 34)) * math.sin(t)) for a in np.arange(272) / 272 * tau])
P.append(P[0]); grid(P, crust, True, loc=(PX, PY, 0))
for s in range(2):
    for i in range(7):
        c = (i - 3) * .034; L_ = math.sqrt(max(0, .127 ** 2 - c * c)); n = 36; rows = [[], []]
        for j in range(n + 1): u = -L_ + 2 * L_ * j / n; w = math.sin((u / .034 + s) * pi + i * pi) * .0028; z = .039 + .012 * (1 - (u * u + c * c) / .0165) + w; [rows[e].append(((u, c + d, z) if s == 0 else (c + d, u, z))) for e, d in ((0, -.0105), (1, .0105))]
        o = grid(rows, crust, loc=(PX, PY, 0), rot=(0, 0, .5)); m = o.modifiers.new('s', 'SOLIDIFY'); m.thickness = .0050; b = o.modifiers.new('b', 'BEVEL'); b.width = .0018; b.segments = 2
ker = [plain(c, .25, coat=.5) for c in ((.70, .40, .05), (.52, .10, .02), (.24, .03, .035), (.74, .58, .22), (.10, .03, .05))]; husk = leafy((.52, .42, .22), (.62, .52, .30), .35, .7)
def corn(x, y, a, s):
    L = .165; q = []; kk = ball((0, 0, 0), .0052, ker[0], 7, 9); kk.scale = (1, 1, .8); ks = []
    for m in ker: o = ball((0, 0, 0), .0052, m, 7, 9); hide(o); ks.append(o)
    hide(kk); d = Vector((math.cos(a), math.sin(a), 0)); sd = Vector((-d.y, d.x, 0))
    for i in range(27):
        u = i / 26; r = .0215 * (1 - .55 * u ** 3) * (.90 + .1 * math.sin(pi * min(1, u * 3)))
        for j in range(14): b = j / 14 * tau + (i % 2) * .05; p = Vector((x, y, .024)) + d * (u * L) + sd * math.cos(b) * r + Vector((0, 0, math.sin(b) * r)); copy(pick(ks[:4] if s else ks), tuple(p), (0, 0, a), (1.05, 1., 1.))
    for j in range(7):
        b = j / 7 * tau; P = []
        for t in np.linspace(0, 1, 14): w = .017 * math.sin(pi * (t * .80 + .16)); r = .020 + .040 * t * t; c = Vector((x, y, .024)) + d * (-.01 - t * .115) + (sd * math.cos(b) + Vector((0, 0, max(-.35, math.sin(b))))) * r; P.append([tuple(c + (sd * -math.sin(b) + Vector((0, 0, math.cos(b)))) * w * u + d * .006 * math.sin(u * 4 + j)) for u in np.linspace(-1, 1, 6)])
        grid([[(px, py, max(.002, pz)) for px, py, pz in row] for row in P], husk)
corn(-.30, .02, .35, 1); corn(-.24, -.10, .10, 0); corn(-.36, .13, .62, 0)
ap = K(); an = ap.noise(ap.map(ap.P, (30, 30, 5)), 1., 6); apple = ap.out(ap.pbr(ap.mix(ap.step(an, .35, .7), (.46, .016, .014), (.60, .24, .05)), .22, coat=.4)); 
for x, y, r in ((.52, -.03, .040), (.60, .045, .041), (.565, -.115, .038)): P = [(max(1e-4, r * (math.sin(t) ** .85) * (1 + .10 * math.cos(t) * -1)), r * .92 - r * .92 * math.cos(t) - (.30 if t > pi / 2 else -.2) * r * math.exp(-((math.sin(t)) / .28) ** 2)) for t in np.linspace(0, pi, 40)]; lathe(P, apple, (x, y, 0), 48, rot=(U(-.25, .25), U(-.25, .25), 0)); tube([(x, y, r * 1.45), (x + .004, y, r * 1.8), (x + .010, y, r * 2.1)], .0016, tk := plain((.09, .05, .02), .8), 6)
LX, LY = -.085, .40; bk = plain((.020, .019, .018), .42, metal=.6); lathe([(.0001, 0), (.075, 0), (.078, .012), (.060, .035), (.045, .045), (.0001, .046)], bk, (LX, LY, 0), 64); lathe([(.046, .046), (.058, .09), (.060, .12), (.050, .17), (.040, .19), (.038, .19), (.048, .17), (.058, .12), (.056, .09), (.044, .046)], glass(), (LX, LY, 0), 80); lathe([(.042, .188), (.056, .192), (.050, .215), (.030, .245), (.028, .262), (.0001, .264)], bk, (LX, LY, 0), 64); [tube([(LX + s * .070, LY, .02), (LX + s * .082, LY, .12), (LX + s * .066, LY, .205), (LX + s * .03, LY, .25)], .004, bk) for s in (-1, 1)]; tube([(LX + .085 * math.cos(a), LY, .22 + .13 * math.sin(a)) for a in np.linspace(-.2, pi + .2, 30)], .003, bk)
with G('lamp'): light('POINT', (LX, LY, .095), 1.1, (1, .52, .18), .008, glossy=False)
mark('flame', (LX, LY, .068), (LX, LY, .112)); mark('pie', (PX, PY, .05), (PX + .14, PY, .04)); mark('table', (0, .62, 0), (0, -.5, 0))
# the maple, the grove, the ground
lv = [leaf(LM[i % 4], U(-.1, .5), i * 2.3) for i in range(8)]; hide(*lv)
for x, y, a in ((-.06, -.17, .4), (.36, -.24, 2.), (-.52, -.20, 4.1), (.70, .16, 5.), (-.12, .34, 1.1), (.93, -.10, 3.), (-.92, -.17, .2), (.02, .20, 2.6)): copy(pick(lv), (x, y, .0065), (U(-.10, .10), U(-.10, .10), a), U(.034, .046))
GZ = -.76; bark = K(); bn = bark.noise(bark.map(bark.P, (7, 7, 1.1)), 1.2, 8, .7, .5); bark = bark.out(bark.pbr(bark.mix(bn, (.17, .125, .09), (.045, .032, .024)), .92, nrm=bark.bump(bn, .05)))
def trunk(x, y, h, r, sd):
    random.seed(sd); V = []; dx, dy = U(-.04, .04), U(-.02, .02); pts = [(x + dx * t * h + .06 * math.sin(t * 5 + sd), y + dy * t * h, GZ - .1 + t * h) for t in np.linspace(0, 1, 18)]; tube(pts, [r * (1.5 * math.exp(-t * 14) + 1 - .45 * t) for t in np.linspace(0, 1, 18)], bark, 18)
    for i in range(7): t = U(.42, .95); p = Vector(pts[int(t * 17)]); d = Vector((U(-1, 1), U(-1, .6), U(.25, .8))).normalized(); L = U(.7, 1.9) * h * .16; tube([tuple(p + d * L * q + Vector((0, 0, -.18 * L * q * q))) for q in np.linspace(0, 1, 9)], [r * .30 * (1 - q * .85) for q in np.linspace(0, 1, 9)], bark, 9)
trunk(-1.95, 4.1, 6.5, .23, 2); trunk(2.7, 6.2, 7, .20, 5); trunk(.75, 9.5, 8, .19, 7); trunk(-4.2, 8.5, 8, .22, 9); trunk(5.4, 10, 8, .2, 11); trunk(-1.0, 13, 9, .2, 13); trunk(3.2, 14, 9, .2, 15); trunk(-6.5, 14, 9, .22, 17); trunk(7.5, 15, 9, .22, 19); random.seed(5)
tl = [leafmat(*c) for c in (((.72, .24, .026), (.62, .12, .018), (.4, .07, .02)), ((.76, .42, .05), (.72, .25, .03), (.4, .15, .03)), ((.60, .10, .016), (.42, .04, .012), (.2, .03, .01)))]
def spray(n, r, l, mt):
    V, F = [], []; m = len(OUTL) // 5; o_ = OUTL[::5]
    for _ in range(n): d = Vector((U(-1, 1), U(-1, 1), U(-.8, .8))).normalized() * r * R() ** .33; q = Euler((U(-.9, .9), U(-.9, .9), U(0, 6))).to_matrix(); s = l * U(.7, 1.2); b = len(V); V += [tuple(d + q @ Vector((x * s, y * s, -.25 * s * (x * x)))) for x, y in o_]; F.append(tuple(range(b, b + len(o_))))
    return mesh('spray', V, F, mt)   # shadows of the crowns are left out so the low sun reaches the table
sp = [spray(420, .62, .075, tl[i % 3]) for i in range(6)]; hide(*sp)
for (x, y, z), n, w in (((-1.9, 4.1, 2.35), 34, (1.7, 1.2, .72)), ((2.7, 6.2, 2.9), 36, (2.1, 1.5, 1.0)), ((.75, 9.5, 3.5), 34, (2.4, 1.5, 1.2)), ((-4.2, 8.5, 3.2), 36, (2.4, 1.5, 1.2)), ((5.4, 10, 3.6), 32, (2.4, 1.5, 1.3)), ((-1., 13, 3.9), 34, (3, 1.5, 1.6)), ((3.4, 14, 3.9), 34, (3, 1.5, 1.6)), ((-6.5, 14, 3.6), 34, (3, 1.5, 1.7)), ((8, 15, 3.6), 34, (3, 1.5, 1.7))):
    for _ in range(n): copy(pick(sp), (x + random.gauss(0, .55) * w[0], y + random.gauss(0, .5) * w[1], z + random.gauss(0, .6) * w[2]), (U(-.4, .4), U(-.4, .4), U(0, 6)), U(.8, 1.35))
for _ in range(230): x = U(-17, 17); y = U(17, 24); copy(pick(sp), (x, y, U(-.3, 6)), (U(0, 6), U(0, 6), U(0, 6)), U(1.4, 2.4))
k = K(); n = k.noise(k.W, 1.4, 7); mesh('gr', [(-60, .6, GZ), (60, .6, GZ), (60, 90, GZ), (-60, 90, GZ)], [(0, 1, 2, 3)], k.out(k.pbr(k.mix(n, (.11, .085, .028), (.17, .10, .03)), .95))); gm = leafy((.13, .14, .030), (.24, .20, .055), .45, .6); tf = [blades(30, .13, .15, .003, gm, .8) for _ in range(4)]; hide(*tf); scatter(tf, [(U(-1, 1) * (1.2 + y * .75), y) for y in (1.1 + 14 * R() ** 1.6 for _ in range(4200))], (.6, 1.4), ground=lambda x, y: GZ)
for _ in range(9000): y = 1.0 + 15 * R() ** 1.7; copy(pick(lv), (U(-1, 1) * (1.2 + y * .75), y, GZ + U(.02, .10)), (U(-.6, .6), U(-.6, .6), U(0, 6)), U(.045, .075))
for o in col.objects:
    if o.type == 'MESH' and o.data.name.startswith('spray'): o.visible_shadow = False
camera((0, -1.36, .40), (0, .30, .135), 34, 4., 1.45); finish({}, mist=(0, 30), clamp=6.)
