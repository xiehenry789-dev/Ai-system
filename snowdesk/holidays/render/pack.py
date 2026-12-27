# packs a finished scene for its page: every light its own picture, stored compactly.  pack.py NAME [preview]
import sys, os, json, io, base64, numpy as np
from PIL import Image
from post import read, layers, clean, bloom, enc, aces, HERE
Ls = lambda p, n: [f'{p}{i}' for i in range(n)]
CFG = {   # col: picture = light layer, width | lum: three lights share one picture | sum: colour of all of them | w: how bright each is in the still picture
 'lunar': dict(col={'bg': ('moon', 2560), 'warm': ('warm', 1600), 'fl': ('flash', 1280)}, w=dict(moon=1.25, warm=1, flash=0)),
 'valentine': dict(col={'bg': ('candle', 2560), 'dk': ('dusk', 1600), 'rm': ('room', 1600)}, out=1, w=dict(candle=1, dusk=1, room=1)),
 'patrick': dict(col={'bg': ('sun', 2560), 'sk': ('sky', 2560)}, w=dict(sun=1, sky=1)),
 'easter': dict(col={'bg': ('sun', 2560), 'sk': ('sky', 2560)}, w=dict(sun=1, sky=1)),
 'eid': dict(col={'bg': ('moon', 2560)}, lum={'l0': Ls('L', 3), 'l1': ['L3', 'L4', 'L5']}, sum={'sm': Ls('L', 6)}, w=dict(moon=1.3, **{q: 9 for q in Ls('L', 6)})),
 'july4': dict(col={'bg': ('dusk', 2560), 'lp': ('lamps', 1600), 'bu': ('burst', 1600), 'sp4': ('spark', 1280)}, w=dict(dusk=1.2, lamps=1, burst=0, spark=0)),
 'halloween': dict(col={'bg': ('moon', 2560), 'to': ('torch', 2560), 'wi': ('win', 1600)}, lum={'l0': Ls('P', 3), 'l1': ['P3', 'P4']}, sum={'sm': Ls('P', 5)}, w=dict(moon=1.6, torch=.3, win=1, **{q: 5 for q in Ls('P', 5)})),
 'diwali': dict(col={'bg': ('dusk', 2560)}, lum={'l0': Ls('L', 3), 'l1': ['L3', 'L4', 'L5'], 'l2': ['L6', 'L7']}, sum={'sm': Ls('L', 8)}, sw=2560, lw=1920, w=dict(dusk=1.2, **{q: 3 for q in Ls('L', 8)})),
 'thanksgiving': dict(col={'bg': ('sun', 2560), 'sk': ('sky', 2560), 'lp': ('lamp', 1280)}, w=dict(sun=1, sky=1, lamp=1)),
 'hanukkah': dict(col={'bg': ('dusk', 2560), 'rm': ('room', 1600)}, lum={'l0': Ls('C', 3), 'l1': ['C3', 'C4', 'C5'], 'l2': ['C6', 'C7', 'C8']}, sum={'sm': Ls('C', 9)}, sw=2560, w=dict(dusk=.9, room=1, **{q: 6 for q in Ls('C', 9)})),
 'christmas': dict(col={'bg': ('dusk', 2560), 'lp': ('lamps', 2048)}, lum={'l0': Ls('T', 3), 'l1': ['T3']}, lw=2560, w=dict(dusk=1.2, lamps=1, T0=1, T1=1, T2=1, T3=1)),
}
def uri(im, f='WEBP', **k): b = io.BytesIO(); im.save(b, f, **k); return f'data:image/{f.lower()};base64,' + base64.b64encode(b.getvalue()).decode()
def fit(a, w): h = round(a.shape[0] * w / a.shape[1]); return a if a.shape[1] <= w else np.stack([np.asarray(Image.fromarray(a[..., i].astype('f4')).resize((w, h), Image.HAMMING)) for i in range(a.shape[2])], -1).clip(0)
def pack(name):
    c = CFG[name]; L, k = layers(name); img, sc = {}, {}
    if name == 'christmas':   # the lantern's arm was lost against the dark trees: a thicker one of the post's own wood, with snow along it
        from PIL import ImageDraw
        h, w = L['dusk'].shape[:2]; q = w / 1920; o = 4; x0, y0, bw, bh = 870, 590, 110, 60
        def line(pts, t): im = Image.new('L', (int(bw * q * o), int(bh * q * o))); d = ImageDraw.Draw(im); P = [((x - x0) * q * o, (y - y0) * q * o) for x, y in pts]; d.line(P, fill=255, width=max(1, int(t * q * o)), joint='curve'); [d.ellipse((x - t * q * o / 2, y - t * q * o / 2, x + t * q * o / 2, y + t * q * o / 2), fill=255) for x, y in P]; return np.asarray(im.resize((int(bw * q), int(bh * q)), Image.BOX)).astype('f4')[..., None] / 255
        arm = [(893 + i * 4.2, 624 - 5 * np.sin(i / 16 * np.pi * .8)) for i in range(17)]; wood = line(arm, 6.5); brace = line([(894, 656), (904, 641), (922, 622)], 4); snow = line([(x, y - 4.2 + .5 * np.sin(x * .9)) for x, y in arm[2:]], 4.2); hook = line([(950, 622), (950, 637)], 2.4)
        Y, X = slice(int(y0 * q), int(y0 * q) + wood.shape[0]), slice(int(x0 * q), int(x0 * q) + wood.shape[1]); at = lambda v, x, y, r: v[int((y - r) * q):int((y + r) * q), int((x - r) * q):int((x + r) * q)].mean((0, 1)); down = np.linspace(.55, 1.25, wood.shape[0])[:, None, None]
        for n, v in L.items():
            cc = v[Y, X]; tone = at(v, 893, 690, 3) * .5 + at(v, 898, 660, 2) * .5; cap = at(v, 893, 609, 2)
            for m, k in ((hook, tone * .35), (brace, tone * .9), (wood, tone[None, None] * down), (snow, cap * .85)): cc = cc * (1 - m) + k * m
            v[Y, X] = cc
    if name == 'valentine':
        for v in L.values():
            h, w = v.shape[:2]; y0, y1 = int(.7820 * h), int(.8110 * h)
            for a, b in ((0, int(.0282 * w)), (int(.9705 * w), w)): top = v[y0 - 8:y0 - 2, a:b].mean(0); bot = v[y1 + 2:y1 + 6, a:b].mean(0); q = np.linspace(0, 1, y1 - y0)[:, None, None]; v[y0:y1, a:b] = top[None] * np.where(q < .93, 1, .8)
    def put(key, a, w, jpg=False, q=84): a = fit(np.maximum(a, 0), w); p = float(np.percentile(a.max(-1), 99.2)); s = float(np.clip(1 / max(p, 1e-6), .4, 300)); sc[key] = 1 / s; a = a * s; a = a * np.minimum(1, 10 / np.maximum(a.max(-1, keepdims=True), 1e-6)); im = Image.fromarray(enc(a)); img[key] = uri(im, 'JPEG', quality=q + 2, subsampling=0, optimize=True) if jpg else uri(im, 'WEBP', quality=q, method=4)
    for key, (l, w) in c['col'].items(): put(key, L[l], w)
    if not c.get('nolum'):
        for key, ls in c.get('lum', {}).items(): z = np.stack([L[l].mean(-1) for l in ls] + [np.zeros_like(L[ls[0]][..., 0])] * (3 - len(ls)), -1); put(key, z, c.get('lw', 1600), True)
    for key, ls in c.get('sum', {}).items():
        a = sum(L[l] for l in ls)
        if key != 'sm': put(key, a, c.get('sw', 1600), q=82); continue
        a = fit(np.maximum(a, 0), c.get('sw', 1600)); e = np.percentile(a.mean(-1), 30) * .15 + 1e-7; av = a.mean((0, 1)); av /= av.mean(); a = a + e * av; a /= a.max(-1, keepdims=True); img['sm'] = uri(Image.fromarray((a ** (1 / 2.2) * 255 + .5).astype('u1')), 'JPEG', quality=86, subsampling=0, optimize=True)   # only the colour; how bright comes from the three-in-one pictures
    pos = json.load(open(f'{HERE}/{name}.json')); extra = {}
    mp = f'{HERE}/out/{name}_mask.exr'
    if os.path.exists(mp): _, g = read(mp); m = np.clip(g('Combined', 'RGB'), 0, 1); img['mk'] = uri(Image.fromarray((m * 255 + .5).astype('u1')), 'PNG', optimize=True)
    if c.get('out'): Lo, _ = layers(name, 'out', .5); put('ou', sum(Lo.values()), 1600, q=86)
    if name in EXTRA: EXTRA[name](img, sc, pos, put)
    s = sum(v * c['w'].get(n, 1) for n, v in L.items()); still = Image.fromarray((aces(s) * 255).astype('u1')); still.resize((1600, 900), Image.LANCZOS).save(f'{HERE}/pack/{name}.jpg', quality=90); img['still'] = uri(still.resize((1280, 720), Image.LANCZOS), 'JPEG', quality=80)
    js = 'const PACK=' + json.dumps(dict(img=img, sc={k_: round(v, 7) for k_, v in sc.items()}, pos=pos), separators=(',', ':')) + ';'; open(f'{HERE}/pack/{name}.js', 'w').write(js); print(name, len(js) >> 10, 'KB', {k_: len(v) >> 10 for k_, v in img.items()})
