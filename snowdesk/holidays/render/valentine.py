from lib import *
OUT = MODE == 'out'
def sky(k): z = k.sep(k.GEN)[2]; return k.ramp(z, (0, (.15, .10, .13)), (.12, (.075, .085, .15)), (.6, (.022, .036, .085)), (1, (.012, .02, .05))), 1.
world(sky, 'dusk')
# the street outside, thrown far out of focus
blk = [plain((c, c * .9, c * .95), .8) for c in (.03, .045, .06)]
random.seed(11)
with G('dusk'):
    for s in (-1, 1):
        y = 9
        while y < 120: w = U(6, 12); box(s * U(8.5, 9.5) + s * 5, y + w / 2, -3, 10, w * .97, U(9, 22), pick(blk)); y += w
    warm = [glow((1, .50, .17), 26), glow((1, .72, .42), 24), glow((1, .30, .10), 22)]; whites = glow((1, .85, .68), 30); reds = glow((1, .03, .02), 38); cool = glow((.35, .62, 1), 16); pink = glow((1, .12, .28), 20); green = glow((.10, 1, .45), 13)
    for y in range(8, 110, 7):
        for s in (-1, 1): ball((s * 6.4, y + U(-1, 1), 2.6), .10 + y * .0016, warm[0], 8, 10)
    for _ in range(120): s = pick((-1, 1)); y = U(9, 90); ball((s * U(8.2, 8.5), y, U(-1.2, 9) if R() < .6 else U(-1.6, 1)), U(.05, .11) + y * .0013, pick(warm + [warm[1], whites, pink, cool]), 8, 10)
    for i in range(13): y = 10 + i * 6.5; x = U(1.0, 2.6); [ball((x + d, y, -1.75), .08 + y * .0011, reds, 8, 10) for d in (-.62, .62)]; x = -U(1.2, 2.8); [ball((x + d, y + 2, -1.75), .09 + y * .0013, whites, 8, 10) for d in (-.62, .62)]
    for y in (24, 52): ball((3.6, y, 2.2), .16 + y * .001, green, 8, 10); ball((-3.4, y + 8, 2.4), .16, reds, 8, 10)
