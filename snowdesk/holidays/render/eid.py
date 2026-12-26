from lib import *
def sky(k): z = k.sep(k.GEN)[2]; return k.ramp(z, (0, (.075, .070, .115)), (.18, (.034, .045, .098)), (.5, (.011, .020, .055)), (1, (.004, .009, .030))), 1.
world(sky, 'moon')
with G('moon'): light('SUN', (-30, -34, 62), .30, (.58, .72, 1), .012, (0, 0, 0))
plast = K(); a = plast.noise(plast.W, .8, 8, .65); b = plast.noise(plast.W, 14., 5, .7); plast = plast.out(plast.pbr(plast.mix(plast.step(a, .35, .7), (.56, .46, .35), (.40, .31, .225)), .88, nrm=plast.bump(a * .7 + b * .22, .012)))
marb = K(); mv = marb.noise(marb.W, 1.4, 8, .65, 1.8); marb = marb.out(marb.pbr(marb.mix(marb.step((mv - .5).abs(), .03, .0) * .6, (.62, .58, .52), (.36, .33, .30)), .20, coat=.3))
def zellige(axis, cell, pal, line=.012, gloss=.10):   # eight-pointed stars and crosses, as cut by hand
    k = K(); p = k.sep(k.W); x, y = {'x': (p[0], p[2]), 'y': (p[1], p[2]), 'z': (p[0], p[1])}[axis]; x, y = x / cell, y / cell; ix, iy = x.floor(), y.floor(); u, v = x.fract() - .5, y.fract() - .5
    def star(u, v): return u.abs().max(v.abs()).min((u + v).abs().max((u - v).abs()) * .70711)
    d = star(u, v); e = star(u.abs() - .5, v.abs() - .5); c1, c2, c3, c4, w = pal; n = k.noise(k.W, 5. / cell * .3, 5); h = k.hash(ix, iy, 1.)
    c = k.mix(e < .165, c2, w); c = k.mix(e < .145, c, c3); c = k.mix(e < .07, c, w); c = k.mix(d < .3536, c, w); c = k.mix(d < .315, c, c1); c = k.mix(d < .225, c, w); c = k.mix(d < .195, c, c4); c = k.mix(d < .105, c, w); c = k.mix(d < .078, c, c1); g = 0.
    for q, t in ((d, .3536), (d, .315), (d, .225), (d, .195), (d, .105), (e, .165), (e, .145), (e, .07)): g = g + k.step((q - t).abs(), line, line * .35)
    g = g.min(1.); c = k.mix(h * .30 + n * .25, c, k.mix(.55, c, (0, 0, 0))); c = k.mix(g * .8, c, (.30, .26, .21)); return k.out(k.pbr(c, g * .5 + n * .14 + gloss, coat=.35, nrm=k.bump(g * -.7 + n * .5 + h * .4, .003)))
teal, navy, ochre, white, green = (.016, .16, .16), (.014, .035, .15), (.52, .27, .055), (.60, .57, .50), (.03, .15, .07)
wallT = zellige('y', .34, (navy, teal, ochre, green, white)); wallX = zellige('x', .34, (navy, teal, ochre, green, white)); floorT = zellige('z', .62, ((.36, .25, .17), (.46, .41, .34), (.25, .10, .055), (.05, .13, .13), (.54, .49, .42)), .014, .22)
mesh('floorL', [(-8, -10, 0), (-1.62, -10, 0), (-1.62, 12, 0), (-8, 12, 0)], [(0, 1, 2, 3)], floorT); mesh('floorR', [(1.62, -10, 0), (8, -10, 0), (8, 12, 0), (1.62, 12, 0)], [(0, 1, 2, 3)], floorT); mesh('floorB', [(-1.62, 5.4, 0), (1.62, 5.4, 0), (1.62, 12, 0), (-1.62, 12, 0)], [(0, 1, 2, 3)], floorT)
for s in (-1, 1): box(s * 1.46, -2.3, -.5, .32, 15.4, .56, marb, bevel=.012)
box(0, 5.24, -.5, 3.24, .32, .56, marb, bevel=.012)
wk = K(); mesh('pool', [(-1.31, -10, -.10), (1.31, -10, -.10), (1.31, 5.1, -.10), (-1.31, 5.1, -.10)], [(0, 1, 2, 3)], wk.out(wk.pbr((.004, .020, .024), .012, ior=1.333, nrm=wk.bump(wk.noise(wk.map(wk.W, (1, .7, 1)), 2.6, 3, .5), .010, .5))), tag='pool')
def arch(u, a, hs, ha, horse=.10):   # height of a pointed horseshoe arch at distance u from its middle
    q = abs(u) / a; return hs + ha * (1 - q ** 2.15) ** .56 if q < 1 else 0