def sheet(cells, cols):   # same-size see-through pictures side by side
    h, w = cells[0].shape[:2]; rows = -(-len(cells) // cols); S = np.zeros((rows * h, cols * w, 4), 'u1')
    for i, a in enumerate(cells): S[i // cols * h:i // cols * h + h, i % cols * w:i % cols * w + w] = a
    return Image.fromarray(S, 'RGBA')
def cut(name, mode='sprite', gain=1.):   # one see-through picture from a render on nothing
    k, g = read(f'{HERE}/out/{name}_{mode}.exr'); n = [q.split('.')[0] for q in k if q.startswith('Combined_') and q.endswith('.R')]; al, nr = g('Denoising Albedo', 'RGB'), g('Denoising Normal', 'XYZ'); rgb = clean(sum(g(q, 'RGB') for q in n), al, nr) * gain; a = g('Combined', 'RGBA')[..., 3]; a = np.clip(a, 0, 1); q = np.maximum(rgb, 0) / np.maximum(a, 1e-3)[..., None]; q = np.clip(q, 0, 1) ** (1 / 2.2); q[a < .004] = 0; return (np.dstack([q, a]) * 255 + .5).astype('u1')
EXTRA = {}
if __name__ == '__main__':
    exec(open(HERE + '/extra.py').read()) if os.path.exists(HERE + '/extra.py') else None
    for n in sys.argv[1:]: pack(n)
