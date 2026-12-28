#!/usr/bin/env python3
"""Calques d'apparence PROVISOIRES en HD (256 x 256), en attendant ceux d'Arthy : personnages/calques/*.png.
Même gabarit que les skins Minecraft, quatre fois plus fin (docs/apparence.md). Le jeu les empile
(scripts/commun/apparence.gd) : on remplace un fichier par le sien, au même nom, et il est pris tel quel (64 à 256 px).
Les corps (corps_m, corps_f) sont ceux d'Arthy : outils/importer_corps.py.

- « teintés » (corps_*, sourcils_*, cheveux_*, barbe_*, iris) : en NIVEAUX DE GRIS, la couleur est ajoutée par le jeu ;
- « en couleur » (traits_*, visage_*, regard_*, marque_*, sous_vetements_*, yeux, vet_*) : posés tels quels ;
- « gomme » (calvitie_*) : là où ils sont opaques, les cheveux s'effacent.
Usage : python3 outils/generer_calques.py [--forcer]      (sans --forcer, un calque retouché n'est pas écrasé)
"""
import pathlib
import sys
import zlib

import numpy as np
from PIL import Image
from PIL.PngImagePlugin import PngInfo

K = 4                                    # pixels HD par pixel de skin
SORTIE = pathlib.Path(__file__).resolve().parent.parent / "personnages" / "calques"
MARQUE = "aleas-provisoire"
BOITES = {"tete": (0, 0, 8, 8, 8), "capuche": (32, 0, 8, 8, 8), "corps": (16, 16, 8, 12, 4), "veste": (16, 32, 8, 12, 4),
          "bras_d": (40, 16, 4, 12, 4), "bras_g": (32, 48, 4, 12, 4), "jambe_d": (0, 16, 4, 12, 4), "jambe_g": (16, 48, 4, 12, 4)}
MEMBRES = ("bras_d", "bras_g", "jambe_d", "jambe_g")


def hexa(c):
    return np.array([int(c[i:i + 2], 16) for i in (0, 2, 4)], float)


def bruit(n, pas, rng, boucle=True):
    """bruit doux à une dimension, entre -1 et 1 ; pas = longueur d'onde en pixels"""
    m = max(2, int(round(n / pas)))
    v = rng.uniform(-1, 1, m)
    x = np.arange(n) / n * m
    i = np.floor(x).astype(int)
    f = x - i
    f = f * f * (3 - 2 * f)
    return v[i % m] * (1 - f) + v[(i + 1) % m if boucle else np.minimum(i + 1, m - 1)] * f


def bruit2(h, w, pas, rng):
    m, n = max(2, int(h / pas) + 2), max(2, int(w / pas) + 2)
    v = rng.uniform(-1, 1, (m, n))
    y, x = np.meshgrid(np.arange(h) / pas, np.arange(w) / pas, indexing="ij")
    i, j = y.astype(int), x.astype(int)
    fy, fx = y - i, x - j
    fy, fx = fy * fy * (3 - 2 * fy), fx * fx * (3 - 2 * fx)
    return (v[i, j] * (1 - fx) + v[i, j + 1] * fx) * (1 - fy) + (v[i + 1, j] * (1 - fx) + v[i + 1, j + 1] * fx) * fy


class Calque:
    def __init__(self, nom):
        self.nom = nom
        self.a = np.zeros((64 * K, 64 * K, 4), float)
        self.rng = np.random.default_rng(zlib.crc32(nom.encode()))

    def tour(self, boite):
        """vue du tour (droite, face, gauche, dos) : hauteur x périmètre"""
        u, v, w, h, d = BOITES[boite]
        return self.a[(v + d) * K:(v + d + h) * K, u * K:(u + 2 * d + 2 * w) * K]

    def dessus(self, boite):
        u, v, w, h, d = BOITES[boite]
        return self.a[v * K:(v + d) * K, (u + d) * K:(u + d + w) * K]

    def dessous(self, boite):
        u, v, w, h, d = BOITES[boite]
        return self.a[v * K:(v + d) * K, (u + d + w) * K:(u + d + 2 * w) * K]

    def fin(self):
        f = SORTIE / f"{self.nom}.png"
        if f.exists() and "--forcer" not in sys.argv and Image.open(f).info.get("auteur") != MARQUE:
            print("gardé (retouché) :", f.name)
            return
        m = PngInfo()
        m.add_text("auteur", MARQUE)
        Image.fromarray(np.clip(self.a, 0, 255).astype("uint8"), "RGBA").save(f, pnginfo=m)


def poser(z, masque, rgb, alpha=255.0):
    """rgb : couleur, ou image h x l x 3, ou niveau de gris h x l"""
    rgb = np.asarray(rgb, float)
    if rgb.ndim == 0:
        rgb = np.full(3, float(rgb))
    if rgb.ndim == 2:
        rgb = np.repeat(rgb[..., None], 3, 2)
    c = np.broadcast_to(rgb, z.shape[:2] + (3,))
    z[masque, :3] = c[masque]
    z[masque, 3] = np.broadcast_to(np.asarray(alpha, float), z.shape[:2])[masque]


def grille(z):
    return np.meshgrid(np.arange(z.shape[0]), np.arange(z.shape[1]), indexing="ij")


# ================================================================ visage (repère du tour de tête : la face va de 32 à 63)
F = 32
OEIL_G, OEIL_D = F + 8, F + 23           # centres des yeux, calés sur le visage dessiné par Arthy
c = Calque("yeux"); t = c.tour("tete"); y, x = grille(t)
for o in (OEIL_G, OEIL_D):
    poser(t, (abs(x - o) <= 3) & (y >= 15) & (y <= 18) & ~((abs(x - o) == 3) & ((y == 15) | (y == 18))), (238, 236, 232))
    poser(t, (abs(x - o) <= 3) & (y == 15) & (abs(x - o) < 3), (206, 200, 198))
c.fin()
c = Calque("iris"); t = c.tour("tete"); y, x = grille(t)
for o in (OEIL_G, OEIL_D):
    poser(t, (abs(x - o) <= 1) & (y >= 15) & (y <= 18), np.where(y <= 15, 165, np.where(y >= 18, 255, 225)))
    poser(t, (x == o) & (y >= 16) & (y <= 17), 40)
