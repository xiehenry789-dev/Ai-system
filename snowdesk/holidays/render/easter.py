from lib import *
def sky(k): return k.mix(.62, hdri(k, 'park', 2.2), (1.02, .97, .88)), .72
world(sky, 'sky')
with G('sun'): light('SUN', (-3.2, 3.6, 3.6), 5.2, (1, .86, .66), .012, (0, 0, 0))
top = wood((.40, .285, .175), (.20, .125, .068), 1., .66, 0, wear=.55, bump=.002)
for i in range(8): box(U(-.01, .01), -.52 + i * .128, -.030, 1.9, .1245, .030, top, bevel=.003)
def egg_prof(h, w, n=40): return [(max(1e-5, w / 2 * math.sin(a) * (1 + .14 * math.cos(a))), h / 2 - h / 2 * math.cos(a)) for a in np.linspace(0, pi, n)]
shell = K(); sn = shell.noise(shell.P, 900., 3); shell = shell.out(shell.pbr((.80, .775, .735), .42, sss=.25, sssr=(.006, .004, .003), ssss=1., nrm=shell.bump(sn, .00006), spec=.4)); cupw = wood((.36, .20, .095), (.19, .09, .04), 3., .5)
for i in range(5):
    x, y = (i - 2) * .136, (.0, .012, -.006, .014, .002)[i]; h = (.094, .099, .101, .097, .093)[i]; o = lathe(egg_prof(h, h * .735), shell, (x, y, .012), 96, tag=f'egg{i}'); o.rotation_euler = (U(-.05, .05), U(-.06, .06), 0); lathe([(.0001, 0), (.026, 0), (.0275, .002), (.026, .010), (.0275, .020), (.0268, .0225), (.0245, .0225), (.021, .012), (.0001, .012)], cupw, (x, y, 0), 64); mark(f'egg{i}', (x, y, .012 + h * .5), (x, y, .012), (x, y, .012 + h), (x + h * .37, y, .05))
cer = plain((.72, .70, .66), .18, coat=.6); cols = [(.42, .008, .012), (.66, .125, .004), (.70, .36, .006), (.018, .150, .030), (.006, .050, .270), (.105, .012, .160), (.62, .065, .150)]
for i, c in enumerate(cols):
    x, y = (i - 3) * .083, -.262 + U(-.004, .004); lathe([(.0001, .002), (.022, .002), (.0245, 0), (.026, .004), (.0305, .0135), (.0312, .0142), (.0300, .0142), (.0250, .006), (.0001, .005)], cer, (x, y, 0), 80); k = K(); lathe([(.0277, .0100), (.0272, .0104), (.018, .0099), (.0001, .0098)], k.out(k.pbr(c, .30, spec=.22, nrm=k.bump(k.noise(k.P, 60., 3, .5, 1.), .0012))), (x, y, 0), 80); mark(f'dish{i}', (x, y, .010), (x + .029, y, .010))
# brush
def brush(x, y, a, c): 
    d = Vector((math.cos(a), math.sin(a), 0)); p = lambda t, z: tuple(Vector((x, y, z)) + d * t); tube([p(0, .0042), p(.05, .0055), p(.12, .0045), p(.165, .003)], [.0021, .0036, .0030, .0014], wood((.42, .10, .05), (.28, .05, .03), 4., .3, coat=.6), 14); tube([p(-.028, .0040), p(0, .0042)], [.0030, .0023], metal((.8, .8, .8), .25), 16); tube([p(-.030, .004), p(-.041, .0036), p(-.050, .0026), p(-.056, .0012)], [.0029, .0034, .0022, .0002], plain(c, .6), 14)
