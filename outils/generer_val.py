#!/usr/bin/env python3
"""La carte « val » (lots 5 et 6 du 29/12) : 1 km de côté, une ville neuve sur ses rues, des grottes à minerais.

Tout part d'ici : relief, sol, rues, maisons, parcelles, grottes, filons, faune, places des PNJ.
Sorties :
  monde/val_hauteurs.gz, val_controle.gz, val_couleur.gz   relief et sol (Terrain3D), compressés
  monde/val.json                                           points utiles et ressources récoltables
  monde/val_lieux.json                                     ce qui dépend de la carte dans les données du jeu (ville,
                                                           parcelles, faune, grottes, PNJ) : Donnees.charger_carte
  outils/apercu_val.png, outils/apercu_ville.png           images de contrôle

Repère : x vers l'est, z vers le sud, en mètres. Lancer : python3 outils/generer_val.py
Pour changer la ville : RUES, PLACE et ORDRE ci-dessous.
"""
import gzip, json, math, os, random, sys
import numpy as np
from scipy.ndimage import gaussian_filter
from shapely.geometry import LineString, Point, Polygon, box
from shapely.ops import unary_union
from shapely import affinity

RACINE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
lire = lambda f: json.load(open(os.path.join(RACINE, f), encoding="utf-8"))
T = 1024
EAU = 2.0
GRAINE = 2912
rnd = random.Random(GRAINE)
rng = np.random.default_rng(GRAINE)

# ================================================================ la ville : le dessin
C = (430.0, 520.0)               # centre
R, COTES, EP = 62.0, 12, 2.4     # enceinte : rayon, côtés, épaisseur du mur
SOL_VILLE = 9.0                  # la ville est sur une terrasse
CASE = 2.0
v = lambda x, z: (C[0] + x, C[1] + z)
# rues : (nom, largeur, points autour du centre). La grande rue va d'une porte à l'autre par la place.
RUES = [
    ("Grande Rue, vers le pont", 6.0, [(66, 0), (46, 0), (30, -4), (14, -1)]),
    ("Grande Rue, vers la mine", 6.0, [(-14, 2), (-30, 5), (-46, 0), (-66, 0)]),
    ("Rue Haute", 4.6, [(40, -1.5), (38, -17), (24, -33), (2, -39), (-21, -32), (-37, -17), (-38, 2.5)]),
    ("Rue Basse", 4.6, [(40, -1.5), (40, 14), (27, 30), (6, 38), (-15, 36), (-33, 25), (-38, 2.5)]),
    ("Ruelle du Clocher", 3.2, [(-4, -13), (-6, -26), (-4, -37)]),
    ("Ruelle des Potiers", 3.2, [(4, 14), (7, 25), (5, 37)]),
]
PLACE = [(-16, -10), (-6, -15), (9, -14), (17, -6), (17, 7), (8, 15), (-8, 16), (-17, 9)]


def pol(a, r, c=C):
    return (c[0] + math.cos(a) * r, c[1] + math.sin(a) * r)


RAD = math.radians
SOMMETS = [pol(RAD(-15 + 360 * k / COTES), R) for k in range(COTES)]      # côté 0 : porte est ; côté 6 : porte ouest
APO = R * math.cos(RAD(15))

# ================================================================ bruit
def bruit(taille, cellules, graine, periodique=False):
    r = np.random.default_rng(graine)
    n = cellules + (0 if periodique else 1)
    g = r.random((n, n))
    t = np.arange(taille) * cellules / taille
    i0 = np.floor(t).astype(int)
    f = t - i0
    f = f * f * (3 - 2 * f)
    i1 = (i0 + 1) % n if periodique else np.minimum(i0 + 1, n - 1)
    fx, fy = f[None, :], f[:, None]
    return (g[np.ix_(i0, i0)] * (1 - fx) + g[np.ix_(i0, i1)] * fx) * (1 - fy) + (g[np.ix_(i1, i0)] * (1 - fx) + g[np.ix_(i1, i1)] * fx) * fy


def fbm(taille, base, octaves, graine, periodique=False):
    t, amp, s = np.zeros((taille, taille)), 1.0, 0.0
    for o in range(octaves):
        t += amp * bruit(taille, base * 2 ** o, graine + o * 101, periodique)
        s += amp
        amp *= 0.5
    return t / s


def doux(t):
    t = np.clip(t, 0, 1)
    return t * t * (3 - 2 * t)


# ================================================================ relief
z, x = np.mgrid[0:T, 0:T].astype(float)


def riviere(zz):
    return 588 + 50 * np.sin((zz - 560) / 150.0) + 17 * np.sin(zz / 47.0 + 0.9)


rx = riviere(z)
d = np.abs(x - rx)
est = x > rx
relief, detail = fbm(T, 6, 6, GRAINE), fbm(T, 64, 3, GRAINE + 7)
h = 4.2 + 1.6 * (relief - 0.5) + 0.4 * (detail - 0.5) + doux((d - 14) / 90) * 2.6
# à l'ouest les Monts de Fer, au nord le Pic d'Argent, à l'est des terrasses puis les Falaises Vertes
ouest_ = np.clip((d - 165) / 330, 0, None) ** 1.45 * 62 * (0.45 + 1.0 * relief)
h += np.where(est, 0, ouest_)
h += np.where(est, np.clip((d - 90) / 330, 0, None) ** 1.2 * 24 * (0.6 + 0.8 * relief), 0)
falaise = x - (888 + 120 * (fbm(T, 5, 3, GRAINE + 31) - 0.5) + 16 * np.sin(z / 60))
force = 0.25 + 0.75 * doux((fbm(T, 6, 2, GRAINE + 37) - 0.36) * 6)
h += (doux(falaise / 7) * 17 + doux((falaise - 34 - 40 * (relief - 0.5)) / 8) * 15) * force + np.clip(falaise, 0, None) * 0.12
nord = np.clip(1 - z / 300, 0, 1) ** 1.6 * 46 * (0.45 + 1.1 * fbm(T, 5, 5, GRAINE + 53)) * doux((d - 26) / 110)
h += nord
pic = np.clip(1 - np.hypot((x - 210) / 170, (z - 110) / 130), 0, 1)
h += pic ** 1.25 * 88 * (0.7 + 0.6 * relief)
sud_o = np.clip(1 - np.hypot((x - 90) / 210, (z - 900) / 190), 0, 1)
h += sud_o ** 1.3 * 46 * (0.6 + 0.8 * relief)
h += (detail - 0.5) * 2.2 * doux((h - 14) / 20)
# lit de la rivière, berges, lac
larg = 6.5 + 2.2 * np.sin(z / 41.0)
lit = np.clip(1 - d / larg, 0, 1)
h = h * (1 - doux(lit * 1.6)) + (0.3 + 0.7 * (1 - lit)) * doux(lit * 1.6)
berge = np.clip(1 - (d - larg) / 7.0, 0, 1) * (d >= larg)
h = np.minimum(h, np.where(berge > 0, 2.1 + (1 - berge) * 2.2, 1e9))
lac = doux(np.clip(1 - np.hypot((x - 585 + 30 * np.sin(z / 37)) / 104, (z - 905) / 58), 0, 1) * 2.4)
h = h * (1 - lac) + 0.2 * lac
mare = doux(np.clip(1 - np.hypot((x - 742) / 26, (z - 706) / 17), 0, 1) * 2.0)
h = h * (1 - mare) + 0.9 * mare
GUES = [{"x": float(riviere(zg)), "z": float(zg)} for zg in (268.0, 772.0)]
for g in GUES:
    k = np.clip(1 - np.hypot(x - g["x"], z - g["z"]) / 10.0, 0, 1)
    h = np.where(k > 0, np.maximum(h, 1.35 * np.clip(k * 2, 0, 1) + h * (1 - np.clip(k * 2, 0, 1))), h)
bord = np.minimum.reduce([x, z, T - 1 - x, T - 1 - z])
h += np.clip(1 - bord / 34.0, 0, 1) ** 2 * 40


def aplanir(cx, cz, r, y, fondu=22.0):
    global h
    k = doux(1 - (np.hypot(x - cx, z - cz) - r) / fondu)
    h = h * (1 - k) + y * k


aplanir(C[0], C[1], R + 9, SOL_VILLE, 34)
PONT_Z = 522.0
PX = float(riviere(PONT_Z))
PONT = {"nom": "Pont de la Ville", "x": round(PX, 2), "z": PONT_Z, "long": 27.0, "larg": 5.4, "y0": 4.9, "fleche": 1.1}
for sg in (-1, 1):
    aplanir(PX + sg * (PONT["long"] / 2 + 2.5), PONT_Z, 5.0, PONT["y0"], 12)
