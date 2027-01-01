#!/usr/bin/env python3
"""Motifs, étoffes, dentelles et galons de l'atelier de couture (1er janvier). Tout est dessiné ici : rien ne vient d'ailleurs.
Un motif est une image carrée qui se répète, 256 x 256. Le noir laisse voir l'étoffe ; le ROUGE, le VERT et le BLEU sont les
trois couleurs du motif, que le couturier teint à sa guise. Un emblème est un seul dessin, sur fond noir, qui ne se répète pas.
  python3 outils/couture/motifs.py            refait personnages/couture/
"""
import math, os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ICI = os.path.dirname(os.path.abspath(__file__))
SORTIE = os.path.join(ICI, "..", "..", "personnages", "couture")
T, S = 256, 4
N = T * S
R, V, B, O = (255, 0, 0), (0, 255, 0), (0, 0, 255), (0, 0, 0)


class Toile:
    """Un carreau qui se répète : tout ce qui dépasse d'un côté revient de l'autre. Unités : 0 à 1."""
    def __init__(s, boucle=True):
        s.im = Image.new("RGB", (N, N))
        s.d = ImageDraw.Draw(s.im)
        s.b = boucle

    def _ou(s):
        return [(i, j) for i in (-1, 0, 1) for j in (-1, 0, 1)] if s.b else [(0, 0)]

    def poly(s, pts, c):
        for i, j in s._ou():
            s.d.polygon([((x + i) * N, (y + j) * N) for x, y in pts], fill=c)

    def rond(s, x, y, r, c, ry=None):
        ry = ry or r
        for i, j in s._ou():
            s.d.ellipse([(x + i - r) * N, (y + j - ry) * N, (x + i + r) * N, (y + j + ry) * N], fill=c)

    def rect(s, x0, y0, x1, y1, c):
        for i, j in s._ou():
            s.d.rectangle([(x0 + i) * N, (y0 + j) * N, (x1 + i) * N - 1, (y1 + j) * N - 1], fill=c)

    def trait(s, pts, l, c):
        for i, j in s._ou():
            q = [((x + i) * N, (y + j) * N) for x, y in pts]
            s.d.line(q, fill=c, width=max(1, int(l * N)), joint="curve")
            r = l * N / 2
            for x, y in (q[0], q[-1]):
                s.d.ellipse([x - r, y - r, x + r, y + r], fill=c)

    def fini(s):
        return s.im.resize((T, T), Image.LANCZOS)


def tourne(pts, a, x=0., y=0., e=1.):
    c, s = math.cos(a), math.sin(a)
    return [(x + e * (p * c - q * s), y + e * (p * s + q * c)) for p, q in pts]


def courbe(p0, p1, p2, p3, n=24):
    return [tuple((1 - t) ** 3 * a + 3 * (1 - t) ** 2 * t * b + 3 * (1 - t) * t * t * c + t ** 3 * d for a, b, c, d in zip(p0, p1, p2, p3)) for t in np.linspace(0, 1, n)]


def feuille(l=1., w=.4):
    return [(w * math.sin(math.pi * t) ** .9 * .5, -l * t) for t in np.linspace(0, 1, 16)] + [(-w * math.sin(math.pi * t) ** .9 * .5, -l * t) for t in np.linspace(1, 0, 16)]


def etoile(n=5, r=.42, a=-math.pi / 2):
    return [((1 if k % 2 == 0 else r) * math.cos(a + k * math.pi / n), (1 if k % 2 == 0 else r) * math.sin(a + k * math.pi / n)) for k in range(2 * n)]


# ------------------------------------------------------------------ petits dessins, réutilisés
def lys(t, x, y, e, c, lien=None):
    """Une fleur de lys, e : demi-hauteur."""
    P = lambda l: [(x + p * e, y + q * e) for p, q in l]
    t.poly(P(courbe((0, -1), (.10, -.72), (.34, -.45), (.16, .18)) + courbe((-.16, .18), (-.34, -.45), (-.10, -.72), (0, -1))), c)
    for s in (1, -1):
        t.poly(P([(s * p, q) for p, q in courbe((.13, .18), (.20, -.25), (.42, -.62), (.72, -.52)) + courbe((.72, -.52), (1.0, -.40), (.92, .02), (.66, .06)) + courbe((.66, .06), (.80, -.14), (.66, -.30), (.52, -.16)) + courbe((.52, -.16), (.36, 0), (.32, .1), (.30, .18))]), c)
        t.poly(P([(s * p, q) for p, q in courbe((.06, .32), (.16, .5), (.30, .72), (.52, .62)) + courbe((.52, .62), (.42, .86), (.16, .80), (.04, .55))]), c)
    t.poly(P([(-.12, .3), (.12, .3), (.10, .6), (0, .95), (-.10, .6)]), c)
    t.poly(P([(-.42, .17), (.42, .17), (.42, .32), (-.42, .32)]), lien or c)


def fleur(t, x, y, e, c, coeur, n=5, a=0.):
    for k in range(n):
        q = a + 2 * math.pi * k / n
        t.rond(x + math.cos(q) * e * .56, y + math.sin(q) * e * .56, e * .44, c)
    t.rond(x, y, e * .30, coeur)


