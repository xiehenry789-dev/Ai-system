# turns the loose Christmas pieces into see-through pictures
import sys, os, json, numpy as np
from PIL import Image
from post import read, clean, aces, HERE
D = HERE + '/out/x/'; os.makedirs(HERE + '/out/w', exist_ok=True); only = sys.argv[1].split(',') if len(sys.argv) > 1 else None
for f in sorted(os.listdir(D)):
    n = f[:-4]
    if only and not any(n.startswith(q) for q in only): continue
    k, g = read(D + f); c = g('Combined', 'RGBA'); rgb = clean(c[..., :3].copy(order='C'), g('Denoising Albedo', 'RGB'), g('Denoising Normal', 'XYZ')); a = np.clip(clean(np.repeat(c[..., 3:], 3, 2).copy(order='C'), g('Denoising Albedo', 'RGB'), g('Denoising Normal', 'XYZ'))[..., 0], 0, 1); a = np.where(a > .995, 1, np.where(a < .005, 0, a)); a = np.minimum(a, 1); q = aces(np.maximum(rgb, 0) / np.maximum(a, 1e-3)[..., None]); q = np.where(a[..., None] < .01, 0, q); Image.fromarray((np.dstack([q, a]) * 255 + .5).astype('u1'), 'RGBA').save(f'{HERE}/out/w/{n}.png')
