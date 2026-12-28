#!/usr/bin/env python3
"""Calques d'apparence PROVISOIRES (lot 4), en attendant ceux d'Arthy : personnages/calques/*.png, 64 x 64, disposition
Minecraft (voir generer_skins.py). Le jeu les empile (scripts/commun/apparence.gd) : on remplace un fichier par le sien,
au même nom, et il est pris tel quel (64, 128 ou 256 px).

Trois sortes de calques :
- « teintés » (corps_*, sourcils_*, cheveux_*, barbe_*, iris) : en NIVEAUX DE GRIS, la couleur est ajoutée par le jeu ;
- « en couleur » (visage_*, marque_*, sous_vetements_*, yeux, vet_*) : posés tels quels ;
- « gomme » (calvitie_*) : là où ils sont opaques, les cheveux s'effacent.
Usage : python3 outils/generer_calques.py            (n'écrase pas un calque déjà retouché : --forcer pour tout refaire)
"""
import pathlib
import random
import sys

from PIL import Image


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

SORTIE = pathlib.Path(__file__).resolve().parent.parent / "personnages" / "calques"
SORTIE.mkdir(parents=True, exist_ok=True)
MARQUE = "aleas-provisoire"
COTES = ("droite", "face", "gauche", "dos")


class C:
    def __init__(self, nom):
        self.nom = nom
        self.img = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
        self.px = self.img.load()
        self.r = random.Random(nom)

    def p(self, x, y, c, grain=0.0, a=255):
        k = 1 + self.r.uniform(-grain, grain)
        self.px[x, y] = tuple(max(0, min(255, int(v * k))) for v in c[:3]) + (a,)

    def rect(self, boite, face, x0, y0, x1, y1, c, grain=0.05, a=255):
        """rectangle [x0, x1[ x [y0, y1[ dans une face, depuis son coin haut-gauche"""
        X, Y, w, h = faces(*BOITES[boite])[face]
        for x in range(max(0, x0), min(w, x1)):
            for y in range(max(0, y0), min(h, y1)):
                self.p(X + x, Y + y, c, grain, a)

    def tour(self, boite, y0, y1, c, grain=0.05, a=255, cotes=COTES):
        for f in cotes:
            self.rect(boite, f, 0, y0, 99, y1, c, grain, a)

    def tout(self, boite, c, grain=0.05, a=255):
        for f in ("dessus", "dessous") + COTES:
            self.rect(boite, f, 0, 0, 99, 99, c, grain, a)

    def fin(self):
        f = SORTIE / f"{self.nom}.png"
        if f.exists() and "--forcer" not in sys.argv and Image.open(f).info.get("auteur") != MARQUE:
            print("gardé (retouché) :", f.name)
            return
        from PIL.PngImagePlugin import PngInfo
        m = PngInfo(); m.add_text("auteur", MARQUE)
        self.img.save(f, pnginfo=m)


G = lambda v: (v, v, v)

# ------------------------------------------------------------------ corps (gris clair, multiplié par la peau)
for sexe in "mf":
    c = C(f"corps_{sexe}")
    for b in ("tete", "corps", "bras_d", "bras_g", "jambe_d", "jambe_g"):
        c.tout(b, G(238), 0.02)
        c.tour(b, 0, 1, G(246), 0.01)
    # ombres : sous le menton, flancs, plis
    c.rect("tete", "dessous", 0, 0, 8, 8, G(205), 0.02)
    c.tour("corps", 0, 1, G(222), 0.02)
    c.rect("corps", "face", 3, 1, 5, 11, G(230), 0.02)                         # sternum
    c.rect("corps", "dos", 3, 1, 5, 11, G(226), 0.02)
    if sexe == "m":
        c.rect("corps", "face", 1, 4, 7, 5, G(222), 0.02)                      # pectoraux
        for y in (6, 8):
            c.rect("corps", "face", 2, y, 6, y + 1, G(228), 0.01)
    else:
        c.rect("corps", "face", 1, 4, 7, 5, G(224), 0.02)
        c.rect("corps", "face", 0, 6, 1, 9, G(218), 0.02); c.rect("corps", "face", 7, 6, 8, 9, G(218), 0.02)   # taille
    for b in ("bras_d", "bras_g"):
        c.tour(b, 5, 6, G(226), 0.02); c.tour(b, 11, 12, G(230), 0.02)
    for b in ("jambe_d", "jambe_g"):
        c.tour(b, 5, 7, G(228), 0.02); c.tour(b, 11, 12, G(226), 0.02)
    # visage : nez, bouche, oreilles
    c.rect("tete", "face", 3, 5, 5, 6, G(216), 0.0)
    c.rect("tete", "face", 3, 6, 5, 7, (214, 150, 142) if sexe == "m" else (226, 132, 128), 0.0)
    c.rect("tete", "face", 0, 7, 8, 8, G(228), 0.01)
    c.rect("tete", "droite", 3, 4, 5, 6, G(220), 0.0); c.rect("tete", "gauche", 3, 4, 5, 6, G(220), 0.0)
    c.fin()