def rose(t, x, y, e, c, c2, c3):
    for k in range(5):
        q = -math.pi / 2 + math.pi / 5 + 2 * math.pi * k / 5
        t.poly(tourne([(0, -.15), (.10, -.95), (0, -1.12), (-.10, -.95)], q + math.pi / 2, x, y, e), c3)
    for k in range(5):
        q = -math.pi / 2 + 2 * math.pi * k / 5
        t.rond(x + math.cos(q) * e * .55, y + math.sin(q) * e * .55, e * .42, c)
    for k in range(5):
        q = -math.pi / 2 + math.pi / 5 + 2 * math.pi * k / 5
        t.rond(x + math.cos(q) * e * .28, y + math.sin(q) * e * .28, e * .24, c2)
    t.rond(x, y, e * .18, c3)


def palmette(t, x, y, e, c, a=0., n=7, c2=None):
    for k in range(n):
        q = (k - (n - 1) / 2) * 1.05 / ((n - 1) / 2)
        l = 1.0 - .32 * abs(q)
        t.poly(tourne(feuille(l, .30), a + q, x, y, e), c)
        if c2:
            t.poly(tourne([(p * .4, r * .8 - .08) for p, r in feuille(l, .30)], a + q, x, y, e), c2)


# ------------------------------------------------------------------ les motifs
def m_rayures_fines(t):
    for k in range(8): t.rect(k / 8, 0, k / 8 + .035, 1, R)

def m_rayures_larges(t):
    for k in range(2): t.rect(k / 2, 0, k / 2 + .25, 1, R)

def m_rayures_trois(t):
    t.rect(0, 0, .24, 1, R); t.rect(.34, 0, .40, 1, V); t.rect(.46, 0, .60, 1, B); t.rect(.66, 0, .72, 1, V)

def m_damier(t):
    for i in range(4):
        for j in range(4):
            if (i + j) % 2 == 0: t.rect(i / 4, j / 4, i / 4 + .25, j / 4 + .25, R)

def m_fenetre(t):
    for k in range(2):
        t.rect(k / 2, 0, k / 2 + .05, 1, R); t.rect(0, k / 2, 1, k / 2 + .05, R)

def m_losanges(t):
    for i, j in ((0, 0), (.5, .5)):
        t.poly([(i, j - .5), (i + .5, j), (i, j + .5), (i - .5, j)], O)
        t.poly([(i, j - .36), (i + .2, j), (i, j + .36), (i - .2, j)], R)
        t.poly([(i, j - .12), (i + .067, j), (i, j + .12), (i - .067, j)], V)

def m_arlequin(t):
    for i in range(2):
        for j in range(2):
            x, y = i / 2 + .25 * (j % 2), j / 2
            t.poly([(x, y - .5), (x + .25, y), (x, y + .5), (x - .25, y)], (R, O, O, V)[i * 2 + j] if i == j else O)

def m_pois(t):
    for i, j in ((.25, .25), (.75, .75)): t.rond(i, j, .13, R)

def m_semis(t):
    for i in range(4):
        for j in range(4): t.rond((i + .5 * (j % 2) + .25) / 4, (j + .5) / 4, .030, R)

def m_chevrons(t):
    for k in range(-1, 5):
        y = k / 4
        t.poly([(0, y), (.25, y + .25), (.5, y), (.75, y + .25), (1, y), (1, y + .125), (.75, y + .375), (.5, y + .125), (.25, y + .375), (0, y + .125)], R)

def m_arete(t):
    for i in range(4):
        for j in range(-1, 9):
            x, y, s = i / 4, j / 8, 1 if i % 2 else -1
            t.trait([(x + .02, y + .10 * s), (x + .23, y - .10 * s)], .028, R)

def m_vagues(t):
    for k in range(-1, 5):
        p = [(x, k / 4 + .06 * math.sin(2 * math.pi * 2 * x)) for x in np.linspace(0, 1, 60)]
        t.trait(p, .07 if k % 2 else .03, R if k % 2 else V)

def m_ecailles(t):
    t.b = False                                            # l'ordre compte : chaque rang recouvre le suivant
    for j in range(10, -3, -1):
        for i in range(-1, 6):
            x, y = (i + .5 * (j % 2)) / 4, j / 8
            t.rond(x, y, .135, O); t.rond(x, y, .118, R); t.rond(x, y - .02, .085, O); t.rond(x, y - .035, .045, V)

def m_plumes(t):
    t.b = False
    for j in range(6, -3, -1):
        for i in range(-1, 5):
            x, y = (i + .5 * (j % 2)) / 3, j / 4
            t.rond(x, y, .175, O, .22); t.rond(x, y, .155, R, .20); t.rond(x, y + .06, .095, V, .11); t.rond(x, y + .08, .050, B, .060)