k = lit > 0                                         # sous le pont, l'eau reste
h = np.where((np.abs(z - PONT_Z) < 7) & (d < larg + 2.5), np.minimum(h, 0.6 + np.clip((d - larg + 2) / 4.5, 0, 1) * 3.4), h)
CIMETIERE = (384.0, 628.0)
aplanir(*CIMETIERE, 11, float(h[int(CIMETIERE[1]), int(CIMETIERE[0])]), 14)

# ================================================================ grottes
# bouche (x, z), direction d'entrée en degrés (0 = est, 90 = sud), galeries et salles autour de la bouche (avance, écart, rayon)
GROTTES = [
    {"nom": "Mine des Monts de Fer", "x": 236.0, "z": 470.0, "dir": 180, "minerais": {"filon_fer": 9, "filon_charbon": 3, "filon_cuivre": 2},
     "salles": [(15, 2, 6.5), (30, -7, 8.5), (27, 13, 6.0), (47, -2, 7.5)], "galeries": [(0, 1), (0, 2), (1, 3), (2, 3)]},
    {"nom": "Trou aux Cuivres", "x": 902.0, "z": 452.0, "dir": 0, "minerais": {"filon_cuivre": 8, "filon_etain": 5},
     "salles": [(14, -1, 6.0), (27, 8, 7.0), (30, -9, 6.5)], "galeries": [(0, 1), (0, 2)]},
    {"nom": "Grotte aux Étains", "x": 908.0, "z": 742.0, "dir": 0, "minerais": {"filon_etain": 8, "filon_cuivre": 3},
     "salles": [(13, 2, 5.5), (26, -4, 7.5), (41, 3, 6.0)], "galeries": [(0, 1), (1, 2)]},
    {"nom": "Caverne du Pic d'Argent", "x": 292.0, "z": 196.0, "dir": 225, "minerais": {"filon_argent": 6, "filon_or": 3, "filon_fer": 3, "filon_charbon": 2},
     "salles": [(16, 0, 7.0), (33, 9, 8.0), (36, -10, 6.5), (55, 2, 9.0)], "galeries": [(0, 1), (0, 2), (1, 3), (2, 3)]},
]
for g in GROTTES:
    a = RAD(g["dir"])
    u = np.array([math.cos(a), math.sin(a)])
    n = np.array([-u[1], u[0]])
    m = np.array([g["x"], g["z"]])
    s, t = (x - m[0]) * u[0] + (z - m[1]) * u[1], (x - m[0]) * n[0] + (z - m[1]) * n[1]
    y = float(np.median(h[(s > -7) & (s < -2) & (np.abs(t) < 5)]))
    y = max(y, EAU + 1.5)
    g["y1"] = round(y, 2)
    k = doux(1 - np.maximum(np.abs(t) - 5, 0) / 9) * doux(1 - np.maximum(np.abs(s + 5) - 6, 0) / 9)      # replat devant la bouche
    h = np.where(s < 1.0, h * (1 - k) + y * k, h)
    butte = doux(1 - np.maximum(np.abs(t) - 9, 0) / 10) * doux(1 - np.maximum(s - 26, 0) / 22)
    h = np.where(s >= 1.0, np.maximum(h, (y + 7.5 + np.minimum(s, 24) * 0.32 + 1.2 * detail) * butte + h * (1 - butte)), h)

h = np.maximum(h, 0.2)
h = gaussian_filter(h, 0.8)
h = np.round(h * 256) / 256                          # au 256e de mètre : se compresse mieux
h = h.astype(np.float32)
gz_, gx_ = np.gradient(h)
pente = np.degrees(np.arctan(np.hypot(gx_, gz_)))


def alt(px, pz):
    fx, fz = min(max(px, 0), T - 1.001), min(max(pz, 0), T - 1.001)
    ix, iz = int(fx), int(fz)
    tx, tz = fx - ix, fz - iz
    a = h[iz, ix] + (h[iz, ix + 1] - h[iz, ix]) * tx
    b = h[iz + 1, ix] + (h[iz + 1, ix + 1] - h[iz + 1, ix]) * tx
    return float(a + (b - a) * tz)


for g in GROTTES:
    g["y1"] = round(alt(g["x"] - math.cos(RAD(g["dir"])) * 0.5, g["z"] - math.sin(RAD(g["dir"])) * 0.5), 2)
    g["y0"] = round(g["y1"] - 1.8, 2)

# ================================================================ rues et chemins
porte_e, porte_o = pol(0, APO), pol(math.pi, APO)
CHEMINS = [
    ("Route du Pont", 5.0, [pol(0, R + 3), (516, 521), (PX - 15, PONT_Z), (PX + 15, PONT_Z), (640, 516), (716, 492), (800, 474), (896, 452)]),
    ("Route de la Mine", 4.4, [pol(math.pi, R + 3), (346, 517), (300, 492), (244, 470)]),
    ("Chemin du Pic", 3.0, [(346, 517), (338, 440), (352, 350), (330, 262), (298, 202)]),
    ("Chemin du Lac", 3.0, [(516, 521), (528, 610), (560, 700), (GUES[1]["x"] - 14, 772), (GUES[1]["x"] + 14, 772), (660, 780), (640, 838)]),
    ("Chemin des Fermes", 3.4, [(640, 516), (664, 590), (690, 660), (660, 780)]),
    ("Chemin des Étains", 3.0, [(690, 660), (770, 716), (840, 748), (902, 742)]),
    ("Chemin du Nord", 3.0, [(640, 516), (648, 420), (668, 330), (GUES[0]["x"] + 14, 268), (GUES[0]["x"] - 14, 268), (480, 300), (352, 350)]),
    ("Chemin du Cimetière", 2.6, [(346, 517), (350, 580), (CIMETIERE[0] - 5, CIMETIERE[1] - 9)]),
]


def lisser(points, pas=3.0):
    """Une ligne brisée arrondie (Catmull-Rom), un point tous les `pas` mètres environ."""
    p = [points[0]] + list(points) + [points[-1]]
    res = []
    for k in range(1, len(p) - 2):
        p0, p1, p2, p3 = p[k - 1], p[k], p[k + 1], p[k + 2]
        n = max(1, int(math.dist(p1, p2) / pas))
        for i in range(n):
            t = i / n
            res.append(tuple(0.5 * (2 * p1[a] + (p2[a] - p0[a]) * t + (2 * p0[a] - 5 * p1[a] + 4 * p2[a] - p3[a]) * t * t
                                    + (3 * p1[a] - p0[a] - 3 * p2[a] + p3[a]) * t ** 3) for a in (0, 1)))
    res.append(tuple(points[-1]))
    return res


def arrondir(points, r=2.6):
    """Une rue garde ses bouts droits (les maisons s'y alignent) ; seuls ses angles sont arrondis."""
    res = [tuple(points[0])]
    for k in range(1, len(points) - 1):
        a, b, c = map(np.array, points[k - 1:k + 2])
        ra, rc = min(r, np.linalg.norm(a - b) / 2), min(r, np.linalg.norm(c - b) / 2)
        p, q = b + (a - b) / np.linalg.norm(a - b) * ra, b + (c - b) / np.linalg.norm(c - b) * rc
        for t in (0, 0.25, 0.5, 0.75, 1):
            res.append(tuple(float(e) for e in p * (1 - t) ** 2 + 2 * b * t * (1 - t) + q * t * t))
    return res + [tuple(points[-1])]


rues = [(nom, l, arrondir([v(*q) for q in pts])) for nom, l, pts in RUES]
chemins = [(nom, l, lisser(pts, 6.0)) for nom, l, pts in CHEMINS]
place = Polygon([v(*q) for q in PLACE])
sol_rues = unary_union([place] + [LineString(p).buffer(l / 2, cap_style=2) for _, l, p in rues])
FACADES = [(nom, l, [v(*q) for q in pts]) for nom, l, pts in RUES]          # les bouts droits, où s'alignent les maisons

