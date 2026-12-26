# splits a render into its light layers: cleans each, adds lens bloom, stores it so the page can add them back together as light
import OpenEXR, numpy as np, sys, os, json
from PIL import Image
from scipy.ndimage import gaussian_filter as gf
import pyoidn
HERE = os.path.dirname(os.path.abspath(__file__))
def read(p):
    c = {(n if n.startswith('ViewLayer') else q.name() + '.' + n if q.name() else n): v for q in OpenEXR.File(p, separate_channels=True).parts for n, v in q.channels.items()}; k = {n.split('.', 1)[-1] if n.startswith('ViewLayer') else n: v.pixels for n, v in c.items()}; g = lambda n, q: np.ascontiguousarray(np.stack([k[f'{n}.{c_}'] for c_ in q], -1).astype('f4')); return k, g
_dev = None
def clean(rgb, alb, nrm):
    global _dev
    try: return pyoidn.denoise(rgb, albedo=alb, normal=nrm, hdr=True)
    except Exception as e:
        if not _dev: print('oidn api', repr(e)[:200]); _dev = 1
        return rgb
def bloom(a, amt=1.):
    s = a.shape[1] / 2560; b = np.minimum(a, 30); return a * (1 - .12 * amt) + sum(w * amt * np.stack([gf(b[..., i], r * s) for i in range(3)], -1) for r, w in ((1.6, .06), (7, .03), (32, .02), (120, .014)))
enc = lambda x: (np.clip(x / (1 + x), 0, 1) ** (1 / 2.2) * 255 + .5).astype('u1')
def aces(x): return np.clip(x * (2.51 * x + .03) / (x * (2.43 * x + .59) + .14), 0, 1) ** (1 / 2.2)
def layers(name, mode='beauty', amt=1.): return layers_of(f'{HERE}/out/{name}_{mode}.exr', name, amt)
def layers_of(p, name='', amt=1.):
    k, g = read(p); gs = sorted({n.split('.')[0] for n in k if n.startswith('Combined_')}); alb, nrm = g('Denoising Albedo', 'RGB'), g('Denoising Normal', 'XYZ')
    L = {n[9:]: np.maximum(clean(g(n, 'RGB'), alb, nrm), 0) for n in gs}; f = json.load(open(HERE + '/fog.json')).get(name)
    if f: m = np.nan_to_num(k[[q for q in k if q.startswith('Mist')][0]].astype('f4')); y = (np.arange(m.shape[0]) / m.shape[0])[:, None]; q = ((1 - np.exp(-m * f['d'])) * np.minimum(1, np.exp(-(f['hz'] - y) / f['h'])))[..., None].astype('f4'); [L.__setitem__(n, v * (1 - q) + q * np.array(f['c'], 'f4') * (n == f['l'])) for n, v in list(L.items())]
    return {n: bloom(v, amt) for n, v in L.items()}, k
if __name__ == '__main__':
    L, k = layers(sys.argv[1], sys.argv[3] if len(sys.argv) > 3 and '=' not in sys.argv[3] else 'beauty'); w = dict(a.split('=') for a in sys.argv[2].split(',')) if len(sys.argv) > 2 and sys.argv[2] else {}
    print({n: (float(np.median(v)), float(np.percentile(v, 99))) for n, v in L.items()}); s = sum(v * float(w.get(n, 1)) for n, v in L.items()); Image.fromarray((aces(s) * 255).astype('u1')).save(f'{HERE}/out/{sys.argv[1]}.jpg', quality=92)
