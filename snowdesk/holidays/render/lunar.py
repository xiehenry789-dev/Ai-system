from lib import *
def sky(k):
    x, y, z = k.sep(k.GEN); b = k.ramp(z, (0, (.050, .046, .060)), (.10, (.026, .030, .046)), (.35, (.0085, .012, .024)), (1, (.0025, .004, .010))); c, a = clouds(k, b, (-.5, .3), .50, .9, (.085, .082, .088), (.016, .019, .028), .22, 4.); return c, 1.
world(sky, 'moon')
with G('moon'): light('SUN', (-60, 30, 60), 1.5, (.62, .74, 1), .01, (0, 60, 0))
rock = stone((.10, .105, .10), (.045, .05, .05), .05, .95, .8)
def forested(c1, c2): k = K(); n = k.noise(k.P, .22, 6, .7); return k.out(k.pbr(k.mix(k.step(n, .35, .7), c1, c2), .95, nrm=k.bump(n, 4.)))
F1 = forested((.030, .042, .034), (.012, .018, .016))
def karst(seed, dens, hmax):
    pts = [(U(-1, 1), U(0, 1), U(.35, 1)) for _ in range(dens)]
    def f(x, y, x1, y0, y1):
        h = np.zeros_like(x)
        for a, b, c in pts: cx, cy = a * x1, y0 + b * (y1 - y0); w = hmax * (.13 + .24 * c); d = np.hypot((x - cx), (y - cy) * .9) / w; d = d * (1 + 1.1 * (fbm(x / w * 1.5, y / w * 1.5, 5, seed) - .5)); h = np.maximum(h, hmax * c * np.clip(1.10 - d ** 1.7, 0, 1) ** .85)
        return h + hmax * .10 * (fbm(x / hmax * 9, y / hmax * 9, 5, seed) - .5) * (h > .02 * hmax) - .6
    return f
for i, (y0, y1, x1, n, h) in enumerate([(190, 270, 230, 10, 50), (360, 560, 480, 22, 120), (760, 1050, 950, 26, 235)]): f = karst(i + 3, n, h); terrain(lambda x, y: f(x, y, x1, y0, y1), -x1 * 1.15, x1 * 1.15, y0 - h * .5, y1 + h * .3, 420, 150, F1)
moon = K(); mx = moon.noise(moon.P, .055, 6, .6); bm = moon.out(moon.n('Emission', {0: moon.mix(moon.step(mx, .42, .60), (1, .95, .84), (.62, .60, .56)), 1: 2.4}).outputs[0])
with G('moon'): m = ball((-190, 1500, 560), 37, bm, 40, 64); m.visible_diffuse = False
k = K(); a = k.noise(k.map(k.P, (.6, 1, 1)), .55, 5, .6); b = k.noise(k.map(k.P, (.7, 1, 1)), 3.2, 4, .6); water = k.out(k.pbr((.003, .006, .008), .045, ior=1.333, nrm=k.bump(a * 1.3 + b * .22, .20, .55))); mesh('water', [(-1500, 2, 0), (1500, 2, 0), (1500, 2500, 0), (-1500, 2500, 0)], [(0, 1, 2, 3)], water, tag='water')
# the pavilion
red = plain((.30, .022, .012), .32, coat=.5); gold = metal((.80, .52, .20), .3); tile = K(); tn = tile.noise(tile.P, 9., 5); tile = tile.out(tile.pbr(tile.mix(tn, (.035, .055, .050), (.012, .02, .02)), .38, coat=.3)); stn = stone((.30, .29, .27), (.15, .145, .14), .8, .8, .02)
paperlit = glow((1, .42, .13), 2.6); warmwall = glow((1, .55, .22), .9)
def roof(Rm, Hh, z, c, sides=6, up=.55, top=.04):
    ns, nr = 72, 30; P = []
    for j in range(nr + 1):
        t = top + (1 - top) * j / nr; row = []
        for s in range(sides * ns):
            a = s / ns; q = (a % 1) * 2 - 1; sec = math.floor(a); a0, a1 = [Vector((math.cos((sec + e + .5) / sides * tau), math.sin((sec + e + .5) / sides * tau), 0)) for e in (0, 1)]; p = a0.lerp(a1, (q + 1) / 2) * Rm * t; corner = abs(q) ** 5; p *= 1 + .10 * corner * t ** 3; rib = abs(math.sin(q * 13.5 * pi * max(t, .3) / 1)) * .055
            row.append((p.x + c[0], p.y + c[1], z + Hh * (1 - t) ** 1.55 + up * corner * t ** 4 + rib))
        P.append(row)
    grid(P, tile, True); 
    for s in range(sides): v = [(P[j][(s * ns) % (sides * ns)][0], P[j][(s * ns) % (sides * ns)][1], P[j][(s * ns) % (sides * ns)][2] + .06) for j in range(0, nr + 1, 2)]; tube(v, [.09] * len(v), tile)
    grid([[(x, y, zz - .10) for x, y, zz in P[-1]], [(x * .0 + c[0] + (x - c[0]) * .55, c[1] + (y - c[1]) * .55, zz + .32) for x, y, zz in P[-1]]], wood((.16, .03, .015), (.09, .015, .01), 2.), True)