def m_croisettes(t):
    for i, j in ((.25, .25), (.75, .75)):
        for a in range(4):
            t.poly(tourne([(-.02, 0), (.02, 0), (.055, .15), (-.055, .15)], a * math.pi / 2, i, j), R)
        t.rond(i, j, .028, V)

def m_croix_entrelacees(t):
    for i, j in ((0, 0), (.5, .5)):
        t.trait([(i - .32, j), (i + .32, j)], .05, R); t.trait([(i, j - .32), (i, j + .32)], .05, R)
        t.trait([(i - .16, j), (i, j - .16), (i + .16, j), (i, j + .16), (i - .16, j)], .035, V)

def m_hermine(t):
    for i, j in ((.25, .25), (.75, .75)):
        t.poly([(i, j - .06), (i + .055, j + .14), (i + .02, j + .10), (i, j + .17), (i - .02, j + .10), (i - .055, j + .14)], R)
        for x, y in ((0, -.11), (-.045, -.07), (.045, -.07)): t.rond(i + x, j + y, .020, R)

def m_vair(t):
    for j in range(4):
        for i in range(2):
            x, y = (i + .5 * (j % 2)) / 2, j / 4
            t.poly([(x, y), (x + .25, y), (x + .25, y + .04), (x + .205, y + .13), (x + .205, y + .18), (x + .125, y + .25), (x + .045, y + .18), (x + .045, y + .13), (x, y + .04)], R)

def m_etoiles(t):
    for i, j, e, c in ((.25, .25, .15, R), (.75, .75, .15, R), (.75, .25, .055, V), (.25, .75, .055, V)):
        t.poly([(i + p * e, j + q * e) for p, q in etoile()], c)

def m_ciel(t):
    t.rond(.28, .28, .19, R); t.rond(.36, .24, .165, O)
    for i, j, e, n in ((.74, .72, .15, 8), (.72, .2, .05, 4), (.2, .74, .06, 4), (.5, .5, .035, 4), (.92, .44, .035, 4), (.48, .92, .04, 4)):
        t.poly([(i + p * e, j + q * e) for p, q in etoile(n, .38 if n > 4 else .28)], V)

def m_lys(t):
    lys(t, .25, .25, .19, R, V); lys(t, .75, .75, .19, R, V)

def m_trefles(t):
    for i, j, a in ((.25, .25, 0), (.75, .75, .5)):
        for k in range(3):
            q = a - math.pi / 2 + 2 * math.pi * k / 3
            t.rond(i + math.cos(q) * .085, j + math.sin(q) * .085, .075, R)
        t.trait(courbe((i, j), (i + .01, j + .08), (i + .03, j + .14), (i + .08, j + .19)), .022, R)

def m_fleurettes(t):
    fleur(t, .25, .25, .13, R, V); fleur(t, .75, .75, .13, R, V, a=.6)
    for i, j, a in ((.75, .25, .6), (.25, .75, -.6)):
        t.poly(tourne(feuille(.17, .09), a, i, j), B); t.poly(tourne(feuille(.13, .07), a + 1.3, i, j), B)

def m_roses(t):
    for i, j in ((.25, .25), (.75, .75)): rose(t, i, j, .17, R, V, B)
    for i, j in ((.75, .25), (.25, .75)):
        for a in range(4): t.poly(tourne(feuille(.13, .07), a * math.pi / 2 + .78, i, j), B)

def m_feuilles(t):
    for i, j, a in ((.25, .3, .5), (.75, .8, -.5), (.72, .28, 2.4), (.24, .76, -2.5)):
        t.poly(tourne(feuille(.26, .13), a, i, j), R)
        t.trait(tourne([(0, .05), (0, -.22)], a, i, j), .012, V)

def m_vigne(t):
    """Un rinceau qui ondule, avec feuilles et grappes."""
    for d in (0, .5):
        p = [(d + .12 * math.sin(2 * math.pi * y + d * 2 * math.pi), y) for y in np.linspace(0, 1, 60)]
        t.trait(p, .022, V)
        for k in range(2):
            y = .25 + .5 * k
            s = 1 if k == 0 else -1
            x = d + .12 * math.sin(2 * math.pi * y + d * 2 * math.pi)
            sens = 1 if math.sin(2 * math.pi * y + d * 2 * math.pi) > 0 else -1
            t.trait(courbe((x, y), (x - .06 * sens, y - .02), (x - .13 * sens, y), (x - .13 * sens, y + .05)), .014, V)
            for q in range(5): t.poly(tourne(feuille(.11, .075), math.pi + (q - 2) * .62, x - .13 * sens, y + .05), R)
            yy = y + .24
            x2 = d + .12 * math.sin(2 * math.pi * yy + d * 2 * math.pi)
            for u, w in ((0, 0), (.028, 0), (-.028, 0), (.014, .026), (-.014, .026), (0, .052)): t.rond(x2 + .075 * sens + u, yy + w, .018, B)