# ================================================================ remparts : escaliers le long du mur, tours, portes
sommet = round(max(alt(*pol(RAD(a), R)) for a in range(360)) + 5.0, 2)
LONG_R, LARG_R = 9.6, 1.8
rampes = []
for (cote, sens) in ((1, 1), (4, -1), (7, 1), (10, -1)):              # quatre escaliers, près des portes
    a = RAD(30 * cote)                                                 # normale du côté
    nx, nz = math.cos(a), math.sin(a)
    tx, tz = -nz * sens, nx * sens
    face = APO - EP / 2
    dist = face - LARG_R / 2 - 0.02
    centre = (C[0] + nx * dist - tx * 2.4, C[1] + nz * dist - tz * 2.4)
    haut = (centre[0] + tx * LONG_R / 2, centre[1] + tz * LONG_R / 2)
    pal = []
    for (lu, ln) in ((-0.3, -LARG_R / 2), (2.6, -LARG_R / 2), (2.6, LARG_R / 2 + 0.9), (-0.3, LARG_R / 2 + 0.9)):
        pal.append([round(haut[0] + tx * lu + nx * ln, 3), round(haut[1] + tz * lu + nz * ln, 3)])
    bas = (centre[0] - tx * LONG_R / 2, centre[1] - tz * LONG_R / 2)
    rampes.append({"centre": [round(centre[0], 3), round(centre[1], 3)], "axe": [round(tx, 5), round(tz, 5)], "long": LONG_R, "larg": LARG_R,
                   "y0": round(alt(*bas), 3), "palier": pal})
interieur = Polygon([pol(RAD(-15 + 30 * k), (APO - EP / 2 - 1.4) / math.cos(RAD(15))) for k in range(COTES)])
gene_rampes = unary_union([Polygon(r["palier"]).buffer(1.6) for r in rampes] + [
    LineString([(r["centre"][0] - r["axe"][0] * (LONG_R / 2 + 2.5), r["centre"][1] - r["axe"][1] * (LONG_R / 2 + 2.5)),
                (r["centre"][0] + r["axe"][0] * LONG_R / 2, r["centre"][1] + r["axe"][1] * LONG_R / 2)]).buffer(LARG_R / 2 + 1.4) for r in rampes])

# quatre ruelles montent aux escaliers du rempart, à travers les rangées de maisons
MONTEES = ["Montée du Guet", "Montée des Tisserands", "Montée du Couchant", "Montée de l'Aubier"]
for nom, r in zip(MONTEES, rampes):
    pied = Point(r["centre"][0] - r["axe"][0] * (LONG_R / 2 + 1.6), r["centre"][1] - r["axe"][1] * (LONG_R / 2 + 1.6))
    rue = min((q for q in rues if q[0] in ("Rue Haute", "Rue Basse")), key=lambda q: LineString(q[2]).distance(pied))
    ligne = LineString(rue[2])
    q = ligne.interpolate(ligne.project(pied))
    rues.append((nom, 2.6, [(q.x, q.y), (pied.x, pied.y)]))
sol_rues = unary_union([sol_rues] + [LineString(p).buffer(l / 2, cap_style=1) for _, l, p in rues[len(RUES):]])

# ================================================================ maisons : en rangées mitoyennes, façade sur la rue
plans = lire("donnees/construction.json")["plans"]
clocher = {"type": "clocher", "x": C[0] + 4.4, "z": C[1] - 21.0, "angle": 0.0, "cote": 4.6, "haut": 15.0}
puits = {"type": "puits", "x": C[0] - 8.5, "z": C[1] + 7.5}
monuments = [clocher, puits]


def emprise(cx, cz, ang, w, dd, marge=0.0):
    """Rectangle d'un bâtiment : la façade (côté sud du plan, +z) regarde la direction ang (atan2(fx, fz))."""
    b = box(-w * CASE / 2 - marge, -dd * CASE / 2 - marge, w * CASE / 2 + marge, dd * CASE / 2 + marge)
    return affinity.translate(affinity.rotate(b, -math.degrees(ang), origin=(0, 0)), cx, cz)


poses, formes = [], []
occupe = [Point(clocher["x"], clocher["z"]).buffer(2.45, cap_style=3), gene_rampes, Point(*C).buffer(3)]


EPAISSEUR = {"clayonnage": 0.16, "bois": 0.2, "pierre_taille": 0.45, "pierre": 0.4, "colombage": 0.22, "brique": 0.3, "rondins": 0.32}      # comme FormesBatiments
SEUL = {"rue_grange"}                      # les rondins dépassent aux angles : jamais collée


def murs_de(plan):
    """Épaisseur du mur de côté, étage par étage."""
    res = {}
    for m in plans[plan]["modules"]:
        if m["t"].startswith("mur_") and m.get("c") == 1:
            res[m["n"]] = next(e for k, e in EPAISSEUR.items() if m["t"].startswith("mur_" + k))
    return [res[n] for n in sorted(res)]


def entre(a, b):
    """Écart entre deux maisons collées : leurs murs se touchent à chaque étage, sans fente entre elles."""
    return round(min((x + y) / 2 for x, y in zip(murs_de(a), murs_de(b))), 3)


def poser(plan, cx, cz, ang, nom=None, dur=0.35, forcer=False, colle=None):
    """colle : rang de la maison contre laquelle on s'appuie."""
    P = plans[plan]
    e = emprise(cx, cz, ang, P["w"], P["d"])
    if not forcer:
        if not interieur.contains(e) or e.buffer(-0.05).intersects(sol_rues):
            return False
        if any(e.buffer(0.02 if i == colle else dur, join_style=2).intersects(f) for i, f in enumerate(formes)) or any(e.intersects(o) for o in occupe):
            return False
    poses.append({"plan": plan, "x": round(cx, 3), "z": round(cz, 3), "r": 0, "a": round(ang, 4), "nom": nom or P["nom"], "mit": []})
    formes.append(e)
    return True


def fixe(plan, x_, z_, vers, nom=None):
    """Un bâtiment placé à la main : (x_, z_) autour du centre ; `vers` : ce que regarde sa façade."""
    cx, cz = v(x_, z_)
    vx, vz = v(*vers)
    ok = poser(plan, cx, cz, math.atan2(vx - cx, vz - cz), nom)
    if not ok:
        print("refusé :", plan, (x_, z_))
    return ok


# la place : chapelle et clocher au nord, taverne à l'est, prévôté à l'ouest, halle du marché au sud
N_FIXES = [
    ("rue_chapelle", 10.2, -20.6, (10.2, 0), "Chapelle de la Ville"),
    ("rue_taverne", 23.0, 6.6, (-20, 5.6), "Au Sanglier d'Or"),
    ("rue_prevote", -21.2, -4.6, (20, -2), "Maison de la prévôté"),
    ("rue_halle_ateliers", -23.6, 17.0, (-19.6, -20), "Halle des ateliers"),
    ("rue_garde", 47.2, -6.6, (47.0, 20), "Poste de la porte du Pont"),
    ("rue_garde", -47.4, 7.9, (-47.4, -20), "Poste de la porte de la Mine"),
]
for f in N_FIXES:
    fixe(*f)
# la halle du marché est sur la place elle-même
hx, hz = v(0.5, 10.2)
poses.append({"plan": "rue_halle", "x": hx, "z": hz, "r": 0, "a": 0.0, "nom": "Halle du marché", "mit": []})
formes.append(emprise(hx, hz, 0.0, 6, 3))
place_libre = place.difference(formes[-1].buffer(0.6))

ORDRE = {   # quelles maisons, dans quel ordre, le long de chaque rue
    "Grande Rue, vers le pont": ["rue_boutique", "rue_comptoir", "rue_echoppe", "rue_bourgeoise", "rue_colombage", "rue_echoppe"],
    "Grande Rue, vers la mine": ["rue_comptoir", "rue_colombage", "rue_atelier", "rue_echoppe", "rue_brique", "rue_atelier"],
    "Rue Haute": ["rue_bourgeoise", "rue_etroite", "rue_brique", "rue_colombage", "rue_etroite", "rue_echoppe", "rue_brique"],
    "Rue Basse": ["rue_atelier", "rue_etroite", "rue_grange", "rue_colombage", "rue_echoppe", "rue_etroite", "rue_brique", "rue_atelier"],
    "Ruelle du Clocher": ["rue_etroite", "rue_echoppe"],
    "Ruelle des Potiers": ["rue_etroite", "rue_atelier", "rue_echoppe"],
    "Place": ["rue_echoppe", "rue_colombage", "rue_boutique", "rue_bourgeoise", "rue_comptoir", "rue_brique"],
}
ecarts = {}                                # (a, b) -> distance entre deux maisons collées


