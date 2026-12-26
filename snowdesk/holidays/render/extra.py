# the small pictures and maps each page needs besides its light layers
from PIL import ImageFilter
def cell(p, size, gain=1.):   # p.exr -> square see-through cell, linear light stored with plain gamma
    k, g = read(p); n = sorted({q.split('.')[0] for q in k if q.startswith('Combined_')}) or ['Combined']; al, nr = g('Denoising Albedo', 'RGB'), g('Denoising Normal', 'XYZ'); rgb = clean(sum(g(q, 'RGB') for q in n), al, nr) * gain; a = np.clip(g('Combined', 'RGBA')[..., 3], 0, 1); q = np.clip(np.maximum(rgb, 0) / np.maximum(a, 1e-3)[..., None], 0, 1) ** (1 / 2.2)
    from scipy.ndimage import distance_transform_edt as edt; ix = edt(a < .5, return_distances=False, return_indices=True); q = np.where(a[..., None] < .5, q[ix[0], ix[1]], q); im = Image.fromarray((np.dstack([q, a]) * 255 + .5).astype('u1'), 'RGBA')
    ch = [c.resize(size, Image.LANCZOS) for c in im.split()]; return Image.merge('RGBA', ch)
def atlas(cells, cell_, cols, img, pos):   # {name: picture}
    w, h = cell_; rows = -(-len(cells) // cols); S = Image.new('RGBA', (w * cols, h * rows)); pos['atlas'] = {}
    for i, (n, c) in enumerate(cells.items()): x, y = i % cols * w, i // cols * h; S.paste(c, (x + (w - c.width) // 2, y + (h - c.height) // 2)); pos['atlas'][n] = [round(v, 6) for v in ((x + (w - c.width) // 2 + 1) / S.width, (y + (h - c.height) // 2 + 1) / S.height, (x + (w + c.width) // 2 - 1) / S.width, (y + (h + c.height) // 2 - 1) / S.height)]
    img['atlas'] = uri(S, 'WEBP', quality=88, alpha_quality=95, method=4, exact=True)
X = lambda n: f'{HERE}/out/x/{n}.exr'
def x_lunar(img, sc, pos, put):
    atlas({'lan': cell(X('skylan'), (210, 258), .55), 'bit': cell(X('petal0'), (64, 64))}, (212, 260), 2, img, pos)
    if os.path.exists(f'{HERE}/out/lunar_ns.exr'): L, _ = layers('lunar', 'ns'); put('ns', L['moon'], 2560); put('nw', L['warm'], 2560)
def x_valentine(img, sc, pos, put): atlas({f'p{i}': cell(X(f'petal{i}'), (128, 128)) for i in range(4)}, (128, 128), 4, img, pos)
def x_patrick(img, sc, pos, put): d = {f'c{i}': cell(X(f'coin{i}'), (112, 112)) for i in range(8)}; p = f'{HERE}/out/patrick_sprite.exr'; os.path.exists(p) and d.update(clover=cell(p, (112, 112))); atlas(d, (112, 112), 3, img, pos)
def x_halloween(img, sc, pos, put):
    a = np.asarray(cell(f'{HERE}/out/halloween_sprite.exr', (300, 480))).astype('f4'); ys = np.where(a[..., 3].max(1) > 60)[0]; h = ys[-1] - ys[0]; g = np.random.default_rng(4).random(300) * .055 + np.random.default_rng(5).random(300) * .03
    t = (ys[-1] - np.arange(480)[:, None]) / h; a[..., 3] *= np.clip((t - g[None]) / .07, 0, 1) ** 1.5; atlas({'fig': Image.fromarray(a.astype('u1'), 'RGBA')}, (300, 480), 1, img, pos)   # his feet go into the grass
def x_easter(img, sc, pos, put):
    from scipy.ndimage import distance_transform_edt as edt
    d = {n: Image.open(f'{HERE}/out/w/{n}.png').resize((284, 360), Image.LANCZOS) for n in ('brush', 'brist')}; d['wing'] = Image.open(f'{HERE}/out/w/wing.png'); atlas(d, (286, 362), 3, img, pos)
    _, g = read(f'{HERE}/out/easter_uv.exr'); a = np.clip(g('Combined', 'RGB'), 0, 1); far = a[..., 2] < .15; ix = edt(far, return_distances=False, return_indices=True); near = a[ix[0], ix[1]]; W = a.shape[1]; cx = np.arange(W) / W; mid = [pos[f'egg{i}'][0][0] for i in range(5)]; idx = np.argmin(np.abs(cx[None, :, None] - np.array(mid)), -1).repeat(a.shape[0], 0); cov = np.clip(a[..., 2] / (.2 + idx * .16), 0, 1)
    core = cov > .97; ix = edt(~core, return_distances=False, return_indices=True); u = a[ix[0], ix[1], 0]; v = a[ix[0], ix[1], 1]; u16 = (u * 65535 + .5).astype('u2'); v16 = (v * 65535 + .5).astype('u2'); near = edt(~core) > 6; u16[near] = 0; v16[near] = 0
    img['uva'] = uri(Image.fromarray(np.dstack([u16 >> 8, v16 >> 8, (cov * 255 + .5).astype('u2')]).astype('u1')), 'PNG', optimize=True); img['uvb'] = uri(Image.fromarray(np.dstack([u16 & 255, v16 & 255, u16 * 0]).astype('u1')), 'PNG', optimize=True)
def x_thanksgiving(img, sc, pos, put):
    p = f'{HERE}/out/thanksgiving_sprite.exr'
    if os.path.exists(p): A_ = cell(p, (1200, 600)); atlas({f'l{i}': A_.crop((round((i % 4 + .5) * 1200 / 4 - 150), round((i // 4 + .5) * 600 / 2 - 150), round((i % 4 + .5) * 1200 / 4 + 150), round((i // 4 + .5) * 600 / 2 + 150))) for i in range(8)}, (300, 300), 4, img, pos)
    p = f'{HERE}/out/thanksgiving_depth.exr'
    if os.path.exists(p): _, g = read(p); a = np.clip(g('Combined', 'RGB')[..., 0], 0, 1); img['depth'] = uri(Image.fromarray((np.repeat(a[..., None], 3, 2) * 255 + .5).astype('u1')), 'PNG', optimize=True)
def x_hanukkah(img, sc, pos, put):
    d = f'{HERE}/out/spin/'
    if not os.path.isdir(d) or len(os.listdir(d)) < 52: return
    pos['spin'] = json.load(open(HERE + '/hanukkah_spin.json')); F = []
    for i in range(52): L, _ = __import__('post').layers_of(d + f'{i:02d}.exr'); F.append((L['dusk'], L['room'], sum(v for n, v in L.items() if n[0] == 'C')))
    h, w = F[0][0].shape[:2]; pos['spinpx'] = [w, h]; cols = 8
    for q, key in enumerate(('s0', 's1', 's2')):
        S = np.zeros((7 * h, cols * w, 3), 'f4')
        for i, f in enumerate(F): S[i // cols * h:i // cols * h + h, i % cols * w:i % cols * w + w] = f[q]
        put(key, S, 99999)
def x_diwali(img, sc, pos, put):
    atlas({f'p{i}': cell(X(f'petal{i}'), (96, 96)) for i in range(4)}, (96, 96), 4, img, pos); pos['groups'] = json.load(open(HERE + '/diwali_groups.json'))
EXTRA = dict(diwali=x_diwali, lunar=x_lunar, valentine=x_valentine, patrick=x_patrick, halloween=x_halloween, easter=x_easter, thanksgiving=x_thanksgiving, hanukkah=x_hanukkah)
def x_christmas(img, sc, pos, put):
    L, _ = layers('christmas'); pos['tc'] = [[round(float(v), 4) for v in (lambda m: m / m.mean())(np.minimum(L[f'T{i}'], np.percentile(L[f'T{i}'], 99.7)).mean((0, 1)))] for i in range(4)]; print(pos['tc'])
    info = json.load(open(HERE + '/christmas_sprites.json')); ims = {n: Image.open(f'{HERE}/out/w/{n}.png') for n in info}; W = 2048; x = y = rh = 0; pos['spr'] = {}
    order = sorted(ims, key=lambda n: -ims[n].height); place = {}
    for n in order:
        im = ims[n]
        if x + im.width + 2 > W: x = 0; y += rh + 2; rh = 0
        place[n] = (x, y); rh = max(rh, im.height); x += im.width + 2
    S = Image.new('RGBA', (W, y + rh))
    for n, (a, b) in place.items(): S.paste(ims[n], (a, b)); cx, cz, uw, uh, px = info[n]; pos['spr'][n] = [a, b, ims[n].width, ims[n].height, cx, cz, uw, uh]
    img['_spr'] = uri(S, 'WEBP', quality=86, alpha_quality=92, method=4); print('sprites', S.size)
EXTRA['christmas'] = x_christmas