PX, PY = 13.5, 47
lathe([(6.6, -1), (6.5, .9), (6.9, .95), (6.9, 1.25), (.1, 1.3)], stn, (PX, PY, 0), 6, smooth=False, rot=(0, 0, pi / 6))
roof(6.6, 2.6, 5.5, (PX, PY)); roof(4.3, 3.0, 8.2, (PX, PY)); lathe([(.001, 0), (.35, .05), (.42, .3), (.2, .55), (.34, .9), (.15, 1.35), (.02, 1.9), (.001, 1.95)], gold, (PX, PY, 11.1), 24)
for i in range(6):
    a = (i + .5) / 6 * tau; x, y = PX + 4.6 * math.cos(a), PY + 4.6 * math.sin(a); lathe([(.24, 0), (.24, 4.6)], red, (x, y, 1.25), 20); lathe([(.36, 0), (.38, .2), (.26, .35)], stn, (x, y, 1.25), 20); a2 = (i + 1.5) / 6 * tau; q = Vector((PX + 4.6 * math.cos(a2), PY + 4.6 * math.sin(a2), 0)); p = Vector((x, y, 0)); d = (q - p); ang = math.atan2(d.y, d.x); mm = (p + q) / 2
    box(mm.x, mm.y, 5.15, d.length, .2, .42, red, ang); box(mm.x, mm.y, 4.55, d.length, .06, .10, red, ang)
    for j in range(17): w_ = p.lerp(q, (j + .5) / 17); box(w_.x, w_.y, 4.62, .05, .05, .55, red, ang)
    if i not in (3, 4): box(mm.x, mm.y, 2.15, d.length, .12, .1, red, ang); box(mm.x, mm.y, 1.6, d.length, .08, .07, red, ang); [box(*(p.lerp(q, (j + .5) / 13).to_2d()), 1.3, .05, .05, .9, red, ang) for j in range(13)]
    xr, yr = PX + 6.9 * math.cos(a), PY + 6.9 * math.sin(a)
    with G('warm'): ball((xr, yr, 4.75), .38, paperlit, sz=1.15); light('POINT', (xr, yr, 4.6), 55, (1, .45, .16), .3)
    tube([(xr, yr, 5.1), (xr, yr, 5.9)], .012, red); tube([(xr, yr, 4.3), (xr, yr, 3.8)], [.06, .02], red)
with G('warm'): light('POINT', (PX, PY, 4.6), 620, (1, .62, .30), .5); light('SPOT', (PX, PY - 9.5, 1.0), 900, (1, .62, .30), .4, (PX, PY, 8), 1.3, glossy=False)
# an arched stone bridge coming in from the right
def arch(t): return 1.3 + 2.3 * math.sin(pi * t)
B0, B1 = Vector((PX + 6.3, PY - .5)), Vector((PX + 26, PY - 4)); n = 60; D = (B1 - B0).normalized(); Nn = Vector((-D.y, D.x))
for s in (-1.3, 1.3):
    top, bot = [], []
    for i in range(n + 1): t = i / n; p = B0.lerp(B1, t) + Nn * s; u = abs(t - .5) * 2; top.append((p.x, p.y, arch(t))); bot.append((p.x, p.y, max(-1, math.sqrt(max(0, 1 - (u / .62) ** 2)) * 2.5 - .3) if u < .62 else -1))
    grid([top, bot], stn, smooth=False)
    for i in range(0, n + 1, 5): p = B0.lerp(B1, i / n) + Nn * s; box(p.x, p.y, arch(i / n), .24, .24, 1.15, stn, bevel=.02); ball((p.x, p.y, arch(i / n) + 1.25), .14, stn)
    for h in (.5, .92): tube([(*(B0.lerp(B1, i / n) + Nn * s), arch(i / n) + h) for i in range(n + 1)], .07, stn)
grid([[(*(B0.lerp(B1, i / n) + Nn * s), arch(i / n)) for i in range(n + 1)] for s in (-1.4, 1.4)], stn, smooth=False)
for i in (0, 20, 40, 60):
    p = B0.lerp(B1, i / n) - Nn * 1.3
    with G('warm'): ball((p.x, p.y, arch(i / n) + 1.62), .21, paperlit); light('POINT', (p.x, p.y - .5, arch(i / n) + 1.62), 22, (1, .45, .16), .2)