c.fin()
for sexe in "mf":
    c = Calque(f"regard_{sexe}"); t = c.tour("tete"); y, x = grille(t)
    for o, s in ((OEIL_G, -1), (OEIL_D, 1)):
        cil = (52, 34, 28)
        poser(t, (abs(x - o) <= 3) & (y == 14), cil, 235 if sexe == "f" else 170)
        poser(t, (x == o + 4 * s) & (y == 15), cil, 210 if sexe == "f" else 90)
        if sexe == "f":
            poser(t, (x == o + 5 * s) & (y == 14), cil, 190)
        poser(t, (abs(x - o) <= 2) & (y == 19), (120, 70, 60), 70)
        poser(t, (x == o - 1) & (y == 15), (255, 255, 255), 240)
    c.fin()

# le corps féminin d'Arthy n'a pas encore de visage : traits provisoires, translucides
c = Calque("traits_f"); t = c.tour("tete"); y, x = grille(t); m = F + 15.5
for o in (OEIL_G, OEIL_D):
    r = ((x - o) / 6.0) ** 2 + ((y - 15.5) / 4.2) ** 2
    poser(t, r < 1, (150, 84, 70), np.clip((1 - r) * 80, 0, 255))
nez = (abs(x - m) < 3) & (y >= 13) & (y <= 21)
poser(t, nez & (abs(x - m) > 1.6) & (y > 14), (160, 92, 74), 46)
poser(t, (abs(x - m) < 1.6) & (y >= 15) & (y <= 20), (255, 236, 220), 60)
poser(t, (abs(x - m) < 3) & (y == 21), (140, 74, 60), 130)
poser(t, (abs(abs(x - m) - 1.5) < 0.6) & (y == 22), (110, 54, 46), 120)
poser(t, (abs(x - m) < 4) & (y == 25), (176, 76, 74), 150)
poser(t, (abs(x - m) < 4.6) & (y == 26), (122, 46, 48), 190)
poser(t, (abs(x - m) < 3.6) & ((y == 27) | (y == 28)), (200, 98, 94), 150)
poser(t, (abs(x - m) < 2.6) & (y == 30), (150, 88, 70), 60)
for o, s in ((F + 3, 1), (F + 28, -1)):
    r = ((x - o) / 5.0) ** 2 + ((y - 23) / 4.0) ** 2
    poser(t, (r < 1) & (t[..., 3] == 0), (206, 104, 90), np.clip((1 - r) * 60, 0, 255))
for cx in (15, 80):                                                        # oreilles, sur les côtés
    r = ((x - cx) / 3.4) ** 2 + ((y - 17) / 5.0) ** 2
    poser(t, (r < 1) & (r > 0.45), (150, 86, 68), 90)
    poser(t, r <= 0.45, (170, 100, 80), 60)
c.fin()


def halo(t, y, x, cx, cy, rx, ry, col, force):
    r = ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2
    poser(t, r < 1, col, np.clip((1 - r) * force, 0, 255))


c = Calque("visage_1"); t = c.tour("tete"); y, x = grille(t)                # nez fort
poser(t, (abs(x - m) < 3.6) & (y >= 14) & (y <= 22) & (abs(x - m) > 2), (110, 60, 46), 70)
poser(t, (abs(x - m) < 4.6) & (y >= 21) & (y <= 23), (120, 60, 50), 95)
poser(t, (abs(x - m) < 1.4) & (y >= 13) & (y <= 21), (255, 232, 214), 70); c.fin()
c = Calque("visage_2"); t = c.tour("tete"); y, x = grille(t)                # pommettes roses
halo(t, y, x, F + 5, 22, 5, 3.6, (206, 74, 66), 150); halo(t, y, x, F + 26, 22, 5, 3.6, (206, 74, 66), 150); c.fin()
c = Calque("visage_3"); t = c.tour("tete"); y, x = grille(t)                # traits creusés
halo(t, y, x, OEIL_G, 20, 5, 2.4, (60, 34, 40), 130); halo(t, y, x, OEIL_D, 20, 5, 2.4, (60, 34, 40), 130)
for s in (-1, 1):
    for k in range(6):
        poser(t, (x == int(m + s * (5 + k * 0.6))) & (y == 21 + k), (90, 48, 40), 105)
halo(t, y, x, F + 2, 26, 4, 5, (80, 44, 38), 110); halo(t, y, x, F + 29, 26, 4, 5, (80, 44, 38), 110)
poser(t, (abs(x - m) < 8) & (y == 7), (100, 56, 44), 60); poser(t, (abs(x - m) < 7) & (y == 9), (100, 56, 44), 50); c.fin()
c = Calque("visage_4"); t = c.tour("tete"); y, x = grille(t)                # joues rondes
halo(t, y, x, F + 5, 25, 6, 5, (255, 206, 180), 120); halo(t, y, x, F + 26, 25, 6, 5, (255, 206, 180), 120)
poser(t, (abs(x - m) < 6) & (y == 30), (150, 84, 66), 70); c.fin()

for n, (x0, x1, haut, ep) in {1: (3, 11, 1.4, 1), 2: (2, 12, 1.2, 2), 3: (5, 11, 0.6, 2), 4: (2, 12, 3.2, 1)}.items():
    c = Calque(f"sourcils_{n}"); t = c.tour("tete"); y, x = grille(t)
    for o in range(2):
        for k in range(x0, x1 + 1):
            q = (k - x0) / (x1 - x0)
            yy = 12 - round(haut * np.sin(np.pi * (0.25 + 0.6 * (1 - q))))
            px = F + k if o == 0 else F + 31 - k
            for e in range(ep + (1 if 0.25 < q < 0.95 and n == 2 else 0)):
                poser(t, (x == px) & (y == yy - e), 140 + 40 * c.rng.random(), 235)
    c.fin()