def m_damas(t):
    """Grande palmette en ogive, à la façon des soieries."""
    for i, j in ((.5, .5), (0, 0)):
        for s in (1, -1):
            t.trait([(i + s * p, j + q) for p, q in courbe((0, .48), (.28, .30), (.30, -.10), (.02, -.44))], .030, R)
        palmette(t, i, j + .18, .30, R, 0, 7)
        palmette(t, i, j + .14, .17, O, 0, 5)
        palmette(t, i, j + .12, .12, V, 0, 5)
        t.rond(i, j + .20, .035, V)
        for s in (1, -1):
            t.trait([(i + s * p, j + q) for p, q in courbe((.02, .22), (.10, .30), (.16, .24), (.12, .17))], .020, R)

def m_grenades(t):
    for i, j in ((.5, .5), (0, 0)):
        for a in range(-4, 5): t.poly(tourne(feuille(.36, .10), a * .36, i, j + .10), B if a % 2 else R)
        t.rond(i, j, .145, O, .175); t.rond(i, j, .125, R, .155); t.rond(i, j, .085, O, .11)
        for x in range(-2, 3):
            for y in range(-3, 4):
                if (x * .034 / .07) ** 2 + (y * .03 / .095) ** 2 < 1: t.rond(i + x * .034 + (.017 if y % 2 else 0), j + y * .03, .013, V)
        t.poly([(i - .05, j - .15), (i - .07, j - .23), (i - .025, j - .19), (i, j - .25), (i + .025, j - .19), (i + .07, j - .23), (i + .05, j - .15)], R)
        t.trait(courbe((i, j + .17), (i + .05, j + .26), (i - .04, j + .34), (i, j + .42)), .022, B)

def m_entrelacs(t):
    """Deux bandes qui passent l'une sur l'autre."""
    n = 80
    for k in (0, .5):
        f = lambda x, p: k + .16 * math.sin(2 * math.pi * 2 * x + p)
        for p, c in ((0, R), (math.pi, V)):
            q = [(x, f(x, p)) for x in np.linspace(0, 1, n)]
            t.trait(q, .10, O); t.trait(q, .062, c)
        for m in range(4):                                  # au croisement, l'autre repasse dessus une fois sur deux
            if m % 2 == 0:
                x0 = m / 4
                q = [(x, f(x, 0)) for x in np.linspace(x0 - .06, x0 + .06, 14)]
                t.trait(q, .10, O); t.trait([(x, f(x, 0)) for x in np.linspace(x0 - .085, x0 + .085, 18)], .062, R)

def m_noeuds(t):
    for i, j in ((.25, .25), (.75, .75)):
        for a in range(4):
            q = tourne(courbe((0, 0), (.20, -.03), (.20, -.20), (.0, -.20)) + courbe((0, -.20), (-.06, -.20), (-.06, -.06), (0, 0)), a * math.pi / 2, i, j)
            t.trait(q, .052, O); t.trait(q, .030, R if a % 2 else V)
    for i, j in ((.75, .25), (.25, .75)): t.poly([(i, j - .05), (i + .05, j), (i, j + .05), (i - .05, j)], B)

def m_grecque(t):
    for k in range(2):
        for i in range(2):
            x, y = i / 2, k / 2
            t.trait([(x, y + .36), (x, y + .08), (x + .36, y + .08), (x + .36, y + .28), (x + .15, y + .28), (x + .15, y + .18), (x + .25, y + .18)], .045, R)
            t.trait([(x, y + .36), (x + .5, y + .36)], .045, R)

def m_flammes(t):
    for i in range(4):
        x = (i + .5) / 4
        h = .95 if i % 2 else .72
        t.poly([(x - .125, 1.0)] + courbe((x - .125, 1), (x - .13, .8 * 1), (x + .02, 1 - h * .5), (x - .01, 1 - h)) + courbe((x - .01, 1 - h), (x + .12, 1 - h * .5), (x + .13, .8), (x + .125, 1)), R)
        t.poly(courbe((x - .07, 1), (x - .07, .85), (x + .01, 1 - h * .3), (x, 1 - h * .6)) + courbe((x, 1 - h * .6), (x + .07, 1 - h * .3), (x + .07, .85), (x + .07, 1)), V)

def m_oiseaux(t):
    for i, j, s in ((.25, .27, 1), (.75, .77, -1)):
        P = lambda l: [(i + s * p * .2, j + q * .2) for p, q in l]
        t.poly(P(courbe((.95, -.35), (.55, -.85), (.15, -.45), (-.05, -.15)) + courbe((-.05, -.15), (-.5, -.1), (-.8, .05), (-1.05, .3)) + courbe((-1.05, .3), (-.5, .35), (.3, .7), (.55, 0)) + [(.62, -.3)]), R)
        t.poly(P(courbe((.1, -.1), (-.2, -.7), (-.65, -.8), (-.85, -.95)) + courbe((-.85, -.95), (-.75, -.4), (-.45, .1), (.1, .2))), V)
        t.rond(i + s * .11, j - .085, .012, O)
        t.trait(P([(.05, .42), (.0, .75)]), .012, V); t.trait(P([(.2, .40), (.18, .75)]), .012, V)
    for i, j in ((.75, .25), (.25, .75)): fleur(t, i, j, .075, B, V)