# ------------------------------------------------------------------ yeux
c = C("yeux")
for x in (1, 6):
    c.rect("tete", "face", x, 4, x + 1, 5, (244, 244, 246), 0.0)
c.fin()
c = C("iris")
for x in (2, 5):
    c.rect("tete", "face", x, 4, x + 1, 5, G(235), 0.0)
c.fin()

# ------------------------------------------------------------------ visages (nuances posées sur la peau)
for n, traits in {
    1: [(2, 6, 6, 7, (120, 60, 55), 90), (3, 5, 5, 6, (90, 50, 40), 60)],                       # bouche large, nez fort
    2: [(1, 5, 2, 6, (190, 80, 70), 70), (6, 5, 7, 6, (190, 80, 70), 70)],                      # pommettes roses
    3: [(1, 5, 3, 6, (60, 40, 40), 45), (5, 5, 7, 6, (60, 40, 40), 45), (0, 6, 1, 8, (60, 40, 40), 40), (7, 6, 8, 8, (60, 40, 40), 40)],  # traits creusés
    4: [(2, 3, 6, 4, (255, 240, 225), 40), (0, 6, 2, 8, (200, 120, 105), 45), (6, 6, 8, 8, (200, 120, 105), 45)],   # joues rondes
}.items():
    c = C(f"visage_{n}")
    for x0, y0, x1, y1, col, a in traits:
        c.rect("tete", "face", x0, y0, x1, y1, col, 0.0, a)
    c.fin()

# ------------------------------------------------------------------ sourcils
for n, px in {1: [(1, 3), (2, 3), (5, 3), (6, 3)], 2: [(0, 3), (1, 3), (2, 3), (5, 3), (6, 3), (7, 3)], 3: [(2, 3), (5, 3)], 4: [(0, 3), (1, 2), (2, 3), (5, 3), (6, 2), (7, 3)]}.items():
    c = C(f"sourcils_{n}")
    for x, y in px:
        c.rect("tete", "face", x, y, x + 1, y + 1, G(150), 0.05, 230)
    c.fin()


# ------------------------------------------------------------------ cheveux
def crane(c, cote, dos, frange, boite="tete", v=200, grain=0.13, devant=8):
    """cote, dos : rangées couvertes ; frange : rangées par colonne sur le front ; devant : colonnes couvertes sur les côtés"""
    c.rect(boite, "dessus", 0, 0, 8, 8, G(v), grain)
    c.rect(boite, "dos", 0, 0, 8, dos, G(v - 12), grain)
    c.rect(boite, "droite", 0, 0, devant, cote, G(v - 6), grain)
    c.rect(boite, "gauche", 8 - devant, 0, 8, cote, G(v - 6), grain)
    for x, n in enumerate(frange):
        c.rect(boite, "face", x, 0, x + 1, n, G(v), grain)


S = {}
c = C("cheveux_1"); crane(c, 3, 5, [2, 1, 1, 1, 1, 1, 1, 2]); c.fin()                                        # courts
c = C("cheveux_2"); crane(c, 4, 5, [2, 1, 2, 1, 2, 2, 1, 2])
for _ in range(26):                                                                                          # en bataille
    x, y = c.r.randrange(8), c.r.randrange(8); c.rect("capuche", "dessus", x, y, x + 1, y + 1, G(205), 0.15)
for x in range(8):
    c.rect("capuche", "dos", x, 0, x + 1, c.r.randrange(0, 4), G(190), 0.15)