# ================================================================ cheveux
def meches(z, rng, v=205.0, reflet=7.0, force=1.0, bas=0.0):
    """niveaux de gris de mèches verticales, continues autour de la tête"""
    h, w = z.shape[:2]
    y, x = grille(z)
    pente = bruit(w, 40, rng) * 0.25
    col = (x + (y * pente[None, :])).astype(int) % w
    fin, moyen, large = rng.uniform(-1, 1, w), bruit(w, 5, rng), bruit(w, 17, rng)
    g = v + force * (15 * fin[col] + 24 * moyen[col] + 12 * large[col])
    g += 34 * np.exp(-((y - reflet - 2 * large[col]) / 3.4) ** 2) * (0.6 + 0.4 * moyen[col])
    return np.clip(g - bas * y / h * 60, 55, 255)


def longueurs(w, points, rng, dents=2.0):
    xs, ls = zip(*points)
    l = np.interp(np.arange(w), xs, ls)
    return l + dents * bruit(w, 3.2, rng) + dents * 0.6 * bruit(w, 9, rng)


def tete_couverte(c, boite, points, v=205.0, dents=2.0, dessus=True, bas=0.4, raie=False, force=1.0):
    """points : (position sur le tour 0-127, longueur en pixels) ; 0-31 droite, 32-63 face, 64-95 gauche, 96-127 dos"""
    t = c.tour(boite); y, x = grille(t)
    l = longueurs(128, points, c.rng, dents)
    g = meches(t, c.rng, v, bas=bas, force=force)
    bord = l[None, :] - y
    poser(t, bord > 0, np.where(bord < 2, g * 0.72, g))
    if dessus:
        d = c.dessus(boite); yy, xx = grille(d)
        n = 220
        ang = np.arctan2(yy - 20.0, xx - 15.5)
        tour = ((ang + np.pi) / (2 * np.pi) * n).astype(int) % n
        r = np.hypot(yy - 20.0, xx - 15.5)
        g = v + force * (13 * c.rng.uniform(-1, 1, n)[tour] + 24 * bruit(n, 7, c.rng)[tour]) + 26 * np.exp(-((r - 11) / 4.0) ** 2) - 34 * np.exp(-(r / 3.0) ** 2)
        if raie:
            g = np.where(abs(xx - 15.5) < 1, g * 0.55, g)
        poser(d, np.ones(d.shape[:2], bool), np.clip(g, 55, 255))


def dans_le_dos(c, x0, x1, longueur, v=196.0, dents=3.0, boite="veste"):
    """mèches qui tombent dans le dos : x0, x1 sur le tour du buste (dos : 64 à 95)"""
    t = c.tour(boite); y, x = grille(t)
    w = t.shape[1]
    l = longueur + dents * bruit(w, 4, c.rng) - 0.5 * np.maximum(0, abs(np.arange(w) - (x0 + x1) / 2) - (x1 - x0) / 2 + 5) ** 1.5
    g = meches(t, c.rng, v, reflet=10, bas=0.5)
    bord = l[None, :] - y
    poser(t, (bord > 0) & (x >= x0) & (x < x1), np.where(bord < 3, g * 0.7, g))


COURT = [(0, 13), (20, 12), (26, 13), (31, 9), (35, 6), (47, 5), (60, 6), (64, 9), (69, 13), (76, 12), (95, 13), (100, 20), (124, 20), (127, 14)]
c = Calque("cheveux_1"); tete_couverte(c, "tete", COURT, dents=1.2); c.fin()
c = Calque("cheveux_2")                                                      # en bataille
tete_couverte(c, "tete", [(0, 17), (26, 16), (31, 11), (36, 9), (44, 6), (52, 9), (60, 8), (64, 11), (70, 16), (95, 17), (100, 23), (127, 22)], dents=3.5, force=1.4)
tete_couverte(c, "capuche", [(0, 10), (30, 7), (36, 6), (44, 3), (52, 7), (60, 4), (66, 8), (95, 10), (110, 14), (127, 11)], dents=5, force=1.5); c.fin()
MI = [(0, 31), (22, 30), (28, 26), (31, 20), (34, 12), (40, 5), (47, 3), (54, 5), (61, 12), (64, 20), (68, 26), (74, 30), (95, 31), (127, 32)]
c = Calque("cheveux_3"); tete_couverte(c, "tete", MI, dents=2, raie=True)
tete_couverte(c, "capuche", [(0, 27), (20, 26), (25, 0), (70, 0), (75, 26), (95, 27), (127, 29)], dents=3, raie=True); c.fin()
LONG = [(0, 32), (28, 32), (31, 29), (34, 16), (40, 7), (47, 4), (54, 7), (61, 16), (64, 29), (67, 32), (127, 32)]
c = Calque("cheveux_4"); tete_couverte(c, "tete", LONG, dents=1.5, raie=True)
tete_couverte(c, "capuche", [(0, 32), (24, 32), (29, 30), (31, 0), (64, 0), (66, 30), (71, 32), (127, 32)], dents=0, raie=True, bas=0)
dans_le_dos(c, 65, 95, 27); c.fin()
c = Calque("cheveux_5")                                                      # queue de cheval
tete_couverte(c, "tete", [(0, 17), (24, 16), (31, 8), (36, 5), (47, 4), (58, 5), (64, 8), (71, 16), (95, 17), (102, 22), (122, 22), (127, 18)], dents=0.8)
t = c.tour("capuche"); y, x = grille(t); g = meches(t, c.rng, 196, reflet=14)
poser(t, (abs(x - 111.5) < 5.5 - 1.2 * np.sin(y / 6.0)) & (y > 9), g); poser(t, (abs(x - 111.5) < 4.5) & (y >= 9) & (y <= 12), (126, 62, 50))
dans_le_dos(c, 75, 85, 26, dents=2); c.fin()
c = Calque("cheveux_6"); tete_couverte(c, "tete", [(0, 26), (24, 25), (31, 19), (35, 11), (41, 5), (47, 3), (53, 5), (60, 11), (64, 19), (71, 25), (95, 26), (127, 27)], dents=1, raie=True)
t = c.tour("veste"); y, x = grille(t)                                        # deux tresses, sur le devant
for cx in (16 + 5, 16 + 26):
    dx = abs(x - cx)
    g = 218 - 26 * ((y + dx * 1.3) % 7 < 1.6) - 12 * dx + 14 * np.sin(y * 0.9)
    poser(t, (dx < 3.4 - 0.5 * ((y % 7) < 1)) & (y < 33), g * 0.95)
    poser(t, (dx < 3) & (y >= 28) & (y < 31), (150, 58, 50))