# reeds and willow in front, silk lanterns hanging above
gr = leafy((.035, .05, .02), (.06, .06, .025), .4); rd = [blades(16, .22, 1.35, .011, gr, .45) for _ in range(4)]
scatter(rd, [(U(-7.5, -2.6), U(4.6, 7.2)) for _ in range(100)] + [(U(4.6, 9), U(5.2, 8)) for _ in range(70)], (.5, 1.05)); hide(*rd)
silk = K(); sx, sy, sz = silk.sep(silk.P); ang = silk.math('ARCTAN2', sy, sx); rib = (ang * (24 / tau)).fract(); rl = silk.step((rib - .5).abs(), .44, .5); zz = silk.step(sz, -.17, .05); face = silk.n('LayerWeight', {0: .5}).outputs[1]
sc_ = silk.mix(rl * .7, (1, .055, .022), (.30, .006, .003)); silk = silk.out(silk.n('AddShader', {0: silk.pbr((.35, .010, .006), .45, sheen=.4), 1: silk.n('Emission', {0: sc_, 1: (1.25 - X(silk, face)) * (.45 + silk.step(sz, .20, -.12) * 1.1) * .62}).outputs[0]}).outputs[0])
def hang(x, y, z, s, i):
    pr = [(.075, .165)] + [(.21 * math.sin(pi * (.12 + .76 * j / 26)) ** .72, .165 * math.cos(pi * j / 26)) for j in range(27)] + [(.075, -.165)]
    with G('warm'): lathe(pr, silk, (x, y, z), 96, scale=s, tag='hang'); light('POINT', (x, y, z - .30 * s), 1.1 * s, (1, .20, .07), .08)
    for zz, h in ((.160, .035), (-.195, .035)): lathe([(.0, 0), (.088, 0), (.088, h), (0, h)], gold, (x, y, z + zz * s), 40, scale=s, tag='hang')
    tube([(x, y, z + .19 * s), (x, y, z + 3)], .004, red, tag='hang')
    for j in range(46): a = U(0, tau); r = .017 * math.sqrt(R()) * s; tube([(x + r * math.cos(a) * .6, y + r * math.sin(a) * .6, z - .19 * s), (x + r * math.cos(a), y + r * math.sin(a), z - .30 * s), (x + r * math.cos(a) * 1.25, y + r * math.sin(a) * 1.25, z - (.50 + U(0, .02)) * s)], .0011 * s, red, 4, tag='hang')
    ball((x, y, z - .235 * s), .022 * s, gold, tag='hang'); mark(f'hang{i}', (x, y, z), (x, y, z + .2 * s), (x, y, z - .52 * s), (x + .21 * s, y, z))
hang(-1.62, 4.1, 3.42, 1.25, 0); hang(-2.42, 4.6, 3.16, 1.1, 1); hang(-.98, 5.2, 3.95, 1.0, 2)
# a string of firecrackers on the right
fc = plain((.42, .018, .010), .55); fg = plain((.75, .5, .18), .4, metal=.6)
for j in range(58):
    a = j * 2.4; z = 3.9 - j * .030
    for q in (0, pi): x, y = 2.42 + .034 * math.cos(a + q), 4.3 + .034 * math.sin(a + q); o = lathe([(0, 0), (.0125, 0), (.0125, .012), (.0115, .0125), (.0115, .072), (0, .072)], [fc], (x, y, z), 12, rot=(U(1.9, 2.4), 0, a + q + pi / 2), tag='fire')
tube([(2.42, 4.3, 2.1), (2.42, 4.3, 6)], .004, fg, tag='fire'); mark('fire', (2.42, 4.3, 3.95), (2.42, 4.3, 2.12), (2.5, 4.3, 3))
with G('flash'): light('POINT', (2.42, 4.0, 2.7), 60, (1, .72, .40), .10, glossy=False)
camera((0, 0, 2.0), (0, 40, 7.1), 30, 5.6, 26); mark('hz', (0, 1e5, 2.0)); mark('pav', (PX, PY, 4), (PX, PY, 0), (PX - 7, PY, 0), (PX + 7, PY, 12))
if MODE == 'ns':   # the same strip of view without the firecrackers, for when they have gone off
    [bpy.data.objects.remove(o) for o in TAG.pop('fire')]; r = sc.render; r.use_border = r.use_crop_to_border = True; r.border_min_x, r.border_max_x, r.border_min_y, r.border_max_y = .9, 1, 0, 1
finish({'water': (1, 0, 0), 'hang': (0, 1, 0), 'fire': (0, 1, 0), 'sky': (0, 0, 1)}, mist=(30, 1100))