c.fin()
c = C("cheveux_3"); crane(c, 7, 8, [3, 2, 1, 0, 0, 1, 2, 3]); crane(c, 6, 7, [1, 0, 0, 0, 0, 0, 0, 1], "capuche", devant=6); c.fin()   # mi-longs
c = C("cheveux_4"); crane(c, 8, 8, [4, 2, 1, 1, 1, 1, 2, 4]); crane(c, 8, 8, [1, 1, 0, 0, 0, 0, 1, 1], "capuche", devant=6)            # longs
c.rect("veste", "dos", 1, 0, 7, 6, G(186), 0.13); c.rect("veste", "dos", 2, 6, 6, 7, G(180), 0.13); c.fin()
c = C("cheveux_5"); crane(c, 4, 5, [1, 1, 1, 1, 1, 1, 1, 1]); c.rect("capuche", "dos", 3, 2, 5, 8, G(192), 0.12)                       # queue
c.rect("capuche", "dos", 2, 2, 6, 3, (140, 70, 60), 0.05); c.rect("veste", "dos", 3, 0, 5, 6, G(188), 0.12); c.fin()
c = C("cheveux_6"); crane(c, 6, 6, [3, 2, 1, 0, 0, 1, 2, 3])                                                 # deux tresses
for x in (1, 6):
    for y in range(7):
        c.rect("veste", "face", x, y, x + 1, y + 1, G(210 if y % 2 else 165), 0.04)
    c.rect("veste", "face", x, 7, x + 1, 8, (150, 60, 50), 0.05)
c.fin()
c = C("cheveux_7"); crane(c, 7, 7, [7, 2, 2, 2, 2, 2, 2, 7], grain=0.08); crane(c, 7, 7, [0] * 8, "capuche", grain=0.08); c.fin()       # carré
c = C("cheveux_8"); crane(c, 5, 6, [3, 2, 2, 1, 2, 1, 2, 3], grain=0.22)                                     # bouclés
for f in ("dessus", "dos", "droite", "gauche"):
    for x in range(8):
        for y in range(8 if f == "dessus" else 6):
            if c.r.random() < 0.72:
                c.rect("capuche", f, x, y, x + 1, y + 1, G(c.r.choice([165, 195, 220])), 0.05)
for x in range(8):
    c.rect("capuche", "face", x, 0, x + 1, c.r.choice([1, 1, 2]), G(200), 0.12)
c.fin()
c = C("cheveux_9")                                                                                           # ras
for f, n in (("dessus", 8), ("dos", 4), ("droite", 3), ("gauche", 3)):
    c.rect("tete", f, 0, 0, 8, n, G(150), 0.1, 120)
c.rect("tete", "face", 0, 0, 8, 1, G(150), 0.1, 100); c.fin()
c = C("cheveux_10")                                                                                          # tonsure
c.rect("tete", "dos", 0, 1, 8, 5, G(185), 0.13); c.rect("tete", "droite", 0, 1, 7, 4, G(185), 0.13); c.rect("tete", "gauche", 1, 1, 8, 4, G(185), 0.13)
c.rect("tete", "dessus", 0, 0, 8, 1, G(180), 0.12); c.fin()
c = C("cheveux_11"); crane(c, 5, 5, [2, 1, 1, 1, 1, 1, 1, 2]); c.rect("capuche", "dos", 2, 0, 6, 4, G(200), 0.12)                      # chignon
c.rect("capuche", "dessus", 2, 0, 6, 3, G(205), 0.12); c.fin()
c = C("cheveux_12"); crane(c, 8, 8, [5, 3, 2, 0, 0, 2, 3, 5]); crane(c, 8, 8, [2, 1, 0, 0, 0, 0, 1, 2], "capuche", devant=7)            # très longs
c.rect("veste", "dos", 0, 0, 8, 9, G(186), 0.13); c.rect("veste", "face", 0, 0, 1, 6, G(190), 0.1); c.rect("veste", "face", 7, 0, 8, 6, G(190), 0.1); c.fin()

for n, trous in {1: [("dessus", 2, 3, 6, 6)], 2: [("dessus", 1, 1, 7, 7), ("face", 1, 0, 7, 1)], 3: [("dessus", 0, 0, 8, 8), ("face", 0, 0, 8, 2), ("dos", 0, 0, 8, 1), ("droite", 0, 0, 8, 1), ("gauche", 0, 0, 8, 1)]}.items():
    c = C(f"calvitie_{n}")
    for b in ("tete", "capuche"):
        for f, x0, y0, x1, y1 in trous:
            c.rect(b, f, x0, y0, x1, y1, G(255), 0.0)
    c.fin()