brush(.268, -.175, .35, (.045, .20, .50)); brush(-.36, -.150, -.22, (.72, .045, .05))
# tulips in an enamel jug, a straw nest
jug = plain((.66, .68, .66), .22, coat=.5); JX, JY = .405, .235; lathe([(.0001, .002), (.048, .002), (.052, .008), (.056, .04), (.052, .10), (.040, .135), (.044, .158), (.047, .160), (.042, .156), (.037, .135), (.049, .10), (.0001, .09)], jug, (JX, JY, 0), 80); tube([(JX + .040, JY, .145), (JX + .083, JY, .135), (JX + .088, JY, .095), (JX + .053, JY, .055)], .0052, jug, 14)
def tulip(c1, c2):
    k = K(); z = k.sep(k.P)[2]; q = k.mix(k.step(z, .0, .035), c2, c1); q = k.mix(k.noise(k.map(k.P, (1, 1, .15)), 190., 4) * .3, q, tuple(a * .6 for a in c1)); m = k.out(k.blend(.38, k.pbr(q, .45, sheen=.2), k.n('BsdfTranslucent', {0: q}).outputs[0])); o = petal_flower(6, .030, .056, m, (3, 15), 1.25, -.25, 13, 11); o.modifiers.new('s', 'SUBSURF').render_levels = 1; return bake(o)
tl = [tulip((.80, .10, .14), (.75, .45, .12)), tulip((.88, .55, .08), (.85, .62, .10)), tulip((.82, .36, .46), (.80, .62, .50)), tulip((.78, .74, .68), (.60, .66, .35))]; st = plain((.13, .26, .06), .45, sss=.2, sssr=(.003, .004, .001)); lf = leafy((.07, .17, .045), (.11, .24, .07), .3, .4)
for i in range(13):
    a = i * 2.4; r = .018 + .072 * math.sqrt(i / 13); e = Vector((JX + r * math.cos(a) * 1.35, JY + r * math.sin(a), .285 - r * .55 + U(-.015, .02))); b = Vector((JX + r * .25 * math.cos(a), JY + r * .25 * math.sin(a), .10)); m = (b + e) / 2 + Vector((-r * .25 * math.cos(a), 0, .02)); pts = [tuple((1 - t) ** 2 * b + 2 * t * (1 - t) * m + t * t * e) for t in np.linspace(0, 1, 10)]; tube(pts, .0026, st); copy(tl[i % 4], tuple(e), tuple((e - m).to_track_quat('Z', 'Y').to_euler()), U(.85, 1.05))
def blade_leaf(b, a, L, w): P = []; [P.append([tuple(Vector(b) + Vector((math.cos(a), math.sin(a), 0)) * (L * .55 * t * t + (.0 if abs(x) < .1 else .1 * w * abs(x))) + Vector((-math.sin(a), math.cos(a), 0)) * x * w * math.sin(pi * (t * .8 + .14)) + Vector((0, 0, L * (t - .42 * t * t)))) for x in np.linspace(-1, 1, 7)]) for t in np.linspace(0, 1, 14)]; grid(P, lf)
for i in range(8): blade_leaf((JX, JY, .11), i * .8 + .3, U(.13, .19), .015)
straw = [plain(c, .7) for c in ((.50, .36, .16), (.38, .26, .11), (.58, .45, .22))]; NX, NY = -.415, .19
for i in range(620):
    a = U(0, tau); r = .072 + U(-.020, .020); z = max(.002, .020 + U(-.018, .020) + (r - .06) * .35); l = U(.03, .075); d = a + pi / 2 + U(-.55, .55); p = Vector((NX + r * math.cos(a), NY + r * math.sin(a) * .9, z)); q = Vector((math.cos(d), math.sin(d), U(-.18, .22))) * l / 2; tube([tuple(p - q), tuple(p + Vector((U(-.004, .004), U(-.004, .004), .003))), tuple(p + q)], .0009, pick(straw), 4)