k = K(); mesh('road', [(-9, 6, -2.6), (9, 6, -2.6), (9, 140, -2.6), (-9, 140, -2.6)], [(0, 1, 2, 3)], k.out(k.pbr((.012, .012, .014), k.noise(k.P, .9, 5) * .35 + .02, nrm=k.bump(k.noise(k.P, 6., 4), .02))))
random.seed(7)
paint = K(); pn = paint.noise(paint.P, 6., 7, .7); paint = paint.out(paint.pbr(paint.mix(paint.step(pn, .55, .75) * .35, (.60, .57, .51), (.38, .34, .29)), .42, nrm=paint.bump(paint.noise(paint.map(paint.P, (2, 30, 30)), 3., 4), .0006))); GY = .30
if not OUT:
    box(0, .06, .955, 2.4, .52, .045, paint, bevel=.006); box(0, GY + .02, 1.0, 2.4, .05, .055, paint, bevel=.006); box(0, GY - .006, 1.0, 2.4, .02, .030, paint, bevel=.004)
    for s in (-1, 1): box(s * .80, GY + .02, 1.0, .12, .05, 1.4, paint, bevel=.006); box(s * .752, GY - .004, 1.0, .022, .022, 1.4, paint, bevel=.005); box(s * .98, .10, .9, .26, .42, 1.6, paint, bevel=.004)
    # roses
    kr = K(); u_, v_, _ = kr.sep(kr.UV); lw = X(kr, kr.n('LayerWeight', {0: .45}).outputs[1]); q = kr.mix(lw, (.27, .0035, .010), (.42, .012, .028)); q = kr.mix(kr.noise(kr.P, 260., 4) * .35, q, (.10, .001, .003)); sh = kr.pbr(q, .62, sheen=.55, sheenr=.35, sheent=(1, .35, .42), spec=.25, nrm=kr.bump(kr.noise(kr.P, 420., 3), .00025)); rose = kr.out(kr.blend(.14, sh, kr.n('BsdfTranslucent', {0: (.6, .01, .02)}).outputs[0]))
    stem = plain((.035, .085, .025), .5); lf = leafy((.022, .070, .020), (.045, .105, .030), .25, .42)
    heads = [petal_flower(38, .043, .052, rose, (3, 74), 1.05, .62, 13, 13) for _ in range(3)] + [petal_flower(24, .032, .050, rose, (2, 42), 1.1, .4, 13, 13)]
    for h in heads: m = h.modifiers.new('s', 'SUBSURF'); m.render_levels = 1; m = h.modifiers.new('t', 'SOLIDIFY'); m.thickness = .0004; bake(h)
    sep = petal_flower(5, .02, .034, lf, (70, 110), .55, .2, 7, 5)
    def leaf_mesh():
        P = [[(x * .022 * math.sin(pi * (t * .86 + .10)) ** .75 * (1 + .10 * (i % 2)), t * .062, .010 * abs(x) - .016 * t * t + .0015 * math.sin(t * 34 + abs(x) * 5) * abs(x)) for x in np.linspace(-1, 1, 9)] for i, t in enumerate(np.linspace(0, 1, 24))]; return grid(P, lf)
    lm = leaf_mesh(); VX, VY, VZ = .415, .115, 1.0
    vase = glass((.96, .99, .98), 0., 1.47); lathe([(.0001, .006), (.033, .006), (.0405, .012), (.040, .06), (.0375, .10), (.0405, .150), (.048, .186), (.0495, .1865), (.0505, .186), (.0435, .150), (.0405, .10), (.043, .06), (.044, .008), (.041, 0), (.0001, 0)], vase, (VX, VY, VZ), 96); lathe([(.0001, .0065), (.0328, .0065), (.0402, .0125), (.0397, .06), (.0373, .10), (.0385, .118), (.0001, .1175)], glass((.93, .98, .95), 0, 1.33), (VX, VY, VZ), 96)
    tops = [(0, 0, .318, 0), (-.072, -.028, .292, 1), (.070, -.034, .285, 2), (-.030, .058, .300, 1), (.052, .050, .306, 0), (-.110, .030, .250, 2), (.118, .012, .246, 1), (.010, -.082, .248, 0), (-.058, -.085, .222, 3), (.075, -.092, .214, 3), (-.142, -.036, .205, 3)]
    for i, (x, y, z, h) in enumerate(tops):
        p = Vector((VX + x, VY + y, VZ + z)); b = Vector((VX - x * .14, VY - y * .14, VZ + .012)); m = Vector((VX + x * .22, VY + y * .22, VZ + .165)); pts = [tuple((1 - t) ** 2 * b + 2 * t * (1 - t) * m + t * t * p) for t in np.linspace(0, 1, 16)]; tube(pts, .0022, stem); d = (p - m).normalized(); rot = d.to_track_quat('Z', 'Y').to_euler(); copy(heads[h], tuple(p - d * .008), tuple(rot), U(.92, 1.08) if h < 3 else .9); copy(sep, tuple(p - d * .010), tuple(rot), 1.)
        for t in (10, 12): v = Vector(pts[t]); a = U(0, tau); [copy(lm, tuple(v + Vector((math.cos(a + e), math.sin(a + e), .1)) * .012), (U(-.1, .45), U(-.4, .4), a + e - pi / 2), U(.75, 1.1)) for e in (-.7, 0, .7)]
    pet = petal_flower(1, .043, .052, rose, (50, 50), 1.6, .7, 13, 13)
    for x, y, a in ((.20, .02, .3), (.255, -.075, 2), (.10, .10, 4), (.58, -.09, 1.2), (.02, -.05, 5.2)): copy(pet, (x, y, 1.004), (U(-.12, .12), .66 + U(-.08, .08), a), 1.)
    hide(*heads, sep, lm, pet)
    # candle in a small brass holder
    CX, CY = -.475, .055; brass = metal((.72, .48, .20), .26, .5, 60.); wax = plain((.86, .80, .68), .48, sss=.75, sssr=(.012, .007, .004), ssss=1.); lathe([(.0001, .004), (.045, .004), (.058, .012), (.060, .013), (.058, .009), (.046, 0), (.0001, 0)], brass, (CX, CY, 1.0), 96); lathe([(.0165, .004), (.0165, .030), (.0185, .031), (.0185, .028), (.0190, .004)], brass, (CX, CY, 1.0), 64)
    lathe([(.0001, .018), (.0148, .018), (.0148, .160), (.0142, .1655), (.0125, .1665), (.008, .1635), (.0001, .1625)], wax, (CX, CY, 1.0), 64); tube([(CX, CY, 1.162), (CX + .0005, CY, 1.170), (CX + .002, CY, 1.176)], .0009, plain((.01, .008, .007), .9)); 
    for a, z0, l in ((3.9, .160, .055), (5.0, .162, .030), (.4, .160, .075)): x, y = CX + .0149 * math.cos(a), CY + .0149 * math.sin(a); tube([(x, y, 1 + z0), (x, y, 1 + z0 - l * .6), (x, y, 1 + z0 - l)], [.0016, .0022, .0030], wax); ball((x, y, 1 + z0 - l), .0031, wax)
    mark('flame', (CX + .002, CY, 1.176), (CX + .002, CY, 1.206))
    with G('candle'): light('POINT', (CX, CY - .002, 1.192), 1.15, (1, .50, .17), .006, glossy=False)
    with G('room'): light('AREA', (1.2, -1.5, 2.3), 3.2, (1, .74, .50), 1.0, (0, .1, 1.1))
    with G('dusk'): light('AREA', (0, GY + .25, 1.75), 5.0, (.42, .58, 1), 1.7, (0, -.4, 1.0), sy=1.3, glossy=False)
    mark('sill', (0, GY, 1.03)); mark('rose', *[(VX + x, VY + y, VZ + z) for x, y, z, h in tops])
    mesh('pane', [(-.76, GY, 1.02), (.76, GY, 1.02), (.76, GY, 2.4), (-.76, GY, 2.4)], [(0, 1, 2, 3)], glow((1, 0, 0), 1), tag='pane') if MODE == 'mask' else None
camera((0, -1.18, 1.36), (0, .30, 1.31), 33, .62 if OUT else 7.1, 1.48 if OUT else 1.30)
finish({'pane': (1, 0, 0)}, mist=(0, 3), clamp=6.)