def rangee(nom, a, b, cote, recul, debut, fin, suite):
    """Une rangée de maisons collées le long d'un bout droit de rue, de `debut` à `fin` (mètres depuis a). Rend leurs rangs."""
    L = math.dist(a, b)
    tx, tz = (b[0] - a[0]) / L, (b[1] - a[1]) / L
    nx, nz = -tz * cote, tx * cote
    ang = math.atan2(-nx, -nz)
    vers_est = tx * math.cos(ang) - tz * math.sin(ang) > 0             # le bout de la rangée est-il à l'est du plan ?
    ordre = ORDRE[nom]
    centre = lambda plan, u, dec: (a[0] + tx * (u + plans[plan]["w"] * CASE / 2) + nx * (recul + dec + plans[plan]["d"] * CASE / 2),
                                   a[1] + tz * (u + plans[plan]["w"] * CASE / 2) + nz * (recul + dec + plans[plan]["d"] * CASE / 2))

    def essayer(u, reste, k, colle):
        """La meilleure suite de maisons à partir de u : celle qui laisse le moins de vide."""
        mieux = (reste, [])
        if len(mieux[1]) > 5:
            return mieux
        vus = set()
        for e in range(len(ordre)):
            plan = ordre[(k + e) % len(ordre)]
            w = plans[plan]["w"] * CASE
            if plan in SEUL and sum(1 for x in poses if x["plan"] in SEUL) >= 3:
                continue
            if plan in vus or w in {x for x in vus if isinstance(x, float)} and e > 2:
                continue
            vus |= {plan, w}
            if colle is not None and (plan in SEUL or poses[colle]["plan"] in SEUL):
                ec = 0.7
            else:
                ec = entre(poses[colle]["plan"], plan) if colle is not None else 0.0
            if w + ec > reste:
                continue
            dec = 0.14 if len(poses) % 2 else 0.0                       # les façades ne sont pas toutes au même nu
            n0 = len(poses)
            if not poser(plan, *centre(plan, u + ec, dec), ang, colle=colle if ec < 0.6 else None):
                continue
            r_, s_ = essayer(u + ec + w, reste - ec - w, k + e + 1, n0)
            r_ += 0.35 * (len(s_) + 1 > 1 and s_ and s_[0][0] == plan)  # deux pareilles côte à côte : à éviter
            if r_ < mieux[0] - 1e-6:
                mieux = (r_, [(plan, u + ec, dec, ec)] + s_)
            del poses[n0:], formes[n0:]
            if mieux[0] < 0.6:
                break
        return mieux

    u, res = debut, []
    while u < fin - 4.0:
        _, liste = essayer(u, fin - u, len(poses), None)
        if not liste:
            u += 0.25
            continue
        avant = None
        for (plan, u_, dec, ec) in liste:
            assert poser(plan, *centre(plan, u_, dec), ang, colle=avant if ec < 0.6 else None), plan
            k = len(poses) - 1
            if avant is not None and ec < 0.6:
                poses[avant]["mit"].append(1 if vers_est else 3)
                poses[k]["mit"].append(3 if vers_est else 1)
                ecarts[(avant, k)] = ec
            avant = k
            res.append(k)
            u = u_ + plans[plan]["w"] * CASE
        u += 0.6
    return [(k, vers_est) for k in res]


def border(nom, largeur, points, cotes=(1, -1), ferme=False):
    """Des rangées sur chaque bout droit ; aux angles, elles vont jusqu'à se toucher (dehors) ou s'arrêtent à temps (dedans)."""
    n = len(points)
    bouts = [(points[k], points[(k + 1) % n]) for k in range(n if ferme else n - 1)]
    recul = largeur / 2 + 0.15
    for cote in cotes:
        file = []
        for k, (a, b) in enumerate(bouts):
            L = math.dist(a, b)

            def tourne(p, q, r):                                       # angle au sommet q, positif vers la gauche du sens de marche
                return math.remainder(math.atan2(r[1] - q[1], r[0] - q[0]) - math.atan2(q[1] - p[1], q[0] - p[0]), math.tau)
            t0 = tourne(bouts[k - 1][0], a, b) if k > 0 or ferme else None
            t1 = tourne(a, b, bouts[(k + 1) % len(bouts)][1]) if k < len(bouts) - 1 or ferme else None
            # la normale du côté `cote` est à gauche (sens x vers z) quand cote = 1 : un virage à gauche y rapproche les façades
            debut = -recul * math.tan(t0 / 2) * -cote if t0 is not None else 0.6
            fin = L - recul * math.tan(t1 / 2) * cote if t1 is not None else L - 0.6
            file += rangee(nom, a, b, cote, recul, debut + 0.05, fin - 0.05, file)
        files.append(file)


files = []
border("Place", 0.0, [v(*q) for q in PLACE], (-1,), True)
for (nom, l, pts) in FACADES:
    border(nom, l, pts)


def coins(k):
    """Les deux coins de la façade : (côté ouest du plan, côté est)."""
    b, P = poses[k], plans[poses[k]["plan"]]
    f, c_ = (math.sin(b["a"]), math.cos(b["a"])), (math.cos(b["a"]), -math.sin(b["a"]))
    w2, d2 = P["w"] * CASE / 2, P["d"] * CASE / 2
    return [(b["x"] + c_[0] * a * w2 + f[0] * (d2 - 0.2), b["z"] + c_[1] * a * w2 + f[1] * (d2 - 0.2)) for a in (-1, 1)]


# un mur de pierre ferme les petits vides entre deux rangées : la rue garde sa façade continue, les cours sont closes
clotures = []
for file in files:
    for (k, est), (q, est2) in zip(file, file[1:]):
        if (k, q) in ecarts:
            continue
        a, b = coins(k)[1 if est else 0], coins(q)[0 if est2 else 1]
        g = math.dist(a, b)
        trait = LineString([a, b])
        if 0.3 < g < 4.2 and not trait.buffer(0.2).intersects(sol_rues.buffer(-0.35)) and not any(trait.buffer(0.1).intersects(f.buffer(-0.35)) for f in formes) and not trait.intersects(gene_rampes):
            clotures.append({"a": [round(e, 2) for e in a], "b": [round(e, 2) for e in b]})
noms_vus = {}
for b in poses:
    noms_vus[b["nom"]] = noms_vus.get(b["nom"], 0) + 1

# ---- parcelles de la ville : la maison, et une cour derrière s'il y a la place
libre = interieur.difference(unary_union([sol_rues] + occupe[:2] + [Point(m["x"], m["z"]).buffer(2.4) for m in monuments]))
cours = []
for k, b in enumerate(poses):
    P = plans[b["plan"]]
    ang = b["a"]
    f = (math.sin(ang), math.cos(ang))
    c_ = (math.cos(ang), -math.sin(ang))
    d2 = P["d"] * CASE / 2 + 0.3
    demi = {-1: P["w"] * CASE / 2 + 0.3, 1: P["w"] * CASE / 2 + 0.3}     # vers l'ouest et vers l'est du plan
    voisins = {}
    for (i, j), ec in ecarts.items():
        if k in (i, j):
            o = j if i == k else i
            sens = 1 if (poses[o]["x"] - b["x"]) * c_[0] + (poses[o]["z"] - b["z"]) * c_[1] > 0 else -1
            demi[sens] = P["w"] * CASE / 2 + ec / 2
            voisins[o] = ec
    forme = None
    for cour in (6.0, 5.0, 4.0, 3.0, 2.0, 1.0, 0.0):
        q = [(b["x"] + c_[0] * a * demi[a] + f[0] * e, b["z"] + c_[1] * a * demi[a] + f[1] * e) for (a, e) in ((-1, d2 - 0.15), (1, d2 - 0.15), (1, -d2 - cour), (-1, -d2 - cour))]
        p = Polygon(q)
        autres = [formes[i].buffer(0.0 if i in voisins else 0.3, join_style=2) for i in range(len(poses)) if i != k] + cours
        if cour == 0.0 or (libre.buffer(0.3).contains(p) and not any(p.buffer(-0.12).intersects(o) for o in autres)):
            forme = p
            break
    cours.append(forme)
    b["bornes"] = [[round(a, 2), round(e, 2)] for a, e in list(forme.exterior.coords)[:-1]]
print("maisons :", len(poses), "rues :", len(rues), "mitoyennes :", sum(1 for b in poses if b["mit"]), "murs de clôture :", len(clotures))

# ================================================================ sol : herbe, roche, terre, sable, pavés
HERBE, ROCHE, TERRE, SABLE, PAVE = 0, 1, 2, 3, 4