c.fin()
c = Calque("cheveux_7")                                                      # carré à frange
CARRE = [(0, 29), (28, 29), (32, 28), (34, 13), (36, 11), (60, 11), (62, 13), (64, 28), (68, 29), (127, 29)]
tete_couverte(c, "tete", CARRE, dents=0.7, force=0.8); tete_couverte(c, "capuche", [(0, 28), (30, 28), (32, 10), (63, 10), (65, 28), (127, 28)], dents=0.6, force=0.8); c.fin()


def boucles(z, masque, rng, v, n, r0=3.2):
    h, w = z.shape[:2]; y, x = grille(z)
    g = np.full((h, w), v * 0.62); a = np.zeros((h, w), bool)
    for _ in range(n):
        cy, cx, r = rng.uniform(-1, h + 1), rng.uniform(0, w), rng.uniform(r0 * 0.7, r0 * 1.3)
        dx = np.minimum(abs(x - cx), w - abs(x - cx)); d = np.hypot(y - cy, dx) / r
        s = d < 1
        g = np.where(s, v * (0.72 + 0.42 * (1 - abs(d - 0.55) / 0.55)) - 20 * (y > cy), g); a |= s
    m2 = masque & (a if n else True)
    poser(z, m2, np.clip(g + rng.uniform(-8, 8, (h, w)), 40, 255))


