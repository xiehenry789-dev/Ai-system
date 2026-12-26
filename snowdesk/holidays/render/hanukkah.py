from lib import *
SPIN = MODE == 'spin'
def sky(k): z = k.sep(k.GEN)[2]; return k.ramp(z, (0, (.16, .17, .25)), (.10, (.085, .115, .22)), (.5, (.024, .042, .115)), (1, (.012, .022, .07))), 1.
world(sky, 'dusk')
WY = .62
# snowy garden outside
snow = K(); sn = snow.noise(snow.W, 1.2, 7); snow = snow.out(snow.pbr((.80, .83, .88), .7, sss=.2, sssr=(.02, .03, .05), ssss=1., nrm=snow.bump(sn, .12)))
terrain(lambda x, y: -.55 + .5 * fbm(x * .22, y * .22, 4, 3) + .012 * (y - 1) ** 1.5, -40, 40, 1.0, 70, 160, 160, snow, 1.6)
nd = leafy((.012, .026, .016), (.022, .042, .022), .15, .8); tk = plain((.05, .035, .025), .9); fr = [fir(U(5, 7), nd, tk, snow, dens=.85) for _ in range(3)]; hide(*fr)
for x, y, s in ((-3.6, 9.5, .9), (-1.4, 15, 1.1), (3.3, 10.5, .8), (5.6, 13, 1.05), (1.2, 19, 1.2), (-6.4, 14, 1.2), (-4, 23, 1.4), (4.6, 24, 1.5), (8.5, 19, 1.4), (-9.5, 21, 1.5), (0, 32, 1.7), (-7, 34, 1.7), (8, 34, 1.7), (13, 28, 1.6), (-14, 29, 1.6)): copy(fr[int(x * 7) % 3], (x, y, -.75), (0, 0, U(0, 6)), s)
lg = wood((.14, .085, .05), (.06, .035, .02), .5, .8); box(4.2, 27, -.6, 8, 5, 3.2, lg); mesh('hr', [(-.4, 23.9, 2.5), (8.8, 23.9, 2.5), (8.8, 27, 5.4), (-.4, 27, 5.4)], [(0, 1, 2, 3)], snow)
with G('dusk'):
    for x in (1.6, 3.4, 5.9): box(x, 24.46, .55, .85, .06, 1.1, glow((1, .52, .18), 7))
# window, sill with snow, linen curtains
paint = K(); pn = paint.noise(paint.P, 6., 7, .7); paint = paint.out(paint.pbr(paint.mix(paint.step(pn, .55, .75) * .3, (.58, .56, .51), (.40, .36, .31)), .42))
for x in (-.98, -.33, .33, .98): box(x, WY, .0, .038 if abs(x) < .5 else .09, .045, 1.75, paint, bevel=.005)
for z in (.02, .50, 1.02, 1.55): box(0, WY, z, 2.0, .039, .036 if .3 < z < 1.2 else .08, paint, bevel=.005)
box(0, WY - .06, -.035, 2.4, .20, .045, paint, bevel=.006); gl = K(); mesh('glass', tag='pane', v=[(-1, WY + .01, 0), (1, WY + .01, 0), (1, WY + .01, 1.7), (-1, WY + .01, 1.7)], f=[(0, 1, 2, 3)], mat=gl.out(gl.blend(.055, gl.n('BsdfTransparent').outputs[0], gl.n('BsdfGlossy', {0: (1, 1, 1), 'Roughness': .015}).outputs[0])))
for i in range(3):   # snow caught in the panes' corners
    for z in (.056, .536, 1.056): x0 = -.96 + i * .655; n = 40; P = [[(x0 + .61 * u, WY + .02 + yy, z + (.0 if q == 0 else .010 + .052 * (abs(2 * u - 1) ** 2.6) + .008 * math.sin(u * 17 + i + z * 9)))  for u in np.linspace(0, 1, n)] for q, yy in ((0, 0), (1, 0), (1, .05), (0, .05))]; grid(P, snow)
