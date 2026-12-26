from lib import *
def sky(k):
    x, y, z = k.sep(k.GEN); g = k.step((x * -.35 + y), .2, 1.); b = k.ramp(z, (0, (.52, .235, .085)), (.05, (.36, .19, .105)), (.12, (.155, .135, .120)), (.26, (.042, .074, .108)), (.6, (.010, .024, .052)), (1, (.004, .011, .030))); c, a = clouds(k, b, (-.2, 1.), .54, 1.0, (.42, .185, .090), (.050, .052, .060), .2, 11.); return c, 1.
world(sky, 'dusk')
def shore(x, y): e = 214 + 16 * np.sin(x * .021 + 1) + 26 * (fbm(x * .02, y * 0 + 3, 4, 2) - .5) - 40 * np.exp(-((x + 120) / 60) ** 2); return np.where(y > e, np.minimum(16, (y - e) * .16) * (.7 + .8 * fbm(x * .02, y * .02, 4, 5)) + .2, -3)
gk = K(); gm = gk.out(gk.pbr(gk.mix(gk.noise(gk.W, .3, 6), (.03, .035, .018), (.05, .042, .028)), .95)); terrain(shore, -420, 420, 120, 460, 300, 160, gm)
for i, (y, h, s) in enumerate(((900, 120, 3), (1700, 290, 8))): terrain(lambda x, yy: h * (.25 + 1.5 * np.clip(fbm(x / 420 + 7, yy / 600, 6, s) - .30, 0, 1)) * np.clip(1 - np.abs(yy - y) / (y * .28), 0, 1) - 4, -2600, 2600, y * .7, y * 1.3, 420, 60, plain((.022, .030, .036), .95))
nd = leafy((.010, .024, .012), (.018, .036, .018), .15, .8); tk = plain((.045, .032, .024), .9); fr = [fir(U(13, 17), nd, tk, dens=.42) for _ in range(5)]; hide(*fr)
for _ in range(1500): x = U(-330, 330); y = U(175, 330); z = float(shore(np.array(x), np.array(y))); (z > .1) and copy(pick(fr), (x, y, z - .3), (U(-.03, .03), U(-.03, .03), U(0, tau)), U(.7, 1.45))
wk = K(); a = wk.noise(wk.map(wk.W, (.55, 1, 1)), .35, 5, .6); b = wk.noise(wk.map(wk.W, (.7, 1, 1)), 2.6, 4, .6); mesh('water', [(-3000, -5, 0), (3000, -5, 0), (3000, 3000, 0), (-3000, 3000, 0)], [(0, 1, 2, 3)], wk.out(wk.pbr((.004, .009, .013), .035, ior=1.333, nrm=wk.bump(a * 1.1 + b * .16, .16, .42))), tag='water')
# cabins on the far shore
log = wood((.17, .085, .040), (.07, .034, .016), .4, .8); rf = plain((.045, .04, .038), .9)
for x, s in ((-96, 1.), (-40, .8), (62, 1.1), (118, .9), (24, .75)):
    y = 200.
    while float(shore(np.array(float(x)), np.array(y))) < 1.0 and y < 330: y += 1
    z = float(shore(np.array(float(x)), np.array(y))); w, d, h = 11 * s, 7 * s, 3.6 * s; box(x, y, z - 1, w, d, h + 1, log); mesh('r', [(-w * .56, -d * .65, 0), (w * .56, -d * .65, 0), (w * .56, 0, 3 * s), (-w * .56, 0, 3 * s), (w * .56, d * .65, 0), (-w * .56, d * .65, 0)], [(0, 1, 2, 3), (3, 2, 4, 5)], rf, loc=(x, y, z + h)); mesh('g', [(w * .5, -d * .5, 0), (w * .5, 0, 2.7 * s), (w * .5, d * .5, 0), (-w * .5, -d * .5, 0), (-w * .5, 0, 2.7 * s), (-w * .5, d * .5, 0)], [(0, 1, 2), (3, 4, 5)], log, loc=(x, y, z + h))
    with G('lamps'):
        for i in (-.32, -.05, .28): box(x + i * w, y - d / 2 - .05, z + 1.0 * s, 1.5 * s, .1, 1.5 * s, glow((1, .56, .22), 7))
        light('POINT', (x, y - d, z + 2), 260, (1, .56, .24), .3)
