# puts the rendered countdown board into the harbor pictures
import OpenEXR, numpy as np, base64, io, json, os, re, subprocess, sys
from PIL import Image
from scipy.ndimage import gaussian_filter as gf
def parts(p): c = OpenEXR.File(p, separate_channels=True).parts[0].channels; return {n: v.pixels for n, v in c.items()}
def put(base, crop, out, feather=6):
    A, B = parts(base), parts(crop); h, w = next(iter(A.values())).shape[:2]; m = np.zeros((h, w), 'f4'); x0, x1, y0, y1 = int(.300 * w) + 2, int(.700 * w) - 2, int(.600 * h) + 2, int(.905 * h) - 2; m[y0:y1, x0:x1] = 1
    if feather: m = np.clip(gf(m, feather) * 2 - 1, 0, 1); m[:y0] = m[y1:] = 0; m[:, :x0] = m[:, x1:] = 0
    n = {k.split('.', 1)[-1] if k.startswith('ViewLayer') else k: k for k in B}
    ch = {}
    for k, v in A.items(): q = k.split('.', 1)[-1] if k.startswith('ViewLayer') else k; b = B[n[q]].astype('f4') if q in n else v; ch[k] = (v.astype('f4') * (1 - m) + b * m).astype(v.dtype)
    OpenEXR.File({'compression': OpenEXR.ZIP_COMPRESSION, 'type': OpenEXR.scanlineimage}, ch).write(out)
if __name__ == '__main__':
    put('beauty.exr', 's_off.exr', 'm_off.exr'); put('beauty.exr', 's_on.exr', 'm_on.exr'); put('flash.exr', 's_flash.exr', 'm_flash.exr'); put('mask.exr', 's_mask.exr', 'm_mask.exr', 0)
    P = [subprocess.Popen([sys.executable, 'grade.py', f'm_{k}.exr', f'm_{k}.png']) for k in ('off', 'on')]; [p.wait() for p in P]
    a, b = [(np.asarray(Image.open(f'm_{k}.png').convert('RGB')).astype('f4') / 255) ** 2.2 for k in ('off', 'on')]; Image.open('m_off.png').save('m_beauty.jpg', quality=93)
    d = np.clip(b - a, 0, 1); h, w = d.shape[:2]; box = (int(.31 * w), int(.60 * h), int(.69 * w), int(.90 * h)); d = d[box[1]:box[3], box[0]:box[2]]; e = 24; r = np.ones(d.shape[:2], 'f4'); ramp = np.linspace(0, 1, e)
    r[:e] *= ramp[:, None]; r[-e:] *= ramp[::-1, None]; r[:, :e] *= ramp; r[:, -e:] *= ramp[::-1]; d = np.clip(d - .0012, 0, 1) * r[..., None]
    Image.fromarray((d ** (1 / 2.2) * 255 + .5).astype('u1')).save('m_label.jpg', quality=90, subsampling=0); json.dump([box[0] / w, box[1] / h, (box[2] - box[0]) / w, (box[3] - box[1]) / h], open('m_label.json', 'w')); print('merged', d.max())