lin = K(); ln = lin.noise(lin.map(lin.P, (300, 300, 12)), 1., 4) + lin.noise(lin.map(lin.P, (12, 12, 300)), 1., 4); lc = lin.mix(ln * .25, (.50, .44, .36), (.34, .29, .23)); lin = lin.out(lin.blend(.35, lin.pbr(lc, .9, sheen=.3), lin.n('BsdfTranslucent', {0: lc}).outputs[0]))
for s in (-1, 1): P = [[(s * (.80 + u * .62 + (.0 if s > 0 else 0)), WY - .13 + .030 * math.sin(u * 38 + math.sin(z * 2.2) * .7) * (.7 + .3 * math.sin(u * 9)), z) for u in np.linspace(0, 1, 220)] for z in np.linspace(-.6, 1.9, 40)]; grid(P, lin)
wl = plain((.22, .20, .175), .9); [box(s * 1.75, WY + .03, -1, 1.45, .06, 3.2, wl) for s in (-1, 1)]
# table with a linen runner
top = wood((.21, .105, .050), (.085, .038, .018), 1., .42, 0, coat=.25, bump=.0015)
for i in range(6): box(0, -.68 + i * .182, -.040, 2.6, .178, .040, top, bevel=.004)
TY = lambda y: 0; P = [[(x, y, .0022 + .0010 * math.sin(x * 60 + y * 11) * math.sin(y * 37) + (.0018 if abs(abs(y - .06) - .155) < .012 else 0)) for x in np.linspace(-1.3, 1.3, 400)] for y in np.linspace(-.11, .23, 60)]; grid(P, lin)
# the menorah: turned brass, nine arms
br = K(); bn = br.noise(br.P, 34., 7, .65); br = br.out(br.pbr(br.mix(br.step(bn, .42, .80) * .5, (.86, .59, .25), (.30, .17, .06)), bn * .22 + .10, metal=1., nrm=br.bump(bn, .0004))); MX, MY = -.02, .06; Z = .003
lathe([(.0001, 0), (.098, 0), (.100, .005), (.094, .010), (.088, .011), (.080, .018), (.060, .026), (.036, .034), (.020, .046), (.014, .060), (.022, .070), (.026, .080), (.020, .090), (.011, .100), (.010, .130), (.018, .140), (.022, .149), (.017, .158), (.010, .168), (.0095, .215), (.016, .224), (.018, .231), (.013, .240), (.009, .25), (.009, .305), (.0001, .305)], br, (MX, MY, Z), 96)
TOPZ = .298; CUPS = []
for i, r in enumerate((.075, .145, .215, .285)):
    zc = TOPZ; cz = zc - .0; arc = [(MX - r * math.cos(a), MY, Z + cz - r * .80 * math.sin(a)) for a in np.linspace(0, pi, 80)]; tube(arc, .0062, br, 14); bz = Z + cz - r * .80; b = ball((MX, MY, bz), .0145, br, 12, 20, .8)
    for s in (-1, 1): CUPS.append((MX + s * r, i, s)); [ball((MX + s * r * math.cos(a), MY, Z + cz - r * .80 * math.sin(a)), .0098, br, 10, 16) for a in (.42, .95)]
def cup(x, z): lathe([(.0001, -.004), (.007, -.004), (.009, .004), (.012, .010), (.020, .016), (.0215, .019), (.0205, .021), (.0135, .021), (.0125, .030), (.0135, .032), (.0125, .034), (.0088, .034), (.0088, .020), (.0001, .019)], br, (x, MY, z), 48)
order = sorted(CUPS, key=lambda c: -c[0]); SLOT = []   # lit from the right-hand side of the first night on
def wax(c): return plain(c, .45, sss=.7, sssr=(.010, .008, .006), ssss=1., coat=.1)
wm = [wax((.10, .22, .46)), wax((.80, .77, .70))]; wk = plain((.012, .010, .008), .95)
def candle(x, z, m, n, h=.092):
    lathe([(.0001, 0), (.0066, 0), (.0064, h - .003), (.0052, h), (.0001, h - .0012)], m, (x, MY, z), 28); tube([(x, MY, z + h - .002), (x + .0006, MY, z + h + .004), (x + .0015, MY, z + h + .008)], .0007, wk); f = (x + .0015, MY, z + h + .008); mark(f'c{n}', f, (f[0], f[1], f[2] + .026), (x, MY, z)); SLOT.append(f)
    with G(f'C{n}'): light('POINT', (f[0], f[1] - .001, f[2] + .012), .30 if n else .38, (1, .54, .21), .0045, glossy=False)