# the dock
pl = wood((.30, .245, .195), (.15, .115, .088), 1., .72, 0, wear=.5, bump=.003); post = wood((.17, .13, .10), (.085, .062, .046), 1., .85, 2, wear=.3)
for i in range(86): y = -.6 + i * .152; box(U(-.012, .012), y, .60 + U(-.003, .003), 2.5 + U(-.02, .02), .142, .038, pl, U(-.004, .004), bevel=.004)
for x in range(17): X0 = -3.4 + x * .43; y0 = 12.46; [box(X0 + U(-.004, .004), y0 + .152 * j, .60 + U(-.003, .003), .42, .142, .038, pl, bevel=.004) for j in range(17)]
for x in (-1.12, 1.12): box(x, 5.9, .43, .07, 13, .17, post)
for y in (1.6, 5.2, 8.8, 12.3): [lathe([(.085, 0), (.085, 2.0 if y > 2 else 1.25), (.07, 2.03 if y > 2 else 1.28), (.0001, 2.04 if y > 2 else 1.29)], post, (x, y, -1.2 + .25), 18) for x in (-1.32, 1.32)]
TP = [(-3.45, 12.6), (-3.45, 15.0), (3.55, 15.0), (3.55, 12.6)]
for x, y in TP: lathe([(.065, 0), (.06, 3.9), (.0001, 3.91)], post, (x, y, -1), 16)
filb = glow((1, .60, .26), 42); wire = plain((.01, .01, .01), .6)
def string(a, b, d, n):
    pts = sag(a, b, d, 40); tube(pts, .006, wire, 6)
    for i in range(n): p = pts[int((i + .5) / n * 40)]; lathe([(.0001, 0), (.014, -.004), (.016, -.04), (.0001, -.042)], wire, p, 10); q = (p[0], p[1], p[2] - .075); g = CUR[0]; ball(q, .030, filb, 8, 12, 1.15); light('POINT', q, 1.5, (1, .58, .26), .03, glossy=False)
with G('lamps'): string((*TP[0], 2.86), (*TP[1], 2.86), .16, 6); string((*TP[1], 2.86), (*TP[2], 2.86), .42, 15); string((*TP[2], 2.86), (*TP[3], 2.86), .16, 6); string((*TP[0], 2.86), (*TP[2], 2.86), .44, 13)
# two Adirondack chairs, a cooler, a small table
cw = [plain(c, .5, coat=.15) for c in ((.60, .58, .54), (.36, .045, .04))]
def chair(x, y, a, m):
    q = []; bx = lambda *b, **k: q.append(box(*b, m, **k))
    for i in range(7): t = (i - 3) / 3; q.append(box(t * .245, .30 + abs(t) * .0, .28, .075, .02, .86 - .17 * t * t, m, (-.42, 0, 0), bevel=.004))
    for i in range(6): q.append(box(0, -.28 + i * .10, .36 - i * .024, .56, .085, .02, m, (-.20, 0, 0), bevel=.004))
    for s in (-1, 1): bx(s * .33, -.02, .56, .13, .72, .022, bevel=.006); bx(s * .30, -.30, 0, .035, .10, .56); bx(s * .30, .28, .0, .035, .10, .57); q.append(box(s * .285, .05, .20, .03, .95, .11, m, (-.20, 0, 0)))
    o = join(q); o.location = (x, y, .64); o.rotation_euler = (0, 0, a)
