# one butterfly wing seen from above, drawn large and scaled down; the page mirrors and flaps it
from PIL import Image, ImageDraw, ImageFilter; import math, random; random.seed(4); N = 1024; im = Image.new('RGBA', (N, N), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
def curve(P, n=24):
    o = []
    for i in range(len(P)):
        p0, p1, p2, p3 = (P[(i + k) % len(P)] for k in (-1, 0, 1, 2)); o += [tuple(.5 * (2 * p1[j] + (p2[j] - p0[j]) * t + (2 * p0[j] - 5 * p1[j] + 4 * p2[j] - p3[j]) * t * t + (3 * p1[j] - p0[j] - 3 * p2[j] + p3[j]) * t ** 3) for j in (0, 1)) for t in [k / n for k in range(n)]]
    return o
S = lambda P: [(x * N, y * N) for x, y in P]; fore = curve(S([(.03, .47), (.22, .28), (.55, .08), (.90, .05), (.96, .14), (.86, .33), (.80, .47), (.62, .56), (.30, .55)])); hind = curve(S([(.03, .50), (.30, .50), (.58, .55), (.72, .68), (.66, .84), (.50, .94), (.33, .90), (.17, .70)])); bk = (18, 11, 8, 255)
for P, c1, c2, root in ((hind, (232, 122, 24), (246, 170, 62), (.05, .50)), (fore, (226, 98, 14), (244, 146, 40), (.04, .48))):
    d.polygon(P, fill=bk); m = Image.new('L', (N, N), 0); ImageDraw.Draw(m).polygon(P, fill=255); cx = sum(p[0] for p in P) / len(P); cy = sum(p[1] for p in P) / len(P); inn = m.filter(ImageFilter.MinFilter(65 if P is fore else 71)); g = Image.linear_gradient('L').resize((N, N)).rotate(90); col = Image.composite(Image.new('RGBA', (N, N), c2 + (255,)), Image.new('RGBA', (N, N), c1 + (255,)), g); im.paste(col, (0, 0), inn); d = ImageDraw.Draw(im)
    e = P[len(P) // 9::len(P) // 9][:8]
    for q in e: d.line([(root[0] * N, root[1] * N), q], fill=bk, width=13)
    r0 = curve([(root[0] * N + (cx - root[0] * N) * .5 + 120 * math.cos(a), root[1] * N + (cy - root[1] * N) * .5 + 60 * math.sin(a)) for a in [i / 6 * math.tau for i in range(6)]]); d.line(r0 + r0[:2], fill=bk, width=12)
    for k in range(0, len(P), 7):
        x, y = P[k]; dx, dy = cx - x, cy - y; l = math.hypot(dx, dy)
        if x > .42 * N or y > .72 * N: d.ellipse([x + dx / l * 26 - 9, y + dy / l * 26 - 9, x + dx / l * 26 + 9, y + dy / l * 26 + 9], fill=(250, 240, 222, 255))
im.resize((128, 128), Image.LANCZOS).save('out/w/wing.png')