# ------------------------------------------------------------------ barbes
B = lambda c, x0, y0, x1, y1, boite="tete", f="face", v=180: c.rect(boite, f, x0, y0, x1, y1, G(v), 0.13)
c = C("barbe_1"); B(c, 2, 5, 3, 7); B(c, 5, 5, 6, 7); c.fin()                                                # moustache
c = C("barbe_2"); B(c, 2, 5, 3, 7); B(c, 5, 5, 6, 7); B(c, 3, 7, 5, 8); c.fin()                              # bouc
c = C("barbe_3")                                                                                             # de trois jours
for x0, y0, x1, y1 in ((0, 6, 2, 8), (6, 6, 8, 8), (2, 7, 6, 8)):
    c.rect("tete", "face", x0, y0, x1, y1, G(130), 0.1, 110)
c.rect("tete", "droite", 5, 5, 8, 8, G(130), 0.1, 90); c.rect("tete", "gauche", 0, 5, 3, 8, G(130), 0.1, 90); c.fin()


def pleine(c):
    B(c, 0, 5, 2, 8); B(c, 6, 5, 8, 8); B(c, 2, 5, 3, 8); B(c, 5, 5, 6, 8); B(c, 2, 7, 6, 8)
    B(c, 4, 4, 8, 8, f="droite"); B(c, 0, 4, 4, 8, f="gauche")


c = C("barbe_4"); pleine(c); c.fin()
c = C("barbe_5"); pleine(c); B(c, 0, 6, 2, 8, "capuche"); B(c, 6, 6, 8, 8, "capuche"); B(c, 2, 7, 6, 8, "capuche")                      # longue
B(c, 2, 0, 6, 3, "veste"); B(c, 3, 3, 5, 4, "veste"); c.fin()
c = C("barbe_6"); B(c, 0, 4, 1, 7); B(c, 7, 4, 8, 7); B(c, 6, 3, 8, 7, f="droite"); B(c, 0, 3, 2, 7, f="gauche"); c.fin()               # favoris

# ------------------------------------------------------------------ marques
def marque(n, px, corps=()):
    c = C(f"marque_{n}")
    for x, y, col, a in px:
        c.rect("tete", "face", x, y, x + 1, y + 1, col, 0.0, a)
    for b, f, x0, y0, x1, y1, col, a in corps:
        c.rect(b, f, x0, y0, x1, y1, col, 0.0, a)
    c.fin()


CIC, ROUX, ENC = (190, 90, 85), (150, 85, 50), (40, 70, 95)
marque(1, [(6, 5, CIC, 190), (6, 6, CIC, 190), (5, 7, CIC, 170)])                                            # cicatrice à la joue
marque(2, [(2, 2, CIC, 180), (2, 3, CIC, 200), (2, 5, CIC, 200), (2, 6, CIC, 170)])                           # cicatrice à l'œil
marque(3, [(1, 5, ROUX, 110), (2, 5, ROUX, 90), (5, 5, ROUX, 90), (6, 5, ROUX, 110), (3, 4, ROUX, 70), (4, 4, ROUX, 70)])   # taches de rousseur
marque(4, [(0, 4, ENC, 190), (0, 5, ENC, 190), (0, 6, ENC, 170), (1, 6, ENC, 170), (7, 4, ENC, 190), (7, 5, ENC, 190)])      # tatouage au visage
marque(5, [], [("bras_d", f, 0, y, 4, y + 1, ENC, 190) for f in COTES for y in (3, 5)] + [("bras_d", "face", 1, 6, 3, 9, ENC, 180)])          # tatouage au bras
marque(6, [(5, 3, (170, 90, 80), 130), (6, 3, (170, 90, 80), 150), (6, 5, (170, 90, 80), 150), (7, 4, (170, 90, 80), 150), (7, 5, (170, 90, 80), 140), (7, 6, (170, 90, 80), 120)])   # brûlure
marque(7, [(5, 6, (70, 40, 30), 220)])                                                                       # grain de beauté

# ------------------------------------------------------------------ sous-vêtements
LIN = (176, 172, 160)
for sexe in "mf":
    c = C(f"sous_vetements_{sexe}")
    c.tour("corps", 10, 12, LIN)
    for b in ("jambe_d", "jambe_g"):
        n = 3 if sexe == "m" else 2
        c.tour(b, 0, n, LIN)
        c.tour(b, n - 1, n, tuple(int(v * 0.84) for v in LIN))
    if sexe == "f":
        c.tour("corps", 2, 5, LIN)
        c.rect("corps", "face", 1, 0, 2, 2, LIN); c.rect("corps", "face", 6, 0, 7, 2, LIN); c.rect("corps", "dos", 1, 0, 2, 2, LIN); c.rect("corps", "dos", 6, 0, 7, 2, LIN)
    c.fin()


