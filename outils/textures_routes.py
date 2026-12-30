#!/usr/bin/env python3
"""Sols des routes du mode créatif : monde/textures/{dalles,gravier,boue}.png (512 x 512, raccordables, hauteur dans l'alpha).
Les dalles viennent du mur de pierre du kit de Quaternius (CC0) ; le gravier et la boue sont dessinés ici.
Usage : python3 outils/textures_routes.py"""
import os
import numpy as np
from PIL import Image, ImageFilter

ICI = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
SORTIE = os.path.join(ICI, "monde", "textures")
N = 512
rng = np.random.default_rng(3012)


def bruit(cellules, graine):
    r = np.random.default_rng(graine)
    g = r.random((cellules, cellules))
    t = np.arange(N) * cellules / N
    i0 = np.floor(t).astype(int)
    f = t - i0
    f = f * f * (3 - 2 * f)
    i1 = (i0 + 1) % cellules
    fx, fy = f[None, :], f[:, None]
    return (g[np.ix_(i0, i0)] * (1 - fx) + g[np.ix_(i0, i1)] * fx) * (1 - fy) + (g[np.ix_(i1, i0)] * (1 - fx) + g[np.ix_(i1, i1)] * fx) * fy


def fbm(base, octaves, graine):
    return sum(bruit(base * 2 ** o, graine + o) * 0.5 ** o for o in range(octaves)) / sum(0.5 ** o for o in range(octaves))


def ecrire(nom, rgb, haut):
    img = np.dstack([np.clip(rgb, 0, 255), np.clip(haut, 0, 1) * 255]).astype(np.uint8)
    Image.fromarray(img, "RGBA").save(os.path.join(SORTIE, nom + ".png"))


def cailloux(nb, graine):
    """Voronoï raccordable : (rang du caillou, distance au bord entre deux cailloux) pour chaque point."""
    r = np.random.default_rng(graine)
    k = int(nb ** 0.5)
    p = np.array([((i + 0.5 + r.uniform(-0.38, 0.38)) * N / k, (j + 0.5 + r.uniform(-0.38, 0.38)) * N / k) for i in range(k) for j in range(k)])
    y, x = np.mgrid[0:N, 0:N].astype(np.float32)
    d1, d2, qui = np.full((N, N), 1e9, np.float32), np.full((N, N), 1e9, np.float32), np.zeros((N, N), int)
    for n, (a, b) in enumerate(p):
        dx, dy = np.abs(x - a), np.abs(y - b)
        d = np.hypot(np.minimum(dx, N - dx), np.minimum(dy, N - dy))
        plus = d < d1
        d2 = np.where(plus, d1, np.minimum(d2, d))
        qui[plus] = n
        d1 = np.where(plus, d, d1)
    return qui, d2 - d1, len(p)


# gravier : petits cailloux ronds, gris chaud, sur un fond de sable sombre
qui, bord, nb = cailloux(900, 5)
teintes = np.array([(150, 141, 126), (128, 120, 108), (168, 158, 140), (138, 126, 108), (116, 112, 106)], float)[rng.integers(0, 5, nb)] * rng.uniform(0.9, 1.08, (nb, 1))
galbe = np.clip(bord / 7.0, 0, 1) ** 0.6
lumiere = 0.78 + 0.3 * galbe + 0.1 * (fbm(24, 3, 9) - 0.5)
fond = np.array((92, 80, 63), float) * (0.9 + 0.25 * fbm(16, 3, 11))[..., None]
m = np.clip((bord - 1.2) / 1.8, 0, 1)[..., None]
ecrire("gravier", fond * (1 - m) + teintes[qui] * lumiere[..., None] * m, 0.2 + 0.7 * galbe * m[..., 0])

# boue : terre sombre et luisante, flaques et empreintes
n = fbm(5, 5, 31)
creux = np.clip((0.47 - fbm(7, 3, 47)) * 7, 0, 1)
rgb = np.array((66, 50, 35), float)[None, None] * (1 - n[..., None]) + np.array((112, 86, 60), float)[None, None] * n[..., None]
rgb = rgb * (1 - 0.42 * creux[..., None]) + np.array((74, 74, 70), float) * 0.34 * creux[..., None]
rgb *= (0.93 + 0.14 * bruit(128, 3))[..., None]
ecrire("boue", rgb, 0.7 * n + 0.15 - 0.35 * creux)

# dalles : le mur de pierre appareillée du kit, à plat
p = Image.open(os.path.join(ICI, "modeles", "kits", "matieres.webp")).convert("RGB").crop((3 * 1024, 0, 4 * 1024, 1024)).resize((N, N), Image.LANCZOS)
a = np.asarray(p, float)
# sans grandes taches, une dalle ne se remarque pas quand le motif se répète
f = np.exp(-(np.hypot(*np.meshgrid(np.fft.fftfreq(N), np.fft.fftfreq(N))) * N / 3.0) ** 2)
for k in range(3):
    a[..., k] += a[..., k].mean() - np.real(np.fft.ifft2(np.fft.fft2(a[..., k]) * f))
gris = a.mean(axis=2)
lisse = np.asarray(Image.fromarray(gris.astype(np.uint8)).filter(ImageFilter.GaussianBlur(3)), float)
ecrire("dalles", a * np.array((1.02, 1.0, 0.97)), np.clip((lisse - lisse.min()) / (np.ptp(lisse) + 1) * 0.8 + 0.1, 0, 1))
print("ok")