def arcade(origin, ang, bays, p, a, hs, ha, top, t, mats, n=44):   # a wall with a row of arches, thick enough to throw shadows
    ca, sa = math.cos(ang), math.sin(ang); T = lambda x, y, z: (origin[0] + ca * x - sa * y, origin[1] + sa * x + ca * y, z); L = bays * p; us, zs = [], []
    for b_ in range(bays):
        for i in range(n + 1): u = (i / n - .5) * 2 * (a - 1e-4); us.append(b_ * p + p / 2 + u - L / 2); zs.append(arch(u, a, hs, ha))
    U_, Z_ = [-L / 2], [0.]
    for i in range(len(us)): 
        if i % (n + 1) == 0: U_.append(us[i] - 1e-4); Z_.append(0.)
        U_.append(us[i]); Z_.append(zs[i])
        if i % (n + 1) == n: U_.append(us[i] + 1e-4); Z_.append(0.)
    U_.append(L / 2); Z_.append(0.)
    for y in (0, t): grid([[T(x, y, z) for x, z in zip(U_, Z_)], [T(x, y, top) for x in U_]], plast, smooth=False)
    grid([[T(x, y, z) for x, z in zip(U_, Z_)] for y in (0, t)], plast, smooth=False); grid([[T(x, y, top) for x in U_] for y in (0, t)], plast, smooth=False)
    for b_ in range(bays):   # raised moulding round every arch, tiled piers
        c = b_ * p + p / 2 - L / 2
        for off, r in ((.10, .034), (.19, .018)): tube([T(c + u, -.01, arch(u * a / (a + off), a, hs, ha) + off * (1 if abs(u) < a else 0) if abs(u) < a + off - 1e-3 else hs) for u in np.linspace(-(a + off) * .9995, (a + off) * .9995, 60)], r, marb, 8)
        for e in (-1, 1): tube([T(c + e * (a + .10), -.01, 0), T(c + e * (a + .10), -.01, hs + .06)], .034, marb, 10)
    for b_ in range(bays + 1):
        x = b_ * p - L / 2; w = (p - 2 * a) - .26 if 0 < b_ < bays else (p - 2 * a) / 2 - .13; x += 0 if 0 < b_ < bays else w / 2 * (1 if b_ == 0 else -1); q = T(x, -.012, 0); box(q[0], q[1], .12, w, .03, 1.42, mats, ang); box(q[0], q[1], 0, w + .04, .06, .12, marb, ang, bevel=.008); box(q[0], q[1], 1.54, w + .04, .06, .05, marb, ang, bevel=.008)
    q = T(0, -.03, 0); box(q[0], q[1], top - .62, L, .05, .34, mats, ang); box(q[0], q[1], top - .28, L, .12, .07, marb, ang, bevel=.01); box(q[0], q[1], top - .70, L, .10, .06, marb, ang, bevel=.01); m = int(L / .62)
    for i in range(m): x = -L / 2 + (i + .5) * L / m; q = T(x, t / 2, 0); [box(q[0], q[1], top + z, w, t * .8, h, plast, ang) for z, w, h in ((0, .46, .16), (.16, .32, .14), (.30, .16, .15))]