for x, y, c, r in ((-.024, .0, (.33, .52, .56), .9), (.026, .012, (.70, .58, .42), 2), (.002, -.034, (.62, .42, .36), 3)): k = K(); sp = k.step(k.noise(k.P, 130., 3, .6), .62, .68); m = k.out(k.pbr(k.mix(sp, c, (.14, .085, .05)), .45)); lathe(egg_prof(.056, .042), m, (NX + x, NY + y, .038), 48, rot=(1.35, .2, r))
# the garden behind
GZ = -.76; gm = leafy((.055, .125, .020), (.115, .19, .035), .5, .5); tf = [blades(34, .11, .12, .0028, gm, .7) for _ in range(5)]; k = K(); n = k.noise(k.P, 1.2, 6); mesh('soil', [(-40, .4, GZ), (40, .4, GZ), (40, 60, GZ), (-40, 60, GZ)], [(0, 1, 2, 3)], k.out(k.pbr(k.mix(n, (.05, .10, .02), (.09, .15, .035)), .9)))
hide(*tf); scatter(tf, [(U(-1, 1) * (1.0 + y * .62), y) for y in (1.0 + 11 * R() ** 1.7 for _ in range(7000))], (.8, 1.7), ground=lambda x, y: GZ)
big = [copy(t, (0, -9999, 0)) for t in tl]
for i in range(620): y = pick((3.0, 3.35, 3.7, 5.6, 6.0)) + U(-.12, .12); x = U(-4.4, 4.4); z = GZ + U(.30, .42); o = copy(tl[(int(y * 3) + (R() < .15)) % 4], (x, y, z), (U(-.2, .2), U(-.2, .2), U(0, 6)), 1.35); tube([(x, y, GZ), (x + U(-.02, .02), y, z)], .004, st, 5) if i % 2 == 0 else None
for i in range(420): y = pick((3.0, 3.35, 3.7, 5.6, 6.0)) + U(-.12, .12); blade_leaf((U(-4.4, 4.4), y, GZ), U(0, tau), U(.22, .36), .024)
tree = leafy((.06, .15, .025), (.15, .26, .05), .55, .45)
def bush(n, r, l):
    V, F = [], []
    for _ in range(n):
        d = Vector((U(-1, 1), U(-1, 1), U(-1, 1))).normalized() * r * R() ** .28; q = Euler((U(0, 6), U(0, 6), U(0, 6))).to_matrix(); b = len(V); V += [tuple(d + q @ Vector(p) * l) for p in ((0, -.5, 0), (.28, 0, .06), (0, .6, 0), (-.28, 0, .06))]; F.append((b, b + 1, b + 2, b + 3))
    return mesh('bush', V, F, tree)
bs = [bush(2600, .75, .085) for _ in range(3)]; hide(*bs)
for i in range(120): x = U(-9, 9); y = U(8.2, 11) + abs(x) * -.12; copy(pick(bs), (x, y, GZ + U(.3, 1.2) + (R() < .55) * U(.8, 3.6)), (U(0, 6), U(0, 6), U(0, 6)), U(.8, 1.4))
hide(*tl); fen = wood((.66, .62, .54), (.48, .44, .36), 1., .7, 2, wear=.3)
for i in range(64): x = -5.2 + i * .165; o = box(x, 7.4, GZ + .06, .085, .02, .82, fen); 
for z in (.25, .65): box(0, 7.43, GZ + z, 11, .03, .07, fen)
camera((0, -1.06, .285), (0, 0, .092), 50, 3.6, 1.05)
def idm(i): k = K(); x, y, z = k.sep(k.P); h = (.094, .099, .101, .097, .093)[i]; lon = k.math('ARCTAN2', x, 0. - y) / tau + .5; return k.out(k.n('Emission', {0: k.n('CombineColor', {0: lon, 1: z / h, 2: .2 + i * .16}).outputs[0], 1: 1.}).outputs[0])
finish({f'egg{i}': (0, 1, 0) for i in range(5)} if MODE != 'uv' else {f'egg{i}': idm(i) for i in range(5)}, mist=(0, 20), bounces=8, clamp=6.)