def enc(base, overlay=0, blend=0):
    return (np.uint32(base & 0x1F) << 27) | (np.uint32(overlay & 0x1F) << 22) | (np.uint32(blend & 0xFF) << 14)


def masque(geo, marge=0.0):
    """Pixels du sol dans une forme (au mètre)."""
    from PIL import Image, ImageDraw
    im = Image.new("L", (T * 2, T * 2), 0)
    dr = ImageDraw.Draw(im)
    for p in (geo.geoms if hasattr(geo, "geoms") else [geo]):
        p = p.buffer(marge)
        dr.polygon([(a * 2, b * 2) for a, b in p.exterior.coords], fill=255)
        for i in p.interiors:
            dr.polygon([(a * 2, b * 2) for a, b in i.coords], fill=0)
    return np.asarray(im)[::2, ::2] > 127


melange = (np.clip((pente - 20.0) / 16.0, 0, 1) * 255).astype(np.uint32)
controle = (enc(HERBE, ROCHE) | (melange << np.uint32(14))).astype(np.uint32)
eau_ = (h < EAU + 1.0) & (d < larg + 10) | ((lac > 0.02) | (mare > 0.02)) & (h < EAU + 0.9)
controle[eau_] = enc(SABLE)
geo_chemins = unary_union([LineString(p).buffer(l / 2) for _, l, p in chemins])
m_chemin = masque(geo_chemins) & ~eau_
dv = np.hypot(x - C[0], z - C[1])
ville_sol = dv < R + 2.5 + 2 * detail
controle[m_chemin | ville_sol & ~eau_] = enc(TERRE)
controle[masque(sol_rues, 0.2)] = enc(PAVE)
controle[(pente > 42) & ~ville_sol] = enc(ROCHE)
# forêts : à l'ouest, au nord et au sud-est, avec des lisières irrégulières et des bosquets
envie = np.maximum.reduce([doux((360 - x) / 90), doux((290 - z) / 90), doux((x - 690) / 70) * doux((z - 740) / 60), 0.32 * np.ones_like(x)])
foret = (envie + 1.5 * (fbm(T, 12, 4, GRAINE + 91) - 0.5) > 0.56) & (dv > R + 25) & (d > 22) & (h < 100)
vv = 0.86 + 0.14 * fbm(T, 32, 3, GRAINE + 3)
teinte = np.stack([vv * np.where(foret, 0.85, 1.0), vv * np.where(foret, 0.93, 1.0), vv * np.where(foret, 0.85, 0.94), np.ones_like(vv)], axis=-1)
couleur = (np.clip(teinte, 0, 1) * 63).astype(np.uint8) * 4 + 3        # 64 niveaux : se compresse mieux

# ================================================================ grottes : contour des salles, filons
ressources = []


def ajouter(type_, px, pz, etage=0, ech=None):
    r = [len(ressources), type_, round(px, 2), round(pz, 2), round(rnd.random() * math.tau, 2), round(ech or 0.8 + rnd.random() * 0.45, 2)]
    if etage:
        r.append(etage)
    ressources.append(r)


grottes = []
for g in GROTTES:
    a = RAD(g["dir"])
    u, n = (math.cos(a), math.sin(a)), (-math.sin(a), math.cos(a))
    loc = lambda s, t: (g["x"] + u[0] * s + n[0] * t, g["z"] + u[1] * s + n[1] * t)
    RAMPE = 6.0
    parts = [LineString([loc(RAMPE - 0.4, 0), loc(g["salles"][0][0], g["salles"][0][1])]).buffer(2.1)]
    for (s, t, r) in g["salles"]:
        cx, cz = loc(s, t)
        pts = []
        ph = rnd.random() * 6
        for k in range(18):
            b_ = k * math.tau / 18
            rr = r * (1 + 0.16 * math.sin(3 * b_ + ph) + 0.1 * math.sin(5 * b_ + ph * 2)) + rnd.uniform(-0.4, 0.4)
            pts.append((cx + math.cos(b_) * rr, cz + math.sin(b_) * rr))
        parts.append(Polygon(pts))
    for (i, j) in g["galeries"]:
        p, q = loc(*g["salles"][i][:2]), loc(*g["salles"][j][:2])
        mil = ((p[0] + q[0]) / 2 + rnd.uniform(-2, 2), (p[1] + q[1]) / 2 + rnd.uniform(-2, 2))
        parts.append(LineString(lisser([p, mil, q], 2.0)).buffer(1.8 + rnd.random() * 0.5))
    forme = unary_union(parts).buffer(0.3).buffer(-0.3).simplify(0.35)
    forme = forme.difference(Polygon([loc(-5, -9), loc(RAMPE - 0.25, -9), loc(RAMPE - 0.25, 9), loc(-5, 9)]))
    trous = [i for i in forme.interiors if Polygon(i).area > 2.0]
    ext = Polygon(forme.exterior, trous)
    # filons : contre les parois des salles, jamais près de la sortie
    places = []
    L = ext.exterior.length
    essais = 0
    liste = [t for t, nb in g["minerais"].items() for _ in range(nb)]
    rnd.shuffle(liste)
    liste.sort(key=lambda t: t in ("filon_or", "filon_argent"))             # le plus rare au plus profond
    while len(places) < len(liste) and essais < 4000:
        essais += 1
        p = ext.exterior.interpolate(rnd.random() * L)
        e = ext.buffer(-0.9)
        q = e.exterior.interpolate(e.exterior.project(p)) if e.geom_type == "Polygon" else p
        if math.dist((q.x, q.y), (g["x"], g["z"])) < 13 or any(math.dist((q.x, q.y), o) < 3.2 for o in places):
            continue
        places.append((q.x, q.y))
    places.sort(key=lambda p: math.dist(p, (g["x"], g["z"])))
    for t, p in zip(liste, places):
        ajouter(t, p[0], p[1], -1, 0.9 + rnd.random() * 0.35)
    ligne = lambda r: [[round(a_, 2), round(b_, 2)] for a_, b_ in list(r.coords)[:-1]]
    grottes.append({"nom": g["nom"], "x": g["x"], "z": g["z"], "dir": g["dir"], "y0": g["y0"], "y1": g["y1"], "rampe": RAMPE, "larg": 3.2, "haut": 4.6,
                    "contour": ligne(ext.exterior), "piliers": [ligne(i) for i in trous]})
    print("grotte :", g["nom"], round(ext.area), "m²,", len(places), "filons, sol à", g["y0"], "; roche au-dessus :",
          round(min(alt(*loc(s, t)) for s, t, _ in g["salles"]) - g["y0"], 1), "m")

# ================================================================ parcelles des faubourgs : le long des routes, hors des murs
base_p = lire("donnees/p10_parcelles.json")
reg = base_p["reglages"]
eau_geo = lambda p: any(alt(a, b) < EAU + 0.5 for a, b in list(p.exterior.coords) + [(p.centroid.x, p.centroid.y)])
lots, formes_l = [], []
tous_chemins = unary_union([LineString(p).buffer(l / 2 + 0.8) for _, l, p in chemins])
reserves = [{"nom": "gué", "x": round(g["x"], 1), "z": g["z"], "r": 14} for g in GUES] + [
    {"nom": "pont", "x": PONT["x"], "z": PONT["z"], "r": 16}, {"nom": "cimetière", "x": CIMETIERE[0], "z": CIMETIERE[1], "r": 11}] + [
    {"nom": g["nom"], "x": g["x"], "z": g["z"], "r": 14} for g in GROTTES]