cup(MX, Z + .305); candle(MX, Z + .326, wm[1], 0, .100)
for n, (x, i, s) in enumerate(order): cup(x, Z + TOPZ + .004); candle(x, Z + TOPZ + .025, wm[n % 2], n + 1, .092 - .003 * (n % 3))
# gelt, doughnuts, dreidel
gd = K(); gn = gd.noise(gd.P, 260., 5); gu, gv, _ = gd.sep(gd.P); st_ = ((gu * 0 + (gu * gu + gv * gv) ** .5) * 900.).sin(); gd = gd.out(gd.pbr((.92, .64, .22), gn * .2 + .16, metal=1., nrm=gd.bump(gn * .6, .0006)))
def coin(): 
    seg = 64; o = lathe([(.0001, .0022), (.0128, .0022), (.0134, .0030), (.0166, .0030), (.0174, .0022), (.0174, -.0022), (.0166, -.0030), (.0134, -.0030), (.0128, -.0022), (.0001, -.0022)], gd, (0, 0, 0), seg); q = [o]
    for a, b in ((0, 1), (.87, -.5), (-.87, -.5)): q.append(tube([(a * .008, b * .008, .0022), (b * -.866 * .008 - a * .5 * .008, a * .866 * .008 - b * .5 * .008, .0022)], .0006, gd, 6))
    for a, b in ((0, -1), (-.87, .5), (.87, .5)): q.append(tube([(a * .008, b * .008, .0022), (b * -.866 * .008 - a * .5 * .008, a * .866 * .008 - b * .5 * .008, .0022)], .0006, gd, 6))
    return join(q)