c = Calque("cheveux_8")                                                      # bouclés
for b, pts, n in (("tete", [(0, 22), (24, 21), (31, 15), (36, 9), (47, 6), (58, 9), (64, 15), (71, 21), (95, 22), (127, 25)], 420), ("capuche", [(0, 19), (26, 18), (32, 10), (38, 5), (47, 4), (56, 5), (63, 10), (69, 18), (95, 19), (127, 23)], 260)):
    t = c.tour(b); y, x = grille(t); l = longueurs(128, pts, c.rng, 3)
    if b == "tete":
        poser(t, y < l[None, :], 130)
    boucles(t, y < l[None, :], c.rng, 214, n); d = c.dessus(b)
    if b == "tete":
        poser(d, np.ones(d.shape[:2], bool), 130)
    boucles(d, np.ones(d.shape[:2], bool), c.rng, 220, n // 4)
c.fin()
c = Calque("cheveux_9")                                                      # ras
t = c.tour("tete"); y, x = grille(t); l = longueurs(128, COURT, c.rng, 0.6)
poser(t, y < l[None, :], 128 + 34 * c.rng.uniform(-1, 1, t.shape[:2]), np.clip((l[None, :] - y) * 45, 0, 150))
d = c.dessus("tete"); poser(d, np.ones(d.shape[:2], bool), 128 + 34 * c.rng.uniform(-1, 1, d.shape[:2]), 150); c.fin()
c = Calque("cheveux_10")                                                     # tonsure
t = c.tour("tete"); y, x = grille(t); l = longueurs(128, [(0, 17), (22, 16), (28, 11), (30, 0), (65, 0), (67, 11), (73, 16), (95, 17), (127, 20)], c.rng, 1.2)
poser(t, (y < l[None, :]) & (y >= 2), meches(t, c.rng, 196))
d = c.dessus("tete"); yy, xx = grille(d); r = np.hypot((yy - 15) / 1.05, xx - 15.5)
poser(d, (r > 12.5) & (yy < 27), 190 + 26 * c.rng.uniform(-1, 1, d.shape[:2])); c.fin()
c = Calque("cheveux_11"); tete_couverte(c, "tete", [(0, 20), (24, 19), (31, 10), (36, 6), (47, 5), (58, 6), (64, 10), (71, 19), (95, 20), (127, 23)], dents=0.7)  # chignon
t = c.tour("capuche"); y, x = grille(t); r = np.hypot(x - 111.5, y - 7.0)
ang = np.arctan2(y - 7.0, x - 111.5); g = 214 - 30 * (np.sin(ang * 2 + r * 0.9) > 0.45) - r * 5
poser(t, r < 8.6, g); d = c.dessus("capuche"); yy, xx = grille(d)
poser(d, (abs(xx - 15.5) < 8.2) & (yy < 8), 205 + 20 * np.sin(xx * 1.1 + yy * 0.5)); c.fin()
c = Calque("cheveux_12"); tete_couverte(c, "tete", LONG, dents=1, raie=True, v=210)                                                       # très longs
tete_couverte(c, "capuche", [(0, 32), (26, 32), (30, 31), (33, 22), (35, 0), (60, 0), (62, 22), (65, 31), (69, 32), (127, 32)], dents=0, raie=True, bas=0, v=210)
dans_le_dos(c, 64, 96, 40, v=202)
t = c.tour("veste"); y, x = grille(t); g = meches(t, c.rng, 202, reflet=8, bas=0.5)
for x0, x1 in ((15, 21), (43, 49)):
    poser(t, (x >= x0) & (x < x1) & (y < 26 + 3 * bruit(96, 3, c.rng)[None, :]), g)
c.fin()

for n in (1, 2, 3):
    c = Calque(f"calvitie_{n}")
    for b in ("tete", "capuche"):
        d = c.dessus(b); yy, xx = grille(d); r = np.hypot((yy - 19) / 1.1, xx - 15.5) + 1.5 * c.rng.uniform(-1, 1, d.shape[:2])
        poser(d, [None, r < 7.5, (r < 12) | (yy > 22) & (abs(xx - 15.5) < 13), np.ones(d.shape[:2], bool)][n], 255)
        t = c.tour(b); y, x = grille(t)
        haut = {1: 0, 2: 4, 3: 9}[n]
        poser(t, (x >= 33) & (x < 63) & (y < haut + (8 if n == 3 else 0)), 255)
        if n == 3:
            poser(t, (y < 6 + 2 * bruit(128, 6, c.rng)[None, :]) & ((x < 33) | (x > 62)), 255)
    c.fin()


# ================================================================ barbes
def barbe(nom, haut, boite="tete", v=186.0, moustache=True, alpha=255.0, trou=True, c=None):
    c = c or Calque(nom); t = c.tour(boite); y, x = grille(t)
    h = np.interp(np.arange(128), *zip(*haut)) + 1.2 * bruit(128, 3, c.rng)
    g = meches(t, c.rng, v, reflet=40, force=0.9) - 16 * c.rng.random(t.shape[:2])
    z = y > h[None, :]
    bouche = (abs(x - m) < 4.2) & (y >= 26) & (y <= 27)
    poser(t, z & ~(bouche & trou), g, alpha)
    if moustache:
        mo = (abs(x - m) < 7.5) & (y >= 23 + (abs(x - m) / 5).astype(int)) & (y <= 25 + (abs(x - m) / 3.2).astype(int)) & (abs(x - m) > 0.4)
        poser(t, mo & ~bouche, g * 0.94, alpha)
    return c


RIEN = [(0, 40), (127, 40)]
barbe("barbe_1", RIEN).fin()                                                  # moustache
barbe("barbe_2", [(0, 40), (42, 40), (43.5, 26), (51.5, 26), (53, 40), (127, 40)]).fin()                                 # bouc
barbe("barbe_3", [(0, 40), (14, 40), (17, 20), (31, 21), (36, 24), (47, 23), (59, 24), (64, 21), (78, 20), (81, 40), (127, 40)], alpha=115, v=150).fin()   # trois jours
PLEINE = [(0, 40), (13, 40), (16, 14), (22, 15), (30, 19), (36, 23), (41, 25), (47, 26), (54, 25), (59, 23), (65, 19), (73, 15), (79, 14), (82, 40), (127, 40)]
barbe("barbe_4", PLEINE).fin()
c = barbe("barbe_5", PLEINE)
barbe("", [(0, 40), (22, 40), (27, 22), (34, 24), (40, 28), (47, 28), (55, 28), (61, 24), (68, 22), (73, 40), (127, 40)], boite="capuche", moustache=False, trou=False, c=c)
t = c.tour("veste"); y, x = grille(t); g = meches(t, c.rng, 182, reflet=4, bas=0.4)
poser(t, y < 17 - 0.16 * (x - 31.5) ** 2 + 2 * bruit(96, 3, c.rng)[None, :], g); c.fin()
barbe("barbe_6", [(0, 40), (17, 40), (19, 12), (31, 14), (34, 17), (36, 40), (59, 40), (61, 17), (64, 14), (76, 12), (78, 40), (127, 40)], moustache=False).fin()      # favoris

# ================================================================ marques
def trait(t, pts, col, alpha=200, clair=True):
    y, x = grille(t)
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        n = int(max(abs(x1 - x0), abs(y1 - y0)) * 2) + 1
        for k in range(n + 1):
            px, py = round(x0 + (x1 - x0) * k / n), round(y0 + (y1 - y0) * k / n)
            poser(t, (x == px) & (y == py), col, alpha)
            if clair:
                poser(t, (x == px + 1) & (y == py) & (t[..., 3] == 0), (255, 214, 198), alpha * 0.6)


ENC = (38, 62, 84)
c = Calque("marque_1"); trait(c.tour("tete"), [(F + 25, 19), (F + 27, 23), (F + 24, 28)], (168, 66, 62)); c.fin()
c = Calque("marque_2"); trait(c.tour("tete"), [(F + 10, 7), (F + 8, 12)], (168, 66, 62)); trait(c.tour("tete"), [(F + 8, 20), (F + 6, 26)], (168, 66, 62)); c.fin()
c = Calque("marque_3"); t = c.tour("tete"); y, x = grille(t)
for _ in range(34):
    cx, cy = c.rng.normal(m, 6.5), c.rng.normal(21, 2.2)
    if F + 1 < cx < F + 30:
        poser(t, (x == int(cx)) & (y == int(cy)), (140, 76, 44), 90 + 80 * c.rng.random())
c.fin()
c = Calque("marque_4"); t = c.tour("tete")                                   # tatouage au visage : crochets sous l'œil et à la tempe
trait(t, [(F + 2, 12), (F + 4, 16), (F + 2, 20), (F + 5, 24)], ENC, 215, False); trait(t, [(F + 0, 14), (F + 2, 17), (F + 0, 20)], ENC, 200, False)
trait(t, [(F + 29, 12), (F + 27, 16), (F + 29, 20), (F + 26, 24)], ENC, 215, False)
for k in (0, 3, 6):
    trait(t, [(F + 14, 2 + k), (F + 15, 4 + k), (F + 16, 4 + k), (F + 17, 2 + k)], ENC, 200, False)
c.fin()
c = Calque("marque_5"); t = c.tour("bras_d"); y, x = grille(t)               # tatouage au bras : entrelacs en bandes
poser(t, (y == 10) | (y == 11) | (y == 25) | (y == 26), ENC, 215)
for s in (0, np.pi):
    poser(t, (abs(y - 18 - 4.6 * np.sin(x * 2 * np.pi / 16 + s)) < 0.9), ENC, 210)
poser(t, (abs(y - 18) < 1) & (x % 8 == 4), ENC, 210); c.fin()
c = Calque("marque_6"); t = c.tour("tete"); y, x = grille(t); b = bruit2(32, 128, 3, c.rng)      # brûlure
r = ((x - (F + 30)) / 11.0) ** 2 + ((y - 20) / 9.0) ** 2 + 0.35 * b
poser(t, r < 1, np.where(b[..., None] > 0.1, np.array([214., 128, 112]), np.array([150., 70, 62])), np.clip((1.15 - r) * 190, 0, 190)); c.fin()
c = Calque("marque_7"); t = c.tour("tete"); y, x = grille(t); poser(t, (abs(x - F - 22.5) < 1) & (abs(y - 24.5) < 1), (72, 40, 32), 235); c.fin()


# ================================================================ étoffes
def etoffe(z, col, rng, plis=0.10, trame=0.035, grain=0.03, sens=1.0, ombre=0.0):
    """tissu : trame croisée, plis verticaux qui s'ouvrent vers le bas, grain"""
    h, w = z.shape[:2]; y, x = grille(z)
    p = bruit(w, 9, rng); q = bruit(w, 21, rng)
    ouvre = 0.35 + 0.65 * y / max(1, h - 1)
    g = 1 + plis * ouvre * (p[(x + (y * 0.12 * sens).astype(int)) % w] + 0.6 * q[None, :])
    g += trame * (((x + y) % 2) * 2 - 1) * 0.6 + trame * ((x % 4 == 0) * -0.5 + (y % 4 == 0) * -0.5)
    g += grain * rng.uniform(-1, 1, (h, w)) - ombre * y / h
    return np.clip(np.asarray(col, float)[None, None, :] * g[..., None], 0, 255)


def couture(t, ligne, col, pas=3):
    """points de couture clairs sur une rangée"""
    y, x = grille(t)
    poser(t, (y == ligne) & (x % pas != 0) & (t[..., 3] > 0), np.asarray(col, float))


def ourlet(t, y0, y1, k):
    h = t[y0:y1]; h[..., :3] = np.clip(h[..., :3] * k, 0, 255)


def haut(c, col, manches=32, jupe=16, plis=0.10, trame=0.035, ouvert=0):
    t = c.tour("corps"); poser(t, np.ones(t.shape[:2], bool), etoffe(t, col, c.rng, plis * 0.8, trame))
    t[:, [0, 16, 48, 64]][..., :3] *= 0.9
    for v in ("dessus", "dessous"):
        d = getattr(c, v)("corps"); poser(d, np.ones(d.shape[:2], bool), etoffe(d, np.asarray(col) * 0.96, c.rng, 0.03, trame))
    for b in ("bras_d", "bras_g"):
        d = c.dessus(b); poser(d, np.ones(d.shape[:2], bool), etoffe(d, col, c.rng, 0.03, trame))
        t = c.tour(b); y, x = grille(t); poser(t, y < manches, etoffe(t, col, c.rng, plis, trame, sens=-1))
        ourlet(t, 0, 1, 0.85); ourlet(t, 21, 23, 0.92); ourlet(t, manches - 3, manches, 0.8); couture(t, manches - 4, np.asarray(col) * 1.18)
    if jupe:
        for b in ("jambe_d", "jambe_g"):
            t = c.tour(b); y, x = grille(t); l = jupe + 0.8 * bruit(64, 8, c.rng)
            poser(t, y < l[None, :], etoffe(t, col, c.rng, plis * 1.7, trame, ombre=0.12))
            ourlet(t, max(0, jupe - 3), jupe - 1, 0.82)
            d = c.dessus(b); poser(d, np.ones(d.shape[:2], bool), np.asarray(col) * 0.9)
    return c


def ceinture(c, col, y0, y1, boucle=None, boite="corps"):
    t = c.tour(boite); y, x = grille(t)
    g = 1 + 0.10 * bruit2(48, 96, 3, c.rng) + 0.05 * c.rng.uniform(-1, 1, (48, 96)) - 0.18 * ((y == y0) | (y == y1 - 1))
    poser(t, (y >= y0) & (y < y1), np.asarray(col, float)[None, None] * g[..., None])
    if boucle:
        poser(t, (abs(x - 31.5) < 4) & (y >= y0 - 1) & (y <= y1), boucle); poser(t, (abs(x - 31.5) < 2) & (y >= y0 + 1) & (y < y1 - 1), np.asarray(col) * 0.7)


def encolure(c, larg, prof, col_bord, lacet=None):
    t = c.tour("corps"); y, x = grille(t); q = abs(x - 31.5)
    ouv = q < larg * (1 - y / max(1, prof)); poser(t, ouv & (y < prof), (0, 0, 0), 0)
    bord = (q < larg * (1 - y / max(1, prof)) + 1.6) & ~ouv & (y < prof + 2); poser(t, bord, col_bord)
    if lacet is not None:
        for k in range(3, prof - 1, 3):
            poser(t, (y == k) & (q < larg * (1 - k / prof) + 1), lacet)


LIN = (190, 180, 158)
for sexe in "mf":
    c = Calque(f"sous_vetements_{sexe}")
    t = c.tour("corps"); y, x = grille(t); poser(t, y >= 40, etoffe(t, LIN, c.rng, 0.06)); ourlet(t, 40, 42, 0.84)
    for b in ("jambe_d", "jambe_g"):
        n = 12 if sexe == "m" else 6
        t = c.tour(b); y, x = grille(t); poser(t, y < n + bruit(64, 8, c.rng)[None, :], etoffe(t, LIN, c.rng, 0.14)); ourlet(t, n - 2, n, 0.82)
        d = c.dessus(b); poser(d, np.ones(d.shape[:2], bool), np.asarray(LIN) * 0.92)
    d = c.dessous("corps"); poser(d, np.ones(d.shape[:2], bool), np.asarray(LIN) * 0.85)
    if sexe == "f":
        t = c.tour("corps"); y, x = grille(t)
        poser(t, (y >= 6) & (y < 21), etoffe(t, LIN, c.rng, 0.09)); ourlet(t, 6, 7, 0.84); ourlet(t, 19, 21, 0.84)
        for q in (21, 42, 69, 90):
            poser(t, (abs(x - q) < 1.5) & (y < 7), np.asarray(LIN) * 0.95)
        poser(t, (abs(x - 31.5) < 1) & (y >= 9) & (y < 19) & (y % 3 == 0), (130, 112, 84))
    c.fin()

ECRU, BRUN, CUIR = (190, 170, 128), (108, 84, 60), (116, 74, 44)
c = haut(Calque("vet_item_vet_tuniquetoile"), ECRU, 32, 17); encolure(c, 6, 11, (140, 116, 78), (110, 84, 54)); ceinture(c, (128, 98, 62), 36, 39); c.fin()
c = haut(Calque("vet_item_vet_tuniqueveilleur"), (50, 58, 92), 44, 22)
t = c.tour("corps"); y, x = grille(t); arg = etoffe(t, (178, 184, 204), c.rng, 0.04)
poser(t, abs(x - 31.5) < 4, arg); poser(t, (abs(abs(x - 31.5) - 5) < 1), (120, 126, 150)); poser(t, (np.hypot(x - 31.5, (y - 15)) < 3.4), (50, 58, 92)); poser(t, np.hypot(x - 31.5, y - 15) < 1.6, (220, 224, 238))
for b in ("bras_d", "bras_g"):
    q = c.tour(b); yy, xx = grille(q); poser(q, (yy >= 38) & (yy < 42), (178, 184, 204))
ceinture(c, (178, 184, 204), 38, 41, (230, 222, 180)); c.fin()
c = haut(Calque("vet_item_arm_gambison"), (154, 138, 106), 44, 20, plis=0.03, trame=0.02)
for b in ("corps", "bras_d", "bras_g", "jambe_d", "jambe_g"):
    t = c.tour(b); y, x = grille(t); vu = t[..., 3] > 0
    if b == "corps":
        g = 0.80 + 0.30 * np.sin(np.pi * ((x % 6) + 0.5) / 6)
    else:
        g = 0.80 + 0.30 * np.sin(np.pi * ((y % 6) + 0.5) / 6)
    t[..., :3] = np.where(vu[..., None], np.clip(t[..., :3] * g[..., None], 0, 255), t[..., :3])
t = c.tour("veste"); y, x = grille(t); poser(t, y < 4, etoffe(t, (96, 68, 46), c.rng, 0.03)); poser(t, (y == 3) & (x % 4 == 0), (210, 190, 130))
t = c.tour("corps"); y, x = grille(t)
for k in range(6, 40, 6):
    poser(t, (np.hypot(x - 31.5, y - k) < 1.5), (94, 64, 40))
c.fin()


def jambes(c, col, y1=42, plis=0.13):
    for b in ("jambe_d", "jambe_g"):
        t = c.tour(b); y, x = grille(t); poser(t, y < y1, etoffe(t, col, c.rng, plis)); ourlet(t, 23, 26, 0.9); ourlet(t, y1 - 2, y1, 0.8)
        d = c.dessus(b); poser(d, np.ones(d.shape[:2], bool), np.asarray(col) * 0.9)
    t = c.tour("corps"); y, x = grille(t); poser(t, y >= 40, etoffe(t, col, c.rng, plis * 0.5))
    d = c.dessous("corps"); poser(d, np.ones(d.shape[:2], bool), np.asarray(col) * 0.8)
    return c


c = jambes(Calque("vet_item_vet_braies"), BRUN)
for b in ("jambe_d", "jambe_g"):                                              # bandes molletières croisées
    t = c.tour(b); y, x = grille(t); s = (y >= 27) & (y < 42)
    poser(t, s, etoffe(t, (146, 124, 92), c.rng, 0.04)); poser(t, s & (((y + x // 3) % 5) == 0), (104, 84, 58)); poser(t, (y == 27) | (y == 28), (92, 66, 42))
c.fin()
c = Calque("vet_item_vet_sabots")
for b in ("jambe_d", "jambe_g"):
    t = c.tour(b); y, x = grille(t); veine = 1 + 0.10 * bruit2(48, 64, 5, c.rng) + 0.09 * np.sin(y * 1.9 + 2 * bruit(64, 11, c.rng)[None, :])
    poser(t, y >= 41, np.array([178., 134, 82])[None, None] * veine[..., None]); poser(t, y == 41, (120, 84, 48)); poser(t, (y >= 38) & (y < 41), etoffe(t, (170, 160, 136), c.rng, 0.05))
    d = c.dessous(b); poser(d, np.ones(d.shape[:2], bool), (128, 92, 54))
c.fin()
c = Calque("vet_item_vet_bottes")
for b in ("jambe_d", "jambe_g"):
    t = c.tour(b); y, x = grille(t); g = 1 + 0.14 * bruit2(48, 64, 5, c.rng) + 0.04 * c.rng.uniform(-1, 1, (48, 64)) - 0.16 * (np.sin((y - 34) * 0.9 + x * 0.1) > 0.8) * (y < 41)
    poser(t, y >= 25, np.array([94., 60, 38])[None, None] * g[..., None]); poser(t, (y >= 25) & (y < 29), etoffe(t, (128, 86, 54), c.rng, 0.03)); poser(t, y >= 46, (52, 34, 24)); poser(t, (y >= 40) & (y < 42) & (x % 32 < 30), (66, 42, 28))
    d = c.dessous(b); poser(d, np.ones(d.shape[:2], bool), (46, 32, 24))
c.fin()


def cagoule(c, col, visage, col_bord, epaules=12):
    """visage : (demi-largeur, rangée du haut, rangée du bas) de l'ouverture"""
    d = c.dessus("capuche"); poser(d, np.ones(d.shape[:2], bool), etoffe(d, col, c.rng, 0.06))
    t = c.tour("capuche"); y, x = grille(t); q = abs(x - 47.5)
    r = (q / visage[0]) ** 4 + (abs(y - (visage[1] + visage[2]) / 2) / ((visage[2] - visage[1]) / 2)) ** 4
    poser(t, r > 1, etoffe(t, col, c.rng, 0.12)); poser(t, (r > 1) & (r < 1.55), col_bord)
    if epaules:
        d = c.dessus("veste"); poser(d, np.ones(d.shape[:2], bool), etoffe(d, col, c.rng, 0.05))
        t = c.tour("veste"); y, x = grille(t); l = epaules + 1.6 * np.sin(x * 2 * np.pi / 8)
        poser(t, y < l, etoffe(t, col, c.rng, 0.12)); poser(t, (y >= l - 2.2) & (y < l), col_bord)
        for b in ("bras_d", "bras_g"):
            d = c.dessus(b); poser(d, np.ones(d.shape[:2], bool), etoffe(d, col, c.rng, 0.05))
            t = c.tour(b); y, x = grille(t); l = epaules - 5 + 1.6 * np.sin(x * 2 * np.pi / 8)
            poser(t, y < l, etoffe(t, col, c.rng, 0.12)); poser(t, (y >= l - 2.2) & (y < l), col_bord)
    return c


cagoule(Calque("vet_item_vet_chaperon"), (134, 54, 46), (13.5, 4, 30), (170, 128, 70)).fin()
cagoule(Calque("vet_item_vet_capuche"), (92, 80, 62), (12.5, 5, 30), (66, 56, 42), 14).fin()
cagoule(Calque("vet_item_vet_capucheveilleur"), (38, 44, 74), (12, 5.5, 30), (150, 156, 182), 16).fin()
cagoule(Calque("vet_item_vet_coiffe"), (222, 216, 202), (14.5, 7, 40), (190, 182, 164), 0).fin()
c = Calque("vet_item_out_ceinture"); ceinture(c, CUIR, 36, 41, (196, 168, 92))
t = c.tour("veste"); y, x = grille(t)
for x0, x1, y0, y1, col in ((3, 13, 38, 47, (100, 62, 38)), (51, 60, 38, 46, (146, 112, 70))):
    g = 1 + 0.1 * bruit2(48, 96, 3, c.rng); s = (x >= x0) & (x < x1) & (y >= y0) & (y < y1)
    poser(t, s, np.array(col, float)[None, None] * g[..., None]); poser(t, s & (y == y0 + 3), np.array(col) * 0.6); poser(t, (abs(x - (x0 + x1) / 2) < 1) & (y >= y0 + 3) & (y < y0 + 5), (206, 180, 104))
c.fin()
c = haut(Calque("vet_item_vet_robe"), (92, 112, 84), 44, 44, plis=0.13); encolure(c, 9, 6, (208, 194, 150)); ceinture(c, (150, 112, 66), 30, 33, (206, 176, 96))
for b in ("jambe_d", "jambe_g"):
    t = c.tour(b); y, x = grille(t); poser(t, (y >= 39) & (y < 43), (208, 194, 150)); poser(t, (y >= 40) & (y < 42) & (x % 4 < 2), (120, 72, 54))
c.fin()
c = haut(Calque("vet_item_vet_pourpoint"), (112, 48, 52), 44, 9, plis=0.05); t = c.tour("corps"); y, x = grille(t)
poser(t, (abs(x - 31.5) < 1), (78, 32, 36))
for k in range(4, 40, 5):
    poser(t, np.hypot(x - 33.6, y - k) < 1.3, (214, 182, 104))
for q in (22, 41, 72, 87):
    poser(t, (abs(x - q) < 0.8), (142, 70, 70))
t = c.tour("veste"); y, x = grille(t); poser(t, y < 4, (150, 74, 70)); poser(t, y == 3, (214, 182, 104)); ceinture(c, (70, 46, 34), 38, 41, (214, 182, 104)); c.fin()
c = haut(Calque("vet_item_vet_tablier"), (164, 146, 112), 30, 17); encolure(c, 6, 8, (120, 100, 70))
CT = (112, 78, 50); t = c.tour("veste"); y, x = grille(t); g = 1 + 0.12 * bruit2(48, 96, 5, c.rng)
poser(t, (abs(x - 31.5) < 11) & (y >= 9), np.array(CT, float)[None, None] * g[..., None]); poser(t, (abs(abs(x - 31.5) - 8) < 1.2) & (y < 10), np.array(CT) * 0.8); poser(t, (y >= 33) & (y < 36), np.array(CT) * 0.72); poser(t, (abs(x - 31.5) < 6) & (y == 40), np.array(CT) * 0.6)
for b in ("jambe_d", "jambe_g"):
    t = c.tour(b); y, x = grille(t); poser(t, (x >= 16) & (x < 32) & (y < 27), np.array(CT, float)[None, None] * (1 + 0.12 * bruit2(48, 64, 5, c.rng))[..., None])
c.fin()
c = haut(Calque("vet_item_arm_tabard"), (120, 122, 128), 44, 20, plis=0.02, trame=0.0)                    # maille, et tabard bleu et or de la garde
for b in ("corps", "bras_d", "bras_g", "jambe_d", "jambe_g"):
    t = c.tour(b); y, x = grille(t); vu = t[..., 3] > 0; g = np.where(((x + (y // 2) * 2) % 4 < 2) ^ (y % 2 == 0), 1.18, 0.74)
    t[..., :3] = np.where(vu[..., None], np.clip(t[..., :3] * g[..., None], 0, 255), t[..., :3])
t = c.tour("veste"); y, x = grille(t); s = (abs(x - 31.5) < 12) | (abs(x - 79.5) < 12); poser(t, s, etoffe(t, (44, 66, 116), c.rng, 0.08))
d = c.dessus("veste"); yy, xx = grille(d); poser(d, abs(xx - 15.5) < 12, etoffe(d, (44, 66, 116), c.rng, 0.04))
poser(t, (abs(abs(x - 31.5) - 11) < 1.2) | (abs(abs(x - 79.5) - 11) < 1.2), (204, 168, 80))
tour_ = (abs(x - 31.5) < 5) & (y >= 14) & (y < 26); poser(t, tour_ | ((abs(x - 31.5) < 6.4) & (y >= 11) & (y < 15) & ((x // 2) % 2 == 0)) | ((abs(x - 31.5) < 6.4) & (y >= 14) & (y < 16)), (214, 180, 92)); poser(t, (abs(x - 31.5) < 1.6) & (y >= 20) & (y < 26), (44, 66, 116))
for b, z in (("jambe_d", (16, 32)), ("jambe_g", (16, 32))):
    q = c.tour(b); yy, xx = grille(q); poser(q, (((xx >= 16) & (xx < 32)) | (xx >= 48)) & (yy < 15), etoffe(q, (44, 66, 116), c.rng, 0.12)); poser(q, (((xx >= 16) & (xx < 32)) | (xx >= 48)) & (yy >= 13) & (yy < 15), (204, 168, 80))
ceinture(c, (84, 56, 36), 37, 41, (206, 176, 96), "veste"); c.fin()
print(len(list(SORTIE.glob("*.png"))), "calques dans", SORTIE)
