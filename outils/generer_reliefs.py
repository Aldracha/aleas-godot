#!/usr/bin/env python3
"""Cartes du rendu avancé : relief et rugosité du sol, bruit procédural.

  python3 outils/generer_reliefs.py

Écrit monde/textures/<matiere>_relief.png : relief en rouge, vert et bleu (sens OpenGL), rugosité dans la transparence, tirés de
la hauteur (transparence) et de la clarté de chaque texture du sol. Et monde/textures/bruit.png : quatre bruits qui se répètent
sans couture (R : grandes taches ; V : grain fin ; B : cellules ; A : taches moyennes, sans lien avec R).
Numpy et Pillow suffisent ; même graine, mêmes images.
"""
import re
from pathlib import Path

import numpy as np
from PIL import Image

DOSSIER = Path(__file__).resolve().parent.parent / "monde" / "textures"
# matière : force du relief, part de la clarté dans la hauteur, rugosité dans les creux, rugosité en haut
MATIERES = {"herbe": (2.2, 0.8, 1.0, 0.86), "roche": (3.4, 0.5, 0.97, 0.78), "terre": (2.6, 0.5, 1.0, 0.86), "sable": (1.6, 0.6, 1.0, 0.88),
            "pave": (2.2, 0.12, 1.0, 0.62), "neige": (1.2, 0.6, 0.85, 0.62), "dalles": (3.0, 0.25, 1.0, 0.62), "gravier": (1.9, 0.4, 1.0, 0.8),
            "boue": (2.4, 0.5, 0.7, 0.5)}


def flou(a, s):
    """Flou gaussien qui fait le tour de l'image."""
    f = np.fft.fftfreq(a.shape[0])[:, None] ** 2 + np.fft.fftfreq(a.shape[1])[None, :] ** 2
    return np.real(np.fft.ifft2(np.fft.fft2(a) * np.exp(-2 * (np.pi * s) ** 2 * f)))


def etale(a):
    """Remet les valeurs entre 0 et 1, également réparties."""
    r = np.argsort(np.argsort(a.ravel())).reshape(a.shape) / (a.size - 1.0)
    return r


def reliefs():
    for nom, (force, clarte, creux, haut) in MATIERES.items():
        im = np.asarray(Image.open(DOSSIER / f"{nom}.png").convert("RGBA"), dtype=np.float64) / 255.0
        lum = im[..., :3] @ [0.3, 0.59, 0.11]
        h = im[..., 3]
        if nom == "pave":                     # les pierres sont grises, la terre entre elles est brune : la hauteur vient de là
            brun = flou(im[..., 0] - im[..., 2], 1.2)
            h = np.clip((np.percentile(brun, 78) - brun) / (np.percentile(brun, 78) - np.percentile(brun, 30)), 0, 1)
            h = flou(h, 1.5) * 0.75 + 0.12
            im[..., 3] = h
            Image.fromarray((im * 255 + 0.5).astype(np.uint8), "RGBA").save(DOSSIER / "pave.png", optimize=True)
        lum = (lum - lum.mean()) / max(1e-6, lum.std()) * 0.5 * max(h.std(), 0.08)
        z = (h - h.mean()) * (1 - clarte) + lum * clarte
        z = flou(z, 0.8) * 0.75 + flou(z, 3.0) * 0.6
        dx = (np.roll(z, -1, 1) - np.roll(z, 1, 1)) * force * 4.0
        dy = (np.roll(z, -1, 0) - np.roll(z, 1, 0)) * force * 4.0
        n = np.dstack([-dx, dy, np.ones_like(z)])
        n /= np.linalg.norm(n, axis=2, keepdims=True)
        e = etale(flou(z, 1.2))
        rug = creux + (haut - creux) * e
        o = np.dstack([n * 0.5 + 0.5, rug])
        Image.fromarray((np.clip(o, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA").save(DOSSIER / f"{nom}_relief.png", optimize=True)
        # les mêmes réglages d'import que la texture, sans son identifiant
        p = (DOSSIER / f"{nom}.png.import").read_text(encoding="utf-8")
        p = re.sub(r'(?m)^uid=.*\n', '', p).replace(f"{nom}.png", f"{nom}_relief.png")
        (DOSSIER / f"{nom}_relief.png.import").write_text(p, encoding="utf-8")
        print(nom, "pente moyenne %.2f" % np.hypot(dx, dy).mean(), "hauteur", round(h.std(), 3))


def bruit(n=256):
    rng = np.random.default_rng(1204)
    fx = np.fft.fftfreq(n) * n
    f = np.hypot(fx[:, None], fx[None, :])
    f[0, 0] = 1

    def spectre(pente, bas, haut):
        a = rng.normal(size=(n, n)) + 1j * rng.normal(size=(n, n))
        a *= f ** -pente * ((f >= bas) & (f <= haut))
        a[0, 0] = 0
        return etale(np.real(np.fft.ifft2(a)))

    pts = rng.random((90, 2))
    y, x = np.mgrid[0:n, 0:n] / n
    d = np.full((n, n), 9.0)
    for q in pts:
        u = np.abs(x - q[0])
        v = np.abs(y - q[1])
        d = np.minimum(d, np.hypot(np.minimum(u, 1 - u), np.minimum(v, 1 - v)))
    o = np.dstack([spectre(1.9, 2, 90), spectre(0.9, 14, 120), d / d.max(), spectre(1.7, 3, 90)])
    Image.fromarray((o * 255 + 0.5).astype(np.uint8), "RGBA").save(DOSSIER / "bruit.png", optimize=True)


if __name__ == "__main__":
    reliefs()
    bruit()