cn = coin(); hide(cn)
for x, y, z, t in ((.43, -.13, .0062, 0), (.452, -.105, .0125, .12), (.40, -.155, .0062, 0), (.478, -.150, .0062, 0), (.505, -.115, .0062, .0), (.44, -.18, .0062, 0), (.495, -.135, .0128, .16), (.375, -.115, .0062, 0), (.55, -.16, .0062, 0), (.10, -.225, .0035, 0), (-.30, -.24, .0035, 0)): copy(cn, (x, y, z), (t, t * .5, U(0, 6)), 1.12)
cer = plain((.10, .17, .28), .22, coat=.6); DX, DY = -.475, -.060; lathe([(.0001, .004), (.045, .004), (.048, 0), (.052, .003), (.056, .008), (.102, .020), (.112, .026), (.114, .028), (.110, .030), (.098, .025), (.052, .012), (.0001, .011)], cer, (DX, DY, 0), 96)
dn = K(); dz = dn.sep(dn.P)[2]; d1 = dn.noise(dn.P, 60., 7, .65); band = dn.step((dz - .0).abs(), .0065, .0025); dc = dn.mix(dn.step(d1, .35, .7), (.50, .235, .070), (.30, .115, .028)); dc = dn.mix(band, dc, (.76, .52, .25)); sg = dn.step(dn.noise(dn.P, 700., 3, .6), .52, .60) * dn.step(dz + d1 * .012, .010, .020); dn = dn.out(dn.pbr(dn.mix(sg * .85, dc, (.86, .84, .80)), sg * .3 + .55, sss=.15, sssr=(.006, .003, .001), ssss=1., nrm=dn.bump(d1 + sg * .5, .0016)))
jam = plain((.36, .006, .012), .06, coat=.8, sss=.3, sssr=(.006, .001, .001), ssss=1.)
def donut(x, y, z, r, tl): p = [(r * abs(math.sin(t)) ** .72 * (1 - .035 * math.exp(-((t - pi / 2) / .10) ** 2)) + 1e-5, -r * .60 * math.cos(t)) for t in np.linspace(0, pi, 60)]; o = lathe(p, dn, (x, y, z), 72, rot=tl); b = Vector((0, 0, r * .60)); b.rotate(Euler(tl)); j = ball((x + b.x, y + b.y, z + b.z), .0105, jam, 12, 18, .75)
for x, y, z, r, tl in ((-.038, -.022, .036, .038, (.05, -.05, 0)), (.040, -.018, .036, .037, (-.05, .06, 1)), (.002, .044, .036, .038, (.04, .02, 2)), (.004, .002, .079, .037, (-.12, .06, .5))): donut(DX + x, DY + y, z, r, tl)
dw = wood((.46, .27, .12), (.26, .13, .05), 6., .32, 2, coat=.5); dk = plain((.03, .055, .16), .35, coat=.4); font = bpy.data.fonts.load('/usr/share/fonts/truetype/liberation/LiberationSerif-Bold.ttf')
def dreidel():   # tip at the origin
    s = .0185; h = .037; q = [grid([[(x * w, y * w, z) for x, y in ((1, 1), (-1, 1), (-1, -1), (1, -1))] for w, z in ((.0004, 0), (s * .35, .0065), (s * .74, .0145), (s * .97, .0215), (s, .024), (s, .024 + h), (s * .96, .0255 + h), (s * .1, .0262 + h))], dw, True, smooth=False)]; q[0].modifiers.new('b', 'BEVEL').width = .0009
    q.append(lathe([(.0036, .060), (.0032, .078), (.0040, .086), (.0036, .0885), (.0001, .089)], dw, seg=24))
    for i, ch in enumerate('נגהש'):
        c = bpy.data.curves.new('t', 'FONT'); c.body = ch; c.font = font; c.size = .033; c.extrude = .00045; c.bevel_depth = .00012; c.align_x = 'CENTER'; c.align_y = 'CENTER'; o = bpy.data.objects.new('t', c); col.objects.link(o); bpy.context.view_layer.update(); me = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get())); bpy.data.objects.remove(o); me.materials.clear(); me.materials.append(dk); xs = [v.co.x for v in me.vertices]; ys = [v.co.y for v in me.vertices]; mx, my = (min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2
        for v in me.vertices: v.co.x -= mx; v.co.y -= my
        o = bpy.data.objects.new('l', me); o.matrix_world = Matrix.Rotation(i * pi / 2, 4, 'Z') @ Matrix.Translation((0, -s - .0001, .024 + h / 2)) @ Matrix.Rotation(pi / 2, 4, 'X'); col.objects.link(o); q.append(o)
    bpy.context.view_layer.update(); return join(q)
dr = dreidel(); SX, SY_ = .205, -.215; mark('dr', (SX, SY_, 0), (SX, SY_, .1)); S15 = 1.35; dr.scale = (S15,) * 3
def pose(i):   # 0-23 spinning, then four falls of seven frames each
    if i < 24: a = i / 24 * tau; t = .075; dr.matrix_world = Matrix.Translation((SX, SY_, .0002)) @ Matrix.Rotation(a, 4, 'Z') @ Matrix.Rotation(t, 4, 'X') @ Matrix.Rotation(i * 5 / 24 * tau, 4, 'Z') @ Matrix.Scale(S15, 4); return
    f, k_ = divmod(i - 24, 7); u = (k_ + 1) / 7; u = u * u if k_ < 6 else 1.; al = math.atan2(.0185, .024); th = u * (pi / 2 - al) + .06 * (1 - u) + (al if k_ == 6 else al * u); body = pi / 2 - 0.; ang = u * (pi / 2)   # lies on one long side
    lift = .0185 * S15 * math.sin(ang) if ang > .9 else 0; dr.matrix_world = Matrix.Translation((SX, SY_, .0002 + .0185 * S15 * u ** 1.5)) @ Matrix.Rotation(-.62 + (1 - u) * 1.2, 4, 'Z') @ Matrix.Rotation(-ang, 4, 'X') @ Matrix.Rotation(-(f * pi / 2) + pi, 4, 'Z') @ Matrix.Scale(S15, 4)
def lights():
    with G('room'): light('AREA', (1.4, -1.9, 1.9), 5., (1, .72, .46), 1.1, (0, 0, .1))
    with G('dusk'): light('AREA', (0, WY + .40, 1.15), 7.5, (.45, .62, 1), 1.9, (0, -.3, 0), sy=1.4, glossy=False)
lights(); camera((0, -1.18, .40), (0, .08, .212), 34, 5.6, 1.24)
if not SPIN: hide(dr); finish({'pane': (1, 0, 0)}, mist=(0, 40), bounces=8, clamp=5.)
else:   # only the patch of table round the dreidel, once per pose
    import shutil; bpy.context.view_layer.update(); c = wc(sc, sc.camera, Vector((SX, SY_, .045))); x0, x1, y0, y1 = c.x - .062, c.x + .062, c.y - .105, c.y + .095; r = sc.render; r.use_border = r.use_crop_to_border = True; r.border_min_x, r.border_max_x, r.border_min_y, r.border_max_y = x0, x1, y0, y1; json.dump([x0, 1 - y1, x1, 1 - y0], open(HERE + '/hanukkah_spin.json', 'w')); r.use_persistent_data = True
    a, b = map(int, A.get('fr', '0-52').split('-')); os.makedirs(HERE + '/out/spin', exist_ok=True)
    for i in range(a, b): pose(i); finish({}, mist=(0, 40), bounces=6, clamp=5.); shutil.move(f'{HERE}/out/{NAME}_{MODE}.exr', f'{HERE}/out/spin/{i:02d}.exr')