def lotir(points, largeur, debut, fin, lettre, tailles):
    ligne = LineString(points)
    for cote in (1, -1):
        u, k = debut, 0
        while u < min(fin, ligne.length - 4):
            fa, pr = tailles[k % len(tailles)]
            a, b = ligne.interpolate(u), ligne.interpolate(min(u + fa, ligne.length))
            tx, tz = b.x - a.x, b.y - a.y
            n_ = max(0.01, math.hypot(tx, tz))
            tx, tz = tx / n_, tz / n_
            nx, nz = -tz * cote, tx * cote
            e = largeur / 2 + 1.0
            biais = rnd.uniform(-2.0, 2.0)
            q = [(a.x + nx * e, a.y + nz * e), (b.x + nx * e, b.y + nz * e), (b.x + nx * (e + pr) + tx * biais, b.y + nz * (e + pr) + tz * biais),
                 (a.x + nx * (e + pr + rnd.uniform(-1.5, 2.5)), a.y + nz * (e + pr))]
            q = [(round(a_ * 2) / 2, round(b_ * 2) / 2) for a_, b_ in q]
            p = Polygon(q)
            r_c = [math.dist(s_, C) for s_ in q]
            hs = [alt(*s_) for s_ in q]
            bon = p.is_valid and min(r_c) > R + reg["abords_remparts"] + 1 and not eau_geo(p) and max(hs) - min(hs) < 3.6 and not p.intersects(tous_chemins) \
                and not any(p.buffer(0.2).intersects(f) for f in formes_l) and not any(p.distance(Point(r_["x"], r_["z"])) < r_["r"] for r_ in reserves)
            if bon:
                bout = min(alt(p.centroid.x + math.cos(t_) * 16, p.centroid.y + math.sin(t_) * 16) for t_ in np.arange(0, 6.3, 0.5)) < EAU
                f = 1 + (reg["bonus_eau"] if bout else 0) + (reg["malus_pente"] if max(hs) - min(hs) > 2.4 else 0)
                zone = "faubourg" if math.dist((p.centroid.x, p.centroid.y), C) - R < reg["faubourg_jusqu_a"] else "campagne"
                formes_l.append(p)
                lots.append({"id": f"F{len(lots) + 1:02d}", "zone": zone, "bornes": [list(s_) for s_ in q], "prix": int(round(p.area * reg[zone]["prix_m2"] * f))})
                u += fa + (0.0 if k % 3 else 3.0)
                k += 1
            else:
                u += 2.0


t_f = [(12, 16), (10, 14), (14, 18), (12, 14), (16, 16)]
lotir(chemins[0][2], 5.0, 14, 60, "F", t_f)
lotir(chemins[1][2], 4.4, 14, 92, "F", t_f)
lotir(chemins[0][2], 5.0, 112, 178, "F", [(14, 20), (18, 18), (16, 22)])
lotir(chemins[4][2], 3.4, 12, 120, "F", [(20, 24), (24, 26), (18, 22)])
lotir(chemins[2][2], 3.0, 14, 60, "F", t_f)
lotir(chemins[3][2], 3.0, 16, 80, "F", t_f)
print("lots des faubourgs :", len(lots), "surface", round(sum(p.area for p in formes_l)), "m²")

# ================================================================ PNJ et lieux
def au(x_, z_):
    a_, b_ = v(x_, z_)
    return {"x": round(a_, 1), "z": round(b_, 1)}


prev = next(b for b in poses if b["plan"] == "rue_prevote")
fp = (math.sin(prev["a"]), math.cos(prev["a"]))
cp = (math.cos(prev["a"]), -math.sin(prev["a"]))
ici = lambda b, avant, cote: {"x": round(b["x"] + math.sin(b["a"]) * avant + math.cos(b["a"]) * cote, 2), "z": round(b["z"] + math.cos(b["a"]) * avant - math.sin(b["a"]) * cote, 2)}
halle_at = next(b for b in poses if b["plan"] == "rue_halle_ateliers")
chap = next(b for b in poses if b["plan"] == "rue_chapelle")
maitres = lire("donnees/p2_maitres.json")["maitres"]
pos_m = {}
avec_pos = [i for i, m in maitres.items() if "pos" in m]
for k, i in enumerate(avec_pos):
    q = ici(halle_at, -0.6, -5.2 + 3.6 * k)
    pos_m[i] = {"pos": [q["x"], q["z"]]}
lieux_v = {"veilleur": au(-6, -4), "marchande": au(9.5, -8.5), "intendant": au(-11.5, 1.5), "feu_village": au(0.5, -1.5), "apparition": au(2.5, -7.5)}

# ================================================================ gardes
ext_p = lambda a: [round(c__, 2) for c__ in pol(a, APO + EP / 2 + 2.0)]
int_p = lambda a: [round(c__, 2) for c__ in pol(a, APO - EP / 2 - 2.0)]
portes = [{"nom": "Porte du Pont", "cote": 0, "exterieur": ext_p(0), "interieur": int_p(0)}, {"nom": "Porte de la Mine", "cote": 6, "exterieur": ext_p(math.pi), "interieur": int_p(math.pi)}]
tour_rues = [[round(a_, 2), round(b_, 2)] for a_, b_ in (LineString(rues[0][2]).interpolate(k * 9).coords[0] for k in range(1, 6))]
tour_rues += [au(0, -9), au(-12, -6)]
tour_rues = [t if isinstance(t, list) else [t["x"], t["z"]] for t in tour_rues]
for (i, sens) in ((1, 1), (2, 1)):
    l = LineString(rues[1][2] if i == 1 else rues[2][2])
    pts = [l.interpolate(k * 9 + 2).coords[0] for k in range(int((l.length - 4) / 9) + 1)]
    if i == 2:
        pts = pts[::-1]
    else:
        pts = [p for p in pts if p[0] > C[0] - 40]
    tour_rues += [[round(a_, 2), round(b_, 2)] for a_, b_ in pts]