arcade((-4.6, -1.0), pi / 2, 6, 2.7, .98, 1.75, 1.15, 4.3, .5, wallT); arcade((4.6, -1.0), -pi / 2, 6, 2.7, .98, 1.75, 1.15, 4.3, .5, wallT)
arcade((0, 8.6), 0, 1, 4.6, 1.55, 2.5, 1.75, 6.1, .7, wallX); arcade((-3.45, 8.7), 0, 1, 2.3, .78, 1.75, 1.0, 4.3, .5, wallX); arcade((3.45, 8.7), 0, 1, 2.3, .78, 1.75, 1.0, 4.3, .5, wallX)
for s in (-1, 1): box(s * 7.0, 2, 0, .3, 28, 4.2, plast); box(s * 5.9, 1, 4.0, 2.6, 26, .25, plast)
box(0, 12.2, 0, 14, .4, 5.8, wallX); box(0, 10.6, 5.6, 7, 3.6, .3, plast)
# a dome and a minaret beyond the wall
dome = K(); dn = dome.noise(dome.P, .8, 6); dome = dome.out(dome.pbr(dome.mix(dn, (.05, .24, .22), (.025, .13, .13)), .35)); fin = metal((.8, .58, .25), .25)
lathe([(3.15, 0), (3.2, 1.9), (3.35, 2.0), (3.3, 2.2), (3.42, 3.0), (3.40, 3.8), (3.0, 5.0), (2.1, 6.2), (1.0, 7.1), (.25, 7.75), (.001, 8.0)], dome, (-6.2, 24, 6.0), 96); tube([(-6.2, 24, 13.8), (-6.2, 24, 15.6)], .06, fin); [ball((-6.2, 24, z), r, fin) for z, r in ((14.2, .24), (14.75, .16))]
MX, MY = 9.6, 40; lathe([(1.45, 0), (1.40, 11.6), (1.75, 11.9), (1.75, 12.7), (1.68, 12.7), (1.68, 12.05), (.95, 12.05), (.90, 15.2), (1.12, 15.4), (1.10, 15.6), (.001, 15.7)], plast, (MX, MY, 0), 8); lathe([(.86, 0), (.92, .45), (.72, 1.15), (.28, 1.8), (.001, 2.1)], dome, (MX, MY, 15.6), 48); tube([(MX, MY, 17.6), (MX, MY, 18.9)], .05, fin); ball((MX, MY, 18.1), .15, fin); box(MX, MY, 11.0, 2.75, 2.75, .28, wallX)
with G('moon'): light('POINT', (MX, MY - 1.4, 13.0), 16, (1, .62, .30), .2, glossy=False)
with G('moon'):
    n = 40; o1 = [(math.cos(t), math.sin(t)) for t in np.linspace(-2.2, 2.2, n)]; o2 = [(-.14 + .9246 * math.cos(t), .9246 * math.sin(t)) for t in np.linspace(-2.077, 2.077, n)]; mk = K(); mm = mk.noise(mk.P, 2.2, 6); C = Vector((2.6, 60, 23.6)); e = sc
    o = grid([[(x * 1.25, 0, y * 1.25) for x, y in o1], [(x * 1.25 - .02, 0, y * 1.25) for x, y in o2]], mk.out(mk.n('Emission', {0: mk.mix(mm, (1, .93, .78), (.75, .70, .60)), 1: 1.7}).outputs[0]), loc=C); o.rotation_euler = (0, -.62, 0); o.visible_diffuse = False
