#!/usr/bin/env python3
"""Corps dessinés par Arthy (en couleur) -> calques corps_m / corps_f, teintables par la couleur de peau choisie en jeu.

Son dessin est divisé par la couleur de peau de base (le dessus du crâne), puis multiplié par 0,92 pour garder les reflets.
La peau « Claire » de donnees/p14_apparence.json redonne exactement ses couleurs. Les pixels égarés (hors gabarit, coins
noirs ou rouges) sont effacés ou recopiés du voisin. L'original reste dans personnages/sources/.
Usage : python3 outils/importer_corps.py
"""
import pathlib

import numpy as np
from PIL import Image

RACINE = pathlib.Path(__file__).resolve().parent.parent / "personnages"
BOITES = {"tete": (0, 0, 8, 8, 8), "corps": (16, 16, 8, 12, 4), "bras_d": (40, 16, 4, 12, 4), "bras_g": (32, 48, 4, 12, 4),
          "jambe_d": (0, 16, 4, 12, 4), "jambe_g": (16, 48, 4, 12, 4)}

for sexe in "mf":
    a = np.array(Image.open(RACINE / "sources" / f"corps_{sexe}_arthy.png").convert("RGBA")).astype(float)
    k = a.shape[0] // 64
    gabarit = np.zeros(a.shape[:2], bool)
    for u, v, w, h, d in BOITES.values():
        gabarit[(v + d) * k:(v + d + h) * k, u * k:(u + 2 * d + 2 * w) * k] = True
        gabarit[v * k:(v + d) * k, (u + d) * k:(u + d + 2 * w) * k] = True
    base = np.median(a[2 * k:6 * k, 10 * k:14 * k, :3].reshape(-1, 3), 0)
    rgb = a[..., :3]
    faux = gabarit & ((a[..., 3] < 250) | (rgb.sum(-1) < 150) | ((rgb[..., 0] - rgb[..., 1]) > 105))
    for y, x in zip(*np.where(faux)):
        v = [rgb[j, i] for j in range(y - 2, y + 3) for i in range(x - 2, x + 3)
             if 0 <= j < a.shape[0] and 0 <= i < a.shape[1] and gabarit[j, i] and not faux[j, i]]
        rgb[y, x] = np.median(v, 0)
    r = np.zeros_like(a)
    r[..., :3] = np.clip(rgb / base * 0.92 * 255, 0, 255)
    r[..., 3] = np.where(gabarit, 255, 0)
    r[~gabarit] = 0
    Image.fromarray(r.astype("uint8"), "RGBA").save(RACINE / "calques" / f"corps_{sexe}.png")
    print(sexe, "base", base, "peau Claire =", "%02x%02x%02x" % tuple(int(min(255, round(c / 0.92))) for c in base), "|", int(faux.sum()), "pixels corrigés")
