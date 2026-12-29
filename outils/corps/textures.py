"""Marques du visage (planche 4 x 2) et grain des matières (tissu, cuir, cheveux, matelassé), dessinés ici."""
import numpy as np, sys
from PIL import Image, ImageDraw, ImageFilter
rng = np.random.default_rng(4); C = 256; E = 4
def case():
    im = Image.new("RGBA", (C * E, C * E), (0, 0, 0, 0)); return im, ImageDraw.Draw(im)
P = lambda u, v: (u * C * E, v * C * E)
def trait(d, pts, l, c):
    for k in range(len(pts) - 1): d.line([P(*pts[k]), P(*pts[k + 1])], fill=c, width=int(l * E))
    for p in pts: x, y = P(*p); r = l * E / 2; d.ellipse([x - r, y - r, x + r, y + r], fill=c)
def cicatrice(d, pts, l=4.0, c=(176, 92, 84, 225)):
    trait(d, pts, l * 1.7, (200, 120, 104, 110)); trait(d, pts, l * .8, c)
    for k in range(1, len(pts) - 1): x, y = pts[k]; trait(d, [(x - .022, y - .008), (x + .022, y + .008)], 1.6, (170, 96, 86, 170))
cases = [case()[0]]
im, d = case(); cicatrice(d, [(.62, .60), (.655, .65), (.675, .71), (.71, .76), (.725, .81)]); cases.append(im)
im, d = case(); cicatrice(d, [(.635, .37), (.65, .43)], 3.6); cicatrice(d, [(.665, .565), (.675, .62), (.70, .67)], 3.6); cases.append(im)
im, d = case()
for _ in range(120):
    u, v = rng.normal(.5, .125), rng.normal(.625, .045)
    if abs(u - .5) < .30: x, y = P(u, v); r = rng.uniform(1.0, 2.3) * E / 2; d.ellipse([x - r, y - r, x + r, y + r], fill=(146, 84, 52, int(rng.uniform(90, 190))))
cases.append(im)
im, d = case(); enc = (38, 52, 74, 205)
for sg in (1, -1):
    x = lambda u: .5 + sg * u
    trait(d, [(x(.10), .60), (x(.17), .625), (x(.25), .61), (x(.31), .57)], 4, enc); trait(d, [(x(.12), .64), (x(.18), .665), (x(.25), .655)], 3, enc)
    for k in range(3): u, v = P(x(.30 - .03 * k), .50 - .035 * k); d.ellipse([u - 9, v - 9, u + 9, v + 9], fill=enc)
trait(d, [(.5, .84), (.5, .93)], 4, enc); trait(d, [(.47, .86), (.47, .91)], 3, enc); trait(d, [(.53, .86), (.53, .91)], 3, enc); cases.append(im)
im, d = case()
for k, v in enumerate((.30, .36, .62, .68)): trait(d, [(.02, v), (.98, v)], 6, enc)
for k in range(7): u = .08 + .14 * k; trait(d, [(u, .56), (u + .07, .42), (u + .14, .56)], 5, enc)
cases.append(im)
im, d = case()
for _ in range(260):
    a, r_ = rng.uniform(0, 6.3), rng.uniform(0, 1) ** .6; u, v = .30 + np.cos(a) * r_ * .13, .66 + np.sin(a) * r_ * .17; x, y = P(u, v); r = rng.uniform(4, 16) * E / 2 * (1.1 - r_); d.ellipse([x - r, y - r, x + r, y + r], fill=(int(rng.uniform(168, 206)), int(rng.uniform(84, 118)), int(rng.uniform(76, 100)), 66))
cases.append(im.filter(ImageFilter.GaussianBlur(5)))
im, d = case(); x, y = P(.60, .735); d.ellipse([x - 10, y - 10, x + 10, y + 10], fill=(66, 40, 32, 240)); cases.append(im)
pl = Image.new("RGBA", (C * 4, C * 2), (0, 0, 0, 0))
for k, im in enumerate(cases):
    im = im.resize((C, C), Image.LANCZOS); a = np.array(im); a[:3] = a[-3:] = 0; a[:, :3] = a[:, -3:] = 0
    if k == 5: a[3:-3, :3] = 0
    pl.paste(Image.fromarray(a), (C * (k % 4), C * (k // 4)))
a = np.array(pl); rgb = a[..., :3].astype(float); m = a[..., 3] > 0; a[~m, :3] = (150, 90, 74); Image.fromarray(a).save(sys.argv[1] + "/marques.png")
N = 256; y, x = np.mgrid[0:N, 0:N] / N
def bruit(cel, etire=(1, 1)):
    r = np.zeros((N, N)); am = 1; s = 0
    for o in range(4):
        cx, cy = cel * 2 ** o * etire[0], cel * 2 ** o * etire[1]; cx, cy = int(min(cx, N)), int(min(cy, N)); g = rng.random((cy, cx)); fx, fy = x * cx, y * cy; i, j = fx.astype(int) % cx, fy.astype(int) % cy; tx, ty = fx % 1, fy % 1; tx, ty = tx * tx * (3 - 2 * tx), ty * ty * (3 - 2 * ty); i2, j2 = (i + 1) % cx, (j + 1) % cy
        r += am * ((g[j, i] * (1 - tx) + g[j, i2] * tx) * (1 - ty) + (g[j2, i] * (1 - tx) + g[j2, i2] * tx) * ty); s += am; am *= .55
    return r / s
n = 32; tr = np.sin(x * n * 2 * np.pi); ch = np.sin(y * n * 2 * np.pi); damier = np.where((np.floor(x * n) + np.floor(y * n)) % 2 > 0, np.abs(tr), np.abs(ch)); tissu = .62 + .20 * damier + .32 * (bruit(4) - .5)
cuir = .72 + .75 * (bruit(10) - .5); poil = .68 + 1.0 * (bruit(24, (1.6, .10)) - .5)
k = 4; m1 = np.abs(((x * k) % 1) - .5) * 2; mat = .60 + .36 * np.sqrt(np.clip(1 - (m1) ** 6, 0, 1)) + .16 * (bruit(6) - .5); mat -= .30 * (m1 > .93)
Image.fromarray(np.clip(np.stack([tissu, cuir, poil, mat], -1) * 255, 0, 255).astype(np.uint8), "RGBA").save(sys.argv[1] + "/matieres.png")
