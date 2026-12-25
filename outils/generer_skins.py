#!/usr/bin/env python3
"""Skins provisoires (originales) au format 64 x 64 « type Minecraft », en attendant celles d'Arthy.

Disposition standard (x, y = coin haut-gauche de la boîte dépliée) :
  tête (0,0) 8x8x8 · corps (16,16) 8x12x4 · bras droit (40,16) · jambe droite (0,16)
  bras gauche (32,48) · jambe gauche (16,48) · calques : capuche (32,0), veste (16,32)
Chaque boîte dépliée : dessus, dessous, puis droite / face / gauche / dos.
"""
import pathlib
import random

from PIL import Image

SORTIE = pathlib.Path(__file__).resolve().parent.parent / "personnages" / "skins"
SORTIE.mkdir(parents=True, exist_ok=True)


def faces(u, v, w, h, d):
    return {
        "dessus": (u + d, v, w, d), "dessous": (u + d + w, v, w, d),
        "droite": (u, v + d, d, h), "face": (u + d, v + d, w, h),
        "gauche": (u + d + w, v + d, d, h), "dos": (u + d + w + d, v + d, w, h),
    }


BOITES = {
    "tete": (0, 0, 8, 8, 8), "capuche": (32, 0, 8, 8, 8),
    "corps": (16, 16, 8, 12, 4), "veste": (16, 32, 8, 12, 4),
    "bras_d": (40, 16, 4, 12, 4), "bras_g": (32, 48, 4, 12, 4),
    "jambe_d": (0, 16, 4, 12, 4), "jambe_g": (16, 48, 4, 12, 4),
}


def teinte(c, k):
    return tuple(max(0, min(255, int(x * k))) for x in c[:3]) + (255,)


class Peintre:
    def __init__(self, graine):
        self.img = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
        self.px = self.img.load()
        self.r = random.Random(graine)

    def rect(self, x, y, w, h, c, grain=0.08):
        for i in range(x, x + w):
            for j in range(y, y + h):
                self.px[i, j] = teinte(c, 1 + self.r.uniform(-grain, grain))

    def boite(self, nom, c, grain=0.08):
        for f in faces(*BOITES[nom]).values():
            self.rect(*f, c, grain)

    def bande(self, nom, y0, y1, c, grain=0.06, faces_=("droite", "face", "gauche", "dos")):
        """Peint les rangées y0..y1 (en pixels depuis le haut des faces latérales)."""
        fs = faces(*BOITES[nom])
        for f in faces_:
            x, y, w, h = fs[f]
            self.rect(x, y + y0, w, min(y1, h) - y0, c, grain)


def personnage(nom, peau, cheveux, tunique, pantalon, bottes, ceinture=(70, 50, 30), capuche=None,
               barbe=None, tablier=None, longs=False, graine=0):
    p = Peintre(graine)
    # tête
    p.boite("tete", peau, 0.04)
    p.rect(*faces(*BOITES["tete"])["dessus"], cheveux)
    p.bande("tete", 0, 2 if not longs else 3, cheveux, faces_=("droite", "face", "gauche"))
    p.bande("tete", 0, 6 if not longs else 8, cheveux, faces_=("dos",))
    if longs:
        p.bande("tete", 0, 7, cheveux, faces_=("droite", "gauche"))
    fx, fy = 8, 8  # face de la tête
    for ex in (fx + 2, fx + 5):
        p.px[ex, fy + 4] = (245, 245, 240, 255)
        p.px[ex + 1, fy + 4] = (40, 50, 70, 255)
    p.px[fx + 3, fy + 6] = teinte(peau, 0.8)
    p.px[fx + 4, fy + 6] = teinte(peau, 0.8)
    if barbe:
        p.rect(fx + 1, fy + 6, 6, 2, barbe, 0.1)
        p.rect(fx, fy + 5, 1, 3, barbe, 0.1)
        p.rect(fx + 7, fy + 5, 1, 3, barbe, 0.1)
    # corps, bras, jambes
    p.boite("corps", tunique)
    p.bande("corps", 8, 9, ceinture)
    p.boite("bras_d", tunique)
    p.boite("bras_g", tunique)
    p.bande("bras_d", 9, 12, peau, 0.04)
    p.bande("bras_g", 9, 12, peau, 0.04)
    for b in ("bras_d", "bras_g"):
        p.rect(*faces(*BOITES[b])["dessous"], peau, 0.04)
    p.boite("jambe_d", pantalon)
    p.boite("jambe_g", pantalon)
    p.bande("jambe_d", 9, 12, bottes)
    p.bande("jambe_g", 9, 12, bottes)
    for j in ("jambe_d", "jambe_g"):
        p.rect(*faces(*BOITES[j])["dessous"], teinte(bottes, 0.7))
    # col en V
    cx, cy = 20, 20
    p.px[cx + 3, cy] = teinte(peau, 1)
    p.px[cx + 4, cy] = teinte(peau, 1)
    p.px[cx + 3, cy + 1] = teinte(peau, 0.95)
    p.px[cx + 4, cy + 1] = teinte(peau, 0.95)
    if tablier:
        fx_, fy_, _, _ = faces(*BOITES["corps"])["face"]
        p.rect(fx_ + 1, fy_ + 6, 6, 6, tablier)
    if capuche:
        p.boite("capuche", capuche, 0.1)
        fx_, fy_, w, h = faces(*BOITES["capuche"])["face"]
        for i in range(fx_ + 1, fx_ + 7):
            for j in range(fy_ + 2, fy_ + 8):
                p.px[i, j] = (0, 0, 0, 0)      # ouverture du visage
        x0, y0, w0, h0 = faces(*BOITES["capuche"])["dessous"]
        for i in range(x0, x0 + w0):
            for j in range(y0, y0 + h0):
                p.px[i, j] = (0, 0, 0, 0)
    p.img.save(SORTIE / f"{nom}.png")