# ------------------------------------------------------------------ vêtements (un fichier par objet : vet_<objet en minuscules>)
def haut(c, col, manches, jupe=0, grain=0.06):
    c.tout("corps", col, grain)
    for b in ("bras_d", "bras_g"):
        c.rect(b, "dessus", 0, 0, 4, 4, col, grain); c.tour(b, 0, manches, col, grain)
        c.tour(b, manches - 1, manches, tuple(int(v * 0.8) for v in col), grain)
    if jupe:
        for b in ("jambe_d", "jambe_g"):
            c.tour(b, 0, jupe, col, grain); c.tour(b, jupe - 1, jupe, tuple(int(v * 0.78) for v in col), grain)


ECRU, BRUN, CUIR = (186, 170, 132), (104, 82, 60), (112, 72, 42)
c = C("vet_item_vet_tuniquetoile"); haut(c, ECRU, 8, 4)
for y, x0, x1 in ((0, 2, 6), (1, 3, 5)):
    c.rect("corps", "face", x0, y, x1, y + 1, (150, 132, 98), 0.03)
c.tour("corps", 9, 10, (128, 104, 70), 0.05); c.fin()
c = C("vet_item_vet_tuniqueveilleur"); haut(c, (52, 60, 92), 11, 5)
c.rect("corps", "face", 3, 0, 5, 12, (170, 176, 196), 0.04); c.tour("corps", 10, 11, (170, 176, 196), 0.04)
for b in ("bras_d", "bras_g"):
    c.tour(b, 9, 10, (170, 176, 196), 0.04)
c.fin()
c = C("vet_item_arm_gambison"); haut(c, (150, 136, 108), 11, 5)
for f in ("face", "dos"):
    for x in range(1, 8, 2):
        c.rect("corps", f, x, 0, x + 1, 12, (116, 102, 78), 0.04)
for b in ("bras_d", "bras_g"):
    for y in range(2, 11, 3):
        c.tour(b, y, y + 1, (116, 102, 78), 0.04)
c.rect("veste", "face", 0, 0, 8, 1, (92, 66, 44), 0.05); c.rect("veste", "dos", 0, 0, 8, 1, (92, 66, 44), 0.05); c.fin()
c = C("vet_item_vet_braies")
for b in ("jambe_d", "jambe_g"):
    c.tout(b, BRUN); c.tour(b, 10, 12, (0, 0, 0), 0, 0)
    c.tour(b, 7, 8, (150, 126, 90), 0.05); c.tour(b, 9, 10, (150, 126, 90), 0.05)
    c.rect(b, "dessous", 0, 0, 4, 4, (0, 0, 0), 0, 0)
c.tour("corps", 10, 12, BRUN); c.fin()
c = C("vet_item_vet_sabots")
for b in ("jambe_d", "jambe_g"):
    c.tour(b, 10, 12, (170, 128, 78), 0.08); c.rect(b, "dessous", 0, 0, 4, 4, (140, 100, 60), 0.08); c.tour(b, 9, 10, (196, 156, 100), 0.06)
c.fin()
c = C("vet_item_vet_chaperon")
ROUGE = (128, 52, 44)
for f in ("dessus", "droite", "gauche", "dos"):
    c.rect("capuche", f, 0, 0, 8, 8, ROUGE, 0.08)
c.rect("capuche", "face", 0, 0, 8, 1, ROUGE, 0.08); c.rect("capuche", "face", 0, 1, 1, 8, ROUGE, 0.08); c.rect("capuche", "face", 7, 1, 8, 8, ROUGE, 0.08)
c.rect("capuche", "face", 1, 7, 7, 8, (108, 42, 36), 0.06)
c.tour("veste", 0, 3, ROUGE, 0.08); c.rect("veste", "dessus", 0, 0, 8, 4, ROUGE, 0.08); c.tour("veste", 2, 3, (170, 130, 70), 0.05); c.fin()
c = C("vet_item_out_ceinture")
c.tour("corps", 9, 11, CUIR, 0.08); c.rect("corps", "face", 3, 9, 5, 11, (190, 164, 90), 0.05)
c.rect("veste", "droite", 1, 9, 3, 12, (96, 60, 36), 0.08); c.rect("veste", "gauche", 1, 9, 3, 11, (140, 110, 70), 0.08); c.fin()
print(len(list(SORTIE.glob("*.png"))), "calques dans", SORTIE)
