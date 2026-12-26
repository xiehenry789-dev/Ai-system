# small things that move about in the live pages, each rendered on nothing, seen straight on
from lib import *; import lib, shutil
sc.render.film_transparent = True; os.makedirs(HERE + '/out/x', exist_ok=True); INFO = {}; ONLY = A.get('only', '').split(',') if A.get('only') else None
cd = bpy.data.cameras.new('c'); cam = bpy.data.objects.new('c', cd); col.objects.link(cam); cd.type = 'ORTHO'; cam.rotation_mode = 'QUATERNION'; sc.camera = cam; cam.location = (0, -20, 0); cam.rotation_quaternion = Euler((pi / 2, 0, 0)).to_quaternion(); keep = {cam.name}
def shot(name, w, h, px, sky=(.5, .5, .5)):
    if not ONLY or any(name.startswith(q) for q in ONLY): world(lambda k: (sky, 1.), None); lib.W, lib.H = round(w * px), round(h * px); cd.ortho_scale = max(w, h); finish(bounces=8, clamp=6.); shutil.move(f'{HERE}/out/{NAME}_{MODE}.exr', f'{HERE}/out/x/{name}.exr')
    for o in list(col.objects):
        if o.name not in keep: bpy.data.objects.remove(o)
# a paper sky lantern, lit by its own small fire
k = K(); n = k.noise(k.P, 3., 6, .6); u, v, _ = k.sep(k.UV); rib = ((u * 6.).fract() - .5).abs() * 2; c = k.mix(n * .5, (.86, .60, .36), (.80, .44, .20)); c = k.mix(k.step(rib, .90, .99) * .5, c, (.35, .15, .05)); pap = k.out(k.blend(.68, k.pbr(c, .8, nrm=k.bump(n, .05)), k.n('BsdfTranslucent', {0: c}).outputs[0]))
P = [(.36, -.55), (.40, -.40), (.455, -.10), (.485, .15), (.475, .36), (.42, .50), (.30, .585), (.14, .625), (.0001, .635)]; lathe(P, pap, (0, 0, 0), 96); tube([(.36 * math.cos(a), .36 * math.sin(a), -.55) for a in np.linspace(0, tau, 60)], .012, plain((.18, .10, .04), .8)); ball((0, 0, -.52), .055, glow((1, .62, .26), 34), 10, 14, 1.4); light('POINT', (0, 0, -.40), 14, (1, .55, .22), .06); shot('skylan', 1.1, 1.35, 230, (.02, .03, .05))
# rose petals, four shapes, seen flat
for i in range(4):
    k = K(); u, v, _ = k.sep(k.UV); q = k.mix(k.step(v, .0, .8), (.20, .003, .010), (.50, .012, .030)); q = k.mix(k.noise(k.map(k.P, (1, 9, 1)), 3., 5) * .35, q, (.16, .002, .008)); m = k.out(k.blend(.25, k.pbr(q, .55, sheen=.5, sheent=(1, .4, .45)), k.n('BsdfTranslucent', {0: q}).outputs[0])); P = []
    for v_ in np.linspace(0, 1, 40):
        wd = .46 * math.sin(pi * (v_ * .60 + .13)) ** .85 * (1 if v_ < .85 else math.sqrt(max(0, 1 - ((v_ - .85) / .152) ** 2)) * .999 + .001); P.append([(x * wd, -.22 * (x * x) * (1 + .4 * math.sin(i * 2 + 3 * v_)) - .10 * math.sin(v_ * 3 + i), -.45 + .9 * v_ + .02 * math.sin(x * 5 + i * 2) * v_) for x in np.linspace(-1, 1, 41)])
    grid(P, m); light('SUN', (-3, -5, 6), 3.0, (1, .95, .9), .2, (0, 0, 0)); shot(f'petal{i}', 1.0, 1.0, 128, (.45, .45, .5))
# a gold coin turning, eight views of half a turn
gd = K(); gn = gd.noise(gd.P, 9., 6); gd = gd.out(gd.pbr(gd.mix(gn * .4, (.95, .62, .18), (.62, .34, .07)), gn * .15 + .16, metal=1., nrm=gd.bump(gd.noise(gd.P, 26., 4), .006)))
for i in range(8):
    o = lathe([(.0001, .026), (.37, .026), (.385, .05), (.45, .05), (.465, .035), (.465, -.035), (.45, -.05), (.385, -.05), (.37, -.026), (.0001, -.026)], gd, (0, 0, 0), 90); q = [o]
    for f in (1, -1):
        for a in (90, 210, 330): a = math.radians(a); q.append(lathe([(.0001, .02), (.105, .016), (.115, 0), (.0001, 0)], gd, (.125 * math.cos(a), .125 * math.sin(a), f * .026), 24, rot=(0 if f > 0 else pi, 0, 0)))
        q.append(tube([(0, 0, f * .035), (.03, -.13, f * .035), (.07, -.25, f * .035)], .018, gd, 8))
    j = join(q); j.rotation_mode = 'QUATERNION'; j.rotation_quaternion = Matrix.Rotation(i / 8 * pi, 4, 'Z').to_quaternion() @ Euler((pi / 2, 0, 0)).to_quaternion(); light('SUN', (-3, -5, 6), 3.0, (1, .92, .8), .1, (0, 0, 0)); light('AREA', (3, -6, 1), 260, (1, .95, .85), 3, (0, 0, 0)); shot(f'coin{i}', 1.0, 1.0, 112, (.35, .40, .48))
# the paint brush that follows the mouse: once with white bristles alone (to be coloured) and once the rest of it
for part in ('brush', 'brist'):
    w = K(); wn = w.noise(w.map(w.P, (30, 2, 2)), 3., 5); wd_ = w.out(w.pbr(w.mix(wn, (.42, .05, .03), (.30, .03, .02)), .28, coat=.6)); fer = metal((.80, .76, .70), .22, .3, 60.); b = K(); bn = b.noise(b.map(b.P, (60, 60, 2)), 3., 4); br = b.out(b.pbr(b.mix(bn, (.95, .95, .95), (.60, .60, .60)), .42)); R0 = (0, math.radians(-38), 0); T0 = Matrix.Rotation(math.radians(38), 4, 'Y')
    H = lathe([(.0001, -.10), (.016, -.09), (.034, -.03), (.044, .06), (.043, .13), (.036, .20)], br, (0, 0, 0), 40); F = lathe([(.036, .17), (.043, .18), (.046, .30), (.041, .34), (.041, .36), (.045, .37), (.045, .40), (.038, .42)], fer, (0, 0, 0), 40); S_ = lathe([(.036, .40), (.052, .52), (.056, .70), (.040, 1.1), (.028, 1.6), (.022, 1.95), (.0001, 2.0)], wd_, (0, 0, 0), 40)
    for o in (H, F, S_): o.matrix_world = Matrix.Translation((-.62, 0, -.80)) @ T0 @ Matrix.Translation((0, 0, .10))
    [setattr(o, 'visible_camera', False) for o in ((F, S_) if part == 'brist' else (H,))]
    light('SUN', (-3, -5, 6), 3.2, (1, .95, .88), .15, (0, 0, 0)); shot(part, 1.5, 1.9, 190, (.42, .46, .52))