# lanterns of pierced brass; every hole throws its own light
brass = metal((.80, .53, .22), .22, .45, 40.)
def lantern(x, y, z, s, hang, g):
    seg, rows = 192, 88; prof = lambda t: (.115 + .085 * math.sin(pi * t) ** .8) * (1 if t > .04 else 1.05); V = [(prof(j / rows) * math.cos(i / seg * tau), prof(j / rows) * math.sin(i / seg * tau), .06 + .36 * j / rows) for j in range(rows + 1) for i in range(seg)]; F = []
    for j in range(rows):
        for i in range(seg):
            u = (i % 16) / 16 * tau; v = (j - 1) / 16 * tau; f = math.cos(u) + math.cos(v) + .72 * (math.cos((u + v)) + math.cos(u - v)); hole = (f > 1.15 or f < -1.62) and 2 < j < rows - 3
            if not hole: F.append((j * seg + i, j * seg + (i + 1) % seg, (j + 1) * seg + (i + 1) % seg, (j + 1) * seg + i))
    o = mesh('lan', V, F, brass, True, loc=(x, y, z), scale=s, tag=f'lan{g}'); m = o.modifiers.new('s', 'SOLIDIFY'); m.thickness = .0022
    lathe([(.0001, .0), (.13, 0), (.135, .012), (.118, .03), (.122, .06), (.115, .062)], brass, (x, y, z), 64, scale=s, tag=f'lan{g}'); lathe([(.120, .418), (.142, .425), (.135, .44), (.10, .47), (.085, .50), (.06, .545), (.025, .585), (.012, .60), (.018, .615), (.001, .632)], brass, (x, y, z), 64, scale=s, tag=f'lan{g}'); tube([(x + .035 * s * math.cos(a), y, z + (.655 + .035 * math.sin(a)) * s) for a in np.linspace(0, tau, 20)], .005 * s, brass)
    if hang: tube([(x, y, z + .69 * s), (x, y, hang)], .006, brass)
    with G(f'L{g}'): light('POINT', (x, y, z + .235 * s), 60 * s * s, (1, .56, .22), .0045, glossy=False); ball((x, y, z + .235 * s), .030 * s, glow((1, .60, .24), 60), 10, 14); light('POINT', (x, y - .05, z - .02 if hang else z + .72 * s), 1.1 * s * s, (1, .56, .22), .06, glossy=False)
    mark(f'lan{g}', (x, y, z + .24 * s), (x, y, z), (x, y, z + .63 * s), (x + .2 * s, y, z + .24 * s))
lantern(-2.65, -2.7, 2.28, 1.15, 6, 0); lantern(2.75, -1.4, 2.42, 1.15, 6, 1); lantern(-2.05, -2.75, .0, 1.35, 0, 2); lantern(2.05, -2.05, .0, 1.2, 0, 3); lantern(0, 8.95, 2.35, 1.9, 6, 4); lantern(-2.05, 2.6, .0, 1.35, 0, 5)
tc = stone((.42, .20, .11), (.26, .11, .06), 3., .8, .004); ol = leafy((.035, .085, .018), (.075, .14, .030), .35, .4); orr = plain((.78, .27, .03), .4, coat=.2, sss=.1, sssr=(.01, .004, .001)); bark = wood((.20, .15, .10), (.10, .07, .045), 3., .85, 2)
for px, py in ((-2.35, 6.3), (2.35, 6.3), (-3.75, -.55), (3.75, .4)):   # orange trees in clay pots
    lathe([(.0001, 0), (.22, 0), (.25, .05), (.34, .40), (.36, .47), (.40, .48), (.40, .56), (.35, .56), (.33, .47), (.0001, .46)], tc, (px, py, 0), 64); tube([(px, py, .4), (px + .02, py, .9), (px - .01, py, 1.4)], .03, bark); V, F = [], []; ctr = Vector((px, py, 1.72))
    for _ in range(1500): d = Vector((U(-1, 1), U(-1, 1), U(-1, 1))).normalized() * .50 * R() ** .22; q = Euler((U(0, 6), U(0, 6), U(0, 6))).to_matrix(); b = len(V); V += [tuple(ctr + d + q @ Vector(p) * .085) for p in ((0, -.6, 0), (.24, 0, .05), (0, .6, 0), (-.24, 0, .05))]; F.append((b, b + 1, b + 2, b + 3))
    mesh('ot', V, F, ol)
    for _ in range(13): d = Vector((U(-1, 1), U(-1, 1), U(-.8, .8))).normalized() * .49; ball(tuple(ctr + d), .040, orr, 12, 16)
camera((0, -7.6, 1.62), (0, 4, 2.02), 25, 8., 6.); mark('pool', (-1.31, -6, -.1), (1.31, -6, -.1), (1.31, 5.1, -.1), (-1.31, 5.1, -.1)); mark('moon', tuple(C))
finish({'pool': (1, 0, 0), 'sky': (0, 0, 1)}, mist=(3, 60), bounces=7, clamp=3.)