chair(-1.75, 13.6, -.10, cw[0]); chair(-.55, 13.75, .12, cw[1]); box(-1.15, 13.45, .64, .38, .38, .42, pl, bevel=.006); bot = glass((.45, .22, .06)); [lathe([(.0001, 0), (.030, 0), (.031, .13), (.013, .18), (.013, .235), (.0001, .236)], bot, (-1.15 + dx, 13.4, 1.06), 24) for dx in (-.08, .07)]
box(1.9, 13.9, .64, .62, .38, .34, plain((.035, .10, .22), .4), .15, bevel=.02); box(1.9, 13.9, .98, .64, .40, .07, plain((.60, .60, .58), .4), .15, bevel=.02)
# flagpole at the end of the dock and a moored rowing boat
FXY = (3.30, 14.2); lathe([(.055, 0), (.034, 7.1), (.0001, 7.12)], plain((.55, .55, .55), .3, metal=.8), (*FXY, .64), 20); ball((*FXY, 7.84), .085, metal((.85, .6, .25), .25)); mark('flag', (*FXY, 7.62), (*FXY, 6.02), (FXY[0] + 2.9, FXY[1], 7.62)); mark('pole', (*FXY, .64))
bt = wood((.32, .13, .055), (.15, .055, .022), .8, .35, 0, coat=.5); H_ = []
for t in np.linspace(-1, 1, 25): w = .62 * (1 - abs(t) ** 2.6) + .02; H_.append([(t * 1.9, w * math.sin(a), .52 + .20 * t * t - .50 * math.cos(a) ** .8 * (1 - .55 * abs(t) ** 3)) for a in np.linspace(-pi / 2, pi / 2, 17)])
o = grid(H_, bt, loc=(-3.1, 7.4, -.12), rot=(0, 0, 1.25)); m = o.modifiers.new('s', 'SOLIDIFY'); m.thickness = .035
for t in (-.45, .15, .7): p = Vector((t * 1.9, 0, .36)); p.rotate(Euler((0, 0, 1.25))); box(-3.1 + p.x, 7.4 + p.y, .24, .24, 1.05 * (1 - abs(t) ** 2.6), .03, bt, 1.25)
tube(sag((-2.6, 9.1, .55), (-1.32, 8.8, .95), .16), .012, plain((.35, .30, .22), .9))
# lanterns standing on the dock
bk = plain((.015, .015, .015), .4, metal=.5)
for x, y in ((-1.02, 4.7), (1.03, 7.6), (-1.03, 10.6)):
    z = .64; box(x, y, z, .16, .16, .02, bk); box(x, y, z + .28, .17, .17, .02, bk, taper=.9); mesh('t', [(-.08, -.08, 0), (.08, -.08, 0), (.08, .08, 0), (-.08, .08, 0), (0, 0, .07)], [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)], bk, loc=(x, y, z + .30)); [box(x + a * .07, y + b * .07, z + .02, .012, .012, .26, bk) for a in (-1, 1) for b in (-1, 1)]; lathe([(.0001, 0), (.028, 0), (.028, .10), (.0001, .10)], plain((.85, .78, .62), .5, sss=.6, sssr=(.02, .01, .005), ssss=1.), (x, y, z + .02), 24)
    with G('lamps'): ball((x, y, z + .145), .010, glow((1, .62, .25), 260), 8, 10, 2.); light('POINT', (x, y, z + .15), 4.2, (1, .54, .20), .012, glossy=False)
with G('burst'): light('AREA', (0, 260, 190), 2.6e6, (1, 1, 1), 110, (0, 10, 0), glossy=False); light('POINT', (0, 60, 60), 7.0e4, (1, 1, 1), 12, glossy=False)
with G('spark'): light('POINT', (0, 2.6, 1.9), 42, (1, .78, .48), .05, glossy=False)
camera((0, -1.5, 2.05), (0, 20, 3.15), 25, 8., 9.); mark('hz', (0, 1e5, 2.05)); mark('far', (0, 200, 0)); mark('spark', (0, 2.6, 1.9))
finish({'water': (1, 0, 0), 'sky': (0, 0, 1)}, mist=(20, 2200), clamp=6.)