r_ronde = R - 0.25 / math.cos(RAD(15))
ronde = [[round(c__, 2) for c__ in pol(RAD(-15 + 30 * k), r_ronde)] for k in range(COTES)]
gardes = [
    {"nom": "Garde Aubert", "poste": "porte", "x": portes[0]["exterieur"][0], "z": portes[0]["exterieur"][1] - 2.8, "angle": 90},
    {"nom": "Garde Ysolde", "poste": "porte", "x": portes[0]["exterieur"][0], "z": portes[0]["exterieur"][1] + 2.8, "angle": 90},
    {"nom": "Garde Foulques", "poste": "porte", "x": portes[1]["exterieur"][0], "z": portes[1]["exterieur"][1] - 2.8, "angle": 270},
    {"nom": "Garde Mélisende", "poste": "porte", "x": portes[1]["exterieur"][0], "z": portes[1]["exterieur"][1] + 2.8, "angle": 270},
    {"nom": "Garde Thibault", "poste": "ronde", "depart": 0}, {"nom": "Garde Mahé", "poste": "ronde", "depart": 6},
    {"nom": "Garde Enguerrand", "poste": "rues", "depart": 0}, {"nom": "Garde Clémence", "poste": "rues", "depart": len(tour_rues) // 2},
]

# ================================================================ camps de brigands, faune
CAMPS = [(724.0, 214.0), (846.0, 846.0), (150.0, 700.0)]
faune = lire("donnees/p8_faune.json")
ESP = faune["especes"]
zones, pris = [], [(c[0], c[1]) for c in CAMPS] + [(g["x"], g["z"]) for g in GROTTES]
candidats = []
for zz in range(36, T - 36, 14):
    for xx in range(36, T - 36, 14):
        dc = math.dist((xx, zz), C)
        if dc < R + 55:
            continue
        pts = [alt(xx + math.cos(a_) * 9, zz + math.sin(a_) * 9) for a_ in np.arange(0, 6.2, 0.8)] + [alt(xx, zz)]
        if min(pts) < EAU + 0.4 or max(pts) - min(pts) > 7.5:
            continue
        if any(Point(xx, zz).distance(p) < 16 for p in formes_l):
            continue
        hh = alt(xx, zz)
        pres_eau = any(alt(xx + math.cos(a_) * 20, zz + math.sin(a_) * 20) < EAU for a_ in np.arange(0, 6.2, 0.8))
        biome = "marais" if pres_eau and hh < EAU + 3.2 else ("montagne" if hh > 34 else ("foret" if foret[zz, xx] else "prairie"))
        candidats.append((xx, zz, biome, dc))
PLAN_F = [("cerf", 1, 7), ("biche", 3, 7), ("lapin", 3, 9), ("renard", 1, 7), ("sanglier", 2, 6), ("loup", 3, 5), ("ours", 1, 4), ("tourbard", 1, 3), ("cendrecorne", 1, 2), ("brumeloup", 2, 3),
          ("lievre", 1, 8), ("blaireau", 1, 5), ("belette", 1, 5), ("raton", 1, 3), ("rat", 2, 4), ("herisson", 1, 8)]
for (esp, harde, nb) in PLAN_F:
    E = ESP[esp]
    loin = 260 if E.get("monstre") else (170 if E["comportement"] == "hostile" else 0)
    ecart = 40 if E["comportement"] == "craintif" else 62
    libres_c = [c_ for c_ in candidats if c_[3] > loin and all(math.dist(c_[:2], p) > ecart for p in pris)]
    choix = [c_ for c_ in libres_c if c_[2] == E["biome"]]
    rnd.shuffle(choix)
    if len(choix) < nb:
        reste = [c_ for c_ in libres_c if c_ not in choix]
        rnd.shuffle(reste)
        choix += reste
    n_ = 0
    for c_ in choix:
        if n_ == nb:
            break
        if all(math.dist(c_[:2], p) > ecart for p in pris):
            zones.append({"espece": esp, "x": c_[0], "z": c_[1], "rayon": 26 if E["comportement"] != "craintif" else 32, "n": harde})
            pris.append(c_[:2])
            n_ += 1
modele_camp = faune["camps"][0]
camps = []
for c_ in CAMPS:
    k_ = dict(modele_camp)
    k_.update({"x": c_[0], "z": c_[1]})
    camps.append(k_)
reserves += [{"nom": "camp de brigands", "x": c_[0], "z": c_[1], "r": modele_camp["rayon"]} for c_ in CAMPS]
print("territoires :", len(zones), "bêtes :", sum(z_["n"] for z_ in zones))

# ================================================================ arbres, rochers, buissons, affleurements
lots_geo = unary_union([p.buffer(0.5) for p in formes_l])
interdit = masque(geo_chemins, 1.2) | (dv < R + 9) | masque(lots_geo) | (np.hypot(x - CIMETIERE[0], z - CIMETIERE[1]) < 13)
for g in GROTTES:
    interdit |= np.hypot(x - g["x"], z - g["z"]) < 9
interdit |= (np.abs(z - PONT_Z) < 6) & (np.abs(x - PX) < 20)
for c_ in CAMPS:
    interdit |= np.hypot(x - c_[0], z - c_[1]) < 7
sec = h > EAU + 0.6


def semer(type_, nb, poids, mini):
    p = np.where(interdit | ~sec, 0, poids).ravel()
    p = p / p.sum()
    grille, n_ = {}, 0
    for idx in rng.choice(p.size, size=nb * 5, p=p):
        zz, xx = divmod(int(idx), T)
        px, pz = xx + rng.random(), zz + rng.random()
        c_ = (int(px / 8), int(pz / 8))
        if any(math.dist((px, pz), q) < mini for dx in (-1, 0, 1) for dz in (-1, 0, 1) for q in grille.get((c_[0] + dx, c_[1] + dz), [])):
            continue
        grille.setdefault(c_, []).append((px, pz))
        ajouter(type_, px, pz)
        n_ += 1
        if n_ == nb:
            break


bois = np.where(foret, 1.0, 0.10) * (0.3 + 1.2 * np.clip(fbm(T, 14, 3, GRAINE + 11) - 0.32, 0, 1))
plat = (pente < 34) & (bord > 12)
semer("pin", 1250, plat * bois * np.clip((h - 9) / 12, 0.02, 1) * (h < 105), 3.2)
semer("chene", 1050, plat * bois * (h <= 26), 3.6)
semer("rocher", 330, (bord > 8) * (0.12 + np.clip(pente - 18, 0, 30) / 30), 4.0)
semer("buisson_baies", 260, plat * (0.03 + bois) * (h < 40), 4.0)
# quelques affleurements : ils montrent où chercher
for g, t_, nb in ((GROTTES[0], "filon_fer", 3), (GROTTES[1], "filon_cuivre", 4), (GROTTES[2], "filon_etain", 3)):
    n_, e_ = 0, 0
    while n_ < nb and e_ < 3000:
        e_ += 1
        a_, r_ = rnd.random() * math.tau, rnd.uniform(12, 46)
        px, pz = g["x"] + math.cos(a_) * r_, g["z"] + math.sin(a_) * r_
        if 10 < px < T - 10 and 10 < pz < T - 10 and 14 < pente[int(pz), int(px)] < 40 and not interdit[int(pz), int(px)]:
            ajouter(t_, px, pz)
            n_ += 1
compte = {}
for r_ in ressources:
    compte[r_[1]] = compte.get(r_[1], 0) + 1
print("ressources :", compte)

# ================================================================ écriture
ecrire = lambda f, a: open(os.path.join(RACINE, "monde", f), "wb").write(gzip.compress(a.tobytes(), 9, mtime=0))
ecrire("val_hauteurs.gz", h.astype("<f4"))
ecrire("val_controle.gz", controle.astype("<u4"))
ecrire("val_couleur.gz", couleur)
meta = {"taille": T, "espacement": 1.0, "niveau_eau": EAU, "hauteur_min": float(h.min()), "hauteur_max": float(h.max()), "graine": GRAINE,
        "village": {"x": C[0], "z": C[1], "r": R}, "gues": GUES, **lieux_v, "puits": [{"x": puits["x"], "z": puits["z"]}],
        "ressources_colonnes": ["id", "type", "x", "z", "rotation", "echelle", "etage"], "ressources": ressources}
json.dump(meta, open(os.path.join(RACINE, "monde/val.json"), "w", encoding="utf-8"), ensure_ascii=False, separators=(",", ":"))
voies = [{"nom": n_, "largeur": l, "points": [[round(a_, 2), round(b_, 2)] for a_, b_ in LineString(p).simplify(0.15).coords]} for n_, l, p in rues + chemins]
eleveuse = ici({"x": 346.0, "z": 517.0, "a": 0.0}, -8.0, 14.0)
fers = [b for b in poses if b["plan"] == "rue_echoppe"]
barbier = ici(fers[0], 4.2, -1.0)
lieux = {
    "_note": "Fichier généré par outils/generer_val.py : modifier le script. Ce qui dépend de la carte : remplace les mêmes champs des fichiers de donnees/.",
    "capitale": {
        "centre": list(C), "rayon": R, "cotes": COTES, "epaisseur": EP, "sommet": sommet, "sommets": [[round(a_, 3), round(b_, 3)] for a_, b_ in SOMMETS],
        "porte": {k_: portes[0][k_] for k_ in ("exterieur", "interieur")}, "portes": portes, "rampes": rampes, "batiments": poses, "gardes": gardes, "ronde": ronde, "rues": tour_rues,
        "place": [[round(a_, 2), round(b_, 2)] for a_, b_ in place.exterior.coords[:-1]], "voies": voies[:len(rues)], "monuments": monuments, "ponts": [PONT],
        "clotures": clotures, "edition": 2,          # édition : +1 quand les maisons changent de place (les sauvegardes sont alors déménagées)
        "boites": True,
        "postes": [{"type": t_, **ici(halle_at, av, co), "angle": round(halle_at["a"] + tourne, 3)} for (t_, av, co, tourne) in
                   (("forge", -1.6, 5.0, 0.0), ("bas_fourneau", -7.0, 4.6, 0.0), ("charbonniere", -7.6, -1.6, 0.0), ("chevalet", 1.9, 3.4, 0.0))]},
    "parcelles": {"lots": lots, "reserves": reserves, "voies": voies, "prevot": {**ici(prev, 4.6, 1.2)}, "registre": {**ici(prev, 4.3, -0.9)},
                  "ville": {"publics_plans": ["rue_chapelle", "rue_garde", "rue_taverne", "rue_halle", "rue_halle_ateliers"], "maison_prevot": poses.index(prev)}},
    "faune": {"zones": zones, "camps": camps},
    "maitres": {"maitres": pos_m},
    "construction": {"architecte": {**ici(halle_at, 1.9, 0.0), "angle": round(halle_at["a"], 3)}},
    "foi": {"lieux_sacres": {k_: ici(chap, 7.0, 0.0) for k_ in lire("donnees/p4_foi.json")["lieux_sacres"]}},
    "elevage": {"eleveuse": eleveuse},
    "apparence": {"barbier": barbier},
    "chasse": {"lac": {"x": 585.0, "z": 905.0, "r": 110.0}},
    "depouilles": {"cimetiere": {"x": CIMETIERE[0], "z": CIMETIERE[1]}},
    "grottes": grottes,
}
json.dump(lieux, open(os.path.join(RACINE, "monde/val_lieux.json"), "w", encoding="utf-8"), ensure_ascii=False, separators=(",", ":"))

# ================================================================ images
from PIL import Image, ImageDraw, ImageFont
ombre = np.clip(0.75 - (gx_ + gz_) * 0.45, 0.3, 1.25)
cols = {HERBE: (112, 142, 72), ROCHE: (134, 128, 120), TERRE: (150, 118, 82), SABLE: (204, 188, 146), PAVE: (168, 160, 148)}
img = np.zeros((T, T, 3))
base_id = (controle >> 27) & 0x1F
for k_, c_ in cols.items():
    img[base_id == k_] = c_
img[(base_id == HERBE) & foret] *= (0.8, 0.86, 0.8)
img[(base_id == HERBE) & (pente > 28)] = cols[ROCHE]
img[h > 104] = (232, 236, 242)
img *= ombre[..., None]
img[h < EAU] = (70, 120, 166)
E = 2
grand = Image.fromarray(np.clip(img, 0, 255).astype(np.uint8)).resize((T * E, T * E), Image.BICUBIC)
dr = ImageDraw.Draw(grand)
police = lambda t_: ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", t_)


def texte(dr_, x_, y_, t_, taille, coul=(30, 24, 18), halo=(250, 244, 228)):
    dr_.text((x_, y_), t_, fill=coul, font=police(taille), anchor="mm", stroke_width=max(2, taille // 7), stroke_fill=halo)


for r_ in ressources:
    if len(r_) > 6:
        continue
    c_ = {"pin": (38, 78, 44), "chene": (62, 104, 46), "rocher": (96, 94, 90), "buisson_baies": (150, 40, 66)}.get(r_[1], (190, 90, 40))
    q = 2.4 if r_[1] in ("pin", "chene") else 1.5
    dr.ellipse([(r_[2] - q / 2) * E, (r_[3] - q / 2) * E, (r_[2] + q / 2) * E, (r_[3] + q / 2) * E], fill=c_)
for p in formes_l:
    dr.polygon([(a_ * E, b_ * E) for a_, b_ in p.exterior.coords], outline=(250, 216, 80), width=2)
dr.polygon([(a_ * E, b_ * E) for a_, b_ in SOMMETS], outline=(52, 46, 42), width=5)
for f in formes:
    dr.polygon([(a_ * E, b_ * E) for a_, b_ in list(f.exterior.coords)], fill=(150, 78, 52), outline=(70, 36, 26))
dr.line([((PX - 13) * E, PONT_Z * E), ((PX + 13) * E, PONT_Z * E)], fill=(200, 194, 182), width=11)
for g in GROTTES:
    dr.ellipse([(g["x"] - 6) * E, (g["z"] - 6) * E, (g["x"] + 6) * E, (g["z"] + 6) * E], fill=(24, 20, 20), outline=(240, 200, 120), width=3)
    texte(dr, g["x"] * E, g["z"] * E - 34, g["nom"], 24)
for c_ in CAMPS:
    dr.ellipse([(c_[0] - 5) * E, (c_[1] - 5) * E, (c_[0] + 5) * E, (c_[1] + 5) * E], fill=(170, 40, 34))
    texte(dr, c_[0] * E, c_[1] * E - 28, "brigands", 20, (130, 24, 20))
for (t_, a_, b_, s_) in (("La Ville", C[0], C[1] - R - 12, 32), ("Lac", 590, 905, 26), ("Monts de Fer", 110, 560, 30), ("Pic d'Argent", 200, 90, 30), ("Falaises Vertes", 950, 600, 24), ("Forêt du Nord", 480, 130, 28),
                       ("Fermes d'Outre-Pont", 740, 590, 24), ("Cimetière", CIMETIERE[0], CIMETIERE[1] + 20, 18), ("gué", GUES[0]["x"], GUES[0]["z"] - 14, 18), ("gué", GUES[1]["x"], GUES[1]["z"] - 14, 18)):
    texte(dr, a_ * E, b_ * E, t_, s_)
dr.line([(40, T * E - 40), (40 + 200 * E, T * E - 40)], fill=(30, 24, 18), width=6)
texte(dr, 40 + 100 * E, T * E - 62, "200 m", 24)
grand.save(os.path.join(RACINE, "outils/apercu_val.png"))
# la ville de près
K = 10
x0, z0, cote = C[0] - R - 14, C[1] - R - 14, (R + 14) * 2
vi = Image.new("RGB", (int(cote * K), int(cote * K)), (128, 152, 88))
dr = ImageDraw.Draw(vi)
P_ = lambda q: ((q[0] - x0) * K, (q[1] - z0) * K)
dr.polygon([P_(q) for q in SOMMETS], fill=(170, 146, 108))
for f in cours:
    dr.polygon([P_(q) for q in f.exterior.coords], fill=(142, 164, 96), outline=(118, 132, 80))
for p in (sol_rues.geoms if hasattr(sol_rues, "geoms") else [sol_rues]):
    dr.polygon([P_(q) for q in p.exterior.coords], fill=(196, 188, 174))
    for i in p.interiors:
        dr.polygon([P_(q) for q in i.coords], fill=(170, 146, 108))
for f in cours:
    dr.polygon([P_(q) for q in f.exterior.coords], fill=(142, 164, 96), outline=(118, 132, 80))
dr.line([P_(q) for q in SOMMETS + SOMMETS[:1]], fill=(92, 86, 78), width=int(EP * K))
for q in SOMMETS:
    a_ = P_(q)
    dr.ellipse([a_[0] - 28, a_[1] - 28, a_[0] + 28, a_[1] + 28], fill=(110, 103, 94), outline=(60, 54, 48), width=3)
for q in clotures:
    dr.line([P_(q["a"]), P_(q["b"])], fill=(70, 64, 58), width=5)
for p in portes:
    a_, b_ = P_(p["interieur"]), P_(p["exterieur"])
    dr.line([a_, b_], fill=(196, 188, 174), width=36)
for r_ in rampes:
    a_ = P_((r_["centre"][0] - r_["axe"][0] * LONG_R / 2, r_["centre"][1] - r_["axe"][1] * LONG_R / 2))
    b_ = P_((r_["centre"][0] + r_["axe"][0] * LONG_R / 2, r_["centre"][1] + r_["axe"][1] * LONG_R / 2))
    dr.line([a_, b_], fill=(222, 214, 198), width=18)
    dr.polygon([P_(q) for q in r_["palier"]], fill=(222, 214, 198))
COUL_P = {"rue_chapelle": (120, 128, 160), "rue_taverne": (176, 96, 52), "rue_prevote": (128, 88, 140), "rue_garde": (98, 98, 104), "rue_halle": (188, 160, 96), "rue_halle_ateliers": (188, 160, 96),
          "rue_echoppe": (72, 128, 120), "rue_comptoir": (72, 128, 120), "rue_boutique": (72, 128, 120), "rue_atelier": (146, 116, 56), "rue_grange": (140, 122, 80)}
for b, f in zip(poses, formes):
    dr.polygon([P_(q) for q in f.exterior.coords], fill=COUL_P.get(b["plan"], (164, 84, 58)), outline=(56, 34, 26))
    a_ = P_((b["x"] + math.sin(b["a"]) * plans[b["plan"]]["d"], b["z"] + math.cos(b["a"]) * plans[b["plan"]]["d"]))
    dr.ellipse([a_[0] - 5, a_[1] - 5, a_[0] + 5, a_[1] + 5], fill=(250, 230, 150))
a_ = P_((clocher["x"], clocher["z"]))
dr.rectangle([a_[0] - 23, a_[1] - 23, a_[0] + 23, a_[1] + 23], fill=(92, 98, 126), outline=(40, 40, 60), width=3)
a_ = P_((puits["x"], puits["z"]))
dr.ellipse([a_[0] - 12, a_[1] - 12, a_[0] + 12, a_[1] + 12], fill=(80, 130, 176), outline=(60, 54, 48), width=4)
for (nom, l, pts) in rues:
    q = LineString(pts).interpolate(0.55, normalized=True)
    texte(dr, *P_((q.x, q.y)), nom, 20)
for (nom, q) in (("Place", v(0, -9)), ("Clocher", (clocher["x"], clocher["z"] - 3.6)), ("Puits", (puits["x"] - 1, puits["z"] + 2.6))):
    texte(dr, *P_(q), nom, 20)
for b in poses[:7]:
    texte(dr, *P_((b["x"], b["z"])), {"rue_chapelle": "Chapelle", "rue_taverne": "Taverne", "rue_prevote": "Prévôté", "rue_halle_ateliers": "Ateliers", "rue_garde": "Garde", "rue_halle": "Halle"}[b["plan"]], 18)
for p in portes:
    texte(dr, *P_((C[0] + (p["exterieur"][0] - C[0]) * 1.03, C[1] - 7)), p["nom"].replace("Porte ", "Porte\n"), 18)
vi.save(os.path.join(RACINE, "outils/apercu_ville.png"))
print("poids :", {f: os.path.getsize(os.path.join(RACINE, "monde", f)) // 1024 for f in ("val_hauteurs.gz", "val_controle.gz", "val_couleur.gz", "val.json", "val_lieux.json")}, "Ko")