personnage("voyageur", (224, 180, 150), (90, 60, 35), (150, 140, 110), (95, 80, 60), (60, 42, 28), barbe=(90, 60, 35), graine=1)
personnage("voyageuse", (236, 196, 170), (150, 70, 40), (130, 150, 120), (110, 90, 70), (70, 50, 35), longs=True, graine=2)
personnage("robot_0", (200, 150, 115), (40, 30, 25), (120, 60, 40), (70, 70, 60), (50, 35, 25), barbe=(40, 30, 25), graine=3)   # bûcheron
personnage("robot_1", (236, 200, 175), (200, 170, 100), (90, 110, 70), (100, 85, 60), (70, 50, 30), longs=True,
           tablier=(200, 190, 160), graine=4)                                                                                 # herboriste
personnage("robot_2", (170, 120, 90), (20, 20, 20), (70, 90, 120), (80, 80, 90), (45, 40, 35), graine=5)                      # pêcheur
personnage("robot_3", (230, 190, 160), (60, 40, 30), (150, 110, 140), (90, 70, 80), (70, 50, 40), longs=True, graine=6)       # tisserande
personnage("veilleur", (190, 190, 200), (200, 200, 210), (40, 40, 60), (35, 35, 50), (25, 25, 35), capuche=(30, 30, 48),
           barbe=(210, 210, 220), graine=7)


def soldat(nom, peau, cheveux, tabard, graine, longs=False, barbe=None):
    """Garde de la capitale : cotte de mailles, tabard aux couleurs de la ville, casque (calque de la capuche)."""
    maille = (150, 152, 158)
    personnage(nom, peau, cheveux, maille, (80, 80, 86), (50, 42, 36), ceinture=(60, 40, 25), barbe=barbe, longs=longs, graine=graine)
    from PIL import Image as _I
    img = _I.open(SORTIE / f"{nom}.png")
    p = Peintre(graine + 100)
    p.img, p.px = img, img.load()
    # maille : un pixel sur deux plus sombre
    for b in ("corps", "bras_d", "bras_g"):
        for f in ("droite", "face", "gauche", "dos"):
            x, y, w, h = faces(*BOITES[b])[f]
            for i in range(x, x + w):
                for j in range(y, y + (h if b == "corps" else 9)):
                    if (i + j) % 2 == 0:
                        p.px[i, j] = teinte(maille, 0.78)
    # tabard sur la face et le dos, avec une tour blanche au milieu
    for f in ("face", "dos"):
        x, y, w, h = faces(*BOITES["corps"])[f]
        p.rect(x + 1, y, w - 2, h, tabard, 0.05)
        for (dx, dy) in ((3, 3), (4, 3), (2, 4), (3, 4), (4, 4), (5, 4), (3, 5), (4, 5), (3, 6), (4, 6), (2, 7), (5, 7), (3, 7), (4, 7)):
            p.px[x + dx, y + dy] = (235, 230, 215, 255)
    x, y, w, h = faces(*BOITES["corps"])["face"]
    p.rect(x + 1, y + 8, w - 2, 1, (60, 40, 25))
    # casque d'acier (calque) : calotte et nasal, visage libre
    casque = (120, 124, 132)
    for f, (x, y, w, h) in faces(*BOITES["capuche"]).items():
        if f in ("dessus",):
            p.rect(x, y, w, h, casque, 0.06)
        elif f == "dessous":
            continue
        else:
            p.rect(x, y, w, 3, casque, 0.06)
            if f == "dos":
                p.rect(x, y + 3, w, 3, teinte(casque, 0.9), 0.06)
    x, y, w, h = faces(*BOITES["capuche"])["face"]
    p.rect(x + 3, y + 3, 2, 2, teinte(casque, 0.85))
    img.save(SORTIE / f"{nom}.png")


soldat("garde", (220, 175, 145), (70, 50, 35), (150, 35, 40), 11, barbe=(70, 50, 35))
soldat("garde_f", (235, 195, 168), (120, 70, 40), (150, 35, 40), 12, longs=True)
personnage("bandit", (205, 160, 125), (30, 25, 20), (70, 58, 45), (55, 50, 42), (35, 28, 22), ceinture=(30, 22, 15),
           capuche=(48, 42, 36), barbe=(30, 25, 20), graine=13)
personnage("bandit_2", (225, 185, 155), (90, 40, 25), (85, 70, 50), (60, 55, 48), (40, 32, 25), ceinture=(30, 22, 15),
           capuche=(70, 30, 28), longs=True, graine=14)
for b in ("bandit", "bandit_2"):
    img = Image.open(SORTIE / f"{b}.png")
    px = img.load()
    x, y, w, h = faces(*BOITES["tete"])["face"]
    for i in range(x, x + w):
        for j in (y + 5, y + 6, y + 7):
            px[i, j] = (35, 32, 30, 255)          # foulard sur le bas du visage
    img.save(SORTIE / f"{b}.png")
print("skins :", sorted(f.name for f in SORTIE.glob("*.png")))
