import OpenEXR, numpy as np, sys
from PIL import Image
from scipy.ndimage import gaussian_filter as gf
def load(p):
    c = OpenEXR.File(p, separate_channels=True).parts[0].channels; k = {n.split('.',1)[-1] if n.startswith('ViewLayer') else n: v.pixels for n, v in c.items()}
    return np.stack([k['Combined.' + q] for q in 'RGB'], -1).astype('f4'), next((v for n, v in k.items() if n.startswith('Mist')), None)
a, mist = load(sys.argv[1]); s = a.shape[1] / 2560
if mist is not None:
    q = np.clip(mist.astype('f4'), 0, 1); q = np.where(q >= .999, 0, q)[..., None]; a = a * (1 - q * .55) + np.array([.052, .040, .034], 'f4') * q * .9
b = np.minimum(a, 14); bloom = sum(w * np.stack([gf(b[..., i], r * s) for i in range(3)], -1) for r, w in ((1.6, .07), (7, .035), (32, .022), (120, .014))); a = a * .86 + bloom
def aces(x): x = x * 1.9; return np.clip(x * (2.51 * x + .03) / (x * (2.43 * x + .59) + .14), 0, 1)
a = aces(a) ** (1 / 2.2); a += np.random.default_rng(1).normal(0, .0065, a.shape[:2])[..., None]
Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype('u1')).save(sys.argv[2], quality=93)