def m_tartan(t):
    im = np.zeros((N, N, 3))
    def bande(a, b, c, k=1.):
        for h in (0, 1):
            m = np.zeros((N, N)); q = slice(int(a * N), int(b * N))
            if h: m[q, :] = k
            else: m[:, q] = k
            trame = ((np.add.outer(np.arange(N), np.arange(N)) // (N // 64)) % 2) == h           # croisé : un fil sur deux
            for z in range(3): im[:, :, z] = np.where(trame & (m > 0), c[z] * k, im[:, :, z])
    bande(.06, .36, R); bande(.44, .50, V); bande(.56, .86, B); bande(.70, .72, V); bande(.20, .22, V); bande(.94, .98, V)
    t.im = Image.fromarray(im.astype("uint8"))

def m_rameaux(t):
    for i, j, a in ((.25, .5, .18), (.75, 1.0, -.18)):
        t.trait(tourne([(0, .22), (0, -.24)], a, i, j), .016, V)
        for k in range(5):
            for s in (1, -1): t.poly(tourne(feuille(.13, .065), s * .85, *tourne([(0, .17 - k * .085)], a, i, j)[0]), R)
        fleur(t, *tourne([(0, -.27)], a, i, j)[0], .05, B, V)

def m_mosaique(t):
    for i, j in ((0, 0), (.5, .5)):
        t.poly([(i + p * .30, j + q * .30) for p, q in etoile(8, .62, 0)], R)
        t.poly([(i + p * .19, j + q * .19) for p, q in etoile(8, .62, 0)], O)
        t.poly([(i + p * .13, j + q * .13) for p, q in etoile(4, .45, 0)], V)
    for i, j in ((.5, 0), (0, .5)):
        t.poly([(i, j - .12), (i + .12, j), (i, j + .12), (i - .12, j)], B); t.poly([(i, j - .06), (i + .06, j), (i, j + .06), (i - .06, j)], O)


MOTIFS = ["rayures_fines", "rayures_larges", "rayures_trois", "damier", "fenetre", "tartan", "pois", "semis", "chevrons", "arete", "losanges", "arlequin", "vagues", "croisettes", "croix_entrelacees",
    "trefles", "etoiles", "fleurettes", "feuilles", "hermine", "vair", "ecailles", "grecque", "rameaux", "lys", "roses", "ciel", "flammes", "noeuds", "entrelacs", "mosaique", "oiseaux", "vigne", "plumes", "damas", "grenades"]


# ------------------------------------------------------------------ les emblèmes : un dessin seul
def e_lys(t): lys(t, .5, .5, .44, R, V)
def e_etoile(t): t.poly([(.5 + p * .44, .53 + q * .44) for p, q in etoile()], R); t.poly([(.5 + p * .22, .53 + q * .22) for p, q in etoile()], V)
def e_rose(t): rose(t, .5, .5, .40, R, V, B)
def e_croix(t):
    for a in range(4):
        t.poly(tourne([(-.06, 0), (.06, 0), (.09, .28), (.17, .42), (0, .38), (-.17, .42), (-.09, .28)], a * math.pi / 2, .5, .5), R)
    t.rond(.5, .5, .08, V)
def e_lune(t):
    t.rond(.47, .5, .38, R); t.rond(.60, .44, .32, O)
    t.poly([(.68 + p * .14, .42 + q * .14) for p, q in etoile()], V)
def e_soleil(t):
    for k in range(16):
        a = k * math.pi / 8
        t.poly(tourne([(-.055, -.20), (.055, -.20), (.02 if k % 2 else 0, -.46 if k % 2 == 0 else -.38), (-.02 if k % 2 else 0, -.46 if k % 2 == 0 else -.38)], a, .5, .5), R)
    t.rond(.5, .5, .22, O); t.rond(.5, .5, .195, V); t.rond(.43, .47, .022, O); t.rond(.57, .47, .022, O)
    t.trait(courbe((.42, .56), (.46, .62), (.54, .62), (.58, .56)), .020, O)
def e_epee(t):
    t.poly([(.47, .14), (.5, .05), (.53, .14), (.53, .66), (.47, .66)], R); t.rect(.34, .64, .66, .70, V); t.rect(.475, .70, .525, .86, B); t.rond(.5, .90, .05, V)
def e_arbre(t):
    t.poly([(.46, .62), (.54, .62), (.55, .80), (.64, .92), (.54, .87), (.5, .95), (.46, .87), (.36, .92), (.45, .80)], V)
    for x, y, r in ((.5, .24, .16), (.34, .34, .14), (.66, .34, .14), (.28, .50, .12), (.72, .50, .12), (.5, .46, .18)): t.rond(x, y, r, R)
    for x, y in ((.40, .30), (.60, .26), (.34, .48), (.64, .46), (.50, .52), (.51, .17)): t.rond(x, y, .028, B)
def e_tour(t):
    t.poly([(.26, .90), (.30, .40), (.70, .40), (.74, .90)], R); t.rect(.24, .28, .76, .41, R)
    for x in (.24, .37, .50, .63): t.rect(x + .002, .16, x + .128 - .03, .29, R)
    t.rect(.43, .66, .57, .90, O); t.rond(.5, .66, .07, O); t.rect(.47, .48, .53, .58, O); t.rect(.24, .385, .76, .41, V)
def e_cerf(t):
    t.poly(courbe((.5, .90), (.40, .84), (.40, .66), (.36, .56)) + [(.24, .53), (.36, .49)] + courbe((.40, .47), (.46, .44), (.54, .44), (.60, .47)) + [(.64, .49), (.76, .53), (.64, .56)] + courbe((.64, .56), (.60, .66), (.60, .84), (.5, .90)), R)
    for s in (1, -1):
        P = lambda l: [(.5 + s * x, y) for x, y in l]
        t.trait(P(courbe((.06, .46), (.10, .30), (.36, .34), (.30, .08))), .034, V)
        t.trait(P([(.13, .345), (.10, .20)]), .026, V); t.trait(P([(.24, .315), (.20, .15)]), .026, V); t.trait(P([(.30, .25), (.42, .18)]), .026, V)
        t.rond(.5 + s * .07, .60, .018, O)
def e_coeur(t):
    t.rond(.36, .36, .17, R); t.rond(.64, .36, .17, R); t.poly([(.213, .44), (.787, .44), (.5, .86)], R); t.rond(.5, .44, .08, V)
def e_ecu(t):
    f = [(.18, .12), (.82, .12), (.82, .50)] + courbe((.82, .50), (.80, .72), (.66, .84), (.5, .92)) + courbe((.5, .92), (.34, .84), (.20, .72), (.18, .50))
    t.poly(f, R); t.poly([(.18, .12), (.5, .12), (.5, .5), (.18, .5)], V); t.poly([(.5, .5), (.82, .5)] + courbe((.82, .50), (.80, .72), (.66, .84), (.5, .92)), V)
def e_marteau(t):
    t.poly(tourne([(-.035, -.25), (.035, -.25), (.035, .42), (-.035, .42)], .6, .5, .5), V); t.poly(tourne([(-.035, -.25), (.035, -.25), (.035, .42), (-.035, .42)], -.6, .5, .5), V)
    t.poly(tourne([(-.18, -.42), (.18, -.42), (.18, -.24), (-.18, -.24)], .6, .5, .5), R); t.poly(tourne([(-.18, -.42), (.18, -.42), (.18, -.24), (-.18, -.24)], -.6, .5, .5), R)
def e_ble(t):
    for a in (-.32, 0, .32):
        t.trait(tourne([(0, .45), (0, -.10)], a, .5, .48), .018, V)
        for k in range(5):
            for s in (1, -1): t.poly(tourne(feuille(.11, .055), a + s * .45, *tourne([(s * .012, -.02 - k * .075)], a, .5, .48)[0]), R)
        t.poly(tourne(feuille(.13, .05), a, *tourne([(0, -.36)], a, .5, .48)[0]), R)
    t.rect(.43, .70, .57, .75, B)

EMBLEMES = ["lys", "etoile", "rose", "croix", "lune", "soleil", "epee", "arbre", "tour", "cerf", "coeur", "ecu", "marteau", "ble"]


# ------------------------------------------------------------------ galons : une bande, le long de x
def g_tresse(t):
    for k, c in ((0, R), (1, V), (2, B)):
        t.trait([(x, .5 + .26 * math.sin(2 * math.pi * 2 * x + k * 2.094)) for x in np.linspace(0, 1, 80)], .15, c)
def g_lisere(t): t.rect(0, .06, 1, .18, R); t.rect(0, .82, 1, .94, R); t.rect(0, .38, 1, .62, V)
def g_losanges(t):
    t.rect(0, .04, 1, .14, V); t.rect(0, .86, 1, .96, V)
    for k in range(4): t.poly([(k / 4 + .125, .20), (k / 4 + .24, .5), (k / 4 + .125, .80), (k / 4 + .01, .5)], R); t.rond(k / 4, .5, .02, B, .08)
def plat(pts, x):                                          # une bande est quatre fois plus longue que haute
    return [(x + (p - x) / 4, q) for p, q in pts]

def g_fleurs(t):
    t.rect(0, .03, 1, .11, V); t.rect(0, .89, 1, .97, V)
    for k in range(4):
        x = k / 4 + .125
        for a in range(6):
            q = a * math.pi / 3
            t.rond(x + math.cos(q) * .05, .5 + math.sin(q) * .20, .0375, R, .15)
        t.rond(x, .5, .028, V, .11)
        for s in (1, -1): t.poly(plat(tourne(feuille(.34, .2), s * .5 + (math.pi if s < 0 else 0), x + .125, .5), x + .125), B)
def g_grecque(t):
    t.rect(0, .03, 1, .10, V); t.rect(0, .90, 1, .97, V)
    for i in range(3):
        x = i / 3
        t.trait([(x, .78), (x, .24), (x + .24, .24), (x + .24, .62), (x + .11, .62), (x + .11, .44)], .07, R); t.trait([(x, .78), (x + .333, .78)], .07, R)
def g_rinceau(t):
    t.rect(0, .03, 1, .09, V); t.rect(0, .91, 1, .97, V)
    t.trait([(x, .5 + .22 * math.sin(2 * math.pi * x)) for x in np.linspace(0, 1, 60)], .05, R)
    for x, s in ((.25, 1), (.75, -1)):
        for a in (-1.5, -.75, 0, .75, 1.5): t.poly(plat(tourne(feuille(.42, .24), (math.pi if s < 0 else 0) + a, x, .5 + s * .12), x), R)
        t.rond(x, .5 + s * .08, .03, B, .12)
def g_ecus(t):
    t.rect(0, .03, 1, .10, V); t.rect(0, .90, 1, .97, V)
    for k in range(3):
        x = k / 3 + .1667
        t.poly([(x - .11, .20), (x + .11, .20), (x + .11, .52)] + courbe((x + .11, .52), (x + .1, .7), (x + .04, .76), (x, .82)) + courbe((x, .82), (x - .04, .76), (x - .1, .7), (x - .11, .52)), R if k % 2 == 0 else B)
        t.rect(x - .02, .20, x + .02, .78, V)
GALONS = ["lisere", "tresse", "losanges", "grecque", "fleurs", "rinceau", "ecus"]


# ------------------------------------------------------------------ dentelles : bande, blanc = fil, x se répète, y va du tissu (0) au bord libre (1)
def dentelles():
    r = []
    def neuve(): return Toile()
    # picots
    t = neuve(); t.rect(0, 0, 1, .16, R)
    for k in range(6):
        x = (k + .5) / 6
        t.rond(x, .30, .095, R, .24); t.rond(x, .30, .050, O, .15)
        t.rond(x, .60, .070, R, .13); t.rond(x, .60, .036, O, .07); t.rond(x, .78, .022, R, .05)
    r.append(t)
    # réseau et festons
    t = neuve(); t.rect(0, 0, 1, .10, R)
    for a in range(-12, 24):
        t.trait([(a / 12, 0), (a / 12 + .5, 1)], .011, R); t.trait([(a / 12, 0), (a / 12 - .5, 1)], .011, R)
    im = np.array(t.im)
    yy, xx = np.mgrid[0:N, 0:N] / N
    im[yy > .62 + .30 * np.abs(np.sin(np.pi * 3 * xx))] = 0
    t.im = Image.fromarray(im); t.d = ImageDraw.Draw(t.im)
    t.trait([(x, .62 + .30 * abs(math.sin(math.pi * 3 * x)) - .02) for x in np.linspace(0, 1, 200)], .045, R)
    for k in range(3): fleur(t, (k + .5) / 3, .46, .12, R, O, 6); t.rond((k + .5) / 3, .46, .016, R)
    r.append(t)
    # guipure
    t = neuve(); t.rect(0, 0, 1, .08, R)
    for k in range(2):
        x = k / 2 + .25
        rr = .25
        for a in range(12):
            q = math.pi * a / 11
            t.trait([(x + math.cos(q) * .10, .30 + math.sin(q) * .18), (x + math.cos(q) * rr * .93, .24 + math.sin(q) * .68)], .016, R)
        for e, l in ((.10, .03), (.17, .022), (.235, .035)):
            t.trait([(x + math.cos(q) * e, .24 + math.sin(q) * e * 2.7 + .0) for q in np.linspace(0, math.pi, 40)], l, R)
        fleur(t, x, .26, .10, R, O, 8)
        t.trait([(x - .24, .08), (x - .24, .26)], .02, R)
    r.append(t)
    return r


# ------------------------------------------------------------------ étoffes : RG relief, B clair ou sombre, A rugosité
def bruit(f, graine, n=T):
    rg = np.random.default_rng(graine)
    k = np.fft.fftfreq(n) * n
    r = np.hypot(*np.meshgrid(k, k))
    x = np.fft.ifft2(np.fft.fft2(rg.standard_normal((n, n))) * np.exp(-((r - f) / (f * .45 + 1)) ** 2)).real
    return x / (np.abs(x).max() + 1e-9)


def etoffe(h, clair, rude, force):
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * force
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * force
    l = np.sqrt(gx ** 2 + gy ** 2 + 1)
    a = np.stack([.5 - .5 * gx / l, .5 + .5 * gy / l, np.clip(clair, 0, 1), np.clip(rude, 0.02, 1)], -1)
    return Image.fromarray((a * 255).astype("uint8"), "RGBA")


def etoffes():
    y, x = np.mgrid[0:T, 0:T] / T
    def trame(n, m=None):                                  # toile unie : un fil dessus, un fil dessous
        m = m or n
        i, j = np.floor(x * n), np.floor(y * m)
        u, v = np.abs(np.sin(np.pi * x * n)), np.abs(np.sin(np.pi * y * m))
        dessus = (i + j) % 2 == 0
        return np.where(dessus, u ** .6 * (.55 + .45 * v), v ** .6 * (.55 + .45 * u)), dessus
    r = {}
    h, d = trame(32); irr = .5 + .5 * bruit(9, 1); fil = bruit(26, 2)
    r["toile"] = etoffe(h + .25 * fil, .62 + .26 * h + .14 * (irr - .5) + .08 * fil, .90 - .05 * h, 1.3)
    h, d = trame(64)
    r["lin"] = etoffe(h * .7, .78 + .16 * h + .05 * bruit(6, 3), .80 - .06 * h, .7)
    s = (x * 48 + y * 48) % 1                               # drap de laine : sergé foulé, duveteux
    h = .45 * np.sin(np.pi * s) + .55 * bruit(44, 4) + .3 * bruit(20, 5)
    r["laine"] = etoffe(h, .76 + .13 * h + .07 * bruit(4, 6), np.full((T, T), .97), .9)
    h = .5 * bruit(16, 7) + .5 * np.sin(2 * np.pi * y * 128) * .12
    r["soie"] = etoffe(h * .25, .90 + .05 * np.sin(2 * np.pi * (y * 64)) + .03 * bruit(5, 8), np.full((T, T), .34) + .05 * bruit(20, 8), .5)
    h = bruit(70, 9) * .6 + bruit(30, 10) * .4
    r["velours"] = etoffe(h, .74 + .10 * h + .10 * bruit(3, 11), np.full((T, T), .88), .5)
    c = np.abs(bruit(14, 12)) ** .5; p = bruit(60, 13)
    r["cuir"] = etoffe(c * .8 + .15 * p, .70 + .26 * c + .08 * bruit(3, 14), .60 - .14 * c, 1.5)
    k = np.fft.fftfreq(T) * T; kx, ky = np.meshgrid(k, k)
    rg = np.random.default_rng(15)
    poil = np.fft.ifft2(np.fft.fft2(rg.standard_normal((T, T))) * np.exp(-(ky / 9) ** 2) * np.exp(-((np.abs(kx) - 34) / 22) ** 2)).real
    poil /= np.abs(poil).max(); touffe = bruit(7, 16)
    r["fourrure"] = etoffe(poil + .8 * touffe, .62 + .45 * poil + .22 * touffe, np.full((T, T), .95), 1.1)
    h, d = trame(64); g = np.sin(2 * np.pi * (x * 32 + y * 32)) * .5
    r["brocart"] = etoffe(h * .5 + g * .2, .84 + .10 * h, .50 - .08 * h, .9)
    return r


if __name__ == "__main__":
    os.makedirs(os.path.join(SORTIE, "motifs"), exist_ok=True)
    os.makedirs(os.path.join(SORTIE, "etoffes"), exist_ok=True)
    for pre, noms in (("m", MOTIFS), ("e", EMBLEMES), ("g", GALONS)):
        for n in noms:
            t = Toile(pre != "e")
            globals()["%s_%s" % (pre, n)](t)
            im = t.fini()
            if pre == "g":
                im = im.resize((256, 64), Image.LANCZOS)
            im.save(os.path.join(SORTIE, "motifs", {"m": "", "e": "embleme_", "g": "galon_"}[pre] + n + ".png"), optimize=True)
    for i, t in enumerate(dentelles()):
        im = t.fini().convert("RGB").split()[0].resize((256, 128), Image.LANCZOS)
        im.save(os.path.join(SORTIE, "motifs", "dentelle_%d.png" % (i + 1)), optimize=True)
    for n, im in etoffes().items():
        im.save(os.path.join(SORTIE, "etoffes", n + ".png"), optimize=True)
    if "--planche" in sys.argv:
        import glob
        L = sorted(glob.glob(os.path.join(SORTIE, "motifs", "*.png")))
        c = 9
        pl = Image.new("RGB", (c * 150, (len(L) + c - 1) // c * 168), (40, 40, 44))
        d = ImageDraw.Draw(pl)
        for k, f in enumerate(L):
            im = Image.open(f).convert("RGB"); nom = os.path.basename(f)[:-4]
            a = np.array(im.resize((72, 72) if im.height == 256 else (144, 36 if im.height == 64 else 72)), float) / 255
            if im.height == 256 and not nom.startswith("embleme"): a = np.tile(a, (2, 2, 1))
            elif nom.startswith("embleme"): a = np.array(im.resize((144, 144)), float) / 255
            if nom.startswith("dentelle"): a = a[:, :, :1] * np.array([1., 1, 1])
            else:
                fond = np.array([.55, .15, .13]); q = [np.array(z) for z in ([.93, .80, .42], [.95, .93, .86], [.16, .30, .42])]
                o = np.broadcast_to(fond, a.shape).copy()
                for z in range(3): o = o * (1 - a[:, :, z:z + 1]) + q[z] * a[:, :, z:z + 1]
                a = o
            pl.paste(Image.fromarray((np.clip(a, 0, 1) * 255).astype("uint8")), (k % c * 150 + 3, k // c * 168 + 3))
            d.text((k % c * 150 + 4, k // c * 168 + 150), nom, fill=(230, 230, 230))
        pl.save("/tmp/motifs.png")
